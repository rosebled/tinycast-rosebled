# Plan: keep Raycast extensions after upstream drops them

Status: draft, nothing built; reviewed 2026-12-20 by model:antigravity_extra/gemini-4-neon `medium`
and model:codex/gpt-6.3-astra `low`, findings folded in. Decided 2026-12-20: **both, in phases.**
Phase 1 carries the old JavaScript runtime as this fork's own module so sync can resume. Phase 2 tries
a Raycast bridge built as native `.tcext` bundles once upstream's native host settles. Until phase 1
lands, the sync, release and beta workflows stay disabled and `BASE` stays at sermelipharo `ba1faade`
(upstream `78ad5a9`, v0.22.0).

## Since the draft (checked 2026-12-23)

Upstream `main` is 31 commits past `78ad5a9` (now `847f0606`); sermelipharo is still on `ba1faade`, and
their issue 42 is open with no replies.

- **#2160 (`bbcb7b16`) removed the cleanup.** No launch dialog, file sweep or update pause any more, and
  `LauncherRankingStore`, `SettingsFileRepository`, `BackupApplier` and `SettingsBackup+Stores` no
  longer filter old extension data; `Tinycast/Migrations/` is gone. Old installs stay on disk. So
  **0119 is dropped** as long as the base never sits between `7a4d6d19` (#2144) and `bbcb7b16`, and the
  Phase 0 "disposable home" rule only applies to builds in that range.
- **Upstream tags can still contain the cleanup.** `v0.23.0-beta.159` predates #2160, and the PR asks
  maintainers to cut stable 0.23.0 from beta 159's source. `rosebled-release.yml` builds on upstream's
  release tag, so for any tag that lacks `bbcb7b16` either release from our `main` (as we did for
  v0.22.0 with `base=`) or skip the tag. The beta workflow must not build on beta 159 either.
- **Native extensions in the widget row.** #2162 (Debug only: native extension lists as widget
  cards, saved in `WidgetLayout`), #2164 (empty-widget prompts) and #2165 (Compact Mode shows widgets)
  touch the same code as 0115 and 0118, so those patches will need more re-cutting than #2141's moves alone.
- #2163 (Markdown, detail and list previews for native extensions) changes shared detail/Markdown
  views that the restored runtime may reuse; check it during the hook inventory.

## What upstream did (abue-ammar/tinycast, Dec 18–19)

| PR | Commit on `main` | What it does to us |
| --- | --- | --- |
| #2141 | `bb0f014c` | Native Xcode folders (`PBXFileSystemSynchronizedRootGroup`) and local Swift packages (`Packages/CalculatorEngine`, `Packages/SyntaxHighlighting`); **deletes `project.yml`** (no more XcodeGen); hundreds of files move. Every patch here needs a re-cut, whatever we choose. |
| #2142 | (not on `main`) | Merged `main` *into* the `native-extensions` branch; arrived on `main` with #2143. |
| #2143 | `c5328552` | **Removes the JS runtime**: 371 files (98 added, 105 deleted, 165 changed, 3 renamed), −41.9k lines. Deleted: `Features/Extensions/{Model,Service,UI,Settings}`, `Scripts/raycast-runtime`, `Resources/RaycastRuntime.generated.js` (and its `Package.swift` resource), the JIT entitlement, and the `raycast` and `com.raycast` URL schemes. Adds the native host: `.tcext` bundles running as their own processes and sending List/Grid/Detail/Form/MenuBar trees over a generated wire protocol (`Model/Protocol/*.generated.swift`). `ExtensionBundle.available` returns bundles **only in DEBUG with Developer Mode on**. |
| #2144 | `7a4d6d19` | **Deletes Raycast extension data**: at launch (`TinycastApp`: preferences, packages via `LegacyExtensionFiles`), and through `LegacyExtensionMigration` in launcher ranking (`LauncherRankingStore.swift:51`), `settings.json` import (`SettingsFileRepository.swift:81`, which rewrites the file), and backup restore (`BackupApplier.swift:125`, `SettingsBackup+Stores.swift:167–181`); with iCloud Sync on, the records across the whole account. Release shows a *Coming Soon* Extensions pane. |
| #2145 | `ecfc0e96` | Tests reorganized by feature (`Tests/TinycastTests/Features/...`). Our patches' tests move too. |
| #2148 | `b20ff2ff` | Launch dialog before the cleanup: *Keep* downgrades to 0.22.0 and pauses update checks until 2027-02-01; *Remove* runs #2144. |

Upstream's roadmap lists TinycastKit (Swift SDK), a CLI packer and a store with 50 native
extensions as in progress, with 2027-02-01 as the target date. None is public yet.

