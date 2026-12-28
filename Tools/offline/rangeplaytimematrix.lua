-- When Range Vision's looks play and in what color (Visions/RangeLooks.lua, RangeArrive.lua; card
-- Tools/audits/2026-12-28-range-look-timing.md), offline:
--   python -I Tools/offline/run.py Tools/offline/rangeplaytimematrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Run, db = env.ns, env.Run, env.ns.db
env.EventMode()
C_Texture.GetAtlasInfo = function() return { file = "sheet", width = 40, height = 40, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
-- (The looks' own state: what's playing. Read out of the call that reports it, there on the old code too.)
local live
for i = 1, 60 do
	local name, value = debug.getupvalue(env.RL.State, i)
	if name == "live" then live = value break end
	if not name then break end
end
assert(live and live.arr and live.flashOf, "the looks' state")
-- (The target frame's portrait, for its ring.)
local tf = CreateFrame("Frame")
tf.TargetFrameContainer = CreateFrame("Frame", nil, tf)
local portrait = tf.TargetFrameContainer:CreateTexture()
tf.TargetFrameContainer.Portrait = portrait
portrait.SetDesaturation = function() end
portrait.GetVertexColor = function() return 1, 1, 1, 1 end
portrait.GetWidth = function() return 58 end
portrait.GetParent = function() return tf.TargetFrameContainer end
TargetFrame = tf
local hidden = false
ns.IsCineModeOn = function() return hidden end
ns.RowOnNow = function() return not hidden end
db.handleRangeHint = true
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local function Clean()
	hidden = false
	env.Target(false)
	Run(3)
	env.Only()
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^rangeCopy") or key:find("^rangePlaceWhen") or key:find("^rangePlaceSpell") or key:find("Own$")) then db[key] = nil end
	end
	for _, key in pairs(ns.RANGE_KEEP_KEY) do db[key] = 0 end
	db.rangeHintColorBy, db.handleRangeHint = nil, true
	Refresh()
	Run(0.2)
end
local function All(value) for _, id in ipairs({ 116, 133, 2136 }) do env.Answer(id, value) end end
local function A(region) return region and (rawget(region, "_a") or 0) or 0 end

-- Claws: once for each enemy, as you're first out of its range.
local function Claw() local rig = env.RL.Rig() return rig.extra and rig.extra.claw end
local function Slashed(seconds)
	local any = false
	for _ = 1, seconds / 0.05 do Run(0.05) any = any or (Claw() and Claw():IsShown() and env.RL.Rig().plate:IsShown() and A(Claw()) > 0.01) or false end
	return any
end
Matrix.Run({
	name = "range-claws", fixed = { client = client },
	dims = { { "enemy", { "first", "next", "next-midway" } }, { "showin", { "on", "off-then-on" } } },
	cell = function(c)
		Clean()
		db.rangeLookPlate, db.rangePlaceWhenPlate = "claws", "out"
		Refresh()
		All(false)
		if c.enemy ~= "first" then
			env.Target(true)
			Run(c.enemy == "next" and 3 or 0.15)
			env.Target(true) -- (another enemy, straight from the last)
		else env.Target(true) end
		if c.showin == "off-then-on" then
			env.Target(false) Run(1)
			hidden = true
			env.Target(true)
			Refresh()
			Run(1.5)
			hidden = false
			Refresh()
		end
		return Slashed(1.5) and "slashes" or "nothing"
	end,
	pins = { { "", "slashes" } },
})

-- Coming in: what a look plays, by its When.
Matrix.Run({
	name = "range-arrival-when", fixed = { client = client },
	dims = { { "when", { "out", "always", "in", "arrive", "leave" } }, { "look", { "Halo", "Beacon", "Arrows" } } },
	cell = function(c)
		Clean()
		local family = c.look == "Halo" and "You" or "Plate"
		db["rangeLook" .. family], db["rangePlaceWhen" .. family] = c.look:lower(), c.when
		db[ns.RANGE_KEEP_KEY[family]] = 0
		Refresh()
		All(false)
		env.Target(true)
		Run(4) -- (a leave row's time up over)
		All(true)
		Run(0.1)
		local s = live
		return (s.arr[c.look] or (s.flashOf[family] or 0) > 0 or family == "You" and s.flashYou > 0) and "plays" or "nothing"
	end,
	pins = { { "", "plays" }, { "when=leave", "nothing" } },
})

-- An arrival playing as another enemy, already in range, is targeted.
Matrix.Run({
	name = "range-arrival-next", fixed = { client = client },
	dims = { { "look", { "Beacon", "Arrows", "Brackets", "FrameRing", "Vignette", "Letterbox" } }, { "when", { "out", "always" } } },
	cell = function(c)
		Clean()
		local family = (c.look == "Vignette" or c.look == "Letterbox") and "Edge" or c.look == "FrameRing" and "Frame" or "Plate"
		db["rangeLook" .. family] = c.look == "FrameRing" and "portraitring" or c.look:lower()
		db["rangePlaceWhen" .. family] = c.when
		Refresh()
		All(false)
		env.Target(true)
		Run(2)
		All(true)
		Run(0.1)
		local s = live
		local before = (s.arr[c.look] or (s.flashOf[family] or 0) > 0 or s.flashFrame > 0) and "played" or "nothing"
		env.Target(true)
		Run(0.05)
		return before .. ", then " .. ((s.arr[c.look] or (s.flashOf[family] or 0) > 0 or s.flashFrame > 0) and "still plays" or "over")
	end,
	-- (The screen's edge is no enemy's: it plays out.)
	pins = { { "", "played, then over" }, { "look=Vignette", "played, then still plays" }, { "look=Letterbox", "played, then still plays" } },
})

-- Range Vision off while a look is up, no target, on again.
Matrix.Run({
	name = "range-off-and-on", fixed = { client = client },
	dims = { { "camera", { "none", "breathe", "lean" } }, { "look", { "vignette", "letterbox" } } },
	cell = function(c)
		Clean()
		db.rangeLookEdge, db.rangePlaceWhenEdge = c.look, "out"
		if c.camera ~= "none" then db.rangeLookCamera, db.rangePlaceWhenCamera = c.camera, "out" end
		Refresh()
		All(false)
		env.Target(true)
		Run(3)
		db.handleRangeHint = false
		Refresh()
		Run(0.05)
		env.Target(false)
		Run(0.1)
		db.handleRangeHint = true
		Refresh()
		local most = 0
		for _ = 1, 10 do
			Run(0.05)
			local F = env.RL.frames
			local edge = env.RL.Rig().edge
			local a = c.look == "vignette" and (live.kOf.Vignette or 0) or (live.kOf.Letterbox or 0)
			if edge:IsShown() and F then most = math.max(most, a) end
		end
		return most > 0.02 and "flashes" or "nothing"
	end,
	pins = { { "", "nothing" } },
})

-- Color by the spell's school: each look its own row's spell's.
GetSpellSchool = nil
local SCHOOL = { [116] = "frost", [133] = "fire", [2136] = "fire" }
local plainColor = ns.RangeHintMarkColor
ns.RangeHintMarkColor = function(spell, near)
	if db.rangeHintColorBy == "school" then local s = SCHOOL[spell] return s == "frost" and 0.1 or s == "fire" and 0.9 or 0.5, 0, 0 end
	return plainColor(spell, near)
end
local NAME = { ["0.100"] = "frost", ["0.900"] = "fire", ["0.500"] = "no spell" }
Matrix.Run({
	name = "range-school-color", fixed = { client = client },
	dims = { { "you", { "icon", "none" } }, { "row", { "frost", "fire" } }, { "moment", { "up", "target-dropped" } }, { "by", { "school", "one" } } },
	cell = function(c)
		Clean()
		db.rangeHintColorBy = c.by == "school" and "school" or nil
		if c.you == "icon" then db.rangeLookYou, db.rangePlaceWhenYou, db.rangePlaceSpellYouMAGE = "spell", "out", 116 end
		db.rangeLookEdge, db.rangePlaceWhenEdge, db.rangeLookVignetteOwn = "vignette", "out", false
		db.rangePlaceSpellEdgeMAGE = c.row == "frost" and 116 or 133
		Refresh()
		All(false)
		env.Target(true)
		Run(2)
		if c.moment ~= "up" then env.Target(false) Run(0.05) end
		local v = env.RL.frames.vignette.topLeft
		local gradient, color = rawget(v, "_gradient"), rawget(v, "_color")
		local red = gradient and gradient:match("^%S+ (%S+)") or color and color:match("^(%S+)")
		if c.by == "one" then return red and not NAME[red] and "the one color" or "one: " .. tostring(red) end
		return NAME[red] or tostring(red)
	end,
	expect = function(c) return c.by == "one" and "the one color" or c.row end,
})
