import AppKit

@MainActor
final class AboudiAppDelegate: NSObject, NSApplicationDelegate {
    private let assistantViewModel: AssistantViewModel
    private let singleInstanceCoordinator = SingleInstanceCoordinator()
    private var menuBarPanelController: MenuBarPanelController?

    override init() {
        let conversationStore = JSONConversationStore()
        try? conversationStore.clearMessages()

        let transcriber = TranscriptionSessionCoordinator(
            audioSource: MicrophonePCMStream(),
            gatewayClient: LocalGatewaySTTClient()
        )
        assistantViewModel = AssistantViewModel(
            transcriber: transcriber,
            conversationStore: conversationStore
        )
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard singleInstanceCoordinator.shouldContinueLaunching() else {
            NSApplication.shared.terminate(nil)
            return
        }

        menuBarPanelController = MenuBarPanelController(
            assistantViewModel: assistantViewModel,
            quitApplication: { [weak self] in
                self?.quitApplication()
            }
        )

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(showPanelFromDuplicateLaunch),
            name: SingleInstanceCoordinator.showPanelNotification,
            object: Bundle.main.bundleIdentifier
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        DistributedNotificationCenter.default().removeObserver(self)
        assistantViewModel.shutdown(removingConversationHistory: true)
    }

    @objc
    private func showPanelFromDuplicateLaunch(
        _ notification: Notification
    ) {
        menuBarPanelController?.showPanel()
    }

    private func quitApplication() {
        assistantViewModel.shutdown(removingConversationHistory: true)
        NSApplication.shared.terminate(nil)
    }
}
