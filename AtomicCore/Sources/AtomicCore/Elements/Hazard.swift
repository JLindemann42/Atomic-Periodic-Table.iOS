/// The NFPA 704 hazard diamond.
public struct Hazard: Sendable {
    /// 0 to 4, or nil when not rated.
    public let health: Int?
    public let flammability: Int?
    public let instability: Int?
    /// "W", "OX" or "SA"; nil when there is none. Some elements have a word that is not an NFPA symbol, such as
    /// "Radioactive", which is kept as it is.
    public let special: String?

    public init(_ element: Element) {
        health = element[.health].flatMap { Int($0) }
        flammability = element[.flammability].flatMap { Int($0) }
        instability = element[.instability].flatMap { Int($0) }
        special = element[.specialHazard].map { $0 == "Simple asphyxiant" ? "SA" : $0 }
    }

    public var isRated: Bool { health != nil || flammability != nil || instability != nil || special != nil }
}
