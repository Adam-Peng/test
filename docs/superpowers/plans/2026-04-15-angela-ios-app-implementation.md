# Angela iOS App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a new native iPhone smart camera app that uses real AVFoundation capture, real on-device Qwen VLM inference, structured photography guidance, Core Image post-capture edits, and Photos save.

**Architecture:** Angela is a new mono-target iOS app with six folders matching the approved design: Presentation, Capture, Perception, Inference, Enhancement, and DataConfig. MuseLens is only a local implementation reference for the llama.cpp/mtmd VLM bridge and model artifacts; no MuseLens product UI or camera flow is copied. Concurrency is explicit: main actor for UI, a serial capture queue for AVFoundation, a perception actor/task queue for frame preparation, a single inference actor for llama.cpp, and an off-main edit renderer.

**Tech Stack:** Swift 5.10+, SwiftUI, AVFoundation, Vision, CoreImage, Photos, XCTest, ObjC++ bridge, llama.cpp/mtmd static xcframework, Qwen3.5-0.8B GGUF + mmproj artifacts.

---

## File Structure

Create these top-level project files:

- `.gitignore` - local build/model-artifact ignore rules.
- `scripts/generate_xcode_project.rb` - declarative project generator using the installed Ruby `xcodeproj` gem.
- `Angela.xcodeproj/project.pbxproj` - generated Xcode project with app and unit test targets.
- `Angela/Info.plist` - camera and photo-library usage descriptions.
- `Angela/Angela.entitlements` - empty baseline entitlements file for future extension.
- `AngelaTests/Info.plist` - unit test bundle plist.
- `Vendor/ARTIFACTS.md` - artifact manifest, source paths, expected names, and local provisioning notes.

Create these app files:

- `Angela/App/AngelaApp.swift` - SwiftUI app entry point.
- `Angela/App/AppEnvironment.swift` - constructs production services.
- `Angela/Presentation/RootView.swift` - app root and dependency injection boundary.
- `Angela/Presentation/Camera/CameraView.swift` - camera screen.
- `Angela/Presentation/Camera/CameraViewModel.swift` - main-actor camera UI state.
- `Angela/Presentation/Camera/CameraPreviewView.swift` - `AVCaptureVideoPreviewLayer` bridge.
- `Angela/Presentation/Editor/EditorView.swift` - post-capture review/editor screen.
- `Angela/Presentation/Editor/EditorViewModel.swift` - editor control state and recipe updates.
- `Angela/Presentation/Components/GuidanceOverlayView.swift` - live guidance cards and crop overlay.
- `Angela/Presentation/Components/PermissionStateView.swift` - permission/model unavailable states.
- `Angela/Capture/CameraSessionController.swift` - AVFoundation session ownership.
- `Angela/Capture/PhotoCaptureModels.swift` - captured photo and output state models.
- `Angela/Perception/FrameAnalysisCoordinator.swift` - throttling and analysis orchestration.
- `Angela/Perception/FrameImageExporter.swift` - temporary JPEG export from camera sample buffers.
- `Angela/Perception/TemporaryImageStore.swift` - temp JPEG tracking and cleanup.
- `Angela/Perception/LiveCameraAnalysisService.swift` - sample-buffer to guidance service wiring.
- `Angela/Perception/FrameMetricsEstimator.swift` - luma, histogram, contrast, shadow/highlight metrics.
- `Angela/Perception/FrameChangePolicy.swift` - cheap frame-change heuristic.
- `Angela/Perception/VisionSubjectDetector.swift` - Vision subject/saliency candidate extraction.
- `Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.h` - ObjC++ runtime interface.
- `Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.mm` - llama.cpp/mtmd implementation adapted from MuseLens.
- `Angela/Inference/ModelArtifactResolver.swift` - bundle model and mmproj resolution.
- `Angela/Inference/VisionModelRunner.swift` - single actor around runtime load/inference.
- `Angela/Inference/LiveGuidancePipeline.swift` - VLM prompt/infer/parse/retry/stale-result flow.
- `Angela/Inference/PostCaptureAnalysisPipeline.swift` - post-capture guidance to edit recipe mapping.
- `Angela/Inference/GuidancePromptBuilder.swift` - prompt text and schema injection.
- `Angela/Inference/GuidanceParser.swift` - JSON extraction, decoding, validation, clamping.
- `Angela/Inference/PhotographyGuidanceModels.swift` - `FrameAnalysisInput`, `PhotoGuidanceResult`, suggestion models.
- `Angela/Enhancement/EditRecipe.swift` - reversible edit recipe.
- `Angela/Enhancement/LUTRegistry.swift` - fixed v1 LUT ids and file mapping.
- `Angela/Enhancement/CubeLUTLoader.swift` - `.cube` parser.
- `Angela/Enhancement/EditRenderer.swift` - Core Image render pipeline.
- `Angela/DataConfig/RuntimeConfig.swift` - local config for FPS, token, image-size, thermal policy, enabled LUT ids.
- `Angela/DataConfig/Diagnostics.swift` - privacy-safe diagnostic payloads.
- `Angela/Resources/LUTs/*.cube` - five v1 LUT files.

Create these tests:

- `AngelaTests/Inference/GuidancePromptBuilderTests.swift`
- `AngelaTests/Inference/GuidanceParserTests.swift`
- `AngelaTests/Inference/ModelArtifactResolverTests.swift`
- `AngelaTests/Inference/LiveGuidancePipelineTests.swift`
- `AngelaTests/Inference/PostCaptureAnalysisPipelineTests.swift`
- `AngelaTests/Inference/ModelArtifactBundleLayoutTests.swift`
- `AngelaTests/Enhancement/LUTRegistryTests.swift`
- `AngelaTests/Enhancement/EditRendererTests.swift`
- `AngelaTests/Presentation/EditorViewModelTests.swift`
- `AngelaTests/Perception/FrameChangePolicyTests.swift`
- `AngelaTests/Perception/FrameMetricsEstimatorTests.swift`
- `AngelaTests/DataConfig/RuntimeConfigTests.swift`

Reference source files:

- `/Users/bo/Code/angela/docs/superpowers/specs/2026-04-15-angela-ios-app-design.md`
- `/Users/bo/Code/angela/ios_smart_camera_technical_design_v1.md`
- `/Users/bo/Code/muse lens/MuseLens/RuntimeSpike/MuseLlamaMtmdRuntime.h`
- `/Users/bo/Code/muse lens/MuseLens/RuntimeSpike/MuseLlamaMtmdRuntime.mm`
- `/Users/bo/Code/muse lens/MuseLens/RuntimeSpike/QwenRuntimeArtifacts.swift`
- `/Users/bo/Code/muse lens/Vendor/llama.cpp/MuseLlamaMtmd.xcframework`
- `/Users/bo/Code/muse lens/Vendor/runtime-artifacts/qwen3.5-0.8b/Qwen3.5-0.8B-Q4_K_M.gguf`
- `/Users/bo/Code/muse lens/Vendor/runtime-artifacts/qwen3.5-0.8b/mmproj-F16.gguf`

---

### Task 1: Xcode Project Shell

**Files:**
- Create: `.gitignore`
- Create: `scripts/generate_xcode_project.rb`
- Generate: `Angela.xcodeproj/project.pbxproj`
- Create: `Angela/Info.plist`
- Create: `Angela/Angela.entitlements`
- Create: `Angela/App/AngelaApp.swift`
- Create: `Angela/Presentation/RootView.swift`
- Create: `AngelaTests/Info.plist`
- Create: `AngelaTests/SmokeTests.swift`

- [ ] **Step 1: Write the failing smoke test**

Create `AngelaTests/SmokeTests.swift`:

```swift
import XCTest
@testable import Angela

final class SmokeTests: XCTestCase {
    func testAppNameIsAngela() {
        XCTAssertEqual(AppIdentity.displayName, "Angela")
    }
}
```

- [ ] **Step 2: Create minimal app identity and SwiftUI shell**

Create `Angela/App/AngelaApp.swift`:

```swift
import SwiftUI

enum AppIdentity {
    static let displayName = "Angela"
}

@main
struct AngelaApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
```

Create `Angela/Presentation/RootView.swift`:

```swift
import SwiftUI

struct RootView: View {
    var body: some View {
        Text(AppIdentity.displayName)
            .font(.headline)
    }
}
```

- [ ] **Step 3: Create plist files**

Create `Angela/Info.plist` with these keys:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>$(DEVELOPMENT_LANGUAGE)</string>
  <key>CFBundleExecutable</key><string>$(EXECUTABLE_NAME)</string>
  <key>CFBundleIdentifier</key><string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>Angela</string>
  <key>CFBundlePackageType</key><string>$(PRODUCT_BUNDLE_PACKAGE_TYPE)</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSRequiresIPhoneOS</key><true/>
  <key>NSCameraUsageDescription</key><string>Angela uses the camera to analyze scenes and provide on-device photography guidance.</string>
  <key>NSPhotoLibraryAddUsageDescription</key><string>Angela saves edited photos you choose to export.</string>
  <key>UIApplicationSceneManifest</key>
  <dict>
    <key>UIApplicationSupportsMultipleScenes</key><false/>
  </dict>
</dict>
</plist>
```

Create `AngelaTests/Info.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>$(DEVELOPMENT_LANGUAGE)</string>
  <key>CFBundleExecutable</key><string>$(EXECUTABLE_NAME)</string>
  <key>CFBundleIdentifier</key><string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>AngelaTests</string>
  <key>CFBundlePackageType</key><string>$(PRODUCT_BUNDLE_PACKAGE_TYPE)</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
</dict>
</plist>
```

Create `Angela/Angela.entitlements`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict/>
</plist>
```

- [ ] **Step 4: Create `.gitignore`**

Create `.gitignore`:

```gitignore
DerivedData/
.build/
build/
*.xcworkspace/xcuserdata/
*.xcodeproj/xcuserdata/
*.xcuserstate
*.dSYM
*.ipa
*.gguf
```

- [ ] **Step 5: Create the Xcode project generator**

Create `scripts/generate_xcode_project.rb`:

```ruby
#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "pathname"
require "xcodeproj"

ROOT = Pathname.new(File.expand_path("..", __dir__))
PROJECT_PATH = ROOT + "Angela.xcodeproj"

FileUtils.rm_rf(PROJECT_PATH)
project = Xcodeproj::Project.new(PROJECT_PATH.to_s)

app = project.new_target(:application, "Angela", :ios, "17.0")
tests = project.new_target(:unit_test_bundle, "AngelaTests", :ios, "17.0")
tests.add_dependency(app)

def apply_common_settings(target)
  target.build_configurations.each do |config|
    settings = config.build_settings
    settings["IPHONEOS_DEPLOYMENT_TARGET"] = "17.0"
    settings["SWIFT_VERSION"] = "5.0"
    settings["TARGETED_DEVICE_FAMILY"] = "1"
    settings["CODE_SIGN_STYLE"] = "Automatic"
    settings["CLANG_CXX_LANGUAGE_STANDARD"] = "gnu++17"
    settings["CLANG_CXX_LIBRARY"] = "libc++"
  end
end

apply_common_settings(app)
apply_common_settings(tests)

app.build_configurations.each do |config|
  settings = config.build_settings
  settings["PRODUCT_BUNDLE_IDENTIFIER"] = "com.bo.angela"
  settings["INFOPLIST_FILE"] = "Angela/Info.plist"
  settings["CODE_SIGN_ENTITLEMENTS"] = "Angela/Angela.entitlements"
  settings["PRODUCT_NAME"] = "Angela"
  settings["SWIFT_OBJC_BRIDGING_HEADER"] = "Angela/Angela-Bridging-Header.h" if File.exist?(ROOT + "Angela/Angela-Bridging-Header.h")
end

tests.build_configurations.each do |config|
  settings = config.build_settings
  settings["PRODUCT_BUNDLE_IDENTIFIER"] = "com.bo.angela.tests"
  settings["INFOPLIST_FILE"] = "AngelaTests/Info.plist"
  settings["PRODUCT_NAME"] = "AngelaTests"
  settings["TEST_HOST"] = "$(BUILT_PRODUCTS_DIR)/Angela.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Angela"
  settings["BUNDLE_LOADER"] = "$(TEST_HOST)"
end

def group_for(project, relative_path)
  current = project.main_group
  relative_path.dirname.each_filename do |part|
    current = current[part] || current.new_group(part, part)
  end
  current
end

def add_source(project, target, absolute_path)
  relative = absolute_path.relative_path_from(ROOT)
  group = group_for(project, relative)
  ref = group.files.find { |file| file.path == relative.basename.to_s } || group.new_file(relative.to_s)
  target.add_file_references([ref])
end

def add_resource(project, target, path)
  return unless File.exist?(path)

  pathname = Pathname.new(path)
  if pathname.directory?
    Dir[pathname + "*"].sort.each do |child|
      add_resource(project, target, child)
    end
    return
  end

  relative = pathname.relative_path_from(ROOT)
  group = group_for(project, relative)
  ref = group.files.find { |file| file.path == relative.to_s } || group.new_file(relative.to_s)
  target.resources_build_phase.add_file_reference(ref, true)
end

Dir[ROOT + "Angela/**/*.swift"].each { |path| add_source(project, app, Pathname.new(path)) }
Dir[ROOT + "Angela/**/*.mm"].each { |path| add_source(project, app, Pathname.new(path)) }
Dir[ROOT + "AngelaTests/**/*.swift"].each { |path| add_source(project, tests, Pathname.new(path)) }

[
  ROOT + "Angela/Resources/LUTs",
  ROOT + "Vendor/runtime-artifacts/qwen3.5-0.8b"
].each { |path| add_resource(project, app, path) }

xcframework = ROOT + "Vendor/llama.cpp/MuseLlamaMtmd.xcframework"
if File.exist?(xcframework)
  ref = project.frameworks_group.new_file(xcframework.relative_path_from(ROOT).to_s)
  app.frameworks_build_phase.add_file_reference(ref)
end

%w[AVFoundation Vision CoreImage Photos UIKit SwiftUI].each do |framework|
  ref = project.frameworks_group.new_file("System/Library/Frameworks/#{framework}.framework")
  ref.source_tree = "SDKROOT"
  app.frameworks_build_phase.add_file_reference(ref)
end

project.save
```

