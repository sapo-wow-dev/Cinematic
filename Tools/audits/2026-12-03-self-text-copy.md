# Text on You: each copy in its own color, named by the game's own event (fix card)
Fix: mana gains sometimes showed red: a merge kept the color of the text it joined, two messages of one frame could swap kinds, and some messages weren't copied at all
Found by: audit 2026-12-03 (the user: "text on you is pretty bad, sometimes mana gains are blue sometimes red")
Code: Style/SelfTextStyle.lua: Show (merge), the copying (KindOf, Classify, ColorOf, Settle, Drawn, DrewFor, HookGame), the watcher, ns.RefreshSelfTextStyle, ns.SelfTextState
Clients: both
Base: a12c614

Three findings of the audit, in one card: they share the copying path (Settle feeds Show), the matrix and the
in-game run. (Finding 3, a message with no event guessed "Low health and mana", wasn't picked: with each message
named by the game's own event, no guess is left to make; Low Mana and Low Health now come by their events.)

## Before / after
1. Merge repeats (default on)
   - Before: a text joined the newest of its kind within 0.5 s whatever its color: "+15 Rage" (red) then "+20 Mana"
     showed "+20 Mana x2" in red.
   - After: it joins the newest of its kind **in the same color**; else its own line.
2. Which kind a message is
   - Before: our own COMBAT_TEXT_UPDATE, matched by time to the text the game drew. With the game's frame getting the
     event after ours (it re-registers its events whenever the floating combat text setting changes, which we set),
     two messages of one frame (a hit and a mana gain) swapped kinds: the mana gain took the hit's look and merged into
     a red hit. Messages with no event were guessed by what else changed then (your power: "Low health and mana", red).
     And two messages of one frame showed newest first.
   - After: hooked on the game's own AddMessage (words and color as it gives them) and its OnEvent (the event it drew
     for): COMBAT_TEXT_UPDATE's kind, UNIT_HEALTH = Low Health, UNIT_POWER_UPDATE = Low Mana (combo points by their
     power), PLAYER_REGEN = +/-Combat. In the order drawn.
4. Lines the game made later
   - Before: we hooked each line of the game's frame at a refresh (every 2 s); its pool makes lines as it needs them,
     so a message on a new line wasn't copied (and the game's is hidden): gone.
   - After: no per-line hooks; every AddMessage is copied.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SelfTextState selfTextFrames SelfTextStats noEvent`, read every hit.)
- Players: Merge repeats (default on); kinds' colors "game" (default) or Custom: unchanged.
- Other features: Style/SelfTextPage.lua reads ns.SelfTextState (by, rowOn) and SelfTextStats.fight: unchanged.
  ns.SelfTextState().hooked is now true/false (was the count of hooked lines): read only by Dev/SelfTextStyleTest.lua,
  updated. ns.SelfTextColorOf now takes (group, r, g, b): no caller outside the file.
- Other addons: BattleText Forever / MSBT conflict rows unchanged. An addon calling CombatText:AddMessage itself: now
  copied too, as "Anything else" (before: copied only if its line was hooked).
- Tests that encode it: Tools/offline/selftextstyle.lua, selftextmerge.lua and selftextstyletest.lua drew the game's
  text by setting a line's words directly (never through AddMessage, which the game always uses): their stand-ins now
  draw as the game does. Checks changed: below.

## States (the matrix)
The order the game's frame and ours get an event (gamefirst/oursfirst), the game's lines made before our hook or new
(made/new), Merge repeats on/off, one or two messages in one frame (a hit, a mana gain, a rage gain), one more 0.2 s
later (none, mana, a hit, Mana Low). 192 cells a client.
Test: Tools/offline/selftextcolormatrix.lua forever
Test: Tools/offline/selftextcolormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| selftext-color | lines=new | * | * |
| selftext-color | a=hit+mana | * | * |
| selftext-color | a=mana+hit | * | * |
| selftext-color | a=rage+mana | * | * |
| selftext-color | lines=made merge=on a=rage b=mana | * | * |

## Expectations changed
Asked 2026-12-03; the user: "Yes, commit" (2026-12-03).
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/selftextstyle.lua | the game's stand-in | sets a line's words, our COMBAT_TEXT_UPDATE before or after | draws through AddMessage from its OnEvent | yes, 2026-12-03 |
| Tools/offline/selftextstyle.lua | "its texts hooked" | 3 lines hooked | "its drawing hooked": true | yes, 2026-12-03 |
| Tools/offline/selftextstyle.lua | "kind after the text" | the event after the text, kind found | "the game's frame first: its kind" | yes, 2026-12-03 |
| Tools/offline/selftextmerge.lua | the game's stand-in | sets a line's words | draws through AddMessage | yes, 2026-12-03 |
| Tools/offline/selftextstyletest.lua | the game's stand-in; verdict 3 | sets a line's words | draws through AddMessage; new check: named by its event, in the game's color | yes, 2026-12-03 |

## Risk
medium: every copied message goes a new way. Pinned: 192 cells, both clients; the old tests' checks all PASS on
their stand-ins drawing as the game does. Not proven offline: (a) the real CombatText's AddMessage being a field we can
hook and its OnEvent taking HookScript on Forever (read in Blizzard_CombatText, CombatText.lua 293/335, XML method=);
(b) retail's (no export here: the global CombatText_AddMessage fallback is unproven); (c) which order the frames get
events in game (no longer matters). (a) is the in-game run: /cine debug selftextstyle step 3.
