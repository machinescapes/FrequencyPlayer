# Plan: Save an on-demand movie for later playback (FRQ-18)

Status: draft — implementation requires explicit approval.

## Context

User feedback: “record on the on-demand movie?”

Clarify whether “record” means saving a provider on-demand movie or capturing a movie airing live. This draft proposes saving a finite on-demand movie through the existing Mac recorder; that interpretation and target devices still need confirmation. Live scheduling already has #21 and #36. On-demand browsing is #43 / #44, merged into the open #42 branch, not main.

## What Gets Built

- A movie detail action to save to the Mac, with destination, progress, cancellation and useful errors.
- Completed movies in the existing saved library, with playback, seeking and deletion.
- An explicit supported-format decision after a local fixture spike; no promise that every provider format works.

## Implementation Steps

1. Confirm movie saving versus live recording, Mac storage versus device downloads, and whether Apple TV initiation is needed. Keep series/bulk downloads out of this first increment.
2. After #42 integration, inspect OnDemandDetails, OnDemandProvider and the recorder protocol. Prove finite-file and finite-HLS acquisition with owned fixture media; choose supported formats before changing the UI. Reject unsupported protected sources without bypassing protection.
3. Add a distinct durable movie-save job with account/title identity and duplicate protection. Reuse authenticated pairing, storage checks and library ownership. Do not reuse live wall-clock scheduling for finite assets.
4. Add the approved action and states to movie details. Reuse existing cancellation, finalisation and playback where compatible; avoid exposing source credentials in logs or stored display metadata.
5. Verify interruption, restart, expired source, insufficient storage, cancellation and deletion. Document exact support and host availability requirements.

## Critical Files

Paths below are relative to apple/Frequency unless prefixed with apple/.

| File | Proposed change |
| --- | --- |
| OnDemandDetails.swift, OnDemandProvider.swift | Movie action and source resolution |
| RecorderService.swift, RecorderCapture.swift, RecordingMP4.swift | Durable finite save and publication |
| RecorderLink.swift, RecordingsView.swift, RecordingPlayer.swift | Status and saved playback |
| apple/Scripts/RecorderProbe.swift, apple/Scripts/xc-fixture.mjs | Finite media and failure fixtures |

## Verification

Owned finite movie fixture saves completely, survives relaunch, plays and seeks from the existing library, and deletes cleanly. Cancellation never publishes a complete item. Validate Mac and paired iOS; Apple TV only if approved. Physical provider format support remains a separate check.

Run `./init.sh` and `pnpm run check`; build affected Apple targets and run focused native fixtures/UI tests. Record native screenshots under `docs/screenshots/frq-18/`. Run browser smoke on Watch Channels and Guide plus Listen/All, with an edge case and screenshot, to satisfy the repository regression checklist. Update feature evidence and Apple documentation before claiming completion.

## Dependencies and approval

FRQ-16 and FRQ-17 are reserved by #42 and #43/#44 even though absent from main's feature list. On-demand source references are on `feat/frq-16-apple-ksplayer`; recheck its integration before implementation. Existing provider credentials and the original recorder workspace must remain untouched. This issue records a draft, not implementation approval.
