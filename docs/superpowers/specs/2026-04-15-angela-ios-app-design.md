# Angela iOS App Design

Date: 2026-04-15
Status: Approved for implementation planning
Source: `ios_smart_camera_technical_design_v1.md`

## Goal

Angela is a new native iPhone smart camera app. The first usable version must be a real app, not a UI prototype: it uses the device camera, analyzes real frames, runs a local VLM on-device, produces structured photography guidance, applies real post-capture edits, and saves user-approved output.

MuseLens is only a technical reference for the local VLM runtime path. Angela will not copy MuseLens product structure, screen flow, naming, or camera behavior. The reusable idea is the `llama.cpp` + `mtmd` + `GGUF` + `mmproj` bridge pattern for Qwen image inference.

## First Version Scope

Included:

- Native SwiftUI iPhone app with a real camera-first entry screen.
- Camera permission handling, live preview, front/back camera switch, photo capture, and photo-library save.
- Analysis-frame sampling from live camera frames.
- Vision and rule-based perception features: subject/saliency hints where available, brightness statistics, highlight/shadow ratio, simple level/composition signals.
- Local Qwen3.5-0.8B VLM inference through a llama.cpp/mtmd runtime adapted from the MuseLens reference.
- Strict JSON VLM output parsed into app domain types.
- Live guidance overlay with 1-3 high-value suggestions and confidence.
- Post-capture review screen with crop, LUT, exposure, white-balance, highlight/shadow suggestions.
- Core Image based edit application and export.
- Explicit unavailable/error states when model artifacts, runtime, camera permission, or photo-library permission are missing.

Excluded from the first version:

- Cloud inference, cloud upload, account system, community sharing, and remote album workflows.
- Video recording or continuous video color grading.
- Complex beauty filters, RAW workflow, or irreversible original-photo overwrite.
- Full model hot-update infrastructure. The first version uses bundled or locally configured artifacts and keeps the abstraction ready for later updates.

## Architecture

Angela uses the six-layer architecture from the technical design document:

- Presentation: SwiftUI screens, preview overlay, suggestion cards, post-capture editor, permission/error states.
- Capture: AVFoundation camera session, device selection, video sample output, photo output, frame throttling, temporary image export for inference.
- Perception: Vision and Core Graphics analysis for subject hints, saliency/crop candidates, histogram-like metrics, level/composition signals.
- Inference: `VisionModelRunner` abstraction, Qwen artifact resolver, ObjC++ llama.cpp/mtmd bridge, JSON extraction, schema validation, retry once on malformed model output.
- Enhancement: Core Image edit pipeline for LUT, exposure, color temperature approximation, shadows/highlights, crop, preview rendering, and export.
- Data/Config: local runtime configuration, model artifact metadata, LUT registry, in-memory result cache, privacy-safe diagnostics.

The first version keeps these as folders in one Xcode app target rather than separate Swift Packages. This reduces first-run engineering risk around ObjC++ bridging, static libraries, resources, and app bundle packaging. Public protocols and narrow domain types will make later package extraction straightforward.

## Core Domain Types

`FrameAnalysisInput` represents one sampled live frame:

- frame id, timestamp, orientation
- temporary JPEG URL for model input
- preview image size
- optional subject/crop candidates
- brightness, highlight, shadow, contrast, level, and composition metrics
- device state such as lens, zoom, thermal state, and capture mode

`PhotoGuidanceResult` represents validated guidance:

- schema version
- scene type
- subject bounding box
- exposure EV suggestion
- white-balance shift
- crop rectangle
- LUT id
- ordered suggestions with title, reason, category, confidence, and safety level
- internal diagnostics for invalid or low-confidence model output

`EditRecipe` represents reversible post-capture edits:

- LUT id and strength
- exposure delta
- temperature/tint approximation
- highlight and shadow deltas
- crop rectangle
- source asset reference

## Live Capture Flow

On launch, the app requests camera permission and opens the camera screen. A dedicated capture queue owns the `AVCaptureSession`. The preview layer is embedded in SwiftUI. `AVCaptureVideoDataOutput` publishes downsampled frames for analysis, while `AVCapturePhotoOutput` remains responsible for full-quality capture.

The live analyzer runs at a low frequency, initially 1 FPS. It skips analysis when a previous VLM request is still running, the app is backgrounded, the thermal state is hot, or the frame has not changed enough compared with the last accepted analysis. This prevents the model from blocking preview responsiveness.

For each accepted frame:

