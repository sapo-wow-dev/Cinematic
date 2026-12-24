
## Reevaluation before run 4
- Broke: runs 1-2 assumed the census would see every hand-written frame and that two clues would agree; frames made later are invisible, the journal popup hid the shots, and asks were one code vote with nothing against.
- Unknown: do single-code asks resolve now that Screen votes on anchored frames? Which gaps stay Missed (never made)? Does the page look right without the popup and header overlap? Is the footer clipped?
- Covers: step rebuild answers the first two (SL/SLGAP lines), step page answers the last two (four shots). Never-made frames cannot be answered by this run; they need a lazy-frame clue next.

## Reevaluation before run 5
- Broke: run 4 showed the single-code asks stay asks; the census gives no state for them, so I couldn't tell not made, hidden or tiny.
- Unknown: are the 12 asks hidden-but-sized frames (the new size clue now votes) or not made at all? Is the footer no longer clipped at height 500? Does the Compare note stop overlapping?
- Covers: SLGAP lines now end with seen: shown/hidden WxH or no frame, so the rebuild step answers the first; the page shots answer the other two.

## Reevaluation before run 7
- Broke: run 6 showed the parent/sibling rule did nothing: hand support follows those frames by name rules (FadeFoundByName), not ADDON_FRAMES names, so Compare couldn't see it.
- Unknown: does asking the live follow list (ns.IsFaded, frame and up to 8 parents) clear the ~36 HealForever/HealKit Extras without hiding real ones (GlassSocialMover, lockBtn, FishFryCastTimerRing, EllesmereUI buttons)?
- Covers: the rebuild step's SL/SLGAP lines answer it fully.

## Reevaluation before run 8
- Broke: the "never made" frames were mostly names the Code clue never listed (made through a wrapper, a pcall or a hand-set global), not frames hidden by timing. Opening windows by slash command would not make them either.
- Unknown: with those names now in the Code data, do FishFryActionBar, GuidelimeOngoingWindow, GuidelimeArrow and ProcDocAuraContainer turn from Missed (unseen) into Asked or Same? Does a window word wrongly make the draft leave a frame hand support handles?
- Covers: the rebuild step's SL/SLGAP lines answer both. Polestar's guide and travel frames and HealForever's border are named only in bindings or built names: still unseen, expected.

## Reevaluation before run 9 (the recording run)
- Broke: the loop of one run per clue change. Nothing recorded the census, so no change could be tried offline.
- Unknown: does the replay of the code that wrote the log equal the game's own score (replay.py --check)? Does the page show "Needs a person" for EllesmereUI and "(n right)" on Compare? Do SLREC lines fit the log (about 300 per addon)?
- Covers: step rebuild writes SLREC; replay.py --check answers the first offline right after the run; the page shots answer the second.

## Reevaluation before run 10
- Broke: runs 2-8 asked one question each in the game; the replay (run 9 data) now settles clue rules offline. Run 9's replay equalled the game.
- Unknown: do the new Sure rules (piece, inside a game window, name prefix, Mover) hold in the game, on a second recording (replay.py --check on this log)? What does FreeGridBars (unsupported) now get as Sure, and does it look right to you? Does the page show "(n not seen yet)"?
- Covers: rebuild step: SL later= and SLREC (second recording), replay --check, --table; learn step: SLNEW for FreeGridBars; page shots: the counts line.

## Run 10 (q6095): 19 pass, 0 errors
- Replay equals the game on this second recording (11 of 11 scores). Table: Sure = 7 hand-handles, 1 hand-leaves (EllesmereUIPartyModeBindBtn, a suite; no hand decision, not a miss), 0 undecided.
- FreeGridBars: 0 sure, 3 ask (FGBEditBar, FGBMenu, FGBOverlay: code handle + size handle vs prefix leave), 3 leave. Page shows "(1 not seen yet)". Asks are the right ones to ask; likely windows.
- Scores unchanged (FishFry 50, Polestar 60, rest 0): the zeros are frames named in the code but not made on screen ("later"), not wrong calls.
- All 4 shots opened: pick, compare, result, ask screens clean, nothing clipped.

## Reevaluation before run 13
- Broke: a draft only reaches disk on a /reload, so write.py could not be checked after runs 11 and 12. Run 13's own /reload before Run all writes the run-12 draft; write.py is read offline before the run finishes.
- Unknown: does write.py FreeGridBars turn the saved draft (3 answered frames sure, 3 left alone) into a Support file in the house style? Does the writer step still pass with Try sparing the player's own frames?
- Covers: writer step (SLWRITE before/accepted lines), then write.py --stdout on the saved file.

## Run 11 (qe499) and 12 (q79e2): 24 pass each, 0 errors
- A person's answer now settles a frame (3 answered asks became sure). Try skips frames the player already has. Run 11 read "accepted=false" after Try, run 12 "true" with before=false.

## Reevaluation before run 14
- Broke: the writer path was never run; write.py read the wrong saved file (Cinematic.lua, not CinematicDev.lua) and wrote guessed row words as `follows`. Both fixed. Run 13: 0 errors.
- Unknown: does the written Support/FreeGridBars.lua load in game with no error, and does Rebuild (Support Lab compares our draft against it) now score FreeGridBars 3 Same?
- Covers: rebuild step lists FreeGridBars as supported (SL line, score), load errors in the queue's error line.

