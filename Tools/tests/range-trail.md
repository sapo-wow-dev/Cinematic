# Range trail: test ledger
Goal: a dotted trail from the target to you that fades once you're in range (Discord "Range indicator", 2026-12-01)
Code: Visions/RangeHint.lua (steps), Visions/RangeLooks.lua (every look), Options.lua (Settings > look tabs); test Dev/RangeHintTest.lua steps looks, plateline (proven); offline Tools/offline/rangelooks.lua
Plan: Tools/range-looks-plan.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can we READ the target plate's screen spot? | all | NO | rule all.plate.position-unreadable |
| Q2 | Does a Line anchored start=plate, end=under you draw and follow the plate? | forever | NO on Forever: a line on a plate may only depend on that plate (our frame, UIParent, WorldFrame refused, either order; no player plate exists). Both ends on the plate draw and follow it | runs 1-2 qb780 q5456, rule forever.plate.line-end-not-ours |
| Q3 | Does a repeated dot texture on a Line give a dotted line? | forever | calls accepted; the dotted lines never drew (their ends were refused), look still unseen | run 2 |
| Q4 | Can the line's length be read (even dot spacing)? | forever | NO: width reads 1, GetLeft errors once on a plate | run 1 qb780 |
| Q5 | Do frames anchored only to the target plate's health bar (brackets, dots, underline, veil, name copy) draw there? | forever | YES: hung, no anchoring error; brackets, dots, underline, veil and the name copy drew on the plate (name copy uncut over the game's cut name: fixed, sides on the name's) | run 3 qa5fa |
| Q6 | Camera breathes / leans: zoom steps and focus strengths change and come back? | forever | lean: up to 0.5/0.4 out of range, 0 in range, yours back after (yes). Breathe: at max zoom (15.2) the step out did nothing and the step in brought it to 13.5: fixed (back to the saved zoom) | run 3 qa5fa |
| Q7 | Screen edge layers: why did orange edges show in shots with no edge look on (name warms group), and no letterbox bars ever show? | forever | OURS: a texture with SetGradient ignores SetAlpha on Forever (warmTop/flashTop read 1.00 with their looks off): rule forever.texture.gradient-keeps-alpha; fixed (strength in the gradient, Hide for none). Letterbox bars do size (162/54 px) | run 4 qad1f |

## Plan tree
Q2 yes -> trail = Line from plate to under you, fades in range (Range Hint's spell check); then need Q3/Q4 (same run), and plate gone (offscreen / no plates) falls back to the under-you trail.
Q2 no -> the under-you trail + ripple (mockup 2026-12-02).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-02 | qb780 rangehint (plateline) | Q4; Q2 for our own frame (no) | Q2 other ends, Q3 look: the test only tried one end (our frame); run 2 tries five |
| 2 | 2026-12-02 | q5456 rangehint (plateline) | Q2 NO (five ways) | Q3 look: only matters for a build; plan tree takes the "no" branch |
| 3 | 2026-12-02 | qa5fa rangehint (looks) | menu 4 tabs clear; Q5 yes; lean yes; breathe bug | marks ~3 px (texture padding: sized up x3); ripples and flash over before the paced shot (1.5 s wait: slowed x5 in the test); Q7 |

Run 4 note (budget): run 4 because run 3's shots showed the marks too small, the one-shots missed by the shot pacing, and edge layers that didn't match the settings (Q7). It now also logs every edge layer and CineMode at each shot, so Q7 is answered in the same run.
| 4 | 2026-12-02 | qad1f rangehint (looks) | Q7 (gradient alpha); nameplate ripple seen; arc dots seen; camera back to zoom | first group dark (looks stopped before Range Hint's first check: fixed); edges again after the gradient fix -> run 5 |

Run 5 note (budget): run 5 because run 4 found our own edge layers stuck on (engine rule above) and the first group not starting; both fixed, both covered offline; run 5 is the confirm run.
| 5 | 2026-12-02 | q8eba rangehint (looks) | edges: warm, flash, focus pull, letterbox, top glow each on only when ticked (layers logged hidden when off); first group starts; trail dots, ripple under you seen; lean up/down/back | breathe: you were at full zoom (15), so it had nothing to ease back (untested); arc trail not seen in its 3-step shot (not known why); trail chevrons pointed down (flipped after, untested); lean wrote its setting every frame, 131 console lines (now only per 0.02 step, untested) |
| 6 | 2026-12-02 | qdac2 rangehint (rangelooks) | chevron trail points up; arc trail shows (3 dots, 1 at 1 step); breathe eases 11.0 -> 12.5 and back to 11.0; lean throttled (one console line per write) | none open in game; every look seen working on Forever. Retail untested |
| 7-9 | 2026-12-02 | qed17, qf8d1, q5273/q2197/qf6e7 | Shape unlocks with Trail; Range Vision moved to Visions (page, tabs, hubs, off gate, CineMode-on Test 24/24); Load Visions off: none of it made, pages gone, back on: back (29/29) | none. Found on the way: /cine report errored with Visions out (fixed, known.lua slash-leftout-unnamed-call); loadparts' menu check ran in a fight (now waits) |
| 10-12 | 2026-12-02 | qa675, q3a92 | Range Look Style: every palette opens its look, each preview draws its own look only, own color and page-off on the screen, letterbox feather; qa675 found the flash page losing its place (fixed: box under the picker); q3a92 91/91 with the faster step (77 s, was ~3.5 min) | Camera breathes' Speed in game (needs a target: offline only so far) |
| 13-15 | 2026-12-02 | qa509, q4cd5, q0360 | Click line: press 0.064 s before the target change, streak drawn and gone, facing readable; Melee range: Bash in Cat Form answers plainly (45 out / 2 in walking, 31 in in the fight); q4cd5 found the preview's jump ran past the moment asked (fixed); Click line's preview draws its streak | Click line's turning nudge seen only offline (the run didn't turn); melee order fix (known range first) offline only |
| 16-19 | 2026-12-05 | q861f, q2d99, qf92b, qba13 | Trim (Mark, Arc, ripple tick, four edges gone; Ripple a choice, Vignette, Line list, new Lightning): ripple 3 rings in 3 s, driver rests between, one more coming in; vignette 8 pieces out, none in; lightning leader, strokes, gone; lists exact. Letterbox late start: the game and Range Hint answer on the first frame; the start was hidden under CineMode's own bars (36 px), the user's find; now from their inner edge, seen at once (qba13). A fight's start asks the Show in row at once | partsoff and friend expectations were stale (fixed); clickclear and clickbeams stuck: friend left a heal picked (put back now); the clicked-then-pulled case (way 3) only on full runs |
| 23 | 2026-12-05 | q2511 | lookstyles 67/67: every palette lit and opening its look, the trail drawn in its own color, the letterbox feather, page off back to the mark's color. Cause of 20-22's fails: the player's Under you, Screen edge, Camera and Click look tabs were switched off (saved false); the step turns every look tab on now (put back after) | Camera breathes' Speed: no target this run, offline only |
| 20-22 | 2026-12-05 | qd70c, q80dc, q9310, qda23 | Range Hint Style's Shape and Line gone, the mark the spell's icon: Edit Mode's sample the spell icon (qd70c, texture 134400); the Spell icon page has no Shape or Line rows, its preview draws the icon (136033); old saved shapes migrated (offline) | lookstyles: 6 palettes greyed (IsEnabled false, OnClick never ran) and the trail not drawn on the screen (alpha 0, white) even after the menu's refreshes (qda23); passed in q861f. Not known why: being reproduced offline |
