# Record from Mac Guide and simplify the recorder UI

## Context
The My Recordings branch adds Mac playback. Scheduling still requires a paired iOS device. The existing Mac settings sheet mixes essential controls with pairing and destructive actions.

## What Gets Built
- Keep My Recordings visibly labelled beside Guide on Mac, including an empty library. Add a Window menu shortcut for direct access.
- Add Record and Record from now in Mac Guide programme details. Enable the recorder from the same flow, retain the selection and ask for confirmation. No phone required.
- Show status, timing and padding in a concise confirmation. On success show scheduled or recording state and links to the library and cancellation.
- Replace the centred settings stack with a left-aligned native form. Separate recorder status and storage, optional pairing, and confirmed destructive actions. Show QR codes only on demand.
- Use clearly labelled Play and Cancel controls, with title, station, time and status in each library row. Preserve partial playback and indicate incomplete recordings.

## Implementation Steps
1. Share Guide recording actions across iOS and Mac. Route Mac schedule and cancel through the registered helper using the existing local credentials. Keep the helper as the only writer. Preserve overlap checks, two-minute margins and durable acknowledgement.
2. Handle disabled, awaiting approval, connecting, unsupported, conflicting and failed states with actionable feedback. Retain independent local browsing and playback when the helper is off.
3. Refine navigation, library rows and settings. Preserve native keyboard focus, accessibility, iOS pairing and tvOS behaviour.

## Critical Files
- FrequencyApp.swift for navigation and Guide actions.
- RecordingsView.swift for recorder commands, status and library rows.
- RecorderSettings.swift for setup and device controls.

## Verification
Run ./init.sh, pnpm run check, browser smoke and Apple builds. Use isolated fixtures for future and current Mac scheduling without a phone, overlap, cancellation, offline library, partial playback and restart. Verify keyboard activation and narrow windows, capture screenshots, rerun iOS trial and launch the signed Mac app. Do not change existing recordings or pairing during tests.