## Run 14 (q2a53) and 15 (q8c0a): 0 errors
- Support/FreeGridBars.lua loads with no error. Run 15 (FreeGridBars loaded): the lab re-asks all 3 frames (Asked, score 0): an answer is not remembered across Learn, so Rebuild can't give "Same" for a written file that came from answers.
- The 3 answers were given by the test, not judged: FGBOverlay is 1920x1200 hidden (a full-screen overlay), FGBMenu 468x306 (a menu), FGBEditBar 304x52 (an editor bar). They are probably windows. The written file is a test of the path, not good support.

## Reevaluation before run 16
- Broke: nothing in the clues; this run is the pick screen only (filters, search, Off addons, empty states). Offline: 24 new checks cover every mix of loaded / off / supported / new / no data.
- Unknown: does the new layout fit the 500-high panel (search, Where, chips, 10 rows, Rebuild all)? Do the empty states read well in the game? Does the real addon list (GetNumAddOns) give the right Off addons?
- Covers: page step shots: pick in test mode, nothing installed, none loaded, the off ones; the existing compare/result/ask shots.

## Run 16 (qe4ba): 22 pass, 0 errors; 7 shots opened
- Layout fits (search, Where, chips, 9 rows, Rebuild all); the three empty states read right; compare, result and ask unchanged.
- Found: "Add support 109" and "Needs a person 0" overflowed their pills (mode 100 wide, chips 104). Widened to 128 / 122 (Where 86). Run 17 checks the same shots.

## Run 17 (qd3fe): 22 pass, 0 errors; pick shots opened
- Widths fixed: "Add support 109", "Not rebuilt 3", "Needs a person 0" sit inside their pills. The four pick screens (list, nothing installed, none loaded, the off ones) read right.

## Run 18 (q6d77): 8 pass, 0 errors; 8 shots opened
- The new Addons part (Dev/AddonsPage.lua) opens, lists the real addons (11 loaded of 174), and opens a detail view for a working, a new and an off addon, a Conflicts tab (HealKit), a Links tab (Glass) and the Lab's Test tab.
- Found: the Frames tab's grid rows had no column headings (two empty boxes); "0 rows" under addons supported only by notes or links; tab buttons left a gap where a tab is missing; the right-hand controls stood 32 px past the rows' edge.

## Reevaluation before run 19
- Broke: nothing in the data; the four layout defects above are fixed (headings, "Supported" in place of "0 rows", tabs placed in order, edges aligned).
- Unknown: do the Frames rows read right with headings, and do the Always tick and the rule box change the same settings as the Loaded page? Does a suite and an unread addon page look right (this machine has neither loaded, so the step hands in a stand-in list)?
- Covers: manager step shots: list, working, new, off, conflicts, links, lab, plus the stand-in suite and unread pages.

## Run 19 (q71eb): 10 pass, 0 errors; 6 shots opened
- Headings, "1 row" for note-only addons, tabs in order and aligned edges all read right. The stand-in suite (ElvUI) and unread pages look right.
- Found: the Frames rows' cells are still empty (two blank boxes): the Loaded page's refresh pass paints a grid row's cells; here nothing does. Fix: row.grid:Refresh() after placing. Icons were added after this run started.
- Run 20 also carries the look: chips quiet unless picked, Where in one rounded bar, rounded tinted pills (list and page), the same quiet chips on the Support Lab pick screen. The user's shot of the Lab pick screen: "not as stylish as the mock".

## Run 20 (q6509): 10 pass, 0 errors; 7 shots opened
- Icons show on every tile (list and page); the Frames rows draw their dot, Always tick and rule button (the grid refresh fixed it); pills are rounded and tinted; Where is one rounded bar; the suite and unread pages and the Off list read right.
- Left: the Test tab's one sentence is removed (no sentences on the page). Not run again.

## Run 21 (q677e): 14 pass, 0 errors; 7 shots opened
- The Lab's screens run on the Addons page: a Rebuild ends on Compare, Back returns to the addon's page, a Learn ends on Result, Ask shows. The Support Lab menu entry is gone; none-installed and none-loaded lists read right.
- Left: Compare/Result/Ask still have the Lab's flat look (square rows), not the Addons page's rounded cards. The other shots (details, suite, unread) are the run-20 code, not reopened.

## Reevaluation before run 22
- Broke: nothing in the data; the Lab's Result, Compare and Proof screens changed look only (rounded cards, a name over a dim line, a tinted verdict pill at the right, Proof in a card; ROW_H 30 to 40).
- Unknown: do ten 40 px rows plus the Try / Add support buttons still fit in the 500 px part? Do the name, the "to" text and the pill overlap at the real width?
- Covers: the page step's shots: compare, result, ask, and a new proof shot.

## Run 22 (qb6e4): 4 pass, 0 errors; 5 shots opened
- Compare, Result and Proof read as rounded cards with a tinted pill each (Missed, Ask, Leave); six rows plus Try / Add support fit with no overlap. Ask is unchanged.
- Left: the summary line above the rows is still plain text; "Choose" / "Leave alone" repeats what the pill says.

