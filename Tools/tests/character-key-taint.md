# Character key taint: test ledger
Goal: a player's own character key opens the window with no "compare a secret number, tainted by Cinematic" error (B115, Forever)
Code: Dev/BarTaintTest.lua steps charscan..charkey (/cine debug bartaint); suspects QoL/Reload.lua:18, QoL/MenuWheel.lua:58/618, Options.lua ns.OpenOptions, QoL/TalentCalc.lua:1005, QoL/TalentLink.lua:139

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does our settings open/close leave a field the character window's OnShow reads ours? | forever | open | run 1 charsettings |
| Q2 | Same for the talents window shown/hidden from our code? | forever | open | run 1 chartalents |
| Q3 | Same for the Game Menu shown/hidden as the Menu Wheel does? | forever | open | run 1 chargamemenu |
| Q4 | After all three, does the player's own C key error at TextStatusBar.lua:110? | forever | open | run 1 charkey |
| Q5 | Reload restore / Menu Wheel's character slot (ToggleCharacter from our code) | forever | known: taints (rule forever.taint.character-window-from-addon); not re-tested | rule |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-21 | bartaint charscan..charkey (q0ea6, Forever, 7/0) | Q1 Q2 Q3 Q4 for the plain calls: our settings open/close, ShowUIPanel/HideUIPanel of the talents window and the Game Menu, then the player's own C key: 0 tainted fields new at each step, 0 TextStatusBar.lua:110 errors | Setup did not hold: handleQuality (Quality of life page) is OFF by default in every profile, so talentLink, talentCalc, reloadKeepWindows, dragPanels, centerPanels all read false (the log's setup line) and none of their code ran; the steps called ShowUIPanel directly. Gamepad UI off. Next: the same with handleQuality on and the features' own paths |
| 2 | 2026-12-21 | bartaint charqol chartalcalc charkey2 chartoggle (qc397, Forever, 5/2/1) | Q5 CONTROL: ToggleCharacter("PaperDollFrame") from our code gives TextStatusBar.lua:110 "tainted by CinematicDev" at once (1), leaves 10 fields ours (CharacterFrame.selectedTab, .activeSubframe, PlayerFrame.healthbar.lockShow, 7 on PaperDollFrame.CharacterModelScene), and the player's OWN key press after it errors again (1) until a /reload: the player's report shape. Q4 with features on: not tested | Setup missed again: the dev profile has Quality of Life left out (loadQoL off): qolLoaded=false, ns.ToggleTalentCalc nil, the features read false even after r:Set, so charqol FAIL and chartalcalc SKIP. The chartoggle FAIL was the test's: the control's expected fields were a verdict (fixed: INFO). Next: load the QoL part (needs loadQoL on and a /reload) |
| 3 | 2026-12-21 | bartaint charload charqol chartalcalc charkey2 chartoggle (q4ce5, Forever, 8/0) | With Quality of Life loaded and talentLink/talentCalc/reloadKeepWindows/dragPanels on: the Talent calculator open and its Back to talents path leave 0 fields ours; the player's own key gives 0 errors (Q2, Q4 closed). CharacterMicroButton has its own OnClick (charMicroOnClick=true): the Menu wheel's character slot clicks the game's button, not our ToggleCharacter (MenuWheel.lua:550 only when it has none). Control again: each error read by stack: our open = ShowStatusBarText < CharacterFrame.lua:729 < SetUIPanel; our close = HideStatusBarText < :774; the key after = ShowStatusBarText < :729. 3 of the kit's 4 errors read this way; the 4th not attributed | The 4th error (unattributed, possibly the end-of-run close by the kit). Real Reload restore path itself not run (the kit holds windows): it is the same ToggleCharacter call |
