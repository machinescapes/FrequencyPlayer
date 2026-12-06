# Session Handoff

## Verified Now

- What is currently working: The native private build opens Source setup from the person icon beside Guide. It accepts one XC portal account per device, confirms before using plain HTTP, loads live channels and XMLTV, and uses the short EPG for selected channels without current listings. The optional per-account User-Agent applies to API, guide, and AVPlayer requests. Use UK channels removes the saved sign-in.
- What verification actually ran: The current User-Agent change passed the iPhone suite 3/3, Apple TV suite 2/2, Mac build, XCProbe, and web check 73/73. Prior XC verification: `./init.sh` and `pnpm run check` passed 73/73. iOS and tvOS simulator builds and Mac build passed. The focused iPhone XC UI test verified HTTP confirmation, provider XMLTV, short EPG, Keychain restore after relaunch, and return to the bundled UK list. CLI XCProbe authenticated, rejected an invalid login, retained cached guide data on failure, and played credentialed HTTP HLS. GuideProbe stayed at 248 returned programme records at both 50K and 100K stored.

## Changed This Session

- Code or behavior added: Per-account User-Agent and stage-specific portal errors. Native XC setup, Keychain persistence, portal-scoped request redirects, on-disk provider catalogue and XMLTV, and XC playback URLs generated from saved credentials when tuning.
- Infrastructure or harness changes: Local XC fixture server, standalone probe, iPhone UI sign-in test, screenshots, and private transport settings in the platform plists.

## Broken Or Unverified

- Known defect: macOS UI test automation previously timed out on this host. The latest Mac target built successfully.
- Unverified path: User's intended portal, physical devices, native M3U import, provider-specific playback formats, built-in Freeview refresh, and background XC refresh.
- Risk for the next session: Private native targets use a broad transport exception because provider hosts are user-configured. The UI explicitly confirms plain HTTP before sending sign-in credentials. Preserve the user's uncommitted AGENTS.md edits.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 native IPTV, with the user's intended XC provider as the next acceptance case.
- Why it is next: The user reported a generic compatibility error. The updated source setup accepts the working player’s User-Agent and identifies sign-in versus channel-list errors.
- What counts as passing: The user retries their portal in the updated build with the required User-Agent, then verifies channel loading, guide coverage, and streams. If it fails, collect the redacted stage/status message. Complete remaining native source and refresh work separately.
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
- User reported an incompatible XC response and suggested a provider-specific User-Agent. Began adding an account-level override shared by portal requests and playback, with separate response diagnostics. ./init.sh passed 73/73 before changes.
- XCProbe passed User-Agent enforcement on sign-in, channel list, XMLTV, HLS manifest and segment. It also verified the channel-action-only and wrapped/keyed JSON cases, legacy profile decoding, rejection of multiline headers, and sanitized web-page/playlist/redirect errors. Native Mac and tvOS builds passed.
- Final User-Agent verification passed: iPhone 3/3, Apple TV 2/2, Mac build and web 73/73. The provider’s exact User-Agent and real portal behavior remain unverified.
- Commit 9fe4076 adds the XC User-Agent override, more tolerant response parsing, and stage-specific diagnostics. No remote changes.
- Live diagnosis confirmed the running iPad A16 simulator had the older binary with the obsolete generic XC error. The current build product contains the User-Agent field. A credential-free portal probe returned HTTP 520 for both XC endpoints; authenticated behavior requires an in-app attempt. Added sanitized XC lifecycle tracing for the updated simulator build.
- Confirmed the user's authenticated live iPad attempt: account and live-channel endpoints returned HTTP 200 with the default User-Agent, and account auth passed. The channel response exceeded 30 MB and the app stopped before it requested XMLTV. Implementing a remembered category filter with an oversized-lineup fallback.
- Updated the flow to authenticate and request get_live_categories before loading any channel definitions. The iPad A16 simulator now runs this build and is open for a live retry. Category selection is saved with the account and limits get_live_streams by category_id. All channels is explicit.
- Built the category-first update successfully on iOS, tvOS and macOS, and installed it on the user's iPad A16 simulator. XCProbe passed category discovery before an oversized catalogue, selection persistence, UK-only channel import, and the all-channel fallback. The targeted iPhone sign-in/category/guide/relaunch flow passed. Web check passed 73/73.
- Commit f8c82a9 adds category-first XC sign-in and credential-free live diagnostics. The simulator shut down after the update; restarting the iPad and restoring the trace for the live retry. No remote changes.
- Real provider trace on iPad A16 passed authentication and category discovery (462 categories, 35,259 bytes) before loading the selected group (12 channels, 3,640 bytes). The separate XMLTV response was 248,205,878 bytes and exceeded the guide limit. The selected SQLite catalogue contains 12 channels, none with a provider EPG ID, and no full guide records. Implemented skipping full XMLTV when the selected list has no IDs; per-channel short EPG remains available.
- Verified the no-ID guide guard with XCProbe and rebuilt the native iPad target. The previous category-first build is left running so the user can browse the successfully imported group. The optimized build is available in apple/.build/ios.
- Commit 33c5964 adds the no-ID XMLTV guard and records live provider category verification. No remote changes.
