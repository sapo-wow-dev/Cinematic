# Crafting animations (plan, 2026-12-22)

Wish (Discord, Yami): while you craft / cook / do a tradeskill, a Hearthstone-style effect: (1) wave rings
that fade in/out and end on completion, (2) radial focus fade, (3) a border that pulses and ends on a ping.
Also: the camera pans from behind you round to the front, zooming in on the hands.

Mock: Tools/crafting-animations-mock.html (looks A/B/C + the camera push-in).
Probe: /cine debug craftcast (q6394): craft ONE item; answers which events mark begin/end, spell id
readable, C_TradeSkillUI.GetRecipeInfo(id) knows it (craft vs other cast), cast length.

Not there yet: find_ids on craft/cooking/tradeskill/profession = none.
Close things that exist: Camera (cozy camera, orbit, custom "spell" triggers in CustomTriggers.lua; casting
holds the AFK timer), overlays (ns.AddOverlay: Focus, LowHealth, BreathVision draw the same kind of edge/vignette).

## Build (after the probe)
- Detect: TRADE_SKILL_CRAFT_BEGIN (spell id) + the cast's UNIT_SPELLCAST_START/STOP (end, interrupt) on the player.
  Own casts' ids are plain (rule forever.spellcast.player-castguid-plain). If CRAFT_BEGIN is missing on a
  client: GetRecipeInfo(spellID) on UNIT_SPELLCAST_START. Duration from UnitCastingInfo.
- New file Atmosphere/CraftVision.lua: one frame (ns.AddOverlay), looks A/B/C by a dropdown, ends with a
  soft ping on success, fades on cancel. Colors from the recipe's profession (green alchemy, orange cooking...).
- Camera: a custom-trigger style event "Crafting" with the cozy camera (swing to the front, tilt to the hands),
  default OFF, in the Camera events list (Camera.lua line ~98) so it gets the existing Test button/music rows.
- Page: a "Crafting" tab, new page spot to be chosen with the user (candidate: Vision/Atmosphere next to Focus).
  Off by default; no migration (new keys only).
- Both clients if the probe says so; retail-only control hidden, not greyed.

## Performance
Runs per craft start/stop only (a handful of events), no OnUpdate while idle; animation = Texture alpha/scale
AnimationGroups (engine-side, no Lua per frame). Allocation: one frame, created once. No per-plate work.

## Tests
Offline: Tools/offline craftvision.lua (detect, look picked, ends on stop/interrupt). In game: ONE kit test
(extend craftcast): craft one item, shots per look, verdicts from the log.
Size: medium.

## Probe result (q28ab, Forever 71542, 2026-12-22): 5/5
A craft (Linen Bandage, 3 s): TRADE_SKILL_CRAFT_BEGIN(spellID 3275) at +1.95 s, then UNIT_SPELLCAST_START
(same id, UnitCastingInfo name + 3.0 s length), then SUCCEEDED + STOP at +5.01 s, then ITEM_CRAFTED_RESULT.
spellID plain; GetRecipeInfo(id) returns the recipe, so a craft is told from other casts. An instant
First Aid cast (id 3273) also reports a recipe: use CRAFT_BEGIN (or a cast length > 0) to start, not
GetRecipeInfo alone. Not yet seen: an interrupted craft (STOP without SUCCEEDED) and retail.

