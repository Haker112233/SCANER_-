import SwiftUI
import CoreImage

enum StudioStyle {
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.34, green: 0.76, blue: 1, alpha: 1) : UIColor(red: 0.06, green: 0.32, blue: 0.84, alpha: 1)
    })
    static let brand = LinearGradient(colors: [Color(red: 0.12, green: 0.42, blue: 0.98), Color(red: 0.18, green: 0.19, blue: 0.76)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct EmptyLibraryBrand: View {
    var body: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 22) {
                ZStack {
                    Circle().fill(.blue.opacity(0.08)).frame(width: 182, height: 182)
                    RoundedRectangle(cornerRadius: 14).fill(StudioStyle.brand)
                        .frame(width: 105, height: 138).rotationEffect(.degrees(-14)).offset(x: -10)
                    VStack(alignment: .leading, spacing: 9) {
                        Image(systemName: "doc.viewfinder").font(.title).foregroundStyle(StudioStyle.brand)
                        ForEach([68, 51, 62, 39], id: \.self) { length in
                            Capsule().fill(Color.blue.opacity(0.17)).frame(width: CGFloat(length), height: 5)
                        }
                    }
                    .frame(width: 106,height: 138).background(.white, in: RoundedRectangle(cornerRadius: 14))
                    .shadow(color: .indigo.opacity(0.17), radius: 11, y: 6)
                    .rotationEffect(.degrees(6)).offset(x: 10)
                    Capsule().fill(Color.cyan).frame(width: 154,height: 3)
                        .shadow(color: .cyan, radius: 6).offset(y: 8)
                }
                Text(studio("Ваш первый скан","Your first scan")).font(.title2.bold())
                Text(studio("Снимите документ камерой или выберите снимок из галереи.", "Scan a page with the camera or choose a photo."))
                    .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 280)
            }.fixedSize(horizontal: false, vertical: true)
            Label(AppLanguage.text("library.empty"), systemImage: "doc.viewfinder").foregroundStyle(.secondary)
        }.allowsHitTesting(false)
    }
}

// A small, upright RGBA proxy keeps detection independent of the full photo's size.
struct ScanRaster {
    let width: Int
    let height: Int
    let pixels: [UInt8]

    init?(_ image: CGImage, limit: Int) {
        let factor = min(1, Double(limit) / Double(max(image.width, image.height)))
        let w = Int(Double(image.width) * factor), h = Int(Double(image.height) * factor)
        guard min(w,h) >= 48 else { return nil }
        var rgba = [UInt8](repeating: 255, count: w*h*4)
        let ok = rgba.withUnsafeMutableBytes { raw -> Bool in
            let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
            guard let c = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                    bytesPerRow: 4*w, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: flags) else { return false }
            c.interpolationQuality = .high
            c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        width = w
        height = h
        pixels = rgba
    }
}

// Detect compact objects entering the page from the border. Never apply silently:
// a graphic, binding or stamp can look like an obstruction.
enum MarginCleaner {
    static func find(_ page: Page) -> [[CleanupStroke]] {
        guard let cg = page.image.cgImage, let sample = ScanRaster(cg, limit: 480),
              let plane = Homography(page.quad) else { return [] }
        let w = sample.width, h = sample.height, pixels = sample.pixels
        var mask = [UInt8](repeating: 0, count: w*h)
        var margin = [Double](repeating: 1, count: w*h)
        var inside = 0
        for y in 0..<h {
            for x in 0..<w {
                let i = y*w+x
                let p = plane.unmap((Double(x)+0.5)/Double(w), (Double(y)+0.5)/Double(h))
                let d = min(p.u, 1-p.u, p.v, 1-p.v)
                guard d.isFinite && d >= 0 else { continue }
                inside += 1
                margin[i] = d
                guard d < 0.21 else { continue }
                let r = Int(pixels[4*i]), g = Int(pixels[4*i+1]), b = Int(pixels[4*i+2])
                let warm = r > g + 14 && r > b + 22 && g >= b-12 && g < 222
                let other = max(r,g,b) < 144 || (max(r,g,b)-min(r,g,b) > 55 && min(r,g,b) < 170)
                if warm || other { mask[i] = 1 }
            }
        }
        guard inside > 1800 else { return [] }
        var groups: [[CleanupStroke]] = []
        for seed in mask.indices where mask[seed] == 1 {
            var queue = [seed], next = 0
            mask[seed] = 2
            var near = 1.0, far = 0.0
            var x0 = w, x1 = 0, y0 = h, y1 = 0
            while next < queue.count {
                let i = queue[next], x = i%w, y = i/w
                next += 1
                x0 = min(x0,x); x1 = max(x1,x); y0 = min(y0,y); y1 = max(y1,y)
                near = min(near,margin[i]); far = max(far,margin[i])
                for n in [i-1,i+1,i-w,i+w] where n >= 0 && n < w*h && mask[n] == 1 && abs(n%w-x) <= 1 {
                    mask[n] = 2
                    queue.append(n)
                }
            }
            guard near < 0.025, far > 0.033, far < 0.205,
                  queue.count > max(32,inside/850), queue.count < inside/14,
                  queue.count*3 > (x1-x0+1)*(y1-y0+1),
                  (x1-x0)*3 < w, (y1-y0)*3 < h else { continue }
            var spans: [Int: ClosedRange<Int>] = [:]
            for i in queue {
                let x = i%w, y = i/w
                let range = spans[y] ?? (x...x)
                spans[y] = min(range.lowerBound,x)...max(range.upperBound,x)
            }
            let width = max(0.008, 5.0 / Double(min(w,h)))
            var strokes: [CleanupStroke] = []
            for y in stride(from: y0, through: y1, by: 2) {
                guard let span = spans[y] else { continue }
                let start = span.lowerBound, end = span.upperBound
                var samples = [Int]()
                for dx in 4...12 {
                    for x in [start-dx,end+dx] where x >= 0 && x < w {
                        let j = y*w+x
                        if margin[j] < 1 && mask[j] == 0 && pixels[4*j+1] > 145 { samples.append(j) }
                    }
                }
                let rgb = (0..<3).map { channel -> Double in
                    let values = samples.map { pixels[$0*4+channel] }.sorted()
                    return values.isEmpty ? 1 : Double(values[values.count/2])/255
                }
                let points = [start,end].map { CGPoint(x: (CGFloat($0)+0.5)/CGFloat(w), y: (CGFloat(y)+0.5)/CGFloat(h)) }
                strokes.append(CleanupStroke(points: points, width: width, paperRGB: rgb))
            }
            if !strokes.isEmpty { groups.append(strokes) }
            if groups.count == 6 { break }
        }
        return groups
    }
}