Run:

```bash
chmod +x scripts/generate_xcode_project.rb
ruby -e 'require "xcodeproj"; puts Xcodeproj::VERSION'
scripts/generate_xcode_project.rb
```

Expected: Ruby prints the installed `xcodeproj` version and `Angela.xcodeproj/project.pbxproj` is generated. Do not hand-edit `project.pbxproj`; rerun this script whenever source, resource, framework, or bridge settings change.

- [ ] **Step 6: Run the smoke test**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17'
```

Expected: build succeeds and `SmokeTests/testAppNameIsAngela` passes. If `iPhone 17` is unavailable, run `xcrun simctl list devices available` and use the newest available iPhone simulator, then record the actual destination in the commit message body.

- [ ] **Step 7: Commit**

```bash
git add .gitignore scripts/generate_xcode_project.rb Angela.xcodeproj Angela AngelaTests
git commit -m "Create Angela iOS project shell"
```

---

### Task 2: Domain Models And Runtime Config

**Files:**
- Create: `Angela/Inference/PhotographyGuidanceModels.swift`
- Create: `Angela/DataConfig/RuntimeConfig.swift`
- Create: `Angela/DataConfig/Diagnostics.swift`
- Create: `AngelaTests/DataConfig/RuntimeConfigTests.swift`

- [ ] **Step 1: Write tests for defaults and guidance clamping inputs**

Create `AngelaTests/DataConfig/RuntimeConfigTests.swift`:

```swift
import XCTest
@testable import Angela

