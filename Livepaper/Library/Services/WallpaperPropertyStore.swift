import Foundation
import Observation

/// The settings each wallpaper offers (from its `LivelyProperties.json`) and the values the
/// user picked, saved per wallpaper in `Application Support/Livepaper/Properties`.
@Observable
final class WallpaperPropertyStore {
    static let shared = WallpaperPropertyStore()

    /// Values the user changed, by wallpaper id. Values left at their default aren't stored.
    private var overrides: [String: [String: PropertyValue]] = [:]
    @ObservationIgnored private static var cache: [URL: [WallpaperProperty]] = [:]

    static func properties(for wallpaper: Wallpaper) -> [WallpaperProperty] {
        guard wallpaper.isLocal else { return [] }
        let url = wallpaper.propertiesURL
        if let cached = cache[url] { return cached }
        let properties = (try? Data(contentsOf: url)).map(LivelyProperties.parse) ?? []
        cache[url] = properties
        return properties
    }

    func values(for wallpaper: Wallpaper) -> [String: PropertyValue] {
        let saved = savedValues(for: wallpaper.id)
        var values: [String: PropertyValue] = [:]
        for property in Self.properties(for: wallpaper) where property.sendsValue {
            values[property.id] = saved[property.id] ?? property.defaultValue
        }
        return values
    }

    func value(of property: WallpaperProperty, in wallpaper: Wallpaper) -> PropertyValue {
        savedValues(for: wallpaper.id)[property.id] ?? property.defaultValue
    }

    func set(_ value: PropertyValue, for property: WallpaperProperty, in wallpaper: Wallpaper) {
        var saved = savedValues(for: wallpaper.id)
        if property.control == .button {
            // A button is an event, not a value to keep.
        } else if value == property.defaultValue {
            saved[property.id] = nil
        } else {
            saved[property.id] = value
        }
        overrides[wallpaper.id] = saved
        write(saved, for: wallpaper.id)
        DesktopEngine.shared.send(property: property.id, value: value, to: wallpaper)
    }

    /// Puts every setting of the wallpaper back to the author's default and tells the pages.
    func reset(_ wallpaper: Wallpaper) {
        overrides[wallpaper.id] = [:]
        try? FileManager.default.removeItem(at: fileURL(for: wallpaper.id))
        for property in Self.properties(for: wallpaper) where property.sendsValue {
            DesktopEngine.shared.send(property: property.id, value: property.defaultValue, to: wallpaper)
        }
    }

    func hasChanges(_ wallpaper: Wallpaper) -> Bool {
        !savedValues(for: wallpaper.id).isEmpty
    }

    // MARK: Disk

    private func savedValues(for id: String) -> [String: PropertyValue] {
        if let values = overrides[id] { return values }
        let values = (try? Data(contentsOf: fileURL(for: id)))
            .flatMap { try? JSONDecoder().decode([String: PropertyValue].self, from: $0) } ?? [:]
        overrides[id] = values
        return values
    }

    private func write(_ values: [String: PropertyValue], for id: String) {
        let url = fileURL(for: id)
        if values.isEmpty {
            try? FileManager.default.removeItem(at: url)
        } else if let data = try? JSONEncoder().encode(values) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func fileURL(for id: String) -> URL {
        Paths.properties.appending(path: "\(id).json")
    }
}
