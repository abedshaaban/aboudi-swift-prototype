import AppKit
import SwiftUI

nonisolated enum AboudiAppearanceMode: String, CaseIterable, Sendable {
    case light
    case dark

    var colorScheme: ColorScheme {
        switch self {
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    var toggleIconName: String {
        switch self {
        case .light:
            return "moon.fill"
        case .dark:
            return "sun.max.fill"
        }
    }

    var toggleHelpText: String {
        switch self {
        case .light:
            return "Switch to dark mode"
        case .dark:
            return "Switch to light mode"
        }
    }
}

enum AboudiTheme {
    enum ColorToken {
        static let panelBackground = dynamicColor(
            light: NSColor(
                red: 0.965,
                green: 0.970,
                blue: 0.982,
                alpha: 1
            ),
            dark: NSColor(
                red: 0.055,
                green: 0.059,
                blue: 0.070,
                alpha: 1
            )
        )
        static let elevatedBackground = dynamicColor(
            light: NSColor(
                red: 0.910,
                green: 0.920,
                blue: 0.945,
                alpha: 1
            ),
            dark: NSColor(white: 1, alpha: 0.065)
        )
        static let controlBackground = dynamicColor(
            light: NSColor(
                red: 0.935,
                green: 0.942,
                blue: 0.960,
                alpha: 1
            ),
            dark: NSColor(white: 1, alpha: 0.080)
        )
        static let controlMutedBackground = dynamicColor(
            light: NSColor(
                red: 0.890,
                green: 0.900,
                blue: 0.925,
                alpha: 1
            ),
            dark: NSColor(white: 1, alpha: 0.060)
        )
        static let border = dynamicColor(
            light: NSColor(white: 0, alpha: 0.115),
            dark: NSColor(white: 1, alpha: 0.10)
        )
        static let primaryText = dynamicColor(
            light: NSColor(white: 0.070, alpha: 0.96),
            dark: NSColor(white: 1, alpha: 0.96)
        )
        static let secondaryText = dynamicColor(
            light: NSColor(white: 0.120, alpha: 0.66),
            dark: NSColor(white: 1, alpha: 0.62)
        )
        static let tertiaryText = dynamicColor(
            light: NSColor(white: 0.150, alpha: 0.48),
            dark: NSColor(white: 1, alpha: 0.46)
        )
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

        private static func dynamicColor(
            light: NSColor,
            dark: NSColor
        ) -> Color {
            Color(
                nsColor: NSColor(name: nil) { appearance in
                    let match = appearance.bestMatch(
                        from: [.aqua, .darkAqua]
                    )
                    return match == .aqua ? light : dark
                }
            )
        }
    }

    enum Radius {
        static let panel: CGFloat = 22
        static let control: CGFloat = 13
    }
}
