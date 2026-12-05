import SwiftUI
import UIKit
import AVFoundation
import Vision
import PDFKit
import PhotosUI
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers
import LocalAuthentication
import CoreText

@main
struct ScannerApp: App {
    var body: some Scene { WindowGroup { LockGate().preferredColorScheme(.dark).tint(.mint) } }
}

let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
let ciContext = CIContext()
let fullQuad = [CGPoint(x: 0.03, y: 0.03), CGPoint(x: 0.97, y: 0.03), CGPoint(x: 0.97, y: 0.97), CGPoint(x: 0.03, y: 0.97)]

/// Тяжёлую работу уводим с главного потока, чтобы интерфейс не замирал.
func runInBackground<T>(_ work: @escaping () -> T) async -> T {
    await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            continuation.resume(returning: autoreleasepool { work() })
        }
    }
}

/// Свободное имя файла: ничего не перезаписываем молча.
func freeURL(_ name: String) -> URL {
    var url = docs.appendingPathComponent("\(name).pdf")
    var n = 2
    while FileManager.default.fileExists(atPath: url.path) {
        url = docs.appendingPathComponent("\(name) (\(n)).pdf")
        n += 1
    }
    return url
}

func stamp() -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd HH-mm-ss"
    return f.string(from: Date())
}

func fileDate(_ url: URL, _ key: URLResourceKey) -> Date {
    let values = try? url.resourceValues(forKeys: [key])
    return (key == .creationDateKey ? values?.creationDate : values?.contentModificationDate) ?? .distantPast
}

/// Создаёт PDF по одной странице за раз: изображения не накапливаются в PDFDocument.
enum PDFFileBuilder {
    static let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8) // A4, points

    static func draw(_ cgImage: CGImage, in context: UIGraphicsPDFRendererContext) {
        context.beginPage()
        let source = CGSize(width: cgImage.width, height: cgImage.height)
        let scale = min(pageRect.width / source.width, pageRect.height / source.height)
        let size = CGSize(width: source.width * scale, height: source.height * scale)
        UIImage(cgImage: cgImage).draw(in: CGRect(x: (pageRect.width - size.width) / 2,
                                                  y: (pageRect.height - size.height) / 2,
                                                  width: size.width, height: size.height))
        if UserDefaults.standard.bool(forKey: "textLayer") {
            addTextLayer(cgImage, in: CGRect(x: (pageRect.width - size.width) / 2,
                                         y: (pageRect.height - size.height) / 2,
                                         width: size.width, height: size.height), context: context.cgContext)
        }
    }

    /// Невидимый распознанный текст поверх картинки: его можно искать и выделять.
    static func addTextLayer(_ image: CGImage, in rect: CGRect, context: CGContext) {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ru-RU", "en-US"]
        guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil else { return }
        for observation in request.results ?? [] {
            guard let text = observation.topCandidates(1).first?.string else { continue }
            let box = observation.boundingBox
            let height = box.height * rect.height
            let font = UIFont.systemFont(ofSize: max(1, height * 0.8))
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
            let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
            guard width > 0 else { continue }
            context.saveGState()
            context.translateBy(x: rect.minX + box.minX * rect.width,
                                y: rect.minY + (1 - box.minY) * rect.height - height * 0.2)
            context.scaleBy(x: box.width * rect.width / width, y: -1)
            context.textMatrix = .identity
            context.textPosition = .zero
            context.setTextDrawingMode(.invisible)
            CTLineDraw(line, context)
            context.restoreGState()
        }
    }

    /// Одна страница A4 из фото (для добавления в готовый PDF).
    static func pageData(_ image: UIImage) -> Data? {
        guard let jpeg = image.jpegData(compressionQuality: 0.92),
              let cgImage = UIImage(data: jpeg)?.cgImage else { return nil }
        return UIGraphicsPDFRenderer(bounds: pageRect).pdfData { draw(cgImage, in: $0) }
    }

    @discardableResult
    static func write(imageURLs: [URL], to destination: URL, progress: ((Int) -> Void)? = nil) throws -> Int {
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".scanpro-\(UUID().uuidString).pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        var written = 0

        do {
            try renderer.writePDF(to: temporary) { context in
                for imageURL in imageURLs {
                    autoreleasepool {
                        // JPEG кладётся в PDF как есть, без распаковки и повторного сжатия
                        guard let provider = CGDataProvider(url: imageURL as CFURL),
                              let cgImage = CGImage(jpegDataProviderSource: provider, decode: nil,
                                                    shouldInterpolate: true, intent: .defaultIntent) else { return }
                        draw(cgImage, in: context)
                        written += 1
                        progress?(written)
                    }
                }
            }
            guard written > 0 else {
                try? FileManager.default.removeItem(at: temporary)
                return 0
            }
            if FileManager.default.fileExists(atPath: destination.path) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
            } else {
                try FileManager.default.moveItem(at: temporary, to: destination)
            }
            return written
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
    }
}

// Углы: верх-лево, верх-право, низ-право, низ-лево; (0,0) сверху слева
func corners(_ r: VNRectangleObservation) -> [CGPoint] {
    [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft].map { CGPoint(x: $0.x, y: 1 - $0.y) }
}

/// Берём только лист, который накрывает центр кадра. Всё, что висит или лежит сбоку, игнорируем.
func centerDocument(_ handler: VNImageRequestHandler, confidence: Float) -> [CGPoint]? {
    func atCenter(_ points: [CGPoint]) -> Bool {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path.contains(CGPoint(x: 0.5, y: 0.5))
    }
    let segmentation = VNDetectDocumentSegmentationRequest()
    try? handler.perform([segmentation])
    // Под углом confidence часто ниже — даём сегментации больше шансов (она точнее прямоугольников).
    if let found = segmentation.results?.first, found.confidence > max(0.25, confidence - 0.15) {
        let points = corners(found)
        if atCenter(points) { return points }
    }
    // нейросеть выбрала не тот лист: ищем все прямоугольники и берём тот, что в центре
    // При сильном угле углы сильно отклоняются от 90° — tolerance до максимума 45°.
    let rectangles = VNDetectRectanglesRequest()
    rectangles.maximumObservations = 16
    rectangles.minimumSize = 0.12
    rectangles.minimumAspectRatio = 0.25
    rectangles.maximumAspectRatio = 1.0
    rectangles.quadratureTolerance = 45
    rectangles.minimumConfidence = 0.25
    try? handler.perform([rectangles])
    func area(_ r: VNRectangleObservation) -> CGFloat { r.boundingBox.width * r.boundingBox.height }
    return (rectangles.results ?? [])
        .filter { atCenter(corners($0)) && area($0) < 0.95 }
        .max { area($0) < area($1) }
        .map { corners($0) }
}

