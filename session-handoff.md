# Session Handoff

## Verified Now

- What is currently working: Mac debug build launched with Watch Mac and ignored local source file. An earlier trial instance declined quit and was ended by exact debug path.
- What verification actually ran: ./init.sh and pnpm run check passed 73/73. Mac, iOS and tvOS built. LocalSourceCheck matched expected fields and ignored the file in both isolated modes.

## Changed This Session

- Code or behavior added: Local Mac provider setup prefilled. Skip bundled catalogue when the local debug file exists. On sign out return to Source setup with no channels.
- Infrastructure or harness changes: Added Git exclusion and local setup docs. Source file stays local and outside Xcode resources.

## Broken Or Unverified

- Known defect: Prior launch timed out quitting an old debug copy. Watch Mac successfully launched after closing it.
- Unverified path: Sign-in, import, guide coverage and actual video pending. Mac sheet and sign-out flow need manual verification.
- Risk for the next session: Keep credentials private, keep user changes to AGENTS.md, keep the original iPad cache separate from fixtures. Watch mode restarts on Swift saves.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 Mac provider trial.
- Why it is next: Local portal and user details are configured. Password still required in the app.
- What counts as passing: Save a small channel selection, verify playback, guide and relaunch with only that list.
- What must not change during that step: Preserve credentials in Keychain, account-scoped favourites, order, and existing data. Avoid contacting provider before user confirms HTTP.

## Commands

- Startup: pnpm run mac:watch or pnpm run mac
- Verification: ./init.sh and pnpm run check. macOS debug and generic iOS and tvOS simulator builds.
- Focused debug command: apple/.build/review/LocalSourceCheck; run again with --offline-review and --xc-fixture. Private values must stay out of output.

## Session Log

- ./init.sh passed 73/73, lint and typecheck. FRQ-06 approved. GitHub login differs from guide. XC sign-in and lineup restore use Keychain and preferences. Previous real feed unverified.
- pnpm run mac returned 1 on first local-source build. Watch paused during edits. Inspecting /tmp/freq-source-build.log.
- Mac build had succeeded but launch timed out closing prior trial. Ended that scoped debug process and restored pnpm run mac:watch. New sole process launched. provider.local.json is Git-ignored, mode 600. No real account request sent.
- pnpm run check, xcodebuild Frequency tvOS generic simulator build, and xcrun swiftc -DDEBUG for LocalSourceCheck passed. No provider.local.json in Mac bundle resources.
- xcodebuild Frequency iOS simulator passed. apple/.build/review/LocalSourceCheck passed local portal, username, HTTP and default agent validation, missing fields rejected. --offline-review and --xc-fixture isolated. git diff --check passed.
- Documentation helper received an extra terminator (exit 127). Checking the written README for duplicate content and correcting if needed.
- Apple README local section confirmed once. git diff --check passed. Debug library contains local profile mode. config private and untracked.
- git diff --cached --check passed. Compared the staged diff with the private values in memory and confirmed neither value nor the local file is staged.
- 96a4cf7 committed local Mac setup and provider-only startup. FRQ-06 still in progress. User’s private defaults remain local.
