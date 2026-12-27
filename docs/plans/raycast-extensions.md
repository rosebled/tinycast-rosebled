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
- **Found during the inventory (2026-12-23, see Clash list):** the draft's clash list needs three
  corrections. `ExtensionDetailView` as a type does not exist in the restored files (the type is
  `ExtensionDetailBody`; only its filename clashes). `ExtensionGridCell` is private on both sides and does
  not clash. `ExtensionMarkdownImage` does clash despite being private in the restored file (verified by
  compile round 4). One more clash the draft missed: `ExtensionCall` (the Settings-process call enum)
  against the native wire enum of the same name.

### Hook inventory (decides how big 0121 is)

Done 2026-12-23 by diffing `c5328552^..c5328552` with the exclusions in the brief (`Features/Extensions`,
`Tests`, `docs`, `website`, `Scripts`) and reading each hunk, then checking every path still exists at
`847f0606` (only the 5 marked deleted do not; the four Markdown views moved into the native host folder).
The diff command yields **121 paths**, not the 118 counted in the draft. Classes: **hook** 47, **shared** 63,
**gone** 3, **skipped** 8 (7 CloudSync files plus the Cloud entitlement; this fork has no iCloud Sync).
Lines are rough 0121 hunks in upstream files; adaptations inside our restored folder are not counted here.
Stage e (themes) has almost no upstream-file hunks: the held 0011 pieces add about 5 lines in upstream files
(theme preview modifier in the palette root view, theme command launch in AppCore, counted in those rows'
totals as headroom) plus about 10 lines in restored or 0011 files.

