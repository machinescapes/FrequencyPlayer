# Frequency for Apple platforms

The Apple guide checks live listings against the device clock every minute and on return to the app. The frozen review guide uses the device’s local time of day on the sample date. In the Guide timeline, scroll vertically over the channel names or programmes to move both together. Scroll horizontally over the programmes to browse times without moving the channel column.

Frequency opens on **Channels**. Tap a channel once to start its live preview, then tap it again or choose **Open full screen**. On iPad the preview is in the right sidebar; on iPhone it is below the channel list. On Apple TV, moving focus to a channel starts its preview; press Select for full screen. On iPhone, iPad, or Mac with a hardware keyboard, arrow keys continue from the channel you last tapped or clicked. Press Enter or Space to open the focused channel and Escape to return. Moving between tiles with the arrows starts each channel’s preview without opening full screen. **Preview audio** (the speaker button) is on by default and shares one saved setting across Channels and Guide previews. It does not mute full-screen playback. To reach it by keyboard, move right past the end of a channel row, or press Right in Guide details. Physical Enter verification on iPhone and iPad is still pending.

In full screen, tap the picture or move the pointer to reveal the controls. Use **Pause** and **Play**, or press the Apple TV Play/Pause button. Space toggles playback with a hardware keyboard. Left and Right skip ten seconds within the stream’s seekable range. **Go Live** appears when you’re behind a live feed with a rewind window. It resumes at the live edge. The controls fade after five seconds of playback and stay visible while paused.

## Run the private build

Requirements include Xcode, XcodeGen, and iOS 18, iPadOS 18, tvOS 18, or macOS 15 and later.

From the project root, use the **Run Mac** or **Watch Mac** action in Codex, or run one of these commands in a terminal.

| Command | Behaviour |
| --- | --- |
| `pnpm run mac` | Generate the Xcode project, build the Mac app, then reopen the new version. |
| `pnpm run mac:watch` | Launch once and rebuild on changes to Apple sources, fixtures, the project spec or the private plist. Press Ctrl-C to stop watching and leave Frequency open. |

The Mac tasks use an installed **Apple Development** signing identity when available. That gives macOS a consistent app identity for the saved provider password in Keychain across rebuilds. The first launch after switching from an ad hoc build may ask for access once. If macOS names Frequency and the provider Keychain item, choose **Always Allow**. With multiple certificates, set `FREQUENCY_MAC_SIGNING_IDENTITY` to the certificate name or fingerprint to select one consistently. Without a certificate the tasks use an ad hoc signature and Keychain may ask again after rebuilds.

The task builds first, so a failed build keeps the current app running. Each successful save in watch mode restarts the app and interrupts playback. Finish any pending edits before saving Swift files. The launcher only asks this checkout’s local debug copies to close. Choose the Xcode scheme below for SwiftUI previews and debugging.

```sh
cd apple
xcodegen generate
open Frequency.xcodeproj
```

Run **Frequency iOS** for either iPhone or iPad, **Frequency tvOS** for Apple TV, and **Frequency macOS** for Mac. The schemes include UI tests for the channel list, guide, programme details, and preview. To open directly into the guide, add `--guide` to the scheme's launch arguments.

## Channels and Guide

Channels starts on **Favourites** if the current source has saved favourites, or **All channels** otherwise. Both views group square channel tiles by category. The artwork fills most of each tile, with the channel name below it and the favourite star in the corner. Saved lineup order applies within each group. Use the category picker to choose another view, or **Show all channels** at the end of Favourites. The app remembers your choice while you visit Guide and return.

Choose **Add favourites**, search for channels, then select stars and choose **Done**. Hold a tile (or right-click on Mac) for its favourite and order actions. Removing the last favourite while in Favourites returns you to All channels. Favourites and their order are saved separately for the UK list and each provider.

**Guide** uses its own filter and the saved channel order. It opens on **Favourites** when there are saved favourites and **All categories** otherwise. On Apple TV, press Up from the first guide row to focus its picker.

On Mac and wide iPad layouts, click or tap a channel name in the Guide’s left column. **Up** and **Down** move the highlighted row and update the preview without opening full screen. **Right** moves into the current programme on that row. **Enter** or **Space** in the channel column opens full screen; **Escape** dismisses the sidebar. On narrow layouts, close the details sheet before navigating the grid. On Mac, when you Tab into a preview button, the arrows and Space follow that button rather than the channel column. Left and Right move between full screen, audio and pop-out. Space activates the focused control. Click a channel name to return to the column.

Both Channels and Guide put **Preview audio** and **Open full screen** on the picture. The speaker setting is shared between the two previews and does not control full-screen audio. On Channels, use Right at the edge of a row to reach the speaker, then Right again for full screen. In Guide details, Left selects full screen and Right selects the speaker.

