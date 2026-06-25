import AppKit
import Foundation

@MainActor
final class SingleInstanceCoordinator {
    static let showPanelNotification = Notification.Name(
        "com.abedshaaban.aboudi.show-panel"
    )

    func shouldContinueLaunching() -> Bool {
        let environment = ProcessInfo.processInfo.environment
        if environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil {
            return true
        }

        guard let bundleIdentifier = Bundle.main.bundleIdentifier else {
            return true
        }

        let currentProcessIdentifier = ProcessInfo.processInfo.processIdentifier
        guard let existingApplication = NSRunningApplication
            .runningApplications(withBundleIdentifier: bundleIdentifier)
            .first(where: {
                $0.processIdentifier != currentProcessIdentifier
            })
        else {
            return true
        }

        DistributedNotificationCenter.default().postNotificationName(
            Self.showPanelNotification,
            object: bundleIdentifier
        )
        existingApplication.activate()
        return false
    }
}
