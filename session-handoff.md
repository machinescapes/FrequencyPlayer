# Session Handoff

## Verified Now

- What is currently working: FRQ-11 Channels preview retunes on focus, and device-local preview audio defaults on. The branch remains stacked on the physical iPad build 2 source.
- What verification actually ran: Startup and final web checks passed; the local XC/HLS probe, iPhone/iPad/tvOS simulator paths, and macOS build passed. See the verification log below.

## Changed This Session

- Code or behavior added: Added the preview-only audio control for touch, keyboard and remote; suspend previews behind modal UI and in the background. Guide stays muted and full screen does not inherit preview mute.
- Infrastructure or harness changes: Extended simulator UI checks and the local XC/HLS probe in the isolated FRQ-11 worktree. No remote PR or device was updated.

## Broken Or Unverified

- Known defect: Physical Return/Enter not yet independently verified in the original Channels redesign.
- Unverified path: Physical preview playback and intended provider.
- Risk for the next session: Keep preview mute separate from Guide and full-screen playback.

## Next Best Step

- Highest-priority unfinished feature: FRQ-11 native Channels.
- Why it is next: The requested audio change passed locally; hardware regression checks for FRQ-11 remain.
- What counts as passing: Verify physical-device preview audio, keyboard Return, and TV viewing-distance readability after the user requests an install.
- What must not change during that step: Guide, full-screen audio, saved provider settings, recording and the deployed build until a new install is requested.

## Commands

- Startup: `./init.sh`
- Verification: `pnpm run check`, native builds and focused XCTest.
- Focused debug command: `node apple/Scripts/xc-fixture.mjs` for authorised local test streams (no live provider required).

### Verification log

- `./init.sh` passed 73/73 before applying the preview change.
- `xcrun swiftc -parse-as-library apple/Frequency/{XCLineup,XCProvider,XCGuide,GuideStore,ChannelArtwork,ChannelPlayback,Theme}.swift apple/Scripts/XCProbe.swift -lsqlite3 -o /tmp/frq11-preview-xcprobe && /tmp/frq11-preview-xcprobe` passed with the local XC fixture: advancing preview on retune, mute in place, full-screen sound restored.
- `xcodebuild -project apple/Frequency.xcodeproj -scheme 'Frequency macOS' -destination 'platform=macOS' -derivedDataPath /tmp/frequency-publication/derived-macOS CODE_SIGNING_ALLOWED=NO build` passed.

- Final `pnpm run check` exited 0 (see `/tmp/frq11-preview-check.log`).
- tvOS `xcodebuild … -scheme 'Frequency tvOS' … -only-testing:Frequency tvOS UI Tests/FrequencyUITests/testChannelPreviewAndFullScreen … test` passed on the Apple TV 4K simulator.
- Initial iPhone `testChannelPreviewAndFullScreen` revealed an older test assumption: BBC tiles are not materialized at the top of grouped All channels. Updating test to opt into General before tapping those tiles and rerunning.
- iPhone `testChannelsPreviewAudioPreference` passed: touch mute, Down updated preview, right-edge keyboard activation restored audio, and mute persisted after relaunch. Screenshot saved in `docs/screenshots/frq-11/iphone-preview-audio-on.png`.
- Final tvOS `xcodebuild … -scheme 'Frequency tvOS' … -only-testing:Frequency tvOS UI Tests/FrequencyUITests/testChannelPreviewAndFullScreen … test` passed with the added right/up remote focus and Select to mute checks.
- Final iPhone `xcodebuild … -scheme 'Frequency iOS' … test` passed `testChannelPreviewAndFullScreen` and `testChannelsPreviewAudioPreference` (2/2); `/tmp/frq11-preview-audio-ios-final.log` includes the full invocation.
- iPad `xcodebuild … -scheme 'Frequency iOS' -destination 'platform=iOS Simulator,id=B68B93E6-EEE9-45BC-BAB7-AF96C2E0485C' … -only-testing:Frequency iOS UI Tests/FrequencyUITests/testChannelsPreviewAudioPreference … test-without-building` passed; full invocation in `/tmp/frq11-preview-audio-ipad.log`.

- `4db4717` committed Channels preview autoplay, audio preference, and verification evidence.
