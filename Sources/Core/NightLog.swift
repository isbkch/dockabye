import Foundation

struct RGB: Codable, Equatable, Hashable, Sendable {
    var r: Float, g: Float, b: Float
    init(_ r: Float, _ g: Float, _ b: Float) { self.r = r; self.g = g; self.b = b }
    var luminance: Float { 0.2126 * r + 0.7152 * g + 0.0722 * b }
    var saturation: Float { max(r, g, b) - min(r, g, b) }
}

/// One finished bedtime, kept as one square of the quilt.
struct Night: Codable, Equatable, Hashable, Identifiable, Sendable {
    struct Patch: Codable, Equatable, Hashable, Sendable {
        var name: String
        var color: RGB
        var second: RGB
    }
    var day: String              // yyyy-MM-dd of the evening
    var finished: Date
    var child: String
    var patches: [Patch]         // in the order they were tucked in
    var id: String { day }
}

/// Reads and writes the quilt. One square per evening; doing bedtime again the same evening replaces it.
struct NightLog: Sendable {
    let url: URL

    /// Bedtimes after midnight still belong to the evening before.
    static func evening(of date: Date, calendar: Calendar = .current) -> String {
        let shifted = date.addingTimeInterval(-6 * 3600)
        let c = calendar.dateComponents([.year, .month, .day], from: shifted)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func load() throws -> [Night] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return try d.decode([Night].self, from: Data(contentsOf: url)).sorted { $0.day < $1.day }
    }

    func save(_ nights: [Night]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        try e.encode(nights).write(to: url, options: .atomic)
    }

    static func adding(_ night: Night, to nights: [Night]) -> [Night] {
        (nights.filter { $0.day != night.day } + [night]).sorted { $0.day < $1.day }
    }
}

/// A log-cabin quilt block: first app tucked in is the hearth, everyone after is a strip around it.
enum LogCabin {
    struct Strip: Equatable { var rect: CGRect; var patch: Int }

    static func strips(count: Int, in side: CGFloat) -> [Strip] {
        guard count > 0 else { return [] }
        if count == 1 { return [Strip(rect: CGRect(x: 0, y: 0, width: side, height: side), patch: 0)] }
        // Lay out in strip units growing from the middle, then scale to fit the square.
        let hearth: CGFloat = 1.7
        var box = CGRect(x: -hearth / 2, y: -hearth / 2, width: hearth, height: hearth)
        var raw = [Strip(rect: box, patch: 0)]
        for i in 1..<count {
            switch (i - 1) % 4 {
            case 0: raw.append(Strip(rect: CGRect(x: box.maxX, y: box.minY, width: 1, height: box.height), patch: i)); box.size.width += 1
            case 1: raw.append(Strip(rect: CGRect(x: box.minX, y: box.maxY, width: box.width, height: 1), patch: i)); box.size.height += 1
            case 2: raw.append(Strip(rect: CGRect(x: box.minX - 1, y: box.minY, width: 1, height: box.height), patch: i)); box.origin.x -= 1; box.size.width += 1
            default: raw.append(Strip(rect: CGRect(x: box.minX, y: box.minY - 1, width: box.width, height: 1), patch: i)); box.origin.y -= 1; box.size.height += 1
            }
        }
        let sx = side / box.width, sy = side / box.height
        return raw.map { s in
            Strip(rect: CGRect(x: (s.rect.minX - box.minX) * sx, y: (s.rect.minY - box.minY) * sy,
                               width: s.rect.width * sx, height: s.rect.height * sy), patch: s.patch)
        }
    }
}
