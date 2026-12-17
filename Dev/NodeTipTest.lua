-- /cine debug nodetip: what a gathering node's tooltip reads as in a FIGHT on
-- WoW Forever (ledger Tools/tests/node-tooltip-fight.md). The quest objective
-- check (Effects.lua ShowsQuestObjective, "tipquest") met secret lines on an
-- ore node in a fight (2026-12-17). Question: are the lines' TYPES readable while
-- their text is secret? If yes, the check can answer right in a fight.
-- What to do: get into a fight (any mob), then put the mouse on an ore or herb
-- node (a quest one if you can) and keep it there until the box says it has it.
-- A calm read of the same node first is welcome but not needed. Steps:
--   1 node   waits for a fight with a node's tooltip up (no unit under it),
--            then logs what GetTooltipData and the lines read, for 6 s
-- Into CinematicDB.nodeTipTestLog. Dev copy only.
local _, ns = ...

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end

local function Show(value)
	if Secret(value) then return "SECRET" end
	return tostring(value)
end

-- The tooltip is up with lines and no unit under the mouse: a node, not a mob.
local function NodeTipUp()
	if not GameTooltip:IsShown() then return false end
	local okLines, lines = pcall(GameTooltip.NumLines, GameTooltip)
	if not okLines or Secret(lines) or not lines or lines < 1 then return false end
	local okUnit, exists = pcall(UnitExists, "mouseover")
	return okUnit and not Secret(exists) and not exists
end

-- One line of what the tooltip reads, to tell a change from the last read.
local function Signature()
	local parts = {}
	local okData, data = pcall(GameTooltip.GetTooltipData, GameTooltip)
	parts[#parts + 1] = "data=" .. (okData and data and "yes" or "no")
	if okData and data then
		parts[#parts + 1] = "type=" .. Show(data.type)
		local objective = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective
		local n, plainType, objectives = 0, 0, 0
		for _, line in ipairs(data.lines or {}) do
			n = n + 1
			if not Secret(line.type) then
				plainType = plainType + 1
				if line.type == objective then objectives = objectives + 1 end
			end
		end
		parts[#parts + 1] = ("lines=%d typePlain=%d objectiveLines=%d"):format(n, plainType, objectives)
	end
	local shown = {}
	for i = 1, GameTooltip:NumLines() do
		local line = _G["GameTooltipTextLeft" .. i]
		local okText, text = pcall(line.GetText, line)
		shown[#shown + 1] = i .. ":" .. (not okText and "error" or (Secret(text) and "SECRET" or ("plain " .. tostring(text))))
	end
	parts[#parts + 1] = "text " .. table.concat(shown, " | ")
	return table.concat(parts, "; ")
end

ns.TestKit.Define({
	name = "nodetip",
	key = "nodeTipTest",
	title = "Node tooltip in a fight",
	about = "an ore or herb node's tooltip in a fight: are its line types readable while the text is secret",
	needs = "In a fight (any mob), then the mouse on an ore or herb node (a quest one if you can)",
	files = { "Effects.lua" },
	cvars = {},
	context = function() return "node tooltip in a fight: nothing is changed" end,
	steps = {
		{ key = "node", title = "a node's tooltip in a fight", run = function(r)
			r:WaitFor("In a fight, put the mouse on an ore or herb node and keep it there",
				{ check = function() return InCombatLockdown() and NodeTipUp() and "up" or nil end })
			local last, reads, hardest = nil, 0, nil
			local untilTime = GetTime() + 6
			while GetTime() < untilTime do
				local sig = NodeTipUp() and Signature() or "tooltip gone or a unit"
				if sig ~= last then
					r:Log(("node tip (fight %s): %s"):format(tostring(InCombatLockdown()), sig))
					last = sig
				end
				reads = reads + 1
				if NodeTipUp() then hardest = sig end
				r:Sleep(0.25)
			end
			r:Log("reads: " .. reads)
			r:Verdict(hardest ~= nil, "the node's tooltip stayed up long enough to read")
			if hardest then
				r:Log("ANSWER typePlain>0 means the line types read while the text is secret: " .. hardest)
			end
		end },
	},
})
