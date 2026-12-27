# CineMode keeps Blizzard's nameplates on, whatever changes them (fix card)
Fix: while CineMode is on, every nameplate setting it holds on stays on, whatever the player presses or changes. Out of CineMode the player's setting wins, as before.
Found by: player case (support 2026-12-12, v2.1.53: friendly players' plates, and group names with them, gone for good after one switch-off in CineMode; queue run q47e9). Not proven to be that player's cause: their CineMode was on all through the log. The rule is the user's, 2026-12-12.
Second part, the user 2026-12-12 ("Yes, add it"), player case "CineMode toggle resets nameplate options": the game's own Nameplates options page shows the player's values, not CineMode's, while it's open.
Code: Core.lua: the parked holds (TakeHold, ns.PlatesPageClick, ns.SyncPlatesPage). Options.lua: menu.PlatesLineClick (the left list's line). Core.lua: CheckHeldCVar, CineHoldChanged, WriteBackCine, FightStops, WhoWroteCVar, ns.CineHolds, ApplyCVarSet, RestoreSavedCVars. Effects.lua: the sets' cineHold flag, ns.plates.FriendsYours
Clients: both (retail: its key bindings and secure flags not read, see Risk)
Base: HEAD

## Before / after
CineMode hides plates by fading them, and the rows decide what shows, so it needs the game's plates on.
- Before: 689e023f had the player's change win when CineMode still switched plates off. 7529f195 turned CineMode round (plates on, faded) and kept that. So one press of the game's "all nameplates" key in CineMode took away every plate and name. Since a76686ae friendly players' plates are also held out of CineMode in a group, so CineMode off and on no longer brought those back.
- After: in CineMode a held setting that changes is written back a frame later. The hold is never let go of.
- Yours: the game's options, the console, a /run or a macro: your new value is kept and applies as CineMode ends. The game's three nameplate keys (ALLNAMEPLATES, NAMEPLATES, FRIENDNAMEPLATES): yours is left as it was, the key can only ever say "off" there. Another addon: as before, its value after CineMode (the addons in ns.OTHERS_CVAR_ADDONS are put back anyway).
- In a fight: each setting by the game's own secure flag. Flagged ones are put back as the fight ends.
- Another addon switching one off over and over: 5 write-backs in 10 s, one log line, then left till CineMode next turns on.
- Keep yours on the Game Settings page still wins.
- Found on the way: a /reload in a fight left our values on after it, till the next CineMode ended. Yours is now back as the fight ends (RestoreSavedCVars).

The game's Options > Nameplates page, opened in CineMode:
- Before: it showed CineMode's values. A box that already looked right got no click, so nothing was written and the player's old value came back as CineMode ended; and CineMode turning on made the page look wiped.
- After: the settings on that page go back to yours as its line is clicked, before it's drawn. What you set there is yours. Ours come back a frame after the page closes or another page is picked. The hold is kept all along, only marked parked, so CineMode, a row, a fight or a logout meanwhile end right.
- Told by the window's events (Settings.CategoryChanged with the page's own id, SettingsPanel.OnHide), never by its shown state (secret on Forever).
- Out of CineMode nothing is written: as before.
- The window's search box too (B230, 2026-12-27): a search lists the same settings with no page picked. Before: CineMode's values, and a click set yours to off. After: yours from the click into the box till it's empty and left, or the window closes (Tools/offline/optionssearchmatrix.lua).

## Which settings
| Set | In | Why |
|-----|----|-----|
| FORCED_PLATE_CVARS | yes | CineMode's own "All plates on" |
| ns.plates.FRIEND_PLAYER_CVARS | yes, in CineMode only | a row holds it out of CineMode too: there the player wins |
| FRIEND_BODY_CVARS, FRIEND_MINION_CVARS | yes | what friendly plates show with, held on for the rows |
| ns.OFFSCREEN_PLATE_CVARS | yes | on only in CineMode, by its own setting |
| duels' cvars | yes | on only in CineMode; the same settings as friendly players' |
| PLATE_CVARS, LOCKED_PLATE_SETS, NO_OFFSCREEN | no | they switch plates off |
| FAR_NAME_CVARS, the Style pages' holds | no | sizes and looks, not whether plates are on |
The options page: the 19 settings it shows that CineMode holds (9 plate, 10 name). Not those a Style page holds as a pick (nameplateStyle and such): a change there turns the pick to The game's, as before.
No plate kind is held that wasn't: FriendWants still decides friendly plates.

## Who relies on the old behavior
(`python -I Tools/audit.py refs CheckHeldCVar UpdatePlates LetGoForFight FRIEND_PLAYER_CVARS UseOurCVar`)
- Players: nothing saved changes shape. One who used the plate key in CineMode to clear the screen can't any more: the rows, or CineMode off, do that. One who switched a plate kind off in the game's options keeps it off out of CineMode.
- The "Outside CineMode" plates option: out of CineMode the player wins, as before.
- Other addons: their passes (RunOthersCVarPass, OTHERS_CVAR_ADDONS) are put back as before.
- Tests that encode it: below.

## States (the matrix)
Every writer x every set x CineMode x alone / grouped x world / dungeon x fight x Keep yours; the three keys, once and twice, over yours on and off; what comes between (Keep yours, Use ours, a dungeon, a fight, a regroup); and a logout or /reload in CineMode, in a fight or out of it, with the real login after it. Every cell is pinned. The 2026-11-29 case (an option unticked in the game's options stays off out of CineMode and after login) is in the login one.
Cost and the guard: Tools/offline/heldcvarwho.lua (one key press: one timer, two writes; an unrelated setting: 2 Lua steps more than before, no call stack).
Test: Tools/offline/friendretakematrix.lua forever
Test: Tools/offline/friendretakematrix.lua retail
The options page: every box on or off before, wanted on or off, world or dungeon, with Enable Page off and Keep yours; and CineMode or a fight coming and going with the page open, another page picked, opened twice, a logout. Opening and closing it writes each changed setting once each way; with CineMode off, nothing.
Test: Tools/offline/panelresetmatrix.lua forever
Test: Tools/offline/panelresetmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
(plates-writers: + on, - off; just after, after the fight, CineMode the other way, and back. The others: enemy then friendly players' plates.)
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| options-search | cine=on yours=0 click=none type=focus | drawn always enemies enemyMinions enemyMinor friendlyNPCs; set always enemies enemyMinions enemyMinor friendlyNPCs; ours yes; end none | drawn none; set none; ours yes; end none |
| options-search | cine=on yours=0 click=0 type=focus | drawn always enemies enemyMinions enemyMinor friendlyNPCs; set always enemies enemyMinions enemyMinor friendlyNPCs; ours yes; end none | drawn none; set none; ours yes; end none |
| options-search | cine=on yours=1 click=0 type=focus | drawn none; set always enemies enemyMinions enemyMinor friendlyNPCs; ours yes; end none | drawn none; set none; ours yes; end none |
| options-search | cine=on yours=0 click=1 type=focus leave=clear | drawn always enemies enemyMinions enemyMinor friendlyNPCs; set none; ours yes; end always enemies enemyMinions enemyMinor friendlyNPCs | drawn none; set none; ours yes; end none |
| options-search | cine=on yours=0 click=1 type=focus leave=close | drawn always enemies enemyMinions enemyMinor friendlyNPCs; set none; ours yes; end always enemies enemyMinions enemyMinor friendlyNPCs | drawn none; set none; ours yes; end none |
| options-search | cine=on yours=0 click=1 type=focus leave=other | drawn always enemies enemyMinions enemyMinor friendlyNPCs; set none; ours yes; end always enemies enemyMinions enemyMinor friendlyNPCs | drawn none; set none; ours yes; end none |
| options-search | cine=on yours=0 click=1 type=focus leave=plates | drawn always enemies enemyMinions enemyMinor friendlyNPCs; set none, page always enemies enemyMinions enemyMinor friendlyNPCs; ours yes; end always enemies enemyMinions enemyMinor friendlyNPCs | drawn none; set none; ours yes; end none |
| options-search | cine=on yours=0 click=none type=pad | drawn -; set always enemies enemyMinions enemyMinor friendlyNPCs; ours yes; end none | drawn -; set none; ours yes; end none |
| options-search | cine=on yours=0 click=0 type=pad | drawn -; set always enemies enemyMinions enemyMinor friendlyNPCs; ours yes; end none | drawn -; set none; ours yes; end none |
| options-search | cine=on yours=1 click=0 type=pad | drawn -; set always enemies enemyMinions enemyMinor friendlyNPCs; ours yes; end none | drawn -; set none; ours yes; end none |
| options-search | cine=on yours=0 click=1 type=pad leave=clear | drawn -; set none; ours yes; end always enemies enemyMinions enemyMinor friendlyNPCs | drawn -; set none; ours yes; end none |
| options-search | cine=on yours=0 click=1 type=pad leave=close | drawn -; set none; ours yes; end always enemies enemyMinions enemyMinor friendlyNPCs | drawn -; set none; ours yes; end none |
| options-search | cine=on yours=0 click=1 type=pad leave=other | drawn -; set none; ours yes; end always enemies enemyMinions enemyMinor friendlyNPCs | drawn -; set none; ours yes; end none |
| options-search | cine=on yours=0 click=1 type=pad leave=plates | drawn -; set none, page always enemies enemyMinions enemyMinor friendlyNPCs; ours yes; end always enemies enemyMinions enemyMinor friendlyNPCs | drawn -; set none; ours yes; end none |
| plates-writers | cine=on keep=no | was +, hit -, then -, next -, last + | was +, hit +, then +, next -, last + |
| plates-writers | set=players cine=off with=group place=world keep=no | was +, hit -, then -, next -, last - | was +, hit -, then -, next +, last - |
| plates-writers | set=players cine=on with=group place=world keep=no | was +, hit -, then -, next -, last - | was +, hit +, then +, next -, last + |
| plates-writers | cine=on fight=in keep=no | was +, hit -, then -, next -, last + | was +, hit -, then +, next -, last + |
| plates-writers | writer=listed cine=on fight=in keep=no | was +, hit -, then +, next +, last + | was +, hit +, then +, next +, last + |
| plates-keys | key=ALLNAMEPLATES presses=1 own=off cine=on with=alone place=world | was 11, hit 00, then 00, next 00, last 11 | was 11, hit 11, then 11, next 00, last 11 |
| plates-keys | key=ALLNAMEPLATES presses=1 own=off cine=on with=group place=world | was 11, hit 00, then 00, next 00, last 10 | was 11, hit 11, then 11, next 01, last 11 |
| plates-keys | key=ALLNAMEPLATES presses=1 own=on cine=off with=group place=world | was 11, hit 00, then 00, next 10, last 00 | was 11, hit 00, then 00, next 11, last 00 |
| plates-keys | key=ALLNAMEPLATES presses=1 own=on cine=on place=dungeon | was 11, hit 00, then 00, next 00, last 01 | was 11, hit 01, then 01, next 01, last 01 |
| plates-keys | key=ALLNAMEPLATES presses=1 own=on cine=on with=alone place=world | was 11, hit 00, then 00, next 00, last 11 | was 11, hit 11, then 11, next 11, last 11 |
| plates-keys | key=ALLNAMEPLATES presses=1 own=on cine=on with=group place=world | was 11, hit 00, then 00, next 00, last 10 | was 11, hit 11, then 11, next 11, last 11 |
| plates-keys | own=off cine=off with=group place=world | was 01, hit 00, then 00, next 10, last 00 | was 01, hit 00, then 00, next 11, last 00 |
| plates-keys | own=off cine=on place=dungeon | was 01, hit 00, then 00, next 00, last 01 | was 01, hit 01, then 01, next 00, last 01 |
| plates-keys | key=ALLNAMEPLATES presses=2 own=off cine=on with=alone place=world | was 11, hit 11, then 11, next 11, last 11 | was 11, hit 11, then 11, next 00, last 11 |
| plates-keys | presses=2 own=off cine=on with=group place=world | was 11, hit 11, then 11, next 11, last 11 | was 11, hit 11, then 11, next 01, last 11 |
| plates-keys | key=FRIENDNAMEPLATES presses=1 own=off cine=on with=alone place=world | was 11, hit 10, then 10, next 00, last 11 | was 11, hit 11, then 11, next 00, last 11 |
| plates-keys | key=FRIENDNAMEPLATES presses=1 own=off cine=on with=group place=world | was 11, hit 10, then 10, next 00, last 10 | was 11, hit 11, then 11, next 01, last 11 |
| plates-keys | key=FRIENDNAMEPLATES presses=1 own=on cine=off with=group place=world | was 11, hit 10, then 10, next 10, last 10 | was 11, hit 10, then 10, next 11, last 10 |
| plates-keys | key=FRIENDNAMEPLATES presses=1 own=on cine=on | was 11, hit 10, then 10, next 10, last 11 | was 11, hit 11, then 11, next 11, last 11 |
| plates-keys | key=FRIENDNAMEPLATES presses=1 own=on cine=on with=group place=world | was 11, hit 10, then 10, next 10, last 10 | was 11, hit 11, then 11, next 11, last 11 |
| plates-keys | key=FRIENDNAMEPLATES presses=2 own=off cine=on place=dungeon | was 01, hit 01, then 01, next 01, last 01 | was 01, hit 01, then 01, next 00, last 01 |
| plates-keys | key=FRIENDNAMEPLATES presses=2 own=off cine=on with=alone place=world | was 11, hit 11, then 11, next 01, last 11 | was 11, hit 11, then 11, next 00, last 11 |
| plates-keys | key=NAMEPLATES presses=1 own=off cine=on with=alone place=world | was 11, hit 01, then 01, next 00, last 11 | was 11, hit 11, then 11, next 00, last 11 |
| plates-keys | key=NAMEPLATES presses=1 own=off cine=on with=group place=world | was 11, hit 01, then 01, next 01, last 11 | was 11, hit 11, then 11, next 01, last 11 |
| plates-keys | key=NAMEPLATES presses=1 own=on cine=on place=world | was 11, hit 01, then 01, next 01, last 11 | was 11, hit 11, then 11, next 11, last 11 |
| plates-keys | key=NAMEPLATES presses=2 own=off cine=on with=alone place=world | was 11, hit 11, then 11, next 10, last 11 | was 11, hit 11, then 11, next 00, last 11 |
| friend-retake | holds=group change=cine | cine 00, mid 11, out 01, again 11, end 01, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=group change=cine way=dungeonshow | cine 00, mid 10, out 00, again 10, end 00, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=group change=cine | cine 00, mid 00, out 00, again 10, end 00, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | change=cine way=keep | cine 00, mid 00, out 00, again 10, end 00, gone 00 | cine 11, mid 10, out 00, again 10, end 00, gone 00 |
| friend-retake | holds=group change=cine way=ours | cine 00, mid 00, out 00, again 11, end 01, gone 00 | cine 11, mid 11, out 00, again 11, end 01, gone 00 |
| friend-retake | holds=group change=cine way=regroup | cine 00, mid 00, out 00, again 10, end 01, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | change=cine way=twice | cine 00, mid 11, out 11, again 11, end 11, gone 11 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=group change=out | cine 10, mid 11, out 01, again 11, end 01, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=group change=out | cine 10, mid 10, out 00, again 10, end 00, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=group change=out way=keep | cine 10, mid 10, out 00, again 10, end 00, gone 00 | cine 11, mid 10, out 00, again 10, end 00, gone 00 |
| friend-retake | holds=group change=out way=ours | cine 10, mid 10, out 00, again 11, end 01, gone 00 | cine 11, mid 11, out 00, again 11, end 01, gone 00 |
| friend-retake | holds=group change=out way=regroup | cine 10, mid 10, out 00, again 10, end 01, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=group change=out way=twice | cine 10, mid 11, out 01, again 11, end 01, gone 01 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=names change=cine | cine 00, mid 11, out 00, again 11, end 00, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=names change=cine way=dungeonshow | cine 00, mid 10, out 00, again 11, end 00, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake | holds=names change=cine | cine 00, mid 00, out 00, again 11, end 00, gone 00 | cine 11, mid 11, out 00, again 11, end 00, gone 00 |
| friend-retake-login | leave=cine | left 00, login 01, cine 11, out 01, gone 00 | left 11, login 01, cine 11, out 01, gone 00 |
| friend-retake-login | change=key leave=cine | left 00, login 01, cine 11, out 01, gone 00 | left 11, login 11, cine 11, out 11, gone 10 |
| friend-retake-login | change=key leave=out | left 00, login 01, cine 11, out 01, gone 00 | left 01, login 11, cine 11, out 11, gone 10 |
| friend-retake-login | change=retaken leave=cine | left 10, login 01, cine 11, out 01, gone 00 | left 11, login 01, cine 11, out 01, gone 00 |
| friend-retake-login | change=addon leave=fight | left 00, login 11, cine 11, out 11, gone 10 | left 11, login 11, cine 11, out 11, gone 10 |
| friend-retake-login | change=addon leave=fightstill | left 00, login 11, cine 11, out 11, gone 10 | left 11, login 11, cine 11, out 11, gone 10 |
| friend-retake-login | change=key leave=fight | left 00, login 11, cine 11, out 11, gone 10 | left 11, login 11, cine 11, out 11, gone 10 |
| friend-retake-login | change=key leave=fightstill | left 00, login 11, cine 11, out 11, gone 10 | left 11, login 11, cine 11, out 11, gone 10 |
| friend-retake-login | change=options leave=fight | left 00, login 11, cine 11, out 11, gone 10 | left 11, login 01, cine 11, out 01, gone 00 |
| friend-retake-login | change=options leave=fightstill | left 00, login 11, cine 11, out 11, gone 10 | left 11, login 01, cine 11, out 01, gone 00 |
| friend-retake-login | change=retaken leave=fight | left 00, login 11, cine 11, out 11, gone 10 | left 11, login 01, cine 11, out 01, gone 00 |
| friend-retake-login | change=retaken leave=fightstill | left 00, login 11, cine 11, out 11, gone 10 | left 11, login 01, cine 11, out 01, gone 00 |
| panel-reset | fix=none | * | set: none; off: none; on: none; off2: none |
| panel-reset | fix=plates | * | set: none; off: none; on: none; off2: none |
| panel-reset | fix=keep | * | set: none; off: none; on: none; off2: none |
| panel-when | way=plain | * | shows: none; held: yes; after: none |
| panel-when | way=opened | * | shows: none; held: yes; after: none |
| panel-when | way=toggled | * | shows: none; held: yes; after: none |
| panel-when | way=fightin | * | shows: none; held: yes; after: none |
| panel-when | way=fightclose | * | shows: none; held: yes; after: none |
| panel-when | way=other | * | shows: none; held: yes; after: none |
| panel-when | way=twice | * | shows: none; held: yes; after: none |
| panel-when | own=off touch=none way=fightopen | * | shows: none; held: yes; after: none |
| panel-when | own=on touch=all way=fightopen | * | shows: none; held: yes; after: myName npcAll npcInteractive npcSpecial critters friendMinionNames |
| panel-when | own=off touch=all way=fightopen | * | shows: none; held: yes; after: enemyMinor |
| panel-when | way=logout | * | shows: none; saved: none |

(friend-retake change=out way=twice: the "on again by hand" writes a value CineMode already holds, so nothing changes and the off still counts as yours.)

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Dev/CVarTraceTest.lua | step 6: the key in CineMode | both plate settings go off and stay off | both back on, no blink | user, 2026-12-12: "Rewrite the fix card, friendretakematrix, platekeykit, heldcvarwho and the ledger (Q6, Q11-Q14) for the new rule. I OK those changed expectations." |
| Tools/offline/platekeykit.lua | the step's counts | off and staying off passes | it fails | the same |
| Tools/offline/friendretakematrix.lua | the cells | "never forced back on in the middle of CineMode" | always back on in it | the same |
| Tools/offline/heldcvarwho.lua | new CineMode checks; the old ones unchanged | - | - | the same |
| Tools/offline/panelresetmatrix.lua | the pins (never committed) | the page as it was in v2.1.54, bug included | yours everywhere | user, 2026-12-12: "Yes, add it" |
| Tools/tests/plate-options-login.md | Q6, Q11-Q14 | the key's off stays | put back | the same |

## Risk
medium: it runs for everyone who changes a plate setting in CineMode. Not proven offline: writing enemy and friendly players' plates back in a fight, a visible blink, a real group's names (Tools/tests/plate-options-login.md Q15-Q18). Retail: its bindings and secure flags weren't read; a flag that can't be read counts as "wait for the fight's end". Opened with the gamepad, the page is told only after it's drawn: its NPC Names list may show CineMode's pick till the page is opened again. Opened in a fight, the settings the game locks then keep CineMode's value on the page. Known limits: a nameplate box found by the options' search, not on its own page, springs back a moment after the click; the game still says "All Nameplates Turned Off"; switching one off and then on again by /run in CineMode leaves the off as yours (the second write changes nothing).

In game (Forever, 2026-12-12): options page q63c9, 6 PASS; plates put back, no blink, in a fight, own values after: qdc2e, 23 PASS. Open: a real Ctrl-V changed nothing in both (ledger Q22); a group and retail not run in game.
