# ControllerForever

Version read: v3.9.68 (_forever_ only, interface 16001-16200 + 120105), 2026-12-10.
Newest on CurseForge (curseforge.com/wow/addons/controllerforever/files):
3.9.68, 2026-12-10. No GitHub repo (All Rights Reserved, a Discord only).
Files below are in ControllerForever/ unless a part folder is named; the
`ControllerForever_` file prefix is left out.

Proven in game (Forever), from today's support case (Tools/tests/cf-flicker.md,
Tools/tests/addon-clash.md): nothing flickers with its defaults (q3200), its
Chat Skin at 70% (q2c2d); its Layout Opacity 50 fights CineMode's fade on
GamepadMainActionBarFrame (q4ce7), which the clash finder caught in 8 s
(q22e5); the party frames' alpha resets are the game's own, not its (qf475).

Proven with Support/ControllerForever.lua (2026-12-10/11): Layout Opacity 50
faded on top with no flicker and no clash, its 0.50 back with CineMode off
(qf674); Show on Press 50%, Chat Skin followed, talk box with no Quest talk
over it (q8b7e, q4441); addon kit 0 FAIL, every frame covered (q6dd5); our
hidden Gamepad action bars row holds through its login veil (q4cfc).
Its ShoulderLB, RB, L3, R3, ST and SE are up after a login (1.00, qf3c4); found
at 0 it's our bug (q6c32 read it as its own choice, wrongly). Its missing-buffs
row is at its own 0 (q4cfc): not ours.
Its picture of the game's gamepad bar (ControllerForeverPadDisplay) copies the
bar's alpha, but only once a second while its controller side is paused
(Version.lua clock.REST_EVERY): wait 1 s or more before judging it (qf3c4).

## What it is
A whole controller layer on Forever's gamepad UI: conditional spells on the
face buttons, its own buttons and wheels around the game's gamepad bar, plus
14 parts (each a folder, loaded by default, each feature with its own switch).
- Its button picture over the game's bar: `ControllerForeverPadDisplay`
  (PadDisplay.lua:1692), slots `ControllerForeverPad<set><n>`. Always on with
  the gamepad UI (PadDisplay.lua:53). Copies the bar's effective alpha on each
  look (:6194, :6616), hides when the bar isn't visible (:6186).
- Its bind buttons beside the bar: `ControllerForeverShoulder<key>`
  (Shoulders.lua:6875; LB RB L3 R3 L4 R4 L5 R5 E1-E4 XB G1-G5 ST SE LT RT), on
  UIParent, drawn while bound (the default binds bind them).
- Face spells: `ControllerForeverSpellClusterMover` (RuleBar.lua:2540, no art)
  > `ControllerForeverSpellSlotA/B/X/Y` (:12543, own state driver :14483).
- Trigger icons `ControllerForeverTriggerHint`, `...L`, `...R`
  (TriggerTap.lua:3465): follow the bar's alpha (:3513-3569).
- Overlays inside the game's gamepad buttons: `ControllerForeverConsumeSlot`
  (Consumables.lua:1921), `ControllerForeverQuestSlot` (QuestItem.lua:287),
  `ControllerForeverWheelSlot` (Wheel.lua:5170).
- Stance chip `ControllerForeverFormIndicator` (FormIndicator.lua:244): on for
  warriors, druids, rogues, priests.
- Loot roll window `ControllerForeverLootRoll` (LootRoll/LootRoll.lua:102, on
  by default): reparents the game's roll window under a hidden holder (:538).
- Flight timer `ControllerForeverFlightTimer` (FlightTimer/FlightTimer.lua:310,
  on by default, :106-107): only on a flight path.
- Talk box `ControllerForeverTalkBox` (+ `...DialogueBand`, `...DialogueBanner`)
  (TalkBox/TalkBox.lua:878): style "cinematic" by default (:26-31), fades
  UIParent itself (:79-86, :1738-1741), back to 1 on hide/combat/2 s check
  (:1574-1598); GossipFrame/QuestFrame held at 0 by a looping animation (:140,
  :1631). Only when its part is loaded.
