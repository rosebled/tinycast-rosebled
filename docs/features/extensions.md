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
