import Foundation

/// A value a wallpaper setting holds, sent to the page as `livelyPropertyListener(name, value)`.
nonisolated enum PropertyValue: Hashable, Sendable, Codable {
    case number(Double)
    case bool(Bool)
    case string(String)

    init?(any value: Any?) {
        switch value {
        case let number as NSNumber:
            // JSONSerialization gives booleans as NSNumber too; tell them apart by type.
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .bool(number.boolValue)
            } else {
                self = .number(number.doubleValue)
            }
        case let string as String:
            self = .string(string)
        default:
            return nil
        }
    }

    /// The value as a JavaScript literal.
    var javaScript: String {
        switch self {
        case .number(let value):
            if value.isFinite == false { return "0" }
            return value == value.rounded() && abs(value) < 1e15 ? String(Int(value)) : String(value)
        case .bool(let value):
            return value ? "true" : "false"
        case .string(let value):
            let data = (try? JSONSerialization.data(withJSONObject: [value], options: [.fragmentsAllowed])) ?? Data("[\"\"]".utf8)
            let array = String(decoding: data, as: UTF8.self)
            return String(array.dropFirst().dropLast())
        }
    }

    var double: Double {
        switch self {
        case .number(let value): value
        case .bool(let value): value ? 1 : 0
        case .string(let value): Double(value) ?? 0
        }
    }

    var bool: Bool {
        switch self {
        case .bool(let value): value
        case .number(let value): value != 0
        case .string(let value): value == "true"
        }
    }

    var string: String {
        switch self {
        case .string(let value): value
        case .number(let value): String(value)
        case .bool(let value): String(value)
        }
    }
}

/// One control from `LivelyProperties.json`.
nonisolated struct WallpaperProperty: Identifiable, Hashable, Sendable {
    enum Control: Hashable, Sendable {
        case slider(min: Double, max: Double, step: Double)
        case checkbox
        case color
        case dropdown(items: [String])
        case folderDropdown(folder: String, filter: String)
        case textbox
        case button
        case label
    }

    /// The key in the JSON file, which is also the name passed to the page.
    let id: String
    let control: Control
    let text: String
    let help: String
    let defaultValue: PropertyValue

    /// Whether the control carries a value to send at load (labels and buttons don't).
    var sendsValue: Bool {
        switch control {
        case .label, .button: false
        default: true
        }
    }
}

nonisolated enum LivelyProperties {
    /// Parses `LivelyProperties.json`, keeping the controls in file order.
    static func parse(_ data: Data) -> [WallpaperProperty] {
        var data = data
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            data = data.dropFirst(3)
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        let order = topLevelKeys(in: data)
        let keys = order.filter { object[$0] != nil } + object.keys.filter { !order.contains($0) }.sorted()

        return keys.compactMap { key in
            guard let entry = object[key] as? [String: Any], let type = entry["type"] as? String else {
                return nil
            }
            let text = (entry["text"] as? String) ?? key
            let help = (entry["help"] as? String) ?? ""
            let value = PropertyValue(any: entry["value"])

            switch type {
            case "slider":
                let min = (entry["min"] as? NSNumber)?.doubleValue ?? 0
                let max = (entry["max"] as? NSNumber)?.doubleValue ?? 100
                let step = (entry["step"] as? NSNumber)?.doubleValue ?? 1
                return WallpaperProperty(id: key, control: .slider(min: min, max: max, step: step), text: text, help: help, defaultValue: .number(value?.double ?? min))
            case "checkbox":
                return WallpaperProperty(id: key, control: .checkbox, text: text, help: help, defaultValue: .bool(value?.bool ?? false))
            case "color":
                return WallpaperProperty(id: key, control: .color, text: text, help: help, defaultValue: .string(value?.string ?? "#FFFFFF"))
            case "dropdown", "scalerDropdown":
                let items = (entry["items"] as? [String]) ?? []
                return WallpaperProperty(id: key, control: .dropdown(items: items), text: text, help: help, defaultValue: .number(value?.double ?? 0))
            case "folderDropdown":
                let folder = (entry["folder"] as? String) ?? ""
                let filter = (entry["filter"] as? String) ?? "*.*"
                return WallpaperProperty(id: key, control: .folderDropdown(folder: folder, filter: filter), text: text, help: help, defaultValue: .string(value?.string ?? ""))
            case "textbox":
                return WallpaperProperty(id: key, control: .textbox, text: text, help: help, defaultValue: .string(value?.string ?? ""))
            case "button":
                let title = (entry["value"] as? String) ?? text
                return WallpaperProperty(id: key, control: .button, text: title, help: help, defaultValue: .bool(true))
            case "label":
                let title = (entry["value"] as? String) ?? text
                return WallpaperProperty(id: key, control: .label, text: title, help: help, defaultValue: .string(title))
            default:
                return nil
            }
        }
    }

    /// The keys of the top-level JSON object in the order they appear.
    ///
    /// `JSONSerialization` returns an unordered dictionary, but the order of the controls is
    /// the order the wallpaper's author wants them shown.
    static func topLevelKeys(in data: Data) -> [String] {
        let bytes = [UInt8](data)
        var keys: [String] = []
        var depth = 0
        var index = 0
        var expectingKey = false

        while index < bytes.count {
            let byte = bytes[index]
            switch byte {
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                depth += 1
                expectingKey = byte == UInt8(ascii: "{") && depth == 1
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                depth -= 1
            case UInt8(ascii: ","):
                expectingKey = depth == 1
            case UInt8(ascii: "\""):
                var end = index + 1
                var buffer: [UInt8] = []
                while end < bytes.count, bytes[end] != UInt8(ascii: "\"") {
                    if bytes[end] == UInt8(ascii: "\\"), end + 1 < bytes.count {
                        buffer.append(bytes[end])
                        end += 1
                    }
                    buffer.append(bytes[end])
                    end += 1
                }
                if expectingKey, depth == 1 {
                    let raw = "\"" + String(decoding: buffer, as: UTF8.self) + "\""
                    if let key = (try? JSONSerialization.jsonObject(with: Data(raw.utf8), options: [.fragmentsAllowed])) as? String {
                        keys.append(key)
                    }
                    expectingKey = false
                }
                index = end
            default:
                break
            }
            index += 1
        }
        return keys
    }
}
