-- Group changes: what a /reload finds, and what /cine why says about the event (the
-- audit kit's matrices, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-13-group-change-small.md):
--   python -I Tools/offline/run.py Tools/offline/groupchangesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/groupchangesmatrix.lua forever --base <ref>
-- group-reload: how many you're counted as when the addon loads (1: your invite still out),
-- then the group's next size 20 s later. Each cell: the Reveal for tick it goes by.
-- group-why: the pages' switches. Each cell: whether the why line says the page is off, as
-- whether someone joining brings anything up (Frames.lua's ns.GroupSizeNow).
-- luacheck: push ignore 111 112 113 121 122 212
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local now, size, leads = 1000, 0, true
local function Load()
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		GetTime = function() return now end
		GetNumGroupMembers = function() return size end
		IsInGroup = function(category) return size > 0 and category ~= 2 end
		UnitIsGroupLeader = function() return leads end
	end)
	return ns
end
Matrix.Run({
	name = "group-reload",
	fixed = { client = client },
	dims = { { "atload", { "0", "1", "3" } }, { "next", { "0", "2", "4" } } },
	cell = function(c)
		size = tonumber(c.atload)
		local ns = Load()
		now = now + 20
		if c.atload == c.next then return "(no change)" end
		return tostring((ns.GroupSizeNow(tonumber(c.next))))
	end,
	pins = {
		{ "", "groupRevealJoins" },
		{ "atload=0", "groupRevealYouStart" }, { "atload=0 next=0", "(no change)" },
		-- (Your invite taken: you start it. Declined: nothing, no one was there.)
		{ "atload=1", "groupRevealYouStart" }, { "atload=1 next=0", "nil" },
		{ "atload=3 next=0", "groupRevealLeaves" }, { "atload=3 next=2", "groupRevealLeaves" },
	},
})
size = 0
local ns = Load()
local function Up(fn, want, depth, done)
	if done[fn] or depth > 4 then return end
	done[fn] = true
	for i = 1, 80 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return end
		if name == want then return value end
		local found = type(value) == "function" and Up(value, want, depth + 1, done)
		if found then return found end
	end
end
local Waits = assert(Up(ns.WhyExplainForTest, "TriggerWaits", 0, {}), "TriggerWaits not found")
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
Matrix.Run({
	name = "group-why",
	fixed = { client = client },
	dims = { { "event", { "on", "off" } }, { "party", { "on", "off" } }, { "raid", { "on", "off" } } },
	cell = function(c)
		db.handleGroupReveal, db.showInParty, db.showInRaid = c.event == "on", c.party == "on", c.raid == "on"
		ns.BumpSettings()
		local says = Waits("roster", { tick = {} }):find("page is off", 1, true) and "says off" or "says on"
		ns.GroupSizeNow(3)
		now = now + 20
		local _, shows = ns.GroupSizeNow(4)
		return says .. (shows and ", comes up" or ", nothing")
	end,
	pins = { { "", "says on, comes up" }, { "event=off", "says off, nothing" } },
})
-- luacheck: pop
