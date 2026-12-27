# Session Handoff

## Verified Now

- What is currently working: The baseline is the recorder and guide-clock integration deployed as build 2 to the connected iPad.
- What verification actually ran: See session events below.

## Changed This Session

- Code or behavior added: Starting FRQ-11 unified Apple Channels.
- Infrastructure or harness changes: Stacked this branch on build 2 source (`90d58a7`); existing PR and deployment branches are unchanged.

## Broken Or Unverified

- Known defect: No Channels verification on physical devices yet.
- Unverified path: Mixed input across all native targets and physical Apple TV keyboard.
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
