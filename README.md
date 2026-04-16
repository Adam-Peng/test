# Angela

Angela is a native iPhone smart camera app with real AVFoundation capture, local Qwen VLM guidance, and Core Image post-capture edits.

## Build

```bash
open Angela.xcodeproj
```

## Simulator tests

```bash
scripts/run_simulator_tests.sh
```

## Runtime artifacts

V1 device builds expect bundled GGUF artifacts listed in `Vendor/ARTIFACTS.md`.

## iOS target

This checkout currently builds against the installed iOS 26.2 SDK. Local device verification should use iOS 26.3 hardware when available, but the Xcode project deployment target remains `26.2` until the toolchain ships a newer SDK.
