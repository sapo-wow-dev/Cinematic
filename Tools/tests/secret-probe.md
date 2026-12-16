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
| Q1 | Is the unit argument of NAME_PLATE_UNIT_ADDED/REMOVED (and FORBIDDEN_), UNIT_FACTION, UNIT_THREAT_SITUATION_UPDATE, UNIT_TARGET, UNIT_HEALTH, UNIT_INVENTORY_CHANGED, UNIT_PET, UNIT_LEVEL, UNIT_AURA ever secret in a dungeon / a battleground, in and out of a fight? | Group B's premise; the RegisterUnitEvent("player") swaps | forever | YES for a dungeon: 0 of 119 secret (fight included); UNIT_LEVEL did not fire; battleground NOT seen | run 1 (q6f28), rule forever.events.unit-args-plain-in-dungeon |
| Q2 | Are castGUID / spellID / SENT's target of the player's UNIT_SPELLCAST_* events secret, in and out of a fight? | Frames.lua 6907-6982 (castID, sentID compares), Visions/QuestMobs.lua 705/717 (`aimed.id`) | forever | PLAIN: castGUID and spellID of own casts 26 of 26 plain, in a fight too; SENT's target name SECRET 5 of 5 | run 1, rule forever.spellcast.player-castguid-plain |
| Q3 | Are the line texts and colors of a tooltip over a friendly player / friendly NPC / the chat tab secret? | UI/Chat.lua DropTabHint (already guarded: how far the guard reaches) | forever | Friendly player / NPC / no unit: PLAIN. Enemy NPC: all secret (as the old rule). No plate-owned and no chat tab tooltip met | run 1, rule forever.tooltip.friendly-lines-plain-in-dungeon |
| Q4 | Bubble: with its top readable, are text, text left and first point also readable? | UI/Bubbles.lua 657-664 (K1), 746-754 (K2) | forever | open: no chat bubble in the 53 s | run 1 |
| Q5 | Are C_LootHistory player names secret, and does using one as a table key error? | Visions/RollWindow.lua 457, 846, 853, 903, 980 | forever | open: the loot history was empty (no roll) | run 1 |
| Q6 | (extra) Plate UnitName / UnitGUID, friend and enemy, in and out of a fight: secret? | source of a secret string for Q7; feeds the unit-read sites | forever | Enemy plate UnitName/UnitGUID SECRET 27 of 27 (14 out of a fight); friendly plain 12 of 12 | run 1, rule forever.plate.enemy-name-guid-secret-in-dungeon |
| Q7 | Which operations error on a real secret string: `==`, `~=` nil, `:find`, `#`, `..`, key read/write, format, GetNamePlateForUnit(secret), UnitExists/UnitName(secret)? | the "unknown family" (Effects 1496, 6466; PlateRowLook 352; PlateSleep 240; PlateCastStyle 2037; AddonSupport 823...) and every event unit guard | forever | ERROR: ==/~= string, <, :find, #, :lower, table key (read, write, rawget), GetNamePlateForUnit(secret), UnitExists, UnitIsPlayer, UnitGUID. OK: == nil, ~= nil, type, tostring, .., format, boolean test, UnitName (nil) | run 1, rule forever.secrets.string-operations-tainted |
| Q8 | Does SetCVar ever refuse or read back different for the restore paths' CVars (Sound_AmbienceVolume, the test_cameraTargetFocusEnemy* three, Sound_Master/SFXVolume, Sound_EnableSoundWhenGameIsInBG, the two Camera accessibility ones), out of a fight and in one, in an instance? Any ADDON_ACTION_BLOCKED? | CombatSoundRules 112-125, RangeLooks 2913, Camera 646, ShoulderCam 5976 | forever | NEVER REFUSED in a dungeon: 9 CVars x (out, fight) all returned true and read back the same; 7 of Cinematic's own ambience writes read back as written; no BLOCKED | run 1, rule forever.cvar.restore-writes-not-refused-in-dungeon |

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
| 1 | 2026-12-16 | q6f28 `secretprobe` | Q1 to Q3 and Q6 to Q8 for the DUNGEON (The Hall of Thanes, 53 s: fought, cast, hovered a friendly player, NPC, an enemy) | Battleground: you skipped it (not in one), so Q1/Q3 are dungeon-only. Q4 bubbles: nobody spoke. Q5 loot: no roll in the history. Q3 plate-owned friendly tooltip and chat tab tooltip: not met (every tooltip owner was UIParent or PlayerFrame). UNIT_LEVEL did not fire. Gamepad UI on untested for Q8's two Camera CVars |

## After run 1: what a run 2 would be for (only if you want these closed)
- A battleground (Q1, Q3, Q6 there), a bubble (stand by an NPC that talks, or /say once: Q4), a group roll (Q5), a hover over a friendly PLATE and the chat tab (Q3). Nothing else is open. Everything probed changed no setting.
- Improvement for the test (run 2, `--why missed-state`): the box could say "hover the chat tab" and count a tooltip owned by a plate; Done here at 53 s was early because bubbles and loot were not in the Missing list's auto-end; both stay optional.

