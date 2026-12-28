# Frequency UK design review

The SwiftUI build uses 297 grouped UK channels and a frozen Freeview guide. The snapshot contains 48,965 programme records, with listings matched to 55 channels. The first rows feature familiar UK channels, followed by the rest of the catalogue.

| Layout | Review evidence |
| --- | --- |
| iPhone | [Guide](screenshots/frq-06/iphone-guide.png) and [player preview](screenshots/frq-06/iphone-player.png) |
| iPad | [Guide](screenshots/frq-06/ipad-guide.png), [programme details](screenshots/frq-06/ipad-details.png), [channel preview sidebar](screenshots/frq-06/ipad-channel-lineup-preview.png), and [XC channel checklist](screenshots/frq-06/ipad-xc-channel-checklist.png) |
| Apple TV | [Channels](screenshots/frq-06/tvos-channels.png) and [guide with remote focus](screenshots/frq-06/tvos-guide-remote.png), and [channel sidebar with unavailable-stream fallback](screenshots/frq-06/tvos-channel-sidebar.png) |
| Mac | [Guide in the running app](screenshots/frq-06/mac-guide.png) |

Local recordings from the simulator runs are under `apple/.build/review/`. Open the [native build guide](../apple/README.md) to run the app and try the flow yourself.

## Verification

- iPhone 18 Pro, iPad Pro 11-inch, and Apple TV 4K on the 27.2 simulators passed the channel list, guide, details, player preview and return flow. The mobile tests scroll the guide in both axes. The tvOS test uses the simulated Siri Remote to navigate rows and time slots.
- The native macOS build launched and rendered the guide in a resizable window. The XCTest runner timed out enabling macOS automation mode, so the Mac navigation flow still needs hands-on verification.
- The optimized SQLite probe ran 600 queries at each fixture size. The 50,000- and 100,000-programme datasets each returned at most 248 records for the same buffered window. Query p95 was 1.81 ms and 2.11 ms, respectively. Late process footprint varied by 16 KiB and 0 KiB, respectively. These figures measure the guide store on this Mac.
- Instruments reported that the Animation Hitches template does not support the simulator. Verify full-app frame time and memory on the oldest supported physical device before signing off performance.
- The web baseline passed typecheck, lint and all 73 tests.

## Approved follow-up

Design approved on 2026-12-05. Apple TV focus now opens a muted channel preview in a sidebar. Select opens the channel full screen. On touch, tapping a channel previews it, and tapping that same channel again opens full screen. Selecting a different channel updates the preview. The first playback pass uses HTTPS HLS from the UK fixture. A macOS AVPlayer check used [Apple's HLS sample](https://developer.apple.com/streaming/examples/) to verify advancing playback and reuse of the player item when switching from muted preview to full screen. XC sign-in passed on the iPhone simulator using a local test portal, including HTTP confirmation, provider XMLTV, short EPG, saved sign-in, and return to the UK list. A separate AVPlayer check played the portal’s credentialed HTTP HLS fixture. The intended provider and built-in guide refresh remain open. [XC fixture on iPhone](screenshots/frq-06/iphone-xc-provider.png)

## Category and favourites menus

The [Channels picker](screenshots/frq-06/ipad-channels-favourites.png) and [Guide picker](screenshots/frq-06/ipad-guide-favourites.png) share the same source categories. Guide starts with the current source’s saved favourites in channel order, falling back to all categories if none are in the lineup. The isolated UK fixture above shows BBC One and BBC News selected together. These rows keep their original programme IDs and guide ordinals.

The [iPhone Guide](screenshots/frq-06/iphone-guide-favourites.png) keeps the filter above both the timeline and Now/Next. The category test covers an empty favourites list, adding channels in Guide, the independent Channels selection, returning to Guide, a category change and a relaunch. The guide probe checks channel order and sparse guide queries with 50,000 and 100,000 programme records.

## Favourite order in the guide

On the isolated iPad, [dragging the first favourite behind the second](screenshots/frq-06/ipad-favourites-edit-order.png) placed BBC Two ahead of BBC One. Cancel restored the previous order. Done saved the new order in the [Favourites guide](screenshots/frq-06/ipad-guide-saved-favourite-order.png) with BBC News third. The test switched back to the full channel list to check that BBC One still came first there, and reopened the app directly into Guide to verify persistence.

The guide probe also checks duplicate IDs, missing channels, new favourites, channel order and the programme records resolved from the underlying database rows.

## Full-screen playback controls

The HLS test portal uses the repository’s local test clip. The first channel has a fixed duration. The second has a moving live window. The macOS AVPlayer probe checks that the preview becomes full-screen playback with the same item, pausing freezes the playhead, ten-second seeks move it in both directions, and returning to live resumes playback. The offline UI test checks that failed playback still offers Back and hides the transport.

The [iPad live player](screenshots/frq-06/ipad-full-screen-live.png) shows the paused second channel after moving back. The simulator test tapped **Go Live**, verified the return to playing at the live edge, and went back to Channels. The first channel exposed skips and pause without a live button. The test clip is Big Buck Bunny © 2008 Blender Foundation, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). See the [fixture source](../test/fixtures/tv/README.md).
