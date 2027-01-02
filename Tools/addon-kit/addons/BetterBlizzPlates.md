# BetterBlizzPlates

Version read: v2.2.7 (_forever_; latest, GitHub Bodify/BetterBlizzPlates, 2026-12-05), 2026-12-11 (code read, not yet proven by a run of the recipe)

## What it is
More features on the game's own nameplates. Unlike Plater or Platynator, it draws no plates of its own: everything goes on the game's plate (`plate.UnitFrame`) and the game keeps drawing it.
- Restyle of the game plate: bar textures, borders (forever/modules/camelotFrames.lua, shared/midnightBorder.lua), fonts, sizes, cast bar look (forever/modules/castbar.lua).
- Extras on a plate, mostly off to start: class icon (`classIndicator`, forever/modules/classIcon.lua), party pointer (`partyPointer`, forever/modules/partyPointer.lua), totem icons (`totemIndicator`, forever/modules/totem.lua), execute line, health numbers, healer icon, arena ids, quest icon, absorb bar, target text, aura rows (`enableNameplateAuraCustomisation`, on to start, forever/modules/auras.lua).
- Its own plate fading: non-target alpha (`enableNpNonTargetAlpha`, off to start, forever/BetterBlizzPlates.lua:5550) and hide or fade NPCs by list (`hideNPC`, `fadeOutNPC`, off to start; the fade list is skipped on Forever and retail, :3986).
- Combo points on the target's plate for druids and rogues where the game has no bar: `BBPComboPointBar`, a UIParent child in BACKGROUND strata (forever/modules/combopoints/combopoints.lua:205; on when `nameplateResourceOnTarget`, which starts on, :53).
- Its settings window (`/bbp`), with many named option popups (`BBP*OptionsFrame`).

## How a player starts it
- Loaded, it works at once. At the first login it reads the game's nameplate settings into its saved table and sets `hasSaved` after 3 s (forever/BetterBlizzPlates.lua:1679-1712). From then on, it writes them back at every login unless `disableCVarForceOnLogin` (:3320).
- `/bbp` opens its settings (forever/BetterBlizzPlates.lua slash handler; classics/BetterBlizzPlates.lua:7776). Its intro window `BBPIntro` (forever/gui.lua:15044) only on a fresh profile.
- Saved: `BetterBlizzPlatesDB` (everything) and `BBPCVarBackupsDB` (the game's settings as they were before it, written back at logout: :1513-1537).
- Global table `BBP`: its functions are reachable (`BBP.NameplateTargetAlpha`, `BBP.UpdateNameplateToggles`, `BBP.ToggleNpNonTargetAlphaHook`...).
- This PC, account LORDZEPPELIN: `hasSaved = true`, `hasNotOpenedSettings = true`, `classIndicator = false`, `nameplateResourceOnTarget = true` (read 2026-12-11).

## What each part needs before it shows
- Any of its plate parts: a game nameplate for a unit near you.
- Class icon, party pointer, totem icons: their option on (all off to start) and a player, party member or totem.
- Non-target alpha: `enableNpNonTargetAlpha` on, then a target (:5592 hooks the game's range fade to call it).
- `BBPComboPointBar`: playing a druid or rogue, a target, and points.

## Set up for a test
- by code: quest marks on every plate with no quest: `questIndicator` and `questIndicatorTestMode` true, then `BBP.QuestIndicator(plate.UnitFrame)` on each plate (Test is cleared at login: forever/BetterBlizzPlates.lua:2473). The ready recipe does it.
- by code: its saved table, r:Keep'd, then a reload for parts made at plate setup: `classIndicator`, `partyPointer`, `totemIndicator`, `enableNpNonTargetAlpha` = true (each read into a plate's config at :2811-2860).
- by code: `BBP.UpdateNameplateToggles(true, true)` re-runs its zone nameplate pass (shared/nameplateToggles.lua:760).
- by hand: stand near a few mobs and target one; for the party pointer, be in a group; for the combo bar, a druid or rogue.
- out of reach: none known; most of it is on `BBP`.

## Surprises
- It writes the game's "which plates show" settings at every zone change, on loading screens and after fights, from its per-zone toggle sets (shared/nameplateToggles.lua:684-700, :821-826). Those are the settings the Nameplates page's rows decide.
- At every login it writes nameplate scale, alpha, overlap and motion settings from its saved copy (:3320-3352), and at logout it writes back the ones it found before it (:1513).
- Quest mark (`questIndicator`, off to start; a player reported it 2026-12-11): a texture on its own child frame of the plate's unit frame (`bbpPlateOverlay`, forever/modules/quest.lua:119-140). It fades with the whole unit frame. On a plate kept up for its name alone, Cinematic puts it beside the name (Plates/PlateQuestMarks.lua, 2026-12-26; till then it stayed at full by the missing bar; proven on forever, run qd0b0). With the game's own bar hidden, BBP itself puts it over the name: left there.
- Attached to the plate, not its bar: target arrow (target.lua:311), friend icon (BetterBlizzPlates.lua:6318, by the game's own name), class icon, party pointer, totem icon, arena and Blitz texts. The first four are handled since 2026-12-29 (Support/BetterBlizzPlates.lua: the first two go on the name you see, the other two fade with the bar; proven on forever, runs q96f8 and qc4e2); arena and Blitz left out (the user's choice), totem open. The rest (absorb, combat, execute, faction, healer, pet, focus target, health numbers) sit on `bbpOverlay`, a child of the bar, and fade with it.
- Parts that ignore the plate's alpha: class icon (classIcon.lua:767), party pointer (partyPointer.lua:138), raid marker with its "full alpha" option (:5663).
- It sets the plate unit frame's alpha itself: non-target alpha (:5550-5590), a hidden NPC kept at 0 by a SetAlpha hook (:4369).
- It skips its login settings writes when Plater is loaded with its `skipCVarsPlater` (:3318).
- Its own nameplate debuffs (`enableNameplateAuraCustomisation`): the game's are turned off and its own drawn in `UnitFrame.bbpAuraSet` (`.debuffs`, `.buffrow`, `.buffs`, `.cc`), set up by `BBP.BindNameplateAuras`. Their size is secret and an ordinary frame can't hang on them (engine rule forever.auracontainer.who-may-hang-on-it). Range Vision's Above marks do since 2027-01-02 (B358).
