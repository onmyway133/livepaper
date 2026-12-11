import AppKit
import Observation

/// Puts wallpapers on the desktop: one `DesktopWindow` per screen, paused when nobody can see it.
@Observable
final class DesktopEngine {
    static let shared = DesktopEngine()

    /// Which wallpaper plays where. Saved, so the desktop comes back after a restart.
    struct Assignment: Codable, Equatable {
        /// The wallpaper on every screen without its own.
        var all: String?
        /// Wallpapers picked for one screen, by `NSScreen.stableID`.
        var screens: [String: String] = [:]

        var isEmpty: Bool { all == nil && screens.isEmpty }
    }

    private(set) var assignment: Assignment {
        didSet { save() }
    }

    /// Paused from the menu bar or the gallery, until the user resumes.
    private(set) var isPausedByUser = false

    let monitor = PlaybackMonitor()

    /// Off only in snapshot mode, so a pretend "playing" state never reaches the saved assignment.
    @ObservationIgnored private var savesAssignment = true
    @ObservationIgnored private var windows: [String: DesktopWindow] = [:]
    @ObservationIgnored private var mouseMonitors: [Any] = []
    @ObservationIgnored private var lastMouseEvent = Date.distantPast
    @ObservationIgnored private var stillTasks: [String: Task<Void, Never>] = [:]
    private static let assignmentKey = "engine.assignment"

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.assignmentKey),
           let saved = try? JSONDecoder().decode(Assignment.self, from: data) {
            assignment = saved
        } else {
            assignment = Assignment()
        }
    }

    // MARK: Start

    func start() {
        monitor.onChange = { [weak self] in self?.updatePlayback() }
        monitor.start()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        }
        startMouseForwarding()
        reload()
    }

    // MARK: Status

    var isRunning: Bool { !assignment.isEmpty }

    var isPaused: Bool { isPausedByUser || monitor.globalReason != nil }

    var statusText: String {
        if !isRunning { return "No live wallpaper" }
        if isPausedByUser { return "Paused" }
        if let reason = monitor.globalReason { return reason.title }
        return "Playing"
    }

    func wallpaperID(for screen: NSScreen) -> String? {
        assignment.screens[screen.stableID] ?? assignment.all
    }

    /// Ids of the wallpapers on any screen now.
    var activeIDs: Set<String> {
        Set(NSScreen.screens.compactMap { wallpaperID(for: $0) })
    }

    // MARK: Changes

    /// Puts the wallpaper on one screen, or on every screen when `screen` is nil.
    func set(_ wallpaper: Wallpaper, on screen: NSScreen? = nil) {
        if let screen {
            assignment.screens[screen.stableID] = wallpaper.id
        } else {
            assignment = Assignment(all: wallpaper.id, screens: [:])
        }
        isPausedByUser = false
        reload()
    }

    /// Takes live wallpapers off one screen, or every screen, and puts the old desktop picture back.
    func stop(on screen: NSScreen? = nil) {
        if let screen {
            if assignment.screens[screen.stableID] != nil, assignment.all == nil {
                assignment.screens[screen.stableID] = nil
            } else {
                // The screen showed the shared wallpaper: keep the others, give this one none.
                for other in NSScreen.screens where other != screen && assignment.screens[other.stableID] == nil {
                    if let all = assignment.all { assignment.screens[other.stableID] = all }
                }
                assignment.all = nil
                assignment.screens[screen.stableID] = nil
            }
            LockScreenService.restoreOriginal(for: screen)
        } else {
            assignment = Assignment()
            NSScreen.screens.forEach(LockScreenService.restoreOriginal(for:))
        }
        reload()
    }

    /// Takes one wallpaper off every screen that shows it, leaving other screens alone.
    func stop(wallpaperID: String) {
        let screens = NSScreen.screens.filter { self.wallpaperID(for: $0) == wallpaperID }
        if screens.count == NSScreen.screens.count {
            stop()
        } else {
            screens.forEach { stop(on: $0) }
        }
    }

    /// Snapshot mode only: shows a wallpaper as playing in the interface, without desktop windows,
    /// without a new desktop picture, and without saving it.
    func showAsPlayingForSnapshot(_ wallpaperID: String) {
        savesAssignment = false
        assignment = Assignment(all: wallpaperID, screens: [:])
    }

    func togglePause() {
        isPausedByUser.toggle()
        updatePlayback()
    }

    /// Sends a changed setting to every screen showing the wallpaper.
    func send(property: String, value: PropertyValue, to wallpaper: Wallpaper) {
        for window in windows.values where window.renderer.wallpaper.id == wallpaper.id {
            window.renderer.send(property: property, value: value)
        }
        NotificationCenter.default.post(name: .wallpaperPropertyChanged, object: nil, userInfo: [
            "wallpaper": wallpaper.id, "property": property, "value": value,
        ])
    }

    /// Rebuilds the windows from the assignment and the connected screens.
    func reload() {
        let library = WallpaperLibrary.shared
        let screens = NSScreen.screens
        let liveIDs = Set(screens.map(\.stableID))

        for (id, window) in windows where !liveIDs.contains(id) {
            window.orderOut(nil)
            windows[id] = nil
        }

        for screen in screens {
            let id = screen.stableID
            guard let wallpaperID = wallpaperID(for: screen),
                  let wallpaper = library.wallpaper(id: wallpaperID), wallpaper.isLocal else {
                windows[id]?.orderOut(nil)
                windows[id] = nil
                continue
            }

            if let window = windows[id], window.renderer.wallpaper == wallpaper {
                window.fit(to: screen)
                continue
            }

            let renderer = WallpaperRendererFactory.make(
                wallpaper,
                values: WallpaperPropertyStore.shared.values(for: wallpaper),
                muted: !Settings.shared.playVideoSound
            )
            if let window = windows[id] {
                window.replace(renderer: renderer)
                window.fit(to: screen)
            } else {
                let window = DesktopWindow(screen: screen, renderer: renderer)
                windows[id] = window
            }
            windows[id]?.orderFront(nil)
            scheduleStill(for: screen)
        }
        updatePlayback()
    }

    private func updatePlayback() {
        for (id, window) in windows {
            let paused = isPaused || monitor.coveredScreens.contains(id)
            window.renderer.setPaused(paused)
        }
    }

    // MARK: Lock screen

    /// Once the wallpaper has drawn, saves a frame as the desktop picture for the lock screen.
    private func scheduleStill(for screen: NSScreen) {
        guard Settings.shared.matchLockScreen else { return }
        let id = screen.stableID
        stillTasks[id]?.cancel()
        stillTasks[id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let window = self?.windows[id],
                  let image = await window.renderer.snapshot() else { return }
            guard let screen = NSScreen.screens.first(where: { $0.stableID == id }) else { return }
            LockScreenService.applyStill(image, to: screen)
        }
    }

    /// Saves a new still for every screen now, after the user changed a setting.
    func refreshStills() {
        NSScreen.screens.filter { windows[$0.stableID] != nil }.forEach(scheduleStill(for:))
    }

    // MARK: Mouse

    /// Interactive wallpapers sit below every window and get no mouse events of their own, so
    /// mouse movement is watched globally (no permission needed for mouse events) and sent in.
    private func startMouseForwarding() {
        let handler: (NSEvent) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.forwardMouse() }
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: handler) {
            mouseMonitors.append(global)
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { event in
            handler(event)
            return event
        }
        if let local {
            mouseMonitors.append(local)
        }
    }

    private func forwardMouse() {
        guard Settings.shared.followMouse, !windows.isEmpty else { return }
        let now = Date()
        guard now.timeIntervalSince(lastMouseEvent) > 1.0 / 60 else { return }
        lastMouseEvent = now

        let location = NSEvent.mouseLocation
        guard let window = windows.values.first(where: { $0.frame.contains(location) }),
              window.renderer.wallpaper.info.kind.isWeb else { return }
        let point = CGPoint(x: location.x - window.frame.minX, y: window.frame.maxY - location.y)
        window.renderer.sendMouse(point, type: "mousemove")
    }

    // MARK: Save

    private func save() {
        guard savesAssignment else { return }
        if let data = try? JSONEncoder().encode(assignment) {
            UserDefaults.standard.set(data, forKey: Self.assignmentKey)
        }
    }
}

extension Notification.Name {
    /// Posted when a wallpaper setting changes, so previews can update. userInfo has
    /// `wallpaper` (id), `property` (name), and `value` (`PropertyValue`).
    static let wallpaperPropertyChanged = Notification.Name("wallpaperPropertyChanged")
}
