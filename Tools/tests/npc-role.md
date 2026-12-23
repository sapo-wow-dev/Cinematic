# NPC role without talking: test ledger
Goal: tell a trainer from a quest giver whose title merely says <Engineer> (Jhordy Lapforge, Gadgetzan), so the Professions / Trainers kinds don't catch him.
Code: Plates/PlateGuild.lua (ns.TitleKinds, SERVICE_KINDS), Visions/QuestGlow.lua (CursorOf, ns.UnitQuestGiver), Dev/NpcRoleTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the unit cursor (SetUnitCursorTexture) over a plate say "Trainer" for a trainer? | forever | open | no rule; rule forever.plate.quest-cursor covers the Quest cursor only |
| Q2 | What does it say over Jhordy (quest giver, title <Engineer>)? | forever | Quest (UnableQuest out of range): not Trainer | run 1 (q9953) |
| Q3 | Does C_TooltipInfo.GetUnit carry any role field beyond the lines? | forever | NO: dataInstanceID, guid, healthGUID, lines, type; a line has leftColor, leftText, type | run 1 |
| Q4 | Does any UnitNPCFlags / UnitIsTrainer-like global exist on Forever? | forever | NO, all nil | run 1, rule forever.npc.role-not-readable-by-flag |
| Q5 | While talking to a TRAINER (run 1 talked to Jhordy: Gossip=3 only, 0 options, GetTrainerType 0): which events, which interaction types, gossip option icons, C_Trainer.GetTrainerType say "trainer"? (for a learn-on-talk fallback like lowLevelGivers) | forever | open | APIs listed in api docs, nothing tested |

## Plan tree
Q1 yes -> a Trainer kind by cursor (as Quest givers), titles only for kinds the cursor can't see. Then need: does it hold out of range (UnableTrainer), and for an NPC that is both (Quest wins?) -> Q2 and the talk step answer it.
Q1 no -> learn on talk: remember the npc id when TRAINER_SHOW / the interaction type says trainer (Q5), title words stay for the rest.
Both probed in run 1.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-22 | npcrole q9953 | Q2, Q3, Q4 | Q1, Q5: no trainer plate in range and the one talk was Jhordy, not a trainer (my prompt asked for a trainer; the step took any talk). Fix: step 3 only counts a talk with an NPC whose plate showed Trainer or whose title says trainer, else says so; needs a place with a trainer (Tanaris is the setup used; Gadgetzan has none in view). |
| 2 | 2026-12-22 | npcrole plates talk back qb9ea | Q1 partly: Jhordy in range = Quest cursor; Master Engineers (Nixx Sprocketspring, Buzzek Bracketswing, titles "Master Goblin Engineer" / "Master Engineer") = UnableSpeak (not Trainer); NPCs with no title/service = Point | Q1 for a confirmed trainer, Q5: the talk step waited for a TRAINER event, the user talked to a Master Engineer and it never ended (their issue report, skip). Test bug: a trainer's talk may open as gossip first. Fix: every talk read as it opens (GOSSIP_SHOW / TRAINER_SHOW / MERCHANT_SHOW), user clicks Done. |
| 3 | 2026-12-22 | npcrole plates talk back qebdb | Buzzek Bracketswing <Master Engineer>: GOSSIP_SHOW + interaction Gossip=3, 0 gossip options, 0 quests, GetTrainerType 0, no TRAINER_SHOW: not a trainer. Cursor Speak. | Q1/Q5 for a REAL trainer: none was in range; not probed again (run 4 would need a reevaluation). Title text can't separate them: our own logs show Classic's real profession NPCs titled <Journeyman Blacksmith>, <Superior Herbalist>, <Master Gnome Engineer>, <Fisherman>, <Cook> next to quest givers titled <Engineer> / <Master Engineer>. A "trainer or master" title rule would hide real trainers. |
