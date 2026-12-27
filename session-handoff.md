# Session Handoff

## Verified Now

- What is currently working: Approved FRQ-12 from merged main `6b7cb71`. Channels and Guide share labelled speaker and full-screen buttons drawn on the preview, with the existing audio preference and fallback status.
- What verification actually ran: `./init.sh` and `pnpm run check` passed (73/73); macOS arm64 Debug build and two focused tests each on iPhone, iPad and tvOS simulators passed after the fallback-layout fix.

## Changed This Session

- Code or behavior added: Preview controls (#27), keyboard and Apple TV remote paths to the icons, and targeted assertions for label, audio preference and icon size/placement.
- Infrastructure or harness changes: Isolated feature worktree, with XCTest screenshots under `docs/screenshots/frq-12/`; shared recorder worktree was not altered.

## Broken Or Unverified

- Known defect: Pop-out (#26), the full native accessibility audit (#28) and feed search (#29) are not part of this first track.
- Unverified path: Physical input, live-provider playback and Silent mode were not exercised. This Swift-only change has no web browser impact.
- Risk for the next session: Do not change the iOS audio session to bypass Silent mode to enable PiP. Keep a full-screen fallback if PiP cannot meet the policy.

## Next Best Step

- Highest-priority unfinished feature: Pop-out playback (#26), stacked on #27; then the accessibility audit and fixes (#28) and feed search (#29).
- Why it is next: Pop-out needs the shared overlay and must be available before testing end-to-end focus restoration.
- What counts as passing: Same player and item during presentation changes, no duplicate audio or stream reconnections, reliable Escape/Close, platform fallback, and native evidence.
- What must not change during that step: Respect Silent mode and preserve existing history/prefs. No inline preview resize plan until the #26–#29 implementation stack is verified.

## Commands

- Startup: `./init.sh` on Node 26; `cd apple && xcodegen generate`.
- Verification: `pnpm run check`; `xcodebuild` for macOS and targeted iOS/tvOS simulator tests (`testChannelPreviewAndFullScreen`, `testChannelsPreviewAudioPreference`, and the tvOS `testUKGuideRoundTrip`).
- Focused debug command: Run `xcrun xcresulttool get test-results summary --path <result.xcresult>` for the targeted suite.

### Work log

- `./init.sh` passed: typecheck, lint, 73 tests.

- FRQ-12 plan approved by user; moved to `in_progress` on merged `main`.

- macOS Debug build exited 0 (`controls-mac.log`).

- `pnpm run check` exited 0 (`controls-check.log`).

- tvOS simulator targeted XCTest exited 0 (`controls-tv.log`).

- iPad simulator targeted XCTest exited 0 (`controls-ipad.log`).

- iPhone simulator targeted XCTest exited 0 (`controls-iphone.log`).

- iPad Guide screenshot revealed fallback status partly covered by overlay. Reserved a separate fallback status area; rerunning device tests.

- Final macOS Debug build exited 0.

- Final tv targeted XCTest exited 0 (`controls-tv-final.log`).

- Final `pnpm run check` exited 0 (`controls-check-final.log`).

- Final iphone targeted XCTest exited 0 (`controls-iphone-final.log`).

- Final ipad targeted XCTest exited 0 (`controls-ipad-final.log`).

- `79377a1` committed preview controls, tests, documentation and fixture screenshots.
