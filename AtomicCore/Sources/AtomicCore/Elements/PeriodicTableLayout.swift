/// Where each element's tile goes: 18 columns, the seven periods, and the f-block below them.
public enum PeriodicTableLayout {
    public struct Cell: Hashable, Sendable {
        /// 0 to 17.
        public let column: Int
        /// 0 to 6 for the periods, then `lanthanoidRow` and `actinoidRow`.
        public let row: Int
    }

    public static let columns = 18
    public static let periods = 7
    /// Row 7 stays empty, to set the f-block apart.
    public static let lanthanoidRow = 8
    public static let actinoidRow = 9
    public static let rows = 10

    /// The tiles in group 3 that stand for the f-block, "57-71" and "89-103".
    public static let lanthanoidPlaceholder = Cell(column: 2, row: 5)
    public static let actinoidPlaceholder = Cell(column: 2, row: 6)

    public static func cell(number: Int) -> Cell? {
        switch number {
        case 1: Cell(column: 0, row: 0)
        case 2: Cell(column: 17, row: 0)
        case 3...4: Cell(column: number - 3, row: 1)
        case 5...10: Cell(column: number + 7, row: 1)
        case 11...12: Cell(column: number - 11, row: 2)
        case 13...18: Cell(column: number - 1, row: 2)
        case 19...36: Cell(column: number - 19, row: 3)
        case 37...54: Cell(column: number - 37, row: 4)
        case 55...56: Cell(column: number - 55, row: 5)
        // The f-block starts under group 4, as on Android.
        case 57...71: Cell(column: number - 54, row: lanthanoidRow)
        case 72...86: Cell(column: number - 69, row: 5)
        case 87...88: Cell(column: number - 87, row: 6)
        case 89...103: Cell(column: number - 86, row: actinoidRow)
        case 104...118: Cell(column: number - 101, row: 6)
        default: nil
        }
    }
}