// Correlate adjacent ink profiles after the perspective and edge warp. Use only
// offsets supported by multiple lines of print, never extrapolate from a blank page.
enum BookLines {
    static func offsets(_ raster: ScanRaster, sample: (Double,Double) -> (Double,Double)) -> [Double] {
        let rows = 640, bands = 11
        let w = raster.width, h = raster.height
        var profiles = Array(repeating: [Double](repeating: 0, count: rows), count: bands)
        for band in 0..<bands {
            var raw = [Double](repeating: 0, count: rows)
            for y in 0..<rows {
                var ink = 0.0
                for n in 0..<28 {
                    let u = (Double(band) + (Double(n)+0.5)/28.0) / Double(bands)
                    let (px,py) = sample(u,Double(y)/Double(rows))
                    guard px >= 0 && px < 1 && py >= 0 && py < 1 else { continue }
                    let index = 4*(Int(py*Double(h))*w + Int(px*Double(w))) + 1
                    ink += max(0, 170 - Double(raster.pixels[index]))
                }
                raw[y] = ink / 28
            }
            for y in 8..<(rows-8) {
                let avg = raw[(y-7)...(y+7)].reduce(0,+)/15
                profiles[band][y] = raw[y]-avg
            }
        }
        func displacement(_ a: [Double], _ b: [Double]) -> Double {
            var best = 0.32, result = 0
            for shift in -10...10 {
                var aa = 0.0, bb = 0.0, ab = 0.0, count = 0
                for y in 40..<(rows-40) {
                    let v = a[y], t = b[y+shift]
                    aa += v*v; bb += t*t; ab += v*t
                    if v > 4 && t > 4 { count += 1 }
                }
                guard count > 15, aa > 500, bb > 500 else { continue }
                let score = ab / sqrt(aa*bb) - 0.017 * Double(abs(shift))
                if score > best { result = shift; best = score }
            }
            return Double(result)/Double(rows)
        }
        var result = [Double](repeating: 0, count: bands)
        for i in 1..<bands {
            result[i] = result[i-1] + displacement(profiles[i-1],profiles[i])
        }
        let center = result[bands/2]
        return result.indices.map { i in
            let average = (result[max(0,i-1)] + result[i]*2 + result[min(bands-1,i+1)])/4
            return min(0.045, max(-0.045, average-center))
        }
    }

    static func interpolate(_ offsets: [Double], at u: Double) -> Double {
        guard !offsets.isEmpty else { return 0 }
        let x = min(Double(offsets.count-1), max(0, u*Double(offsets.count)-0.5))
        let i = Int(x)
        return offsets[i] + (offsets[min(offsets.count-1,i+1)]-offsets[i])*(x-Double(i))
    }
}

struct CaptureGuide: Equatable {
    let points: [CGPoint]
    let progress: CGFloat
    let movePage: Bool
    let inside: Bool
}

struct CameraGuide: View {
    let guide: CaptureGuide?
    let auto: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var message: String {
        guard let guide else { return studio("Поместите лист в кадр","Fit the page in the frame") }
        if guide.movePage && auto { return studio("Смените страницу","Turn the page") }
        if !guide.inside { return studio("Отодвиньте камеру","Move the camera back") }
        return auto ? studio("Держите ровно","Hold steady") : studio("Нажмите для съёмки","Tap the shutter")
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if let guide {
                Quad(points: guide.points).fill(Color.cyan.opacity(0.10))
                Quad(points: guide.points).stroke(guide.inside ? Color.cyan : Color.yellow,
                                                  style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            } else {
                Color.clear
            }
            HStack(spacing: 9) {
                if auto {
                    ZStack {
                        Circle().stroke(.white.opacity(0.35), lineWidth: 2)
                        Circle().trim(from: 0, to: guide?.progress ?? 0)
                            .stroke(.cyan, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }.frame(width: 17,height: 17)
                }
                Text(message).font(.footnote.weight(.semibold))
            }
            .foregroundStyle(.white).padding(.horizontal, 15).padding(.vertical, 9)
            .background(.black.opacity(0.68), in: Capsule()).padding(.bottom, 10)
        }
        .animation(reduceMotion ? nil : .linear(duration: 0.105), value: guide)
        .allowsHitTesting(false)
    }
}

struct ShutterPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.65 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.91 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: configuration.isPressed)
    }
}