/// Режим «Книга»: ищем тень корешка внутри рамки и обрезаем по ней, оставляя страницу в центре кадра.
/// side: сторона, где оказался корешок (1 правая, 3 левая), nil — корешок не найден.
func trimAtGutter(_ quad: [CGPoint], in cg: CGImage) -> (quad: [CGPoint], side: Int?) {
    let width = 600, height = max(1, 600 * cg.height / max(1, cg.width))
    var gray = [UInt8](repeating: 0, count: width * height)
    gray.withUnsafeMutableBytes { buffer in
        if let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                   bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                   bitmapInfo: CGImageAlphaInfo.none.rawValue) {
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
    func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
    // выпрямленная сетка внутри рамки
    let columns = 300, rows = 80
    var grid = [Int](repeating: 0, count: columns * rows)
    for r in 0..<rows {
        let v: CGFloat = 0.04 + 0.92 * CGFloat(r) / CGFloat(rows - 1)
        let left = lerp(quad[0], quad[3], v)
        let right = lerp(quad[1], quad[2], v)
        for c in 0..<columns {
            let p = lerp(left, right, CGFloat(c) / CGFloat(columns - 1))
            let x = min(width - 1, max(0, Int(p.x * CGFloat(width))))
            let y = min(height - 1, max(0, Int(p.y * CGFloat(height))))
            grid[r * columns + c] = Int(gray[y * width + x])
        }
    }
    // убираем тонкие тёмные линии таблиц и буквы, широкая тень корешка остаётся
    var smooth = grid
    for r in 0..<rows {
        for c in 0..<columns {
            var brightest = 0
            for k in max(0, c - 4)...min(columns - 1, c + 4) {
                brightest = max(brightest, grid[r * columns + k])
            }
            smooth[r * columns + c] = brightest
        }
    }
    var bestScore = 10 // минимальный провал яркости, иначе это не корешок
    var best: (top: CGFloat, bottom: CGFloat)?
    var dips = [Int](repeating: 0, count: rows)
    for c in 24..<276 {
        for slant in stride(from: -18, through: 18, by: 2) {
            for r in 0..<rows {
                let shift: Double = Double(slant) * (Double(r) / Double(rows - 1) - 0.5)
                let x = min(columns - 1, max(0, Int((Double(c) + shift).rounded())))
                let row = r * columns
                let before = smooth[row + max(0, x - 18)]
                let after = smooth[row + min(columns - 1, x + 18)]
                dips[r] = min(before, after) - smooth[row + x]
            }
            // провал должен тянуться минимум по 65% высоты листа
            let score = dips.sorted()[rows * 35 / 100]
            if score > bestScore {
                bestScore = score
                best = (CGFloat(c - slant / 2) / CGFloat(columns - 1), CGFloat(c + slant / 2) / CGFloat(columns - 1))
            }
        }
    }
    guard let line = best else { return (quad, nil) }
    let top = lerp(quad[0], quad[1], min(1, max(0, line.top)))
    let bottom = lerp(quad[3], quad[2], min(1, max(0, line.bottom)))
    let t = abs(bottom.y - top.y) > 0.001 ? (0.5 - top.y) / (bottom.y - top.y) : 0.5
    let gutterX = lerp(top, bottom, min(1, max(0, t))).x
    if gutterX > 0.5 { return ([quad[0], top, bottom, quad[3]], 1) }
    return ([top, quad[1], quad[2], bottom], 3)
}

func upright(_ img: UIImage) -> UIImage {
    // Больше пикселей: при сильном угле после perspectiveCorrection детали не теряются.
    let k = min(1, 6400 / max(img.size.width, img.size.height))
    let size = CGSize(width: img.size.width * k, height: img.size.height * k)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
}

enum ScanFilter: Int, CaseIterable {
    case document, original, gray, blackWhite

    var title: String {
        switch self {
        case .document: return "Документ"
        case .original: return "Оригинал"
        case .gray: return "Серый"
        case .blackWhite: return "Ч/Б"
        }
    }
}

struct Page {
    var image: UIImage
    var quad: [CGPoint]
    var turns = 0
    var curved = UserDefaults.standard.bool(forKey: "book")
    var sharpen = true
    // изгиб краёв: верх, право, низ, лево (смещение середины от прямой)
    var bends = [CGPoint](repeating: .zero, count: 4)
    var filter = ScanFilter(rawValue: UserDefaults.standard.integer(forKey: "filter")) ?? .document

    /// Уже обработанная страница из PDF: рамка по краям, повторно не улучшаем.
    init(existing source: UIImage) {
        image = source
        quad = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]
        filter = .original
        curved = false
        sharpen = false
    }

    init(_ source: UIImage) {
        image = upright(source)
        var detected: [CGPoint]?
        if let cg = image.cgImage { detected = centerDocument(VNImageRequestHandler(cgImage: cg), confidence: 0.4) }
        quad = detected ?? fullQuad
        if UserDefaults.standard.bool(forKey: "book") && detected != nil, let cg = image.cgImage {
            let trimmed = trimAtGutter(quad, in: cg)
            quad = trimmed.quad
            autoBend()
            // сторона по корешку всегда прямая и стоит точно на нём
            if let side = trimmed.side { bends[side] = .zero }
        }
    }

    // режим «Книга»: ищем, где реально проходит край листа, и гнём рамку по нему
    mutating func autoBend() {
        guard let cg = image.cgImage else { return }
        let w = 800, h = max(1, 800 * cg.height / max(1, cg.width))
        var gray = [UInt8](repeating: 0, count: w * h)
        gray.withUnsafeMutableBytes { buffer in
            if let ctx = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                   space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) {
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
        }
        func lum(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            CGFloat(gray[min(h - 1, max(0, Int(y))) * w + min(w - 1, max(0, Int(x)))])
        }
        let pts = quad.map { CGPoint(x: $0.x * CGFloat(w), y: $0.y * CGFloat(h)) }
        let center = CGPoint(x: pts.map { $0.x }.reduce(0, +) / 4, y: pts.map { $0.y }.reduce(0, +) / 4)
        let reach = w / 12
        for i in 0..<4 {
            let a = pts[Page.edges[i].0], b = pts[Page.edges[i].1]
            let length = max(1, hypot(b.x - a.x, b.y - a.y))
            var n = CGPoint(x: -(b.y - a.y) / length, y: (b.x - a.x) / length)
            if n.x * ((a.x + b.x) / 2 - center.x) + n.y * ((a.y + b.y) / 2 - center.y) < 0 { n = CGPoint(x: -n.x, y: -n.y) }
            var found: [CGFloat] = []
            for t in [0.25, 0.375, 0.5, 0.625, 0.75] as [CGFloat] {
                let p = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                var best: CGFloat = 18
                var offset: CGFloat?
                for step in -reach...reach {
                    let d = CGFloat(step)
                    let inside = lum(p.x + n.x * (d - 4), p.y + n.y * (d - 4))
                    let outside = lum(p.x + n.x * (d + 4), p.y + n.y * (d + 4))
                    // край: изнутри бумага светлее, чем снаружи; дальние находки штрафуем
                    let score = inside - outside - abs(d) * 0.2
                    if score > best {
                        best = score
                        offset = d
                    }
                }
                if let offset { found.append(offset / (4 * t * (1 - t))) }
            }
            if found.count < 3 { continue }
            let median = found.sorted()[found.count / 2]
            bends[i] = CGPoint(x: n.x * median / CGFloat(w), y: n.y * median / CGFloat(h))
        }
    }

    static let edges = [(0, 1), (1, 2), (3, 2), (0, 3)]

    func edge(_ i: Int, _ t: CGFloat) -> CGPoint {
        let a = quad[Page.edges[i].0], b = quad[Page.edges[i].1]
        let k = 4 * t * (1 - t)
        return CGPoint(x: a.x + (b.x - a.x) * t + bends[i].x * k, y: a.y + (b.y - a.y) * t + bends[i].y * k)
    }

    // точка внутри листа с учётом всех четырёх изогнутых краёв
    func surface(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        let t = edge(0, u), b = edge(2, u), l = edge(3, v), r = edge(1, v)
        func mix(_ k: KeyPath<CGPoint, CGFloat>) -> CGFloat {
            let top = quad[0][keyPath: k] * (1 - u) + quad[1][keyPath: k] * u
            let bottom = quad[3][keyPath: k] * (1 - u) + quad[2][keyPath: k] * u
            let flat = top * (1 - v) + bottom * v
            let vertical = t[keyPath: k] * (1 - v) + b[keyPath: k] * v
            let horizontal = l[keyPath: k] * (1 - u) + r[keyPath: k] * u
            return vertical + horizontal - flat
        }
        return CGPoint(x: mix(\.x), y: mix(\.y))
    }

    // режем изогнутый лист на мелкие клетки и выпрямляем каждую
    func flatten(_ input: CIImage) -> CIImage? {
        let w = input.extent.width, h = input.extent.height
        func length(_ i: Int) -> CGFloat {
            var total: CGFloat = 0
            for n in 0..<20 {
                let a = edge(i, CGFloat(n) / 20), b = edge(i, CGFloat(n + 1) / 20)
                total += hypot((b.x - a.x) * w, (b.y - a.y) * h)
            }
            return total
        }
        let size = CGSize(width: ((length(0) + length(2)) / 2).rounded(), height: ((length(1) + length(3)) / 2).rounded())
        if size.width < 10 || size.height < 10 { return nil }
        // Более мелкая сетка + большее перекрытие → меньше швов и мягкости на изгибах.
        let cols = 32, rows = 40
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            for row in 0..<rows {
                for col in 0..<cols {
                    let u0 = CGFloat(col) / CGFloat(cols), u1 = CGFloat(col + 1) / CGFloat(cols)
                    let v0 = CGFloat(row) / CGFloat(rows), v1 = CGFloat(row + 1) / CGFloat(rows)
                    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
                        let p = surface(u, v)
                        return CGPoint(x: p.x * w, y: (1 - p.y) * h)
                    }
                    let fix = CIFilter.perspectiveCorrection()
                    fix.inputImage = input
                    fix.topLeft = point(u0, v0)
                    fix.topRight = point(u1, v0)
                    fix.bottomRight = point(u1, v1)
                    fix.bottomLeft = point(u0, v1)
                    autoreleasepool {
                    if let out = fix.outputImage, let cell = ciContext.createCGImage(out, from: out.extent) {
                        UIImage(cgImage: cell).draw(in: CGRect(x: u0 * size.width, y: v0 * size.height,
                                                               width: size.width / CGFloat(cols) + 1.1,
                                                               height: size.height / CGFloat(rows) + 1.1))
                    }
                    }
                }
            }
        }
        return image.cgImage.map { CIImage(cgImage: $0) }
    }

    func render() -> UIImage {
        guard let cg = image.cgImage else { return image }
        let input = CIImage(cgImage: cg)
        let w = input.extent.width, h = input.extent.height
        let p = quad.map { CGPoint(x: $0.x * w, y: (1 - $0.y) * h) }

        // Насколько сильная перспектива: чем больше перекос, тем сильнее потом дотачиваем резкость.
        let edgeLens: [CGFloat] = (0..<4).map { i in
            let a = p[Page.edges[i].0], b = p[Page.edges[i].1]
            return hypot(b.x - a.x, b.y - a.y)
        }
        let avgW = (edgeLens[0] + edgeLens[2]) / 2
        let avgH = (edgeLens[1] + edgeLens[3]) / 2
        let skew = max(avgW, avgH) / max(1, min(avgW, avgH)) // 1 = ровный, >1.3 — сильный угол

        let fix = CIFilter.perspectiveCorrection()
        fix.inputImage = input
        fix.topLeft = p[0]
        fix.topRight = p[1]
        fix.bottomRight = p[2]
        fix.bottomLeft = p[3]
        var out = fix.outputImage ?? input
        if bends.contains(where: { $0 != .zero }), let flat = flatten(input) { out = flat }

        if filter != .original {
            let f = CIFilter.documentEnhancer()
            f.inputImage = out
            f.amount = 0.85
            out = f.outputImage ?? out
        }
        if filter == .gray || filter == .blackWhite {
            let mono = CIFilter.photoEffectMono()
            mono.inputImage = out
            out = mono.outputImage ?? out
        }

        // Резкость выше, особенно после сильного выпрямления (там теряются высокие частоты).
        let baseSharp: Float = sharpen ? 0.85 : 0
        let skewFactor = Float(max(0, min(0.45, (Double(skew) - 1.15) * 0.6)))
        let extra: Float = sharpen ? skewFactor : 0
        let sharp = CIFilter.sharpenLuminance()
        sharp.inputImage = out
        sharp.sharpness = baseSharp + extra
        out = sharp.outputImage?.cropped(to: out.extent) ?? out

        // Лёгкий unsharp mask дополнительно поднимает контраст букв после perspective warp.
        if sharpen {
            let unsharp = CIFilter.unsharpMask()
            unsharp.inputImage = out
            unsharp.radius = 1.6
            unsharp.intensity = 0.45 + extra * 0.4
            out = unsharp.outputImage?.cropped(to: out.extent) ?? out
        }

        if filter == .blackWhite {
            let threshold = CIFilter.colorThreshold()
            threshold.inputImage = out
            threshold.threshold = 0.55
            out = threshold.outputImage?.cropped(to: out.extent) ?? out
        }
        let sides: [CGImagePropertyOrientation] = [.up, .right, .down, .left]
        out = out.oriented(sides[turns % 4])
        guard let result = ciContext.createCGImage(out, from: out.extent) else { return image }
        return UIImage(cgImage: result)
    }
}

