import AppKit

@MainActor
final class AboudiAppDelegate: NSObject, NSApplicationDelegate {
    private let assistantViewModel = AssistantViewModel(
        transcriber: LocalGatewaySpeechTranscriber()
    )
    private var menuBarPanelController: MenuBarPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBarPanelController = MenuBarPanelController(
            assistantViewModel: assistantViewModel
        )
    }
}
