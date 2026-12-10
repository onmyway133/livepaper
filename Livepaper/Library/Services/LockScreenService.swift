import AppKit

/// Sets a still frame of the live wallpaper as the desktop picture.
///
/// macOS offers apps no way to put an animated picture on the lock screen. It shows the desktop
/// picture there, so a matching still frame is the closest supported match. The picture the user
/// had before is saved and put back when Livepaper stops.
enum LockScreenService {
    private static let originalsKey = "lockScreen.originalPictures"

    static func applyStill(_ image: NSImage, to screen: NSScreen) {
        guard let data = jpegData(image) else { return }
        let id = screen.stableID
        rememberOriginal(for: screen)

        // A new file name each time: macOS keeps showing the old picture when the path doesn't change.
        let url = Paths.stills.appending(path: "\(id)-\(Int(Date().timeIntervalSince1970)).jpg")
        do {
            try data.write(to: url, options: .atomic)
            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [
                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
                .allowClipping: true,
            ])
            removeOldStills(for: id, keeping: url)
        } catch {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// Puts back the desktop picture the screen had before Livepaper changed it.
    static func restoreOriginal(for screen: NSScreen) {
        let id = screen.stableID
        var originals = UserDefaults.standard.dictionary(forKey: originalsKey) as? [String: String] ?? [:]
        guard let path = originals[id] else { return }
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: url.path) {
            try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
        }
        originals[id] = nil
        UserDefaults.standard.set(originals, forKey: originalsKey)
        removeOldStills(for: id, keeping: nil)
    }

    private static func rememberOriginal(for screen: NSScreen) {
        let id = screen.stableID
        var originals = UserDefaults.standard.dictionary(forKey: originalsKey) as? [String: String] ?? [:]
        guard originals[id] == nil,
              let current = NSWorkspace.shared.desktopImageURL(for: screen),
              !current.path.hasPrefix(Paths.stills.path) else {
            return
        }
        originals[id] = current.path
        UserDefaults.standard.set(originals, forKey: originalsKey)
    }

    private static func removeOldStills(for id: String, keeping: URL?) {
        let files = (try? FileManager.default.contentsOfDirectory(at: Paths.stills, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.lastPathComponent.hasPrefix(id) && file.lastPathComponent != keeping?.lastPathComponent {
            try? FileManager.default.removeItem(at: file)
        }
    }

    static func jpegData(_ image: NSImage, quality: Double = 0.9) -> Data? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        return rep.representation(using: .jpeg, properties: [.compressionFactor: quality])
    }
}
