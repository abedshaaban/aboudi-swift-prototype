# Aboudi

Aboudi is a native macOS AI assistant built with SwiftUI and AppKit.

The app currently provides a menu-bar transcription interface backed by the
local TTS gateway. It captures microphone audio as 16 kHz mono PCM, streams it
to the gateway, shows provisional text while you speak, and stores finalized
transcripts as selectable message bubbles.

## Requirements

- macOS 14 or newer
- Xcode 16 or newer. This project was last verified with Xcode 26.5 and Swift 6.3.2.

## Run with Xcode

1. From this directory, run:

   ```sh
   open Aboudi.xcodeproj
   ```

2. In Xcode, select the `Aboudi` scheme and the `My Mac` destination.
3. Press `Command + R`.
4. Look for the waveform icon in the macOS menu bar and click it.

The app is menu-bar-only, so it intentionally does not appear in the Dock.

If Xcode asks for a development team, open the Aboudi target's **Signing & Capabilities** tab and select your Apple developer account. A free personal team is sufficient for local development.

## Local transcription

Aboudi connects to:

```text
ws://127.0.0.1:47829/ws/stt
```

Start the local gateway before selecting **Start Transcribing**:

```sh
cd /Users/abedshaaban/Documents/background-apps/local-tts-gateway
source .venv/bin/activate
python -m uvicorn app.main:app --host 127.0.0.1 --port 47829 --reload
```

The first transcription attempt asks for microphone permission. If the gateway
is unavailable or no STT engine can run, the panel shows the error and returns
to its ready state.

## Build and test from the terminal

This Mac currently has the command-line developer directory set to Command Line Tools. Prefix terminal commands with `DEVELOPER_DIR` so they use the full Xcode installation:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Aboudi.xcodeproj \
  -scheme Aboudi \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/AboudiDerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Run the unit tests with:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Aboudi.xcodeproj \
  -scheme Aboudi \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/AboudiDerivedData \
  CODE_SIGNING_ALLOWED=NO \
  test
```

To make full Xcode the global command-line default instead, run this once:

```sh
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
```

After that, the `DEVELOPER_DIR=...` prefix is no longer needed.

## Structure

```text
Aboudi/
  App/                 Application lifecycle and dependency assembly
  Core/                Domain types with no UI or vendor dependencies
  DesignSystem/        Shared visual tokens
  Features/            User-facing features and presentation state
  Infrastructure/      Microphone, gateway transport, and local storage
  Resources/           App metadata and entitlements
AboudiTests/             Unit tests
```

Transcription is split across three focused components:

- `MicrophonePCMStream` requests permission and produces 16 kHz PCM frames.
- `LocalGatewaySTTClient` owns the local WebSocket protocol.
- `TranscriptionSessionCoordinator` connects audio to the gateway and exposes
  provider-independent transcription events.

Finalized transcripts and typed notes are stored at:

```text
~/Library/Application Support/Aboudi/conversation.json
```

Right-click the menu-bar icon to open or quit Aboudi. A second launch focuses
the existing instance instead of creating another menu-bar process.

## Planned integration boundaries

Future capabilities should be introduced behind focused protocols rather than added directly to the UI:

- `AgentClient` for model requests and streamed responses
- `SpeechTranscribing` for streaming and upload-based speech-to-text
- `SpeechSynthesizing` for streamed text-to-speech
- `ComputerObserving` for screen and accessibility context
- `ComputerActing` for explicitly authorized computer actions

This keeps the UI independent from API vendors and makes permission-sensitive behavior testable.
