import XCTest
@testable import HomeSensorPlot

final class PrometheusExporterTests: XCTestCase {
    func testEscapeLabel() {
        XCTAssertEqual(PrometheusExporter.escapeLabel(#"a\b"c"#), #"a\\b\"c"#)
        XCTAssertEqual(PrometheusExporter.escapeLabel("line\nbreak"), #"line\nbreak"#)
    }

    func testFormatValueSpecials() {
        XCTAssertEqual(PrometheusExporter.formatValue(.nan), "NaN")
        XCTAssertEqual(PrometheusExporter.formatValue(.infinity), "+Inf")
        XCTAssertEqual(PrometheusExporter.formatValue(-.infinity), "-Inf")
        XCTAssertEqual(PrometheusExporter.formatValue(21.5), "21.5")
    }

    func testRenderMetricsIncludesLabelsAndSkipsBlocked() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HomeSensorPlotTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try SampleStore(directory: dir)
        try store.upsertSensor(
            SensorRecord(
                id: "live-1",
                homeName: "Home",
                roomName: "Office",
                accessoryName: #"Cayla's "Sensor""#,
                serviceName: "Temp",
                characteristicType: "HMCharacteristicTypeCurrentTemperature",
                metricName: "homekit_temperature_celsius",
                unit: "celsius",
                isHidden: false,
                isBlocked: false,
                autoDiscovered: true,
                lastValue: nil,
                lastUpdated: nil
            )
        )
        try store.upsertSensor(
            SensorRecord(
                id: "blocked-1",
                homeName: "Home",
                roomName: "Office",
                accessoryName: "Blocked",
                serviceName: "Temp",
                characteristicType: "HMCharacteristicTypeCurrentTemperature",
                metricName: "homekit_temperature_celsius",
                unit: "celsius",
                isHidden: false,
                isBlocked: true,
                autoDiscovered: true,
                lastValue: nil,
                lastUpdated: nil
            )
        )
        try store.insertSample(sensorID: "live-1", timestamp: Date(), value: 21.25)
        try store.insertSample(sensorID: "blocked-1", timestamp: Date(), value: 99)

        let text = try PrometheusExporter.renderMetrics(store: store)
        XCTAssertTrue(text.contains("homekit_temperature_celsius{"))
        XCTAssertTrue(text.contains(#"accessory="Cayla's \"Sensor\"""#))
        XCTAssertTrue(text.contains("21.25"))
        XCTAssertFalse(text.contains("Blocked"))
    }

    func testRenderMetricsDropsStaleReadings() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HomeSensorPlotTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try SampleStore(directory: dir)
        for id in ["fresh", "dead"] {
            try store.upsertSensor(
                SensorRecord(
                    id: id,
                    homeName: "Home",
                    roomName: "Office",
                    accessoryName: id,
                    serviceName: "Temp",
                    characteristicType: "HMCharacteristicTypeCurrentTemperature",
                    metricName: "homekit_temperature_celsius",
                    unit: "celsius",
                    isHidden: false,
                    isBlocked: false,
                    autoDiscovered: true,
                    lastValue: nil,
                    lastUpdated: nil
                )
            )
        }
        let now = Date()
        try store.insertSample(sensorID: "fresh", timestamp: now.addingTimeInterval(-60), value: 20)
        try store.insertSample(sensorID: "dead", timestamp: now.addingTimeInterval(-3_600), value: 30)

        let text = try PrometheusExporter.renderMetrics(store: store, now: now, staleAfter: 600)
        XCTAssertTrue(text.contains(#"accessory="fresh""#))
        XCTAssertFalse(text.contains(#"accessory="dead""#))

        let everything = try PrometheusExporter.renderMetrics(store: store, now: now)
        XCTAssertTrue(everything.contains(#"accessory="dead""#))
    }
}
