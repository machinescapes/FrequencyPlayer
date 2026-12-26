# Session Handoff

## Verified Now

- What is currently working: Mac Home launched. iPad fixture favourites persist, filter by category and remove with confirmation.
- What verification actually ran: ./init.sh, pnpm run check, Mac and tvOS builds, 3/3 iPad tests, Chrome smoke. See log.

## Changed This Session

- Code or behavior added: Home, channel selection, grouped favourites, preview and removal. Apple README and plan updated.
- Infrastructure or harness changes: Home test uses isolated debug fixture storage. Existing channel tests launch with --channels.

## Broken Or Unverified

- Known defect: Previous Mac app declined quit. Both instances running. Use the Home tab in the new window.
- Unverified path: Provider playback, listings, physical devices, Apple TV remote removal and Mac long press.
- Risk for the next session: Protect the original iPad cache. Fixture and live preferences must stay separate.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 Apple IPTV.
- Why it is next: Confirm intended feed playback and listings, then continue native refresh and M3U.
- What counts as passing: Check live preview, playback, guide and saved favourites after relaunch.
- What must not change during that step: Keep credentials local, preserve lineup and bounded guide queries. AGENTS.md edits belong to the user.

## Commands

- Startup: ./init.sh
- Verification: pnpm run check and xcodebuild test on Frequency Feed Trial. Evidence in docs/screenshots/frq-06/ipad-home-categories.png and ipad-home-empty.png.
- Focused debug command: open -n apple/.build/Home/Build/Products/Debug/Frequency.app

## Session Log

- ./init.sh passed typecheck, lint and 73/73. Relaunched Mac trial build. GitHub login differs from AGENTS.md. FRQ-06 approved, user approved Home and favourite removal.
- First Mac build exited 0 with keyboard switch warning. Rechecking after cleanup. Fixture has General, News and Entertainment channels.
- Frequency tvOS simulator build and pnpm run check passed. Running isolated iOS Home UI test.
- Chrome headless localhost:44100/?scope=watch&view=channels rendered Add channels and BBC One, /tmp/freq-home-web.png. Chrome logged external TLS errors.
- xcodebuild test -only-testing:"Frequency iOS UI Tests/FrequencyUITests/testHomeFavourites" failed on duplicate Remove accessibility matches after cancel. Target first matching home.remove and isolate initial selection.
- xcodebuild Frequency macOS -derivedDataPath apple/.build/Home build passed.
- AppleScript quit returned user cancelled (-128), launching new Home build in a separate instance.
- xcodebuild Frequency iOS test -only-testing Home, keyboard and preview on isolated trial simulator passed. Current Mac Home process verified after open -n.
- pnpm run check passed 73/73. Final xcodebuild -scheme "Frequency tvOS" -destination "generic/platform=tvOS Simulator" build passed. Exported ipad-home-categories and ipad-home-empty from FrequencyHome2.xcresult.
- d5058f7 added Home favourites, grouped categories, persistence, long-press removal, UI test, screenshots and docs. FRQ-06 remains in_progress.
