# Progress Log

## Current Verified State

- 2026-12-06: FRQ-06 replaces separate XC category and channel screens with one expandable checklist. iPhone and iPad simulators verified whole and partial group selection, individual channels, and the Enabled only filter. The iPhone fixture verified saved checkbox states after reopening. Reorder now opens directly in Channels. The iPhone drag and Apple TV remote pickup, movement and drop both passed and saved the order across relaunch. The guide follows the same order and its sparse SQLite window remains bounded. See `docs/screenshots/frq-06/ipad-xc-channel-checklist.png`.

- 2026-12-05: FRQ-06 adds editable XC channel selections, a saved custom order, category filtering, and password-free setup sharing. The linked-folder round-trip passed locally. iPhone and iPad simulator tests verified hardware arrows in Channels and Guide, and iPad verified first-tap preview, second-tap playback, and the right-side **Open full screen** action. Apple TV simulator tests and the Mac build passed. See `docs/screenshots/frq-06/ipad-channel-lineup-preview.png`. Live iCloud Drive propagation and playback on the user's XC feed remain open.

- 2026-12-05: FRQ-06 reached the UK design review gate on `codex/frq-06-apple-uk-design`. The native prototype runs on iOS, tvOS, and macOS with a frozen SQLite guide. The iPhone, iPad, and tvOS UI round-trips passed in Simulator. Mac guide was verified in the running app. The user approved the design. Native UK channel focus and first-tap preview, full-screen playback and return passed on iPhone, iPad and Apple TV simulators. XC sign-in is available, with provider XMLTV, short EPG on selected channels, and local Keychain persistence. A local mock provider verified HTTP sign-in, guide data, and playback. A per-account User-Agent works on the portal, guide, and HLS requests, and unexpected portal responses report the failed stage. The intended provider accepted XC sign-in but its full channel list reached the import size limit. The native app now lists provider categories first and loads only the selected group. Live trace confirmed the intended provider returned 462 categories in 35 KB and the selected group loaded 12 channels in 3.6 KB. That group had no EPG IDs, and its separate XMLTV response was 248 MB. Frequency now skips the full guide for groups without EPG IDs. Provider playback/guide coverage, built-in guide refresh, and physical-device checks remain open. See `docs/apple-uk-design-review.md` for evidence and the pending physical-device performance check.
- 2026-11-27: FRQ-08 on `feat/frq-08-dependency-upgrade`: remix 3.3.0, pnpm 12.23.0, current eslint/typescript-eslint/@types/node/hls.js/fast-xml-parser/fake-indexeddb; typescript held at ~6.0.3 (typescript-eslint peer ceiling). Node 26 via `.node-version` in all workflows, engines >=26.0.0. No source changes needed. Check 73/73 on Node 24 and 26; app.js -24.6%. Browser golden paths pass on dev and static; pre-existing logo update storm and dev /tv 500 documented in `docs/framework-3-x-assessment.md` and queued as frq-09. Not pushed.

