import AppKit
import CoreGraphics

/// App icons as pixels, and the two cloth colours each icon is worth.
@MainActor
final class Icons {
    private var known: [String: (RGB, RGB)] = [:]

    func colors(id: String, path: String) -> (RGB, RGB) {
        if let c = known[id] { return c }
        let c = Self.cloth(Self.pixels(image(id: id, path: path), side: 128))
        known[id] = c
        return c
    }

    func image(id: String, path: String) -> NSImage {
        let image: NSImage
        if let a = NSWorkspace.shared.runningApplications.first(where: { WorkspaceHands.id($0) == id }), let i = a.icon { image = i }
        else if !path.isEmpty { image = NSWorkspace.shared.icon(forFile: path) }
        else { image = NSWorkspace.shared.icon(for: .applicationBundle) }
        return image
    }

    static func pixels(_ image: NSImage, side: Int) -> [UInt8] {
        var px = [UInt8](repeating: 0, count: side * side * 4)
        px.withUnsafeMutableBytes { raw in
            guard let c = CGContext(data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            c.interpolationQuality = .high
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
            image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
            NSGraphicsContext.restoreGraphicsState()
        }
        return px
    }

    /// Finds the two most *memorable* colours: area counts, but a splash of red beats a sea of white.
    static func cloth(_ px: [UInt8]) -> (RGB, RGB) {
        struct Bin { var w: Float = 0; var r: Float = 0; var g: Float = 0; var b: Float = 0 }
        var bins: [Int: Bin] = [:]
        for k in stride(from: 0, to: px.count, by: 4 * 3) where px[k + 3] > 220 {
            let r = Float(px[k]) / 255, g = Float(px[k + 1]) / 255, b = Float(px[k + 2]) / 255
            let sat = max(r, g, b) - min(r, g, b)
            let w = sat * sat + 0.012
            let key = Int(r * 4.99) * 36 + Int(g * 4.99) * 6 + Int(b * 4.99)
            var o = bins[key] ?? Bin()
            o.w += w; o.r += r * w; o.g += g * w; o.b += b * w
            bins[key] = o
        }
        let sorted = bins.values.sorted { $0.w > $1.w }.map { RGB($0.r / $0.w, $0.g / $0.w, $0.b / $0.w) }
        guard let a = sorted.first else { return (RGB(0.45, 0.52, 0.60), RGB(0.86, 0.80, 0.70)) }
        func far(_ x: RGB, _ y: RGB) -> Float { abs(x.r - y.r) + abs(x.g - y.g) + abs(x.b - y.b) }
        let b = sorted.dropFirst().prefix(12).first { far($0, a) > 0.45 } ?? RGB(0.90, 0.84, 0.73)
        return (dyed(a), dyed(b))
    }

    /// Screens can be neon; cotton cannot.
    static func dyed(_ c: RGB) -> RGB {
        let l = c.luminance
        let k: Float = 0.82
        var o = RGB(l + (c.r - l) * k, l + (c.g - l) * k, l + (c.b - l) * k)
        // Keep pure black and pure white visible as fabric.
        let lift: Float = 0.10, top: Float = 0.93
        o = RGB(lift + o.r * (top - lift), lift + o.g * (top - lift), lift + o.b * (top - lift))
        return o
    }
}
