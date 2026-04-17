# Angela Liquid Glass UI Redesign Design

**Date:** 2026-04-17
**Status:** Approved for planning

## Goal

Redesign Angela's iOS interface to feel like a premium, modern camera app that follows Apple's Liquid Glass visual language while preserving the app's current camera-first workflow. The redesign should make the live camera, editor, and debug surfaces feel like one coherent product instead of three separate utility screens.

## Scope

In scope:
- redesign the main camera screen chrome around the existing full-screen preview
- redesign live guidance presentation and idle states
- redesign the post-capture editor layout and controls
- restyle permission, model-unavailable, and other non-happy-path UI states
- restyle the debug dashboard so it matches the app's material system
- add small presentation-focused state surfaces needed to drive the new UI hierarchy

Out of scope for this phase:
- new product flows, onboarding, or tab navigation
- new camera capabilities beyond the existing switch and capture actions
- new editing tools beyond the existing LUT and slider controls
- changing the debug dashboard's data model or diagnostics behavior
- changing inference, capture, or save pipeline logic except where UI state exposure is required

## Current-State Summary

The current UI is functional but visually thin:

- `CameraView` shows the live preview edge-to-edge with only a small flip button, shutter ring, and plain suggestion cards.
- `EditorView` is a vertical form with a basic image preview, bordered LUT buttons, sliders, and a generic save button.
- `DebugDashboardView` is a straightforward grouped text screen that does not match the camera/editor experience.

The redesign should keep the current app structure centered on `RootView`, `CameraView`, `EditorView`, and `DebugDashboardView`, but replace the presentation system around those screens.

## Design Principles

### 1. Camera First

The live preview remains the dominant surface. UI chrome should float above it rather than pushing it into a smaller frame or surrounding it with a heavy app shell.

### 2. Layered Glass, Not Flat Tint

The app should use translucent, rounded, high-depth surfaces that read as separate layers. Material, highlight, blur, and shadow should do most of the visual work. Solid color fills should be reserved for emphasis states only.

### 3. Strong Hierarchy

Each screen should have one obvious primary action:

- camera: capture
- editor: save
- debug dashboard: inspect and copy

Secondary actions should remain available but visually quieter.

### 4. Graceful Degradation

When guidance is absent or a capability is unavailable, the UI should collapse elegantly into compact status surfaces instead of leaving empty layout gaps or exposing raw utility text.

## Experience Direction

The recommended direction is a cinematic camera shell:

- full-bleed live camera preview
- slim floating top utility bar
- center-right live guidance rail made of stacked glass cards
- sculpted bottom capture dock with a more expressive shutter treatment
- editor presented as a promoted glass workspace derived from the captured frame

This direction produces a stronger visual upgrade than a traditional app shell and fits the current camera-first product behavior with minimal feature churn.

## Screen Designs

### Camera Screen

The camera screen should be composed of three anchored layers above the preview.

Top bar:
- floating compact glass capsule near the safe-area top edge
- left side shows app identity and a small status line when useful
- right side holds utility actions such as camera flip and debug entry
- the bar should feel lightweight and never visually compete with the preview

Middle guidance layer:
- guidance appears as a vertical stack of 1-3 glass cards positioned away from the shutter area
- each card uses a short action headline, supporting reason text, and a small metadata label such as scene type or confidence
- cards should feel assistive and editorial, not diagnostic
- when no guidance is available, the stack collapses to a single compact idle badge

Bottom capture dock:
- wide rounded glass basin anchored above the home-indicator area
- large central shutter with layered rings, highlight rim, and press feedback
- optional sidecar badge for current recommended look or scene summary
- lightweight supporting status for model availability or camera state when relevant

### Editor Screen

The editor should inherit the same material language instead of reverting to a plain settings form.

Photo stage:
- large rounded image stage with soft inset background treatment
- crop overlay remains visible but should look intentional within the framed stage
- the image remains the dominant element

Look picker:
- horizontal strip of glass chips for LUT selection
- active chip uses brighter edge highlights and stronger interior contrast instead of a heavy filled state
- chip labels should read like creative looks, even if backed by current LUT ids internally

Adjustment tray:
- pinned bottom glass tray with larger labeled controls
- sliders use clearer labels and more spacious grouping than the current stacked form
- save action sits in the same tray as the primary button

Primary action area:
- a pinned footer bar or integrated tray edge contains the save action
- save should visually anchor the screen instead of appearing as a generic standalone control below the form

### Permission And Unavailable States

When camera access is denied, restricted, unavailable, or model artifacts are missing, the camera screen should swap the active capture chrome for a centered glass status card while preserving background atmosphere.

These states should include:
- concise title
- one-sentence explanation
- one primary action when actionable
- no dense technical wording in the user-facing view

The design should reuse the same glass card and typography system as the main camera shell so the fallback states feel native to the app.

### Debug Dashboard

The debug dashboard remains information-dense but should look like part of Angela.

