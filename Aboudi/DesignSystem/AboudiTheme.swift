import SwiftUI

enum AboudiTheme {
    enum ColorToken {
        static let panelBackground = Color(
            red: 0.055,
            green: 0.059,
            blue: 0.070
        )
        static let elevatedBackground = Color.white.opacity(0.065)
        static let border = Color.white.opacity(0.10)
        static let primaryText = Color.white.opacity(0.96)
        static let secondaryText = Color.white.opacity(0.62)
        static let tertiaryText = Color.white.opacity(0.38)
        static let accent = Color(
            red: 0.48,
            green: 0.58,
            blue: 1.00
        )
        static let ready = Color(
            red: 0.39,
            green: 0.88,
            blue: 0.64
        )
    }

    enum Radius {
        static let panel: CGFloat = 22
        static let control: CGFloat = 13
    }
}

