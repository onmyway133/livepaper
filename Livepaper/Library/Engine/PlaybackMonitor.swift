import AppKit
import IOKit.ps

/// Watches the things that should pause wallpapers: a window covering a screen, battery power,
/// Low Power Mode, a locked screen, or a sleeping display.
@Observable
final class PlaybackMonitor {
    enum Reason: Equatable {
        case battery
        case lowPower
        case locked

        var title: String {
            switch self {
            case .battery: "Paused on battery"
            case .lowPower: "Paused in Low Power Mode"
            case .locked: "Paused while locked"
            }
        }
    }

    /// Why every screen is paused, if one applies.
    private(set) var globalReason: Reason?
    /// Screens an app window covers.
    private(set) var coveredScreens: Set<String> = []

    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var isLocked = false
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    func start() {
        guard timer == nil else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()

        observers = [
            workspace.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setLocked(true) }
            },
            workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setLocked(false) }
            },
            workspace.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setLocked(true) }
            },
            workspace.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setLocked(false) }
            },
            distributed.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setLocked(true) }
            },
            distributed.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setLocked(false) }
            },
        ]

        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        check()
    }

    func check() {
        let settings = Settings.shared
        var reason: Reason?
        if isLocked {
            reason = .locked
        } else if settings.pauseInLowPowerMode, ProcessInfo.processInfo.isLowPowerModeEnabled {
            reason = .lowPower
        } else if settings.pauseOnBattery, Self.isOnBattery {
            reason = .battery
        }

        let covered = settings.pauseWhenCovered ? Self.coveredScreens() : []
        guard reason != globalReason || covered != coveredScreens else { return }
        globalReason = reason
        coveredScreens = covered
        onChange?()
    }

    private func setLocked(_ locked: Bool) {
        isLocked = locked
        check()
    }

    static var isOnBattery: Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? else {
            return false
        }
        return type == kIOPSBatteryPowerValue
    }

    /// Screens where a normal app window covers almost all of the screen, such as a full screen
    /// or zoomed app. Reads only window bounds, which needs no permission.
    static func coveredScreens() -> Set<String> {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let windows: [CGRect] = list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  (info[kCGWindowOwnerPID as String] as? Int32) != ownPID,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0.1,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else {
                return nil
            }
            return rect
        }

        var covered = Set<String>()
        for screen in NSScreen.screens {
            let frame = screen.cgFrame
            let area = frame.width * frame.height
            let isCovered = windows.contains { window in
                let overlap = window.intersection(frame)
                return !overlap.isNull && overlap.width * overlap.height >= area * 0.9
            }
            if isCovered {
                covered.insert(screen.stableID)
            }
        }
        return covered
    }
}
