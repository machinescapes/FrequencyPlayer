# Session Handoff

## Verified Now

- What is currently working: PR #25 is open and draft at `a85130f`, with passing Quality checks and previously verified native preview audio and Guide scrolling. No implementation changed here.
- What verification actually ran: `./init.sh` and `pnpm run check` passed typecheck, lint and 73/73 tests; `git diff --check` and the feature registry draft-state assertion passed.

## Changed This Session

- Code or behavior added: None. FRQ-12 draft covers pop-out, preview icons, keyboard/accessibility and full active-feed channel search; issues #26–#29 track implementation.
- Infrastructure or harness changes: Isolated documentation worktree based on PR #25; the existing recorder checkout was left untouched. No harness changes.

## Broken Or Unverified

- Known defect: User reports inconsistent keyboard navigation; the plan schedules a full audit before changing input routing.
- Unverified path: FRQ-12 behavior is not implemented. PR #25 still needs physical keyboard Return, live audio, Mac gestures and TV viewing-distance checks.
- Risk for the next session: PR #25 is stacked on #23/#22; recheck the merge base and preserve existing Guide scrolling, shared preview preference and single-stream behavior. System PiP keyboard behavior is platform-controlled.

## Next Best Step

- Highest-priority unfinished feature: Finish FRQ-11 hardware review on the existing implementation branch; review FRQ-12's draft plan separately.
- Why it is next: FRQ-12 depends on FRQ-11 and must not enter implementation until the user approves the plan.
- What counts as passing: Record FRQ-11 on-device review, then satisfy FRQ-12's per-platform audit, keyboard, playback and search verification after approval.
- What must not change during that step: Existing web PWA, source and favourite data, Guide clock/scrolling and full-screen playback behavior.

## Commands

- Startup: `./init.sh`
- Verification: `pnpm run check`; `git diff --check`
- Focused debug command: `gh pr view 25 --json state,isDraft,headRefOid,baseRefName,statusCheckRollup`

### Session log
- `./init.sh` exited 0; see `/tmp/frequency-frq12-init.log`.

- Created implementation tracking issues #26, #27, #28 and #29.

- FRQ-12 registered as `not_started` with `plan_status: draft`; four implementation issues are open.

- `pnpm run check` exited 0; see `/tmp/frequency-frq12-check.log`.

- `ea71ef1` committed the FRQ-12 draft plan, registry and planning handoff.

- Opened docs-only draft PR #30, stacked on PR #25; the four implementation issues remain open.

- PR #30 synchronized with `codex/frq-11-apple-channels`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-30-init.log`.

- PR #30 synchronized with `codex/frq-11-apple-channels`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-30-init.log`.

- PR #30 synchronized with `codex/frq-11-apple-channels`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-30-init.log`.

- PR #30 synchronized with `codex/frq-11-apple-channels`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-30-init.log`.

- PR #30 synchronized with `codex/frq-11-apple-channels`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-30-init.log`.

- PR #30 synchronized with `main`; preserved the branch feature records and both progress histories.

- `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-stack-30-init.log`.