- navigation header remains functionally similar
- action buttons move into a consistent top action bar
- snapshot groups and event log sections render as inset glass panels
- typography uses a clearer hierarchy between section titles and monospaced content
- copyable text remains intact; polish must not make diagnostics harder to scan or copy

## Motion And Interaction

Liquid Glass only works if the interface feels layered in motion, not just styled with blur.

Launch behavior:
- top bar and capture dock ease into place with short offset and opacity transitions
- no long hero animation; motion should feel immediate and premium

Guidance updates:
- guidance cards animate in with a small stagger
- card replacements should crossfade and slide slightly instead of hard swapping text
- disappearing guidance should collapse into the idle badge without leaving dead space

Control feedback:
- shutter compresses slightly on press
- active controls gain stronger highlight and material density rather than a strong fill color
- the editor transition should feel like the captured frame moves forward into a new workspace, not like an unrelated sheet appears

Reduced motion:
- all critical transitions must degrade to simple fades and scale changes when system motion settings require it

## Architecture And Composition

The redesign should preserve the current screen ownership model and introduce a small presentation system rather than scattering one-off styling into each view.

Recommended presentation additions:
- shared glass container component for capsules, cards, and trays
- shared icon/action button style for floating utility controls
- shared typography and spacing constants for presentation surfaces
- dedicated camera chrome subviews so `CameraView` no longer owns all overlay layout inline
- dedicated editor subviews so `EditorView` can separate image stage, look picker, and adjustment tray responsibilities

Recommended decomposition:
- `CameraView`
  - owns high-level screen composition
  - delegates top bar, guidance rail, capture dock, and fallback state card to focused subviews
- `GuidanceOverlayView`
  - evolves from a simple bottom stack into a styled guidance rail with idle and active states
- `EditorView`
  - delegates photo stage, look picker, slider section, and primary action tray
- `DebugDashboardView`
  - keeps current view-model contract but adopts shared presentation containers where appropriate

The redesign should prefer extracting focused presentation components over growing already-visible screens into large monoliths.

## State And Data Flow

The redesign should avoid changing core business logic. Most data can continue to come from existing view models.

Existing state already available:
- camera access state
- model status
- camera position
- visible suggestions
- last guidance
- captured photo
- editor recipe values
- debug dashboard sections and actions

Presentation-layer state likely needed:
- whether guidance is idle or actively showing cards
- concise status text derived from `ModelStatus` and camera access state
- selected look display label derived from the current LUT id
- optional entrance animation flags scoped to the view layer

These additions should stay in view or view-model presentation helpers, not leak into capture, inference, or diagnostics layers unless a currently hidden state must be surfaced for UI.

## Error Handling And Fallback Behavior

The redesign should treat failure states as designed screens, not afterthoughts.

- No guidance: show a compact idle badge instead of an empty stack.
- Model unavailable: show a centered unavailable card and suppress guidance/capture chrome elements that imply full intelligence is running.
- Camera denied or restricted: show a permission card in place of the active capture shell.
- Editor image load failure: preserve the editor shell and show a styled placeholder state instead of a bare rectangle.
- Save failure: keep the current alert behavior unless a future redesign explicitly replaces it; visual redesign alone does not require changing the save failure interaction model.

## Accessibility

The redesign must preserve usability under richer styling.

- text contrast must remain readable over dynamic camera imagery
- glass effects cannot be the only signal for state changes
- interactive controls need clear accessibility labels and comfortable hit targets
- the large shutter and primary save action should remain obvious in VoiceOver order
- reduced transparency and reduced motion system settings should produce simpler but still coherent presentation

## Testing Strategy

The redesign is presentation-heavy, so testing should focus on stable state-driven rendering rather than visual perfection in tests.

Add or update UI-focused tests around these states:
- active camera with no guidance
- active camera with 1-3 guidance cards
- model unavailable fallback
- camera permission fallback
- editor with loaded image and selected look
- editor placeholder when image loading fails
- debug dashboard sections still render and actions remain wired

Verification should include simulator and device checks for:
- safe-area behavior on modern iPhone sizes
- readability over bright and dark camera scenes
- transition into and out of the editor
- reduced motion and accessibility settings that affect materials

## Risks And Non-Goals

Primary risks:
- overbuilding custom chrome and creating a visually heavy result that obscures the camera preview
- mixing new styling directly into large screen files and making future UI work harder
- relying on visual flourish that degrades clarity in bright outdoor scenes

Non-goals:
- reproducing Apple's private Liquid Glass APIs exactly
- introducing speculative settings, tabs, or onboarding just to justify the redesign
- expanding feature scope beyond the current Angela camera, editor, and debug workflow

## Success Criteria

The redesign is successful when:
- the app feels recognizably more premium and contemporary at first launch
- the live preview remains dominant and capture remains immediate
- guidance reads like a live creative assistant instead of debug text
- the editor feels like part of the same product as the camera
- fallback and debug states no longer look visually disconnected from the main experience
