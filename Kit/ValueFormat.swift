//
//  ValueFormat.swift
//  Kit
//
//  One way to configure how a widget prints its numbers in the menu bar:
//  unit, number of decimals, reserved width and monospaced digits.
//
//  Every option defaults to the widget's previous behaviour, so nothing
//  changes for a user who never opens the "Value format" section.
//

import Cocoa

// MARK: - Model

public struct ValueFormat: Equatable {
    public enum Width: String {
        case fit
        case reserve
    }
    
    public enum Field: CaseIterable {
        case unit
        case decimals
        case width
        case monospaced
    }
    
    public static let autoKey = "auto"
    public static let maxDecimals = 3
    
    /// "auto" or a `SizeUnit` key (KB, MB, GB, TB). Only used by byte-based values.
    public var unit: String = ValueFormat.autoKey
    /// `nil` keeps the widget's original rounding rules.
    public var decimals: Int?
    public var width: Width = .fit
    public var monospacedDigits: Bool = false
    
    public init(unit: String = ValueFormat.autoKey, decimals: Int? = nil, width: Width = .fit, monospacedDigits: Bool = false) {
        self.unit = unit
        self.decimals = decimals.map { min(max($0, 0), ValueFormat.maxDecimals) }
        self.width = width
        self.monospacedDigits = monospacedDigits
    }
    
    public var fixedUnit: SizeUnit? {
        self.unit == ValueFormat.autoKey ? nil : SizeUnit.allCases.first(where: { $0.key == self.unit && $0 != .byte })
    }
    
    public func font(ofSize size: CGFloat, weight: NSFont.Weight) -> NSFont {
        self.monospacedDigits ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    }
}

// MARK: - Storage

/// Reads and writes a widget's `ValueFormat` under `<module>_<widget>_format*` keys.
/// A setting that already existed before (the module-wide speed unit of Network and Disk,
/// the Stack widget's monospaced font switch) is passed as a shared key: it is read and
/// written there instead, so the old and the new control are one and the same setting.
public struct ValueFormatStore {
    public let prefix: String
    public var sharedUnitKey: String?
    public var sharedMonospacedKey: String?
    
    public init(module: String, widget: widget_t, sharedUnitKey: String? = nil, sharedMonospacedKey: String? = nil) {
        self.prefix = "\(module)_\(widget.rawValue)_format"
        self.sharedUnitKey = sharedUnitKey
        self.sharedMonospacedKey = sharedMonospacedKey
    }
    
    private var unitKey: String { self.sharedUnitKey ?? "\(self.prefix)Unit" }
    private var monospacedKey: String { self.sharedMonospacedKey ?? "\(self.prefix)Monospaced" }
    
    public func load(defaults: ValueFormat = ValueFormat()) -> ValueFormat {
        var format = defaults
        
        format.unit = ValueFormat.normalizedUnit(Store.shared.string(key: self.unitKey, defaultValue: defaults.unit))
        
        let decimals = Store.shared.string(key: "\(self.prefix)Decimals", defaultValue: defaults.decimals.map { "\($0)" } ?? ValueFormat.autoKey)
        format.decimals = Int(decimals).map { min(max($0, 0), ValueFormat.maxDecimals) }
        
        format.width = ValueFormat.Width(rawValue: Store.shared.string(key: "\(self.prefix)Width", defaultValue: defaults.width.rawValue)) ?? defaults.width
        format.monospacedDigits = Store.shared.bool(key: self.monospacedKey, defaultValue: defaults.monospacedDigits)
        
        return format
    }
    
    public func save(_ format: ValueFormat) {
        Store.shared.set(key: self.unitKey, value: format.unit)
        Store.shared.set(key: "\(self.prefix)Decimals", value: format.decimals.map { "\($0)" } ?? ValueFormat.autoKey)
        Store.shared.set(key: "\(self.prefix)Width", value: format.width.rawValue)
        Store.shared.set(key: self.monospacedKey, value: format.monospacedDigits)
    }
}

