# Changelog — The Bible Maker

## Overview

**The Bible Maker** *(formerly Dark-Skinned iBiblia)* is an independent offshoot originally derived from [iBiblia](https://github.com/rubiot/ibiblia) by Rúbio R. C. Terra and maintained independently at [SalitaNgDiyos/The-Bible-Maker](https://github.com/SalitaNgDiyos/The-Bible-Maker). It is **not** a continuation of upstream `rubiot/ibiblia`, though it preserves compatibility with `.bib` project files while expanding into a native 64-bit Windows (`x64`) & Linux (`x86_64`) Bible translation, alignment, and direct GitHub/Timotheos publishing workstation.

## Version History

### 0. Version 2.0.0.089 (2026-12-30) - Extra Reference Bibles (Reference 3 & 4) in Reference 2 Panel
* **Reference 2 dropdown & external Bibles (`external_ref_bible.pas`, `formprincipal.pas`, `Verse.pas`):** Added a Reference 2 panel switcher dropdown and **+ Bibles** dialog to load up to 2 extra external Bible files (**Reference 3** & **Reference 4**, 4 Bibles total) directly from theWord, e-Sword, USFM/USFX, MySword, SWORD, or `.zip` archives without modifying the `.tbm`/`.bib` project database, with KJV `pare_ref` fallback for LXX/Catholic projects.

### 0a. Version 2.0.0.088 (2026-12-18) - Auto Update Assoc./Translation Memory and Work Text 2 TM
* **Update Assoc./Translation Memory (`formprincipal.pas`, `formprincipal.lfm`, `Project.pas`):** Renamed **Recreate association memory** to **Update Assoc./Translation Memory** and made it run automatically every time a project is loaded.
* **Work Text 2 TM contribution (`Project.pas`):** When Destination 2 / Work Text 2 is enabled, links saved in Work Text 2 (`pare_pares2`) now contribute to Association/Translation Memory alongside Work Text 1.
* **User Guide (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Updated the in-app User Guide to document the automatic update on project load and Work Text 2 Translation Memory support.

### 0a. Version 2.0.0.087 (2026-12-17) - Project File Location Dialog
* **Project file location (`formprincipal.pas`):** Added **Project → Project file location...** showing the open project's file name, formatted file size, full path, and folder path, with **Open folder** (highlighting the file in Explorer on Windows / opening the directory on Linux) and **Copy path** buttons.

### 0a. Version 2.0.0.086 (2026-12-17) - About / Author's Comment Format Fixes
* **About page & module metadata (`project_exporter.pas`, `esword_usfm.pas`, `myswordmodule.pas`, `github_publisher.pas`):** Converted HTML `about=` pages (including multiline `\` continuations) into clean single-line RTF in theWord exports (`.ont/.ot/.nt`), switched e-Sword `.bbli` exports to the native `Details` schema (`Title`, `Abbreviation`, `Information`, `Version=4`, `OldTestament`, `NewTestament`, `Apocrypha`, `Strongs`, `RightToLeft`), added a `Description` fallback for MySword `Details.Title`, wrapped USFM `copr.htm` with `<!DOCTYPE html>` and `<meta charset="utf-8">`, and read multiline `about=\` values reliably in USFM, e-Sword, and `UpsertAboutInProperties`.

### 0a. Version 2.0.0.085 (2026-12-11) - Swete Layout Without Empty Verses
* **Swete layout (`include/lxx_swete_defs.inc`, `scripts/lxx/profiles/build_swete.py`):** The Swete layout (File > New project, Convert to LXX) no longer has the 523 verses that have no Greek word in Swete's edition (Gen 31:51, 1Sa 17:12-31, Ode 10:1-51 and others): it now has 28,887 verses instead of 29,410, so a Swete USFM or theWord module imports with no empty verse. Projects already made with the old Swete layout keep their rows.

### 0. Version 2.0.0.081 (2026-12-07) - Fix Timotheos Bidirectional Verse Synchronization on Linux
* **Fix Timotheos Sync (`tanglaw_sync.pas`):** Fixed `CurrentUnixMs` on Linux to return true UTC epoch milliseconds via `fpGetTimeOfDay` (matching Node.js `Date.now()` instead of local-time `DateTimeToUnix`, which wrote future-dated timestamps that blocked Timotheos -> TBM sync across multi-folder setups), clamped leftover future-dated `ibiblia-sync-out.json` timestamps, broadened `/proc` process detection to full `cmdline`, and added `Timotheos Study Bible` candidate folders.

### 0. Version 2.0.0.080 (2026-12-05) - Fix Exporting Over Existing USFM / USFX Modules
* **Fix USFM/USFX Overwrite Export (`project_exporter.pas`):** Added `ExportPublishModeForFile` so replacing an existing `.usfm`, `.sfm`, `.usfx`, `.xml`, or USFM `.zip` file uses text/file replacement instead of `epSQLiteModule`, fixing the `file is not a database (SQLite 26)` error.

### 0. Version 2.0.0.079 (2026-12-05) - Fix F9 Work Text Edit Mode Shortcut & Work Text Labels
* **Fix F9 Shortcut (`formprincipal.pas`):** Registered `FActionEditWorkPanel` with `ActionList1`, attached a menu item to `MainMenu1`, and wired `KeyPreview` `FormKeyDown` so pressing `F9` reliably enables Edit Mode on the current Work Text panel on Linux GTK2 and Windows.
* **Work Text Labels:** Updated `"Work"` UI text labels to `"Work Text"` (`Work Text`, `Work Text 1`, `Work Text 2`) across panels, Chapter Panel tabs, menus, dialogs, and English localization.

### 0. Version 2.0.0.078 (2026-12-05) - Real-Time Chapter Panel Updates From All 4 Verse Panels
* **Real-Time Chapter Panel Sync (`Project.pas`, `chapterview.pas`, `formprincipal.pas`):** Added `LiveChapterRevision` and live current-verse substitution inside `TProject.GetChapterText` (reading live `FVerseMemo.Text` while typing in Edit Mode and live in-memory `FAVersiculo[...].Text`/`.Pairs` for Source, Destination, Reference 1, Reference 2, and Interlinear) driven by an 80ms debounced refresh from `TMainForm.VerseChanged`.
* **In-App User Guide (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Updated Topic 17 through `v2.0.0.078`.

### 0a. Version 2.0.0.077 (2026-12-05) - Remove "Remove associations?" Warning Dialog on Verse Edit
* **Direct Verse Edit Save (`Project.pas`):** Removed the `Remove associations?` (`This edit will remove N associated text member(s). Continue?`) confirmation prompt when saving edits to Source or Destination text; edits now apply directly while still preserving all unaffected word associations.

### 0a. Version 2.0.0.076 (2026-12-04) - Fix Linux GTK2 Repaint Artifacts During Panel Bounce Swap
* **Clean Panel Repaint (`formprincipal.pas`):** Added recursive `RepaintAllVersePanels` invalidation across `CenterPanel` and all 4 Bible panels/children during bounce animation frames, on `StopPanelBounce`, and after `ApplyDestinationPanelOrder` (with subtle capped overshoot) to eliminate X11/GTK2 overlap pixmap artifacts.

### 0a. Version 2.0.0.075 (2026-12-04) - Per-Project Panel Layout Persistence & Live-View Bounce Edit Mode
* **Per-Project Panel Layout Persistence (`formprincipal.pas`):** Saved Bible panel order (`layout.panel_order`) and splitter heights (`layout.splitter_pos`) directly inside each project file so every project automatically restores its own saved panel arrangement when opened.
* **Live-View Edit Panel Mode with Hand/Grab Pointer & Bounce Swap (`formprincipal.pas`):** Removed the opaque highlight overlay covering the 4 Bible panels so you can always see your active verses while rearranging, replaced it with a hand/grab pointer (`crHandPoint` -> `crDrag`), and made dragging a panel over another immediately move the displaced panel into the vacated slot with a smooth spring-bounce animation.
* **In-App User Guide (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Updated Topic 17 and illustrations through `v2.0.0.075`.

### 0a. Version 2.0.0.074 (2026-12-04) - Eliminate O(N^2) Startup Validation Lag on Heavily Associated Projects
* **Fast Opening of Heavily Associated Projects (`SuggestionManager.pas`):** Added missing SQLite indexes (`traducoes_lori_idx`, `traducoes_ldes_idx`, `slor_lori_idx`, `slde_ldes_idx`, and covering `association_memory_occurrence_cov_idx`) and converted `TSuggestionManager.Validate` checks from `COUNT(*)` to short-circuiting `EXISTS(...)`, eliminating the $O(N^2)$ full-table scan of `traducoes` during `OpenProject` on mature NT/OT projects with thousands of associated verses.

### 0a. Version 2.0.0.073 (2026-12-04) - Fast Large-Project Switching & Reliable Bible Panel Persistence
* **Fast Project Switching (`Project.pas`):** Wrapped `FArvore.Items.Clear` in `CloseProject` inside `BeginUpdate`/`EndUpdate` with `OnChange`/`OnSelectionChanged` temporarily detached (and batched `OpenProject` tree updates), eliminating the multi-second GTK2 lag when closing large 30,000+ verse LXX/OT projects to switch to another project.
* **Reliable Bible Panel Order Persistence (`formprincipal.pas`):** Cleared `Align = alTop` / `alBottom` on `ScrollBoxSrcVerse` / `ScrollBoxRef2Verse` and removed circular `Splitter2..4` bottom anchors inside `ApplyDestinationPanelOrder`, re-applied panel order after restoring splitters in `FormShow`, and saved panel order on `FormDestroy` so rearranged Bible panels stay put across project switches and restarts.

### 0a. Version 2.0.0.072 (2026-12-04) - Fix Slow First-Instance File Picker on Linux
* **Fast Linux File Chooser (`linux_gtk_fast_env.pas`, `TheBibleMaker.lpr`, `formprincipal.pas`):** Added `linux_gtk_fast_env` before `Interfaces` on Linux to set `GIO_USE_VFS=local`, `GIO_USE_VOLUME_MONITOR=unix`, and `NO_AT_BRIDGE=1` (without overriding user-set values) before `gtk_init`, eliminating the multi-second first-open stall caused by GVfs network/volume-monitor and AT-SPI2 D-Bus probing on KDE Plasma / Debian. Also initialized `OpenDialog1.InitialDir` to the active project or home directory so GTK2 does not stall scanning "Recently Used".

### 0a. Version 2.0.0.071 (2026-12-04) - Individual Books / Chapters / Verses Separate-File GitHub Commits
* **Individual Books GitHub Commit (`github_publisher.pas`, `form_github_publish.pas`, `FormExportSelection.pas`, `formprincipal.pas`):** Added **Individual Books / Chapters / Verses (separate file per book)** alongside **Entire Bible (single file)** in **Commit Destination Text to GitHub**. Click **Choose books...** to pick any combination of books, chapters, and verses using the familiar checkable Bible tree (Books -> Chapters -> Verses); each selected book is committed to its own separate file in one atomic commit (writing full books cleanly and merging partial chapter/verse selections into existing book files).
* **In-App User Guide (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Updated Topic 16 (GitHub Publish & Live Sync) and illustrations through `v2.0.0.071`.

### 0a. Version 2.0.0.070 (2026-12-04) - Remove Unsaved Changes Hover Tooltip in Verse Editor
* **Editor Hover Tooltip (`VerseMemo.pas`):** Cleared `FEditorPanel.Hint` so child editor controls no longer pop up an intrusive `Unsaved changes` tooltip over the verse text while editing (the `Unsaved changes` label on the edit toolbar remains visible).

### 0a. Version 2.0.0.069 (2026-12-04) - Auto-Size Comment Popup to Text & Fix Linux Build
* **Compact Comment / Footnote Popup (`theword_translator_note_editor.pas`):** `TTranslatorNotePreviewWindow` now measures its rendered text lines and sizes itself snugly to the actual text width and height (up to 440x300, showing a vertical scrollbar only when needed) instead of a fixed 440x160 box.
* **Linux Build Fix (`TheBibleMaker.lpr`):** Removed `g_set_application_name` / `glib2` (unavailable in FPC 3.2.2's `glib2` unit) while keeping `gdk_set_program_class('The Bible Maker')` so Linux builds cleanly with the updated KDE Plasma taskbar identity and custom icon.

### 0a. Version 2.0.0.068 (2026-12-04) - Fix Linux GTK2 WM_CLASS & Taskbar App Icon
* **X11 WM_CLASS & Taskbar Label (`TheBibleMaker.lpr`, `app_updater.pas`):** Call `g_set_application_name('The Bible Maker')` and `gdk_set_program_class('The Bible Maker')` under `LCLGTK2` right after `Application.Initialize` (and set `StartupWMClass=The Bible Maker` in `thebiblemaker.desktop`) so KDE Plasma displays **The Bible Maker** on the taskbar hover thumbnail instead of `iBiblia`.
* **Runtime App Icon (`ui_icons.pas`):** Updated `LoadApplicationIcon` to load `TheBibleMaker.png` (or embedded `MAINICON`) instead of overwriting `Application.Icon` with the legacy `IBIBLIA_APP_ICO` resource at startup.

### 0a. Version 2.0.0.067 (2026-12-04) - Fix Taskbar Thumbnail App Name on Linux
* **Taskbar / Desktop Identity (`TheBibleMaker.lpr`, `app_updater.pas`):** Set `Application.Title := 'The Bible Maker'` before `Application.Initialize` and added `StartupWMClass` to `~/.local/share/applications/thebiblemaker.desktop` (refreshing existing desktop entries missing `StartupWMClass`) so KDE Plasma and other Linux desktops display **The Bible Maker** instead of `iBiblia` on taskbar hover thumbnails.

### 0a. Version 2.0.0.066 (2026-12-04) - Fix Access Violation When Opening Update Dialog on Linux
* **Updater Crash Fix (`unitupdate.pas`):** Fixed `EAccessViolation` on Linux GTK2 when checking for updates and opening the update dialog. `TCheckThread.Deliver` and `TStageThread.Deliver` previously freed `Self` and launched `TUpdateForm.ShowModal` directly inside `TThread.Queue` (`CheckSynchronize`), causing re-entrant event-loop / freed-thread crashes. Worker cleanup and modal dialog presentation are now deferred onto the normal LCL event loop via `Application.QueueAsyncCall`, and worker threads start suspended until `FreeOnTerminate := False` is set.

### 0a. Version 2.0.0.065 (2026-12-04) - Rebrand Remaining UI Labels & Modified Project Files to The Bible Maker
* **User-Facing UI & Localization (`formprincipal.pas`/`.lfm`, `FormApplicationPreferences.pas`, `FormNewProject.pas`, `FormProjectProperties.pas`, `FormVerseRules.pas`, `Project.pas`, `unitskins.pas`, `esword_usfm.pas`, `sword_module.pas`, `tls_runtime.pas`, `pcre_dll.pas`, `crash_tracker.pas`, `project_change_log.pas`, `unitabout.pas`, `FormNewFeaturesGuide.pas`, `languages/TheBibleMaker.*.po/.mo`):** Replaced remaining user-facing `iBiblia` labels, sync captions, dialogs, and User Guide strings with `The Bible Maker`, while preserving upstream credit to Rubio R. C. Terra (`rubiot/ibiblia`) in Help -> About, `NOTICE.md`, `README.md`, and historical release notes.
* **Modified-Only File Renames:** Renamed only project, resource, icon, and catalog files created or modified by The Bible Maker (`TheBibleMaker.lpi`, `TheBibleMaker-linux.lpi`, `TheBibleMaker.lpr`, `TheBibleMaker.ico`, `TheBibleMaker.rc`, `TheBibleMaker.res`, `languages/TheBibleMaker.*`, and removed duplicate `packaging/linux/iBiblia.png`), updating CI workflows and build scripts accordingly while keeping all 50 untouched upstream `iBiblia` files under their original names.

### 0a. Version 2.0.0.064 (2026-12-03) - Tree Rearrange Default, Close-Time GitHub Prompt Toggle & User Guide Update
* **Tree Rearrange Default (`formprincipal.pas`):** `Tools -> Rearrange books, chapters and verses` now always starts unchecked/disabled by default on every restart instead of re-enabling from saved settings.
* **Toggleable Close-Time GitHub Push Prompt (`formprincipal.pas`, `form_github_publish.pas`):** Added `Project -> Confirm GitHub push before closing` and a matching checkbox under `Publish to GitHub -> Book Code Commit` (persisted as `opcoes` -> `github.confirm_push_on_close`, default enabled) to turn the uncommitted-changes exit prompt on or off.
* **In-App User Guide (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Updated the User Guide through `v2.0.0.064` to document the zoomable User Guide + `Help -> User Guide` top-level menu, unlimited Edit Mode Undo/Redo after saving, Edit Panel Mode drag-and-drop 4-panel rearrangement, toggleable close-time GitHub push confirmation, and the unchecked Tree Rearrange startup default.

### 0a. Version 2.0.0.063 (2026-12-03) - Fix FZoomPercent Field Visibility in TFormUserGuide
* **Build fix (`unitabout.pas`):** Moved `FZoomPercent: Integer` from the default `published` section into `private` on `TFormUserGuide` (`Error: Symbol cannot be published, can be only a class`).

### 0a. Version 2.0.0.062 (2026-12-03) - Fix SetPanelEditMode Parameter Name Shadowing
* **Build fix (`formprincipal.pas`):** Renamed `TMainForm.SetPanelEditMode` parameter `Enabled` to `AEnabled` to avoid colliding with `TControl.Enabled` in `{$mode objfpc}`.

### 0a. Version 2.0.0.061 (2026-12-03) - Fix VerseMemo Undo/Redo Button Skinning on Linux/Windows
* **Build fix (`VerseMemo.pas`):** Removed undeclared `UIButtonBgColor` and wrapped `HookButtonControl` for `FUndoButton`/`FRedoButton` in `{$IFDEF WINDOWS}` matching `FSaveButton`.

### 0a. Version 2.0.0.060 (2026-12-03) - Fix VerseMemo Implementation Uses Ordering
* **Build fix (`VerseMemo.pas`):** Moved `uses unitskins, ui_style, performance_debug;` immediately after `implementation` before `type TVerseEditHistoryBucket` so Linux and Windows builds compile cleanly.

### 0a. Version 2.0.0.059 (2026-12-03) - Drag-and-Drop 4-Panel Rearrangement with Edit Panel Mode Toggle
* **Edit Panel Mode & Drag-and-Drop Panel Swapping (`formprincipal.pas`):** Added a toggleable Edit Panel Mode (**View -> Rearrange Bible panels (drag & drop)** and a matching toolbar toggle button beside the Chapter Panel button). While enabled, high-contrast drag overlays appear on all 4 Bible panels (Source, Work, Reference 1, Reference 2) so you can drag any panel onto another to swap their positions cleanly without interfering with normal word-clicking. Custom panel order is saved in `TheBibleMaker.ini` (`leiaute.panel_order`) across restarts and restored to default by **View -> Restore panel arrangement**.

### 0a. Version 2.0.0.058 (2026-12-03) - Unlimited Edit Mode Undo/Redo (Even After Saving)
* **Unlimited Edit Mode Undo/Redo (`VerseMemo.pas`, `theword_wysiwyg_editor_control.pas`):** Added unlimited per-verse, per-panel undo/redo history that persists across saves, editor close/reopen, and WYSIWYG/Raw mode switches. Added **Undo** and **Redo** buttons directly beside **Save** in the edit toolbar, wired to **Ctrl+Z** and **Ctrl+Y** (and **Ctrl+Shift+Z**) in both WYSIWYG and Raw modes.

### 0a. Version 2.0.0.057 (2026-12-03) - Fix v2.0.0.056 Build Error on User Guide Memo Mouse Wheel
* **Build fix (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Exposed `OnMouseWheel` via a `TMemo` subclass (`TGuideMemo` / `TSimpleGuideMemo`) and added `Types` to `uses` so Ctrl+Mouse Wheel zooming compiles cleanly on Linux and Windows.

### 0a. Version 2.0.0.056 (2026-12-03) - Zoomable User Guide & Top-Level Help Menu Placement
* **Zoomable User Guide (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Added zoom controls (70% to 220%) via `Ctrl + Mouse Wheel`, `Ctrl + +` / `Ctrl + -` / `Ctrl + 0`, and footer `-` / `100%` / `+` buttons, scaling both the guide text and the visual illustration canvas cleanly.
* **Main Help Menu (`formprincipal.pas`, `FormNewFeaturesGuide.pas`):** Moved the User Guide to the top of the main **Help** menu as **Help -> User Guide** (`Shift+F1`).

### 0a. Version 2.0.0.055 (2026-12-03) - Comprehensive User Guide Update (v1.0.0.71 - v2.0.0.055)
- Added: `F9` keyboard shortcut to enable Edit Mode on the current Work panel.
- Changed: Renamed all "Destination" UI text labels to "Work" (Work, Work 1, Work 2, Work text, Tagged work text) across panels, Chapter Panel tabs, menus, dialogs, and English localization.
* **In-app User Guide (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Expanded the Shift+F1 User Guide from 14 to 18 topics with 4 new custom visual illustrations covering Dual Destinations & Linked Association Memory, all 6 Versification Profiles (KJV, LXX Rahlfs/Swete/Brenton Greek master, Catholic, Orthodox) & Brenton import guard, Direct GitHub Publishing / Scoped Commits / Auto-Commit on Verse Change / Startup Diff Check / Close Guard, Lossless USFM/USFX paragraph round-trips, Raw Edit on all 4 panels, Chapter Panel right-edge toggle, Change Log verse diffs, Safe Restore, and Association Memory self-heal.

### 0a. Version 2.0.0.054 (2026-12-03) - Fix v2.0.0.053 Build Errors
* **Build fix (`formprincipal.pas`, `github_publisher.pas`):** Changed `TGitHubStartupDiffNotify` to pass primitive parameters (avoiding an unresolved type reference in `formprincipal.pas`'s interface section), replaced `GetCurrentThreadId` with `InterlockedIncrement` for temp directory naming, used `Default(TGitHubStartupDiffResult)` instead of `FillChar`, and used the 1-argument `FileAge` + `FileDateToDateTime` call.

### 0a. Version 2.0.0.053 (2026-12-03) - Optional Auto-Commit Single Verse to GitHub on Verse Change
* **Auto-commit on verse change (`github_publisher.pas`, `Project.pas`, `formprincipal.pas`, `form_github_publish.pas`, `destination_slots.pas`):** Added a per-destination toggle (`github.auto_commit_on_verse_change`, available in **Project -> Auto-commit verse to GitHub on verse change** and in **Publish to GitHub -> Book Code Commit**). When enabled and online, navigating away from a verse whose Destination text was just saved enqueues a background single-verse merge commit that updates only that newly saved verse line in its book file and leaves all other verses untouched; offline/network failures are skipped non-intrusively in the status bar.
* **Startup GitHub diff check (`github_publisher.pas`, `formprincipal.pas`):** On project open/startup, runs a background check comparing the active destination's book text against the GitHub repo file and its latest commit timestamp; when TBM holds newer local data, recommends including all newer book changes on the next commit (including the next auto-commit on verse change) rather than only the current verse.
* **Tests (`tests/github_book_commit_test.pas`, `tests/destination_slots_test.pas`):** Added unit tests verifying single-verse patch merging, ISO UTC timestamp parsing, and Destination 1/2 slot swapping of `github.auto_commit_on_verse_change`.

### 0a. Version 2.0.0.052 (2026-12-03) - Fix Active-Verse Revert After Batch Replace & v2.0.0.051 Build Fix
* **Batch verse replace / import (`Project.pas`):** `ApplyVerseTexts` (and `ClearText`) now invalidate the cached chapter snapshot and reload the active verse views (`AfterVerseScroll`) immediately after returning to the current verse. Previously, the active verse view kept its stale pre-replace text until `SaveProject` ran `BeforeVerseScroll`, which silently wrote the old text back over the newly replaced verse even though the Change Log diff recorded the replacement.
* **GitHub close-confirmation build fix (`Project.pas`):** Fixed `SaveProjectCore` to read the `Modificado` property instead of an undeclared `FModificado` field.
* **Tests (`tests/project_apply_verse_texts_log_test.pas`):** Added regression test `ActiveVerseRetainsReplacedTextAfterSave` verifying that replacing the active verse and saving preserves the new text.

### 0a. Version 2.0.0.051 (2026-12-03) - Confirm Pushing Uncommitted GitHub Changes Before Closing

* **Close confirmation for GitHub-linked projects (`formprincipal.pas`, `github_publisher.pas`, `form_github_publish.pas`, `Project.pas`, `destination_slots.pas`):** Tracks per-destination uncommitted changes (`github.has_uncommitted_changes`, swapped automatically between Destination 1 and Destination 2) whenever a linked project is modified or saved, and clears the flag after a successful GitHub commit/publish (or when already up to date). When closing The Bible Maker with uncommitted GitHub changes, a confirmation dialog asks whether to push now (**Yes**), close without pushing (**No**), or cancel closing (**Cancel**).
* **Tests (`tests/github_book_commit_test.pas`, `tests/destination_slots_test.pas`):** Added regression tests for the close prompt and Destination 1/2 slot swapping of `github.has_uncommitted_changes`.

### 0a. Version 2.0.0.050 (2026-12-03) - Brenton USFM Import Guard & Right-Edge Chapter Panel Resize

* **Chapter panel toggle (`formprincipal.pas`):** Hiding or showing the chapter panel now shrinks or expands the main window from its right edge flush to the 4 verse panels without resizing them (in normal window state; startup restore keeps the saved window width without double-shrinking).
* **Versification mismatch guard (`esword_usfm.pas`, `FormBookImport.pas`):** When importing or replacing books from a USFM/USFX file into a non-Brenton project (`LXX (Rahlfs)`, `KJV`, etc.), The Bible Maker now detects Brenton numbering signals (lettered `\v` labels like `50a`/`5a`, a `\rem` header mentioning Brenton/`grcbrent`, or verse numbers above a chapter's row count) and prompts with a clear warning defaulting to **No** before opening the import dialog.
* **Tests (`tests/usfm_usfx_paragraph_export_test.pas`):** Added `TestBrentonIntoNonBrentonImportGuardDetectsLettersRemAndOverflow` verifying lettered labels, `\rem` detection, overflow warnings, and no false positives on Brenton projects or clean Rahlfs files.

### 0a. Version 2.0.0.049 (2026-12-03) - A Button Shows or Hides the Chapter Panel

* New: a toolbar button (and View > Show chapter panel) shows or hides the chapter panel on the right, the one with the Source, Destination and Reference tabs. When you hide it, the middle panels use the whole width. The width you dragged the panel to is remembered while it is hidden, so it comes back the same size, and the program also remembers after a restart whether the panel was shown or hidden. Restore panel arrangement shows it again at the default width.

### 0a. Version 2.0.0.048 (2026-12-03) - A Project That Cannot Be Opened Shows a Message Instead of Crashing

* Fixed: when a project could not be opened, or the open project could not be saved and closed first, The Bible Maker stopped with the crash report "unable to open database file". It now says which file could not be opened and why. The project might still be zipped, its folder might not be writable, or its USB or external drive might be disconnected. The program keeps running.

### 0a. Version 2.0.0.047 (2026-12-03) - The LXX (Brenton) Layout Now Follows Brenton's Greek

* Changed: the LXX (Brenton) verse layout is rebuilt from Brenton's Greek text (eBible.org's public-domain Brenton Greek) instead of Brenton's English. Its 53 books and 28,597 verses are the verses of the Greek, with Brenton's own numbers and lettered verses, so a project in this layout has no empty Greek verse. For example, Gen 8:4 is now the ark resting, as in the Greek, and 1 Kingdoms 18 has 18:6-8 and 18:12-16, because the Greek has no 18:1-5 or 18:9-11. Each verse's KJV verse is now found word by word in the tagged LXX Brenton+ module.
* New: in an LXX (Brenton) project, book import reads USFM and USFX verse numbers as Brenton's printed labels. So \v 35a and \v 12 land on their own rows. Rahlfs projects keep reading \v as the row position.
* New: scripts/lxx/profiles/build_brenton_greek.py builds the layout, and build_brenton_project.py builds a Brenton project from an existing project with the tagged Greek cut to Brenton's verses.

### 0a. Version 2.0.0.046 (2026-12-02) - Rahlfs-Only Verses Import Into Their Own Rows

* Fixed: in a project laid out by the LXX (Rahlfs) verse numbering, replacing or adding a book from a USFM or USFX file joined every verse beyond the KJV length of its chapter onto the previous verse. For example, Rahlfs Gen 32:33 was glued onto 32:32, and Exodus 7:26 to 7:29 would have been glued onto 7:25. Each verse number in the file now goes to its own row. Projects with KJV numbering keep the old behaviour.
* New: verses of the imported file that have no row in the project are now listed by reference, in the import dialog, in the message after the import and in the change tracker, instead of only being counted.

### 0a. Version 2.0.0.045 (2026-12-02) - Restore No Longer Deletes the Backup It Is About to Unpack

* Fixed: restoring a project could fail with a misleading message that the zip file does not contain a project. Automatic backups keep only the newest 2, and the safety copy made just before a restore counted as one of them, so it could delete the older backup you were restoring before it was unpacked. The safety copy before a restore is now a kept backup that is never deleted automatically. A backup file that no longer exists now says so, instead of claiming it holds no project.

### 0a. Version 2.0.0.044 (2026-12-02) - Book Replacements Show a Verse-by-Verse Diff in the Change Tracker

* New: when you replace or add a book, the project change tracker now lists every verse that changed with its old text and its new text side by side, old words in red and new words in green, the same diff it already showed for single-verse saves. Before, it only said that a book was replaced. Verses whose text did not change are left out and counted. A big book shows its first 100 changed verses, with Show 200 more and Show all verses buttons under the list. Find and Replace in project, and its Undo and Redo, are listed the same way.
* Fixed: the tracker cut the details of every entry at about 1,000 characters when it read them back, so long entries (several saved verses, for example) were clipped. They now show in full.

### 0a. Version 2.0.0.043 (2026-12-02) - Chapter Opening Paragraphs Keep Their First-Line Indent

* Fixed: when a USFM or USFX file is imported, the paragraph that opens a chapter now keeps its first-line indent (<PF>), like every other paragraph. Before, the first verse of every chapter came in flush left. A chapter that opens with indented speech keeps <PI1><PF>, and a heading before the paragraph stays in front of it. Exporting and importing again gives back the same text.

### 0a. Version 2.0.0.042 (2026-12-02) - Orthodox Verse Layout Misprints Corrected

* Fixed: five verse numbers misprinted in the Apostoliki Diakonia edition now get their right numbers in the Orthodox layout: 1 Maccabees 3:9 (printed 6) and 3:51 (printed 52 twice), Exodus 38:26 (printed 2), Numbers 15:19 (printed 9) and Job 34:27 (printed 7). They were lettered verses (6a, 52a, 2a, 9a, 7a) before. The number of verses and their KJV verses are unchanged, so projects already converted keep their text and links.

### 0a. Version 2.0.0.041 (2026-12-01) - Orthodox (Apostoliki Diakonia) Verse Layout

* New: Orthodox Old Testament verse layout for new projects and for converted copies. It follows the Greek Orthodox (Apostoliki Diakonia) Septuagint: 53 books in its order, with 3 Kingdoms, 2 Esdras (Ezra), Susanna, Bel and the Dragon, the Prayer of Azariah and Psalm 151 as units of their own, and its Greek verse numbers and lettered verses. Each verse is tied to its KJV or KJV Apocrypha verse by matching its Greek with the Rahlfs text, so KJV-numbered texts and modules load into the right verses.
* Changed: the menu is now Convert to LXX, Catholic or Orthodox verses, with Rahlfs, Swete, Brenton, Catholic and Orthodox. Converting a KJV Brenton project to the Orthodox layout loses and copies no Greek and no English. The few verses the Orthodox numbering has no place for join the end of the verse before and the whole old row is kept in the project (pares_kjv_unplaced).

### 0a. Version 2.0.0.040 (2026-12-01) - Catholic (Douay-Rheims) Verse Layout

* New: Catholic (Douay-Rheims) Old Testament verse layout for new projects and for converted copies. It has the 46 books of the Douay-Rheims in its order and with its names (Josue, 1-4 Kings, Paralipomenon, Tobias, Ecclesiasticus, Machabees ...), and the Vulgate's chapters and verses: Psalm titles numbered as verses, Esther 10:4-16:24, Daniel 3:24-90, 13 and 14, and Baruch 6. Each verse is tied to its KJV or KJV Apocrypha verse with the STEPBible TVTMS rules, so KJV-numbered texts and modules load into the right verses.
* Changed: the menu is now Convert to LXX or Catholic verses, with Rahlfs, Swete, Brenton and Catholic. Converting a KJV Brenton project to the Catholic layout loses and copies no Greek, English or link.
* Tests: added CatholicProfile with hand-checked verses.

### 0a. Version 2.0.0.039 (2026-12-01) - Swete and Brenton Verse Layouts

* New: Swete and Brenton LXX verse layouts. File > New project offers KJV, LXX (Rahlfs), LXX (Swete) and LXX (Brenton) for the Old Testament. Each layout has its own books in its own order, its own chapter and verse numbers (lettered verses such as 3 Kingdoms 2:35a included) and the KJV verse each verse matches, so KJV-numbered texts and modules load into the right verses and exports still work.
* Swete: 53 books and 29,410 verses as in Swete's edition (verse list of eliranwong/LXX-Swete-1930), each tied to its KJV verse from the Swete numbers marked in the SweteLXX+ module. Brenton: 53 books and 28,616 verses as in Brenton's edition (eBible.org's public-domain Brenton), in Brenton's book order, each tied to its KJV verse by Brenton's English wording.
* Changed: Convert to LXX now asks which layout to use (Rahlfs, Swete or Brenton). Converting a KJV Brenton project to each of them loses and copies no Greek, English or link. KJV Apocrypha rows the layout keeps inside another book (Additions to Esther ...) now fill those verses; the rest stay as rows of their own.
* Tests: added SweteProfile and BrentonProfile with hand-checked verses.

### 0a. Version 2.0.0.038 (2026-12-01) - Versification Profiles

* Changed: the LXX (Rahlfs) verse layout is now one of a set of versification profiles. Each profile is a data table of the books in that edition's order, its chapters and verses, verse labels such as 1a, and the KJV verse each verse matches. This prepares TBM for the Swete, Brenton, Orthodox and Catholic layouts. Projects and behaviour are unchanged.
* Tests: added ProfileLayerMatchesRahlfs.

### 0a. Version 2.0.0.037 (2026-12-01) - Association Memory Replay Fix

* **Association Memory (`association_memory_service.pas`):** Fixed the cause of the Association Memory error (a change removes a pair the memory no longer has): changes recorded before the memory was marked as needing a fresh replay were kept and later replayed a second time. They are now dropped at that point. This takes the fix from the 2.0.0.034 patch; the safety net from 2.0.0.036 stays in place.
* **Tests (`tests/associationmemoryservicetest.pas`):** Added `InvalidatedChangesAreNotReplayedAgain`, which reproduces the error without the fix.

### 0a. Version 2.0.0.036 (2026-12-01) - Association Memory Self-Heal, LXX Row Order and Rahlfs Proverbs 25-29

* **Association Memory self-heal (`Project.pas`, `association_memory_service.pas`):** Fixed: saving no longer stops with an Association Memory error when the saved memory has drifted from the recorded changes (a change removes a pair the memory no longer has). The changes are dropped and the memory is rebuilt from the saved verses.
* **LXX row order (`project_book_import.pas`):** Fixed: opening an LXX (Rahlfs) project no longer moves Tobit, Judith, the Maccabees and the other deuterocanonical books after Malachi. Projects already affected are put back in Rahlfs order when they open, so Next and Previous verse follow the LXX again.
* **Rahlfs Proverbs 25-29 (`include/lxx_rahlfs_defs.inc`, `project_book_import.pas`, `scripts/lxx/rename_proverbs.py`):** Changed: Proverbs chapters 32-36 of LXX projects are now numbered 25-29, as Rahlfs prints them. Existing LXX projects are renamed when they open (verses, association memory and bookmark), and those verses get their KJV references.
* **Tests (`tests/associationmemoryservicetest.pas`, `tests/lxx_kjv_table_test.pas`):** A drifted replay can be discarded; Proverbs 25-29.

### 0a. Version 2.0.0.035 (2026-12-01) - LXX (Rahlfs) Verse Table, Converter, Import and Export Fixes

* **LXX to KJV table (`include/lxx_rahlfs_defs.inc`, `lxx_rahlfs_versification.pas`):** Fixed: the LXX (Rahlfs) to KJV verse table. Jeremiah 25-51, Exodus 35-40, 3 Kingdoms, Malachi 3:22-24, Numbers 10:34-36 and other books whose LXX order differs from the KJV now point to the right KJV verses; Proverbs 32-36 (KJV 25-29) now have KJV references; lettered verses, the Greek additions (Rest of Esther, Prayer of Azariah, Psalm 151) and the Deuterocanon now carry KJV or KJV Apocrypha references.
* **Convert to LXX (`project_lxx_converter.pas`, `scripts/convert_project_to_rahlfs.py`):** Fixed: Convert to LXX (Rahlfs) no longer copies one verse into two LXX verses or drops verses silently. A verse the LXX numbering has no place for is added to the end of the verse before it, and its original row is kept in the table pares_kjv_unplaced; the result message says how many.
* **Import into LXX projects (`Project.pas`):** Fixed: importing a KJV-ordered Bible into an LXX project puts each KJV verse in one LXX verse only, and KJV verses the LXX lacks join the verse before them instead of being dropped.
* **LXX exports (`project_exporter.pas`):** Fixed: exports of LXX projects keep verses the KJV does not have (lettered verses, Greek additions, Psalm 151): their text joins the neighbouring KJV verse of the same book. Deuterocanonical books export under their KJV Apocrypha references.
* **Rahlfs book order (`include/lxx_rahlfs_defs.inc`):** Changed: LXX book order follows Rahlfs: Hosea, Amos, Micah, Joel, Obadiah, Jonah; Susanna, Daniel, Bel and the Dragon.
* **Tests (`tests/lxx_kjv_table_test.pas`):** New tests for the table and the book order.

### 0a. Version 2.0.0.033 (2026-11-30) - Lossless theWord <-> USFM/USFX Round-Trip Paragraph & First-Line Indent Conversion

* **USFM & USFX import (`esword_usfm.pas`):** Updated `USFMParagraphTags`, `LoadUSFMBibleWithApocrypha`, and `LoadUSFXBibleWithApocrypha` to emit `<PF>` for `\p` (`<CM><PF>`, omitting redundant leading `<PF>` on chapter-start verse 1), `<PI#><PF>` for `\pi1..3` / `\pm*`, `<PI1>` without `<PF>` for `\mi`, proper mid-verse `\m` resets (`<CM><PF0>` from `<PF>`, `<CM><PI0><PF>` from `<PI*>`), and `<s level="1..3">` heading levels in USFX.
* **Round-trip export symmetry (`esword_usfm.pas`):** Updated `USFMParaMarkerFor` and `USFXBlockOpenTagFor` so `<CM><PF0>` and `<CM><PI0><PF>` export cleanly back to `\m` / `<p sfm="m">`.
* **Tests (`tests/usfm_usfx_paragraph_export_test.pas`):** Added USFM and USFX round-trip regression tests covering `\p`, `\pi1`, `\mi`, mid-verse `\m`, and heading levels.

### 0. Version 2.0.0.032 (2026-11-30) - Distinguish First-Line Indented Quotes (\pi1) from Flush-Left Indented Blocks (\mi)

* **USFM & USFX export (`esword_usfm.pas`):** Tracked `<PF>` first-line indent separately from `<PI*>` block indent (including trailing carry across verses) so `<CM><PI1><PF>` quotes export as `\pi1` / `<p sfm="pi1">` (indented paragraph with first-line indent per USFM 3.0), `<CM><PI1>` without `<PF>` exports as `\mi` / `<p sfm="mi">` (indented flush-left without first-line indent), and `<CM><PF>` without `<PI*>` exports as `\p` / `<p sfm="p">`.
* **Tests (`tests/usfm_usfx_paragraph_export_test.pas`):** Updated regression assertions to verify `\pi1` vs `\mi` in both USFM and USFX.

### 0. Version 2.0.0.031 (2026-11-30) - Preserve Active Indent on Untagged Continuation Verses in USFM and USFX

* **USFM & USFX export (`esword_usfm.pas`):** Added `HasExplicitIndent` tracking so plain continuation verses that have no `<CM>`/`<CI>`/`<CL>` break and omit `<PI*>` (such as Genesis 9:10-11 following `<PI1><PF>` in 9:9) remain inline inside the already-open `\pi*` / `<p sfm="pi*">` paragraph instead of inserting a premature `\p` / `<p sfm="p">` break.
* **Tests (`tests/usfm_usfx_paragraph_export_test.pas`):** Expanded regression test to cover both repeating `<PI1>` continuations (Genesis 9:2-3) and untagged continuations inside an open `<PI1>` block (Genesis 9:9-12) for both USFM and USFX.

### 0. Version 2.0.0.030 (2026-11-30) - Fix Repeated Indented Paragraph Breaks on Continuation Verses

* **USFM & USFX export (`esword_usfm.pas`):** Tracked `ActiveIndent` across verses within each chapter (resetting at each chapter and updating whenever a paragraph/block opens or closes). Continuation verses repeating `<PI1..4>` with no `<CM>`/`<CI>`/`<CL>` boundary now stay inline inside the already-open `\pi*` / `<p sfm="pi*">` paragraph instead of starting a new paragraph on every verse, while entering or leaving an indented block (`Indent <> ActiveIndent`) still opens the appropriate paragraph cleanly.
* **Tests (`tests/usfm_usfx_paragraph_export_test.pas`):** Added regression test verifying that repeated `<PI1>` continuation verses emit only one `\pi1` (USFM) and one `<p sfm="pi1">` (USFX) and reopen `\p` / `<p sfm="p">` when returning to indent 0.

### 0. Version 2.0.0.029 (2026-11-30) - USFM & USFX Paragraph/Indent Export Parity

* **USFX export (`esword_usfm.pas`):** Upgraded `ExportUSFXBible` to emit full paragraph, indent, poetry, and heading-level markup (`<p sfm="p">`, `<p sfm="m">`, `<p sfm="pi1..3">`, `<q level="1..4" sfm="q1..4">`, `<s level="1..3">`) for leading, mid-verse, and trailing theWord tags instead of stripping `<CM>/<CL>/<CI>/<PI*>` into spaces.
* **USFM 3.0 export (`esword_usfm.pas`):** Distinguished `<CI>` from `<CM>` (`\m`/`\q1..4` vs `\p`/`\pi1..3`), carried trailing `<PI*>` indents across verse boundaries, preserved `<PF1..3>` first-line indents, and handled mid-verse `<PI*>` tags without a preceding boundary.
* **Tests (`tests/usfm_usfx_paragraph_export_test.pas`):** Added FPCUnit regression tests verifying USFM and USFX paragraph, indent, poetry, trailing carry, and heading-level export.

### 0. Version 2.0.0.028 (2026-11-30) - Project-Versification-Aware GitHub Code Commits

* **Versification-aware commits & merges (`github_publisher.pas`, `form_github_publish.pas`):** GitHub destination-text commits now follow the current project's active versification (**KJV** or **LXX Rahlfs**) for book numbering/order, book names and abbreviations (`1-4 Kingdoms`, `1-2 Paralipomenon`, `1-2 Esdras`, Deuterocanon books), chapter labels (including Sirach `Prologue`), Rahlfs special verse labels (`1a`, `1b`, etc.), reference parsing, and canonical merge ordering. The commit dialog header also displays the active project versification.
* **Tests (`tests/github_book_commit_test.pas`):** Aligned Deuterocanon book IDs with `apocrypha_books.pas` and added FPCUnit tests for LXX Rahlfs book ordering, Sirach Prologue parsing, and Rahlfs merge sorting.

### 0. Version 2.0.0.027 (2026-11-30) - Automatic Multi-Book File Routing for Reference Commits

* **Automatic per-book routing (`github_publisher.pas`, `form_github_publish.pas`):** When using **Specific Verses / Chapters (auto-update/create book files)** with **File name** left blank (the new default), The Bible Maker automatically detects every book in the typed references (e.g., `Gen 1:1-5, Exo 1:2, Matt 5, Rev 4-10`), creates any book files that do not yet exist in the repo, merges updates in canonical order into existing book files, skips unchanged books, and pushes all changes in one atomic commit.
* **Tests (`tests/github_book_commit_test.pas`):** Added unit tests verifying canonical multi-book path routing and deduplication.

### 0. Version 2.0.0.026 (2026-11-30) - Specific Verses / Chapters Merge Commits to GitHub

* **Specific Verses / Chapters commit mode (`github_publisher.pas`, `form_github_publish.pas`, `formprincipal.pas`):** Added **Specific Verses / Chapters (merge into existing file)** to the **Commit Destination Text to GitHub** dialog. Supports multiple comma- or semicolon-separated verse/chapter/book references (e.g., `Gen 1:1-5, Exo 1:2, Matt 5, Rev 4-10`, up to all Bible verses), defaulting the file name to the current book (editable) and merging updated/inserted verses in canonical order into the existing GitHub file while leaving all other verses untouched.
* **Tests (`tests/github_book_commit_test.pas`):** Added unit tests for multi-reference parsing, range matching, and canonical remote-file merging.

### 0. Version 2.0.0.025 (2026-11-30) - Scoped GitHub Code Commit & Custom File Names

* **Commit scope & custom file name (`form_github_publish.pas`, `github_publisher.pas`, `Project.pas`, `formprincipal.pas`):** Replaced the single-line commit prompt with a themed **Commit Destination Text to GitHub** dialog supporting **Entire Bible**, **Current Book**, **Current Chapter**, or **Current Verse**, plus an editable **File name** field (with live repo path preview and quick access to **GitHub Settings...**) so you can name new files for new commits.
* **Tests (`tests/github_book_commit_test.pas`):** Added unit tests for all four commit scopes and custom file name sanitization.

### 0. Version 2.0.0.024 (2026-11-30) - Separate Destination 1 & Destination 2 GitHub Repos

* **Separate Destination 1 & Destination 2 GitHub repos (`destination_slots.pas`, `Project.pas`, `github_publisher.pas`, `form_github_publish.pas`, `formprincipal.pas`):** Added all per-project `github.*` keys to destination slot swapping and added a **Destination 1 / Destination 2** selector inside **Publish to GitHub** so both destinations keep independent repositories, branches, folders, release tags, and Timotheos targets.
* **Build fix (`formprincipal.pas`):** Renamed the local `Owner` variable in `TMainForm.CommitBookGitHubClick` to `RepoOwner` to avoid shadowing `TComponent.Owner`.
* **Tests (`tests/destination_slots_test.pas`):** Added unit test verifying that switching between Destination 1 and Destination 2 swaps `github.*` repository and book-commit settings cleanly.

### 0. Version 2.0.0.023 (2026-11-30) - Direct Book Code Commit to GitHub

* **Toolbar & Project menu (`formprincipal.pas`, `github_publisher.pas`, `Project.pas`):** Added a **Commit current book to GitHub** button on the main toolbar ribbon strip (and **Project -> Commit Current Book to GitHub...**) that commits the active Bible book (named `01 Genesis`, `40 Matthew`, etc., no extension) directly to the linked GitHub repository branch without publishing a release.
* **Plain-text format & incremental diffs:** Writes only the destination text (preserving paragraph and formatting tags, without Strong's/Morph tagging) in one-verse-per-line format (`Gen 1:1 <text>`). Checks the remote file before committing so unchanged books skip empty commits and updates produce clean line-by-line diffs.
* **Settings (`form_github_publish.pas`):** Added a **Book Code Commit** settings section (Target Branch and Folder) inside **Publish to GitHub**.

### 0. Version 2.0.0.022 (2026-11-30) — Multi-Word & Multi-Source Tag Export Fixes

* **Module export tagging (`Verse.pas`, `esword_usfm.pas`):** Updated `TVerse.GetONTLine` so multi-word links of any length copy tags completely across exported Bible modules (theWord, MySword, e-Sword, USFM, and USFX):
  * **1 source word → multiple destination words (2, 3, or more):** Every linked destination word now receives the source word's `<wt>`, Strong's, and Morph tags (instead of only the last consecutive destination word).
  * **Multiple source words → 1 (or more) destination word(s):** All Strong's tags and all Morph tags from every linked source word are emitted onto each linked destination word in grouped canonical order (`<WG1><WG2>...<WT1><WT2>...`, all Strong's first followed by all Morph tags in matching order), and `TESwordModule.ConvertONTToUSFX` now preserves all space-separated Morph codes instead of only keeping the last one.

### 0a. Version 2.0.0.021 (2026-11-30) — Sync Destination 2 Export Tab & Inherit Export Options

* **Destination 2 export (`FormProjectExport.pas`):** Synchronized the **Destination 1 / Destination 2** export options tab with the **Export** radio choice (and opened on Destination 2 when active), copied localized captions onto Destination 2 controls, laid out both tabs on show, and inherited Destination 1 export options (such as **Export morphology tags**) when Destination 2's own option has never been set yet.

### 0a. Version 2.0.0.020 (2026-11-30) — Export Modules into Hidden Folders

* **Save dialogs (`FormProjectExport.pas`, `FormProjectExport.lfm`, `formprincipal.pas`, `formprincipal.lfm`, `Project.pas`):** Enabled `ofForceShowHidden` on the Bible module, concordance, text export, and patch export save dialogs so hidden folders (such as Linux dot-directories like `~/.local/share/Timotheos` / `~/.sword` / `~/.wine`, and Windows hidden folders like `AppData`) are visible and selectable when browsing or remembering export destinations.

### 0a. Version 2.0.0.019 (2026-11-29) — Raw Edit Checkbox on All 4 Panels & Fix Docked Dictionary Popup Position

* **All 4 Bible panels (`formprincipal.pas`):** Clicking the bottom **Edit** check box on any of the 4 Bible panels (Source, Work, Reference 1, Reference 2) now opens the verse editor directly in **Raw** editing mode (while double-clicking continues to open Visual mode).
* **Docked dictionary popup position (`FormDictionaryPopup.pas`, `formprincipal.pas`):** Fixed right-edge (and left-edge) docked `TFrmDictionaryPopup` placement so it always docks cleanly flush against the main window edge (with workarea clamping) — stopped corrupted move-event offsets (`popup.dock.offset.*`) from drifting the docked position off-edge, added `ApplyWindowBounds` + GTK2 post-map re-application (`gtk_window_move`/`gtk_window_resize` and idle `QueueAsyncCall`) so X11/KWin/Mutter cannot misplace the popup when mapped, and updated `StateHeaderResize` to refresh either edge dock.

### 0a. Version 2.0.0.018 (2026-11-29) — Open Raw Editor from Destination Edit Checkbox

* **Destination panel `Edit` checkbox (`formprincipal.pas`, `Project.pas`, `VerseMemo.pas`, `verse_panel_strip.pas`):** Clicking the bottom **Edit** check box on any destination text panel (active Destination, or the inactive Destination 1/2 slot when Destination 2 is enabled) now opens the verse editor directly in **Raw** editing mode (using `TProject.EditVerse(..., AStartInRawMode)` and `TVerseMemo.Activate(..., AStartInRawMode)`), with the tooltip updated to `"Edit this verse in raw mode"`. Double-clicking the verse, Reference/Source panels, and Default Verse Mode = Editing continue to open in Visual mode, and you can still switch to Visual mode from the editor toolbar or uncheck **Edit** to commit and close.

### 0a. Version 2.0.0.017 (2026-11-29) — Copy Links from Another Project (With Word-Index Remapping)

* **Cross-project link importer (`project_link_importer.pas`, `Project.pas`):** Added `InspectLinkImportSource`, `RemapVerseAssociations`, `CopyProjectLinksToFile`, and `ImportProjectLinksIntoOpenProject` to copy word associations (and optionally verse statuses) from any slot (Destination 1 or Destination 2) of an external `.tbm` / `.bib` project into Destination 1, Destination 2, or Both of the active project across any chosen verse range (`Book Chapter:Verse`). Automatically re-splits source and target texts via the active tokenizer and aligns tokens via LCS + context scoring so links remap cleanly even when word numbering differs slightly, optionally skipping already-linked verses and preserving existing Source/Destination text untouched.
* **Project menu & dialog (`form_import_links.pas`, `formprincipal.pas`):** Added **Project → Copy links from another project...** with a dark-skin dialog to choose the external `.tbm`/`.bib` file, source slot, destination target, verse range, and overwrite/status options, offering automatic backup before applying.

### 0a. Version 2.0.0.016 (2026-11-29) — LXX Plain Export Mapping & Chapter 0 Timotheos Sync

* **Plain Source export (`project_exporter.pas`):** Updated `ExportPlainSourceText` to map `bvLXXRahlfs` projects onto KJV line slots via `BuildKJVLineIndexMap` and `CurrentKJVReferenceID` (matching `ExportDestinationTextWithStrongs` and `ExportInterlinearText`), fixed `ExportConcordance` progress totals via `DeclaredBibleVerseCount`, and freed `KjvMap` cleanly in `finally` blocks.
* **Chapter 0 Timotheos sync (`tanglaw_sync.pas`):** Allowed Chapter `0` (`Sirach Prologue` and `Lamentations 0`) in bidirectional Timotheos verse sync (`SyncTanglawVerse` and `GetTanglawCurrentRef`), including `Prologue` / `Intro` window title parsing.

### 0a. Version 2.0.0.015 (2026-11-29) — Live Read-Only Linked Association Memory Across Projects

* **Linked association memory (`SuggestionManager.pas`, `translation_memory_model.pas`, `project_config.pas`, `Project.pas`):** Added live, read-only links to external `.tbm` / `.bib` projects stored in `association.memory.linked_projects`. Queries in the Translation Memory panel, hover popups, and Statistical Auto-Suggest check the current project's memory first and merge matches from any attached external projects (e.g., drawing AMB NT word links while working on AMB OT in Greek). Linked files are never modified, release read locks immediately after each lookup, and automatically refresh when saved on disk.
* **Project menu & dialog (`form_linked_memory.pas`, `formprincipal.pas`):** Added **Project → Linked association memory...** with a dark-skin dialog to add, remove, reorder, and inspect external `.tbm` / `.bib` files (showing pair counts or missing-file warnings).

### 0a. Version 2.0.0.014 (2026-11-29) — Fix UI Freeze During Bulk Find & Replace and Multi-Verse Edits

* **Pair change tracking (`project_persistence.pas`):** Replaced linear case-insensitive `TStringList` scans in `TrackPairChange`, `EffectivePairFieldValue`, and `DescribePendingChanges` with a hash-indexed `TPairChangeStore`. Previously, bulk operations touching thousands of verses (such as Find & Replace → Replace All across all 23,000+ Reference 1 verses) suffered O(N²) scans through `AnsiCompareText`, freezing the main window for minutes. Bulk edits across tens of thousands of verses now complete in under a second.
* **Bulk apply lookup (`Project.pas`):** Enabled `CaseSensitive := True` on the sorted reference lookup list in `TProject.ApplyVerseTexts` to avoid unnecessary locale case-folding overhead per verse.

### 0a. Version 2.0.0.013 (2026-11-29) — Fix Association Memory Crash on Converted LXX Projects

* **LXX converter (`project_lxx_converter.pas`, `scripts/convert_project_to_rahlfs.py`):** Fixed: converting a KJV project to LXX (Rahlfs) now clears the old KJV association memory cache tables (`association_memory_occurrences`, `traducoes`, `locucoes_*`, `sintagmas_locucoes_*`), resets `association.memory.built_revision` to `0`, clears any KJV `tree.order`, and remaps `marcador` when its old KJV verse ID moved. Previously, old KJV `amo_reference` rows (e.g. `1,31,55` or `2,8,32`) stayed behind and triggered `Exception: Association memory contains occurrence references not found in the project` on the next verse edit.
* **Auto-repair on open (`Project.pas`):** Opening any project whose association memory fails validation (`FSuggestionManager.Validate`) now automatically rebuilds the association memory cache from the current verses, so projects already converted with `v2.0.0.012` heal themselves cleanly without losing any work.

### 0a. Version 2.0.0.012 (2026-11-29) — In-App KJV to LXX (Rahlfs) Project Converter

* **Project converter (`project_lxx_converter.pas`, `formprincipal.pas`):** Added **Project → Convert to LXX (Rahlfs)...** (enabled for open KJV OT and Whole Bible projects). Saves a converted `.tbm`/`.bib` copy with all 29,204 Rahlfs OT + Deuterocanon verses, preserves texts, word links (including Destination 2), statuses, and comments, records each verse's KJV reference in `pare_ref`, preserves NT/extra rows, keeps the original file untouched, and offers to open the converted copy immediately.

### 0a. Version 2.0.0.011 (2026-11-29) — LXX (Rahlfs) Versification Support

* **New project versification (`FormNewProject.pas`, `project_setup_model.pas`, `project_database_bootstrap.pas`):** Added an **OT Versification** choice (**KJV (Masoretic OT)** or **LXX (Rahlfs)**) when creating OT or Whole Bible projects, stored in `project.versification`.
* **Rahlfs 1935 canon & preserved KJV references (`lxx_rahlfs_versification.pas`, `include/lxx_rahlfs_defs.inc`, `bible_versification.pas`):** Supports all 53 Rahlfs OT + Deuterocanon books (29,204 verses, including Sirach `Prologue` and 259 lettered verses such as `3 Kgdms 2:35a–o`), while storing each verse's KJV reference in `pare_ref` so no export-time conversion is required.
* **Bible tree, Chapter View, Go to Verse, import, export, and sync (`bible_tree_coordinator.pas`, `chapterview.pas`, `verse_lookup.pas`, `FormGoToVerse.pas`, `Project.pas`, `project_exporter.pas`, `formprincipal.pas`):** Displays LXX book names, order, and lettered verses across the tree, Chapter View, and Go to Verse lookup; displays the KJV reference alongside the LXX reference; maps KJV module imports directly onto `pare_ref`; and uses `pare_ref` directly for `theWord` exports and `theWord` / `Timotheos` sync.
* **Project converter & data attributions (`scripts/convert_project_to_rahlfs.py`, `NOTICE.md`, `unitabout.pas`, `release/THIRD-PARTY-NOTICES.txt`):** Added a converter for existing KJV-numbered `.bib`/`.tbm` projects preserving texts, word links, statuses, and `pare_ref`, plus STEPBible TVTMS (`CC BY 4.0`, Tyndale House Cambridge) and Eliran Wong `LXX-Rahlfs-1935` / CATSS attributions.

### 0a. Version 2.0.0.010 (2026-11-29) — Apply Patch Book Tree Follows the Skin

* **Apply patch (`FormApplyPatch.pas`):** Fixed: The book tree in the Apply patch window now uses the colours of the current skin (dark, night, sepia), as it already did in Export patch. Before, its names kept the default text colour and were hard to read on a dark skin.

### 0a. Version 2.0.0.009 (2026-11-29) — Updates No Longer Fail on "No Checksum"

* **Updater (`app_updater.pas`):** Fixed: an update could fail with "No checksum for TheBibleMaker-...-linux-x86_64.zip in SHA256SUMS.txt" even though the file is listed there. The updater now checks the download against the SHA-256 that GitHub itself lists for the file, and uses SHA256SUMS.txt as the second source (also when that file has stray characters before a line). A failed check now shows what was received, so the cause can be found.

### 0a. Version 2.0.0.008 (2026-11-29) — Destination 2: Same Replace Question for Both Destinations

* **Replace / clear text (`FormProjectProperties.pas`, `Project.pas`, `current_verse_workspace.pas`, `project_patch_applier.pas`):** Destination 2: replacing or clearing the text of either destination now asks the same question as the Destination always did: Yes keeps the word links by remapping them to the new text, No replaces the text and clears that destination's links, Cancel keeps the current text. This works whether it is the destination you are working on or not. Before, the destination you were not working on was treated as Reference 1 (no question, links left as they were), and Destination 2 always kept its links.
* **Names (`FormProjectProperties.pas`):** Destination 2: Project Properties names the two texts Destination 1 and Destination 2 (tabs, Replace and Clear buttons and their messages) instead of Destination and Reference 1.

### 0a. Version 2.0.0.007 (2026-11-29) — Destination 2: Links Stay Active Both Ways

* **Idle destination links (`syntagm.pas`, `Project.pas`, `dictionary_manager.pas`, `verse_visual_adapter.pas`):** Destination 2: the destination you are not working on keeps its word links active. Hovering one of its words opens the popup with the tags of the Greek word it is linked to, and hovering a source word underlines its words that share the same tag, as before. Destination 2: when a source word is selected (by clicking or by the automatic selection of the next word), the words of the other destination linked to it are underlined, not highlighted. This works both ways: while working on Destination 2 it marks Destination 1, and while working on Destination 1 it marks Destination 2.
* **Keep links when replacing text (`current_verse_workspace.pas`, `Project.pas`):** Destination 2: replacing its text keeps its word links on the words that remain, whether it is the destination you are working on or not: loading a new Bible into it, Find & Replace, and editing a verse. Changes to the source text also move its links. The per-verse "switch Destination and Reference 1 texts" command is hidden while Destination 2 is on, because it would break those links.

### 0a. Version 2.0.0.006 (2026-11-29) — Reference 1 as a Second Destination

* **Destination 2 (`destination_slots.pas`, `formprincipal.pas`, `Project.pas`):** New: Reference 1 can become a second Destination (Project > Use Reference 1 as Destination 2). Destination 2 has every Destination feature: word links to the source, editing, verse status in the tree, word memory and the popup. Its current text is kept as the starting text. Press F6 (Project > Work on Destination 2 / 1) to switch which one you work on; the project is saved and reopened at the same verse, Destination 1 stays in the second panel and Destination 2 in the third. Each keeps its own links, status, fonts, dictionaries and export settings. Turning the option off keeps everything, so turning it on again brings Destination 2 back.
* **Export both destinations (`FormProjectExport.pas`, `project_verse_repository.pas`, `export_destination_history.pas`):** New: Export project > Tagged destination text can export Destination 1, Destination 2 or both with one click of Export. Each destination has its own tab with the same options and its own module properties, and its own remembered save location.

### 0a. Version 2.0.0.005 (2026-11-28) — No More "Database Is Locked" in Long Sessions

* **Word-pair memory connection (`SuggestionManager.pas`):** Fixed: after a long session without saving (roughly 800 or more associations), the project file could stay locked, and moving to a new chapter then failed with "database is locked". The word-pair memory connection now keeps its unsaved changes in memory until you save, instead of writing them into the file early and locking it. (SQLite `cache_spill` is now turned off on that connection before its transaction starts, plus a 2-second busy wait.)

### 0a. Version 2.0.0.004 (2026-11-28) — Popup and Auto-Advance No Longer Slow Down (Linux)

* **Popup zoom leak (`FormDictionaryPopup.pas`, Linux):** Linux: the word popup and the automatic selection of the next source word no longer get slower the longer you work. Each popup re-applied its zoom, and the text box (RichMemo on GTK) kept a new hidden formatting entry for every zoom that was never removed. The zoom now reuses one entry.
* **Indexed word look-ups (`SuggestionManager.pas`):** Faster word look-ups in large projects: the popup's translation memory, the Translation memory panel and association suggestions now use an index to find a word and its tagged forms, instead of reading the whole list of source words each time (about 300 times faster on a list of 60,000).
* **Morphology tag (`ontparser.pas`):** Fixed: a lowercase <wt> word marker was read as an extra, empty morphology tag.
* **Portuguese catalog (`languages/iBiblia.pt.po`):** Fixed: some Portuguese translations were ignored or missing (Jonas, Hebreus, Zacarias, the examples dialog, AI set-up messages).
* **Robustness (`formflowexamples.pas`, `ai_processing_manager.pas`):** Fixed: the examples dialog could crash when no main window was open, and a missing HTTPS library now gives a clear error instead of a crash in AI processing.

### 0a. Version 2.0.0.003 (2026-11-27) — Licence Changed to AGPL-3.0-or-later

* **Licence (`LICENSE`, `NOTICE.md`, `README.md`, `packaging/linux/README-Linux.txt`):** The Bible Maker's own additions and changes are now licensed under **AGPL-3.0-or-later** instead of MIT. The original iBiblia code remains the copyright of Rúbio R. C. Terra and is not relicensed; third-party components keep their own licences.

### 0a. Version 2.0.0.002 (2026-11-27) — Default Project File Extension Changed to `.tbm`

* **`.tbm` Project Format (`FormNewProject.pas`, `project_setup_validation.pas`, `formprincipal.pas`, `formprincipal.lfm`, `iBiblia.lpr`):** Changed the default project extension from `.bib` to **`.tbm`** across New Project, Open, Save As, File Association, CLI launch, updater protection (`app_updater.pas`), Linux desktop MIME (`thebiblemaker.desktop` / `install-menu-entry.sh`), and English/Portuguese `.po`/`.mo` translations.
* **`.tbm.zip` Backups (`project_backup.pas`, `project_backup_ui.pas`, `FormProjectProperties.pas`):** Changed project backup archives to **`.tbm.zip`** (storing `.tbm` inside).
* **Full Legacy `.bib` & `.bib.zip` Compatibility:** Existing `.bib` project files and `.bib.zip` backup archives continue to open, edit, save, and restore cleanly alongside `.tbm` and `.tbm.zip`.

### 0a. Version 2.0.0.001 (2026-11-27) — Independent Product Milestone, Custom Icon & Safe Migration

* **Custom App Icon & Provenance (`iBiblia.ico`, `packaging/linux/TheBibleMaker.png`, `LICENSE`, `NOTICE.md`):** Designed and embedded a custom **The Bible Maker** gold-on-obsidian desktop icon across Windows and Linux, updated `iBiblia.rc` metadata to `2.0.0.001`, added root `LICENSE` + `NOTICE.md`, and replaced remaining upstream `rubiot/ibiblia` wiki/issue links across docs and error dialogs.
* **Seamless Settings & Credential Migration (`formprincipal.pas`, `ai_credential_store.pas`):** Moved configuration to `TheBibleMaker.ini` and `~/.config/TheBibleMaker` (`TheBibleMaker.ini` & `credentials.ini`) with automatic one-time migration from `iBiblia.ini` and `~/.config/iBiblia` so saved preferences, GitHub tokens, and AI keys carry over automatically.
* **Updater Bridge & Linux Desktop Entry (`app_updater.pas`, `install-menu-entry.sh`, `scripts/ci_package.py`, `.github/workflows/release.yml`):** Packaged releases as `TheBibleMaker-<version>-*.zip`, updated the Linux menu entry to `thebiblemaker.desktop` (`Name=The Bible Maker`), and bridged the updater to handle both legacy `iBiblia(.exe)` and future `TheBibleMaker(.exe)` executables cleanly before the `v2.0.0.002` binary rename.
* **UI & Localization Polish (`crash_tracker_ui.pas`, `unitupdate.pas`, `Project.pas`, `iBiblia.lpr`, `languages/iBiblia.*.po/.mo`):** Updated remaining user-facing dialogs, update prompts, file association descriptions, and compiled English/Portuguese `.mo` catalogs to **The Bible Maker**.

### 0a. Version 1.1.0.103 (2026-11-27) — Rebrand to The Bible Maker & Independent History

* **Rebranded Application Identity (`formprincipal.pas`, `unitabout.pas`, `unitabout.lfm`, `app_updater.pas`, `github_publisher.pas`, `form_github_publish.pas`, `FormFindInProject.pas`, `FormNewFeaturesGuide.pas`):** Renamed all UI titles, About/User Guide headers, GitHub Publisher agent/commit strings, and built-in updater feed from *Dark-Skinned iBiblia* to **The Bible Maker** (`https://github.com/SalitaNgDiyos/The-Bible-Maker`).
* **Independent Offshoot Lineage (`README.md`, `CHANGELOG.md`, `historico.txt`, `Histórico.txt`, `unitabout.pas`):** Clarified across the repository documentation and in-app About/History views that **The Bible Maker** is an independent offshoot derived from Rúbio R. C. Terra's original iBiblia rather than an official continuation of upstream `rubiot/ibiblia`.
* **Updater Continuity:** Kept existing release ZIP asset naming (`iBiblia-<version>-*.zip`) and executable filenames unchanged in this transition release so existing installations auto-upgrade cleanly to `v1.1.0.103`.

### 0a. Version 1.1.0.102 (2026-11-27) — Sync Module About Page from GitHub README.md

* **Automatic README.md About Sync (`github_publisher.pas`, `form_github_publish.pas`):** Added **Sync module About page from GitHub repository README.md** (enabled by default) so publishing fetches the linked repo's `README.md` and updates the module About page across all exported formats (**theWord** `.nt`/`.ot`/`.ont`, **e-Sword** `.bbli`, and **USFM 3.0** `.usfm.zip`).
* **USFM 3.0 About Metadata (`esword_usfm.pas`):** Included `copr.htm` containing the module's About HTML inside exported `.usfm.zip` archives and `_usfm` folders.
* **Smart AMB Filename Default:** Defaults **File name base** to `amb+` when linking to `Ang-Malayang-Biblia-Translation`.

### 0a. Version 1.1.0.101 (2026-11-27) — Fix GitHub Publish Dialog Layout & Token UX

* **Publish to GitHub Layout (`form_github_publish.pas`, `FormProjectProperties.pas`):** Replaced right/bottom LCL anchors inside tab sheets and footer panels with explicit responsive bounds computation in `LayoutControls` so the **Detect gh CLI**, **Get Token...**, **Save Settings**, **Publish Now**, **Close**, and status labels never clip past the right edge on GTK2 or Windows.
* **Empty Token Field & UX (`form_github_publish.pas`):** Removed `FEditToken.TextHint` (which GTK2 rendered as masked `***` dots inside a password box even when empty), auto-detects signed-in `gh` CLI when clicking **Save Token** with an empty box, shows a clearer signed-in status message, and properly escapes `&` captions (`&&` and `ShowAccelChar := False`).

### 0a. Version 1.1.0.100 (2026-11-27) — Publish Projects Directly to GitHub & Timotheos

* **Direct GitHub Publishing (`github_publisher.pas`, `form_github_publish.pas`):** Added **Project → Publish to GitHub...** and a **GitHub Publishing** section inside **Project settings** so any `.bib` project can be linked directly to a GitHub repository and published in one click without manual file exports or GitHub uploads.
* **Source & Destination Texts Across Formats:** Supports publishing tagged destination text, interlinear source text, or plain source text in selectable formats (**theWord** `.nt`/`.ot`/`.ont`, **USFM 3.0** `.usfm.zip`, and **e-Sword 11+** `.bbli`).
* **Release, Branch & Real-Time Timotheos Delivery:** Updates the latest (or specified) GitHub Release assets, optionally commits files to a branch using atomic Git Data API commits, and can automatically push the bundled Bible module to the **Timotheos** repository so PC and Android users receive updates in real time.
* **Secure Authentication:** Stores your GitHub Personal Access Token in the OS credential store (Windows Credential Manager on Windows, `0600` credential file on Linux) across all projects, with automatic **GitHub CLI (`gh`)** token detection.

### 0a. Version 1.1.0.099 (2026-11-22)
- Fixed native GTK2 file chooser and system dialogs (`GtkFileChooserDialog`, `GtkPaned`, `GtkPathBar`, `GtkScrolledWindow`) on Linux dark desktop themes by adding `class "GtkWidget" style : highest "ibiblia-skin"` and explicit file-chooser rules in `unitskins.pas`.
- Added `SyncGtkTopLevelTitleBars` (`gtk_window_list_toplevels`) so native GTK2 dialogs (such as Open/Save File Chooser) also receive the matching KDE title bar color scheme.

### v1.1.0.098 (2026-11-22)
- Fixed remaining Classic (Light) skin remnants on Linux dark desktop themes: replaced `clWindow` backgrounds in Project Change Log Details (`project_change_log_ui.pas`) and Export Module Properties Preview (`module_properties_preview.pas`) with `CurrentSkin.WindowBg`, fixed Project Backups / Crash Logs / Export dialog skinning, and enabled Linux KDE title bar syncing (`ApplyDarkModeToWindow`) on About, Changelog, User Guide, and MessageBox dialogs.

### v1.1.0.097 (2026-11-22)
- Fixed Classic (Light) skin on Linux dark desktop themes (e.g., KDE Breeze Dark): disabled GTK2 pixmap theme engines (`engine "" {}` with `: highest` priority) so dropdown menus, submenus, buttons, and active notebook tabs paint cleanly in light colors.
- Fixed Classic (Light) startup and project-change skinning by always applying `ApplyActiveSkin` and `ApplyDialogStyle` and replacing hardcoded `clWindow`/`clWindowText`/`clBtnFace` fallbacks across verse panels, chapter view, Bible tree, top status header, dictionary popup, note previews, and About/Changelog dialogs with `CurrentSkin` colors.

### 0. Version 1.1.0.096 (2026-11-22) — Update In-App User Guide Through v1.1.0.096

* **Updated In-App User Guide (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Brought both the `Shift+F1` New Features User Guide (`TFormUserGuide` and `FormNewFeaturesGuide`) up to date through **`v1.1.0.096`**, covering Notepad++-style Find & Replace (`Ctrl+F`/`Ctrl+H`, Normal/Extended/PCRE Regex, Match exact words, Range filter, Unassociated Destination/Source words, LCS association-preserving replace, 7-step Undo/Redo, Transparency), Activate window on mouse hover, Night default skin, Export Module Properties Preview/Raw tabs, and Project Change Log inline diffs.
* Files: unitabout.pas, FormNewFeaturesGuide.pas, iBiblia.lpi, iBiblia-linux.lpi, CHANGELOG.md, historico.txt, Histórico.txt.

### 0a. Version 1.1.0.095 (2026-11-22) — Add Match Exact Words Option to Find & Replace

* **Match Exact Words (`FormFindInProject.pas`):** Added **Match exact words** to the **Options** group box in Find & Replace with UTF-8-aware word-boundary checking so partial word fragments are skipped in Normal, Extended, and Unassociated word searches, and increased the Options group box height (`172 px`) so all 5 checkboxes fit cleanly on Windows and Linux GTK2.
* Files: FormFindInProject.pas, iBiblia.lpi, iBiblia-linux.lpi, unitabout.pas, CHANGELOG.md, historico.txt, Histórico.txt.

### 0a. Version 1.1.0.094 (2026-11-22) — Fix EAbstractError Crash in Unassociated Word Search

* **Concrete Tokenizer Instantiation (`FormFindInProject.pas`):** Fixed `EAbstractError: Abstract method called` when running **Unassociated Destination words** or **Unassociated Source words** in Find & Replace by instantiating the concrete tokenizer via `TTokenizerFactory.CreatePreferredTokenizer(PairsXML)` instead of abstract `TONTTokenizer.Create(PairsXML)`.
* Files: FormFindInProject.pas, iBiblia.lpi, iBiblia-linux.lpi, unitabout.pas, CHANGELOG.md, historico.txt, Histórico.txt.

### 0a. Version 1.1.0.093 (2026-11-22) — Preserve Associations on Replaced Words/Phrases (LCS Fix) & Find Unassociated Words

* **Association-Preserving Bulk Replace Fix (`Verse.pas`):** Replaced the greedy forward-scan in `TVerse.ReplaceTextPreservingAssociations` with global **Longest Common Subsequence (LCS)** alignment plus **in-place 1-to-1 and N-to-M association transfer**. Replaced words and phrases (both Source and Destination) now keep their exact word associations intact, and surrounding unchanged words in the same verse are never misaligned or disassociated.
* **Find Unassociated Destination / Source Words (`FormFindInProject.pas`, `Project.pas`):** Added **Unassociated Destination words** and **Unassociated Source words** to **Look in** in Find & Replace. Leave **Find what** blank to list every verse containing unassociated words (with the exact unassociated words shown in brackets), or enter a word/regex to filter specific unassociated words across the Whole project, Current book, or Current chapter.
* Files: Verse.pas, Project.pas, FormFindInProject.pas, iBiblia.lpi, iBiblia-linux.lpi, unitabout.pas, CHANGELOG.md, historico.txt, Histórico.txt.

### 0a. Version 1.1.0.092 (2026-11-22) — Activate iBiblia Window on Mouse Hover

* **Hover-to-Activate Window (`formprincipal.pas`):** Moving the mouse onto any visible part of The Bible Maker (main window or floating tool dialogs) automatically activates the window as if clicked, making side-by-side work with theWord and Timotheos seamless. Includes safety guards against stealing focus through overlapping windows, while mouse buttons are held down, or when Alt+Tabbing away without moving the cursor. Toggleable via **View → Activate window on mouse hover** (enabled by default, saved in `iBiblia.ini`).
* Files: formprincipal.pas, iBiblia.lpi, iBiblia-linux.lpi, unitabout.pas, CHANGELOG.md, historico.txt, Histórico.txt.

### 0a. Version 1.1.0.091 (2026-11-22) — Find & Replace 7-Step Undo (Ctrl+Z) / Redo (Ctrl+Y) & Streamlined Buttons

* **7-Step Session Undo / Redo (`FormFindInProject.pas`):** Added **Undo (`Ctrl+Z`)** and **Redo (`Ctrl+Y`)** buttons with live history counters (`Undo (N)` / `Redo (N)`) tracking up to 7 back/forward Find & Replace operations per session. Undo and Redo prompt for confirmation, restore exact pre/post-replacement verse texts even after the project has been saved, preserve word associations, log to **Project → Project change log...**, and save automatically.
* **Streamlined Button Column (`FormFindInProject.pas`):** Removed the **Preview Replace** and **Count** buttons so the right-hand column cleanly holds **Find Next**, **Find Prev**, **Find All**, **Replace**, **Replace All**, **Undo**, **Redo**, and **Close**.
* Files: FormFindInProject.pas, iBiblia.lpi, iBiblia-linux.lpi, unitabout.pas, CHANGELOG.md, historico.txt, Histórico.txt.

### 0a. Version 1.1.0.090 (2026-11-22) — Fix Find & Replace Layout Clipping + Add Swap, Range Filter, Preview Replace & Transparency

* **Responsive Layout Fix (`FormFindInProject.pas`):** Pinned the **Find / Replace** tab bar at the top, moved all action buttons (**Find Next**, **Find Prev**, **Count**, **Find All**, **Preview Replace**, **Replace**, **Replace All**, **Close**) into an `alRight` panel, and dynamically sized **Find what**, **Replace with**, **Look in**, **Range**, and the 3 option group boxes inside `alClient` so nothing clips off the right edge or bottom on Windows or Linux GTK2.
* **New Notepad++ Features (`FormFindInProject.pas`):** Added **Swap (`<->`)**, **Range** scope (**Whole project**, **Current book**, **Current chapter**), **Preview Replace** dry-run button (live `Before ==> After` diff preview without modifying verses), and **Transparency** (*On losing focus* / *Always* + opacity slider).
* Files: FormFindInProject.pas, iBiblia.lpi, iBiblia-linux.lpi, unitabout.pas, CHANGELOG.md, historico.txt, Histórico.txt.

### 0a. Version 1.1.0.089 (2026-11-22) — Full Notepad++-Style Find & Replace in Project (Ctrl+F / Ctrl+H)

* **Notepad++-Style Find & Replace (`FormFindInProject.pas`, `formprincipal.pas`):** Upgraded `Ctrl+F` (and added `Ctrl+H` / **Tools → Replace in project...**) to a tabbed **Find & Replace in Project** dialog supporting **Normal**, **Extended** (`\n`, `\r`, `\t`, `\0`, `\xHH`, `\uHHHH`), and **PCRE Regular Expression** modes (with `. matches newline`, capture groups `$1`/`\1`/`${name}`, and `\u`/`\l`/`\U`/`\L`/`\E` case transforms), **Match whole word only**, **Match case**, **Wrap around**, **Show raw tags in preview**, **Count**, **Find All**, **Replace**, and **Replace All**.
* **Association-Preserving In-Project Bulk Edits:** Replacements in Source, Destination, Reference 1, or Reference 2 text run directly through `TProject.ApplyVerseTexts(..., KeepAssociations)` so existing word associations stay intact wherever words remain unchanged, record a summary in **Project → Project change log...**, and save automatically.
* Files: FormFindInProject.pas, formprincipal.pas, iBiblia.lpi, iBiblia-linux.lpi, unitabout.pas, CHANGELOG.md, historico.txt, Histórico.txt.

### 0a. Version 1.1.0.088 (2026-11-22) — Update Help → About Dialog Name & Independent Repo URL

* **Updated Help → About Dialog (`unitabout.pas`, `unitabout.lfm`):** Updated the **Help → About** window title, main heading, **View Changelog** window title, and clickable GitHub repository link to point to this independent offshoot (now **The Bible Maker** at `https://github.com/SalitaNgDiyos/The-Bible-Maker`).
* Files: unitabout.pas, unitabout.lfm, README.md.

### 0a. Version 1.1.0.087 (2026-11-22) — Night (Pitch Black) as Default Skin & Independent Release Feed

* **Night (Pitch Black) Default Skin (`unitskins.pas`, `formprincipal.pas`, `FormNewFeaturesGuide.pas`, `unitabout.pas`):** Made **Night (Pitch Black)** (`skNight`) the default skin on fresh installs and whenever `Theme` is unset or `Default` in `iBiblia.ini` (while preserving an explicit `Classic` choice when saved in `iBiblia.ini`), and updated `Ctrl+Shift+D` to toggle between **Night** and **Classic (Light)**.
* **Updated Repository Feed (`app_updater.pas`, `README.md`, `docs/releasing.md`):** Updated the built-in updater repository constant and release links to the independent fork repository (now `SalitaNgDiyos/The-Bible-Maker`).
* Files: unitskins.pas, formprincipal.pas, app_updater.pas, FormNewFeaturesGuide.pas, unitabout.pas, README.md, docs/releasing.md.

### 0a. Version 1.1.0.086 (2026-11-22) — Fix Splitter & Footer Layout in Project Change Log and Crash Logs Dialogs

* **Correct Splitter & Footer Stacking (`project_change_log_ui.pas`, `crash_tracker_ui.pas`):** Moved the list, horizontal splitter, and Details/Preview pane inside a dedicated `alClient` body panel (`FBodyPanel`) while pinning the bottom action bar (`FFooterPanel`) cleanly at the bottom of the dialog, and set panel heights and `Top` order before `Align := alBottom` with `ResizeAnchor := akBottom`. Dragging the splitter up/down in **Project → Project change log...** and **Help → Crash & error logs...** now properly expands the **Details** window while shrinking the log list above it instead of stretching the button bar's empty background strip.
* Files: project_change_log_ui.pas, crash_tracker_ui.pas, unitabout.pas.

### 0a. Version 1.1.0.085 (2026-11-22) — Refine Project Change Log Diff View (Text Edits Only & Cleaner Red/Green Highlights)

* **Text-Edit-Only Diff Highlighting (`project_change_log_ui.pas`):** Restricted the red/green diff view in **Project → Project change log...** strictly to actual text edits (`Source text`, `Destination text`, `Reference 1/2 text`, `Comments`, and `module properties`), leaving `Status`, `Associations`, dictionary paths, and other settings as clean plain lines.
* **Cleaner Inline Red/Green Highlights (`project_change_log_ui.pas`):** Removed the full-line red/green background tint so unchanged context stays clean and **only** the replaced text in `Before` is highlighted in **red** and **only** the newly applied text in `After` is highlighted in **green**, and stopped diffing literal `(empty)` placeholders against real text.
* **Cleaner Association & Internal Key Logging (`project_persistence.pas`, `project_change_log.pas`):** Logged association changes cleanly as `Associations updated` instead of dumping raw `<par ...>` XML, and suppressed internal `association.memory.*` revision keys from the Change Log summary.
* Files: project_change_log_ui.pas, project_persistence.pas, project_change_log.pas, unitabout.pas.

### 0a. Version 1.1.0.084 (2026-11-22) — GitHub-Style Diff Highlighting in Project Change Log

* **GitHub-Style Diff View (`project_change_log_ui.pas`):** Upgraded the **Project → Project change log...** details pane to a rich `TKMemo` diff viewer that renders every `Before:` / `After:` change with GitHub-style `- ` red removed lines and `+ ` green added lines, highlighting the exact changed words/characters with deeper inline red/green markers (adapted for both Dark and Light/Sepia skins) plus `Ctrl`+mouse wheel zooming.
* Files: project_change_log_ui.pas, unitabout.pas.

### 0a. Version 1.1.0.083 (2026-11-22) — Before/After Details in Project Change Log for Dictionaries & Raw Edits

* **Detailed Settings & Dictionary Change Log Entries (`FormProjectProperties.pas`):** Changing default or per-module dictionaries now logs the exact action (`Replaced`, `Set`, or `Cleared`), dictionary filename in the summary, and full **Before** and **After** file paths in the details pane (plus Before/After values for project name, short titles, workflow settings, and fonts).
* **Before/After Raw Data Diffs (`project_persistence.pas`):** Saving edits to raw verse texts (Source, Work, Reference 1/2), associations, comments, status, or raw module properties now records both **Before** and **After** values in the Project Change Log details pane so every raw edit is auditable at a glance.
* Files: FormProjectProperties.pas, project_persistence.pas, unitabout.pas.

### 0a. Version 1.1.0.082 (2026-11-22) — Fix SQLite `database schema has changed` Crash on Older Projects

* **Pre-Open Change Log Table Migration (`project_change_log.pas`, `Project.pas`):** Ensured the `change_log` table is created via `EnsureProjectChangeLogTable` at the start of `TProject.OpenProject` **before** `TProject` opens its long-lived SQLite connection and prepares statements, and guarded `RecordProjectChange` with `ChangeLogTableExists` so it never runs `CREATE TABLE` DDL on a second connection while the project is open. This eliminates `ESQLDatabaseError: TSQLite3Connection : database schema has changed` and follow-on `not an error` crashes when first logging changes on pre-`1.1.0.078` `.bib` projects.
* Files: project_change_log.pas, Project.pas, unitabout.pas.

### 0a. Version 1.1.0.081 (2026-11-22) — Preserve Absolute Dictionary Paths & Auto-Heal Broken `./.config/...` Paths

* **Absolute Dictionary Paths (`FormProjectProperties.pas`):** Stopped rewriting selected dictionary paths that happen to live under the current working directory into relative `./...` paths (which turned `/home/<user>/.config/iBiblia/dictionaries/...` into `./.config/iBiblia/dictionaries/...` when launched from the home folder and broke dictionary loading whenever opening a new iBiblia build from a different folder).
* **Auto-Heal Saved Relative Dictionary Paths (`dictionary_manager.pas`, `FormProjectProperties.pas`, `formprincipal.pas`):** Exported `ResolveDictionaryFilePath` and added fallback resolution against the user home directory (`GetUserDir`) and `<ConfigDir>/dictionaries/` so existing projects that already saved `./.config/iBiblia/dictionaries/...` automatically resolve to the full path on open.
* Files: FormProjectProperties.pas, dictionary_manager.pas, formprincipal.pas, unitabout.pas.

### 0a. Version 1.1.0.080 (2026-11-22) — Fix Linux TLS Hostname Verification (Code 64) After System DNS Lookup

* **TLS Certificate Hostname Verification on Linux (`tls_runtime.pas`):** Passed the original resolved domain name (instead of the numeric IPv4 address returned by `getaddrinfo`) to OpenSSL's `SSL_set1_host` as well as SNI in `TVerifiedSocketHandler.Connect`. This fixes `The HTTPS certificate or server name could not be verified (code 64)` (`X509_V_ERR_IP_ADDRESS_MISMATCH`) when checking for updates or calling AI providers on Linux.
* Files: tls_runtime.pas, unitabout.pas.

### 0a. Version 1.1.0.079 (2026-11-22) — Fix Linux DNS Resolution for Update Checks & HTTPS

* **System Resolver on Linux (`tls_runtime.pas`):** `TIBibliaHTTPSClient` now resolves hostnames through Linux's native glibc `getaddrinfo` (via `cnetdb`) before connecting while preserving the original hostname for TLS SNI (`SSL_CTRL_SET_TLSEXT_HOSTNAME`) and certificate verification. This fixes `Host name resolution for "api.github.com" failed.` errors caused by Free Pascal's built-in `netdb` parser caching `/etc/resolv.conf` once at startup and ignoring IPv6 nameservers, `nsswitch.conf`, and `systemd-resolved` — fixing both built-in update checks (`app_updater.pas`) and AI provider HTTPS requests (`llmclient.pas`) on Linux.
* Files: tls_runtime.pas, unitabout.pas.

### 0a. Version 1.1.0.078 (2026-11-22) — Per-Project Change Log Tracker & Automated Crash / Error Logger

* **Per-Project Change Tracker (`project_change_log.pas`, `project_change_log_ui.pas`, `project_persistence.pas`, `Project.pas`, `FormProjectProperties.pas`, `project_backup_ui.pas`, `formprincipal.pas`):** Every `.bib` project now keeps an automatic `change_log` inside the project file itself (so history travels with backups and Save As copies), recording the date/time, category, summary, and details of project creation, verse/association/status/comment saves, settings edits, whole-text imports, **Add Bible books** / **Replace** operations, patches, AI batch applications, deletions, backups, restores, Bible tree reordering, and manual notes. View, search, filter by category, add notes, copy, or export (`.txt` / `.csv`) anytime from **Project → Project change log...**.
* **Automated Bug & Crash Tracker (`crash_tracker.pas`, `crash_tracker_ui.pas`, `iBiblia.lpr`, `formprincipal.pas`):** Automatically captures unhandled exceptions (with stack trace, active window/control, open project, current verse, and recent activity breadcrumbs) into timestamped `.log` files under `<ConfigDir>/crash_logs/` and maintains a `.session_active` watchdog to recover and log unexpected hard crashes on next launch. Displays a themed **iBiblia Error Report** popup with **Copy report**, **Save log as...**, **Open logs folder**, **Continue**, and **Close iBiblia**, plus **Help → Crash & error logs...** to browse past logs and generate manual diagnostic reports.
* Files: project_change_log.pas, project_change_log_ui.pas, crash_tracker.pas, crash_tracker_ui.pas, project_persistence.pas, project_backup_ui.pas, Project.pas, FormProjectProperties.pas, formprincipal.pas, iBiblia.lpr, iBiblia.lpi, iBiblia-linux.lpi, unitabout.pas.

### 0a. Version 1.1.0.077 (2026-11-21) — Character Diff Highlighting & Synchronized Scrolling in Replace Books Preview

* **Character-Level Diff Highlighting (`FormBookImport.pas`):** Upgraded the **In the project** and **In the file** preview panes in **Replace books, chapters or verses** (and **Add Bible books**) to rich diff views (`TBookDiffMemo` built on `TKMemo`) using a two-level Unicode LCS diff engine that pinpoints exact differing characters/tags/words (highlighted with skin-adapted red on the existing project side and green on the incoming file side) and displays the difference count (`Preview: Genesis 1:20 - 2 differences`) in the header.
* **Synchronized Vertical Scrolling & Zoom (`FormBookImport.pas`):** Synchronized vertical scrolling between the two preview panes across scrollbar drags, mouse-wheel scrolling (including hovering without clicking first), keyboard navigation, and `Ctrl`+mouse wheel zooming (matching font size and scroll position across both panes).
* Files: FormBookImport.pas, unitabout.pas.

### 0a. Version 1.1.0.076 (2026-11-21) — Unify Apocrypha Book IDs & Fix USFM/USFX Book Naming

* **Unified Apocrypha Book Numbering (`apocrypha_books.pas`, `esword_usfm.pas`, `bible_import_source.pas`, `sword_module.pas`):** Aligned Apocrypha/Deuterocanonical Book IDs (`67` 1 Esdras .. `87` Laodiceans) consistently across `apocrypha_books`, plain document importers, USFM/USFX importers/exporters, and SWORD OSIS mappings (also adding `PSS`/`PssSol` for Psalms of Solomon), eliminating the `76` (`Wisdom` vs. `Bel and the Dragon`) collision.
* **Accurate USFM/USFX Naming & Conflict-Safe Import (`esword_usfm.pas`, `FormBookImport.pas`, `bibletreeview.pas`):** USFM/USFX imports use the canonical book name for IDs `67–87` without English text guessing, `Add Bible books` / `Replace` matches existing project Apocrypha books by name (avoiding collisions with older projects and showing the file's real book name in the tree and preview header), and USFM/USFX export resolves book codes from project book names.
* Files: apocrypha_books.pas, esword_usfm.pas, bible_import_source.pas, sword_module.pas, bibletreeview.pas, FormBookImport.pas, unitabout.pas.

### 0a. Version 1.1.0.075 (2026-11-21) — Sync Preview Verse with Checked & Selected Bible Tree Nodes

* **Bible Tree Preview Synchronization (`bibletreeview.pas`, `FormBookImport.pas`, `FormApplyPatch.pas`):** Ticking or unticking checkboxes, selecting any Book/Chapter/Verse row, or navigating the tree with keyboard arrow keys now immediately updates the side-by-side preview (`In the project` / `In the file` and Apply Patch preview) to the selected node or first checked verse under it, instead of remaining stuck on the initial Genesis verse or only firing on direct verse-label clicks.
* **Preview Header & Unchecked State (`FormBookImport.pas`):** Added a bold `Preview: <Book Chapter:Verse>` (or `(not checked)` / `(no verse checked)`) reference header above the preview panes so it is always clear which verse is displayed, automatically moving away from unchecked verses when boxes are cleared and freeing project lookup string lists on dialog close.
* Files: bibletreeview.pas, FormBookImport.pas, FormApplyPatch.pas, unitabout.pas.

### 0a. Version 1.1.0.074 (2026-11-20) — Mouse Wheel Scrolling & Ctrl+Wheel Zoom in Export Properties Preview

* **Mouse Wheel Scrolling in Preview (`module_properties_preview.pas`, `FormProjectExport.pas`):** Enabled smooth mouse wheel scrolling directly inside the Export window's **Module properties** **Preview** tab (both **Tagged destination text** and **Interlinear source text**), including when hovering over the preview pane without clicking first and after switching tabs, matching the **Raw (Edit)** tab.
* **Ctrl+Mouse Wheel Zoom (`module_properties_preview.pas`, `FormProjectExport.pas`):** Fixed `Ctrl`+mouse wheel zooming in the **Preview** tab (preserving scroll position while adjusting font size from 7pt to 24pt) and also enabled `Ctrl`+mouse wheel font zooming in the **Raw (Edit)** tab.
* Files: module_properties_preview.pas, FormProjectExport.pas, unitabout.pas.

### 0a. Version 1.1.0.073 (2026-11-20) — Module Properties Preview & Raw HTML Edit Mode in Export Window

* **Preview & Raw (Edit) Tabs (`FormProjectExport.pas`, `module_properties_preview.pas`):** The **Module properties** area on both the **Tagged destination text** and **Interlinear source text** tabs of `Project > Export` now offers a **Preview** tab (opened by default) and a **Raw (Edit)** tab—matching the Bible panels' visual preview vs. raw edit workflow.
* **Actual Formatted Module Preview (`module_properties_preview.pas`):** Renders metadata keys, clickable `http://`/`https://`/`mailto:` links, HTML `about=` formatting (`h1`–`h6`, `center`, `p` with `text-indent`, `b`/`strong`, `i`/`em`, `u`, `s`, `sup`/`sub`, `font`, `span` CSS colors/styles, `ol`/`ul`/`li`, `br`, `hr`, `blockquote`, entities) as well as RTF `about=` bodies, while keeping `verse.rule=` regexes and `#` comments in monospace so literal tags are never mangled. Supports `Ctrl`+wheel zoom, double-click on Preview to jump straight into Raw (Edit), and full Classic/Dark/Sepia skin adaptation.
* Files: module_properties_preview.pas, FormProjectExport.pas, unitabout.pas.

### 0a. Version 1.1.0.072 (2026-11-20) — Readable Verse Links in the Concordance Export

* **Real Verse References (`ConcordanceExport.pas`):** Every verse link in the exported Strong's concordance now shows its reference (`Genesis 1:1`, `John 3:16`, `Tobit 1:1`) instead of the placeholder text `[vref]`, which only theWord itself expands and other readers such as Timotheos showed literally. The `tw://bible.*?id=b.c.v` target of each link is unchanged, so clicking still opens the verse.
* Files: ConcordanceExport.pas, unitabout.pas.

### 0a. Version 1.1.0.071 (2026-11-20) — Restore Hover-Underline for Identical Strong's Tags

* **Source & Destination Hover-Underline Restored (`syntagm.pas`, `Verse.pas`, `Project.pas`):** Hovering a tagged word in either the Source panel or the Destination panel now underlines not only the hovered word (which keeps both underline and hover highlight), but also every other word in the verse sharing the identical Strong's tag (including associated Destination words via their paired Source tags), and clears all underlines cleanly as soon as the pointer moves away.
* **Underline-Only Styling (`verse_visual_adapter.pas`):** Restored underline-only rendering (`vtsfUnderline`) for identical-tag occurrences without adding a background fill or overriding text color, and guarded programmatic click/auto-select paths so hover underlines never get stuck.
* Files: syntagm.pas, verse_visual_adapter.pas, Verse.pas, Project.pas, unitabout.pas.

### 0a. Version 1.1.0.070 (2026-11-20) — Strong's Concordance Follows the Main Bible Tree

* **Main Bible Tree Alignment (`project_exporter.pas`, `Project.pas`):** Strong's concordance export (`Export project → Strong's concordance`) now adheres to the exact books, order, and selection in the main Bible tree instead of assuming a fixed 66-book theWord layout (`QLinhas`).
* **All Tree Strong's Included (`ConcordanceExport.pas`, `project_exporter.pas`, `theworddictionary.pas`):** Removed the `etOT` Hebrew-only filter and `lemmas.dat`-only ceiling so Greek OT (LXX) Strong's and extended Strong's numbers beyond `G5624` (sorted naturally and using `<WT l="...">` lemma or surface word fallback) are exported accurately, with `config` `strong.g` / `strong.h` flags set to match the exported entries.
* **Apocrypha Verse Links (`ConcordanceExport.pas`):** Apocrypha references (`Book >= 67`) now display readable book names (`Tobit 1:1`, `Sirach 1:1`, etc.) while keeping `tw://bible.*?id=b.c.v` links, since `[vref]` only resolves books `1..66`.
* **Choose Books on Concordance Tab (`FormProjectExport.pas`):** Enabled the `Choose books...` check tree and verse summary on the **Strong's concordance** tab alongside Tagged destination text and Interlinear source text.
* **User Guide Updated (`unitabout.pas`, `FormNewFeaturesGuide.pas`):** Updated Shift+F1 Topic 7 and version badges through `v1.1.0.070`.
* Files: ConcordanceExport.pas, theworddictionary.pas, project_exporter.pas, Project.pas, FormProjectExport.pas, unitabout.pas, FormNewFeaturesGuide.pas.

### 0a. Version 1.1.0.069 (2026-11-19) — Updated Shift+F1 User Guide (Through v1.1.0.068)

* Updated the **Help → New features guide (`Shift+F1`)** (`unitabout.pas` `TFormUserGuide` and `FormNewFeaturesGuide.pas`) to cover all features through `v1.1.0.068`:
  * **Topic 7 (Import/Export & Sync):** added SWORD (CrossWire) modules, compressed archives (`.zip`, `.tar*`, `.gz`, `.7z`, `.rar`), `Choose books...` partial export, USFM 3.0 `\rem` exact Strong's marker for Timotheos, and Apocrypha order between Malachi and Matthew.
  * **Topic 12 (Bible Tree: Arrange, Delete, Add):** updated with the dedicated `Add Bible` row above the bottom bar on blank panels and exact `Create patch` tree parity.
  * **New Topic 13 ("Updates, Branch & Backups") + custom illustration:** covers automatic SHA-256 verified updates, **Help → Update branch** (`Stable (linux-port)` vs `Neon (Neon branch)`), **Project Backup & Restore** (`.bib.zip`), and the native 64-bit Linux edition.
  * **Topic 14:** shifted Full Feature Summary from 13 to 14 and adjusted sidebar height/row spacing so all 14 topics fit without clipping.
* Files: unitabout.pas, FormNewFeaturesGuide.pas.

### 0a. Version 1.1.0.068 (2026-11-19) — Update Branch Selection (Stable / Neon)

* Added **Help → Update branch** submenu to choose between **Stable (linux-port)** (`/releases/latest`) and **Neon (Neon branch)** (`/releases/tags/neon`), persisted in `iBiblia.ini` (`update.channel`).
* Switching update branches clears any skipped version and discards staged updates from the previous branch, and the updater shows the active branch name in update prompts.
* Updated `.github/workflows/release.yml` so pushes to `Neon` build Windows and Linux binaries and publish them under the rolling `neon` pre-release tag without affecting Stable releases.
* Files: app_updater.pas, unitupdate.pas, formprincipal.pas, unitabout.pas, .github/workflows/release.yml.

### 0a. Version 1.1.0.067 (2026-11-19) — USFM Export Marks Real Strong's Numbers

* Each book file of the USFM 3.0 export now carries a \rem line saying that the Strong's numbers are written exactly as tagged. Timotheos reads a 5-digit number ending in 0 (such as G13970) as an unfoldingWord number with a 0 added and showed G1397; with this line it keeps the real number. Timotheos 0.6.73 also checks the numbers in the file itself.
* Files: unitabout.pas, esword_usfm.pas.

### 0a. Version 1.1.0.066 (2026-11-19) — Export Part of a Project

* Export project now has a Choose books... button (Tagged destination text and Interlinear source text) that opens the same check tree as Create patch: tick the books, chapters or verses to export, with Select all and Deselect all. Everything is ticked at first. The tree lists what the main Bible tree lists, apocrypha books included.
* In a theWord module the verses you did not choose are written as empty lines (the verse positions stay right); e-Sword, MySword, USFM and USFX files simply leave them out, and a USFM book with no chosen verse gets no file.
* The button shows how many verses are chosen; choosing everything is the same as not choosing.
* Shift+F1 guide updated.
* The Name box of the Save module as... and Save concordance as... dialogs no longer has the file extension filled in; the extension of the chosen file type is added when you save (and the type that matches the remembered file is pre-selected).
* Files: unitabout.pas, FormExportSelection.pas, FormProjectExport.pas, FormProjectExport.lfm, FormExportPatch.pas, project_exporter.pas, Project.pas, bibletreeview.pas, FormNewFeaturesGuide.pas.

### 0b. Version 1.1.0.065 (2026-11-19) — Patch Dialog Follows the Bible Tree

* The Create patch dialog now lists exactly what the main Bible tree lists: books you added (including the apocrypha books, which sit after Malachi) appear, and books, chapters and verses you removed are gone. The order you arranged in the tree is kept.
* The "Add Bible" link now has its own row above the bottom bar of a blank Bible panel, so it no longer overlaps the status circles.
* Save module as... and Save concordance as... show only the file name in the Name box, not the whole folder path (the folder is the dialog's starting folder).
* Files: unitabout.pas, Project.pas, FormExportPatch.pas, bibletreeview.pas, FormProjectExport.pas, verse_panel_strip.pas.

### 0c. Version 1.1.0.064 (2026-11-19) — USFM 3.0 import and export

* Full USFM 3.0 import: headings, paragraph, poetry (\q1-\q4), list and table markers, \m, \b, character styles (\wj, \add, \nd, \qt, \bd, \it, \sup, nested ones with +), \w words with lemma, strong and x-morph, footnotes (\f, \fe), cross-references (\x), unfoldingWord alignment (\zaln-s/-e) and speaker milestones (\qt-s who="Jesus" becomes red letters); sidebars (\esb) and peripherals are skipped. Everything is turned into theWord tags with the paragraph rule (boundary at the end of the verse before, indent at the start of the next).
* Full USFM 3.0 export: one file with all the books and, beside it, a folder named <file>_usfm with one USFM 3.0 file per book (01-GEN.usfm ... 41-MAT.usfm ...). Each book has \id, \usfm 3.0, \ide, \h, \toc1-3 and \mt1; paragraphs, poetry indents, headings, red letters, added words, footnotes, cross-references and Strong's, lemma and morphology on each word (\w word|lemma strong x-morph\w*) are written, with nested styles using the + prefix.
* New save-as type "USFM 3.0 Bible, per-book files (*.zip)" in Export project: a zip holding only the per-book USFM 3.0 files.
* Importing two verses that share one line no longer puts a blank beside a paragraph tag (it broke theWord's no space beside CM/CL/CI rule).
* The "Add Bible" link now also shows on a Bible panel that has no text for the verse you are on (for example a module that lacks that book), not only on a panel with no text at all.
* Shift+F1 guide updated for USFM 3.0 import and export.
* Files: esword_usfm.pas, project_exporter.pas, FormProjectExport.pas, unitabout.pas.

### 0d. Version 1.1.0.062 (2026-11-19) — Add Bible Link on Blank Panels

* A Bible panel that has no text now shows a blue "Add Bible" link on its bottom bar while the pointer is over it. Click it to open Project settings on that panel's text with the Add Bible Books file dialog already open (several files can be chosen, for example one USFM file per book). Panels that already have text do not show the link.
* Help > New features guide (Shift+F1), topic 12: describes the Add Bible link.
* Files: `verse_panel_strip.pas`, `Project.pas`, `FormProjectProperties.pas`, `formprincipal.pas`, `unitabout.pas`.

### 0e. Version 1.1.0.061 (2026-11-19) — Add Books Names All Chosen Files

* Add / replace Bible books with several files chosen together: the note "Waiting to be applied (OK)" and the book dialog now name every file the chosen books come from (for example Tobit and Judith from their two USFM files), not only the first file.
* Files: `FormBookImport.pas`.

### 0f. Version 1.1.0.060 (2026-11-19) — New Features Guide Updated

* Help > New features guide (Shift+F1): new topic 12, "Tree: Arrange, Delete, Add", with its own illustration, explaining dragging rows by the grip and the Tools switch, the .order file for Timotheos, deleting a book, chapter or verse, adding books from one or several files, and the MySword export. The Import/Export topic now says that Add Bible Books reads only the files you choose. The old summary is now topic 13.
* Files: `unitabout.pas`.

### 0g. Version 1.1.0.059 (2026-11-19) — Several Files in Add Books

* Add / replace Bible books: you can now select several files at once in the file dialog (for example one USFM file per book, Ctrl- or Shift-click) and tick the books you want from all of them. The files are read together like the files of a compressed archive; a book found in more than one file asks which file to use.
* Files: `FormBookImport.pas`.

### 0g. Version 1.1.0.058 (2026-11-19) — Tree Grips and Scrolling Fixed

* Bible tree: the extra drag grips (several columns of dots, left behind when the tree scrolled sideways) and the garbled rows after scrolling are fixed. While the grips show, the tree no longer scrolls sideways, and any scrolling repaints the whole tree. Turn the Tools > Rearrange switch off to get the sideways scrollbar back.
* Files: `formprincipal.pas`.

### 0g. Version 1.1.0.057 (2026-11-19) — Delete Books, Chapters, Verses; USFM Book Selection

* Right-click a book, chapter or verse in the Bible tree and choose Delete this book / chapter / verse. iBiblia asks "Are you sure you want to delete this Book (Chapter, Verse)?" with Yes and No. On Yes the rows leave the project (texts, associations, comments, status), the tree is rebuilt without them, and a copy of the project made just before is kept next to it (name ending _before-delete_date_time).
* A project remembers whether it is Old Testament, New Testament or both after a deletion, so deleting the first or last verse does not change the project's scope. Deleting a whole apocrypha book also removes its name and place.
* Add / replace Bible books: choosing one USFM file now imports only that file. Before, when the file held one book, every .usfm/.sfm file in the same folder was read and imported (choosing Sirach brought in the whole folder). New projects and the project properties still read a whole folder of USFM books.
* Files: `project_book_import.pas`, `Project.pas`, `bible_tree_coordinator.pas`, `formprincipal.pas`, `esword_usfm.pas`, `FormBookImport.pas`.

### 0g. Version 1.1.0.056 (2026-11-19) — Blank Panels No Longer Erase a Verse

* Safeguard against a verse losing its texts: when a verse panel is blank and untouched while the project still holds text for that verse (the panel did not load), leaving the verse no longer writes the blank panel over the saved text or clears the verse's associations. This guards the Destination, Reference 1 and Reference 2 texts of Genesis 1:1 / Matthew 1:1 that went blank after reopening a project.
* Files: `current_verse_workspace.pas`.

### 0g. Version 1.1.0.055 (2026-11-19) — Switch for Rearranging

* New Tools > Rearrange books, chapters and verses switch. When it is checked, the grip icons show in the Bible tree and you can drag rows; when it is unchecked, the grips disappear and dragging is off. The choice is remembered. (It is checked by default.)
* Files: `formprincipal.pas`.

### 0g. Version 1.1.0.054 (2026-11-19) — MySword Export Fixed

* Exporting a Bible as MySword (.bbl.mybible) now really writes a MySword module. Before, the file carried the MySword name but was an e-Sword RTF module inside, so MySword could not read the text correctly. The module now has MySword's own Details and Bible tables, with the verse text in MySword's tag style (Strong's numbers, morphology, headings, footnotes, paragraphs, words of Jesus).
* Apocrypha / deuterocanonical books (67 and up) are no longer left out of a MySword export.
* The module's right-to-left setting, its About text (shown in MySword as Comments), the description and the short name are now written; the Strong's flag is set only when the text really has Strong's numbers. Cross-reference marks are written the MySword way (<RX1.2.3>).
* Files: `project_exporter.pas`, `myswordmodule.pas`, `tests/project_exporter_integration_test.pas`.

### 0g. Version 1.1.0.053 (2026-11-19) — Arrange Books, Chapters and Verses in the Tree

* Arrange the Bible tree your own way: every book, chapter and verse row now has a grip (six small dots) at its right end. Click it, hold, and drag the row up or down; a line shows where it will land, and the list scrolls when you hold the mouse near its top or bottom edge. A verse can be dropped into another chapter, a chapter into another book, and books can change places. Only the position changes: chapter and verse numbers stay as they are, so references keep their meaning. A chapter keeps at least one verse and a book at least one chapter.
* The arrangement is saved in the project and comes back when you open it again. Right-click the tree > Reset the order of books, chapters and verses puts everything back in the standard order.
* Exporting a module (theWord, e-Sword, USFM, MySword and the interlinear) now also writes a small .order file next to it (for example amb.nt.order) with your arrangement, so Timotheos shows the books, chapters and verses in the same order. theWord ignores the file. The module itself stays in the standard order.
* Fixed garbled rows in the left Bible tree while scrolling with the dark and Sepia skins (the tree background was being painted over rows that had just been scrolled into place).
* Files: `bible_tree_coordinator.pas`, `Project.pas`, `formprincipal.pas`, `unitskins.pas`.

### 0h. Version 1.1.0.052 (2026-11-18) — SWORD Modules

* SWORD (CrossWire) modules can now be used: Bible texts as the Source, Destination or reference text (New project and Project settings), in Add Bible Books and in Replace, and dictionaries (StrongsGreek, StrongsHebrew and others) in the popup dictionary lists. Choose the module's .conf file or its downloaded .zip. Strong's numbers, morphology, footnotes, words of Jesus and the apocrypha books are kept; a SWORD dictionary is converted once to a theWord dictionary. Locked modules are not opened; bzip2 / xz compressed modules need that program installed.
* Files: `sword_module.pas`, `sword_canons.pas` (new), `module_conversion.pas`, `bible_archive.pas`, `FormBookImport.pas`, `FormNewFeaturesGuide.pas`.

### 0zc. Version 1.1.0.051 (2026-11-18) — Export as Bible Module from the Panel Menu

* Right-click a Bible panel > Export as Bible module... now works: it opens the Export project window on the matching tab (Destination panel: Tagged Destination; Source panel: Interlinear Source). On a reference text it explains that reference texts cannot be exported as a module.
* Files: `Project.pas`, `formprincipal.pas`, `FormProjectExport.pas`.

### 0zd. Version 1.1.0.050 (2026-11-18) — Compressed Files for Bible Books and Dictionaries

* Add Bible Books and Replace now accept compressed files: a zip, tar, tar.gz / tgz, tar.bz2, tar.xz, single .gz, and 7z or rar when 7-Zip / unrar is installed. A compressed file can hold one book or a whole Bible, as theWord, e-Sword, MySword, USFM / USFX modules or text documents (.txt, .rtf, .odt, .docx), also inside folders of the archive.
* All the files found are combined into one book tree. Plain documents ask for the book matching as before. When the same book is in more than one file, iBiblia asks, book by book, which file to take it from. The order of the apocrypha books follows the files.
* Unpacking is safe: names that leave the temporary folder are skipped, links are removed, a size limit stops zip bombs, and the temporary files are deleted afterwards.
* Popup dictionaries (Strong's, morphology, word dictionaries in Project settings, New project and Default dictionaries) can also be chosen from a compressed file; the .dct.twm inside is unpacked into the iBiblia dictionaries folder of the user and used from there.
* Files: `bible_archive.pas` (new), `bible_import_source.pas`, `FormBookImport.pas`, `FormDefaultDictionaries.pas`, `FormNewProject.pas`, `FormProjectProperties.pas`.

### 0ze. Version 1.1.0.049 (2026-11-18) — Apocrypha Books Between Malachi and Matthew

* The apocrypha / deuterocanonical books (Tobit, Judith, Sirach, Maccabees, etc.) now sit between Malachi and Matthew in the Bible tree and in the project's verse order, so Next / Previous verse goes from Malachi to the first apocrypha book and from the last one to Matthew.
* The order of these books follows the imported source text (the order of the books in the file you add them from), not iBiblia's own book numbers. When you add books from a second file, the new books come after the ones already there.
* Projects that kept their apocrypha books after Revelation are arranged this way automatically when opened (one safe database change; nothing else is touched).
* Files: `apocrypha_books.pas`, `project_book_import.pas`, `bible_import_source.pas`, `FormBookImport.pas`, `bible_tree_coordinator.pas`, `Project.pas`, `formprincipal.pas`.

### 0zb. Version 1.1.0.048 (2026-11-18) — Project Backup and Restore

* Project settings, Project tab: new Backup section with "Back up this project" and "Restore project..." buttons and the backup folder (chosen once with "Change...", or asked on the first backup). A backup is a zipped copy of the project (.bib.zip, named with the project name, date and time), made with SQLite's own copy and checked before it is zipped; you can add a note to it.
* Before replacing, adding or clearing a Bible text, applying a patch or applying AI results, iBiblia asks: "Back up and continue", "Continue without backup" or Cancel. Of these automatic backups only the newest 2 of each project are kept; backups you make yourself are never deleted.
* Restore project lists the backups of the project (date, type, note, associated verses, size), or lets you choose another backup file. The current project is backed up first, so a restore can be undone.
* File > Open now also opens zipped projects (.bib.zip): iBiblia unpacks the project to a .bib file where you choose and opens it.
* Files: `project_backup.pas` (new), `project_backup_ui.pas` (new), `FormProjectProperties.pas`, `formprincipal.pas`, `formaiprocessing.pas`.

### 0za. Version 1.1.0.047 (2026-11-18) — Add Bible Books, Replace Chosen Books or Verses

* Project settings, Texts tab: new "Add Bible Books..." button beside "Replace ... text in whole project" for the Source, Destination, Reference 1 and Reference 2 texts. Choose a Bible file (theWord, e-Sword, USFM, USFX, MySword) or a text document (.txt, .rtf, .odt, .docx); iBiblia finds its books and shows them in a Bible tree with the project text and the file text side by side. Only books missing from the project can be ticked (books it already has are greyed out). Apocrypha / deuterocanonical books (Tobit, Judith, Sirach, 1-4 Maccabees, etc.) are added after Revelation and appear in the Bible tree. If the file has books of the other Testament (e.g. Old Testament books in a New Testament project), iBiblia asks first and then makes the project a whole-Bible project.
* "Replace ... text in whole project" now asks first: replace the whole text, or choose books, chapters or verses to replace. Choosing opens the same Bible tree (like Create/Apply patch), listing only the verses whose text differs, with "Try to keep the current associations".
* Text documents: book titles, chapter headings (Chapter 5, Κεφάλαιο 5, Greek numerals) and verse numbers (raised, lowered or at the start of a line) are recognised; you check or change each book in a list before importing. Sub-verses (1a, 1β) are joined to their verse, and double numbering such as 23(29) or 36:8(39:1) uses the number in brackets.
* The chosen books are listed on the Texts tab and are added or replaced when you click OK.
* Files: `FormProjectProperties.pas`, `FormBookImport.pas` (new), `bible_import_source.pas` (new), `bible_document_reader.pas` (new), `project_book_import.pas` (new), `Project.pas`, `bibletreeview.pas`, `verse_lookup.pas`, `formprincipal.pas`.

### 0{. Version 1.1.0.046 (2026-11-17) — Popup No Longer Slows Down Over Time (Linux)

* Linux: the dictionary popup no longer gets slower and slower the longer iBiblia runs. Each popup with indented definitions (e.g. Thayer 1a, 1b) left new hidden formatting entries behind that were never removed, so every later popup took longer. Indents now reuse the same entries. In a test of 300 popups the time per popup stayed the same instead of growing about six times.
* Files: `FormDictionaryPopup.pas`.

### 0{. Version 1.1.0.045 (2026-11-17) — See-Through Panel Bar (Linux)

* Linux: the bar at the bottom of each Bible panel is now really see-through. The bar's window is cut to the shape of its text, status circles and Edit/Properties boxes, so the verse text behind it shows everywhere else (earlier versions still drew a solid bar).
* Files: `verse_panel_strip.pas`, `formprincipal.pas`.

### 0{. Version 1.1.0.044 (2026-11-17) — Panel Bar Really Transparent (Linux)

* The bar at the bottom of each Bible panel is now truly transparent: it draws no background at all, only its text, status circles and Edit/Properties boxes, so verse text running behind it stays visible (Linux).
* Files: `verse_panel_strip.pas`, `formprincipal.pas`.

### 0{. Version 1.1.0.043 (2026-11-17) — Truly Transparent Panel Bar, Settings Kept Across Updates (Linux)

* The bar at the bottom of each Bible panel is now really see-through: only its text, status circles and Edit/Properties boxes are drawn, so verse text behind it can be seen (Linux).
* Linux: settings (default dictionaries, skin, etc.) are now kept in the .config/iBiblia folder of your user account instead of next to the program, so unpacking a new version in another folder no longer loses them. An existing iBiblia.ini next to the program is copied there the first time.
* Files: `verse_panel_strip.pas`, `formprincipal.pas`.

### 0z. Version 1.1.0.042 (2026-11-17) — Transparent Panel Bottom Bar

* The bar at the bottom of each Bible panel (Source, Work, Reference 1, Reference 2) no longer has its own background colour or top line: it takes the panel's colour, so only the panel name, status circles, Edit and Properties show.
* Files: `verse_panel_strip.pas`.

### 0y. Version 1.1.0.041 (2026-11-17) — Classic Skin Always Light (Linux)

* Linux: the Classic skin is now always light, even when the desktop (KDE) theme is dark. Controls, menus, message boxes and the window title bar use light colours with Classic; other skins use their own colours as before.
* Files: `unitskins.pas`.

### 0x. Version 1.1.0.040 (2026-11-17) — Faster Word Association (Dictionaries)

* Faster word association with large dictionaries: the English word dictionary (e.g. Webster 1828) is searched through an in-memory name list instead of scanning the whole file for every word you point at, which made association feel slower and slower after updating to big dictionaries.
* Files: `dictionary_manager.pas`.

### 0w. Version 1.1.0.039 (2026-11-17) — Seamless Linux Updates, Faster Translation Memory

* Linux updates are now seamless: new versions download in the background by default (no installer step), then a small 'Restart now / Later' box appears. 'Restart now' installs the update, asks to save any unsaved changes, and reopens iBiblia by itself. 'Later' installs it when you next close iBiblia.
* Much less slowing down with use (Linux): the Translation memory panel rebuilt long lists with repeated text processing that grew with the project; it is now several times faster, shows the 12 most used translations per word with a '+N more' link to see all, and gives the same order as before. Dictionary look-ups are remembered for the session (and cleared when a dictionary is changed), and a dictionary file that was replaced with a newer copy is reopened when you press OK in the dictionary settings.
* Files: `unitupdate.pas`, `chapterview.pas`, `translation_memory_model.pas`, `dictionary_manager.pas`.

### 0v. Version 1.1.0.038 (2026-11-16) — Paste Without Line-Break Error

* Pasting text from another program into the verse editor no longer causes the 'line break' error. Line breaks in the pasted text (from documents, web pages or other Bible programs) become single spaces, as Rubio planned for issue #122. Text copied inside iBiblia is pasted unchanged. (The fix for the lost first verse, 'Prevent saving unloaded verse views', was already included.)
* Files: `theword_wysiwyg_editor_control.pas`.

### 0u. Version 1.1.0.037 (2026-11-16) — Dark Title Bar on Linux (KDE)

* Linux (KDE): the window title bar now takes the dark skin colours. KDE draws title bars itself; iBiblia now tells it which colours to use for each window (through the _KDE_NET_WM_COLOR_SCHEME hint). With a light skin the desktop's own colours are used again. Message boxes drawn by GTK itself may still use your KDE title colours.
* Files: `unitskins.pas`.

### 0t. Version 1.1.0.036 (2026-11-16) — Dark Message Boxes on Linux

* Linux: message boxes (such as 'Close project' and 'Clear associations') are dark in a dark skin. They are drawn by GTK and kept the system's light colours; their window, buttons and text now follow the skin.
* Files: `unitskins.pas`.

### 0s. Version 1.1.0.035 (2026-11-16) — Saved Indicator on Linux

* Linux: the Saved / Unsaved changes indicator at the bottom left of the window is back (green 'Saved', red 'Unsaved changes'). GTK draws the status bar itself and hid the indicator; it now sits over the left end of the status bar, and other status messages (such as 'Analyzing verse...') appear next to it.
* Files: `formprincipal.pas`.

### 0r. Version 1.1.0.034 (2026-11-16) — Dark Theme in All Linux Windows

* Linux: consistent dark theme in all windows. The scrollbars, buttons, tab strips, drop-down lists and window backgrounds that GTK draws itself stayed light inside a dark skin (most visible in the word popup, the verse tree and the status list); they now follow the skin colours, and go back to the system theme with a light skin. The window title bars are drawn by your desktop and follow its theme.
* Files: `unitskins.pas`, `FormDictionaryPopup.pas`.

### 0q. Version 1.1.0.033 (2026-11-16) — Timotheos Synchronization on Linux

* Linux: synchronization with Timotheos works again. iBiblia → Timotheos and Timotheos → iBiblia follow each other's verse through the same two small files Timotheos uses on Windows (ibiblia-sync-in.json / ibiblia-sync-out.json in its user-data folder, e.g. ~/.local/share/org.timotheos.bible or ~/.config/Timotheos), and a running Timotheos is detected through /proc. The sync button on the toolbar and Tools > Synchronization with Timotheos are back on Linux (theWord sync stays Windows-only).
* Files: `tanglaw_sync.pas`, `formprincipal.pas`.

### 0p. Version 1.1.0.032 (2026-11-16) — Broken Menu Entries on Linux

* Linux: iBiblia now removes broken applications-menu entries for itself (for example one left by an older copy of iBiblia that was moved or deleted, which showed 'Could not find the program ...' when clicked), and keeps one working entry for the copy you run.
* Files: `app_updater.pas`.

### 0o. Version 1.1.0.031 (2026-11-16) — Restart After Update on Linux

* Linux: after an automatic update the new iBiblia now starts by itself. It used to start while the old one was still closing, and failed with 'Unable to open file ... iBiblia.ini: Try again'. The restart now waits (up to 20 seconds) until the old copy has exited.
* Files: `app_updater.pas`.

### 0n. Version 1.1.0.030 (2026-11-16) — Applications Menu Entry on Linux

* Linux: iBiblia now adds itself to the applications menu the first time it runs from a folder (a menu entry for your user only, with the iBiblia icon), and updates the entry if you move the folder. Set IBIBLIA_NO_MENU=1 to turn this off. The install-menu-entry.sh script is still included.
* Files: `app_updater.pas`, `unitupdate.pas`.

### 0m. Version 1.1.0.029 (2026-11-16) — Dictionary Settings and Popup Paragraphs

* Per-module dictionaries: when the default dictionaries are enabled in Project > Properties, iBiblia no longer looks for (or complains about) the dictionary selected for each text. Dictionary paths saved on Windows (such as C:/Users/.../x.dct.twm) are no longer treated as folders inside the program folder on Linux: they are looked for next to the project or the program by file name, and any message shows the real saved path.
* Linux: dictionary entries in the word popup now keep their paragraph formatting: indented and hanging-indent lines (1), 1a), A., II.) and the space between paragraphs, as on Windows.
* Files: `Project.pas`, `FormDictionaryPopup.pas`.

### 0l. Version 1.1.0.028 (2026-11-16) — Linux Popup Speed and Wheel Selection

* Linux: the word definition popup no longer slows down and freezes iBiblia. Each time it showed a definition, the GTK text box kept every colour/bold/italic style it had ever used, so after a few dozen words the program spent all its time on the popup. Each style is now created once and reused (hovering 12 words: about 1 second of work instead of 10).
* Mouse-wheel word selection steps through the real source words only: it skipped onto the interlinear glosses (the small 'Shall Be', 'Great,' words) in a source text such as TRi. When the project's auto-advance only stops on words with Strong's or morphology, the wheel follows the same rule.
* Files: `FormDictionaryPopup.pas` (cached GTK text tags instead of RichMemo's per-call tags), `Verse.pas` (wheel word filter).

### 0k. Version 1.1.0.027 (2026-11-16) — Automatic Updates

* Automatic updates: iBiblia checks the SalitaNgDiyos/ibiblia GitHub releases a few seconds after it starts. When a newer version exists, a window shows the release notes and offers Update and restart, Skip this version or Later. The download is verified with SHA-256 before anything is installed, and your projects and iBiblia.ini are never touched.
* Tick 'Install future updates automatically' in that window to download new versions in the background and install them when you close iBiblia; the next start is already the new version.
* Help > Check for updates... checks on demand; Help > Check for updates when iBiblia starts switches the start-up check off or on. Set IBIBLIA_NO_UPDATE=1 to disable updating completely.
* Every new version is built by GitHub with Lazarus for Windows (x64) and Linux (x86_64) and published as a release, so the updater always has a matching package.

* **How it works (`app_updater.pas`, `unitupdate.pas`)**: the program asks the GitHub API for the latest release, picks `iBiblia-<version>-windows-x64.zip` or `iBiblia-<version>-linux-x86_64.zip`, checks it against `SHA256SUMS.txt`, unpacks it and swaps the files in. Each replaced file is first renamed to `<name>.old-update` (allowed while the program runs, on Windows and Linux) and deleted at the next start; if any step fails the old files are put back. It does nothing when the program folder is not writable.
* **Releases (`.github/workflows/release.yml`)**: pushing a tag such as `v1.1.0.027` builds both packages with Lazarus on GitHub Actions and publishes the release with the checksums and these notes. The tag must match the version in `iBiblia.lpi` and `iBiblia-linux.lpi`.

### 0j. Version 1.1.0.026 (2026-11-16) — Linux Audit of the New Features Guide

An audit of the 12 topics of Help > New Features User Guide on the Linux build found and fixed:

* **Mouse-wheel word selection on Linux (`Verse.pas`, `directwrite_syntagm_view.pas`)**: GTK delivers the wheel to the text view under the pointer and does not pass it on to the panel, so wheel selection of source words and Ctrl+wheel zoom did nothing. The view now has the wheel handler too (non-Windows only).
* **F8 / Shift+F8 with a status filter (`formprincipal.pas`)**: stepping now starts from the verse on screen, not from the tree selection, which the tree may move silently when the filter hides the current verse; when the target is already selected it navigates directly. After filtering, a selection moved that way is cleared so a click on the node navigates. The two commands are now also in the Navigation menu.
* **Word definition popup position (`FormDictionaryPopup.pas`)**: candidate positions are tried from south-east to north-west, so equal fits now favour south-east of the pointer (before: south-west).
* **Unreadable push buttons in dark skins on Linux (`VerseMemo.pas`, `unitabout.pas`)**: Raw/Visual, Save, Cancel and the About-unit OK buttons keep the theme text colour on GTK, where buttons are drawn light.
* **Properties editor colours on Linux (`formprincipal.pas`)**: the colours are set again after the memo is shown, so it is dark in dark skins the first time too.
* **Find in project previews (`FormFindInProject.pas`)**: markup is removed from the result previews, except for the Strong's tags scope.

Checked and working on Linux: wheel/click/right-click association, paired-word highlight and dictionary popup, hover chevrons, status circles and keys 1–4 with tree roll-up, Properties and Edit modes, Enter/Shift+Enter paragraph keys, Raw view, Cancel, skin toggle (Ctrl+Shift+D), Find in project (Ctrl+F) and double-click navigation, status filter and F8, USFM export (headings, footnotes, words of Jesus, added words), AI options dialog, toolbar icon sizes, right-to-left panel toggle, Translation memory tab and translator-note hover preview.

### 0i. Version 1.1.0.025 (2026-11-16) — Paragraph Indents in the Windows Verse Panels

* **`<PI>`/`<PF>` Indents and the `<CM>` Gap on Windows (`directwrite_paragraph_layout.pas`, `directwrite_syntagm_view.pas`)**: DirectWrite has no paragraph indent, so a verse that carries theWord paragraph formatting is now laid out with one DirectWrite layout per paragraph:
  * each paragraph is narrowed by its `<PI>` indent and drawn shifted by it, so wrapped lines stay indented;
  * the `<PF>` first-line indent is an invisible spacer in front of the paragraph's first line;
  * a paragraph after `<CM>` gets the gap above it.
  * The combined layout answers the same calls as a single DirectWrite layout (drawing, hit testing, caret and selection rectangles, line and cluster metrics), translating text positions between the verse and its paragraphs. Verses without `<PI>`, `<PF>` or `<CM>` keep the single native layout.
* Checked with a Windows (win64) cross build run under Wine: the Destination panel draws `<CM><PI2>` and `<PF>` paragraphs indented, wrapped lines included. Wine does not implement DirectWrite hit testing, so word clicks were not testable there.

### 0h. Version 1.1.0.024 (2026-11-16) — Paragraph Tags in the Verse Panels

* **Paragraph Tags in the Source, Destination, Reference 1 and Reference 2 Panels (`verse_visual_adapter.pas`, `verse_visual_document.pas`, `directwrite_syntagm_view.pas`)**:
  * `<CM>` and `<CI>` now break the line; `<CM>` also leaves a gap above the next paragraph. Both show a dim marker like `<CL>` does (pilcrow for `<CM>`, reversed pilcrow for `<CI>`).
  * `<PI>` / `<PI1>`..`<PI7>` indent the whole paragraph and `<PF>` / `<PF1>`..`<PF7>` its first line (`<PI0>`, `<Pi>` and `<PF0>` reset); level 1 is 40 px, +20 px per level. Indents end at the next line break.
  * The indents are drawn by the text layout used on Linux. The Windows DirectWrite view receives the same line breaks, but its indents are not drawn yet (drawn from 1.1.0.025).

### 0g. Version 1.1.0.023 (2026-11-16) — theWord Paragraph Tags in the Chapter Panel & Folder Info in About

* **theWord Paragraph Tags in the Chapter Panel (`chapterview.pas`)**: The chapter panel now renders the theWord paragraph formatting tags, in Paragraph mode:
  * `<CM>` starts a spaced paragraph, `<CI>` a tight paragraph and `<CL>` a new line inside the same paragraph.
  * `<PI>` / `<PI1>`..`<PI7>` set the left indent (level 1 = 40 px, +20 px per level); `<PI0>` and `<Pi>` reset it.
  * `<PF>` / `<PF1>`..`<PF7>` set the first-line indent (`<PF0>` = none). With no `<PF>` a paragraph keeps the usual first-line indent, unless it is indented with `<PI>` or follows `<CL>`.
  * `<PI>`/`<PF>` apply to the paragraph being built and reset at the next paragraph boundary, as the theWord rules say; the order boundary, `<PI>`, `<PF>`, text is honoured.
  * Tags at the very start of a verse are applied before the verse number, so the number starts the new paragraph.
  * Out-of-contract spellings (`<PI8>`, `<Pf>`) are ignored. With Paragraph mode off the tags are ignored, as before.
* **Program and Working Folder in About (`unitabout.pas`, `formprincipal.pas`)**: The About box lists the program folder and the working (settings) folder, the place `iBiblia.ini` is kept (the program folder, or `$XDG_CONFIG_HOME/iBiblia` / `~/.config/iBiblia` on Linux when the program folder is read-only). Long paths are shortened in the middle, the hint shows the full path, and a click opens the folder. When the settings are kept beside the program, a single "Program and working folder" line is shown instead of two.

### 0g. Version 1.1.0.021 (2026-11-15) — Dialog Skin Completed on First Open

* **Dialog Controls Skinned on First Open (`formprincipal.pas`)**: In 1.1.0.020 a dialog such as **Export project** got its dark background on first open, but its tab pages, check boxes and buttons stayed light. The dialog becomes the active form before its window handles exist, and the dark-mode subclass hooks (`HookButtonControl`, `HookCheckBoxControl`, `HookTabControl`, `HookFormControl`) need those handles. `SkinFormOnce` now sets the colours at once, queues `DeferredSkinForm` (`Application.QueueAsyncCall`) to apply the full skin once the dialog is visible, creates the handles of controls on tab pages not yet shown (`EnsureChildHandles`), and only then records the form as skinned.

### 0f. Version 1.1.0.020 (2026-11-15) — Go to Verse Lookup & Skin Fixes

* **Go to Verse Lookup Box (`FormGoToVerse.pas`, `verse_lookup.pas`, `bible_versification.pas`, `formprincipal.pas`)**: Added **Tools > Go to verse...** (`Ctrl+G`), a theWord-style lookup box. Type `jn 3 16`, `jn 3.16`, `1co 13:4` or `ps 23` and press `Enter`.
  * A space, period, colon or comma separates chapter and verse.
  * Books are recognised by standard abbreviations, full names, or the first letters of the name (English, the interface language, Tagalog, and the project's extra books), preferring books that exist in the open project; Roman numerals (`ii tim 3 16`) work too.
  * With no book typed, `3 16` goes to chapter 3 verse 16 of the current book, `3` to chapter 3, and `:16` / `.16` to verse 16 of the current chapter. One-chapter books take a single number as the verse (`jude 5`).
  * The box previews the resolved reference while typing and says why a reference cannot be reached (unknown book, book not in the project, no such chapter or verse).
  * Typing a letter while the Bible tree has the focus opens the box with that letter entered.
* **Skin Kept After Opening or Closing a Project (`formprincipal.pas`)**: Opening another `.bib` or closing a project now re-applies the active skin (any skin except Classic), so the state header strip, Bible tree and verse panels no longer revert to light colours until a restart.
* **Dialogs Skinned on First Open (`formprincipal.pas`)**: Dialogs such as **Export project** are now skinned the first time they open. The active-form handler skinned the form that was active *before* the change, so a dialog was only skinned after it had been closed once. Freed dialogs are also removed from the skinned-forms list so a new dialog at a reused address is not mistaken for one already skinned.

### 1. Dictionary Popup Enhancements & Layout Persistence

* **Instant Word-to-Word Hover Refresh**: Moving the mouse pointer directly from one tagged word to another in the **Source** or **Destination** panel immediately updates the Strong's and Morphology popup entry without requiring the cursor to exit the word area first.

* **Mouse-Wheel Word Selection Trigger**: Scrolling the mouse wheel over the Source or Destination panel to step through Source words automatically refreshes the dictionary popup for the newly selected word.

* **Destination-Only Paired Lookup**: Restricted Destination-to-Source paired word dictionary fallback strictly to the **Destination** panel (excluding Reference 1 and Reference 2).

* **Direct Mouse-Wheel Scrolling & Zoom Inside Popup**: Enabled smooth mouse-wheel scrolling (and `Ctrl` + Mouse Wheel font zooming) directly inside the Strong's and Morphology panes when hovering over the dictionary popup window.

* **Right-Edge & Left-Edge Docking + 1-Inch Pointer Clearance**: Added **Dock Word Definition Popup to Left Edge** alongside **Dock Word Definition Popup to Right Edge** in the **View** menu (mutually exclusive), and increased floating popup clearance to a full **1-inch gap** (`Screen.PixelsPerInch`, minimum `96 px`) from the mouse pointer when undocked so the popup never crowds the hovered word.

* **Persistent Popup Size & Dock State Across Restarts**: Fixed popup layout persistence in `iBiblia.ini` so user-resized width (`popup.largura`), height (`popup.altura`), right-edge and left-edge dock states (`popup.dock.right`, `popup.dock.left`) and offsets (`popup.dock.offset.x`/`y`, `popup.dock.left.offset.x`/`y`), and morphology splitter height (`popup.morfo.altura` / `popup.panel2.altura`) are preserved across application restarts.

### 2. Destination Status Strip & Bible Tree Roll-Up Synchronization

* **Synchronized 4-Status Radio Strip**: Kept the 4 status radio circles on the Destination panel (`TVersePanelStrip`), `CurrentProject.Status`, and the main Bible tree (`TreeView1`) continuously synchronized across word associations, disassociations, keyboard shortcuts (`1`–`9`), and verse navigation.

* **Automatic Verse Status Progression**:

  * Automatically advances verse status from `Not associated` to `Associating...` on partial word association.

  * Automatically advances verse status to `Associated!` (green) once all words in the verse are associated (deferring until `Ctrl`/`Shift` release during multi-word association, and optionally auto-saving when **Save on last status** is enabled).

  * Automatically reverts to `Not associated` when all associations in a verse are cleared.

* **Real-Time Chapter & Book Tree Status Roll-Up**: Added `RecalculateTreeParentStatuses` so parent Chapter and Book nodes in `TreeView1` (both normal and selected icons) immediately display green (`Associated!`) whenever all child verses and chapters under them are green.

### 3. Interactive Association & Tag Feedback

* **Clean Hover Tag Underlining**: Refined Strong's tag hover feedback to underline equivalent Greek/Hebrew Strong's number tags without background block clutter, while preserving Destination-to-Source paired word highlighting.

* **Multi-Word `Ctrl+Shift` Association & Auto-Advance**: Restored `Ctrl+Shift` multi-word selection and association with automatic advance to the next unassociated Source word upon key release (and right-click quick association on the final unassociated word).

* **Hover-Only Verse Navigation Chevrons (`‹ ›`)**: Added quick previous/next verse chevron buttons and an in-place module **Properties** editor and **Edit** toggle on the verse panel control strip.

### 4. 64-Bit Architecture, Dark Mode & External Synchronization

* **Native 64-Bit Windows Build (`x86_64-win64`)**: Compiled with Free Pascal (FPC 3.2.2) for 64-bit Windows using 64-bit `sqlite3.dll` and `pcre64.dll`, including support for compressed dictionary modules.

* **Full Dark Mode, Night & Sepia Skins**: Added system-wide Dark, Night, Sepia, and Classic skins (`Ctrl+Shift+D` quick toggle) with themed title bars, menus, scrollbars, splitters, and dialogs.

* **64-Bit C-ABI `WM_COPYDATA` Synchronization**: Added 24-byte Win64-aligned `WM_COPYDATA` bidirectional verse and dictionary lookup synchronization with [theWord](https://www.thewordbooks.com/index.php/download-tools-and-utilities/) and **Timotheos (Tanglaw)**.

* **Find in Project & Default Dictionaries**: Added full-project search (`Ctrl+F`) across Source, Destination, Reference 1/2, Strong's tags, and comments, plus configurable global and per-project Default Dictionaries (Greek Strong's, Hebrew Strong's, Morphology, and Word lookup).