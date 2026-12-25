-- A left-out part in the menu (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/unloadedtab.lua [forever|retail]
-- 2026-12-05, the user: "hide unloaded sections from the left nav panel", and
-- "tab in settings after General called unloaded that only appears when you
-- have something in there". Loaded twice: every part loaded, then Visions and
-- Atmosphere left out, then Quality of Life too (saved as the Load boxes save it). Checks: the left
-- list's lines (Settings.Register* as the game's), the Cinematic page's top
-- tabs, Settings > Unloaded (there only with one left out, a box per part,
-- unticked, a tick saving it and asking to reload), a left-out page asked for
-- (ns.OpenOptions: its hub, a page in it, a band line) opening that tab, and
-- ns.HasOptionsPage saying no. Says PASS or FAIL per check; exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 212 432
local client, saved = ...
client = client or "forever"
local LUA = os.getenv("CINE_LUA") or "lua5.1"

if not saved then
	local failed = false
	for _, each in ipairs({ "all", "out", "style" }) do
		local pipe = io.popen(("%s Tools/offline/unloadedtab.lua %s %s 2>&1"):format(LUA, client, each))
		local text = pipe:read("*a")
		pipe:close()
		for line in text:gmatch("[^\n]+") do
			if line:find("^PASS") or line:find("^FAIL") or line:find("rror") then print(each .. ": " .. line) end
		end
		if text:find("FAIL", 1, true) or not text:find("PASS", 1, true) then failed = true end
	end
	-- (An all-passed end prerelease.py's judge reads; "ok" alone wasn't one, checkup 2026-12-09.)
	print(failed and "unloadedtab: FAILED" or "unloadedtab: all passed")
	os.exit(failed and 1 or 0)
end