extension ValueFormat {
    static func normalizedUnit(_ key: String) -> String {
        if let unit = SizeUnit.allCases.first(where: { $0.key.lowercased() == key.lowercased() && $0 != .byte }) {
            return unit.key
        }
        return ValueFormat.autoKey
    }
}

// MARK: - Formatting

public enum ValueFormatter {
    private static let prefixes: [String] = ["K", "M", "G", "T"]
    
    /// Formats a number with exactly `decimals` fraction digits, "." as separator and no grouping.
    /// Halves round away from zero (2.5 → "3"), the same way the unit is picked.
    public static func number(_ value: Double, decimals: Int) -> String {
        let digits = min(max(decimals, 0), ValueFormat.maxDecimals)
        guard value.isFinite else { return String(format: "%.\(digits)f", 0.0) }
        let factor = pow(10, Double(digits))
        var rounded = (value * factor).rounded(.toNearestOrAwayFromZero) / factor
        if rounded == 0 {
            rounded = 0
        }
        return String(format: "%.\(digits)f", rounded)
    }
    
    /// Network and disk speed. With `decimals == nil` it returns exactly what
    /// `Units.getReadableTuple` returned before, so existing setups look the same.
    public static func speed(_ bytes: Int64, base: DataSizeBase, format: ValueFormat) -> (value: String, unit: String) {
        guard let decimals = format.decimals else {
            return Units(bytes: bytes).getReadableTuple(base: base, unit: format.unit)
        }
        
        let suffix = base == .byte ? "B" : "b"
        let value = Double(bytes) * (base == .byte ? 1 : 8)
        
        if let unit = format.fixedUnit {
            return (self.number(value / self.divisor(unit, kilo: 1_000), decimals: decimals), "\(unit.key.prefix(1))\(suffix)/s")
        }
        
        let (scaled, prefix) = self.scale(value, kilo: 1_000, decimals: decimals, minimumIndex: 0)
        return (self.number(scaled, decimals: decimals), "\(prefix)\(suffix)/s")
    }
    
    /// A byte count such as free or used memory. `legacy` is the string the module used to show,
    /// returned unchanged while the format has no unit and no decimals set.
    public static func size(_ bytes: Int64, kilo: Double = 1_000, format: ValueFormat, legacy: String) -> String {
        guard format.decimals != nil || format.fixedUnit != nil else { return legacy }
        let decimals = format.decimals ?? 1
        let value = Double(max(bytes, 0))
        
        if let unit = format.fixedUnit {
            return "\(self.number(value / self.divisor(unit, kilo: kilo), decimals: decimals)) \(unit.key)"
        }
        
        let (scaled, prefix) = self.scale(value, kilo: kilo, decimals: decimals, minimumIndex: 0)
        return "\(self.number(scaled, decimals: decimals)) \(prefix)B"
    }
    
    /// A percentage given as a fraction (0.42 → "42"). `nil` decimals keeps the old truncation.
    public static func percentage(_ fraction: Double, decimals: Int?) -> String {
        guard let decimals else {
            return "\(Int(fraction.rounded(toPlaces: 2) * 100))"
        }
        return self.number(fraction * 100, decimals: decimals)
    }
    
