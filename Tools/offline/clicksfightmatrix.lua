-- A fight starting while frames are hidden (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-17-clicks-fight-start.md):
--   python -I Tools/offline/run.py Tools/offline/clicksfightmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/clicksfightmatrix.lua forever --base <ref>
-- 7d5d761e turned clicks off on every hidden frame (unit frames, chat, buffs
-- too), and gives them back at PLAYER_REGEN_DISABLED, "just before the
-- lockdown" (proven for the bars only). If the lockdown is already on when
-- the event runs, EntryClicksBack gave up for every frame and they stayed
-- unclickable for the fight, the player's own unit frames too.
-- Dimensions: the group, whether its frames are protected (secure: the game
-- refuses a change in a fight), whether the lockdown is on before the event
-- or only after it.
-- Each cell: whether the frame and its child take clicks after the event, "err"
-- if the addon asked a protected frame for a change in a fight (the game would
-- block it: a stand-in raises), and whether the miss was written to the log.
-- The rule: clicks come back at a fight's start for every frame that can be
-- changed; a protected frame the lockdown beat can't be, and that is logged
-- once (ns.clicksStuckSeen), not silent.
-- luacheck: push ignore 111 112 113 121 122 142 143
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
local locked, now = false, 100
GetTime = function() return now end
InCombatLockdown = function() return locked end
ns.Reachable = function(frame) return type(frame) == "table" end
EditModeManagerFrame = { IsEditModeActive = function() return false end }

local Frame = {}
Frame.__index = Frame
local function New(clicks, protected)
	return setmetatable({ clicks = clicks, kids = {}, protected = protected }, Frame)
end
function Frame:IsMouseClickEnabled() return self.clicks end
function Frame:SetMouseClickEnabled(on)
	if self.protected and locked then error("ADDON_ACTION_BLOCKED") end
	self.clicks = on and true or false
end
function Frame:IsProtected() return self.protected and true or false, self.protected and true or false end
function Frame:GetChildren() return unpack(self.kids) end
function Frame:GetNumChildren() return #self.kids end
function Frame:IsForbidden() return false end

local function Cell(c)
	ns.managed = {}
	ns.clicksStuckSeen = nil
	locked = false
	local protected = c.protected == "yes"
	local frame = New(true, protected)
	frame.kids = { New(true, protected) }
	local entry = { frame = frame, group = c.group, name = "T_" .. c.group, alpha = 1, dirtyTarget = 1 }
	ns.managed[1] = entry
	now = now + 1
	entry.dirtyTarget, entry.alpha = 0, 0
	ns.UpdateEntryClicks(entry, 0) -- (hidden: clicks off)
	if c.lock == "already" then locked = true end
	local ok = pcall(wow.Fire, "PLAYER_REGEN_DISABLED")
	locked = true
	local clicks = (frame.clicks and frame.kids[1].clicks) and "on"
		or (not frame.clicks and not frame.kids[1].clicks) and "off" or "mixed"
	return ("clicks=%s%s logged=%s"):format(clicks, ok and "" or " err", ns.clicksStuckSeen and "yes" or "no")
end

Matrix.Run({
	name = "clicksfight",
	fixed = { client = client },
	dims = {
		{ "group", { "bars", "player", "chat", "quests" } },
		{ "protected", { "no", "yes" } },
		{ "lock", { "after", "already" } },
	},
	cell = Cell,
	pins = {
		-- The event first, the lockdown after (what the game does): all back.
		{ "lock=after", "clicks=on logged=no" },
		-- The lockdown already on: a frame that can be changed gets them back.
		{ "lock=already protected=no", "clicks=on logged=no" },
		-- A protected one can't be; it stays off for the fight, said in the log.
		{ "lock=already protected=yes", "clicks=off logged=yes" },
	},
})

-- luacheck: pop
