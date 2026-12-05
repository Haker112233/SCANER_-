import SwiftUI
import UIKit
import AVFoundation
import Vision
import PDFKit
import PhotosUI
import CoreImage
import CoreImage.CIFilterBuiltins

@main
struct ScannerApp: App {
    var body: some Scene { WindowGroup { HomeView().preferredColorScheme(.dark).tint(.mint) } }
}

let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
let ciContext = CIContext()
let fullQuad = [CGPoint(x: 0.03, y: 0.03), CGPoint(x: 0.97, y: 0.03), CGPoint(x: 0.97, y: 0.97), CGPoint(x: 0.03, y: 0.97)]

/// Создаёт PDF по одной странице за раз: изображения не накапливаются в PDFDocument.
enum PDFFileBuilder {
    static let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8) // A4, points

    @discardableResult
    static func write(imageURLs: [URL], to destination: URL) throws -> Int {
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".scanpro-\(UUID().uuidString).pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        var written = 0

        do {
            try renderer.writePDF(to: temporary) { context in
                for imageURL in imageURLs {
                    autoreleasepool {
                        guard let image = UIImage(contentsOfFile: imageURL.path),
                              let cgImage = image.cgImage else { return }
                        context.beginPage()
                        let sourceSize = CGSize(width: cgImage.width, height: cgImage.height)
                        let scale = min(pageRect.width / sourceSize.width, pageRect.height / sourceSize.height)
                        let size = CGSize(width: sourceSize.width * scale, height: sourceSize.height * scale)
                        let rect = CGRect(x: (pageRect.width - size.width) / 2,
                                          y: (pageRect.height - size.height) / 2,
                                          width: size.width, height: size.height)
                        UIImage(cgImage: cgImage).draw(in: rect)
                        written += 1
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

func upright(_ img: UIImage) -> UIImage {
    let k = min(1, 3200 / max(img.size.width, img.size.height))
    let size = CGSize(width: img.size.width * k, height: img.size.height * k)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
}

struct Page {
    var image: UIImage
    var quad: [CGPoint]
    var turns = 0
    // изгиб краёв: верх, право, низ, лево (смещение середины от прямой)
    var bends = [CGPoint](repeating: .zero, count: 4)
    var enhance = true

    init(_ source: UIImage) {
        image = upright(source)
        let request = VNDetectDocumentSegmentationRequest()
        if let cg = image.cgImage { try? VNImageRequestHandler(cgImage: cg).perform([request]) }
        if let r = request.results?.first, r.confidence > 0.5 { quad = corners(r) } else { quad = fullQuad }
        if UserDefaults.standard.bool(forKey: "book") && quad != fullQuad { autoBend() }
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
        let cols = 24, rows = 32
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
                                                               width: size.width / CGFloat(cols) + 0.7,
                                                               height: size.height / CGFloat(rows) + 0.7))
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
        let fix = CIFilter.perspectiveCorrection()
        fix.inputImage = input
        fix.topLeft = p[0]
        fix.topRight = p[1]
        fix.bottomRight = p[2]
        fix.bottomLeft = p[3]
        var out = fix.outputImage ?? input
        if bends.contains(where: { $0 != .zero }), let flat = flatten(input) { out = flat }
        if enhance {
            let f = CIFilter.documentEnhancer()
            f.inputImage = out
            f.amount = 0.7
            out = f.outputImage ?? out
        }
        let sharp = CIFilter.sharpenLuminance()
        sharp.inputImage = out
        sharp.sharpness = 0.5
        out = sharp.outputImage?.cropped(to: out.extent) ?? out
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
            device.unlockForConfiguration()
        }
        video.alwaysDiscardsLateVideoFrames = true
        video.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(video) { session.addOutput(video) }
        for c in [photo.connection(with: .video), video.connection(with: .video)] {
            if let c, c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
        }
        session.commitConfiguration()
        configured = true
    }

    func shoot() { queue.async { self.capture() } }

    private func capture() {
        if busy || !session.isRunning { return }
        busy = true
        let settings = AVCapturePhotoSettings()
        settings.photoQualityPrioritization = .quality
        let wanted: [AVCaptureDevice.FlashMode] = [.off, .on, .auto]
        let mode = wanted[min(max(UserDefaults.standard.integer(forKey: "flash"), 0), 2)]
        if photo.supportedFlashModes.contains(mode) { settings.flashMode = mode }
        photo.capturePhoto(with: settings, delegate: self)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let request = VNDetectDocumentSegmentationRequest()
        try? VNImageRequestHandler(cvPixelBuffer: buffer).perform([request])
        var found: [CGPoint]?
        if let r = request.results?.first, r.confidence > 0.8 { found = corners(r) }
        if let found, last.count == 4, zip(found, last).allSatisfy({ hypot($0.x - $1.x, $0.y - $1.y) < 0.02 }) {
            stable += 1
        } else {
            stable = 0
        }
        last = found ?? []
        DispatchQueue.main.async {
            self.quad = found
            if self.auto && self.stable > 15 && Date() > self.readyAt { self.shoot() }
        }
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
    return all.filter { $0.pathExtension == "jpg" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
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
    @AppStorage("book") private var book = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let page = current {
                Editor(page: Binding(get: { current ?? page }, set: { current = $0 }),
                       count: pages.count + 1,
                       retake: { current = nil; camera.start() },
                       next: { if keep() { camera.start() } },
                       save: { if keep() { savePDF() } },
                       close: { confirmExit = true })
            } else {
                cameraScreen
            }
        }
        .onAppear {
            camera.onPhoto = { image in
                camera.stop()
                current = Page(image)
            }
            camera.start()
        }
        .onDisappear { camera.stop() }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    camera.stop()
                    current = Page(image)
                }
                picked = nil
            }
        }
        .alert("Не получилось сохранить PDF", isPresented: $failed) {}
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
                .overlay {
                    if let q = camera.quad {
                        Quad(points: q).fill(Color.mint.opacity(0.2))
                        Quad(points: q).stroke(Color.mint, lineWidth: 3)
                    }
                }
            if camera.denied { Text("Разреши камеру в Настройках айфона") }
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
                    Button("PDF (\(pages.count))") { savePDF() }.frame(width: 60)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom)
        }
    }

    func keep() -> Bool {
        guard let page = current else { return true }
        let ok: Bool = autoreleasepool {
            try? FileManager.default.createDirectory(at: draftDir, withIntermediateDirectories: true)
            let url = draftDir.appendingPathComponent("\(UUID().uuidString).jpg")
            guard let data = page.render().jpegData(compressionQuality: 0.92), (try? data.write(to: url, options: .atomic)) != nil else { return false }
            pages.append(url)
            return true
        }
        ciContext.clearCaches()
        if ok { current = nil } else { failed = true }
        return ok
    }

    func savePDF() {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH-mm-ss"
        let destination = docs.appendingPathComponent("Скан \(f.string(from: Date())).pdf")
        do {
            let count = try PDFFileBuilder.write(imageURLs: pages, to: destination)
            guard count == pages.count, count > 0 else { failed = true; return }
            clearDraft()
            saved()
            dismiss()
        } catch {
            failed = true
        }
    }
}