## Before run 23: the Addons page ships and the old pages go
- Changed: the Addons page moved to UI/AddonsPage.lua (player TOC); Interface > Addons is one plain line (Advanced Frames, label Addons); Loaded, Find frames, Not running, Support files, Scan frames, Custom Support, Links and Conflicts have no line or card (tabOf it), opened from a "More" row under the list, "Find frames" on top, "< Addons" back on the parts of its own canvas; old names and "Addons" still open them.
- Unknown: does each hidden part open and draw (the same panels as before, built lazily)? Does "< Addons" show on them and bring the list back? Do the three pages of their own (Custom Support, Links, Conflicts) open with no way back but the left list? Does the More row sit clear of the list and of the empty-state lines?
- Covers: new `parts` step (verdicts + a shot of every part); the `manager` step's list shots now show the More row and the Find frames button.

## Run 23 (qe9b4): 26 pass, 0 errors; 15 shots opened
- Every old part opens by its name and draws: Find frames, Scan frames, Support files, All frames and Not running with "< Addons", Custom Support, Links and Conflicts as pages of their own. "< Addons" and the left list's one Addons line bring the list back. The More row sits clear of short lists and both empty states; Find frames is the one gold button.
- Left: Custom Support, Links and Conflicts have no back button, only the left list. The nine detail shots (details, suite, unread) are unchanged code, not reopened.

## Before run 24: the Addons page's buttons use the house soft button
- Changed: UI/AddonsPage.lua Button: 22 px, corner 5, grey edge, gold words, hover fill, picked = gold edge; Where bar corner 6; status labels corner 5; a zero chip dimmed. Menu Lab: 0 new findings.
- Unknown: do the corners draw crisp in game? Does the Where bar's 22 px segments sit centered in its 28 px box? Do hover and picked read?
- Covers: the `manager` and `parts` shots (list, More row, detail tabs).

## Run 24 (qc105): 26 pass, 0 errors; 22 shots opened
- The soft buttons draw crisp at corner 5: Find frames (gold), Lab, the Where bar (picked segment gold-edged, centered in its box), the chips (a zero one dimmed), the More row, the tabs and "< Addons". Short lists and both empty states still clear the More row.
- Left: hover (no mouse in the run) was not seen; the row status labels are still tinted boxes, not plain text.

## Reevaluation before run 25: the Addons page looked faded
- Broke: a user shot of the Off list: every off row drew at 55%, zero chips at 40%, grey text and the "Off" pill low in contrast, the search box showed as an empty bar (no edge, hint not seen). Run 24 shots missed it: it was judged on corners, not on weight.
- Changed: off rows full strength; zero chips 70%; inactive text and Off/Suite/No data labels lighter; search box gets the button fill and edge, a lighter hint.
- Unknown: does the "Search addons" hint show on the Off list? Do the off rows read as clickable next to the loaded ones?
- Covers: the `manager` shots (list on Off, All), with the search box and chips open on purpose this time.

## Run 25 (q4f18): 10 pass, 0 errors; 13 shots opened
- The Off list reads at full strength: white names, full-size icons, lighter "Off" labels. The Search addons box shows its hint, a grey edge and the button fill. Zero chips (Working 0, Needs a look 0, New 0) are readable at 70%. Suite and No data labels lighter; the rest of the page unchanged.
- Left: hover still not seen; status labels are still small tinted boxes.

## Reevaluation before run 26: the gold button looked harsh
- Broke: a user crop of Find frames: solid yellow fill with dark words, the only solid fill on the page, rough corners on the bright edge, muddy words.
- Changed: the primary button is the picked look (dark gold fill, full gold edge, gold words); hover a lighter dark gold. Find frames, Rebuild, Add frames, Load all use it.
- Unknown: does it still read as the one main action? Do the corners and words draw clean?
- Covers: the `manager` shots (home, FishFry Test tab, FreeGridBars empty detail).

## Run 26 (q207c): 12 pass, 0 errors; 16 shots opened (the home list shot did not save)
- The primary button is the picked look: dark gold fill, full gold edge, gold words (Find frames, Add frames, Rebuild). It reads as the main action without a solid fill. The grid rows now show Always, Combat, Target and Location dropdowns and the Edit pencil (FishFry, ElvUI); new verdict "the grid rows have every column: 9 of 9".
- Left: the primary now looks close to a picked chip; hover not seen; status labels still tinted boxes. The home list shot (193159) was missing on disk.

## Reevaluation before run 27: the style audit (grouped list, dots, card grid)
- Broke: a user shot (home with one addon, a FishFry detail) read as unfinished: four bands of controls over one row, loose "More" buttons, a status pill floating mid-height, a bare grid with a floating button. The mock: Tools/addons-style-mock.html.
- Changed: home is one grouped card (hairlines, a dot and a word), status chips only with two or more states, an "Off N" row, a Tools card of rows. Detail: dot and word under the name, the grid in a rounded card, "+ Add frames" its last row (dev copy), off rows no longer faded.
- Unknown: do the card edges and hairlines draw crisp? Does the grid fit its card? Do the Tools rows clear the list on short and empty lists?
- Covers: the `manager` shots (home loaded, off, empty, details) with new verdicts for chips, the Off row, Tools and the card.

## Run 27 (q9fe4): 18 pass, 0 errors; 14 shots opened
- Home: one grouped card, a dot and a word, chips only with two states (shown with Working 9 / New 2; gone on the Off list), the Tools card under (clear on the empty and none-loaded lists), the Off 1 row on the stand-in list. Detail: dot and word under the name, "+ Add frames" last in the card, tabs unchanged.
- Left: the grid's edit pencil sits past the card's right edge (FishFry, ElvUI); the card was 530 wide, the grid is wider.

