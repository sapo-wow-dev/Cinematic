-- The Plate keeper and a unit frame the game's pool hands to another plate
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-04-plate-keeper-reuse.md):
--   python -I Tools/offline/run.py Tools/offline/platekeeperreusematrix.lua [forever|retail] < /dev/null
-- On WoW Forever a plate's unit frame comes from a pool: released when its
-- plate goes (unit nil, plate.UnitFrame nil), handed to the next plate up
-- (AcquireUnitFrame, then SetUnit, whose range fade our hook sees). A frame
-- still held faded when handed on kept the old plate's alpha on the new plate
-- (probe q81b5, 2026-12-04). Each cell: a plate faded to 0, then
--   frame: same (still on its plate, the game moving its alpha), given (handed
--     to another plate, a new unit), released (its plate gone, no unit);
--   path: hook (the game's range fade, 0.5, hooked), net (set to 1 unhooked,
--     found by the next look).
-- Outcome after one more look: "<alpha> held" or "<alpha> let go".
local client = arg and arg[1] or "forever"
local T = { timers = {} }
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	CompactUnitFrame_UpdateCenterStatusIcon = function(frame) frame:SetAlpha(0.5) end
	local standIn = hooksecurefunc
	hooksecurefunc = function(a, b, ...)
		if a == "CompactUnitFrame_UpdateCenterStatusIcon" and type(b) == "function" then
			local game = _G[a]
			_G[a] = function(...) game(...) b(...) end
			return
		end
		return standIn(a, b, ...)
	end
end)
C_Timer.After = function(_, fn) T.timers[#T.timers + 1] = fn end
-- luacheck: pop
local wow = dofile("Tools/offline/wow.lua")
ns.Pace = function() return { fight = false, quiet = true, wait = 0 } end
local keeper = ns.platesKeeper
-- (One look of the net, and a frame of the old pace's OnUpdate if it has one: retail's.)
local function Look()
	local due = T.timers
	T.timers = {}
	for _, fn in ipairs(due) do if fn == keeper.Net then fn() end end
	local onUpdate = keeper:IsShown() and keeper:GetScript("OnUpdate")
	if onUpdate then onUpdate(keeper, 0.02) end
end
local function Plate()
	local plate = wow.CreateFrame("Frame", nil, UIParent)
	local frame = wow.CreateFrame("Frame", nil, plate)
	local alpha = 1
	frame.SetAlpha = function(_, value) alpha = value end
	frame.GetAlpha = function() return alpha end
	plate.UnitFrame = frame
	return plate, frame
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "plate-keeper-reuse",
	fixed = { client = client },
	dims = {
		{ "frame", { "same", "given", "released" } },
		{ "path", { "hook", "net" } },
	},
	cell = function(c)
		local plate, frame = Plate()
		local other = Plate()
		frame.unit = "nameplate1"
		ns.SetPlateAlpha(plate, 0)
		if c.frame == "given" then
			plate.UnitFrame = nil
			other.UnitFrame = frame
			frame.unit = "nameplate2"
		elseif c.frame == "released" then
			plate.UnitFrame = nil
			frame.unit = nil
		end
		if c.path == "hook" then
			CompactUnitFrame_UpdateCenterStatusIcon(frame) -- luacheck: ignore 113
		else
			frame:SetAlpha(1)
		end
		Look()
		local outcome = ("%s %s"):format(tostring(frame:GetAlpha()), frame.cinematicAlpha and "held" or "let go")
		frame.cinematicAlpha = nil
		Look()
		return outcome
	end,
	pins = {
		{ "frame=same", "0 held" },
		-- (Handed on: the new plate's own alpha, the game's range fade's by the
		-- hook; found by the net, back at full for the new plate's fade.)
		{ "frame=given path=hook", "0.5 let go" },
		{ "frame=given path=net", "1 let go" },
		{ "frame=released", "1 let go" },
	},
})
