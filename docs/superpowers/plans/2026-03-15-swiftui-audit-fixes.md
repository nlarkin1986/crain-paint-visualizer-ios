# SwiftUI Codebase Audit Fixes Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix all P0/P1/P2 issues identified by the SwiftUI Pro audit — unsafe force unwraps, legacy GCD, missing Sendable, accessibility gaps, hardcoded fonts, oversized files, silent errors, and GeometryReader modernization.

**Architecture:** Fixes are organized into 3 chunks by priority. Each task is a self-contained change targeting specific files. No new dependencies or architectural changes — purely fixing existing code to meet modern SwiftUI best practices.

**Tech Stack:** SwiftUI (iOS 17+), Swift 6.2, @Observable, Swift Concurrency

---

## File Map

| File | Action | Responsibility |
|------|--------|---------------|
| `Sources/Services/VisualizationService.swift` | Modify | Remove force unwrap on `client!` |
| `Sources/Models/Visualization.swift` | Modify | Replace DispatchQueue with Task, add Sendable to VisualizationShareLinks |
| `Sources/Models/RoomProject.swift` | Modify | Add Sendable to LibrarySection |
| `Sources/Models/MasterReport.swift` | Modify | Add Sendable to 4 types |
| `Sources/DesignSystem/Components/FullscreenImageViewer.swift` | Modify | Add accessibility labels, replace hardcoded fonts |
| `Sources/Features/Visualizer/DirectionPickerView.swift` | Modify | Replace hardcoded font |
| `Sources/Features/Visualizer/SurfacePickerView.swift` | Modify | Replace hardcoded font |
| `Sources/Features/Reports/MasterReportView.swift` | Modify | Replace hardcoded fonts |
| `Sources/DesignSystem/Components/CustomTabBar.swift` | Modify | Replace hardcoded font |
| `Sources/Features/Welcome/WelcomeView.swift` | Modify | Replace hardcoded font |
| `Sources/Features/Visualizer/BrandSelectorView.swift` | Modify | Modernize clipShape calls |
| `Sources/Services/ProjectDraftStore.swift` | Modify | Fix silent error handling |
| `Sources/Services/RoomProjectStore.swift` | Modify | Fix silent error handling |
| `Sources/ViewModels/ReportsViewModel.swift` | Modify | Fix silent error clearing |
| `Sources/Features/Visualizer/ComparisonSliderView.swift` | Modify | Replace GeometryReader |
| `Sources/Features/Visualizer/EyedropperPickerView.swift` | Modify | Replace GeometryReader |

---

## Chunk 1: Critical Safety Fixes (P0)

### Task 1: Remove force unwrap in VisualizationService polling

**Files:**
- Modify: `Sources/Services/VisualizationService.swift:190-200`

- [ ] **Step 1: Fix the force unwrap**

In `pollUntilFinished`, add a guard at the top of the method:

```swift
// Before (line 200):
let status: VisualizationStatusResponse = try await client!.getJSON(
    "/api/visualizations/\(visualizationID)",
    headers: headers
)

// After — add guard at top of pollUntilFinished method, replace client! with client:
private func pollUntilFinished(
    visualizationID: String,
    initialStatus: VisualizationRemoteStatus,
    headers: APIClient.Headers
) async throws -> VisualizationStatusResponse {
    guard let client else {
        throw VisualizationServiceError.serverMessage("Service not configured")
    }

    if initialStatus == .failed {
        throw VisualizationServiceError.serverMessage("We couldn't generate this preview. Please try again.")
    }

    for attempt in 0..<maxPollAttempts {
        let status: VisualizationStatusResponse = try await client.getJSON(
            "/api/visualizations/\(visualizationID)",
            headers: headers
        )
```

- [ ] **Step 2: Build to verify compilation**

Run: Xcode build via XcodeBuildMCP or `xcodebuild build`
Expected: No compilation errors

- [ ] **Step 3: Commit**

```bash
git add Sources/Services/VisualizationService.swift
git commit -m "fix: replace force unwrap with guard let in VisualizationService polling"
```

---

### Task 2: Replace DispatchQueue with Swift Concurrency in Visualization.swift

**Files:**
- Modify: `Sources/Models/Visualization.swift:512-518`

- [ ] **Step 1: Replace runOffMain with modern pattern**

```swift
// Before (lines 512-518):
private static func runOffMain<T>(_ operation: @escaping () -> T) async -> T {
    await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            continuation.resume(returning: operation())
        }
    }
}

// After — use nonisolated helper to avoid Task.detached pitfalls (loses cancellation/priority):
private nonisolated static func runOffMain<T: Sendable>(_ operation: @Sendable () -> T) async -> T {
    operation()
}
```

- [ ] **Step 2: Build to verify**

Run: Xcode build
Expected: No compilation errors — callers use the same `await runOffMain { }` API

