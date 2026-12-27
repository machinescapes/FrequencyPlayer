# Session Handoff

## Verified Now

- What is currently working: FRQ-06 full-screen AVPlayer controls, Mac launch and favourite order. The local live playlist supports paused seeks and Go Live.
- What verification actually ran: ./init.sh and pnpm run check passed 73/73. TransportProbe passed local HLS. iPhone and iPad live and finite controls, tvOS navigation and browser Guide smoke passed.

## Changed This Session

- Code or behavior added: Full-screen transport, auto-hide, touch, keyboard and remote interaction. Prior recording feasibility notes recorded separately by 7f9f76b.
- Infrastructure or harness changes: Sliding playlist and longer recording on the local XC test portal, probe and UI assertions, docs and screenshots.

## Broken Or Unverified

- Known defect: Provider responses have been intermittent in earlier sessions.
- Unverified path: Live seek support for the intended account, physical devices and the physical TV remote.
- Risk for the next session: Keep test portals isolated from the local source. GitHub identity differs from the guide.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 provider reliability.
- Why it is next: A provider can expose a live window on only some channels.
- What counts as passing: Verify an affected channel’s listings, playback and available controls on the intended device.
- What must not change during that step: Preserve provider settings, saved favourites, ordering and guide navigation.

## Commands

- Startup: ./init.sh and pnpm run mac:watch
- Verification: pnpm run check, node apple/Scripts/xc-fixture.mjs, XCProbe and xcodebuild test on isolated simulators.
- Focused debug command: apple/.build/review/TransportProbe with the fixture running, or FrequencyUITests/testXCProviderSignInAndGuide.

## Session events

- gh auth status failed. danr-machinescapes has an invalid token and differs from the guide. Inherited uncommitted FRQ-06 transport work, last verified on local HLS, iPad and tvOS. Preserve for review.
- xcodebuild test /tmp/FrequencyFilterLivePad.xcresult failed in provider flow after adding UI live edge checks. Inspecting assertions and screenshots.
- ./init.sh stalled in pnpm install on registry.npmjs.org DNS. Checking baseline separately.
- pnpm run check failed before typecheck (tsc missing during install).
- LivePad failed waiting for rewind at line 385 with immediately paused live item. Attachment /tmp/frq-livepad-sm.png shows Go Live afterwards. Verify the moving window is published before pausing.
- xcodebuild test /tmp/FrequencyFilterLivePhone.xcresult exit 65. Checking phone assertion location.
- ./init.sh > /tmp/frq-recording-retry.log 2>&1 passed including pnpm run check with network access.
- pnpm run mac:watch launched live pause network refresh change. git diff --check -- apple docs session-handoff.md passed.
- Rebuilt XCProbe via xcrun swiftc and ran apple/.build/review/TransportProbe with live networking during pause. Passed both paused seeks and Go Live.
- Original ./init.sh exited 1 on DNS. Network retry passed 73/73.

## Previous verification record



- What is currently working: Mac app relaunched with category menus in Channels and Guide. Watch Mac active. Channels → Favourites → Reorder saves per-source favourite order for Guide and within Home categories. Favourites is the default on Guide entry when saved channels exist for that source.
- What verification actually ran: ./init.sh, pnpm run check 73/73, xcodebuild test iPad 5/5, iPhone 1/1 and tvOS 1/1. Header screenshot inspected on offline devices. Stress and sparse guide probes passed. iPhone and iPad passed testDragFavouriteOrderIntoGuide with Cancel, Done, listings, relaunch and full-list checks. Apple TV remote reorder passed.

## Changed This Session

- Code or behavior added: Independent local favourite order and drag validation by content type. Shared typed channel filter, independent category selections, Favourites and all-channel default handling, category-safe scroll/focus and guide windows. Apple TV remote access and compact Now/Next.
- Infrastructure or harness changes: Isolated XCUITest favourite drag and category flows, rail selectors, GuideProbe filter, screenshot evidence and Apple README. Browser guide smoke captured at /tmp/frq-filter-web.png.

## Broken Or Unverified

- Known defect: No known filter defect. Menu can open scrolled to selection on small screens. The iPhone UI test scrolls the native menu for All categories.
- Unverified path: Specific private portal coverage, physical TV remote and device testing. Earlier live source video access is intermittent. No live source was opened in UI tests.
- Risk for the next session: Keep the local Apple profile, AGENTS.md edits and saved provider untouched. GitHub login differs from guide.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 provider playback and listings reliability.
- Why it is next: Previous provider responses varied while fixture-based filtered programme lookups passed.
- What counts as passing: Match an affected channel to provider response times and verify its programme row, details, and player after switching categories.
- What must not change during that step: Keep the account-specific selections, manual order and favourites, original database ordinals and bounded windows.

## Commands

- Startup: pnpm run mac:watch
- Verification: ./init.sh, pnpm run check, xcodebuild test on the isolated Feed Trial iPad, iPhone Pro and Apple TV 4K. See session log.
- Focused debug command: FrequencyUITests/testDragFavouriteOrderIntoGuide or apple/.build/review/FilterGuideProbe apple/Fixture/UK.sqlite apple/.build/review/stress-50k.sqlite apple/.build/review/stress-100k.sqlite

