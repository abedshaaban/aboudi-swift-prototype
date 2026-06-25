import SwiftUI

@main
struct AboudiApp: App {
    @NSApplicationDelegateAdaptor(AboudiAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

