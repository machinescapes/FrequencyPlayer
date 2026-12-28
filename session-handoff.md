# Session Handoff

## Verified Now

- What is currently working: Integrated main cf7db3d into the native On Demand plan branch.
- What verification actually ran: ./init.sh passed 73/73 before integration.

## Changed This Session

- Code or behavior added: Planning only. FRQ-17 is not_started and the plan remains draft. Opened issue #43.
- Infrastructure or harness changes: Renamed the branch and plan to avoid the FRQ-16 KSPlayer collision. Preserved main's recording and Guide updates.

## Broken Or Unverified

- Known defect: None identified in this documentation change.
- Unverified path: XC provider catalogue, entitlement, playback and resume.
- Risk for the next session: KSPlayer PR #42 is still a draft. Home is not present on main.

## Next Best Step

- Highest-priority unfinished feature: FRQ-17 On Demand.
- Why it is next: Review the proposed movie and series flows before implementation.
- What counts as passing: Explicit plan approval and the verification matrix in docs/plans/frq-17-on-demand.md.
- What must not change during that step: Live TV, recorder controls, recordings and web playback.

## Commands

- Startup: ./init.sh
- Verification: pnpm run check
- Focused debug command: node apple/Scripts/xc-fixture.mjs once fixture coverage is extended.
- After integration ./init.sh passed 73/73, git diff --cached --check origin/main passed and all 15 feature IDs were unique.
- 40a10a2 integrated main and renumbered the plan. Draft PR #44 open for review against main.

- ./init.sh passed 73/73. FRQ-17 approved and in_progress. Integrating #42 locally while manual playback acceptance is pending.