## Where the rings sit (2026-12-22, the user)
An addon can't read the character's screen position (plates refuse it: memory plate-screen-position), so:
assume the camera starts behind the player. Anchor = a fixed screen spot (about 50% across, 57% down in the
user's shot), scaled by GetCameraZoom. With the crafting camera on, Cinematic sets the camera itself, so the
spot is exact. A "Move up/down" nudge covers shoulder offset or a moved camera. Looks B and C need no
position (screen edge, or the same spot / screen center). Untested: how well the zoom scaling tracks the
real hands; the in-game test takes one shot per zoom level and checks the rings against the model.

## Profession looks (2026-12-22, the user): Engineering and Tailoring dropped as "silly"
Kept for now: Alchemy, Cooking, Blacksmithing, Enchanting, Jewelcrafting, Inscription (mock: Tools/crafting-professions-mock.html).

(2026-12-22, the user: don't drop Engineering and Tailoring, redo them.) Redone: Engineering = blueprint dial + weld flashes; Tailoring = a stitch line sewing itself over soft cloth.

## Game textures (2026-12-22, the user: redraw with textures)
Mock redrawn with the game's own art: Cooldown/star4 (sparkles, glints, weld flash), starburst (strike bursts),
ping4 (rings, end ping, dials), Artifacts/ArtifactRunes (22 lit glyphs: Enchanting circle, Inscription). All additive
(ADD blend, tinted in code), read from the interface art export, never copied into the repo: the committed
template Tools/crafting-professions-mock.html has no art; `python -I Tools/crafting-mock-build.py` writes the
viewable copy to Tools/style-lab/out/ (git-ignored). No game texture for steam, bubbles, cloth: plain drawing.
Untested: the game's real spell-effect models in a model frame.

## Polish (2026-12-23, the user: more variance, a better finish, Cooking, sharper art)
Mock: Tools/craft-vision-polish-mock.html (`python -I Tools/craft-vision-polish-build.py` writes it, with the
game's textures, to Tools/style-lab/out/). Four ideas, each a switch in the mock:
1. Each craft differs: a seed per craft (speed -12%..+15%, mirrored or not, colour turn up to 14 degrees, the scatter
   falls differently: Hash(n + seed)).
2. A finish: the crafted item's icon rises out of the hands in a frame of its quality colour, a flare and a sharp ring
   (epic: a second ring), plus a flourish for each profession. Today's finish is one ring, burst and flash for all.
3. Cooking: a slow rotating heat ring behind the pan, a sizzle of hot streaks, steam. Alone or together.
4. Sharper art: today's pieces are 105-165 px crops drawn up to 300 px. Candidates (256-512 px, Glues model textures
   from the export; to prove per client): WarWithin RingEdge01 and Flare01, PortalSwirl01, Dragonflight Smoke_Soft_01,
   Earthen 8FX_Basic_Spark_Sheet.
Open: the quality and item come from TRADE_SKILL_ITEM_CRAFTED_RESULT (untested: probe), Glues textures on retail and
Classic Era (probe a texture by path), the offline lab (Dev/CraftVision.lua's own looks drawn with these textures).

## Finish by item quality (2026-12-23, the user: more rings and effects the higher the quality)
Mock: Tools/craft-vision-quality-mock.html (`python -I Tools/craft-vision-polish-build.py` writes it to
Tools/style-lab/out/). Today's finish takes only its colour and size from the quality (an epic gets a second ring).
Plan: five steps, all from the quality `TRADE_SKILL_ITEM_CRAFTED_RESULT` already gives us (C_Item.GetItemQualityByID):
| | Common | Uncommon | Rare | Epic | Legendary |
| rings | 1 | 2 | 2 | 3 | 4 |
| flare | - | small | yes | yes | big |
| turning rays | - | - | - | 1 | 2 (counter-turning) |
| orbiting motes / twinkles | - | 4 twinkles | 8 motes | 8 motes + 5 twinkles | 10 + 6 |
| ground ring | - | - | yes | yes | yes + wide shockwave |
| embers (out and sideways) | - | - | - | - | 8 |
| pulsing halo round the item | - | - | - | - | yes |
| finish length (s) | 2.0 | 2.2 | 2.6 | 3.0 | 3.6 |
Build: `Finish()` in Dev/CraftVision.lua gets a table per quality instead of `QCOL`/`QSIZE` + one `q >= 4` branch;
`FINISH_LEN` becomes per quality (the stop condition reads it). No new setting (the Finish switch covers it); no new
textures (ringedge-like `CraftRing`, `CraftFlare`, `burst`, `star`, `CraftStreak`). Nothing rises in a column.
Cost: up to about 44 pieces at the legendary peak, only while its finish shows (pool cap 64; the look underneath has
faded by then). Open: how the real finish reads on a bright background (the mock's screen blend is kinder than the
game's add), a crit or multicraft (the result carries them: a later idea), quality 6+ (artifact, heirloom) = legendary.

Built 2026-12-23 (Finish() with a QT table; Cooking and the blacksmith/cooking flourishes trimmed so an epic finish keeps the pool under 60; rays use CraftFlare). Run 31 shows each quality in the game.
Built 2026-12-23 (the three-looks mock): Alchemy fog weaker; Cooking is rising heat (CraftFog squashed tall) with no ring, sizzle or steam; Leatherworking sews a wobbly sine seam with thumps, scraps and tan dust every fourth stitch. Run 34 shows them in the game.

## Quality in the base look (planned 2026-12-23, mock only)

Mock: Tools/craft-vision-quality-base-mock.html (A tint and gain, B halo, C motes, D a quiet blend).
- Same rule for all ten looks, applied in `Update` around `look.draw`: a size and strength gain, a small tint toward the quality color, then the extras (halo from rare, motes from uncommon, a slow flare for legendary). Common stays as today.
- Quality is only known at the end today (TRADE_SKILL_ITEM_CRAFTED_RESULT). At the start it could come from the recipe's output: `C_TradeSkillUI.GetRecipeOutputItemData(spellID)` exists on Forever. Not tried in game: the first run must log what it returns at CRAFT_BEGIN (and on retail and Classic Era, which may not have it; then the base stays as today).
- Pool: extras add up to 8 pieces; alchemy peaks at 52 of 64 and leatherworking at 53, so the offline check pins the peak for the top quality.
- Test: extend `craftvision.lua` (peak per quality), and the `looks` step of craftcast (one shot at legendary).

## Craft Vision page, second take (planned 2026-12-23, mock only)

Mock: `Tools/craft-vision-menu-v2-mock.html` (built by `Tools/craft-vision-polish-build.py` into `Tools/style-lab/out/`).

What the user asked, and what each becomes:
- **In Moments.** `Options.lua` tile `section = "World"` -> `"Moments"`, last of that section.
- **Cooking and First Aid last.** `ORDER` in `Dev/CraftVision.lua`: both moved to the end (tests that walk `ns.CRAFT_VISION_LOOKS` keep working; the looks test order changes).
- **Only what you have learned, and a way to see more.** Learned list read when the page opens (not per frame): retail `GetProfessions()` + `GetProfessionInfo` (its skill line id -> `LOOK_OF`); Classic-style clients by skill line name, as `Visions/CardMoments.lua` ReadProfessions does. Last row "Show all" (no count) shows the rest dimmed, "Not learned", still settable. New key `craftVisionShowAll` (default off).
- **Eye only on mouse-over** of a row (as the Overview menu), lit while it plays.
- **Vary each craft:** the row goes. Behavior stays as today (always on). `craftVisionVary` stays a hidden test knob (tests turn it off for steady shots); no UI.
- **Per profession.** Click a row: its options open under the list (strength, height, finish ring, show for, skipped items); click again: closed. Nothing open until a click. Keys `craftVisionStrength_<look>`, `craftVisionNudge_<look>`, `craftVisionFinish_<look>`; unset falls back to today's single value, so no migration (dev only, no players). Read once at `Begin` into `run`, never per frame.
- **Filter.** Per profession: item types (a switch each, all on) and single skipped items (add the last item crafted, or shift-click an item into the box, each with an x). Decided at `TRADE_SKILL_CRAFT_BEGIN`, where the item is already read for quality: `GetRecipeOutputItemData` -> itemID -> `C_Item.GetItemInfoInstant` (class, subclass; sync, no cache wait). Recipes with no item (enchants) count as a type "Enchants". No filter set = no extra call.
- **Hide cast bar** stays one switch for all, under General (it is the game's bar).

Performance: the page work runs on open and on click only. In play: one `GetItemInfoInstant` per craft start, only when a type or item filter is set; per-profession values copied into `run` at start (no string building per frame).

Unknown (one probe run, to queue after the OK): the exact item classes each profession's recipes make (type lists in the mock are examples; the real ones come from the game's class names), whether the learned list reads right on Forever and Classic Era, and that `GetItemInfoInstant` gives class/subclass at craft start.

Questions for the user: (1) options open below the list (mocked, the picture stays in view) or on their own screen? (2) is the hide cast bar under General right? (3) item types only and single items, or a minimum quality too?

## Clear-center looks (mock 2026-12-23)

The user, after a screenshot of Tailoring over a crafting character: the looks layer over the player and their hand animation; Enchanting's spirals and Leatherworking's stitching too. Mock: `Tools/craft-vision-clear-center-mock.html` (built into `Tools/style-lab/out/`): Today, A and B for Tailoring, Alchemy, Enchanting, Leatherworking, with a dashed hands zone. Not in it: the finish, the quality extras, the additive blend. The looks sit at one fixed spot because an addon can't read where the character is; with a window open the view may shift, so a size and a left/right slider per profession may still be wanted. Not built.