- 2026-11-18: FRQ-05 implemented on `feat/frq-05-tv-feed-management` (issue #13): default IPTV-org UK, Add channels, multiple feed/entry controls, browser verification, grouped stream selection/fallback, custom XMLTV and broader UK EPG, IndexedDB/transfer/offline. Check/build pass with 70 tests. Development and static Chrome desktop/mobile suites pass with 36 screenshots; see `docs/tv-feed-browser-evidence.md`. Optional Free-TV live snapshot check reports upstream drift; default M3U matches upstream. Awaiting PR review/merge; no production deployment claimed.

- 2026-11-14: Local checkout includes merged PR #12 (5850d36) and subsequent catalogue refresh; older iptv-org notes below are historical. `./init.sh` passes: typecheck, lint, 50/50 tests. No browser or deployment verification this session. All tracked features remain passing; local main was behind origin/main by 2 commits at startup.

- 2026-10-24: `main` includes frq-01, frq-02 (PR #10) and frq-03 (direct push, `c88158f`), all live on frequency.wtf. Earlier today: `main` at `81de95b` (deploys to frequency.wtf root). `pnpm run check` passes: typecheck, lint and 48/48 tests.
- TV catalogue: `public/iptv.json` was generated locally on 2026-10-19. It has 145 GB channels: 73 `ok`, 31 `cors`, 41 `offline`. 13 are essentials, and only BBC News South Asia is `ok` among them. 22 channels have guide coverage.
- `iptv-sync.yml` hasn't run yet. It reached `main` on Tue 2026-10-20, after that week's Monday 04:17 UTC slot, so the first scheduled run is Mon 2026-10-26. It can be triggered early with `gh workflow run iptv-sync.yml`.
- Known catalogue gap: BBC Two, Three and Four, CBBC and CBeebies are missing because iptv-org only lists them as `http://` or DASH `.mpd`, and the sync accepts HTTPS HLS only.
- Pages deploys on schedule every 6 hours and is succeeding.

## Session Log

### Session 2026-10-24: agent harness adopted

- Brought the unscatteredweb session harness into this repo: `AGENTS.md` (canonical, agent-neutral), `CLAUDE.md` (imports it), `feature_list.json`, this log, `session-handoff.md`, `init.sh`, the `.agents/skills/developer-workflow` skill (symlinked into `.claude/skills`), the PR template, `.github/copilot-instructions.md` and the Codex environment.
- Seeded `frq-01-channel-order-control` and `frq-02-channel-config`. Both now have approved plans in `docs/plans/` (frq-02 first, since frq-01 depends on it).
- Brought `docs/iptv.md` up to date with what the sync really does (GB filter, guide join, health probe, US-runner geo caveat).
- Verification: `./init.sh` (`pnpm install` + `pnpm run check`).
- Standardised on pnpm: `packageManager: pnpm@12.9.1`, `package-lock.json` removed, CI workflows use `pnpm/action-setup` + `pnpm install --frozen-lockfile`, all docs and scripts updated.

### Session 2026-10-24 (cont.): frq-02 channel config

- `scripts/iptv-config.json` (pin/hide/add) applied by `applyConfig()` in `scripts/iptv-parse.mjs` before the health probe; `validateConfig()` rejects bad entries; unmatched ids warn.
- Verified: `pnpm run check` 56/56; `pnpm sync:iptv` then `--check` clean; browser (Chrome) hide + add + playback confirmed, screenshot `docs/screenshots/frq-02-config-added-playing.png`.
- `pnpm sync:iptv --check` compares live health probes, so it can fail on upstream drift rather than code changes.

### Session 2026-10-24 (cont.): frq-01 channel order

- `orderChannels()` tiers: listings → config `pin` → essentials → health → title; `fromWatch` carries `pin`/`essential`; unused favourites param dropped. Documented in `docs/iptv.md` "Channel order".
- Verified: `pnpm run check` 60/60; Chrome — Watch grid follows pin list then essentials; scopes have no duplicates; radio order identical to main. Screenshot `docs/screenshots/frq-01-watch-order.png`.

### Session 2026-10-24 (cont.): frq-03 YouTube-style TV player

- One shared `<video>` moves between three hosts in `entry.tsx`: inline (inside the selected card), mini (bottom bar thumbnail) and expanded (stage). An IntersectionObserver docks inline → mini when the card scrolls away and restores it on return. Phones (≤540 px) open a sticky 16:9 stage instead of inline.
- Overlay controls (`videoControls`) on the video: play/pause, LIVE, PiP, expand/collapse, full screen on the container (webkit fallback for iOS). Idle fade after 3 s; `f`/`k`/`Esc` shortcuts; double-tap for full screen.
- Verified: `pnpm run check` 60/60; Chrome desktop + phone emulation golden paths and edge cases (guide, listen scope, failed stream). Screenshots `docs/screenshots/frq-03-*.png`. Real iOS Safari not yet checked.

### Session 2026-10-24 (cont.): frq-04 Free-TV catalogue

- TV now comes from Free-TV/IPTV, one country at a time (`public/tv/<CC>.json`, 86 countries, 714 KB total). iptv-org removed. File order and logos are preserved; http/YouTube rows open in a new tab; geo-blocked rows are kept and labelled. A top-bar country picker shows the UK as "UK", and a VPN note is on every Watch page. `tv-sync.yml` runs weekly.
- Verified: `pnpm run check` 50/50, build, full sync, Chrome desktop and phone (screenshots `docs/screenshots/frq-04-*.png`). BBC inline playback is unverified from outside the UK.

### Session 2026-11-18: FRQ-05 feed management

- User approved the detailed plan and browser screenshot requirement. Issue #13; plan `docs/plans/frq-05-tv-feed-management.md` approved, feature in_progress.
- Added pure feed/group/guide logic, separate IndexedDB guide records, import/export/refresh controls, native browser XMLTV parsing, muted isolated verification and fallback player integration. Optional Free-TV UK defaults off; legacy favourites preserved/matched where unambiguous.
- Verified actual HLS fixture playback, definitive/inconclusive exclusions, cancellation, manual EPG/group mapping, feed switches/bulk/refresh/new/error, XML/GZ upload, remembered preference, transfer/reload/offline and mobile playback. Initial select-value and browser harness issues were fixed and suites repeated successfully.
- Existing optional Free-TV snapshots drift from live upstream; no unrelated country JSON changes. Actual upstream stream uptime and real iOS/gamepad hardware remain outside fixture evidence.

- PR #14 opened for issue #13: https://github.com/machinescapes/FrequencyPlayer/pull/14. Seven embedded screenshots plus complete 36-image report; Quality CI pending. Implementation commit 45f324d, handoff commit 75d3203.

- Quality CI passed on branch and PR runs 44466068797 / 44466079881; PR #14 is mergeable. All 36 screenshots committed; 7 embedded PR images verified. Feature awaits review/merge.

### PR #14 review fixes

- Both available threads are Codex findings (no Claude review thread present): migrated favourites resurrect after removal, and TV guides stay at startup snapshots. Both confirmed valid.
- Consume only unambiguous legacy favourite mappings and persist explicit removals, including delayed metadata; retain unmatched/ambiguous dormant legacy IDs.
- Refresh built-in/remote custom TV guides on six-hour/foreground/online paths, deduplicate concurrent built-in requests, retain cached failures/uploaded files, and refresh media metadata.
- Check/build 73/73; focused real-Chrome dev/static regressions pass with 12 added screenshots. Existing original 36 screenshots retained. Push/reply/resolve and CI confirmation next.

- Review-fix commit cdfe497 pushed. Quality CI passed (44473499414 / 44473506279). Both review threads replied with evidence and resolved: 4625042529 / 4625042538. PR #14 remains open for review/merge.

- PR #14 recheck: no new comments or Claude-authored review output; both previous Codex threads remain resolved with evidence-linked replies. ./init.sh passes 73/73 and head 524c032 Quality is green. No code changes needed.

### Session 2026-11-19: live feed header investigation

- User reports Sky Sports F1 plays in VLC but fails on the page. Current UK M3U contains 308 entries, 10 EXTVLCOPT user-agent and 5 referrer directives. Frequency currently discards these options.
- Live manifest GET: default or declared user-agent only returns 403; Referer https://stmify.com/ returns 200 valid HLS (also with frequency.wtf Origin); page-like frequency.wtf referrer returns 403. Referrer requirement confirmed for manifest, not full playback.
- Browser JS cannot forge an unrelated-site referrer; preserving metadata alone cannot fix this on static hosting. No playback implementation changes. ./init.sh passes typecheck/lint/73 tests; no new browser check.

### Session 2026-12-01: Copilot configuration question

- No implementation changes. ./init.sh passes typecheck/lint/73 tests. GitHub active account is danr-machinescapes rather than required mintsource; user warned. FRQ-05 remains approved/in_progress; prior referrer limitation and PR status require follow-up.

### Session 2026-12-02: production MCP endpoint question

- No application changes. ./init.sh passes typecheck/lint/73 tests. Sibling Unscattered docs/source specify local stdio MCP with UNSCATTERED_URL targeting hosted REST; production /mcp returns 404. GitHub account mismatch reported; no remote mutations.
- Follow-up: hosted Unscattered MCP implementation found in open PR #197; currently conflicting, not merged. Planned /mcp requires production OAuth configuration and enablement.

### Session 2026-12-05: XC API compatibility question

- No application changes. XC API portal/username/password login is not implemented; Add channels accepts HTTPS extended M3U URLs or local playlists. HTTP feed URLs are rejected; inline playback requires HTTPS HLS. Provider endpoint/CORS/playback not tested.
- ./init.sh passes typecheck/lint/73 tests. GitHub account matches danr-machinescapes. Existing FRQ-05 remains approved/in_progress; prior PR status not rechecked.

### 2026-12-25 — Feed readiness

- FRQ-05 PR #14 confirmed merged on 2026-11-19. Marked passing with prior browser and CI evidence.
- FRQ-06 remains active. Earlier sessions verified iPad provider category import, saved selections, reordering, fixture playback and guide queries. Preserve the older iPad cache after the prior fixture preference overwrite.
- ./init.sh passed 73/73. Mac and iPad builds passed with a playback logger isolation warning. XC sign-in visible on isolated Frequency Feed Trial iPad (/tmp/frequency-feed-start.png). Simulator window unavailable. Launched the Mac build for local setup. New feed format, guide, playback and relaunch check pending.

### 2026-12-26 — FRQ-06 Home

- Home opens first with searchable favourites, saved separately per account and UK list. Categories sort alphabetically with saved channel order inside each. Hold to confirm removal from Home.
- Mac Home build launched from apple/.build/Home/Build/Products/Debug/Frequency.app alongside the earlier trial window. The older instance declined quit. Mac and tvOS builds passed. iPad simulator passed Home, hardware keyboard and preview/full-screen tests (3/3). Screenshots in docs/screenshots/frq-06/ipad-home-categories.png and ipad-home-empty.png. pnpm run check passed 73/73.
- New provider playback and listings pending. Verify remote removal on Apple TV and physical-device interaction. Preserve the original iPad cache.

### 2026-12-26 — Mac launch actions and XC feed trial

- Run Mac (pnpm run mac) and Watch Mac (pnpm run mac:watch) built and launched the current checkout. The older FeedTrial required a separate TERM after declining normal quit. A Swift save subsequently replaced the debug process cleanly. Only one local Mac instance was running after the final standalone launch.
- A blank XC agent now sends Frequency/1.0 on the portal, guide and player. XCProbe verified default and custom values using a local source that enforces the headers on playlists and media too. AVPlayer advanced. Login and playback on the user's service need the account available in the app. The Mac probe reported no saved login. The iPad caches had no XC list. Preserve credentials in Keychain and protect the older simulator data.
- ./init.sh and pnpm run check 73/73 passed. iOS and tvOS simulator builds passed. Browser smoke screenshot /tmp/freq-ua-watch.png.

### 2026-12-26 — Provider-only Mac development setup

- A local, ignored apple/provider.local.json prefills the Mac Debug account form. It skips the bundled catalogue before login and on return to setup. Home, Channels and Guide use the saved XC list. The optional User-Agent defaults to Frequency/1.0. Account credentials stay in Keychain after saving channels. See apple/README.md.
- Verified debug file parsing, offline/fixture isolation, Git exclusion and local permissions. The current Mac app launched with pnpm run mac:watch. pnpm run check 73/73 passed, and iOS and tvOS simulator builds passed. No live sign-in, playback or coverage verification yet. The remaining step is password entry in the app and selection of the desired channels.

### 2026-12-26 — Live XC playback diagnosis

- Mac playback logs show failed HLS attempts and TS fallback. The source accepted account, channel and guide requests. One HLS playlist returned HTTP 200 with a linked request returning 777. Direct TS and another channel returned 403. At the time of the account check the provider reported an active account with zero of one connection in use.
- Later, muted AVPlayer playback advanced on the same test channel with both the saved override (equal to Frequency/1.0) and native AVPlayer default. Frequency’s ChannelPlayback also advanced on the first saved channel. A further sequential preview test observed 10 seconds of progress in 15 seconds and 10 seconds in 12 seconds after a channel switch. HLS only, no player errors during that pair.
- No User-Agent or account change. Playback failures were intermittent. Testing used the saved source on this Mac with temporary ignored probes and filtered status codes only. No live URLs or credentials recorded. ./init.sh passed 73/73. Physical-device playback and the user’s specific failing channels remain unverified.

### 2026-12-26 — Channels and Guide selections

- FRQ-06 is still in progress. Channels and Guide share All categories, Favourites and the source groups. Guide opens on available saved favourites, or all channels if no saved channels match the source. Filter changes use the saved channel order and original listing ordinals. Home and Channels keep independent filters. The category control remains present for single-category lineups.
- An isolated iPad passed five UI cases, covering filters, Home, keyboard, preview/full-screen and Guide navigation. A compact iPhone passed the filter flow including Now/Next. Apple TV passed remote navigation from the timeline to the picker and back and the programme detail/player round trip. Rebuilt and launched the Mac app with pnpm run mac:watch. See docs/apple-uk-design-review.md for screenshots.
- GuideProbe verified sparse programme matching and preserved ordinals, including single-category input. Window queries stayed at 248 listings or fewer for 50k and 100k records. ./init.sh and pnpm run check passed 73/73. Fixture tests did not use the live Mac account. Intended-provider category coverage and physical remotes remain to be checked.

### 2026-12-26 — Favourite order in the Apple guide

- FRQ-06 remains in progress. Channels → Category → Favourites → Reorder opens a draft for two or more favourites. Done saves a local order per source for Channels, Guide and the channels within each Home group. Cancel restores the previous order. Full provider order and programme IDs stay independent.
- iPhone and iPad simulator tests moved BBC Two before BBC One with BBC News third, cancelled and repeated the drag, saved, opened Guide, checked the listings and relaunched directly into Guide. All categories retained BBC One first. See docs/apple-uk-design-review.md for both screenshots. Apple TV simulator passed remote reorder and Guide navigation. Mac watch rebuilt and launched Frequency.
- pnpm run check passed 73/73. GuideProbe verified duplicate, new and missing IDs plus sparse listing queries at 50k and 100k records. Physical devices and live provider coverage remain unverified.

- Scheduled recording feasibility reviewed against Apple background limits. Mac helper proposed for authorised streams. ./init.sh passed 73/73 on retry. FRQ-06 transport edits pending review.

### 2026-12-26 — Apple full-screen playback

- FRQ-06 full-screen playback keeps the preview’s AVPlayer item. Play, Pause and Replay follow the player state. Ten-second skips use the seekable range containing the playhead. Go Live uses the live edge while behind. Back, the remote Play/Pause command and keyboard shortcuts are documented in apple/README.md.
- Local XCProbe verified the paused clock, movement in both directions and live resume in macOS AVPlayer. The iPhone and iPad UI tests passed finite playback, skip, pause, Go Live and Back. See docs/screenshots/frq-06/ipad-full-screen-live.png. Apple TV Simulator passed the remote preview and Guide flows. Native debug app relaunched with pnpm run mac:watch. pnpm run check passed 73/73. Chrome Guide screenshot at /tmp/frq-controls-web.png.
- Verification uses the local HTTP fixture. The intended provider’s actual live seekable ranges and physical remote behaviour still require verification.
- Pre-push verification of the full-screen controls on the FRQ-06 branch passed ./init.sh and pnpm run check with 73 tests. Playback implementation commit 4225ea9 and simulator evidence are present.

### Mac debug signing and Keychain

- FRQ-06 Mac launch tasks select an installed Apple Development certificate so builds share a designated signing requirement. `pnpm run mac` relaunched the workspace build. `codesign` verified two builds with different code hashes against the same requirement. `./init.sh` and `pnpm run check` passed 73/73.
- The first signed launch may ask for access to the existing Keychain item. Approval of that account and the next rebuild still need confirmation from the user. The shared recorder changes were kept outside the FRQ-06 commit.

- FRQ-06 publication: linked Apple prototype issue #20; `./init.sh` passed 73/73 in the signing worktree. Guide-clock PR #19 is tracked separately.

### FRQ-07 recorder draft review

- Isolated the existing recorder changes for issue #21. `./init.sh` passed 73/73; macOS, iOS Simulator and tvOS Simulator builds passed, and the Mac bundle contained its launch-agent plist. `RecorderProbe` with the local XC fixture verified durable scheduling, deduplication, overlap rejection, live capture, cancellation and media retrieval. Physical pairing, unattended capture and intended-provider playback remain unverified.

- Recorder backed up in draft PR #23, stacked on the Apple app draft PR #22. Guide clock remains separately reviewable in PR #19.

- Local pre-Channels iPad device build combines recorder PR #23 (`8af816b`) and guide-clock PR #19 (`305a8e2`) on Apple app PR #22. Existing PR branches are untouched.

- Started FRQ-11 on top of the integrated source used for the physical iPad build 2.

### FRQ-11 — Channels first pass

- Stacked the redesign on the exact source deployed as iPad build 2 (`90d58a7`). Channels now combines grouped Favourites and All channels, uses square tiles with artwork expanded above the name, and resumes arrow navigation from a touched or clicked channel. Existing ordering, guide-clock, and recorder behavior remain in the stack.
- `pnpm run check` passed 73/73; macOS build passed. iPhone grouping/default/footer and Apple TV remote preview/playback passed in simulators, and iPad mixed input passed with the simulator's Space fallback. See `docs/screenshots/frq-11/iphone-larger-channel-artwork.png` and `docs/screenshots/frq-11/apple-tv-larger-channel-artwork.png`. Physical Enter and remaining regression checks are open. The connected iPad is still on build 2.

### FRQ-11 — Autoplay and preview audio

- Moving through Channels with arrows or the Apple TV remote retunes the inline preview; a first touch/click also previews without opening full screen. Preview audio starts on, toggles without reloading, and remembers the setting on the device. Quick focus movement uses the same 320 ms delay to avoid opening intermediate streams. Guide preview remains muted, and full-screen audio is independent.
- `pnpm run check` passed 73/73. The local XC/HLS playback probe confirmed an advancing stream after retune, muting without replacing the active player item, and unmuted full-screen promotion from a muted preview. The macOS build passed. iPhone XCTest covered Down from a touched tile, keyboard and touch mute, persistence, and the full-screen round trip. iPad Simulator passed the same preview audio preference test. Apple TV Simulator covered remote preview, full-screen return, and focus/activation of the preview audio button. Screenshots: `docs/screenshots/frq-11/iphone-preview-audio-on.png` and `docs/screenshots/frq-11/apple-tv-preview-audio-focus.png` (offline UI fixture; playback verified separately).
- Live-provider preview on a physical device, physical keyboard Return, and visual readability from a TV viewing distance remain unverified. No device was updated for this change.

- Installed and launched Frequency 0.1 (build 3) on the connected 11-inch iPad Pro from redesign source `08a00dc`. Signed Debug build and signature verification passed; `devicectl` confirmed the installed build and launch. This was an in-place upgrade from build 2; live-provider playback and physical keyboard behavior were not exercised.

- Follow-up for FRQ-11 (issue #24): Guide and Channels now share the default-on preview audio setting and both expose the same speaker control. Full-screen sound stays independent. iPhone Simulator verified keyboard activation in Guide and the shared setting in both directions; Apple TV Simulator verified the Guide toggle with Right/Select plus the full-screen round trip. `pnpm run check` passed 73/73; macOS build passed. See `docs/screenshots/frq-11/iphone-guide-preview-audio.png`. The Guide parity change was not installed on the physical iPad.

- Published as draft PR #25, stacked on recorder PR #23.

- FRQ-11 Guide scrolling: a shared vertical scroll view keeps the channel names and programmes aligned, with horizontal scrolling confined to the programme grid. iPhone and iPad simulator checks covered vertical scrolling in both columns, ignored horizontal drags from the channel rail, horizontal timeline movement, and opening a channel after scrolling. iPhone Guide round trip confirmed a direct touch still opens the programme after scrolling and returning to Now. Apple TV Guide remote round trip and macOS build passed. Screenshot: `docs/screenshots/frq-11/iphone-guide-rail-scroll.png`. Physical build 3 unchanged.

### FRQ-12 — Native preview, accessibility and feed search plan

- Drafted `docs/plans/frq-12-apple-preview-navigation-search.md` on PR #25's `a85130f` baseline. It covers pop-out (#26), preview overlay controls (#27), keyboard and accessibility audit (#28), and active-feed search with favourites and Now/Next (#29).
- `./init.sh` passed typecheck, lint and 73/73 tests. No native behavior changed or was verified for FRQ-12. The plan awaits approval; #25 remains a draft and its physical-device checks are still open.
### 2026-12-26 — FRQ-06 guide clock

- Fixed stale native guide time and local sample replay. macOS Debug build, GuideProbe (Vancouver and Los Angeles) and pnpm run check (73 tests) passed. Verify a live provider boundary on device next.
### Session 2026-11-27: frq-08 dependency upgrade

- Upgraded in four green commits: tooling, pnpm, Remix 3.3.0, Node 26. No Remix upgrade guide exists for 3.x; package changelogs used.
- Verified Node 26 with an official v26.13.1 tarball on PATH only (nvm unchanged). Port 44100 is shared with another local app on [::1]; dev checks ran on PORT=44102.
- Assessment: `updateUrl`/`prefetch` would re-add the frame runtime (+18-20 KB gz) for no behaviour gain; recommended follow-ups are app-side fixes (frq-09).

### Apple stack — PR #22 main alignment

- Merged current `main` into the Apple prototype branch without changing native source. Resolved the registry/progress/handoff overlap without dropping the web upgrade or Apple records. `./init.sh` passed 73/73 on Node 26.15.1 for the merged candidate.

### Apple stack — PR #23 alignment

- Synchronized with its base `codex/frq-06-apple-uk-design`; the native source is unchanged by the merge. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #25 alignment

- Synchronized with its base `codex/frq-07-mac-recorder`; the native source is unchanged by the merge. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #30 alignment

- Synchronized with its base `codex/frq-11-apple-channels`; the native source is unchanged by the merge. `./init.sh` passed typecheck, lint and 73/73 tests.
- PR #23 review: RecorderProbe verified rollback detection across a resumed legacy manifest, discontinuity insertion, distinct local filenames, durable scheduling, cancellation and fixture media retrieval. `pnpm run check` passed 73/73.
- PR #22 review: `XCProbe` verified edited and cleared User-Agent round-trips while preserving channel selection and order; authenticated HLS and guide checks passed. Clock correction remains in #19, verified separately.

### Apple stack — PR #23 alignment
### Apple stack — PR #19 alignment

- Synchronized with its base `codex/frq-06-apple-uk-design`; the native source is unchanged by the merge. `./init.sh` passed typecheck, lint and 73/73 tests.
- PR #22 review: `XCProbe` verified edited and cleared User-Agent round-trips while preserving channel selection and order; authenticated HLS and guide checks passed. Clock correction remains in #19, verified separately.

### Apple stack — PR #19 alignment

- Synchronized with its base `codex/frq-06-apple-uk-design`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #25 alignment

- Synchronized with its base `codex/frq-07-mac-recorder`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #30 alignment

- Synchronized with its base `codex/frq-11-apple-channels`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.
- #22 second Codex round: short-EPG line-break/tab regression failed before the patch and passed afterward; retained rejection of other controls. Silent-mode playback override remains a product decision.

### Apple stack — PR #23 alignment
### Apple stack — PR #19 alignment

- Synchronized with its base `codex/frq-06-apple-uk-design`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #25 alignment

- Synchronized with its base `codex/frq-07-mac-recorder`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #30 alignment

- Synchronized with its base `codex/frq-11-apple-channels`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.
- #22 third review: compact Now/Next now handles Up/Down and keyboard activation. iPhone Simulator XCTest opened the expected BBC Two HD details; screenshot attached in `/tmp/frequency-stack-compact-retry.xcresult`. Broad keyboard audit remains #28.

### Apple stack — PR #23 alignment
### Apple stack — PR #19 alignment

- Synchronized with its base `codex/frq-06-apple-uk-design`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #25 alignment

- Synchronized with its base `codex/frq-07-mac-recorder`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #30 alignment

- Synchronized with its base `codex/frq-11-apple-channels`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.
- #22 review: imported/synced setup metadata updates the active category session before save. XCProbe verified password retention and successful authenticated resolution with the imported header rather than the stale one.

### Apple stack — PR #23 alignment

- Synchronized with its base `codex/frq-06-apple-uk-design`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #25 alignment

- Synchronized with its base `codex/frq-07-mac-recorder`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #30 alignment

- Synchronized with its base `codex/frq-11-apple-channels`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.
- RecorderProbe verified delayed first-playable-segment warnings and no warnings for acquisition during pre-roll. All existing recorder fixture checks also passed.
### Apple stack — PR #19 alignment

- Synchronized with its base `codex/frq-06-apple-uk-design`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #25 alignment

- Synchronized with its base `main`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### Apple stack — PR #30 alignment

- Synchronized with its base `main`; the merge carries only the already-tested review fixes where inherited. `./init.sh` passed typecheck, lint and 73/73 tests.

### FRQ-12 — In-picture preview controls (#27)

- User approved the native FRQ-12 plan. Started the stack from `6b7cb71` with shared speaker and full-screen buttons on the Channels and Guide picture. Preserved shared preview audio, full-screen behavior and Silent mode. Added stable control labels, focus rings and 44-point minimum targets on iOS. No resize work started.
- `./init.sh` and `pnpm run check` passed (73 tests); macOS Debug built. Two targeted tests each passed on iPhone, iPad and Apple TV simulators, covering shared speaker state, keyboard/remote use and full-screen round trips. Fixed fallback text overlapping the icons and reran all six tests. Evidence is in `docs/screenshots/frq-12/`. Hardware playback and the full accessibility audit remain open.

### FRQ-12 — Mac pop-out playback (#26)

- Added a Mac preview window to the stack above #31. It rehosts the active channel, does not retune when the user browses, closes with Escape or Command-W, and dismisses when opening full screen or changing provider. iPhone, iPad, and Apple TV retain full screen. The iOS Silent-mode policy is unchanged.
- `./init.sh` and `pnpm run check` passed (73/73). macOS arm64, iOS Simulator and tvOS Simulator built. `PopOutProbe` exercised repeated native windows, window-scoped Escape and Command-W, an advancing local HLS stream, and retained item/mute state. Mac XCTest did not start execution in this session; end-to-end UI and screenshot evidence are still pending.

### FRQ-07 — My Recordings (#34)

Mac and paired iOS devices share a recording library. The fixture verified the Mac loopback playlist and segment after stopping the agent. Debug builds passed for macOS, iOS and tvOS. Chrome rendered Watch, Listen, All and Guide with a saved schedule fallback. See docs/screenshots/frq-07/web.png. Web checks passed 73/73. Physical pairing remains unverified.

- PR #35 review fixes use SQLite WAL, busy timeouts, and a read-only library connection. RecorderProbe saved progress while a read transaction was held open. The library now receives native keyboard events. The iPhone and iPad simulator trials passed recording, cancellation, playback, pause and return to the library. See docs/screenshots/frq-07/iphone-playback.png.
- Codex re-review of 115af6a returned no findings. Both CI jobs passed. Final library screenshot in docs/screenshots/frq-07/ipad-library.png.

### FRQ-14 — Mac Guide recording proposal

- Draft based on #35. Confirmed the previous Mac debug product lacked My Recordings and launched the PR build with pnpm run mac. Mac Guide recording awaits approval.
- Expanded the draft to cover playback seeking, individual deletion and Select All. Existing files and jobs untouched.

### FRQ-14 — Mac recording, playback and deletion (#36)

- Approved and implemented on top of #35. macOS, iOS and tvOS builds passed. RecorderProbe verified Mac scheduling and cancellation, protected active jobs, partial deletion failures, restart recovery and seeking during pause and playback. The initial iPhone run exposed stale state after cancellation. After isolating row identities the full simulator test passed, including timeline, selection, confirmation and empty library. See docs/screenshots/frq-14/.
- Web checks passed 73/73. Chrome rendered Watch, Listen, All and Guide, with fallback schedules. Actual login item registration, physical pairing and real-provider capture are unverified.
- PR #37 fixed Guide focus tracking across Record, status and Cancel recording. The signed Mac app relaunched. iPhone test 143 passed selection, deselection, cancellation and confirmed deletion of a disposable recording. See docs/screenshots/frq-14/mac-settings.png (simulated off state) and recording-selection.png.
- FRQ-14 Mac deletion controls remain visible during helper negotiation. An older running helper omitted deletion support. After updating and restarting it idle, the signed app reported deletion enabled with one saved recording. No live media changed. Web checks 73/73 and iOS build passed.

### FRQ-15 — Automatic MP4 (#39)

- Added a Mac-only FFmpeg build, persisted finalisation queue, verified MP4 publication and cleanup, Finder, local file playback and authenticated ranged playback. Existing recordings remain HLS.
- Mac, iOS and tvOS Debug builds passed. RecorderProbe passed local and paired AVPlayer playback and seeks, active-job protection, restart and legacy playback. QuickTime opened the fixture. Chrome rendered Watch, Listen, All and Guide. See docs/screenshots/frq-15/web.png. Web checks passed 73/73.
- FRQ-15 signed helper, low-space retry, failed remux fallback and deletion while finalising passed. Isolated iPhone simulator test passed recording, partial MP4 status, playback, seeking and deletion. Evidence in docs/screenshots/frq-15/.
- PR #41 review fixed cancellation progress reconciliation. Codex re-review was clean on e77cd64. Signed Mac app and idle agent restarted on that build. Low available disk space can prevent new captures.

### FRQ-12 — Guide channel column (#28)

- Reproduced the wide-layout bug: channel clicks left the keyboard row behind and the preview sidebar took arrow keys. The rail now keeps focus, scrolls vertically with the schedule and updates the sidebar. Right enters the current programme on the same row. A compact sheet still owns its keys.
- `./init.sh` and `pnpm run check` passed 73/73. iPad Simulator failed before the fix, then passed `testGuideChannelColumnKeepsArrowFocus`, shared preview audio and linked scroll tests. Apple TV Simulator passed `testUKGuideRoundTrip`. Signed Mac build-for-testing passed. An isolated SwiftUI Mac harness invoked the actual BBC Two HD row action and posted AppKit Down/Up/Right events; it observed Channel 4, BBC Two HD and sidebar dismissal. Mac XCTest click automation is not claimed. See `docs/screenshots/frq-12/ipad-guide-channel-keyboard.png`.
- Relaunched the signed Mac build directly into Guide, verified foreground PID 3083. No iPad hardware deployment, feed changes or Silent-mode changes. The broader #28 audit is still open.

### FRQ-12 — #33 Codex follow-up (#28)

- #33 merged after #32 had already reached main. Integrated the missing channel keyboard changes and corrected the review finding: native Mac focus on close, full screen, speaker or pop-out releases the channel column. Clicking the channel column takes it back.
- `pnpm run check` passed (73/73); Mac build-for-testing and tvOS Simulator build passed. Two iPad simulator UI tests passed (channel arrows and shared speaker preference). In a temporary Mac fixture app, AppKit key-view traversal followed by Space toggled mute, Right/Left moved between the buttons, and Space on pop-out opened a separate preview without launching full screen. The automated focus test used NSWindow.selectNextKeyView because synthetic Tab did not advance in this session. Mac XCTest built but was not run. Physical keyboard testing and the broader #28 audit remain open.
- #40 wide iPad rail selection now clears stale preview focus. Generic iOS build and ./init.sh passed.
- #40 iPad Pro 11-inch Simulator testGuideChannelColumnKeepsArrowFocus passed activation, full-screen Back, Down/Up and Right. Simulator Return and Escape injection were unreliable. Verify physical keyboard separately.

### FRQ-16 — KSPlayer evaluation (#38)

- Approved, in progress. KSPlayer 2.3.4 decoded live fixture video (avc1/AAC, 320×184 at 30 fps). The Mac IPTVProbe passed cancellation, preview audio, view rehosting, pause/resume, paused segment rewind and Go Live. Standalone native XCProbe passed.
- Debug arm64 builds passed for Mac, generic iOS (iPhone/iPad) and generic tvOS with signing off. Disk limits required local release sources for KSPlayer 2.3.4 and FFmpegKit 6.1.5, including Git-verified device slices. Regenerated the remote XcodeGen project afterward. Clean remote resolution and signing remain unverified.
- ./init.sh and pnpm run check passed 73/73. Chrome Watch Channels and Guide screenshots at /tmp/ks14-channels.png and /tmp/ks14-guide.png.
- Pending physical-device comparison including BBC 1 FHD, software fallback, long playback and distribution review. Direct media playlists have segment-level live seeking. Keep AVPlayer available.
- Rechecked with the recording stack, Guide focus changes and TypeScript 7 migration. The local-source arm64 Mac, iOS and tvOS builds, IPTVProbe and pnpm run build all passed. The Mac build includes the separate MP4 helper. Remote XcodeGen specification restored.

### FRQ-17 — On Demand (#43)

- Approved for implementation on the #42 branch. Merge order remains #42 then #44.
- Implemented the native XC browser, selection, details, progress and KSPlayer on-demand mode on top of #42. Remote SwiftPM resolution succeeded. Mac, iOS Simulator and tvOS Simulator Debug builds passed. OnDemandProbe passed 5,000-title cache, category, account isolation, season, progress and error checks. IPTVProbe passed live playback and transport.
- iPhone and iPad simulator UI tests passed fixture playback, pause, Back, series, season selection and cross-library search. tvOS simulator category selection screen inspected. See docs/screenshots/frq-17/. Chrome Watch Channels and Guide smoke screenshots at /tmp/od17-channels.png and /tmp/od17-guide.png. pnpm run check passed 73/73. Physical provider and remote acceptance outstanding.
- Rechecked FRQ-17 on iPhone Simulator after fixing TV Shows-only startup and preserving incomplete episodes when another finishes. OnDemandProbe, the iPhone UI test and pnpm run check (73/73) passed.
- Build 44 (19fb689) installed on the physical iPad Pro. The user confirmed real provider catalogue access and playback. ./init.sh passed 73/73. Other physical devices and resume remain unverified.
- #44 review fix. A backward seek after completion clears the ended flag. Mac IPTVProbe played an episode to completion, rewound and verified incomplete progress after resuming. pnpm run check passed 73/73.
