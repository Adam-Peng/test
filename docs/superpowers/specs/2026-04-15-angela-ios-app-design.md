# Angela iOS App Design

Date: 2026-04-15
Status: Revised after review, pending final approval for implementation planning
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
- Full model hot-update infrastructure. The first version uses bundled model artifacts and keeps the abstraction ready for later updates.
- Auto Assist mode that automatically applies capture settings without user confirmation.
- Remote configuration, experimentation, product analytics, and telemetry event pipelines.
- Local masks and advanced region-specific editing beyond crop and global adjustments.
- Zebra stripes, focus peaking, and histogram overlays in the live preview.

## Minimum Target And Artifact Delivery

The first version targets iOS 17 and iPhone 12 or newer for local VLM use. Simulator builds support UI, parsing, prompt, and edit-pipeline tests, but real VLM acceptance is a device-only check. Older devices are outside the v1 support envelope unless later measurements show enough memory and thermal headroom.

V1 uses bundled model artifacts for direct device usability:

- `Vendor/runtime-artifacts/qwen3.5-0.8b/Qwen3.5-0.8B-Q4_K_M.gguf`
- `Vendor/runtime-artifacts/qwen3.5-0.8b/mmproj-F16.gguf`
- `Vendor/llama.cpp/MuseLlamaMtmd.xcframework`, renamed or wrapped under Angela's runtime integration as needed

The app target includes these artifacts as resources for development and TestFlight-style device validation builds. App Store distribution, on-demand model download, model patching, and remote model selection are deferred. The repo should keep a small artifact manifest with expected filenames, sizes, and checksums; large binaries may use local provisioning or Git LFS, but the app behavior assumes artifacts are present in the bundle for the first usable build.

## Architecture

Angela uses the six-layer architecture from the technical design document:

- Presentation: SwiftUI screens, preview overlay, suggestion cards, post-capture editor, permission/error states.
- Capture: AVFoundation camera session, device selection, video sample output, photo output, frame throttling, temporary image export for inference.
- Perception: Vision and Core Graphics analysis for subject hints, saliency/crop candidates, histogram-like metrics, level/composition signals.
- Inference: `VisionModelRunner` abstraction, Qwen artifact resolver, ObjC++ llama.cpp/mtmd bridge, JSON extraction, schema validation, retry once on malformed model output.
- Enhancement: Core Image edit pipeline for LUT, exposure, color temperature approximation, shadows/highlights, crop, preview rendering, and export.
- Data/Config: local runtime configuration, model artifact metadata, LUT registry, in-memory result cache, privacy-safe diagnostics.

The first version keeps these as folders in one Xcode app target rather than separate Swift Packages. This reduces first-run engineering risk around ObjC++ bridging, static libraries, resources, and app bundle packaging. Public protocols and narrow domain types will make later package extraction straightforward.

## Concurrency Model

Main actor ownership:

- Presentation state, SwiftUI view models, permission status, visible guidance, editor controls, and save-result alerts are main-actor confined.
- No model inference, Vision request, photo decoding, Core Image export, or camera session mutation runs on the main actor.

Capture ownership:

- `CameraSessionController` owns `AVCaptureSession`, device inputs, `AVCaptureVideoDataOutput`, and `AVCapturePhotoOutput` on a dedicated serial `DispatchQueue`.
- Sample buffer callbacks copy or transform only the minimum data needed for analysis and then release camera buffers. The capture layer never calls the VLM directly.

Perception ownership:

- `FrameAnalysisCoordinator` is an actor that receives lightweight frame references from Capture, enforces throttling, and schedules perception work.
- Vision and Core Graphics metrics run on a bounded background task queue. They produce immutable `FrameAnalysisInput` values and temporary JPEG files for Inference.

Inference ownership:

- `VisionModelRunner` is a single actor. It loads Qwen once, serializes all calls into the ObjC++ runtime, clears runtime state between requests as required, and returns raw text plus timing diagnostics.
- `GuidanceParser` and range validation run after inference before publishing `PhotoGuidanceResult`.

Enhancement ownership:

- `EditRenderer` owns a reusable `CIContext` off the main actor. Preview renders are cancellable and lower resolution; final export renders at output resolution.
- Only one final export may run at a time. Preview renders can be dropped when a newer edit recipe arrives.

Isolation rule:

- Capture publishes frames, Perception publishes immutable analysis inputs, Inference publishes typed guidance, and Presentation observes guidance on the main actor. Layers do not share mutable buffers.

## Memory And Performance Budget

Initial budgets for iPhone 12-class devices:

- Model runtime resident budget: target <= 900 MB for model mapping, projector, context, KV cache, and sampler state.
- Total app resident memory during live preview and one inference: target <= 1.6 GB.
- Live analysis JPEG: max long edge 672 px, default 512 px under `.nominal` or `.fair` thermal state, 448 px under `.serious`.
- Post-capture analysis JPEG: max long edge 1024 px for VLM input. Full-resolution photo is used only by the edit pipeline.
- Retained camera sample buffers: zero beyond the callback. The frame store may keep one downsampled analysis image and one latest temporary JPEG URL.
- Core Image preview surfaces: one source image, one current preview output, and one final export output. Old previews are discarded before starting a new render.