### Pop out live video on Mac

Choose **Pop out preview** on the Channels or Guide picture. The separate window keeps playing the same channel while you browse; choose **Show preview window** to bring it forward. Escape, Command-W or the window's close button returns the video to the app. Full screen replaces the pop-out. iPad, iPhone and Apple TV keep the full-screen action; Frequency does not switch iOS to the media audio-session policy that overrides Silent mode.

To check playback continuity locally, start `node apple/Scripts/xc-fixture.mjs` then run:

```sh
mkdir -p apple/.build/review
xcrun swiftc -parse-as-library apple/Frequency/{XCLineup,XCProvider,XCGuide,GuideStore,ChannelArtwork,ChannelPlayback,Theme,PreviewPopOut}.swift apple/Scripts/PopOutProbe.swift -lsqlite3 -o apple/.build/review/PopOutProbe
apple/.build/review/PopOutProbe
```

## Local Mac provider

For development, create `apple/provider.local.json` beside `project.yml` and relaunch with `pnpm run mac`. Use your own values in this example.

```json
{
  "portal": "https://provider.example:443",
  "username": "your-username",
  "userAgent": ""
}
```

The Mac Debug build reads the file directly from this checkout. Git ignores it. Keep the password in the app. A blank or omitted `userAgent` uses `Frequency/1.0`. With this file present, Frequency skips the UK list. If you dismiss setup, select **Source setup** to return. Select only the channels you want, then **Save channel list** to make that source the default. The password goes into Keychain.

A saved account takes precedence on relaunch. **Load local provider** in Source setup rereads the file and clears the password field before switching. **Sign out** returns to the empty setup screen. Removing the local file restores the bundled fallback on the next launch. The simulator fixture, offline review and release builds ignore the file.

## Sign in to an XC provider

1. Open **Source setup** using the person icon beside **Guide**.
2. Enter the portal URL exactly as supplied, including a custom port if present, and add your username and password. Leave **User-Agent (optional)** empty to use `Frequency/1.0` for the portal, listings and playback. An explicit provider value overrides this default. On Apple TV, use the remote or the Apple TV keyboard prompt on your iPhone.
3. Select **Sign in**. Choose **Continue over HTTP** if your provider requires plain HTTP. Use a category's checkbox to enable the whole group, or open its chevron to check individual channels underneath. A dash marks a category with individual choices or exclusions. Use **Enabled only** to find categories you've already selected.
4. Select **Save channel list**. **Edit channel list** in Source setup reopens the checklist with your saved selections. The Channels screen offers a **Category** filter when your list contains multiple provider categories.

### Reorder channels

Open **Channels** and choose **Reorder**, or hold a channel and choose **Reorder** from its menu. Drag channels into place on Mac, iPhone or iPad. On Apple TV, focus a channel, press Select to pick it up, use the arrows to move it, and press Select again to drop it. Choose **Done** to save the order in Channels and Guide. XC setup exports include the new order.

To change just your favourites, open **Channels → Category → Favourites** and choose **Reorder**. Drag a card onto another card, then choose **Done**. **Cancel** discards the moves. Guide’s **Favourites** list uses that order immediately and after relaunch. In Channels it applies within each category. The full channel list keeps its own order.

This order is saved locally for each source. New favourites follow the ones you have arranged. Before the first saved drag, favourites follow the channel list. You need at least two favourites to reorder them.

Frequency requests XMLTV separately when the imported channels have EPG IDs, and keeps only matched listings. For a category without EPG IDs, Frequency skips the full XMLTV download. Select a channel to see its short EPG when the provider supplies one.

Frequency saves one XC account per device in Keychain. **Use UK channels** removes that saved sign-in and returns to the bundled list. The private targets support plain HTTP after in-app confirmation.

### Share the same setup

**Share or import setup** supports a Frequency JSON file on iPhone, iPad, and Mac. A setup code can also be pasted into Apple TV with the iPhone keyboard prompt. The file contains the portal, username, User-Agent, selected categories and channels, and order. Enter the provider password separately on each device.

For an optional iCloud Drive copy, choose **Choose iCloud Drive folder** in that same panel. Choose the same folder on your other iPhone, iPad, or Mac and use **Sync setup** to load a newer copy. Saving edits writes the setup to the linked folder. Apple TV uses setup codes for sharing.

When sign-in fails, the app identifies whether it happened on the account request or while loading live channels. It distinguishes a web page, an M3U playlist, an unexpected response, and an HTTP error. These messages omit URLs, credentials, and response contents.

