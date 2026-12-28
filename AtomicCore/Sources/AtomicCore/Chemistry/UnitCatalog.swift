/// The unit converter's tables. Port of Android's `model/UnitCatalog.kt`.
///
/// Every category but temperature is a factor to its base unit, so converting is `value * from / to`.
public enum UnitCatalog {
    public struct Unit: Hashable, Identifiable, Sendable {
        public let name: String
        public let factor: Double
        public var id: String { name }

        init(_ name: String, _ factor: Double) {
            self.name = name
            self.factor = factor
        }
    }

    public struct Category: Hashable, Identifiable, Sendable {
        public let name: String
        public let units: [Unit]
        public var id: String { name }

        init(_ name: String, _ units: [Unit]) {
            self.name = name
            self.units = units
        }
    }

    public static let temperature = Category("Temperature", [
        Unit("Celsius", 0), Unit("Fahrenheit", 0), Unit("Kelvin", 0),
    ])

    public static let categories: [Category] = [
        Category("Length", [
            Unit("Meter", 1), Unit("Kilometer", 1000), Unit("Centimeter", 0.01), Unit("Millimeter", 0.001),
            Unit("Inch", 0.0254), Unit("Foot", 0.3048), Unit("Yard", 0.9144), Unit("Mile", 1609.344),
        ]),
        Category("Mass", [
            Unit("Kilogram", 1), Unit("Gram", 0.001), Unit("Milligram", 0.000001), Unit("Pound", 0.45359237),
            Unit("Ounce", 0.0283495231),
        ]),
        Category("Volume", [
            Unit("Liter", 1), Unit("Milliliter", 0.001), Unit("Cubic meter", 1000), Unit("Gallon", 3.78541),
            Unit("Pint", 0.473176),
        ]),
        Category("Area", [
            Unit("Square meter", 1), Unit("Square kilometer", 1_000_000), Unit("Square centimeter", 0.0001),
            Unit("Square mile", 2_589_988.11), Unit("Acre", 4046.85642),
        ]),
        Category("Velocity", [
            Unit("Meter/second", 1), Unit("Kilometer/hour", 0.277778), Unit("Mile/hour", 0.44704),
            Unit("Foot/second", 0.3048),
        ]),
        Category("Energy", [
            Unit("Joule", 1), Unit("Kilojoule", 1000), Unit("Calorie", 4.184), Unit("Kilocalorie", 4184),
            Unit("Watt hour", 3600),
        ]),
        Category("Frequency", [
            Unit("Hertz", 1), Unit("Kilohertz", 1000), Unit("Megahertz", 1_000_000), Unit("Gigahertz", 1_000_000_000),
        ]),
        temperature,
        Category("Time", [
            Unit("Second", 1), Unit("Millisecond", 0.001), Unit("Minute", 60), Unit("Hour", 3600), Unit("Day", 86400),
        ]),
        Category("Force", [
            Unit("Newton", 1), Unit("Kilonewton", 1000), Unit("Dyne", 0.00001), Unit("Pound-force", 4.4482216),
            Unit("Kilogram-force", 9.80665),
        ]),
        Category("Power", [
            Unit("Watt", 1), Unit("Kilowatt", 1000), Unit("Megawatt", 1_000_000), Unit("Horsepower", 745.699872),
        ]),
        Category("Voltage", [
            Unit("Volt", 1), Unit("Millivolt", 0.001), Unit("Kilovolt", 1000),
        ]),
        Category("Resistance", [
            Unit("Ohm", 1), Unit("Milliohm", 0.001), Unit("Kiloohm", 1000), Unit("Megaohm", 1_000_000),
        ]),
        Category("Pressure", [
            Unit("Pascal", 1), Unit("Kilopascal", 1000), Unit("Bar", 100_000), Unit("Atmosphere", 101_325),
            Unit("PSI", 6894.757),
        ]),
    ]

    /// How `convert` gets from one temperature unit to another, in signs rather than words.
    public static func temperatureFormula(from: Unit, to: Unit) -> String {
        switch (from.name, to.name) {
        case ("Celsius", "Fahrenheit"): "°F = °C × 9/5 + 32"
        case ("Celsius", "Kelvin"): "K = °C + 273.15"
        case ("Fahrenheit", "Celsius"): "°C = (°F − 32) × 5/9"
        case ("Fahrenheit", "Kelvin"): "K = (°F − 32) × 5/9 + 273.15"
        case ("Kelvin", "Celsius"): "°C = K − 273.15"
        case ("Kelvin", "Fahrenheit"): "°F = (K − 273.15) × 9/5 + 32"
        default: "\(from.name) = \(to.name)"
        }
    }

    public static func convert(_ value: Double, from: Unit, to: Unit, in category: Category) -> Double {
        guard category == temperature else { return value * from.factor / to.factor }
        let celsius = switch from.name {
        case "Fahrenheit": (value - 32) * 5 / 9
        case "Kelvin": value - 273.15
        default: value
        }
        return switch to.name {
        case "Fahrenheit": celsius * 9 / 5 + 32
        case "Kelvin": celsius + 273.15
        default: celsius
        }
    }
}
