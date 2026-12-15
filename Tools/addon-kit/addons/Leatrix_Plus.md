# Leatrix Plus

Version read: 1.60.42 (_forever_ only here, its toc is 16001), 2026-12-13, uploaded 2026-12-11 on CurseForge. No public source repository. Proven in game where a run is named (q0d82, 2026-12-13). Lines are Leatrix_Plus.lua's.

## What it is
A large set of game tweaks, each a box in its window. The ones that draw on screen next to our fades:
- Enhance XP bar (`EnhanceXPBar`, off by default, new in 1.60.41): sets `StatusTrackingBarManager` to alpha 0 for good, turns the mouse off on the game's bars, and draws its own: an unnamed frame on UIParent holding two rows (first: what the game's main slot shows, second: the other slot's, off by default) (16540-17790). Above the quest tracker, or detached anywhere. It sets no alpha on the holder, only on the bar and text inside a row. Rows told by `.pct`, `.segments`, `.skin`.
- Enhance minimap (`MinimapModder`): with Square minimap a header bar of its own, the map's unnamed child (19940, 20372-20425). Its backdrop: background and dark edge in most themes, only the edge in Glass (theme 8), none in Blizzard (theme 1).
- Its square map puts its own mask back on every Minimap:SetMaskTexture from a post-hook (19828), so nobody else's mask holds (Tools/offline/leatrixmask.lua).
- Copies of other addons' minimap buttons: each named Button an addon made on the map without LibDBIcon is hidden for good and gets `LibDBIcon10_LeaPlusCustomIcon_<its name>` (20820-21090), at 0.1 s and every 2 s up to 16 s after login.
- Hide addon buttons (`HideMiniAddonButtons`, on by default): LibDBIcon's ShowOnEnter on every button (21095-21130).
- Minimap button bag (`MinimapButtonBag`, off by default): `LeaPlusGlobalMinimapCombinedButtonFrame` on UIParent, opened by right-clicking the map. The buttons are put on it as it opens and stay its children. Since 1.60.31 it fades by its own alpha each frame, 0.2 s in and 0.25 s out, and closes 1 s after the mouse leaves (19395-19690).

## How a player starts it
`/ltp` or its minimap button; Interface page: Enhance XP bar, Enhance minimap. Most boxes take a reload (its window has a Reload button).

## Set up for a test
- tested (q0d82): its settings are private while it runs and written over `LeaPlusDB` at PLAYER_LOGOUT, so a value set before is lost. A frame that registers PLAYER_LOGOUT after it writes `LeaPlusDB` last (Dev/LeatrixPlusSupportTest.lua, AtReload). One Reload click.
- by code: LibDBIcon's ShowOnEnter(name, on) is the same call its Hide addon buttons box makes, no reload.
- out of reach: opening the bag (a right-click on the map).

("built" = in main's working copy, uncommitted. Proven in game 2026-12-15, q52b5 and q55a6: XP bar rows, header hidden after CineMode and up on hover, Glass header, bag buttons, no button outlasting a hidden map. Not tested: hovering the XP bar; the addon kit run for it, q542f, never ran its own probes.)

## Every frame it draws (1.60.42, full pass 2026-12-13)
| Its part | Line | What we do |
|---|---|---|
| XP bar: unnamed holder, a row per slot (row 1 the game's main slot, row 2 the other) | 16547 | built: each row goes with our slot stand-in (StatusBars.lua SB.ReplaceRows), XP always its row 1 |
| Square map's header bar | 19940 | minimapheader row; built: found in every theme by what the tracking button is anchored to |
| Zone name, tracking, calendar, clock with Show header on hover: alpha set only while its own 0.2 s fade runs, 0 at rest | 20558-20830 | on our header rows, built: its alpha followed, hooked (Tools/offline/leatrixheader.lua: 10 FAIL before, all pass now) |
| Button bag | 19400 | minimapaddons row; built: its own fade followed, its buttons let go as it opens |
| Copies of addon buttons | 20820 | minimapaddons row, fine (q0d82) |
| Map border, map effects | 19342 | the map's children: go with it |
| Flight bar | 21618 | own row; the fields we tell it by are unchanged |
| Druid mana bar, player chain, class colors | 23173, 12680, 12896 | parts of the player, target and pet frames: go with them. Beside our Unit Frames look: not tested |
| Ready timer | 21272 | on the game's popup, left alone |
| Black borders | 26770 | textures on WorldFrame, left alone |
| Recent chat, info card, report, summon and destroy windows | 24304, 2314, 21957, 5536, 13798 | windows you open, or asked of you: left alone |
| Spell rank flash | 6746 | a moment on a button, left alone |
| Info button, key buttons, list tooltips | 4138, 4802, 11833, 31028 | never drawn, or tooltips: left alone |

## What it changes that we touch too
- Enhance minimap against our Minimap look: ours already stands aside for a square map (Style/MinimapStyle.lua OthersSkinIt); the Addon Conflicts row says so since this pass.
- Hide keybind and macro text: both hide the same texts at alpha 0; nothing to settle.
- Max camera zoom, Disable screen effects, Combat plates: the same game settings as our Graphics page; the last one set wins.
- Hide zone text, event toasts, alerts, stance bar, social and chat buttons: it hides the game's; our rows have nothing to bring back.
