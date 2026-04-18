# Liquid Glass UI Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild Angela's camera, editor, and debug UI around native SwiftUI Liquid Glass presentation while preserving the current capture and edit workflow.

**Architecture:** Add a small shared presentation layer for glass surfaces and status helpers, then refactor the existing camera, guidance, editor, and debug screens into focused subviews that consume current view-model state. Keep business logic in place and limit new logic to presentation-focused derived state with unit tests.

**Tech Stack:** SwiftUI, Liquid Glass APIs (`glassEffect`, `GlassEffectContainer`, glass button styles), XCTest, Xcode/iOS Simulator build verification

---

### Task 1: Add presentation helpers and regression tests

**Files:**
- Create: `Angela/Presentation/Styling/CameraPresentationState.swift`
- Test: `AngelaTests/Presentation/CameraPresentationStateTests.swift`
- Modify: `AngelaTests/Presentation/EditorViewModelTests.swift`

- [ ] **Step 1: Write the failing camera presentation tests**

```swift
import XCTest
@testable import Angela

final class CameraPresentationStateTests: XCTestCase {
    func testUnavailableModelCreatesStatusCardState() {
        let state = CameraPresentationState(
            accessState: .authorized,
            modelStatus: .unavailable("Missing"),
            guidance: nil,
            suggestions: []
        )

        XCTAssertEqual(state.overlayMode, .statusCard)
        XCTAssertEqual(state.statusTitle, "Model Unavailable")
    }

    func testNoGuidanceCreatesIdleBadge() {
        let state = CameraPresentationState(
            accessState: .authorized,
            modelStatus: .available,
            guidance: nil,
            suggestions: []
        )

        XCTAssertEqual(state.overlayMode, .liveCamera)
        XCTAssertEqual(state.idleBadgeText, "Analyzing scene")
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/CameraPresentationStateTests`
Expected: FAIL because `CameraPresentationState` does not exist yet.

- [ ] **Step 3: Write the minimal implementation**

```swift
enum CameraOverlayMode: Equatable {
    case liveCamera
    case statusCard
}

struct CameraPresentationState: Equatable {
    let overlayMode: CameraOverlayMode
    let statusTitle: String?
    let idleBadgeText: String?

    init(accessState: CameraAccessState, modelStatus: ModelStatus, guidance: PhotoGuidanceResult?, suggestions: [GuidanceSuggestion]) {
        if accessState != .authorized {
            overlayMode = .statusCard
            statusTitle = "Camera Access Needed"
            idleBadgeText = nil
            return
        }

        if case .unavailable = modelStatus {
            overlayMode = .statusCard
            statusTitle = "Model Unavailable"
            idleBadgeText = nil
            return
        }

        overlayMode = .liveCamera
        statusTitle = nil
        idleBadgeText = guidance == nil || suggestions.isEmpty ? "Analyzing scene" : nil
    }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/CameraPresentationStateTests`
Expected: PASS

- [ ] **Step 5: Extend editor tests for presentation label behavior**

```swift
func testSelectedProfileNameUsesRegistryDisplayName() {
    let viewModel = EditorViewModel(recipe: EditRecipe(
        lutID: "warm_indoor",
        lutStrength: 0.5,
        exposureDelta: 0,
        temperatureDelta: 0,
        tintDelta: 0,
        highlightsDelta: 0,
        shadowsDelta: 0,
        cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
    ))

    XCTAssertEqual(viewModel.selectedProfile.displayName, "Warm Indoor")
}
```

- [ ] **Step 6: Run the targeted editor test and verify red**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/EditorViewModelTests/testSelectedProfileNameUsesRegistryDisplayName`
Expected: FAIL because `selectedProfile` does not exist yet.

- [ ] **Step 7: Add the minimal editor helper**

```swift
var selectedProfile: LUTProfile {
    registry.resolve(recipe.lutID)
}
```

- [ ] **Step 8: Re-run the targeted editor test**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/EditorViewModelTests/testSelectedProfileNameUsesRegistryDisplayName`
Expected: PASS

- [ ] **Step 9: Commit**

