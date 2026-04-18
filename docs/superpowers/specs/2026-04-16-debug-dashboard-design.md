# Debug Dashboard Design

**Date:** 2026-04-16
**Status:** Approved for planning

## Goal

Add a hidden in-app debug dashboard so device testing can expose the app's internal state, recent activity, metrics, and raw results in a single copyable report. The dashboard should make it easy to capture enough detail from B's iPhone to diagnose issues in the camera, live-analysis, guidance, edit, and save flows without requiring Xcode or Console access.

## Scope

In scope:
- hidden entry gesture from the main camera experience
- full-screen scrollable diagnostics view
- current-state snapshot sections
- rolling in-memory event log for the active app session
- `Copy Debug Report` action that includes all available details, including raw payloads and full file paths
- `Clear Session Log` action
- instrumentation for the current camera, analysis, guidance, editor, and save flows

Out of scope for this phase:
- persistent logs across app relaunches
- file export or share sheet
- remote telemetry
- analytics backends
- production-facing settings UI

## User Experience

### Entry

- The debug dashboard is hidden behind a triple-finger tap gesture on the main camera screen.
- The gesture should only be active while the main camera/root experience is visible.
- The gesture should avoid interfering with normal single-touch camera interactions.
- SwiftUI's `TapGesture` does not support a finger-count parameter. The entry gesture must be implemented using a `UIViewRepresentable` wrapper around `UITapGestureRecognizer` with `numberOfTouchesRequired = 3`.

### Diagnostics Screen

The gesture opens a full-screen scrollable diagnostics screen with:

- close button
- `Copy Debug Report` button
- `Clear Session Log` button
- current-state sections at the top
- recent event log below the state snapshot

The screen is for debugging, not for polished end-user presentation. It should prioritize dense, scannable information and predictable copying over visual flourish.

### Copy Behavior

`Copy Debug Report` copies one text block to the clipboard containing:

- session metadata
- current state snapshot
- runtime configuration values
- latest known metrics
- latest guidance and edit payloads
- latest save result
- recent events with timestamps
- raw errors and full file paths when available

The report should be human-readable plain text with stable section headers so pasted reports are easy to compare between runs.

## Functional Requirements

### 1. In-Memory Diagnostics Store

Add a single in-memory diagnostics center that owns:

- latest state snapshot values
- bounded recent-event log
- report generation

The store should be available to the camera and save flows through existing app wiring rather than through ad hoc globals scattered across features.

### 2. State Snapshot Coverage

The dashboard should surface the latest known values for:

- app/session start time
- device/environment facts relevant to debugging
  - app version/build if available
  - iOS version
  - device model identifier if easily available
  - thermal state
  - low power mode
- camera session state
  - authorization state
  - configured/running/interrupted/error state
- live-analysis state
  - whether analysis service is active
  - last frame received timestamp
  - last frame accepted timestamp
  - last frame dropped timestamp
  - last throttle decision and reason (see throttle outcome type below)
- latest frame metrics
  - average luma
  - highlight ratio
  - shadow ratio
  - contrast score
  - roll degrees
  - raw 16-bin histogram values as a comma-separated list
- latest inference diagnostics (from existing `InferenceDiagnostics` type)
  - model loaded state
  - image prepare milliseconds
  - inference milliseconds
  - generated token count
  - error code
- latest guidance result
  - raw suggestion list
  - confidence values
  - scene type
  - white balance shift
  - exposure recommendation
  - crop rectangle
  - LUT choice
- capture/editor/save state
  - last capture file URL
  - editor open/closed state (requires explicit open/close recording calls from `RootView`, not observation — `editorSession` is `@State` and cannot be observed externally)
  - current edit recipe
  - last render result
  - last JPEG encode success/failure (note: `CIContext.jpegRepresentation` returns `Data?` — there is no structured result type, so the diagnostics event must be synthesized inline from the success/failure path in the save flow)
  - last photo-library write result
- latest error values for each stage

### 3. Rolling Event Log

Maintain a bounded in-memory log for the current session. Each event contains:

- timestamp
- subsystem/category
- event name
- success/failure status where relevant
- structured details payload
- duration in milliseconds where relevant

Initial event coverage should include:

- app launch
- camera session configure/start/stop/fail
- frame received
- frame throttled/skipped (with throttle reason from `ThrottleOutcome`)
- frame accepted for analysis
- metrics estimation completed/failed
- guidance request started/completed/failed
- capture started/completed/failed
- editor opened/closed
- save started
- render completed/failed
- JPEG encode completed/failed
- photo-library write completed/failed

The log is capped at **500 events** by default. When full, the oldest events are dropped. This cap may be tuned later based on memory profiling.

### 4. Report Contents

The generated report must include:

- absolute timestamps
- current snapshot values even if the event log has been cleared
- the current runtime configuration values from `RuntimeConfig`
- raw guidance payload details
- full local file paths when present
- explicit nil/missing markers for absent values so "no data" is distinguishable from "not copied"

### 5. Clear Session Log

`Clear Session Log` removes the rolling event history but does not wipe the latest state snapshot. This keeps the dashboard useful immediately after a reset while allowing a clean repro log.

## Architecture

### Recommended Structure