final class RuntimeConfigTests: XCTestCase {
    func testDefaultRuntimeConfigMatchesV1Budget() {
        let config = RuntimeConfig.v1
        XCTAssertEqual(config.liveAnalysisFPS, 1.0)
        XCTAssertEqual(config.seriousThermalAnalysisFPS, 0.33, accuracy: 0.001)
        XCTAssertEqual(config.liveImageLongEdge, 512)
        XCTAssertEqual(config.seriousThermalImageLongEdge, 448)
        XCTAssertEqual(config.postCaptureImageLongEdge, 1024)
        XCTAssertEqual(config.liveMaxTokens, 192)
        XCTAssertEqual(config.liveRetryMaxTokens, 96)
        XCTAssertEqual(config.postCaptureMaxTokens, 256)
        XCTAssertEqual(config.postCaptureRetryMaxTokens, 128)
        XCTAssertEqual(config.enabledLUTIDs, ["neutral_clean", "soft_film_daylight", "warm_indoor", "night_clean", "landscape_vivid"])
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/RuntimeConfigTests
```

Expected: fail because `RuntimeConfig` is not defined.

- [ ] **Step 3: Implement domain models and config**

Create `Angela/DataConfig/RuntimeConfig.swift`:

```swift
import Foundation

struct RuntimeConfig: Equatable, Sendable {
    let liveAnalysisFPS: Double
    let seriousThermalAnalysisFPS: Double
    let liveImageLongEdge: Int
    let seriousThermalImageLongEdge: Int
    let postCaptureImageLongEdge: Int
    let liveMaxTokens: Int
    let liveRetryMaxTokens: Int
    let postCaptureMaxTokens: Int
    let postCaptureRetryMaxTokens: Int
    let enabledLUTIDs: [String]

    static let v1 = RuntimeConfig(
        liveAnalysisFPS: 1.0,
        seriousThermalAnalysisFPS: 0.33,
        liveImageLongEdge: 512,
        seriousThermalImageLongEdge: 448,
        postCaptureImageLongEdge: 1024,
        liveMaxTokens: 192,
        liveRetryMaxTokens: 96,
        postCaptureMaxTokens: 256,
        postCaptureRetryMaxTokens: 128,
        enabledLUTIDs: ["neutral_clean", "soft_film_daylight", "warm_indoor", "night_clean", "landscape_vivid"]
    )
}
```

Create `Angela/Inference/PhotographyGuidanceModels.swift`:

```swift
import CoreGraphics
import Foundation

enum AnalysisMode: String, Codable, Sendable {
    case live
    case postCapture = "post_capture"
}

enum WhiteBalanceShift: String, Codable, Sendable {
    case cooler
    case neutral
    case warmer
}

enum GuidanceCategory: String, Codable, Sendable {
    case exposure
    case composition
    case focus
    case whiteBalance = "white_balance"
    case style
    case risk
}

enum CameraOrientation: String, Codable, Equatable, Sendable {
    case portrait
    case portraitUpsideDown
    case landscapeLeft
    case landscapeRight
    case unknown
}

enum ThermalCondition: String, Codable, Equatable, Sendable {
    case nominal
    case fair
    case serious
    case critical

    init(processInfoState: ProcessInfo.ThermalState) {
        switch processInfoState {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        @unknown default: self = .serious
        }
    }
}

struct CandidateRect: Equatable, Sendable {
    let rect: CGRect
    let source: String
}

struct FrameMetrics: Equatable, Sendable {
    let averageLuma: Double
    let highlightRatio: Double
    let shadowRatio: Double
    let contrastScore: Double
    let rollDegrees: Double
    let histogram16: [Double]
}

struct FrameAnalysisInput: Equatable, Sendable {
    let frameID: UUID
    let timestamp: Date
    let orientation: CameraOrientation
    let mode: AnalysisMode
    let imageFileURL: URL
    let imageSize: CGSize
    let subjectCandidates: [CandidateRect]
    let cropCandidates: [CandidateRect]
    let metrics: FrameMetrics
    let thermalCondition: ThermalCondition
}

struct GuidanceSuggestion: Codable, Equatable, Sendable {
    let category: GuidanceCategory
    let title: String
    let reason: String
    let confidence: Double
}

struct PhotoGuidanceResult: Codable, Equatable, Sendable {
    let schemaVersion: Int
    let sceneType: String
    let subjectBBox: CGRect
    let exposureEVSuggestion: Double
    let whiteBalanceShift: WhiteBalanceShift
    let cropRect: CGRect
    let lutID: String
    let suggestions: [GuidanceSuggestion]
    let confidence: Double
}
```

Create `Angela/DataConfig/Diagnostics.swift`:

```swift
import Foundation

struct InferenceDiagnostics: Equatable, Sendable {
    let modelLoaded: Bool
    let imagePrepareMilliseconds: Int
    let inferenceMilliseconds: Int
    let generatedTokens: Int
    let errorCode: String?
}
```

- [ ] **Step 4: Run test to verify it passes**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/RuntimeConfigTests
```

Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add Angela/Inference/PhotographyGuidanceModels.swift Angela/DataConfig/RuntimeConfig.swift Angela/DataConfig/Diagnostics.swift AngelaTests/DataConfig/RuntimeConfigTests.swift
git commit -m "Add guidance domain models and runtime config"
```

---

### Task 3: LUT Registry And Prompt Builder

**Files:**
- Create: `Angela/Enhancement/LUTRegistry.swift`
- Create: `Angela/Inference/GuidancePromptBuilder.swift`
- Create: `AngelaTests/Enhancement/LUTRegistryTests.swift`
- Create: `AngelaTests/Inference/GuidancePromptBuilderTests.swift`

- [ ] **Step 1: Write failing tests**

Create `AngelaTests/Enhancement/LUTRegistryTests.swift`:

```swift
import XCTest
@testable import Angela

final class LUTRegistryTests: XCTestCase {
    func testV1RegistryContainsOnlyApprovedIDs() {
        XCTAssertEqual(LUTRegistry.v1.ids, ["neutral_clean", "soft_film_daylight", "warm_indoor", "night_clean", "landscape_vivid"])
    }

    func testUnknownLUTFallsBackToNeutral() {
        XCTAssertEqual(LUTRegistry.v1.resolve("unknown").id, "neutral_clean")
    }
}
```

Create `AngelaTests/Inference/GuidancePromptBuilderTests.swift`:

```swift
import XCTest
@testable import Angela

final class GuidancePromptBuilderTests: XCTestCase {
    func testPromptContainsModeMetricsLUTIDsAndSchema() throws {
        let input = FrameAnalysisInput(
            frameID: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            timestamp: Date(timeIntervalSince1970: 0),
            orientation: .portrait,
            mode: .live,
            imageFileURL: URL(fileURLWithPath: "/tmp/frame.jpg"),
            imageSize: CGSize(width: 512, height: 384),
            subjectCandidates: [CandidateRect(rect: CGRect(x: 0.2, y: 0.2, width: 0.4, height: 0.5), source: "vision")],
            cropCandidates: [CandidateRect(rect: CGRect(x: 0.0, y: 0.0, width: 1.0, height: 1.0), source: "center")],
            metrics: FrameMetrics(
                averageLuma: 0.45,
                highlightRatio: 0.05,
                shadowRatio: 0.2,
                contrastScore: 0.35,
                rollDegrees: 2.0,
                histogram16: Array(repeating: 0.0625, count: 16)
            ),
            thermalCondition: .nominal
        )

        let prompt = GuidancePromptBuilder(registry: .v1).buildPrompt(for: input)

        XCTAssertTrue(prompt.contains("mode: live"))
        XCTAssertTrue(prompt.contains("\"average_luma\""))
        XCTAssertTrue(prompt.contains("\"orientation\":\"portrait\""))
        XCTAssertTrue(prompt.contains("\"subject_candidates\""))
        XCTAssertTrue(prompt.contains("\"crop_candidates\""))
        XCTAssertTrue(prompt.contains("0.45"))
        XCTAssertTrue(prompt.contains("neutral_clean"))
        XCTAssertTrue(prompt.contains("\"schema_version\": 1"))
        XCTAssertTrue(prompt.contains("Return one strict JSON object only"))
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/LUTRegistryTests -only-testing:AngelaTests/GuidancePromptBuilderTests
```

Expected: fail because `LUTRegistry` and `GuidancePromptBuilder` do not exist.

- [ ] **Step 3: Implement registry and prompt builder**

Create `Angela/Enhancement/LUTRegistry.swift`:

```swift
import Foundation

struct LUTProfile: Equatable, Sendable {
    let id: String
    let filename: String
    let displayName: String
}

struct LUTRegistry: Equatable, Sendable {
    let profiles: [LUTProfile]

    var ids: [String] { profiles.map(\.id) }

    func resolve(_ id: String) -> LUTProfile {
        profiles.first(where: { $0.id == id }) ?? profiles[0]
    }

    static let v1 = LUTRegistry(profiles: [
        LUTProfile(id: "neutral_clean", filename: "neutral_clean.cube", displayName: "Neutral Clean"),
        LUTProfile(id: "soft_film_daylight", filename: "soft_film_daylight.cube", displayName: "Soft Film Daylight"),
        LUTProfile(id: "warm_indoor", filename: "warm_indoor.cube", displayName: "Warm Indoor"),
        LUTProfile(id: "night_clean", filename: "night_clean.cube", displayName: "Night Clean"),
        LUTProfile(id: "landscape_vivid", filename: "landscape_vivid.cube", displayName: "Landscape Vivid")
    ])
}
```

Create `Angela/Inference/GuidancePromptBuilder.swift`:

```swift
import Foundation

struct GuidancePromptBuilder: Sendable {
    let registry: LUTRegistry

    func buildPrompt(for input: FrameAnalysisInput) -> String {
        let metricsJSON = """
        {"average_luma":\(format(input.metrics.averageLuma)),"highlight_ratio":\(format(input.metrics.highlightRatio)),"shadow_ratio":\(format(input.metrics.shadowRatio)),"contrast_score":\(format(input.metrics.contrastScore)),"roll_degrees":\(format(input.metrics.rollDegrees)),"orientation":"\(input.orientation.rawValue)","thermal_condition":"\(input.thermalCondition.rawValue)","subject_candidates":\(rects(input.subjectCandidates)),"crop_candidates":\(rects(input.cropCandidates))}
        """

        return """
        You are an on-device photography guidance engine for an iPhone camera.
        Return one strict JSON object only. Do not include markdown, explanations, or text outside JSON.

        mode: \(input.mode.rawValue)
        valid_lut_ids: [\(registry.ids.map { "\"\($0)\"" }.joined(separator: ","))]
        metrics:
        \(metricsJSON)

        JSON schema:
        {
          "schema_version": 1,
          "scene_type": "portrait|landscape|food|night|indoor|backlit|unknown",
          "subject_bbox": [0.0,0.0,1.0,1.0],
          "exposure_ev_suggestion": 0.0,
          "wb_shift": "cooler|neutral|warmer",
          "crop_rect": [0.0,0.0,1.0,1.0],
          "lut_id": "neutral_clean",
          "suggestions": [
            {"category":"exposure|composition|focus|white_balance|style|risk","title":"short command","reason":"short reason","confidence":0.0}
          ],
          "confidence": 0.0
        }
        """
    }

    private func rects(_ candidates: [CandidateRect]) -> String {
        let values = candidates.map { candidate in
            let r = candidate.rect
            return #"{"bbox":[\#(format(r.origin.x)),\#(format(r.origin.y)),\#(format(r.size.width)),\#(format(r.size.height))],"source":"\#(candidate.source)"}"#
        }
        return "[\(values.joined(separator: ","))]"
    }

    private func format(_ value: Double) -> String {
        String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
            .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\.$"#, with: ".0", options: .regularExpression)
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/LUTRegistryTests -only-testing:AngelaTests/GuidancePromptBuilderTests
```

Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add Angela/Enhancement/LUTRegistry.swift Angela/Inference/GuidancePromptBuilder.swift AngelaTests/Enhancement/LUTRegistryTests.swift AngelaTests/Inference/GuidancePromptBuilderTests.swift
git commit -m "Add LUT registry and guidance prompt builder"
```

---

### Task 4: Guidance JSON Parser

**Files:**
- Create: `Angela/Inference/GuidanceParser.swift`
- Create: `AngelaTests/Inference/GuidanceParserTests.swift`

- [ ] **Step 1: Write failing parser tests**

Create `AngelaTests/Inference/GuidanceParserTests.swift`:

```swift
import XCTest
@testable import Angela

final class GuidanceParserTests: XCTestCase {
    func testParsesStrictJSONAndClampsRanges() throws {
        let raw = """
        {"schema_version":1,"scene_type":"backlit","subject_bbox":[-0.1,0.2,1.4,0.5],"exposure_ev_suggestion":1.8,"wb_shift":"warmer","crop_rect":[0,0,1.2,1],"lut_id":"warm_indoor","suggestions":[{"category":"exposure","title":"Raise exposure","reason":"Subject is backlit","confidence":1.2}],"confidence":-0.3}
        """

        let result = try GuidanceParser(registry: .v1).parse(raw)

        XCTAssertEqual(result.schemaVersion, 1)
        XCTAssertEqual(result.sceneType, "backlit")
        XCTAssertEqual(result.exposureEVSuggestion, 1.0)
        XCTAssertEqual(result.lutID, "warm_indoor")
        XCTAssertEqual(result.confidence, 0.0)
        XCTAssertEqual(result.suggestions[0].confidence, 1.0)
        XCTAssertEqual(result.subjectBBox.origin.x, 0.0)
        XCTAssertEqual(result.cropRect.width, 1.0)
    }

    func testExtractsJSONAfterReasoningAndCodeFence() throws {
        let raw = """
        <think>ignored</think>
        ```json
        {"schema_version":1,"scene_type":"portrait","subject_bbox":[0.1,0.2,0.3,0.4],"exposure_ev_suggestion":0.3,"wb_shift":"neutral","crop_rect":[0,0,1,1],"lut_id":"unknown","suggestions":[{"category":"style","title":"Use clean look","reason":"Neutral scene","confidence":0.7}],"confidence":0.8}
        ```
        """

        let result = try GuidanceParser(registry: .v1).parse(raw)

        XCTAssertEqual(result.lutID, "neutral_clean")
    }

    func testRejectsMissingSuggestionReason() {
        let raw = """
        {"schema_version":1,"scene_type":"portrait","subject_bbox":[0,0,1,1],"exposure_ev_suggestion":0,"wb_shift":"neutral","crop_rect":[0,0,1,1],"lut_id":"neutral_clean","suggestions":[{"category":"style","title":"Use clean look","reason":"","confidence":0.7}],"confidence":0.8}
        """

        XCTAssertThrowsError(try GuidanceParser(registry: .v1).parse(raw))
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/GuidanceParserTests
```

Expected: fail because `GuidanceParser` is not defined.

- [ ] **Step 3: Implement parser**

Create `Angela/Inference/GuidanceParser.swift`:

```swift
import CoreGraphics
import Foundation

struct GuidanceParser: Sendable {
    enum ParserError: Error, Equatable {
        case invalidData
        case invalidPayload
        case emptySuggestionReason
    }

    private struct Payload: Decodable {
        let schemaVersion: Int
        let sceneType: String
        let subjectBBox: [Double]
        let exposureEVSuggestion: Double
        let wbShift: WhiteBalanceShift
        let cropRect: [Double]
        let lutID: String
        let suggestions: [GuidanceSuggestion]
        let confidence: Double

        enum CodingKeys: String, CodingKey {
            case schemaVersion = "schema_version"
            case sceneType = "scene_type"
            case subjectBBox = "subject_bbox"
            case exposureEVSuggestion = "exposure_ev_suggestion"
            case wbShift = "wb_shift"
            case cropRect = "crop_rect"
            case lutID = "lut_id"
            case suggestions
            case confidence
        }
    }

    let registry: LUTRegistry

    func parse(_ raw: String) throws -> PhotoGuidanceResult {
        let json = extractJSON(from: raw)
        guard let data = json.data(using: .utf8) else { throw ParserError.invalidData }
        let payload: Payload
        do {
            payload = try JSONDecoder().decode(Payload.self, from: data)
        } catch {
            throw ParserError.invalidPayload
        }
        guard payload.subjectBBox.count == 4, payload.cropRect.count == 4 else { throw ParserError.invalidPayload }
        guard payload.suggestions.allSatisfy({ !$0.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw ParserError.emptySuggestionReason
        }

        return PhotoGuidanceResult(
            schemaVersion: payload.schemaVersion,
            sceneType: payload.sceneType,
            subjectBBox: rect(payload.subjectBBox),
            exposureEVSuggestion: clamp(payload.exposureEVSuggestion, -1.0, 1.0),
            whiteBalanceShift: payload.wbShift,
            cropRect: rect(payload.cropRect),
            lutID: registry.resolve(payload.lutID).id,
            suggestions: payload.suggestions.map { suggestion in
                GuidanceSuggestion(
                    category: suggestion.category,
                    title: suggestion.title,
                    reason: suggestion.reason,
                    confidence: clamp(suggestion.confidence, 0.0, 1.0)
                )
            },
            confidence: clamp(payload.confidence, 0.0, 1.0)
        )
    }

    private func extractJSON(from raw: String) -> String {
        var text = raw
        if let thinkEnd = text.range(of: "</think>") {
            text = String(text[thinkEnd.upperBound...])
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            let lines = text.components(separatedBy: .newlines)
            text = lines
                .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("```") }
                .joined(separator: "\n")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func rect(_ values: [Double]) -> CGRect {
        CGRect(
            x: clamp(values[0], 0.0, 1.0),
            y: clamp(values[1], 0.0, 1.0),
            width: clamp(values[2], 0.0, 1.0),
            height: clamp(values[3], 0.0, 1.0)
        )
    }

    private func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> Double {
        min(max(value, lower), upper)
    }
}
```

- [ ] **Step 4: Run parser tests**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/GuidanceParserTests
```

Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add Angela/Inference/GuidanceParser.swift AngelaTests/Inference/GuidanceParserTests.swift
git commit -m "Add guidance JSON parser"
```

---

### Task 5: Model Artifact Manifest And Resolver

**Files:**
- Create: `Vendor/ARTIFACTS.md`
- Create: `Angela/Inference/ModelArtifactResolver.swift`
- Create: `AngelaTests/Inference/ModelArtifactResolverTests.swift`
- Copy in Task 6: `Vendor/llama.cpp/MuseLlamaMtmd.xcframework`
- Copy in Task 12: `Vendor/runtime-artifacts/qwen3.5-0.8b/Qwen3.5-0.8B-Q4_K_M.gguf`
- Copy in Task 12: `Vendor/runtime-artifacts/qwen3.5-0.8b/mmproj-F16.gguf`

- [ ] **Step 1: Write failing resolver tests**

Create `AngelaTests/Inference/ModelArtifactResolverTests.swift`:

```swift
import XCTest
@testable import Angela

final class ModelArtifactResolverTests: XCTestCase {
    func testMissingArtifactsReportBothExpectedNames() {
        let resolver = ModelArtifactResolver(bundle: .moduleLikeMissingBundle)

        XCTAssertThrowsError(try resolver.resolve()) { error in
            let message = String(describing: error)
            XCTAssertTrue(message.contains("Qwen3.5-0.8B-Q4_K_M.gguf"))
            XCTAssertTrue(message.contains("mmproj-F16.gguf"))
        }
    }
}

private extension Bundle {
    static var moduleLikeMissingBundle: Bundle {
        Bundle(for: ModelArtifactResolverTests.self)
    }
}
```

- [ ] **Step 2: Run resolver test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/ModelArtifactResolverTests
```

Expected: fail because `ModelArtifactResolver` is not defined.

- [ ] **Step 3: Implement resolver**

Create `Angela/Inference/ModelArtifactResolver.swift`:

```swift
import Foundation

struct ModelArtifacts: Equatable, Sendable {
    let modelURL: URL
    let mmprojURL: URL
}

enum ModelArtifactResolverError: LocalizedError, Equatable {
    case missingArtifacts([String])

    var errorDescription: String? {
        switch self {
        case let .missingArtifacts(names):
            return "Missing model artifacts: \(names.joined(separator: ", "))"
        }
    }
}

struct ModelArtifactResolver: Sendable {
    let bundle: Bundle

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func resolve() throws -> ModelArtifacts {
        let modelName = "Qwen3.5-0.8B-Q4_K_M"
        let mmprojName = "mmproj-F16"
        let subdirectory = "qwen3.5-0.8b"
        let modelURL = bundle.url(forResource: modelName, withExtension: "gguf", subdirectory: subdirectory)
            ?? bundle.url(forResource: modelName, withExtension: "gguf")
        let mmprojURL = bundle.url(forResource: mmprojName, withExtension: "gguf", subdirectory: subdirectory)
            ?? bundle.url(forResource: mmprojName, withExtension: "gguf")
        var missing: [String] = []
        if modelURL == nil { missing.append("\(modelName).gguf") }
        if mmprojURL == nil { missing.append("\(mmprojName).gguf") }
        if !missing.isEmpty { throw ModelArtifactResolverError.missingArtifacts(missing) }
        return ModelArtifacts(modelURL: modelURL!, mmprojURL: mmprojURL!)
    }
}
```

Create `Vendor/ARTIFACTS.md`:

```markdown
# Angela Runtime Artifacts

V1 expects these runtime artifacts to be present in app resources:

- `Vendor/runtime-artifacts/qwen3.5-0.8b/Qwen3.5-0.8B-Q4_K_M.gguf`
- `Vendor/runtime-artifacts/qwen3.5-0.8b/mmproj-F16.gguf`
- `Vendor/llama.cpp/MuseLlamaMtmd.xcframework`

Local reference source:

- `/Users/bo/Code/muse lens/Vendor/runtime-artifacts/qwen3.5-0.8b/Qwen3.5-0.8B-Q4_K_M.gguf`
- `/Users/bo/Code/muse lens/Vendor/runtime-artifacts/qwen3.5-0.8b/mmproj-F16.gguf`
- `/Users/bo/Code/muse lens/Vendor/llama.cpp/MuseLlamaMtmd.xcframework`

App Store model delivery and remote model updates are deferred.
```

- [ ] **Step 4: Run resolver tests**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/ModelArtifactResolverTests
```

Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add Vendor/ARTIFACTS.md Angela/Inference/ModelArtifactResolver.swift AngelaTests/Inference/ModelArtifactResolverTests.swift
git commit -m "Add model artifact resolver"
```

---

### Task 6: llama.cpp Runtime Bridge

**Files:**
- Create: `Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.h`
- Create: `Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.mm`
- Create: `Angela/Angela-Bridging-Header.h`
- Create: `Angela/Inference/VisionModelRunner.swift`
- Run: `scripts/generate_xcode_project.rb`
- Copy: `Vendor/llama.cpp/MuseLlamaMtmd.xcframework`

- [ ] **Step 1: Copy vendor xcframework**

Run:

```bash
mkdir -p Vendor/llama.cpp
cp -R '/Users/bo/Code/muse lens/Vendor/llama.cpp/MuseLlamaMtmd.xcframework' Vendor/llama.cpp/
```

Expected: `Vendor/llama.cpp/MuseLlamaMtmd.xcframework/Info.plist` exists.

- [ ] **Step 2: Write compile-time Swift runner test**

Create `AngelaTests/Inference/VisionModelRunnerCompileTests.swift`:

```swift
import XCTest
@testable import Angela

final class VisionModelRunnerCompileTests: XCTestCase {
    func testRunnerCanBeCreatedWithUnavailableArtifacts() async {
        let runner = VisionModelRunner(
            artifacts: ModelArtifacts(
                modelURL: URL(fileURLWithPath: "/missing/model.gguf"),
                mmprojURL: URL(fileURLWithPath: "/missing/mmproj.gguf")
            )
        )
        let loaded = await runner.isLoaded
        XCTAssertFalse(loaded)
    }
}
```

- [ ] **Step 3: Run test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/VisionModelRunnerCompileTests
```

Expected: fail because `VisionModelRunner` and the bridge are missing.

- [ ] **Step 4: Adapt ObjC++ bridge**

Copy the implementation pattern from `/Users/bo/Code/muse lens/MuseLens/RuntimeSpike/MuseLlamaMtmdRuntime.h` and `.mm`, but rename all public symbols:

- `MuseLlamaMtmdRuntime` -> `AngelaLlamaMtmdRuntime`
- error domain -> `AngelaLlamaMtmdRuntime`
- log prefix -> `[AngelaRuntime]`

The header must expose:

```objc
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface AngelaLlamaMtmdRuntime : NSObject

- (BOOL)loadModelAtPath:(NSString *)modelPath
             mmprojPath:(NSString *)mmprojPath
                  error:(NSError * _Nullable __autoreleasing *)error;

- (nullable NSString *)runImageInferenceAtPath:(NSString *)imagePath
                                        prompt:(NSString *)prompt
                                     maxTokens:(NSInteger)maxTokens
                                         error:(NSError * _Nullable __autoreleasing *)error;

@end

NS_ASSUME_NONNULL_END
```

Create the bridge by copying the MuseLens runtime and applying only this mechanical adaptation:

```bash
mkdir -p Angela/Inference/Runtime
cp '/Users/bo/Code/muse lens/MuseLens/RuntimeSpike/MuseLlamaMtmdRuntime.h' Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.h
cp '/Users/bo/Code/muse lens/MuseLens/RuntimeSpike/MuseLlamaMtmdRuntime.mm' Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.mm
perl -0pi -e 's/MuseLlamaMtmdRuntime/AngelaLlamaMtmdRuntime/g; s/MuseRuntime/AngelaRuntime/g; s/\\[RuntimeSpike\\]/[AngelaRuntime]/g' Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.h Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.mm
```

Then inspect the adapted `.mm` and keep the MuseLens-proven llama.cpp/mtmd sequence unchanged:

- backend init once with `llama_backend_init()`
- model load with `llama_model_load_from_file`
- context init with `llama_init_from_model`
- projector load with `mtmd_init_from_file`
- image load with `mtmd_helper_bitmap_init_from_file`
- prompt image marker through `mtmd_default_marker()`
- chat template application through `llama_chat_apply_template`
- tokenization through `mtmd_tokenize`
- prompt evaluation through `mtmd_helper_eval_chunks`
- greedy token generation through `llama_sampler_sample`, `llama_sampler_accept`, and `llama_decode`
- batch lifecycle through `llama_batch_init` and `llama_batch_free`

The adapted `runImageInferenceAtPath:prompt:maxTokens:error:` must call both of these before each request is tokenized:

```objc
llama_memory_clear(llama_get_memory(_context), true);
llama_sampler_reset(_sampler);
```

This per-call reset is required by `LiveGuidancePipeline` retry behavior. Do not remove it to optimize multi-turn context.

Verify the adaptation:

```bash
rg -n 'MuseLlamaMtmdRuntime|RuntimeSpike' Angela/Inference/Runtime
rg -n 'llama_memory_clear|llama_sampler_reset|mtmd_helper_eval_chunks|llama_batch_free' Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.mm
```

Expected: the first command has no output; the second command finds all four required runtime calls.

- [ ] **Step 5: Add bridging header**

Create `Angela/Angela-Bridging-Header.h`:

```objc
#import "Inference/Runtime/AngelaLlamaMtmdRuntime.h"
```

- [ ] **Step 6: Implement actor wrapper**

Create `Angela/Inference/VisionModelRunner.swift`:

```swift
import Foundation

actor VisionModelRunner {
    enum RunnerError: Error, Equatable {
        case imageInputMissing
    }

    private let artifacts: ModelArtifacts
    private let runtime: AngelaLlamaMtmdRuntime
    private var loaded = false

    var isLoaded: Bool { loaded }

    init(artifacts: ModelArtifacts, runtime: AngelaLlamaMtmdRuntime = AngelaLlamaMtmdRuntime()) {
        self.artifacts = artifacts
        self.runtime = runtime
    }

    func infer(imageURL: URL, prompt: String, maxTokens: Int) async throws -> String {
        try Task.checkCancellation()
        if !loaded {
            try runtime.loadModel(atPath: artifacts.modelURL.path, mmprojPath: artifacts.mmprojURL.path)
            loaded = true
        }
        // The ObjC++ llama.cpp call is blocking. The actor intentionally serializes it so only one
        // runtime request can touch llama/mtmd state at a time; FrameAnalysisCoordinator prevents queue buildup.
        let output = try runtime.runImageInference(atPath: imageURL.path, prompt: prompt, maxTokens: maxTokens)
        try Task.checkCancellation()
        return output
    }
}

private extension AngelaLlamaMtmdRuntime {
    func loadModel(atPath modelPath: String, mmprojPath: String) throws {
        var error: NSError?
        let ok = loadModel(atPath: modelPath, mmprojPath: mmprojPath, error: &error)
        if !ok { throw error ?? NSError(domain: "AngelaLlamaMtmdRuntime", code: -1) }
    }

    func runImageInference(atPath imagePath: String, prompt: String, maxTokens: Int) throws -> String {
        var error: NSError?
        let output = runImageInference(atPath: imagePath, prompt: prompt, maxTokens: maxTokens, error: &error)
        if let output { return output }
        throw error ?? NSError(domain: "AngelaLlamaMtmdRuntime", code: -2)
    }
}
```

- [ ] **Step 7: Regenerate project settings**

Run:

```bash
scripts/generate_xcode_project.rb
```

Expected: the generated project includes `Angela/Inference/Runtime/AngelaLlamaMtmdRuntime.mm`, links `Vendor/llama.cpp/MuseLlamaMtmd.xcframework`, and sets `SWIFT_OBJC_BRIDGING_HEADER = Angela/Angela-Bridging-Header.h`. Do not hand-edit `Angela.xcodeproj/project.pbxproj`.

- [ ] **Step 8: Run compile test**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/VisionModelRunnerCompileTests
```

Expected: pass.

- [ ] **Step 9: Commit**

```bash
git add Angela/Inference/Runtime Angela/Angela-Bridging-Header.h Angela/Inference/VisionModelRunner.swift Vendor/llama.cpp Angela.xcodeproj AngelaTests/Inference/VisionModelRunnerCompileTests.swift
git commit -m "Add llama.cpp VLM runtime bridge"
```

---

### Task 7: Perception Metrics And Frame Change Policy

**Files:**
- Create: `Angela/Perception/FrameMetricsEstimator.swift`
- Create: `Angela/Perception/FrameChangePolicy.swift`
- Create: `AngelaTests/Perception/FrameMetricsEstimatorTests.swift`
- Create: `AngelaTests/Perception/FrameChangePolicyTests.swift`

- [ ] **Step 1: Write failing frame-change tests**

Create `AngelaTests/Perception/FrameChangePolicyTests.swift`:

```swift
import XCTest
@testable import Angela

final class FrameChangePolicyTests: XCTestCase {
    func testAcceptsWhenHistogramDistanceExceedsThreshold() {
        let previous = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 0), averageLuma: 0.4, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 0)
        var changedHistogram = Array(repeating: 0.0625, count: 16)
        changedHistogram[0] = 0.25
        changedHistogram[1] = 0.0
        let current = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 1), averageLuma: 0.4, histogram16: changedHistogram, rollDegrees: 0)

        XCTAssertTrue(FrameChangePolicy.v1.shouldAccept(current: current, previous: previous))
    }

    func testAcceptsWhenPreviousAnalysisIsOlderThanSixSeconds() {
        let previous = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 0), averageLuma: 0.4, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 0)
        let current = FrameChangeSnapshot(timestamp: Date(timeIntervalSince1970: 7), averageLuma: 0.4, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 0)

        XCTAssertTrue(FrameChangePolicy.v1.shouldAccept(current: current, previous: previous))
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/FrameChangePolicyTests
```

Expected: fail because frame-change types are missing.

- [ ] **Step 3: Implement frame-change policy**

Create `Angela/Perception/FrameChangePolicy.swift`:

```swift
import Foundation

struct FrameChangeSnapshot: Equatable, Sendable {
    let timestamp: Date
    let averageLuma: Double
    let histogram16: [Double]
    let rollDegrees: Double
}

struct FrameChangePolicy: Equatable, Sendable {
    let histogramDistanceThreshold: Double
    let averageLumaDeltaThreshold: Double
    let rollDeltaThreshold: Double
    let maxAge: TimeInterval

    static let v1 = FrameChangePolicy(
        histogramDistanceThreshold: 0.12,
        averageLumaDeltaThreshold: 0.08,
        rollDeltaThreshold: 5.0,
        maxAge: 6.0
    )

    func shouldAccept(current: FrameChangeSnapshot, previous: FrameChangeSnapshot?) -> Bool {
        guard let previous else { return true }
        if current.timestamp.timeIntervalSince(previous.timestamp) >= maxAge { return true }
        if abs(current.averageLuma - previous.averageLuma) >= averageLumaDeltaThreshold { return true }
        if abs(current.rollDegrees - previous.rollDegrees) >= rollDeltaThreshold { return true }
        return histogramDistance(current.histogram16, previous.histogram16) >= histogramDistanceThreshold
    }

    private func histogramDistance(_ lhs: [Double], _ rhs: [Double]) -> Double {
        zip(lhs, rhs).map { abs($0 - $1) }.reduce(0, +)
    }
}
```

- [ ] **Step 4: Add fixture-based metrics estimator tests**

Create `AngelaTests/Perception/FrameMetricsEstimatorTests.swift` with a generated 2x2 image fixture:

```swift
import CoreGraphics
import XCTest
@testable import Angela

final class FrameMetricsEstimatorTests: XCTestCase {
    func testEstimatesAverageLumaShadowAndHighlightRatios() throws {
        let image = try makeTestImage()
        let metrics = try FrameMetricsEstimator().estimate(cgImage: image, rollDegrees: 3)

        XCTAssertEqual(metrics.histogram16.count, 16)
        XCTAssertEqual(metrics.rollDegrees, 3)
        XCTAssertGreaterThan(metrics.highlightRatio, 0)
        XCTAssertGreaterThan(metrics.shadowRatio, 0)
        XCTAssertGreaterThan(metrics.averageLuma, 0)
        XCTAssertLessThan(metrics.averageLuma, 1)
    }

    private func makeTestImage() throws -> CGImage {
        let bytes: [UInt8] = [
            0, 0, 0, 255,
            255, 255, 255, 255,
            128, 128, 128, 255,
            64, 64, 64, 255
        ]
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(
            width: 2,
            height: 2,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: 8,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )!
    }
}
```

- [ ] **Step 5: Implement metrics estimator**

Create `Angela/Perception/FrameMetricsEstimator.swift`:

```swift
import CoreGraphics
import Foundation

struct FrameMetricsEstimator: Sendable {
    enum EstimatorError: Error {
        case contextCreationFailed
    }

    func estimate(cgImage: CGImage, rollDegrees: Double) throws -> FrameMetrics {
        let width = cgImage.width
        let height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw EstimatorError.contextCreationFailed
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var histogram = Array(repeating: 0.0, count: 16)
        var lumaSum = 0.0
        var shadowCount = 0
        var highlightCount = 0
        let count = width * height

        for index in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[index]) / 255.0
            let g = Double(pixels[index + 1]) / 255.0
            let b = Double(pixels[index + 2]) / 255.0
            let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
            lumaSum += luma
            histogram[min(15, Int(luma * 16.0))] += 1.0
            if luma <= 0.12 { shadowCount += 1 }
            if luma >= 0.92 { highlightCount += 1 }
        }

        let normalizedHistogram = histogram.map { $0 / Double(count) }
        let average = lumaSum / Double(count)
        let contrast = normalizedHistogram.enumerated().reduce(0.0) { partial, item in
            let midpoint = (Double(item.offset) + 0.5) / 16.0
            return partial + abs(midpoint - average) * item.element
        }

        return FrameMetrics(
            averageLuma: average,
            highlightRatio: Double(highlightCount) / Double(count),
            shadowRatio: Double(shadowCount) / Double(count),
            contrastScore: contrast,
            rollDegrees: rollDegrees,
            histogram16: normalizedHistogram
        )
    }
}
```

- [ ] **Step 6: Run perception tests**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/FrameChangePolicyTests -only-testing:AngelaTests/FrameMetricsEstimatorTests
```

Expected: pass.

- [ ] **Step 7: Commit**

```bash
git add Angela/Perception/FrameMetricsEstimator.swift Angela/Perception/FrameChangePolicy.swift AngelaTests/Perception
git commit -m "Add frame metrics and change policy"
```

---

### Task 8: Core Image Edit Pipeline

**Files:**
- Create: `Angela/Enhancement/EditRecipe.swift`
- Create: `Angela/Enhancement/CubeLUTLoader.swift`
- Create: `Angela/Enhancement/EditRenderer.swift`
- Create: `AngelaTests/Enhancement/EditRendererTests.swift`

- [ ] **Step 1: Write failing edit-renderer test**

Create `AngelaTests/Enhancement/EditRendererTests.swift`:

```swift
import CoreImage
import XCTest
@testable import Angela

final class EditRendererTests: XCTestCase {
    func testRendererProducesCroppedImageExtent() throws {
        let image = CIImage(color: .red).cropped(to: CGRect(x: 0, y: 0, width: 100, height: 80))
        let recipe = EditRecipe(
            lutID: "neutral_clean",
            lutStrength: 0.0,
            exposureDelta: 0.5,
            temperatureDelta: 0.0,
            tintDelta: 0.0,
            highlightsDelta: 0.0,
            shadowsDelta: 0.0,
            cropRect: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        )

        let output = try EditRenderer(registry: .v1).renderPreview(image: image, recipe: recipe)

        XCTAssertEqual(output.extent.width, 50)
        XCTAssertEqual(output.extent.height, 40)
    }

    func testCubeLoaderParsesCubeRowsIntoRGBAFloatData() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("identity-2.cube")
        try """
        TITLE "identity"
        LUT_3D_SIZE 2
        0.0 0.0 0.0
        0.0 0.0 1.0
        0.0 1.0 0.0
        0.0 1.0 1.0
        1.0 0.0 0.0
        1.0 0.0 1.0
        1.0 1.0 0.0
        1.0 1.0 1.0
        """.write(to: url, atomically: true, encoding: .utf8)

        let cube = try CubeLUTLoader().loadCube(at: url)

        XCTAssertEqual(cube.dimension, 2)
        XCTAssertEqual(cube.data.count, 8 * 4 * MemoryLayout<Float>.size)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/EditRendererTests
```

Expected: fail because `EditRecipe` and `EditRenderer` are missing.

- [ ] **Step 3: Implement edit recipe and renderer**

Create `Angela/Enhancement/EditRecipe.swift`:

```swift
import CoreGraphics
import Foundation

struct EditRecipe: Equatable, Sendable {
    // V1 keeps the source photo URL outside the recipe because the editor works on the just-captured image only.
    // Add a source asset reference here when multi-photo editing is introduced.
    let lutID: String
    let lutStrength: Double
    let exposureDelta: Double
    let temperatureDelta: Double
    let tintDelta: Double
    let highlightsDelta: Double
    let shadowsDelta: Double
    let cropRect: CGRect
}
```

Create `Angela/Enhancement/EditRenderer.swift`:

```swift
import CoreImage
import Foundation

final class EditRenderer: @unchecked Sendable {
    enum RenderError: Error {
        case filterFailed(String)
        case missingLUTResource(String)
    }

    private let context = CIContext()
    private let registry: LUTRegistry
    private let lutLoader: CubeLUTLoader
    private let bundle: Bundle

    init(registry: LUTRegistry, lutLoader: CubeLUTLoader = CubeLUTLoader(), bundle: Bundle = .main) {
        self.registry = registry
        self.lutLoader = lutLoader
        self.bundle = bundle
    }

    func renderPreview(image: CIImage, recipe: EditRecipe) throws -> CIImage {
        var output = image
        output = try exposure(output, ev: recipe.exposureDelta)
        output = try temperatureTint(output, temperatureDelta: recipe.temperatureDelta, tintDelta: recipe.tintDelta)
        output = try highlightShadow(output, highlights: recipe.highlightsDelta, shadows: recipe.shadowsDelta)
        output = try lut(output, original: image, recipe: recipe)
        output = crop(output, normalized: recipe.cropRect)
        return output
    }

    private func exposure(_ image: CIImage, ev: Double) throws -> CIImage {
        guard let filter = CIFilter(name: "CIExposureAdjust") else { throw RenderError.filterFailed("CIExposureAdjust") }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(min(max(ev, -1.0), 1.0), forKey: kCIInputEVKey)
        guard let output = filter.outputImage else { throw RenderError.filterFailed("CIExposureAdjust output") }
        return output
    }

    private func temperatureTint(_ image: CIImage, temperatureDelta: Double, tintDelta: Double) throws -> CIImage {
        guard abs(temperatureDelta) > 0.0001 || abs(tintDelta) > 0.0001 else { return image }
        guard let filter = CIFilter(name: "CITemperatureAndTint") else { throw RenderError.filterFailed("CITemperatureAndTint") }
        let neutral = CIVector(x: 6500, y: 0)
        let target = CIVector(x: 6500 + temperatureDelta * 1000, y: tintDelta * 100)
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(neutral, forKey: "inputNeutral")
        filter.setValue(target, forKey: "inputTargetNeutral")
        guard let output = filter.outputImage else { throw RenderError.filterFailed("CITemperatureAndTint output") }
        return output
    }

    private func highlightShadow(_ image: CIImage, highlights: Double, shadows: Double) throws -> CIImage {
        guard let filter = CIFilter(name: "CIHighlightShadowAdjust") else { throw RenderError.filterFailed("CIHighlightShadowAdjust") }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(shadows, forKey: "inputShadowAmount")
        filter.setValue(highlights, forKey: "inputHighlightAmount")
        return filter.outputImage ?? image
    }

    private func lut(_ image: CIImage, original: CIImage, recipe: EditRecipe) throws -> CIImage {
        guard recipe.lutStrength > 0 else { return image }
        let profile = registry.resolve(recipe.lutID)
        guard let url = bundle.url(forResource: profile.id, withExtension: "cube", subdirectory: "LUTs") else {
            throw RenderError.missingLUTResource(profile.filename)
        }
        let cube = try lutLoader.loadCube(at: url)
        guard let filter = CIFilter(name: "CIColorCubeWithColorSpace") else { throw RenderError.filterFailed("CIColorCubeWithColorSpace") }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(cube.dimension, forKey: "inputCubeDimension")
        filter.setValue(cube.data, forKey: "inputCubeData")
        filter.setValue(CGColorSpace(name: CGColorSpace.sRGB)!, forKey: "inputColorSpace")
        guard let lutImage = filter.outputImage else { throw RenderError.filterFailed("CIColorCubeWithColorSpace output") }
        guard let blend = CIFilter(name: "CIBlendWithAlphaMask") else { throw RenderError.filterFailed("CIBlendWithAlphaMask") }
        let strength = min(max(recipe.lutStrength, 0.0), 1.0)
        let mask = CIImage(color: CIColor(red: 1, green: 1, blue: 1, alpha: strength)).cropped(to: image.extent)
        blend.setValue(lutImage, forKey: kCIInputImageKey)
        blend.setValue(original, forKey: kCIInputBackgroundImageKey)
        blend.setValue(mask, forKey: kCIInputMaskImageKey)
        return blend.outputImage ?? lutImage
    }

    private func crop(_ image: CIImage, normalized: CGRect) -> CIImage {
        let extent = image.extent
        let rect = CGRect(
            x: extent.minX + normalized.minX * extent.width,
            y: extent.minY + normalized.minY * extent.height,
            width: normalized.width * extent.width,
            height: normalized.height * extent.height
        )
        return image.cropped(to: rect)
    }
}
```

Create `Angela/Enhancement/CubeLUTLoader.swift`:

```swift
import Foundation

struct CubeLUT: Equatable, Sendable {
    let dimension: Int
    let data: Data
}

struct CubeLUTLoader: Sendable {
    enum LoaderError: Error, Equatable {
        case missingSize
        case invalidRow(String)
        case wrongRowCount(expected: Int, actual: Int)
    }

    func loadCube(at url: URL) throws -> CubeLUT {
        let text = try String(contentsOf: url, encoding: .utf8)
        var dimension: Int?
        var floats: [Float] = []
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("TITLE") { continue }
            if line.hasPrefix("LUT_3D_SIZE") {
                dimension = Int(line.components(separatedBy: .whitespaces).last ?? "")
                continue
            }
            let parts = line.split(separator: " ").compactMap { Float($0) }
            guard parts.count == 3 else { throw LoaderError.invalidRow(line) }
            floats.append(contentsOf: [parts[0], parts[1], parts[2], 1.0])
        }
        guard let dimension else { throw LoaderError.missingSize }
        let expectedRows = dimension * dimension * dimension
        guard floats.count == expectedRows * 4 else {
            throw LoaderError.wrongRowCount(expected: expectedRows, actual: floats.count / 4)
        }
        let data = floats.withUnsafeBufferPointer { Data(buffer: $0) }
        return CubeLUT(dimension: dimension, data: data)
    }
}
```

- [ ] **Step 4: Run renderer test**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/EditRendererTests
```

Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add Angela/Enhancement/EditRecipe.swift Angela/Enhancement/CubeLUTLoader.swift Angela/Enhancement/EditRenderer.swift AngelaTests/Enhancement/EditRendererTests.swift
git commit -m "Add Core Image edit pipeline"
```

---

### Task 9: Camera Session Controller, Photo Capture, And Camera Switch

**Files:**
- Create: `Angela/Capture/CameraSessionController.swift`
- Create: `Angela/Capture/PhotoCaptureModels.swift`
- Create: `Angela/Presentation/Camera/CameraPreviewView.swift`

- [ ] **Step 1: Write compile test for controller contract**

Create `AngelaTests/Capture/CameraSessionControllerCompileTests.swift`:

```swift
import XCTest
@testable import Angela

final class CameraSessionControllerCompileTests: XCTestCase {
    func testControllerInitialStateIsIdle() {
        let controller = CameraSessionController()
        XCTAssertEqual(controller.accessState, .notDetermined)
        XCTAssertEqual(controller.currentPosition, .back)
    }

    func testSwitchCameraTogglesRequestedPosition() {
        let controller = CameraSessionController()
        controller.switchCamera()
        XCTAssertEqual(controller.currentPosition, .front)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/CameraSessionControllerCompileTests
```

Expected: fail because capture types are missing.

- [ ] **Step 3: Implement controller skeleton with real AVFoundation APIs**

Create `Angela/Capture/CameraSessionController.swift`:

```swift
@preconcurrency import AVFoundation
import Foundation

enum CameraAccessState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted
    case unavailable
}

final class CameraSessionController: NSObject, @unchecked Sendable {
    private let sessionQueue = DispatchQueue(label: "Angela.CameraSession")
    private let stateLock = NSLock()
    private let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private var inFlightPhotoDelegate: PhotoCaptureDelegate?
    private var _accessState: CameraAccessState = .notDetermined
    private var _currentPosition: AVCaptureDevice.Position = .back

    var onAccessStateChange: (@MainActor @Sendable (CameraAccessState) -> Void)?
    var onVideoFrame: (@Sendable (CMSampleBuffer) -> Void)?

    var previewSession: AVCaptureSession { session }
    var accessState: CameraAccessState { stateLock.withLock { _accessState } }
    var currentPosition: AVCaptureDevice.Position { stateLock.withLock { _currentPosition } }

    func requestAccessAndStart() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            setAccessState(.authorized)
            configureAndStart()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                self?.setAccessState(granted ? .authorized : .denied)
                if granted { self?.configureAndStart() }
            }
        case .denied:
            setAccessState(.denied)
        case .restricted:
            setAccessState(.restricted)
        @unknown default:
            setAccessState(.unavailable)
        }
    }

    func switchCamera() {
        stateLock.withLock {
            _currentPosition = _currentPosition == .back ? .front : .back
        }
        sessionQueue.async {
            self.session.beginConfiguration()
            defer { self.session.commitConfiguration() }
            self.reconfigureInput(position: self.currentPosition)
        }
    }

    func capturePhoto(completion: @escaping @Sendable (Result<CapturedPhoto, Error>) -> Void) {
        sessionQueue.async {
            let settings: AVCapturePhotoSettings
            let fileExtension: String
            if self.photoOutput.availablePhotoCodecTypes.contains(.hevc) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
                fileExtension = "heic"
            } else {
                settings = AVCapturePhotoSettings()
                fileExtension = "jpg"
            }
            let delegate = PhotoCaptureDelegate(fileExtension: fileExtension) { [weak self] result in
                self?.sessionQueue.async {
                    self?.inFlightPhotoDelegate = nil
                }
                completion(result)
            }
            self.inFlightPhotoDelegate = delegate
            self.photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }

    private func configureAndStart() {
        sessionQueue.async {
            self.session.beginConfiguration()
            self.session.sessionPreset = .photo
            defer { self.session.commitConfiguration() }

            self.reconfigureInput(position: self.currentPosition)
            if self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
            }
            if self.session.canAddOutput(self.videoOutput) {
                self.videoOutput.alwaysDiscardsLateVideoFrames = true
                self.videoOutput.setSampleBufferDelegate(self, queue: self.sessionQueue)
                self.session.addOutput(self.videoOutput)
            }
            self.session.startRunning()
        }
    }

    private func reconfigureInput(position: AVCaptureDevice.Position) {
        session.inputs.compactMap { $0 as? AVCaptureDeviceInput }.forEach { session.removeInput($0) }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
            ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input) else { return }
        session.addInput(input)
    }

    private func setAccessState(_ state: CameraAccessState) {
        stateLock.withLock { _accessState = state }
        Task { @MainActor in
            onAccessStateChange?(state)
        }
    }
}

extension CameraSessionController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        onVideoFrame?(sampleBuffer)
    }
}

