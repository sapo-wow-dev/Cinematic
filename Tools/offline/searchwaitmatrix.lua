-- Settings pages made while something waits on them, every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-search-page-wait.md):
--   python -I Tools/offline/run.py Tools/offline/searchwaitmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/searchwaitmatrix.lua --base <ref>
-- Three parts, each with its own states:
--   pace:  how many ms a frame a search's pages take, the settings open or
--          closed since: 12 ("fast": someone waits) or 3 ("slow").
--   enter: Enter pressed while pages are made, then the box clicked into or
--          typed in again or neither: whether the results window opens by
--          itself once they're all made.
--   self:  a page asked for (Make) while it's made ahead a step at a time:
--          from its build, from a guarded draw in it (ns.GuardBuild), or from
--          outside: made once, or "loop" (the game froze there).
-- luacheck: push ignore 111 112 113 121 122 431

local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")

local clock, limit
local function Load()
	local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
	clock, limit = 0, nil
	-- (0.4 ms a call, as lazysearch.lua; past limit, a loop: stopped by an error.)
	debugprofilestop = function()
		clock = clock + 0.4
		if limit and clock > limit then error("loop", 0) end
		return clock
	end
	local frames, before = 0, {}
	GetTime = function() return frames * 0.016 end
	local function Mark()
		for _, frame in ipairs(wow.frames) do
			local scripts = rawget(frame, "_scripts")
			before[frame] = scripts and scripts.OnUpdate or false
		end
	end
	local list, scanned = {}, -999
	local function Tick()
		frames = frames + 1
		if frames - scanned > 25 then
			scanned, list = frames, {}
			for _, frame in ipairs(wow.frames) do
				local scripts = rawget(frame, "_scripts")
				local fn = scripts and scripts.OnUpdate
				if fn and before[frame] ~= fn then list[#list + 1] = frame end
			end
		end
		for _, frame in ipairs(list) do
			local fn = frame._scripts.OnUpdate
			if fn then pcall(fn, frame, 0.016) end
		end
	end
	return ns, Tick, Mark
end

local function Search(ns, Mark, open)
	local panel = CreateFrame("Frame")
	panel.IsShown = function() return open.now end
	rawset(_G, "SettingsPanel", panel)
	ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases.CineMode } })
	local box = ns.mainSearchBox
	Mark()
	box:SetText("nameplate")
	box._scripts.OnTextChanged(box, true)
	return box
end

local function Pace(c)
	local ns, Tick, Mark = Load()
	local open = { now = true }
	local box = Search(ns, Mark, open)
	Tick()
	open.now = c.window == "open"
	local from, frames = clock, 0
	while frames < 20 and box.SearchState() do
		Tick()
		frames = frames + 1
	end
	if frames < 20 then return "made too soon to tell" end
	return (clock - from) / frames > 7 and "fast" or "slow"
end

local function Enter(c)
	local ns, Tick, Mark = Load()
	local box = Search(ns, Mark, { now = true })
	local opened = 0
	ns.ShowFindResults = function() opened = opened + 1 end
	if c.enter == "pressed" then box._scripts.OnEnterPressed(box) end
	if c.after == "clicked" or c.after == "both" then box._scripts.OnEditFocusGained(box) end
	if c.after == "typed" or c.after == "both" then
		box:SetText("camera")
		box._scripts.OnTextChanged(box, true)
	end
	for _ = 1, 20000 do
		if not box.SearchState() then break end
		Tick()
	end
	if box.SearchState() then return "never made" end
	return opened == 0 and "stays shut" or opened == 1 and "opens" or "opens " .. opened .. "x"
end

local function Self(c)
	local ns, Tick, Mark = Load()
	Mark()
	local canvas, Make = CreateFrame("Frame"), nil
	local built, asked = 0, "not asked"
	local function Ask()
		limit = clock + 400
		local ok, err = pcall(Make, "asked")
		limit = nil
		asked = ok and "ok" or tostring(err)
	end
	Make = ns.LazyPageBody(canvas, "searchwaitmatrix", function()
		built = built + 1
		ns.PageBuildStep(true)
		if c.asked == "build" then Ask() end
		if c.asked == "draw" then ns.GuardBuild(Ask) end
		ns.PageBuildStep(true)
	end)
	Make("ahead", true)
	if c.asked == "outside" then Ask() end
	for _ = 1, 50 do Tick() end
	if asked ~= "ok" then return asked end
	local entry
	for _, each in ipairs(ns.lazySettingsPages) do
		if each.name == "searchwaitmatrix" then entry = each end
	end
	return ("made %dx%s"):format(built, entry.failed and ", failed" or "")
end

-- (One list, not dimensions crossed: the parts share no state.)
local CASES = {
	{ "pace-open", Pace, { window = "open" }, "fast" },
	{ "pace-closed", Pace, { window = "closed" }, "slow" },
	{ "self-build", Self, { asked = "build" }, "made 1x" },
	{ "self-draw", Self, { asked = "draw" }, "made 1x" },
	{ "self-outside", Self, { asked = "outside" }, "made 1x" },
}
for _, enter in ipairs({ "pressed", "no" }) do
	for _, after in ipairs({ "nothing", "clicked", "typed", "both" }) do
		CASES[#CASES + 1] = { "enter-" .. enter .. "-" .. after, Enter, { enter = enter, after = after },
			enter == "pressed" and after == "nothing" and "opens" or "stays shut" }
	end
end
local names, byName, pins = {}, {}, {}
for i, case in ipairs(CASES) do
	names[i], byName[case[1]] = case[1], case
	pins[i] = { "case=" .. case[1], case[4] }
end

Matrix.Run({
	name = "search-page-wait",
	fixed = { client = client },
	dims = { { "case", names } },
	cell = function(c) return byName[c.case][2](byName[c.case][3]) end,
	pins = pins,
})
-- luacheck: pop
