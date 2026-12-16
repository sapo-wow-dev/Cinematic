# Addon frames: a fight meter, follow-at-once and an Auto pick (fix card)
Fix: an addon that kept setting the alpha of a frame CineMode fades (Addons > Loaded rows without hookAlpha) made the frame flash back to the addon's alpha on every pass, and nothing told the player which addon or how often; a hooked frame set every drawn frame by its addon was undone every time with no way out
Found by: player case (the Addons > Loaded rows: "how often we hide an addon's frame, and report how often it gets hidden")
Code: Frames.lua: OnOwnSetAlpha, SyncOwnAlpha, AddFrame, EntryHooked; Conflicts.lua: NoteAddonFight, AddonFightLines, FlagFight, FightRow, RestoreFights, SavedClashLoads, ConflictPickLabel; Core.lua: db.addonFights; UI/GridRows.lua: dotInfo; Options.lua: the Loaded rows' dot
Clients: both
Base: 93236efb

## Before / after
- Before: a polled addon frame (no hookAlpha) set again by its addon came back at the addon's alpha for a pass at a time, however often, so it flashed; a hooked frame set every drawn frame was faded again each time (a loop of the two). Nothing counted it, nothing was shown, no row on Addons > Conflicts, no way to let the addon have the frame.
- After: each time a faded addon frame's alpha is set by its addon it is counted (the Loaded row's dot tooltip says how many, in the last minute, back-offs, the pick). The 3rd fight within about a minute follows the frame at once (no flash from then on, and from the next login: saved in `db.addonFights`); the 6th gives it a row on Addons > Conflicts whose three picks read Theirs / Ours / Auto (Auto starts, with the CineMode's old "Both" meaning). Theirs lets the addon's frames go; Ours follows at once and never eases off; Auto eases off a frame set more than 30 times a second for 5 s at a time (the old code undid it every frame).

## Who relies on the old behavior
(`python -I Tools/audit.py refs NoteAddonFight addonFights AddonFightHooked ConflictPickLabel`, every hit read.)
- Players: the new saved table starts empty, so no existing setting or saved profile changes (`ns.db.addonFights = ns.db.addonFights or {}`, no migration needed). Changed behavior for existing players: (a) a polled frame that fights 3 times in about a minute is followed at once from then on (it flashed before); (b) a hooked frame set more than 30 times a second is let be for 5 s at a time with Auto and Ours-not-picked (it was undone every time). Both are the point of the fix; a player who prefers the old look picks Ours on the new row (a) or sees nothing change if the addon never fights.
- Other features: `ns.ConflictPickLabel(pick, row)` gained a second argument; other callers pass one (unchanged words). `SavedClashLoads` also reads db.addonFights (so the Conflicts page exists at login when a fight is saved; before it was made only for a saved clash or an addon in its list). The frame yield function returns at once while db.addonFights is empty.
- Other addons: Support/ files are untouched; only rows' frames that fight are counted. A frame in a row with hookAlpha is hooked as before.
- Tests that encode it: Tools/offline/addonclash.lua (passes unchanged), noaddons, framesdirty, framesresttest, selfaddonframes, menurows (all pass); no engine rule or ledger answer says the old behavior is needed (known.py: none). New: Tools/offline/addonfights.lua (19 checks), this card's matrix, Dev/AddonFightTest.lua (in-game, runs q326f, q38af, qdd81: 31 pass, 0 fail).

## States (the matrix)
The row's frame hooked (hookAlpha) or polled; what's saved for the row (nothing, or a saved fight at Auto, Ours or Theirs); how many fights it has had already (0, 2, 3, 6); the addon setting it once a pass or hammering it (31 times a second). Client both. The frame is "yielded" under Theirs. CineMode is on (the frame is faded), as always in these tests.
Test: Tools/offline/addonfightmatrix.lua forever
Test: Tools/offline/addonfightmatrix.lua retail

## Meant to change
Only these cells may change; the cell is what the player sees right after the addon's next set (held = our fade holds, flash = the addon's alpha shows until the pass) and, hammered, how many of 31 sets flashed.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| addon-fight | row=hooked saved=none rate=fast | first=held burst=held | first=held burst=some-flash |
| addon-fight | row=hooked saved=both rate=fast | first=held burst=held | first=held burst=some-flash |
| addon-fight | row=hooked saved=theirs rate=slow | first=held | yielded |
| addon-fight | row=hooked saved=theirs rate=fast | first=held burst=held | yielded |
| addon-fight | row=polled saved=theirs rate=slow | first=flash | yielded |
| addon-fight | row=polled saved=theirs rate=fast | first=flash burst=all-flash | yielded |
| addon-fight | row=polled saved=both rate=slow | first=flash | first=held |
| addon-fight | row=polled saved=ours rate=slow | first=flash | first=held |
| addon-fight | row=polled saved=both rate=fast | first=flash burst=all-flash | first=held burst=some-flash |
| addon-fight | row=polled saved=ours rate=fast | first=flash burst=all-flash | first=held burst=held |
| addon-fight | row=polled saved=none before=3 rate=slow | first=flash | first=held |
| addon-fight | row=polled saved=none before=6 rate=slow | first=flash | first=held |
| addon-fight | row=polled saved=none before=2 rate=fast | first=flash burst=all-flash | first=flash burst=some-flash |
| addon-fight | row=polled saved=none before=3 rate=fast | first=flash burst=all-flash | first=held burst=some-flash |
| addon-fight | row=polled saved=none before=6 rate=fast | first=flash burst=all-flash | first=held burst=some-flash |

The back-off cells (row=hooked saved=none|both rate=fast: held -> some-flash) are a player-visible change: OK'd by the user 2026-12-16: "Accept back-off".

## Expectations changed
No existing offline check, matrix pin, ledger answer or engine rule changes; `oldtests` below.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: the changed cells are real behavior for any player whose addon fights a fade (Auto follows the frame after 3 fights in a minute and eases off a >30/s loop). Cost (AGENTS.md): OnOwnSetAlpha reads one more field per call; per fight on an addon row one GetTime and about eight number writes, no table, closure or string; a 5 s closure per back-off; strings only at the 6th fight and the first back-off; AddFrame adds one string.sub per frame; the yield function returns at once with no saved fight. Measured offline (Tools/offline/addonfightbench.lua, base vs new, two runs, the stand-in's Lua so a bound, not game ms): a fight on a hooked frame 2.6-2.8 -> 3.1-3.4 us (+0.35 to +0.6, the meter itself 0.35-0.4 hooked, 0.6-0.7 polled), a set to the alpha it already has unchanged (2.6-2.7 -> 2.7), 0 bytes a call everywhere; AddFoundFrame +320 bytes once per frame added (the entry's table grows one field), 7.7-9 us either way. Not measured in game with Tools/perf. Not proven offline: real addons' timing (a stand-in in game ran q326f/q38af/qdd81 with 0 flips and the page's buttons); the "(after a /reload)" hint when the page isn't made (the page was made at every run); retail not run in game; a frame set by secret alpha is not counted (a secret reads secret every pass).
