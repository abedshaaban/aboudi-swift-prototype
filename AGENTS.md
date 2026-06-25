# Aboudi Engineering Guide

## Product

Aboudi is a native macOS AI assistant. It starts as a menu-bar app and will later support streamed speech, model responses, screen context, and explicitly authorized computer actions.

## Architecture

- SwiftUI owns view composition.
- AppKit is used only where macOS-specific window behavior requires it.
- `App/` owns lifecycle and dependency assembly.
- `Core/` contains domain types without UI or API-provider dependencies.
- `Features/` contains feature views and presentation models.
- `Infrastructure/` will contain API, audio, storage, and operating-system adapters when they are introduced.
- Provider-specific code must conform to a capability protocol. Views must not call REST APIs, sockets, audio engines, or accessibility APIs directly.
- UI-observable state is isolated to the main actor.
- Async work should use structured concurrency.

## Current behavior

The application has no agent or audio integration yet. It creates a menu-bar status item and opens a custom floating panel containing the initial Aboudi interface shell.

## Build

Open `Aboudi.xcodeproj`, select the `Aboudi` scheme, and run on `My Mac`.

For a non-signing terminal verification:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Aboudi.xcodeproj \
  -scheme Aboudi \
  -destination 'platform=macOS' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## Conventions

- Prefer clear names over abbreviations.
- Keep permission requests tied to a user action and explain why each permission is needed.
- Do not store API secrets in the app bundle or source tree.
- Add tests around state transitions and parsing before connecting external services.
- Keep the app sandbox decision explicit. It is currently disabled because future accessibility and broad computer-control capabilities are incompatible with a conventional sandboxed design.