Degradation triggers:

- `ProcessInfo.processInfo.thermalState == .serious`: reduce live analysis to at most 0.33 FPS, use 448 px input, and skip retry on invalid JSON.
- `thermalState == .critical`: stop live VLM analysis, keep camera capture available, and allow post-capture analysis only after the device cools.
- Low Power Mode: run live deterministic perception only; offer VLM on captured photos as an explicit user action.
- Available memory below 400 MB, when observable through platform APIs: pause new analysis, release temporary images and old previews, and keep only capture UI active.
- Repeated runtime memory errors: unload the model if possible and show model unavailable until app restart or manual retry.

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

`RuntimeConfig` is local-only in v1:

- analysis FPS target
- live and post-capture model image sizes
- max output tokens
- thermal policy thresholds
- enabled LUT ids

## Live Capture Flow

On launch, the app requests camera permission and opens the camera screen. A dedicated capture queue owns the `AVCaptureSession`. The preview layer is embedded in SwiftUI. `AVCaptureVideoDataOutput` publishes downsampled frames for analysis, while `AVCapturePhotoOutput` remains responsible for full-quality capture.

The live analyzer runs at a low frequency, initially 1 FPS. It skips analysis when a previous VLM request is still running, the app is backgrounded, the thermal state is `.serious` or `.critical`, or the frame has not changed enough compared with the last accepted analysis. This prevents the model from blocking preview responsiveness.

The initial frame-change heuristic combines cheap signals:

- brightness histogram distance across 16 bins must exceed 0.12, or
- average luma must change by at least 0.08, or
- device orientation/roll must change by at least 5 degrees, or
- the previous accepted analysis is older than 6 seconds.

The heuristic does not use full-frame pixel diffs in v1 because downscaling and buffer conversion are more expensive than the histogram and motion signals already needed by the app.

For each accepted frame:

1. Export a resized JPEG with a long edge suitable for the model runtime.
2. Compute perception metrics and crop candidates.
3. Build a compact prompt with the runtime image marker, mode, metrics, candidate boxes, valid LUT ids, and JSON schema.
4. Run local VLM inference on a serial inference actor.
5. Parse and validate JSON. Clamp unsafe values such as EV or crop bounds.
6. Publish a small guidance state to the UI.

## VLM Runtime Design

The runtime follows the MuseLens-proven implementation path:

- `llama.cpp` static xcframework linked into the app target.
- ObjC++ wrapper around `llama_model`, `llama_context`, `mtmd_context`, image bitmap loading, prompt tokenization, chunk evaluation, and token generation.
- Bundled Qwen3.5-0.8B GGUF model and matching `mmproj` file for v1 device builds.
- A Swift `VisionModelRunner` actor that loads the model once, serializes inference, and exposes a typed async API.

Angela-specific changes:

- Prompt and response schema target photography guidance, not MuseLens portrait classification.
- The runtime wrapper is renamed and placed under `Inference/Runtime`.
- Model output parsing accepts only strict JSON objects after cleaning code fences or reasoning tags.
- Runtime failures surface as visible app states and diagnostics; fake model output is not used.
- If a developer build omits model artifacts, the runtime resolver must produce an explicit "model unavailable" screen at launch or before inference.

The live inference token budget is 192 generated tokens. The post-capture inference token budget is 256 generated tokens. A malformed live response retries once only if the first pass completed within the live analysis budget; retry uses the same temporary JPEG, clears model memory/state first, and limits generation to 96 tokens. Post-capture retry may use 128 tokens. Results that arrive after a newer frame has been accepted are discarded as stale.

## LUT Registry

V1 ships a small fixed LUT registry. These ids are included in the VLM prompt and are the only ids accepted by the parser:

| LUT id | File | Use case | Notes |
| --- | --- | --- | --- |
| `neutral_clean` | `neutral_clean.cube` | default/no strong style | identity or near-identity fallback |
| `soft_film_daylight` | `soft_film_daylight.cube` | daylight people, soft contrast | conservative saturation |
| `warm_indoor` | `warm_indoor.cube` | indoor warm scenes | protects skin tones |
| `night_clean` | `night_clean.cube` | dim and night scenes | low saturation lift |
| `landscape_vivid` | `landscape_vivid.cube` | outdoor scenery | moderate contrast and color |

LUT files use `.cube` format, sRGB working assumptions, and 17-point or 33-point 3D LUTs. Unknown or missing ids resolve to `neutral_clean`. The model prompt must tell the VLM to choose only from the registry ids.

## Prompt Contract

The model is instructed to return only JSON. The schema version is required. The runtime prepends the `mtmd_default_marker()` image marker before the prompt when using the ObjC++ bridge.

Prompt template:

