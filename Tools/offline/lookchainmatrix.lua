-- An Interface look and the switches over its feature (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-look-feature-own-switch.md):
--   python -I Tools/offline/run.py Tools/offline/lookchainmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/lookchainmatrix.lua --base <ref>
-- Each cell: one look of Core.lua's LOOK_FEATURE, its feature's own switch on or
-- off, and every switch over that feature (the HUD's Standard Frames over a Show
-- in section...) on or off; the look's own switch and Enable Style on. The
-- outcome: whether the look is on as its page reads it (ns.PageSetting) and as
-- it plays (ns.Setting), and whether it reads held by its feature.
-- The rule (the user, checkup 2026-12-11: "Feature's own switch only"): a look
-- goes off with its own feature's switch, not with a switch over that feature.
-- (813c496b walked the whole way up: the HUD off took every Interface look with it.)

local client = arg and arg[1] or "forever"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end -- luacheck: ignore 122
end)
RunTimers()
local db = ns.db

-- (The looks with one feature, and the switches over it.)
local LOOKS = { "abStyle", "ufStyle", "minimapStyle", "tooltipStyle", "handlePlateStyle" }
local function Over(feature)
	local out, node = {}, ns.PageSwitchOf(feature)
	for _ = 1, 10 do
		if not node then break end
		out[#out + 1] = node
		node = ns.PageSwitchOf(node)
	end
	return out
end
-- (The look's own switches up to Enable Style: on, so only the feature's side decides.)
local function LookOn(look)
	local node = look
	for _ = 1, 10 do
		if not node then break end
		db[node] = true
		node = ns.PageSwitchOf(node)
	end
end

local function Cell(c)
	local feature = ns.LOOK_FEATURE and ns.LOOK_FEATURE[c.look]
	if type(feature) ~= "string" then return "no feature" end
	local over = Over(feature)
	if c.above == "off" and #over == 0 then return "nothing over it" end
	LookOn(c.look)
	for _, key in ipairs(over) do db[key] = c.above == "on" end
	db[feature] = c.feature == "on"
	local page = ns.PageSetting(c.look) and "on" or "off"
	local plays = ns.Setting(c.look) and "on" or "off"
	local held = ns.FeatureHeldOff and ns.FeatureHeldOff(c.look) and "held" or "free"
	return page .. "/" .. plays .. "/" .. held
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "look-chain",
	fixed = { client = client },
	dims = { { "look", LOOKS }, { "feature", { "on", "off" } }, { "above", { "on", "off" } } },
	cell = Cell,
	pins = {
		{ "feature=on", "on/on/free" },
		{ "feature=off", "off/off/held" },
		-- (Nothing over these features on this tree: the "above off" cell has no switch to turn.)
		{ "look=tooltipStyle above=off", "nothing over it" },
		{ "look=handlePlateStyle above=off", "nothing over it" },
	},
})
