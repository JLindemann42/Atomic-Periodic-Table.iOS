/// The boxes of an orbital diagram for one subshell.
public struct Subshell: Equatable, Sendable {
    /// "2p".
    public let label: String
    /// The electrons in each orbital, which fill singly before they pair (Hund's rule).
    public let boxes: [Int]
}

public enum OrbitalFill {
    private static let orbitals: [Character: Int] = ["s": 1, "p": 3, "d": 5, "f": 7]
    private static let term = Pattern("([0-9]+)([spdf])([0-9]+)")

    /// "1s2 2s2 2p4" as its subshells. A term that is not a possible subshell is left out.
    public static func parse(_ configuration: String) -> [Subshell] {
        term.all(in: configuration).compactMap { match in
            guard let shell = match.groups[1], let letter = match.groups[2]?.first, let count = orbitals[letter],
                  let electrons = match.groups[3].flatMap({ Int($0) }), electrons <= count * 2 else { return nil }
            let boxes = (0..<count).map { ($0 < electrons ? 1 : 0) + ($0 < electrons - count ? 1 : 0) }
            return Subshell(label: "\(shell)\(letter)", boxes: boxes)
        }
    }

    /// "1s2 2s2 2p4" as "1s² 2s² 2p⁴".
    public static func format(_ configuration: String) -> String {
        term.replacing(in: configuration) { match in
            (match.groups[1] ?? "") + (match.groups[2] ?? "") + ElementFormat.superscripted("^" + (match.groups[3] ?? ""))
        }
    }
}
