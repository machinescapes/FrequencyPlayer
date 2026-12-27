# Session Handoff

## Verified Now

- What is currently working: Fixed wide Guide channel-column arrows on #32; signed Mac build opened with --guide, confirmed foreground PID 3083.
- What verification actually ran: Baseline and final checks passed 73/73. Regression failed before the fix and passed afterward; three iPad simulator UI tests, one tvOS simulator test, Mac build-for-testing and a Mac in-process AppKit key probe passed.

## Changed This Session

- Code or behavior added: Synchronize row and channel when choosing a channel name; keep arrows on that column while previewing; Right transfers to the same programme row.
- Infrastructure or harness changes: New shared Mac/iPad XCTest and details.channel accessibility identifier. Native fixture screenshot at docs/screenshots/frq-12/ipad-guide-channel-keyboard.png.

## Broken Or Unverified

- Known defect: The wider #28 audit is not complete. #32 has two open review findings on pop-out restoration and reorder.
- Unverified path: Physical iPad keyboard, Mac XCTest click path and live-provider playback. Mac harness directly invoked the row action before sending native events.
- Risk for the next session: Do not replace the running app’s DerivedData or disturb the shared recorder checkout.

## Next Best Step

- Highest-priority unfinished feature: Complete #28 keyboard and accessibility verification and address pop-out review comments on #32.
- Why it is next: This PR targets only the reported Guide channel-column bug; it cannot close #28.
- What counts as passing: Keyboard, assistive tech and focus restoration covered in all affected contexts, not just the channel column.
- What must not change during that step: Preserve modal focus, Silent mode and settings; defer inline resize planning until the stack is tested.

## Commands

- Startup: `./init.sh` with Node 26.
- Verification: `pnpm run check`; `xcodebuild` for macOS, iPad simulator and tvOS simulator.
- Focused debug command: Xcode: run FrequencyUITests/testGuideChannelColumnKeepsArrowFocus on a wide iPad simulator or Mac.

### Work log

- `./init.sh` passed 73/73 on branch off #32. Channel click opens sidebar but does not sync focusedRow, and detail takes priority over Guide keys.
- iOS Simulator xcodebuild test (guide-before: testGuideChannelColumnKeepsArrowFocus) exited 65.
- iOS Simulator xcodebuild test (guide-red: testGuideChannelColumnKeepsArrowFocus) exited 65.
- xcodebuild mac mac1 exit 0.
- xcodebuild tv tv1 exit 0.
- iOS Simulator xcodebuild test (guide-green: testGuideChannelColumnKeepsArrowFocus testChannelsPreviewAudioPreference testGuideScrollsVerticallyFromBothColumnsAndOnlyProgrammesScrollTime) exited 0.

- Temporary Mac harness 1: swiftc file-list argument failed.

- Temporary Mac harness 2: legacy accessibility traversal did not find the SwiftUI row.

- Temporary Mac harness 3: incorrect protocol name in the AX probe.

- `pnpm run check` exited 0 for #28 channel column.

- Temporary Mac harness 4: app-local accessibility traversal could not locate the channel.

- Temporary Mac harness 5 passed: invoked the real row action, posted Down/Up/Right to the AppKit window and observed BBC Two HD → Channel 4 → BBC Two HD → closed.

- Verified Mac signature and relaunched only the #32 preview path with `open -n … --args --guide`; checked process and foreground app.

- Activated only the signed Guide preview via NSRunningApplication; lsappinfo confirmed Frequency PID 3083 frontmost.
- d8971ad committed rail routing, tests and evidence.
