import Foundation

/// The `LivelyInfo.json` file that describes a wallpaper folder.
///
/// The format comes from Lively Wallpaper, so existing wallpaper folders and zips work as they
/// are. Livepaper adds two optional keys, `Category` and `Source`, which Lively ignores.
nonisolated struct LivelyInfo: Hashable, Sendable {
    /// Lively's wallpaper types, stored as their integer value.
    enum Kind: Int, Sendable {
        case app = 0
        case web = 1
        case webAudio = 2
        case url = 3
        case bizhawk = 4
        case unity = 5
        case godot = 6
        case video = 7
        case gif = 8
        case unityAudio = 9
        case videoStream = 10
        case picture = 11

        /// Whether Livepaper can play this type on a Mac.
        var isSupported: Bool {
            switch self {
            case .web, .webAudio, .url, .video, .gif, .picture:
                return true
            case .app, .bizhawk, .unity, .godot, .unityAudio, .videoStream:
                return false
            }
        }

        var isWeb: Bool {
            self == .web || self == .webAudio || self == .url
        }
    }

    var title: String
    var description: String
    var author: String
    var license: String
    var contact: String
    var kind: Kind
    var fileName: String
    var arguments: String
    var isAbsolutePath: Bool
    var thumbnail: String?
    var preview: String?
    var tags: [String]
    var version: Int
    var category: String?
    var source: String?
}

nonisolated extension LivelyInfo {
    enum ParseError: Error {
        case notAnObject
        case missingFileName
    }

    /// Parses `LivelyInfo.json`.
    ///
    /// Lively reads the file with Newtonsoft.Json, which matches keys without regard to case
    /// and accepts a byte order mark, so files in the wild use both. This parser does the same.
    init(data: Data) throws {
        var data = data
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            data = data.dropFirst(3)
        }
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ParseError.notAnObject
        }
        let values = Dictionary(object.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { first, _ in first })

        func string(_ key: String) -> String? {
            guard let value = values[key] as? String else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        guard let fileName = string("filename") else {
            throw ParseError.missingFileName
        }

        let typeValue = (values["type"] as? NSNumber)?.intValue ?? Kind.web.rawValue
        self.title = string("title") ?? "Untitled"
        self.description = string("desc") ?? ""
        self.author = string("author") ?? ""
        self.license = string("license") ?? ""
        self.contact = string("contact") ?? ""
        self.kind = Kind(rawValue: typeValue) ?? .app
        self.fileName = fileName
        self.arguments = string("arguments") ?? ""
        self.isAbsolutePath = (values["isabsolutepath"] as? Bool) ?? false
        self.thumbnail = string("thumbnail")
        self.preview = string("preview")
        self.tags = (values["tags"] as? [String]) ?? []
        self.version = (values["version"] as? NSNumber)?.intValue ?? 0
        self.category = string("category")
        self.source = string("source")
    }

    /// Writes the info in Lively's key spelling, so Lively can read folders made by Livepaper.
    func encoded() throws -> Data {
        var object: [String: Any] = [
            "AppVersion": "livepaper",
            "Title": title,
            "Desc": description,
            "Author": author,
            "License": license,
            "Contact": contact,
            "Type": kind.rawValue,
            "FileName": fileName,
            "Arguments": arguments,
            "IsAbsolutePath": isAbsolutePath,
            "Tags": tags,
            "Version": version,
        ]
        object["Thumbnail"] = thumbnail
        object["Preview"] = preview
        object["Category"] = category
        object["Source"] = source
        return try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    }
}
