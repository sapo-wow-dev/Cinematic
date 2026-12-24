# Name color pulse: test ledger
Goal: find why a fighting mob's name and ring pulse red/orange (video 2026-12-23 07-51-58, Timber Wolf, CineMode on)
Code: Plates/PlateParts.lua:696 (PaintName), Dev/NameColorPulseTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does UnitSelectionColor (plain/extended) of a fighting mob flip red <-> orange? | forever | open | video: name + ring in step |
| Q2 | Does it follow UnitThreatSituation or UnitSelectionType? | forever | open | video colors are (1,.5,0)/(1,0,0), not the threat golds |
| Q3 | Who writes our name text's color on each flip (caller)? | forever | open | hooks in run 1 |

## Plan tree
Q1 (rabbit: no flip) yes -> the game's own color (ring too): nothing of ours pulses; decide whether to hold the name color. Q1 no, our text flips -> read the caller lines, fix that writer.

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|-----------|
| 1 | 2026-12-23 | namepulse (qa242) | against a Rabbit (reaction 4, yellow 1,1,0) in a 12 s fight: UnitSelectionColor, our name text and the game's reads never changed; no pulse. Threat 3 throughout. | The wolf's pulse not reproduced: wrong mob, and the user says it happens OUT of combat in melee range |
| 1 | 2026-12-23 | namepulse (q15eb) | nothing: stood in melee range, auto-attack off, target static red (sel 1,0,0 for 47 samples, no writes) | the user then said the pulse happens out of combat AND out of melee range: the run didn't have that state |

Finding after run 1 (user): the pulse is out of combat, out of melee range, with auto-attack on. Not threat, not combat.
Run 2 asks: idle (out of range, attack off) vs attack on at the same spot, same samples, callers of each write.
| 2 | 2026-12-23 | namepulse (qf77f) | nothing: out of range, but the attack state read errored (IsCurrentSpell 6603), so we never knew auto-attack was on; boar static yellow, 72 samples, no flips | test bug: attack state unknown |
| 3 | 2026-12-23 | namepulse (q28da) | auto-attack ON confirmed (events + IsCurrentSpell), out of range, out of combat, neutral boar: sel/our name/bar constant 1,1,0 in 72 samples, no flips, no writes. Out-of-range + attack-on does NOT reproduce it. | what triggers it in the video: damage numbers there = real melee combat |

## Reevaluation before run 4
- Broke: assumed threat / combat / out-of-range + auto-attack would trigger it. Runs 2 and 3 (out of range, out of combat, attack ON confirmed) showed constant 1,1,0 in every read and on screen; nothing writes the colors.
- Unknown: does it depend on CineMode (the video was CineMode on; runs 1-3 were on too, but never compared with off)? Does the ring under the mob change while the name doesn't? Does a mob that is really fighting (hostile, moving) flip, which the neutral boar can't show?
- Covers: run 4 samples + shots in CineMode on and off, attack off then on, whole-screen shots for the ring. It can't cover a mob that is truly fighting us (no combat in these states): the user's answer on what the wolf was doing decides a run 5.
| 4 | 2026-12-23 | namepulse (qc2db) | CineMode on/off x attack off/on, hostile Forest Spider: sel/our name/bar constant 1,0,0 in every phase, incl. a real fight (CineMode off, combat=true threat=3, 31 samples). CineMode off has no plates at all (nameplateShowEnemies=0). No pulse in the reads or the shots. | a NEUTRAL mob (the video wolf: yellow at rest) being pulled and fought in melee, never sampled |
| 5 | 2026-12-23 | namepulse (q9750) | neutral boar pulled and fought in melee, CineMode on: name (ours) and UnitSelectionColor constant 1,1,0 over 63 fight samples; plate bar went to the threat red 1,0.27,0.04 and the ring under the boar read red-orange (176,44,28 / 172,42,26 in two shots) and stayed there. No pulse, name never took the ring color. | why the video name followed the ring and pulsed: not reproducible with these settings |
| 6 | 2026-12-23 | namepulse (q9d4c) | out of range, auto-attack ON confirmed (events), out of combat, then pulled: still a Stonetusk Boar (no wolf near), sel/our name constant 1,1,0 in 39 out-of-range-attack samples; bar went threat red 1,0.27,0.04 in the fight, constant. No pulse, no name write. | The user says it happens with auto-attack on; not found in our code, Blizzard UI code or the CVar list; engine-drawn ring. |
