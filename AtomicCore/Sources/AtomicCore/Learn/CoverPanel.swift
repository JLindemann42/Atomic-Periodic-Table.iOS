/// The illustration on a guide's cover. Every cover has the title at the left and the illustration on a white panel at
/// the right. A guide's own page has the title as text, so it shows the panel alone, which is found by its white. The
/// other Atomic apps find it the same way.
public enum CoverPanel {
    /// A part of a cover, in its pixels.
    public struct Box: Equatable, Sendable {
        public let x, y, width, height: Int
    }

    /// Where the panel is on most covers.
    public static func usual(width: Int, height: Int) -> Box {
        let (w, h) = (Double(width), Double(height))
        return Box(x: Int(w * 0.5), y: Int(h * 0.3214), width: Int(w * 0.4505), height: Int(h * 0.3456))
    }

    /// - Parameter pixels: red, green, blue and alpha of each pixel, row by row.
    public static func find(pixels: [UInt8], width: Int, height: Int) -> Box {
        guard width > 0, height > 0, pixels.count >= width * height * 4 else { return usual(width: width, height: height) }
        var (left, right, top, bottom) = (width, 0, -1, 0)
        for y in 0..<height {
            // The longest run of white in the row: across the panel, or as much of it as the drawing leaves.
            var (run, best, end) = (0, 0, 0)
            for x in 0..<width {
                let at = (y * width + x) * 4
                let isWhite = pixels[at] >= 253 && pixels[at + 1] >= 253 && pixels[at + 2] >= 253 && pixels[at + 3] >= 250
                run = isWhite ? run + 1 : 0
                if run > best { (best, end) = (run, x + 1) }
            }
            guard best > width / 4 else { continue }
            left = min(left, end - best)
            right = max(right, end)
            if top < 0 { top = y }
            bottom = y + 1
        }
        let start = Double(left) / Double(width)
        let across = Double(right - left) / Double(width)
        let down = Double(bottom - top) / Double(height)
        guard top >= 0, start > 0.35, start < 0.6, across > 0.35, across < 0.62, down > 0.25, down < 0.5 else {
            return usual(width: width, height: height)
        }
        return Box(x: left, y: top, width: right - left, height: bottom - top)
    }
}
