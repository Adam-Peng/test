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

## Matrix

| Device | iOS | Back wide | Front | Ultra-wide/telephoto | Live VLM | Save | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| iPhone 17-class | iOS 26.3 | Pending | Pending | Pending | Pending | Pending | Pending |
| Newer Pro device | iOS 26.3+ | Pending | Pending | Pending | Pending | Pending | Pending |