| Path at 847f0606 | Class | Our hook (or adaptation) | Beside native hook? | ~lines | Stage |
| --- | --- | --- | --- | ---: | --- |
| `.gitignore` | hook | Restore node_modules ignore for the restored runtime toolchain (Scripts/raycast-runtime) | no | 1 | a |
| `.swiftlint.yml` | shared | Native generated-protocol lint exclusion; restored JS is not Swift, no change needed | — | 0 | — |
| `.vscode/settings.json` | shared | Unrelated editor setting removed | — | 0 | — |
| `AGENTS.md` | hook | Restore extensions-stay-inside invariant retargeted to Features/RaycastExtensions (plan also adds docs note) | no | 6 | b |
| `Package.swift` | hook | Re-add copy resource for Resources/RaycastRuntime.generated.js | no | 1 | a |
| `README.md` | shared | Marketing line removed; fork README rewritten by base-switch machinery | — | 0 | — |
| `Sources/ProcessIO/PipeFraming.swift` | shared | readFrame with payloadBytes added for native host; restored code keeps using read | — | 0 | — |
| `Tinycast/App/AppCore.swift` | hook | Facade beside native: raycastExtensions and raycastExtensionCoordinator lazy vars, start plus applyEnabled wiring, extensionsShowInLauncher tracking, raycast hotkey and onDidUninstall callbacks, raycast:// and tinycast://extensions routing beside DeepLinkCoordinator, pending store-install field, name lookup for the raycast kind, isRunningExtension feed, backup-notice launch call | yes | 55 | a |
| `Tinycast/App/ProcessRole.swift` | shared | colorSampler role added for native host; runtime needs no role (in-process JSC, Settings uses existing settings role) | — | 0 | — |
| `Tinycast/App/TinycastApp.swift` | shared | colorSampler dispatch and switch simplification only; no runtime code removed here (notice call site counted in AppCore) | — | 0 | — |
| `Tinycast/DesignSystem/BarButton.swift` | shared | PopoverMenuIcon gained image and custom cases for native host; restored menus use own panel types | — | 0 | — |
| `Tinycast/DesignSystem/FormRow.swift` | shared | Verbatim-title init added for native extension titles; restored forms may use it, adapt in our folder | — | 0 | — |
| `Tinycast/DesignSystem/InlineArgumentFields.swift` | shared | InlineArgument gained isSecure, prompt, help, optionsMenu; space now opens choices. Restored accessories adapt in our folder | — | 0 | — |
| `Tinycast/DesignSystem/InterfaceMetrics.swift` | shared | menuShortcut removed: adapt restored field chrome to callout in our folder. New extension metrics belong to native host | — | 0 | — |
| `Tinycast/DesignSystem/PopoverMenu.swift` | shared | PopoverMenuItem gained isCurrent and submenu, new icon cases, Sendable. Init gains defaults so restored callsites compile; adapt in our folder where needed | — | 0 | — |
| `Tinycast/DesignSystem/Scrolling/ScrollIntent.swift` | shared | restoreRow kind added for native lists | — | 0 | — |
| `Tinycast/DesignSystem/Scrolling/SelectionFollowing.swift` | shared | restoredRow parameter added with nil default | — | 0 | — |
| `Tinycast/DesignSystem/SymbolImage.swift` | shared | fitsBounds option added | — | 0 | — |
| `Tinycast/DesignSystem/Theme.swift` | shared | menuShortcut token removed (adapt in our folder); extension size tokens added for native host, plus two more in #2163 | — | 0 | — |
| `Tinycast/Features/AI/Chat/Model/AIPreamble.swift` | shared | One sentence about running Raycast extensions deleted; text only, functionally no hook (skip, or restore 1 line cosmetically) | — | 0 | — |
| `Tinycast/Features/AI/Chat/UI/AIChatDetailView.swift` | shared | Exhaustive PopoverMenuIcon switch only | — | 0 | — |
| `Tinycast/Features/AI/Markdown/Model/MarkdownBlock.swift` | shared | sourcePositions parameter (default false); #2163 later expanded the parser. Restored detail view uses own markdown view, not this type | — | 0 | — |
| `Tinycast/Features/AI/Markdown/UI/MarkdownCodeView.swift (deleted in #2143)` | shared | Deleted here; copy now lives with native host under Features/Extensions/UI/Markdown at 847f0606. Restored runtime does not use it | — | 0 | — |
| `Tinycast/Features/AI/Markdown/UI/MarkdownInline.swift (deleted in #2143)` | shared | Deleted here; same move as the code view above. Restored runtime does not use it | — | 0 | — |
| `Tinycast/Features/AI/Markdown/UI/MarkdownTableView.swift (deleted in #2143)` | shared | Deleted here; same move as above. Restored runtime does not use it | — | 0 | — |
| `Tinycast/Features/AI/Markdown/UI/MarkdownView.swift (deleted in #2143)` | shared | Deleted here; same move as above (AI chat now uses its own renderer types). Restored runtime does not use it | — | 0 | — |
| `Tinycast/Features/AI/Providers/Installed/Service/InstalledAIEnvironmentKeychain.swift` | shared | KeychainSecretStore accounts changed UUID to String; restored code has no callsites here | — | 0 | — |
| `Tinycast/Features/AI/Providers/Service/AIProviderFactory.swift` | shared | uuidString callsite updates for the keychain reshaping | — | 0 | — |
| `Tinycast/Features/AI/Settings/AIConnectionEditorPanel.swift` | shared | uuidString callsite update | — | 0 | — |
| `Tinycast/Features/AI/Settings/AIProvidersPanel.swift` | shared | uuidString callsite updates and icon-switch case | — | 0 | — |
| `Tinycast/Features/Backup/Model/BackupExclusion.swift` | hook | Restore extensions exclusion case (title, icon, tint, reason in four switches) | no native case | 8 | c |
| `Tinycast/Features/Backup/Model/SettingsBackup.swift` | hook | Restore extensionsShowInLauncher field. extensionsEnabled field is now upstream's (native consent policy, see Found note) | yes | 2 | c |
| `Tinycast/Features/Backup/Model/SettingsBackupCoverage.swift` | hook | Restore extensionsShowInLauncher mapping and deliberatelyExcluded entries for extensionPackageManager and extensionCustomSearchPaths | yes | 10 | c |
| `Tinycast/Features/Backup/Service/SettingsBackup+Stores.swift` | hook | Restore save and apply of extensionsShowInLauncher (two hunks); #2165 later added widget fields beside them | yes | 8 | c |
| `Tinycast/Features/Clipboard/Service/Paster.swift` | shared | canSendCommand made internal for native paste; restored code may call it | — | 0 | — |
| `Tinycast/Features/CloudSync/Model/SyncCategory.swift` | skipped | extensions category removed; fork has no iCloud Sync | — | 0 | — |
| `Tinycast/Features/CloudSync/Model/SyncEntryKey.swift` | skipped | Native shortcut prefixes added; sync skipped in fork | — | 0 | — |
| `Tinycast/Features/CloudSync/Model/SyncExclusion.swift` | skipped | Wording change; sync skipped | — | 0 | — |
| `Tinycast/Features/CloudSync/Model/SyncLedger.swift` | skipped | Tolerant decoding for unknown categories; sync skipped | — | 0 | — |
| `Tinycast/Features/CloudSync/Model/SyncSettingScope.swift` | skipped | extensionsEnabled scope change; sync skipped | — | 0 | — |
| `Tinycast/Features/CloudSync/Model/SyncSourceID.swift` | skipped | extensions source removed; sync skipped | — | 0 | — |
| `Tinycast/Features/CloudSync/UI/CloudSyncCoordinator.swift` | skipped | Extension sync source unregistered. Restored code references the deleted category in two spots: drop them in our folder, no hook here | — | 0 | — |
| `Tinycast/Features/DeepLinks/Model/DeepLink.swift` | hook | Restore extensionsHost and its parse exclusion so tinycast://extensions links reach the restored router; native entry-link validation stays | yes | 4 | d |
| `Tinycast/Features/DeepLinks/Model/DeepLinkConsentPolicy.swift` | shared | Case reorder only; native extensionCommand case remains | — | 0 | — |
| `Tinycast/Features/DeepLinks/Model/DeepLinkInput.swift` | shared | arguments(for:) added against the upstream generated manifest type; restored manifest gets its own equivalent in our folder | — | 0 | — |
| `Tinycast/Features/DeepLinks/UI/DeepLinkCoordinator.swift` | hook | handles() must again exclude the extensions host (about 2 lines); native extension-command runner and consent reshaping stay | yes | 3 | d |
| `Tinycast/Features/Emoji/Model/EmojiGridGeometry.swift` | shared | Struct replaced by caret helper enum; navigation geometry generalized upstream. Restored grid uses own geometry type | — | 0 | — |
| `Tinycast/Features/Emoji/UI/EmojiGridView.swift` | shared | Row pointer handling extracted to shared gridRowInteraction modifier; restored lists may adopt in our folder | — | 0 | — |
| `Tinycast/Features/Emoji/UI/EmojiScreen.swift` | shared | Now uses the generalized palette grid geometry | — | 0 | — |
| `Tinycast/Features/HotKeys/Model/HotKeyAction+EntryID.swift` | hook | Add raycast case mapping in both directions (extension: prefix); native parser claims extension-command: only, no collision | yes | 8 | a |
| `Tinycast/Features/HotKeys/Model/HotKeyAction.swift` | hook | New raycastExtensionCommand(entryID:) case beside native case, reproducing legacy defaultsKey formula. See Shared enums | yes | 10 | a |
| `Tinycast/Features/HotKeys/Service/HotKeyManager.swift` | hook | Restore raycast run callback, indexing and perform branch; bound list must also read legacy key boundExtensionCommandEntryIDs (upstream renamed its key) | yes | 18 | a |
| `Tinycast/Features/Launcher/Model/EntryNaming.swift` | shared | Comments only | — | 0 | — |
| `Tinycast/Features/Launcher/Model/LauncherSuggestions.swift` | shared | Comments only | — | 0 | — |
| `Tinycast/Features/Launcher/Service/AppIndex.swift` | hook | New Kind case raycastExtensionCommand keeping rawValue extensionCommand (native case gets a distinct rawValue, 1 line); restore AppEntry backgroundRefresh and ownerName fields with search, label and icon wiring; separate raycast entry storage beside native storage and publish merge; hotKeyAction for raycast kind | yes | 25 | a |
| `Tinycast/Features/Launcher/Service/AppLauncher.swift` | shared | Native host helpers added (new-instance open, finder selection, waitForExit); restored code unaffected | — | 0 | — |
| `Tinycast/Features/Launcher/Service/EntryShortcutSyncSource.swift` | hook | Restore extension: content-shortcut handling for raycast entry IDs beside native prefixes (parsing only; sync itself stays skipped) | yes | 6 | a |
| `Tinycast/Features/Launcher/Service/RunningAppsMonitor.swift` | shared | onBundleIDsChange added for native power scheduler | — | 0 | — |
| `Tinycast/Features/Launcher/Service/VisibilityStore.swift` | shared | Reorder only. hiddenLauncherKinds persists Kind rawValue strings; handled by the AppIndex rawValue choice, plus 1 line in its kind-enabled switch (counted in Shared enums fallout) | — | 0 | — |
| `Tinycast/Features/Launcher/UI/AppActionsMenu.swift` | hook | Restore extension-command items gated on raycast kind: background refresh toggle, Refresh Now, Configure Extension, Uninstall Extension | no native items | 36 | b |
| `Tinycast/Features/Launcher/UI/AppIconView.swift` | shared | Comment only | — | 0 | — |
| `Tinycast/Features/Launcher/UI/LauncherCoordinator.swift` | hook | Raycast branches beside native ones: run before palette hides, argument values from commandArguments, deep link via raycast coordinator (about 8 of these lines are stage d work), category-query suppression for view commands | yes | 28 | b |
| `Tinycast/Features/Launcher/UI/LauncherList.swift` | hook | Restore background-refresh indicator dot for raycast entries (field restored in AppIndex) | no | 5 | b |
| `Tinycast/Features/Launcher/UI/LauncherScreen.swift` | hook | Pinned argument-entry lookup for raycast entries plus restored arguments-accessory branch beside the native accessory branch | yes | 15 | b |
| `Tinycast/Features/Launcher/UI/SectionHeader.swift` | shared | Optional title plus subtitle added for native headers; existing callsites compile | — | 0 | — |
| `Tinycast/Features/MCP/Service/MCPOAuthHTTP.swift` | shared | Timeout error mapping, unrelated to extensions | — | 0 | — |
| `Tinycast/Features/MCP/Service/MCPSecretStore.swift` | shared | uuidString keychain reshaping | — | 0 | — |
| `Tinycast/Features/Quicklinks/UI/QuicklinkArgumentsAccessory.swift` | shared | Options menu moved into InlineArgument helper; restored accessory adapts the same way in our folder | — | 0 | — |
| `Tinycast/Features/Settings/AppSettings.swift` | hook | Restore extensionsShowInLauncher, extensionPackageManager and extensionCustomSearchPaths with defaults loading and adopt cases. extensionsEnabled stays upstream's shared key | yes | 32 | a |
| `Tinycast/Features/Settings/AppSettingsKey.swift` | hook | Restore the three key cases (extensionsEnabled key case is now upstream's) | yes | 3 | a |
| `Tinycast/Features/Settings/Model/SettingsFileKey.swift` | hook | Restore extensions.showInLauncher key case (extensions.enabled is now upstream's, shared) | yes | 1 | c |
| `Tinycast/Features/Settings/Service/MainAppLink.swift` | hook | Restore progress-carrying call plumbing as raycast variant: lazy raycast library, call with event callback over new wire case, progress receiver. Typed native call stays | yes | 35 | b |
| `Tinycast/Features/Settings/Service/MainAppStatus.swift` | hook | Restore nested status struct as MainAppStatus.RaycastExtensions with its own field beside the native records field | yes | 12 | b |
| `Tinycast/Features/Settings/Service/SettingsAction.swift` | hook | Restore four action cases renamed setRaycastExtensionAppearance, setRaycastExtensionBackground, setRaycastExtensionMenuBar, setRaycastExtensionPreference | no native cases | 5 | b |
| `Tinycast/Features/Settings/Service/SettingsProcessController.swift` | hook | Restore four action handlers, progress reporting, the perform switch for raycast calls (about 45 lines before removal) routed to the raycast facade, and raycast status in makeStatus | yes | 65 | b |
| `Tinycast/Features/Settings/Service/SettingsWire.swift` | hook | Restore progress message plus Call and Reply raycast cases carrying the renamed call and result types | yes | 5 | b |
| `Tinycast/Features/Settings/SettingsAnchor.swift` | hook | Restore compatibility, install and storage anchors beside native anchors; reuse upstream installed anchor (plain title) for the shared section | yes | 8 | b |
| `Tinycast/Features/Settings/SettingsCoordinator.swift` | shared | ProcessRole if and else for the new colorSampler case | — | 0 | — |
| `Tinycast/Features/Settings/SettingsDetailView.swift` | shared | extensions case retained, now bound to native pane. Pane swap happens inside the native settings file (excluded folder, about 10 lines stage b, not counted in this table) | — | 0 | — |
| `Tinycast/Features/Settings/SettingsEditorPresenter.swift` | hook | Restore environment injection of the raycast library beside native coordinator injection | yes | 2 | b |
| `Tinycast/Features/Settings/SettingsFileSchema.swift` | hook | Restore extensionsShowInLauncher binding (exhaustive switch fails build without it); extensionsEnabled binding is upstream's now | yes | 1 | c |
| `Tinycast/Features/Settings/SettingsRequest.swift` | hook | Restore installFromStore handoff case beside native editExtension case | yes | 2 | b |
| `Tinycast/Features/Settings/SettingsSearchCatalog.swift` | hook | Restore raycast search rows (9 entries: raycast, javascript, store, GitHub, import, folder, compatibility, storage keywords) beside native rows; restore extensions keyword in all-settings row | yes | 32 | b |
| `Tinycast/Features/Settings/SettingsTab.swift` | shared | Reorder only; extensions tab retained for native pane | — | 0 | — |
| `Tinycast/Features/Settings/SettingsWindowController.swift` | hook | Restore installFromStore handoff handling into the renamed AppCore pending field, beside editExtension | yes | 2 | b |
| `Tinycast/Features/Snippets/UI/SnippetArgumentFields.swift` | shared | Option list extracted into shared Dialog list; restored pickers may adopt in our folder | — | 0 | — |
| `Tinycast/Features/Uninstall/UI/UninstallScreen.swift` | shared | New PaletteScreen requirement shipped with a default; restored screens conform through defaults | — | 0 | — |
| `Tinycast/Features/Updates/Model/UpdateReadiness.swift` | hook | Restore isRunningExtension field and runningExtension precedence, fed from the raycast manager via AppCore | no native equivalent | 6 | a |
| `Tinycast/Info.plist` | hook | Restore raycast and com.raycast URL schemes and scheme name. Reminders usage wording is now native-phrased; keep upstream wording (covers both) | yes (tinycast scheme) | 3 | d |
| `Tinycast/Palette/EmptyResults.swift` | shared | Generic icon parameter with compatibility initializer | — | 0 | — |
| `Tinycast/Palette/PaletteCoordinator.swift` | shared | Native draft branch keyed on native kind; raycast kind falls through to commandArguments unchanged. dismissForPaste gained destination parameter | — | 0 | — |
| `Tinycast/Palette/PaletteEnvironment.swift` | hook | Restore environment injection of raycast manager beside native coordinator injection | yes | 1 | b |
| `Tinycast/Palette/PaletteEscapeAction.swift` | hook | Restore exitExtensionScreen case and resolve handling for raycast mode; native uses pop and back paths instead | yes | 6 | b |
| `Tinycast/Palette/PaletteFilterAction.swift` | hook | Restore extensionAccessory case and resolve input for the raycast search-accessory dropdown beside native extensionFilter | yes | 8 | b |
| `Tinycast/Palette/PaletteGridGeometry.swift` | shared | New file: emoji geometry generalized into palette. Restored lists may adopt | — | 0 | — |
| `Tinycast/Palette/PaletteGridRow.swift` | shared | New file: shared grid row pointer handling extracted from emoji grid | — | 0 | — |
| `Tinycast/Palette/PaletteMode.swift` | hook | Add raycastExtensionCommand case beside native extensionCommand. Mode is in-memory only, so no persisted rawValue constraint; exhaustive switches elsewhere must handle the case (counted in their hooks) | yes | 5 | b |
| `Tinycast/Palette/PalettePanel.swift` | shared | isNativeEditor renamed to showsForm; restored screen code adapts in our folder | — | 0 | — |
| `Tinycast/Palette/PaletteScreen.swift` | shared | New defaulted requirements (submenuID, destructive primary); tabTarget and menuContent removed, so restored screen overrides become dead code to adapt in our folder. Behavior returns via RootPaletteView hook | — | 0 | — |
| `Tinycast/Palette/PaletteState.swift` | hook | Restore control-list state and note and dismiss API beside native form and draft additions (restored date and picker fields call it) | yes | 15 | b |
| `Tinycast/Palette/PaletteWindowController.swift` | hook | Raycast branches beside native ones: sign-in hold in pop-to-root scheduling and preserved-state consumption, escape handling, shortcut-monitor eligibility for raycast mode | yes | 20 | b |
| `Tinycast/Palette/RootPaletteView.swift` | hook | Parallel raycast wiring beside native screen: screen case to restored command screen, manager environment, form command-return, search-text handler dispatch, selection forwarder, stop-on-leave, control-list guards, shortcut-keys modifier, search-accessory button and menu, backup pill (two sites), toast slot, back step from raycast navigation depth | yes | 85 | b |
| `Tinycast/Platform/Compression/Zlib.swift` | gone | gzip, deflate, inflate, deflateRaw, inflateRaw, crc32 and adler32 deleted (gunzip only remains). Restored node shims call all of them: restore implementations in our folder in 0120 (about 85 lines there, zero upstream lines) | no | 0 | — |
| `Tinycast/Platform/Files/FolderPicker.swift` | shared | Panel construction extracted for native file access; restored install flows may use it | — | 0 | — |
| `Tinycast/Platform/Images/IconCache.swift` | shared | EntryIcon artwork case replaced by image path and stamp; artwork load family deleted. Restored icon cache and image loading adapt in our folder, restoring fitted artwork and dark-variant lookup there (0120), zero upstream lines | — | 0 | — |
| `Tinycast/Platform/Input/ASCIIKeyboardLayout.swift` | shared | shiftedCharacter helper added for native shortcuts | — | 0 | — |
| `Tinycast/Platform/KeychainSecretStore.swift` | shared | Accounts changed UUID to String, scoped stores and native extensionSecrets added. Restored code has no direct callsites (verified by grep) | — | 0 | — |
| `Tinycast/Platform/Localization/AppDisplayName.swift` | gone | Bundle installedAppName deleted; restored manifest and host bridge call it (2 sites). Restore the computed property in our folder in 0120, zero upstream lines | no | 0 | — |
| `Tinycast/Platform/Processes/LaunchedExecutable.swift` | shared | Identity gained Sendable | — | 0 | — |
| `Tinycast/Platform/Processes/ProcessLink.swift` | shared | onReceive gained payloadBytes, spawn options and terminate for native host processes. Restored Settings hooks adapt to two-argument onReceive (counted in MainAppLink and SettingsProcessController hooks) | — | 0 | — |
| `Tinycast/Resources/InfoPlist.xcstrings` | shared | Reminders string reworded in eight languages to match Info.plist; scheme restoration needs no new keys here | — | 0 | — |
| `Tinycast/Resources/Localizable.xcstrings` | hook | Restore ba1faade entries (with translations) for keys absent at 847f0606 that restored literals use; see Localization keys. Native keys added since stay | yes | 173 keys | b |
| `Tinycast/Resources/RaycastRuntime.generated.js (deleted in #2143)` | gone | Deleted with runtime. Restored in 0120 as committed generated file; manifest copy hook counted in the package manifest row | no | 0 | — |
| `Tinycast/Tinycast.entitlements` | hook | Restore allow-jit for JavaScriptCore under hardened runtime | no native equivalent | 3 | a |
| `Tinycast/TinycastCloud.entitlements` | skipped | CloudKit variant entitlement; fork ships no CloudKit build (Sync hidden by 0116) | — | 0 | — |
| `Tinycast/Windows/Dialog/DialogController.swift` | hook | Restore raycastBackup width case for backup notice. Callback-based present reshaping and native confirmation helpers stay; restored notice calls async present compatibly | yes | 3 | b |
| `Tinycast/Windows/Dialog/DialogRequest.swift` | hook | Restore raycastBackup accessory case beside native applications case | yes | 3 | b |
| `Tinycast/Windows/Dialog/DialogView.swift` | hook | Restore raycastBackup header, GotIt button and focus branches (four sites) beside native option list | yes | 20 | b |
| `Tinycast/Windows/HUD/HUDPresenter.swift` | shared | Presentation, dwell and action-selected dismissal added for native toasts; restored HUD callsites stay compatible | — | 0 | — |
| `Tinycast/Windows/HUD/MessageHUDController.swift` | shared | Native-typed toast entry point added; restored bridge keeps using message and toast APIs in our folder and may adopt the action button | — | 0 | — |
| `Tinycast/Windows/HUD/MessageHUDView.swift` | shared | Optional action button added | — | 0 | — |

**Totals.** Stage a (model and service): 168 lines in 12 files. Stage b (launcher and Settings): 424 lines
in 25 files, plus the 173 localization keys below and about 10 lines for the pane swap inside the native
settings file (excluded folder, see SettingsDetailView row). Stage c (backup and settings file): 30 lines
in 6 files. Stage d (deep links and menu bar): 10 lines in 3 files; menu bar extras need no upstream-file
hunks beyond AppIndex entries and the AppCore wiring, since the menu-bar host lives in restored files.
Stage e (themes): about 5 upstream-file lines. **0121 total: about 632 counted lines, roughly 640 with
stage e headroom**, in 46 upstream files. Biggest hunks: palette root view (85), Settings process
controller (65), AppCore (55), AppActionsMenu (36), MainAppLink (35), AppSettings (32), Settings search
catalog (32).

**Extension AI tools: no.** #2143 removed no AI-folder hook except one preamble sentence. The restored
bridge's AI surface, if exercised, lives in restored files; the only AI-side reshaping is the keychain
account type (UUID to String), adapted in our folder. The preamble sentence is cosmetic; skip it.

**MCP exposure: no.** Before #2143 the MCP folder contained zero extension references, and MCP is
client-side (Tinycast consumes servers' tools for AI chat). Nothing was removed, so nothing is restored;
offering Raycast commands as MCP tools would be new feature work, not restoration.

**Later upstream commits touching these spots (`c5328552..847f0606`).** #2146 (palette search text) reshaped
the palette root view, palette state, panel, popover menu and argument fields; our stage-b hunks are
written against that shape. #2148 added the backup-notice dialog accessory and TinycastApp call, then
#2160 removed both, so at 847f0606 there is no trace to conflict with; the hooks re-add fresh. #2162 added
native extension lists to the widget row and touched AppCore, the palette root view and launcher screen;
#2164 changed empty-widget prompts (widgets only); #2165 (compact widgets) touched the palette, launcher
list and screen, backup and Settings files; stage-b and stage-c hunks sit beside those. #2163 touched only
the shared Markdown parser model and two Theme tokens among these 121 paths; restored code does not use
that parser. #2144 and #2160 are already covered above.

Found during the inventory (2026-12-23):

- **Backup consent (stage c decision).** The inventory first read upstream as carrying `extensionsEnabled` in
  backups and settings.json; it doesn't (checked in review, 2026-12-23): at `847f0606` the key is in
  `SettingsBackupCoverage.deliberatelyExcluded` and has no `SettingsFileKey`. The old runtime's JavaScript
  consent must never ride an import either, so the fork keeps its own switch out of both.
  **Decided 2026-12-23 (Cole): a separate Raycast switch.** The runtime gets its own setting
  (`raycastExtensionsEnabled`), seeded once from the old `extensionsEnabled` value so existing installs stay
  enabled, and never imported from a backup or settings.json; upstream's `extensionsEnabled` keeps its
  native-host meaning and import behavior.
- **Bound-hotkey list key renamed upstream** (`boundExtensionCommandEntryIDs` to `boundExtensionCommandIDs`).
  Old Raycast bindings sit under the old key; stage a must read both (counted in HotKeyManager).
- **Native hotkey defaults key differs from legacy.** Native: `hotkey.extensionCommand.` + command path.
  Legacy: same prefix + full entry ID (`extension:name/command`). The raycast case must reproduce the
  legacy formula exactly or stored bindings orphan.

### Clash list

Method (2026-12-23): throwaway worktree of `e05b34f0` (fully generated tree) at
`scratchpad/clash` under the session scratchpad; copied the 80 Swift files from `ba1faade`
`Tinycast/Features/Extensions/**` unchanged into `Tinycast/Features/RaycastExtensions/`; built Debug with
`xcodebuild -project Tinycast.xcodeproj -scheme Tinycast -configuration Debug -derivedDataPath <scratch>/dd CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- build`, later rounds adding
`OTHER_SWIFT_FLAGS="-continue-building-after-errors"`. Rounds: (1) unchanged copy: 9 unique
"Multiple commands produce …​.stringsdata" errors, build stopped before Swift compilation (filename
clashes below). (2) Renamed the 9 files only: 5 unique diagnostics (ambiguous coordinator in Widgets,
cascading errors in widget settings and sample views). (3) Word-boundary renamed the 10 clashing types:
34 unique diagnostics, all in restored Settings, manager and field-chrome files. (4) Throwaway stubs for
four deleted symbols (bundle app name, four compression functions, menuShortcut font, control-list API):
new layer surfaced (markdown image redeclaration, icon artwork family, sync category references, dialog
accessory). (5) Full rebuild with objects cleared: **17 unique diagnostics, 38 error lines**; union across
rounds is about 45 unique diagnostics. Stopped there: the next layer is the 0121 hooks themselves.
Static greps covered files in batches the compiler never reached. Worktree removed after the inventory.

Duplicate declarations (old name, proposed name, kind, restored file):

| Old name | New name | Kind | Restored file |
| --- | --- | --- | --- |
| ExtensionManager | RaycastExtensionManager | class (file also renamed) | Service/RaycastExtensionManager.swift |
| ExtensionCoordinator | RaycastExtensionCoordinator | class (file also renamed) | UI/RaycastExtensionCoordinator.swift |
| ExtensionLibrary | RaycastExtensionLibrary | class (file also renamed) | Settings/RaycastExtensionLibrary.swift |
| ExtensionsSettingsView | RaycastExtensionsSettingsView | struct (file also renamed) | Settings/RaycastExtensionsSettingsView.swift |
| ExtensionManifest | RaycastExtensionManifest | struct (upstream is public generated; file name can stay) | Model/ExtensionManifest.swift |
| ExtensionScreen | RaycastExtensionScreen | struct (file also renamed) | UI/RaycastExtensionScreen.swift |
| ExtensionListView | RaycastExtensionListView | struct (file also renamed) | UI/RaycastExtensionListView.swift |
| ExtensionFormView | RaycastExtensionFormView | struct (file also renamed) | UI/RaycastExtensionFormView.swift |
| ExtensionArgumentsAccessory | RaycastExtensionArgumentsAccessory | enum (file also renamed) | UI/RaycastExtensionArgumentsAccessory.swift |
| ExtensionCall | RaycastExtensionCall | enum (not in draft list; found by compiling) | Settings/RaycastExtensionLibrary.swift |
| ExtensionMarkdownImage | RaycastExtensionMarkdownImage | private struct (still redeclares against upstream internal type, compile-verified) | UI/RaycastExtensionDetailView.swift |
| ExtensionDetailView (filename only) | RaycastExtensionDetailView.swift | file rename only; type inside is ExtensionDetailBody, no type clash | UI/RaycastExtensionDetailView.swift |

Verified non-clashes: ExtensionDetailView as a type does not exist in the restored files (draft list
correction); ExtensionGridCell is private on both sides; ArgumentField is private on both sides;
ExtensionCallResult, ExtensionCallEvent and ExtensionCallError have no upstream counterparts. No global
functions in restored files. Extensions on shared types (View, String, Array, NSImage, EnvironmentValues,
Bundle) produced no conflicting-member errors; member names are feature-specific.

Deleted or reshaped dependencies (restored code side):

| Symbol | Disposition |
| --- | --- |
| IconCache artwork family and EntryIcon artwork case | Restore in our folder in 0120 (fitted artwork plus dark-variant lookup); manager switches to restored entry icon or native image case per 0014 note |
| Zlib gzip, deflate, inflate, deflateRaw, inflateRaw, crc32, adler32 | Restore implementations in our folder in 0120; compile-verified for inflateRaw, others by grep (node shims) |
| Bundle installedAppName | Restore in our folder in 0120 (2 callsites) |
| DialogAccessory raycastBackup case | 0121 stage b hook (counted above); compile-verified |
| AppSettings show-in-launcher, package manager, custom search paths | 0121 stage a hooks; compile-verified |
| SettingsAction setExtension cases (4) | 0121 stage b hooks, renamed; compile-verified |
| MainAppLink generic call with progress, mainApp extensions library, MainAppStatus nested Extensions | 0121 stage b hooks; adapt to typed call beside native callExtensions; compile-verified |
| SettingsAnchor extensionsCompatibility, extensionsInstall, extensionsStorage | 0121 stage b hooks; reuse upstream installed anchor; compile-verified |
| AppCore pendingExtensionStoreInstall; old extensions and extensionCoordinator property types | 0121 stage a facade; compile-verified |
| PaletteState control-list API | 0121 stage b restore; compile-verified |
| InterfaceMetrics and Theme menuShortcut | Adapt in our folder (callout); compile-verified |
| AppEntry backgroundRefresh and ownerName | 0121 stage a restore fields; compile-verified (extra-argument errors) |
| HotKeyAction extensionCommand(entryID:) | 0121 stage a new case; compile-verified |
| SyncCategory extensions, SyncSourceID extensions | Drop in our folder (sync skipped); compile-verified |
| PaletteScreen tabTarget and menuContent | Adapt in our folder; overrides become dead, behavior returns via palette root hook (static) |
| KeychainSecretStore UUID accounts | Nothing: restored code has no callsites (static) |
| ProcessLink two-argument onReceive | Adapt inside 0121 stage b Settings hooks (from #2143 diff) |
| PopoverMenuItem and InlineArgument new fields | Adapt in our folder; no compile errors observed (static) |
| Shared Markdown views (AI folder) | Nothing: restored detail view has its own markdown view (static) |

Shared enums needing a separate Raycast case reading the same persisted keys:

- **HotKeyAction.extensionCommand(ExtensionCommandID)** — confirmed. New case
  `raycastExtensionCommand(entryID: String)`: defaultsKey must keep legacy formula
  `hotkey.extensionCommand.` + entryID; entry-ID parser uses legacy `extension:` prefix (native uses
  `extension-command:`, so no collision). Fallout: FeatureSetup owner switch gains one line (stage a).
  Note: synthesized Codable case name changes, so any persisted action JSON needs a decode alias; bindings
  themselves key by defaultsKey and survive.
- **AppEntry.Kind.extensionCommand** — confirmed. New case keeps rawValue `extensionCommand`; native case
  gets a distinct rawValue (1 line in AppIndex, counted). `hiddenLauncherKinds` persists Kind rawValue
  strings (VisibilityStore) and backups carry the same strings, so a hidden Extensions category stays
  hidden. Fallout: kind-enabled switch in VisibilityStore gains one line.
- **PaletteMode.extensionCommand** — confirmed as a case, with a correction: the mode enum is in-memory
  only (no persisted rawValue found in code), so the new case's rawValue is unconstrained. Exhaustive
  switches are counted in their files' hooks.
- **LauncherWidget.extensionCommand(ExtensionCommandID)** — found additionally. Added by #2162 to the
  native host, not by #2143. A raycast case belongs with the held widget patches (0130-0134), not 0121 core.

Duplicate resources and localization keys:

- Resources/RaycastRuntime.generated.js: deleted in #2143. Restore in 0120; manifest copy hook in stage a.
  The runtime build scripts (Scripts/raycast-runtime, excluded from the diff) also restore in 0120.
- Nine restored filenames collided with native filenames (stringsdata build errors, round 1); rename list
  is in the table above. No other resource clashes (emoji keyword resources untouched).
- Localization: comparing catalogs, 341 keys in ba1faade's Localizable.xcstrings are absent at 847f0606,
  but many are unrelated removals (unit converter and similar). **173 missing keys are matched by literals
  in restored files** (interpolation normalized to %@ and %lld; includes some generic-word false
  positives), plus about 5 hook-only keys (backup exclusion reason, search keywords are not keys). Restore
  those entries with ba1faade translations in stage b, then run sync-strings.sh; lint checks the catalog.
  InfoPlist.xcstrings needs no new keys for the restored schemes.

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

### Manual checks left for Cole

Already confirmed on local builds 173–174 (2026-12-23): launcher rows under one Extensions header,
running extensions, ⌘K and Escape, form dropdown Escape and ⌘↵, the Settings pane, Store search,
`raycast://extensions/…`, the legacy `tinycast://extension/…` consent prompt, `raycast://confetti`, and a
`raycast://theme` link's dialog. Confirmed 2026-12-25–26: the menu-bar command, ray.so, and the Theme
command. Still to try by hand:

- **OAuth sign-in:** the next time an extension asks to sign in (Spotify Player, GitHub, Google Maps…),
  check the browser hands back to the extension.
- **Alias + Space** on a Raycast command, and editing a Raycast command's hotkey inline in Settings.
- **Backup** (the hand check left from step 5): make a backup, change Show in Launcher, then restore
  it. Confirm Show in Launcher returns to its saved value, both extension enable switches keep their
  local values, and installed extensions and their data remain intact.
- **Widgets:** ⌘K, the arrow keys and Manage Widgets on the row (the row itself, with Now Playing,
  Weather and Calendar, was confirmed on 175).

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
3. Hook inventory and clash list, written into this file. *Done 2026-12-23:* 121 paths classified (47 hook, 63 shared, 3 gone, 8 skipped); 0121 estimated at about 640 upstream-file lines plus 173 localization keys; clash list built by compiling, rounds recorded under Clash list.
4. 0120, then 0121 in steps that each build (decided 2026-12-23: **shrink while writing**: move every
   hunk that can live in our folder there, behind the `AppCore` facade, leaving one- or two-line calls in
   upstream files; the ~640-line inventory is the ceiling, not the target): model and service, launcher and Settings, backup, deep
   links and menu bar, themes; then the widget patches 0130–0134.
   *Done 2026-12-23 (stages a and b):* 0120 restores the runtime from `ba1faade` with the rename map
   above (snapshot SHA and map recorded in its README row); 0121 adds the hooks. Final upstream-file
   count for 0121, code only (`git diff --numstat` on upstream files, excluding the catalog, tests
   and docs): **464 insertions and 90 deletions (554 lines) in 41 files**, plus 210 restored
   localization keys and 19 doc lines; biggest overruns are
   `RootPaletteView` (110+/9− vs 85) and `DialogView` (35+/18− vs 20, the header restructure), covered
   by shrinking `SettingsProcessController` (18+/2− vs 65), `SettingsSearchCatalog` (4+/2− vs 32),
   `AppActionsMenu` (1 vs 36, its items live in our folder) and `MainAppLink` (16+/6− vs 35).
   `raycastExtensionsEnabled` is classified deliberately excluded in `SettingsBackupCoverage` now (no
   `SettingsData` field carries it, and it has no `SettingsFileKey`); the stage-c backup wiring is just
   the `extensionsShowInLauncher` field, whose coverage entry already claims the mirrored slot.
   `EntryShortcutSyncSource` keeps upstream's behavior: its test now pins legacy `extension:` IDs as
   unrecognized by sync, so the inventory's stage-a sync hook is dropped (sync is hidden here anyway).
   *Done 2026-12-23 (stages c, d and e):* stage c carries `extensionsShowInLauncher` through
   `SettingsBackup`/`SettingsBackup+Stores`, restores the `BackupExclusion.extensions` case, the
   `extensions.showInLauncher` settings-file key and its binding, and classifies the new key out of
   sync (15+/2− in 6 upstream files, the sixth being `SyncSettingScope`'s exhaustive switch);
   `raycastExtensionsEnabled` stays out of backups and settings.json, upstream's `extensionsEnabled`
   keeps its behavior, and preservation tests pin both (plus `extensions/`, `extension-data/`,
   ranking and favorites sentinel files surviving an import decode). Stage d registers the `raycast`
   and `com.raycast` schemes again, restores the `extensions` host exclusion in `DeepLink` and
   `DeepLinkCoordinator`, routes `raycast://extensions/…` (commands and Store installs, on either
   scheme) through the facade beside the built-in coordinator, and gives `LauncherCoordinator` its
   Raycast copy-link branches (25+/7− in 5 upstream files); menu-bar commands and background refresh
   needed no further wiring — the restored host and the stage-a/b `AppIndex` entries already carry
   them. Stage e lands the held 0011 pieces: `RaycastThemeCommand` and `RaycastThemeLinkPreview` in
   0120, `install()`/`publish()` and the preview modifier as one-line hooks in 0121 (6 lines), with
   the runtime-side theme/confetti forwarding confirmed already in the snapshot. The held 0001, 0006
   and 0007 pieces were likewise already resolved by stages a–b and d. Final upstream-file count for
   0121, code only (excluding the catalog, tests and docs): **510 insertions and 99 deletions (609
   lines) in 51 files**, plus 211 restored localization keys and 52 doc lines — against the
   inventory's ~632 counted lines.
   *Done 2026-12-24 (widgets, on the refreshed base `d86200bc`):* the held widget patches are back
   as 0130–0134 in their old order, each one commit on 0121 in the generated tree, adapted to
   `Features/RaycastExtensions/` and the `Raycast*` names (the fork's card is
   `RaycastExtensionWidgetCard`, upstream's native card keeping `ExtensionWidgetCard`). Upstream's
   #2162/#2164/#2165 stay inert beside the row: `AppCore.startWidgetRowGlue()` still keeps
   `settings.widgetLayout` empty, so upstream's strip, gallery and compact-widgets presentation
   never draw, while our row shows in Compact Mode through the `.compactBar` presentation (the
   window grows by `WidgetStrip.height(metrics:)`). 0115's helper is ported to the native project
   as the `NowPlayingBridge` dynamic-library target (`Helpers/NowPlayingBridge/`), embedded and
   signed into `Contents/Helpers` and verified in the Release bundle. Final upstream-file counts
   per patch, code only (`git diff --numstat` on upstream's `Tinycast/` and `Packages/` files,
   excluding the catalog, tests and docs; catalog insertions in brackets): **0130: 0 lines** (208
   catalog insertions, everything else in fork-owned folders); **0131: 112+/50− in 10 files** (312
   catalog insertions); **0132: 97+/17− in 19 files** plus 128 `project.pbxproj` lines for the
   helper target (2,144 catalog insertions); **0133: 0 lines** (fork-owned runtime files only);
   **0134: 31+/25− in 6 files** (572 catalog insertions). A test pinning Cole's saved `widget-row.json` (Now Playing,
   Weather, Schedule, span 4 each) decodes into its three placements.
5. Upgrade tests, then two reviewers.
   *Done 2026-12-26 as scripted checks (Cole's choice over the throwaway-profile GUI run):* against
   0.22.0 (`ac2e0404`), no `AppSettingsKey` or `SettingsFileKey` was removed or renamed (`AppSettingsKey` only added
   `showWidgetsInCompactMode`, `raycastExtensionsEnabled` and Debug-only `extensionDeveloperMode`;
   `SettingsFileKey` only added `showWidgetsInCompactMode`); the
   backup format stays 2 and `SettingsData` only gains an optional field, so a 0.22.0 backup decodes;
   every on-disk name (`extensions/`, `extension-data/`, `extension-support/`, `extension-*.json`,
   `widget-row.json`, `launcher-ranking.json`) is unchanged. Cole's own profile went 0.22.0 → 173 → 177
   with all 24 extensions and their data in place. Full suite 3377/3378 (the known upstream `.jsx` case),
   including `RaycastPreservationTests`. Still by hand: a backup made and restored on the new build.
6. **Staged rollout:** push and enable sync only. Give `rosebled-beta.yml` a manual *candidate* mode
   that builds and signs the verified `main` commit without needing an upstream beta tag (today a
   missing or superseded tag ends in a successful skip, and a disabled workflow can't be
   dispatched): enable it with scheduled publishing gated off, dispatch a candidate, install it and
   use it for a while; then turn on scheduled beta and stable releases. Never enable all three at once.
   *2026-12-26:* pushed to `main` (`9625bb31`) with only the sync enabled. `rosebled-beta.yml` gained
   the `candidate` input; scheduled runs stay off until the repository variable
   `ROSEBLED_BETA_SCHEDULE` is `on`.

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
