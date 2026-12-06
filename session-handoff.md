# Session Handoff

## Verified Now

- What is currently working: The native private build opens Source setup from the person icon beside Guide. It accepts one XC portal account per device, confirms before using plain HTTP, loads live channels and XMLTV, and uses the short EPG for selected channels without current listings. Use UK channels removes the saved sign-in.
- What verification actually ran: `./init.sh` and `pnpm run check` passed 73/73. iOS and tvOS simulator builds and Mac build passed. The focused iPhone XC UI test verified HTTP confirmation, provider XMLTV, short EPG, Keychain restore after relaunch, and return to the bundled UK list. CLI XCProbe authenticated, rejected an invalid login, retained cached guide data on failure, and played credentialed HTTP HLS. GuideProbe stayed at 248 returned programme records at both 50K and 100K stored.

## Changed This Session

- Code or behavior added: Native XC setup, Keychain persistence, portal-scoped request redirects, on-disk provider catalogue and XMLTV, and XC playback URLs generated from saved credentials when tuning.
- Infrastructure or harness changes: Local XC fixture server, standalone probe, iPhone UI sign-in test, screenshots, and private transport settings in the platform plists.

## Broken Or Unverified

- Known defect: macOS UI test automation previously timed out on this host. The latest Mac target built successfully.
- Unverified path: User's intended portal, physical devices, native M3U import, provider-specific playback formats, built-in Freeview refresh, and background XC refresh.
- Risk for the next session: Private native targets use a broad transport exception because provider hosts are user-configured. The UI explicitly confirms plain HTTP before sending sign-in credentials. Preserve the user's uncommitted AGENTS.md edits.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 native IPTV, with the user's intended XC provider as the next acceptance case.
- Why it is next: The source setup is implemented and can now be exercised locally with their account.
- What counts as passing: The user enters their portal details in the app and verifies channel loading, guide coverage, and representative streams. Complete remaining native source and refresh work separately.
- What must not change during that step: Keep the web baseline clean, preserve the SQLite window's memory bounds, and keep real credentials out of repository and diagnostic files.

## Commands

- Startup: `./init.sh`; native project `cd apple && xcodegen generate`.
- Verification: `pnpm run check`; build all native schemes; start `node apple/Scripts/xc-fixture.mjs` for the iOS XC UI case and XCProbe commands in `apple/README.md`.
- Focused debug command: `xcodebuild -project apple/Frequency.xcodeproj -scheme 'Frequency iOS' -only-testing:'Frequency iOS UI Tests/FrequencyUITests/testXCProviderSignInAndGuide' test`.

## Session Log

- Verified correct GitHub login and approved FRQ-06 branch. Web baseline and final web check passed 73/73.
- iPhone XC UI test initially encountered duplicate accessibility nodes on the simulator HTTP alert; selector fixed and focused test passed. Apple TV suite passed 2/2; Mac build passed.
- XCProbe passed authenticated HTTP HLS playback and cached guide retention. GuideProbe passed 50K/100K cases with unchanged result bounds.
- Final iPhone simulator suite passed 3/3 in a single run, including re-launch with the saved account and return to the bundled UK list.
- Commit c4c5b22 adds XC sign-in, Keychain, provider XMLTV and short EPG, authenticated playback and local fixture verification. No remote changes.