Add a focused diagnostics layer with these responsibilities:

- `DebugDiagnosticsCenter`
  - declared as a Swift `actor` for thread-safe access from background dispatch queues, Task continuations, and `@MainActor` contexts
  - main in-memory store
  - owns latest snapshot data and bounded events
  - exposes mutation APIs for recording events and updating state
  - produces the final copyable report string
  - injected through `AppEnvironment` alongside `RuntimeConfig` and other shared dependencies, avoiding ad-hoc globals
- `DebugDashboardViewModel`
  - observes the center (using `@MainActor`-isolated published properties derived from center state)
  - formats screen sections for rendering
  - triggers copy and clear actions
- `DebugDashboardView`
  - renders the full-screen scrollable diagnostics UI

### Throttle Outcome Type

`FrameAnalysisCoordinator.shouldProcessFrame` and `shouldAccept` currently return `Bool`. To support diagnostic events that explain *why* a frame was skipped, these methods should return a structured `ThrottleOutcome` type:

```
enum ThrottleOutcome: Sendable {
    case accepted
    case skipped(SkipReason)
}

enum SkipReason: String, Sendable {
    case inferenceBusy
    case lowPowerMode
    case thermalCritical
    case intervalTooShort
    case insufficientChange
}
```

The *caller* (`LiveCameraAnalysisService`) is responsible for recording the diagnostics event based on the returned outcome. The coordinator should not have a direct dependency on the diagnostics center.

### Integration Points

Instrument at feature boundaries rather than deep internal leaf functions where possible:

- `RootView`
  - owns dashboard presentation
  - handles triple-finger tap entry (via `UIViewRepresentable` gesture wrapper)
  - records editor open/close and save lifecycle events explicitly (editor state is `@State` and not observable by the diagnostics center)
- `CameraViewModel`
  - records camera lifecycle, guidance publication, capture state, editor session state
- `CameraSessionController`
  - records configuration/start errors and session status changes
- `LiveCameraAnalysisService`
  - records frame receipt, throttle outcomes (with reason from `ThrottleOutcome`), metrics completion, guidance request timing, guidance results, and analysis failures
- `FrameAnalysisCoordinator`
  - returns `ThrottleOutcome` from `shouldProcessFrame` and `shouldAccept` to expose structured skip reasons
- save/render path
  - records render, JPEG encode, and photo-library write stages independently so failures are attributable
  - JPEG encode instrumentation is inline in the save flow since `CIContext.jpegRepresentation` returns `Data?` with no structured result type

## Data Modeling

Use structured types instead of raw string blobs for the live store:

- `DebugSnapshot`
- `DebugEvent`
- nested payload types for camera state, metrics, guidance, save state

Only convert to a textual report at the reporting boundary. This keeps the UI and copy/export behavior consistent and makes tests precise.

## Error Handling

- Diagnostics collection must never crash the app or block the main user flow.
- Failures to collect optional debug values should be recorded as debug-only omissions, not surfaced as user-facing errors.
- The dashboard must tolerate partially populated state when a flow has not yet run.
- Copy action failure should be surfaced in the dashboard UI if clipboard write unexpectedly fails.

## Privacy and Build Posture

This dashboard is for local development and dogfooding. It intentionally includes raw payloads and full file paths because the immediate goal is debugging speed. The implementation should still keep the diagnostics feature behind an explicit hidden gesture and avoid exposing it during ordinary usage.

Future hardening can decide whether the dashboard should be compiled out of release builds or gated behind a debug flag, but that is not required for this phase.

## Testing Strategy

### Automated

- unit tests for the diagnostics center
  - appends events in order
  - caps event count
  - preserves latest snapshot after clear
  - generates report with expected sections
- targeted tests for instrumentation-heavy paths
  - throttle decisions produce the expected debug event/state update
  - save failures produce stage-specific diagnostics
  - guidance publication updates the latest guidance snapshot
- presentation tests where practical for the dashboard view model copy text

### Manual

On device:
- verify triple-finger tap opens the dashboard reliably
- verify current-state values change while using the camera
- verify event log grows during capture/analyze/save flows
- verify `Clear Session Log` resets only events
- verify `Copy Debug Report` pastes a complete report into Notes/Messages

## Risks and Mitigations

### Risk: diagnostics code becomes another source of UI lag

Mitigation:
- keep event recording lightweight
- store structured values in memory only
- avoid image serialization or expensive formatting during hot camera paths
- format the final text report on demand

### Risk: dashboard becomes noisy and unreadable

Mitigation:
- group snapshot sections clearly
- keep event names stable and concise
- cap the log
- prefer structured key/value details over free-form prose

### Risk: instrumentation misses the actual failing boundary

Mitigation:
- place events at stage boundaries instead of only top-level user actions
- record both start and completion/failure for asynchronous work

## Acceptance Criteria

The feature is complete when:

- a triple-finger tap from the camera screen opens a hidden diagnostics screen
- the screen shows current state and a recent event log
- the report is fully copyable as plain text
- the report includes raw payloads, metrics, full file paths, and explicit error details
- clearing the log preserves the current snapshot
- device testing can produce pasted diagnostics detailed enough to reason about camera, analysis, and save failures without additional reproduction tooling
