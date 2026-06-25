import AppKit
import SwiftUI

struct AboudiPanelView: View {
    @ObservedObject var assistantViewModel: AssistantViewModel
    let closePanel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()
                .overlay(AboudiTheme.ColorToken.border)

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            composer
        }
        .frame(width: 372, height: 430)
        .background(
            RoundedRectangle(
                cornerRadius: AboudiTheme.Radius.panel,
                style: .continuous
            )
            .fill(AboudiTheme.ColorToken.panelBackground)
            .overlay(
                RoundedRectangle(
                    cornerRadius: AboudiTheme.Radius.panel,
                    style: .continuous
                )
                .stroke(AboudiTheme.ColorToken.border, lineWidth: 1)
            )
        )
        .clipShape(
            RoundedRectangle(
                cornerRadius: AboudiTheme.Radius.panel,
                style: .continuous
            )
        )
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(AboudiTheme.ColorToken.accent.opacity(0.18))

                Image(systemName: "waveform")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AboudiTheme.ColorToken.accent)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text("Aboudi")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AboudiTheme.ColorToken.primaryText)

                HStack(spacing: 5) {
                    Circle()
                        .fill(phaseColor)
                        .frame(width: 6, height: 6)

                    Text(phaseLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AboudiTheme.ColorToken.secondaryText)
                }
            }

            Spacer()

            Button(action: closePanel) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AboudiTheme.ColorToken.secondaryText)
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.055))
                    )
            }
            .buttonStyle(.plain)
            .help("Close")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var content: some View {
        VStack(spacing: 18) {
            Spacer()

            ZStack {
                Circle()
                    .fill(AboudiTheme.ColorToken.accent.opacity(0.10))
                    .frame(width: 92, height: 92)

                Circle()
                    .stroke(
                        AboudiTheme.ColorToken.accent.opacity(0.22),
                        lineWidth: 1
                    )
                    .frame(width: 68, height: 68)

                Image(systemName: "sparkles")
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(AboudiTheme.ColorToken.accent)
            }

            VStack(spacing: 7) {
                Text("What can I help with?")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(AboudiTheme.ColorToken.primaryText)

                Text(contentDescription)
                    .font(.system(size: 12.5))
                    .foregroundStyle(AboudiTheme.ColorToken.secondaryText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 270)
            }

            Spacer()

            Text("Native macOS interface · Capabilities coming next")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(AboudiTheme.ColorToken.tertiaryText)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }

    private var composer: some View {
        HStack(spacing: 10) {
            TextField(
                "Ask Aboudi anything",
                text: $assistantViewModel.draft
            )
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(AboudiTheme.ColorToken.primaryText)
            .onSubmit(assistantViewModel.submitDraft)

            Button(action: assistantViewModel.submitDraft) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(
                        assistantViewModel.canSubmitDraft
                            ? Color.white
                            : AboudiTheme.ColorToken.tertiaryText
                    )
                    .frame(width: 30, height: 30)
                    .background(
                        Circle()
                            .fill(
                                assistantViewModel.canSubmitDraft
                                    ? AboudiTheme.ColorToken.accent
                                    : Color.white.opacity(0.06)
                            )
                    )
            }
            .buttonStyle(.plain)
            .disabled(!assistantViewModel.canSubmitDraft)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(
                cornerRadius: AboudiTheme.Radius.control,
                style: .continuous
            )
            .fill(AboudiTheme.ColorToken.elevatedBackground)
            .overlay(
                RoundedRectangle(
                    cornerRadius: AboudiTheme.Radius.control,
                    style: .continuous
                )
                .stroke(AboudiTheme.ColorToken.border, lineWidth: 1)
            )
        )
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
    }

    private var contentDescription: String {
        if let latestRequest = assistantViewModel.latestRequest {
            return "Captured locally: “\(latestRequest)”\nThe agent connection will be added in a later step."
        }

        return "The application shell is ready. We can shape the interface before connecting voice, models, or computer access."
    }

    private var phaseLabel: String {
        switch assistantViewModel.phase {
        case .ready:
            return "Ready"
        case .listening:
            return "Listening"
        case .thinking:
            return "Thinking"
        case .speaking:
            return "Speaking"
        }
    }

    private var phaseColor: Color {
        switch assistantViewModel.phase {
        case .ready:
            return AboudiTheme.ColorToken.ready
        case .listening:
            return .red
        case .thinking:
            return AboudiTheme.ColorToken.accent
        case .speaking:
            return .orange
        }
    }
}