private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: @Sendable (Result<CapturedPhoto, Error>) -> Void
    private let fileExtension: String

    init(fileExtension: String, completion: @escaping @Sendable (Result<CapturedPhoto, Error>) -> Void) {
        self.fileExtension = fileExtension
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error {
            completion(.failure(error))
            return
        }
        guard let data = photo.fileDataRepresentation() else {
            completion(.failure(NSError(domain: "Angela.PhotoCapture", code: -1)))
            return
        }
        do {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).\(fileExtension)")
            try data.write(to: url, options: .atomic)
            completion(.success(CapturedPhoto(fileURL: url, createdAt: Date())))
        } catch {
            completion(.failure(error))
        }
    }
}
```

Create `Angela/Capture/PhotoCaptureModels.swift`:

```swift
import Foundation

struct CapturedPhoto: Equatable, Sendable {
    let fileURL: URL
    let createdAt: Date
}
```

Create `Angela/Presentation/Camera/CameraPreviewView.swift`:

```swift
@preconcurrency import AVFoundation
import SwiftUI

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        uiView.previewLayer.session = session
    }
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}
```

- [ ] **Step 4: Run compile test**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/CameraSessionControllerCompileTests
```

Expected: pass.

- [ ] **Step 5: Commit**

```bash
git add Angela/Capture Angela/Presentation/Camera/CameraPreviewView.swift AngelaTests/Capture/CameraSessionControllerCompileTests.swift
git commit -m "Add AVFoundation camera session controller"
```

