# Frequency for Apple Platforms (FRQ-06)

## Context

Approve a runnable UK-only SwiftUI design before integrating the user's private IPTV feed. The user approved implementation of the staged plan and approved the UK design on 2026-12-05. Follow-up behavior: Apple TV focus opens the sidebar preview and Select opens full-screen playback. On touch, the first tap opens the preview and a tap on that same channel opens full screen.

## What Gets Built

- Native Channels, Guide, programme details and placeholder player on iPhone, iPad, Apple TV and Mac.
- A frozen UK catalogue and Freeview guide in SQLite. Load only the visible guide window plus an adjacent screen, and keep scrolling and memory use measurable.
- Screenshots and motion evidence per layout, with a runnable build.

## Implementation Steps

1. Generate the SQLite fixture from the existing UK M3U and Freeview JSON. Stream programme records into a staging database and publish after successful validation.
2. Build shared SwiftUI views and adapt navigation to touch, remote, and keyboard. Preserve selection, time and scroll when switching views or opening the player.
3. Profile repeated scrolls and view transitions using the UK fixture and a generated 500-channel / 50,000-programme fixture. Request design approval at this milestone.
4. After design approval, connect the GitHub Pages Freeview guide, XC full and short EPG, M3U/XMLTV imports, and AVPlayer with a VLCKit fallback if required. Validate the user's intended provider locally. Release privately for iPhone, iPad and Apple TV before macOS.

## Critical Files

- `apple/` contains the native application, UK fixture and build tools.
- `public/tv/default.m3u` and the published `epg/tv.json` supply the fixture.

## Verification

Run `./init.sh` for the existing web baseline. Build all native targets and verify the golden path, missing-guide behavior, focus preservation, time-window querying, and memory bounds. Record runtime evidence and any device checks still pending before requesting design approval.

## Approved Home follow-up

Open on Home. Add favourites from a searchable channel picker, group them by category in saved channel order, and filter by category. Confirm removal from Home on long press. Keep per-source favourites locally across launches. Verify empty, filtered, playback, cancel, removal and relaunch flows on an isolated fixture.

## Provider playback and local launch follow-up

Add a macOS build-and-launch action and optional rebuild on save. Build before asking local debug copies to quit. Exercise the same explicit default XC User-Agent for portal and playback, preserve custom values, and verify the header through a local manifest and segment plus a saved-source smoke check.

## Local XC development defaults

For Mac debug builds, allow an ignored apple/provider.local.json to prefill Source setup with a portal, username and optional User-Agent. Keep the saved account first, clear any previous password when changing source, and let the user confirm HTTP and save a lineup through the normal UI. Keep passwords in Keychain. Check prefill and missing/malformed files without logging credentials.

When this file exists in the debug Mac checkout, start with Source setup or the saved provider only. Keep the UK catalogue out of Home, Channels and Guide, including on dismissal, sign-out or failed restore. Preserve the existing bundled source for offline reviews and checkouts without a local configuration.

## Channel and Guide category selection

Use the same list of All categories, Favourites and source categories in Channels and Guide. Open Guide on available saved favourites with the full list as the fallback when there are none. Keep Channels and Home independent. Preserve saved ordering, query the original ordinals and reset scroll/focus safely on list changes. Verify category changes, removal of the last favourite, guide details and relaunch on isolated fixtures.

## Favourite order in Channels and EPG

While Channels shows Favourites, use the existing Reorder, drag, Cancel and Done interactions on just those channels. Store an optional per-source ordering of favourite IDs separately from membership and the full lineup. Keep the original order for previously unranked lists, append new favourites and reconcile missing channels without losing membership. Reuse this order in the Favourites guide for both modes and within Home groups. Check cancellation, Done, source isolation, immediate guide order, channel programmes and relaunch.

## Full-screen player controls

Use the current AVPlayer session for play, pause and ten-second skips. Read the current item's seekable window, respect its boundaries and offer a return to live when behind a live stream. Keep previews muted, preserve Back and remote navigation, and verify playback on a local HLS fixture plus the unavailable state.
