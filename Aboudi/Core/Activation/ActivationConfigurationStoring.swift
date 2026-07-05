import Foundation

@MainActor
protocol ActivationConfigurationStoring {
    func loadUserName() -> String
    func saveUserName(_ userName: String)
    func loadWakeName() -> String
    func saveWakeName(_ wakeName: String)
    func loadAppearanceMode() -> AboudiAppearanceMode
    func saveAppearanceMode(_ appearanceMode: AboudiAppearanceMode)
}
