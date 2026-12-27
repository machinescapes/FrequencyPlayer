# Frequency for Apple platforms

The Apple guide checks live listings against the device clock every minute and on return to the app. The frozen review guide uses the device’s local time of day on the sample date.

Frequency opens on **Home**. The bundled UK list includes a frozen Freeview guide. Tap a channel once for a muted preview, then tap it again or choose **Open full screen**. On iPad, the preview and action are in the right sidebar. On iPhone, the thumbnail sits on the right of a strip below the channel list. Guide details have the same preview and action. On Apple TV, arrow navigation updates the sidebar and Select opens full screen. With a hardware keyboard, use arrows to move and Escape to go back. Press Space on iPhone or iPad to activate, or Return on Mac. **Now** returns the bundled guide timeline to the review clock.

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

## Home and favourites

Choose **Add favourites**, search by channel or category, select the stars you want and choose **Done**. Home groups favourites alphabetically by category and uses your saved favourite order within each group. Choose **Category** to see one group or **All categories** to restore the full list.

Hold a favourite on Home, then confirm **Remove**. On Mac you can also right-click, and on Apple TV hold Select to open the menu. The channel stays in **Channels** and **Guide**. In Channels, hold a card to add it to favourites or reorder it.

Favourites are saved on this device separately for the UK list and each XC account. The setup export covers your channel list and order. For direct navigation, the schemes accept `--channels` or `--guide`.

## Channels and Guide

In **Channels**, use **Category** to choose **Favourites**, **All categories** or a category from the current source. The picker is available even with a single provider category.

**Guide** opens on **Favourites** whenever the current source has saved favourites. With none saved, it opens on **All categories**. Use the picker above the listings to change the list, including in **Now/Next** on iPhone. You can also select an empty **Favourites** list to add channels. The guide follows the order saved in Channels. Its picker works independently of the Channels and Home filters. On Apple TV, press Up from the first guide row to focus the picker.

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

To change just your favourites, open **Channels → Category → Favourites** and choose **Reorder**. Drag a card onto another card, then choose **Done**. **Cancel** discards the moves. Guide’s **Favourites** list uses that order immediately and after relaunch. On Home it applies within each category. The full channel list keeps its own order.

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

On Mac, open **Recordings** to enable the recording agent and show a pairing code. On iPhone or iPad, open **Recordings** and pair with the Mac on the same network. In Guide, open a supported provider programme and choose the recording action. The app confirms a schedule only after the Mac acknowledges it. Open **Recordings** to see status, cancel, or play captured material.

This is an opt-in trial for authorised, clear live HLS MPEG-TS streams. Keep the Mac logged in, awake, and connected. Compatibility with the intended provider, physical-device pairing, and unattended capture with the Mac locked are not yet verified.