- Off by default: its own cast bar `ControllerForeverCastBar` (CastBar.lua:30,
  :422; mode "own"), crosshair `ControllerForeverReticle` (Menu.lua:30569,
  :30849; reticleStyle "game"), Extra Bars `ControllerForeverSideBar*`
  (SideBars.lua:641, 704), layer cooldowns `ControllerForeverLayerCooldowns`
  (LayerCooldowns.lua:44, 1192), layer label `ControllerForeverLayerName`
  (LayerNames.lua:243), Blizzard Art end caps `ControllerForeverEndCapLeft/Right`
  (EndCaps.lua:158), bag counter `ControllerForeverBagCounter` (BagCount.lua:160),
  Missing Buffs `ControllerForeverMissingBuffs` / `...BuffsUp`
  (MissingBuffs.lua:798, 1117). Their icons, and proc alerts', are drawn in
  unnamed aura containers on UIParent, only anchored to the row (v3.9.75:
  MissingBuffs.lua:1013, 1228, ProcAlerts.lua:710): faded with each row by
  the support's search, pet abilities `ControllerForeverPetAbilities`
  (PetAbilities.lua:168), proc alerts `ControllerForeverProcAlerts`
  (ProcAlerts.lua:220), radars `ControllerForeverBuffRadar`/`2`/`3`,
  `...DispelRadar`, `...RezRadar` (BuffRadar.lua:1686, 2606; DispelRadar.lua:1652;
  RezRadar.lua:870), enemy list `ControllerForeverEnemyList`
  (EnemyList/EnemyList.lua:83, 977) and its letter chips on plates (unnamed
  full-screen holder, :1458), meter `ControllerForeverMeterPanel`, `...Panel2-5`
  (Meter/Meter.lua:239, 1638-1644; switches the game's meter off, a reload),
  gather list `ControllerForeverGatherList` (Gathering/GatherLabels.lua:1360),
  XP ring (XPRing.lua:28), addon drawer (MinimapDocker.lua:84), target
  brackets and soft ring on plates (TargetBrackets.lua:186; SoftRing.lua:153),
  every skin (Skins.lua:9), enemy plates (EnemyPlates.lua:4).
- Shaman totem bar `ControllerForeverTotemBar` (Totems/TotemBar.lua:1193),
  shown always, 0.4 with no totem down (TotemSequence.lua:357); range covers
  on UIParent over its slots (TotemRange.lua:205, 276, 280).
- Party pets `ControllerForeverPartyPet0-4` (PartyPets.lua:178): children of
  the party frames (:433).
- Minimap children: `ControllerForeverTrackListButton/Mark` (TrackList.lua:597,
  836), `ControllerForeverGatherPins` (GatherLabels.lua:1079).

### New by v4.2.8 (read 2026-12-28; line numbers above are v3.9.68's)
- Keyboard Mode (Mode.lua:1-80): the gamepad UI off and
  `ControllerForeverDB.__keyboardMode == true`; `Mode.now()` says "pad",
  "keys" or "off". Its own bars over the same slots: `ControllerForeverKeyBar1`
  to `8`, `...stance`, `...pet`, `...mine` (KeyBars.lua:43, 713), Leave buttons
  (:1168, 1196), one bag `ControllerForeverCornerBag` (KeyCorner.lua:198). It
  sets the game's bars to alpha 0 and does it again every 0.5 s (gameBars and
  its clock), the bags row on changes (gameBags).
- Off by default, by saved switch: compass (`compass`), info bar (`infoBar`),
  rotation strip (`rotStrip`, shows with a rotation), orbs (`orbs`), arcs
  (`bodyArcs`, unnamed: `BodyArcs.frame`), DoT glows (`dotGlow`, unnamed
  containers: `DotGlow.lights[*].c`), proc art (`ProcArt.lights[*].c`,
  `.mine[*].f`), target marker (`targetMark`; `ControllerForeverPlateMarker_target`
  and `_enemy/_friend/_interact`, on the plate, ignoring its alpha).
- Lockout icons: `Lockouts.state.units[*].container`, hung on the cooldown row.
- Proven in game (qcc3a, 2026-12-28): its keyboard bars with the game's rows, no
  game bar behind them; compass, info bar, orbs, arcs and target marker each hidden
  and back, after a login with CineMode on. `__keysTour = "later"` skips its
  Keyboard Mode welcome window.
- Hide HUD Up Close (UpClose.lua, off): fades UIParent itself. Left to it.

## How a player starts it
- Needs Forever's gamepad UI; everything steps aside while the controller is
  off (`RuleBar.isPaused`, RuleBar.lua:14546; reads InputDeviceInterfaceStyle
  and GamePadEnable, :14522).
