# Automatic MP4 recordings (FRQ-15)

## Context
Approved for new Mac captures only. No migration, conversion controls or re-encoding.

## What Gets Built
Keep resilient capture, then publish a verified, readable MP4 per recording. Support partial clips, Finder, local Mac playback and authenticated seeking on paired devices.

## Implementation Steps
1. Build and sign a minimal FFmpeg executable with the Mac app. Copy streams locally.
2. Persist conversion state, prioritise capture, retry transient failures, validate before cleanup and recover interrupted publication. Keep deletion coordinated with finalisation.
3. Read MP4 directly on Mac and via bounded ranges on iOS. Keep old HLS playback.

## Critical Files
RecorderService owns job transitions. RecorderLink carries format metadata and ranges. RecordingPlayer handles local and remote playback.

## Verification
Run project checks, browser smoke, Apple builds, isolated fixture and simulator playback, seeking, cancellation, restart and cleanup tests. Preserve existing recordings.
