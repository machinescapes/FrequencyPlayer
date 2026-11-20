# Session Handoff

## Verified Now

- What is currently working: Existing approved FRQ-05 implementation remains on feat/frq-05-tv-feed-management; PR #14 awaiting review/merge. GitHub identity mintsource confirmed.
- What verification actually ran: ./init.sh PASS (install, typecheck, lint, 73/73 tests). Downloaded current IPTV-org UK playlist and compared Sky Sports F1 HTTP manifest requests with different headers.

## Changed This Session

- Code or behavior added: None; investigation only. Recorded header compatibility finding in progress/feature records.
- Infrastructure or harness changes: None.

## Broken Or Unverified

- Known defect: parseM3u discards http-user-agent/http-referrer attributes and ignores EXTVLCOPT. Live feed has 308 entries, 10 user-agent directives and 5 referrer directives. Sky Sports F1 requires Referer https://stmify.com/ in tested requests.
- Unverified path: Full live playback, variant playlists and segments were not tested; no new browser check. Previous fixture/browser evidence remains valid for its documented scope.
- Risk for the next session: A normal page cannot forge an unrelated-site referrer; parsing metadata alone cannot resolve this on static GitHub Pages. Preserve user-owned AGENTS.md changes and existing resolved review fixes.

## Next Best Step

- Highest-priority unfinished feature: frq-05-tv-feed-management, approved/in_progress; PR #14.
- Why it is next: User reports VLC/page compatibility differences; concrete header-dependent stream confirmed.
- What counts as passing: Agree appropriate compatibility handling (metadata and clear external-player guidance, browser-compatible alternate source, or separately planned relay architecture), then verify affected UI and actual playback as applicable.
- What must not change during that step: Do not promise arbitrary headers can be supplied from page JS; do not mark upstream access denial as a dead stream; no merge/deployment requested.

## Commands

- Startup: ./init.sh; pnpm run dev.
- Verification: ./init.sh; Python urllib.request GET of live UK feed and Sky Sports F1 manifest.
- Focused debug command: rg -n 'EXTVLCOPT|http-user-agent|http-referrer' public/tv/default.m3u

## Session Log

- ./init.sh PASS: install, typecheck, lint, 73/73 tests.
- Live Sky Sports F1 https://cdn.stmify.com/out/v1/SKY_SPORTS_F1/index.m3u8: no declared headers 403; declared UA only 403; declared UA + stmify Referer 200 valid HLS, ACAO:*; page-like frequency.wtf Origin/Referer 403.
- Follow-up: stmify Referer alone 200; stmify Referer plus frequency.wtf Origin 200. Referrer is sufficient for manifest access in this environment; full playback unverified.
- Commit 7d860af recorded investigation and verification; no source changes, push, merge or deployment.
