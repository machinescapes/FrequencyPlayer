# Session Handoff

## Verified Now

- What is currently working: FRQ-12 #31 preview controls are mergeable; hosted Quality and Codex review completed without findings. #26 Mac pop-out is stacked on its branch.
- What verification actually ran: `./init.sh` and `pnpm run check` (73/73), Debug builds on Mac/iOS Simulator/tvOS Simulator, and `PopOutProbe` using a local live HLS stream with native-window Escape and Command-W.

## Changed This Session

- Code or behavior added: Mac-only separate preview window with pinned playback, a button to bring it forward, close/restore, and cleanup on full-screen promotion or provider changes. Full screen remains the only iOS/tvOS expansion action.
- Infrastructure or harness changes: Added an AppKit/HLS probe and a Mac XCTest path. Used an isolated worktree; did not switch the user’s shared checkout or deploy to their installed app.

## Broken Or Unverified

- Known defect: Mac XCTest runner launched but did not reach the test body, with and without signing. The probe validates window event dispatch and item continuity but not end-to-end app focus or screen appearance.
- Unverified path: Mac click/resize/focus golden path, Guide pop-out return, and signed physical iPad playback. Screenshot could not be captured from this session.
- Risk for the next session: Keep #26 draft until end-to-end tests/evidence. Respect iPhone Silent mode; do not change audio session for system PiP.

## Next Best Step

- Highest-priority unfinished feature: Finish #26 app UI verification; stack the native accessibility audit and fixes (#28), then feed search (#29).
- Why it is next: The pop-out adds a focused surface that must be covered by the keyboard/accessibility audit.
- What counts as passing: Pass real Mac click, Escape, window controls, UI focus restoration and background channel browsing; then verify the remaining stack with native evidence.
- What must not change during that step: Preserve audio/session policy and provider settings. Do not plan separately requested inline preview resizing before the stack is tested.

## Commands

- Startup: `./init.sh` on Node 26; `cd apple && xcodegen generate`.
- Verification: `pnpm run check`; Mac/iOS/tvOS Debug builds; see `apple/README.md` for `PopOutProbe`.
- Focused debug command: Run `testPreviewPopOutKeepsChannelAndReturnsToOrigin` from the `Frequency macOS` scheme in an interactive Xcode session.

### Work log

- `./init.sh` passed on the #31 branch base, 73/73 tests.

- macOS pop-out Debug build exited 0.

- PopOutProbe passed against local live HLS (same item and playback advances through repeated windows; no audio preference changes).

- iOS Simulator fallback Debug build exited 0.

- tvOS Simulator fallback Debug build exited 0.

- Pop-out `pnpm run check` exited 0; 73 tests in `check.log`.

- Mac XCTest runner launched but did not start tests after two minutes. The standalone accessory probe could not become the key app; adjusted it to test direct, window-number-scoped event dispatch.

- Final PopOutProbe passed live HLS, Escape and Cmd-W event dispatch to the pop-out window, and same-item playback.

- Signed Mac XCTest retry also did not reach test execution; stopped the stalled local runner. Native window screenshot capture was unavailable.

- Signed Mac app/XCTest run exited 143 (`mac-popout-signed.log`).

- Final `pnpm run check` passed (73/73).

- Final macOS arm64 Debug build passed.

- `bb559b9` committed the Mac pop-out and its integration probe.
