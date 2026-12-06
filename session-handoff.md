# Session Handoff

## Verified Now

- What is currently working: XC setup uses inline category and channel checkboxes, partial selection and an Enabled only filter. Channels has a Reorder mode with touch drag and remote pickup, arrows and drop. Done saves the order for Channels and Guide and includes it in XC setup exports.
- What verification actually ran: `./init.sh` and `pnpm run check` passed 73/73. iPad verified checklist changes. iPhone verified checklist, direct drag, order after relaunch and reopening saved selections. Apple TV verified remote reorder and existing preview/player flow. GuideProbe verified sparse window correctness and at most 248 results with either 50K or 100K programmes. XCProbe passed scoped imports, setup and cache recovery, guides, and authenticated fixture playback.

## Changed This Session

- Code or behavior added: Expandable checklist with tri-state category controls, direct reordering in Channels, order-aware bounded Guide queries, and recovery of a missing XC lineup from cached IDs and matched categories.
- Infrastructure or harness changes: Added touch and remote order cases, isolated fixture preferences, and made fixture guide times relative to each request. Exported the checklist screenshot at `docs/screenshots/frq-06/ipad-xc-channel-checklist.png`.

## Broken Or Unverified

- Known defect: The initial fixture test overwrote the iPad simulator’s shared lineup record. The existing provider cache still displays 289 channels. The fixture now has isolated preferences, and Reorder or Edit channel list can reconstruct the previous IDs and order from the existing catalogue when its recorded categories match the provider.
- Unverified path: Recovery against the user’s live portal, cross-device iCloud Drive propagation, Mac drag interaction, physical-device checks, intended-provider playback/coverage, native M3U import, and built-in guide refresh.
- Risk for the next session: The cached catalogue records channels and order, so recovered categories use explicit channel selections. Keep the user’s uncommitted AGENTS.md edits separate.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 native IPTV.
- Why it is next: The updated iPad can be checked with the intended provider, and the native sources and refresh work remain open.
- What counts as passing: Confirm the user’s lineup opens for reordering and its ordered channels persist, then verify the intended feed and continue refresh/import and physical-device checks.
- What must not change during that step: Keep guide programme windows bounded and keep real credentials out of diagnostics, exports and test settings.

## Commands

- Startup: `./init.sh`; native project `cd apple && xcodegen generate`.
- Verification: `pnpm run check`; the native build, XCProbe and GuideProbe commands are in `apple/README.md`.
- Focused debug command: Start `node apple/Scripts/xc-fixture.mjs` and run `testXCProviderSignInAndGuide` on iPhone or `testRemoteChannelReorder` on Apple TV.

## Session Log

- Startup `./init.sh` passed 73/73 on the approved FRQ-06 branch. Previous session verified XC selection, ordering and filtering, password-free setup, preview and keyboard behavior.
- The original localhost XC fixture is still listening on port 44187. The iOS simulator build passed. Starting the focused selection and persistence test.
- Mac and tvOS simulator builds passed. XCProbe hit expired guide times from the previous session’s local fixture process. Restarting that fixture for fresh programme timestamps.
- Re-run XCProbe passed password-free ordering, guide, authenticated playback and scoped provider fetching with the fresh fixture.
- Focused iPad checklist test passed. The fixture’s Keychain already had a test namespace. Added separate fixture preferences for the saved lineup and linked folder, and expanded coverage for reopening the saved checklist.
- The initial fixture run replaced the lineup preferences on the iPad simulator. The normal app still shows 289 provider channels in the existing SQLite cache. The fixture now uses isolated preferences. Recovering the displayed channel IDs, categories and order from that cache.
- Final web check passed 73/73. iPhone passed the checklist and confirmed the saved states reappear after reopening. Renamed the ordering action to Reorder and added a recovery path for cached channel IDs and order.
- The first drag simulator tests found that SwiftUI applied the scroll container’s identifier to the reorder toolbar buttons. Moving the identifier onto the scroll view and rerunning both interaction tests. The updated guide probe passed sparse row lookups and capped results at 248 records for both fixture sizes.
- The updated iPhone test passed touch dragging, saving, re-launch persistence and setup checkbox restoration. Apple TV tests passed Select pickup, arrow movement, Select drop, Done, re-launch persistence and regular preview/playback. Mac build passed.
- Final iOS, tvOS, and macOS builds succeeded. Installed and relaunched the updated build on the iPad A16 simulator. Final `pnpm run check` passed 73/73.
- Final iPhone guide round-trip test passed after the ordered-window change.
- Commit 344698a adds the cascading XC checklist and in-place touch and Siri Remote reordering. No remote changes.
