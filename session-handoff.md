# Session Handoff

## Verified Now

- What is currently working: PR #22 incorporates the current main tooling and catalogue; Apple source is unchanged by the merge.
- What verification actually ran: `./init.sh` passed before and after the merge (73/73), including the merged candidate on Node 26.15.1.

## Changed This Session

- Code or behavior added: No new product behavior; resolved conflicts in the feature registry, progress log and handoff, retaining both histories.
- Infrastructure or harness changes: Merged main into the Apple PR branch without rewriting history. Working on the PR stack in isolated worktrees.

## Broken Or Unverified

- Known defect: No implementation defect observed in this merge resolution.
- Unverified path: Physical Apple device and live provider checks are unchanged; GitHub review findings will be handled on their owning branches.
- Risk for the next session: Preserve stacked PR bases and do not treat draft status as a failing check or merge the stack without authorization.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 Apple prototype review, then its dependent recorder, Channels and plan branches.
- Why it is next: #22 is the base of the native stack.
- What counts as passing: Every PR is conflict-free against its stated base, Quality is green and actionable review feedback has verification.
- What must not change during that step: Preserve user worktree edits, feature approvals and unrelated web behavior.

## Commands

- Startup: `./init.sh`
- Verification: `pnpm run check` via `./init.sh`; `git diff --cached --check`
- Focused debug command: `gh pr view 22 --json mergeable,mergeStateStatus,statusCheckRollup,reviews`

### Review log
- `./init.sh` exited 0; see `/tmp/frequency-pr-stack-init.log`.

- GitHub accepted reviewer request `gh pr edit 22 --add-reviewer codex`.
- PR #22 conflicts with main in the feature registry, progress, and handoff; no code conflicts in merge preview.

- Sent `@codex review` requests on #19, #23, #25 and #30; GitHub did not list the bot as a pending formal reviewer on #22 after `gh pr edit`.

- Resolved #22 merge conflicts by preserving both feature histories (FRQ-05 verified passing), both progress logs and this handoff.

- Merged #22 candidate `./init.sh` on v26.15.1 exited 0; see `/tmp/frequency-pr-stack-22-merged-init.log`.

- `27875ce` committed #22 main alignment.

- Pushed #22 at `27875ce`, requested fresh Codex review; merge previews found downstream docs conflicts on #19 and #23.

- Replied to #22 clock finding with the already-implemented #19 dependency and required landing order; started fixes for exported User-Agent.

- `XCProbe` against local HTTP fixture (including edited and cleared User-Agent exports) exited 0; `/tmp/frequency-stack-xcprobe.log`.

- `pnpm run check` for User-Agent fix exited 0 (73 checks on success).

- `ba4d1b2` committed the User-Agent export fix.

- Pushed #22 User-Agent fix, replied to both review threads and requested a rerun.

- Codex round two flagged silent-mode audio behavior and multiline short EPG. Audio behavior needs a product decision; implementing the description decoding fix.

- New short-EPG whitespace assertion on unpatched code exited 133 (expected failure at the new assertion); `/tmp/frequency-stack-epg-red.log`.

- Updated short-EPG whitespace regression in `XCProbe` exited 0; `/tmp/frequency-stack-epg-green.log`.

- `pnpm run check` passed 73/73 with XC whitespace fix.

- `0d8426e` committed the short-EPG fix.

- Third #22 Codex review flagged hardware input in Now/Next; checking whether this belongs to the already-planned keyboard audit or needs a standalone fix.

- Compact Now/Next keyboard XCTest exited 65; `/tmp/frequency-stack-compact.xcresult`.

- First compact test opened programme details, but used the wrong fixture label (`BBC Two` instead of `BBC Two HD`). Corrected the assertion and rerunning.

- Corrected compact Now/Next keyboard XCTest exited 0; `/tmp/frequency-stack-compact-retry.xcresult`.

- `pnpm run check` passed 73/73 after the Now/Next keyboard fix.

- `5403736` committed the compact Guide keyboard fix.

- Pushed the compact Now/Next fix, resolved its tested thread, and requested another review of #22.

- Fresh Codex review found an import path reusing stale in-session metadata. Checking the transfer state and adding coverage.

- Imported-header `XCProbe` passed authenticated fixture lineup resolution and other XC regressions.

- Imported-header `pnpm run check` passed 73/73.
