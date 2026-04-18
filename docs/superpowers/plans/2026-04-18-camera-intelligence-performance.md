# Angela Camera Intelligence And Performance Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reduce live camera jank, improve composition input quality, and base editor recipes on the captured photo instead of stale live guidance.

**Architecture:** Reuse the existing on-device guidance pipeline, but feed it cheaper prepared analysis images and stronger framing candidates. Keep the live camera flow lightweight by removing per-frame diagnostics churn, then add a captured-photo analysis path that reuses the same guidance stack before opening the editor. Move editor preview loading behind a dedicated loader so SwiftUI redraws do not repeatedly decode the full image.

**Tech Stack:** SwiftUI, AVFoundation, Vision, Core Image, XCTest

---

### Task 1: Tighten The Analysis Pipeline

**Files:**
- Modify: `Angela/Perception/FrameImageExporter.swift`
- Modify: `Angela/Perception/LiveCameraAnalysisService.swift`
- Modify: `Angela/Perception/FrameAnalysisCoordinator.swift`
- Modify: `Angela/DataConfig/RuntimeConfig.swift`
- Modify: `Angela/Diagnostics/DebugDiagnosticsCenter.swift`
- Modify: `AngelaTests/Perception/FrameAnalysisCoordinatorTests.swift`
- Modify: `AngelaTests/DataConfig/RuntimeConfigTests.swift`
- Modify: `AngelaTests/Diagnostics/DebugDiagnosticsCenterTests.swift`

- [ ] Add failing tests that lock the updated runtime config and coordinator behavior.
- [ ] Run the focused config and coordinator tests and verify the new expectations fail for the current implementation.
- [ ] Refactor frame preparation so live analysis works from one downscaled prepared image instead of full-resolution `CGImage` conversion plus a second export pass.
- [ ] Make coordinator gating synchronous so rejected frames do not create one async task each.
- [ ] Gate frame accepted/dropped event recording behind a runtime config flag while keeping snapshot timestamps available.
- [ ] Re-run the focused tests until they pass.

### Task 2: Feed Better Framing Signals And Re-Analyze Captures

**Files:**
- Modify: `Angela/Perception/VisionSubjectDetector.swift`
- Modify: `Angela/Inference/PostCaptureAnalysisPipeline.swift`
- Modify: `Angela/Perception/LiveCameraAnalysisService.swift`
- Modify: `Angela/Presentation/Camera/CameraViewModel.swift`
- Modify: `Angela/Presentation/RootView.swift`
- Modify: `AngelaTests/Inference/PostCaptureAnalysisPipelineTests.swift`
- Modify: `AngelaTests/Presentation/CameraViewModelTests.swift`

- [ ] Add failing tests for crop-candidate generation and for preferring captured-photo guidance when building the editor session.
- [ ] Run those focused tests and verify they fail before implementation.
- [ ] Add subject detection results and subject-led crop candidates to both live and post-capture analysis inputs.
- [ ] Add an async captured-photo analysis path that reuses the model pipeline and falls back to the last live guidance when capture analysis is unavailable.
- [ ] Delay editor presentation until the captured-photo recipe is ready.
- [ ] Re-run the focused tests until they pass.

### Task 3: Stop Re-Decoding The Editor Preview On Every Render

**Files:**
- Add: `Angela/Presentation/Editor/EditorPreviewImageLoader.swift`
- Modify: `Angela/Presentation/Editor/EditorView.swift`
- Modify: `AngelaTests/Presentation/EditorViewModelTests.swift`
- Add: `AngelaTests/Presentation/EditorPreviewImageLoaderTests.swift`

- [ ] Add a failing test for loading a downsampled preview image from disk.
- [ ] Run the focused preview-loader tests and verify they fail before implementation.
- [ ] Implement a dedicated preview loader that downscales once and returns a cached `UIImage` for the editor view.
- [ ] Update the editor view to load preview state asynchronously instead of calling `UIImage(contentsOfFile:)` inside `body`.
- [ ] Re-run the focused preview-loader and editor tests until they pass.

### Task 4: Full Verification

**Files:**
- Modify: `AngelaTests/...` as required by the previous tasks

- [ ] Run the targeted unit tests for analysis, camera view model, and editor preview.
- [ ] Run the full simulator test suite for the `Angela` scheme.
- [ ] Review the diff for scope creep and remove anything not required for the performance and intelligence fixes.
