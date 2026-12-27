# Session Handoff

## Verified Now

- What is currently working: Live muted Mac playback advanced before and after a switch with the saved XC agent. Portal and guide returned 200.
- What verification actually ran: ./init.sh 73/73, redacted Playback logs, bounded stream checks, native versus saved-agent AVPlayer comparison and two-channel ChannelPlayback test.

## Changed This Session

- Code or behavior added: Diagnosis only. No change to provider, channel list, agent or player.
- Infrastructure or harness changes: Temporary Swift diagnostics built under ignored apple/.build/review and removed after testing. FeedCheck from the earlier session retained.

## Broken Or Unverified

- Known defect: The service intermittently returned 403 on video and 777 for a linked HLS request even after sign-in succeeded.
- Unverified path: Specific channels the user saw fail, sustained viewing, in-window video rendering and provider guide completeness.
- Risk for the next session: One simultaneous connection allowed. Run tests sequentially. Do not print credential-bearing URLs, account metadata or playlist contents. GitHub login mismatch and existing AGENTS.md edit.

## Next Best Step

- Highest-priority unfinished feature: FRQ-06 playback reliability for the intended service.
- Why it is next: Live HLS now proven on samples with and without the explicit agent. No consistent explanation for earlier failures.
- What counts as passing: Match a reported channel and time to the player and service status. Verify clock and picture on that channel.
- What must not change during that step: Keep the saved user agent and credentials, per-source favourites, selection and ordering. Preserve simulator data.

## Commands

- Startup: pnpm run mac or pnpm run mac:watch
- Verification: ./init.sh; on this Mac use apple/.build/review/FeedCheck with private output filtered per progress notes.
- Focused debug command: Filter macOS logs for the Frequency Playback category, showing only times, formats, status codes and playback state.

## Session log

- ./init.sh passed 73/73, lint and typecheck. GitHub login mismatch. FRQ-06 approved. Mac redacted Playback logs show repeated -1102, -12667, HLS to TS fallback and no playback. XC guide HTTP 200 with custom agent.
- Temporary ignored StreamDiag built and requested access to the saved XC account via existing XCKeychain.load(). Process blocked on SecItemCopyMatching pending user approval. Awaiting reply. XC sign-in and live lineup also returned HTTP 200 with custom User-Agent.
- apple/.build/review/StreamDiag returned matching saved provider with custom agent, 2791 selected. HLS redirected to another host and returned 200, linked request HTTP 777 HTML. Direct .ts returned HTTP 403 HTML. No credentials printed. Investigating rejection stage.
- Read-only local FeedCompare: intended account HTTP 200 active, unexpired, 0/1 in use, HLS and TS listed. First channel returned 200 HLS then HTTP 777, TS 403. Another channel HTTP 403. The saved override equalled the app default, so no independent comparison was made in that run.
- Muted apple/.build/review/PlayerCompare: confirmed the configured string equals Frequency’s default. Same selected channel advanced >2s over 3s with both the configured override and AVPlayer native agent, 12s apart, no item errors. Live playback intermittent, not a consistent agent failure. Local JSON has empty agent and saved XC used Frequency/1.0.
- apple/.build/review/FeedCheck saved source: sign-in accepted and the actual ChannelPlayback preview clock advanced >1s in 2s on the first saved channel. Mac app log contained earlier rapid preview requests and CoreMedia HTTP 403 and 777. No verified root cause yet.
- apple/.build/review/ChannelSwitchCheck passed. Using the saved account and real ChannelPlayback muted preview, first saved channel and separate news selection each advanced 10+ seconds in 15s and 12s, respectively. HLS only with no player error or retries. This did not establish why the earlier service requests were rejected.
- The diagnostic processes completed and the four temporary checks and binaries were removed. FRQ-06 remains in progress. No code or saved account changes.
- 31b7d42 recorded FRQ-06 live provider status and muted playback evidence in the session handoff, feature tracker and progress log. git diff --check passed and local portal and username were absent.
