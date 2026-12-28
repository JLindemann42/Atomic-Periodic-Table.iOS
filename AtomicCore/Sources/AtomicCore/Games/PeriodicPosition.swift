/// Where an element is in the table, worked out from its atomic number.
public enum PeriodicPosition {
    private static let nobleGases = [2, 10, 18, 36, 54, 86, 118]

    public static func period(_ number: Int) -> Int? {
        nobleGases.firstIndex { number <= $0 }.map { $0 + 1 }
    }

    /// 1 to 18, or nil in the f-block, where groups do not apply. Lutetium and lawrencium are in group 3.
    public static func group(_ number: Int) -> Int? {
        guard number >= 1, let period = period(number) else { return nil }
        if number == 1 { return 1 }
        if number == 2 { return 18 }
        if (57...70).contains(number) || (89...102).contains(number) { return nil }
        let end = nobleGases[period - 1]
        let fromStart = number - (nobleGases[period - 2] + 1)
        return fromStart < 2 ? fromStart + 1 : 18 - (end - number)
    }

    /// The electrons in the outermost shell, or nil in the d- and f-blocks, where inner shells are still filling.
    public static func valenceElectrons(_ number: Int) -> Int? {
        if number == 2 { return 2 }
        guard let group = group(number) else { return nil }
        if group <= 2 { return group }
        return group >= 13 ? group - 10 : nil
    }
}
