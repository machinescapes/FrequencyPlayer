# Frequency for Apple platforms

This SwiftUI design build opens the UK channel list and a frozen Freeview guide. Select a channel to open its guide row, select a programme to see its details, and open **Player preview** to review the return path. **Now** returns the timeline to the review clock. The snapshot replays the current UK time of day on its captured date after the live listings have expired.

## Run the design build

Requirements include Xcode, XcodeGen, and iOS 18, iPadOS 18, tvOS 18, or macOS 15 and later.

```sh
cd apple
xcodegen generate
open Frequency.xcodeproj
```

Run **Frequency iOS** for either iPhone or iPad, **Frequency tvOS** for Apple TV, and **Frequency macOS** for Mac. The schemes include UI tests for the channel list, guide, programme details, and preview. To open directly into the guide, add `--guide` to the scheme's launch arguments.

## Review and profiling

See the [design review](../docs/apple-uk-design-review.md) for screenshots and verification results.

The [plan](../docs/plans/frq-06-apple-uk-design.md) puts design review before live playback, new feed setup and refresh. The review build uses a local fixture, with BBC One, BBC Two, Channel 4 and other familiar UK rows at the top.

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
xcrun swiftc -O -parse-as-library apple/Frequency/GuideStore.swift apple/Scripts/GuideProbe.swift -lsqlite3 -o apple/.build/review/GuideProbe
apple/.build/review/GuideProbe apple/Fixture/UK.sqlite apple/.build/review/stress-50k.sqlite apple/.build/review/stress-100k.sqlite
```

To profile the full UI, replace the bundled fixture with a generated stress fixture in a local build, run with the Animation Hitches and Allocations Instruments templates, and scroll through multiple channel screens and time windows. Compare both fixture sizes and repeat the player round-trip. Restore the committed UK fixture for design review.