    /// Converts a Celsius reading to the unit chosen in the app settings.
    public static func temperatureValue(_ celsius: Double) -> Double {
        Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: UnitTemperature.current).value
    }
    
    /// The widest string a value of this shape can turn into: every digit becomes "8" and the
    /// integer part is padded to `integerDigits`. Measuring it reserves room for any value up to that size.
    public static func template(for string: String, integerDigits: Int = 3) -> String {
        var result = ""
        var run = 0
        var padded = false
        
        func flush() {
            if run > 0 && !padded {
                result += String(repeating: "8", count: max(0, integerDigits - run))
                padded = true
            }
            if run > 0 {
                result += String(repeating: "8", count: run)
            }
            run = 0
        }
        
        for char in string {
            if char.isASCII && char.isNumber {
                run += 1
            } else {
                flush()
                result.append(char)
            }
        }
        flush()
        return result
    }
    
    /// The same string with every other size prefix (KB/MB/GB/TB, KB/s, Mb/s, …), so a column
    /// with an automatic unit reserves room for the widest label before it is ever shown.
    public static func unitVariants(of string: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "(?<=[0-9 ])[KMGT](?=[Bb](/s)?\\b)") else { return [] }
        let range = NSRange(string.startIndex..., in: string)
        guard regex.firstMatch(in: string, range: range) != nil else { return [] }
        return self.prefixes.map { regex.stringByReplacingMatches(in: string, range: range, withTemplate: $0) }
    }
    
    private static func divisor(_ unit: SizeUnit, kilo: Double) -> Double {
        switch unit {
        case .KB: return kilo
        case .MB: return pow(kilo, 2)
        case .GB: return pow(kilo, 3)
        case .TB: return pow(kilo, 4)
        default: return 1
        }
    }
    
    /// Picks the largest prefix that keeps the rounded value below 1000.
    private static func scale(_ value: Double, kilo: Double, decimals: Int, minimumIndex: Int) -> (Double, String) {
        let factor = pow(10, Double(decimals))
        var index = minimumIndex
        var scaled = value / pow(kilo, Double(index + 1))
        while index < self.prefixes.count - 1 && (scaled * factor).rounded(.toNearestOrAwayFromZero) / factor >= 1_000 {
            index += 1
            scaled = value / pow(kilo, Double(index + 1))
        }
        return (scaled, self.prefixes[index])
    }
}

// MARK: - Reserved width

/// Keeps a widget column from shrinking and growing as values change.
/// In `.reserve` mode the width is the widest of the current text, its template
/// and anything seen before; it is reset when the format changes.
public final class ReservedWidth {
    private var widths: [String: CGFloat] = [:]
    private let lock = NSLock()
    
    public init() {}
    
    public func reset() {
        self.lock.lock()
        self.widths.removeAll()
        self.lock.unlock()
    }
    
    /// - Parameters:
    ///   - key: the column (e.g. "input", "output", a sensor key).
    ///   - strings: the strings that will be drawn in this column now.
    ///   - extra: other strings the column may show, e.g. other unit labels.
    ///   - attributes: the attributes used to draw them.
    ///   - minimum: the widget's previous fixed width, kept as a floor.
    public func width(_ key: String, strings: [String], extra: [String] = [], attributes: [NSAttributedString.Key: Any], minimum: CGFloat = 0) -> CGFloat {
        var candidates = strings
        candidates += strings.map { ValueFormatter.template(for: $0) }
        candidates += (strings + extra).flatMap { ValueFormatter.unitVariants(of: $0) }.map { ValueFormatter.template(for: $0) }
        candidates += extra.map { ValueFormatter.template(for: $0) }
        let measured = candidates.map { NSAttributedString(string: $0, attributes: attributes).size().width.rounded(.up) }.max() ?? 0
        
        self.lock.lock()
        defer { self.lock.unlock() }
        let width = max(minimum, measured, self.widths[key] ?? 0)
        self.widths[key] = width
        return width
    }
}

// MARK: - Settings section

/// The "Value format" section shown in a widget's settings. A widget lists the
/// fields that make sense for it; the callback receives the saved format.
public final class ValueFormatSettings: NSObject {
    private let store: ValueFormatStore
    private var format: ValueFormat
    private let callback: (ValueFormat) -> Void
    
