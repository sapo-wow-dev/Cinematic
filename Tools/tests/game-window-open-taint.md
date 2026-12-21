# Game window open taint: test ledger
Goal: no game window our code opens (the reload restore, Talent link's Inspect, the bags) leaves the player's bars or window manager ours, so the player's own keys never error "tainted by Cinematic" (B115's class, Forever)
Code: Dev/BarTaintTest.lua steps winscan, winother, winkey (/cine debug bartaint); hook ns.ReloadOpenWindows / ns.ReloadWindows (QoL/Reload.lua); suspects QoL/Reload.lua:21-33 and :122, QoL/TalentLink.lua:166
Related: Tools/tests/character-key-taint.md (the character window, found and fixed, e3d922f7)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does any window the restore reopens (World Map, Quest Log, Spellbook, talents, Friends, Communities, Collections, Encounter Journal, Achievements, Group Finder, Macros, AddOn list) leave a shared root (player/target/pet/focus bars, window manager, micro buttons) ours, or give a TextStatusBar.lua:110 error? | forever | no: every restore window that exists on Forever is clean (q1e62). Friends, Encounter Journal, Group Finder are not restored on Forever at all (q055d) | run 1 winscan |
| Q2 | Same for InspectUnit("player") as Talent link calls it? | forever | no: 0 shared fields ours, 0 errors (q1e62) | run 1 winother |
| Q3 | Same for the bags opened as the restore does (OpenAllBags)? | forever | no: 0 shared fields ours, 0 errors (q1e62) | run 1 winother |
| Q4 | After all of them, does the player's own character key error? | forever | no: 0 errors after all of them (q1e62) | run 1 winkey |
| Q5 | Which windows exist on this client at all (the log says "did not show")? | forever | Forever has no Quest Log, Spellbook, Player Talent, Talent, Encounter Journal or Group Finder frame; its Friends window is the Social UI (Camelot/FriendsFrame.lua:1264 ToggleFriendsFrame), not FriendsFrame (q055d) | run 1 winscan |

## Reevaluation before run 4
(The queue counts runs per session: this is the first run of a new question, after runs 1-3 of the character window, Tools/tests/character-key-taint.md.)
- Broke: runs 1 and 2 of the character window never exercised the code, because Quality of Life was off by default and then not loaded; this plan starts with charload and aborts without the restore's opener instead of testing nothing.
- Unknown: whether any other restore window leaves a shared root ours or errors (Q1), the same for Inspect (Q2) and the bags (Q3), whether the player's key errors after all of them (Q4), and which windows exist on Forever (Q5).
- Covers: yes, all five: winscan answers Q1 and Q5, winother answers Q2 and Q3, winkey answers Q4, in one run with one real action.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 4 (session count; run 1 of this ledger) | 2026-12-21 | bartaint charload winscan winother winkey (q1e62, Forever, 19/0) | Q1 partly, Q2, Q3, Q4: World Map, talents (PlayerSpellsFrame), Communities, Collections, Achievements, Macros, AddOn list, Inspect (InspectUnit player) and the bags, opened from our code by the restore's own opener, leave 0 shared-root fields ours and 0 TextStatusBar.lua:110 errors; your own character key after all of them: 0 errors. Q5: QuestLogFrame, SpellBookFrame, PlayerTalentFrame, TalentFrame are not Forever's | Q1 for FriendsFrame, EncounterJournal and PVEFrame: they exist on Forever but did not show after our open (no reason in the log: the step did not say whether the frame or its addon was missing, or the open raised). Next: log that reason per window, then try again |
| 5 | 2026-12-21 | bartaint charload winwhy (q055d, Forever, 0/0, no verdicts: it only logs) | Q1, Q5 closed. EncounterJournal and PVEFrame do not exist on Forever (frame nil after LoadAddOn; PVEFrame_ToggleFrame is nil, Reload.lua:32). FriendsFrame exists but ToggleFriendsFrame opens the Social UI when SocialUIControl is on (Camelot/FriendsFrame.lua:1264-1285), so FriendsFrame never shows, the restore never saves it and never opens it | Nothing about taint. A side finding, not a taint: on Forever the restore never brings back the Friends window, Encounter Journal or Group Finder (nothing to reopen) |
