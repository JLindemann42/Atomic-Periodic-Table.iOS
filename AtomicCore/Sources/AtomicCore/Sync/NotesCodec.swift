import Foundation

/// The notes about the elements as the account keeps them: one text, `<code>note</code>` for each element, by the
/// shared data's `element_code`. Port of Android's `sync/NotesCodec.kt`.
enum NotesCodec {
    static func parse(_ text: String?) -> [String: String] {
        guard let text, let pattern = try? NSRegularExpression(pattern: #"<([^>]+)>(.*?)</\1>"#, options: .dotMatchesLineSeparators)
        else { return [:] }
        var notes: [String: String] = [:]
        for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let code = Range(match.range(at: 1), in: text), let note = Range(match.range(at: 2), in: text) else { continue }
            notes[String(text[code])] = String(text[note])
        }
        return notes
    }

    static func format(_ notes: [String: String]) -> String {
        notes.sorted { $0.key < $1.key }.map { code, note in
            let end = "</\(code)>"
            // Its own end inside a note would cut it off there.
            let safe = note.replacingOccurrences(of: end, with: "")
            return safe.isEmpty ? "" : "<\(code)>\(safe)\(end)"
        }
        .joined()
    }

    /// The longer note of each element, as on the other platforms, but for one that only this device has changed since
    /// they were last the same: that one is what the user meant, also when it is shorter or gone.
    static func merge(local: [String: String], cloud: [String: String], synced: [String: String]) -> [String: String] {
        var merged = cloud
        for code in Set(local.keys).union(synced.keys) {
            let mine = local[code] ?? ""
            let theirs = cloud[code] ?? ""
            if let before = synced[code], before == theirs {
                merged[code] = mine
            } else if mine.utf16.count >= theirs.utf16.count {
                merged[code] = mine
            }
        }
        return merged.filter { !$0.value.isEmpty }
    }
}
