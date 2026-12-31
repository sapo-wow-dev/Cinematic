# Fishing quick recast + lures: test ledger
Goal: a click just after a cast casts again at once; a lure goes on the pole only when it's needed
Code: Camera/Camera.lua (right-click cast watch), UI/QolPage.lua (FishingLines), Core.lua (DEFAULTS); probe Dev/FishCastTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does Fishing cast again over your own Fishing cast, in one click? | forever | YES: 17 of 17 clicks with the bobber out, old cast stopped and new one started together; STOP comes before or after START | run 1 recast |
| Q2 | Does the global cooldown block it in the first second or so? | forever | no: a click 0.09 s after the last cast cast again (the cooldown itself read nil) | run 1 recast |
| Q3 | Does reeling in within 1.5 s raise a red error that starts our missed-cast pause? (miss.JustCast would take any error then) | forever | NOT measured: the step passed, but the second click was on the button, not a reel. "Got away" and "not hooked" no longer count as misses either way | run 2 recast: a reel 3.7 s after the cast, before a bite, gave no red error and no pause; one inside 1.5 s is offline only |
| Q4 | Does a secure item button with target-slot 16 put a lure on in one click? | forever | game code says yes (SecureTemplates.lua: the item is used, then the slot is picked); YES: Shiny Bauble (6529) on in one right-click, about 4 s to apply, 10 minutes | run 3 lure |
| Q5 | Are the skill, its bonus and the pole's enchant plain? Does the bonus count the lure? | forever | plain: 115 of 150, bonus 0; the pole gives 2 entries, both without an enchant. The bonus counts the lure (0 -> 25); the lure is entry 1, enchantType 2 | run 1 facts, run 3 lure |
| Q6 | Does the game say "fish got away", and under which name? | forever | ERR_FISH_ESCAPED "Your fish got away!", ERR_FISH_NOT_HOOKED "No fish are hooked."; the message itself not seen yet | run 1 facts |
| Q7 | The skill each zone needs for no getaways | forever | no game call found; other addons' tables are not ours to use | not needed: the skill a fish got away at is kept per place (CinematicDB.fishGotAway) |
| Q8 | Why did right-click take 46.8 s to cast at the start of run 2, clicked many times from 15:31:26 to 15:31:47? | forever | open. Not the loop asleep (swept once a second). Suspect: MouseOnSomething, 30 s after a tooltip near the pointer; old behavior, not the new code | next run (the reason is logged every 5 s) |
| Q9 | Does UNIT_SPELLCAST_START come for a lure's cast, and never for one too high for your skill? (B351's fix counts on it) | forever | open: offline only (fishluresmatrix) | next run with a lure |
| Q10 | Does a permanent enchant on a pole (a fishing line) read enchantType 1, and does a lure go on beside it? | forever | open: the type is as on weapons (rule forever.weapon-enchant.imbue-second-entry's code) | next run with one |
| Q11 | Quick recast with the Interact key: by an NPC it talks to them; in open water it casts again with the bobber as the pick | both | offline: yes, 32 cells (fishinteractmatrix) | next run |

## Plan tree
Q1 yes, Q2 no block -> the keys stay on "cast" for the window, then "reel".
Q1 yes, Q2 blocks -> the window must be longer than the cooldown.
Q1 no -> one click can't do it (stop and cast are two actions): say so.
Q3 yes -> a bug of ours whatever Q1 says: the error must not start the pause.
Q4 yes -> the cast button turns into the lure button for one click when a lure is due.
Q6 -> lures "after a fish got away here" needs no zone table (Q7).

## Layout (user OK, 2026-12-31, from the Menu Lab mock)
Build only after run 1's result is in. Settings > Quality of Life > Fishing (FishingLines), both off by default,
both greyed when nothing is ticked to cast with:
- "Quick recast": slider `fishQuickRecast`, 0-3 sec, step 0.1, 0 = "Off"; right above "Wait after a cast".
  Hover: "This soon after a cast, the same click or key casts again."
- "Use a lure when needed": switch `fishLure`; right above "Hide the cast bar".
  Hover: "Your next click puts one on after a fish gets away, until your skill is higher."
Run 1 may change the slider's range (Q2), drop Quick recast (Q1) or change the lure's hover text (Q6, Q7).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qf868) | 2026-12-31 | fishcast | Q1, Q2, most of Q5, Q6's words | Q3: the step took any stop for a reel (now it checks the binding and that no new cast came); Q4: no lure in the bags |
| 2 (q1979) | 2026-12-31 | fishcast | Built Quick recast: the second right-click, 0.16 s after the first cast started, cast again; reels in after 1 sec; 0 errors, 0 blocked | Q4, Q5 with a lure: no lure in the bags. Queue `fishcast lure` only once there is one |
| 3 (qc4fa) | 2026-12-31 | fishcast lure | Q4, Q5; Fishing cast with the lure on 5.9 s after the lure click, no second lure | The step hung ("stuck?"): that cast came while it still waited 8 s, then it asked for it again. Test fixed; right-click was ready at once, so Q8 stays open |

## Built 2026-12-31
Camera/Camera.lua (the `lure` table; `quick` in the watch; the cast button's PreClick), Core.lua, UI/QolPage.lua, Profiles.lua
(fishGotAway kept on a reset). Offline: Tools/offline/fishrecast.lua. Lures: Forever only, from the casting click (not an action bar key).
