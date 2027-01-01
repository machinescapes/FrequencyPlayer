# Plan: Fix sluggish vertical arrow-key and remote navigation (FRQ-21)

Status: draft — implementation requires explicit approval.

## Context

User feedback: “The movement up and down the screen with the keypad arrows is very slow and sluggish.”

The user reports sluggish Up/Down movement. Exact screen, hardware and input device are not yet identified; investigate Apple TV remote and Mac/iPad hardware arrows across Home, Channels, Guide and On Demand. Prior #28 fixes cover focus ownership, but do not prove repeat-input performance. GuideView has a 260 ms initial-focus delay; it is not evidence of a per-key delay.

## What Gets Built

- A repeatable input-latency baseline and identified bottleneck on affected screens.
- Immediate selection/focus feedback with predictable held-key traversal and no queued movement after release.
- Regression coverage for focus ownership, viewport movement and large catalogues.

## Implementation Steps

1. Record device/OS, screen, catalogue size and discrete versus held input. Use small and large deterministic fixtures, with preview off and playing. Compare remote directional presses with hardware keyboard events.
2. Instrument input receipt, selection mutation, scroll request and visible focus update. Profile main-thread work, view invalidation, artwork/loading, guide queries and repeated playback starts. Separate operating-system initial repeat delay from app processing.
3. Fix only demonstrated bottlenecks: keep focus updates immediate, cancel stale detail work, avoid serial animations or per-key catalogue scans where measured, and preserve native focus ownership. Do not globally speed animations or remove unrelated initial focus setup without evidence.
4. Add targeted navigation regressions for sustained Up/Down, reversal, first/last item, category boundaries, text-field editing, sidebar controls and returning from playback. Ensure release stops movement and each discrete press moves exactly once.
5. Compare before/after traces on the same hardware. Proposed target: p95 app input-to-visible-selection under 100 ms on the agreed fixture; no accumulated navigation after key release. Confirm this budget on physical hardware and report event-to-state separately from rendering latency.

## Critical Files

Paths below are relative to apple/Frequency unless prefixed with apple/.

| File | Proposed change |
| --- | --- |
| HardwareKeyboard.swift | iOS/AppKit input routing and repeat behavior |
| FrequencyApp.swift, GuideView.swift | Selection, focus, scrolling and detail work |
| OnDemandView.swift, OnDemandDetails.swift | Grid/shelf focus after #42 |
| GuideStore.swift, apple/UITests/FrequencyUITests.swift | Measured query costs and navigation regressions |

## Verification

Report baseline and final latency, catalogue size, hardware and measurement method. Verify single press, held input and reversal, playing-preview load, large lists and focus return. Simulator timing is supporting evidence only; physical remote/keyboard results are required for the performance claim.

Run `./init.sh` and `pnpm run check`; build affected Apple targets and run focused native fixtures/UI tests. Record native screenshots under `docs/screenshots/frq-21/`. Run browser smoke on Watch Channels and Guide plus Listen/All, with an edge case and screenshot, to satisfy the repository regression checklist. Update feature evidence and Apple documentation before claiming completion.

## Dependencies and approval

FRQ-16 and FRQ-17 are reserved by #42 and #43/#44 even though absent from main's feature list. On-demand source references are on `feat/frq-16-apple-ksplayer`; recheck its integration before implementation. Existing provider credentials and the original recorder workspace must remain untouched. This issue records a draft, not implementation approval.
