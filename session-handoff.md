# Session Handoff

## Verified Now

- What is currently working: Native Guide scrolls vertically from either column and horizontally from the programme grid only.
- What verification actually ran: `./init.sh` and `pnpm run check` passed 73/73; iPhone and iPad scroll-axis tests, iPhone programme touch round trip, tvOS remote round trip and macOS build passed. See commands below.

## Changed This Session

- Code or behavior added: Shared native vertical scroller for channel rail and programme rows; separate horizontal schedule scroller. Preserved the pinned ruler, virtualization, channel actions and directional focus.
- Infrastructure or harness changes: Added an XCTest for both vertical hit areas, the horizontal boundary and channel selection; kept draft PR #25 as the review branch.

## Broken Or Unverified

- Known defect: No remaining defect observed in the verified scroll path.
- Unverified path: Physical device scrolling, macOS mouse/trackpad gestures and live-provider checks have not run. The connected iPad remains on build 3.
- Risk for the next session: Verify actual mouse and trackpad scrolling on Mac in a hardware review.

## Next Best Step

- Highest-priority unfinished feature: FRQ-11 native Channels (approved; draft #25).
- Why it is next: Native review on physical devices remains before merging.
- What counts as passing: On-device gesture checks for Guide plus the existing preview-playback, keyboard Return and TV readability checks.
- What must not change during that step: Programme taps, pinned channel rail, Guide clock, saved settings and full-screen playback.

## Commands

- Startup: `./init.sh`
- Verification: `pnpm run check`; native `xcodebuild` invocations recorded below.
- Focused debug command: `xcodebuild … -only-testing:Frequency iOS UI Tests/FrequencyUITests/testGuideScrollsVerticallyFromBothColumnsAndOnlyProgrammesScrollTime … test`

### Session log

- `./init.sh` exited 0; see `/tmp/frq11-scroll-init.log`.

- Final `pnpm run check` exited 0; see `/tmp/frq11-guide-scroll-check.log`.

- `xcodebuild` macOS Guide scroll build exited 0; invocation in `/tmp/frq11-guide-scroll-mac.log`.

- `xcodebuild` tvOS Guide round trip exited 0; invocation in `/tmp/frq11-guide-scroll-tvos.log`.

- `xcodebuild` iPhone Guide scroll and round-trip tests exited 65; invocation in `/tmp/frq11-guide-scroll-ios.log`.

- iPhone scroll-axis test passed; the existing Guide round trip failed when XCTest picked a programme without a tappable hit point after scrolling. Investigating the captured layout and programme selection.

- `xcodebuild` iPad Guide scrolling test exited 0; invocation in `/tmp/frq11-guide-scroll-ipad.log`.

- `xcodebuild` iPhone Guide round trip retest exited 65; invocation in `/tmp/frq11-guide-scroll-ios-roundtrip.log`.

- Waiting for a stable programme identifier did not fix XCTest’s hit-point calculation inside nested scrollers. Checking a direct touch at the visible cell center without XCTest’s implicit scroll-to-visible.

- `xcodebuild` iPhone Guide direct programme touch round trip exited 0; see `/tmp/frq11-guide-scroll-ios-touch.log`.

- `0b15590` committed shared Guide scrolling and verified gesture coverage.

- Updated draft PR #25 with the Guide scrolling fix.

- PR #25 synchronized with `codex/frq-07-mac-recorder`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-25-init.log`.

- PR #25 synchronized with `codex/frq-07-mac-recorder`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-25-init.log`.

- PR #25 synchronized with `codex/frq-07-mac-recorder`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-25-init.log`.

- PR #25 synchronized with `codex/frq-07-mac-recorder`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-25-init.log`.

- PR #25 synchronized with `codex/frq-07-mac-recorder`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-25-init.log`.

- PR #25 synchronized with `main`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-25-init.log`.
