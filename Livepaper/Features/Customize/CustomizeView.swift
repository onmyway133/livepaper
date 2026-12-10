import SFSafeSymbols
import SwiftUI

/// The settings a wallpaper offers, with a live preview. Changes reach the desktop right away.
struct CustomizeView: View {
    let wallpaper: Wallpaper
    @Environment(\.dismiss) private var dismiss
    private var store: WallpaperPropertyStore { .shared }

    var body: some View {
        VStack(spacing: 0) {
            WallpaperPreview(wallpaper: wallpaper)
                .frame(height: 270)
                .clipShape(.rect(cornerRadius: 16, style: .continuous))
                .padding([.horizontal, .top], 20)

            Form {
                ForEach(sections, id: \.title) { section in
                    Section(section.title) {
                        ForEach(section.properties) { property in
                            PropertyRow(property: property, wallpaper: wallpaper)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            HStack {
                Button("Reset to Defaults") {
                    store.reset(wallpaper)
                }
                .disabled(!store.hasChanges(wallpaper))
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .padding(20)
        }
        .frame(width: 560, height: 720)
        .navigationTitle(wallpaper.title)
    }

    /// Lively uses `label` controls as headings; each starts a new section.
    private var sections: [(title: String, properties: [WallpaperProperty])] {
        var result: [(title: String, properties: [WallpaperProperty])] = []
        var title = wallpaper.title
        var current: [WallpaperProperty] = []
        for property in WallpaperPropertyStore.properties(for: wallpaper) {
            if property.control == .label {
                if !current.isEmpty { result.append((title, current)) }
                title = property.text
                current = []
            } else {
                current.append(property)
            }
        }
        if !current.isEmpty { result.append((title, current)) }
        return result
    }
}

/// One wallpaper setting as a native control.
private struct PropertyRow: View {
    let property: WallpaperProperty
    let wallpaper: Wallpaper
    private var store: WallpaperPropertyStore { .shared }

    var body: some View {
        control
            .help(property.help)
    }

    @ViewBuilder
    private var control: some View {
        switch property.control {
        case .slider(let min, let max, let step):
            LabeledContent {
                HStack(spacing: 10) {
                    Slider(value: binding(\.double), in: min...max, step: step)
                    Text(format(value.double, step: step))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .trailing)
                }
            } label: {
                label
            }
        case .checkbox:
            Toggle(isOn: binding(\.bool)) { label }
        case .color:
            ColorPicker(selection: colorBinding, supportsOpacity: false) { label }
        case .dropdown(let items):
            LabeledContent {
                OptionPopoverButton(
                    options: items.enumerated().map { PopoverOption(value: $0.offset, title: $0.element) },
                    selection: Binding(
                        get: { Int(value.double) },
                        set: { store.set(.number(Double($0)), for: property, in: wallpaper) }
                    )
                )
            } label: {
                label
            }
        case .folderDropdown(let folder, let filter):
            LabeledContent {
                OptionPopoverButton(
                    options: files(in: folder, filter: filter).map { PopoverOption(value: $0, title: $0) },
                    selection: Binding(
                        get: { value.string },
                        set: { store.set(.string($0), for: property, in: wallpaper) }
                    )
                )
            } label: {
                label
            }
        case .textbox:
            TextField(text: binding(\.string)) { label }
        case .button:
            LabeledContent {
                Button(property.text) {
                    store.set(.bool(true), for: property, in: wallpaper)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
            } label: {
                EmptyView()
            }
        case .label:
            EmptyView()
        }
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(property.text)
            if !property.help.isEmpty {
                Text(property.help)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }

    private var value: PropertyValue {
        store.value(of: property, in: wallpaper)
    }

    private func binding<T>(_ keyPath: KeyPath<PropertyValue, T>) -> Binding<T> {
        Binding(
            get: { value[keyPath: keyPath] },
            set: { newValue in
                let wrapped: PropertyValue = switch newValue {
                case let number as Double: .number(number)
                case let flag as Bool: .bool(flag)
                case let text as String: .string(text)
                default: value
                }
                store.set(wrapped, for: property, in: wallpaper)
            }
        )
    }

    private var colorBinding: Binding<Color> {
        Binding(
            get: { Color(hex: value.string) ?? .white },
            set: { store.set(.string($0.hexString), for: property, in: wallpaper) }
        )
    }

    private func format(_ number: Double, step: Double) -> String {
        step >= 1 ? String(Int(number.rounded())) : String(format: "%.\(step >= 0.1 ? 1 : 2)f", number)
    }

    private func files(in folder: String, filter: String) -> [String] {
        let directory = wallpaper.folder.appending(path: folder)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        let extensions = filter.split(separator: "|").compactMap { pattern -> String? in
            let ext = pattern.split(separator: ".").last.map(String.init)
            return ext == "*" ? nil : ext?.lowercased()
        }
        return names.filter { name in
            !name.hasPrefix(".") && (extensions.isEmpty || extensions.contains((name as NSString).pathExtension.lowercased()))
        }.sorted()
    }
}

extension Color {
    /// Reads `#RRGGBB` or `#RRGGBBAA`, the format Lively's color control uses.
    init?(hex: String) {
        let digits = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard digits.count == 6 || digits.count == 8, let number = UInt64(digits, radix: 16) else { return nil }
        let hasAlpha = digits.count == 8
        let red = Double((number >> (hasAlpha ? 24 : 16)) & 0xFF) / 255
        let green = Double((number >> (hasAlpha ? 16 : 8)) & 0xFF) / 255
        let blue = Double((number >> (hasAlpha ? 8 : 0)) & 0xFF) / 255
        let alpha = hasAlpha ? Double(number & 0xFF) / 255 : 1
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    var hexString: String {
        let color = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return String(format: "#%02X%02X%02X", Int(color.redComponent * 255), Int(color.greenComponent * 255), Int(color.blueComponent * 255))
    }
}
