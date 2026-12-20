# Plan: Raycast extension widgets in root search

Status: draft, nothing built. Read [docs/features/extensions.md](../features/extensions.md) (invariants,
menu bar commands) and [docs/features/palette.md](../features/palette.md) (selection invariant) first.

## What Raycast shipped

Raycast 2.16 (Dec 10, 2026) added **Widgets**: up to four cards above the root-search results, added,
resized and rearranged in a `Manage Widgets` command. The extension API is public in
`@raycast/api` 2.16.1 (`types/index.d.ts`, `namespace Widget`):

- **Manifest:** a top-level `widgets` array beside `commands`, names unique across both. `ray build`
  compiles `src/widgets/<name>.tsx` to **`widgets/<name>.js`** (tools go to `tools/`); commands stay at
  the root as `<name>.js`. Same CommonJS, same externals.
- **Templates only.** "Raycast owns card size and layout: pick the template that fits the content.
  Arbitrary layouts are unsupported." Seven: `Widget.List` (+`Item`, layout `tiles` | `rows`),
  `Widget.Stats` (+`Item`), `Widget.Gauges` (+`Item`, variant `ring` | `dial`), `Widget.Charts`
  (+`Item`, numbers or timed `Point`s), `Widget.Media` (timestamped playback state), `Widget.Timer`
  (`endsAt` countdown or `startedAt` stopwatch, host ticks it), `Widget.Status`. Plus
  `Widget.EmptyState` as a child of any but `Status`. Up to twelve items; a card pages through at most
  four pages, items per page set by card width.
