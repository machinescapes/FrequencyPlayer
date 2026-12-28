# Session Handoff

## Verified Now

- What is currently working: Integrated #33 from the former #32 branch with main and fixed the native Mac sidebar keyboard ownership finding in a separate feature worktree.
- What verification actually ran: Startup and final checks passed 73/73. macOS built for testing, tvOS Simulator built, iPad preview audio and channel arrow tests passed. The final AppKit focus probe passed.

## Changed This Session

- Code or behavior added: One SwiftUI focus binding for Mac sidebar controls. Focus releases rail routing before monitor handling; selecting a channel clears sidebar focus.
- Infrastructure or harness changes: Mac XCTest for keyboard activation and pop-out. Used a temporary offline AppKit fixture for event-level verification without launching a new build into the user’s main app.

## Broken Or Unverified

- Known defect: The rest of #28 remains open. The original #33 was merged only into its old parent after that parent landed.
- Unverified path: Real hardware Tab, Mac XCTest execution and assistive technology. The harness used key-view traversal rather than a physical keyboard.
- Risk for the next session: Keep the #32 review comments separate and avoid changing Silent mode or live provider preferences.

## Next Best Step

- Highest-priority unfinished feature: Finish the #28 accessibility audit and verify the sidebar with a physical Mac keyboard.
- Why it is next: This follow-up addresses one review thread, not the entire audit.
- What counts as passing: Native Tab moves into and out of Guide controls and Space operates only the focused button, including with keyboard navigation enabled.
- What must not change during that step: Keep the Guide channel column, compact modal and native controls independent. Do not disturb the shared recorder checkout.

## Commands

- Startup: `./init.sh` (Node 26).
- Verification: `pnpm run check`; macOS build-for-testing, tvOS simulator build, iPad focused XCUITests.
- Focused debug command: Run FrequencyUITests/testGuidePreviewKeyboardActionsStayOnFocusedControl on Mac with keyboard navigation enabled.

### Review log

- `./init.sh` passed 73/73. #33 merged into the old #32 branch but not main. 256fb0b integrates that merge into the feature branch. Codex thread 5067459948 reports stale rail focus after Tab.
- macOS Debug build exited 0.

- Local AppKit sidebar event harness exited 4.
- Mac AppKit sidebar harness 2 exited 4.
- SwiftUI button focus was unavailable with keyboard navigation disabled. Added explicit Mac focus targets and reran the native key-view probe.
- Mac AppKit sidebar harness 3 exited 0.
- Mac AppKit sidebar harness 4 exited 4.
- AppKit harness 3 verified direct SwiftUI control focus; synthetic Tab from no first responder did not advance in harness 4 with system keyboard navigation disabled. Testing AppKit focus traversal from player.
- Mac AppKit sidebar harness 5 exited 0.
- xcodebuild macOS build-for-testing (review) exited 0.
- xcodebuild tvOS build (review) exited 0.
- #33 original review: https://github.com/machinescapes/FrequencyPlayer/pull/33#discussion_r5067459948.

- Final `pnpm run check` exited 0.
- Mac AppKit sidebar harness 6 exited 4.
- iOS Simulator xcodebuild test (focus-ipad: testGuideChannelColumnKeepsArrowFocus testChannelsPreviewAudioPreference) exited 0.
- Mac AppKit sidebar harness 7 exited 0.

- Harness 6 could not synthesize Tab traversal with keyboard navigation disabled. Harness 7 used NSWindow.selectNextKeyView and passed rail, audio, arrow and pop-out checks on the final code. Both iPad tests passed.
- 9344b56 committed the #33 sidebar review correction and Mac UI test.

- Integrated latest base. See frequency-progress.md for merged features.
- #40 ./init.sh and xcodebuild Frequency iOS generic device exited 0 after clearing stale detail focus on selection.

- Integrated latest base. See frequency-progress.md for merged features.
- Integrated #41. pnpm run check and xcodebuild Frequency iOS generic arm64 passed.
- First iPad run dropped Return before full-screen entry. Added existing simulator-only Space fallback for activation.
- xcodebuild test Frequency iOS iPad testGuideChannelColumnKeepsArrowFocus exited 65 (see /tmp/guide40testlog).
- XCUI Escape left the offline player visible. Testing dismissal with Back on simulator, retaining Escape on device.
- xcodebuild test Frequency iOS iPad testGuideChannelColumnKeepsArrowFocus exited 65 (see /tmp/guide40testlog).
- xcodebuild test Frequency iOS iPad testGuideChannelColumnKeepsArrowFocus exited 0 (see /tmp/guide40backlog).

- Integrated latest base. See frequency-progress.md for merged features.
- Integrated #17. ./init.sh passed 73/73 after full-screen fix.
