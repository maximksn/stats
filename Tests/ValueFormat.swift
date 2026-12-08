//
//  ValueFormat.swift
//  Tests
//

import XCTest
import Kit

class ValueFormatTests: XCTestCase {
    func testSpeed_autoDecimalsKeepsLegacyOutput() throws {
        let format = ValueFormat()
        for bytes: Int64 in [0, 999, 1_000, 500_000, 2_500_000, 150_000_000, 2_000_000_000, 3_000_000_000_000] {
            for base: DataSizeBase in [.byte, .bit] {
                let legacy = Units(bytes: bytes).getReadableTuple(base: base)
                let new = ValueFormatter.speed(bytes, base: base, format: format)
                XCTAssertEqual(new.value, legacy.0)
                XCTAssertEqual(new.unit, legacy.1)
            }
        }
    }
    
    func testSpeed_autoUnitFixedDecimals() throws {
        let one = ValueFormat(decimals: 1)
        XCTAssertEqual(ValueFormatter.speed(0, base: .byte, format: one).value, "0.0")
        XCTAssertEqual(ValueFormatter.speed(0, base: .byte, format: one).unit, "KB/s")
        XCTAssertEqual(ValueFormatter.speed(1_000, base: .byte, format: one).value, "1.0")
        XCTAssertEqual(ValueFormatter.speed(500_000, base: .byte, format: one).value, "500.0")
        XCTAssertEqual(ValueFormatter.speed(2_500_000, base: .byte, format: one).value, "2.5")
        XCTAssertEqual(ValueFormatter.speed(2_500_000, base: .byte, format: one).unit, "MB/s")
        XCTAssertEqual(ValueFormatter.speed(150_000_000, base: .byte, format: one).value, "150.0")
        
        let two = ValueFormat(decimals: 2)
        XCTAssertEqual(ValueFormatter.speed(2_500_000, base: .byte, format: two).value, "2.50")
        XCTAssertEqual(ValueFormatter.speed(1_250_000, base: .bit, format: two).value, "10.00")
        XCTAssertEqual(ValueFormatter.speed(1_250_000, base: .bit, format: two).unit, "Mb/s")
        
        let zero = ValueFormat(decimals: 0)
        XCTAssertEqual(ValueFormatter.speed(2_500_000, base: .byte, format: zero).value, "3")
        XCTAssertEqual(ValueFormatter.speed(2_400_000, base: .byte, format: zero).value, "2")
    }
    
    func testSpeed_autoUnitRollsOverInsteadOfShowing1000() throws {
        let one = ValueFormat(decimals: 1)
        let rolled = ValueFormatter.speed(999_960, base: .byte, format: one)
        XCTAssertEqual(rolled.value, "1.0")
        XCTAssertEqual(rolled.unit, "MB/s")
        
        let kept = ValueFormatter.speed(999_940, base: .byte, format: one)
        XCTAssertEqual(kept.value, "999.9")
        XCTAssertEqual(kept.unit, "KB/s")
        
        let huge = ValueFormatter.speed(5_000_000_000_000_000, base: .byte, format: one)
        XCTAssertEqual(huge.unit, "TB/s")
        XCTAssertEqual(huge.value, "5000.0")
    }
    
    func testSpeed_fixedUnit() throws {
        let mb = ValueFormat(unit: "MB", decimals: 1)
        XCTAssertEqual(ValueFormatter.speed(0, base: .byte, format: mb).value, "0.0")
        XCTAssertEqual(ValueFormatter.speed(0, base: .byte, format: mb).unit, "MB/s")
        XCTAssertEqual(ValueFormatter.speed(4_000, base: .byte, format: mb).value, "0.0")
        XCTAssertEqual(ValueFormatter.speed(12_340_000, base: .byte, format: mb).value, "12.3")
        XCTAssertEqual(ValueFormatter.speed(1_250_000, base: .bit, format: mb).unit, "Mb/s")
        XCTAssertEqual(ValueFormatter.speed(1_250_000, base: .bit, format: mb).value, "10.0")
        
        // Fixed unit with automatic decimals keeps the previous two-decimal output.
        let legacy = ValueFormat(unit: "MB")
        XCTAssertEqual(ValueFormatter.speed(12_340_000, base: .byte, format: legacy).value, Units(bytes: 12_340_000).getReadableTuple(base: .byte, unit: "MB").0)
    }
    