    public static let units: [KeyValue_t] = [
        KeyValue_t(key: ValueFormat.autoKey, value: "Auto"),
        KeyValue_t(key: SizeUnit.KB.key, value: "KB"),
        KeyValue_t(key: SizeUnit.MB.key, value: "MB"),
        KeyValue_t(key: SizeUnit.GB.key, value: "GB"),
        KeyValue_t(key: SizeUnit.TB.key, value: "TB")
    ]
    public static let decimals: [KeyValue_t] = [KeyValue_t(key: ValueFormat.autoKey, value: "Auto")] +
        (0...ValueFormat.maxDecimals).map { KeyValue_t(key: "\($0)", value: "\($0)") }
    public static let widths: [KeyValue_t] = [
        KeyValue_t(key: ValueFormat.Width.fit.rawValue, value: "Fit to value"),
        KeyValue_t(key: ValueFormat.Width.reserve.rawValue, value: "Reserve space")
    ]
    
    public init(store: ValueFormatStore, format: ValueFormat, callback: @escaping (ValueFormat) -> Void) {
        self.store = store
        self.format = format
        self.callback = callback
        super.init()
    }
    
    public func section(_ fields: [ValueFormat.Field]) -> PreferencesSection {
        var rows: [PreferencesRow] = []
        if fields.contains(.unit) {
            rows.append(PreferencesRow(localizedString("Unit"), component: self.select(
                #selector(self.changeUnit), items: ValueFormatSettings.units, selected: self.format.unit
            )))
        }
        if fields.contains(.decimals) {
            rows.append(PreferencesRow(localizedString("Decimal places"), component: self.select(
                #selector(self.changeDecimals), items: ValueFormatSettings.decimals,
                selected: self.format.decimals.map { "\($0)" } ?? ValueFormat.autoKey
            )))
        }
        if fields.contains(.width) {
            rows.append(PreferencesRow(localizedString("Width"), component: self.select(
                #selector(self.changeWidth), items: ValueFormatSettings.widths, selected: self.format.width.rawValue
            )))
        }
        if fields.contains(.monospaced) {
            let toggle = NSSwitch()
            toggle.heightAnchor.constraint(equalToConstant: 25).isActive = true
            toggle.controlSize = .mini
            toggle.state = self.format.monospacedDigits ? .on : .off
            toggle.target = self
            toggle.action = #selector(self.toggleMonospaced)
            rows.append(PreferencesRow(localizedString("Monospaced digits"), component: toggle))
        }
        return PreferencesSection(title: localizedString("Value format"), rows)
    }
    
    private func select(_ action: Selector, items: [KeyValue_t], selected: String) -> NSPopUpButton {
        let select = NSPopUpButton(frame: NSRect(x: 0, y: 4, width: 50, height: 28))
        select.target = self
        select.action = action
        let menu = NSMenu()
        for item in items {
            let menuItem = NSMenuItem(title: localizedString(item.value), action: nil, keyEquivalent: "")
            menuItem.representedObject = item.key
            menu.addItem(menuItem)
        }
        select.menu = menu
        if let index = items.firstIndex(where: { $0.key == selected }) {
            select.selectItem(at: index)
        }
        return select
    }
    
    private func apply(_ change: (inout ValueFormat) -> Void) {
        change(&self.format)
        self.store.save(self.format)
        self.callback(self.format)
    }
    
    @objc private func changeUnit(_ sender: NSPopUpButton) {
        guard let key = sender.selectedItem?.representedObject as? String else { return }
        self.apply { $0.unit = ValueFormat.normalizedUnit(key) }
    }
    
    @objc private func changeDecimals(_ sender: NSPopUpButton) {
        guard let key = sender.selectedItem?.representedObject as? String else { return }
        self.apply { $0.decimals = Int(key) }
    }
    
    @objc private func changeWidth(_ sender: NSPopUpButton) {
        guard let key = sender.selectedItem?.representedObject as? String else { return }
        self.apply { $0.width = ValueFormat.Width(rawValue: key) ?? .fit }
    }
    
    @objc private func toggleMonospaced(_ sender: NSControl) {
        let state = controlState(sender)
        self.apply { $0.monospacedDigits = state }
    }
}
