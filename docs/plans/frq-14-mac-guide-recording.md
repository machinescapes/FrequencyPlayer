# Record from Mac Guide and simplify the recorder UI

## Context
The My Recordings branch adds Mac playback. Scheduling still requires a paired iOS device. The existing Mac settings sheet mixes essential controls with pairing and destructive actions.

## What Gets Built
- Keep My Recordings visibly labelled beside Guide on Mac, including an empty library. Add a Window menu shortcut for direct access.
- Add Record and Record from now in Mac Guide programme details. Enable the recorder from the same flow, retain the selection and ask for confirmation. No phone required.
- Show status, timing and padding in a concise confirmation. On success show scheduled or recording state and links to the library and cancellation.
- Replace the centred settings stack with a left-aligned native form. Separate recorder status and storage, optional pairing, and confirmed destructive actions. Show QR codes only on demand.
- Use clearly labelled Play and Cancel controls, with title, station, time and status in each library row. Preserve partial playback and indicate incomplete recordings.

## Recorded playback and library management
- On Mac and paired iPhone/iPad, show elapsed time, a draggable seek bar and total duration above the existing ten-second skips, play/pause and replay. Click or tap to jump, preview the time while dragging and seek on release. Keep controls visible during interaction. Preserve paused or playing state and support keyboard and accessibility adjustments. Use actual recorded duration, including partial captures. Disable seeking until a valid range is available. Leave live playback unchanged.
- Give each saved recording a Delete action. Select mode adds checkboxes, selected count, Select All, Deselect All, Delete Selected and Cancel. Select All snapshots the currently listed saved recordings, including partial clips. Exclude scheduled jobs, active captures and history without media. Refresh must never add newly arrived items to the selection.
- Confirm with the title or count and explain that deletion removes files from the Mac for all paired devices. Default to Cancel. Disable deletion when the recorder service is unavailable. Preserve offline Mac playback.

## Implementation Steps
1. Share Guide recording actions across iOS and Mac. Route Mac schedule and cancel through the registered helper using the existing local credentials. Keep the helper as the only writer. Preserve overlap checks, two-minute margins and durable acknowledgement.
2. Handle disabled, awaiting approval, connecting, unsupported, conflicting and failed states with actionable feedback. Retain independent local browsing and playback when the helper is off.
3. Refine navigation, library rows and settings. Preserve native keyboard focus, accessibility, iOS pairing and tvOS behaviour.

4. Add a recording-only timeline to ChannelPlayback.swift and share the player controls across Mac and iOS.
5. Extend RecorderLink.swift and RecorderService.swift with an authenticated delete request for explicit recording IDs. Advertise support in the list response so older helpers keep playback and hide deletion. Resolve paths from stored jobs only. Recheck eligibility on the helper, including captures still finishing cancellation. Stage media outside the playback path, remove the SQLite entry and in-memory job, and clean up staged files. Restore on transaction failure and reconcile interrupted work on restart. Return per-item failures and refresh the library. Keep failed items selected for retry. If another device removes the playing item, show an unavailable message and a route back.

## Critical Files
- FrequencyApp.swift for navigation and Guide actions.
- RecordingsView.swift for recorder commands, status and library rows.
- RecorderSettings.swift for setup and device controls.

## Verification
Run ./init.sh, pnpm run check, browser smoke and Apple builds. Use isolated fixtures for future and current Mac scheduling without a phone, overlap, cancellation, offline library, partial playback and restart. Verify keyboard activation and narrow windows, capture screenshots, rerun iOS trial and launch the signed Mac app. Do not change existing recordings or pairing during tests.

Verify seeking while paused and playing, partial clips, end-of-file and replay. Exercise individual delete, Select All, deselection, confirmation cancellation, offline and older helpers, selection during refresh, active-job protection, partial failure, restart recovery and paired-device refresh. Use disposable fixtures only.