sermelipharo is blocked on the same commits (their issue 42: `0001-alias-space` no longer applies on
`c5328552`). Eight of their `.space` patches touch the JS runtime: 0004, 0008, 0009, 0013, 0014, 0022,
0023 fix it, and **0011 (Raycast themes)** also edits `components.js`, `ExtensionHostBridge`,
`ExtensionActionsPanel` and `ExtensionImage`, and its theme command writes into the extensions folder.
We don't expect them to restore the runtime.

## Our base

Today every workflow builds on sermelipharo: `rosebled-sync.yml` and `rosebled-release.yml` take
sermelipharo's `main` and tags; only `rosebled-beta.yml` reads abue-ammar/tinycast directly, and it
waits until our `main` (built on sermelipharo) contains the beta. sermelipharo's own `space-sync.yml`
and `space-release.yml` (upstream + `.space/patches`) are in the tree but disabled here.

Since sermelipharo won't carry the runtime, phase 1 **moves our base to upstream directly**:
`main` = abue-ammar/tinycast `main` + `.space/patches` (taken over from sermelipharo) +
`.rosebled/patches`, applied by one loop. Once the switch is proven (below, with all 27 `.space`
patches intact), go through them and drop any Cole doesn't use, as separate commits that record the
behavior each removes: each kept patch is one more to re-cut every time upstream moves. The switch
touches:

- **`rebuild.sh`:** add `.space` to `OWN` (upstream's checkout has no `.space`, so it would be wiped);
  one patch loop over `.space/patches` then `.rosebled/patches`, both folders excluded from patch
  commits; `ROSEBLED_REFRESH=1` re-cuts both sets. Exactly one authoritative application order,
  written in `.rosebled/README.md`.
- **XcodeGen is gone after #2141.** `derive()` in `rebuild.sh` and `.space/apply.sh` run
  `xcodegen generate` when a patch adds files; run it only while `project.yml` exists (the proof on
  `78ad5a9`), and after #2141 rely on synchronized folders. Refresh currently excludes
  `Tinycast.xcodeproj`, so patches that need real project edits (new targets, resources, exclusions,
  build phases) would lose them: keep `project.pbxproj` hunks in the patch on refresh. 0115's widget
  helper (target membership, exclusions, packaging, now in `project.yml`) must be ported to the
  native project and checked inside the finished Release bundle. Keep the runtime JS generation as
  its own derive step.
- **`.space/apply.sh` does more than apply patches**, and each step must be kept or replaced:
  the upstream releases URL rewrite (point it straight at `rosebled/tinycast-rosebled` and assert the
  updater's feed URL in a test), `README.fork.md` → `README.md` / `README.upstream.md` (which
  `rebuild.sh` then wraps with `README.intro.md`), the `SystemActionTests` catalog-count relaxation
  (path moves with #2145), and the `Theme.swift` `static let … = ramp(…)` → `static var` rewrite that
  0011's live theme redraw needs.
- **`check.sh`** carries `.space` too and dry-runs both sets on a throwaway worktree of the upstream base.
- **`gate.sh`** compares with an upstream base; its waivers still work as is.
- **Workflows and notes:** `rosebled-sync.yml` and `rosebled-release.yml` take upstream's `main` and
  tags; `BASE` names an upstream commit; `.space/UPSTREAM` goes away (`rosebled-beta.yml` reads
  `BASE` and a new generated-commit subject instead of `tinycast-rosebled: on space …`). The release
  job's "refresh notes from sermelipharo" step becomes dead and goes; `notes.sh` and `beta-notes.sh`
  stop citing sermelipharo, and comparisons with earlier releases (built on sermelipharo) still work.
- sermelipharo's later `.space` fixes are no longer picked up automatically. A secondary
  `rosebled-space-watch.yml` (scheduled, read-only) diffs their `.space/patches` against ours and
  opens or updates one issue listing new, changed and removed patches, so we copy what's wanted by hand.

### Repo parent (decided 2026-12-23)

Cole wants GitHub to show the fork as a fork of `abue-ammar/tinycast`, not sermelipharo. GitHub can't
reparent a fork, so after the base switch is proven:

1. Cole asks GitHub to detach `rosebled/tinycast-rosebled` from its fork network (Support, or
   Settings → *Leave fork network* if offered). Can't be undone; Support can take days, so it can
   start now in parallel.
2. `.rosebled/move-repo.sh` (dry run by default, prints every step) forks `abue-ammar/tinycast` as
   `tinycast-rosebled-next`; pushes `main` and all tags; copies every release (tag, title, notes,
   prerelease flag, DMG/ZIP); sets secrets (fresh `.p12` exported from the `tinycast-signing`
   keychain, `ROSEBLED_PUSH_TOKEN`); enables Actions with all workflows disabled; copies homepage
   and settings; optionally transfers issues.
3. Swap names: old → `tinycast-rosebled-old` (then archived), `-next` → `tinycast-rosebled`. The
   updater reads releases by name (`ReleaseFeed.swift`), so the new repo must hold every release
   before it takes the name. Confirm the updater compares versions, not publish dates.
4. Verify: releases API matches the old list, in-app Check for Updates sees the feed, `gh repo
   set-default`, `origin` URL unchanged; then update FORK.md (issue numbers, remotes).

**Proof (done 2026-12-23, uncommitted):** `rebuild.sh`, `check.sh`, `apply.sh`, the three workflows, `notes.sh`, `beta-notes.sh` and `.rosebled/README.md` switched; on `78ad5a9` the app tree equals `main` `1b446b31` and the `.space` layer equals sermelipharo's `ba1faade`; a `ROSEBLED_REFRESH=1` build changed no patch and rebuilt identically. Reviewed by Neon and Astra; their findings fixed. `rebuild.sh` refuses bases between #2144 and #2160. Was: rebuild on the old upstream `78ad5a9` with the new machinery; the app tree must match
today's `main` (differences allowed only in automation and fork metadata). Then rebuild a second time
from the refreshed patches and get the same tree.

## Phase 0: before anything else

1. **No build whose base is between #2144 and #2160 runs against real data.** Test such builds only on a
   disposable home; the base itself skips straight past #2160.
   (This fork doesn't use iCloud Sync; patch 0116 hides it, and self-signed builds have no CloudKit
   entitlement, so #2144/#2148's iCloud code never runs here.)
2. The base switch above, proven on `78ad5a9`.

## Phase 1: the old runtime as our module

Goal: a release built on current upstream runs the same Raycast extensions, themes, widgets and
`raycast://` / `com.raycast://` links as 0.22.0, with existing installs and settings untouched, and
keeps *Import from Raycast* and Raycast Store search, install and updates.

### Patches and order

Patches apply in filename order, `.space` first, so anything that needs the runtime is numbered
after it:

| Patch | What |
| --- | --- |
| `.space/0011` split | Theme tokens, settings and backdrop stay in 0011; its runtime edits (`components.js`, `ExtensionHostBridge`, `ExtensionActionsPanel`, `ExtensionImage`) leave it (the restored files from `ba1faade` already contain them), and `RaycastThemeCommand.swift` (it calls `ExtensionCatalog.extensionsDirectory()`) moves to 0120, with its `AppCore` launch hook and the four calls to it in `RaycastThemeSwitching.swift` (`install()` in `SpaceTheme.start()`, `publish()` in `select`, `add`, `remove`) moving to 0121, so step 2 compiles without the runtime and plain theme switching still works from 0011. Audit the other `.space` patches for the same mix. The runtime-fix patches (0004, 0008, 0009, 0013, 0014, 0022, 0023) are dropped: their changes are in the restored files. |
| `0116` | Hide iCloud Sync; independent, keeps its number. |
| ~~`0119-keep-legacy-extensions`~~ | **Dropped 2026-12-23: upstream removed the cleanup in #2160.** Was: turns off #2144/#2148 with **one-line guards at each call site**: `TinycastApp` (no choice dialog, no `removePreferences`, no `LegacyExtensionFiles.remove`), `LauncherRankingStore`, `SettingsFileRepository`, `BackupApplier`, `SettingsBackup+Stores`. Guarding the callers, not the migration types, keeps upstream's helper tests passing; the integration tests that expect the callers to delete (`LegacyExtensionMigrationTests` on `SettingsFileRepository` and `LauncherRankingStore`) are adapted in 0119 into preservation tests, and the whole suite is checked against the upstream base, since `gate.sh` only waives tests that also fail there. Preservation tests for each path, including an install with preferences but no package the cleanup can find. Upstream calls this a temporary migration (`docs/migrations.md`); when they remove it, 0119 goes too. |
| `0120-raycast-runtime` | Fork-owned files only: the runtime and its tests restored from `ba1faade` under `Features/RaycastExtensions/`, `Scripts/raycast-runtime/`, `Resources/RaycastRuntime.generated.js`. Records the snapshot SHA and the rename map in its README row. Rarely conflicts, since upstream never touches these paths. |
| `0121-raycast-hooks` | Everything in upstream's files: `Package.swift` resource, `Info.plist` schemes, entitlements, launcher, Settings, hotkeys, deep links, menu bar, backup, localization. One or two lines each, behind a `RaycastExtensions` facade on `AppCore`. This is where conflicts come from, so it's kept as small as the inventory allows. |
| `0130`–`0134` | Today's widget patches 0113, 0114, 0115, 0117, 0118 renumbered after the runtime, in the same order, and re-cut on 0120/0121. Held out of the base move until the runtime exists. |

### Coexisting with the native host

The native host is Debug-only in upstream, but both must compile and run side by side in Debug.

- **Types that clash** get a `Raycast` prefix in our module: `ExtensionManager`,
  `ExtensionCoordinator`, `ExtensionLibrary`, `ExtensionScreen`, `ExtensionListView`,
  `ExtensionDetailView`, `ExtensionFormView`, `ExtensionArgumentsAccessory`,
  `ExtensionsSettingsView`, `ExtensionManifest` (now a generated public type), `ExtensionGridCell`,
  `ExtensionMarkdownImage`. Build the full list by compiling, not by file names: inventory duplicate
  declarations, resources and localization keys before writing hooks.
- **Shared enums:** upstream now has `HotKeyAction.extensionCommand(ExtensionCommandID)`,
  `AppEntry.Kind.extensionCommand` and `PaletteMode.extensionCommand`. Ours become separate cases
  (e.g. `.raycastExtensionCommand(entryID:)`) that **read and write the same persisted keys**
  (`hotkey.extensionCommand.<entryID>`, `extension:` entry ids), so existing hotkeys, aliases,
  favorites and ranking keep matching. Launcher category visibility persists `AppEntry.Kind.rawValue`
  in `hiddenLauncherKinds` (`VisibilityStore`): the Raycast case keeps `extensionCommand` as its
  persisted value and native commands get a distinct one (a one-line `AppIndex.swift` hunk in 0121), so a hidden category stays hidden.
- **Persisted names never change.** On disk the two don't collide: the native host uses
  `extensions.json`, `ExtensionData/`, `DeveloperExtensions/`; the runtime uses `extensions/`,
  `extension-data/`, `extension-support/`, `extension-commands.json`, `extension-versions.json`.
  Both read `AppSettings.extensionsEnabled`; fine in Release, worth knowing in Debug.
- **Localization:** restore the runtime's `Localizable.xcstrings` entries from `ba1faade` in 0121, so
  `Scripts/lint.sh` passes.
- **Settings pane:** upstream's `ExtensionsSettingsView` shows the native pane under `#if DEBUG` and
  the *Coming Soon* banner under `#else`. Ours shows the restored Raycast pane in the `#else` branch,
  and in Debug shows it too, beside upstream's native/Developer Mode section, so Tinycast Dev can
  exercise Import, Store and preferences without a Release build.
- **Architecture docs:** `AGENTS.md`/`docs/` say who owns `Features/Extensions`; add a short note
  (in `docs/features/extensions.md`, inside 0121) that `Features/RaycastExtensions` is the fork's
  legacy runtime and the native host owns `Features/Extensions`.

### Hook inventory (decides how big 0121 is)

`git diff --name-status -M c5328552^ c5328552`, excluding `Tinycast/Features/Extensions`, `Tests`,
`docs`, `website`, `Scripts`, gives **118** paths. Many are shared UI moves the native host needed,
not runtime hooks. Classify each as:

- **hook**: the runtime plugged in here (launcher results and ranking, favorites, aliases and hotkeys
  for extension commands, deep links, menu bar extras, background refresh, Settings panes and search,
  backup and `settings.json` import, `ProcessRole`, `TinycastApp`, `AppCore`);
- **shared**: still exists upstream with a new shape the restored code must adapt to (design system,
  scrolling, HUD, dialogs);
- **gone**: deleted with nothing in its place; restore inside our folder, not in upstream's file;
- **skipped**: CloudSync (7 files; this fork has no iCloud Sync).

Where upstream now has a native-host hook at the same spot (launcher rows, favorites, Settings
Extensions pane), add our entries beside it rather than replacing it, so the native host keeps working
in Debug and our patch never fights upstream's lines.

Directories by count: Palette 11, Settings 11 (+5 service, +1 model), AI 11, DesignSystem 7 (+2
scrolling), Launcher 6 UI + 5 service + 2 model, CloudSync 7 (skipped), Emoji 3, HUD 3, Dialog 3,
DeepLinks 4, Backup 4, App 3, HotKeys 3, MCP 2, Processes 2, plus single files. Decide during the
inventory whether extension AI tools and MCP exposure are worth their hooks.

### Tests and checks

- Restore the runtime's tests under `Tests/TinycastTests/Features/RaycastExtensions/` in #2145's
  layout; keep the native host's tests and upstream's migration tests passing.
- A preservation test that launching, importing `settings.json` and restoring a backup leave
  `extensions/`, `extension-data/` and extension ranking/favorites untouched (upstream no longer
  deletes them, but nothing tests that).
- Upgrade test on a disposable home: 0.22.0 with several extensions (one with OAuth, one with a
  widget, one menu bar command, one with secrets in preferences, one hidden command), plus aliases,
  hotkeys, favorites, ranking history, a hidden Extensions category, an individually hidden command
  and a Raycast theme; then the new build. Everything still runs,
  nothing deleted, no dialog. Also a backup made on 0.22.0 restored on the new build, and a
  `settings.json` import.
- Import from Raycast, Raycast Store search/install/update, `raycast://` and `com.raycast://` OAuth
  callbacks, themes.
- `check.sh`, `gate.sh`, `Scripts/lint.sh`, Release build.

### Order

1. Base switch, proven on `78ad5a9` (above), and the `.space` patch triage.
2. Move the base to current upstream `main` (past #2160, so no 0119): re-cut every `.space` and
   `.rosebled` patch for #2141/#2145's moves, split 0011, drop the runtime-fix patches, hold the
   widget patches out.
   *Done on branch `raycast-runtime` (2026-12-23), on upstream `847f0606`:* 19 `.space` and 12
   `.rosebled` patches active; held in `.space/held` and `.rosebled/held` (listed with what each
   lost in `.space/held/NOTES.md`): 0004, 0008, 0009, 0013, 0022, 0023, all of 0014 (its `IconCache`
   half has no upstream target left), 0011's runtime half, 0113–0118. 0024 retired (upstream #2170).
   The refresh rebuild is stable (a second run changes no patch); Debug builds without warnings, and
   the unit suite passes except one `FileSearchTests` case (`.jsx` preview kind) that also fails on
   pristine upstream.
3. Hook inventory and clash list, written into this file.
4. 0120, then 0121 in steps that each build: model and service, launcher and Settings, backup, deep
   links and menu bar, themes; then the widget patches 0130–0134.
5. Upgrade tests, then two reviewers.
6. **Staged rollout:** push and enable sync only. Give `rosebled-beta.yml` a manual *candidate* mode
   that builds and signs the verified `main` commit without needing an upstream beta tag (today a
   missing or superseded tag ends in a successful skip, and a disabled workflow can't be
   dispatched): enable it with scheduled publishing gated off, dispatch a candidate, install it and
   use it for a while; then turn on scheduled beta and stable releases. Never enable all three at once.

## Phase 2: a native Raycast bridge (feasibility first)

Once upstream publishes TinycastKit and its wire protocol stops moving (aim: after 2027-02-01),
treat this as an experiment, not a scheduled replacement. Phase 1 stays until the bridge reaches
parity.

- A separate repo builds a `.tcext` worker that embeds JavaScriptCore and the old React shim, and
  turns a Raycast extension's tree into the native protocol's List/Grid/Detail/Form/MenuBar messages.
  Likely one `.tcext` per Raycast extension (the native manifest lists commands statically), or one
  signed worker that loads separately installed Raycast packages.
- Upstream's host already handles OAuth (`authorize`, `accessToken`, `signOut`), clipboard and
  `open`, and `LocalStorage`/`Cache` can live in the worker's `ExtensionData/<id>`. The real gaps are
  to be listed once TinycastKit is public (likely `raycast://` links, `Toast`/`HUD`/`environment`
  parity, widgets).
- **Trust is the open problem.** Upstream's `ExtensionSignatureService` accepts Developer ID +
  Tinycast's extensions team ID, and Release loads no developer bundles. Locally packed bundles (from
  Import or the Raycast Store) can't be signed with the fork's key, since the key can't ship in the
  app. Options: one fork-signed worker that loads Raycast packages as data, or a fork-owned folder
  where ad-hoc bundles are trusted. Prove one works without shipping a key before going further.
- Parity checklist before retiring phase 1: command discovery, permissions, storage continuity
  (existing `extension-data/` carried over), OAuth, Store updates, widgets, links, themes.

## Decided with Cole (2026-12-20)

- Keep both *Import from Raycast* and Raycast Store search, install and updates.
- No iCloud Sync in this fork: no sync hooks or iCloud tests for extensions.
- sermelipharo isn't expected to restore the runtime; base moves to upstream directly.
