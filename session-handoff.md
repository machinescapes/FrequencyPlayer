# Session Handoff

## Verified Now

- What is currently working: The FRQ-06 SwiftUI UK design runs with 297 channels and a frozen SQLite guide. iPhone, iPad in landscape, and Apple TV passed the guide-to-player-and-back simulator flow. The native Mac app launched and displayed the guide.
- What verification actually ran: `./init.sh` and `pnpm run check` passed 73/73; `xcodebuild build-for-testing` and `test-without-building` passed on the iOS and tvOS 27.2 simulators, and `xcodebuild build` passed on macOS. The optimized GuideProbe loaded at most 248 records with 50K or 100K stored, and a malformed import preserved the previous database.

## Changed This Session

- Code or behavior added: Native Channels, Guide, programme details, placeholder player, remote focus, and a disk-backed UK review fixture in `apple/`.
- Infrastructure or harness changes: XcodeGen schemes and native UI tests. Review evidence is in `docs/apple-uk-design-review.md`, `docs/screenshots/frq-06/`, and local clips under `apple/.build/review/`.

## Broken Or Unverified

- Known defect: The macOS UI test runner timed out entering system automation mode. The native Mac guide was checked visually.
- Unverified path: Physical-device frame time, memory, and controls. The Animation Hitches template reports that the simulator is unsupported.
- Risk for the next session: Device signing identities were unavailable. Preserve the user's uncommitted AGENTS.md edits. FRQ-05 review is separate.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 native UK design, awaiting design approval.
- Why it is next: The user requested review of the UK prototype before enabling live IPTV.
- What counts as passing: The user approves the design and the oldest supported physical device meets the guide's performance target.
- What must not change during that step: Keep guide data bounded by the viewport and keep the web baseline clean. Begin live playback, XC, and guide updates after design approval.

## Commands

- Startup: `./init.sh`; native project `cd apple && xcodegen generate`.
- Verification: `pnpm run check`, the native UI-test schemes, and the GuideProbe recipe in `apple/README.md`.
- Focused debug command: `xcodebuild -project apple/Frequency.xcodeproj -scheme 'Frequency tvOS' -destination 'platform=tvOS Simulator,name=Apple TV 4K (4th generation) (at 1080p)' -parallel-testing-enabled NO test`.

## Session Log

- GitHub account verified as danr-machinescapes. FRQ-06 recorded as approved/in_progress before implementation and isolated on codex/frq-06-apple-uk-design.
- Web baseline and final checks passed 73/73. Native builds passed for iOS, tvOS and macOS.
- Native iPhone, iPad landscape and Siri Remote simulator flows passed; captured view transitions and guide scrolling. macOS captured by window after its runner timed out.
- GuideProbe p95 1.81/2.11 ms at 50K/100K records; late footprint variation 16/0 KiB. Simulator frame-time trace unavailable. Physical signed app and frame-time acceptance remain outstanding.
- Staged malformed guide import failed safely. The existing SQLite fixture was byte-identical afterwards and passed PRAGMA quick_check.
- Commit df781f6 contains the native UK prototype, frozen guide, test harness and review screenshots. No remote changes.
