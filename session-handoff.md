# Session Handoff

## Verified Now

- What is currently working: Mac debug build running with Watch Mac. Explicit XC default and custom override tested locally.
- What verification actually ran: ./init.sh, pnpm run check 73/73, native builds, saved-account probe, XCProbe, launch tasks and Chrome smoke.

## Changed This Session

- Code or behavior added: Provider default Frequency/1.0, provider override retained, AVPlayer logger and notification cleanup.
- Infrastructure or harness changes: Run Mac and Watch Mac via Codex and pnpm. Local fixture requires exact User-Agent for portal, XMLTV, manifest and segment.

## Broken Or Unverified

- Known defect: No saved XC account returned to the Mac probe. Current simulator cache scan found no provider catalogue.
- Unverified path: Real service login, playback and guide. Actual provider requirements unknown.
- Risk for the next session: Watch Mac restarts on save. Preserve credentials and cached selections. User changes to AGENTS.md excluded.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 live provider check.
- Why it is next: The controlled header-required feed now plays. Confirm the intended feed locally.
- What counts as passing: Portal accepted and playback advances for a saved channel. Verify current listings.
- What must not change during that step: Keep the custom header, keys, lineup and favourites. Avoid live-account fixture edits.

## Commands

- Startup: pnpm run mac or pnpm run mac:watch
- Verification: ./init.sh, pnpm run check, node apple/Scripts/xc-fixture.mjs and apple/.build/review/XCProbe per apple/README.md.
- Focused debug command: Console subsystem wtf.frequency categories XC and Playback. Keep credentials in the app.

## Session Log

- ./init.sh passed 73/73, lint and typecheck. GitHub account differs from guide. FRQ-06 approved. Both Mac instances were still running.
- xcrun swiftc XCProbe and apple/.build/review/XCProbe with node apple/Scripts/xc-fixture.mjs passed. Default and configured header checked on portal, manifest, segment and advancing playback. Existing AVPlayer notification deprecation warning.
- Local saved-source AVPlayer probe apple/.build/review/FeedCheck had no Mac XC account. Check iPad simulators using only per-app cache counts.
- pnpm run check passed, revised local AVPlayer probe compiled cleanly. Trial device and available iPad caches returned zero XC catalogues. Awaiting in-app sign-in.
- pnpm run mac built, Home quit, earlier FeedTrial remained after eight seconds. Launcher avoided another copy. Checking the trial process before safe shutdown.
- pnpm run mac:watch built and launched one Frequency Mac process (26926) after gracefully ending the remaining FeedTrial process. Checking rebuild on save.
- xcrun swiftc and apple/.build/review/XCProbe passed after adding actual default XMLTV request. User override and nil default both advanced playback.
- pnpm run mac:watch rebuilt and replaced PID 26926 with sole Frequency debug process 27056 on Swift save. Saved Mac XC probe recheck still reports no account.
- xcodebuild Frequency iOS and Frequency tvOS generic simulator builds passed with default agent. Chrome headless localhost:44100/?scope=watch&view=channels rendered Add channels, /tmp/freq-ua-watch.png. node --check passed launcher and fixture.
- Standalone pnpm run mac passed after the launch-on-save trial.
- a890ed7 committed launch actions, watch scripts, explicit XC default, tests, verification and docs. FRQ-06 remains in progress.
