# Atmosphere: Tint, Letterbox and Weather keep their looks with Style left out (fix card)
Fix: with Load Style off (Style left out), the tint, the letterbox bars and the weather drew their plain default looks, whatever their Style pages said, and those pages were gone. The same issue the Visions had (Tools/audits/2026-12-06-vision-looks-without-style.md). The user (2026-12-06): "i think we have the same issue with tint"; on the plan for Tint, Weather and Letterbox: "Yes, write it".
Found by: player case (the user, 2026-12-06)
Code: Core.lua: KEPT_LOOKS (VISION_LOOKS under Enable Visions, ATMOSPHERE_LOOKS under the Atmosphere hub's master, visualEffects), MasterOf; Style/StylePages.lua: ns.StyleOn, ATMOSPHERE_LOOK_PAGES, ns.KeptLookPage (ns.PageTabs' palette); Style/TintStyle.lua, Style/LetterboxStyle.lua (its Style pages part), Style/Studio/Frames/Atmosphere.lua: ns.Module "atmosphere"; Style/Studio/Editor.lua, Controls.lua, Recipes.lua, Studio.lua: ns.Module { "style", "visions", "atmosphere" }; Options.lua: PageGroups (with Style left out, the three pages moved into the Atmosphere hub, each a tab on its effect's page, as the Visions' looks go to the Visions hub), the header switch's palette (ns.KeptLookPage), the Atmosphere General page's "How they look" links
Clients: both
Base: a5ab6c8b

## Before / after
- Before: Load Style off: the tint drew its plain look (your preset, strength, zone tints and day colors ignored), the letterbox bars their default size, color and slide, the weather its built-in colors and blend time; Tint Style, Letterbox Style and Weather Style weren't made, and the effects' palettes and "How they look" links were gone.
- After: Load Style off: each draws as its Style page says (its own switch, under the Atmosphere hub's Enable, as Style's Enable Style is gone with it). The pages are made with Atmosphere and sit in the Atmosphere hub, each a tab on its effect's page (Tint > Tint Style), and the Atmosphere General page's "How they look" links open them. There's no Style line with Style left out (the left nav change, 2026-12-06: "style should not show in the left nav when not loaded"). Their editors run on the Style Studio's core, loaded with Style, Visions or Atmosphere. With Style loaded nothing changes: Enable Style off still turns the three looks off. Atmosphere left out: off, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs tintStyle weatherStyle letterboxStyle CreateTintStylePanel CreateLetterboxStylePanel CreateWeatherStylePanel effectStyleLinks`, every hit read.)
- Players: those with Load Style off see their saved tint, bars and weather again (saved settings untouched, never cleared while left out); the defaults for players who never changed a look. Nobody with Style loaded sees a change.
- Other features: Atmosphere/Tint.lua (Look, ns.WeatherColor, ns.WeatherBlendTime) and Effects.lua (ns.LetterboxLook) read through ns.StyleOn / ns.StyleLook (unchanged callers). The options' greying (ns.PageSetting, ns.PageSwitchOf) now leaves these three pages live with Style left out, under visualEffects. Migrations.lua's letterboxStyle lines: unchanged (they set the switch, not the gate).
- Other addons: none (Support/ reads none of the three).
- Tests that encode it: Tools/offline/stylepagegatematrix.lua (`load=style` cells: tintStyle, letterboxStyle, weatherStyle and tintLook read off/plain), Tools/offline/modules.lua (Style's spec: Tint Style, Letterbox Style, Weather Style among the pages gone with Style left out), Tools/offline/stylebacklinks.lua nostyle, Tools/offline/unloadedtab.lua (Tint Style opens Unloaded with Style left out), Dev/LoadPartsTest.lua (Tint Style among Style's pages gone), Dev/GatingTest.lua gate-machinery "Style out: Tint Style reads off by every gate", Dev/AtmosphereTest.lua (Weather Style skipped as "Style isn't loaded"), Tools/tests/load-style.md, the 2026-11-25 style-page-gate and gate-machinery cards (this reverses their "Style left out: off" half for these three only; gate-left-out's Atmosphere-left-out cells stay off).

## States (the matrix)
The effect (Tint, Letterbox, Weather), the Style part loaded/left out (LEFT_OUT_SWITCHES.styleGeneral), the Atmosphere part loaded/left out (its ModuleLeftOut's keys), Enable Style on/off, the look page's switch on/off, the Atmosphere hub's master (visualEffects) on/off. Each cell: one of its settings as drawn (saved/default), its page as the options grey it.
Test: Tools/offline/atmospherelooksgatematrix.lua forever
Test: Tools/offline/atmospherelooksgatematrix.lua retail
Test: Tools/offline/stylepagegatematrix.lua forever
Test: Tools/offline/stylepagegatematrix.lua retail
Test: Tools/offline/visionlooksgatematrix.lua forever
Test: Tools/offline/visionlooksgatematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| atmosphere-looks-gate | style=out atmosphere=loaded look=on effects=on | look=default page=grey | look=saved page=on |
| atmosphere-looks-gate-retail | style=out atmosphere=loaded look=on effects=on | look=default page=grey | look=saved page=on |
| style-page-gate | load=style key=tintStyle | off | on |
| style-page-gate | load=style key=letterboxStyle | off | on |
| style-page-gate | load=style key=weatherStyle | off | on |
| style-page-gate | load=style key=tintLook | plain | yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/stylepagegatematrix.lua | pins `load=style key=tintStyle/letterboxStyle/weatherStyle` and `key=tintLook`; its loads turn the Atmosphere hub's Enable on (off in a fresh offline load) | off / plain with Style left out | on / yours | OK'd by the user 2026-12-06: "Yes, all five" |
| Tools/offline/modules.lua | Style's spec: Tint Style, Letterbox Style, Weather Style among the pages gone with Style left out; TintStyle.lua and Studio/Frames/Atmosphere.lua Style's files | gone | kept with Atmosphere loaded (staysWithAtmosphere), gone with it; those files Atmosphere's | OK'd by the user 2026-12-06: "Yes, all five" |
| Tools/offline/unloadedtab.lua | style: Tint Style asked for with Style left out | Settings > Unloaded | its own page in the Atmosphere hub (Letterbox and Weather Style too) | OK'd by the user 2026-12-06: "Yes, all five" |
| Dev/LoadPartsTest.lua | Style's pages gone with Style left out: Tint Style | gone | kept (staysWithAtmosphere), your zone tint drawn, a tab in the Atmosphere hub | OK'd by the user 2026-12-06: "Yes, all five" |
| Dev/GatingTest.lua | gate-machinery "Style out: Tint Style reads off by every gate" | Tint Style off | Tooltip Style off by every gate; Tint Style by its own page under the Atmosphere hub's Enable | OK'd by the user 2026-12-06: "Yes, all five" |
(Tools/offline/stylebacklinks.lua nostyle: only new checks, Tint, Letterbox and Weather a tab in the Atmosphere hub; none changed. `audit.py oldtests --base HEAD` on the four offline tests: every old check holds, both clients.)

## Risk
low-medium: only players with Load Style off see a change (their saved tint, bars and weather instead of the defaults; three more pages and the Style Studio's core load for them with Atmosphere, a little more memory at login). Every Style-loaded state unchanged, pinned in atmosphere-looks-gate (96 cells each client, 6 change) and style-page-gate.
Not proven offline: the game's real Style-left-out load drawing the tint, bars and weather in their saved looks; the three pages and their Studio editors drawn in the real client; the palettes' clicks there: the kit test's one run (Dev/LoadPartsTest.lua, Style's recheck).
