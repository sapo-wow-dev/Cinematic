# Range Vision's distance over Better Blizz Plates' debuffs: test ledger
Goal: with BetterBlizzPlates' own debuffs on, the nameplate's distance and icon set to Above stand over them, not on them (a player on Discord, 2027-01-02, French client, a screenshot). Bug list: B358.
Code: Visions/RangeMarks.lua (PlateRow, PlatePlace), Support/BetterBlizzPlates.lua; test: `/cine debug bbpsupport` step rangetext.

## Known from code (no game needed)
- PlateRow follows `UnitFrame.AurasFrame.DebuffListFrame` only. BBP turns the game's debuffs off (ApplyBlizzardAuraCVars) and draws `UnitFrame.bbpAuraSet.debuffs`, an AuraContainer (forever/modules/auras.lua).
- Its size is always secret (Blizzard_CustomAuraContainer.lua, OnLayoutComplete) and it never runs OnSizeChanged. Only a frame made with DisableUntrustedLayoutScriptsTemplate may hang on it (AddAuraGroup's comment).

## Questions
| # | Question | Client | Answer |
|---|----------|--------|--------|
| Q1 | With BBP's debuffs up, does the distance hang on the bar and lie on them? | forever | YES (q6422): it hangs on the bar before and after a debuff, at the icons' height by the shot. One debuff, at the left end, so the two didn't touch there |
| Q2 | Is a plain frame refused on BBP's row, and the allowed kind taken, in a fight too? | forever | YES (q6422): plain refused in and out of a fight, allowed taken in both |
| Q3 | May an icon with a cooldown sit on the allowed kind? | forever | YES (q6422) |
| Q4 | With no debuff up, where does a text hung on the empty row stand? | forever | A little higher than the distance does now (shot 093719, a gap of 6): use a smaller gap there |
| Q5 | Does the allowed kind go back on the bar? | forever | YES, in a fight (q6422) |
| Q6 | The fix: do the real distance and a spell icon hang clear over BBP's debuffs, before and in a fight? | forever | YES (q1410, druid 45, name in the bar): 4/4; by the shots the distance, and an icon with it, stand over the debuff's top. One debuff, at the bar's left end; BBP's buff row not in use |
| Q7 | Do Right, Left and the beacon lie on BBP's other icons? (looked at only) | forever | Beacon with the distance: clear (shot 095904). Right: open, likely yes: the distance hangs on the bar's end, where BBP's crowd control icons stand. Left: open. The target was out of view in both shots |
| Q8 | Moved 24 up off On it, and dragged there: does the distance hang over BBP's debuffs, by a frame between them, in a fight? | forever | YES, qb80e 2027-01-02 (Forever, warlock, Westfall): moved off On it and dragged, both onto the icons, hung on BBP's debuffs 6 over them in a fight, clear (shots 121552, 121553), errors +0, blocked +0; offline yes (rangebbpmovedmatrix). Refused: it goes back where it was put. qcd7e 2027-01-02: TEST BUG, at 24 up it stood between the bar and the debuffs, clear (shots 114411, 114412), so nothing was hung; the log was lost (no Reload button: begun in a fight). Now put right on them |

## Plan tree
Q2 yes: the marks' box is made of the allowed kind and hangs on BBP's row whenever it's up. Q3 no: only the distance goes there, the icons stay. Q4 too high: a smaller gap with BBP's row. Q2 no: a set room over the bar from BBP's own debuff size settings, always left free.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q6422) | 2027-01-02 | bbpsupport solo rangetext list | Q1 to Q5 | none. The queue called it cut off: only the last Reload, after every check |
| 2 (q1410) | 2027-01-02 | bbpsupport solo rangetext list | Q6, the beacon of Q7 | Right and Left: the player turned away, and the step didn't wait for the plate to be in view |
