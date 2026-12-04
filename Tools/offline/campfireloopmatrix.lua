-- The campfire watch (QoL/Campfire.lua) and who wants it (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-11-25-qol-campfire-loop.md):
--   python -I Tools/offline/run.py Tools/offline/campfireloopmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/campfireloopmatrix.lua forever --base <ref>
-- Enable Cameras on or off, the Campfire scene's row on or off (its cozy
-- camera looks for your tent), the campfire card's Fire button on or off, and
-- something listening for the cursor resting on a fire (CAMPFIRE_REST: Emote
-- Vision's card, a trigger) or not. Each cell: whether its update loop runs,
-- and whether a world tooltip showing is read (its OnShow hook).
-- The rule: both only while one of those wants it.
local client = arg and arg[1] or "forever"
local made = {}
local function Install()
	local create = CreateFrame
	CreateFrame = function(...) -- luacheck: ignore 121
		local frame = create(...)
		local info = debug.getinfo(2, "Sl")
		if info then made[#made + 1] = { frame = frame, at = tostring(info.source):gsub("\\", "/") .. ":" .. info.currentline } end
		return frame
	end
	local No = function() return false end
	for _, name in ipairs({ "UnitOnTaxi", "UnitAffectingCombat", "InCombatLockdown", "UnitIsAFK", "IsMounted",
		"UnitIsDeadOrGhost", "UnitIsDead", "IsFlying", "IsSwimming", "UnitInVehicle", "UnitCastingInfo",
		"UnitChannelInfo", "IsMouselooking", "IsMouseButtonDown", "UnitExists", "IsResting", "IsFalling",
		"IsStealthed", "issecretvalue" }) do
		_G[name] = No
	end
	-- (Where the cursor is, x and y as the game gives: a campfire's tooltip
	-- notes it, for the fire under it.)
	GetCursorPosition = function() return 500, 400 end -- luacheck: ignore 121
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
db.enabled = true
-- (The loop's frame: made on its line.)
local driver
do
	local n = 0
	for line in io.lines("QoL/Campfire.lua") do
		n = n + 1
		if line:find("^local driver = CreateFrame") then
			for _, each in ipairs(made) do
				if each.at:find("QoL/Campfire.lua:" .. n, 1, true) then driver = each.frame end
			end
		end
	end
end
-- (The tooltip hook's reads counted: its LookAtTooltip, swapped for a counter.)
local reads = 0
local function Find(fn, depth)
	if type(fn) ~= "function" or depth > 200 then return nil end
	local info = debug.getinfo(fn, "S")
	-- (The file's own function, not the profiler's timed wrapper around it: 2a418e08.)
	if info and tostring(info.source):gsub("\\", "/"):find("QoL/Campfire.lua", 1, true) then
		return wow.Unwrap and wow.Unwrap(fn) or fn
	end
	local i = 1
	while true do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		-- (Down the stand-in's HookScript chain only: each hook keeps old and fn.)
		local found = (name == "old" or name == "fn") and Find(value, depth + 1)
		if found then return found end
		i = i + 1
	end
end
local hook = Find(GameTooltip._scripts.OnShow, 0)
assert(driver and hook, "matrix: the campfire loop or tooltip hook not found")
-- (Hooked through a gate of its own: the OnTooltipShow it calls.)
do
	local i = 1
	while true do
		local name, value = debug.getupvalue(hook, i)
		if not name then break end
		if name == "OnTooltipShow" then hook = value break end
		i = i + 1
	end
end
do
	local i = 1
	while true do
		local name, value = debug.getupvalue(hook, i)
		if not name then break end
		if name == "LookAtTooltip" then
			debug.setupvalue(hook, i, function(...)
				reads = reads + 1
				return value(...)
			end)
		end
		i = i + 1
	end
end
-- (The world tooltip as the game's: owned by the world, its first line the
-- thing under the cursor.)
local tipText = ""
rawset(GameTooltip, "GetOwner", function() return nil end)
rawset(_G, "GameTooltipTextLeft1", { GetText = function() return tipText end })
local row = ns.TriggerRowIds("Campfire")[1]
db.cameraRows[row .. ".always"] = true
local button, listening = false, false
ns.CampfireButtonOn = function() return button end
ns.listeners.CAMPFIRE_REST = { { fn = function() end, wanted = function() return listening end } }

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "campfire-loop",
	fixed = { client = client },
	dims = {
		-- (The world tooltip that shows: another's, or a campfire's. The loop
		-- sleeps till one of a fire (or tent) shows: the replay bench's engine
		-- map, 2026-12-01. First, so every "other" cell runs before a fire's is
		-- noted: a noted fire keeps the loop on till you walk off, as in game.)
		{ "tooltip", { "other", "campfire" } },
		{ "cameras", { "on", "off" } },
		{ "scene", { "on", "off" } },
		{ "button", { "on", "off" } },
		{ "listen", { "yes", "no" } },
	},
	cell = function(c)
		db.cameraModes, db.cameraScenes = c.cameras == "on", true
		ns.SetCameraRowOn(row, c.scene == "on")
		ns.CameraRowsChanged()
		button, listening = c.button == "on", c.listen == "yes"
		ns.SyncFeatureLoops()
		reads = 0
		tipText = c.tooltip == "campfire" and "Campfire" or "Linen Cloth"
		GameTooltip:Show()
		GameTooltip._scripts.OnShow(GameTooltip)
		local loop = driver._scripts.OnUpdate and "on" or "off"
		GameTooltip:Hide()
		return ("loop %s, tooltip %s"):format(loop, reads > 0 and "read" or "skipped")
	end,
	pins = {
		{ "", "loop off, tooltip skipped" },
		{ "cameras=on scene=on", "loop off, tooltip read" },
		{ "button=on", "loop off, tooltip read" },
		{ "listen=yes", "loop off, tooltip read" },
		{ "cameras=on scene=on tooltip=campfire", "loop on, tooltip read" },
		{ "button=on tooltip=campfire", "loop on, tooltip read" },
		{ "listen=yes tooltip=campfire", "loop on, tooltip read" },
	},
})

-- A unit's tooltip whose name has "campfire" in it is no fire (a player named
-- "Deny Campfire" brought up the campfire card, 2026-12-03): not even after
-- the mouseover goes as the tooltip fades. A fire's tooltip (no unit) still is.
local function Upvalue(fn, want)
	local i = 1
	while true do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == want then return value end
		i = i + 1
	end
end
local fails = cells.fails or 0
local function Check(label, text, unit, want)
	_G.UnitExists = function(which) return unit and which == "mouseover" end
	tipText = text
	GameTooltip:Show()
	GameTooltip._scripts.OnShow(GameTooltip)
	local got = Upvalue(hook, "lastWasCampfire") and true or false
	-- (Looked at again with the mouseover gone, the line unchanged: a fading tooltip.)
	_G.UnitExists = function() return false end
	GameTooltip._scripts.OnShow(GameTooltip)
	local after = Upvalue(hook, "lastWasCampfire") and true or false
	GameTooltip:Hide()
	local ok = got == want and after == want
	if not ok then fails = fails + 1 end
	print(("%s campfire-unit | %s: fire %s, fading %s (want %s)"):format(ok and "PASS" or "FAIL", label,
		tostring(got), tostring(after), tostring(want)))
end
button = true
ns.SyncFeatureLoops()
Check("player named Deny Campfire", "Deny Campfire", true, false)
Check("Campfire object", "Campfire", false, true)
Check("Basic Campfire object", "Basic Campfire", false, true)
if fails > 0 then error(("campfire matrix: %d failed"):format(fails)) end