    func testSize() throws {
        XCTAssertEqual(ValueFormatter.size(1_000, format: ValueFormat(), legacy: "legacy"), "legacy")
        XCTAssertEqual(ValueFormatter.size(12_345_678_901, format: ValueFormat(decimals: 1), legacy: ""), "12.3 GB")
        XCTAssertEqual(ValueFormatter.size(12_345_678_901, format: ValueFormat(decimals: 2), legacy: ""), "12.35 GB")
        XCTAssertEqual(ValueFormatter.size(12_345_678_901, format: ValueFormat(unit: "MB", decimals: 0), legacy: ""), "12346 MB")
        XCTAssertEqual(ValueFormatter.size(8 * 1_073_741_824, kilo: 1_024, format: ValueFormat(decimals: 1), legacy: ""), "8.0 GB")
        XCTAssertEqual(ValueFormatter.size(8 * 1_073_741_824, kilo: 1_024, format: ValueFormat(unit: "GB"), legacy: ""), "8.0 GB")
        XCTAssertEqual(ValueFormatter.size(-5, format: ValueFormat(decimals: 0), legacy: ""), "0 KB")
    }
    
    func testPercentage() throws {
        XCTAssertEqual(ValueFormatter.percentage(0.427, decimals: nil), "43")
        XCTAssertEqual(ValueFormatter.percentage(0.427, decimals: 0), "43")
        XCTAssertEqual(ValueFormatter.percentage(0.427, decimals: 1), "42.7")
        XCTAssertEqual(ValueFormatter.percentage(0.05, decimals: 2), "5.00")
        XCTAssertEqual(ValueFormatter.percentage(1, decimals: 1), "100.0")
    }
    
    func testNumber() throws {
        XCTAssertEqual(ValueFormatter.number(1234.5, decimals: 1), "1234.5")
        XCTAssertEqual(ValueFormatter.number(0.006, decimals: 2), "0.01")
        XCTAssertEqual(ValueFormatter.number(-0.01, decimals: 1), "0.0")
        XCTAssertEqual(ValueFormatter.number(3, decimals: 9), "3.000")
        XCTAssertEqual(ValueFormatter.number(.nan, decimals: 1), "0.0")
    }
    
    func testTemplate() throws {
        XCTAssertEqual(ValueFormatter.template(for: "1.2 MB/s"), "888.8 MB/s")
        XCTAssertEqual(ValueFormatter.template(for: "45°"), "888°")
        XCTAssertEqual(ValueFormatter.template(for: "1234.56 KB/s"), "8888.88 KB/s")
        XCTAssertEqual(ValueFormatter.template(for: "F: 3.4 GB"), "F: 888.8 GB")
        XCTAssertEqual(ValueFormatter.template(for: "Idle"), "Idle")
    }
    
    func testUnitVariants() throws {
        XCTAssertEqual(ValueFormatter.unitVariants(of: "1.2 MB/s"), ["1.2 KB/s", "1.2 MB/s", "1.2 GB/s", "1.2 TB/s"])
        XCTAssertEqual(ValueFormatter.unitVariants(of: "117.7 MB"), ["117.7 KB", "117.7 MB", "117.7 GB", "117.7 TB"])
        XCTAssertEqual(ValueFormatter.unitVariants(of: "5 Mb/s"), ["5 Kb/s", "5 Mb/s", "5 Gb/s", "5 Tb/s"])
        XCTAssertEqual(ValueFormatter.unitVariants(of: "45°"), [])
        XCTAssertEqual(ValueFormatter.unitVariants(of: "MBP"), [])
    }
    
    func testDecimalsAreClamped() throws {
        XCTAssertEqual(ValueFormat(decimals: 7).decimals, ValueFormat.maxDecimals)
        XCTAssertEqual(ValueFormat(decimals: -1).decimals, 0)
        XCTAssertNil(ValueFormat(unit: "PB").fixedUnit)
        XCTAssertNil(ValueFormat(unit: "byte").fixedUnit)
        XCTAssertEqual(ValueFormat(unit: "GB").fixedUnit, SizeUnit.GB)
    }
    