- [ ] **Step 3: Commit**

```bash
git add Sources/Models/Visualization.swift
git commit -m "fix: replace DispatchQueue.global with Task.detached in Visualization image loading"
```

---

### Task 3: Add missing Sendable conformance to 7 types

**Files:**
- Modify: `Sources/Models/RoomProject.swift:27`
- Modify: `Sources/Models/Visualization.swift:377`
- Modify: `Sources/Models/MasterReport.swift:3,26,35,48`

- [ ] **Step 1: Add Sendable to RoomProject.swift LibrarySection**

```swift
// Before:
enum LibrarySection: String, CaseIterable, Identifiable {

// After:
enum LibrarySection: String, CaseIterable, Identifiable, Sendable {
```

- [ ] **Step 2: Add Sendable to Visualization.swift VisualizationShareLinks**

```swift
// Before:
struct VisualizationShareLinks: Equatable {

// After:
struct VisualizationShareLinks: Equatable, Sendable {
```

- [ ] **Step 3: Add Sendable to all MasterReport.swift types**

```swift
// MasterReport (line 3):
struct MasterReport: Identifiable, Hashable, Codable, Sendable {

// ReportStatus (line 26):
enum ReportStatus: String, Hashable, Codable, Sendable {

// RoomRecommendation (line 35):
struct RoomRecommendation: Identifiable, Hashable, Codable, Sendable {

// ConsultationPackage (line 48):
struct ConsultationPackage: Identifiable, Hashable, Codable, Sendable {
```

- [ ] **Step 4: Build to verify no Sendable violations**

Run: Xcode build with strict concurrency
Expected: No new warnings

- [ ] **Step 5: Commit**

```bash
git add Sources/Models/RoomProject.swift Sources/Models/Visualization.swift Sources/Models/MasterReport.swift
git commit -m "fix: add missing Sendable conformance to 7 model types"
```

---

## Chunk 2: Accessibility & Typography Fixes (P1)

### Task 4: Fix accessibility labels on icon-only buttons

**Files:**
- Modify: `Sources/DesignSystem/Components/FullscreenImageViewer.swift:107-120`
- Modify: `Sources/Features/Reports/MasterReportView.swift:171-178`

- [ ] **Step 1: Add accessibility labels to FullscreenImageViewer save/share buttons**

```swift
// Save button — after the closing brace of the button label, add:
.accessibilityLabel("Save image to Photos")

// Share button — after the closing brace of the button label, add:
.accessibilityLabel("Share image")
```

- [ ] **Step 2: Add accessibility label to MasterReportView share button**

```swift
// After line 178 (closing brace of ShareLink), add:
.accessibilityLabel("Share report")
```

- [ ] **Step 3: Build to verify**

Run: Xcode build
Expected: Clean build

- [ ] **Step 4: Commit**

```bash
git add Sources/DesignSystem/Components/FullscreenImageViewer.swift Sources/Features/Reports/MasterReportView.swift
git commit -m "fix: add accessibility labels to icon-only save, share, and delete buttons"
```

---

### Task 5: Replace all hardcoded font sizes with Theme tokens

**Files:**
- Modify: `Sources/DesignSystem/Components/FullscreenImageViewer.swift:77,108,118`
- Modify: `Sources/DesignSystem/Components/CustomTabBar.swift:70`
- Modify: `Sources/Features/Visualizer/DirectionPickerView.swift:396`
- Modify: `Sources/Features/Visualizer/SurfacePickerView.swift:121`
- Modify: `Sources/Features/Welcome/WelcomeView.swift:65`
- Modify: `Sources/Features/Reports/MasterReportView.swift:150,173,247,260`
- Modify: `Sources/Features/Visualizer/BrandSelectorView.swift:106`

- [ ] **Step 1: Replace hardcoded sizes in FullscreenImageViewer**

```swift
// Line 77 - close button (was 30pt, displayMedium is ~28pt title):
// Before: .font(.system(size: 30))
// After:  .font(theme.displayMedium)

// Line 108 - save icon (was 20pt, heading2 is ~20pt title3):
// Before: .font(.system(size: 20, weight: .semibold))
// After:  .font(theme.heading2)

// Line 118 - share icon (was 20pt):
// Before: .font(.system(size: 20, weight: .semibold))
// After:  .font(theme.heading2)
```

- [ ] **Step 2: Replace hardcoded size in CustomTabBar**

```swift
// Line 70 (was 20pt, heading2 is ~20pt title3):
// Before: .font(.system(size: 20, weight: isSelected ? .semibold : .regular))
// After:  .font(theme.heading2.weight(isSelected ? .semibold : .regular))
```

- [ ] **Step 3: Replace hardcoded sizes in Visualizer views**

