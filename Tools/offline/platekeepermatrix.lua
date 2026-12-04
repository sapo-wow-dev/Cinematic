-- The Plate keeper's net (Effects.lua) by state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-plate-keeper-net.md):
--   python -I Tools/offline/run.py Tools/offline/platekeepermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platekeepermatrix.lua forever --base <ref>
-- A faded plate's unit frame holds our alpha (frame.cinematicAlpha); the game
-- may move it. Its range fade (CompactUnitFrame_UpdateCenterStatusIcon) is
-- hooked: ours back at once. Anything else is found by the net: before, every
-- frame (out of a fight 8 plates a frame in turn, in one all); now a timer
-- every 0.25 s, all plates. And a frame reading its alpha back rounded (0.94
-- reads 239/255) was "put back" at every check; now left within a step.
-- Each cell, after the plates are faded and the keeper has settled 1 s:
--   move: what the game does to the first plate. none; unhooked (its alpha
--     set to 1 where no hook sees); rangeFade (the hooked range fade, 0.5);
--     rounded (it holds 0.94, read back rounded, nothing moves it).
--   fight: out of a fight or in one (the old net's pace differs).
--   plates: 1 or 40 faded.
--   measure: look = what the player sees on the first plate after `after`
--     (ours: our alpha, or the same rounded; game's: the game's); work = the
--     keeper's alpha reads and sets in the 1 s after the move (its cost).
--   after: 0 (the same frame), 0.1 s, 0.3 s, at 60 frames a second.
local client = arg and arg[1] or "forever"
local T = { now = 1000, fight = false, timers = {} }
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	-- (As Blizzard's CompactUnitFrame.lua: its range fade sets the frame's alpha.)
	CompactUnitFrame_UpdateCenterStatusIcon = function(frame) frame:SetAlpha(0.5) end
	-- (The stand-in's hooksecurefunc runs no hook: this one does, for that function only.)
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
GetTime = function() return T.now end
InCombatLockdown = function() return T.fight end
C_Timer.After = function(seconds, fn) T.timers[#T.timers + 1] = { at = T.now + seconds, fn = fn } end
-- luacheck: pop
local wow = dofile("Tools/offline/wow.lua")
ns.Pace = function() return { fight = T.fight, quiet = not T.fight, wait = 0 } end
local keeper = ns.platesKeeper

-- One frame of the game: the keeper's OnUpdate if it has one and is shown,
-- then its timers that are due (the keeper's only: Net, new code).
local function Frame()
	T.now = T.now + 1 / 60
	local onUpdate = keeper:IsShown() and keeper:GetScript("OnUpdate")
	if onUpdate then onUpdate(keeper, 1 / 60) end
	local due = {}
	for i = #T.timers, 1, -1 do
		local t = T.timers[i]
		if t.at <= T.now + 1e-9 then
			table.remove(T.timers, i)
			if keeper.Net and t.fn == keeper.Net then due[#due + 1] = t.fn end
		end
	end
	for _, fn in ipairs(due) do fn() end
end
local function Run(seconds)
	for _ = 1, math.floor(seconds * 60 + 0.5) do Frame() end
end

local live = {} -- every plate made, let go after its cell
local stats = { reads = 0, sets = 0 }
local function MakePlate(rounded)
	local plate = wow.CreateFrame("Frame", nil, UIParent)
	local unitFrame = wow.CreateFrame("Frame", nil, plate)
	local alpha = 1
	unitFrame.SetAlpha = function(_, value)
		stats.sets = stats.sets + 1
		alpha = rounded and math.floor(value * 255) / 255 or value
	end
	unitFrame.GetAlpha = function() stats.reads = stats.reads + 1 return alpha end
	unitFrame.unit = "nameplate" .. (#live + 1)
	plate.UnitFrame = unitFrame
	live[#live + 1] = plate
	return plate
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "plate-keeper-net",
	fixed = { client = client },
	dims = {
		{ "move", { "none", "unhooked", "rangeFade", "rounded" } },
		{ "fight", { "no", "yes" } },
		{ "plates", { 1, 40 } },
		{ "measure", { "look", "work" } },
		{ "after", { "0", "0.1s", "0.3s" } },
	},
	cell = function(c)
		if c.measure == "work" and c.after ~= "0" then return "-" end -- (work: one 1 s window)
		T.fight = c.fight == "yes"
		local first
		for i = 1, c.plates do
			local plate = MakePlate(i == 1 and c.move == "rounded")
			ns.SetPlateAlpha(plate, (i == 1 and c.move == "rounded") and 0.94 or 0)
			first = first or plate
		end
		Run(1) -- (settled)
		local frame = first.UnitFrame
		local ours = frame:GetAlpha()
		if c.move == "unhooked" then
			frame:SetAlpha(1)
		elseif c.move == "rangeFade" then
			CompactUnitFrame_UpdateCenterStatusIcon(frame) -- luacheck: ignore 113
		end
		local outcome
		if c.measure == "look" then
			Run(c.after == "0.1s" and 0.1 or c.after == "0.3s" and 0.3 or 0)
			outcome = frame:GetAlpha() == ours and "ours" or "game's"
		else
			stats.reads, stats.sets = 0, 0
			Run(1)
			outcome = ("reads %d sets %d"):format(stats.reads, stats.sets)
		end
		-- (Let go: the next cell starts with the keeper holding none.)
		for _, plate in ipairs(live) do plate.UnitFrame.cinematicAlpha = nil end
		Run(1)
		live = {}
		return outcome
	end,
	pins = {
		{ "measure=work after=0.1s", "-" },
		{ "measure=work after=0.3s", "-" },
		{ "measure=look", "ours" },
		-- (Where no hook sees: back by the net's next look, within 0.25 s.)
		{ "measure=look move=unhooked after=0", "game's" },
		{ "measure=look move=unhooked after=0.1s", "game's" },
		-- (Its cost in the 1 s after: 4 looks of every plate, 0.25 s apart; one
		-- set where the game moved it unhooked (the hooked fade was put back
		-- before the second); nothing set on a rounded read.)
		{ "measure=work after=0 plates=1", "reads 4 sets 0" },
		{ "measure=work after=0 plates=40", "reads 160 sets 0" },
		{ "measure=work after=0 plates=1 move=unhooked", "reads 4 sets 1" },
		{ "measure=work after=0 plates=40 move=unhooked", "reads 160 sets 1" },
		-- Retail keeps the every-frame pace (its game sets 0.5 where no hook
		-- sees, ~279 times a second in a fight): back within 5 frames out of a
		-- fight (8 plates a frame), 1 in one; a rounded read still left.
		{ "client=retail measure=look move=unhooked after=0.1s", "ours" },
		{ "client=retail measure=work after=0 plates=1", "reads 60 sets 0" },
		{ "client=retail measure=work after=0 plates=40 fight=no", "reads 480 sets 0" },
		{ "client=retail measure=work after=0 plates=40 fight=yes", "reads 2400 sets 0" },
		{ "client=retail measure=work after=0 plates=1 move=unhooked", "reads 60 sets 1" },
		{ "client=retail measure=work after=0 plates=40 fight=no move=unhooked", "reads 480 sets 1" },
		{ "client=retail measure=work after=0 plates=40 fight=yes move=unhooked", "reads 2400 sets 1" },
	},
})
