# Visions: their looks kept with Style left out (fix card)
Fix: with Load Style off (Style left out), every Vision drew its plain default look, whatever its Style page said, and those pages were gone. The user (2026-12-06): "when we unload style we also seem to unload it for visions... we still need to style our visions because we make them"; "we can just have the palette link from the vision to each style page".
Found by: player case (the user, 2026-12-06)
Code: Core.lua: VISION_LOOKS (with questTalk and damageVision, the switches Quest Talk Style's and Damage Vision's look rows go by: their rows greyed otherwise, qe379's shot), MasterOf (ns.Setting, ns.PageSetting, ns.MasterOff, ns.PageSwitchOf walk through it); Style/StylePages.lua: ns.StyleOn, FromGeneral, the border's follows read, ns.VisionTextScale, VISION_LOOK_PAGES (ns.PageTabs' palette); Modules.lua: ns.Module takes a list of parts (the Style Studio's core: Style or Visions); Style/VisionsStyle.lua, QuestTalkStyle.lua, QuestItemStyle.lua, RollStyle.lua, RangeHintStyle.lua, Style/Studio/Frames/Visions.lua, VisionsWorld.lua, RangeLooks.lua and FloatingText.lua's Range Hint part: ns.Module "visions"; Style/Studio/Editor.lua, Controls.lua, Recipes.lua, Studio.lua: ns.Module { "style", "visions" }; Options.lua: Style's line kept short with Visions loaded (ns.PART_HUBS keptWith, menu.LeftOut, menu.KeptShort, menu.PageLeftOut: its pages not made still open Settings > Unloaded; ns.HubLeftOut by Style alone, for the Cinematic page's tab and the Unloaded box), Card Styles, Damage Vision Look, Emote Vision Style, Vitals Style made with Style left out, PAGE_STYLES' palettes to them, Style General's left-out line
Clients: both
Base: HEAD

## Before / after
- Before: Load Style off: Damage Vision, Vitals, Quest talk, the quest item button, Roll Vision, Emote Vision, the cards and Range Vision drew their defaults (your Quest talk's Dark panels came back as parchment; Visions Style's font and text size gone); their Style pages weren't made, and each Vision's palette was gone.
- After: Load Style off: each Vision draws as its Style page says (its own switch, under Enable Visions, as Style's Enable Style is gone with Style); Visions Style still applies on top; only Style General's own values (a setting on "General") fall back to the Vision's own. The pages are made (Style hub pages, made with Visions), reached from each Vision's palette and from a short Style line in the left list (the user's pick, 2026-12-06, "A: short Style line": its General page with the Load Style box, then the Visions' looks; Style's other pages still open Settings > Unloaded, and the Cinematic page's Style tab stays gone); their editors run on the Style Studio's core, loaded with Style or Visions. Style General's left-out page says only the Visions' looks run. With Style loaded nothing changes: Enable Style off still turns the Visions' looks off, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs StyleOn LEFT_OUT_SWITCHES VisionTextScale "Style isn't loaded" CreateVisionsStylePanel CreateQuestTalkStylePanel StyleIcon`, every hit read.)
- Players: those with Load Style off see their Visions' own looks again (saved settings untouched, never cleared while left out); the defaults for players who never changed a look. Nobody with Style loaded sees a change.
- Other features: Visions/QuestTalk.lua, DamageVision.lua, EmoteVision.lua, RollWindow.lua, QuestItemButton.lua, Cards.lua, RangeHint.lua, Atmosphere/LowHealth.lua and ManaVision.lua read their looks through ns.StyleLook / ns.StyleOn (unchanged callers). The options' greying (ns.PageSetting, the header switch by ns.PageSwitchOf) now leaves the Visions' look pages live with Style left out. Range Hint Style's switch is under no other (as before): its look and page go by it alone.
- Other addons: none (Addon Conflicts' Theirs still checked first in ns.StyleOn).
- Tests that encode it: Tools/offline/stylepagegatematrix.lua (`load=style` cells: the Visions' look switches read off), Tools/offline/modules.lua (Style's spec: those pages gone and those files making nothing with Style left out), Tools/offline/stylebacklinks.lua nostyle (Visions General shows no palette with Style left out), Dev/LoadPartsTest.lua (Card Styles and Vitals Style among the pages gone with Style left out), Tools/tests/load-style.md (the part's ledger), the 2026-11-25 style-page-gate card (this reverses its "Style left out: off" half for the Visions' looks only).

## States (the matrix)
The Vision (Damage, Vitals, Quest talk, Quest item, Roll, Emote, Cards, Range), the Style part loaded/left out (LEFT_OUT_SWITCHES.styleGeneral, as its ModuleLeftOut sets it), Enable Style on/off, the look page's switch on/off, Enable Visions on/off, Visions Style on/off. Each cell: one of its settings as drawn (saved/default), its page as the options grey it, its font on "General" (Visions Style's, General's or its own), Visions Style's text size.
Test: Tools/offline/visionlooksgatematrix.lua forever
Test: Tools/offline/visionlooksgatematrix.lua retail
Test: Tools/offline/stylepagegatematrix.lua forever
Test: Tools/offline/stylepagegatematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| vision-looks-gate | module=out look=on visions=on visionsStyle=on | look=default page=grey shared=own scale=1 | look=saved page=on shared=visions scale=1.2 |
| vision-looks-gate | module=out look=on visions=on visionsStyle=off | look=default page=grey shared=own scale=1 | look=saved page=on shared=own scale=1 |
| vision-looks-gate | module=out look=on visions=off visionsStyle=on | look=default page=grey shared=own scale=1 | look=default page=grey shared=own scale=1.2 |
| vision-looks-gate | module=out look=off visionsStyle=on | look=default page=grey shared=own scale=1 | look=default page=grey shared=own scale=1.2 |
| vision-looks-gate | vision=cards module=out look=on visions=on | look=default page=on shared=own scale=1 | * |
| vision-looks-gate | vision=range module=out look=on | look=default page=on shared=- scale=1 | * |
| vision-looks-gate | vision=range module=out look=off visionsStyle=on | look=default page=grey shared=- scale=1 | look=default page=grey shared=- scale=1.2 |
| vision-looks-gate | vision=vitals module=out look=on visions=on | look=default page=grey shared=- scale=1 | * |
| vision-looks-gate | vision=vitals module=out look=off visionsStyle=on | look=default page=grey shared=- scale=1 | look=default page=grey shared=- scale=1.2 |
| vision-looks-gate | vision=vitals module=out look=on visions=off visionsStyle=on | look=default page=grey shared=- scale=1 | look=default page=grey shared=- scale=1.2 |
| vision-looks-gate-retail | module=out look=on visions=on visionsStyle=on | look=default page=grey shared=own scale=1 | look=saved page=on shared=visions scale=1.2 |
| vision-looks-gate-retail | module=out look=on visions=on visionsStyle=off | look=default page=grey shared=own scale=1 | look=saved page=on shared=own scale=1 |
| vision-looks-gate-retail | module=out look=on visions=off visionsStyle=on | look=default page=grey shared=own scale=1 | look=default page=grey shared=own scale=1.2 |
| vision-looks-gate-retail | module=out look=off visionsStyle=on | look=default page=grey shared=own scale=1 | look=default page=grey shared=own scale=1.2 |
| vision-looks-gate-retail | vision=cards module=out look=on visions=on | look=default page=on shared=own scale=1 | * |
| vision-looks-gate-retail | vision=range module=out look=on | look=default page=on shared=- scale=1 | * |
| vision-looks-gate-retail | vision=range module=out look=off visionsStyle=on | look=default page=grey shared=- scale=1 | look=default page=grey shared=- scale=1.2 |
| vision-looks-gate-retail | vision=vitals module=out look=on visions=on | look=default page=grey shared=- scale=1 | * |
| vision-looks-gate-retail | vision=vitals module=out look=off visionsStyle=on | look=default page=grey shared=- scale=1 | look=default page=grey shared=- scale=1.2 |
| vision-looks-gate-retail | vision=vitals module=out look=on visions=off visionsStyle=on | look=default page=grey shared=- scale=1 | look=default page=grey shared=- scale=1.2 |
| style-page-gate | load=style key=damageVisionLook | off | on |
| style-page-gate | load=style key=lowHealthStyle | off | on |
| style-page-gate | load=style key=questTalkStyled | off | on |
| style-page-gate | load=style key=questItemStyle | off | on |
| style-page-gate | load=style key=rollStyle | off | on |
| style-page-gate | load=style key=emoteStyle | off | on |
| style-page-gate | load=style key=emoteLook | default | yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/stylepagegatematrix.lua | pins `load=style key=<a Vision's look>` (damageVisionLook, lowHealthStyle, questTalkStyled, questItemStyle, rollStyle, emoteStyle, emoteLook) | off / default with Style left out | on / yours | OK'd by the user 2026-12-06: "Yes, all four" |
| Tools/offline/modules.lua | Style's spec: Visions Style, Vitals Style, Card Styles, Damage Vision Look, Emote Vision Style among the pages gone with Style left out; VisionsStyle.lua, QuestTalkStyle.lua, QuestItemStyle.lua, RangeHintStyle.lua, Studio/ making nothing | gone, nothing made | kept with Visions loaded (staysWithVisions; gone with Visions left out), their frames allowed | OK'd by the user 2026-12-06: "Yes, all four" |
| Tools/offline/stylebacklinks.lua | nostyle: "Visions General shows no palette" | no palette with Style left out | each Vision's palette to its look shows and opens it; Tooltips', Chat bubbles' and Minimap's still hide | OK'd by the user 2026-12-06: "Yes, all four" |
| Dev/LoadPartsTest.lua | Style's pages gone with Style left out: Card Styles, Vitals Style | gone | kept (Style's `stays`, checked with Visions loaded), plus the look, the palettes and Range Hint Style's editor; Style's recheck so a plain run leaves Style out again | OK'd by the user 2026-12-06: "Yes, all four" |
| Dev/LoadPartsTest.lua | Style left out with Visions loaded: "no line for Style, its page reads as not there" and "Style General asked for: Settings > Unloaded's Style box" | no Style line; Style General opens Unloaded | Style's line kept short (nothing under it), Style General opens its own page, its Load box shown unticked (q8827: the palettes opened Unloaded) | OK'd by the user 2026-12-06: "Yes, OK" |
| Dev/LoadPartsTest.lua | Visions' frames made at ADDON_LOADED: CinematicRangeEdge | made | not asked (Range Vision's looks' frames are made the first time a look is on, Visions/RangeLooks.lua's Rig: a stale line, failing on HEAD too) | OK'd by the user 2026-12-06: "Yes, all four" |

## Risk
low-medium: only players with Load Style off see a change (their Visions' saved looks instead of the defaults; the Vision look pages and the Style Studio's core now load for them, a little more memory at login). Enable Style and every Style-loaded state unchanged: pinned in vision-looks-gate (256 cells each client, only the module=out cells above change) and style-page-gate (84 cells each client, 7 change). The left list: Tools/offline/unloadedtab.lua's new style run (Style's line short, the looks and Style General open their own pages, the rest Unloaded; fails on the code before the short line). Load paths: modules.lua (style, visions, all; both clients, both .toc files) ok; stylebacklinks nostyle ok both clients; loadparts.lua style mode (Style alone left out, Visions loaded) every new verdict PASS.
Not proven offline: the game's real Style-left-out load drawing a Vision in its saved look (Quest talk's Dark panels on screen), the pages and the Range Hint Style editor drawn in the real client, the palettes' clicks there: the kit test's one run (Dev/LoadPartsTest.lua, Style's recheck: Reload twice). The Style hub's left list with Style left out now has the Visions' look pages in it (made, so listed): seen in that run's shots.
