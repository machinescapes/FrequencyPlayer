# Session Handoff

## Verified Now

- What is currently working: KSPlayer live fixture and native comparison.
- What verification actually ran: 73 tests, Chrome Watch smoke, arm64 Debug builds and two Mac probes.

## Changed This Session

- Code or behavior added: FRQ-16 live playback trial with first-picture detection, retries and shared rendering.
- Infrastructure or harness changes: XcodeGen package, Mac static stub handling and IPTVProbe.

## Broken Or Unverified

- Known defect: Live skips are segment-aligned and require a readable direct media playlist.
- Unverified path: BBC 1 FHD and physical Apple devices, clean remote package resolution and signing.
- Risk for the next session: Low disk space. Local release sources were used for validation. Both tested dependencies carry GPLv3 licenses.

## Next Best Step

- Highest-priority unfinished feature: FRQ-16 in progress, issue #38.
- Why it is next: Reported black video needs real-provider testing.
- What counts as passing: Manual confirmation on Mac, iPhone, iPad and Apple TV.
- What must not change during that step: Keep native comparison and recording paths.

## Commands

- Startup: ./init.sh.
- Verification: pnpm run check and native matrix per frequency-progress.md.
- Focused debug command: node apple/Scripts/xc-fixture.mjs and IPTVProbe per apple/README.md.
- ./init.sh ℹ pass 73
- FRQ-16 approved, in_progress. Issue #38 opened. Only 2.7 GiB free, use sequential builds.
- Stopped remote SwiftPM resolution to avoid exhausting disk on FFmpegKit git history. Testing identical source archives locally.
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 143 (/tmp/ks14macOS.log)
- pnpm run check exited 0 ℹ pass 73
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 74 (/tmp/ks14macOS.log)
- Chrome headless Watch channels exited 0 /tmp/ks14-channels.png
- Chrome headless Watch guide exited 0 /tmp/ks14-guide.png
- FFmpegKit archive timed out. Recovering missing files from the pinned Git tree. Chrome confirmed Watch Channels and Guide.
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 65 (/tmp/ks14macOS.log)
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 65 (/tmp/ks14macOS.log)
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 65 (/tmp/ks14macOS.log)
- Xcode 27 validation rejects flat macOS stubs for static FFmpegKit libraries. Verified archive type and no dynamic references with file and otool.
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 0 (/tmp/ks14macOS.log)
- xcodebuild IPTVProbe platform=macOS,arch=arm64 Debug exited 0 (/tmp/ks14IPTVProbe.log)
- FREQUENCY_XC_FIXTURE_PORT=44148 /tmp/ks14/Build/Products/Debug/IPTVProbe exited 0
- xcodebuild IPTVProbe platform=macOS,arch=arm64 Debug exited 0 (/tmp/ks14IPTVProbe.log)
- FREQUENCY_XC_FIXTURE_PORT=44148 /tmp/ks14/Build/Products/Debug/IPTVProbe exited 0
- xcodebuild IPTVProbe platform=macOS,arch=arm64 Debug exited 0 (/tmp/ks14IPTVProbe.log)
- FREQUENCY_XC_FIXTURE_PORT=44148 /tmp/ks14/Build/Products/Debug/IPTVProbe exited 0
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 0 (/tmp/ks14macOS.log)
- xcodebuild Frequency iOS generic/platform=iOS Debug exited 0 (/tmp/ks14iOS.log)
- Standalone XCProbe.swift native comparison FREQUENCY_XC_FIXTURE_PORT=44148 /tmp/ksnative14 exited 0
- pnpm run check exited 0 ℹ pass 73
- xcodebuild Frequency tvOS generic/platform=tvOS Debug exited 0 (/tmp/ks14tvOS.log)
- 81251f1 committed FRQ-16 integration and fixture validation.
- Merged #35.
- Retargeted #37 and requested review.
- #17 b283529 updated to main and ready. #40 ef41e92 fixed iPad focus. Both ./init.sh passed, #40 iOS build passed, requested Codex re-reviews.
- #17 removed dead eslint.config.js, pnpm run build passed, pushed 146b7fd. Resolved addressed #17 and #40 threads.
- Renumbered #38 to FRQ-16 to avoid the recording feature ID.
- #37 clean Codex review and merged.
- Retargeted #41 to main.
- #41 merged after #37. Clean review, docs-only follow-up.

- Integrated latest base. See frequency-progress.md for merged features.
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 0 (/tmp/ks14macOS.log)
- Codex flagged return from full screen in #40. Updated focus and added UI regression. #17 clean review and merged #41 into migration (dba3008). KSPlayer combined Mac build passed.
- #17 passed CI and merged after Codex clean review.

- Integrated latest base. See frequency-progress.md for merged features.
- ./init.sh after #17 exited 0 ℹ pass 73

- Integrated latest base. See frequency-progress.md for merged features.
- #40 fd6f71a iPad regression passed with Back after failed Escape injection. Addressed review thread. Re-review requested.
- xcodebuild IPTVProbe platform=macOS,arch=arm64 Debug exited 0 (/tmp/ks14IPTVProbe.log)
- FREQUENCY_XC_FIXTURE_PORT=44148 /tmp/ks14/Build/Products/Debug/IPTVProbe exited 0
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 0 (/tmp/ks14macOS.log)
- pnpm run build integrated branch exited 0 ℹ pass 73
- xcodebuild Frequency iOS generic/platform=iOS Debug exited 0 (/tmp/ks14iOS.log)
- xcodebuild Frequency tvOS generic/platform=tvOS Debug exited 0 (/tmp/ks14tvOS.log)
- Final integrated matrix passed and xcodegen generate restored the remote dependency.
- User reported Apple TV simulator mismatch. Previous generic tvOS build targeted hardware.
- #40 clean Codex review, both CI checks passed, merged. Simulator follow-up deferred by user.
- xcodebuild Frequency tvOS platform=tvOS Simulator,id=3025AA91-D372-4AC6-A93D-10ACC1136D29 Debug exited 0 (/tmp/ks14tvOS.log)
- Final pnpm run check against cf7db3d exited 0 ℹ pass 73.
- 33b0ba5 pushed, draft #42 opened against main cf7db3d for #38. Keep in draft pending manual verification.