final class CameraModel: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    @Published var quad: [CGPoint]?
    @Published var denied = false
    @Published var auto = true
    // 0 выкл, 1 вкл, 2 авто; запоминается между страницами и запусками
    @Published var flash = UserDefaults.standard.integer(forKey: "flash") {
        didSet { UserDefaults.standard.set(flash, forKey: "flash") }
    }
    @Published var zoom: CGFloat = 1
    var onPhoto: ((UIImage) -> Void)?
    let session = AVCaptureSession()
    private let photo = AVCapturePhotoOutput()
    private let video = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "camera")
    private var configured = false
    private var last: [CGPoint] = []
    private var stable = 0
    private var busy = false
    private var readyAt = Date()

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async { self.denied = !ok }
            if ok {
                self.queue.async {
                    self.configure()
                    self.stable = 0
                    self.busy = false
                    self.readyAt = Date().addingTimeInterval(1.5)
                    if !self.session.isRunning { self.session.startRunning() }
                }
            }
        }
    }

    func stop() {
        queue.async { self.session.stopRunning() }
    }

    private func configure() {
        if configured { return }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else { return }
        session.beginConfiguration()
        session.sessionPreset = .photo
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(photo) { session.addOutput(photo) }
        photo.maxPhotoQualityPrioritization = .quality
        if (try? device.lockForConfiguration()) != nil {
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            device.videoZoomFactor = 1
            device.unlockForConfiguration()
        }
        video.alwaysDiscardsLateVideoFrames = true
        video.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(video) { session.addOutput(video) }
        for c in [photo.connection(with: .video), video.connection(with: .video)] {
            if let c, c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
        }
        session.commitConfiguration()
        let sizes = device.activeFormat.supportedMaxPhotoDimensions
        if let largest = sizes.max(by: { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) }) {
            photo.maxPhotoDimensions = largest
        }
        configured = true
    }

    func setZoom(_ value: CGFloat) {
        zoom = value
        queue.async {
            guard let device = (self.session.inputs.first as? AVCaptureDeviceInput)?.device,
                  (try? device.lockForConfiguration()) != nil else { return }
            device.videoZoomFactor = min(value, device.activeFormat.videoMaxZoomFactor)
            device.unlockForConfiguration()
            self.stable = 0
        }
    }

    func shoot() { queue.async { self.capture() } }

    private func capture() {
        if busy || !session.isRunning { return }
        busy = true
        takeWhenSharp(attempt: 0)
    }

    // не щёлкаем, пока камера ещё наводится (ждём не дольше 2 секунд)
    private func takeWhenSharp(attempt: Int) {
        guard session.isRunning else {
            busy = false
            return
        }
        let device = (session.inputs.first as? AVCaptureDeviceInput)?.device
        if attempt < 20, let device, device.isAdjustingFocus || device.isAdjustingExposure {
            queue.asyncAfter(deadline: .now() + 0.1) { self.takeWhenSharp(attempt: attempt + 1) }
            return
        }
        let settings = AVCapturePhotoSettings()
        settings.maxPhotoDimensions = photo.maxPhotoDimensions
        settings.photoQualityPrioritization = .quality
        let wanted: [AVCaptureDevice.FlashMode] = [.off, .on, .auto]
        let mode = wanted[min(max(UserDefaults.standard.integer(forKey: "flash"), 0), 2)]
        if photo.supportedFlashModes.contains(mode) { settings.flashMode = mode }
        photo.capturePhoto(with: settings, delegate: self)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        var found = centerDocument(VNImageRequestHandler(cvPixelBuffer: buffer), confidence: 0.8)
        if let points = found, UserDefaults.standard.bool(forKey: "book") {
            let frame = CIImage(cvPixelBuffer: buffer)
            if let cg = ciContext.createCGImage(frame, from: frame.extent) {
                found = trimAtGutter(points, in: cg).quad
            }
        }
        if let found, last.count == 4, zip(found, last).allSatisfy({ hypot($0.x - $1.x, $0.y - $1.y) < 0.02 }) {
            stable += 1
        } else {
            stable = 0
        }
        last = found ?? []
        if stable == 4, let found { focus(on: found) }
        DispatchQueue.main.async {
            self.quad = found
            if self.auto && self.stable > 15 && Date() > self.readyAt { self.shoot() }
        }
    }

    private var manualFocusUntil = Date.distantPast

    /// Фокус по касанию. point — доли кадра на портретном экране.
    func focus(at point: CGPoint) {
        queue.async {
            self.manualFocusUntil = Date().addingTimeInterval(5)
            self.stable = 0
            self.apply(focus: point)
        }
    }

    private func apply(focus point: CGPoint) {
        guard let device = (session.inputs.first as? AVCaptureDeviceInput)?.device,
              (try? device.lockForConfiguration()) != nil else { return }
        // координаты камеры повёрнуты на 90° относительно портретного экрана
        let target = CGPoint(x: point.y, y: 1 - point.x)
        if device.isFocusPointOfInterestSupported && device.isFocusModeSupported(.continuousAutoFocus) {
            device.focusPointOfInterest = target
            device.focusMode = .continuousAutoFocus
        }
        if device.isExposurePointOfInterestSupported && device.isExposureModeSupported(.continuousAutoExposure) {
            device.exposurePointOfInterest = target
            device.exposureMode = .continuousAutoExposure
        }
        device.unlockForConfiguration()
    }

    // фокус чуть дальше середины листа, чтобы дальние строки не мылились
    private func focus(on quad: [CGPoint]) {
        guard Date() > manualFocusUntil else { return }
        let x = quad.map { $0.x }.reduce(0, +) / 4
        let top = (quad[0].y + quad[1].y) / 2, bottom = (quad[2].y + quad[3].y) / 2
        apply(focus: CGPoint(x: x, y: top + (bottom - top) * 0.4))
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let image = photo.fileDataRepresentation().flatMap { UIImage(data: $0) }
        queue.async { self.busy = false }
        if let image {
            DispatchQueue.main.async { self.onPhoto?(image) }
        }
    }
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
}

struct Preview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        if let layer = v.layer as? AVCaptureVideoPreviewLayer {
            layer.session = session
            layer.videoGravity = .resizeAspect
        }
        return v
    }
    func updateUIView(_ v: PreviewView, context: Context) {}
}

struct Quad: Shape {
    let points: [CGPoint]
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addLines(points.map { CGPoint(x: $0.x * rect.width, y: $0.y * rect.height) })
        p.closeSubpath()
        return p
    }
}

// Черновик: каждая принятая страница сразу пишется на диск и переживает вылет
let draftDir = docs.appendingPathComponent("draft", isDirectory: true)

func draftPages() -> [URL] {
    let all = (try? FileManager.default.contentsOfDirectory(at: draftDir, includingPropertiesForKeys: nil)) ?? []
    return all.filter { $0.pathExtension == "jpg" }
        .sorted { fileDate($0, .creationDateKey) < fileDate($1, .creationDateKey) }
}

func clearDraft() { try? FileManager.default.removeItem(at: draftDir) }

struct ScanFlow: View {
    let saved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @StateObject private var camera = CameraModel()
    @State private var pages: [URL] = draftPages()
    @State private var current: Page?
    @State private var picked: PhotosPickerItem?
    @State private var failed = false
    @State private var confirmExit = false
    @State private var busy = false
    @State private var status = "Обрабатываю…"
    @AppStorage("textLayer") private var textLayer = false
    @AppStorage("book") private var book = false

    private var zoomBinding: Binding<CGFloat> {
        Binding(
            get: { camera.zoom },
            set: { camera.setZoom($0) }
        )
    }

