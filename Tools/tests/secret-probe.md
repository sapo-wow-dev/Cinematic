# Secret values probe: test ledger
Goal: settle the Group C sites and the NOT KNOWN list of Tools/secret-guard-review.md with ONE run (a dungeon and a battleground). A probe: counts and read-backs only, nothing fixed, no setting changed.
Code: Dev/SecretProbeTest.lua (`/cine debug secretprobe`), Dev/TestSteps.lua (new need `instance`), offline replay Tools/offline/secretprobe.lua
Client: Forever, Dev build, gamepad UI off (the test's gate), CineMode ON (the test turns it on and back), plates on (the kit's crowd setup, put back)

## What we knew first (known.py, engine rules, API docs, logs, memory, 2026-12-16)
- API docs (Tools/engine/api/forever.txt): UNIT_SPELLCAST_* castGUID is `SecretWhenUnitSpellCastRestricted`; the other unit events (UNIT_FACTION, THREAT, TARGET, HEALTH, INVENTORY, PET, LEVEL) and NAME_PLATE_UNIT_ADDED/REMOVED carry no secret flag. The docs say what the game MAY do; no log says what it DID for them.
- Rule `retail.events.secret-unit-arg` (retail only, a dungeon fight, recorder): an event's unit arg came secret, event unknown. Nothing on Forever, nothing for battlegrounds.
- Rule `forever.tooltip.lines-secret-in-instance` + ledger tooltip-instances.md Q7: MOB tooltip lines, colors, unit, guid are secret in a dungeon. Friendly plate and chat tab tooltips: not tested.
- Rule `forever.loot.c-loothistory-fields`: untested in a real group. No log of the names' secrecy.
- CVar writes: rule `forever.softtarget.cvars-protected-combat` (flagged secure ones only; ours are not those), `forever.gamepad.keeps-centered` (gamepad on only). No log of a refused write in the restore paths' CVars in a fight or instance.
- Bubbles: no rule, no log.

## Questions
| # | Question | Group C site it decides | Client | Answer | From |
|---|----------|-------------------------|--------|--------|------|
| Q1 | Is the unit argument of NAME_PLATE_UNIT_ADDED/REMOVED (and FORBIDDEN_), UNIT_FACTION, UNIT_THREAT_SITUATION_UPDATE, UNIT_TARGET, UNIT_HEALTH, UNIT_INVENTORY_CHANGED, UNIT_PET, UNIT_LEVEL, UNIT_AURA ever secret in a dungeon / a battleground, in and out of a fight? | Group B's premise; the RegisterUnitEvent("player") swaps | forever | open | run 1 |
| Q2 | Are castGUID / spellID / SENT's target of the player's UNIT_SPELLCAST_* events secret, in and out of a fight? | Frames.lua 6907-6982 (castID, sentID compares), Visions/QuestMobs.lua 705/717 (`aimed.id`) | forever | open (docs say it may be) | run 1 |
| Q3 | Are the line texts and colors of a tooltip over a friendly player / friendly NPC / the chat tab secret? | UI/Chat.lua DropTabHint (already guarded: how far the guard reaches) | forever | open | run 1 |
| Q4 | Bubble: with its top readable, are text, text left and first point also readable? | UI/Bubbles.lua 657-664 (K1), 746-754 (K2) | forever | open | run 1 |
| Q5 | Are C_LootHistory player names secret, and does using one as a table key error? | Visions/RollWindow.lua 457, 846, 853, 903, 980 | forever | open | run 1 |
| Q6 | (extra) Plate UnitName / UnitGUID, friend and enemy, in and out of a fight: secret? | source of a secret string for Q7; feeds the unit-read sites | forever | open | run 1 |
| Q7 | Which operations error on a real secret string: `==`, `~=` nil, `:find`, `#`, `..`, key read/write, format, GetNamePlateForUnit(secret), UnitExists/UnitName(secret)? | the "unknown family" (Effects 1496, 6466; PlateRowLook 352; PlateSleep 240; PlateCastStyle 2037; AddonSupport 823...) and every event unit guard | forever | open | run 1 (needs a secret string from any source) |
| Q8 | Does SetCVar ever refuse or read back different for the restore paths' CVars (Sound_AmbienceVolume, the test_cameraTargetFocusEnemy* three, Sound_Master/SFXVolume, Sound_EnableSoundWhenGameIsInBG, the two Camera accessibility ones), out of a fight and in one, in an instance? Any ADDON_ACTION_BLOCKED? | CombatSoundRules 112-125, RangeLooks 2913, Camera 646, ShoulderCam 5976 | forever | open | run 1 |

Also settled by running it (not Group C): whether the probe's own collectors cost anything (none per frame: counters, a 0.5 s sampler).

## Plan tree
Every answer is a count, so there is no branch to build for: a Q with its place seen answers yes (n secret > 0) or no (0 of n). The run asks what it can at once: the dungeon and the battleground both, every guarded event, tooltips of every unit kind, bubbles, loot, plate names, CVar writes, and the battery of operations on whichever secret string turns up first. Not answerable offline: the game decides.
- Q1 secret: add the guard (Group B holds) / the unit kinds that come secret tell which sites need it. 0 of n: the guards stay as insurance, no new work; RegisterUnitEvent swaps are free to do.
- Q2 castGUID secret: Frames.lua castID/sentID compares and QuestMobs `aimed.id` get a Readable skip. Plain: no fix, close the line in NOT KNOWN.
- Q4 top readable with text/point secret > 0: Bubbles K1/K2 need their own Readable. All 0: no fix.
- Q5 secret names: RollWindow keys need a guard (a skip, not a substitute). Plain: no fix.
- Q7: which operations error decides the guard's form: `==` erroring means every unit-arg handler needs `issecretvalue` first; `GetNamePlateForUnit(secret)` erroring means the unknown family needs it too.
- Q8 refused/different: keep the saved value unless the read-back matches (cvarputbackmatrix style test). Never refused: no fix, close the line.
- A place or a source never reached (no bubble, no friendly tooltip, no loot, no fight, no cast) is logged "NOT ANSWERED, <what was missing>" at the end of each place; those few go into ONE more run, named then.

## What the user does
Go into a dungeon or a battleground (either first; the test starts where they are and asks for the other after). In each: fight, cast, move about, hover the mouse over friendly players and NPCs, `/say` once if possible. It ends by itself after 2:30 once they fought and cast, or at "Done here". Nothing else; every probe is passive or an own-value CVar write (the value it read, nothing changes).

## Offline
`python -I Tools/offline/run.py Tools/offline/secretprobe.lua` (both orders, secret stand-ins on every source, none anywhere, CineMode and the off switches put back, collectors off after). `Tools/offline/teststeps.lua` for the new `instance` need. Limit: plain Lua 5.1 cannot make `==` against a string error, so a Q7 `==` line can only come from the game.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
