# Held for the Raycast runtime (patches 0120/0121)

Parts of `.space` and `.rosebled` patches that need the old JavaScript runtime, set aside while the
base moved to upstream after #2141/#2143 (docs/plans/raycast-extensions.md). The runtime is back as
`.rosebled` patches 0120 (the runtime itself, fork-owned files) and 0121 (hooks in upstream files);
what each held item became:

- `0004, 0008, 0009, 0013, 0022, 0023`: runtime fixes; already in the runtime snapshot from
  `ba1faade` (0120). Their held patch files are deleted.
- 0014, all of it: `0014-extension-ui-parity-runtime.patch` (⌘↵ second action, Form autoFocus,
  `ExtensionScreen` not `Equatable`) was already in the snapshot; the iconcache half's
  `name@dark.ext` artwork lookup lives in the restored runtime's own `ExtensionIconCache` in 0120,
  with its tests. Both held files are deleted.
- `0011-raycast-themes-runtime.patch`: the runtime edits (`components.js`, `ExtensionHostBridge`
  theme/confetti forwarding, `ExtensionActionsPanel`, `ExtensionImage`) were already in the
  snapshot. `RaycastThemeCommand.swift` and `RaycastThemeLinkPreview` live in 0120 under
  `Features/RaycastExtensions/`; the four calls in `RaycastThemeSwitching.swift` (`install()` in
  `SpaceTheme.start()`, `publish()` in `select`/`add`/`remove`) and the preview's
  `RootPaletteView` modifier are one-line hooks in 0121. Outside `raycast://theme` links (ray.so,
  Theme Studio) work again with the restored `raycast` scheme (0121 stage d). The held file is
  deleted.
- 0001 (alias + Space): resolved in 0121 stages a–b — `aliasJump` covers Raycast commands beside
  the native ones, and the `!vm.isControlListOpen` guard in `aliasKeyPress` is back with the
  restored control list.
- 0006 (inline alias/shortcut editing): resolved in 0121 stage a — upstream's `AppEntry.hotKeyAction`
  now covers the Raycast kind (reading the legacy persisted keys), and `InlineEntryEditor` delegates
  to it, so a Raycast command's row edits its shortcut again.
- 0007 (confetti): resolved in 0121 stage d — `raycast://confetti` fires with the restored
  `raycast`/`com.raycast` schemes; the bridge forwarding was already in the snapshot.
- `.rosebled/held/0113–0118`: the widget patches, restored on the refresh to upstream `d86200bc`
  as `.rosebled` 0130–0134 (0130 widgets-runtime, 0131 widgets-ui, 0132 widgets-built-in,
  0133 widget-package-root, 0134 widget-keys), adapted to `Features/RaycastExtensions/` and the
  `Raycast*` names, and coexisting with upstream's #2162/#2164/#2165 widget features (upstream's
  layout stays empty, our row shows in Compact Mode). 0115's Now Playing helper is the native
  project's `NowPlayingBridge` target (`Helpers/NowPlayingBridge/`), embedded signed into
  `Contents/Helpers`. The held files are deleted.

## Retired (upstream now does it)

- 0024 (currency fetch race): upstream #2170 rewrote `CurrencyRateStore`; requests are shared per feed,
  so an older fetch can no longer overwrite a newer one.
