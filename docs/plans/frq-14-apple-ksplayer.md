# Adopt KSPlayer for Apple IPTV playback (FRQ-14)

## Context
BBC 1 FHD and other channels play audio against black video in Frequency while working in other apps. SD and some FHD streams work. The cause is unconfirmed. Evaluate KSPlayer on Mac, iPhone, iPad and Apple TV before permanent adoption.

## What Gets Built
Use KSPlayer's FFmpeg engine by default for IPTV with hardware acceleration and software decoding. Retain native playback for comparison and recordings. Preserve existing deployment targets, UI, preview audio, pop-out, full screen, transport, provider authentication and candidate retries.

## Implementation Steps
1. Pin KSPlayer through XcodeGen and review licensing before distribution.
2. Adapt ChannelPlayback and video surfaces to share one session across presentations. Cancel stale tunes, distinguish first video from audio startup and expose failures without logging URLs or credentials.
3. Exercise fixture streams and document manual comparison. Remove redundant live playback code only after separate manual acceptance.

## Critical Files
| File | Change |
| --- | --- |
| apple/project.yml | Shared package |
| apple/Frequency/ChannelPlayback.swift | Session selection, transport and rendering |
| apple/README.md | Diagnostics and device checks |

## Verification
Run ./init.sh, pnpm run check, Watch Channels browser smoke and native builds and playback probes. Manually compare BBC 1 FHD, another failing channel, working FHD, HD and SD on all four physical device types. Check synchronisation, switching, preview transitions, pause, seek, Go Live, recording playback, invalid sources and prolonged use. Record startup, CPU, memory and screenshots per device. Require manual approval before retiring AVPlayer.
