# Frequency for Apple platforms

Frequency opens the UK channel list and a frozen Freeview guide. On touch, tap a channel once to preview it, then tap the same channel again to watch full screen. On Apple TV, arrow navigation updates the sidebar and Select opens full screen. Previews are muted. Use Guide to browse programmes and select **Watch channel** from the details. **Now** returns the timeline to the review clock. The snapshot replays the current UK time of day on its captured date after the live listings have expired.

## Run the private build

Requirements include Xcode, XcodeGen, and iOS 18, iPadOS 18, tvOS 18, or macOS 15 and later.

```sh
cd apple
xcodegen generate
open Frequency.xcodeproj
```

Run **Frequency iOS** for either iPhone or iPad, **Frequency tvOS** for Apple TV, and **Frequency macOS** for Mac. The schemes include UI tests for the channel list, guide, programme details, and preview. To open directly into the guide, add `--guide` to the scheme's launch arguments.

## Sign in to an XC provider

1. Open **Source setup** using the person icon beside **Guide**.
2. Enter the portal URL exactly as supplied, including a custom port if present, and add your username and password. If your provider requires a specific User-Agent, paste just its value into **User-Agent (optional)**. Frequency uses it for that account's API, guide and playback requests. On Apple TV, use the remote or the Apple TV keyboard prompt on your iPhone.
3. Select **Sign in**. Choose **Continue over HTTP** if your provider requires plain HTTP. Frequency requests the provider’s categories before loading channels. Choose a category to import just that group. Use **All channels** to request the provider’s entire lineup. The selected category is saved with the account.

Frequency requests XMLTV separately when the imported channels have EPG IDs, and keeps only matched listings. For a category without EPG IDs, Frequency skips the full XMLTV download. Select a channel to see its short EPG when the provider supplies one.

Frequency saves one XC account per device in Keychain. **Use UK channels** removes that saved sign-in and returns to the bundled list. Sign in again to reload the provider channels and guide. The private targets allow plain HTTP for compatibility after in-app confirmation. A public distribution build needs its own transport policy. User-entered credentials are required only in the app.

When sign-in fails, the app identifies whether it happened on the account request or while loading live channels. It distinguishes a web page, an M3U playlist, an unexpected response, and an HTTP error. These messages omit URLs, credentials, and response contents.

To debug sign-in on a simulator, build and install the current app, then start it with the Debug-only launch argument `--xc-live-debug` to open Source setup. Stream the request stages and HTTP status while entering the credentials in the app:

```sh
xcrun simctl spawn <device-udid> log stream --style compact --level info \
  --predicate 'subsystem == "wtf.frequency" AND category == "XC"'
```

For a local integration check, run `node apple/Scripts/xc-fixture.mjs` in one terminal and run the iOS `testXCProviderSignInAndGuide` test. The fixture accepts the test-only account `demo` / `demo-pass` at `http://127.0.0.1:44187/agent` when the User-Agent is `Frequency Fixture Client/1.0`. The standalone probe also verifies portal response variants, credentialed HLS playback, and persistence of an existing guide through a failed refresh:

```sh
mkdir -p apple/.build/review
xcrun swiftc -parse-as-library apple/Frequency/{XCProvider,XCGuide,GuideStore,ChannelPlayback,Theme}.swift apple/Scripts/XCProbe.swift -lsqlite3 -o apple/.build/review/XCProbe
apple/.build/review/XCProbe
```

## Review and profiling

See the [design review](../docs/apple-uk-design-review.md) for screenshots and verification results.

The [plan](../docs/plans/frq-06-apple-uk-design.md) puts design review before live playback, new feed setup and refresh. The guide uses a local fixture, with BBC One, BBC Two, Channel 4 and other familiar UK rows at the top. Playback uses the compatible HTTPS HLS sources in the bundled UK list. The UI test scheme uses `--offline-review` for a deterministic fallback picture.

The bundled SQLite database is the frozen review snapshot. To recreate it from a local guide produced by `node scripts/sync-epg.mjs`, run the following from the repository root. A newer guide can change channel coverage and programme counts.

```sh
python3 apple/Scripts/make-fixture.py
```

The importer reads each guide record incrementally, validates the staging database, and publishes it with an atomic file replacement. The native timeline requests programme records in the visible time window and nearby rows. Channel marks are rendered from short text inside the app.

To run the storage probe with 50,000 and 100,000 stored programmes, use:

```sh
mkdir -p apple/.build/review
python3 apple/Scripts/make-fixture.py --stress 50000 --output apple/.build/review/stress-50k.sqlite
python3 apple/Scripts/make-fixture.py --stress 100000 --output apple/.build/review/stress-100k.sqlite
xcrun swiftc -O -parse-as-library apple/Frequency/{GuideStore,XCProvider,XCGuide}.swift apple/Scripts/GuideProbe.swift -lsqlite3 -o apple/.build/review/GuideProbe
apple/.build/review/GuideProbe apple/Fixture/UK.sqlite apple/.build/review/stress-50k.sqlite apple/.build/review/stress-100k.sqlite
```

To profile the full UI, replace the bundled fixture with a generated stress fixture in a local build, run with the Animation Hitches and Allocations Instruments templates, and scroll through multiple channel screens and time windows. Compare both fixture sizes and repeat the player round-trip. Restore the committed UK fixture for design review.