To debug sign-in on a simulator, build and install the current app, then start it with the Debug-only launch argument `--xc-live-debug` to open Source setup. Stream the request stages and HTTP status while entering the credentials in the app:

```sh
xcrun simctl spawn <device-udid> log stream --style compact --level info \
  --predicate 'subsystem == "wtf.frequency" AND category == "XC"'
```

For a local integration check, run `node apple/Scripts/xc-fixture.mjs` in one terminal and run the iOS `testXCProviderSignInAndGuide` test. The fixture accepts the test-only account `demo` / `demo-pass` at `http://127.0.0.1:44187/agent` when the User-Agent is `Frequency Fixture Client/1.0`. The `/frequency` test portal requires the default `Frequency/1.0` on every request, including XMLTV, the HLS playlist and video segments. The first two channels on the local test server’s `/agent` route provide a finite playlist and a sliding live window. The standalone probe checks pause, forward and backward movement, return to live, and verifies portal response variants, credentialed HLS playback, and persistence of an existing guide through a failed refresh:

```sh
mkdir -p apple/.build/review
xcrun swiftc -parse-as-library apple/Frequency/{XCLineup,XCProvider,XCGuide,GuideStore,ChannelArtwork,ChannelPlayback,Theme}.swift apple/Scripts/XCProbe.swift -lsqlite3 -o apple/.build/review/XCProbe
apple/.build/review/XCProbe
```

## Review and profiling

See the [design review](../docs/apple-uk-design-review.md) for screenshots and verification results.

The [plan](../docs/plans/frq-06-apple-uk-design.md) puts design review before live playback, new feed setup and refresh. The guide uses a local fixture, with BBC One, BBC Two, Channel 4 and other familiar UK rows at the top. Playback uses the compatible HTTPS HLS sources in the bundled UK list. The UI test scheme uses `--offline-review` for a deterministic fallback picture.

The bundled SQLite database is the frozen review snapshot. To recreate it from a local guide produced by `node scripts/sync-epg.mjs`, run the following from the repository root. A newer guide can change channel coverage and programme counts.

```sh
python3 apple/Scripts/make-fixture.py
```

The importer reads each guide record incrementally, validates the staging database, and publishes it with an atomic file replacement. The native timeline requests programme records in the visible time window and nearby rows. Channel marks use the source's artwork when available and fall back to short channel names.

To run the storage probe with 50,000 and 100,000 stored programmes, use:

```sh
mkdir -p apple/.build/review
python3 apple/Scripts/make-fixture.py --stress 50000 --output apple/.build/review/stress-50k.sqlite
python3 apple/Scripts/make-fixture.py --stress 100000 --output apple/.build/review/stress-100k.sqlite
xcrun swiftc -O -parse-as-library apple/Frequency/{GuideStore,XCProvider,XCGuide,XCLineup}.swift apple/Scripts/GuideProbe.swift -lsqlite3 -o apple/.build/review/GuideProbe
apple/.build/review/GuideProbe apple/Fixture/UK.sqlite apple/.build/review/stress-50k.sqlite apple/.build/review/stress-100k.sqlite
```

To profile the full UI, replace the bundled fixture with a generated stress fixture in a local build, run with the Animation Hitches and Allocations Instruments templates, and scroll through multiple channel screens and time windows. Compare both fixture sizes and repeat the player round-trip. Restore the committed UK fixture for design review.

## Recorder trial on your home network

On Mac, choose **My Recordings** beside Guide or press **⌘3**. Open **Recorder settings** and enable recording. Allow the background item in Login Items if prompted. You can also start setup directly from a programme in Guide.

- **Record on Mac.** Choose an upcoming programme in Guide and click **Record**. For a programme already airing, choose **Record from now**. Check the channel and times, then confirm. The recorder starts up to two minutes early and ends two minutes late. Scheduled means the Mac has saved the job.
- **Pair an iPhone or iPad (optional).** Choose **Pair iPhone or iPad** on Mac. On the same network, open the record icon on your device and scan the code. A paired device can play, schedule, cancel and permanently delete recordings. Keep the code private.
- **Watch.** Choose **Play** in My Recordings. Click or drag the timeline to seek, or skip ten seconds using the arrows. Seeking preserves pause. The timeline reflects the captured video, including partial clips. Back returns to the library.
- **Delete.** Choose **Delete** beside **Play** on Mac or the trash button on iPhone and iPad, or choose **Select**, mark recordings individually or choose **Select All**, and confirm **Delete Selected**. This deletes the files on the Mac for all devices. Scheduled and active jobs have separate cancellation controls.

Local playback works with the recorder off. Scheduling, cancellation and deletion require a running helper. Update the Mac recorder if deletion is missing on paired devices. Paired playback needs the Mac online. If it disconnects, the current list stays visible until you reconnect or unpair.