1. Export a resized JPEG with a long edge suitable for the model runtime.
2. Compute perception metrics and crop candidates.
3. Build a compact prompt with image marker, mode, metrics, candidate boxes, and JSON schema.
4. Run local VLM inference on a serial inference actor.
5. Parse and validate JSON. Clamp unsafe values such as EV or crop bounds.
6. Publish a small guidance state to the UI.

## VLM Runtime Design

The runtime follows the MuseLens-proven implementation path:

- `llama.cpp` static xcframework linked into the app target.
- ObjC++ wrapper around `llama_model`, `llama_context`, `mtmd_context`, image bitmap loading, prompt tokenization, chunk evaluation, and token generation.
- Bundled or locally resolved Qwen3.5-0.8B GGUF model and matching `mmproj` file.
- A Swift `VisionModelRunner` actor that loads the model once, serializes inference, and exposes a typed async API.

Angela-specific changes:

- Prompt and response schema target photography guidance, not MuseLens portrait classification.
- The runtime wrapper is renamed and placed under `Inference/Runtime`.
- Model output parsing accepts only strict JSON objects after cleaning code fences or reasoning tags.
- Runtime failures surface as visible app states and diagnostics; fake model output is not used.
- The app can build without model artifacts only if the runtime resolver produces an explicit "model unavailable" screen at launch or before inference.

## Prompt Contract

The model is instructed to return only JSON. The schema version is required.

Required fields:

- `schema_version`
- `scene_type`
- `subject_bbox`
- `exposure_ev_suggestion`
- `wb_shift`
- `crop_rect`
- `lut_id`
- `suggestions`
- `confidence`

The parser validates numeric ranges:

- bounding boxes and crop rectangles must be normalized to `0...1`
- EV suggestion is clamped to a conservative range
- confidence must be `0...1`
- unknown LUT ids fall back to a neutral LUT
- missing suggestion reasons make the result invalid

On invalid JSON, the runner retries once with a shorter corrective prompt. If retry fails, the app shows deterministic perception guidance and marks model guidance unavailable for that analysis cycle. This is a degradation path, not a stubbed VLM result.

## Post-Capture Flow

After the user captures a photo, the app shows a review/editor screen. It keeps the original photo unchanged, generates an `EditRecipe`, renders a preview with Core Image, and lets the user save the edited image.

The first editor supports:

- suggested crop overlay and apply/reset
- LUT selection from bundled `.cube` files
- exposure adjustment
- warm/cool white-balance approximation
- highlight and shadow adjustment
- save edited result to Photos

The original capture remains available during the session. The saved output is a new image.

## Error Handling And Degradation

Camera denied or restricted:

- show a camera permission state with a Settings action when possible
- do not show fake preview

Model artifacts missing:

- show a model setup/unavailable state before VLM guidance runs
- keep camera usable only if the user explicitly continues with local deterministic guidance

Runtime load or inference failure:

- show a visible model status indicator
- keep capture and post-capture editing available
- use deterministic Vision/rule guidance for the current cycle

Thermal hot or low power:

- lower analysis frequency
- skip live VLM analysis
- allow capture and post-capture analysis on demand

Photo library save failure:

- keep the edited image in memory for retry
- show the system error in user-safe language

## Privacy

All first-version image analysis is local. The app does not upload original photos, frames, prompts, or model outputs. Diagnostics may record only non-image metadata such as image dimensions, runtime state, timings, error codes, and device family.

Temporary JPEG files used for inference are written under the app's temporary directory and deleted after the inference cycle or session cleanup.

## Testing

Unit tests:

- JSON extraction and schema validation
- prompt builder includes required metrics and schema fields
- EV/crop/confidence clamping
- artifact resolver success and missing-artifact errors
- edit recipe mapping to Core Image filter configuration
- guidance ranking to 1-3 display suggestions

Integration tests where simulator-compatible:

- app launches into permission/model state
- post-capture editor can render from fixture images
- photo save path reports success/failure through injected saver

Manual device verification:

- camera permission flow
- real preview and front/back switch
- live VLM analysis with bundled artifacts on iPhone
- capture, edit preview, crop/LUT/exposure application, save to Photos
- thermal/long-session behavior

## Implementation Notes

The project starts as a new Xcode iOS app in `/Users/bo/Code/angela`. It should not depend on the MuseLens project at runtime. Any VLM runtime code adapted from MuseLens must be copied, renamed, and adjusted into Angela's own `Inference` layer. Vendor artifacts may be copied from the local MuseLens reference only as implementation inputs.

The first implementation milestone is a buildable app target with the folder structure, permissions, runtime bridge, model artifact resolver, and tests around prompt/JSON/edit mapping. The second milestone is real camera capture and live inference. The third milestone is post-capture editing and save.
