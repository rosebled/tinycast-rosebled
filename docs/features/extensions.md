# Extensions

Two hosts run side by side. The native host owns `Features/Extensions/`: signed `.tcext` bundles,
Debug-only upstream. The legacy JavaScript runtime lives in `Features/RaycastExtensions/` (this
fork's module, restored after upstream removed it): it runs Raycast extensions in JavaScriptCore
under `raycastExtensionsEnabled`, a consent separate from the native host's `extensionsEnabled`.
The `raycast` and `com.raycast` URL schemes are registered again, so `raycast://extensions/…`
command links, Store installs, OAuth callbacks, `raycast://confetti` and `raycast://theme` links
land where 0.22.0 put them (see [deeplinks.md](deeplinks.md)). Menu-bar commands and background
refresh run from the restored host; *Extensions* appears in a backup's list of what it leaves out,
and only *show in launcher* travels. The restored runtime also carries the *Theme* command, which
lists installed Raycast themes and switches slots through `tinycast://theme` links.

## Invariants

- **Everything an extension draws stays in `Features/RaycastExtensions/`.** Views, rows, menus and
  geometry are owned there, never added to `DesignSystem/` or bolted onto `Theme`. Another surface
  may render one as an opaque box, but it never reaches inside one: an extension renders untrusted
  third-party code whose shape we do not control, so it must never force a change on a launcher
  surface.
- **Persisted names never change.** Folders, defaults keys, `extension:` entry IDs and
  `hotkey.extensionCommand.<entryID>` are the 0.22.0 names existing installs already carry.
- **`raycastExtensionsEnabled` is never carried by a backup or a settings.json import.** It is
  seeded once from the legacy `extensionsEnabled` value; see `RaycastConsent`.

## Widgets

A widget is a card drawn above root search: either one an extension supplies — one of Raycast's fixed
templates, refreshing on a schedule of its own — or one of Tinycast's own built-in cards, which live
in `Features/Widgets/` and are no extension's business. The extension half runs and draws its cards —
manifest, install, the JS components, the content model, the host lifecycle and the cards the palette
strip lays out, with the card's host menu (refresh, resize, move, remove, Hide All Widgets, Manage
Widgets), the Manage Widgets window and command, and the Settings › Widgets pane. An extension's
widget is added to the row from the Manage Widgets window or that extension's own settings page
(see [palette.md](palette.md#widget-strip)).

A manifest carries a top-level `widgets` array beside `commands`, and an extension with widgets but no
commands is a valid extension (`RaycastExtensionManifest` still refuses one with neither). Each entry is
`name`, `title`, `description`, `icon`, an optional `interval` and its own `preferences`, which arrive
alongside the extension's in the launch context. `ray build` emits the bundle to `widgets/<name>.js`, so
`ExtensionCatalog.install` copies that folder (never a `.js.map`) and counts a built widget as
installable, the same rule `importableFromRaycast()` applies.

The runtime's `Widget.*` components each render one host node (`Widget.List`, `Widget.List.Item`, …),
with `actions` re-emitted as a `__slot` child exactly as `List` and `Grid` do. Instants (`endsAt`,
`startedAt`, `pausedAt`, a chart point's `time`, its `start`/`end`) cross as epoch milliseconds rather
than `$date`, so a card never parses a string; `Widget.List.Layout` and `Widget.Gauges.Variant` come from
`enums.generated.js` like every other enum.

`ExtensionWidgetContent` is the settled render flattened by template (`list`, `stats`, `gauges`,
`charts`, `media`, `timer`, `status`), capped at twelve items, with colours kept as the extension gave
them. A live card and its saved snapshot decode from the same model. A widget runs a click itself, so
`ExtensionWidgetActions` keeps only the first callback action of the card's and each item's panel, plus
`Media`'s play/pause, next and previous handlers. Copy, open, paste and trash actions are plain callbacks
and run; an action that needs a surface a card lacks (push, a form submit, open-with, quick look, a
snippet or quicklink form) is marked `nonCallback` by the runtime and refused with "Widgets support
callback actions only." Handler ids are session-scoped and stay out of the snapshot.

`ExtensionWidgetManager` runs the cards, modelled on the menu-bar manager: one serial queue of runs, each
booting a fresh `JSContext` for `widgets/<name>.js` with `launchType` background and mode `view` (so a
widget mounts like a view command), settling on the first render whose `isLoading` is false — or an empty
one — then recording the frame and discarding the context. A root that is not a `Widget.*` template fails
at once. A run has 30 seconds, and a timeout ends it and frees the queue; a failure keeps the last
frame and its age, records its reason and backs off through `ExtensionRefreshPolicy.nextDue`. A refresh
never displaces a queued click, and a click jumps the queue. Each placement refreshes
on its widget's `interval` (ten-second floor); a widget with no interval runs only when the row appears or
a click asks. A click starts a fresh session, waits for its first settled render, dispatches the matching
handler, waits for the handler to finish and its last state to commit, and snapshots that, with host
alerts, HUDs and dialogs enabled for the run (the widget still sees `launchType` background). System
sleep ends any run and clears the queue; waking re-arms the schedule. "Hide All Widgets" pauses the
manager the same way sleep suspends it: `setPaused(_:)` ends the run, empties the queue and refuses every
enqueue and schedule, and every frame and placement is kept for the moment it is unpaused.

Pruning waits for both halves of a launch. `synchronize(_:)` marks the scan and `setPlacements(_:)` marks
the row, and only once a scan **and** a row have landed does the manager drop cards whose extension or
widget is gone (through `onDropPlacements`) and frames whose build no longer matches; either can land
first, and the one still to come needs the frames. An empty installed list after a real scan is a real
result and prunes everything.

**The manager owns no row.** The row belongs to `Features/Widgets/` (its cards, order, sizes and Hide All
Widgets), because Tinycast's own built-in cards use the same row. `AppCore` pushes the extension cards
into the manager with `setPlacements(_:)` whenever the row changes, and the manager treats that list
exactly as it treated the store's placements before: runs, schedules, due dates and pruned requests all
follow the pushed list.

`WidgetRowLayout` holds Raycast's size rule: one row on twelve columns, so one card is 12 wide, two
are 3+9, 4+8, 6+6 or the mirror of the first two, three split 4/4/4 or 6/3/3, and four are 3 each. A
stored row that no longer fills the board falls back to an equal split, and a larger or smaller step takes
the nearest arrangement where that one card changes size.

Every card's last frame lives in `extension-widgets.json`, beside `extension-commands.json`, and the row
itself in `widget-row.json`:
channel-local Application Support data, outside the settings file and never in a settings backup. Each
frame records the extension build it came from, so an update discards the frame it replaced.
