-- Stop on a CPU recording, in each state one can be in (ProfilerPage.lua: ns.ProfilerCommand,
-- the Record button; the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-27-profiler-stop-waiting.md):
--   python -I Tools/offline/run.py Tools/offline/profilerstopmatrix.lua [forever|retail] < /dev/null
-- state: idle; armed (waits for the settings to close); waiting (the settings pages still
-- being made first); recording. stop: /cine profiler stop, or the page's button. after:
-- nothing more, or a new /cine profiler 45 before the pages are made. Then everything
-- that was waited for happens: the pages are made, the settings close. Each cell: the
-- button's word before the stop, what chat said to it, the box, and what records in the end.
-- (The page builder is a stand-in that keeps the callback; the real one: profilerpages.lua.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local function Up(fn, wanted)
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == wanted then return value end
	end
end
ns.MakeLazyPages("profilerstop test", { { canvas = ns.settingsCanvases.Profiler } })
local Refresh = Up(StaticPopupDialogs.CINEMATIC_PROFILER_CLEAR.OnAccept, "Refresh")
local record, box, armer = Up(Refresh, "record"), Up(ns.ShowProfileWaiting, "timer"), Up(ns.ProfilerCommand, "armer")
local pages, queue, said = { { made = true } }, {}, {}
ns.lazySettingsPages = pages
ns.MakeLazyPagesSoon = function(_, _, done) queue[#queue + 1] = done return true end
ns.Print = function(text) said[#said + 1] = tostring(text) end
-- (No other addon to list: the page's table isn't what's asked here.)
if C_AddOns then C_AddOns.GetNumAddOns = function() return 0 end end
GetNumAddOns = function() return 0 end
SettingsPanel = nil -- (closed, once the armer looks)
InterfaceOptionsFrame = nil
local db = ns.GetDB()
db.profilerPage, db.profilerSeconds, db.profilerDetailed = true, 30, false
local function Click() record._scripts.OnClick(record) end
local function Settle()
	pages[1].made = true
	local calls = queue
	queue = {}
	for _, done in ipairs(calls) do done() end
	if armer:IsShown() then armer._scripts.OnUpdate(armer, 0.1) end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "profiler-stop",
	fixed = { client = client },
	dims = {
		{ "state", { "idle", "armed", "waiting", "recording" } },
		{ "stop", { "chat", "button" } },
		{ "after", { "nothing", "again" } },
	},
	cell = function(c)
		-- (Clean: whatever the cell before left, ended.)
		Settle()
		ns.StopProfile()
		box:Hide()
		pages[1].made = c.state ~= "waiting"
		if c.state ~= "idle" then
			db.profilerNow = c.state ~= "armed"
			Click()
		end
		Refresh()
		local word = record:GetText()
		said = {}
		if c.stop == "chat" then ns.ProfilerCommand("stop") else db.profilerNow = true Click() end
		local told = "quiet"
		for _, text in ipairs(said) do
			if text:find("No recording is running", 1, true) then told = "says none" end
		end
		local up = box:IsShown() and not ns.IsProfiling() and c.state == "waiting" and "box up" or "no waiting box"
		if c.after == "again" then ns.ProfilerCommand("45") end
		Settle()
		local left = ns.ProfileTimeLeft()
		return ("%s, %s, %s, then %s"):format(word, told, up, left and ("records %d s"):format(math.ceil(left)) or "nothing records")
	end,
	pins = {
		{ "after=nothing", "Stop, quiet, no waiting box, then nothing records" },
		{ "after=again", "Stop, quiet, no waiting box, then records 45 s" },
		{ "state=idle stop=chat after=nothing", "Record, says none, no waiting box, then nothing records" },
		{ "state=idle stop=chat after=again", "Record, says none, no waiting box, then records 45 s" },
		-- (Idle, the button is Record: it starts one, and asking again leaves that one.)
		{ "state=idle stop=button", "Record, quiet, no waiting box, then records 30 s" },
	},
})
-- luacheck: pop