## Reevaluation before run 28: the grid overflowed its card
- Broke: run 27 shots: the pencil column drew outside the rounded card.
- Changed: the card is as wide as the grid (label plus the grid's width); a verdict compares their right edges.
- Unknown: is the pencil inside the card now?
- Covers: the `manager` detail shots (FishFry, ElvUI).

## Run 28 (q801c): 19 pass, 0 errors; 14 shots opened
- The grid card is as wide as the grid: the edit pencil sits inside the rounded card on FishFry and ElvUI (card right edge 1013, grid 1007). New verdict passes. Home, Off list, empty states, details and tabs unchanged from run 27.
- Left: hover not seen (no mouse in the run).

## Reevaluation before run 29: Lab confusing, Find frames page off-style, nothing showed work
- Broke: a user's two shots (home with a gold Find frames and a Lab button; the Find frames page in the old square style) and words: "Lab is confusing, what does Rebuild do, Find frames does what?", "the page style doesn't match", "people need some animation or indicator for things happening".
- Changed: no buttons up the home; Find frames is the Tools card's first row, the Lab's two rows (Lab, Check all) are its last (dev copy). Find frames is a view of the Addons page: back button, search, Hover Find, Smart Find, one grouped card of what was found with Load, gold Load all. One pulsing dot and a line for what runs; a new row eases in with a gold wash; Load washes it green. Options.lua's part switch sends the old Find frames name here.
- Unknown: do the pulse and the washes show in a shot? Is the throwaway frame offered by the search? Does Load put it on the Loaded page's list? Do the Tools rows clear the Off row and the empty states?
- Covers: new step `find` (its row, Smart Find, Hover Find, the search, Load); `manager` Tools-row count; `parts` without Find frames.

## Run 29 (q03cc): 57 pass, 2 fail, 0 errors; 28 shots opened (3 offsets not on disk: details of FreeGridBars, !BugGrabber, and the Loaded part)
- Find frames is a view of the page: back button, search, Hover Find, Smart Find, a grouped card with a dot, the frame, its addon and row, and Load or Loaded; gold "Load all 5" is the only gold. The line under the controls pulses while Smart Find runs ("Smart Find · 17s left · 8 found") and Hover Find ("Hover Find · 0 picked"); the buttons read Stop 17s and Stop, lit. Home has no buttons up top; Tools has Find frames first (short and empty lists clear it).
- Failed 1: "Check all ends": its "Done" word was cleared by the redraw that ends it.
- Failed 2: the search did not offer the throwaway frame (Cinematic's own frame is not addable): "Nothing found" showed, the card and its row drew right.
- Seen in the Smart Find shot: every row washed gold at once. Cause: Options.lua's Layout hides and shows the part on each redraw, so the view's OnHide/OnShow wiped the "already seen" list each time.

## Reevaluation before run 30: the wash flapped, Done cleared, the search needs a real frame
- Broke: the three above.
- Changed: "seen" and the Hover Find hook are set when the view is entered (AP.EnterFind), not on show/hide; Done stays; the search test takes a real addable frame of another addon, notes it, and runs Load with Cinematic's Adopt stubbed, then puts the list back; a new verdict: a redraw washes no row already there.
- Unknown: does the wash show only on a new row? Does the search offer a real frame?
- Covers: `manager` and `find`.

## Run 30: 50 pass, 0 fail, errors +0 (manager and find steps)
- Fixed and seen: no gold wash on a redraw (verdict, and the Smart Find shot shows plain rows); Check all ends on "Done"; the search offers a real frame (AceAddon30Frame, Glass) and Load turns its row to Loaded.
- Shots opened: 205741, 205810, 205807, 205724, 205735, 205801, 205804. 205808 ("a frame arrives") was not saved, so the gold wash is checked by verdict only.
- Open: the Check all shots (205724, 205735) show only the top of the home, the Tools card is below the fold; after Load, the matches card reads "Nothing found" while the typed frame sits on the list as Loaded.

## Reevaluation before run 31: Nothing found beside a frame already listed; Check all shots miss the Tools card
- Broke: after Load the matches card said "Nothing found" while the typed frame was on the list; the Check all shots showed only the list top.
- Changed: no "Nothing found" when the typed name is on the list (new verdict); the two Check all shots scroll the page to the Tools card first.
- Unknown: does the pulse and "Done" show on screen?
- Covers: both questions, in the find step: its new verdict answers Nothing found, and the two scrolled Check all shots answer the pulse and Done.

## Run 31 (q7426): 65 pass, 0 fail, errors +0; shots 211506, 211520, 211553, 211555 opened
- Seen: Check all shows "3 of 9" with the Tools card in view, then a green dot and "Done". After Load the matches card is gone, the row says Loaded, "Load all" drops 6 to 5.
- Open: the Find frames view opens at the home's scroll offset ("< Addons" cut at the top in 211553/211555), so a player who scrolled to Tools lands mid-page. The gold wash on an arriving row is too brief for a still (211553 shows a plain row); verdict only.

## Reevaluation before run 32: the Find frames view opens at the home's scroll offset
- Broke: a view change kept the old scroll, so Find frames from the Tools card opened cut off at the top.
- Changed: panel.Refresh scrolls the page's scroll frame to 0 when the view changes; the find step scrolls the home to the Tools card before the click and has a verdict that the view opens at scroll 0.
- Unknown: does the page's own relayout put the old offset back after the reset?
- Covers: the unknown, in the find step: its new verdict reads the scroll after the click, and the Find frames shots show the top.

## Run 32 (q2795): did not run: setup not met
- All 11 addons "enabled and saved, still not loaded after the reload"; the log shows only CinematicDev loaded. No step ran, so the scroll question is still open.

## Reevaluation before run 33: run 32 stopped at setup
- Broke: setup, not the page; the addons the test enables were not loaded after its reload.
- Changed: nothing in the code or the test; the same run again.
- Unknown: does the setup hold this time, and does Find frames open at the top after a click from a scrolled home?
- Covers: both, in the same three steps; the scroll verdict in find answers the second.

## Run 33 (q1186): 66 pass, 0 fail, errors +0; shots 213533, 213537, 213604 opened
- Setup held this time. Find frames opens at scroll 0 from a home scrolled to the Tools card: "< Addons" and the title show in full. A picked frame arrives on the list with Load and no Nothing found above it.
- Still only by verdict: the gold wash (too brief for a still), the pulse as motion, hover.

## Reevaluation before run 34: simpler home, Conflicts and Links as sections
- Broke: nothing seen; the user found the Tools card too much, the Off row redundant, and wanted conflicts inside the addon's page.
- Changed: no Off row; Find frames is a button on the title line; the older parts are a dev-only "Dev tools" card; the detail page stacks Frames, Conflicts, Links and Test as sections (no tabs, Conflicts read-only for an off addon). Tests: the parts, manager and find steps check these.
- Unknown: does the title-line button sit clear of the search and switch? Does a stacked page with Conflicts fit and read well in game?
- Covers: both questions, in the manager and find steps: the home shots show the button, the conflicts shot shows the sections.

## Run 34 (q0927): 68 pass, 0 fail, errors +0; shots 215739 to 215902 opened
- Seen: home with no Off row and no Tools card, "Find frames" soft button on the title line clear of the search and switch; Dev tools card (7 rows, Lab On, Check all Done) at the foot; FlareUI page with Frames then Conflicts (Theirs / Ours rows); Glass with Frames then Links; FishFry with Frames then Test.
- Not seen on screen: Conflicts read-only for an off addon (no off addon in the test has one); offline check only.

## Reevaluation before run 35: suites with their modules nested
- Broke: nothing seen; the user found EllesmereUI's 22 modules listed as 22 addons.
- Changed: a module (needs a suite, named after it) is nested under its suite: one folded row with Open and a plus, modules indented under it; the suite's page has a card for each module; a module's back button names its suite. Tests: the manager step checks the stand-in suite folded, unfolded, its page, a module's page and back, and shoots the real EllesmereUI.
- Unknown: does the real EllesmereUI list fold, unfold and read well in game, with its icons? Does the module card grid fit three across with long names?
- Covers: both questions, in the manager step: the real folded and unfolded shots, and the suite page shot with the cards.

## Run 35 (qb7e3): 75 pass, 0 fail, errors +0; shots 221736, 221742, 221809, 221817 opened
- Seen: EllesmereUI is one row ("Suite - 21 modules") that unfolds to its modules, indented with a rail; the stand-in ElvUI folds and unfolds; the suite page shows module cards three across, short names, "Options" reads Off.
- Open: EllesmereUI's own "Incompatible Addon Detected" popup (Glass with its Chat) covers the middle of every shot, so Open and the page's centre were never seen; module rows show the full folder name, not the short one the cards use.

## Reevaluation before run 36: a foreign popup over every shot; long module names on the list
- Broke: EllesmereUI's modal popup hid the list rows' right side and the cards; the list's module rows repeated "EllesmereUI" on every line.
- Changed: the manager step presses that popup's Okay before its first shot; module rows drop the suite's name (as the cards do).
- Unknown: with the popup gone, do the Open button, the minus and the module rows read well? Do module names fit?
- Covers: all three, in the manager step: the same shots, now clear.

## Run 36 (q48cc): stopped, 37 pass, 1 fail
- A Lua error in my new verdict: the stand-in suite makes 3 cards and I read a 4th that was never made (run 35 had a real suite's 21 cards from the step before).

## Reevaluation before run 37: a card that was never made
- Broke: the suite-page verdict indexed cards[4] when only three exist.
- Changed: the verdict treats a missing 4th card as not shown.
- Unknown: with the popup gone, do the Open button, the fold icon and the short module names read well?
- Covers: the unknown, in the manager step's suite shots, which the stop never reached.

## Run 37 (qba59): 73 pass, 0 fail, errors +0; shots 222851, 222853, 222855, 222857 opened
- Seen (stand-in ElvUI): one folded row with the Open button and the minus; unfolded, the modules sit indented under it with short names (Bags, Chat); the suite page has three module cards (Old reads Off) and the Frames grid under them; a module's page has "< ElvUI" on its back button.
- Not seen: the real EllesmereUI (not loaded in this run; run 35 had it but the popup hid it, so its short names are untested on screen). Module names too long for a card are untested.

## Reevaluation before run 38: suites found by their shape
- Broke: the user's list showed ControllerForever's 14 folders flat; the suite names were a hand-kept list of four.
- Changed: a folder is a suite when 2 or more installed folders depend on it and are named after it (a known name needs 1); a suite is never a module. A scan of the AddOns folder groups ControllerForever 14, DaylightUI 14, EllesmereUI 22, EnhanceQoL 19, ForeverAuras 4, Polestar 18, ElvUI 1.
- Unknown: does the real Installed read the dependencies in game and group them, and which suite does the manager step pick for its real-suite shots?
- Covers: both, in the manager step: its real-suite shots show whichever suite it finds first, folded, unfolded and its page.

## Run 38 (qa86a): 74 pass, 0 fail, errors +0; shots 225615, 225617 opened
- Seen: the real list found Polestar by its shape (18 modules, one row with Open and the minus, "0 working" under it); its page shows module cards with names like "_Codex", "_deDE", all Off, then the Frames grid.
- Changed after it (offline only): module names drop the underscore (Codex); the suite's line counts modules loaded ("1 loaded"), not working.

## Reevaluation before run 39: Scan its frames on an addon with no support
- Broke: nothing seen; the user opened QuickFoodBar (no data) and the page only said "Not read yet".
- Changed: such an addon's page has Scan its frames at the top right (gold; Stop while it watches; Scan again), what a scan finds with Add and Add all, and what was added as the same grid as a supported addon's, Working, "added by you". Offline checks cover the found list, the state and the skipped count. The manager step uses a stand-in addon with three test frames and checks the button, Add, Add all and taking them off again.
- Unknown: does the page lay out and read well in game: the button, the Watching line, the Found rows with Add, the Add all button, then the grid of added frames? Does the grid row work for an added frame?
- Covers: all of it, in the manager step: shots scan found, scan watching, scan one added, scan all added.

## Run 39 (qaa5f): 80 pass, 3 fail, errors +0; shots 232418, 232420, 232422 opened
- Seen: the page lays out as mocked: gold-free soft Scan again at the top right, three found rows with Add, a gold Add all 3 under them; Stop and a "Watching" line while it runs.
- Failed: Add, Add all shown, Add all adds the rest. The real Smart Find the step pressed dropped my three test frames from the found list (frames that draw nothing and were not found by name are let go), so nothing was left to add: the page then read "Found nothing". A test artifact, not the page.
- Seen wrong: the pulse dot beside "Watching" was missing (Busy:Run left the dot hidden after Rest("")).

## Reevaluation before run 40: test frames dropped by the scan; no pulse dot
- Broke: the step's frames vanished once the scan ran; the Watching line had no pulse.
- Changed: the test notes its frames as found by name (a real scan keeps those); Busy:Run shows its dot.
- Unknown: do Add and Add all then work on the page, and what do the one-added and all-added shots look like (the grid row for an added frame)?
- Covers: both, in the manager step: the same Add, Add all verdicts and the two added shots.

## Run 40 (q9367): 82 pass, 0 fail, errors +0; shots 233117, 233119, 233122, 233124 opened
- Seen: Watching line with its pulse dot and "3 found"; Add moves one row into the grid (ScanA, Working, "1 row · added by you") and leaves "Found" with Add all 2; Add all leaves a grid of 3 and no Found list.
- Not there: a remove for an added row (only the pencil edit at the right of each row).

## Reevaluation before run 41: Remove on an added row
- Broke: nothing; an added row had no way off.
- Changed: each added row gets a soft Remove at its right (FrameMapRemove); the test removes one of three.
- Unknown: how Remove sits at the right of the grid row, and whether the page redraws to two rows.
- Covers: the manager step's two new verdicts and the "scan one removed" shot.

## Run 41 (q739e): 84 pass, 0 fail, errors +0; shots 234029 (missing file), 234032 opened
- Seen: Remove took ScanA off (2 rows, ScanA back under Found). Remove sat past the panel's right edge, clipped: the grid fills the width.

## Reevaluation before run 42: Remove clipped at the right
- Broke: Remove at the grid's right end was cut off by the panel.
- Changed: Remove sits at the end of the name column; the name is shorter by its width.
- Unknown: does it fit between the name and the dot, and does a long name clip cleanly?
- Covers: the same two verdicts and the "scan one removed" and "scan all added" shots.

## Run 42 (qb976): 85 pass, 0 fail, errors +0; shots 234549, 234551 opened
- Seen: Remove sits inside the panel at the end of the name column; the word touches the button's right edge (54 wide too tight). Removed ScanA returns under Found.

## Reevaluation before run 43: Remove button a little tight
- Broke: "Remove" fills its 54px button edge to edge.
- Changed: 64px wide, 72px in from the name column's end.
- Unknown: does the text now have room, and does the name still show?
- Covers: the same two shots.

## Run 43 (q4ae5): 85 pass, 0 fail, errors +0; shots 235439, 235441 opened
- Seen: Remove has room for its word, inside the panel at the end of the name column; three rows then two after a Remove, the removed frame back under Found.

## Reevaluation before run 44: an X, a small Add all, and hover on the added and found rows
- Broke: nothing; the user asked for the X at the row's end, Add all above the Add column, and the hover reveal on these rows.
- Changed: Remove is a 22px X right of the pencil; Add all is a small gold button on the Found heading over the Add column; found and added rows register with RowPeek (outline, and the added frame kept up) and light under the mouse (a hover callback added to RowPeek).
- Unknown: whether the X fits inside the panel at the real scale, whether Add all lines up over Add, how a long found name sits with the row; the real mouse path is not testable (the entry is set by hand).
- Covers: the manager step's new verdicts (found row lights and outlines; added row lights and keeps up; Add all above Add) and the added / removed shots.

## Run 44 (qdeea): 90 pass, 0 fail, errors +0; shots 000543, 000548, 000550, 000552 opened
- Seen: Add all is a small gold button on the Found line, over the Add column; the X sits right of the pencil, inside the panel; the grid, Found list and removed row read well. The hover (set by hand) lit and outlined as asserted; not seen on screen (the poll clears it).

## Reevaluation before run 45: the dev tools card moves to the Dev hub's Addon Support Tools page
- Broke: nothing; the user asked for the card off the Addons home and onto a Dev page.
- Changed: the card is AP.BuildTools, shown on a new Dev page (Dev/AddonToolsPage.lua, Options.lua's Dev hub); the home has no card; a part opened from the page has "< Dev tools" and goes back to it (AP.partFrom). New step "tools" holds the card's old verdicts (7 rows, Lab On, Check all) plus the part's back button; the manager and find steps lose theirs.
- Unknown: does the page build and show its 7 rows; does "< Dev tools" show and come back; how the page looks.
- Covers: the manager step's "no card on the home" verdict, the find step's Find frames button, and the new tools step with 3 shots and the part shot.

## Run 45 (q08a6): 92 pass, 1 fail, errors +0; shots 002303, 002306 opened (the rest read by verdict, opened below)
- Seen: the Dev hub's Addon Support Tools page builds with 7 rows (six parts and Lab Off); a part opened from it reads "< Dev tools". The back click did not return: ns.ShowHubPage only switches this hub's tabs, the tools page is the Dev hub's.

## Reevaluation before run 46: back to the Dev page
- Broke: "< Dev tools is back on this page" (ShowHubPage cannot reach a Dev hub page).
- Changed: the back button uses ns.OpenOptions(page) when a part came from the tools page.
- Unknown: does it land on the page, with the rows.
- Covers: the same verdict and the "addon support tools, Lab on / Check all" shots.

## Run 46 (q0a04): 93 pass, 0 fail, errors +0; shots 003043, 003045, 003048, 003050, 003106 (003048, 003050, 003106 opened)
- Seen: the Addon Support Tools page under Dev: six parts, Lab On, Check all counting "2 of 9" with its pulse dot and ending on Done; < Dev tools returns to it.

## Reevaluation before run 47: the added rows' alternating bands
- Broke: the user saw every row of the added grid in the same shade (band number fixed at 1).
- Changed: the Addons page sets each grid row's band to its place (SetBand); GridRows exposes the shade as grid.bandTexture.
- Unknown: whether the shades alternate on screen at the real scale.
- Also changed (user: leaving the page kept the scan on): each scan tick ends the scan when the view is not this addon's page or the settings are down.
- Covers: the manager step's new verdicts "added rows alternate light and dark" (alpha of rows 1, 2, 3) and "going Home ends a running scan", and the "all added" shot.

## Run 47 (qf356): 94 pass, 1 fail, errors +0
- Seen: the fail was the test's read ("added rows alternate", 1, 1, 1): GetVertexColor gives 1 for a colour texture. Not the fix.

## Reevaluation before run 48: read the band shade from SetBand, and the scan ends on leaving
- Broke: "added rows alternate light and dark (1, 1, 1)", the test's read of the texture.
- Changed: SetBand stores grid.bandAlpha, the test reads it; a scan tick ends the scan when the page is not the addon's (new verdict "going Home ends a running scan").
- Unknown: whether the shades differ on screen; whether the scan ends within 1.6 s of Home.
- Covers: those two verdicts and the all-added shot.
- Added before run 48 ran (it was still waiting, so it covers this too): found rows get an X, a soft Clear sits beside Add all, "Show N cleared" brings them back (dismissed stays on file, so a scan does not list them again). Verdicts: X and Clear placement, X puts one away, Clear puts the rest, a scan does not relist, Show cleared restores; shots "found with X and Clear" and "cleared". Unknown: how the X sits beside Add at the real scale.

## Run 48 (qf20b): 101 pass, 0 fail, errors +0; shots 105437, 105439, 105441 opened
- Seen: found rows have Add then an X at the end; Clear and Add all sit on the Found line over the Add column; "Nothing waiting" with "Show 3 cleared" after Clear; the alternating shades read 0.05, 0.02, 0.05; going Home ends a running scan.

## Reevaluation before run 55: a suite is one addon
- Broke: nothing. The Addons page changed: a suite is one row on the home list (no fold, no module rows), its page now reads Conflicts, Links, Frames (all modules, under module headings), Modules last.
- Changed: UI/AddonsPage.lua (List, home rows, detail order, gathering across modules); the manager step's suite verdicts (one row, a click opens the page, cards at the bottom).
- Unknown: does the detail page draw without errors and without overlap with a real suite (Conflicts and Links with module tags, grouped frame rows, cards under them), and does a module's page keep "< Suite" on back.
- Covers: the manager step only; shots of the home row, the stand-in suite page, a module page, and the real suite page.

## Run 55 (q37ad): 47 pass, 0 fail, errors +0
- A suite is one home row; its click opens its page; the stand-in suite page (frames, then "Modules · 3" cards last), a module page ("< ElvUI") and the real Polestar page (10 rows, Modules · 18 at the bottom) all drew with no overlap. Shots 132258, 132300, 132302, 132304, 132306 opened.
- Not covered: Conflicts and Links with module tags, and module headings in the frames grid (no suite here has module rows, conflicts or links). Offline only.

## Reevaluation before run 56: conflicts fold, the picker, frame row hover
- Broke: nothing. Player report: the choice buttons did not fit long addon names, long Conflicts lists run on, the buttons' look, and frame rows did not light or reveal their frame.
- Changed: UI/AddonsPage.lua (a choice sizes to its words on a rounded track; Conflicts and Links fold to 3 with a footer; the ones still to pick sort first; frame rows get a hit area with a wash and a peek of their frames from ns.managed); manager step verdicts (fold, order, fit, unfold, fold back, hover refs and wash); offline: AP.ConflictOrder.
- Unknown: how the track and chips look at real scale; whether the label column leaves room; whether Show more / Show fewer redraw cleanly.
- Covers: the manager step only; shots "conflicts folded" and "conflicts open". Not covered: a real mouse hover outline on a live frame (verdicts read the peek refs and the wash by calling them), real Conflicts/Links with module tags.

## Run 56 (q4fe3): 55 pass, 1 fail, errors +0
- Fail was the test's own read: with DaylightUI loaded, the "conflicts" detail pick is a suite, and a suite shows no Frames heading line by design. Verdict now expects that (not re-run yet).
- Seen (shots 134027, 134029, 133943, 133945, 134034, 134032 opened): 6 conflicts fold to 3 with "Show 3 more · 1 still to pick", unfold to rows with the gold-chip picks and "Show fewer"; the real DaylightUI page reads "Conflicts · 16 · 15 to pick", "Links · 1" with the DaylightUI / Game's picker fitting its words. A game popup (Cinematic's "Other addons" chat prompt, DaylightUI vs Glass) sits over the top of every shot and hides the first rows; it is not the page.
- Not covered: a real mouse hover outline on a live frame (the verdicts call the peek's refs and wash), long link names (none here), the popup hiding the rows in shots.

## Run 57 (qec6f): the re-run of run 56 (q42cf was cut off by a /reload)
- The no-tabs verdict now expects no Frames heading for a suite; result in the line above this was read from the log (see the run's DONE line).

## Reevaluation before run 58: pills in the Conflicts and Links rows
- Broke: nothing. Player report: the grey row backgrounds were hard to see; asked for better controls, chose pills (mock Tools/addons-controls-mock.html) with the Tint page's colours.
- Changed: UI/AddonsPage.lua (a pill per choice, dark with a grey edge, the pick dark gold with a gold edge, amber edge while unpicked; the track is an unseen span; Conflicts and Links cards take the Tint fill and edge). The test verdicts are unchanged (they read the span's width).
- Unknown: how the pills and the darker cards read at real scale on the game scene; whether the wider gaps still leave room for the label column and DaylightUI / Game's.
- Covers: the manager step's fold, fit and unfold verdicts and the shots "conflicts folded" and "conflicts open", plus the real DaylightUI page. Not covered: a real mouse hover outline on a live frame.

## Run 58 (q920f): 55 pass, 0 fail, errors +0
- Seen (shots 141255, 141257, 141233, 141238 opened): Conflicts and Links rows are dark cards with a grey edge; each choice a pill; the picks in "conflicts open" are dark gold with a gold edge; rows still to pick have amber words; the label column keeps room; "Show 3 more · 1 still to pick" and "Show fewer" redraw cleanly.
- Not covered: a real mouse hover outline on a live frame; DaylightUI's real page (not in this run's shots); the other shots of the run were not opened.

## Reevaluation before run 59: one Scan button
- Broke: nothing. Player report: the scan button did not show it was running (no timer), read Find frames or Scan its frames depending on the page, and found few frames. Mock: Tools/addons-scan-v2-mock.html.
- Changed: UI/AddonsPage.lua (one Scan button on the home and an addon's page: seconds left with Stop, Scan again; a status line before, during and after; a thin bar; a closed "Seen by name only" fold; Find by name beside Scan on the home; "N found" on home rows after a scan); FrameGuess.lua (watch is 15 s, a fight holds the clock, a frame listed by name moves to the list once it is seen on screen at any depth); the manager step's scan verdicts; offline: by-name-only frames apart from the list.
- Unknown: how the line, bar and button read at real scale; whether a real scan of an unsupported addon (open its windows) lists frames and puts the never-seen ones in the fold; whether the seconds count down and a fight pauses them.
- Covers: the manager step's scan and find steps, shots "addons page scan found", "addons page scan watching", "addons home, Find frames button". Not covered: a real fight pausing the clock, the home scan across every addon.

## Run 59 (qb583): 59 pass, 0 fail, errors +0
- Seen (shots 143230, 143257, 143259, 143301 opened): the home title line reads "Find by name" and a gold "Scan"; an unread addon's page has one gold Scan with the line "Scan reads its frames, then watches 15 seconds while you open its windows."; after a scan "Scan again" and the three seen frames; while it watches "13s · Stop" gold, the green line "Watching · open its windows, target, fight · 3 frames" and a thin gold bar; the countdown ran 12 -> 11; Stop gave "Done · 3 frames found"; the by-name-only frame stayed out of the list (3/1) with its closed fold link.
- Not covered: a fight pausing the clock, the fold open in a shot, the home scan across every addon, a real scan of an unsupported addon. The other 24 shots (unchanged pages) were not opened.
