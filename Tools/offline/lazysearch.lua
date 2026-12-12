-- Settings pages made on first open (Options.lua's lazyPages, Tools/lazy-pages-plan.md phase 1), on the
-- stand-in, both clients:
--   search: typing in the main search box with pages still waiting shows "Searching...", makes them a few
--           at a time over frames (never all in the first frame), then shows the matches; the same matches
--           as with every page made first.
--   hub:    a hub's General switch off and on again (UI Manager, Visions) makes only that hub's waiting
--           pages, and leaves every page switch as it does with every page made first.
--   controls: the Scripts page's controls for every built-in camera script's settings (ns.SettingControl),
--           the same as with every page made first, without making every page.
--
--   python -I Tools/offline/run.py Tools/offline/lazysearch.lua
-- Exit 1 on any problem.
-- luacheck: push ignore 111 112 113 121 122 212 431
local LUA = os.getenv("CINE_LUA") or "lua5.1"
local phase, client = ...

local function Load(which)
	local clock = 0
	local ns, wow = dofile("Tools/offline/load.lua")(which, "Cinematic.toc")
	-- (Time moves 0.4 ms a call: builds stop at their budget and go on next frame.)
	debugprofilestop = function() clock = clock + 0.4 return clock end
	-- (And GetTime a frame's 16 ms a Tick, not the stand-in's 0: the search box reads its pages again
	-- at most every 0.25 s while they're made.)
	local frames = 0
	GetTime = function() return frames * 0.016 end
	-- (Only the frames whose update loop started after Mark(): the build's own, not the whole addon's.)
	local before, list, sinceScan = {}, {}, 0
	local function Mark()
		before = {}
		for _, frame in ipairs(wow.frames) do
			local scripts = rawget(frame, "_scripts")
			before[frame] = scripts and scripts.OnUpdate or false
		end
		sinceScan = 999
	end
	local function Tick()
		frames = frames + 1
		sinceScan = sinceScan + 1
		if sinceScan > 25 then
			sinceScan, list = 0, {}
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
	return ns, wow, Tick, Mark
end

local function Texts(wow, pattern)
	local found = {}
	for _, frame in ipairs(wow.frames) do
		for _, region in ipairs(rawget(frame, "_regions") or {}) do
			local text = rawget(region, "_text")
			if type(text) == "string" and text:find(pattern) and region._parent and region._parent._shown then
				found[#found + 1] = text
			end
		end
	end
	return found
end

local function Waiting(ns)
	local n = 0
	for _, entry in ipairs(ns.lazySettingsPages or {}) do if not entry.made then n = n + 1 end end
	return n
end

-- One phase in its own Lua state: prints "key=value" lines.
if phase then
	local ns, wow, Tick, Mark = Load(client)
	if phase == "search" or phase == "searchAll" or phase == "searchSlow" then
		if phase == "searchAll" then ns.MakeLazyPages("test") end
		-- (searchSlow: no rush, 3 ms a frame and one page a frame, as before 2026-12-11: the frames it
		-- takes, against search's.)
		if phase == "searchSlow" then ns.lazyRush = nil end
		-- (The main search box is on the CineMode page, made on first open too
		-- since 2026-12-03: made first, as opening the settings does.)
		ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases.CineMode } })
		local box = ns.mainSearchBox
		print("box=" .. tostring(box ~= nil))
		local waitingBefore = Waiting(ns)
		print("waitingBefore=" .. waitingBefore)
		-- (The settings open, as they are while you type: the stand-in's window is shut, and closed the
		-- pages go on at the usual pace, searchwaitmatrix.lua. 2026-12-11.)
		local window = CreateFrame("Frame")
		window.IsShown = function() return true end
		rawset(_G, "SettingsPanel", window)
		Mark()
		box:SetText("nameplate")
		box._scripts.OnTextChanged(box)
		-- ("Searching N more pages..." since 2026-12-11, "Searching..." before.)
		print("searchingShown=" .. #Texts(wow, "Searching"))
		print("searchingCount=" .. #Texts(wow, "Searching %d+ more pages"))
		print("waitingAfterFirst=" .. Waiting(ns))
		-- (What's made already searched at once: matches shown while pages still wait.)
		print("matchesAtFirst=" .. #Texts(wow, "|cffffd100.-:|r"))
		-- (Changed: the rows shown aren't the same as before (12 at most: a count stays 12).)
		local function Shown()
			local texts = Texts(wow, "|cffffd100.-:|r")
			table.sort(texts)
			return table.concat(texts, ";")
		end
		local ticks, grew, last = 0, 0, Shown()
		while ticks < 20000 do
			Tick()
			ticks = ticks + 1
			if ticks % 10 == 0 then
				if Waiting(ns) > 0 then
					local now = Shown()
					if now ~= last then grew, last = grew + 1, now end
				end
				if Waiting(ns) == 0 and #Texts(wow, "Searching") == 0 then break end
			end
		end
		print("ticks=" .. ticks)
		print("grew=" .. grew)
		print("waitingEnd=" .. Waiting(ns))
		print("searchingEnd=" .. #Texts(wow, "Searching"))
		-- (The Style editor's first draw, a guarded call: stops inside it, ns.GuardBuild.)
		local inner = {}
		for _, entry in ipairs(ns.lazySettingsPages or {}) do
			if entry.job and (entry.job.innerStops or 0) > 0 then inner[#inner + 1] = entry.name end
		end
		table.sort(inner)
		print("innerStops=" .. table.concat(inner, ","))
		-- (Every match, the list scrolled through: it shows SEARCH_ROWS (12) at
		-- once, in the order pages were made, so with more matches the first
		-- 12 differ between pages made as needed and all made first. Retail's
		-- "nameplate" passed 12 at e7e11971, checkup 2026-12-11.)
		-- (Why Is It Showing? left out: its list is live, filled as it shows
		-- and every 0.5 s with what's faded then (UI/WhyPanel.lua), so its
		-- lines depend on when the page was made. Retail found 3 more with
		-- pages made as needed, since v2.1.50 at least.)
		local seen, matches = {}, {}
		local function Collect()
			local added = 0
			for _, text in ipairs(Texts(wow, "|cffffd100.-:|r")) do
				if not seen[text] then
					seen[text] = true
					added = added + 1
					if not text:find("^|cffffd100Why Is It Showing%?:|r") then matches[#matches + 1] = text end
				end
			end
			return added
		end
		Collect()
		local list
		for _, frame in ipairs(wow.frames) do
			for _, region in ipairs(rawget(frame, "_regions") or {}) do
				local text = rawget(region, "_text")
				if not list and type(text) == "string" and text:find("|cffffd100.-:|r") and frame._shown then
					list = frame._parent
				end
			end
		end
		local wheel = list and list._scripts and list._scripts.OnMouseWheel
		for _ = 1, 200 do
			if not wheel then break end
			wheel(list, -1)
			if Collect() == 0 then break end
		end
		table.sort(matches)
		print("matches=" .. #matches)
		print("matchList=" .. table.concat(matches, " ; "))
		for _, line in ipairs(CinematicDB.log or {}) do
			if type(line) == "string" and (line:find("error") or line:find("ERROR")) then print("logError=" .. line:sub(1, 300)) end
		end
	elseif phase == "scroll" then
		-- (The list scrolled down while pages are still made: it stays there as the list is read again
		-- and once every page is made; new text typed starts at the top. 2026-12-11.)
		ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases.CineMode } })
		local box = ns.mainSearchBox
		Mark()
		box:SetText("nameplate")
		box._scripts.OnTextChanged(box, true)
		local _, count, _, _, list = box.SearchState()
		-- (Retail starts with one match: on till there's more than the 12 shown and 3 to scroll.)
		for _ = 1, 20000 do
			if count >= 15 or not box.SearchState() then break end
			Tick()
			count = select(2, box.SearchState())
		end
		print("scrollMatches=" .. count)
		for _ = 1, 3 do list._scripts.OnMouseWheel(list, -1) end
		local function Offset() return (select(6, box.SearchState())) end
		print("scrolled=" .. Offset())
		local lowest, refreshes, last, ticks = Offset(), 0, count, 0
		while ticks < 20000 and box.SearchState() do
			Tick()
			ticks = ticks + 1
			local _, now = box.SearchState()
			if now ~= last then refreshes, last = refreshes + 1, now end
			lowest = math.min(lowest, Offset())
		end
		print("scrollRefreshes=" .. refreshes)
		print("scrollLowest=" .. lowest)
		print("scrollEnd=" .. Offset())
		box:SetText("nameplates")
		box._scripts.OnTextChanged(box, true)
		print("scrollTyped=" .. Offset())
		print("waitingEnd=" .. Waiting(ns))
	elseif phase == "hub" or phase == "hubAll" then
		if phase == "hubAll" then ns.MakeLazyPages("test") end
		local db = ns.GetDB()
		local made = {}
		for _, hub in ipairs({ { "UI Manager", "handleFrames" }, { "Visions", "visionsAll" } }) do
			local before = {}
			for _, entry in ipairs(ns.lazySettingsPages or {}) do before[entry] = entry.made end
			ns.CascadeHub(hub[1], hub[2], false)
			ns.CascadeHub(hub[1], hub[2], true)
			for _, entry in ipairs(ns.lazySettingsPages or {}) do
				if entry.made and not before[entry] then made[#made + 1] = hub[1] .. ">" .. tostring(entry.name) end
			end
		end
		table.sort(made)
		print("made=" .. table.concat(made, ","))
		print("waitingEnd=" .. Waiting(ns))
		local keys = {}
		for key, value in pairs(db) do
			if type(value) == "boolean" then keys[#keys + 1] = key .. "=" .. tostring(value) end
		end
		table.sort(keys)
		print("switches=" .. table.concat(keys, ","))
	elseif phase == "controls" or phase == "controlsAll" then
		-- (Every built-in camera script's settings, their controls asked for as
		-- the Scripts page does, ns.SettingControl: the pages that have them may
		-- still wait, Camera Settings and Effects, 2026-12-03.)
		if phase == "controlsAll" then ns.MakeLazyPages("test") end
		local parent = CreateFrame("Frame")
		local found = {}
		for _, id in ipairs({ "afk", "flight", "flyby", "run", "cozy", "vista", "fish", "walk", "death", "chat", "quest", "tele" }) do
			for key in pairs(ns.CameraScriptSettingKeys and ns.CameraScriptSettingKeys(id) or {}) do
				local ok, control = pcall(ns.SettingControl, key, parent, function() end)
				found[#found + 1] = id .. ":" .. key .. "=" .. (not ok and "error" or control and "yes" or "no")
			end
		end
		table.sort(found)
		print("controls=" .. table.concat(found, ","))
		print("waitingEnd=" .. Waiting(ns))
	end
	os.exit(0)
end

-- The runs.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Run(which, each)
	local pipe = io.popen(("%s Tools/offline/lazysearch.lua %s %s 2>&1"):format(LUA, which, each))
	local out, raw = {}, {}
	for line in pipe:lines() do
		raw[#raw + 1] = line
		local k, v = line:match("^(%w+)=(.*)$")
		if k then out[k] = v end
	end
	pipe:close()
	if not out.waitingEnd then print(table.concat(raw, "\n")) end
	return out
end

for _, each in ipairs({ "forever", "retail" }) do
	print("== " .. each)
	local s, all, slow = Run("search", each), Run("searchAll", each), Run("searchSlow", each)
	Check("the search box is there", s.box == "true")
	Check("pages wait at the start", tonumber(s.waitingBefore or 0) > 1, s.waitingBefore)
	Check("Searching... while they're made", tonumber(s.searchingShown or 0) == 1, s.searchingShown)
	Check("it says how many pages are left", tonumber(s.searchingCount or 0) == 1, s.searchingCount)
	Check("not all made in the first frame", tonumber(s.waitingAfterFirst or 0) > 0, s.waitingAfterFirst)
	Check("matches shown at once, pages still waiting", tonumber(s.matchesAtFirst or 0) > 0, s.matchesAtFirst)
	Check("matches added as pages are made", tonumber(s.grew or 0) > 0, s.grew)
	Check("made over several frames", tonumber(s.ticks or 0) > 2, s.ticks)
	-- (12 ms a frame and as many pages as fit, against 3 ms and one page: the frames waited at most
	-- half. 2026-12-11: 560 frames, 9 s, in the user's log.)
	Check("made in half the frames or fewer while searched", tonumber(s.ticks or 0) * 2 <= tonumber(slow.ticks or 0),
		("%s frames, %s without the rush"):format(tostring(s.ticks), tostring(slow.ticks)))
	Check("the same matches without the rush", slow.matchList == all.matchList)
	-- (Nameplate Quick, Nameplate Auras, Cast Bar Style: their Style editor's rows were one 108-151 ms step
	-- in the game, the user's log 2026-12-11. Offline they're quick, so fewer stop: at 3 ms a frame, some.)
	Check("the Style editor's draw stops between its rows", (s.innerStops or "") ~= "" or (slow.innerStops or "") ~= "",
		("%s; without the rush %s"):format(tostring(s.innerStops), tostring(slow.innerStops)))
	Check("all made, Searching... gone", s.waitingEnd == "0" and s.searchingEnd == "0",
		("%s waiting, %s shown"):format(tostring(s.waitingEnd), tostring(s.searchingEnd)))
	Check("matches shown", tonumber(s.matches or 0) > 0, s.matches)
	Check("the same matches as with every page made first", s.matchList == all.matchList,
		("%s vs %s"):format(tostring(s.matches), tostring(all.matches)))
	local w = Run("scroll", each)
	Check("the list scrolls while pages are made", w.scrolled == "3", ("%s of %s matches"):format(tostring(w.scrolled),
		tostring(w.scrollMatches)))
	Check("it's read again meanwhile", tonumber(w.scrollRefreshes or 0) > 0, w.scrollRefreshes)
	Check("and stays where it was scrolled", w.scrollLowest == "3" and w.scrollEnd == "3",
		("lowest %s, at the end %s"):format(tostring(w.scrollLowest), tostring(w.scrollEnd)))
	Check("new text starts at the top", w.scrollTyped == "0", w.scrollTyped)
	local h, hAll = Run("hub", each), Run("hubAll", each)
	Check("a hub's switch makes some of its pages", h.made ~= nil and h.made ~= "", h.made)
	Check("and not every page", tonumber(h.waitingEnd or 0) > 0, h.waitingEnd)
	Check("page switches as with every page made first", h.switches == hAll.switches)
	if h.switches ~= hAll.switches then
		local a, b = {}, {}
		for kv in (h.switches or ""):gmatch("[^,]+") do a[kv] = true end
		for kv in (hAll.switches or ""):gmatch("[^,]+") do b[kv] = true end
		for kv in pairs(a) do if not b[kv] then print("   only hub-only: " .. kv) end end
		for kv in pairs(b) do if not a[kv] then print("   only all-made: " .. kv) end end
	end
	local c, cAll = Run("controls", each), Run("controlsAll", each)
	local count = select(2, (c.controls or ""):gsub("=yes", ""))
	Check("the Scripts page's controls as with every page made first", c.controls ~= nil and c.controls == cAll.controls,
		("%d found"):format(count))
	if c.controls ~= cAll.controls then
		local b = {}
		for kv in (cAll.controls or ""):gmatch("[^,]+") do b[kv] = true end
		for kv in (c.controls or ""):gmatch("[^,]+") do if not b[kv] then print("   pages waiting: " .. kv) end end
	end
	Check("and not every page made for them", tonumber(c.waitingEnd or 0) > 0, c.waitingEnd)
end
print(fails == 0 and "lazy search: 0 problems" or ("lazy search: %d problems"):format(fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