This is an opt-in trial for authorised, clear live HLS MPEG-TS streams. Keep the Mac logged in, awake, and connected. Compatibility with the intended provider, physical-device pairing, and unattended capture with the Mac locked are not yet verified.

## IPTV playback trial (FRQ-16)

The Xcode app targets use KSPlayer 2.3.4 (KSMEPlayer) for live TV. Launch with
`--native-iptv` to compare AVPlayer on the same device. Saved recordings and
standalone Swift probes continue to use AVPlayer. KSPlayer requests hardware
decoding first. A failed start or 12 seconds without a decoded picture triggers
a software attempt before the next provider candidate. The Playback log records
codec, size, frame rate and the hardware request when a picture arrives. A
decoded frame does not guarantee that the screen is displaying it correctly.

Live skips reopen direct M3U8 media playlists at the nearest segment. The
available window is estimated from a playlist snapshot. Master playlists and
streams without a readable window may lack skip and Go Live controls.
Compare on physical devices using the [acceptance checklist](../docs/plans/frq-16-apple-ksplayer.md).
Keep the native option until manual acceptance. The tested KSPlayer and
FFmpegKit releases both include GPLv3 licenses. Review distribution terms
before shipping.

Start `node apple/Scripts/xc-fixture.mjs` from the repository root. In a second
terminal run the Mac integration probe with the same package as the app.

```sh
cd apple
xcodegen generate
xcodebuild -scheme IPTVProbe -configuration Debug -derivedDataPath .build/iptv -destination 'platform=macOS' build
.build/iptv/Build/Products/Debug/IPTVProbe
### Automatic MP4 recording

The Mac recorder saves incoming video in short segments. After a new recording stops, **Finalising** means the helper is combining those segments into an MP4 without re-encoding. **Ready** and **Partial** recordings support Play, seeking and **Show in Finder** on the Mac. A partial recording only contains the material received. Each recording has its own directory under Application Support/Frequency/Recordings, so identical programme titles do not collide.

Capture takes priority. Leave enough room for a second copy while finalising. Low disk space delays conversion, and temporary failures retry automatically. If conversion cannot be verified after three attempts, the library shows **MP4 failed** and retains the original playable segments. Deleting an entry removes its media, including any in-progress conversion. Existing saved recordings stay in their original format. Update the Mac helper and paired app together for MP4 playback.

The first Mac build downloads the checksum-pinned FFmpeg 7.1.6 source from ffmpeg.org. The build compiles a file-only executable, signs it and bundles it under Contents/Helpers. Contents/Resources/FFmpeg contains the unmodified source archive, LGPL 2.1 text and build script. No system FFmpeg install is required. To run the isolated probe, start the fixture on port 44187, then run from apple/:

```sh
Scripts/build-remuxer.sh
xcrun swiftc -parse-as-library $(ls Frequency/*.swift | grep -v FrequencyApp.swift) Scripts/RecorderProbe.swift -o /tmp/frequency-recorder-probe
/tmp/frequency-recorder-probe
```

## Movies and TV shows (FRQ-17)

Sign in with an XC account, then open **On Demand** (the film icon on compact screens). Choose categories on first use. You can change them in **Source setup → On Demand categories** or with the sliders button. Explicitly adult-labelled categories start unchecked. This depends on provider labels and is not a parental lock.

Browse **Movies** or **TV Shows**, search across the enabled libraries or use **See all** to sort a shelf. Open a title for details and choose Play, Resume or Start Over. A series may include Specials and multiple seasons. Continue Watching is local to this device and account. The player saves progress every 15 seconds, on pause and on exit, and counts a title as complete at 95% or on successful completion. Seek controls depend on the stream. Live TV and recordings keep their existing playback paths.

### Fixture verification

From the repository root, start `node apple/Scripts/xc-fixture.mjs`. In a second terminal run the catalogue and storage probe.

```sh
cd apple
xcrun swiftc -parse-as-library Frequency/{XCProvider,XCGuide,XCLineup,GuideStore,OnDemandLibrary,OnDemandProvider}.swift Scripts/OnDemandProbe.swift -lsqlite3 -o /tmp/frequency-vod-probe
/tmp/frequency-vod-probe
```

Run `FrequencyUITests/testOnDemandCatalogueAndPlayback` on iPhone and iPad simulators. For interactive Debug checks pass `--xc-fixture --od-fixture --od-open`. The fixture uses the existing Big Buck Bunny test segment credited in `test/fixtures/tv/README.md`. Use an authorised account on hardware to check format support, seek accuracy, episode transitions and remote navigation before release.
