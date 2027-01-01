# Plan: Rework Apple layouts for screen size and input method (FRQ-20)

Status: draft — implementation requires explicit approval.

## Context

User feedback: “the UX needs reexamining here for screen size.”

Review the native Apple experience across phone, tablet, resizable Mac windows and television. Width alone does not capture viewing distance or input method. Existing layout choices include compact Guide thresholds and fixed preview dimensions; inspect current #42 On Demand layout too.

## What Gets Built

- A screen and input matrix with approved compact, medium and television compositions.
- Adaptive navigation, content density and preview/detail placement for the affected screens.
- Preserved selection, scroll position and playback while resizing or changing orientation.

## Implementation Steps

1. Audit Home, Channels, Guide, On Demand, details and Recordings at 390-point phone portrait/landscape, tablet full/split widths, supported Mac minimum/wide windows and tvOS. Record actual available content size and inaccessible controls.
2. Sketch compact stacked content, medium split content and television compositions. Define when previews become sheets or full screen, how toolbars wrap, and how title grids choose columns. Obtain design approval before implementation.
3. Centralise the agreed layout decisions where useful in Theme and apply by available size plus platform/input needs. Share typography choices with the Apple TV issue without duplicating its implementation.
4. Preserve view identity, source/category selection, focus, scroll anchor and player session through resize/orientation changes. Keep controls reachable with touch, keyboard and remote.
5. Cover long text, accessibility text settings, empty/error states and narrow split views. Document the supported layout matrix with screenshots.

## Critical Files

Paths below are relative to apple/Frequency unless prefixed with apple/.

| File | Proposed change |
| --- | --- |
| Theme.swift, FrequencyApp.swift | Layout decisions, shell and preview placement |
| GuideView.swift | Compact and wide guide composition |
| OnDemandView.swift, OnDemandDetails.swift | Adaptive shelves, grids and details after #42 |
| RecordingsView.swift, apple/UITests/FrequencyUITests.swift | Library and size-change regressions |

## Verification

Every primary action is reachable at each supported size without accidental horizontal overflow or overlap. Resize/rotation retains selection and playback. Verify golden path and empty/error edge cases on phone, tablet, Mac and tvOS, with before/after screenshots and physical input checks.

Run `./init.sh` and `pnpm run check`; build affected Apple targets and run focused native fixtures/UI tests. Record native screenshots under `docs/screenshots/frq-20/`. Run browser smoke on Watch Channels and Guide plus Listen/All, with an edge case and screenshot, to satisfy the repository regression checklist. Update feature evidence and Apple documentation before claiming completion.

## Dependencies and approval

FRQ-16 and FRQ-17 are reserved by #42 and #43/#44 even though absent from main's feature list. On-demand source references are on `feat/frq-16-apple-ksplayer`; recheck its integration before implementation. Existing provider credentials and the original recorder workspace must remain untouched. This issue records a draft, not implementation approval.
