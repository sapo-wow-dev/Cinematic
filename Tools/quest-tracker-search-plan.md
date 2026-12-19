# Quest tracker follows the Quest Log search (plan, 2026-12-17)

Asked by the user 2026-12-16. Decided 2026-12-17: the tracker follows the Quest
Log's own "Search Quest Log" box (QuestScrollFrame.SearchBox on the Map & Quest
Log page; it scrolls there already). No box of our own.

## What the player sees
Type in Search Quest Log: the game tracker lists only the watched quests that
match (name or objective text), the rest fade out and the gaps close. Clear the
box: everything is back. Off by default: one switch on the Quest tracker page
(the user picks where; offer next to "Show just that quest").

## Scrolling
Not built. A filtered list fits the tracker (Forever draws ~16 of 20, can't be
made taller, tainted when tried: memory quest-focus-full-tracker). Blizzard's
blocks aren't moved or resized. If 16+ still match, the stand-in
(UI/QuestStandIn.lua) draws the missing ones as it does now. A wheel scroll of
our own copies is a later step, only if the user still wants it after this.

## How (reuses what is there)
- Quest focus already holds quests at alpha 0 and closes the gaps
  (Frames.lua ns.QuestFocusTick, ApplyFocus, focus.quests, questGaps). The
  search just fills focus.quests with the matching questIDs and counts as a
  reason to keep the tracker up while the box has text.
- Reading the box: hook the box's OnTextChanged (HookScript, never replace);
  read GetText() a frame later (rule forever.editbox.settext-ontextchanged-next-frame).
  Blizzard's QuestSearcher is file-local, so the match is ours: lowercase plain
  find on the quest's title and objective texts.
- Match text cached per questID, rebuilt on QUEST_LOG_UPDATE / QUEST_WATCH_LIST_CHANGED
  (events QuestStandIn already listens to), never per keystroke through
  C_QuestLog.GetInfo.
- Files: Frames.lua (focus.quests fill, one new reason), Core.lua (ns.DEFAULTS
  switch, default off), Options.lua row, a small new file for the hook and the
  match (UI/QuestSearch.lua, after Frames), .toc lines (Cinematic and
  CinematicDev). No migration: new key, off, so existing players are unchanged.
- Clients: Forever and retail (ObjectiveTrackerFrame + QuestScrollFrame). Classic
  Era: control hidden (no tracker blocks, no such box). Other trackers (Questie,
  FlareUI, DaylightUI, EllesmereUI, OneMoreQuest) already hook QUEST_FOCUS_TRACKERS;
  they get the same quest set for free, otherwise they're left alone.

## Performance
- Event driven: runs per text change (a few a second while typing, one frame
  later) and per quest log event. Nothing per frame; the existing focus walk is
  the only cost, and it is skipped when settled.
- Garbage: one reused table for the matches, one cache table per quest (rebuilt
  on log events only, strings kept), no closures per keystroke.
- Measure: Tools/perf with 40 quests, typing 10 characters.

## Not known (to settle with ONE probe run, before building)
1. Is the game tracker shown and drawn while the Map & Quest Log is open (a
   maximized map covers it; the windowed map may not)? If it is covered, the
   user sees the result only after closing the map. Then the switch should also
   say so, or the filter should stay up after the box loses focus.
2. Does the box keep its text after the map closes (QuestMapFrame.lua:631 clears
   it on hide)? The filter must end when it clears.
3. Whether holding other quests at alpha 0 during a search taints anything
   (focus does it today without; expected same).

## Probe and test
- Extend Dev/QuestFocusTest.lua (kit, ns.TestKit.Define, gamepad flag set): open
  the map, SetText a word on the box (shown, so OnTextChanged runs), wait 2
  frames, read which blocks sit at alpha 0, clear, close the map, read again,
  shot of the tracker. No real action from the user.
- Offline: a match check (name, objective, case, accents, empty text = all) in
  Tools/offline, plus the cut matrix pins if focus.quests behavior changes.

## Size
Medium (a session). Where the switch goes: ask the user.

## Part 2: a search box in the tracker's header (planned 2026-12-19, not built)
The user wants the box in the "All Objectives" bar; this replaces "No box of our
own" above. Mocked in chat. A (recommended): a magnifier left of the minimize
button, clicked it opens a box over the title; Escape or the X empties and
closes it. B: a box always there in place of the title. A row under the header
is out: it would mean moving Blizzard's blocks.

- Our own EditBox, child of ObjectiveTrackerFrame.Header (so it fades with the
  tracker); nothing written to Blizzard's frames or tables. Mouse off while the
  tracker is faded.
- UI/QuestSearch.lua: Apply reads our box when it has text, else the Quest Log's.
  Match and ns.QuestSearchSet as they are. Focus holds the tracker up even with
  nothing typed. Collapsing the tracker empties and closes the box.
- Enter keeps the filter and gives the keys back; Escape ends the search.
- New switch questSearchBox, off by default, Quest tracker page. Forever and
  retail. Text is not saved.
- Gamepad: no way to type in this first version.
- Performance: made once, runs per text change, no OnUpdate.
- To settle in one probe run: clicks and typing on a child of the header with no
  blocked action (in and out of a fight); the box's fit on the themed header
  (Style/QuestTrackerStyle.lua); how it behaves as CineMode fades the tracker.
- Test: extend Dev/QuestFocusTest.lua's search step; offline questsearch.lua for
  which box wins and Escape.

## Part 3: why the filtering fails, and the plan (2026-12-19; C chosen and built, in test)
From run q1690 (both games), its screenshots and the code.

### Proven
1. The fade on the others advances one 0.25 s step per frame pass, then waits.
   Logged alphas 0.84 / 0.67 / 0.50 / 0.33 / 0.17 are 1 to 5 steps of the
   1.5 s fade. Core.lua: the pass idles up to framesPass.SAFE = 5 s whatever
   ns.questFocusFading says, and idleTick.MAX_STEP caps the step. The Quest
   Log test passed because the tracker was faded then, so the others snapped.
2. Until faded, the moved match is drawn over the section header and the
   first quest (retail shots 084328, 084332, 084336).
3. A match moved up is a picture (MakeQuestGaps): the click and tooltip there
   go to whatever the game has underneath, unseen. Code, not yet tried in game.

### Not known
Matches in a collapsed section; matches past the tracker's room when no other
match is drawn; achievements and bonus objectives during a search (the code
fades them); item buttons; fights.

### Options
- A: keep fading, make it instant, no moving up. Clickable; gaps stay, and a
  match can be below the fold.
- B: unwatch the quests that don't match. Real game layout, but it edits the
  player's watch list and must put it back. Not recommended.
- C (recommended): while searching, hide the game's quest blocks and list the
  matches ourselves under the box, clickable rows that open the quest. Every
  watched match shows, whatever area, room or collapse. No item buttons or
  progress bars in the list. Our panel takes the mouse over the whole hidden
  tracker.

### Build order for C
1. One probe run: what a row's click may call with no blocked action (in and
   out of a fight), and whether our panel keeps the mouse off the hidden
   blocks and item buttons.
2. Build for both boxes (the header's and the Quest Log's).
3. Test: both games; a match in each area, collapsed, past the tracker's room,
   none; click a row; real typing; verdicts read after 0.5 s; no screenshot
   inside a wait (q1690's last FAIL was that, the test's own bug).