---

### Task 10: Analysis Coordinator And Live Guidance Pipeline

**Files:**
- Create: `Angela/Perception/FrameAnalysisCoordinator.swift`
- Create: `Angela/Perception/VisionSubjectDetector.swift`
- Create: `AngelaTests/Perception/FrameAnalysisCoordinatorTests.swift`

- [ ] **Step 1: Write coordinator throttling test**

Create `AngelaTests/Perception/FrameAnalysisCoordinatorTests.swift`:

```swift
import XCTest
@testable import Angela

final class FrameAnalysisCoordinatorTests: XCTestCase {
    func testDropsFrameWhenInferenceIsBusy() async {
        let coordinator = FrameAnalysisCoordinator(config: .v1)
        await coordinator.setInferenceBusyForTesting(true)

        let accepted = await coordinator.shouldAcceptFrameForTesting(
            snapshot: FrameChangeSnapshot(timestamp: Date(), averageLuma: 0.5, histogram16: Array(repeating: 0.0625, count: 16), rollDegrees: 0)
        )

        XCTAssertFalse(accepted)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/FrameAnalysisCoordinatorTests
```

Expected: fail because `FrameAnalysisCoordinator` is missing.

- [ ] **Step 3: Implement coordinator skeleton**

Create `Angela/Perception/FrameAnalysisCoordinator.swift`:

