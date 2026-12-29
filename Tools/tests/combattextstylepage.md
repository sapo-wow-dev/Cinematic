# Combat Text and Text on You, two pages (tabs until 2026-12-28): test ledger
Goal: the two pages draw right with real letters, models and plates, every control works and undoes, the stage plays, existing players see the same as before.
Code: Style/TextPageKit.lua, Style/CombatTextMenu.lua, Style/SelfTextMenu.lua, Style/CombatTextTexts.lua, Style/CombatTextStyle.lua, Style/SelfTextStyle.lua, Style/RowKit.lua, Migrations.lua (combatTextPagesV1), Profiles/Share.lua. Mock: Tools/combat-text-one-page-mock.src.html

## Known offline
- combattextpage.lua (views, use, cost, kit; both clients): every view fits in English, long words, German, French, Russian, Chinese; about 950 changes on Combat Text and 160 on Text on You each save a setting and Undo puts it back; a choice pointed at saves nothing.
- combattextpagesmatrix.lua: 1536 mixes of the old switches each client, old code against new, 0 changed. combattextpageskeep.lua: profiles, reset points, backups, deleted profiles, older shared codes.
- The lab's picture leaves the fight's numbers out (their strata), though they're in its data, in place.

## Open questions
- Q1 Does every view fit with the game's real letters?
- Q2 Do the numbers sit over the plates, inside the stage, above its background?
- Q3 Do your figure and the mob load, and is display 384 a gnoll? Else which of the eight in the picture?
- Q4 Does every control work and undo in the game?
- Q5 Text on You: do the texts fit the low stage in each look and place, in front of you?
- Q6 What does it cost (a view, one setting, a frame of the stage)?

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (Forever) | 2026-12-25 14:19 | `/cine debug combattextstylepage` (q0963) | Q1: 80 views fit but "Not seen yet" on the Add list (now left out). Q2: numbers over the plates, above the background. Q3: display 384 is a gnoll on both games. Q4: 136 and 44 controls work and undo. Q5: Text on You fits in every look and place. Q6: a view 1.6 / 0.7 ms, one setting 2.9 / 2.3 ms, a frame of the stage 0.011 / 0.019 ms. No errors | Seen in the shots, no check looked: the figures too low (empty air over a model's head differs by shape), numbers cut at the stage's top. Fixed: the camera on the face, less climb on the stage; the stage step now measures the top |
| 1 (retail) | 2026-12-25 14:26 | the same (q0963) | Q1-Q4, Q6 as on Forever (a view 1.1 ms, one setting 2.3 ms, a frame 0.018 ms). No errors | The page off: its frozen numbers wiped by a refresh (fixed: a stage's numbers stay). Seen in the shots: Experimental's skull on the page's switch (fixed; the views step now checks what it covers) |
| 2 (both) | 2026-12-25 14:34, 14:40 | `/cine debug combattextstylepage views stage models` (qacde) | All pass, no errors: 60 and 20 views, no readable number past the top, the page off keeps its numbers on retail, Experimental covers nothing | The camera on the faces (step 1) shows heads but cuts the figures at the frame's sides, and a gnoll's sways out; steps .85-.5 cut a human's head off; 0, all of the figure, fits both. So: no camera, a figure 100 high cut at the waist by the stage. Hits too close together in one view: the fight's own used there. Run 3 is one look at both |
| 3 (Forever) | 2026-12-25 14:50 | `/cine debug combattextstylepage models` (q1ea3) | 3 pass, no errors. The figures show whole, uncut at the sides; one view's hits read one at a time | The heads' tops were behind the plate: both 11 lower now. Retail's run of the same shows it |
| 3 (retail) | 2026-12-25 15:02 | the same (q1ea3) | 3 pass, no errors. With the figures 11 lower: heads clear of the plates, whole, uncut; the numbers read | Nothing. The lower place not seen on Forever (the same code, its heads were 5-10 px behind) |

## Reevaluation before run 4
- Broke: nothing in runs 1-3, they settled the first build. The user looked at it after ("can we take another look at simplifying things?") and the pages were simplified: a new build, with a new overlap check, because no run had measured whether two texts sit on each other (the user's own picture showed it).
- Unknown: do the longer pages (Text with its five looks on top, Motion and Text without More) fit in real letters; are the first pages right (only the kinds the game makes); did the old Your damage look go over to Swings and Spells on a real save; can each text on Text on You's stage be read in the game's motion, in real letters; does every control still work and undo.
- Covers: views answers the fit and the save, you answers the first page and the overlap, controls answers the last. All of it in one run on both clients (Text on You on Forever alone). Offline first: every view, control and look passes, 0 px over in all six looks, 230,400 numbers the same before and after the update.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 4 (Forever) | 2026-12-25 16:24 | `/cine debug combattextstylepage views you controls` (qa7c3) | 26 pass, no errors: 57 and 18 views fit, 137 and 44 controls work and undo, the first page has only the kinds the game makes, Text on You's texts 0 px over each other | Seen in the shots, no check looked: Combat Text's own preview had numbers on each other ("Dodge" on "46"). Fixed: its hits spaced out (16.6 px over before, 2.5 at most now), checked offline by `combattextpage apart ct`. Retail's run of the same shows it |
| 4 (retail) | 2026-12-25 16:44 | the same (qa7c3) | 6 pass, 1 skip (Text on You is Forever's alone), no errors: 57 views fit, 137 controls work and undo | Loaded before the hits were spaced out (CombatTextMenu.lua saved 16:44:11, the run began 16:44:15), so its shots still have "Dodge" on "46". The spacing is seen offline only |

## Tabs taken out (2026-12-28, the user: "one of the last pages with a tab")
Mock: Tools/combat-text-no-tabs-mock.src.html (OK'd). Text on You opens from a box under Combat Text's, with its own switch, working with Combat Text off; "< Text on You" goes back; the stage 180 high, was 140; Experimental a skull by the switch; no "0" on Your spells; Spell alerts under More. No saved setting changed.

Offline: combattextpage use3 (the box in all four mixes of the two switches, a new player's settings, inner views, retail none), views, kit; styletabs, pagebar, stylebacklinks. Caught there: the box grey for a new player, and the way back under the shield with Text on You off. Both fixed.

Open: Q7 is everything above the same in the game, in real letters? Q8 how do the figures (130 high, were 100) sit on the taller stage? Run 5 (Forever): views stage models you card.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 5 (Forever) | 2026-12-28 08:40 | `/cine debug combattextstylepage views stage models you card` (q59ba) | 42 pass, 78 fail, no errors, all 37 shots looked at. Q7: the box, its switch, there and back, the skull, both pages off: all work, nothing cut. Q8: the figures stand clear of the plates, no number cut at the top | One cause for every fail: both pages scrolled by 17. Their hidden title was put 19 over the page's top (ns.DropPageHeader lifts it beside the tabs, and none show), and the game's range counts that. Fixed: content.titleInside, the page 8 shorter. combattextpage's "no scroll bar" now counts what's over the top: 18 of 18 views fail on the old build. Run 6: views |
| 6 (Forever) | 2026-12-28 09:02 | `/cine debug combattextstylepage views` (q19df) | 6 pass, no errors: 57 and 18 views, none scrolls, all shots looked at | Nothing. Retail not run in the game (offline only) |

## Text on You out of Combat Text (2026-12-29, the user: "idk if text on you makes sense inside combat text")
Mock: Tools/text-on-you-own-page-mock.src.html (OK'd). Text on You a row of Interface's own right under Combat Text (Forever), with its switch and a demo eye (its page's texts on the real screen); the box and "< Text on You" gone; Combat Text off, all of its page pale; the friend healed is your own side's (Elwyna, or Takoda for the Horde), not you. No saved setting changed.

Known: SetCreature 376 and 3032 load on Forever, a moment late when the game hasn't met them (runs q602f, q37bf; UI/ShowHeads.lua, ns.AskForModel).

Offline: combattextpage use1 (the friend, the page pale), use2, use3, pagebar, overview, interfacedemos, hubcards, hordepeople, styletabs, stylebacklinks; Menu Lab 0 new, touched pages in six languages 0 new.

Open: Q9 the row, its page and Combat Text off, in real letters? Q10 do both sides' friends sit right on the stage (130 high, cut at the waist), a tauren too, clear of the plate? Run 7 (Forever): models row.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 7 (Forever) | 2026-12-29 18:31 | `/cine debug combattextstylepage models row` (qc196) | 14 pass, no errors, all 6 shots looked at. Q9: the row 36 under Combat Text, its switch its own, its page with no way back over it, Combat Text off all pale. Q10: Elwyna and Takoda load, whole, clear of the plate | The row's demo eye on the real screen, and retail: offline only |
