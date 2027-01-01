# Plan: Reduce oversized Apple TV titles and balance screen density (FRQ-19)

Status: draft — implementation requires explicit approval.

## Context

User feedback: “The ui on the Apple TV. Title fonts too large etc”

The user reports oversized titles on Apple TV. Audit Home, Channels, Guide, On Demand details/shelves and Recordings rather than shrinking every shared font. Physical TV viewing-distance readability must remain intact.

## What Gets Built

- A documented tvOS type hierarchy for page titles, section headings, cards and metadata.
- Balanced title wrapping, spacing and focus treatment, reviewed in before/after screenshots.
- Accessible controls and readable metadata at normal television viewing distance.

## Implementation Steps

1. Capture current tvOS screens with long and short titles at 1080p and 4K output settings; record logical viewport and display scaling. Include focused cards, empty and error states.
2. Inventory semantic and explicit font choices in Theme, FrequencyApp, GuideView and the On Demand views on #42. Draft a tvOS-specific hierarchy and obtain visual approval before rollout.
3. Apply approved type and spacing consistently. Allow intentional wrapping/truncation without clipping controls, shrinking all platforms or removing full-title access in details.
4. Check focus enlargement, safe-area margins, remote reachability and contrast. Coordinate sizing tokens with the responsive-layout issue; keep navigation timing changes separate.
5. Save screenshots and document the approved hierarchy and any hardware-only limits.

## Critical Files

Paths below are relative to apple/Frequency unless prefixed with apple/.

| File | Proposed change |
| --- | --- |
| Theme.swift | tvOS type and spacing choices |
| FrequencyApp.swift, GuideView.swift, RecordingsView.swift | Existing screen typography |
| OnDemandView.swift, OnDemandDetails.swift | Movie and series typography after #42 |
| apple/UITests/FrequencyUITests.swift | Focus and long-title coverage |

## Verification

No title/control overlap or clipping on tested layouts; focused items remain visible. Long titles are readable in details. Compare screenshots at both TV output settings and verify on a physical Apple TV at viewing distance; simulator screenshots alone cannot establish readability.

Run `./init.sh` and `pnpm run check`; build affected Apple targets and run focused native fixtures/UI tests. Record native screenshots under `docs/screenshots/frq-19/`. Run browser smoke on Watch Channels and Guide plus Listen/All, with an edge case and screenshot, to satisfy the repository regression checklist. Update feature evidence and Apple documentation before claiming completion.

## Dependencies and approval

FRQ-16 and FRQ-17 are reserved by #42 and #43/#44 even though absent from main's feature list. On-demand source references are on `feat/frq-16-apple-ksplayer`; recheck its integration before implementation. Existing provider credentials and the original recorder workspace must remain untouched. This issue records a draft, not implementation approval.
