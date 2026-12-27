# Plan: Merge Home into Channels (FRQ-11)

## Context
The user wants one native Channels screen, square tiles readable from a TV, category grouping, and a smooth handoff between touch, mouse, keyboard and remote. The web app is out of scope. Start from the published FRQ-06 app; the guide-clock and recorder changes are separate PRs.

## What Gets Built
- A single Channels destination. Default to Favourites when the current source has an available favourite; otherwise use All channels. Keep the chosen filter when visiting Guide and returning, and fall back to All channels when the last favourite is removed.
- Alphabetical category sections in Favourites and All channels, retaining saved order within each category. Keep the category picker, per-tile actions, Add favourites, and the flat reorder editor. Show all channels at the end of Favourites and its empty state selects All channels and returns to the start.
- Full square tiles with a prominent, high-contrast multiline name, logo above, favourite star at the edge, and accessible full name and favourite status. Category headings replace repetitive tile metadata.

- Autoplay on channel focus or first tap. Channels and Guide share one preview audio setting, on by default and remembered on the device. Both provide the same toggle, which changes the current preview in place. Full-screen audio is independent.
- In Guide, the channel rail and programme grid scroll vertically together. Only gestures started over the programme grid scroll time horizontally.

## Implementation Steps
1. Remove the Home destination and focus stop. Choose the default after loading the source and its favourites; keep Guide selection and ordering independent.
2. Render category sections in a shared adaptive grid. Keep reorder mode flat and all saved ordering keys unchanged. Make the whole tile square and keep preview, playback and return behavior.
3. Track the visible channel used by the last touch, click or directional action so the next arrow continues from it rather than the header. Follow rendered rows across category boundaries. Add visible keyboard/remote focus independent of preview. Make selector options, footer and channel controls reachable with arrows and Enter. Enter activates once; it opens playback on a tile. Preserve first-tap preview and second-tap playback. Restore visible tile focus on return; use the selector when filtering hides it, and the first tile after Show all channels when available. Keep native tvOS focus and do not intercept keys meant for text entry or presented dialogs.

4. Retune the existing preview player as directional focus changes, using its short debounce to avoid opening streams while moving quickly. Expose a reachable Preview audio button and suspend preview playback while the app is in the background or covered by a modal.

## Critical Files
| Location | Change |
| --- | --- |
| `apple/Frequency/FrequencyApp.swift` | Merge destinations, category grid, square cards, focus and actions |
| `apple/Frequency/HardwareKeyboard.swift` | Keyboard routing and single activation across input methods |
| `apple/UITests/FrequencyUITests.swift` | Mixed-input, filtering, order, and playback regressions |

## Verification
Run `pnpm run check`, build all Apple targets, and run native UI tests. Verify tap → arrows → Enter → return on iPhone and iPad, click → arrows → Enter → return on Mac, and Apple TV remote and supported keyboard separately. Test both defaults, last-favourite removal, category boundary rows, picker, footer, reorder, long names, and playback focus restoration. Capture Apple TV and iPhone screenshots with focus visible. Verify Apple TV keyboard on hardware if not testable in Simulator. Update Apple documentation and record environments and gaps without treating simulator layout as physical viewing distance evidence.
