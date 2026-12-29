-- DaylightUI's chat bubble copies, found by the scan (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-28-daylight-bubble-search.md):
--   python -I Tools/offline/run.py Tools/offline/dlbubblesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/dlbubblesmatrix.lua forever --base <ref>
-- With a bubble up, each scan round walked every child of UIParent. Now it does as their count moved
-- (ns.ScanWalkDue), and every twelfth round.
-- Each cell: what became of a copy since the last rounds, whether a bubble is up, the scan (a stepped
-- round, or the whole one at login), how many rounds ran after. Outcome: whether the copy is left
-- alone, and whether the first round after walked.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local scanners = {}
local AddScanner = ns.AddScanner
ns.AddScanner = function(fn) scanners[#scanners + 1] = fn return AddScanner(fn) end
rawset(_G, "DaylightUI", { Get = function() end, GetModule = function() end })
local loaded, IsLoaded = { DaylightUI = true, DaylightUI_Chat = true }, C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(addon) return loaded[addon] or IsLoaded(addon) end
for _, addon in ipairs({ "DaylightUI", "DaylightUI_Chat" }) do wow.Fire("ADDON_LOADED", addon) end
local Search = scanners[#scanners] -- (its chat's last scanner: the bubble search)
assert(Search, "no scanner of DaylightUI_Chat's")

-- UIParent's children, as this test says.
local kids, walks = {}, 0
rawset(UIParent, "GetChildren", function() walks = walks + 1 return unpack(kids) end)
rawset(UIParent, "GetNumChildren", function() return #kids end)
local up = {}
rawset(_G, "C_ChatBubbles", { GetAllChatBubbles = function() return up end })

local function Child(half)
	local f = CreateFrame("Frame", nil, nil)
	if half ~= nil then f.text, f.band, f.tail = {}, {}, {} end
	if half == false then f.balloon, f.said = {}, "a line" end
	kids[#kids + 1] = f
	return f
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "dl-bubbles",
	fixed = { client = client },
	dims = {
		-- none: found long ago. reused: the same copy, a new line. created: made since. late: made with no
		-- bubble up, found at the next one. swapped: made as another child left (the count the same).
		-- half: made, an error before its line; filled since.
		{ "copy", { "none", "reused", "created", "late", "swapped", "half" } },
		{ "bubble", { "up", "gone" } },
		{ "scan", { "step", "whole" } },
		{ "rounds", { "1", "12" } },
	},
	cell = function(c)
		local function Round()
			ns.scanRound = c.scan == "step" or nil
			Search()
			ns.scanRound = nil
		end
		if ns.scanGate then ns.scanGate.dlBubbles = {} end
		kids = {}
		for _ = 1, 20 do Child() end
		rawset(Child(), "IsForbidden", function() return true end)
		local copy
		if c.copy == "none" or c.copy == "reused" then copy = Child(false) end
		if c.copy == "half" then copy = Child(true) end
		up = { {} }
		for _ = 1, 3 do Round() end
		if c.copy == "late" then up = {} Round() end
		if c.copy == "swapped" then table.remove(kids, 1) end
		if c.copy == "created" or c.copy == "late" or c.copy == "swapped" then copy = Child(false) end
		if c.copy == "half" then copy.balloon, copy.said = {}, "a line" end
		if c.copy == "reused" then copy.balloon, copy.said = {}, "another line" end
		up = c.bubble == "up" and { {} } or {}
		walks = 0
		Round()
		local walked = walks > 0
		for _ = 2, tonumber(c.rounds) do Round() end
		return ("left=%s walked=%s"):format(ns.IsLeftAloneFrame(copy) and "yes" or "no", walked and "yes" or "no")
	end,
	pins = {
		{ "", "left=yes walked=yes" },
		-- (Nothing new: no walk. The whole scan always walks.)
		{ "scan=step copy=none", "left=yes walked=no" },
		{ "scan=step copy=reused", "left=yes walked=no" },
		-- (The count the same: the twelfth round's walk finds it.)
		{ "scan=step copy=swapped rounds=1", "left=no walked=no" },
		{ "scan=step copy=swapped rounds=12", "left=yes walked=no" },
		{ "scan=step copy=half rounds=1", "left=no walked=no" },
		{ "scan=step copy=half rounds=12", "left=yes walked=no" },
		-- (No bubble up: never a walk.)
		{ "bubble=gone", "left=no walked=no" },
		{ "bubble=gone copy=none", "left=yes walked=no" },
		{ "bubble=gone copy=reused", "left=yes walked=no" },
	},
})