```swift
import Foundation

actor FrameAnalysisCoordinator {
    private let config: RuntimeConfig
    private let frameChangePolicy: FrameChangePolicy
    private var lastAcceptedSnapshot: FrameChangeSnapshot?
    private var inferenceBusy = false

    init(config: RuntimeConfig, frameChangePolicy: FrameChangePolicy = .v1) {
        self.config = config
        self.frameChangePolicy = frameChangePolicy
    }

    func shouldAccept(snapshot: FrameChangeSnapshot, thermalState: ProcessInfo.ThermalState, lowPowerMode: Bool) -> Bool {
        guard !inferenceBusy else { return false }
        guard !lowPowerMode else { return false }
        guard thermalState != .critical else { return false }
        let accepted = frameChangePolicy.shouldAccept(current: snapshot, previous: lastAcceptedSnapshot)
        if accepted { lastAcceptedSnapshot = snapshot }
        return accepted
    }

    func markInferenceStarted() {
        inferenceBusy = true
    }

    func markInferenceFinished() {
        inferenceBusy = false
    }

    func setInferenceBusyForTesting(_ value: Bool) {
        inferenceBusy = value
    }

    func shouldAcceptFrameForTesting(snapshot: FrameChangeSnapshot) -> Bool {
        shouldAccept(snapshot: snapshot, thermalState: .nominal, lowPowerMode: false)
    }
}
```

Create `Angela/Perception/VisionSubjectDetector.swift`:

```swift
import CoreGraphics
import Vision

struct VisionSubjectDetector: Sendable {
    func detectCandidates(in cgImage: CGImage) -> [CandidateRect] {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
            let rects = request.results?.first?.salientObjects?.map {
                CandidateRect(rect: $0.boundingBox, source: "saliency")
            }
            return rects ?? []
        } catch {
            return []
        }
    }
}
```

- [ ] **Step 4: Run coordinator test**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/FrameAnalysisCoordinatorTests
```

Expected: pass.

- [ ] **Step 5: Verify video-frame publishing contract from Task 9**

Open `Angela/Capture/CameraSessionController.swift` and confirm it contains this delegate method from Task 9:

```swift
extension CameraSessionController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        onVideoFrame?(sampleBuffer)
    }
}
```

If the method is missing, add exactly that extension before running Step 6.

- [ ] **Step 6: Run full unit tests**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17'
```

Expected: all unit tests pass.

- [ ] **Step 7: Commit**

```bash
git add Angela/Perception/FrameAnalysisCoordinator.swift Angela/Perception/VisionSubjectDetector.swift AngelaTests/Perception/FrameAnalysisCoordinatorTests.swift
git commit -m "Add live frame analysis coordinator"
```

---

### Task 10.5: End-To-End Live Guidance Wiring

**Files:**
- Create: `Angela/Perception/FrameImageExporter.swift`
- Create: `Angela/Perception/TemporaryImageStore.swift`
- Create: `Angela/Perception/LiveCameraAnalysisService.swift`
- Create: `Angela/Inference/LiveGuidancePipeline.swift`
- Create: `AngelaTests/Inference/LiveGuidancePipelineTests.swift`

- [ ] **Step 1: Write failing retry and stale-result tests**

Create `AngelaTests/Inference/LiveGuidancePipelineTests.swift`:

```swift
import XCTest
@testable import Angela

final class LiveGuidancePipelineTests: XCTestCase {
    func testMalformedFirstResponseRetriesWithLiveRetryBudget() async throws {
        let input = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!)
        var tokenBudgets: [Int] = []
        let pipeline = LiveGuidancePipeline(
            config: .v1,
            promptBuilder: GuidancePromptBuilder(registry: .v1),
            parser: GuidanceParser(registry: .v1),
            infer: { _, _, maxTokens in
                tokenBudgets.append(maxTokens)
                if tokenBudgets.count == 1 { return "not json" }
                return Self.validJSON
            }
        )

        let result = try await pipeline.analyze(input)

        XCTAssertEqual(result?.sceneType, "portrait")
        XCTAssertEqual(tokenBudgets, [192, 96])
    }

    func testStaleResultIsDiscardedWhenNewerFrameWasAccepted() async throws {
        let first = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!)
        let second = Self.input(id: UUID(uuidString: "00000000-0000-0000-0000-000000000012")!)
        let pipeline = LiveGuidancePipeline(
            config: .v1,
            promptBuilder: GuidancePromptBuilder(registry: .v1),
            parser: GuidanceParser(registry: .v1),
            infer: { _, _, _ in Self.validJSON }
        )

        await pipeline.markAcceptedFrame(second.frameID)
        let stale = try await pipeline.analyze(first)

        XCTAssertNil(stale)
    }

    private static func input(id: UUID) -> FrameAnalysisInput {
        FrameAnalysisInput(
            frameID: id,
            timestamp: Date(timeIntervalSince1970: 0),
            orientation: .portrait,
            mode: .live,
            imageFileURL: URL(fileURLWithPath: "/tmp/frame.jpg"),
            imageSize: CGSize(width: 512, height: 384),
            subjectCandidates: [],
            cropCandidates: [],
            metrics: FrameMetrics(averageLuma: 0.5, highlightRatio: 0.1, shadowRatio: 0.1, contrastScore: 0.2, rollDegrees: 0, histogram16: Array(repeating: 0.0625, count: 16)),
            thermalCondition: .nominal
        )
    }

    private static let validJSON = """
    {"schema_version":1,"scene_type":"portrait","subject_bbox":[0,0,1,1],"exposure_ev_suggestion":0,"wb_shift":"neutral","crop_rect":[0,0,1,1],"lut_id":"neutral_clean","suggestions":[{"category":"composition","title":"Hold framing","reason":"Subject is centered","confidence":0.8}],"confidence":0.8}
    """
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/LiveGuidancePipelineTests
```

Expected: fail because `LiveGuidancePipeline` is not defined.

- [ ] **Step 3: Implement live pipeline with retry and stale discard**

Create `Angela/Inference/LiveGuidancePipeline.swift`:

```swift
import Foundation

actor LiveGuidancePipeline {
    typealias InferenceCall = @Sendable (URL, String, Int) async throws -> String

    private let config: RuntimeConfig
    private let promptBuilder: GuidancePromptBuilder
    private let parser: GuidanceParser
    private let infer: InferenceCall
    private let temporaryImageStore: TemporaryImageStore?
    private var latestAcceptedFrameID: UUID?

    init(config: RuntimeConfig, promptBuilder: GuidancePromptBuilder, parser: GuidanceParser, temporaryImageStore: TemporaryImageStore? = nil, infer: @escaping InferenceCall) {
        self.config = config
        self.promptBuilder = promptBuilder
        self.parser = parser
        self.temporaryImageStore = temporaryImageStore
        self.infer = infer
    }

    func markAcceptedFrame(_ frameID: UUID) {
        latestAcceptedFrameID = frameID
    }

    func analyze(_ input: FrameAnalysisInput) async throws -> PhotoGuidanceResult? {
        // Retry correctness depends on AngelaLlamaMtmdRuntime clearing llama memory and resetting the sampler at the start of every runImageInference call.
        if latestAcceptedFrameID == nil {
            latestAcceptedFrameID = input.frameID
        }
        guard latestAcceptedFrameID == input.frameID else {
            await cleanup(input)
            return nil
        }
        let prompt = promptBuilder.buildPrompt(for: input)
        let firstBudget = input.mode == .live ? config.liveMaxTokens : config.postCaptureMaxTokens
        let retryBudget = input.mode == .live ? config.liveRetryMaxTokens : config.postCaptureRetryMaxTokens
        let raw = try await infer(input.imageFileURL, prompt, firstBudget)
        guard latestAcceptedFrameID == input.frameID else {
            await cleanup(input)
            return nil
        }
        do {
            let parsed = try parser.parse(raw)
            await cleanup(input)
            return parsed
        } catch let error as GuidanceParser.ParserError {
            guard input.mode != .live || input.thermalCondition != .serious else {
                await cleanup(input)
                return nil
            }
            let retryPrompt = prompt + "\nPrevious response was invalid. Return only the JSON object."
            let raw = try await infer(input.imageFileURL, retryPrompt, retryBudget)
            guard latestAcceptedFrameID == input.frameID else {
                await cleanup(input)
                return nil
            }
            let parsed = try parser.parse(raw)
            await cleanup(input)
            return parsed
        } catch {
            await cleanup(input)
            throw error
        }
    }

    private func cleanup(_ input: FrameAnalysisInput) async {
        await temporaryImageStore?.remove(input.imageFileURL)
    }
}
```

- [ ] **Step 4: Implement temporary JPEG export and cleanup helpers**

Create `Angela/Perception/TemporaryImageStore.swift`:

```swift
import Foundation

actor TemporaryImageStore {
    private var urls: Set<URL> = []

    func track(_ url: URL) {
        urls.insert(url)
    }

    func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
        urls.remove(url)
    }

    func cleanupAll() {
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
        urls.removeAll()
    }
}
```

Create `Angela/Perception/FrameImageExporter.swift`:

```swift
@preconcurrency import AVFoundation
import CoreImage
import Foundation

struct ExportedFrameImage: Equatable, Sendable {
    let url: URL
    let size: CGSize
}

final class FrameImageExporter: @unchecked Sendable {
    enum ExportError: Error {
        case missingPixelBuffer
        case jpegEncodingFailed
    }

    private let context = CIContext()

    func export(sampleBuffer: CMSampleBuffer, longEdge: Int) throws -> ExportedFrameImage {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            throw ExportError.missingPixelBuffer
        }
        let input = CIImage(cvPixelBuffer: pixelBuffer)
        let extent = input.extent
        let scale = CGFloat(longEdge) / max(extent.width, extent.height)
        let output = input.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let data = context.jpegRepresentation(of: output, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, options: [:]) else {
            throw ExportError.jpegEncodingFailed
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
        try data.write(to: url, options: .atomic)
        return ExportedFrameImage(url: url, size: output.extent.size)
    }
}
```

- [ ] **Step 5: Implement live camera analysis service**

Create `Angela/Perception/LiveCameraAnalysisService.swift`:

```swift
@preconcurrency import AVFoundation
import CoreImage
import Foundation
import OSLog

final class LiveCameraAnalysisService: @unchecked Sendable {
    private static let logger = Logger(subsystem: "Angela", category: "LiveCameraAnalysis")
    private let queue = DispatchQueue(label: "Angela.LiveCameraAnalysis", qos: .userInitiated)
    private let config: RuntimeConfig
    private let exporter: FrameImageExporter
    private let metricsEstimator: FrameMetricsEstimator
    private let coordinator: FrameAnalysisCoordinator
    private let pipeline: LiveGuidancePipeline
    private let temporaryImageStore: TemporaryImageStore
    private let ciContext = CIContext()

    var onGuidance: (@MainActor @Sendable (PhotoGuidanceResult) -> Void)?

    init(
        config: RuntimeConfig,
        exporter: FrameImageExporter,
        metricsEstimator: FrameMetricsEstimator,
        coordinator: FrameAnalysisCoordinator,
        pipeline: LiveGuidancePipeline,
        temporaryImageStore: TemporaryImageStore
    ) {
        self.config = config
        self.exporter = exporter
        self.metricsEstimator = metricsEstimator
        self.coordinator = coordinator
        self.pipeline = pipeline
        self.temporaryImageStore = temporaryImageStore
    }

    func handle(sampleBuffer: CMSampleBuffer, orientation: CameraOrientation) {
        queue.async {
            guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            guard let cgImage = self.ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }
            do {
                let metrics = try self.metricsEstimator.estimate(cgImage: cgImage, rollDegrees: 0)
                let snapshot = FrameChangeSnapshot(timestamp: Date(), averageLuma: metrics.averageLuma, histogram16: metrics.histogram16, rollDegrees: metrics.rollDegrees)
                let exported = try self.exporter.export(sampleBuffer: sampleBuffer, longEdge: self.config.liveImageLongEdge)
                Task {
                    await self.temporaryImageStore.track(exported.url)
                    let accepted = await self.coordinator.shouldAccept(
                        snapshot: snapshot,
                        thermalState: ProcessInfo.processInfo.thermalState,
                        lowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled
                    )
                    guard accepted else {
                        await self.temporaryImageStore.remove(exported.url)
                        return
                    }
                    let input = FrameAnalysisInput(
                        frameID: UUID(),
                        timestamp: Date(),
                        orientation: orientation,
                        mode: .live,
                        imageFileURL: exported.url,
                        imageSize: exported.size,
                        subjectCandidates: [],
                        cropCandidates: [CandidateRect(rect: CGRect(x: 0, y: 0, width: 1, height: 1), source: "center")],
                        metrics: metrics,
                        thermalCondition: ThermalCondition(processInfoState: ProcessInfo.processInfo.thermalState)
                    )
                    await self.pipeline.markAcceptedFrame(input.frameID)
                    if let guidance = try? await self.pipeline.analyze(input) {
                        await MainActor.run {
                            self.onGuidance?(guidance)
                        }
                    }
                }
            } catch {
                Self.logger.error("Live frame analysis failed: \(String(describing: error), privacy: .public)")
                return
            }
        }
    }
}
```