## Session Log

- ./init.sh passed 73/73. FRQ-06 approved on Apple feature branch. GitHub login differs from guide. Preserve AGENTS.md and saved provider data.
- xcodebuild Frequency macOS Debug platform=macOS and Frequency tvOS generic simulator build passed for first shared Channels and Guide category control. Mac watcher paused during edits.
- pnpm run check passed 73/73 with lint and types. git diff --check -- apple/Frequency apple/UITests passed. Stopped previous node apple/Scripts/run-mac.mjs --watch for edits and will restore after validation.
- Chrome headless via pnpm run dev localhost:44100/?scope=watch&view=guide rendered Guide and Add channels with screenshot /tmp/frq-filter-web.png. xcrun swiftc GuideProbe and FilterGuideProbe on UK/50k/100k stores passed.
- xcodebuild test Frequency iOS -only-testing:testChannelAndGuideCategories passed 1/1 in isolated iPad (Frequency Feed Trial), /tmp/FrequencyFilterFirst.xcresult. Includes empty case, relaunch, row filtering, programme loading and Guide entry. git diff --check passed.
- xcodebuild test Frequency iOS /tmp/FrequencyFilterPhone.xcresult testChannelAndGuideCategories failed on iPhone: All categories not found after returning from Now/Next. Inspecting the fixture screenshot and accessibility tree.
- xcrun swiftc -O -parse-as-library and apple/.build/review/FilterGuideProbe apple/Fixture/UK.sqlite apple/.build/review/stress-50k.sqlite apple/.build/review/stress-100k.sqlite passed with filter cases. Both stress windows bounded to 248 records.
- xcodebuild test /tmp/FrequencyFilterPhone2.xcresult failed again on All categories. The iPhone menu held General in timeline after successful Now/Next → News → General. Inspecting picker accessibility while open.
- xcodebuild test Frequency tvOS testUKGuideRoundTrip passed on simulated Apple TV 4K, /tmp/FrequencyFilterRemote.xcresult. Compact picker menu was scrolled to the current category with All categories above the first visible entry. UI test now scrolls to the top.
- iPhone Compact retry failed: swiping on General moved the category menu but did not expose All categories in XCUI. iPad golden path passed. Reviewing scroll-container behavior and placing common choices at the top.
- pnpm run check passed on updated category controls and UI tests. git diff --check passed. Chrome smoke for web guide previously recorded. Phone and remote suites in progress.
- pnpm run mac:watch succeeded and restored Watch Mac. Rebuilt the local debug app with the shared selectors. One Frequency process running. pnpm run check 73 passed.
- xcodebuild test /tmp/FrequencyFilterRemoteMenu.xcresult failed expanded Apple TV testUKGuideRoundTrip while checking picker accessibility/focus. Inspecting remote actions.
- xcodebuild test testChannelAndGuideCategories (/tmp/FrequencyFilterPhoneMenu.xcresult) passed on iPhone. Scrolling the picker collection exposed All categories. Confirmed News and General in Now/Next, Timeline return and Favourites on relaunch.
- xcrun xcresulttool summary initial request raced concurrent attachment export, retry succeeded with passedTests 1 failedTests 0. /tmp/FrequencyFilterPhoneMenu.xcresult. tvOS UI hierarchy confirmed focus on native picker child inside guide.category. Updating the remote assertion.
- xcodebuild test Frequency tvOS testUKGuideRoundTrip passed on the simulated 4K remote with guide.category and timeline focus transitions, /tmp/FrequencyFilterRemoteFinal.xcresult. Verified iPhone and iPad fixture captures.
- xcodebuild test /tmp/FrequencyFilterTablet.xcresult passed 5/5 on isolated iPad: Channels and Guide picker, favourites, keyboard navigation, preview and Guide details/player round trip. Git diff --check passed for project changes.
- c949374 committed FRQ-06 Channels and Guide category menus, fixture tests and proof. New request: same Reorder interaction when Channels is filtered to Favourites, persistent across EPG and relaunch.
- Favourite drag: built and ran FilterGuideProbe successfully with explicit sparse custom ordering, duplicate/missing/new IDs and UK/50k/100k coverage. pnpm run check and git diff --check passed.
- xcodebuild test -scheme Frequency iOS testDragFavouriteOrderIntoGuide passed on trial iPad. Reorder draft scoped to stars, Cancel restores, Done preserves EPG order before/after restart. /tmp/FrequencyFilterFavDrag.xcresult.
- pnpm run mac:watch successfully built and relaunched the Mac app after the final focused favourites edits. Verified one running Mac Frequency debug copy; watch left active.
- xcodebuild test /tmp/FrequencyFilterFavesOrderCompact.xcresult failed iPhone drag test on horizontal position. Inspecting the failing step and layout. iPad drag and relaunch passed.
- xcodebuild test /tmp/FrequencyFilterFavOrderTV.xcresult failed testRemoteChannelReorder. The iPhone initial drag did not move; the second drag saved and relaunch worked. Inspecting the remote regression and using explicit drag handle coordinates on phone.
- xcodebuild test /tmp/FrequencyFilterFavHandlePad.xcresult passed the deliberate drag-handle flow with three favourites in different categories. Order was committed to the guide and restored after relaunch. Mac Watch restarted after the remote menu fix.
- xcodebuild test Frequency tvOS /tmp/FrequencyFilterFavRemote.xcresult exited zero for testRemoteChannelReorder and testUKGuideRoundTrip; selecting Reorder on the remote and EPG navigation passed.
- xcodebuild test /tmp/FrequencyFilterFavHandlePhone.xcresult returned 65. Checking the assertion and gesture evidence; isolated iPad and tvOS passed.
- git diff --check reported pre-existing AGENTS.md:2 trailing whitespace outside this feature. pnpm run mac:watch launched the revised build, pgrep -x Frequency returned one PID.
- git diff --check -- apple docs session-handoff.md passed.
- pnpm run check passed 73/73. xcrun swiftc -O -parse-as-library for FilterGuideProbe rebuilt successfully.
- xcodebuild test Frequency iOS /tmp/FrequencyFilterFavDropPad.xcresult passed testDragFavouriteOrderIntoGuide on iPad after type-based drag validation.
- apple/.build/review/FilterGuideProbe apple/Fixture/UK.sqlite apple/.build/review/stress-50k.sqlite apple/.build/review/stress-100k.sqlite passed. 297 channels, sparse ranks, guide ordinals and 248 maximum records.
- xcodebuild test Frequency iOS /tmp/FrequencyFilterFavDropPhone.xcresult passed testDragFavouriteOrderIntoGuide. The first move, Cancel, second move, Done, guide and relaunch passed.
- git diff --check -- apple docs feature_list.json frequency-progress.md session-handoff.md passed.
- xcodebuild test /tmp/FrequencyFilterFavouritesRepeat.xcresult passed the full iPhone favourite drag flow again on a fresh launch.
- 9e4195c committed per-source favourite ordering shared by Channels and Guide with simulator evidence. git diff --cached --check passed.
- git commit failed on sandbox .git/index.lock permission. Retrying documentation paths only with git access.
- pnpm run check > /tmp/frq-transport-check-end.log passed 73/73 on updated native sources.
- 7f9f76b committed feasibility notes and session records.
- xcodebuild test /tmp/FrequencyFilterLivePad3.xcresult failed on prior network policy build after waiting for the first moving range before pause.
- xcodebuild test /tmp/FrequencyFilterLiveRemote4.xcresult passed tvOS remote and Guide on latest sources. LivePad3 lost the controls at five seconds while waiting for a 10-second playlist refresh. LivePad5 checks range movement while paused.
- git diff --check -- apple docs passed.
- xcodebuild test /tmp/FrequencyFilterLivePhone4.xcresult failed awaiting live seeks while playing before the revised pause-first sequence.
- LivePhone4 also failed the original full-lineup order before playback. Use the same handle gesture as the favourite test, keeping both persistence assertions.
- xcodebuild test Frequency iOS /tmp/FrequencyFilterLivePad5.xcresult passed testXCProviderSignInAndGuide including the refreshed paused live range, rewind, Go Live, resume and Back. Phone retry uses the previously verified drag handle.
- git diff --check -- apple docs feature_list.json frequency-progress.md session-handoff.md passed. ps found one launched Mac debug app. Captured live controls screenshot in docs/screenshots/frq-06/ipad-full-screen-live.png.
- xcodebuild test /tmp/FrequencyFilterLivePhone5.xcresult exited 65. Checking UI test errors for compact fixture.
- LivePhone5 provider playback interactions completed. Remaining failure line 406 is a text field after reopening setup. Concurrent xcresult export failed with a database lock; retrying sequentially.
- LivePhone5 attachment full-screen-live inspected. iPhone completed finite and live playback. Immediate Source tap after Back did not present the sheet. Wait for the transition back to preview and the XC field before asserting.
- git diff --check -- apple docs session-handoff.md frequency-progress.md feature_list.json passed after updating assertions and evidence.
- xcodebuild test /tmp/FrequencyFilterLivePhone6.xcresult passed finite playback, seeking, paused live edge and setup after Back. Concurrent recorder work switched the shared checkout. Used an isolated FRQ-06 worktree for this commit and left the running Mac watcher on the shared files.
- git diff --cached --check passed in the isolated feature checkout.
- 4225ea9 committed full-screen controls, local HLS verification, UI tests and screenshot evidence.
- Pre-push ./init.sh passed on 2ecec41 in an isolated FRQ-06 checkout. Full-screen player sources match the shared Mac build. GitHub identity differs from the guide.
- pnpm run check passed in the isolated checkout immediately before the branch push.
- git diff --check passed. All 73 tests passed and local source configuration was excluded from the branch.