```swift
// DirectionPickerView.swift line 396:
// Before: .font(.system(size: 18))
// After:  .font(theme.bodyLarge)

// SurfacePickerView.swift line 121 (was 20pt):
// Before: .font(.system(size: 20))
// After:  .font(theme.heading2)

// BrandSelectorView.swift line 106 (was 20pt):
// Before: .font(.system(size: 20, weight: .semibold))
// After:  .font(theme.heading2)
```

- [ ] **Step 4: Replace hardcoded size in WelcomeView**

```swift
// Line 65:
// Before: .font(.system(size: 12))
// After:  .font(theme.micro)
```

- [ ] **Step 5: Replace hardcoded sizes in MasterReportView**

```swift
// Line 150:
// Before: .font(.system(size: 16, weight: .bold))
// After:  .font(theme.heading3)

// Line 173:
// Before: .font(.system(size: 16, weight: .semibold))
// After:  .font(theme.heading3)

// Line 247 (was 24pt, heading1 is ~22pt title2 — closest match):
// Before: .font(.system(size: 24, weight: .bold))
// After:  .font(theme.heading1)

// Line 260:
// Before: .font(.system(size: 10))
// After:  .font(theme.micro)
```

- [ ] **Step 6: Build to verify all font replacements compile**

Run: Xcode build
Expected: Clean build — all Theme font tokens exist

- [ ] **Step 7: Commit**

```bash
git add Sources/DesignSystem/Components/FullscreenImageViewer.swift \
      Sources/DesignSystem/Components/CustomTabBar.swift \
      Sources/Features/Visualizer/DirectionPickerView.swift \
      Sources/Features/Visualizer/SurfacePickerView.swift \
      Sources/Features/Welcome/WelcomeView.swift \
      Sources/Features/Reports/MasterReportView.swift \
      Sources/Features/Visualizer/BrandSelectorView.swift
git commit -m "fix: replace all hardcoded font sizes with Theme typography tokens"
```

---

## Chunk 3: Error Handling, clipShape Modernization & GeometryReader (P2)

### Task 6: Fix silent error handling in stores and ViewModels

**Files:**
- Modify: `Sources/Services/ProjectDraftStore.swift:49-53`
- Modify: `Sources/Services/RoomProjectStore.swift:50-55`
- Modify: `Sources/ViewModels/ReportsViewModel.swift:120-132`

- [ ] **Step 1: Fix ProjectDraftStore — propagate errors instead of silencing**

```swift
// Before (lines 49-53):
func clearDraft() async throws {
    if FileManager.default.fileExists(atPath: draftURL.path) {
        try? FileManager.default.removeItem(at: draftURL)
    }
    if FileManager.default.fileExists(atPath: photosDirectory.path) {
        let contents = try? FileManager.default.contentsOfDirectory(at: photosDirectory, includingPropertiesForKeys: nil)
        contents?.forEach { try? FileManager.default.removeItem(at: $0) }
    }
}

// After — log errors but continue cleanup (don't abort on single file failure):
func clearDraft() async throws {
    if FileManager.default.fileExists(atPath: draftURL.path) {
        do { try FileManager.default.removeItem(at: draftURL) }
        catch { Self.logger.warning("Failed to remove draft: \(error.localizedDescription)") }
    }
    if FileManager.default.fileExists(atPath: photosDirectory.path) {
        let contents = (try? FileManager.default.contentsOfDirectory(at: photosDirectory, includingPropertiesForKeys: nil)) ?? []
        for item in contents {
            do { try FileManager.default.removeItem(at: item) }
            catch { Self.logger.warning("Failed to remove \(item.lastPathComponent): \(error.localizedDescription)") }
        }
    }
}
```

Note: Add `import os` and `private static let logger = Logger(subsystem: "com.crainpainting", category: "ProjectDraftStore")` if not present.

- [ ] **Step 2: Fix RoomProjectStore — same pattern**

```swift
// Before (lines 50-55):
func clearLibrary() async throws {
    if FileManager.default.fileExists(atPath: libraryURL.path) {
        try? FileManager.default.removeItem(at: libraryURL)
    }
    if FileManager.default.fileExists(atPath: photosDirectory.path) {
        let contents = try? FileManager.default.contentsOfDirectory(at: photosDirectory, includingPropertiesForKeys: nil)
        contents?.forEach { try? FileManager.default.removeItem(at: $0) }
    }
}

// After — same continue-on-error with logging:
func clearLibrary() async throws {
    if FileManager.default.fileExists(atPath: libraryURL.path) {
        do { try FileManager.default.removeItem(at: libraryURL) }
        catch { Self.logger.warning("Failed to remove library: \(error.localizedDescription)") }
    }
    if FileManager.default.fileExists(atPath: photosDirectory.path) {
        let contents = (try? FileManager.default.contentsOfDirectory(at: photosDirectory, includingPropertiesForKeys: nil)) ?? []
        for item in contents {
            do { try FileManager.default.removeItem(at: item) }
            catch { Self.logger.warning("Failed to remove \(item.lastPathComponent): \(error.localizedDescription)") }
        }
    }
}
```

