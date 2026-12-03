# Visions: a page on with nothing picked costs what off costs (fix card)
Fix: eight Visions files listened, looped and read with their page off or nothing under it ticked: every player, all the time (plates, mouse, target, casts, auras, the combat log).
Found by: audit 2026-12-03 (Tools/inert-plan.md, the replay bench probe Tools/sim/inert.py)
Code: Visions/QuestTalk.lua (camMove.Track, plateWatch.Watch, QuestTalkLoopWanted, its events), Visions/HealVisionFrames.lua (HookUnitFrameUpdates, SyncEvents, PlateLayersOf, UpdatePlate, the cast closure), Visions/QuestMobs.lua (Listen, listen.Forget, the target icon's event), Visions/QuestItemButton.lua (Listening, its loop now timed), Visions/CardMoments.lua (Ticked, LinesWanted, SyncCardEvents), Visions/EmoteVision.lua (nameLink.Sync, nameLink.Relearn, Spotted, Stalking, GazeTargetChanged), Visions/CombatVision.lua (nearLook.Sync), Visions/QuestGlow.lua (its loop's plate and soft-target events, the givers' learning)
Clients: both
Base: da04082d2e661a91826bcf074e175c91050040a9

## Before / after
- Before: with Quest Vision, Heal Vision, Cards, Emote Vision off, or on with nothing ticked, their files still listened to plates, the mouse, the target, your casts and buffs, the combat log and the game's yellow lines, ran Quest talk's every-frame loop while the page was on, a near-a-boss look every frame in any dungeon, and reread the quest log on casts. Heal Vision's nameplate fade made garbage for every friendly player's plate on each health change and twice a second.
- After: each listens, loops and reads only while something under it is ticked (or it still shows something): nothing at all otherwise. Where something is ticked it works as before. Heal Vision's plate fade keeps the same layers and alphas, with each plate's lists reused (no closure or table per update in its own code).

## Who relies on the old behavior
- Players: no setting changes. Quest talk's loops now start with a talk (its camera look taken at the opening event and the open, Place's "moving?"). The quest mob answers start listening at the first ask (plates, tooltips' No wait for list, Quest Vision ticks) and stop at each settings change, every kept answer dropped then.
- Other features: ns.IsQuestMob / ns.QuestLogItems callers (Effects.lua plate rows, PlateParts.lua Quest Icon, TooltipParts.lua, QuestItemButton.lua): first ask turns the listening on. Heal Vision's CompactUnitFrame hooks: set at the first member faded.
- Tests that encode it: Tools/offline/questtalkloopmatrix.lua (loops on with Quest talk ticked and no talk), Tools/offline/quietloopsmatrix.lua (the item button's loop found as an update loop), Tools/offline/loopsoff.lua and Tools/offline/emoteeventsmatrix.lua (find Heal Vision's / Emote Vision's frame by events now listened to only when ticked).

## States (the matrix)
The part (talk, heal, mobs, item, cards, emote, near, glow, giver) and its state: off (page off), inert (page on, every tick under it off, Heal Vision's row rule empty), picked (one thing ticked). Left out is the replay bench's floor (Tools/sim/inert.py), not a cell: one offline load can't leave a part out and back.
Test: Tools/offline/inertvisionsmatrix.lua forever
Test: Tools/offline/inertvisionsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| inert-visions | part=talk state=off | * | loop=no plates=no timer=no |
| inert-visions | part=talk state=inert | * | loop=no plates=no timer=no |
| inert-visions | part=talk state=picked | * | loop=no plates=no timer=yes |
| inert-visions | part=heal state=off | * | unit=no group=no hooks=no |
| inert-visions | part=heal state=inert | * | unit=no group=no hooks=no |
| inert-visions | part=heal state=picked | * | unit=no group=yes hooks=no |
| inert-visions | part=mobs state=off | * | listen=no castread=no target=no |
| inert-visions | part=mobs state=inert | * | listen=no castread=no target=no |
| inert-visions | part=mobs state=picked | * | listen=yes castread=yes target=yes |
| inert-visions | part=item state=off | * | loop=no bags=no cast=no |
| inert-visions | part=item state=inert | * | loop=no bags=no cast=no |
| inert-visions | part=cards state=off | * | log=no mouse=no health=no lines=no |
| inert-visions | part=cards state=inert | * | log=no mouse=no health=no lines=no |
| inert-visions | part=cards state=picked | * | log=yes mouse=no health=no lines=no |
| inert-visions | part=emote state=off | * | aura=no fightread=no plates=no |
| inert-visions | part=emote state=inert | * | aura=no fightread=no plates=no |
| inert-visions | part=emote state=picked | * | aura=yes fightread=yes plates=no |
| inert-visions | part=near state=off | * | near=off |
| inert-visions | part=near state=inert | * | near=off |
| inert-visions | part=glow state=off | * | plates=no soft=no |
| inert-visions | part=glow state=inert | * | plates=no soft=no |
| inert-visions | part=giver state=off | * | read=no |
| inert-visions | part=giver state=inert | * | read=no |

## Expectations changed
OK'd by the user, 2026-12-03:
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/questtalkloopmatrix.lua | page=on talk=on (3 cells, no talk up) | follower=on watcher=on | follower=off watcher=off | the user, 2026-12-03 |
| Tools/offline/quietloopsmatrix.lua | part=itemButton / itemEvent page=on tick=on | work (an update loop) | none (the loop is a 2 s timer now, which it doesn't look for) | the user, 2026-12-03 |
| Tools/offline/loopsoff.lua | Heal Vision's watcher found | PASS | FAIL (found by events listened to only when a row is ticked) | the user, 2026-12-03 |
| Tools/offline/emoteeventsmatrix.lua | the watcher found (assert) | runs | error "no Emote Vision watcher" (UNIT_AURA only with Buff ticked) | the user, 2026-12-03 |

## Risk
medium: many files, all gated on settings. Not proven offline: the settings window open (a tick turned on there registers its events when the window shuts, ns.BumpSettings; a profile, theme or test kit set does it at once); Quest talk's camera "moving?" at a talk's open (taken at the opening event and the open, not the frames before); Heal Vision's plate fade in a real crowd (the reused lists; ns.PlatePartFrames in Plates/PlateParts.lua still makes a list and a closure per part); quest mob answers after a settings change (dropped, read again); low-level quest givers not learned while the minimap's Quest givers is off.
