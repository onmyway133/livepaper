import AppKit

/// A borderless window at desktop level, below the desktop icons, covering one screen on every Space.
final class DesktopWindow: NSWindow {
    let screenID: String
    private(set) var renderer: any WallpaperRenderer

    init(screen: NSScreen, renderer: any WallpaperRenderer) {
        self.screenID = screen.stableID
        self.renderer = renderer
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)

        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        ignoresMouseEvents = true
        isOpaque = true
        hasShadow = false
        backgroundColor = .black
        isReleasedWhenClosed = false
        animationBehavior = .none
        contentView = renderer
        setFrame(screen.frame, display: false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func replace(renderer: any WallpaperRenderer) {
        self.renderer = renderer
        contentView = renderer
    }

    func fit(to screen: NSScreen) {
        setFrame(screen.frame, display: true)
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    /// An id that stays the same for a display across launches and reconnections.
    var stableID: String {
        if let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue(),
           let string = CFUUIDCreateString(nil, uuid) as String? {
            return string
        }
        return String(displayID)
    }

    /// The screen's frame in Core Graphics coordinates: origin at the top left of the main display.
    var cgFrame: CGRect {
        let mainHeight = NSScreen.screens.first?.frame.height ?? frame.height
        return CGRect(x: frame.minX, y: mainHeight - frame.maxY, width: frame.width, height: frame.height)
    }
}