    private func pageBinding(fallback page: Page) -> Binding<Page> {
        Binding(
            get: { current ?? page },
            set: { current = $0 }
        )
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let page = current {
                Editor(page: pageBinding(fallback: page),
                       count: pages.count + 1,
                       retake: { current = nil; camera.start() },
                       next: { Task { if await keep() { camera.start() } } },
                       save: { Task { if await keep() { await savePDF() } } },
                       close: { confirmExit = true })
            } else {
                cameraScreen
            }
        }
        .disabled(busy)
        .overlay {
            if busy {
                ProgressView(status)
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .onAppear {
            camera.onPhoto = { image in process(image) }
            camera.start()
        }
        .onDisappear { camera.stop() }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    process(image)
                }
                picked = nil
            }
        }
        .alert("Не получилось сохранить PDF", isPresented: $failed) {
            Button("ОК") { if current == nil { camera.start() } }
        }
        .confirmationDialog("Выйти без сохранения?", isPresented: $confirmExit, titleVisibility: .visible) {
            Button("Выйти, черновик оставить") { dismiss() }
            Button("Удалить черновик", role: .destructive) {
                clearDraft()
                dismiss()
            }
        }
    }

    var cameraScreen: some View {
        VStack {
            HStack {
                Button { if pages.isEmpty { dismiss() } else { confirmExit = true } } label: { Image(systemName: "xmark") }
                Spacer()
                Button(camera.auto ? "Авто" : "Вручную") { camera.auto.toggle() }
                Spacer()
                Menu {
                    Picker("Вспышка", selection: $camera.flash) {
                        Text("Выключена").tag(0)
                        Text("Включена").tag(1)
                        Text("Авто").tag(2)
                    }
                } label: {
                    Image(systemName: ["bolt.slash", "bolt.fill", "bolt.badge.a"][min(max(camera.flash, 0), 2)])
                        .frame(width: 44, height: 44)
                }
            }
            .font(.title3)
            .padding()
            Spacer()
            Preview(session: camera.session)
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay { Image(systemName: "plus").foregroundStyle(.white.opacity(0.7)) }
                .overlay {
                    GeometryReader { geo in
                        Color.clear
                            .contentShape(Rectangle())
                            .gesture(SpatialTapGesture().onEnded { tap in
                                camera.focus(at: CGPoint(x: tap.location.x / max(1, geo.size.width),
                                                         y: tap.location.y / max(1, geo.size.height)))
                            })
                    }
                }
                .overlay {
                    if let q = camera.quad {
                        // рамка не должна перехватывать касания для фокуса
                        Quad(points: q).fill(Color.mint.opacity(0.2)).allowsHitTesting(false)
                        Quad(points: q).stroke(Color.mint, lineWidth: 3).allowsHitTesting(false)
                    }
                }
            if camera.denied { Text("Разреши камеру в Настройках айфона") }
            Picker("Зум", selection: zoomBinding) {
                Text("1×").tag(CGFloat(1))
                Text("2×").tag(CGFloat(2))
                Text("3×").tag(CGFloat(3))
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 100)
            Toggle("Выделяемый текст в PDF (медленнее)", isOn: $textLayer)
                .font(.footnote)
                .padding(.horizontal, 40)
            Picker("Режим", selection: $book) {
                Text("Документ").tag(false)
                Text("Книга").tag(true)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 60)
            Spacer()
            HStack {
                PhotosPicker(selection: $picked, matching: .images) { Image(systemName: "photo").font(.title) }
                Spacer()
                Button { camera.shoot() } label: {
                    Circle().stroke(.white, lineWidth: 4).frame(width: 72, height: 72)
                }
                Spacer()
                if pages.isEmpty {
                    Color.clear.frame(width: 60, height: 44)
                } else {
                    Button("PDF (\(pages.count))") { Task { await savePDF() } }.frame(width: 60)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom)
        }
    }

    func process(_ image: UIImage) {
        guard !busy, current == nil else { return }
        busy = true
        camera.stop()
        Task { @MainActor in
            current = await runInBackground { Page(image) }
            busy = false
        }
    }

    @MainActor
    func keep() async -> Bool {
        guard let page = current else { return true }
        guard !busy else { return false }
        busy = true
        defer { busy = false }
        let url = draftDir.appendingPathComponent("\(UUID().uuidString).jpg")
        let ok = await runInBackground { () -> Bool in
            defer { ciContext.clearCaches() }
            try? FileManager.default.createDirectory(at: draftDir, withIntermediateDirectories: true)
            guard let data = page.render().jpegData(compressionQuality: 0.95) else { return false }
            return (try? data.write(to: url, options: .atomic)) != nil
        }
        if ok {
            pages.append(url)
            current = nil
        } else {
            failed = true
        }
        return ok
    }

    @MainActor
    func savePDF() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let sources = pages
        let destination = freeURL("Скан \(stamp())")
        let total = sources.count
        status = "Сохраняю…"
        UIApplication.shared.isIdleTimerDisabled = true // экран не гаснет посреди сохранения
        defer {
            UIApplication.shared.isIdleTimerDisabled = false
            status = "Обрабатываю…"
        }
        let report: (Int) -> Void = { page in
            DispatchQueue.main.async {
                if busy { status = "Страница \(page) из \(total)" }
            }
        }
        let count = await runInBackground {
            (try? PDFFileBuilder.write(imageURLs: sources, to: destination, progress: report)) ?? 0
        }
        guard count == sources.count, count > 0 else {
            try? FileManager.default.removeItem(at: destination)
            failed = true
            return
        }
        clearDraft()
        saved()
        dismiss()
    }
}

struct Editor: View {
    @Binding var page: Page
    let count: Int
    let retake: () -> Void
    let next: () -> Void
    let save: () -> Void
    let close: () -> Void
    var existing = false
    @State private var cropping = true
    @State private var result: UIImage?
    @State private var version = 0
    @State private var dragStart: [CGPoint]?

    private var curvedBinding: Binding<Bool> {
        Binding(
            get: { page.curved },
            set: { isCurved in
                page.curved = isCurved
                if !isCurved {
                    page.bends = [CGPoint](repeating: .zero, count: 4)
                }
            }
        )
    }

    var body: some View {
        VStack {
            HStack {
                Button(action: close) { Image(systemName: "house") }
                Spacer()
                Text("Страница \(count)")
                Spacer()
                Menu(page.filter.title) {
                    ForEach(ScanFilter.allCases, id: \.self) { option in
                        Button(option.title) {
                            page.filter = option
                            if !existing { UserDefaults.standard.set(option.rawValue, forKey: "filter") }
                            cropping = false
                            refresh()
                        }
                    }
                }
            }
            .padding()
            Spacer()
            if cropping {
                Image(uiImage: page.image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .overlay { handles }
                    .padding(20)
            } else if let result {
                Image(uiImage: result).resizable().aspectRatio(contentMode: .fit).padding(20)
            } else {
                ProgressView()
            }
            Spacer()
            HStack {
                if !existing { tool("Переснять", "camera", retake) }
                tool(cropping ? "Готово" : "Обрезать", cropping ? "checkmark" : "crop") {
                    cropping.toggle()
                    refresh()
                }
                tool("Повернуть", "rotate.right") {
                    page.turns += 1
                    cropping = false
                    refresh()
                }
            }
            if cropping {
                Picker("Стороны", selection: curvedBinding) {
                    Text("Прямые").tag(false)
                    Text("Дуга (книга)").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 60)
            }
            if cropping && page.bends.contains(where: { $0 != .zero }) {
                Button("Убрать изгиб рамки") { page.bends = [CGPoint](repeating: .zero, count: 4) }
            }
            HStack {
                Button(existing ? "Отмена" : "Продолжить", action: existing ? close : next).buttonStyle(.bordered)
                Spacer()
                Button(existing ? "Применить" : "Сохранить PDF", action: save).buttonStyle(.borderedProminent).foregroundStyle(.black)
            }
            .controlSize(.large)
            .padding()
        }
    }

    var handles: some View {
        GeometryReader { geo in
            ZStack {
                Path { path in
                    for e in 0..<4 {
                        for n in 0...30 {
                            let p = page.edge(e, CGFloat(n) / 30)
                            let q = CGPoint(x: p.x * geo.size.width, y: p.y * geo.size.height)
                            if n == 0 { path.move(to: q) } else { path.addLine(to: q) }
                        }
                    }
                }
                .stroke(Color.mint, lineWidth: 2)
                ForEach(0..<4, id: \.self) { e in
                    Capsule()
                        .fill(Color.white.opacity(0.7))
                        .frame(width: e % 2 == 0 ? 36 : 14, height: e % 2 == 0 ? 14 : 36)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .position(x: page.edge(e, 0.5).x * geo.size.width, y: page.edge(e, 0.5).y * geo.size.height)
                        .gesture(DragGesture(coordinateSpace: .named("crop"))
                            .onChanged { v in
                                if page.curved {
                                    bendEdge(e, to: v.location, in: geo.size)
                                } else {
                                    moveEdge(e, by: v.translation, in: geo.size)
                                }
                            }
                            .onEnded { _ in dragStart = nil })
                }
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(Color.mint.opacity(0.6))
                        .frame(width: 34, height: 34)
                        .position(x: page.quad[i].x * geo.size.width, y: page.quad[i].y * geo.size.height)
                        .gesture(DragGesture(coordinateSpace: .named("crop")).onChanged { v in
                            page.quad[i] = CGPoint(x: min(1, max(0, v.location.x / geo.size.width)),
                                                   y: min(1, max(0, v.location.y / geo.size.height)))
                        })
                }
            }
            .coordinateSpace(name: "crop")
        }
    }

    /// Режим «Книга»: середина стороны тянется дугой, углы стоят на месте.
    func bendEdge(_ e: Int, to location: CGPoint, in size: CGSize) {
        let a = page.quad[Page.edges[e].0], b = page.quad[Page.edges[e].1]
        let x = min(1, max(0, location.x / max(1, size.width)))
        let y = min(1, max(0, location.y / max(1, size.height)))
        page.bends[e] = CGPoint(x: x - (a.x + b.x) / 2, y: y - (a.y + b.y) / 2)
    }

    /// Двигает всю сторону параллельно самой себе: оба угла сдвигаются по перпендикуляру.
    func moveEdge(_ e: Int, by translation: CGSize, in size: CGSize) {
        if dragStart == nil { dragStart = page.quad }
        guard let start = dragStart, size.width > 0, size.height > 0 else { return }
        let i = Page.edges[e].0, j = Page.edges[e].1
        let dx = (start[j].x - start[i].x) * size.width
        let dy = (start[j].y - start[i].y) * size.height
        let length = max(1, hypot(dx, dy))
        let nx = -dy / length, ny = dx / length
        let distance = translation.width * nx + translation.height * ny
        let step = CGPoint(x: nx / size.width, y: ny / size.height)
        // ограничиваем сдвиг так, чтобы оба угла остались на фото и линия не перекосилась
        var low = -CGFloat.greatestFiniteMagnitude, high = CGFloat.greatestFiniteMagnitude
        for p in [start[i], start[j]] {
            for (value, delta) in [(p.x, step.x), (p.y, step.y)] where abs(delta) > 0.000001 {
                let first = -value / delta, second = (1 - value) / delta
                low = max(low, min(first, second))
                high = min(high, max(first, second))
            }
        }
        let d = min(high, max(low, distance))
        for k in [i, j] {
            page.quad[k] = CGPoint(x: start[k].x + step.x * d, y: start[k].y + step.y * d)
        }
    }