```bash
git add Angela/Presentation/Styling/CameraPresentationState.swift AngelaTests/Presentation/CameraPresentationStateTests.swift Angela/Presentation/Editor/EditorViewModel.swift AngelaTests/Presentation/EditorViewModelTests.swift
git commit -m "test: add presentation state helpers"
```

### Task 2: Build shared Liquid Glass styling primitives

**Files:**
- Create: `Angela/Presentation/Styling/LiquidGlassStyle.swift`
- Modify: `Angela/Presentation/Components/PermissionStateView.swift`
- Test: `AngelaTests/Presentation/CameraPresentationStateTests.swift`

- [ ] **Step 1: Write the failing test for permission messaging**

```swift
func testDeniedAccessUsesSettingsActionTitle() {
    let state = CameraPresentationState(
        accessState: .denied,
        modelStatus: .checking,
        guidance: nil,
        suggestions: []
    )

    XCTAssertEqual(state.primaryActionTitle, "Open Settings")
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/CameraPresentationStateTests/testDeniedAccessUsesSettingsActionTitle`
Expected: FAIL because `primaryActionTitle` is missing.

- [ ] **Step 3: Expand the presentation helper and add reusable glass styles**

```swift
struct GlassCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .padding(16)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
        } else {
            content
                .padding(16)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        }
    }
}
```

```swift
var primaryActionTitle: String? {
    switch accessState {
    case .denied, .restricted:
        "Open Settings"
    case .notDetermined:
        "Continue"
    default:
        nil
    }
}
```

- [ ] **Step 4: Re-run the targeted camera presentation test**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/CameraPresentationStateTests/testDeniedAccessUsesSettingsActionTitle`
Expected: PASS

- [ ] **Step 5: Update the permission card to consume the shared style**

```swift
PermissionStateView(
    title: state.statusTitle ?? "Camera Access Needed",
    message: state.statusMessage ?? ""
)
.modifier(GlassCardModifier())
```

- [ ] **Step 6: Commit**

```bash
git add Angela/Presentation/Styling/LiquidGlassStyle.swift Angela/Presentation/Components/PermissionStateView.swift Angela/Presentation/Styling/CameraPresentationState.swift AngelaTests/Presentation/CameraPresentationStateTests.swift
git commit -m "feat: add shared liquid glass styles"
```

### Task 3: Redesign the camera screen and guidance overlay

**Files:**
- Modify: `Angela/Presentation/Camera/CameraView.swift`
- Modify: `Angela/Presentation/Components/GuidanceOverlayView.swift`
- Modify: `Angela/Presentation/Camera/CameraViewModel.swift`
- Modify: `AngelaTests/Presentation/CameraViewModelTests.swift`

- [ ] **Step 1: Write the failing test for visible suggestion limit ordering**

```swift
func testPublishGuidancePublishesTopThreeSuggestionsInConfidenceOrder() {
    let viewModel = CameraViewModel(environment: .testing(bundle: Bundle(for: CameraViewModelTests.self)))
    let guidance = PhotoGuidanceResult(
        schemaVersion: 1,
        sceneType: "portrait",
        subjectBBox: .zero,
        exposureEVSuggestion: 0,
        whiteBalanceShift: .neutral,
        cropRect: CGRect(x: 0, y: 0, width: 1, height: 1),
        lutID: "neutral_clean",
        suggestions: [
            GuidanceSuggestion(category: .style, title: "A", reason: "A", confidence: 0.1),
            GuidanceSuggestion(category: .style, title: "B", reason: "B", confidence: 0.9),
            GuidanceSuggestion(category: .style, title: "C", reason: "C", confidence: 0.4),
            GuidanceSuggestion(category: .style, title: "D", reason: "D", confidence: 0.7)
        ],
        confidence: 0.9
    )

    viewModel.publishGuidance(guidance)

    XCTAssertEqual(viewModel.visibleSuggestions.map(\.title), ["B", "D", "C"])
}
```

- [ ] **Step 2: Run test to verify red**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/CameraViewModelTests/testPublishGuidancePublishesTopThreeSuggestionsInConfidenceOrder`
Expected: FAIL if ordering/limiting is not exposed exactly as asserted.

- [ ] **Step 3: Adjust view-model helpers if needed, then redesign camera composition**

