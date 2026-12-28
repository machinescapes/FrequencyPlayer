# Session Handoff

## Verified Now

- What is currently working: branch chore/frq-10-ts7-oxlint (worktree /Users/dan/workspaces/frequency-frq-08, stacked on feat/frq-08-dependency-upgrade). TypeScript 7.0.2 typechecks the repo; oxlint replaces ESLint; check 73/73; static build boots and renders all three scopes.
- What verification actually ran: pnpm run check (tsc 7, oxlint, 73/73); pnpm run build; negative controls for tsc 7 (TS2322) and oxlint (exit 1 with correctness=error); Chrome smoke against rebuilt dist on 127.0.0.1:44104 (listen 29 / watch 291 / guide 204, pageErrors []).

## Changed This Session

- Code or behavior added: typescript 6.0.3 -> 7.0.2; oxlint 1.95.0 added, eslint 10.15.0 + typescript-eslint 8.74.0 removed; .oxlintrc.json added; lint script -> `oxlint app server.ts scripts test`; three lint findings fixed (build.mjs Promise.all unwrap, two redundant spreads in test/tv-catalogue.test.js).
- Infrastructure or harness changes: docs/plans/frq-10-ts7-oxlint.md; AGENTS.md lint command; docs/framework-3-x-assessment.md TS 7 section rewritten as resolved.

## Broken Or Unverified