    func tool(_ title: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title2)
                Text(title).font(.caption)
            }
            .frame(maxWidth: .infinity)
        }
    }

    func refresh() {
        version += 1
        result = nil
        guard !cropping else { return }
        let wanted = version, snapshot = page
        Task { @MainActor in
            let image = await runInBackground { snapshot.render() }
            if wanted == version { result = image }
        }
    }
}

struct HomeView: View {
    @State private var files: [URL] = []
    @State private var scanning = false
    @State private var opened: URL?
    @State private var renaming: URL?
    @State private var name = ""
    @State private var query = ""
    @State private var imported: [PhotosPickerItem] = []
    @State private var working = false
    @State private var importFailed = false
    @State private var showMergePicker = false
    @State private var mergeQueue: MergeQueue?
    @State private var merging = false
    @State private var mergeFailed = false
    @State private var deleting: URL?
    @State private var selecting = false
    @State private var selected: Set<URL> = []
    @State private var deletingSelected = false
    @State private var fileError: String?

    @State private var texts: [URL: String] = [:]
    @State private var indexing = false
    @AppStorage("lock") private var lock = false

    private var deleteAlertBinding: Binding<Bool> {
        Binding(
            get: { deleting != nil },
            set: { isPresented in
                if !isPresented { deleting = nil }
            }
        )
    }

    private var fileErrorAlertBinding: Binding<Bool> {
        Binding(
            get: { fileError != nil },
            set: { isPresented in
                if !isPresented { fileError = nil }
            }
        )
    }

    private var renameAlertBinding: Binding<Bool> {
        Binding(
            get: { renaming != nil },
            set: { isPresented in
                if !isPresented { renaming = nil }
            }
        )
    }

    var shown: [URL] {
        files.filter {
            query.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(query)
                || (texts[$0]?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    /// Читает текст документов, пока открыт поиск. Результат кэшируется на диске.
    @MainActor
    func buildIndex() async {
        guard query.count >= 2 else {
            indexing = false
            return
        }
        indexing = true
        for url in files {
            if Task.isCancelled { return }
            let text = await runInBackground { indexedText(url) }
            if Task.isCancelled { return }
            texts[url] = text
        }
        indexing = false
    }

    var body: some View {
        NavigationStack {
            homeContent
        }
    }

    @ViewBuilder
    private var homeContent: some View {
        homeList
            .navigationTitle("ScanPro")
            .toolbar { homeToolbar }
            .overlay { homeOverlay }
            .sheet(item: $mergeQueue) { queue in
                MergeOrder(urls: queue.urls, merge: mergePDFs)
            }
            .fileImporter(isPresented: $showMergePicker,
                          allowedContentTypes: [.pdf],
                          allowsMultipleSelection: true,
                          onCompletion: handleMergeImport)
            .onChange(of: imported, perform: importedChanged)
            .alert("Часть фото не получилось обработать", isPresented: $importFailed) {}
            .alert("Не удалось объединить PDF", isPresented: $mergeFailed) {
                Button("ОК", role: .cancel) {}
            } message: {
                Text("Выбери минимум два PDF-файла. Если ошибка повторится, проверь, что файлы не повреждены и доступны для чтения.")
            }
            .confirmationDialog("Удалить документ?",
                                isPresented: deleteAlertBinding,
                                titleVisibility: .visible,
                                presenting: deleting) { url in
                Button("Удалить", role: .destructive) {
                    do { try FileManager.default.removeItem(at: url) }
                    catch { fileError = "Не удалось удалить файл." }
                    reload()
                }
            } message: { url in
                Text(url.lastPathComponent)
            }
            .alert("ScanPro", isPresented: fileErrorAlertBinding) {
                Button("ОК", role: .cancel) {}
            } message: {
                Text(fileError ?? "")
            }
            .searchable(text: $query, prompt: "Название или текст внутри")
            .task(id: query.count >= 2) { await buildIndex() }
            .safeAreaInset(edge: .bottom) { bottomBar }
            .confirmationDialog("Удалить выбранные файлы (\(selected.count))?",
                                isPresented: $deletingSelected, titleVisibility: .visible) {
                Button("Удалить", role: .destructive) { deleteSelected() }
            }
            .navigationDestination(item: $opened) { url in DocumentView(url: url) }
            .fullScreenCover(isPresented: $scanning) { ScanFlow(saved: reload) }
            .alert("Переименовать", isPresented: renameAlertBinding) {
                TextField("Название", text: $name)
                Button("Сохранить") { rename() }
                Button("Отмена", role: .cancel) {}
            }
            .onAppear(perform: reload)
            .onChange(of: opened, perform: openedChanged)
    }

    private func openedChanged(_ value: URL?) {
        guard value == nil else { return }
        reload()
    }

    private func importedChanged(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        importPhotos(items)
    }

    private func handleMergeImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard urls.count >= 2 else {
                mergeFailed = true
                return
            }
            mergeQueue = MergeQueue(urls: urls)
        case .failure:
            mergeFailed = true
        }
    }

    @ViewBuilder
    private var homeList: some View {
        List {
            if indexing { ProgressView("Читаю документы…") }
            ForEach(shown, id: \.self) { url in
                row(url)
            }
        }
    }

    @ToolbarContentBuilder
    private var homeToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(selecting ? "Готово" : "Выбрать") {
                selecting.toggle()
                selected = []
            }
            .disabled(working || merging)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { toggleLock() } label: {
                Label(lock ? "Выключить замок" : "Включить замок", systemImage: lock ? "lock.fill" : "lock.open")
            }
            Button {
                showMergePicker = true
            } label: {
                Label("Объединить PDF", systemImage: "doc.on.doc")
            }
            .disabled(working || merging)
            PhotosPicker(selection: $imported, selectionBehavior: .ordered, matching: .images) {
                Label("Из фото", systemImage: "photo.on.rectangle")
            }
            .disabled(working)
        }
    }

    @ViewBuilder
    private var homeOverlay: some View {
        if merging {
            ProgressView("Объединяю PDF…")
        } else if working {
            ProgressView("Обрабатываю…")
        }
    }

    func importPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        working = true
        Task { @MainActor in
            let batchDir = FileManager.default.temporaryDirectory.appendingPathComponent("import-\(UUID().uuidString)", isDirectory: true)
            var imageURLs: [URL] = []
            var failedCount = 0
            do {
                try FileManager.default.createDirectory(at: batchDir, withIntermediateDirectories: true)
                for (index, item) in items.enumerated() {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        let target = batchDir.appendingPathComponent(String(format: "%06d.jpg", index))
                        let ok = await runInBackground { () -> Bool in
                            guard let jpeg = Page(image).render().jpegData(compressionQuality: 0.95) else { return false }
                            return (try? jpeg.write(to: target, options: .atomic)) != nil
                        }
                        if ok { imageURLs.append(target) } else { failedCount += 1 }
                    } else { failedCount += 1 }
                    ciContext.clearCaches()
                }

                let destination = freeURL("Скан \(stamp())")
                let sources = imageURLs
                let written = try await runInBackground { Result { try PDFFileBuilder.write(imageURLs: sources, to: destination) } }
                    .get()
                importFailed = written == 0 || failedCount > 0 || written != items.count
                try? FileManager.default.removeItem(at: batchDir)
                imported = []
                working = false
                reload()
                if written > 0 { opened = destination }
            } catch {
                try? FileManager.default.removeItem(at: batchDir)
                importFailed = true
                imported = []
                working = false
            }
        }
    }

    func mergePDFs(_ urls: [URL]) {
        guard urls.count >= 2, !merging else { return }
        merging = true

        let destination = freeURL("Объединённый PDF \(stamp())")

        DispatchQueue.global(qos: .userInitiated).async {
            let success = PDFDocumentStore.merge(urls, to: destination)
            DispatchQueue.main.async {
                merging = false
                if success {
                    reload()
                    opened = destination
                } else {
                    mergeFailed = true
                }
            }
        }
    }

    func toggleLock() {
        // без этой строки в Info.plist обращение к Face ID роняет приложение
        guard Bundle.main.object(forInfoDictionaryKey: "NSFaceIDUsageDescription") != nil else {
            fileError = "Добавь в Info.plist ключ NSFaceIDUsageDescription, тогда замок заработает."
            return
        }
        Task { @MainActor in
            if await authenticate() { lock.toggle() }
        }
    }

    @ViewBuilder
    var bottomBar: some View {
        if selecting {
            HStack {
                ShareLink(items: files.filter { selected.contains($0) }) {
                    Label("Отправить", systemImage: "square.and.arrow.up")
                }
                .disabled(selected.isEmpty)
                Spacer()
                Button(selected.isSuperset(of: shown) ? "Снять всё" : "Выбрать всё") {
                    selected = selected.isSuperset(of: shown) ? [] : Set(shown)
                }
                Spacer()
                Button(role: .destructive) { deletingSelected = true } label: {
                    Label("Удалить (\(selected.count))", systemImage: "trash")
                }
                .disabled(selected.isEmpty)
            }
            .padding()
            .background(.bar)
        } else {
            Button { scanning = true } label: {
                Image(systemName: "camera.fill").font(.title).foregroundStyle(.black)
                    .frame(width: 72, height: 72).background(Circle().fill(.mint))
            }
            .padding(.bottom, 8)
        }
    }

    func deleteSelected() {
        var failures = 0
        for url in selected {
            do { try FileManager.default.removeItem(at: url) }
            catch { failures += 1 }
        }
        selected = []
        selecting = false
        reload()
        if failures > 0 { fileError = "Не удалось удалить файлов: \(failures)" }
    }

    func toggle(_ url: URL) {
        if selected.contains(url) {
            selected.remove(url)
        } else {
            selected.insert(url)
        }
    }

    func compress(_ url: URL) {
        guard !working else { return }
        working = true
        let destination = freeURL(url.deletingPathExtension().lastPathComponent + " (сжатый)")
        Task { @MainActor in
            let result = await runInBackground { compressPDF(url, to: destination) }
            working = false
            reload()
            fileError = result
        }
    }

    func row(_ url: URL) -> some View {
        HStack(spacing: 12) {
            if selecting {
                Image(systemName: selected.contains(url) ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(.tint)
            }
            Thumbnail(url: url)
            Text(url.deletingPathExtension().lastPathComponent)
            Spacer()
            Menu {
                Button { opened = url } label: { Label("Открыть", systemImage: "doc.text") }
                Button { compress(url) } label: { Label("Сжатая копия", systemImage: "arrow.down.doc") }
                ShareLink(item: url) { Label("Поделиться", systemImage: "square.and.arrow.up") }
                Button {
                    name = url.deletingPathExtension().lastPathComponent
                    renaming = url
                } label: { Label("Переименовать", systemImage: "pencil") }
                Button(role: .destructive) { deleting = url } label: { Label("Удалить", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44)
            }
            .opacity(selecting ? 0 : 1)
            .disabled(selecting)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if selecting {
                toggle(url)
            } else {
                opened = url
            }
        }
    }

    func rename() {
        let clean = name.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        defer { reload() }
        guard let url = renaming, !clean.isEmpty, clean != url.deletingPathExtension().lastPathComponent else { return }
        guard !clean.hasPrefix(".") else {
            fileError = "Название не может начинаться с точки."
            return
        }
        do {
            try FileManager.default.moveItem(at: url, to: docs.appendingPathComponent(clean + ".pdf"))
        } catch {
            fileError = "Не получилось переименовать. Возможно, такое название уже занято."
        }
    }

    func reload() {
        let all = (try? FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: [.contentModificationDateKey],
                                                               options: .skipsHiddenFiles)) ?? []
        files = all.filter { $0.pathExtension.lowercased() == "pdf" }
            .sorted { fileDate($0, .contentModificationDateKey) > fileDate($1, .contentModificationDateKey) }
    }
}

