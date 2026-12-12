-- Every game setting Cinematic holds (ns.cvarSets), with Forever's gamepad UI
-- on and off, in and out of fights (the audit kit's matrix, on
-- gamepadmode.lua; Tools/gamepad-kit.md):
--   python -I Tools/offline/run.py Tools/offline/gamepadcvarsmatrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/gamepadcvarsmatrix.lua --base <ref>
-- Forever only: retail has no gamepad UI of its own.
-- Each cell: a set takes hold, a fight comes and goes, it lets go (when:
-- calm), or it's asked to take hold (takeInFight) or let go (dropInFight) in
-- the fight, asked again after it. Then the gamepad UI goes off and the
-- game's stored values are read: yours must all be back, nothing blocked.
-- "lost" is a setting left at anything but yours.
local clock = dofile("Tools/offline/restclock.lua")
local pad = dofile("Tools/offline/gamepadmode.lua")
local ns, game = dofile("Tools/offline/load.lua")("forever", "Cinematic.toc", function(wow)
	clock.Install()
	pad.Install(wow)
	GetGameTime = function() return 12, 0 end -- luacheck: ignore 121
end)
clock.Watch(game, {}) -- (timers only: no feature's own loop)

local names, byName = {}, {}
for _, set in ipairs(ns.cvarSets) do
	local label = tostring(set.label)
	if set.values and next(set.values) and not byName[label] then
		names[#names + 1], byName[label] = label, set
	end
end
table.sort(names)
assert(#names > 30, "the sets weren't found")

-- A value of yours the set doesn't hold, nor the game lays over it.
local function Yours(cvar, value)
	for _, v in ipairs({ "3", "2", "5" }) do
		if tonumber(v) ~= tonumber(value) and tonumber(v) ~= tonumber(pad.TEMPS[cvar] or "x") then return v end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
local dims = { { "set", {} }, { "ui", { "keyboard", "gamepad" } }, { "when", { "calm", "takeInFight", "dropInFight" } } }
for i, label in ipairs(names) do dims[1][2][i] = label:gsub("%s+", "_") end
local cells = Matrix.Run({
	name = "gamepad-cvars",
	dims = dims,
	cell = function(c)
		local set
		for _, label in ipairs(names) do
			if label:gsub("%s+", "_") == c.set then set = byName[label] end
		end
		ns.db.savedCVars, ns.db.cvarsLeftAlone = {}, {}
		pad.Fight(false)
		pad.Pad(false)
		for _, other in ipairs(ns.cvarSets) do
			if other.active then ns.ApplyCVarSet(other, false) end
		end
		local had = {}
		for cvar, value in pairs(set.values) do
			if pad.stored[cvar] ~= nil then
				had[cvar] = Yours(cvar, value)
				SetCVar(cvar, had[cvar])
			end
		end
		ns.db.savedCVars = {}
		pad.Pad(c.ui == "gamepad")
		pad.Reset()
		if c.when == "takeInFight" then pad.Fight(true) end
		ns.ApplyCVarSet(set, true)
		clock.Advance(1)
		if c.when == "takeInFight" then
			pad.Fight(false)
			ns.ApplyCVarSet(set, true)
		else
			pad.Fight(true)
			clock.Advance(1)
			if c.when == "dropInFight" then ns.ApplyCVarSet(set, false) end
			pad.Fight(false)
		end
		clock.Advance(1)
		ns.ApplyCVarSet(set, false)
		clock.Advance(1)
		pad.Pad(false)
		local lost = {}
		for cvar, value in pairs(had) do
			if pad.stored[cvar] ~= value then lost[#lost + 1] = cvar end
		end
		table.sort(lost)
		return ("blocked %d, %s"):format(#pad.blocked, #lost == 0 and "yours back" or "lost " .. table.concat(lost, " "))
	end,
	pins = { { "", "blocked 0, yours back" } },
})
print(("gamepadcvarsmatrix: %d sets, %d fails"):format(#names, cells.fails or 0))
if (cells.fails or 0) > 0 then os.exit(1) end
