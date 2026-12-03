# iBiblia Agent Guide

## Project Overview

iBiblia is a Lazarus/Free Pascal desktop application for building annotated Bible modules for theWord. The central workflow links syntagms in a source Bible text to syntagms in a translated destination text, then uses those associations to export Strong's numbers, morphology, interlinear views, patches, and related project data.

The project also includes LLM-assisted flows for translation and association. These flows are configured in `formllmoptions.pas`, executed through batch-processing infrastructure, and reviewed/applied through the AI processing UI.

## Core Concepts

Use the terminology in `CONTEXT.md` when discussing or changing association behavior:

- **Verse**: a source or translated Bible verse represented by `TVerse`.
- **Verse Pair**: linked source/destination verses.
- **Syntagm**: selectable text unit represented by `TSyntagm`.
- **Syntagm Selection**: the current selected syntagms in a verse.
- **Association**: persisted link between selected syntagms in a verse pair.

Avoid replacing these terms with generic alternatives such as token, row, mapping, or fragment unless the code being edited already uses that word for a different technical concept.

## Important Units

- `Project.pas`: `TProject`, the main project/session coordinator. It owns navigation, SQLite-backed persistence, verse views, context menus, batch operations, export integration, and AI batch entry points.
- `Verse.pas`: `TVerse`, the verse model and UI-facing text object. It parses verse text into syntagms, manages selections, creates/removes associations, and serializes association data.
- `syntagm.pas`: `TSyntagm` and `TSyntagmList`, selectable text units with sibling/pair relationships.
- `current_verse_workspace.pas`: coordinates the currently visible source/destination/reference verse views.
- `project_persistence.pas`, `project_config.pas`, `project_verse_repository.pas`: persistence/configuration helpers around the project database.
- `bible_tree_coordinator.pas`: tree/reference/status coordination.
- `ai_flows.pas`: common AI flow interfaces and `TAIFlowResult`.
- `ai_association_flow.pas`: association flow prompt, parsing, and application.
- `ai_translation_flow.pas`: translation flow prompt, parsing, and application.
- `ai_processing_manager.pas`: worker-thread based AI processing manager.
- `ai_batch_orchestrator.pas`, `ai_processing_batch.pas`, `ai_batch_work_item.pas`: batch preparation and application support.
- `formllmoptions.pas`: LLM options dialog, with dedicated Association and Translation configuration tabs.
- `formaiprocessing.pas`: AI batch review/progress form.
- `llmclient.pas`: provider/model catalog and LLM client creation.

## Architecture Notes

- The app is an LCL desktop application. Forms are `.lfm` files paired with `.pas` units. Prefer editing form layout in Pascal only when the existing form already creates controls dynamically.
- Project data is SQLite-backed and accessed through Lazarus/FPC database components and project helper classes, not an ORM.
- `TProject` is broad by design. Before adding responsibilities there, check whether an existing helper unit already owns the behavior.
- `TVerse.Texto` parsing and syntagm construction can be expensive. Avoid unnecessary reparsing inside loops or UI callbacks.
- Associations are built through syntagm selection and `TVerse.AssociarSintagmas`; keep selection replacement semantics consistent with `CONTEXT.md`.

## AI Flow Notes

- Implement AI behavior through `IAIVerseFlow` and, where configuration is needed, `IAIFlowConfig`.
- `BuildMessages` prepares LLM messages, `ParseResponse` converts raw output to a `TAIFlowResult`, and `ApplyResult` applies accepted in-memory verse state.
- Worker threads perform LLM calls. UI and verse-state application must happen on the main thread via manager/batch plumbing.
- Association responses are JSON with `data` pairs and optional `comments`; translation responses are plain translated text.
- Flow-specific settings use stable project keys such as `ai.flow.association.*` and `ai.flow.translation.*`. Preserve those keys unless a migration is explicitly required.

## Coding Conventions

- New code should use English names, but preserve existing Portuguese API names and domain terms when touching legacy code.
- Classes use `T...`, interfaces use `I...`, private fields use `F...`.
- Keep changes scoped. This repo often has a dirty worktree, so do not revert unrelated files.
- Prefer structured parsers/helpers already in the codebase over ad hoc string manipulation.
- Add comments only when they clarify non-obvious behavior.
- Avoid editing generated Lazarus resource files (`.lrs`) unless the task explicitly requires regeneration.
- Do not manually rewrite translation catalog files unless the task is localization-specific.

## Build

Always verify Pascal changes with the project build command:

```powershell
& "C:\Apps\lazarus\lazbuild.exe" --lazarusdir="C:\Apps\lazarus" --os=win64 --cpu=x86_64 --build-mode=Release iBiblia.lpi
```

Exit code `0` means the application compiled successfully. Existing warnings and hints are common; investigate new errors first.

## Tests

FPCUnit tests live under `tests/`, especially:

- `tests/versiculotest.pas`
- `tests/syntagmselectiontest.pas`
- `tests/ibibliatest.pas`

When changing verse, syntagm, selection, association, or parsing behavior, compile and run the relevant FPCUnit target if the local Lazarus/FPC setup supports it. The main application build is still required for UI and integration changes.

## Debugging

AI debug logging is centralized in `ai_debug.pas`. Set `IBIBLIA_AI_DEBUG=1` before launching the app to inspect prompts, LLM responses, parsing, syntagm selection, and application behavior. See `AI_DEBUG_README.md` when present in the workspace.

## Files To Read First For Common Tasks

- LLM options UI: `formllmoptions.pas`, `ai_flow_config.pas`, `ai_association_flow.pas`, `ai_translation_flow.pas`.
- Association algorithm changes: `CONTEXT.md`, `Verse.pas`, `syntagm.pas`, `syntagmselection.pas`, `tests/versiculotest.pas`.
- Batch AI processing: `ai_processing_manager.pas`, `ai_batch_orchestrator.pas`, `formaiprocessing.pas`, `Project.pas`.
- Persistence/export changes: `project_persistence.pas`, `project_config.pas`, `project_exporter.pas`, `Project.pas`.
- Main UI/menu behavior: `formprincipal.pas`, `Project.pas`, relevant `.lfm` file.

## AMB-OT Brenton Greek project: the no-empty-verse rule (decided by Edmund, 2026-12-03)

Goal: the AMB Old Testament is a Bible faithful to the Greek LXX, independent of the Masoretic Text and of KJV versification, with **no empty verses on the page**.

Rule: **one Greek text is the master, and everything else is cut to fit it.** Empty verses appear only when the verse list comes from one edition and the text from another, so the verse list must come from the Greek text itself.

1. **Master text:** eBible.org's public-domain Brenton Greek (`grcbrent`, USFM: https://eBible.org/Scriptures/grcbrent_usfm.zip), in Brenton's own book, chapter and verse numbers, lettered verses (2a, 2b...) included. 52 books, 28,597 verses, 0 empty. Example: Gen 8:4 is "Καὶ ἐκάθισεν ἡ κιβωτὸς" (the ark rested), as in the Greek.
2. **Verse list in TBM:** the "LXX (Brenton)" layout, rebuilt from that master in 2.0.0.047 (`scripts/lxx/profiles/build_brenton_greek.py`). Before 2.0.0.047 it copied eBible's Brenton *English* verse breaks (Gen 8:3 held "the ark rested"), which left Greek rows empty or joined. KJV verses are kept only as a hidden cross-reference, never as the frame. In a Brenton project, book import reads `\v` as Brenton's printed label (`\v 35a`, `\v 12`).
3. **Greek column:** the repo's tagged Brenton Greek (SalitaNgDiyos/LXX-Strongs-and-Morph-Codes, `modules/LXX_Brenton_*.ot`, and the deuterocanon repo's tagged Brenton Greek), cut at the master's verse breaks. Words and tags are not changed; only where a verse begins and ends moves. (Checked 2026-12-03: 21,515 canonical verses match a whole KJV slot word for word; most others differ only in where the verse breaks; Ezra-Nehemiah and Daniel need their own book mapping.)
4. **Translation:** one Greek verse = one Tagalog verse. The AMB-OT translator numbers USFM `\v` with Brenton's own Greek verse number, lettered verses as `\v 35a` (no position numbers, no `\vp`). Book import places each `\v` on that row and lists any verse with no row.
5. **Reference columns** (English etc.) only help the translator and are never printed; fill them only where the reference verse is the same verse as the Greek.
6. **Exports:** USFM, TBM, Timotheos and print keep Brenton's numbering with no gaps. theWord/e-Sword force KJV slots: a Greek verse with no KJV slot is joined onto its neighbour (never left empty); a KJV slot the Greek lacks stays blank, because those formats require one line per KJV verse.
7. Edmund's existing Rahlfs-layout project stays untouched; the new project is built beside it. Genesis Tagalog and word links carry over where the verse is the same; verses whose break moved go back to the translator to re-cut.
