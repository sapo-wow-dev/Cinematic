# Favorites: a page starred before it went into another (fix card)
Fix: its tile said the old page's inner name (HUD:cdm, Quest QoL, Plate Icons)
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: UI/Favorites.lua: Now, LabelOf, WhereOf
Clients: both
Base: 87f4ee4196a6694704fd933810b6a60d19d69760

## Before / after
- Before: the tile opened the right page, under a name no one knows.
- After: the tile has the name of the page it opens.

## Who relies on the old behavior
- Players: none; what's saved isn't changed.
- Other features: the Overview's Favorites line, the same names.
- Tests that encode it: favorites (it failed on this).

## States (the matrix)
Every page of v2.1.74's that went into another, and four that didn't.
Test: Tools/offline/favoriteoldmatrix.lua forever
Test: Tools/offline/favoriteoldmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| favorite-old-forever | page=Buffs/debuffs | * | Buffs & Debuffs |
| favorite-old-retail | page=Buffs/debuffs | * | Buffs & Debuffs |
| favorite-old-forever | page=Chat_bubbles | * | Chat Bubbles |
| favorite-old-retail | page=Chat_bubbles | * | Chat Bubbles |
| favorite-old-forever | page=Cooldown_Manager_Style | * | Cooldown Manager |
| favorite-old-retail | page=Cooldown_Manager_Style | * | Cooldown Manager |
| favorite-old-forever | page=Cooldown_Settings | * | Cooldown Manager |
| favorite-old-retail | page=Cooldown_Settings | * | Cooldown Manager |
| favorite-old-forever | page=Damage_Vision_Look | * | Damage Vision |
| favorite-old-retail | page=Damage_Vision_Look | * | Damage Vision |
| favorite-old-forever | page=Emote_Vision_Style | * | Emote Vision |
| favorite-old-retail | page=Emote_Vision_Style | * | Emote Vision |
| favorite-old-forever | page=Error_Messages | * | Menus & Info |
| favorite-old-retail | page=Error_Messages | * | Menus & Info |
| favorite-old-forever | page=Group_Reveal | * | Party & Raid |
| favorite-old-retail | page=Group_Reveal | * | Party & Raid |
| favorite-old-forever | page=HUD:cdm | * | Cooldown Manager |
| favorite-old-retail | page=HUD:cdm | * | Cooldown Manager |
| favorite-old-forever | page=HUD:raid | * | Party & Raid |
| favorite-old-retail | page=HUD:raid | * | Party & Raid |
| favorite-old-forever | page=Info_bars | * | Menus & Info |
| favorite-old-retail | page=Info_bars | * | Menus & Info |
| favorite-old-forever | page=Letterbox_Style | * | Letterbox |
| favorite-old-retail | page=Letterbox_Style | * | Letterbox |
| favorite-old-forever | page=Nameplate_Names | * | Nameplates & Names |
| favorite-old-retail | page=Nameplate_Names | * | Nameplates & Names |
| favorite-old-forever | page=PRD_Keep_Up | * | Personal Resources |
| favorite-old-retail | page=PRD_Keep_Up | * | Personal Resources |
| favorite-old-forever | page=Personal_Resources | * | Unit Frames |
| favorite-old-retail | page=Personal_Resources | * | Unit Frames |
| favorite-old-forever | page=Plate_Icons | * | Nameplates & Names |
| favorite-old-retail | page=Plate_Icons | * | Nameplates & Names |
| favorite-old-forever | page=Player_Cast_Style | * | Cast Bars |
| favorite-old-retail | page=Player_Cast_Style | * | Cast Bars |
| favorite-old-forever | page=Quest_Item_Style | * | Quest Vision |
| favorite-old-retail | page=Quest_Item_Style | * | Quest Vision |
| favorite-old-forever | page=Quest_QoL | * | Objective Tracker |
| favorite-old-retail | page=Quest_QoL | * | Objective Tracker |
| favorite-old-forever | page=Quest_tracker | * | Objective Tracker |
| favorite-old-retail | page=Quest_tracker | * | Objective Tracker |
| favorite-old-forever | page=Range_Hint_Style | * | Range Vision |
| favorite-old-retail | page=Range_Hint_Style | * | Range Vision |
| favorite-old-forever | page=Roll_Style | * | Roll Vision |
| favorite-old-retail | page=Roll_Style | * | Roll Vision |
| favorite-old-forever | page=Style_Quick | * | Style |
| favorite-old-retail | page=Style_Quick | * | Style |
| favorite-old-forever | page=Swing_timer | * | Swing Timer |
| favorite-old-retail | page=Swing_timer | * | Swing Timer |
| favorite-old-forever | page=Weather_Style | * | Weather |
| favorite-old-retail | page=Weather_Style | * | Weather |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
none seen: words only.