- **Props every template shares:** `isLoading` (required: "a snapshot run finishes on its first render
  with `isLoading={false}`") and `actions` (an `ActionPanel`; first action is primary). Items take
  `id` (stable, required when they have actions) and their own `actions`. Push and form actions are not
  supported; navigation is `launchCommand`.
- **Lifecycle:** "Raycast keeps visible widgets running and refreshes hidden widgets at their manifest
  interval." `environment.launchType` is always `Background`. Hidden workers stop after a grace period
  or once their refresh settles; "the last complete display remains visible while new data loads".
  Dialogs and interactive OAuth only from an explicit widget action.

## What Raycast's app actually does (2.16.2, read from the bundle Dec 11)

Raycast 2.x is a web frontend plus a Node backend, so this comes from the shipped JavaScript
(`backend/index.mjs`, `frontend/widget-root-search-*.js`, `api/node_modules/@raycast/api`).

- **Runtime:** a widget launches through the same path as a view command (`entryPointType: "widget"`,
  `launchType: "background"`, unattended); the reconciler emits `ray-widget-*` elements in the normal
  `navigationStack.body` model. The backend then flattens that tree into a plain `content` JSON with a
  `template` field (`list`, `stats`, `gauges`, `charts`, `media`, `status`, `timer`), validated by a
  schema (12 items max, `color`, `isStale`, `tooltip` per item). The frontend only draws that JSON.
- **Settled:** first render with `isLoading: false`, or an empty render. Refresh times out after 30 s.
- **Visible vs hidden:** visible cards keep a live session; when hidden, the session stops after 5 s
  with no pending action. Hidden cards refresh on the manifest `interval` (`<n>s|m|h|d`, floor 10 s,
  the menu-bar format), skipped while visible or mid-action. Everything stops on system sleep.
- **Last frame and replay:** while a new session loads, the last complete content stays drawn, and a
  click on it is queued and replayed against the matching callback in the new session.
- **Snapshot cache:** `CACHE_DIR/widget-cache/<sha256(id)>.json` holds `{content, title, subtitle,
  updatedAt, digest}`; the digest is the build's, so an extension update discards stale snapshots.
  Written at most every 5 s.
- **Actions:** only callback actions (`type: "action"`); anything else throws "Widgets support
  callback actions only." Only the **first** action of a card's or item's panel is kept, and runs on
  click. Media gets `onTogglePlayback`/`onNext`/`onPrevious`. There is no extension action panel; the
  card's menu is host-owned: Open, Refresh Widget, Configure Widget, Make Larger/Smaller, Move
  Left/Right, Remove Widget, Hide All Widgets, Manage Widgets.
- **Layout:** one row on a 12-column grid, spans `3 | 4 | 6 | 8 | 9 | 12`, always filling the row:
  1 card = 12; 2 cards = 3+9, 4+8 or 6+6; 3 cards = 4+4+4 or 6+3+3; 4 cards = 3 each. So four max.
  Items shown also scale with span (e.g. weather hourly 3/6/8).
- **Keyboard:** cards are in the selection. ↑ from the first result selects a card, ←/→ moves between
  cards and their items, ↓ or next-section returns to results. ⌘⌥1…9 opens card *n* from anywhere,
  with number badges while the modifiers are held; with a card selected, number keys open its items.
- **Activation:** stored per widget (`activatedAt`). Each extension's settings page lists its widgets
  with a live preview and Add/Remove; required preferences put the card in a "Set Up Extension" state.
- Raycast's own cards (weather, schedule, now playing, notes, AI usage, flights, memory) are native
  providers with extra private templates (`weather`, …), not built on the public API.

## Why it fits Tinycast

Menu bar commands already do the hard half: a background `JSContext` on the transient lane, interval
refreshes from `ExtensionMenuBarManager`, a settled render saved as a plain-value snapshot
(`ExtensionMenuBarSnapshot`) so an idle item holds no JavaScript, and a fresh context when the user
interacts. A widget is the same lifecycle with a different native surface: cards in the palette instead
of an `NSStatusItem`. The fixed templates match the extensions rule that untrusted code never dictates
launcher geometry.

## Work items

### 1. Manifest and install
- `ExtensionManifest`: parse `widgets` (`name`, `title`, `description`, `icon`, `interval`, any
  preferences) into a new `ExtensionWidget` model. `init` currently returns `nil` when `commands` is
  empty; allow a widgets-only extension.
- `ExtensionCatalog.install` / `importableFromRaycast` / the Store and GitHub paths: count built widgets
  (`widgets/<name>.js`) as installable, and copy the `widgets/` folder. Today only root `<command>.js`
  files are copied and an extension with none throws `noBuiltCommands`.
- Check that the Store's prebuilt archives carry `widgets/` once authors rebuild on 2.16.

### 2. JS runtime
- Bump `Scripts/raycast-runtime` to `@raycast/api` 2.16.x and regenerate `enums.generated.js`
  (`Widget.List.Layout`, `Widget.Gauges.Variant`).
- `src/api/components.js`: add `Widget` and its members as shim components. Item and card `actions`
  re-emit as `__slot` children like every other element prop.
- Boot a widget entry the way `menu-bar` commands boot, with `launchType: Background`, and report
  "settled" on the first commit whose root has `isLoading: false`.
- Regenerate `RaycastRuntime.generated.js`.

### 3. Host lifecycle
- New `ExtensionWidgetManager` (sibling of `ExtensionMenuBarManager`, reusing its scheduling and
  deadline code where it can be shared without editing upstream lines heavily):
  - hidden widgets: refresh at `interval`, run until settled, snapshot, release the context;
  - visible widgets (palette open, empty query): keep one live context per shown widget, capped at
    four, released after a short grace period when the palette hides;
  - snapshots persist (like menu-bar records in `extension-commands.json`, excluded from backups) so the
    strip draws instantly at launch without JavaScript.
- **v1 simplification:** no live contexts at all. Every refresh and every click runs a fresh session
  to settled and shuts it down (a click waits for the first render, then dispatches the primary
  handler, Raycast's replay path). Live visible sessions can come later if refreshes feel slow.
- Budget: the transient lane is serialized today. Decide whether four live widgets share it
  round-robin or get their own lane; measure memory per context (~7 ms boot, check RSS).
- `Widget.Timer` and `Widget.Media` progress advance natively between samples; JS is not ticked.

### 4. Native cards
- New `Features/Extensions/UI/Widgets/` with one SwiftUI view per template plus `EmptyState`, built from
  `RenderNode` and from the saved snapshot (same decoder). Paging by width as the types document.
- Card widths: copy Raycast's 12-column spans and fill rules (see above); one row, four cards max.
- Actions: keep only the first callback action per card and item, run on click, and reject other
  action types like Raycast does. Right-click on a card opens a host-owned menu (open, refresh,
  configure, resize, move, remove, hide all, manage), not the extension's `ExtensionActionsPanel`.
- Draw from a flattened, validated `content` model like Raycast's rather than from `RenderNode`
  directly, so live renders and saved snapshots share one decoder.

### 4a. Visual direction (from Raycast's marketing shots, Dec 11)
Aim for the same design language in Tinycast's own tokens and assets, not a pixel copy:
- **Cards:** a fill one step lighter than the panel, no border, corner radius concentric with the
  panel's (`Radius.panel` 26 → about 16, like `Radius.roomCard`), generous padding, one fixed card height.
- **Two-level type:** one large semibold hero value (`10°`, `36%`, `SOF ✈ LON`, a track title), then
  muted secondary lines. No third level.
- **Text leads, graphic trails:** hero text on the left, one supporting visual on the right
  (artwork, ring gauge, weather symbol, sparkline).
- **Colour only where it means something:** red/green for a change, small dots tying a stat to its ring
  segment, a status glyph. Everything else greyscale.
- **Charts:** a thin line over a gradient fill that fades to clear, no axes or grid.
  **Gauges:** thick concentric arcs with round caps on a grey track.
- **Paging:** small vertical dots on the trailing edge when a card has more items.
- **Media:** a round white play/pause button and rounded square artwork.
- Light mode needs its own branch for every new colour (dark stays the baseline per `Theme.Colors`).

### 5. Palette placement and settings
- A widget strip above the empty-query sections (Favorites, Meetings, Suggestions), hidden while a query
  is typed and in the compact palette.
- Keep the flat-selection invariant: the strip takes no selection index in v1 (mouse only, see Decisions).
- `Manage Widgets` command and a Settings pane: add up to four, reorder, choose size, per-widget
  preferences. Like Raycast, also list an extension's widgets on its settings page with a preview and
  Add/Remove, and show a "set up" card when required preferences are missing. New prefs need `SettingsFileKey` + schema, backup coverage, search keywords and strings
  in all eight languages.

### 6. Built-in cards (v1, same look, own views)
- AGENTS.md forbids built-in surfaces from building on extension views, so built-in cards get their own
  views outside `Features/Extensions/`, following 4a and sharing only `Theme` tokens. Duplication is
  the accepted trade.
- Render Tinycast's own data in the same layouts so the strip is useful before Store extensions
  ship widgets: next meeting (`Status`/`List`), currency rates via `CurrencyRateStore` (`Stats`), and
  clipboard or notes (`List`).

### 7. Docs and tests
- `docs/features/extensions.md`: a "Widgets" section; list anything left out (e.g. card sizes) under "What isn't
  supported yet". `docs/features/launcher.md` / `palette.md`: the strip and its selection rule.
- Tests: manifest parsing (widgets-only, duplicates), install copying `widgets/`, runtime settles on
  `isLoading: false`, snapshot round-trip, selection mapping with and without the strip.

## Patch shape

This is large. Per FORK.md, keep it as new files plus small hooks: the manifest/catalog edits, one
palette hook for the strip, one runtime component export. Split it into two patches
(runtime + host lifecycle, then UI). Fork-only, so these hooks are ours to rebase whenever
sermelipharo touches the same files.

## Decisions (Dec 11)

- **Card sizes:** copy Raycast exactly: one row, 12-column spans, the fill rules above, four cards max.
- **Built-in and extension cards together, like Raycast:** Raycast 2.16 shipped its own cards on the
  same day as the extension API, and its built-ins use extra layouts extensions can't. Tinycast does
  the same: built-in cards (item 6) and extension cards (items 1–4) both ship in v1, the built-ins in
  their own views with layouts of their own. No flights or AI-usage cards.
- **Mouse only in v1:** the strip takes no selection index and no ⌘⌥ digits; click runs the primary
  action, right-click opens the host menu. Keyboard access (Raycast's ↑ into the strip, ←/→, ⌘⌥1…9)
  is a later patch.
- **Fork-only:** a `.rosebled/patches` patch, not offered to sermelipharo. Keep it as new files plus
  small hooks so it survives their changes.
- **Store demand is real:** on Dec 11, about 78 extensions in `raycast/extensions` already ship
  widgets, among them Spotify Player, Linear, GitHub, Things, Apple Reminders, OmniFocus, Tailscale,
  WakaTime, Stock Tracker and Granola. Build the extension half in v1, not later.

## Open questions

None left. Next step: cut the first patch (manifest + runtime + host lifecycle).
