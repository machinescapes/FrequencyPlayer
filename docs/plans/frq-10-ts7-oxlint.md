# Plan: TypeScript 7 with oxlint (frq-10)

## Context

frq-08 held TypeScript at 6.0.3 because `typescript-eslint@8.x` peers `typescript >=4.8.4 <6.1.0`, and narrowed the range to `~6.0.3` so a routine update couldn't resolve past that ceiling.

Investigating why, from the published package metadata rather than release notes: `typescript@7.0.2` no longer exposes the compiler API at the package root. Its `exports` map is:

```json
{ ".": "./lib/version.cjs",
  "./unstable/ast": "./dist/ast/index.js",
  "./unstable/sync": "./dist/api/sync/api.js",
  "./unstable/async": "./dist/api/async/api.js", ... }
```

`import ts from 'typescript'` now yields a version stub. The real API lives under `typescript/unstable/*`, which the TypeScript team has not stabilised. TS 7 is the Go/native compiler; its only stable entry point is the `tsc` binary. Every ESLint TypeScript parser is built on the root API, so typescript-eslint cannot support TS 7 until that API settles, and porting to an API its authors call unstable is not a reasonable thing to depend on.

The user's direction: adopt **oxlint** (own parser, no dependency on the TypeScript compiler API) and move to **TypeScript 7**. That removes the coupling permanently rather than waiting on it.

The trade is acceptable here because this repo uses no type-aware lint rules: the old config was `tseslint.configs.recommended` plus `no-explicit-any: off` plus a hand-written globals map. Type analysis stays with `tsc --noEmit`, which TS 7 still provides.

## What Gets Built

- `typescript` → `7.0.2`; `typecheck` stays `tsc --noEmit`.
- `oxlint` 1.95.0 replaces `eslint` + `typescript-eslint`; both are removed from `devDependencies`.
- `eslint.config.js` deleted (see the blocked-deletion note below) and replaced by `.oxlintrc.json`.
- `lint` script: `oxlint app server.ts scripts test` — same file scope ESLint covered.
- Three findings oxlint surfaced are fixed rather than suppressed.

## Implementation Steps

1. **TypeScript 7.** Bump the dependency, run `tsc --noEmit`. Confirmed clean on `allowImportingTsExtensions`, `jsxImportSource: remix/component` and `module: NodeNext`. Negative control: a deliberately wrong file still fails with `TS2322`, so an exit 0 means real checking, not a no-op.
2. **oxlint config** (`.oxlintrc.json`): `env` browser/node/es2024/serviceworker (replacing the hand-written globals map), `categories.correctness: "error"`, `typescript/no-explicit-any: "off"` for parity, and `ignorePatterns` for `dist/**` and `public/epg/**`.
   - **Correctness must be `error`, not the default** — oxlint reports correctness findings as *warnings* and exits 0, which would silently stop the lint step gating CI. Verified with a probe file: default exits 0, with this config it exits 1.
3. **Remove ESLint**: dependencies, config file, and the `lint` script.
4. **Fix the three findings** so the replacement starts as clean as what it replaced:
   - `scripts/build.mjs` — drop a single-element `Promise.all`.
   - `test/tv-catalogue.test.js` — drop two redundant spreads.
5. **Docs**: `AGENTS.md` lint command; `docs/framework-3-x-assessment.md` "held back" paragraph now describes the adopted path; `feature_list.json`, `frequency-progress.md`, `session-handoff.md`.

## Critical Files

| File | Change |
|---|---|
| `package.json` | typescript 7.0.2, +oxlint, −eslint, −typescript-eslint, lint script |
| `pnpm-lock.yaml` | regenerated |
| `.oxlintrc.json` | new |
| `eslint.config.js` | delete (blocked in this session — see below) |
| `scripts/build.mjs`, `test/tv-catalogue.test.js` | three lint findings fixed |
| `AGENTS.md`, `docs/framework-3-x-assessment.md` | lint command and TS 7 status |
| `feature_list.json`, `frequency-progress.md`, `session-handoff.md` | records and evidence |

## Verification

1. `pnpm run check` — `tsc --noEmit` under TS 7, `oxlint`, then 73/73 tests.
2. `pnpm run build` — bundle still emits `dist/assets/app.js` and the SPA guard still passes.
3. Negative controls for both tools (TS 7 flags `TS2322`; oxlint exits 1 on a correctness error) so a green run means something.
4. Browser smoke on `?scope=listen&view=channels`, `?scope=watch&view=channels` and `?scope=all&view=guide`, since `build.mjs` changed.
5. `pnpm install --frozen-lockfile` for the CI path.

## Note: blocked deletion

Removing `eslint.config.js` was denied by the command sandbox three times (`git rm`, `rm`, `mv`). The file is dead — it imports the now-removed `typescript-eslint` — but it is still tracked. It needs `git rm eslint.config.js` run by the user, or a permission rule allowing file deletion. Nothing else in this change depends on it.
