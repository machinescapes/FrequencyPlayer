# Plan: Schedule from iOS and record on Mac (FRQ-07)

## Context
User approved implementation of the proposed single-programme trial with iPhone/iPad scheduling and playback on home Wi-Fi. The Mac stays logged in, awake and connected. Only authorised, clear live HLS MPEG-TS feeds qualify.

## What Gets Built
- Opt-in Mac login agent, pairing QR, revocation and durable recording schedule.
- iPhone/iPad Guide recording with two minutes each side, Record from now, cancellation and status library with playback.

## Implementation Steps
1. Persist jobs in SQLite. Validate the Mac provider and channel, deduplicate retries, reject conflicts and recover missed or interrupted jobs. Save segments and local playlists, protect active capture from idle sleep.
2. Register the helper with Service Management. Pair over Bonjour and TLS with Keychain secrets. Restrict playback to paired clients.
3. Add Guide actions and Recordings. Confirm after durable acknowledgement. Handle offline, partial and unsupported cases.

## Critical Files
| Location | Change |
| --- | --- |
| apple/project.yml | Package Mac background service |
| apple/Frequency | Recorder, protocol, Guide, player and pairing UI |
| apple/Scripts | Fixture verification |

## Verification
Run pnpm run check and browser smoke with screenshot, exercise fixture scheduling and playback on iOS, verify interruption and restart. Hardware trial with the screen locked and main application quit requires real devices and an authorised source.

## Approved extension — My Recordings (#34)
Add a library beside Channels and Guide on Mac and paired iOS devices. Split setup from browsing. List playable, active and historical jobs. Read local SQLite and HLS on Mac without requiring the agent, use paired requests on iOS, and reuse full-screen controls. Verify the Mac store, iOS fixture, offline state, cancellation, playback and browser smoke.
