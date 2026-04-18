# Angela Device Verification

Current project deployment target: iOS 26.2.

Preferred validation target: physical devices running iOS 26.3 or newer when available.

## Required checks

- Install a development build with bundled `Qwen3.5-0.8B-Q4_K_M.gguf` and `mmproj-F16.gguf`.
- Launch app from SpringBoard.
- Grant camera permission.
- Confirm real camera preview appears.
- Switch front/back cameras twice and confirm preview remains live.
- Confirm live guidance changes after pointing the camera at a bright scene, dark scene, and backlit subject.
- Capture a photo.
- Confirm review/editor opens with crop, LUT, exposure, white-balance, highlight/shadow recipe values.
- Save edited image.
- Confirm Photos contains a new edited image and original capture is not overwritten.
- Run for three minutes and record thermal state changes and UI responsiveness.

## Debug Dashboard Verification

- Launch Angela on device.
- Triple-finger tap on the camera screen.
- Confirm the diagnostics dashboard opens.
- Confirm the snapshot sections show current thermal state, low power mode, last camera access state, and runtime config values.
- Capture a photo and confirm the event log records `capture_started` and `capture_completed`.
- Open the editor and save once successfully.
- Confirm the event log records `save_started`, `save_render_completed`, and `save_completed`.
- Tap the copy button, paste into Notes, and confirm the pasted report includes snapshot sections, raw payloads, and full file paths.
- Tap the clear-log button and confirm events clear while snapshot values remain visible.

## Matrix

| Device | iOS | Back wide | Front | Ultra-wide/telephoto | Live VLM | Save | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| iPhone 17-class | iOS 26.3 | Pending | Pending | Pending | Pending | Pending | Pending |
| Newer Pro device | iOS 26.3+ | Pending | Pending | Pending | Pending | Pending | Pending |
