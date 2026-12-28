import XCTest
@testable import AtomicCore

final class ToolTests: XCTestCase {
    func testGasLaw() throws {
        // One mole at STP fills 22.414 litres.
        let volume = try XCTUnwrap(GasLaw.solve(atm: 1, litres: nil, moles: 1, kelvin: 273.15))
        XCTAssertEqual(volume.unknown, .volume)
        XCTAssertEqual(volume.value, 22.414, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(GasLaw.solve(atm: nil, litres: 22.414, moles: 1, kelvin: 273.15)).value, 1, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(GasLaw.solve(atm: 1, litres: 22.414, moles: nil, kelvin: 273.15)).value, 1, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(GasLaw.solve(atm: 1, litres: 22.414, moles: 1, kelvin: nil)).value, 273.15, accuracy: 0.01)
        XCTAssertNil(GasLaw.solve(atm: 1, litres: nil, moles: nil, kelvin: 273.15))
        XCTAssertNil(GasLaw.solve(atm: 1, litres: 1, moles: 1, kelvin: 1))
        XCTAssertNil(GasLaw.solve(atm: 1, litres: nil, moles: 1, kelvin: 0))
    }

    func testGasUnits() throws {
        func unit(_ symbol: String, of quantity: GasLaw.Quantity) throws -> GasUnit {
            try XCTUnwrap(GasUnit.units(of: quantity).first { $0.symbol == symbol })
        }
        XCTAssertEqual(try unit("kPa", of: .pressure).toBase(101.325), 1, accuracy: 1e-12)
        XCTAssertEqual(try unit("mmHg", of: .pressure).fromBase(1), 760, accuracy: 1e-9)
        XCTAssertEqual(try unit("m³", of: .volume).toBase(2), 2000, accuracy: 1e-9)
        XCTAssertEqual(try unit("°F", of: .temperature).toBase(32), 273.15, accuracy: 1e-9)
        XCTAssertEqual(try unit("°F", of: .temperature).fromBase(373.15), 212, accuracy: 1e-9)
        for quantity in GasLaw.Quantity.allCases {
            let base = try XCTUnwrap(GasUnit.units(of: quantity).first)
            XCTAssertEqual(base.toBase(5), 5, "\(quantity)'s first unit is the one GasLaw works in")
            for unit in GasUnit.units(of: quantity) {
                XCTAssertEqual(unit.fromBase(unit.toBase(5)), 5, accuracy: 1e-9, unit.symbol)
            }
        }
    }

    private func convert(_ value: Double, _ from: String, _ to: String, in name: String) throws -> Double {
        let category = try XCTUnwrap(UnitCatalog.categories.first { $0.name == name })
        return UnitCatalog.convert(
            value,
            from: try XCTUnwrap(category.units.first { $0.name == from }),
            to: try XCTUnwrap(category.units.first { $0.name == to }),
            in: category
        )
    }

    func testUnits() throws {
        XCTAssertEqual(UnitCatalog.categories.count, 14)
        XCTAssertEqual(UnitCatalog.categories.reduce(0) { $0 + $1.units.count }, 65)
        XCTAssertEqual(try convert(1, "Mile", "Kilometer", in: "Length"), 1.609344, accuracy: 1e-9)
        XCTAssertEqual(try convert(25, "Celsius", "Fahrenheit", in: "Temperature"), 77, accuracy: 1e-9)
        XCTAssertEqual(try convert(0, "Kelvin", "Celsius", in: "Temperature"), -273.15, accuracy: 1e-9)
        XCTAssertEqual(try convert(-40, "Fahrenheit", "Celsius", in: "Temperature"), -40, accuracy: 1e-9)
    }

    func testTemperatureFormulas() {
        let units = UnitCatalog.temperature.units
        var formulas = Set<String>()
        for from in units {
            for to in units { formulas.insert(UnitCatalog.temperatureFormula(from: from, to: to)) }
        }
        XCTAssertEqual(formulas.count, 9)
        XCTAssertTrue(formulas.contains("°C = (°F − 32) × 5/9"))
    }

    func testTiers() {
        XCTAssertFalse(Tier.free.hasPro)
        XCTAssertTrue(Tier.pro.hasPro)
        XCTAssertTrue(Tier.proPlus.hasPro)
        XCTAssertEqual(Tier.proPlus.rawValue, "pro+")
    }
}
