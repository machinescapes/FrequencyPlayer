# Session Handoff

## Verified Now

- What is currently working: Frequency 0.1 (build 3), built from `08a00dc`, installed over build 2 and launched on the connected 11-inch iPad Pro.
- What verification actually ran: Startup passed 73/73. Device build and signature checks passed; `devicectl` confirmed build 3 and launch. Prior simulator and local playback verification is recorded in `frequency-progress.md`.

## Changed This Session

- Code or behavior added: None; installed the existing FRQ-11 Channels redesign, including preview autoplay and audio.
- Infrastructure or harness changes: Signed Debug device build using the existing bundle ID. No PR, remote branch, or unrelated worktree was changed.

## Broken Or Unverified

- Known defect: No installation defect observed.
- Unverified path: Live provider playback, physical keyboard Return, audio output on the iPad, and TV viewing-distance readability still need hardware checks. Successful launch is not a playback test.
- Risk for the next session: Use an in-place install with the existing signing team and bundle ID to keep local settings.

## Next Best Step

- Highest-priority unfinished feature: FRQ-11 native Channels (approved and in progress).
- Why it is next: Build 3 is on the connected iPad and ready for hardware review.
- What counts as passing: Preview retunes with arrows, starts audible by default, and the mute setting persists without affecting full screen. Verify hardware Return and TV readability separately.
- What must not change during that step: Saved provider settings, favourites, and independent Guide and full-screen playback.

## Commands

- Startup: `./init.sh`
- Verification: `xcodebuild` signed Debug device build, `codesign --verify --deep --strict`, and `xcrun devicectl device install app`, `device info apps`, `device process launch`.
- Focused debug command: `xcrun devicectl list devices`

### Deployment log

- `./init.sh` exited 0; see `/tmp/frq11-ipad-init.log`.

- Signed `xcodebuild` for Frequency iOS (Debug, physical iPad, automatic signing, build 3) exited 0; full invocation in `/tmp/frq11-ipad-build3/build.log`.

- `codesign --verify --deep --strict` and bundle ID/build number checks exited 0.

- `xcrun devicectl device install app` for build 3 exited 0; see `/tmp/frq11-ipad-build3/install.log`.

- `xcrun devicectl device info apps` exited 0; see `/tmp/frq11-ipad-build3/apps.log`.

- `xcrun devicectl device process launch --terminate-existing` exited 0; see `/tmp/frq11-ipad-build3/launch.log`.