local leaveOut = saved == "out"
local lines = {} -- name -> { parent name }
local opened = {}
local points = setmetatable({}, { __mode = "k" }) -- frame -> its last SetPoint's { rel, x }
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
	local setPoint = wow.Methods.SetPoint
	wow.Methods.SetPoint = function(self, point, rel, relPoint, x, ...)
		if type(rel) == "table" then points[self] = { rel = rel, x = tonumber(x) or 0 } end		if setPoint then return setPoint(self, point, rel, relPoint, x, ...) end
	end
	rawset(_G, "CinematicDB", leaveOut and { loadVisions = false, loadAtmosphere = false, loadQoL = false }
		or saved == "style" and { loadStyle = false }
		-- (Every part loaded: a fresh install with Load Quality of Life ticked, as
		-- check.lua. A new install starts without it since 2026-12-09, OFF_FOR_NEW.)
		or { loadQoL = true, resetKept = true })
	local ids = 0
	local function New(name, parent)
		ids = ids + 1
		local c = { name = name, id = ids, parent = parent }
		function c:GetID() return self.id end
		function c:GetName() return self.name end
		lines[#lines + 1] = c
		return c
	end
	rawset(_G, "Settings", setmetatable({
		RegisterCanvasLayoutCategory = function(_, name) return New(name) end,
		RegisterCanvasLayoutSubcategory = function(parent, _, name) return New(name, parent) end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function(id) opened[#opened + 1] = id end,
	}, { __index = wow.Stub }))
end)

local fails = 0
local function Check(ok, what)
	print((ok and "PASS " or "FAIL ") .. what)
	if not ok then fails = fails + 1 end
end
local function Named(name)
	for _, c in ipairs(lines) do if c.name == name then return c end end
end
local function Under(top)
	local n = 0
	for _, c in ipairs(lines) do
		local p = c.parent
		while p do
			if p == top then n = n + 1 break end
			p = p.parent
		end
	end
	return n
end

-- Style alone left out, Visions loaded (2026-12-06, the user: "style should
-- not show in the left nav when not loaded"): no Style line; the Visions'
-- looks (made with Visions) open on the Visions line, each a tab of its
-- Vision's page; Style's other pages, Style General too, Settings > Unloaded;
-- its Cinematic page tab gone and its box on Unloaded. (Before it: a short
-- Style line held them; before that, loadparts q8827, their palettes opened
-- Unloaded.)
if saved == "style" then
	Check(not ns.ModuleLoaded("style") and ns.ModuleLoaded("visions"), "Style left out, Visions loaded")
	local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
	local style, visions = Named(L["Style"]), Named(L["Visions"])
	Check(style == nil and visions ~= nil, ("no Style line (made %s), the Visions line made %s"):format(
		tostring(style ~= nil), tostring(visions ~= nil)))
	if ns.ShowUnloadedTab then ns.ShowUnloadedTab() end
	local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
	local leftOut = {}
	for _, each in ipairs(main and main.leftOut or {}) do leftOut[#leftOut + 1] = each[1] end
	Check(#leftOut == 1 and leftOut[1] == "Style", "its Style tab taken off: " .. table.concat(leftOut, ", "))
	Check(ns.unloadedButtons and ns.unloadedButtons.style ~= nil, "a Load Style button on Settings > Unloaded")
	local function Picked(page)
		local picked = 0
		local show = main and main.showUnloaded
		if main then main.showUnloaded = function() picked = picked + 1 if show then show() end end end
		local before = #opened
		ns.OpenOptions(page)
		if main then main.showUnloaded = show end
		return picked, #opened - before
	end
	for _, page in ipairs({ "Visions Style", "Quest Talk Style", "Quest Item Style", "Vitals Style",
		"Damage Vision Look", "Emote Vision Style", "Roll Style", "Range Hint Style" }) do
		local picked, n = Picked(page)
		local hub = ns.PageHub(page)
		-- (The Visions line or one under it: its Vision's own, as that page
		-- opens, Visions > Combat > Damage Vision.)
		local line
		for _, c in ipairs(lines) do if c.id == opened[#opened] then line = c end end
		local inVisions, up = false, line
		while up and visions do
			if up == visions then inVisions = true break end
			up = up.parent
		end
		Check(picked == 0 and n == 1 and inVisions and hub == "Visions" and ns.HasOptionsPage(page) == true,
			("%s asked for: a Visions line (Unloaded picked %d, opened %d, line %s, its hub %s, a page %s)"):format(
			page, picked, n, tostring(line and line.name), tostring(hub), tostring(ns.HasOptionsPage(page))))
	end
	-- (The Atmosphere effects' looks: their own pages, in the Atmosphere hub.
	-- Fix card Tools/audits/2026-12-06-atmosphere-looks-without-style.md.)
	-- (The letterbox's and weather's on the effect's own page since 2026-12-26: the old names open it.)
	for asked, page in pairs({ ["Tint Style"] = "Tint Style", ["Letterbox Style"] = "Letterbox", ["Weather Style"] = "Weather" }) do
		local picked, n = Picked(asked)
		Check(picked == 0 and n == 1 and ns.PageHub(page) == "Atmosphere" and ns.HasOptionsPage(page) == true,
			("%s asked for: its own page in the Atmosphere hub (Unloaded picked %d, opened %d, its hub %s, a page %s)")
			:format(page, picked, n, tostring(ns.PageHub(page)), tostring(ns.HasOptionsPage(page))))
	end
	for _, page in ipairs({ "Style", "Style General", "Unit Style", "Style Themes", "Nameplate Style", "Tooltip Style" }) do
		local picked = Picked(page)
		Check(picked == 1 and ns.HasOptionsPage(page) == false,
			("%s asked for: Settings > Unloaded (picked %d, a page %s)"):format(page, picked,
			tostring(ns.HasOptionsPage(page))))
	end
	-- (Their rows live, not greyed: ns.StyleRows greys by ns.StyleOn of the
	-- switch each page passes it. qe379's shot: Quest Talk Style's, by questTalk.)
	ns.db.visionsAll = true
	for _, key in ipairs({ "visionsStyle", "questTalk", "questItemStyle", "rollStyle", "damageVision",
		"damageVisionLook", "lowHealthStyle", "emoteVision", "cards" }) do
		ns.db[key] = true
		Check(ns.StyleOn(key) == true, ("%s's look rows live (ns.StyleOn %s)"):format(key, tostring(ns.StyleOn(key))))
	end
	print(("%s %s: %d fail"):format(client, saved, fails))
	os.exit(fails > 0 and 1 or 0)
end

Check(ns.ModuleLoaded("visions") == not leaveOut and ns.ModuleLoaded("atmosphere") == not leaveOut
	and ns.ModuleLoaded("qol") == not leaveOut and ns.ModuleLoaded("style") and ns.ModuleLoaded("cameras"),
	("parts loaded as saved: visions %s, atmosphere %s, style %s, cameras %s"):format(
	tostring(ns.ModuleLoaded("visions")), tostring(ns.ModuleLoaded("atmosphere")),
	tostring(ns.ModuleLoaded("style")), tostring(ns.ModuleLoaded("cameras"))))

-- The left list.
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local visions, atmosphere, style = Named(L["Visions"]), Named(L["Atmosphere"]), Named(L["Style"])
local qol, wheels = Named(L["Quality of life"]) or Named(L["Quality of Life"]), Named(L["Wheels"])
local hidden = ns.LeftListHiddenLines()
if leaveOut then
	Check(visions == nil and atmosphere == nil, ("no Visions or Atmosphere line (Visions %s, Atmosphere %s)"):format(
		tostring(visions ~= nil), tostring(atmosphere ~= nil)))
	Check(qol == nil and wheels == nil, ("no Quality of life or Wheels line (QoL %s, Wheels %s)"):format(
		tostring(qol ~= nil), tostring(wheels ~= nil)))
	-- (Left out, Visions makes no band lines at all (its icons aren't made);
	-- any line hung under a left-out one isn't registered: none with no parent
	-- but Cinematic's own.)
	local stray = {}
	for _, c in ipairs(lines) do
		if not c.parent and c.name ~= "Cinematic" then stray[#stray + 1] = c.name end
	end
	Check(#stray == 0, ("no line hung loose (a left-out one's): %s; not made: %s"):format(
		#stray > 0 and table.concat(stray, ", ") or "none", table.concat(hidden, ", ")))
	-- (No Style line since 2026-12-09, the user: "remove style from the left
	-- nav since we have it in this general tab": its hub shows in the
	-- Cinematic page under its tab, menu.inPage.)
	Check(style == nil, "no Style line: its hub is in the Cinematic page's Style tab")
else
	Check(#hidden == 0, ("all loaded: every line made (%d not: %s)"):format(#hidden, table.concat(hidden, ", ")))
	Check(visions ~= nil and Under(visions) > 0 and atmosphere ~= nil,
		("Visions' line (%d under it) and Atmosphere's made"):format(visions and Under(visions) or 0))
	-- (Wheels a band of Quality of Life since 2026-12-05, its hub's line gone;
	-- since 2026-12-06 Quality of Life folds open as every hub (the user's pick,
	-- "Fold it open"): Wheels its band's line, under Quality of Life's.)
	Check(qol ~= nil and wheels ~= nil and wheels.parent == qol and Under(wheels) >= 6,
		("Quality of life's line made, Wheels a band under it (QoL %s, Wheels %s, %d under Wheels)"):format(
		tostring(qol ~= nil), tostring(wheels ~= nil and (wheels.parent == qol and "under it" or "elsewhere") or nil),
		wheels and Under(wheels) or 0))
end

-- The Cinematic page, made as it's first shown.
local opened0 = #opened
if ns.ShowUnloadedTab then ns.ShowUnloadedTab() end
local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
Check(main and main.leftOut ~= nil, "the Cinematic page made")
-- (2026-12-06, the user: "remove the gap" before the Settings tab, set 18 px
-- apart. Now as every other tab: 3 px after the one before it, a shown one.)
local settingsTab = main and main.settingsTab
local at = settingsTab and points[settingsTab]
Check(at and at.x == 3 and at.rel ~= nil and at.rel:IsShown(),
	("the Settings tab 3 px after a shown tab: x %s, after a shown one %s"):format(
	tostring(at and at.x), tostring(at and at.rel and at.rel:IsShown())))
local leftOut = {}
for _, each in ipairs(main and main.leftOut or {}) do leftOut[#leftOut + 1] = each[1] end
if leaveOut then
	-- (In the tabs' order: Atmosphere before Visions since 47cb590c, 2026-12-07.)
	Check(#leftOut == 2 and leftOut[1] == "Atmosphere" and leftOut[2] == "Visions",
		"its Atmosphere and Visions tabs taken off: " .. table.concat(leftOut, ", "))
	Check(main.showUnloaded ~= nil, "Settings > Unloaded there")
	local boxes = ns.unloadedButtons or {}
	Check(boxes.visions and boxes.atmosphere and boxes.qol and not boxes.style and not boxes.cameras,
		"a Load button for Visions, Atmosphere and Quality of Life only")
	-- (2026-12-06, the user's shot: each box after the first stepped 30 px in,
	-- hung under the line above, which is set in. Every box's left, followed
	-- up its anchors to the tab: one x.)
	local xs, firstX, same = {}, nil, true
	for _, part in ipairs({ "visions", "atmosphere", "qol" }) do
		local f, x, hops = boxes[part], 0, 0
		while f and points[f] and hops < 20 do
			x, f, hops = x + points[f].x, points[f].rel, hops + 1
		end
		xs[#xs + 1] = ("%s %d"):format(part, x)
		firstX = firstX or x
		if x ~= firstX then same = false end
	end
	Check(same, "every Load button starts at one x: " .. table.concat(xs, ", "))
	-- (One width, the widest's: the lines beside them line up, 2026-12-06.)
	local widths, oneWidth = {}, true
	for _, part in ipairs({ "visions", "atmosphere", "qol" }) do
		local w = boxes[part] and boxes[part].minWidth
		widths[#widths + 1] = ("%s %s"):format(part, tostring(w))
		if not w or w ~= (boxes.visions and boxes.visions.minWidth) then oneWidth = false end
	end
	Check(oneWidth, "every Load button one width: " .. table.concat(widths, ", "))
	-- (The same button as the General pages' top line: ns.MakeLoadButton.)
	local box = boxes.visions
	if box then
		box:GetParent():GetScript("OnShow")(box:GetParent())
		Check(box:GetText() == "Load Visions" and box.wanted == false,
			("says %q as saved (wanted %s)"):format(tostring(box:GetText()), tostring(box.wanted)))
		local asked = 0
		local ask = ns.AskModulesReload
		ns.AskModulesReload = function() asked = asked + 1 end
		box:GetScript("OnClick")(box)
		Check(CinematicDB.loadVisions == true and asked == 1 and box:GetText() == "Undo",
			("clicked: saved %s, reload asked %d, says %q"):format(tostring(CinematicDB.loadVisions), asked,
			tostring(box:GetText())))
		box:GetScript("OnClick")(box)
		ns.AskModulesReload = ask
		Check(CinematicDB.loadVisions == false and box:GetText() == "Load Visions",
			("Undo clicked: saved %s, says %q"):format(tostring(CinematicDB.loadVisions), tostring(box:GetText())))
	end
	-- Left-out pages asked for: the Cinematic page at Settings > Unloaded.
	for _, page in ipairs({ "Visions", "Heal Vision", "Visions General", "Tint", "Effects",
		"Quality of life", "General", "Quality Settings", "Hunter", "Keyboard Map", "Fishing", "Wheels", "Your wheels" }) do
		local picked = 0
		local show = main.showUnloaded
		main.showUnloaded = function() picked = picked + 1 show() end
		local before = #opened
		ns.OpenOptions(page)
		main.showUnloaded = show
		local mainId = Named("Cinematic") and Named("Cinematic").id
		Check(picked == 1 and opened[#opened] == mainId and #opened == before + 1,
			("%s asked for: Unloaded picked %d, opened %s (Cinematic: %s)"):format(page, picked,
			tostring(opened[#opened]), tostring(mainId)))
		Check(ns.HasOptionsPage(page) == false, page .. " reads as no page")
	end
	-- (Pages opened by name in the code, made either way: never sent there.
	-- A page with no line goes there while a part is left out, 2026-12-05.)
	for _, page in ipairs({ "CineMode", "Style Themes", "Nameplates", "Help", "Profiles", "New features", "HUD:raid",
		"Game settings", "Standard Frames", "Cursor Hide", "Tooltips", "Camera", "My Shots", "Trigger Settings",
		"Style General", "Profiler" }) do
		local picked = 0
		local show = main.showUnloaded
		main.showUnloaded = function() picked = picked + 1 show() end
		ns.OpenOptions(page)
		main.showUnloaded = show
		Check(picked == 0, ("%s asked for: its own page, not Unloaded (picked %d)"):format(page, picked))
	end
	-- A loaded part's page still opens itself.
	local before = #opened
	ns.OpenOptions("Style")
	local cine = Named("Cinematic")
	Check(#opened == before + 1 and opened[#opened] == (cine and cine.id) and ns.HubInPage() == "Style",
		("Style asked for: the Cinematic page, the hub in its Style tab (%s)"):format(tostring(ns.HubInPage())))
	Check(ns.HasOptionsPage("Style") == true, "Style reads as a page")
else
	Check(#leftOut == 0 and main.showUnloaded == nil and next(ns.unloadedButtons or {}) == nil,
		"all loaded: no tab taken off, no Unloaded tab, no Load buttons")
	Check(#opened == opened0, "nothing opened by the check")
	local before = #opened
	ns.OpenOptions("Visions")
	Check(#opened == before + 1 and opened[#opened] == (visions and visions.id), "Visions asked for: its own line")
end
print(("%s %s: %d fail"):format(client, saved, fails))
-- luacheck: pop