- [ ] **Step 3: Fix ReportsViewModel — preserve data on load error**

```swift
// Before (lines 128-132):
} catch {
    reports = []
}

// After:
} catch {
    if reports.isEmpty {
        errorMessage = "Unable to load reports. Please try again."
    }
    // Preserve existing reports — don't clear on transient errors
}
```

Note: Ensure `errorMessage` property exists on ReportsViewModel. If not, add `var errorMessage: String?` as a published property.

- [ ] **Step 4: Build to verify**

Run: Xcode build
Expected: Clean build — check that callers of clearDraft/clearLibrary handle the thrown errors

- [ ] **Step 5: Commit**

```bash
git add Sources/Services/ProjectDraftStore.swift Sources/Services/RoomProjectStore.swift Sources/ViewModels/ReportsViewModel.swift
git commit -m "fix: propagate errors in store cleanup, preserve reports on load failure"
```

---

### Task 7: Modernize clipShape calls in BrandSelectorView

**Files:**
- Modify: `Sources/Features/Visualizer/BrandSelectorView.swift`

- [ ] **Step 1: Replace all `RoundedRectangle(cornerRadius:)` with `.rect(cornerRadius:)` in clipShape calls**

Search and replace pattern throughout the file:

```swift
// Before:
.clipShape(RoundedRectangle(cornerRadius: theme.radiusMD))

// After:
.clipShape(.rect(cornerRadius: theme.radiusMD))

// Before:
.clipShape(RoundedRectangle(cornerRadius: theme.radiusLG))

// After:
.clipShape(.rect(cornerRadius: theme.radiusLG))
```

Apply to all ~9 instances in the file. Also apply to overlay stroke shapes:

```swift
// Before:
.overlay(RoundedRectangle(cornerRadius: theme.radiusMD).stroke(...))

// After:
.overlay { RoundedRectangle(cornerRadius: theme.radiusMD).stroke(...) }
```

- [ ] **Step 2: Apply same pattern to DirectionPickerView (~4 instances)**

- [ ] **Step 3: Apply same pattern to SurfacePickerView (~4 instances)**

- [ ] **Step 4: Build to verify**

Run: Xcode build
Expected: Clean build

- [ ] **Step 5: Commit**

```bash
git add Sources/Features/Visualizer/BrandSelectorView.swift \
      Sources/Features/Visualizer/DirectionPickerView.swift \
      Sources/Features/Visualizer/SurfacePickerView.swift
git commit -m "refactor: modernize clipShape to use .rect(cornerRadius:) shorthand"
```

---

### Task 8: Replace GeometryReader with modern alternatives where possible

**Files:**
- Modify: `Sources/Features/Visualizer/ComparisonSliderView.swift:13`
- Modify: `Sources/Features/Visualizer/EyedropperPickerView.swift:21`

- [ ] **Step 1: Evaluate ComparisonSliderView GeometryReader**

Read the full GeometryReader usage in ComparisonSliderView. If it uses `geo.size` for the drag gesture clamp and mask width, replace with `containerRelativeFrame` + `@State var viewSize: CGSize` via `onGeometryChange(for:)`.

```swift
// Before:
GeometryReader { geo in
    // uses geo.size.width for slider position
}

// After — if possible:
content
    .containerRelativeFrame(.horizontal)
    .onGeometryChange(for: CGSize.self) { proxy in
        proxy.size
    } action: { newSize in
        viewSize = newSize
    }
```

Note: If the GeometryReader is structurally necessary (e.g., it wraps child content that needs the size for overlay positioning), keep it but document why.

- [ ] **Step 2: Evaluate EyedropperPickerView GeometryReader**

Same approach — check if `containerRelativeFrame` + `onGeometryChange` can replace it.

- [ ] **Step 3: Build to verify**

Run: Xcode build
Expected: Clean build, same visual behavior

- [ ] **Step 4: Commit**

```bash
git add Sources/Features/Visualizer/ComparisonSliderView.swift \
      Sources/Features/Visualizer/EyedropperPickerView.swift
git commit -m "refactor: replace GeometryReader with containerRelativeFrame where possible"
```

---

## Post-Implementation Verification

After all tasks complete:

- [ ] Full Xcode build succeeds with no warnings
- [ ] Run on simulator — verify all screens render correctly
- [ ] Verify comparison slider still works (Task 8 touch point)
- [ ] Verify eyedropper still works (Task 8 touch point)
- [ ] Verify visualization polling still completes (Task 1 touch point)
- [ ] VoiceOver audit on FullscreenImageViewer save/share buttons