- [ ] **Step 6: Run pipeline tests**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/LiveGuidancePipelineTests
```

Expected: pass.

- [ ] **Step 7: Commit**

```bash
git add Angela/Perception/FrameImageExporter.swift Angela/Perception/TemporaryImageStore.swift Angela/Perception/LiveCameraAnalysisService.swift Angela/Inference/LiveGuidancePipeline.swift AngelaTests/Inference/LiveGuidancePipelineTests.swift
git commit -m "Wire live guidance retry and temporary image lifecycle"
```

---

### Task 11: Camera And Editor UI

**Files:**
- Create: `Angela/App/AppEnvironment.swift`
- Modify: `Angela/Presentation/RootView.swift`
- Create: `Angela/Presentation/Camera/CameraView.swift`
- Create: `Angela/Presentation/Camera/CameraViewModel.swift`
- Create: `Angela/Presentation/Editor/EditorView.swift`
- Create: `Angela/Presentation/Components/GuidanceOverlayView.swift`
- Create: `Angela/Presentation/Components/PermissionStateView.swift`

- [ ] **Step 1: Write view model compile test**

Create `AngelaTests/Presentation/CameraViewModelTests.swift`:

```swift
import XCTest
@testable import Angela

@MainActor
final class CameraViewModelTests: XCTestCase {
    func testInitialStateShowsModelLoadingUntilResolved() {
        let viewModel = CameraViewModel(environment: .testing(bundle: Bundle(for: CameraViewModelTests.self)))
        XCTAssertEqual(viewModel.modelStatus, .checking)
        XCTAssertTrue(viewModel.visibleSuggestions.isEmpty)
        XCTAssertEqual(viewModel.cameraPosition, .back)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/CameraViewModelTests
```

Expected: fail because `CameraViewModel` is missing.

- [ ] **Step 3: Implement main-actor view model**

Create `Angela/Presentation/Camera/CameraViewModel.swift`:

```swift
import Foundation
@preconcurrency import AVFoundation

enum ModelStatus: Equatable, Sendable {
    case checking
    case available
    case unavailable(String)
}

@MainActor
final class CameraViewModel: ObservableObject {
    @Published private(set) var modelStatus: ModelStatus = .checking
    @Published private(set) var accessState: CameraAccessState = .notDetermined
    @Published private(set) var cameraPosition: AVCaptureDevice.Position = .back
    @Published private(set) var capturedPhoto: CapturedPhoto?
    @Published private(set) var visibleSuggestions: [GuidanceSuggestion] = []
    @Published private(set) var lastGuidance: PhotoGuidanceResult?

    private let environment: AppEnvironment
    private let cameraController: CameraSessionController
    private var analysisService: LiveCameraAnalysisService?

    init(environment: AppEnvironment = .production, cameraController: CameraSessionController = CameraSessionController()) {
        self.environment = environment
        self.cameraController = cameraController
        self.cameraController.onAccessStateChange = { [weak self] state in
            self?.accessState = state
        }
    }

    var previewSession: AVCaptureSession {
        cameraController.previewSession
    }

    func startCamera() {
        resolveModelAndAnalysisIfNeeded()
        cameraController.requestAccessAndStart()
    }

    func switchCamera() {
        cameraController.switchCamera()
        cameraPosition = cameraController.currentPosition
    }

    func capturePhoto() {
        cameraController.capturePhoto { [weak self] result in
            Task { @MainActor in
                if case let .success(photo) = result {
                    self?.capturedPhoto = photo
                }
            }
        }
    }

    func applyModelResolution(_ result: Result<ModelArtifacts, Error>) {
        switch result {
        case .success:
            modelStatus = .available
        case let .failure(error):
            modelStatus = .unavailable(error.localizedDescription)
        }
    }

    func publishGuidance(_ guidance: PhotoGuidanceResult) {
        lastGuidance = guidance
        visibleSuggestions = Array(guidance.suggestions.sorted { $0.confidence > $1.confidence }.prefix(3))
    }

    private static func makeAnalysisService(environment: AppEnvironment) -> LiveCameraAnalysisService? {
        guard let artifacts = try? environment.modelArtifactResolver.resolve() else { return nil }
        let runner = VisionModelRunner(artifacts: artifacts)
        let temporaryImageStore = TemporaryImageStore()
        let pipeline = LiveGuidancePipeline(
            config: environment.runtimeConfig,
            promptBuilder: GuidancePromptBuilder(registry: environment.lutRegistry),
            parser: GuidanceParser(registry: environment.lutRegistry),
            temporaryImageStore: temporaryImageStore,
            infer: { imageURL, prompt, maxTokens in
                try await runner.infer(imageURL: imageURL, prompt: prompt, maxTokens: maxTokens)
            }
        )
        return LiveCameraAnalysisService(
            config: environment.runtimeConfig,
            exporter: FrameImageExporter(),
            metricsEstimator: FrameMetricsEstimator(),
            coordinator: FrameAnalysisCoordinator(config: environment.runtimeConfig),
            pipeline: pipeline,
            temporaryImageStore: temporaryImageStore
        )
    }

    private func resolveModelAndAnalysisIfNeeded() {
        guard analysisService == nil else { return }
        guard let service = Self.makeAnalysisService(environment: environment) else {
            modelStatus = .unavailable("Model artifacts are unavailable.")
            return
        }
        analysisService = service
        cameraController.onVideoFrame = { [weak service] sampleBuffer in
            service?.handle(sampleBuffer: sampleBuffer, orientation: .portrait)
        }
        service.onGuidance = { [weak self] guidance in
            self?.publishGuidance(guidance)
        }
        modelStatus = .available
    }
}
```

- [ ] **Step 4: Implement screens**

Create `Angela/Presentation/Camera/CameraView.swift`:

```swift
import SwiftUI

struct CameraView: View {
    @StateObject var viewModel: CameraViewModel

    var body: some View {
        ZStack {
            CameraPreviewView(session: viewModel.previewSession)
                .ignoresSafeArea()
            GuidanceOverlayView(suggestions: viewModel.visibleSuggestions, guidance: viewModel.lastGuidance)
            VStack {
                HStack {
                    Spacer()
                    Button(action: viewModel.switchCamera) {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.title2)
                            .padding(12)
                    }
                    .accessibilityLabel("Switch camera")
                }
                .padding()
                Spacer()
                Button(action: viewModel.capturePhoto) {
                    Circle()
                        .strokeBorder(.white, lineWidth: 4)
                        .frame(width: 72, height: 72)
                }
                .accessibilityLabel("Capture photo")
                .padding(.bottom, 28)
            }
        }
        .onAppear { viewModel.startCamera() }
    }
}
```

Create `Angela/Presentation/Components/GuidanceOverlayView.swift`:

```swift
import SwiftUI

struct GuidanceOverlayView: View {
    let suggestions: [GuidanceSuggestion]
    let guidance: PhotoGuidanceResult?

    var body: some View {
        VStack {
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                ForEach(suggestions, id: \.stableID) { suggestion in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(suggestion.title).font(.headline)
                        Text(suggestion.reason).font(.caption)
                    }
                    .padding(10)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding()
        }
    }
}

private extension GuidanceSuggestion {
    var stableID: String {
        "\(category.rawValue)-\(title)-\(reason)"
    }
}
```

Create `Angela/Presentation/Components/PermissionStateView.swift`:

```swift
import SwiftUI

struct PermissionStateView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.headline)
            Text(message).font(.body).multilineTextAlignment(.center)
        }
        .padding()
    }
}
```

Create `Angela/Presentation/Editor/EditorView.swift`:

```swift
import SwiftUI

struct EditorView: View {
    let recipe: EditRecipe
    let onSave: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Review")
                .font(.headline)
            HStack {
                Text("LUT")
                Spacer()
                Text(recipe.lutID)
            }
            Slider(value: .constant(recipe.exposureDelta), in: -1...1) {
                Text("Exposure")
            }
            Slider(value: .constant(recipe.temperatureDelta), in: -1...1) {
                Text("Temperature")
            }
            Button("Save Edited Photo", action: onSave)
        }
        .padding()
    }
}
```

Modify `Angela/Presentation/RootView.swift`:

```swift
import SwiftUI

struct RootView: View {
    var body: some View {
        CameraView(viewModel: CameraViewModel())
    }
}
```

Create `Angela/App/AppEnvironment.swift`:

```swift
import Foundation

struct AppEnvironment {
    let runtimeConfig: RuntimeConfig
    let lutRegistry: LUTRegistry
    let modelArtifactResolver: ModelArtifactResolver

    static let production = AppEnvironment(
        runtimeConfig: .v1,
        lutRegistry: .v1,
        modelArtifactResolver: ModelArtifactResolver()
    )

    static func testing(bundle: Bundle) -> AppEnvironment {
        AppEnvironment(
            runtimeConfig: .v1,
            lutRegistry: .v1,
            modelArtifactResolver: ModelArtifactResolver(bundle: bundle)
        )
    }
}
```

- [ ] **Step 5: Run UI/view model tests**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/CameraViewModelTests
```

Expected: pass.

- [ ] **Step 6: Commit**

```bash
git add Angela/App/AppEnvironment.swift Angela/Presentation AngelaTests/Presentation/CameraViewModelTests.swift
git commit -m "Add camera guidance UI shell"
```

---

### Task 11.5: Post-Capture Analysis And Editor Controls

**Files:**
- Create: `Angela/Inference/PostCaptureAnalysisPipeline.swift`
- Create: `Angela/Presentation/Editor/EditorViewModel.swift`
- Modify: `Angela/Presentation/Editor/EditorView.swift`
- Create: `AngelaTests/Inference/PostCaptureAnalysisPipelineTests.swift`
- Create: `AngelaTests/Presentation/EditorViewModelTests.swift`

- [ ] **Step 1: Write failing post-capture recipe test**

Create `AngelaTests/Inference/PostCaptureAnalysisPipelineTests.swift`:

```swift
import CoreGraphics
import XCTest
@testable import Angela

final class PostCaptureAnalysisPipelineTests: XCTestCase {
    func testMapsGuidanceToEditRecipe() {
        let guidance = PhotoGuidanceResult(
            schemaVersion: 1,
            sceneType: "landscape",
            subjectBBox: CGRect(x: 0, y: 0, width: 1, height: 1),
            exposureEVSuggestion: 0.4,
            whiteBalanceShift: .warmer,
            cropRect: CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8),
            lutID: "landscape_vivid",
            suggestions: [],
            confidence: 0.8
        )

        let recipe = PostCaptureAnalysisPipeline.makeRecipe(from: guidance)

        XCTAssertEqual(recipe.lutID, "landscape_vivid")
        XCTAssertEqual(recipe.exposureDelta, 0.4)
        XCTAssertEqual(recipe.temperatureDelta, 0.35)
        XCTAssertEqual(recipe.cropRect.width, 0.8)
    }

    func testMakesPostCaptureFrameInput() {
        let photo = CapturedPhoto(fileURL: URL(fileURLWithPath: "/tmp/capture.jpg"), createdAt: Date(timeIntervalSince1970: 10))
        let metrics = FrameMetrics(averageLuma: 0.4, highlightRatio: 0.1, shadowRatio: 0.2, contrastScore: 0.3, rollDegrees: 0, histogram16: Array(repeating: 0.0625, count: 16))

        let input = PostCaptureAnalysisPipeline.makeInput(photo: photo, imageSize: CGSize(width: 1024, height: 768), metrics: metrics)

        XCTAssertEqual(input.mode, .postCapture)
        XCTAssertEqual(input.imageFileURL, photo.fileURL)
        XCTAssertEqual(input.imageSize.width, 1024)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/PostCaptureAnalysisPipelineTests
```

Expected: fail because `PostCaptureAnalysisPipeline` is not defined.

- [ ] **Step 3: Implement recipe mapping**

Create `Angela/Inference/PostCaptureAnalysisPipeline.swift`:

```swift
import CoreGraphics
import Foundation

struct PostCaptureAnalysisPipeline: Sendable {
    static func makeInput(photo: CapturedPhoto, imageSize: CGSize, metrics: FrameMetrics) -> FrameAnalysisInput {
        FrameAnalysisInput(
            frameID: UUID(),
            timestamp: photo.createdAt,
            orientation: .portrait,
            mode: .postCapture,
            imageFileURL: photo.fileURL,
            imageSize: imageSize,
            subjectCandidates: [],
            cropCandidates: [CandidateRect(rect: CGRect(x: 0, y: 0, width: 1, height: 1), source: "center")],
            metrics: metrics,
            thermalCondition: ThermalCondition(processInfoState: ProcessInfo.processInfo.thermalState)
        )
    }

    static func makeRecipe(from guidance: PhotoGuidanceResult) -> EditRecipe {
        let temperature: Double
        switch guidance.whiteBalanceShift {
        case .cooler: temperature = -0.35
        case .neutral: temperature = 0.0
        case .warmer: temperature = 0.35
        }
        return EditRecipe(
            lutID: guidance.lutID,
            lutStrength: 0.65,
            exposureDelta: min(max(guidance.exposureEVSuggestion, -1.0), 1.0),
            temperatureDelta: temperature,
            tintDelta: 0.0,
            highlightsDelta: guidance.sceneType == "backlit" ? -0.2 : 0.0,
            shadowsDelta: guidance.sceneType == "backlit" ? 0.35 : 0.0,
            cropRect: guidance.cropRect
        )
    }
}
```

- [ ] **Step 4: Write failing editor view model test**

Create `AngelaTests/Presentation/EditorViewModelTests.swift`:

```swift
import CoreGraphics
import XCTest
@testable import Angela

@MainActor
final class EditorViewModelTests: XCTestCase {
    func testUpdatesRecipeControls() {
        let viewModel = EditorViewModel(recipe: EditRecipe(
            lutID: "neutral_clean",
            lutStrength: 0.5,
            exposureDelta: 0,
            temperatureDelta: 0,
            tintDelta: 0,
            highlightsDelta: 0,
            shadowsDelta: 0,
            cropRect: CGRect(x: 0, y: 0, width: 1, height: 1)
        ))

        viewModel.setExposure(0.75)
        viewModel.setLUT("warm_indoor")

        XCTAssertEqual(viewModel.recipe.exposureDelta, 0.75)
        XCTAssertEqual(viewModel.recipe.lutID, "warm_indoor")
    }
}
```

- [ ] **Step 5: Implement editor view model and expanded editor UI**

Create `Angela/Presentation/Editor/EditorViewModel.swift`:

```swift
import Foundation

@MainActor
final class EditorViewModel: ObservableObject {
    @Published private(set) var recipe: EditRecipe
    let registry: LUTRegistry

    init(recipe: EditRecipe, registry: LUTRegistry = .v1) {
        self.recipe = recipe
        self.registry = registry
    }

    func setExposure(_ value: Double) {
        recipe = EditRecipe(lutID: recipe.lutID, lutStrength: recipe.lutStrength, exposureDelta: value, temperatureDelta: recipe.temperatureDelta, tintDelta: recipe.tintDelta, highlightsDelta: recipe.highlightsDelta, shadowsDelta: recipe.shadowsDelta, cropRect: recipe.cropRect)
    }

    func setTemperature(_ value: Double) {
        recipe = EditRecipe(lutID: recipe.lutID, lutStrength: recipe.lutStrength, exposureDelta: recipe.exposureDelta, temperatureDelta: value, tintDelta: recipe.tintDelta, highlightsDelta: recipe.highlightsDelta, shadowsDelta: recipe.shadowsDelta, cropRect: recipe.cropRect)
    }

    func setLUT(_ id: String) {
        recipe = EditRecipe(lutID: registry.resolve(id).id, lutStrength: recipe.lutStrength, exposureDelta: recipe.exposureDelta, temperatureDelta: recipe.temperatureDelta, tintDelta: recipe.tintDelta, highlightsDelta: recipe.highlightsDelta, shadowsDelta: recipe.shadowsDelta, cropRect: recipe.cropRect)
    }
}
```

Modify `Angela/Presentation/Editor/EditorView.swift`:

```swift
import SwiftUI

struct EditorView: View {
    @StateObject var viewModel: EditorViewModel
    let onSave: (EditRecipe) -> Void

    var body: some View {
        VStack(spacing: 16) {
            Rectangle()
                .fill(.black.opacity(0.08))
                .overlay(cropOverlay)
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(viewModel.registry.ids, id: \.self) { id in
                        Button(id) { viewModel.setLUT(id) }
                            .buttonStyle(.bordered)
                    }
                }
            }
            Slider(value: Binding(get: { viewModel.recipe.exposureDelta }, set: viewModel.setExposure), in: -1...1) {
                Text("Exposure")
            }
            Slider(value: Binding(get: { viewModel.recipe.temperatureDelta }, set: viewModel.setTemperature), in: -1...1) {
                Text("Temperature")
            }
            Button("Save Edited Photo") {
                onSave(viewModel.recipe)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    private var cropOverlay: some View {
        GeometryReader { proxy in
            let rect = viewModel.recipe.cropRect
            Rectangle()
                .stroke(.yellow, lineWidth: 2)
                .frame(width: proxy.size.width * rect.width, height: proxy.size.height * rect.height)
                .position(x: proxy.size.width * rect.midX, y: proxy.size.height * rect.midY)
        }
    }
}
```

- [ ] **Step 6: Run post-capture/editor tests**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/PostCaptureAnalysisPipelineTests -only-testing:AngelaTests/EditorViewModelTests
```

Expected: pass.

- [ ] **Step 7: Commit**

```bash
git add Angela/Inference/PostCaptureAnalysisPipeline.swift Angela/Presentation/Editor AngelaTests/Inference/PostCaptureAnalysisPipelineTests.swift AngelaTests/Presentation/EditorViewModelTests.swift
git commit -m "Add post-capture analysis and editor controls"
```

---

### Task 12: Post-Capture Save And Resource Wiring

**Files:**
- Create: `Angela/Enhancement/PhotoLibrarySaver.swift`
- Modify: `Angela/Presentation/Editor/EditorView.swift`
- Create: `Angela/Resources/LUTs/neutral_clean.cube`
- Create: `Angela/Resources/LUTs/soft_film_daylight.cube`
- Create: `Angela/Resources/LUTs/warm_indoor.cube`
- Create: `Angela/Resources/LUTs/night_clean.cube`
- Create: `Angela/Resources/LUTs/landscape_vivid.cube`
- Create: `scripts/generate_v1_luts.py`
- Create: `AngelaTests/Inference/ModelArtifactBundleLayoutTests.swift`
- Run: `scripts/generate_xcode_project.rb`

- [ ] **Step 1: Write photo saver compile test**

Create `AngelaTests/Enhancement/PhotoLibrarySaverTests.swift`:

```swift
import XCTest
@testable import Angela

final class PhotoLibrarySaverTests: XCTestCase {
    func testSaverTypeCanBeCreated() {
        _ = PhotoLibrarySaver()
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AngelaTests/PhotoLibrarySaverTests
```

Expected: fail because `PhotoLibrarySaver` is missing.

- [ ] **Step 3: Implement saver**

Create `Angela/Enhancement/PhotoLibrarySaver.swift`:

```swift
import Photos
import UIKit

struct PhotoLibrarySaver: Sendable {
    func saveJPEGData(_ data: Data) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: .photo, data: data, options: nil)
        }
    }
}
```

- [ ] **Step 4: Add v1 LUT resources**

Create `scripts/generate_v1_luts.py`:

```python
from pathlib import Path

profiles = {
    "neutral_clean": (1.00, 1.00, 1.00),
    "soft_film_daylight": (1.02, 1.00, 0.98),
    "warm_indoor": (1.06, 1.01, 0.94),
    "night_clean": (0.96, 0.98, 1.04),
    "landscape_vivid": (0.98, 1.04, 1.03),
}

out_dir = Path("Angela/Resources/LUTs")
out_dir.mkdir(parents=True, exist_ok=True)

size = 17
for lut_id, gains in profiles.items():
    lines = [f'TITLE "{lut_id}"', f"LUT_3D_SIZE {size}"]
    for b in range(size):
        for g in range(size):
            for r in range(size):
                rv = min(1.0, (r / (size - 1)) * gains[0])
                gv = min(1.0, (g / (size - 1)) * gains[1])
                bv = min(1.0, (b / (size - 1)) * gains[2])
                lines.append(f"{rv:.6f} {gv:.6f} {bv:.6f}")
    (out_dir / f"{lut_id}.cube").write_text("\n".join(lines) + "\n", encoding="utf-8")
```

Generate the LUT files:

```bash
python3 scripts/generate_v1_luts.py
```

Expected: each of the five files in `Angela/Resources/LUTs/` starts with `LUT_3D_SIZE 17` and contains 4913 RGB rows after the header.

- [ ] **Step 5: Copy model artifacts into vendor path**

Run:

```bash
mkdir -p Vendor/runtime-artifacts/qwen3.5-0.8b
cp '/Users/bo/Code/muse lens/Vendor/runtime-artifacts/qwen3.5-0.8b/Qwen3.5-0.8B-Q4_K_M.gguf' Vendor/runtime-artifacts/qwen3.5-0.8b/
cp '/Users/bo/Code/muse lens/Vendor/runtime-artifacts/qwen3.5-0.8b/mmproj-F16.gguf' Vendor/runtime-artifacts/qwen3.5-0.8b/
```

Expected: both GGUF files exist under `Vendor/runtime-artifacts/qwen3.5-0.8b/`.

- [ ] **Step 6: Wire resources into the app target**

Run:

```bash
scripts/generate_xcode_project.rb
```

Expected: the generated project includes these resources:

- `Angela/Resources/LUTs` in Copy Bundle Resources
- `Vendor/runtime-artifacts/qwen3.5-0.8b` as a folder resource in Copy Bundle Resources

Do not hand-edit `Angela.xcodeproj/project.pbxproj`.

- [ ] **Step 7: Add bundle layout test**

Create `AngelaTests/Inference/ModelArtifactBundleLayoutTests.swift`:

```swift
import XCTest
@testable import Angela

final class ModelArtifactBundleLayoutTests: XCTestCase {
    func testResolverCanFindBundledArtifactsWhenPresent() throws {
        try XCTSkipUnless(
            Bundle.main.url(forResource: "Qwen3.5-0.8B-Q4_K_M", withExtension: "gguf", subdirectory: "qwen3.5-0.8b") != nil
            || Bundle.main.url(forResource: "Qwen3.5-0.8B-Q4_K_M", withExtension: "gguf") != nil,
            "Bundled GGUF artifacts are not present in this simulator build."
        )
        let resolver = ModelArtifactResolver(bundle: .main)
        let artifacts = try resolver.resolve()
        XCTAssertTrue(artifacts.modelURL.lastPathComponent.contains("Qwen3.5-0.8B-Q4_K_M"))
        XCTAssertEqual(artifacts.mmprojURL.lastPathComponent, "mmproj-F16.gguf")
    }
}
```

- [ ] **Step 8: Run full simulator test suite**

Run:

```bash
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination 'platform=iOS Simulator,name=iPhone 17'
```

Expected: all simulator-compatible tests pass.

- [ ] **Step 9: Commit**

```bash
git add Angela/Enhancement/PhotoLibrarySaver.swift Angela/Resources scripts/generate_v1_luts.py Angela.xcodeproj AngelaTests/Enhancement/PhotoLibrarySaverTests.swift AngelaTests/Inference/ModelArtifactBundleLayoutTests.swift
git commit -m "Wire post-capture save and app resources"
```

---

### Task 13: Device Verification Script And Manual Checklist

**Files:**
- Create: `scripts/run_simulator_tests.sh`
- Create: `docs/testing/device-verification.md`
- Modify: `README.md`

- [ ] **Step 1: Create simulator verification script**

Create `scripts/run_simulator_tests.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

DESTINATION="${DESTINATION:-platform=iOS Simulator,name=iPhone 17}"
xcodebuild test -project Angela.xcodeproj -scheme Angela -destination "$DESTINATION"
```

Run:

```bash
chmod +x scripts/run_simulator_tests.sh
```

- [ ] **Step 2: Create device verification checklist**

Create `docs/testing/device-verification.md`:

```markdown
# Angela Device Verification

Minimum supported target for v1 local VLM: iOS 17, iPhone 12 or newer.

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
| iPhone 12-class | iOS 17+ | Pending | Pending | Pending | Pending | Pending | Pending |
| Newer Pro device | iOS 18+ | Pending | Pending | Pending | Pending | Pending | Pending |
```

- [ ] **Step 3: Create README**

Create `README.md`:

````markdown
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
````

- [ ] **Step 4: Run verification script**

Run:

```bash
scripts/run_simulator_tests.sh
```

Expected: all simulator-compatible tests pass.

- [ ] **Step 5: Commit**

```bash
git add scripts/run_simulator_tests.sh docs/testing/device-verification.md README.md
git commit -m "Add Angela verification docs and scripts"
```

---

## Known V1.1 Gaps

The approved design includes memory-low degradation below roughly 400 MB available memory and repeated runtime memory error handling that unloads or disables the model. iOS does not expose a stable public "available memory" API suitable for a simple first implementation, and the initial llama.cpp bridge does not expose a safe unload/reload control beyond object lifetime. Track these as v1.1 work after first device measurements:

- Subscribe to memory warning notifications and pause new analysis.
- Surface runtime memory errors through `InferenceDiagnostics`.
- Add an explicit model unload/reload method if the runtime bridge proves stable under repeated load cycles.

## Final Verification

- [ ] Run the full simulator-compatible suite:

```bash
scripts/run_simulator_tests.sh
```

Expected: all tests pass.

- [ ] Build for a generic iOS device:

```bash
xcodebuild build -project Angela.xcodeproj -scheme Angela -destination 'generic/platform=iOS'
```

Expected: build succeeds.

- [ ] Check repository state:

```bash
git status --short --branch
```

Expected: only intentionally untracked local files remain. The original `ios_smart_camera_technical_design_v1.md` may remain untracked unless the user asks to add it.

---

## Self-Review Checklist

- Spec coverage: project shell, bundled artifacts, concurrency ownership, thermal/low-power policy, prompt, parser, LUTs, frame-change policy, camera preview, front/back switch, photo capture, live VLM retry, stale-result discard, temporary JPEG cleanup, edit mapping, editor controls, post-capture recipe generation, Photos save, tests, and device checklist all have implementation tasks. Memory-low and runtime-memory-error model unloading are explicitly listed as V1.1 gaps.
- Intentional gaps: App Store model delivery, remote config, telemetry, Auto Assist, advanced masks, zebra/focus peaking/histogram overlay, video, RAW, and cloud workflows remain deferred as specified.
- Type consistency: use `FrameAnalysisInput`, `FrameMetrics`, `PhotoGuidanceResult`, `EditRecipe`, `RuntimeConfig`, `LUTRegistry`, `GuidancePromptBuilder`, `GuidanceParser`, `ModelArtifactResolver`, `VisionModelRunner`, `LiveGuidancePipeline`, `PostCaptureAnalysisPipeline`, `FrameChangePolicy`, `FrameAnalysisCoordinator`, `LiveCameraAnalysisService`, and `CameraSessionController` consistently.
- TDD sequence: every behavior task starts with a failing test or compile test, verifies failure, implements, verifies pass, then commits.