    func testStoreRoundTripAndSharedKeys() throws {
        let module = "ValueFormatTests\(UUID().uuidString)"
        let sharedUnit = "\(module)_speedUnit"
        Store.shared.set(key: sharedUnit, value: "GB")
        
        let store = ValueFormatStore(module: module, widget: .speed, sharedUnitKey: sharedUnit)
        defer {
            [sharedUnit, "\(store.prefix)Decimals", "\(store.prefix)Width", "\(store.prefix)Monospaced"].forEach { Store.shared.remove($0) }
        }
        var format = store.load()
        XCTAssertEqual(format.unit, "GB")
        XCTAssertNil(format.decimals)
        XCTAssertEqual(format.width, .fit)
        XCTAssertFalse(format.monospacedDigits)
        
        format.unit = "MB"
        format.decimals = 2
        format.width = .reserve
        format.monospacedDigits = true
        store.save(format)
        
        XCTAssertEqual(store.load(), format)
        XCTAssertEqual(Store.shared.string(key: sharedUnit, defaultValue: ""), "MB")
        
        format.decimals = nil
        store.save(format)
        XCTAssertNil(store.load().decimals)
    }
}

// MARK: - Rendering

/// Draws the real widgets offscreen with a sweep of values and checks that a
/// reserved width never changes. Set TEST_RUNNER_VF_RENDER_DIR to also get PNGs.
class ValueFormatRenderTests: XCTestCase {
    private let module = "ValueFormatRenderTests"
    private var keys: [String] = []
    
    override func tearDown() {
        self.keys.forEach { Store.shared.remove($0) }
        self.keys.removeAll()
        super.tearDown()
    }
    
    private func set(_ widget: widget_t, _ format: ValueFormat, title: String) {
        // Network and Disk keep the unit in their existing module-wide setting.
        let unitKey = widget == .speed ? "\(title)_speedUnit" : nil
        let store = ValueFormatStore(module: title, widget: widget, sharedUnitKey: unitKey)
        store.save(format)
        self.keys += [unitKey ?? "\(store.prefix)Unit", "\(store.prefix)Decimals", "\(store.prefix)Width", "\(store.prefix)Monospaced"]
    }
    
