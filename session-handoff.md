# Session Handoff

## Verified Now

- What is currently working: Source setup discovers XC categories before loading channels. A lineup can combine selected channels and whole categories, be reordered, and be edited after saving. Channels can be filtered by category. The password-free setup can be shared as a file or code and saved to a linked folder on iPhone, iPad and Mac. The channel sidebar shows artwork or a muted preview and an Open full screen action. The selected channel also opens on a second tap.
- What verification actually ran: `./init.sh` and `pnpm run check` passed 73/73. iPad simulator passed right-sidebar preview, second tap, explicit action and keyboard navigation in Channels and Guide. iPhone simulator passed keyboard navigation in both views and the XC fixture selection, ordering and filter test. Apple TV simulator passed 2/2 tests and Mac built. The XCProbe and local linked-folder round-trip passed. GuideProbe returned at most 248 records with both stress fixture sizes.

## Changed This Session

- Code or behavior added: Persisted editable channel selection, manual order, filtering, source artwork, Frequency wordmark, hardware keyboard navigation, and explicit full-screen action. Setup codes and files omit the provider password. Optional folder sync uses a user-selected folder.
- Infrastructure or harness changes: Updated XC fixture and probe, added simulator checks for the sidebar and keyboard, and exported the preview screenshot at `docs/screenshots/frq-06/ipad-channel-lineup-preview.png`.

## Broken Or Unverified

- Known defect: macOS UI automation previously timed out on this host. The current Mac target built successfully.
- Unverified path: Playback and guide coverage for the user's XC channels, iCloud Drive propagation across signed-in devices, native M3U import, guide refresh, and physical-device verification.
- Risk for the next session: The latest live iPad attempt reached playback but did not identify the channel source, and the saved XC account was unavailable in the live smoke test. Some channels may need the user's usual VPN. Preserve the user's uncommitted AGENTS.md edits.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 native IPTV.
- Why it is next: The updated app is installed on the iPad A16 simulator. The user can review their saved or re-entered provider setup, custom lineup and player controls.
- What counts as passing: Confirm first tap previews and the second tap opens a known reachable XC channel. Verify the provider's listings, the edited lineup after relaunch, and the password-free copy on a second device. Then continue the live guide refresh, import, and physical-device work.
- What must not change during that step: Keep credentials out of configuration exports and traces. Keep the bounded guide queries and the clean web baseline.

## Commands

- Startup: `./init.sh`; native project `cd apple && xcodegen generate`.
- Verification: `pnpm run check`; native tests and XCProbe commands in `apple/README.md`.
- Focused debug command: `xcodebuild -project apple/Frequency.xcodeproj -scheme 'Frequency iOS' -only-testing:'Frequency iOS UI Tests/FrequencyUITests/testChannelPreviewAndFullScreen' test` with the iPad simulator destination.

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
- User requested ordered channel selections by category or individual channel, portable password-free setup, optional Apple iCloud Drive location, genre/category filters, keyboard navigation, and fixes for playback activation and logos. ./init.sh passed 73/73 before the new work.

- Final `pnpm run check` passed 73/73. iPad final preview and keyboard tests passed 2/2. iPhone final keyboard test, Apple TV suite (2/2), Mac build, XCProbe, the local linked-folder round-trip and GuideProbe passed. Intended-provider playback and cross-device iCloud Drive propagation remain unverified.
- Installed the updated app on the iPad A16 simulator and relaunched normally for user review.

- Commit f7d40e8 adds the editable XC lineup, password-free sharing, artwork and wordmarks, and preview and keyboard controls. No remote changes.
