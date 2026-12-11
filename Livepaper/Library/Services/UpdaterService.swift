import Sparkle
import SwiftUI

/// Checks GitHub for new versions of Livepaper with Sparkle.
///
/// The feed (`appcast.xml` in the repo) and the public signing key are in `Config/Info.plist`.
@MainActor
final class UpdaterService {
    static let shared = UpdaterService()

    private let controller = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )

    var automaticallyChecksForUpdates: Binding<Bool> {
        Binding(
            get: { self.controller.updater.automaticallyChecksForUpdates },
            set: { self.controller.updater.automaticallyChecksForUpdates = $0 }
        )
    }

    /// Starts the updater. Call once at launch, outside command line jobs.
    func start() {
        controller.startUpdater()
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }
}