    private func render(_ view: WidgetWrapper) -> (width: CGFloat, image: NSImage) {
        view.appearance = NSAppearance(named: .darkAqua)
        let first = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: first)
        let width = view.shadowSize.width
        view.setFrameSize(NSSize(width: width, height: view.frame.height))
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: rep)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(rep)
        return (width, image)
    }
    
    private func save(_ rows: [(String, NSImage)], name: String) {
        guard let dir = ProcessInfo.processInfo.environment["VF_RENDER_DIR"] else { return }
        let labelWidth: CGFloat = 330
        let rowHeight: CGFloat = 26
        let width = labelWidth + (rows.map { $0.1.size.width }.max() ?? 0) + 20
        let sheet = NSImage(size: NSSize(width: width, height: rowHeight * CGFloat(rows.count)))
        sheet.lockFocus()
        NSColor(white: 0.12, alpha: 1).setFill()
        NSRect(origin: .zero, size: sheet.size).fill()
        for (i, row) in rows.enumerated() {
            let y = sheet.size.height - rowHeight * CGFloat(i + 1)
            NSAttributedString(string: row.0, attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular),
                .foregroundColor: NSColor.lightGray
            ]).draw(at: NSPoint(x: 6, y: y + 7))
            NSColor(white: 0.25, alpha: 1).setFill()
            NSRect(x: labelWidth, y: y + 2, width: row.1.size.width, height: rowHeight - 4).fill()
            row.1.draw(at: NSPoint(x: labelWidth, y: y + (rowHeight - row.1.size.height) / 2), from: .zero, operation: .sourceOver, fraction: 1)
        }
        sheet.unlockFocus()
        guard let tiff = sheet.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
    
    private let speeds: [(Int64, Int64)] = [
        (0, 0), (900, 120), (12_345, 3_210), (456_789, 98_765), (999_960, 1_000), (1_234_567, 45_678),
        (23_456_789, 1_234_567), (123_456_789, 9_876_543), (1_500_000_000, 12_000_000)
    ]
    
    func testSpeedWidget() throws {
        var rows: [(String, NSImage)] = []
        let cases: [(String, ValueFormat, Bool)] = [
            ("auto, legacy", ValueFormat(), false),
            ("auto, 1 dec, reserve, mono", ValueFormat(decimals: 1, width: .reserve, monospacedDigits: true), true),
            ("MB, 2 dec, reserve, mono", ValueFormat(unit: "MB", decimals: 2, width: .reserve, monospacedDigits: true), true),
            ("MB, legacy (2 dec, fit)", ValueFormat(unit: "MB"), false),
            ("MB, 0 dec, reserve, mono, no units", ValueFormat(unit: "MB", decimals: 0, width: .reserve, monospacedDigits: true), true)
        ]
        for (i, c) in cases.enumerated() {
            let title = "\(self.module)Speed\(i)"
            self.set(.speed, c.1, title: title)
            if c.0.hasSuffix("no units") {
                Store.shared.set(key: "\(title)_speed_units", value: false)
                self.keys.append("\(title)_speed_units")
            }
            let widget = SpeedWidget(title: title, config: nil)
            widget.maxValue = 2_000_000_000
            var widths: Set<CGFloat> = []
            for (input, output) in self.speeds {
                widget.setValue(input: input, output: output)
                let r = self.render(widget)
                widths.insert(r.width)
                rows.append(("\(c.0)  \(input)/\(output)", r.image))
            }
            if c.2 {
                XCTAssertEqual(widths.count, 1, "\(c.0): width changed: \(widths.sorted())")
            }
        }
        self.save(rows, name: "speed")
    }
    
    func testMemoryWidget() throws {
        var rows: [(String, NSImage)] = []
        let cases: [(String, ValueFormat, Bool)] = [
            ("auto, legacy", ValueFormat(), false),
            ("auto, 1 dec, reserve, mono", ValueFormat(decimals: 1, width: .reserve, monospacedDigits: true), true),
            ("GB, 2 dec, reserve, mono", ValueFormat(unit: "GB", decimals: 2, width: .reserve, monospacedDigits: true), true)
        ]
        let values: [(Int64, Int64)] = [(1_073_741_824, 33_285_996_544), (9_663_676_416, 24_696_061_952), (123_456_789, 34_236_281_651)]
        for (i, c) in cases.enumerated() {
            let title = "\(self.module)Memory\(i)"
            self.set(.memory, c.1, title: title)
            let widget = MemoryWidget(title: title, config: nil)
            var widths: Set<CGFloat> = []
            for (free, used) in values {
                let legacy = (Units(bytes: free).getReadableMemory(style: .memory), Units(bytes: used).getReadableMemory(style: .memory))
                widget.setValue(free: free, used: used, kilo: 1_024, legacy: legacy, usedPercentage: 0.5)
                let r = self.render(widget)
                widths.insert(r.width)
                rows.append(("\(c.0)  \(legacy.0) / \(legacy.1)", r.image))
            }
            if c.2 {
                XCTAssertEqual(widths.count, 1, "\(c.0): width changed: \(widths.sorted())")
            }
        }
        self.save(rows, name: "memory")
    }
    
    func testMiniWidget() throws {
        var rows: [(String, NSImage)] = []
        let cases: [(String, ValueFormat, Bool)] = [
            ("legacy", ValueFormat(), false),
            ("1 dec, mono", ValueFormat(decimals: 1, monospacedDigits: true), true)
        ]
        for (i, c) in cases.enumerated() {
            let title = "\(self.module)Mini\(i)"
            self.set(.mini, c.1, title: title)
            let widget = Mini(title: title, config: nil)
            var widths: Set<CGFloat> = []
            for value in [0.0, 0.054, 0.4567, 0.999, 1.0] {
                widget.setValue(value)
                let r = self.render(widget)
                widths.insert(r.width)
                rows.append(("\(c.0)  \(value)", r.image))
            }
            if c.2 {
                XCTAssertEqual(widths.count, 1, "\(c.0): width changed: \(widths.sorted())")
            }
        }
        self.save(rows, name: "mini")
    }
    
    func testStackWidget() throws {
        var rows: [(String, NSImage)] = []
        let cases: [(String, ValueFormat, Bool)] = [
            ("fit (legacy sticky)", ValueFormat(), false),
            ("reserve, mono", ValueFormat(width: .reserve, monospacedDigits: true), true)
        ]
        let values: [[String]] = [["9°", "5.1W"], ["45°", "12W"], ["99°", "0.4W"], ["101°", "120W"]]
        for (i, c) in cases.enumerated() {
            let title = "\(self.module)Stack\(i)"
            self.set(.stack, c.1, title: title)
            let widget = StackWidget(title: title, config: nil)
            var widths: Set<CGFloat> = []
            for set in values {
                widget.setValues(set.enumerated().map { Stack_t(key: "\(title)\($0.offset)", value: $0.element) })
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
                let r = self.render(widget)
                widths.insert(r.width)
                rows.append(("\(c.0)  \(set.joined(separator: " "))", r.image))
            }
            if c.2 {
                XCTAssertEqual(widths.count, 1, "\(c.0): width changed: \(widths.sorted())")
            }
            (0..<2).forEach { self.keys.append("stack_\(title)\($0)_index") }
        }
        self.save(rows, name: "stack")
    }
}