struct Editor: View {
    @Binding var page: Page
    let count: Int
    let retake: () -> Void
    let next: () -> Void
    let save: () -> Void
    let close: () -> Void
    @State private var cropping = true
    @State private var result: UIImage?

    var body: some View {
        VStack {
            HStack {
                Button(action: close) { Image(systemName: "house") }
                Spacer()
                Text("Страница \(count)")
                Spacer()
                Button(page.enhance ? "Документ" : "Оригинал") {
                    page.enhance.toggle()
                    refresh()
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
            }
            Spacer()
            HStack {
                tool("Переснять", "camera", retake)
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
            HStack {
                Button("Продолжить", action: next).buttonStyle(.bordered)
                Spacer()
                Button("Сохранить PDF", action: save).buttonStyle(.borderedProminent).foregroundStyle(.black)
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
                        .gesture(DragGesture(coordinateSpace: .named("crop")).onChanged { v in
                            let a = page.quad[Page.edges[e].0], b = page.quad[Page.edges[e].1]
                            let x = min(1, max(0, v.location.x / geo.size.width))
                            let y = min(1, max(0, v.location.y / geo.size.height))
                            page.bends[e] = CGPoint(x: x - (a.x + b.x) / 2, y: y - (a.y + b.y) / 2)
                        })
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
        if !cropping { result = page.render() }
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

    var shown: [URL] { files.filter { query.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(query) } }

    var body: some View {
        NavigationStack {
            List {
                ForEach(shown, id: \.self) { url in row(url) }
            }
            .navigationTitle("ScanPro")
            .toolbar {
                PhotosPicker(selection: $imported, selectionBehavior: .ordered, matching: .images) {
                    Label("Из фото", systemImage: "photo.on.rectangle")
                }
                .disabled(working)
            }
            .overlay { if working { ProgressView("Делаю скан…") } }
            .onChange(of: imported) { _, items in
                if !items.isEmpty { importPhotos(items) }
            }
            .alert("Часть фото не получилось обработать", isPresented: $importFailed) {}
            .searchable(text: $query, prompt: "Поиск по названию")
            .safeAreaInset(edge: .bottom) {
                Button { scanning = true } label: {
                    Image(systemName: "camera.fill").font(.title).foregroundStyle(.black)
                        .frame(width: 72, height: 72).background(Circle().fill(.mint))
                }
                .padding(.bottom, 8)
            }
            .navigationDestination(item: $opened) { url in DocumentView(url: url) }
            .fullScreenCover(isPresented: $scanning) { ScanFlow(saved: reload) }
            .alert("Переименовать", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Название", text: $name)
                Button("Сохранить") { rename() }
                Button("Отмена", role: .cancel) {}
            }
            .onAppear(perform: reload)
        }
    }

    func importPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        working = true
        Task { @MainActor in
            let batchDir = docs.appendingPathComponent("import-\(UUID().uuidString)", isDirectory: true)
            var imageURLs: [URL] = []
            var failedCount = 0
            do {
                try FileManager.default.createDirectory(at: batchDir, withIntermediateDirectories: true)
                for (index, item) in items.enumerated() {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        let page = Page(image)
                        let rendered = autoreleasepool { page.render() }
                        let target = batchDir.appendingPathComponent(String(format: "%06d.jpg", index))
                        if let jpeg = rendered.jpegData(compressionQuality: 0.95) {
                            do {
                                try jpeg.write(to: target, options: .atomic)
                                imageURLs.append(target)
                            } catch { failedCount += 1 }
                        } else { failedCount += 1 }
                    } else { failedCount += 1 }
                    ciContext.clearCaches()
                    if index % 8 == 7 { await Task.yield() }
                }

                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd HH-mm-ss"
                let destination = docs.appendingPathComponent("Скан \(f.string(from: Date())).pdf")
                let written = try PDFFileBuilder.write(imageURLs: imageURLs, to: destination)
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

    func row(_ url: URL) -> some View {
        HStack(spacing: 12) {
            if let thumb = PDFDocument(url: url)?.page(at: 0)?.thumbnail(of: CGSize(width: 120, height: 160), for: .mediaBox) {
                Image(uiImage: thumb).resizable().aspectRatio(contentMode: .fit).frame(width: 60, height: 80)
            }
            Text(url.deletingPathExtension().lastPathComponent)
            Spacer()
            Menu {
                Button { opened = url } label: { Label("Открыть", systemImage: "doc.text") }
                ShareLink(item: url) { Label("Поделиться", systemImage: "square.and.arrow.up") }
                Button {
                    name = url.deletingPathExtension().lastPathComponent
                    renaming = url
                } label: { Label("Переименовать", systemImage: "pencil") }
                Button(role: .destructive) {
                    try? FileManager.default.removeItem(at: url)
                    reload()
                } label: { Label("Удалить", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { opened = url }
    }

    func rename() {
        let clean = name.replacingOccurrences(of: "/", with: "-")
        if let url = renaming, !clean.isEmpty {
            try? FileManager.default.moveItem(at: url, to: docs.appendingPathComponent(clean + ".pdf"))
        }
        reload()
    }

    func reload() {
        let all = (try? FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: nil)) ?? []
        files = all.filter { $0.pathExtension == "pdf" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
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
        singlePage.insert(page, at: 0)
        return writeAtomically(singlePage, to: destination)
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

    var body: some View {
        PDFScreen(holder: holder)
            .navigationTitle(url.deletingPathExtension().lastPathComponent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ShareLink(item: url)
                Menu {
                    Section("Текущая страница") {
                        Button { rotate() } label: { Label("Повернуть на 90°", systemImage: "rotate.right") }
                        Button { duplicate() } label: { Label("Дублировать страницу", systemImage: "plus.square.on.square") }
                        Button { exportCurrentPage() } label: { Label("Сохранить страницу отдельно", systemImage: "doc.badge.arrow.up") }
                    }
                    Section("Порядок страниц") {
                        Button { move(-1) } label: { Label("Переместить выше", systemImage: "arrow.up") }
                        Button { move(1) } label: { Label("Переместить ниже", systemImage: "arrow.down") }
                    }
                    Section {
                        Button(role: .destructive) { remove() } label: { Label("Удалить страницу", systemImage: "trash") }
                    }
                } label: { Image(systemName: "slider.horizontal.3") }
                PhotosPicker(selection: $picked, matching: .images) { Image(systemName: "plus") }
            }
            .onAppear {
                holder.view.document = PDFDocument(url: url)
                holder.view.setNeedsLayout()
            }
            .onChange(of: picked) { _, items in
                if items.isEmpty { return }
                Task { @MainActor in
                    for item in items {
                        if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data),
                           let doc = holder.view.document, let page = PDFPage(image: Page(image).render()) {
                            doc.insert(page, at: doc.pageCount)
                        }
                    }
                    picked = []
                    save()
                }
            }
            .alert("Не получилось сохранить изменения", isPresented: $failed) {}
            .alert("ScanPro", isPresented: Binding(
                get: { notice != nil },
                set: { if !$0 { notice = nil } }
            )) {
                Button("ОК", role: .cancel) { notice = nil }
            } message: {
                Text(notice ?? "")
            }
    }

    func rotate() {
        guard let page = holder.view.currentPage else { return }
        page.rotation += 90
        save()
        holder.view.fit()
    }

    func move(_ step: Int) {
        guard let doc = holder.view.document, let page = holder.view.currentPage else { return }
        let i = doc.index(for: page)
        let j = i + step
        if j < 0 || j >= doc.pageCount { return }
        doc.exchangePage(at: i, withPageAt: j)
        save()
        if let p = doc.page(at: j) { holder.view.go(to: p) }
    }

    func duplicate() {
    guard let doc = holder.view.document,
          let page = holder.view.currentPage,
          let data = page.dataRepresentation,
          let copyDocument = PDFDocument(data: data),
          let copy = copyDocument.page(at: 0) else {
        return
    }

    let index = doc.index(for: page)
    doc.insert(copy, at: index + 1)

    save()

    if let inserted = doc.page(at: index + 1) {
        holder.view.go(to: inserted)
    }
}

    func exportCurrentPage() {
        guard let doc = holder.view.document,
              let page = holder.view.currentPage else { return }
        let index = doc.index(for: page) + 1
        let base = url.deletingPathExtension().lastPathComponent
        let destination = docs.appendingPathComponent("\(base) — страница \(index).pdf")
        guard PDFDocumentStore.exportPage(page, to: destination) else {
            failed = true
            return
        }
        notice = "Страница сохранена отдельным PDF:\n\(destination.lastPathComponent)"
    }

    func remove() {
        guard let doc = holder.view.document, let page = holder.view.currentPage else { return }
        guard doc.pageCount > 1 else {
            notice = "В документе осталась одна страница. Удалить её нельзя, чтобы не оставить пустой PDF."
            return
        }
        let oldIndex = doc.index(for: page)
        doc.removePage(at: oldIndex)
        save()
        if let next = doc.page(at: min(oldIndex, doc.pageCount - 1)) {
            holder.view.go(to: next)
        }
    }

    func save() {
        holder.view.layoutDocumentView()
        guard let document = holder.view.document else { return }
        if !PDFDocumentStore.writeAtomically(document, to: url) {
            failed = true
        }
    }
}
