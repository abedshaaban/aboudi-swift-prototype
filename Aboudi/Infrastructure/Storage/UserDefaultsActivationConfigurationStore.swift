import Foundation

@MainActor
final class UserDefaultsActivationConfigurationStore:
    ActivationConfigurationStoring {
    private let userDefaults: UserDefaults
    private let userNameKey = "identity.userName"
    private let wakeNameKey = "activation.wakeName"
    private let appearanceModeKey = "appearance.mode"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func loadUserName() -> String {
        userDefaults.string(forKey: userNameKey) ?? ""
    }

    func saveUserName(_ userName: String) {
        userDefaults.set(userName, forKey: userNameKey)
    }

    func loadWakeName() -> String {
        userDefaults.string(forKey: wakeNameKey) ?? ""
    }

    func saveWakeName(_ wakeName: String) {
        userDefaults.set(wakeName, forKey: wakeNameKey)
    }

    func loadAppearanceMode() -> AboudiAppearanceMode {
        guard let rawValue = userDefaults.string(forKey: appearanceModeKey),
              let appearanceMode = AboudiAppearanceMode(rawValue: rawValue)
        else {
            return .dark
        }
        return appearanceMode
    }

    func saveAppearanceMode(_ appearanceMode: AboudiAppearanceMode) {
        userDefaults.set(appearanceMode.rawValue, forKey: appearanceModeKey)
    }
}