let thumbnails = NSCache<NSString, UIImage>()

struct Thumbnail: View {
    let url: URL
    @State private var image: UIImage?

    var key: String { "\(url.path)|\(fileDate(url, .contentModificationDateKey).timeIntervalSince1970)" }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "doc").foregroundStyle(.secondary)
            }
        }
        .frame(width: 60, height: 80)
        .task(id: key) {
            let cacheKey = key as NSString
            if let cached = thumbnails.object(forKey: cacheKey) {
                image = cached
                return
            }
            let source = url
            let made = await runInBackground {
                PDFDocument(url: source)?.page(at: 0)?.thumbnail(of: CGSize(width: 180, height: 240), for: .mediaBox)
            }
            if let made { thumbnails.setObject(made, forKey: cacheKey) }
            image = made
        }
    }
}

/// Сохраняет изменения через временный файл: исходный PDF не перезаписывается,
/// пока новая версия полностью не записана.
enum PDFDocumentStore {
    static func writeAtomically(_ document: PDFDocument, to destination: URL) -> Bool {
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".scanpro-edit-\(UUID().uuidString).pdf")
        guard document.write(to: temporary) else {
            try? FileManager.default.removeItem(at: temporary)
            return false
        }

        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
            } else {
                try FileManager.default.moveItem(at: temporary, to: destination)
            }
            return true
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            return false
        }
    }

    static func exportPage(_ page: PDFPage, to destination: URL) -> Bool {
        let singlePage = PDFDocument()
        guard let data = page.dataRepresentation,
              let source = PDFDocument(data: data),
              let copy = source.page(at: 0) else { return false }
        singlePage.insert(copy, at: 0)
        return writeAtomically(singlePage, to: destination)
    }

    /// Объединяет PDF в указанном порядке, сохраняя векторный текст и качество страниц.
    static func merge(_ urls: [URL], to destination: URL) -> Bool {
        guard urls.count >= 2 else { return false }
        let merged = PDFDocument()
        var expectedPages = 0
        var holders: [PDFDocument] = [] // источники страниц живут до записи файла

        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }

            guard let source = PDFDocument(url: url), source.pageCount > 0 else {
                return false
            }
            expectedPages += source.pageCount

            for index in 0..<source.pageCount {
                autoreleasepool {
                    guard let sourcePage = source.page(at: index),
                          let data = sourcePage.dataRepresentation,
                          let onePageDocument = PDFDocument(data: data),
                          let copiedPage = onePageDocument.page(at: 0) else {
                        return
                    }
                    holders.append(onePageDocument)
                    merged.insert(copiedPage, at: merged.pageCount)
                }
            }
        }

        guard expectedPages > 0, merged.pageCount == expectedPages else { return false }
        return withExtendedLifetime(holders) { writeAtomically(merged, to: destination) }
    }
}

final class FitPDFView: PDFView {
    private var fitted = CGSize.zero

    override func layoutSubviews() {
        super.layoutSubviews()
        if document != nil && bounds.size != fitted && bounds.width > 0 {
            fitted = bounds.size
            fit()
        }
    }

    func fit() {
        let best = scaleFactorForSizeToFit
        if best <= 0 { return }
        minScaleFactor = best * 0.5
        maxScaleFactor = best * 8
        scaleFactor = best
    }
}

final class PDFHolder {
    let view = FitPDFView()
}

struct PDFScreen: UIViewRepresentable {
    let holder: PDFHolder
    func makeUIView(context: Context) -> PDFView {
        return holder.view
    }
    func updateUIView(_ v: PDFView, context: Context) {}
}

struct DocumentView: View {
    let url: URL
    @State private var holder = PDFHolder()
    @State private var picked: [PhotosPickerItem] = []
    @State private var failed = false
    @State private var notice: String?
    @State private var holders: [PDFDocument] = []
    @State private var working = false
    @State private var signing = false
    @State private var editing: EditTarget?
    @State private var sidebar = false
    @State private var pageList: [PDFPage] = []
    @State private var recognized: RecognizedText?
    @State private var renamePrompt = false
    @State private var documentName: String
    @State private var pendingDelete: PDFPage?
    @State private var deleteConfirmation = false
    @State private var editMode: EditMode = .inactive
    @Environment(\.dismiss) private var dismiss

    init(url: URL) {
        self.url = url
        _documentName = State(initialValue: url.deletingPathExtension().lastPathComponent)
    }

