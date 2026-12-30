# Movies and TV Shows on Demand (FRQ-17)

## Context

Another player shows films, series and other video collections with the same login. Frequency requests live channels today. Verify account access separately from actual playback. Build the native Apple feature after the KSPlayer integration in [PR #42](https://github.com/machinescapes/FrequencyPlayer/pull/42) (FRQ-16) is accepted and merged. Leave the PWA and recording player unchanged.

## What Gets Built

    Channels    Guide    [On Demand]    Recordings (where available)

    [Movies]   TV Shows                  Search
    Continue Watching
    [Wide artwork + progress] [Next unfinished episode]

    Recently Added                         See all
    [Poster] [Poster] [Poster] [Poster] [Poster]

    Provider category                      See all

- Show On Demand for signed-in XC accounts. Offer category selection in Source setup and on first visit, with explicitly adult-labelled categories off by default. Hide confirmed empty sections. Show an explanatory empty state if neither exists. Retry failed sections independently.
- Use dark, focusable shelves with text fallbacks for missing posters. Keep other video collections under their provider labels in Movies. Show Recently Added only with reliable dates. See all opens a grid sortable by provider order, title or date when available. Search both enabled libraries. Preserve focus, scroll and filters on Back. Stack controls on compact screens.
- Open details without autoplay. Show available artwork, synopsis, year, genre, runtime, credits and rating. Movies offer Play or Resume and Start Over. Shows add season selection, ordered episode rows including specials, progress and a next-episode action at completion.
- Show Continue Watching in On Demand when unfinished items exist. Reuse that shelf on Home when a Home destination exists. Preserve the recorder and Source setup controls, including their keyboard and remote navigation. Defer watchlists, downloads, external metadata and cross-device sync.

## Implementation Steps

1. Use the saved account and existing HTTP consent, redirect checks and User-Agent. Query get_vod_categories, get_vod_streams, get_vod_info, get_series_categories, get_series and get_series_info. Record sanitised counts, available fields and formats. Check representative authorised titles for picture, audio and seeking. Never log credentials or media URLs.
2. Store movie and series summaries separately from the guide in SQLite. Scope IDs by account, media kind and provider ID. Refresh enabled categories in the background, retain cached data on failure, load artwork lazily and fetch details and episodes on selection. Cancel stale requests on account changes. Construct stream URLs in memory using the returned format and movie or episode ID.
3. Add an explicit live or on-demand mode to the shared KSPlayer session. Release live preview before starting a title. Reuse authentication, rendering and controls. For on-demand media skip live playlist inspection, live-edge restart and Go Live, even before duration resolves. Use absolute seek, elapsed and remaining time, scrubbing, ten-second skips and replay. Disable seeking if unsupported. Show retry and Back on failure. Keep AVPlayer for the existing native comparison and recording paths.
4. Save per-device progress every 15 seconds, on pause, background and exit. Resume after readiness when seekable. Mark complete on successful end or 95% of known duration. Keep failed playback from clearing prior progress. Return to the originating title on dismissal.

## Critical Files

| Apple component | Responsibility |
| --- | --- |
| XCProvider.swift | Catalogue requests and authenticated playback candidates |
| FrequencyApp.swift | Navigation, shelves, details and source settings |
| ChannelPlayback.swift and IPTVSession.swift | Shared player and explicit playback mode |

## Verification

Extend the XC fixture with films, multiple seasons, partial metadata, empty categories, failed requests and unsupported media. Test large catalogues, account isolation, search, resume after relaunch, completion and Back. Verify on Mac, iPhone, iPad and Apple TV with keyboard, touch and remote as applicable. Capture screenshots. Recheck live preview, pop-out, Go Live and recording playback. Run pnpm run check and browser smoke for Watch Channels and Guide. Record physical-device and provider results separately from fixture evidence. Update Apple documentation.