- Known defect: eslint.config.js is still tracked and now imports the removed typescript-eslint. Dead file; needs `git rm eslint.config.js`. The sandbox denied git rm / rm / mv three times.
- Unverified path: GitHub Actions on this branch; PR review by chatgpt-codex-connector; Pages deploy.
- Risk for the next session: Do not restore typescript-eslint expecting TS 7 support - typescript@7 root export is lib/version.cjs, API only under typescript/unstable/*. Keep categories.correctness=error in .oxlintrc.json, otherwise oxlint only warns and the lint gate stops failing CI.

## Next Best Step

- Highest-priority unfinished feature: frq-10 draft PR (base feat/frq-08-dependency-upgrade); run `git rm eslint.config.js`; merge; then set frq-10 passing.
- Why it is next: the branch is functionally complete and verified; only the dead config file and PR flow remain.
- What counts as passing: eslint.config.js gone, check 73/73, build green, review comments addressed.
- What must not change during that step: remix pinned 3.3.0; TS 7.0.2; oxlint correctness as error; no updateUrl/prefetch adoption.

## Commands

- Startup: ./init.sh; PORT=44102 pnpm run dev
- Verification: pnpm run check; pnpm run build; node --test test/*.test.js
- Focused debug command: node_modules/.bin/oxlint -c .oxlintrc.json <file>   # reproduce a lint finding in isolation

## Session Log

- 2026-11-27 startup: gh user mintsource OK; worktree /Users/dan/workspaces/frequency-frq-08 on feat/frq-08-dependency-upgrade from origin/main 258d482 (PR #14 already merged). Main checkout's uncommitted user AGENTS.md prefix left untouched.
- ./init.sh PASS on baseline: install, typecheck, lint, 73/73 tests (Node v24.21.0, pnpm 12.9.1).
- frq-08-dependency-upgrade added in_progress/approved (frq-06/07 ids taken by unpushed feat/frq-07-compact-browser worktree). Plan docs/plans/frq-08-dependency-upgrade.md.
- Step 1 tooling bump (eslint 10.15.0, typescript-eslint 8.74.0, @types/node 26.6.11, hls.js 1.7.4, fake-indexeddb 6.2.8, fast-xml-parser 5.12.1, typescript pinned ~6.0.3): pnpm install --frozen-lockfile OK; pnpm run check PASS exit 0, 73/73.
- Step 2 pnpm 12.9.1 -> 12.23.0: lockfile self block regenerated (lockfileVersion 9.0 unchanged), frozen install OK, allowBuilds esbuild still honoured; pnpm run check PASS 73/73.
- Step 3 remix 3.0.0 -> 3.3.0 (component 1.3.0, assets 1.0.3, fetch-router 1.0.1, spa 1.0.3): typecheck/lint clean with no source changes; pnpm run build PASS 73/73; dist/assets/app.js 160,208 -> 120,841 bytes (-24.6%, gzip 51,181 -> 40,402) vs identical source on 3.0.0. SPA guard still armed (probe bundle importing spaResponse contains the string).
- Blocker found: [::1]:44100 owned by another local node app (PID 23905, src/server.ts); dev verified on PORT=44102, static on 127.0.0.1:44101.
- Dev curl matrix: / 200, 27 modulepreloads, entry not double-preloaded; epg/freeview.json + epg/tv.json 200; all 28 offline-assets.json hrefs 200. /tv 500 = PRE-EXISTING: Node Response.redirect rejects relative URL (reproduced with plain node -e, no Remix). Dev only; prod uses tv.html. Not fixed on this branch.
- Browser (Playwright 1.66 + Chrome, /tmp/frq08-browser/golden.mjs): dev 12/12 PASS (BBC Radio 1 plays; BBC One video advanced 5.3s/136 frames; all/guide programme dialog; 255 aria attrs all "true"/"false"; blocked-stream Retry; mobile no overflow). Static 10/12: functional all PASS; 2 console-clean checks fail on upstream i.imgur.com logo 403s.
- PRE-EXISTING finding: "handle.update() infinite loop detected" on static origin. ~149 imgur logos 403 in one burst; each img on('error') calls update(), exceeding the 50-per-turn limit. Identical on 3.0.0 static build (19/39/43 vs 20/43/43 loop errors over 3 runs); 0 on dev/localhost. Detector unchanged between component 1.0.0 and 1.3.0 (threshold 50). Logged as follow-up.
- scripts/browser-tv-feeds.mjs PASS dev + static (pageErrors []); scripts/browser-tv-review.mjs PASS dev (pageErrors []). Harness screenshots not committed; golden screenshots docs/screenshots/frq-08-{dev,static}-*.png.
- Step 4 Node 26: .node-version (26) added; all three workflows use actions/setup-node node-version-file: .node-version; engines.node >=26.0.0; README/AGENTS/docs/sources.md version text (remix 3.3.0, Node 26+).
- Node 26 verification used official v26.13.1 tarball (SHASUMS256 OK) in /tmp, PATH-only (nvm untouched): clean pnpm install --frozen-lockfile, pnpm run check PASS 73/73 (no Experimental/Deprecation warnings), build PASS, sync-epg PASS (287 ch / 48,639 progs), dev server on Node 26 (remix/node-tsx loader) golden 12/12 PASS.
- Node 24.21.0 with engines >=26: pnpm prints "Unsupported engine" WARN, install and typecheck still succeed (engine-strict unset).
- Final ./init.sh PASS from clean node_modules (Node 24.21.0: engine WARN only), 73/73.
- Issue #15 created for frq-08; feature_list records github_issue 15.
- PR #16 opened for feat/frq-08-dependency-upgrade (Closes #15). Quality check PASS 29s and 21s; CI resolved .node-version to 26 and ran node v26.13.1. No merge requested.
- 2026-11-28 frq-10: TS 7 probe of typescript@7.0.2 exports confirmed root -> ./lib/version.cjs, API under ./unstable/*. Branched chore/frq-10-ts7-oxlint off feat/frq-08. typescript 7.0.2 + oxlint 1.95.0 installed; eslint/typescript-eslint removed. Found oxlint defaults warn-and-exit-0, so categories.correctness=error pinned. check 73/73, build 118.0kb, static smoke 29/291/204 no page errors.
- Blocked: `git rm eslint.config.js` denied by sandbox (also rm, mv). File left tracked; flagged for user.

- Integrated latest base. See frequency-progress.md for merged features.
- ./init.sh after merging main exited 0
- FRQ-10 passing. Removed obsolete ESLint config. pnpm run build passed.

- Integrated latest base. See frequency-progress.md for merged features.
- pnpm run build passed with #41 and FRQ-10.
