# Session Handoff

## Verified Now

- What is currently working: Channels and Guide use the same default-on preview audio preference. Full-screen audio is independent. Frequency 0.1 build 3 remains installed on the connected iPad from before the shared Guide control.
- What verification actually ran: `./init.sh` and `pnpm run check` passed (73/73); macOS build and focused native simulator checks are recorded below. Existing XC/HLS playback and device installation evidence is in `frequency-progress.md`.

## Changed This Session

- Code or behavior added: Shared the Channels preview audio control and preference with Guide; added keyboard navigation and simulator assertions for both previews.
- Infrastructure or harness changes: Linked issue #24. Publish a draft stacked on recorder PR #23; the branch also contains the guide-clock PR #19 changes from the iPad integration stack. Neither dependency branch is modified.

## Broken Or Unverified

- Known defect: None in the shared preference path. Native UI work remains in review.
- Unverified path: The shared Guide toggle is not on iPad build 3. Physical keyboard Return, live-provider playback/audio, and TV viewing-distance readability are pending.
- Risk for the next session: Preserve the existing bundle ID and signing team when installing an updated build; keep full-screen sound independent from preview mute.

## Next Best Step

- Highest-priority unfinished feature: FRQ-11 native Channels (approved and in progress).
- Why it is next: The redesign and shared preference need hardware review before merge.
- What counts as passing: Focus retunes preview streams, the shared sound setting persists, and hardware Return opens full screen once.
- What must not change during that step: Saved provider settings, favourites, and full-screen playback.

## Commands

- Startup: `./init.sh`
- Verification: `pnpm run check`; Apple simulator and macOS `xcodebuild` commands are in the logs below.
- Focused debug command: `xcrun devicectl list devices` for the physical iPad.

### Session log

- `./init.sh` exited 0; log `/tmp/frq11-pr-init.log`.

- Opened tracking issue https://github.com/machinescapes/FrequencyPlayer/issues/24.

- Final `pnpm run check` exited 0; log `/tmp/frq11-pr-check.log`.

- `xcodebuild` macOS shared preview build exited 0; see `/tmp/frq11-shared-preview-mac.log`.

- `xcodebuild` Apple TV Guide round trip exited 0; see `/tmp/frq11-shared-preview-tvos.log`.

- `xcodebuild` shared preview iPhone XCTest exited 65; see `/tmp/frq11-shared-preview-ios.log`.

- `xcodebuild` Apple TV Guide round trip with Right/Select audio toggle exited 0; see `/tmp/frq11-shared-preview-tvos-remote.log`.

- Initial shared-preview iPhone XCTest hit two matching identifiers during the Guide transition (one disabled). Assigning the Guide button its own identifier and rerunning.

- `pnpm run check` after the Guide follow-up exited 0; see `/tmp/frq11-pr-final-check.log`.

- `xcodebuild` final Apple TV Guide round trip with audio toggle exited 0; see `/tmp/frq11-shared-preview-tvos-final.log`.

- `xcodebuild` final shared preview iPhone XCTest exited 0; see `/tmp/frq11-shared-preview-ios-final.log`.

- `433a925` committed Guide and Channels preview parity and test evidence.

- Opened draft PR https://github.com/machinescapes/FrequencyPlayer/pull/25, stacked on recorder PR #23; guide-clock PR #19 remains separate.
