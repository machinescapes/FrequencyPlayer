# Session Handoff

## Verified Now

- What is currently working: User-confirmed provider browsing and playback on physical iPad build 44 in #44, stacked on #42.
- What verification actually ran: Native Debug builds, provider and playback probes, iOS UI tests, Chrome smoke and 73 web tests. Details below.

## Changed This Session

- Code or behavior added: FRQ-17 approved and in progress. Added native movie and episode browsing, search, playback and device progress.
- Infrastructure or harness changes: Extended the local provider fixture and added OnDemandProbe and UI coverage.

## Broken Or Unverified

- Known defect: No confirmed fixture regression. Provider metadata and seek support vary.
- Unverified path: Physical Mac, iPhone and Apple TV provider playback, cross-launch resume, keyboard and remote workflows.
- Risk for the next session: Merge KSPlayer #42 before #44. Preserve independent recording playback.

## Next Best Step

- Highest-priority unfinished feature: FRQ-17 (#43).
- Why it is next: Review #44 and complete remaining hardware acceptance.
- What counts as passing: Verify the plan matrix on all four Apple device types.
- What must not change during that step: Live playback, recording controls and the web app.

## Commands

- Startup: ./init.sh
- Verification: pnpm run check and native Xcode schemes.
- Focused debug command: node apple/Scripts/xc-fixture.mjs and the probes in apple/README.md.

- ./init.sh passed 73/73. FRQ-17 approved and in_progress. Integrating #42 locally while manual playback acceptance is pending.
- 45a8f35 integrated reviewed KSPlayer base into FRQ-17.
- Standalone typecheck found ambiguous black background, qualified Color.black. Resolved remote KSPlayer 2.3.4 and FFmpegKit 6.1.5.
- xcodebuild Frequency macOS platform=macOS,arch=arm64 Debug exited 0.
- xcodebuild Frequency iOS generic/platform=iOS Simulator Debug exited 0.
- swiftc OnDemandProbe and FREQUENCY_XC_FIXTURE_PORT=44175 /tmp/od17probe exited 0.
- xcodebuild Frequency tvOS generic/platform=tvOS Simulator Debug exited 0.
- pnpm run check exited 0.
- Chrome Watch channels exited 0 /tmp/od17-channels.png
- Chrome Watch guide exited 0 /tmp/od17-guide.png
- tvOS simulator launched with --xc-fixture --od-fixture --od-open. Verified default categories via /tmp/odtv.png.
- xcodebuild test Frequency iOS testOnDemandCatalogueAndPlayback on 0D6B899B-493A-46FB-80BA-55C0A6FC4D67 exited 0.
- xcodebuild test Frequency iOS testOnDemandCatalogueAndPlayback on F7AC6A1B-A16C-48F4-8C0B-2512927E18D6 exited 0.
- xcodebuild IPTVProbe platform=macOS,arch=arm64 Debug exited 0.
- Rebuilt and ran IPTVProbe exit 0
- ./init.sh passed 73/73 on resuming FRQ-17. Preserving in-flight implementation and evidence.
- /tmp/od17verify (OnDemandProbe.swift) passed including TV Shows only relaunch and unfinished episode retention.
- edc2022 committed FRQ-17 implementation and test evidence.
- Updated draft #44 to target #42 and describe the approved implementation.
- pnpm run check passed 73/73 after the TV Shows selection and episode progress fixes in edc2022.
- f1fbd5b pushed. Codex review request for #44 hit the GitHub integration usage limit. Local review and regressions continuing.
- xcodebuild test -scheme "Frequency iOS" -destination "platform=iOS Simulator,id=F7AC6A1B-A16C-48F4-8C0B-2512927E18D6" -derivedDataPath /tmp/od17dd COMPILER_INDEX_STORE_ENABLE=NO -parallel-testing-enabled NO "-only-testing:Frequency iOS UI Tests/FrequencyUITests/testOnDemandCatalogueAndPlayback" passed on the updated branch.
- Standalone PopOutProbe exited 0.
- RecorderProbe on local fixture exited 0.
- 11b7829 recorded episode progress and iPhone verification. Both CI checks passed for f1fbd5b. Follow-up probe evidence only.
- ./init.sh exit 0 on #44 review refresh. User confirmed the real provider returned titles and played them on iPad build 44.
- 64132d9 recorded iPad verification. #44 marked ready for review. CI passed. Codex P2 found stale completion after backward seek.
- xcodebuild IPTVProbe platform=macOS,arch=arm64 Debug exited 0.
- IPTVProbe completion and rewind exited 0.
- pnpm run check passed 73/73 after review fix.
