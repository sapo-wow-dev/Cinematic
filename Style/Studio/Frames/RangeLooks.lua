-- Range Vision's looks in the Style Studio (Tools/range-looks-style-plan.md,
-- the user 2026-12-02: "each setting gets its own style page"): one editor
-- frame per look ("range:<id>"), its own settings, shown on Range Look Style
-- (the Style hub's Range Hint Style page, its look picked there) and in the
-- Studio's rail after Range Vision. Defaults and drawing: Visions/RangeLooks.lua
-- (ns.RANGE_LOOK_STYLE); with Style left out the looks draw as they start.
local _, ns = ...
ns.Module("visions", function() -- (a Vision's look: with Visions loaded, Style or not. Fix card Tools/audits/2026-12-06-vision-looks-without-style.md)
if not ns.RANGE_LOOK_STYLE then return end -- (Visions left out: no Range Vision)
local L = ns.L
local Studio = ns.Studio
local R = Studio.R

local function V(db, key)
	local value = db[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
local function Refresh()
	if ns.RangeHintRefresh then ns.RangeHintRefresh() end
	if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
end
local function Shown() return (not ns.ModuleLoaded or ns.ModuleLoaded("visions")) and ns.RangeLooks ~= nil end
local function Test() if ns.RangeLooks then ns.RangeLooks.Test(true) end end
local function Testing() return ns.RangeLooks and ns.RangeLooks.Testing() or false end
local function Stop() if ns.RangeLooks then ns.RangeLooks.Test(false) end end

-- A group from rows and lists of rows (Common's three), in order.
local function Group(recipe, ...)
	local props = {}
	for i = 1, select("#", ...) do
		local each = select(i, ...)
		if type(each) == "table" and each.kind == nil and each[1] then
			for _, prop in ipairs(each) do props[#props + 1] = prop end
		elseif each then
			props[#props + 1] = each
		end
	end
	return R.Group(recipe, unpack(props))
end
-- Every look's own: its color (or the mark's), opacity (a list: Group spreads it).
local function Common(id, colorLabel, ownTip)
	local p = "rangeLook" .. id
	return {
		R.Switch(p .. "Own", colorLabel or L["Own color"],
			{ tip = ownTip or L["Its own color; off, the spell icon's color."] }),
		R.Swatch(L["Color"], { p .. "R", p .. "G", p .. "B" }, { tip = L["Its own color."],
			test = function(db) return V(db, p .. "Own") end }),
		R.Slider(p .. "Alpha", L["Opacity"], 10, 100, 5, "%", { scale = 100, tip = L["How solid it is."] }),
	}
end
local function Fade(id, tip)
	return R.Slider("rangeLook" .. id .. "Fade", L["Fade"], 0, 1500, 50, "ms", { scale = 1000,
		tip = tip or L["How long it takes to come and go, a step at a time."] })
end
local function Length(id)
	return R.Slider("rangeLook" .. id .. "Length", L["Length"], 300, 2500, 50, "ms", { scale = 1000,
		tip = L["How long it plays."] })
end
-- (2026-12-25, Visions/RangeArrive.lua: it moves while it's up, and plays something as you come into range.)
local function Moves(id, tip)
	return R.Switch("rangeLook" .. id .. "Motion", L["Moves"], { tip = tip or L["It moves a little while you're out of range."] })
end
local function Arrives(id)
	return R.Switch("rangeLook" .. id .. "Arrive", L["Moves as you come in"], { tip = L["What it does as you come into range; off, it just fades."] })
end
local RING_LINES = { { "thin", L["Thin"] }, { "normal", L["Normal"] }, { "bold", L["Bold"] } }
local function Ripple(id, where)
	local p = "rangeLook" .. id
	return {
		Group("Look", Common(id),
			R.Slider(p .. "Size", L["Size"], 60, 400, 10, "px", { tip = L["How wide it grows."] }),
			R.Choice(p .. "Line", L["Line"], RING_LINES, { tip = L["How thick its ring is."] }),
			R.Slider(p .. "Rings", L["Rings"], 1, 3, 1, nil, { tip = L["How many rings, one after the other."] })),
		R.Group("Motion", Length(id), Arrives(id)),
	}, where
end

-- id, label, the look's name (its list entry or tick), its groups.
local LOOKS = {
	{ "Trail", L["Trail"], "rangeLookTrail", {
		Group("Look", Common("Trail"),
			R.Slider("rangeLookTrailSize", L["Size"], 30, 300, 10, "%", { scale = 100, tip = L["How big its marks are."] }),
			R.Slider("rangeLookTrailMost", L["Most marks"], 1, 4, 1, nil, { tip = L["The most marks it shows, one per step."] })),
		R.Group("Place",
			R.Slider("rangeLookTrailRise", L["Rise"], 0, 80, 1, "px", { tip = L["How far up its first mark sits."] }),
			R.Slider("rangeLookTrailSpacing", L["Spacing"], 4, 40, 1, "px", { tip = L["Space between its marks."] })),
		R.Group("Motion", Moves("Trail"), Arrives("Trail"), Fade("Trail")),
	} },
	-- (The reticle, 2026-12-04: its rows drop off bottom up as you come into
	-- range, top down back as you leave; Line, the art's weight as the
	-- rings'; Fade, each row's fall.)
	{ "Reticle", L["Reticle"], "rangeLookReticle", {
		Group("Look", Common("Reticle"),
			R.Slider("rangeLookReticleSize", L["Size"], 50, 300, 10, "%", { scale = 100, tip = L["How big it is."] }),
			R.Choice("rangeLookReticleLine", L["Line"], RING_LINES, { tip = L["How thick its lines are."] }),
			R.Slider("rangeLookReticleMost", L["Rows"], 1, 4, 1, nil,
				{ tip = L["How many rows it has. They drop off as you come into range."] })),
		R.Group("Place",
			R.Slider("rangeLookReticleRise", L["Rise"], -60, 160, 1, "px", { tip = L["How far up its top row sits."] }),
			R.Slider("rangeLookReticleSpacing", L["Spacing"], 6, 30, 1, "px", { tip = L["Space between its rows."] })),
		R.Group("Motion", Moves("Reticle"), Arrives("Reticle"),
			Fade("Reticle", L["How long each row takes to fall away, or come back."])),
	} },
	-- (Ripple: Under you's choice since 2026-12-05, rings while out of range
	-- and one more as you come in; Length, each ring's.)
	{ "RippleYou", L["Ripple"], "rangeLookRippleYou", (Ripple("RippleYou")) },
	-- (March and Halo, 2026-12-10, the user: the game's own art from run
	-- qb958, "with some animation groups they could look cool". Tint off:
	-- the art's own colors, as picked.)
	{ "March", L["March"], "rangeLookMarch", {
		Group("Look",
			R.Choice("rangeLookMarchArt", L["Art"], { { "tutorial", L["Gold chevrons"] }, { "cursor", L["Sharp chevrons"] },
				{ "waypoint", L["Triangles"] }, { "pageup", L["Outlined chevrons"] }, { "target", L["Target rings"] } },
				{ tip = L["Which arrows point ahead of you."] }),
			R.Switch("rangeLookMarchTint", L["Tint"], { tip = L["Colored as below; off, the art's own colors."] }),
			Common("March"),
			R.Slider("rangeLookMarchSize", L["Size"], 50, 200, 10, "%", { scale = 100, tip = L["How big they are."] }),
			R.Slider("rangeLookMarchMost", L["Most marks"], 1, 4, 1, nil, { tip = L["The most marks it shows, one per step."] })),
		R.Group("Place",
			R.Slider("rangeLookMarchSpacing", L["Spacing"], 4, 60, 1, "px", { tip = L["Space between its marks."] }),
			R.Slider("rangeLookMarchRise", L["Rise"], -80, 160, 1, "px", { tip = L["How far up from your spot it starts."] })),
		R.Group("Motion",
			R.Switch("rangeLookMarchMotion", L["Moves"], { tip = L["A wave runs forward through them while out of range."] }),
			Arrives("March"), Fade("March")),
	} },
	{ "Halo", L["Halo"], "rangeLookHalo", {
		Group("Look",
			R.Choice("rangeLookHaloArt", L["Art"], { { "select", L["Bright ring"] }, { "swirl", L["Soft ring"] },
				{ "ping", L["Thin ring"] }, { "glow", L["Glow ring"] }, { "spinner", L["Spinner"] },
				{ "spellcircle", L["Spell circle"] } },
				{ tip = L["Which ring lies at your feet."] }),
			R.Switch("rangeLookHaloTint", L["Tint"], { tip = L["Colored as below; off, the art's own colors."] }),
			Common("Halo"),
			R.Slider("rangeLookHaloSize", L["Size"], 50, 200, 10, "%", { scale = 100, tip = L["How big it is."] }),
			R.Switch("rangeLookHaloFlash", L["Flash as you come in"], { tip = L["It flashes bigger once as you come into range."] })),
		R.Group("Place",
			R.Slider("rangeLookHaloGrow", L["Grow per step"], 0, 40, 1, "px", { tip = L["How much wider each step out makes it."] }),
			R.Slider("rangeLookHaloRise", L["Rise"], -80, 80, 1, "px", { tip = L["How far up from your spot it sits."] })),
		R.Group("Motion",
			R.Switch("rangeLookHaloMotion", L["Moves"], { tip = L["While out of range: the ring pulses, or an echo ripples out of it."] }),
			-- (Only the rings uneven round: an even one's turn can't be seen.)
			R.Switch("rangeLookHaloSpin", L["Spins"], { tip = L["While out of range the ring turns, flat on the ground."],
				test = function(db) local art = V(db, "rangeLookHaloArt") return art == "spinner" or art == "swirl" end }),
			Fade("Halo")),
	} },
	-- (Self highlight, Under you's tick, 2026-12-10, the user: the game's own
	-- Self Highlight while out of range. Its parts as the game's dropdown
	-- picks them; no color, size or opacity: the game draws it.)
	{ "SelfHighlight", L["Self highlight"], "rangeLookSelfHighlight", {
		Group("Look",
			R.Switch("rangeLookSelfHighlightCircle", L["Circle"],
				{ tip = L["A ring on the ground under you, its arrow pointing where you face."] }),
			R.Switch("rangeLookSelfHighlightOutline", L["Outline"], { tip = L["An outline round your character."] }),
			R.Switch("rangeLookSelfHighlightIcon", L["Icon"], { tip = L["An icon over your character."] })),
	} },
	-- (Click: one page since 2026-12-12, its line and its ring a part each; two
	-- pages before. The ring's Show: with a line picked; Look on Ring is the
	-- ring alone, so it stays on.)
	{ "Click", L["Click"], "rangeLookClick", { parts = {
		{ id = "line", label = L["Line"], groups = {
			Group("Look", Common("Click", L["Own color"], L["Its own color while you're out of range; off, the spell icon's color."]),
				R.Swatch(L["In range color"], { "rangeLookClickInR", "rangeLookClickInG", "rangeLookClickInB" },
					{ tip = L["Its color when your target's already in range."] }),
				-- (Its shape: Click's Look on Range Vision's page, not a row here.)
				R.Slider("rangeLookClickSize", L["Size"], 30, 300, 10, "%", { scale = 100, tip = L["How big it is."] }),
				R.Slider("rangeLookClickTail", L["Tail"], 5, 100, 5, "%", { scale = 100,
					tip = L["How long its tail is, a share of the way."] })),
			R.Group("Motion",
				R.Slider("rangeLookClickSpeed", L["Speed"], 100, 2000, 50, "ms", { scale = 1000,
					tip = L["How long it takes to fly the height of your screen. The same speed however close you click."] }),
				R.Switch("rangeLookClickArrive", L["Breaks out of range"], { tip = L["Out of range it breaks apart on its way to you; off, it reaches you either way."] })),
		} },
		{ id = "ring", label = L["Ring"], groups = {
			Group("Look", R.Switch("rangeLookClickRing", L["Show"], {
					tip = L["A ring where you click, with the line. With Click's Look on Ring, it's always on."],
					test = function(db) return V(db, "rangeLookClick") ~= "ring" end }),
				Common("ClickRing", L["Own color"], L["Its own color while you're out of range; off, the spell icon's color."]),
				R.Swatch(L["In range color"], { "rangeLookClickRingInR", "rangeLookClickRingInG", "rangeLookClickRingInB" },
					{ tip = L["Its color when your target's already in range."] }),
				R.Slider("rangeLookClickRingSize", L["Size"], 30, 300, 10, "%", { scale = 100, tip = L["How big it is."] })),
			R.Group("Motion",
				R.Slider("rangeLookClickRingLength", L["Length"], 50, 1500, 25, "ms", { scale = 1000,
					tip = L["How long it shows, growing as it fades."] }),
				R.Switch("rangeLookClickRingArrive", L["Closes or breaks"], { tip = L["In range it closes on the click; out of range it breaks. Off, it only grows."] })),
		} },
	} } },
	{ "Brackets", L["Lock-on brackets"], "rangeLookBrackets", {
		-- (Art, 2026-12-09: ours, or the game's own the user picked, run qafab.)
		Group("Look",
			R.Choice("rangeLookBracketsArt", L["Art"], { { "ours", "Cinematic" }, { "bold", L["Bold"] }, { "ornate", L["Ornate"] },
				{ "gold", L["Gold"] } },
				{ tip = L["Which corners: ours, the game's bold or ornate ones, or gold ones (the last two in their own colors)."] }),
			Common("Brackets"),
			R.Slider("rangeLookBracketsCorner", L["Corner"], 4, 30, 1, "px", { tip = L["How long each corner's arms are."] }),
			R.Slider("rangeLookBracketsThick", L["Thickness"], 1, 6, 1, nil, { tip = L["How thick our corners are."],
				test = function(db) return V(db, "rangeLookBracketsArt") == "ours" end }),
			R.Switch("rangeLookBracketsShut", L["Flash as they shut"], { tip = L["They flash once as you come into range."] })),
		R.Group("Place",
			R.Slider("rangeLookBracketsGap", L["Gap per step"], 0, 20, 1, "px", { tip = L["How much further apart each step out puts them."] })),
		R.Group("Motion", Moves("Brackets"), Fade("Brackets")),
	} },
	-- (Arrows and Beacon, 2026-12-09, the user: the game's own art from runs
	-- qe762, qe663 and qafab, "with some animations they could look cool".
	-- Tint off: the art's own colors, as picked.)
	{ "Arrows", L["Arrows"], "rangeLookArrows", {
		Group("Look",
			R.Choice("rangeLookArrowsArt", L["Art"], { { "arrows", L["Arrows"] }, { "pointers", L["Pointers"] } },
				{ tip = L["Which arrows point in at the bar."] }),
			R.Switch("rangeLookArrowsTint", L["Tint"], { tip = L["Colored as below; off, the art's own gold."] }),
			Common("Arrows"),
			R.Slider("rangeLookArrowsSize", L["Size"], 50, 200, 10, "%", { scale = 100, tip = L["How big they are."] }),
			R.Switch("rangeLookArrowsShut", L["Flash as they shut"], { tip = L["They flash once as you come into range."] })),
		R.Group("Place",
			R.Slider("rangeLookArrowsGap", L["Gap per step"], 0, 20, 1, "px", { tip = L["How much further out each step puts them."] })),
		R.Group("Motion",
			R.Switch("rangeLookArrowsNudge", L["Nudge"], { tip = L["They poke in at the bar about once a second while it's out of range."] }),
			Fade("Arrows")),
	} },
	{ "Beacon", L["Beacon"], "rangeLookBeacon", {
		Group("Look",
			R.Choice("rangeLookBeaconArt", L["Art"], { { "ring", L["Ring"] }, { "diamond", L["Diamond"] },
				{ "arrow", L["Arrow"] }, { "circle", L["Circle"] } }, { tip = L["Which mark shows over the nameplate."] }),
			R.Switch("rangeLookBeaconTint", L["Tint"], { tip = L["Colored as below; off, the art's own colors."] }),
			Common("Beacon"),
			R.Slider("rangeLookBeaconSize", L["Size"], 50, 200, 10, "%", { scale = 100, tip = L["How big it is."] })),
		R.Group("Place",
			R.Slider("rangeLookBeaconRise", L["Rise"], -20, 80, 1, "px", { tip = L["How far over the nameplate it sits."] })),
		R.Group("Motion",
			R.Switch("rangeLookBeaconMotion", L["Moves"], { tip = L["While out of range: the ring turns, the diamond spins, the arrow bobs, the circle pulses."] }),
			R.Switch("rangeLookBeaconLand", L["Lands"], { tip = L["It drops onto the nameplate and fades as you come into range."] }),
			Fade("Beacon")),
	} },
	-- (The target frame's two, 2026-12-12, from the mockups the user picked.)
	{ "FrameFade", L["Faded portrait"], "rangeLookFrameFade", {
		Group("Look",
			R.Slider("rangeLookFrameFadeGray", L["Gray"], 0, 100, 5, "%", { scale = 100,
				tip = L["How much of the portrait's color goes while out of range."] }),
			R.Slider("rangeLookFrameFadeDim", L["Darker"], 0, 90, 5, "%", { scale = 100,
				tip = L["How much darker the portrait gets while out of range."] })),
		R.Group("Motion", Arrives("FrameFade"), Fade("FrameFade", L["How long it takes to fade and come back."])),
	} },
	{ "FrameRing", L["Portrait ring"], "rangeLookFrameRing", {
		Group("Look",
			R.Choice("rangeLookFrameRingArt", L["Art"], { { "ours", "Cinematic" }, { "runes", L["Runes"] } },
				{ tip = L["Which ring: ours, or the game's ring of runes."] }),
			Common("FrameRing"),
			R.Choice("rangeLookFrameRingLine", L["Line"], RING_LINES, { tip = L["How thick its ring is."] }),
			R.Switch("rangeLookFrameRingGlint", L["Closing flash"], { tip = L["It flashes once as you come into range."] })),
		R.Group("Motion",
			R.Drop("rangeLookFrameRingAnim", L["Animation"], ns.RangeRingAnims,
				{ tip = L["How it moves while it shows. On a portrait shape from Style that isn't round, they all breathe."] }),
			R.Slider("rangeLookFrameRingSpeed", L["Speed"], 50, 200, 10, "%", { scale = 100, tip = L["How fast it moves."],
				shown = function(db) return V(db, "rangeLookFrameRingAnim") ~= "still" end }),
			Fade("FrameRing")),
	} },
	-- (Vignette, 2026-12-05: Screen edge's one look with the letterbox, the
	-- user: Warm edge, Focus pull, Top edge and One edge flash "all look bad".)
	{ "Vignette", L["Vignette"], "rangeLookVignette", {
		Group("Look", Common("Vignette", L["Own color"], L["Its own color; off, the spell icon's color."]),
			R.Slider("rangeLookVignetteStrength", L["Strength"], 10, 100, 5, "%", { scale = 100,
				tip = L["How dark it is at the corners."] }),
			R.Slider("rangeLookVignetteReach", L["Reach"], 10, 60, 5, "%", { scale = 100,
				tip = L["How far in it comes, far out of range."] })),
		R.Group("Motion", Moves("Vignette"), Arrives("Vignette"), Fade("Vignette")),
	} },
	{ "Letterbox", L["Letterbox squeeze"], "rangeLookLetterbox", {
		Group("Look", Common("Letterbox", L["Own color"], L["The bars' own color; off, the spell icon's color."]),
			R.Slider("rangeLookLetterboxHeight", L["Height per step"], 1, 10, 0.5, "%", { scale = 100,
				tip = L["How far in each bar comes per step."] }),
			R.Slider("rangeLookLetterboxFeather", L["Feather"], 0, 60, 2, "px", {
				tip = L["A soft edge inside each bar; 0 is a hard edge."] })),
		R.Group("Motion", Moves("Letterbox"), Arrives("Letterbox"), Fade("Letterbox")),
	} },
	-- (The game's ground cone, and its slash over the enemy, 2026-12-25.)
	{ "Cone", L["Cone"], "rangeLookCone", {
		Group("Look", Common("Cone"),
			R.Slider("rangeLookConeSize", L["Size"], 50, 200, 10, "%", { scale = 100, tip = L["How big it is."] })),
		R.Group("Place",
			R.Slider("rangeLookConeRise", L["Rise"], -80, 80, 1, "px", { tip = L["How far up from your spot it sits."] })),
		R.Group("Motion", Moves("Cone"), Arrives("Cone"), Fade("Cone")),
	} },
	{ "Claws", L["Claws"], "rangeLookClaws", {
		Group("Look", Common("Claws"),
			R.Slider("rangeLookClawsSize", L["Size"], 50, 200, 10, "%", { scale = 100, tip = L["How big it is."] })),
		R.Group("Place",
			R.Slider("rangeLookClawsRise", L["Rise"], -120, 40, 1, "px", { tip = L["How far over or under the nameplate it plays."] })),
	} },
	{ "Breathe", L["Camera breathes"], "rangeLookBreathe", {
		R.Group("Motion",
			R.Slider("rangeLookBreatheFar", L["How far"], 0.5, 5, 0.5, nil, { tip = L["How far back the camera eases, in yards."] }),
			R.Slider("rangeLookBreatheSpeed", L["Speed"], 0, 20, 1, nil, {
				tip = L["Yards a second it moves; 0 is the game's own zoom speed."] })),
	} },
	{ "Lean", L["Camera leans"], "rangeLookLean", {
		R.Group("Motion",
			R.Slider("rangeLookLeanTurn", L["Turn"], 10, 100, 5, "%", { scale = 100, tip = L["How far it turns toward your target."] }),
			R.Slider("rangeLookLeanTilt", L["Tilt"], 0, 100, 5, "%", { scale = 100, tip = L["How far it tilts toward your target."] }),
			Fade("Lean", L["How long it takes to turn and come back."])),
	} },
}
ns.RANGE_LOOK_FRAMES = {} -- [the look's name] = its Studio frame id (Range Look Style's picker)
ns.RANGE_LOOK_ORDER = {} -- { name, label } in the picker's order
for i, each in ipairs(LOOKS) do
	ns.RANGE_LOOK_ORDER[#ns.RANGE_LOOK_ORDER + 1] = { each[3], each[2] }
	local id, label, name, groups = each[1], each[2], each[3], each[4]
	ns.StyleFrame("range:" .. id, {
		label = label, band = "Visions", sub = "Combat", subRank = 3 + i / 100, page = "Range Vision",
		switch = "rangeHintStyle", shown = Shown, refresh = Refresh,
		preview = function(parent, width) return ns.RangeLookPreview and ns.RangeLookPreview(parent, width, name) end,
		test = Test, testing = Testing, stop = Stop,
		parts = groups.parts or { { id = "look", label = L["Look"], groups = groups } },
	})
	ns.RANGE_LOOK_FRAMES[name] = "range:" .. id
end
-- Range Look Style's picker: the mark and the spell icon first, then every
-- look, each under its tab's name as a heading (the user 2026-12-03: "no
-- indicator for what category these are"), tabs in Range Vision's order.
-- Made once, when the page is first opened.
-- (The tabs' own names, Options.lua's lookTabs: one name each.)
local TAB_NAMES = { L["Under you"], L["Nameplate"], L["Screen edge"], L["Camera"], L["Click"], L["Self highlight"],
	L["Target frame"] }
-- (Range Vision's rows' order: Self highlight's row, tab 6, under Under you's;
-- Target frame's, tab 7, under Nameplate's.)
local TAB_ORDER = { 1, 6, 2, 7, 3, 4, 5 }
function ns.RangeLookPickList()
	-- (The Mark: gone from Under you 2026-12-05; the spell icon keeps the mark's editor.)
	local byTab = { { { value = "spell", text = L["Spell icon"] } } }
	for _, each in ipairs(ns.RANGE_LOOK_ORDER) do
		local tab = ns.RangeLookTab and ns.RangeLookTab(each[1]) or 1
		byTab[tab] = byTab[tab] or {}
		local list = byTab[tab]
		list[#list + 1] = { value = each[1], text = each[2] }
	end
	local out = {}
	for _, tab in ipairs(TAB_ORDER) do
		if byTab[tab] then
			out[#out + 1] = { title = TAB_NAMES[tab] }
			for _, choice in ipairs(byTab[tab]) do out[#out + 1] = choice end
		end
	end
	return out
end
-- (Its keys under Range Hint Style's switch: off, every look draws as it starts.)
-- (Not the looks' own switches: the ticks and the rows' lists. The click
-- ring's Show is on this page, so it's the page's.)
local own = {}
for _, t in ipairs(ns.RANGE_LOOK_TICKS or {}) do own[t.key] = true end
for _, c in ipairs(ns.RANGE_LOOK_CHOICES or {}) do own[c.key] = true end
local keys, listed = {}, {}
for id in pairs(ns.RANGE_LOOK_STYLE) do
	for key in pairs(ns.DEFAULTS) do
		-- (listed: "Click"'s prefix takes in ClickRing's keys too, once each.)
		if key:sub(1, #("rangeLook" .. id)) == "rangeLook" .. id and key ~= "rangeLook" .. id and not own[key]
			and not listed[key] then
			listed[key] = true
			keys[#keys + 1] = key
		end
	end
end
if ns.SetPageMaster then ns.SetPageMaster(keys, "rangeHintStyle") end
end) -- (ns.Module "visions")