```swift
ZStack {
    CameraPreviewView(session: viewModel.previewSession)
        .ignoresSafeArea()

    CameraAtmosphereOverlay()

    VStack {
        CameraTopBar(...)
        Spacer()
        GuidanceOverlayView(...)
        CameraCaptureDock(...)
    }
}
```

- [ ] **Step 4: Re-run the targeted guidance test**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/CameraViewModelTests/testPublishGuidancePublishesTopThreeSuggestionsInConfidenceOrder`
Expected: PASS

- [ ] **Step 5: Build the app to verify the refactor compiles**

Run: `xcodebuild build -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16'`
Expected: BUILD SUCCEEDED

- [ ] **Step 6: Commit**

```bash
git add Angela/Presentation/Camera/CameraView.swift Angela/Presentation/Components/GuidanceOverlayView.swift Angela/Presentation/Camera/CameraViewModel.swift AngelaTests/Presentation/CameraViewModelTests.swift
git commit -m "feat: redesign camera shell with liquid glass"
```

### Task 4: Redesign the editor workspace

**Files:**
- Modify: `Angela/Presentation/Editor/EditorView.swift`
- Modify: `Angela/Presentation/Editor/EditorViewModel.swift`
- Modify: `AngelaTests/Presentation/EditorViewModelTests.swift`

- [ ] **Step 1: Write the failing test for unknown LUT fallback**

```swift
func testSelectedProfileFallsBackToNeutralProfile() {
    let viewModel = EditorViewModel(recipe: EditRecipe(
        lutID: "missing",
        lutStrength: 0.5,
        exposureDelta: 0,
        temperatureDelta: 0,
        tintDelta: 0,
        highlightsDelta: 0,
        shadowsDelta: 0,
        cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
    ))

    XCTAssertEqual(viewModel.selectedProfile.id, "neutral_clean")
}
```

- [ ] **Step 2: Run the targeted editor test**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/EditorViewModelTests/testSelectedProfileFallsBackToNeutralProfile`
Expected: PASS or FAIL. If PASS, keep as regression coverage and continue.

- [ ] **Step 3: Rebuild the editor UI using the shared glass system**

```swift
VStack(spacing: 20) {
    EditorPhotoStage(...)
    EditorLookPicker(...)
    EditorAdjustmentTray(...)
}
.safeAreaInset(edge: .bottom) {
    EditorSaveBar(...)
}
```

- [ ] **Step 4: Run the editor tests**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/EditorViewModelTests`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add Angela/Presentation/Editor/EditorView.swift Angela/Presentation/Editor/EditorViewModel.swift AngelaTests/Presentation/EditorViewModelTests.swift
git commit -m "feat: redesign editor workspace"
```

### Task 5: Restyle the debug dashboard and run full verification

**Files:**
- Modify: `Angela/Presentation/Debug/DebugDashboardView.swift`
- Modify: `AngelaTests/Presentation/DebugDashboardViewModelTests.swift`

- [ ] **Step 1: Add a regression assertion for reload output**

```swift
XCTAssertFalse(viewModel.snapshotSections.isEmpty)
```

- [ ] **Step 2: Run the targeted debug dashboard tests**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/DebugDashboardViewModelTests`
Expected: PASS

- [ ] **Step 3: Apply the glass panel restyle without changing data behavior**

```swift
ScrollView {
    LazyVStack(spacing: 18) {
        ForEach(viewModel.snapshotSections) { section in
            DebugGlassPanel(title: section.title) {
                SelectableMonospacedText(text: section.lines.joined(separator: "\n"))
            }
        }
    }
}
```

- [ ] **Step 4: Run the full targeted presentation test suite**

Run: `xcodebuild test -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:AngelaTests/CameraPresentationStateTests -only-testing:AngelaTests/CameraViewModelTests -only-testing:AngelaTests/EditorViewModelTests -only-testing:AngelaTests/DebugDashboardViewModelTests`
Expected: PASS

- [ ] **Step 5: Run a full simulator build**

Run: `xcodebuild build -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 16'`
Expected: BUILD SUCCEEDED

- [ ] **Step 6: Commit**

```bash
git add Angela/Presentation/Debug/DebugDashboardView.swift AngelaTests/Presentation/DebugDashboardViewModelTests.swift
git commit -m "feat: restyle debug dashboard"
```
