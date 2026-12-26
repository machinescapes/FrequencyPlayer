# Session Handoff

## Verified Now

- What is currently working: XC saved sign-in, channel selection and reorder were previously verified on fixtures. Mac app running. Dedicated iPad sign-in screen verified.
- What verification actually ran: ./init.sh and both native builds passed. See log below.

## Changed This Session

- Code or behavior added: Recorded PR #14 merge and FRQ-06 readiness. No application changes.
- Infrastructure or harness changes: Isolated Frequency Feed Trial iPad and Mac debug build.

## Broken Or Unverified

- Known defect: Previous iPad fixture displaced lineup preferences. Preserve the 289-channel cache for recovery. Simulator GUI missing on this Mac.
- Unverified path: New feed playback, guide, persistence with this account, physical devices, iCloud propagation, native M3U and built-in refresh.
- Risk for the next session: One saved XC account per device. Use UK channels clears it. Keep credentials out of logs. Preserve local AGENTS.md edits.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 Apple IPTV.
- Why it is next: Provider type and target device needed for live validation.
- What counts as passing: Save a small group, check guide and playback, relaunch and verify saved order.
- What must not change during that step: Preserve existing iPad data and bounded guide queries.

## Commands

- Startup: ./init.sh
- Verification: See exact xcodebuild commands below.
- Focused debug command: open apple/.build/FeedTrial/Build/Products/Debug/Frequency.app --args --xc-live-debug

## Session Log

- ./init.sh passed typecheck, lint and 73/73 tests. gh auth status shows danr-machinescapes, guide specifies danr-maschinescapes. PR #14 confirmed merged 2026-11-19.
- xcodebuild -project apple/Frequency.xcodeproj -scheme "Frequency iOS" -destination "platform=iOS Simulator,id=B68B93E6-EEE9-45BC-BAB7-AF96C2E0485C" -derivedDataPath apple/.build/FeedTrial -quiet build passed with ChannelPlayback.swift:92 actor isolation warning. Created dedicated Frequency Feed Trial simulator.
- xcrun simctl launch and xcrun simctl io screenshot ran on trial iPad. open -a Simulator failed lookup, retry via Xcode path.
- Xcode default Simulator.app path missing. Verified XC sign-in fields visually in /tmp/frequency-feed-start.png. Checking alternate paths.
- Simulator window unavailable by bundle ID and absent from Xcode installation. Checking macOS build as a local sign-in path.
- xcodebuild -project apple/Frequency.xcodeproj -scheme "Frequency macOS" -destination "platform=macOS" -derivedDataPath apple/.build/FeedTrial -quiet build passed with the same playback logger warning.
- open apple/.build/FeedTrial/Build/Products/Debug/Frequency.app --args --xc-live-debug succeeded, pgrep -x Frequency confirmed both processes. Awaiting provider format and device.
- frq-05-tv-feed-management marked passing following confirmed PR #14 merge and prior CI/browser checks. frq-06-apple-uk-design remains in_progress.
- 1fdab2f recorded tracker, feed trial builds and session handoff. git diff --check -- session-handoff.md frequency-progress.md feature_list.json passed.
