# Loot window spot: test ledger
Goal: know why the loot window opens low, under the middle of the screen (Forever, 2026-12-09 screenshot), and whether Cinematic put it there
Code: QoL/CenterPanels.lua (PlaceOther, UnderMouse, LootFrame hooks), Dev/LootSpotTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Where does the game put the loot window? | forever | at the cursor (TOPLEFT nil BOTTOMLEFT, cursor x - 30, max(cursor y + 50, 350), its units) when lootUnderMouse OR the gamepad UI is on; else ShowUIPanel + ApplySystemAnchor (Edit Mode spot) | source: Blizzard_UIPanels_Game/Mainline/LootFrame.lua:225 LootFrameMixin:Open [loads] (export older than Wow.exe) |
| Q2 | lootUnderMouse default on Forever? | forever | 1 (on); Config.wtf has no line, so at default unless changed after 15:04 today | apidocs forever-cvars |
| Q3 | Did the game or Cinematic place it in the screenshot? | forever | the game: one SetPoint, from Blizzard_UIPanels_Game/Mainline/LootFrame.lua:265, at the gamepad cursor (883.7, 342.9 px: low middle), top-left at 1350.8, 585.8 = cursor/0.64 - 30, + 50; Cinematic never moved it (no saved spot, Drag windows off) | run 1 qf26a PASS |
| Q4 | Does Cinematic's UnderMouse() miss the gamepad case (saved spot fights the game's cursor spot with the gamepad UI on)? | forever | yes by reading: it checks only the CVar, the game also uses IsGamepadUIEnabled | QoL/CenterPanels.lua:724 |

## Plan tree
Q3 game -> the window opens where the (hidden) gamepad cursor is, screen middle; options: an Edit Mode-like fixed spot for gamepad, or leave it (game behavior). Q3 Cinematic -> a saved spot is used; Put windows back clears it; then Q4's fix (UnderMouse also true with the gamepad UI on) if the user wants the game's spot to win.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 2 | 2026-12-09 | /cine debug lootspot (gamepad UI off: the report's screenshot had keyboard labels; run 1 was the wrong mode) | | queued |
| 1 | 2026-12-09 | /cine debug lootspot (gamepad UI on) | Q3 (lootUnderMouse 1, gamepad UI on, savedSpot nil) | none; shot's window was empty (auto loot took it first): the spot still reads |
