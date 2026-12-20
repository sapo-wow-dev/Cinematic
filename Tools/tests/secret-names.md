# Secret frame names: test ledger
Goal: know which frames can really answer a secret name, so the guards (audit 2026-12-19) are proven needed and complete.
Code: Checks.lua (ns.Name, ns.DebugName), FadeDetached.lua, Frames.lua, FrameGuess.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does any frame or region answer a secret GetName / GetDebugName out of a fight? | forever | YES, GetDebugName only: 111 of 18486 frames' parts (62180 regions swept); GetName 0 | run 1 calm |
| Q2 | And in a fight? | forever | YES, GetDebugName only: 21; GetName 0; 504 locked, not asked | run 1 fight |
| Q3 | Whose are they, on UIParent, ignoring parent alpha? | forever | Of the 81 listed (all 21 fight, 60 of 111 calm): none on UIParent; ignoring parent alpha also answers secret. Calm: EllesmereUIUnitFrames target/focus/boss textures, damage meter. Fight: BuffFrame, buff icon viewer, nameplate debuffs, combat text, damage meter, EllesmereUI target | run 1 lines |
| Q4 | Does a fight with CineMode on raise any name error now? | forever | None: 0 errors, 0 blocked (about 18 s of fight) | run 1 error counts |

## Plan tree
Secret ones found on UIParent -> the frame scan fix (N1-N3) is needed; check their owners against Support/.
Secret ones found only as parts under other addons' frames -> FadeDetached's case; nothing more to build.
None found -> the player's parts are likely MiniAuras' (not installed here): rule stays proven by their log; ask to install MiniAuras only if a second report comes.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-20 | `/cine debug secretnames` (qb3e2, Forever 71542, level 43 druid, EllesmereUI + unit frames, no MiniAuras) | Q1-Q4; 2 pass | none. Branch taken: parts only, FadeDetached's case; no secret top-level name seen, so N1-N3's guards are caution only |