| 2 | 2026-12-16 | qb425 `secretprobe 1 3` | Dungeon again (Stormwind Stockade, level 42 druid, 50 s): same answers as run 1 (123 unit events 0 secret; castGUID plain 67 of 67; enemy NPC tooltips secret 15 of 15; enemy plate name and GUID secret 52 of 52; 9 CVars never refused; Q7 battery identical). 0 errors, 0 blocked | Nothing new: the user pressed Done here at 50 s. Still open: chat tab tooltip, bubbles, loot names, friendly plate tooltip, UNIT_LEVEL |
| 3 | 2026-12-16 | q2e1c `secretprobe 1 3` | Dungeon (party, 150 s, ended by itself). Q5 ANSWERED: loot names PLAIN 94 of 94, usable as table keys 94 of 94 (12 sweeps, 16 loot events). Q1 again 0 secret in ~1,700 unit events (UNIT_AURA, HEALTH, TARGET, THREAT, INVENTORY, plate ADDED/REMOVED); Q2 castGUID/spellID plain, SENT target secret 31 of 34; Q3 friendly player lines plain, friendly NPC partly secret (64 of 176 lines, 88 nil), enemy NPC all secret; Q6 enemy plate name/GUID secret 226 of 226; Q8 never refused; Q7 battery same as run 1 | Still open: Q4 (no bubble), Q3 friendly PLATE tooltip (friendly tooltips came, 0 owned by a plate) and chat tab tooltip (not hovered), UNIT_LEVEL/FACTION/PET/FORBIDDEN_* (no event). Errors: 4 kinds in Blizzard_PrivateAurasUI (lines 408, 617, 636, 667), no Cinematic line in them, owner not known |

## OPEN BEFORE A RELEASE (user decision 2026-12-16: "move on but take note before a release to check back")
The user can't do a full dungeon or battleground now. Nothing is fixed or queued. Before a release, check these back (run `/cine debug secretprobe 2 3` in a battleground, and `1 3` in a grouped dungeon with an NPC that talks):
- Q1, Q3, Q6, Q8 in a BATTLEGROUND: unknown. Group B swaps and the Group C plate sites are only proven for dungeons.
- Q4 bubbles and Q5 loot names: NOT a battleground matter (people don't /say there, no group rolls): a talking NPC and a group roll in a dungeon, or a city NPC for the bubble.
- Q3 friendly plate tooltip, chat tab tooltip: still unseen; hover them for a few seconds in any place.
- The step 2 box still asks for /say and a loot roll; drop those lines for the battleground before the next run. The queue entry q61b0 was removed; re-add with `--why new-question`. This session is at run 2; a run 4 needs the Reevaluation section.
- Run 3 (2026-12-16, `secretprobe 1 3`, dungeon only, user said "queue up the dungeon run"): the box now names a friendly NAMEPLATE hover and a chat tab hover, /say or a talking NPC, a loot roll; "Still unseen" lists a friendly nameplate tooltip (a tooltip owned by a plate) separately, and the report says NOT ANSWERED when friendly tooltips came but none from a plate. Closes: Q3 friendly plate + chat tab tooltip, Q4, Q5, UNIT_LEVEL. Battleground NOT asked. A run 4 needs the Reevaluation section.

## Run 4 (2026-12-16): the party-dungeon gaps, solo is enough (user: "i could do all those myself")
Adds to `secretprobe 1 3`: Q9 the unit token READ OFF the plates (plate.namePlateUnitToken, plate.UnitFrame.unit) secret or plain; Q1 rows for UNIT_DISPLAYPOWER (shapeshift) and CVAR_UPDATE (the CVar name; the probe's own own-value writes fire it); Q10 "NOT ANSWERED" lines for UNIT_DISPLAYPOWER / FACTION / PET / CVAR_UPDATE that did not come (FACTION: toggle the PvP flag; PET: summon or dismiss a pet); Q11 which features were ON (fadeInOnHostileCast, rare card, plate row looks, heal vision plates). Still the existing ones: bubble (`/say` once), friendly nameplate and chat tab hover. Offline replay: Tools/offline/secretprobe.lua (Q9, Q10, Q11 checks). hitaction (q9ee1) answered UNIT_COMBAT action: plain 6 of 6.

Run 4 result (q6b2f, 2026-12-16, `secretprobe 1 3`, solo dungeon, 68 s, 0 errors): Q9 plate.UnitFrame.unit plain 98 of 98; plate.namePlateUnitToken NIL 98 of 98 (Forever has no such field; code falls back to UnitFrame.unit). Q1 CVAR_UPDATE name plain 5 of 5; unit args plain again (UNIT_HEALTH 139, AURA 39, TARGET 18, plate ADDED/REMOVED 7 each, 0 secret); castGUID/spellID plain 62 of 62, SENT target secret 17 of 17; enemy plate name/GUID secret 98 of 98. Q11 features on: fadeInOnHostileCast true, rare card true, plate row looks false, heal vision plates false (so the castGUID compares and the Rare card's Spot ran with plain values; the row looks and Heal Vision plates did not run). NOT answered: UNIT_DISPLAYPOWER, UNIT_FACTION, UNIT_PET, UNIT_LEVEL (none fired), bubble, friendly NAMEPLATE tooltip and chat tab tooltip (not hovered), loot roll.