```text
You are an on-device photography guidance engine for an iPhone camera.
Return one strict JSON object only. Do not include markdown, explanations, or text outside JSON.

mode: {live|post_capture}
valid_lut_ids: ["neutral_clean","soft_film_daylight","warm_indoor","night_clean","landscape_vivid"]
metrics:
{
  "average_luma": 0.0-1.0,
  "highlight_ratio": 0.0-1.0,
  "shadow_ratio": 0.0-1.0,
  "contrast_score": 0.0-1.0,
  "roll_degrees": -45.0-45.0,
  "subject_candidates": [{"bbox":[x,y,w,h],"source":"vision|saliency|center"}],
  "crop_candidates": [{"rect":[x,y,w,h],"source":"thirds|saliency|center|leading_space"}]
}

JSON schema:
{
  "schema_version": 1,
  "scene_type": "portrait|landscape|food|night|indoor|backlit|unknown",
  "subject_bbox": [0.0,0.0,1.0,1.0],
  "exposure_ev_suggestion": -1.0,
  "wb_shift": "cooler|neutral|warmer",
  "crop_rect": [0.0,0.0,1.0,1.0],
  "lut_id": "neutral_clean",
  "suggestions": [
    {"category":"exposure|composition|focus|white_balance|style|risk","title":"short command","reason":"short reason","confidence":0.0}
  ],
  "confidence": 0.0
}
```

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

Photo capture uses `AVCapturePhotoOutput` with HEIF preferred when available and JPEG fallback when HEIF is unavailable. Temporary model inputs are JPEG in sRGB. Edited exports use JPEG in sRGB for v1 to keep the Core Image pipeline predictable; preserving HEIF output and wide-gamut P3 metadata is deferred.

## Edit Pipeline Mapping

`EditRecipe` maps to Core Image as follows:

| Recipe field | Core Image operation | Parameter |
| --- | --- | --- |
| `crop_rect` | `cropped(to:)` after converting normalized rect to image extent | image-space crop rectangle |
| `exposure_delta` | `CIExposureAdjust` | `inputEV`, clamped to `-1.0...1.0` |
| `temperature_delta` / `tint_delta` | `CITemperatureAndTint` | neutral and target vectors derived from warm/cool shift |
| `highlights_delta`, `shadows_delta` | `CIHighlightShadowAdjust` | conservative highlight/shadow amounts |
| `lut_id`, `lut_strength` | `CIColorCubeWithColorSpace` plus blend with original | LUT cube data and alpha blend |

The filter order is crop preview overlay first for UI, then final render order: exposure, temperature/tint, highlight/shadow, LUT blend, crop, color-space conversion, export.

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

- map Apple thermal states directly: `.nominal` and `.fair` allow normal live analysis, `.serious` lowers frequency and resolution, `.critical` stops live VLM analysis
- Low Power Mode disables live VLM analysis and keeps deterministic local guidance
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
- compatibility matrix across at least iPhone 12-class, one newer Pro device, iOS 17, iOS 18, front camera, back wide camera, and any available ultra-wide/telephoto lenses

## Milestones And Acceptance Criteria

Milestone 1: project shell and runtime foundations.

- `Angela.xcodeproj` builds for iOS simulator and device.
- App target has the six-layer folder structure, camera/photo privacy strings, bridging header, llama.cpp xcframework link, model artifact resolver, and LUT resources.
- Unit tests pass for artifact resolution, prompt building, JSON parsing, validation, LUT registry, and edit recipe mapping.
- Missing artifacts produce an explicit model-unavailable state.

Milestone 2: real camera and live VLM guidance.

- Real camera preview runs on device without blocking UI.
- The app samples real frames, writes temporary JPEGs, computes perception metrics, runs local Qwen VLM, validates JSON, and displays 1-3 suggestions.
- Capture queue, perception actor, inference actor, and main-actor UI isolation match this spec.
- Live analysis respects frame-change, thermal, low-power, and stale-result rules.

Milestone 3: post-capture edit and save.

- Captured photo opens in the review/editor screen.
- VLM and perception output produce an `EditRecipe`.
- Core Image renders crop, exposure, white balance, highlight/shadow, and LUT edits.
- User can save the edited result to Photos without overwriting the original.

## Deferred Source Features

The following source-document items are intentionally deferred:

- Auto Assist mode and automatic capture-setting application.
- `score_before`, `score_after_estimation`, and user-facing quality scoring.
- `local_masks` and region-specific editing.
- Remote `RuntimeConfig`, feature flags, model hot updates, `ExperimentKit`, and `TelemetryKit`.
- Zebra stripes, focus peaking, live histogram overlay, and advanced exposure aids.
- Cloud diagnostics, analytics dashboards, and model evaluation pipelines.
- Video workflows, RAW editing, social sharing, and account/cloud album features.

## Implementation Notes

The project starts as a new Xcode iOS app in `/Users/bo/Code/angela`. It should not depend on the MuseLens project at runtime. Any VLM runtime code adapted from MuseLens must be copied, renamed, and adjusted into Angela's own `Inference` layer. Vendor artifacts may be copied from the local MuseLens reference only as implementation inputs.

The first implementation milestone is a buildable app target with the folder structure, permissions, runtime bridge, model artifact resolver, and tests around prompt/JSON/edit mapping. The second milestone is real camera capture and live inference. The third milestone is post-capture editing and save.
