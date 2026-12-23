# Craft Vision (Dev/CraftVision.lua, test `craftcast`)

| run | what | result |
|---|---|---|
| q6394 | probe: craft events | wasted (test bug: waited on an instant cast) |
| q28ab | probe: craft events | 5/5 pass: CRAFT_BEGIN, START with length, SUCCEEDED + STOP, recipe known |
| q949f | Craft Vision built | ran the OLD test (1 of 1 step): the game was not reloaded after the build, so none of it was tested |
| qd71c | same, after a /reload | ran the old test again (1 of 1 step): my edit of Dev/CraftCastProbeTest.lua never applied (a Python replace matched nothing and I didn't check). WASTED (test-bug, mine) |
| q0c59 | the test edit now in the file (checked: luacheck, grep) | 17/17 pass. Shots: Alchemy, Jewelcrafting, Engineering, Tailoring good; hands spot right on a 3440x1440 screen (50% across, 57% down on the torso); Enchanting circle too low (77% vs feet at 66%); Cooking weak; Blacksmithing not seen (no strike caught, mount in the way); Inscription glyphs there but tiny and far from the hands. Real craft (Bolt of Linen Cloth): CRAFT_BEGIN, Tailoring read (parent 197), drew up to 26 |
| next | fixes: Cooking brighter, Enchanting circle to the feet and bigger glyphs, Inscription bigger and closer, Blacksmithing strike window longer + a second shot, Engineering a second shot | queued |
| q0a5a | the fixes, looks only | 10/10 pass. Shots: Cooking (glow, steam, embers), Blacksmithing (second shot: burst and sparks), Enchanting (circle at the feet) and Engineering (rings, ticks) read well; Inscription showed ONE glyph only: 11 of the 22 rune cells are dim (mean 3-7 against 22-53) |
| next | Inscription (and Enchanting) draw only the 11 bright glyphs, brightest first | queued |
| qf2a8 | bright glyphs only | 10/10 pass. One bright gold glyph blob left of the character; a zoom showed 3 glyphs (0-2) piled on top of each other (they were born 0.55 s apart on a narrow arc, size 0.16 of the screen), none of the later ones born yet at the shot |
| next | Inscription: a wider arc (0.2), glyphs born every 0.35 s, size 0.12 | queued |
| next (run 9) | Leatherworking and First Aid looks, per-client look lists, Show for ticks, Craft Vision page (Visions > World): steps `looks` (this client's looks, a shot each), `page` (opens, a shot, a tick each), `craft` (one real craft: a Linen Bandage if you have First Aid, else anything) | queued below |
| q7d61 (run 11) | newer game textures in nine looks (spirals, soft stars, ribbons, gold dust from three sheets), `looks` only | 10/10 pass, 0 errors. Pool peak 29 of 64. Shots: Alchemy, Enchanting, Tailoring, Leatherworking, First Aid read well; Engineering's squashed spiral hardly showed; the dust strip was too tall (specks up the building) |
| qcff9 (run 12) | Engineering spiral unsquashed, dust uses the middle 40% of its strip, `looks` only | 10/10 pass, 0 errors. Engineering's spiral shows in the dial; the dust is embers round the character. Still untested: other clients, a real First Aid or Leatherworking craft, an interrupted craft, zoom |

## Reevaluation before run 14
- Broke: run 13 passed its counts but the page looked nothing like the mock (a plain tick list: no picture, no cards, no icons, no switches). The test only counted eyes and ticks, so it could not see that. The page is rebuilt to the mock.
- Unknown: does the page read like the mock (picture of your character from behind, rounded Professions and Look cards, icons, switches, eyes); does an eye's click play the look inside the picture with the settings still showing; does the effect sit at the character's hands in the model; does Stop end it.
- Covers: step `page` of craftcast on Forever: two shots (the page, and the page with Alchemy playing) answer the first three, and the verdicts count the draw and the stop. Not covered: retail, the effect against the model's hands on other races.

## Reevaluation before run 13
- Broke: nothing broke. Runs 11 and 12 settled the textures; this run is the page rebuilt (one profession list with an eye each, and a Finish ring tick), which no run has seen.
- Unknown: does the page build in game with an eye per profession this client has and a Finish ring tick; does an eye play its look with the settings faded and the notice up; does Stop end it; does Finish ring off drop the ring (offline says 3 pieces fewer).
- Covers: step `page` of craftcast on Forever answers the first (eyes counted by ShowMe, the tick by default) and its shot shows the layout. The eye playing and Stop need a click; offline covers the ring, so the in-game eye click is left for the user to try, not asked of this run.

## Reevaluation before run 10
- Run 9 (q6797) 19/19: Leatherworking (awl holes growing left to right, a ring at the feet) and First Aid (white loops, red crosses, glints) read well in shots; Tailoring's real craft picked Tailoring, 26 pieces, profession 197/2948; the page opened and its 8 ticks are on by default.
- Broke: my page step shot the page with the switch OFF, so it showed only "Craft Vision is off / Turn on Craft Vision": none of its controls was seen.
- Unknown: do the Look picker, Test and Stop, the 8 ticks and the Strength and Height boxes show whole, with nothing over them, in the game's own menu.
- Covers: run 10 is the `page` step alone with the switch set on first. Not covered: First Aid and Leatherworking from a real craft (the user had Tailoring), an interrupted craft, retail, zoom scaling, the weld flash.

## Reevaluation before run 8
- Broke: nothing; the glyphs were right, the layout piled them up and the shot came before the arc filled.
- Unknown: do the glyphs spread along the arc at the shot (about 4-5 lit); Engineering's weld flash; an interrupted craft; retail; zoom.
- Covers: run 8 answers the first. The rest stay open as before.

## Reevaluation before run 7
- Broke: nothing in the plan; the rune sheet's dim cells were the Inscription cause, found by measuring the sheet.
- Unknown: do Inscription's three-plus glyphs now all show in a shot; Engineering's weld flash (two shots caught none); an interrupted real craft; retail; zoom scaling.
- Covers: run 7 answers the first (Inscription shot). Not covered: the weld flash (a flash at random beats; seen in the mock only), an interrupted craft (needs a real action), retail, zoom.

## Reevaluation before run 6
- Broke: nothing in the plan. Runs 4 and 5 were my test edit not applying (a silent replace); run 5 settled the pipeline and showed five looks need their sizes and places tuned.
- Unknown: do the four fixed looks (Cooking, Enchanting, Inscription, Blacksmithing) read well in a shot; Engineering's weld flash; an interrupted real craft; retail; zoom scaling of the hands spot.
- Covers: run 6's `looks` step answers the first two (shots, a second one for Blacksmithing and Engineering). Not covered: an interrupted real craft (a real action to cancel; left for the next test with a user step), retail, zoom. Looks only; the craft step is the same as run 5's.

## Reevaluation before run 4
- Broke: q949f loaded the test and TOC from the /reload before the build, so Dev/CraftVision.lua and the new `looks` step weren't there. The run came back 5/5 from the old step. Nothing about Craft Vision itself is settled.
- Unknown: do the eight looks draw on screen on Forever and look right (shots); does a real craft start Craft Vision with the right look and end it; does `C_TradeSkillUI.GetProfessionInfoByRecipeID` read the profession on Forever (the look's key); how the effect sits against the real hands (the fixed spot); retail; an interrupted real craft.
- Covers: run 4 (after a /reload) answers the first three: step `looks` (eight shots, draw counts) and step `craft` (Craft Vision's look and drawn count, the profession read). Not covered: retail, an interrupted real craft, the fixed spot against the hands (read from the shots by eye).
