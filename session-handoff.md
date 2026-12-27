# Session Handoff

## Verified Now

- What is currently working: The FRQ-11 branch is stacked on the guide-clock and recorder integration deployed as iPad build 2. The new grouped Channels and larger artwork are verified in native simulators and have not been deployed to hardware.
- What verification actually ran: See session events below.

## Changed This Session

- Code or behavior added: Unified Channels, Favourites-first startup, category sections, square tiles with larger artwork, and touch-to-keyboard grid handoff.
- Infrastructure or harness changes: Stacked this branch on build 2 source (`90d58a7`); existing PR and deployment branches are unchanged.

## Broken Or Unverified

- Known defect: No Channels verification on physical devices yet.
- Unverified path: Physical Return/Enter on iOS and Apple TV, Mac mixed input UI, full native regression suite, and browser smoke.
- Risk for the next session: Keep the guide-clock and recorder changes in the stack.

## Next Best Step

- Highest-priority unfinished feature: FRQ-11 Channels.
- Why it is next: Build 2 is installed and user requested the redesign start on top of it.
- What counts as passing: Grouped square tiles with verified touch, keyboard and remote handoffs.
- What must not change during that step: Existing source, favourite order, guide-clock behavior and recorder features.

## Commands

- Startup: `./init.sh`
- Verification: `pnpm run check`, native builds and XCTest.
- Focused debug command: `xcodebuild -project apple/Frequency.xcodeproj -scheme 'Frequency iOS' ... test`

- Stacked FRQ-11 on exact iPad build 2 source `90d58a7` in `ce244f2`.

- `./init.sh` passed 73/73 on the stacked branch.

- FRQ-11 moved to `in_progress`; begin the Channels UI and grid input slice.

- First Channels iOS Simulator build exited 0; log `/tmp/frq11-ios-build.log`.

- Focused iPhone Channels XCTest run exited 70; see `/tmp/frq11-iphone-test.log`.

- Channels `xcodebuild` macOS exited 0.

- Channels `xcodebuild` tvOS exited 0.

- Focused iPhone Channels XCTest retry exited 65; see `/tmp/frq11-iphone-test.log`.

- Focused iPhone XCTest with scroll and Enter fixes exited 65; see `/tmp/frq11-iphone-retest.log`.

- Focused tvOS remote XCTest exited 65; see `/tmp/frq11-tvos-test.log`.

- Focused Apple TV remote XCTest retry exited 0.

- Final `pnpm run check` exited 0; see `/tmp/frq11-check.log`.

- Final macOS build exited 0; see `/tmp/frq11-mac-final.log`.

- Focused iPhone XCTest with pinned selector and UIKit text-input fallback exited 65.

- iPhone mixed-input XCTest with Return handled on key-down exited 65.

- User asked for larger artwork; tile art now fills the space above the title without cropping. Guide and player keep their original compact marks.

- XCTest repeatedly did not open playback from injected Return. Restored the existing UIKit bridge rather than keeping unverified input experiments; the mixed-input test uses Space as a simulator fallback and real Return remains an explicit verification gap.

- iPhone grouping and square-artwork XCTest exited 0.

- Apple TV artwork and remote XCTest exited 0.

- iPad mixed-input XCTest with simulator Return/Space fallback exited 0.

- macOS build with larger artwork exited 0.

- Saved and visually reviewed iPhone and Apple TV artwork screenshots under `docs/screenshots/frq-11/`.
