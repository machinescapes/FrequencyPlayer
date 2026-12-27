# Session Handoff

## Verified Now

- What is currently working: Local device integration of the published recorder and guide-clock branches, both based on the Apple app draft.
- What verification actually ran: See session events below.

## Changed This Session

- Code or behavior added: None beyond combining the existing draft changes for a private test build.
- Infrastructure or harness changes: Isolated worktree and signed iPad build; no changes to the draft PR branches or Channels branch.

## Broken Or Unverified

- Known defect: Draft Apple app still has tracking-file conflicts with `main` before merge.
- Unverified path: Physical recorder pairing, unattended capture and playback on the intended provider.
- Risk for the next session: This integration commit is local-only and is not a new feature base.

## Next Best Step

- Highest-priority unfinished feature: FRQ-11 Channels in its dedicated clean worktree.
- Why it is next: The existing Apple work was published separately and a pre-change device build was requested.
- What counts as passing: Signed device installation before Channels; follow the approved Channels plan in its own worktree.
- What must not change during that step: Existing app identifier, saved data, and unrelated worktrees and PRs.

## Commands

- Startup: `./init.sh`
- Verification: `xcodebuild` device build, `codesign --verify`, `devicectl device install app`, `devicectl device info apps`.
- Focused debug command: `xcrun devicectl list devices`.

## Session events

- Combined PR #23 at `8af816b` and PR #19 at `305a8e2` in an isolated local worktree. Resolved only tracking-file conflicts. No Channels changes.