    private var noticeAlertBinding: Binding<Bool> {
        Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })
    }
    private var renameBinding: Binding<Bool> {
        Binding(get: { renamePrompt }, set: { renamePrompt = $0 })
    }
    private var deleteBinding: Binding<Bool> {
        Binding(get: { deleteConfirmation }, set: { deleteConfirmation = $0 })
    }

    var content: some View {
        ZStack(alignment: .leading) {
            PDFScreen(holder: holder)
            if sidebar {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture { closeSidebar() }
                PageSidebar(pages: pageList,
                            open: { holder.view.go(to: $0); closeSidebar() },
                            reorder: { reorder($0) },
                            editMode: $editMode,
                            delete: { requestDelete($0) },
                            edit: { editPage($0) })
                    .frame(width: 126)
                    .background(Color(.systemBackground))
                    .ignoresSafeArea(edges: .vertical)
                    .transition(.move(edge: .leading))
            } else if pageList.count > 1 {
                Color.clear
                    .frame(width: 24)
                    .contentShape(Rectangle())
                    .overlay(alignment: .leading) {
                        Capsule().fill(Color.mint.opacity(0.75)).frame(width: 4, height: 52)
                    }
                    .gesture(DragGesture(minimumDistance: 8).onEnded { value in
                        if value.translation.width > 24 { openSidebar() }
                    })
            }
        }
        .animation(.easeOut(duration: 0.18), value: sidebar)
    }

    var body: some View {
        content
            .navigationTitle(documentName)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("Домой", systemImage: "house") }
                        .disabled(working)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { renamePrompt = true } label: { Image(systemName: "pencil") }
                        .accessibilityLabel("Переименовать документ")
                    ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                    Button { recognize() } label: { Image(systemName: "text.viewfinder") }
                        .accessibilityLabel("Распознать текст")
                    PhotosPicker(selection: $picked, selectionBehavior: .ordered, matching: .images) {
                        Image(systemName: "plus")
                    }
                }
            }
            .disabled(working)
            .overlay { if working { ProgressView("Обрабатываю…") } }
            .fullScreenCover(item: $editing) { target in
                CropExisting(page: target.edit, number: target.number,
                             apply: { replace(target.source, with: $0) })
            }
            .sheet(isPresented: $signing) { SignaturePad(apply: sign) }
            .sheet(item: $recognized) { TextSheet(text: $0.value) }
            .alert("Переименовать документ", isPresented: renameBinding) {
                TextField("Название", text: $documentName)
                Button("Сохранить", action: renameDocument)
                Button("Отмена", role: .cancel) { documentName = currentFileName }
            }
            .confirmationDialog("Удалить страницу?", isPresented: deleteBinding,
                                titleVisibility: .visible, presenting: pendingDelete) { page in
                Button("Удалить", role: .destructive) { remove(page) }
                Button("Отмена", role: .cancel) { pendingDelete = nil }
            } message: { page in
                Text("Страница \((holder.view.document?.index(for: page) ?? 0) + 1)")
            }
            .onAppear {
                guard holder.view.document == nil else { return }
                holder.view.document = PDFDocument(url: url)
                holder.view.setNeedsLayout()
                refreshPages()
            }
            .onChange(of: picked, perform: addPickedImages)
            .alert("Не получилось сохранить изменения", isPresented: $failed) {}
            .alert("ScanPro", isPresented: noticeAlertBinding) {
                Button("ОК", role: .cancel) { notice = nil }
            } message: { Text(notice ?? "") }
    }

    private var currentFileName: String { url.deletingPathExtension().lastPathComponent }

    func renameDocument() {
        let clean = documentName
            .replacingOccurrences(of: "/", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.hasPrefix(".") else {
            notice = "Введите корректное название документа."
            documentName = currentFileName
            return
        }
        guard clean != currentFileName else { return }
        let destination = url.deletingLastPathComponent().appendingPathComponent(clean).appendingPathExtension("pdf")
        guard !FileManager.default.fileExists(atPath: destination.path) else {
            notice = "Файл с таким названием уже существует."
            documentName = currentFileName
            return
        }
        do {
            try FileManager.default.moveItem(at: url, to: destination)
            notice = "Документ переименован. Чтобы открыть его позже, найдите «\(destination.lastPathComponent)» на главном экране."
        } catch {
            notice = "Не удалось переименовать документ."
            documentName = currentFileName
        }
    }

    func openSidebar() {
        guard pageList.count > 1 else { return }
        editMode = .inactive
        withAnimation(.easeOut(duration: 0.18)) { sidebar = true }
    }

    func closeSidebar() {
        withAnimation(.easeOut(duration: 0.18)) { sidebar = false }
        editMode = .inactive
    }

    func addPickedImages(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        working = true
        Task { @MainActor in
            var missed = 0
            for item in items {
                let data: Data? = try? await item.loadTransferable(type: Data.self)
                guard let data, let image = UIImage(data: data) else { missed += 1; continue }
                let pdf: Data? = await runInBackground {
                    PDFFileBuilder.pageData(Page(image).render())
                }
                guard let pdf, let source = PDFDocument(data: pdf), let page = source.page(at: 0),
                      let doc = holder.view.document else { missed += 1; continue }
                holders.append(source)
                doc.insert(page, at: doc.pageCount)
            }
            picked = []
            save()
            working = false
            if missed > 0 { notice = "Не удалось добавить фотографий: \(missed)" }
        }
    }

    func editPage(_ page: PDFPage) {
        guard let doc = holder.view.document else { return }
        closeSidebar()
        holder.view.go(to: page)
        let box = page.bounds(for: .mediaBox)
        let turned = page.rotation % 180 != 0
        let size = turned ? CGSize(width: box.height, height: box.width) : box.size
        let scale = min(3, 4200 / max(size.width, size.height, 1))
        let rendered = page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .mediaBox)
        editing = EditTarget(source: page, edit: Page(existing: upright(rendered)), number: doc.index(for: page) + 1)
    }

    func rotate(_ page: PDFPage) {
        page.rotation = (page.rotation + 90) % 360
        save()
        holder.view.go(to: page)
        holder.view.fit()
    }

    func reorder(_ pages: [PDFPage]) {
        guard let doc = holder.view.document, !pages.isEmpty, pages.count == doc.pageCount else { return }
        let visiblePage = doc.currentPage
        let visiblePageID = visiblePage.map(ObjectIdentifier.init)
        while doc.pageCount > 0 { doc.removePage(at: doc.pageCount - 1) }
        for page in pages { doc.insert(page, at: doc.pageCount) }
        save()
        if let visiblePageID, let currentPage = pages.first(where: { ObjectIdentifier($0) == visiblePageID }) {
            holder.view.go(to: currentPage)
        } else if let first = pages.first {
            holder.view.go(to: first)
        }
    }

    func requestDelete(_ page: PDFPage) {
        pendingDelete = page
        deleteConfirmation = true
    }

    func remove(_ page: PDFPage) {
        defer { pendingDelete = nil }
        guard let doc = holder.view.document, doc.index(for: page) != NSNotFound else { return }
        guard doc.pageCount > 1 else {
            notice = "В документе осталась одна страница. Удалить её нельзя, чтобы не оставить пустой PDF."
            return
        }
        let oldIndex = doc.index(for: page)
        doc.removePage(at: oldIndex)
        save()
        if let next = doc.page(at: min(oldIndex, doc.pageCount - 1)) { holder.view.go(to: next) }
    }

    /// Впечатывает подпись внизу текущей страницы. Текст страницы остаётся текстом.
    func sign(_ signature: UIImage, _ position: CGFloat) {
        guard let doc = holder.view.document, let page = holder.view.currentPage else { return }
        let box = page.bounds(for: .mediaBox)
        let turned = page.rotation % 180 != 0
        let bounds = CGRect(origin: .zero, size: turned ? CGSize(width: box.height, height: box.width) : box.size)
        let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            context.beginPage()
            let cg = context.cgContext
            cg.saveGState()
            cg.translateBy(x: 0, y: bounds.height)
            cg.scaleBy(x: 1, y: -1)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
            let width = bounds.width * 0.3
            let height = width * signature.size.height / max(1, signature.size.width)
            let margin = bounds.width * 0.07
            signature.draw(in: CGRect(x: margin + (bounds.width - width - margin * 2) * position,
                                      y: bounds.height - height - margin, width: width, height: height))
        }
        guard let source = PDFDocument(data: data), let signed = source.page(at: 0) else { failed = true; return }
        holders.append(source)
        let index = doc.index(for: page)
        doc.removePage(at: index)
        doc.insert(signed, at: index)
        save()
        holder.view.go(to: signed)
    }

    func refreshPages() {
        guard let doc = holder.view.document else { return }
        pageList = (0..<doc.pageCount).compactMap { doc.page(at: $0) }
    }

    func replace(_ old: PDFPage, with edit: Page) {
        working = true
        Task { @MainActor in
            defer { working = false }
            let pdf: Data? = await runInBackground { PDFFileBuilder.pageData(edit.render()) }
            guard let pdf, let source = PDFDocument(data: pdf), let page = source.page(at: 0),
                  let doc = holder.view.document else { failed = true; return }
            let index = doc.index(for: old)
            guard index != NSNotFound else { failed = true; return }
            holders.append(source)
            doc.removePage(at: index)
            doc.insert(page, at: index)
            save()
            holder.view.go(to: page)
        }
    }

    func recognize() {
        guard let doc = holder.view.document else { return }
        let pages = (0..<doc.pageCount).compactMap { doc.page(at: $0) }
        working = true
        Task { @MainActor in
            var parts: [String] = []
            var errors = 0
            for page in pages {
                let image = page.thumbnail(of: CGSize(width: 2000, height: 2800), for: .mediaBox)
                if let text = await runInBackground({ readText(image) }) {
                    if !text.isEmpty { parts.append(text) }
                } else { errors += 1 }
            }
            working = false
            if !parts.isEmpty {
                var result = parts.joined(separator: "\n\n")
                if errors > 0 { result = "⚠️ Не распознано страниц: \(errors)\n\n" + result }
                recognized = RecognizedText(value: result)
            } else {
                notice = errors > 0 ? "Не получилось распознать текст." : "Текст на страницах не найден."
            }
        }
    }

    func duplicate() {
        guard let doc = holder.view.document, let page = holder.view.currentPage,
              let data = page.dataRepresentation, let copyDocument = PDFDocument(data: data),
              let copy = copyDocument.page(at: 0) else { return }
        let index = doc.index(for: page)
        holders.append(copyDocument)
        doc.insert(copy, at: index + 1)
        save()
        if let inserted = doc.page(at: index + 1) { holder.view.go(to: inserted) }
    }

    func exportCurrentPage() {
        guard let doc = holder.view.document, let page = holder.view.currentPage else { return }
        let index = doc.index(for: page) + 1
        let destination = freeURL("\(currentFileName) — страница \(index)")
        guard PDFDocumentStore.exportPage(page, to: destination) else { failed = true; return }
        notice = "Страница сохранена отдельным PDF: \n\(destination.lastPathComponent)"
    }

    func save() {
        holder.view.layoutDocumentView()
        guard let document = holder.view.document else { return }
        refreshPages()
        if !PDFDocumentStore.writeAtomically(document, to: url) { failed = true }
    }
}

/// nil — ошибка распознавания, пустая строка — текста нет.
func readText(_ image: UIImage) -> String? {
    guard let cgImage = image.cgImage else { return nil }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["ru-RU", "en-US"]
    request.usesLanguageCorrection = true
    do {
        try VNImageRequestHandler(cgImage: cgImage).perform([request])
    } catch {
        return nil
    }
    return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
}

struct RecognizedText: Identifiable {
    let id = UUID()
    let value: String
}

struct TextSheet: View {
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .navigationTitle("Текст")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Закрыть") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button { UIPasteboard.general.string = text } label: { Image(systemName: "doc.on.doc") }
                }
                ToolbarItem(placement: .primaryAction) { ShareLink(item: text) }
            }
        }
    }
}

struct PageItem: Identifiable {
    let id = UUID()
    let page: PDFPage
    let image: UIImage
}

/// Перетаскивание страниц за ручку справа. Изменения применяются по кнопке «Готово».
struct PageOrganizer: View {
    let document: PDFDocument
    let apply: ([PDFPage]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var items: [PageItem] = []
    @State private var changed = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(items) { item in
                    HStack {
                        Image(uiImage: item.image).resizable().aspectRatio(contentMode: .fit).frame(width: 60, height: 80)
                        Text("Стр. \(document.index(for: item.page) + 1)")
                    }
                }
                .onMove { from, to in
                    items.move(fromOffsets: from, toOffset: to)
                    changed = true
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Порядок страниц")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        if changed { apply(items.map { $0.page }) }
                        dismiss()
                    }
                }
            }
            .onAppear {
                guard items.isEmpty else { return }
                items = (0..<document.pageCount).compactMap { document.page(at: $0) }.map {
                    PageItem(page: $0, image: $0.thumbnail(of: CGSize(width: 120, height: 160), for: .mediaBox))
                }
            }
        }
    }
}

