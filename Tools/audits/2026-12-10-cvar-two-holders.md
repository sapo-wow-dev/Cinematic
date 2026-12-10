# Held game settings: your change while two features hold one (fix card)
Fix: with two of Cinematic's sets holding one game setting, your own change to it was judged by the last set to take hold alone; a "your change wins" one let go and forgot your saved value, the other wrote its value back over yours as either let go, and nothing of yours was put back at the end. The user's Damage numbers (Text on Target) stayed off for good, through relogs and Reset Settings.
Found by: player case (the user, 2026-12-10: "it turns off after a reset randomly ... find out why we are not respecting this setting")
Code: Core.lua: CheckHeldCVar, ns.ApplyCVarSet, ns.UseOurCVar (HeldKept, yoursNow)
Clients: both
Base: f9f36041

## Before / after
- Before: Combat Text Style (Your damage: Cinematic's) holds the game's Damage numbers off; CineMode's Hide combat text takes hold of them after it. You tick Damage in the game's options: it stays ticked, but Cinematic wipes the value of yours it saved. As CineMode lets go (a fight, a window), Combat Text Style's off is written again; as it lets go too, nothing of yours is left: off for good, saved so by the game. Same for heal and pet numbers, and the plate settings two Nameplates/CineMode sets share (Plates off + Instance plates off, Duel plates + Friendly player bars on, ...).
- After: a kept set among the holders (Combat Text Style's) writes its value back at once and keeps yours saved: yours comes back once both let go. With no kept set, your change stands: neither set writes its value over it as it lets go, and it's still yours after.

## Who relies on the old behavior
(`python -I Tools/audit.py refs CheckHeldCVar ApplyCVarSet heldCVars`, every hit read.)
- Players: nothing saved changes shape; db.savedCVars and cvarsLeftAlone as before. One set alone holding a setting acts as before (matrix cells with one kind both sides, and every no-change cell, unchanged).
- Other features: every ns.ApplyCVarSet caller; the Game Settings page (ns.UseOurCVar: "Ours" makes the sets hold it again, yoursNow cleared; ns.KeepYourCVar unchanged); Combat Text Style's kept sets (their write-back now also when a "wins" set took hold after them); the reset's let-go (Tools/audits/2026-11-23-reset-let-go-sets.md: sets let go in a row, the last puts yours back: unchanged with no change of yours).
- Other addons: their writes in a pass (RunOthersCVarPass, OTHERS_CVAR_ADDONS) go the overridden path, before this check: unchanged.
- Tests that encode it: the related offline tests below, all old checks hold on the new code; Dev/ResetCvarsTest.lua (new step twoheld); Dev/GameSettingsEditTest.lua, Dev/CVarTraceTest.lua (one set: unchanged).

## States (the matrix)
The states this code reads, each a dimension: each set's kind (kept, wins, plain), same or opposite values, which takes hold first, your change or none, which lets go first, when it's read (held, after your change, one let go, both). Matrix 2: every real pair of sets holding one setting (dev tests' and probes' own left out), with the same rules.
Test: Tools/offline/cvarholdersmatrix.lua forever
Test: Tools/offline/cvarholdersmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cvar-two-holders | a=keep b=wins first=a change=yours read=both | * | * |
| cvar-two-holders | a=keep b=wins first=a change=yours read=tick | * | * |
| cvar-two-holders | a=plain b=wins first=a change=yours read=both | * | * |
| cvar-two-holders | a=plain b=wins first=a change=yours read=one | * | * |
| cvar-two-holders | a=plain b=wins first=b change=yours read=both | * | * |
| cvar-two-holders | a=plain b=wins first=b change=yours read=one | * | * |
| cvar-two-holders | a=wins b=keep first=b change=yours read=both | * | * |
| cvar-two-holders | a=wins b=keep first=b change=yours read=tick | * | * |
| cvar-two-holders | a=wins b=plain first=a change=yours read=both | * | * |
| cvar-two-holders | a=wins b=plain first=a change=yours read=one | * | * |
| cvar-two-holders | a=wins b=plain first=b change=yours read=both | * | * |
| cvar-two-holders | a=wins b=plain first=b change=yours read=one | * | * |
| cvar-two-holders | a=wins b=wins first=a change=yours read=both | * | * |
| cvar-two-holders | a=wins b=wins first=a change=yours read=one | * | * |
| cvar-two-holders | a=wins b=wins first=b change=yours read=both | * | * |
| cvar-two-holders | a=wins b=wins first=b change=yours read=one | * | * |
| cvar-real-holders | pair=enableFloatingCombatText__Combat_text_off__Floating_combat_text_on change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextCombatDamage__Combat_text_off__Game_s_damage_numbers_off change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextCombatDamage__Combat_text_off__Game_s_damage_numbers_on change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextCombatDamage_v2__Combat_text_off__Game_s_damage_numbers_off change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextCombatDamage_v2__Combat_text_off__Game_s_damage_numbers_on change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextCombatHealing__Combat_text_off__Game_s_heal_numbers_off change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextCombatHealing__Combat_text_off__Game_s_heal_numbers_on change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextCombatHealing_v2__Combat_text_off__Game_s_heal_numbers_off change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextCombatHealing_v2__Combat_text_off__Game_s_heal_numbers_on change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextPetMeleeDamage__Combat_text_off__Game_s_pet_numbers_off change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextPetMeleeDamage__Combat_text_off__Game_s_pet_numbers_on change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextPetMeleeDamage_v2__Combat_text_off__Game_s_pet_numbers_off change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextPetMeleeDamage_v2__Combat_text_off__Game_s_pet_numbers_on change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextPetSpellDamage__Combat_text_off__Game_s_pet_numbers_off change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextPetSpellDamage__Combat_text_off__Game_s_pet_numbers_on change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextPetSpellDamage_v2__Combat_text_off__Game_s_pet_numbers_off change=yours | * | * |
| cvar-real-holders | pair=floatingCombatTextPetSpellDamage_v2__Combat_text_off__Game_s_pet_numbers_on change=yours | * | * |
| cvar-real-holders | pair=findYourselfAnywhere__Self_highlight_off__Range_Vision_self_highlight change=yours | * | * |
| cvar-real-holders | pair=nameplateShowEnemies__Plates_off__All_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyGuardians__Instance_plates_off_FriendlyMinions__Friendly_minion_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyMinions__Instance_plates_off_FriendlyMinions__Friendly_minion_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyNPCs__Instance_plates_off_FriendlyNPCs__All_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyNPCs__Plates_off__All_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyNPCs__Plates_off__Instance_plates_off_FriendlyNPCs change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPets__Instance_plates_off_FriendlyMinions__Friendly_minion_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayerGuardians__Instance_plates_off_FriendlyMinions__Friendly_minion_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayerMinions__Instance_plates_off_FriendlyMinions__Friendly_minion_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayerPets__Instance_plates_off_FriendlyMinions__Friendly_minion_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayerTotems__Instance_plates_off_FriendlyMinions__Friendly_minion_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayers__Duel_plates__Friendly_player_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayers__Duel_plates__Instance_plates_off_Friends change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayers__Instance_plates_off_Friends__Friendly_player_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayers__Plates_off__Duel_plates change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayers__Plates_off__Friendly_player_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyPlayers__Plates_off__Instance_plates_off_Friends change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriendlyTotems__Instance_plates_off_FriendlyMinions__Friendly_minion_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriends__Duel_plates__All_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriends__Duel_plates__Instance_plates_off_Friends change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriends__Instance_plates_off_Friends__All_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriends__Plates_off__All_plates_on change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriends__Plates_off__Duel_plates change=yours | * | * |
| cvar-real-holders | pair=nameplateShowFriends__Plates_off__Instance_plates_off_Friends change=yours | * | * |
| cvar-real-holders | pair=nameplateShowOffscreen__Offscreen_plates_on__Offscreen_plates_off change=yours | * | * |
| cvar-real-holders | pair=nameplateShowOnlyNameForFriendlyPlayerUnits__Duel_plates__Friendly_player_bars_on change=yours | * | * |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

(`audit.py oldtests --base HEAD` over the 45 offline tests that use ns.ApplyCVarSet / SetYourCVar / UseOurCVar / savedCVars: all hold, both clients. Tools/offline/rangelooks.lua's "the one tick left: Click ring" fails on the working tree from another session's uncommitted Visions/RangeLooks.lua change, not this fix: its current version passes.)

## Risk
low: only your own change to a setting while two of Cinematic's sets hold it; every no-change cell and every one-set state is pinned unchanged. A kept set now refuses your change also when a "wins" set took hold after it (Combat Text Style's rows say who draws the numbers: "Game's" there, or Keep yours on the Game Settings page, hands them over). Not proven offline: the game's own SetCVar hooks and CVAR_UPDATE with the two real sets: Dev/ResetCvarsTest.lua step twoheld (resetcvars setup twoheld).