- First login: its tutorial chooser 9 s after entering the world unless
  `ControllerForeverDB.tutorialDone` (character) or `tutorialPick` (account)
  is set (Menu.lua:36217-36266). Then "Your buttons are ready" (its bind
  guide) unless `__bindGuide[guid].done` (BindGuide.lua:1414, 1427-1468).
- `/cf` opens its menu, `/cf edit`, `/cf binds`, `/cf bug`, `/cf report`
  (Command.lua:297-341), not in a fight (:319). `/cr toggleui` calls
  SetUIVisibility (:2062).
- Settings: flat keys in `ControllerForeverDB` for the character playing,
  other characters' in `__charSettings[guid]`.

## Set up for a test
- by code: `_G.ControllerForever` has `.Layout`, `.Skins`, `.Camera`,
  `.CastBar`, `.TalkBox`, `.RuleBar`, `.PadDisplay`, `.MinimapDocker`, `.Meter`,
  `.EnemyList` (with its part). Layout fade, live, no reload:
  `Layout.setOpacity`, `setShowOnPress`, `setHideMounted`, `setHideResting`
  (Layout.lua:2788-2849; Dev/ControllerForeverFlickerTest.lua uses the saved
  value + its own apply). Skins: `ControllerForeverDB.skins[area][key]`, then
  `Skins.apply(area)` (Skins.lua:641, 8016). Classic Minimap and the meter:
  a reload. First-run popups: `tutorialDone = true`, `tutorialPick = "later"`,
  `__bindGuide[guid].done` set.
- by hand: nothing for its defaults. A flight path for the flight timer.
- solo: `ns.SoloAddons("ControllerForever", true, parts)` keeps only the
  parts listed (Dev/AddonTest.lua:215).

## Surprises
- Login veil (Layout.lua:2990-3075): for about 5 s after login it hooks
  SetAlpha on every ControllerForever* UIParent child and holds it toward 0,
  then puts back the alpha it remembered: ours, with CineMode on, so its
  parts stayed at 0 (qeca9, 2026-12-28; fixed: VeilRule. The missing-buffs row
  "at its own 0" above may have been this too).
- Layout fade (Layout.lua:2880-2945, clock :3202): idle at Layout Opacity 100
  with no hide rules (0.5 s, touches nothing, :3204); otherwise every 0.1 s
  (0.05 s with Show on Press), every frame while gliding (:3216-3255). It
  leaves a frame someone put at 0 alone (:2911) but always forces the gamepad
  bar, and overwrites partial alphas (proven q4ce7).
- Its SetAlpha hooks: Layout.lua:4583 (frames in its "Off" list, back to 0),
  Skins.lua:2232 (back to its skin alpha: chat tabs :2387, meter pieces
  :2838-2932, unit frame regions :6262, bag bar :7785), MinimapDocker.lua:557
  (docked buttons at 1), :1260 (read only: its drawer button copies the
  minimap's alpha). safeFades (off) uses looping Alpha animations instead.
- Its crosshair hooks GamepadReticle's Show/SetAlpha (Menu.lua:30900-30918).
- The Quests part sets Questie_BaseFrame to 0/1 on its bind
  (Quests/QuestTracker.lua:123, 130); it doesn't replace the game's tracker.
- Clean Cast (EnemyPlates.lua:2202, on) sets nameplateCastBarDisplay=0 at
  login (:2219); TriggerTap.lua:290 sets SoftTargetFriend=1 again and again.
- Camera: its default view "game" writes no camera CVar (Camera.lua:474-482);
  another view rewrites the shoulder CVars at login, controller change, fight
  end, indoors (2 s) and after NPC talk (:1076-1093, 996-1008).
- The user's own copy (LORDZEPPELIN, 2026-12-10): it and every part are off
  in AddOns.txt for the Sapo characters; skins {}, gameWindowsOff {}, every
  fade setting at its default.

## 2026-12-31 (v4.2.12, read in its code)
- Purge radar (`purgeRadar`): a picture mid-screen of the Magic buff you can take off your target. Row cfPurgeRadar, not hovered by
  rect. By code: `ControllerForever.PurgeRadar.preview(true)` shows its sample on any class, out of a fight; `preview(false)` ends it.
- Gear Sets tab on the character window, and secure keys with no art (gear sets, Mind Control, bags in fights): nothing to fade.