/// Текст документа для поиска: готовый текстовый слой или OCR для сканов.
func indexedText(_ url: URL) -> String {
    let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    let version = Int(fileDate(url, .contentModificationDateKey).timeIntervalSince1970)
    let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
    let name = url.deletingPathExtension().lastPathComponent
    let cache = caches.appendingPathComponent("\(name.prefix(60))-\(version)-\(size).txt")
    if let saved = try? String(contentsOf: cache, encoding: .utf8) { return saved }
    guard let document = PDFDocument(url: url) else { return "" }
    var parts: [String] = []
    var complete = true
    for index in 0..<document.pageCount {
        autoreleasepool {
            guard let page = document.page(at: index) else { return }
            if let text = page.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                parts.append(text)
            } else if let text = readText(page.thumbnail(of: CGSize(width: 2000, height: 2800), for: .mediaBox)) {
                parts.append(text)
            } else {
                complete = false
            }
        }
    }
    let result = parts.joined(separator: "\n")
    if complete { try? result.write(to: cache, atomically: true, encoding: .utf8) }
    return result
}

/// Пересобирает страницы в JPEG (~144 dpi). Возвращает сообщение для пользователя.
func compressPDF(_ url: URL, to destination: URL) -> String {
    let failure = "Не получилось сжать PDF."
    guard let document = PDFDocument(url: url), !document.isLocked, document.pageCount > 0 else { return failure }
    var written = 0
    let renderer = UIGraphicsPDFRenderer(bounds: PDFFileBuilder.pageRect)
    do {
        try renderer.writePDF(to: destination) { context in
            for index in 0..<document.pageCount {
                autoreleasepool {
                    guard let page = document.page(at: index) else { return }
                    let box = page.bounds(for: .mediaBox)
                    let turned = page.rotation % 180 != 0
                    let size = turned ? CGSize(width: box.height, height: box.width) : box.size
                    let scale = 1684 / max(size.width, size.height, 1)
                    let image = page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .mediaBox)
                    guard let jpeg = image.jpegData(compressionQuality: 0.55),
                          let cgImage = UIImage(data: jpeg)?.cgImage else { return }
                    PDFFileBuilder.draw(cgImage, in: context)
                    written += 1
                }
            }
        }
    } catch {
        try? FileManager.default.removeItem(at: destination)
        return failure
    }
    func bytes(_ file: URL) -> Int { (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0 }
    let before = bytes(url), after = bytes(destination)
    guard written == document.pageCount, after > 0, after < before else {
        try? FileManager.default.removeItem(at: destination)
        return written == document.pageCount ? "Файл уже компактный, копия не нужна." : failure
    }
    let format = { (n: Int) in ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file) }
    return "Готово: было \(format(before)), стало \(format(after)). Оригинал на месте."
}

@MainActor
func authenticate() async -> Bool {
    let context = LAContext()
    return (try? await context.evaluatePolicy(.deviceOwnerAuthentication,
                                              localizedReason: "Доступ к твоим документам")) ?? false
}

/// Замок: при уходе в фон экран с документами убирается до проверки.
struct LockGate: View {
    @AppStorage("lock") private var lock = false
    @State private var unlocked = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if !lock || unlocked {
                HomeView().onAppear { if !lock { unlocked = true } }
            } else {
                VStack(spacing: 20) {
                    Image(systemName: "lock.fill").font(.largeTitle)
                    Button("Разблокировать", action: unlock).buttonStyle(.borderedProminent).foregroundStyle(.black)
                }
                .onAppear(perform: unlock)
            }
        }
        .onChange(of: phase) { _, value in
            if value == .background && lock { unlocked = false }
        }
    }

    func unlock() {
        Task { @MainActor in
            if await authenticate() { unlocked = true }
        }
    }
}

struct MergeQueue: Identifiable {
    let id = UUID()
    let urls: [URL]
}

struct MergeOrder: View {
    @State var urls: [URL]
    let merge: ([URL]) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(urls, id: \.self) { Text($0.lastPathComponent) }
                    .onMove { urls.move(fromOffsets: $0, toOffset: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Порядок файлов")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Объединить") {
                        merge(urls)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct SignaturePad: View {
    let apply: (UIImage, CGFloat) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var strokes: [[CGPoint]] = []
    @State private var drawing = false
    @State private var position: CGFloat = 1

    var path: Path {
        var path = Path()
        for stroke in strokes {
            path.addLines(stroke)
        }
        return path
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                path.stroke(Color.black, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: 320, height: 160)
                    .background(Color.white)
                    .contentShape(Rectangle())
                    .clipped()
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !drawing {
                                strokes.append([])
                                drawing = true
                            }
                            strokes[strokes.count - 1].append(value.location)
                        }
                        .onEnded { _ in drawing = false })
                Picker("Где поставить", selection: $position) {
                    Text("Слева").tag(CGFloat(0))
                    Text("По центру").tag(CGFloat(0.5))
                    Text("Справа").tag(CGFloat(1))
                }
                .pickerStyle(.segmented)
                Button("Стереть") { strokes = [] }
                Spacer()
            }
            .padding()
            .navigationTitle("Подпись внизу страницы")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Поставить", action: finish).disabled(strokes.isEmpty)
                }
            }
        }
    }

    func finish() {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 160), format: format).image { context in
            let cg = context.cgContext
            cg.addPath(path.cgPath)
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.setLineWidth(3)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.strokePath()
        }
        apply(image, position)
        dismiss()
    }
}

struct EditTarget: Identifiable {
    let id = UUID()
    let source: PDFPage
    let edit: Page
    let number: Int
}

struct CropExisting: View {
    @State var page: Page
    let number: Int
    let apply: (Page) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Editor(page: $page, count: number,
               retake: {}, next: {},
               save: {
                   apply(page)
                   dismiss()
               },
               close: { dismiss() },
               existing: true)
    }
}

/// Лента страниц с ленивой отрисовкой: миниатюры создаются только для видимых строк.
struct PageSidebar: View {
    let pages: [PDFPage]
    let open: (PDFPage) -> Void
    let reorder: ([PDFPage]) -> Void
    @Binding var editMode: EditMode
    let delete: (PDFPage) -> Void
    let edit: (PDFPage) -> Void
    @State private var selectedPage: PDFPage?
    @State private var showDelete = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        editMode = editMode == .active ? .inactive : .active
                    }
                } label: {
                    Image(systemName: editMode == .active ? "checkmark" : "arrow.up.arrow.down")
                        .frame(width: 36, height: 36)
                        .background(.thinMaterial, in: Circle())
                }
                .accessibilityLabel(editMode == .active ? "Завершить сортировку" : "Изменить порядок страниц")
                Spacer(minLength: 0)
                if editMode == .active, let page = selectedPage {
                    Button { edit(page) } label: { Image(systemName: "crop.rotate").frame(width: 36, height: 36) }
                        .accessibilityLabel("Редактировать выбранную страницу")
                    Button(role: .destructive) { showDelete = true } label: {
                        Image(systemName: "trash").frame(width: 36, height: 36)
                    }
                    .accessibilityLabel("Удалить выбранную страницу")
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            List {
                ForEach(Array(pages.enumerated()), id: \.element) { index, page in
                    VStack(spacing: 4) {
                        SidebarThumbnail(page: page, rotation: page.rotation)
                        Text("\(index + 1)").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(4)
                    .background(selectedPage == page ? Color.mint.opacity(0.18) : .clear,
                                in: RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if editMode == .active { selectedPage = page }
                        else { open(page) }
                    }
                    .onLongPressGesture(minimumDuration: 0.35) {
                        selectedPage = page
                        withAnimation(.easeOut(duration: 0.15)) { editMode = .active }
                    }
                    .contextMenu {
                        Button { edit(page) } label: { Label("Обрезать и выпрямить", systemImage: "crop.rotate") }
                        Button {
                            page.rotation = (page.rotation + 90) % 360
                            reorder(pages)
                        } label: { Label("Повернуть на 90°", systemImage: "rotate.right") }
                        Button(role: .destructive) {
                            selectedPage = page
                            showDelete = true
                        } label: { Label("Удалить страницу", systemImage: "trash") }
                    }
                    .listRowInsets(EdgeInsets(top: 3, leading: 5, bottom: 3, trailing: 5))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .tag(page)
                }
                .onMove { from, to in
                    var changed = pages
                    changed.move(fromOffsets: from, toOffset: to)
                    reorder(changed)
                }
            }
            .listStyle(.plain)
            .environment(\.editMode, $editMode)
            .scrollContentBackground(.hidden)
        }
        .confirmationDialog("Удалить выбранную страницу?", isPresented: $showDelete,
                            titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                if let selectedPage { delete(selectedPage) }
                selectedPage = nil
            }
        } message: {
            Text("Страница будет удалена из PDF.")
        }
    }
}

struct SidebarThumbnail: View {
    let page: PDFPage
    let rotation: Int
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: 4).fill(Color.gray.opacity(0.18))
                    .overlay { Image(systemName: "doc.text").foregroundStyle(.tertiary) }
            }
        }
        .frame(width: 78, height: 104)
        .task(id: rotation) {
            let target = page
            image = await runInBackground {
                target.thumbnail(of: CGSize(width: 156, height: 208), for: .mediaBox)
            }
        }
    }
}
