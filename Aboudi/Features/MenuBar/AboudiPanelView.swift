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

            transcriptionControl
            composer
        }
        .frame(width: 400, height: 560)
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
            .disabled(assistantViewModel.isTranscribing)
            .help(
                assistantViewModel.isTranscribing
                    ? "Stop transcribing before closing"
                    : "Close"
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var content: some View {
        Group {
            if assistantViewModel.messages.isEmpty
                && assistantViewModel.liveTranscript.isEmpty {
                emptyState
            } else {
                transcriptList
            }
        }
        .overlay(alignment: .bottom) {
            if let displayedError {
                errorBanner(displayedError)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Spacer()

            ZStack {
                Circle()
                    .fill(AboudiTheme.ColorToken.accent.opacity(0.10))
                    .frame(width: 86, height: 86)

                Circle()
                    .stroke(
                        AboudiTheme.ColorToken.accent.opacity(0.22),
                        lineWidth: 1
                    )
                    .frame(width: 64, height: 64)

                Image(systemName: "waveform")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(AboudiTheme.ColorToken.accent)
            }

            VStack(spacing: 7) {
                Text("Turn speech into text")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(AboudiTheme.ColorToken.primaryText)

                Text(
                    "Start transcribing, then speak naturally. "
                        + "Your words will appear here as messages."
                )
                .font(.system(size: 12.5))
                .foregroundStyle(AboudiTheme.ColorToken.secondaryText)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 285)
            }

            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }

    private var transcriptList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .trailing, spacing: 10) {
                    ForEach(assistantViewModel.messages) { message in
                        messageBubble(message)
                            .id(message.id)
                    }

                    if !assistantViewModel.liveTranscript.isEmpty {
                        liveTranscriptBubble
                            .id("live-transcript")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 58)
            }
            .scrollIndicators(.hidden)
            .onChange(of: assistantViewModel.messages.count) {
                scrollToLatest(using: proxy)
            }
            .onChange(of: assistantViewModel.liveTranscript) {
                scrollToLatest(using: proxy)
            }
        }
    }

    private func messageBubble(_ message: ConversationMessage) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(
                    systemName: message.source == .microphone
                        ? "mic.fill"
                        : "keyboard"
                )
                Text(message.source == .microphone ? "Transcribed" : "Typed")
            }
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(Color.white.opacity(0.52))

            Text(message.text)
                .font(.system(size: 13))
                .foregroundStyle(AboudiTheme.ColorToken.primaryText)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: 318, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AboudiTheme.ColorToken.accent.opacity(0.18))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(
                            AboudiTheme.ColorToken.accent.opacity(0.24),
                            lineWidth: 1
                        )
                )
        )
    }

    private var liveTranscriptBubble: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color.red)
                    .frame(width: 6, height: 6)

                Text("Listening")
            }
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(Color.white.opacity(0.58))

            Text(assistantViewModel.liveTranscript)
                .font(.system(size: 13))
                .foregroundStyle(AboudiTheme.ColorToken.primaryText.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: 318, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
        )
    }

    private var transcriptionControl: some View {
        Button(action: assistantViewModel.toggleTranscription) {
            HStack(spacing: 8) {
                if assistantViewModel.isConnecting
                    || assistantViewModel.isStoppingTranscription {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                } else {
                    Image(
                        systemName: assistantViewModel.isTranscribing
                            ? "stop.fill"
                            : "mic.fill"
                    )
                    .font(.system(size: 11, weight: .bold))
                }

                Text(transcriptionButtonLabel)
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(
                RoundedRectangle(
                    cornerRadius: AboudiTheme.Radius.control,
                    style: .continuous
                )
                .fill(
                    assistantViewModel.isTranscribing
                        ? Color.red.opacity(0.82)
                        : AboudiTheme.ColorToken.accent
                )
            )
        }
        .buttonStyle(.plain)
        .disabled(
            assistantViewModel.isConnecting
                || assistantViewModel.isStoppingTranscription
        )
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    private var composer: some View {
        HStack(spacing: 10) {
            TextField(
                "Type a note or message",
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

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)

            Text(message)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(AboudiTheme.ColorToken.primaryText)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.black.opacity(0.84))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(Color.orange.opacity(0.35), lineWidth: 1)
                )
        )
    }

    private func scrollToLatest(using proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.18)) {
            if !assistantViewModel.liveTranscript.isEmpty {
                proxy.scrollTo("live-transcript", anchor: .bottom)
            } else if let lastMessage = assistantViewModel.messages.last {
                proxy.scrollTo(lastMessage.id, anchor: .bottom)
            }
        }
    }

    private var transcriptionButtonLabel: String {
        if assistantViewModel.isConnecting {
            return "Connecting to local gateway…"
        }
        if assistantViewModel.isStoppingTranscription {
            return "Finishing transcription…"
        }
        return assistantViewModel.isTranscribing
            ? "Stop Transcribing"
            : "Start Transcribing"
    }

    private var displayedError: String? {
        assistantViewModel.transcriptionError
            ?? assistantViewModel.persistenceError
    }

    private var phaseLabel: String {
        if assistantViewModel.isConnecting {
            return "Connecting"
        }
        if assistantViewModel.isStoppingTranscription {
            return "Finishing"
        }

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
