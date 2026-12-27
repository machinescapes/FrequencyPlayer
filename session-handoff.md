# Session Handoff

## Verified Now

- What is currently working: Native guide uses device time.
- What verification actually ran: macOS build, GuideProbe, Chrome timezone, 73 web tests.

## Changed This Session

- Code or behavior added: Minute and foreground refresh; local replay; preserve timeline position.
- Infrastructure or harness changes: Added timezone regression to GuideProbe.

## Broken Or Unverified

- Known defect: Reported live offset not independently reproduced.
- Unverified path: Live provider programme rollover.
- Risk for the next session: Concurrent recorder changes in original checkout; keep separate.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 (approved, in progress).
- Why it is next: Confirm a live listing matches the provider.
- What counts as passing: Current programme advances at its end on device.
- What must not change during that step: Keep provider epoch timestamps unchanged.

## Commands

- Startup: ./init.sh
- Verification: pnpm run check
- Focused debug command: bash /tmp/epg-native-test.sh
- ./init.sh passed 73/73. Isolated FRQ-06 from concurrent recorder work. gh active danr-machinescapes differs from requested danr-maschinescapes.
- Found GuideTime frozen at catalogue activation; stale fixture projected with Europe/London.
- Chrome --headless --dump-dom file:///tmp/epg-clock.html confirmed America/Vancouver UTC−7, matching Swift.
- xcodebuild -project Frequency.xcodeproj -scheme "Frequency macOS" -configuration Debug -destination platform=macOS,arch=arm64 -derivedDataPath .build/mac -quiet build CODE_SIGNING_ALLOWED=NO passed from apple/.
- Repeated macOS build above passed after preview cleanup.
- Chrome headless --virtual-time-budget=3500 --screenshot=/tmp/epg-watch.png http://localhost:44109/?scope=watch&view=guide captured, pending inspection.
- bash /tmp/epg-native-test.sh passed including GuideProbe (BC, California, live, frozen, 50k/100k).
- Chrome headless --virtual-time-budget=3500 --screenshot=/tmp/epg-listen.png http://localhost:44109/?scope=listen&view=guide captured, pending inspection.
- pnpm run check passed.
- Both screenshots showed America/Vancouver with unavailable schedule refresh; no live comparison.
- 28e48a3 committed guide clock fix; git diff --check passed.
- main lacks the Apple app; check remote Apple branch for a scoped PR.
- Opened #18; applied clock patch to remote Apple base for scoped PR.
- ./init.sh passed on Apple PR base.
- Repeated macOS build above passed after preview cleanup.
- Documentation conflicts in progress and feature list; retain playback evidence and add clock evidence.
- bash /tmp/epg-native-test.sh passed including GuideProbe (BC, California, live, frozen, 50k/100k).
- 77040b0 committed scoped Apple EPG fix; git diff --cached --check passed.
- PR #19 opened against codex/frq-06-apple-uk-design for #18, pending review.

- PR #19 remains scoped to the guide-clock fix (issue #18). Integrated the updated FRQ-06 base for PR #22, preserving signing and guide verification records.

- PR #19 synchronized with `codex/frq-06-apple-uk-design`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-19-init.log`.

- PR #19 synchronized with `codex/frq-06-apple-uk-design`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-19-init.log`.

- PR #19 synchronized with `codex/frq-06-apple-uk-design`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-19-init.log`.

- PR #19 synchronized with `codex/frq-06-apple-uk-design`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-19-init.log`.

- PR #19 synchronized with `codex/frq-06-apple-uk-design`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-19-init.log`.
