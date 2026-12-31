# Buff running out: test ledger
Goal: a long buff comes back alone when it's about to end, until it ends or is cast again (Buffs & Debuffs page, off by default).
Code: UI/BuffEnding.lua, Frames.lua (ns.buffEnding, justNew), UI/ShowPages.lua, UI/ShowScenes.lua, UI/Why.lua. Test: Dev/BuffEndingTest.lua.
Offline: Tools/offline/buffending.lua [forever|retail] [kit].
Asked by: Papyrus, Discord, 2026-12-27 ("Long term buffs expiring").

## Rules
Counts: lasts at least "Lasting at least" (10 min to start, 1 min to "Only my list"; since 2026-12-29), over a minute, and at
least twice the time picked (10 s to 5 min, 2 min to start); and any on Always, from half its time at most. Not: Never's,
debuffs, no timer. (The Except list is New buff's and New debuff's only.) Who had it on before keeps 1 min and their Except
as Never: Tools/offline/buffendingkeep.lua. The page's lists by clicks: Tools/offline/showpagesmatrix.lua, part 7. Hidden in a fight, on a flight and out of CineMode; read again 0.5 s after a fight.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A buff's time and picture readable out of a fight? | forever | YES | rules forever.auras.caster-readable-at-fight-start, ns.ShortAuraLeft in use |
| Q2 | Readable in a fight? | forever | NO, every call errors: hidden then | rule forever.auras.fight-apis-error |
| Q3 | Does the pass wake by itself when one is due, with nothing else going on? | forever | YES, 0.05 s after it was due, fully up at 1.16 s | q7ee8 step 3 |
| Q4 | Only that icon drawn, right place, picture and timer? | forever | YES (Well-Rested, 3 long buffs on; DaylightUI's Buffs part not loaded) | q7ee8 step 3 and shot 083939 |
| Q5 | Does the game name a recast (updated, or removed + added) so it goes at once? | forever | YES, let go at once, faded out 1.45 s after the cast | q5b24 |
| Q6 | After a real fight; weapon enchants | forever | offline only | buffending.lua |
| Q7 | Retail in game | retail | offline only | buffending.lua retail |
| Q8 | Always, Never and only the list at work, and your buffs suggested for each? | forever | YES: not up on neither list, up on Always, gone on Never; suggested Mark of the Wild, Thorns, Stamina, Well-Rested | q5654 step lists |
| Q9 | The next empty place in the row (a hidden BuffFrame icon): placed, its rect plain and beside the last buff? | forever | YES: rects plain, 35 left of the last buff, then 35 more | q233b |
| Q10 | A gray icon of ours there: right place and size, looks like a missing buff? | forever | YES: right place and size; the paler one (0.6) reads as not there | q233b, shot 105623 |
| Q11 | A spell's picture by its name: one you know, another class's, a made-up one? By ID? | forever | by name only for spells you know (Arcane Intellect); others nil; by ID always | q233b |
| Q12 | Name and picture of every buff on you plain out of a fight, those with no timer too? | forever | YES: all 6, Find Herbs with no timer too | q233b |
| Q14 | Its own time used, shorter and longer than the others'? | forever | YES, both ways | qbb54 |
| Q15 | When missing built: up alone, in its place with and without Close the gaps and after the whole row, none for one you have? | forever | YES, all of it | qbb54, q49c6 |
| Q16 | The page's two lines, by clicks? | forever | YES by clicks; the preview showed a question mark for one added by spell ID: fixed | qbb54, shots 111958, 112001 |
| Q13 | What's on a weapon: a picture of its own, not the weapon's? (C_Item.GetWeaponEnchantInfo) | forever | YES: entry 2, kind 3 (Imbue), its own picture 136086 and time; entry 1 (kind 0) says nothing. The older call knows it too. The row draws the enchant's own picture with displayTemporaryEnchantIcon on | q0736 |
| Q17 | A group built: any one enough, its time, the last used kept, the icon picked? | forever | YES | q49c6 |
| Q18 | The page's Or and Icon lines, pictures by spell ID? | forever | YES | q49c6, shots 113657, 113700, 113703 |

## Plan tree
Q3 no -> a timer of our own for the next one due. Q4 more than one -> the log's drawn list says which picture. Q5 no ->
the log says what is kept; read all your buffs again on each change that names one that's up.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q7ee8 | 2026-12-28 | buffending | Q3, Q4; off = nothing (6 pass, 1 skip, 0 errors) | Q5: the test picked Well-Rested, an hour's cooldown. It now takes Thorns, or a spell you know |
| 2 q543b | 2026-12-28 | buffending buff recast | none (1 pass, 1 skip, 0 errors) | Q5: the test's fault. A 10 s pause left "Cast Thorns" on screen; the user's cast in it counted before the ask, so the real one was missed. Now hands off, the buff read again after every wait; rehearsed with early casts (BE_EARLY=2, 5, 11) |
| 3 q5b24 | 2026-12-28 | buffending buff recast | Q5 (4 pass, 0 errors) | nothing; Q6 and Q7 stay offline only |
| 4 q5654 | 2026-12-29 | buffending buff lists | Q8 (7 pass, 0 errors); the user's own save was kept at 1 min, Never 'Plainsrunning, Violet Flames' | nothing; the page's clicks offline only |
| 5 q233b | 2026-12-29 | buffending missing (probe) | Q9 to Q12 (3 pass, 0 errors) | nothing; built on it: Q14 to Q16. Groups' Q13 (Tools/buff-groups-plan.md) needs a weapon with a poison, oil or imbue: step gray logs what's there |
| 6 qbb54 | 2026-12-29 | buffending buff own gray page | Q14, most of Q15, Q16 (13 pass, 1 fail, 0 errors) | The fail was the test's: a real Thorns ran under 2 min in the middle and held the row up. Now only the list counts in it, and the gray icons are counted in the line. The preview's picture by spell ID fixed: to see again |
| 7 q49c6 | 2026-12-29 | buffending buff group hand page | Q15, Q17, Q18 (17 pass, 1 skip, 0 errors) | Q13: reported by the user, "i did rockbiter weapon. nothing": the code and the test read only the first entry. |

## Reevaluation before run 4
- Broke: that a weapon has one enchant entry. The enum (Temporary 2, Imbue 3) was in the game's docs, and its buff frame loops over all: read too fast.
- Unknown: which entry an imbue is in, its picture and time; whether the older call knows it (New buff's weapon peek in Frames.lua goes by it); whether the buff row draws it with the weapon's picture; whether it's a buff of its own too.
- Covers: step hand alone, one cast: logs every entry, the older call, your buffs and the row's icons before and after; "It's on" logs them too if it still isn't seen. Then up at its own time, a shot. Poisons and oils: same reading, offline only.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 8 q0736 | 2026-12-29 | buffending hand | Q13 (7 pass, 0 errors), shot 114212 | Rockbiter was already on, so its missing icon was only checked by the picture it would use. Oils, poisons, an off hand and Retail: offline only. |

## Battlegrounds and dungeons (2026-12-29)
Researched: a match, a boss encounter and a Mythic+ key hide your buffs fight or not (rule forever.pvpmatch.auras-secret; real Warsong Gulch qf77e, forced qbf4a), so nothing shows then. Normal dungeons between fights: work. Four fixes: back by itself (ADDON_RESTRICTION_STATE_CHANGED), no failed reads in a match (ns.AurasHidden first), the tip says where it doesn't show, New buff finds an imbue by the row's own picture.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q19 | With a match's rules on: gone at once, back by itself, how fast? | forever | YES: known 0.05 s after the rules begin, faded out 1.24 s after; back 0.05 s after they end. (The 4.0 and 5.7 s of the tests: till the gray icon, unseen by then, is hidden too.) | q47f5, qb5be |
| Q20 | Is a weapon's enchant readable while buffs are hidden? | forever | YES with the match rules forced on, out of a fight: Rockbiter's picture and time left plain, nothing secret. Not seen in a real match or in a fight | qb5be |
| Q21 | New buff: does an imbue's icon show, by the picture the row draws? | forever | YES: Rockbiter 136086 alone, not the weapon's 133058 | qb5be shot |
| Q22 | Retail rogue poisons: buffs, or weapon enchants (Main hand always gray)? | retail | open | needs a Retail rogue; before a release |

Plan tree: Q20 yes -> Main / Off hand could show in a match: the hands kept apart from stale (offer it). Q20 no -> stays hidden there.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 9 q47f5 | 2026-12-29 | buffending match | Q19 (4 pass, 0 errors) | Q20's other half and Q21: run on a druid with nothing on the weapon. The step only logged that; it should have asked for one. |
| 10 qb5be | 2026-12-29 | buffending match | Q19's slow exit, Q20, Q21 (5 pass, 0 errors) | Q22 needs a Retail rogue. |

## In fights, and weapons in battlegrounds (2026-12-29)
Built on Tools/buff-fights-plan.md. A fight hides your buffs: all are read once as it starts, their ends counted down, and
the game's own display (UI/FightBuffs.lua) draws the one due. Your own cast starts its time over. A match hides them too,
but not what's on your weapon: Main hand and Off hand go on there.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q23 | In a fight: up at its moment, alone, right place and picture? | forever | YES: 0.07 s after it was due, the row's first place, 10 m under it | qcc55, shot 123938 |
| Q24 | Your own cast in a fight: seen, the reminder goes, New buff shows it once and then it's gone? | forever | YES, all three | qcc55, shots 123946, 123951 |
| Q25 | The display takes weapon enchants, and draws yours beside a buff in a fight? | forever | YES: Rockbiter drawn beside Water Shield all through a fight, but with the weapon's own picture: the enchant's is now put over it | qff76, shot 131131 |
| Q26 | Is what's on your weapon readable in a fight? | forever | YES: plain in a fight, on, its time left and its picture | qe664 |
| Q27 | With a match's rules on: your weapon's icon stays up alone, your buffs go, both back after? | forever | YES: Rockbiter alone 3 s after the rules came on, both back after; the icon that lingered in qcc55 is gone in time | qe664, shot 130222 |
| Q28 | Probe: a picture in the timer's text that blanks above a time (a friend's recast would hide itself)? | forever | YES: drawn under its time, blank over it, in a fight and in a match, where the time is secret to us. The change itself, live, not watched | qcc55, shots 123916, 123942, 123948 |
| Q29 | Does the game's display still draw a buff with a match's rules on? | forever | YES | qcc55, shot 123916 |
| Q30 | Any call of the display refused, blocked or erroring? | forever | NO: 0 errors, 0 blocked | qcc55 |

Plan tree: Q23 no -> the shots and the asked line say whether the game drew it elsewhere or not at all. Q24 no -> the cast
event's name or time is off: logged. Q25 no -> weapons stay out of fights, buffs keep working (their own pcall). Q26 yes ->
a weapon running out in a fight could be read live. Q28 yes -> build it, and the tip's "until its old end" goes; no -> stays.
Q29 yes and Q28 yes -> buffs could show in matches too: a new plan. Q29 no -> weapons only there, as built.

## Reevaluation before run 7
- Broke: that Buff running out can only work where buffs are readable. The user asked why it's never up in fights; the game's own display can draw a buff it won't let us read. And a match hides buffs, not weapon enchants (Q20), so hiding both there was too much.
- Unknown: Q23 to Q30. Not in this run: Q22 (a Retail rogue), a real match (the rules are forced on instead), poisons and oils, an off hand.
- Covers: step hands (hands off, 15 s): Q27, Q29, Q30. Step fight (one fight, one cast): Q23 to Q26, Q28, Q30. If a weapon is bare, hands checks its gray icon and Q25 stays open: the step asks for a stone or an oil first.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 11 qcc55 | 2026-12-29 | buffending hands fight | Q23, Q24, Q28, Q29, Q30 (9 pass, 1 fail, 0 errors) | The fail is real: with the row up for one, another's icon didn't fade till the pass's next whole look (New buff too). Fixed in Frames.lua ns.RedrawNewBuffs; the bench ran with a fade time of 0 and couldn't see it, now it has real frames and fades. Q25 to Q27's other half: no stone or oil at hand. |

## A friend's recast in a fight (2026-12-29)
Built on Q28: each tracked buff (the six soonest) has a group of its own in the game's display, dressed out of the fight with
its picture and timer as one text that's blank over the time it's shown at. No group, or refused: as before, till its old end.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q31 | A buff in its own group: picture, timer, size and place as the row's? | forever | YES within 2 px: in its place, Rockbiter with its own picture. 33 px to the row's 35 at 37; now asked for at 39, by the two sizes measured (not shot since) | qff76, qc76b shots 131957, 132006 |
| Q32 | Recast with nothing telling us: gone at once, and back by itself as its time is under the limit again? | forever | YES: gone 2.6 s after the cast at the latest, back by itself at 11.1 s (limit 8 s in), Rockbiter up all along | qff76, shots 131135, 131143 |
| Q33 | What six groups cost to make and dress | forever | 4.85 ms for two groups made and six dressed, once, out of a fight | qe664 |

Plan tree: Q31 off by some pixels -> fix the text's anchor from the shot. Q32 stays up -> the button keeps its first rule: make the group
anew. Never up -> the text's format refused: the log line says so. Q33 over 20 ms -> one group a frame. Q25 to Q27's halves: a weapon with an imbue, both steps.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 12 qe664 | 2026-12-29 | buffending hands friend | Q26, Q27, Q33 (7 pass, 0 errors) | Q25, Q31, Q32: the test's fault. This account has the buff row's default Show in (In combat, Enemy targeted), so the whole row was up in the fight and the display rightly wasn't; the checks passed all the same. Now the step hides the row itself, and passes only with the display up and every icon of the row faded. |
| 13 qff76 | 2026-12-29 | buffending friend | Q25, Q32, half of Q31 (5 pass, 0 errors) | The size, and the enchant's own picture: found in this run's shots, the bench can't draw either. |

## Reevaluation before run 10
- Broke: that a picture in a text is as big as asked for, and that the game's display draws an enchant with the enchant's picture (it's the weapon's).
- Unknown: whether both now look as the row's do (Q31). Nothing else in fights on Forever. Not in this run: Q22 (a Retail rogue), a real match, an off hand.
- Covers: step look, one hit on something, no cast: a shot of the row's own two before, one of the display's in the fight, to compare by pixels.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 14 qc76b | 2026-12-29 | buffending look | Q31 (3 pass, 0 errors) | The last 2 px, corrected by the numbers: glance at it in the next run that has a fight, none for it alone. |

## Only if you can cast it (2026-12-29, Tools/buff-castable-plan.md)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q34 | A buff you can't cast: gray with the switch off, gone with it on; one of yours stays gray? | forever | YES, all three | qd785 |
| Q35 | A spell's picture by its name in small letters, as a player types it? | forever | YES: Attack and attack both 135145; Thorns nil | qd785 |
| Q36 | The switch on the page: fits, covers nothing, the chip's name gray, the picture empty? | forever | YES: one line, covers nothing, name gray, picture empty | qd785, shots 220943, 220945 |

Plan tree: Q35 no -> the name asked for as the game writes it (kept from the aura or the spell ID), else the switch is wrong for a typed name.
Any class, hands off. Not covered: Retail (its GetSpellTexture by name untested); a spell learned while playing (offline only).

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 15 qd785 | 2026-12-29 | buffending castable castpage | Q34, Q35, Q36 (7 pass, 0 errors) | Nothing on Forever. Might of Stormwind showed beside the gray Thorns for the first look: a buff of the city's, not ours to explain here. Retail not run. |

## One list, and long buffs only if castable (2026-12-31, mock Tools/buff-list-mock.src.html)
Papyrus, 2026-12-30: "only if castable" for the general long buffs too, and the page is confusing. Always and Never are one list on the page
(saved as before, nothing to migrate), each buff's settings in its own row; buffEndingCastable, off to start.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q37 | A long buff on no list: the switch on leaves the ones you can cast, and lets the others go? | forever | YES: Mark of the Wild stayed, Well-Rested went | qc212 |
| Q38 | The list on the page: icons, names and what's set drawn right, an open row's settings inside its box, nothing covered? | forever | rows, icons, pale ones, adding: YES (three shots). An open row ran under the window's end: the page now goes down to it: YES | q4940, qc212 |
| Q39 | A row switched off is Never and closed, on again with all it had, in the same place? | forever | YES | q4940 |

Plan tree: Q37 a buff of yours goes -> its aura's name isn't its spell's: match by the aura's spell ID as well. Q38 by the shots.
Not covered: Retail (its GetSpellTexture by name is untested still).

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 16 q4940 | 2026-12-31 | buffending longcast listpage | Q39, most of Q38 (8 pass, 4 fail) | Q37: run on a flight path, where nothing shows by design; the step now asks to land. The page's one fail was the test's: "+1" is part of the row's own line. |
| 17 qc212 | 2026-12-31 | buffending longcast listpage | Q37, Q38 (13 pass, 0 errors) | Nothing on Forever. Retail not run. |
