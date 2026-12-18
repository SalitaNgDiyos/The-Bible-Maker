unit FormNewFeaturesGuide;

{ Help > New features guide (Shift+F1): the features that came from the
  1.0.1 mod, described for this build. A topic list on the left, the text of
  the chosen topic on the right. The guide text is documentation and is kept
  in English; the window and menu captions are translated. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls;

procedure ShowNewFeaturesGuide(AOwner: TComponent);

resourcestring
  SNewFeaturesGuideTitle = 'User Guide';
  SNewFeaturesGuideMenu = '&User Guide';
  SNewFeaturesGuideHint = 'Open the illustrated User Guide (Shift+F1)';
  SNewFeaturesGuideClose = 'Close';

implementation

uses
  Types, LCLType, Math, ui_style;

const
  TOPIC_COUNT = 18;

  TOPIC_TITLES: array[0..TOPIC_COUNT - 1] of string = (
    '1. Choosing words with the mouse wheel',
    '2. Dictionary popup and default dictionaries',
    '3. The control strip on each verse panel',
    '4. Editing: paragraphs, italics and saving',
    '5. Text to speech',
    '6. Skins, Night default and hover activate',
    '7. Importing and exporting Bibles, Apocrypha',
    '8. Status filter (F8) and Find & Replace (Ctrl+F / Ctrl+H)',
    '9. Synchronization with theWord and Timotheos',
    '10. 1.1.0 Visual WYSIWYG Editor & Translator Notes',
    '11. 1.1.0 BiDi Rendering & Translation Memory',
    '12. 1.1.0 Guided Wizard, Custom Statuses & AI Flows',
    '13. Tree: Arrange, Delete and Add Books',
    '14. Updates, Change Log Diffs, Safe Restore & Backups',
    '15. Dual Destinations (Dest 1 & 2) & Linked Memory',
    '16. Versification Profiles (KJV, LXX, Catholic, Orthodox)',
    '17. GitHub Publish, Scoped Commits & Live Verse Sync',
    '18. USFM/USFX Paragraphs, Raw Mode & Chapter Toggle');

  TOPIC_TEXTS: array[0..TOPIC_COUNT - 1] of string = (
    // 1
    'MOUSE WHEEL WORD SELECTION' + LineEnding + LineEnding +
    'Put the pointer over the Source or the Destination text and turn the mouse wheel: ' +
    'the selection moves one source word to the left or to the right, and its linked ' +
    'words are shown in the other text.' + LineEnding + LineEnding +
    'LINKING SEVERAL WORDS' + LineEnding +
    '  - Hold Ctrl+Shift while you click the words of one phrase; they are linked together.' + LineEnding +
    '  - When you let go of Ctrl and Shift, the next source word that has no link yet is ' +
    'selected for you, so you can carry on without touching the mouse wheel.' + LineEnding + LineEnding +
    'Words that are not linked are shown in italics after you save the verse.',
    // 2
    'POPUP NEXT TO THE POINTER' + LineEnding + LineEnding +
    'In the Destination panel the dictionary popup opens next to the mouse pointer, ' +
    'so you do not have to look away from the word you are on.' + LineEnding + LineEnding +
    'DEFAULT DICTIONARIES' + LineEnding +
    'Tools > Default dictionaries... lets you choose four dictionaries that are used ' +
    'when a word has no dictionary of its own: Strong''s Greek, Strong''s Hebrew, ' +
    'morphology, and a word dictionary. English words are looked up by their stem, so ' +
    '"walked" and "walking" find "walk".' + LineEnding + LineEnding +
    'Compressed theWord dictionaries (.twm made with compression) are read as they are.',
    // 3
    'THE CONTROL STRIP' + LineEnding + LineEnding +
    'A thin strip sits over the top edge of each verse panel. It stays in place when ' +
    'the verse text scrolls.' + LineEnding + LineEnding +
    '  - Status circles (Destination panel): one circle for each status of the project, ' +
    'in the colour of the status. The ringed circle is the status of the current verse. ' +
    'Click a circle to set that status. It does the same as the status list in the header ' +
    'and the keys 1, 2, 3...' + LineEnding +
    '  - < and > arrows: they appear while the pointer is over the panel. They go to the ' +
    'previous or the next verse.' + LineEnding +
    '  - Edit: opens the verse in the visual editor, as double-clicking the verse does.' + LineEnding +
    '  - Properties: opens the project settings on the tab of that text.' + LineEnding + LineEnding +
    'The name of the translation is shown at the bottom right of each panel.',
    // 4
    'PARAGRAPH KEYS IN THE EDITOR' + LineEnding + LineEnding +
    '  - Enter: a tight paragraph break (<CI>).' + LineEnding +
    '  - Enter twice: a spaced paragraph break (<CM>).' + LineEnding +
    '  - Shift+Enter: a new line in the same paragraph (<CL>).' + LineEnding + LineEnding +
    'ITALICS ON SAVE' + LineEnding +
    'After saving, the words that are not linked to the original are shown in italics ' +
    'in the preview.' + LineEnding + LineEnding +
    'SAVING WHEN A VERSE IS FINISHED' + LineEnding +
    'In Preferences you can ask for the project to be saved when you choose the last ' +
    'status in the list (for example "Associated"). Needs-review is kept smart: when the ' +
    'text of a verse is reloaded, a verse whose words are all linked goes back to the ' +
    'needs-review status.',
    // 5
    'READING WORDS ALOUD' + LineEnding + LineEnding +
    'Ctrl+T turns the reader on and off. While it is on, the word under the pointer is ' +
    'read aloud, in Greek, Hebrew or English depending on the text. Tools > Voice ' +
    'settings... chooses the voice, speed and volume for each language.',
    // 6
    'SKINS' + LineEnding + LineEnding +
    'View > Skins offers seven looks: Classic, theWord Dark, Night (default), Sepia, Slate, ' +
    'Solarized Dark and High Contrast Dark. Ctrl+Shift+D switches between Night ' +
    'and Classic.' + LineEnding + LineEnding +
    'A skin covers the main window, the menu bar, the verse panels, the context panel ' +
    'and every other window, which is skinned the first time it opens. Classic keeps ' +
    'the standard colours. Your choice is remembered.' + LineEnding + LineEnding +
    'ACTIVATE WINDOW ON MOUSE HOVER' + LineEnding +
    'View > Activate window on mouse hover (enabled by default) automatically activates ' +
    'The Bible Maker when you move the pointer onto any visible part of the app while ' +
    'it is inactive, without stealing focus during drags, Alt+Tab, or through overlapping windows.',
    // 7
    'IMPORT' + LineEnding + LineEnding +
    'New project and Project settings read theWord modules (.ont, .ot, .nt) and also ' +
    'e-Sword (.bblx, .bbli, .bbl), USFM 2.x/3.0 (.usfm, .sfm) and USFX (.usfx, .xml) Bibles, ' +
    'including inside compressed archives (.zip, .tar*, .gz, .7z, .rar). For USFM in New ' +
    'project / Project settings, choose one book and sibling books in the same folder are read too; ' +
    'in Add Bible Books only the chosen files are read.' + LineEnding + LineEnding +
    'SWORD (CrossWire) Bibles are read too, as the Source, the Destination, a reference text, or in ' +
    'Add Bible Books / Replace: choose the module''s .conf file (in its mods.d folder) or the downloaded ' +
    '.zip. Strong''s numbers and morphology, notes, words of Jesus and the apocrypha books are kept. ' +
    'SWORD dictionaries (such as StrongsGreek and StrongsHebrew) are chosen in the popup dictionary lists ' +
    'the same way, from the .conf or the .zip. Locked modules are not opened, and bzip2 / xz compressed ' +
    'modules need the bzip2 / xz program installed.' + LineEnding + LineEnding +
    'APOCRYPHA' + LineEnding +
    'Deuterocanonical books found in the file sit between Malachi and Matthew in imported file order ' +
    '(book numbers 67 and up). They appear in the Bible tree, the context panel, Find ' +
    'in project, F8 stepping and the Timotheos sync. Projects made earlier from an ' +
    'e-Sword, USFM or USFX file get their Apocrypha the first time they are opened.' + LineEnding + LineEnding +
    'EXPORT' + LineEnding +
    '  - Right-click any Bible panel > Export as Bible module...: writes the whole Bible ' +
    'of that panel in the format it was imported from (the list starts with that format). ' +
    'The Destination panel is written with its links as tagged text.' + LineEnding +
    '  - Right-click > Save text to file...: plain text, one verse per line.' + LineEnding +
    '  - Project > Export: theWord, MySword, e-Sword, USFM 3.0 (single file + per-book folder ' +
    'or per-book .zip, with a \rem line marking exact Strong''s numbers for Timotheos) and USFX, ' +
    'for the tagged Destination and for the interlinear. Strong''s concordance also follows ' +
    'the exact books, order and Choose books... selection of the main Bible tree—including ' +
    'Apocrypha books (67+) with readable book names, Greek OT (LXX) Strong''s, and extended ' +
    'Strong''s numbers beyond G5624. Choose books... (bottom left) opens the ' +
    'same check tree as Create patch, to export only some books, chapters or verses ' +
    '(Select all / Deselect all); the verses you leave out are written empty in theWord ' +
    'Bible modules and left out of the other formats and the concordance.' + LineEnding +
    'Apocrypha books go to e-Sword, USFM and USFX files only: theWord and MySword ' +
    'Bible modules cannot hold them.',
    // 8
    'STATUS FILTER' + LineEnding + LineEnding +
    'In the status list under the Bible tree, untick the statuses you do not want. ' +
    'F8 goes to the next verse that has one of the ticked statuses, Shift+F8 to the ' +
    'previous one. The choice is remembered for the next session.' + LineEnding + LineEnding +
    'NOTEPAD++-STYLE FIND & REPLACE (CTRL+F / CTRL+H)' + LineEnding +
    '  - Ctrl+F opens Find and Ctrl+H opens Replace, with 20-item history dropdowns and a <-> Swap button.' + LineEnding +
    '  - Search Modes: Normal, Extended (\n, \r, \t, \0, \xHH, \uHHHH), and PCRE Regular Expression ' +
    '(. matches newline, $1/\1/${name} capture groups, \u/\l/\U/\L/\E case transforms).' + LineEnding +
    '  - Options: Match exact words (UTF-8 boundaries), Match case, Wrap around, Keep word associations ' +
    '(LCS + in-place 1-to-1 and N-to-M transfer so replaced words/phrases keep their links without breaking ' +
    'other words in the verse), Show raw tags in preview, and Window Transparency.' + LineEnding +
    '  - Look in & Range: Destination, Source, Ref 1/2, Strong''s/Morph, Comments, All fields, plus ' +
    'Unassociated Destination words and Unassociated Source words (leave Find what blank to list all ' +
    'unlinked words in [brackets], or type a word/regex to filter), scoped to Whole project, Current book, ' +
    'or Current chapter.' + LineEnding +
    '  - 7-Step Undo (Ctrl+Z) & Redo (Ctrl+Y): restores modified verses even after the project has been ' +
    'saved, with confirmation prompts and Project Change Log tracking.',
    // 9
    'THEWORD' + LineEnding + LineEnding +
    'The Bible Maker and theWord follow each other''s verse, in both directions. This works in ' +
    'the 64-bit build too, and a verse that is sent is not echoed back.' + LineEnding + LineEnding +
    'TIMOTHEOS (TANGLAW)' + LineEnding +
    'Tools > Synchronization with Timotheos (Tanglaw) sends the verse you are on to ' +
    'Timotheos, and follows it when you move there. The books are matched by name, so ' +
    'the Apocrypha books work too.' + LineEnding + LineEnding +
    'WORD-CORRECTION PATCHES FROM TIMOTHEOS (v2.0.0.082)' + LineEnding +
    'Applying a word-correction .ibpatch sent from Timotheos updates only the target ' +
    'word(s) in Destination 1 and appends the correction note to the verse comments. ' +
    'Your Source text (e.g. Greek), word associations, verse status, and existing ' +
    'comments remain untouched.',
    // 10
    'VISUAL WYSIWYG & RAW ONT EDITOR (1.1.0.0)' + LineEnding + LineEnding +
    'Write and format verses visually with titles, added words (<FI>...<Fi>), Words of ' +
    'Jesus (<FR>...<Fr>), Old Testament quotations (<FO>...<Fo>), underline, strikethrough, ' +
    'superscript, subscript, custom font colors, and relative font sizes, or switch to ' +
    'Raw mode to edit theWord ONT markup directly.' + LineEnding + LineEnding +
    'RICH TRANSLATOR NOTES' + LineEnding +
    'Add and edit rich translator notes (<RF>...<Rf>) with automatic or custom markers ' +
    'and instant hover previews without leaving the current verse.' + LineEnding + LineEnding +
    'ASSOCIATION PRESERVATION' + LineEnding +
    'Unaffected word associations are preserved automatically when you edit verse text, ' +
    'with an impact review prompt before any associated words are removed.',
    // 11
    'BIDIRECTIONAL RENDERING & UNICODE SELECTION (1.1.0.0)' + LineEnding + LineEnding +
    'Work seamlessly with mixed Hebrew (RTL), Greek (LTR), and translated text using ' +
    'DirectWrite bidirectional rendering and accurate Unicode word selection.' + LineEnding + LineEnding +
    'TRANSLATION MEMORY' + LineEnding +
    'Compare past translation choices in the Context Panel''s Memory tab, sort by verse ' +
    'order or rarest-first frequency, open exact highlighted occurrences, and preview ' +
    'verses on hover without leaving the current verse.',
    // 12
    'GUIDED WIZARD, CUSTOM STATUSES & SAVE AS (1.1.0.0)' + LineEnding + LineEnding +
    '  - Create Association or Translation projects through a guided wizard, including ' +
    'an initially empty Destination text for new translations.' + LineEnding +
    '  - Customize verse statuses (names, colors, and display order), use the contextual ' +
    'guide banner, and save independent .tbm copies with File > Save As.' + LineEnding +
    '  - Choose English or Portuguese interface language, 4 icon families (Connected, ' +
    'Clareza, Mosaico, Folio), and 3 toolbar icon sizes (Small 16px, Medium 22px, Large 28px).' + LineEnding + LineEnding +
    'EXPERIMENTAL AI TRANSLATION & ASSOCIATION' + LineEnding +
    'Configure machine-default or per-project AI settings, flow-specific prompts, and ' +
    'reusable verse examples, with batch review before accepted results are applied and ' +
    'Windows local secure storage for API credentials.',
    // 13
    'REARRANGING THE BIBLE TREE' + LineEnding + LineEnding +
    'Every row in the Bible tree has a grip (two columns of dots) at its right edge. ' +
    'Hold the grip and drag any book, chapter, or verse up or down; chapter and verse ' +
    'numbers keep their meaning. Tools > Rearrange books, chapters and verses toggles the ' +
    '(always starts unchecked/disabled by default on restart) ' +
    'grips, and right-click > "Reset the order of books, chapters and verses" restores ' +
    'standard order. Create patch matches the arranged tree, and exports write a .order ' +
    'file alongside the module for Timotheos.' + LineEnding + LineEnding +
    'DELETING & ADDING BOOKS' + LineEnding +
    '  - Right-click any book, chapter, or verse > "Delete this book/chapter/verse..." ' +
    '(saves a _before-delete backup beside the project first).' + LineEnding +
    '  - Project > Settings > Texts > Add Bible Books... lets you multi-select several ' +
    'files (such as one USFM file per book); blank panels also show a blue "Add Bible" ' +
    'link above the hover bar.',
    // 14
    'AUTOMATIC UPDATES & UPDATE BRANCH' + LineEnding + LineEnding +
    '  - Help > Check for updates... checks GitHub Releases, verifies SHA256SUMS.txt, ' +
    'swaps files in-place with rollback, and restarts The Bible Maker.' + LineEnding +
    '  - Help > Check for updates when The Bible Maker starts toggles automatic startup checks.' + LineEnding +
    '  - Help > Update branch switches between Stable (linux-port) and Neon (Neon branch), ' +
    'persisted in TheBibleMaker.ini (update.channel).' + LineEnding + LineEnding +
    'PROJECT BACKUP & RESTORE' + LineEnding +
    'In Project > Settings > Project, use "Back up this project" (.tbm.zip with optional ' +
    'note) and "Restore project..." (automatically backs up the current project first). ' +
    'The Bible Maker also offers a backup prompt before Replace, Add Books, Clear Text, Apply Patch, ' +
    'or Apply AI. File > Open accepts .tbm, .tbm.zip, and legacy .bib/.bib.zip files.' + LineEnding + LineEnding +
    'PROJECT CHANGE LOG VERSE DIFFS & CRASH LOGS' + LineEnding +
    'Project > Project change log... shows full GitHub-style red/green inline diffs for single-verse saves, ' +
    'Add/Replace Books, dictionary updates, and Find & Replace (with Undo/Redo and no 1,000-char cutoff). ' +
    'Pre-restore safety backups are kept permanently so Restore never deletes the backup being unpacked. ' +
    'Help > Crash & error logs... lets you inspect and copy diagnostic reports.',
    // 15
    'DUAL DESTINATIONS (DESTINATION 1 & 2)' + LineEnding + LineEnding +
    'Enable Destination 2 in Project > Settings to use Reference 1 as a full second translation slot ' +
    'with its own word associations, export options, and GitHub repository settings. Switching active ' +
    'destinations swaps all per-destination settings cleanly both ways.' + LineEnding + LineEnding +
    'LINKED ASSOCIATION MEMORY & COPY LINKS' + LineEnding +
    '  - Link another .tbm/.bib project as a live read-only association memory source for statistical suggestions.' + LineEnding +
    '  - Update Assoc./Translation Memory runs automatically on project load and indexes both Work Text 1 and Work Text 2.' + LineEnding +
    '  - Copy Links from Another Project transfers existing associations and remaps word indexes automatically.',
    // 16
    'SIX VERSIFICATION PROFILES' + LineEnding + LineEnding +
    'Create or convert projects (Project > Convert to LXX, Catholic or Orthodox verses...) across: ' +
    'KJV, LXX (Rahlfs), LXX (Swete), LXX (Brenton Greek master: 53 books, 28,597 verses, 0 empty), ' +
    'Catholic (Douay-Rheims), and Orthodox (Apostoliki Diakonia).' + LineEnding + LineEnding +
    'IMPORT GUARD & EXPORTS' + LineEnding +
    '  - Brenton projects read USFM/USFX \v as Brenton''s printed labels (including lettered 35a, no \vp).' + LineEnding +
    '  - Importing a Brenton USFM/USFX file into a non-Brenton project shows a mismatch warning (default No).' + LineEnding +
    '  - Rahlfs-only verses land on their own rows; theWord/e-Sword exports map cleanly into KJV slots.',
    // 17
    'GITHUB PUBLISHING & SCOPED CODE COMMITS' + LineEnding + LineEnding +
    '  - Project > Publish to GitHub... uploads .nt/.ot/.ont, .usfm.zip, and .bbli release assets, ' +
    'syncs the About page from README.md, and pushes bundled Bibles to Timotheos.' + LineEnding +
    '  - Project > Commit Destination Text to GitHub... (toolbar button) commits Entire Bible as one single file, ' +
    'or Individual Books / Chapters / Verses as separate per-book files using the interactive Choose books... ' +
    'tree picker (Books -> Chapters -> Verses), alongside Current Book/Chapter/Verse and typed Custom References.' + LineEnding + LineEnding +
    'LIVE VERSE SYNC, STARTUP DIFF & CLOSE GUARD' + LineEnding +
    '  - Project > Auto-commit verse to GitHub on verse change commits only the newly saved verse line ' +
    'in a background queue when online (skips quietly offline without blocking navigation).' + LineEnding +
    '  - Startup diff check compares the active destination book against GitHub and recommends syncing ' +
    'all newer local book changes on the next commit when TBM is more recent.' + LineEnding +
    '  - Closing The Bible Maker with uncommitted GitHub changes prompts Yes (push), No (close), or Cancel ' +
    '(toggle via Project > Confirm GitHub push before closing or Publish to GitHub > Book Code Commit).',
    // 18
    'LOSSLESS USFM/USFX PARAGRAPHS & WORKFLOW' + LineEnding + LineEnding +
    '  - Round-trips \p (<CM><PF>, including chapter-opening paragraphs), \pi1..3 (<PI#><PF>), ' +
    'flush-left \mi (<PI1>), mid-verse \m resets (<CM><PF0> / <CM><PI0><PF>), and <TS1..3> headings.' + LineEnding +
    '  - Unlimited Edit Mode Undo/Redo (WYSIWYG and Raw): Undo/Redo buttons beside Save plus Ctrl+Z / Ctrl+Y ' +
    'continue working even after saving and reopening a verse.' + LineEnding +
    '  - View > Rearrange Bible panels (Edit Panel Mode toolbar button) keeps all 4 active Bible panels ' +
    'fully visible with a hand/grab pointer: dragging over another panel immediately swaps it into the ' +
    'vacated slot with a bounce animation, and saves the panel order and heights directly in each project file.' + LineEnding +
    '  - Every verse panel has a Raw Edit checkbox in its hover strip, press F9 to enable Edit Mode on the ' +
    'current Work Text panel (formerly labeled Destination), and View > Show chapter panel toggles the right-hand ' +
    'panel from its right edge; the Chapter Panel reflects all edits and word associations from the 4 verse panels in real time.' + LineEnding +
    '  - Help > User Guide (Shift+F1) supports smooth 70%-220% zooming (Ctrl+Wheel, Ctrl++/Ctrl+-/Ctrl+0, footer buttons).' + LineEnding +
    '  - Association Memory self-heals drifted deltas on Save, and batch replaces reload the active verse before saving.');

type
  TSimpleGuideMemo = class(TMemo)
  published
    property OnMouseWheel;
  end;

var
  GuideForm: TForm = nil;
  GuideList: TListBox;
  GuideText: TSimpleGuideMemo;

procedure ShowTopic(Index: Integer);
begin
  if (Index < 0) or (Index >= TOPIC_COUNT) then
    Exit;
  GuideText.Lines.Text := TOPIC_TEXTS[Index];
end;

type
  TGuideHandlers = class
    procedure TopicChanged(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    procedure GuideClosed(Sender: TObject; var CloseAction: TCloseAction);
    procedure GuideMouseWheel(Sender: TObject; Shift: TShiftState;
      WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure GuideKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  end;

var
  Handlers: TGuideHandlers = nil;

procedure TGuideHandlers.TopicChanged(Sender: TObject);
begin
  ShowTopic(GuideList.ItemIndex);
end;

procedure TGuideHandlers.CloseClick(Sender: TObject);
begin
  GuideForm.Close;
end;

procedure TGuideHandlers.GuideClosed(Sender: TObject; var CloseAction: TCloseAction);
begin
  CloseAction := caFree;
  GuideForm := nil;
end;

procedure TGuideHandlers.GuideMouseWheel(Sender: TObject; Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
var
  CurSize: Integer;
begin
  if (ssCtrl in Shift) and Assigned(GuideText) then
  begin
    CurSize := GuideText.Font.Size;
    if CurSize <= 0 then CurSize := 10;
    if WheelDelta > 0 then
      GuideText.Font.Size := Min(24, CurSize + 1)
    else if WheelDelta < 0 then
      GuideText.Font.Size := Max(7, CurSize - 1);
    Handled := True;
  end;
end;

procedure TGuideHandlers.GuideKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  CurSize: Integer;
begin
  if (ssCtrl in Shift) and Assigned(GuideText) then
  begin
    CurSize := GuideText.Font.Size;
    if CurSize <= 0 then CurSize := 10;
    if (Key = VK_ADD) or (Key = VK_OEM_PLUS) then
    begin
      GuideText.Font.Size := Min(24, CurSize + 1);
      Key := 0;
    end
    else if (Key = VK_SUBTRACT) or (Key = VK_OEM_MINUS) then
    begin
      GuideText.Font.Size := Max(7, CurSize - 1);
      Key := 0;
    end
    else if (Key = Ord('0')) or (Key = VK_NUMPAD0) then
    begin
      GuideText.Font.Size := 10;
      Key := 0;
    end;
  end;
end;

procedure ShowNewFeaturesGuide(AOwner: TComponent);
var
  Index: Integer;
  Buttons: TPanel;
  CloseButton: TButton;
  Splitter: TSplitter;
begin
  if Assigned(GuideForm) then
  begin
    GuideForm.Show;
    GuideForm.BringToFront;
    Exit;
  end;
  if Handlers = nil then
    Handlers := TGuideHandlers.Create;

  GuideForm := TForm.CreateNew(AOwner);
  GuideForm.Caption := SNewFeaturesGuideTitle;
  GuideForm.Position := poOwnerFormCenter;
  GuideForm.BorderIcons := [biSystemMenu, biMaximize];
  GuideForm.SetBounds(0, 0, UIScale(GuideForm, 900), UIScale(GuideForm, 560));
  GuideForm.OnClose := @Handlers.GuideClosed;

  Buttons := TPanel.Create(GuideForm);
  Buttons.Parent := GuideForm;
  Buttons.Align := alBottom;
  Buttons.Height := UIScale(GuideForm, 44);
  Buttons.BevelOuter := bvNone;

  CloseButton := TButton.Create(GuideForm);
  CloseButton.Parent := Buttons;
  CloseButton.Caption := SNewFeaturesGuideClose;
  CloseButton.Anchors := [akRight, akTop];
  CloseButton.SetBounds(Buttons.Width - UIScale(GuideForm, 100),
    UIScale(GuideForm, 8), UIScale(GuideForm, 88), UIScale(GuideForm, 28));
  CloseButton.OnClick := @Handlers.CloseClick;

  GuideList := TListBox.Create(GuideForm);
  GuideList.Parent := GuideForm;
  GuideList.Align := alLeft;
  GuideList.Width := UIScale(GuideForm, 290);
  GuideList.OnSelectionChange := nil;
  for Index := 0 to TOPIC_COUNT - 1 do
    GuideList.Items.Add(TOPIC_TITLES[Index]);

  Splitter := TSplitter.Create(GuideForm);
  Splitter.Parent := GuideForm;
  Splitter.Align := alLeft;
  Splitter.Left := GuideList.Width + 1;

  GuideText := TSimpleGuideMemo.Create(GuideForm);
  GuideText.Parent := GuideForm;
  GuideText.Align := alClient;
  GuideText.ReadOnly := True;
  GuideText.ScrollBars := ssVertical;
  GuideText.WordWrap := True;
  GuideText.BorderSpacing.Around := UIScale(GuideForm, 6);
  GuideText.Font.Size := GuideText.Font.Size + 1;

  ApplyDialogStyle(GuideForm);

  GuideList.ItemIndex := 0;
  GuideForm.KeyPreview := True;
  GuideForm.OnKeyDown := @Handlers.GuideKeyDown;
  GuideText.OnMouseWheel := @Handlers.GuideMouseWheel;
  GuideList.OnClick := @Handlers.TopicChanged;
  ShowTopic(0);
  GuideForm.Show;
end;

finalization
  Handlers.Free;

end.
