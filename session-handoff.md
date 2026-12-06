# Session Handoff

## Verified Now

- What is currently working: The approved UK SwiftUI build previews a channel on Apple TV focus or first touch, then opens it full screen on Select or a second tap. Returning restores the channel preview. Built-in playback uses compatible HTTPS HLS candidates.
- What verification actually ran: `./init.sh` and `pnpm run check` passed 73/73. iPhone and Apple TV 27.2 simulator UI suites passed, plus the iPad channel-preview test and macOS build. An AVPlayer probe using Apple's HLS sample verified advancing playback, muting, promotion in place, and cancellation.

## Changed This Session

- Code or behavior added: Apple TV channel sidebar, compact touch preview, full-screen channel view, and the shared AVPlayer session with debounced muted preview.
- Infrastructure or harness changes: SQLite stores stream candidates by channel. UI tests cover changing the preview without opening playback, opening the same channel full screen, and returning to the preview. Screenshot captured in `docs/screenshots/frq-06/tvos-channel-sidebar.png`.

## Broken Or Unverified

- Known defect: The previous Mac UI test runner timed out in system automation mode. Latest Mac build passed.
- Unverified path: User's intended XC feed, plain HTTP, provider headers and formats, live guide refresh, and physical-device frame pacing.
- Risk for the next session: Preserve the user's uncommitted AGENTS.md edits. Device signing remains unavailable on this host.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 live integration following design approval.
- Why it is next: The user wants to enter and verify their own XC feed.
- What counts as passing: Provider playlist and EPG import, real playback on an authorized source, and refresh without exceeding the guide's memory window.
- What must not change during that step: Keep first-tap or focus preview, full-screen promotion, and return position stable. Keep the web baseline clean.

## Commands

- Startup: `./init.sh`; native project `cd apple && xcodegen generate`.
- Verification: `pnpm run check` and the iOS/tvOS UI test schemes in `apple/project.yml`.
- Focused debug command: `xcodebuild -project apple/Frequency.xcodeproj -scheme 'Frequency tvOS' -destination 'platform=tvOS Simulator,name=Apple TV 4K (4th generation) (at 1080p)' -parallel-testing-enabled NO test`.

## Session Log

- Design approval recorded. Web baseline and final web check passed 73/73.
- Fixed the tvOS focus path from the Channels tab after adding the sidebar. Final iPhone and tvOS suites passed 2/2 each, iPad selection passed 1/1, macOS build passed.
- Live AVPlayer sample probe passed preview, promotion without restart, and tune cancellation.
- Commit 162f971 adds preview-first touch and Apple TV browsing with shared full-screen playback. No remote changes.
