# Held for the Raycast runtime (patches 0120/0121)

Parts of `.space` and `.rosebled` patches that need the old JavaScript runtime, set aside while the
base moves to upstream after #2141/#2143 (docs/plans/raycast-extensions.md, step 2). They come back
with the runtime, as hooks in 0121 or already inside the restored files in 0120.

- `0004, 0008, 0009, 0013, 0022, 0023`: runtime fixes; already in the runtime snapshot from `ba1faade`.
- 0014, all of it: `0014-extension-ui-parity-runtime.patch` (⌘↵ second action, Form autoFocus,
  `ExtensionScreen` not `Equatable`; in the snapshot) and `0014-extension-ui-parity-iconcache.patch`
  (`name@dark.ext` artwork): upstream deleted `IconCache.artwork(atPath:)` with the runtime, so the
  dark-variant lookup goes into the restored runtime's own image loading in 0120.
- `0011-raycast-themes-runtime.patch`: the *Theme* command (`RaycastThemeCommand.swift`), its four calls
  in `RaycastThemeSwitching.swift` (`install()` in `start`, `publish()` in `select`/`add`/`remove`),
  `RaycastThemeLinkPreview` and its `RootPaletteView` modifier, and the runtime edits (`components.js`,
  `ExtensionHostBridge` theme/confetti forwarding, `ExtensionActionsPanel`, `ExtensionImage`).
  Outside `raycast://theme` links (ray.so, Theme Studio) also wait for 0121 to restore the `raycast` URL
  scheme; *Import Link from Clipboard* works without it.
- 0001 (alias + Space): its `.extensionCommand` case in `aliasJump` now reads upstream's native commands
  (`ExtensionCommandID`, `core.extensionCoordinator.command(for:)`); 0121 extends it to Raycast commands
  if they don't go through that lookup. The `!vm.isControlListOpen` guard in `aliasKeyPress` went (upstream
  removed the property in #2143); 0121 restores it if the runtime brings its control list back.
- `.rosebled/held/0113–0118`: the widget patches, re-cut on 0120/0121 as 0130–0134.
- 0006 (inline alias/shortcut editing): `InlineEntryEditor.hotKeyAction(for:)` lost its fallback to
  `.extensionCommand(entryID:)` (upstream's `AppEntry.hotKeyAction` now covers native commands); 0121
  adds the Raycast command's hotkey action back there.
- 0007 (confetti): `raycast://confetti` needs the `raycast` URL scheme back (removed upstream in #2143); 0121 restores the schemes. `tinycast://` confetti and the system action work without it.

## Retired (upstream now does it)

- 0024 (currency fetch race): upstream #2170 rewrote `CurrencyRateStore`; requests are shared per feed,
  so an older fetch can no longer overwrite a newer one.
