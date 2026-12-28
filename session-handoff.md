# Session Handoff

## Verified Now
- Apple builds, Mac RecorderProbe, QuickTime file open, pnpm run check 73/73, Chrome smoke passed.

## Changed This Session
- FRQ-15 on #37 adds automatic verified MP4 remux for new captures, storage recovery and ranged playback.

## Broken Or Unverified
- Low disk space. Real provider playback and hardware pairing unverified. Do not migrate previous recordings.

## Next Best Step
- Verify simulator trial and review feedback. Preserve legacy HLS support and the Mac capture schedule.

## Commands
- ./init.sh, pnpm run check, pnpm run dev and apple/Scripts/build-remuxer.sh. See apple/README.md for the fixture probe.
- ./init.sh exited 0
- FRQ-15 approved and in_progress on #37. Issue #39. Existing recordings excluded.
- Built pinned FFmpeg 7.1.6. Under 1 GB free. Cleaning only prior disposable test outputs.
- xcodebuild -scheme Frequency macOS -sdk macosx Debug exited 65
- First Mac build omitted new file because XcodeGen ran before file creation. Regenerating.
- xcodebuild -scheme Frequency macOS -sdk macosx Debug exited 0
- xcodebuild -scheme Frequency iOS -sdk iphonesimulator Debug exited 0
- xcodebuild -scheme Frequency tvOS -sdk appletvsimulator Debug exited 0
- bash /tmp/fr15probe.sh exited 1
- pnpm run dev + node /tmp/fr15-browser.cjs exited 0
- pnpm run check exited 0
- bash /tmp/fr15probe.sh exited 133
- Probe reached successful MP4 publication and playback but failed because the 4s legacy fixture had only one 10s clip. Retain a multi-clip test snapshot. Space below 200MB, free disposable build products.
- bash /tmp/fr15probe.sh exited 0
- QuickTime Player opened the 472693-byte disposable MP4 (open -g and lsof). AVPlayer verified seek/play.
