# .rosebled

Everything that makes this fork differ from upstream [abue-ammar/tinycast](https://github.com/abue-ammar/tinycast).
`main` is never edited by hand beyond this folder, `.space/` and `docs/plans/`: it is regenerated as
*upstream's main + [`.space/patches`](../.space/README.md) + these patches*, applied in that one order,
one commit per patch (titled after it, its row as the message), with one commit for `.space/apply.sh`'s
rewrites after the `.space` patches and one final commit with this folder, `.space` and our rewrites.
`.space` was [sermelipharo/tinycast-space](https://github.com/sermelipharo/tinycast-space)'s layer
until 2026-12, when this fork moved to upstream directly (their base stopped following upstream);
their later `.space` changes are copied by hand. `.space/{gate,check-apply,report}.sh` are kept as
they were but unused here.

| File | What it does |
| --- | --- |
| `rebuild.sh` | `rebuild.sh <upstream-sha> <subject>`: checks out the base (refusing one with upstream's Raycast-data cleanup, #2144 without #2160), carries this fork's own files over, runs `.space/apply.sh` (one commit per `.space` patch, then one for its rewrites), applies these patches in name order with `git apply --3way`, one commit each, then commits the rest. `ROSEBLED_CHECK=1` skips the derived files (Linux dry run); `ROSEBLED_REFRESH=1` re-cuts each patch of both sets from its commit so its context and blob ids match today's base (keeping `Tinycast.xcodeproj` hunks once `project.yml` is gone, after upstream #2141). |
| `check.sh` | Dry-runs this checkout's `.space` and `.rosebled` patches on a throwaway worktree of upstream's current `main` (or a given base), before a push. |
| `CHANGES.md` | What this fork adds, written for people installing it: the whole list, one `- **Title.**` entry per feature, not a per-release log. `notes.sh` works out what is new in each release from it. |
| `README.intro.md` | The top of the repository's `README.md`: `rebuild.sh` fills its `<!-- rosebled:changes -->` line with `CHANGES.md` and puts `.space/README.fork.md` (the README `apply.sh` installs) below it. |
| `notes.sh` | `notes.sh <tag>`: prints a release's notes: the `CHANGES.md` entries added or reworded since this fork's previous release (the highest released tag below `<tag>`, compared with that tag's `CHANGES.md` and the entries in that release's published notes, so rewording an entry in both announces nothing), the whole list folded in a `<details>` below them, then upstream's notes. With no earlier `CHANGES.md` to compare, the whole list is shown open. |
| `beta-notes.sh` | `beta-notes.sh <tag> <commit>` (`CANDIDATE=true` for a candidate: a line on the upstream base and the install block only): prints a beta's notes in upstream's beta layout: a line on what it is built from, upstream's *What's Changed* for the same tag, then an install block (channel, version, bundle id, commit, how to switch to Beta). Bare `#123` points at upstream's PR, as in `notes.sh`. |
| `gate.sh` | `gate.sh <base-sha>`: Release build + the `TinycastTests` suite (`xcodebuild test`, read from its result bundle), run by both workflows instead of sermelipharo's `.space/gate.sh`. It blocks when a run leaves no verdict (no results, or `xcodebuild` failing without a failed test), and waives a test that keeps failing only when the same test also fails on `<base>`; one `<base>` lacks (this fork's own) always blocks. |
| `report.sh` | Opens / closes the `rosebled-sync` or `rosebled-release` issue. |
| `scrub.sh` | Run by `rebuild.sh` (not under `ROSEBLED_CHECK`): rewrites `#123`, `owner/repo#123`, `GH-123` and issue / PR URLs to plain "issue 123" in every commit message not on upstream's `main`, then fails if any are left. GitHub posts "referenced this issue" on the cited issue for every new commit SHA pushed, and each rebuild re-pushes the `.space` patch commits (whose messages cite upstream issues) under new SHAs, so without it every sync and release posts on abue-ammar/tinycast's issues. `scrub.sh --check` only checks. |
| `BASE` | The upstream commit `main` was last built from. |
| `move-repo.sh` | One-off (2026-12): re-creates this repository as a fork of abue-ammar/tinycast, since GitHub can't reparent a fork; see `docs/plans/raycast-extensions.md` → *Repo parent*. Dry run unless `RUN=1`. |

Rewrites in `rebuild.sh` (not patches, because they edit `.space`'s own lines): every
`sermelipharo/tinycast-space` in the Swift sources becomes `rosebled/tinycast-rosebled`, so the updater,
About and Changelog read this fork's releases; `README.md` gets `README.intro.md` on top and its Releases and Issues links pointed here; About's "✨ Space Edition" chip says "🌹 Rosebled Edition" and its GitHub label "Rosebled Edition"; the launcher's search prompt uses `textSecondary` instead of `textTertiary` (brighter and crisper, as in Raycast; same size), and the rebuild fails if that line moves.

## Patches

Numbered from `0100` so they never read as `.space`'s.

| File | What it does |
| --- | --- |
| `patches/0100-apple-speech.patch` | Dictation: Apple's on-device `SpeechTranscriber` as a third recognizer (Settings → Dictation → Recognizer), fed from a sample tap on `DictationCapture`, running in the app; live insertion pastes only finalized results. A live transcript bubble above the capsule shows settled and dimmed in-progress words, with Apple only. See `docs/features/dictation.md`. |
| `patches/0101-search-bar-icon.patch` | Launcher: Settings → General → Appearance → *Search bar icon* picks the search bar's leading icon, the built-in magnifier or any emoji from a searchable picker, kept in plain `rosebledSearchBar…` defaults. See `docs/features/palette.md`. |
| `patches/0102-app-menu-rows.patch` | Launcher: the app menu (bottom-left button) grows to fit all its rows and separators, so *Quit Tinycast* is never hidden below the fold (one `visibleRows:` line in `RootPaletteView`). See `docs/features/palette.md`. |
| `patches/0103-compact-theme-gradient.patch` | Launcher: `CompactBarBackdrop` paints a Raycast theme's `SpaceTheme.backdrop` gradient over the compact bar's glass and `panelScrim`, masked to its capsule and buttons, so it stacks as the expanded panel does. Clear with no theme. See `docs/features/palette.md`. |
| `patches/0104-search-text-size.patch` | Launcher: Settings → General → Appearance → *Search text size* draws the search field's query and prompt at *Large* (upstream's 20pt, the default) or *Small* (17pt), scaled by Interface size, through `SearchTextSize` in a plain `rosebledSearchTextSize` default. The bar's height is unchanged. See `docs/features/palette.md`. |
| `patches/0105-compact-quick-ai-hint.patch` | Launcher: the *Quick AI ⇥* hint shows in the compact bar too, since Tab asks Quick AI there as well, fading in once compact shortcuts have slid out (`CompactBarRevealFade`). See `docs/features/palette.md`. |
| `patches/0107-theme-expand-flash.patch` | Launcher: under a Raycast theme, the expanded panel's gradient (`SpaceThemeBackdrop`) appears at once as the window snaps open on the first keystroke, rather than fading in over 0.3 s and showing bare grey glass first; collapsing still fades it out. |
| `patches/0108-release-update-channel.patch` | Updates: recognize the fork’s shipped `com.tinycast.app` bundle as stable, while keeping development and unknown ids out of the updater; retain bundle and signature verification. See `docs/features/updates.md`. |
| `patches/0109-run-in-terminal.patch` | Launcher: a *Run in Terminal* fallback runs the query in a new window of the terminal picked in Settings → Fallbacks (Terminal, Ghostty or iTerm, via `TerminalChoice`), named and drawn after it (*Run in Ghostty*, with its icon), by typing it into a new window over AppleScript (`TerminalLauncher`). See `docs/features/launcher.md`. |
| `patches/0111-update-channel.patch` | Updates: Settings → About → *Update Channel* (`UpdateTrackSection`, below Check for Updates) picks Stable or Beta, saved by the main app as `UpdateTrack` in a plain `rosebledUpdateChannel` default (the pane sends `SettingsAction.setUpdateTrack` and reads `MainAppStatus.Updates.track`, as PR 1966's process rules ask). Beta widens `.stable` to `.stableAndBeta` (`ReleaseChannel.following`), which takes prereleases and releases alike, so the newest version wins and a release that supersedes the installed beta is offered; leaving Beta never downgrades, and drops a cached beta offer at once. The feed is read 100 releases deep. See `docs/features/updates.md`. |
| `patches/0112-rosebled-defaults.patch` | Rename: `RosebledDefaultsMigration` runs in `TinycastLaunch.main()` before either role's `AppCore` is built — its `UpdateCheckStore` already reads `rosebledUpdateChannel` on init — moving each `roseblud*` defaults key the older builds wrote to its `rosebled*` name — an already-written new value wins, then the old key is removed — so the rebrand does not reset the fork's settings. See `docs/migrations.md`. |
| `patches/0116-hide-icloud-sync.patch` | Settings: a build without the iCloud entitlement (every self-signed one) hides the *iCloud Sync* pane, since CloudKit can never run there: `SettingsTab.isAvailable` (new `SettingsTabAvailability.swift`) filters the sidebar (`SettingsSection.availableTabs`) and Settings / `?` search (`SettingsSearchCatalog.availableEntries`, `entries` stays complete), and `SettingsNavigationState` sends a link, restored window or history step to it to General (`availableOrGeneral`). See `docs/features/icloud-sync.md`. |
| `patches/0120-raycast-runtime.patch` | Raycast runtime (fork-owned files only): the JavaScript extension runtime restored from snapshot ba1faade640f4a947273e8fe78e6abc42b674df8 under `Tinycast/Features/RaycastExtensions/`, with `Scripts/raycast-runtime/` and its tests under `Tests/TinycastTests/Features/RaycastExtensions/`. Rename map: ExtensionManager→RaycastExtensionManager, ExtensionCoordinator→RaycastExtensionCoordinator, ExtensionLibrary→RaycastExtensionLibrary, ExtensionCall→RaycastExtensionCall, ExtensionsSettingsView→RaycastExtensionsSettingsView, ExtensionManifest→RaycastExtensionManifest, ExtensionScreen→RaycastExtensionScreen, ExtensionListView→RaycastExtensionListView, ExtensionFormView→RaycastExtensionFormView, ExtensionArgumentsAccessory→RaycastExtensionArgumentsAccessory, ExtensionMarkdownImage→RaycastExtensionMarkdownImage, and the file ExtensionDetailView.swift→RaycastExtensionDetailView.swift. The deleted Zlib framing, `Bundle.installedAppName` and the fitted `name@dark.ext` artwork lookup are restored in-folder; CloudSync references are dropped. The *Theme* command (`RaycastThemeCommand`) and the `raycast://theme` row preview live in-folder too. Persisted names never change. See `docs/plans/raycast-extensions.md`. |
| `patches/0121-raycast-hooks.patch` | Raycast hooks, stages a–e (model and service, launcher and Settings, backup and settings file, deep links and menu bar, themes): the `RaycastExtensions` facade on `AppCore` beside the native host, separate `raycastExtensionCommand` hotkey, launcher-kind and palette-mode cases reading the legacy persisted keys (kind rawValue `extensionCommand`, hotkey `hotkey.extensionCommand.<entryID>`, bound lists from both `boundExtensionCommandEntryIDs` and `boundExtensionCommandIDs`), the runtime's own `raycastExtensionsEnabled` consent seeded once from `extensionsEnabled` and classified out of backups and settings.json (`extensionsShowInLauncher` is the field that travels; the package manager and custom search paths stay excluded), launcher and Settings-process wiring behind one-line calls in upstream files, the restored pane in Release and beside the native pane in Debug, the `raycast` and `com.raycast` URL schemes with `raycast://extensions/…`, OAuth, theme and confetti routing beside the built-in deep links, the *Theme* command's install/publish calls, and 209 restored `Localizable.xcstrings` entries. See `docs/plans/raycast-extensions.md`. |
| `patches/0130-widgets-runtime.patch` | Extensions, part 1 of Raycast widgets (no UI yet): manifests' `widgets` parsed (`ExtensionWidget`) and `widgets/<name>.js` installed, `@raycast/api` 2.16.2's `Widget.*` components in the runtime, a validated `ExtensionWidgetContent` and Raycast's 12-column `ExtensionWidgetLayout`, and `ExtensionWidgetManager` running each card to settled on its interval or on a click, saving its last frame in `extension-widgets.json` (`ExtensionWidgetStore`, not in backups). See `docs/features/extensions.md` and `docs/plans/raycast-widgets.md`. |
| `patches/0131-widgets-ui.patch` | Widgets part 2a: the widget row (`Features/Widgets`: `WidgetPlacement`, `WidgetRowLayout`, `WidgetRowStore` in `widget-row.json`, `WidgetStrip`) under the compact bar and above the expanded list, every Raycast widget template drawn as a card in `Features/RaycastExtensions/UI/Widgets`, and a temporary Add to Row / Remove from Row on each widget in extension settings (via `SettingsAction.setWidgetInRow`). Replaces 0130's `ExtensionWidgetLayout`/`ExtensionWidgetPlacement`. See `docs/features/palette.md#widget-strip`. |
| `patches/0132-widgets-built-in.patch` | Widgets part 3: Tinycast's own cards in the row (`WidgetSource.builtIn`): Calendar (`CalendarStore` through `ScheduleAgenda`: the rest of today, else the next day with events, a second day on a wide card's right half, each day's rows paged two at a time by `ScheduleRowPager`/`PageFlipGesture`, one page per swipe or wheel notch), Note (`NotesStore`), Currency (`CurrencyRateStore`), Weather (`WeatherStore`, keyless Open-Meteo, city from the time zone; Raycast's layout with Now and hour columns, the moon after dark from `is_day`) and Now Playing (`NowPlayingStore`: macOS's Now Playing through `NowPlayingBridge`, the `NowPlayingBridge` target in the native Xcode project (`Helpers/NowPlayingBridge/`, embedded and signed into `Contents/Helpers`), a dylib `/usr/bin/perl` loads, falling back to Spotify and Music over AppleScript, never launched), fed by `WidgetFeedCoordinator` only while a visible palette shows them. Part 2b: a right-click card menu (`WidgetCardMenu`), a Manage Widgets window (`WidgetManagerCoordinator`: the row editable by drag and menu, every widget as a live preview, extension ones run as preview placements while it is open), the *Manage Widgets* and *Toggle Widget Visibility* commands (`widgets.commands`), and a one-page Settings › Widgets (Show Widgets, Manage, Now Playing's source). With cards showing, the compact palette becomes one tinted panel (`CompactWidgetPanel`) holding the search row and the cards. See `docs/features/palette.md#widget-strip`. |
| `patches/0133-widget-package-root.patch` | Widgets: an extension's widget bundle sits in `<ext>/widgets/`, so its `require("@raycast/utils")` never reached `<ext>/node_modules` (Spotify Player, GitHub). `ExtensionRuntime.start` (in `Features/RaycastExtensions/`) takes an optional `root`, `ExtensionWidgetManager` passes the extension's folder, and `__tinycast.start` hands it to `evaluateCommonJS`, which bounds package lookups by it instead of the bundle's folder. |
| `patches/0134-widget-keys.patch` | Widgets on upstream's v0.22 widgets: this fork's row stays and upstream's never draws, its own layout kept empty (`AppCore.startWidgetRowGlue()`). `WidgetRowKeyboard`, behind one-line hooks in `LauncherScreen`, `RootPaletteView` and `PaletteWindowController`, drives the row as upstream's `.widgets` row at flat index 0, with the selected card in `WidgetRowStore.keyboardCard`: ↑ selects a card, ←/→, Return, ⌘K (the card's actions, then the right-click menu's row edits), ⇧⌘↑/↓ pages, ⌘+ / ⌘− resizes. Upstream's World Clocks, Flight Tracker, AI Usage, AI Chat Sessions, CPU, Memory and Network join `BuiltInWidget`, drawn in this row's style (`UpstreamWidgetCard`) from upstream's services on `WidgetCoordinator`, with their pages, Return and ⌘K items in `UpstreamWidgetCards`; `UpstreamWidgetFeed` runs their sources, and one-line hooks point upstream's flight and plan-usage tracking at the row. Settings › Widgets adds upstream's World Clocks, Flight Number and chat-title sections. See `docs/features/palette.md#widget-strip`. |

## Automation

- **`rosebled-sync.yml`**: on every push to `main`, and on a 15-minute schedule that GitHub in practice runs
  hours apart, compares upstream's `main` with `BASE`. On a change, or on a hand-made commit on top of the
  generated one, a Linux job dry-runs the patches; a conflict opens
  the `rosebled-sync` issue and stops. Otherwise an `xcode-27` runner rebuilds `main`, runs `.rosebled/gate.sh`
  (see `gate.sh` above) and
  force-pushes. On failure nothing is pushed.
- **`rosebled-release.yml`**: twice an hour, for upstream's latest release tag not yet released here,
  applies both patch sets to that tag, builds, tests, signs with `Tinycast Cole Self-Signed` and publishes
  the same tag, moving it only from the commit it saw (`--force-with-lease`). A re-release replaces the
  existing release's assets, title and notes in place and never deletes it, so a failed upload leaves
  the previous assets up. The version is upstream's, so a patch change reaches installed copies only with
  the next release (or a manual reinstall from a re-run release). When a tag is refused (it still has
  upstream's Raycast-data cleanup) or blocked, run it by hand with `tag` and `base=main` to build on
  upstream's `main` instead. `verify-signature.sh` runs as is: `.space` patch 0031 drops upstream's
  Developer ID demand for self-signed builds.
- **`rosebled-beta.yml`**: twice an hour, takes upstream's newest beta (`vX.Y.Z-beta.N`, a prerelease on
  abue-ammar/tinycast; sermelipharo publishes none) and releases it here as the same tag. It skips a beta
  already released here, one superseded by upstream's newest release, and waits while `main` is not a
  generated build or its `.rosebled/BASE` does not yet contain the beta (GitHub's compare API). It then
  builds that exact `main` commit, already tested by the sync's `gate.sh`, as upstream versions betas
  (`MARKETING_VERSION` the tag, build number its beta counter), signs it, and publishes
  `Tinycast-<version>.dmg` and `.zip` as **Tinycast Beta `<version>` · Rosebled Edition**, a prerelease and never
  Latest, as upstream does. Unlike upstream's separate *Tinycast Beta* app, the bundle id and name stay
  `com.tinycast.app` / *Tinycast*: patch 0111's *Update Channel* picker lets one app follow either stream.
  The tag moves only from the commit it saw, a re-release edits the prerelease in place, and a failure
  opens the `rosebled-beta` issue. Run it by hand with `tag` to re-release one. Scheduled runs publish
  only while the repository variable `ROSEBLED_BETA_SCHEDULE` is `on`. Run it by hand with `candidate`
  to release the current generated `main` with no upstream beta behind it, as `v<next patch>-beta.<N>`
  (N below 100, after this fork's last candidate of that version, so never one of upstream's counters):
  the Beta channel keeps it until a higher version comes out.

**Nothing here posts upstream.** Every workflow writes only to this repository, and reads upstream
through read-only API calls and fetches. Commit messages lose their issue references in `scrub.sh`, so no
pushed commit lands on an upstream issue's timeline. A beta's tag points at a commit `main` already
carries; a release's at commits `rebuild.sh` scrubbed. Release notes keep upstream's credits and links.

Upstream's workflows come back with every sync, so they stay **disabled in this repository's Actions
settings**.

Secrets: `ROSEBLED_PUSH_TOKEN` (fine-grained token for this repository: Contents + Workflows read/write),
`SIGNING_P12_BASE64` and `SIGNING_P12_PASSWORD` (the `Tinycast Cole Self-Signed` identity; never
rotate it casually, since installed copies only accept updates signed with the same certificate).

## Changing a patch

1. Start from the current `main`; each patch is a commit there.
2. Change the code on top (for a new patch, on top of `main`), commit, and cut the file:
   `git diff --full-index <from> <to> -- . ':!Tinycast.xcodeproj' ':!Tinycast/Resources/RaycastRuntime.generated.js' ':!.rosebled' > .rosebled/patches/01NN-name.patch`
3. Add or update its row above and its user-facing line in `CHANGES.md`, run `.rosebled/check.sh` (a dry run on a throwaway worktree of
   upstream's current `main`), then commit and push. The push starts the sync, which rebuilds `main` with it.

Shape patches the way [`.space/README.md`](../.space/README.md#changing-the-patch) explains: new code in
new files, hunks in upstream files kept to a hook of a line or two, `extension`s after a type for
`private` members, no long SwiftUI modifier chains, no wall-clock timing in tests.
