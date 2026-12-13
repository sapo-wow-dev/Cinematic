-- /cine debug welcomewin barsonly (Dev/WelcomeWinTest.lua) on a stand-in Edit
-- Mode: the scratch layout places our bars and leaves the cast bar, swing
-- timers, cooldown rows and the PRD to the game; it's deleted and the player
-- back on the layout they had, from a game preset, a layout of their own, a
-- run stopped at the cast, and a full list. Where the game really puts the
-- frames is what the run asks; nothing here says so.
--   python -I Tools/offline/run.py Tools/offline/barsonlykit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail ~= nil) and (" (" .. tostring(detail) .. ")") or ""))
end
local function Deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = Deep(x) end return o end
local function Has(log, text)
	for _, line in ipairs(log or {}) do if line:find(text, 1, true) then return line end end
end
local PRD = 30
local preset = { layoutName = "Modern", systems = {} }
for system = 0, 40 do
	for index = 0, 13 do
		preset.systems[#preset.systems + 1] = { system = system, systemIndex = index > 0 and index or nil,
			isInDefaultPosition = true, settings = {}, anchorInfo = { point = "CENTER", relativeTo = "UIParent",
			relativePoint = "CENTER", offsetX = 0, offsetY = 0 } }
	end
end
local function Mine(name) return { layoutName = name, layoutType = 1, systems = Deep(preset.systems) } end

-- One run. edit: the saved layouts; stop: typed again at the cast. Returns the
-- log, the layouts after, and each probe layout saved.
local function Run(label, edit, stop)
	print("== " .. label)
	local probes, boxes = {}, {}
	local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
		Enum.EditModeSystem = { ActionBar = 0, CastBar = 1, UnitFrame = 3, PersonalResourceDisplay = PRD }
		Enum.EditModeUnitFrameSystemIndices = { Player = 1, Target = 2, Party = 4, Raid = 5 }
		Enum.EditModeLayoutType = { Account = 1 }
		Enum.EditModeUnitFrameSetting = { UseRaidStylePartyFrames = 4 }
		C_EditMode = {
			GetLayouts = function() return Deep(edit) end,
			SaveLayouts = function(info)
				edit = Deep(info)
				for _, l in ipairs(edit.layouts) do if l.layoutName == "Cinematic probe" then probes[#probes + 1] = Deep(l) end end
			end,
			SetActiveLayout = function(i) edit.activeLayout = i end,
		}
		EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function()
			return { Deep(preset), { layoutName = "Classic", systems = Deep(preset.systems) } }
		end }
		Constants.EditModeConsts = { EditModeMaxLayoutsPerType = 5 }
	end)
	local function Frame(name, l, b, w, h)
		local f = wow.CreateFrame("Frame", name, UIParent)
		f.GetRect = function() return l, b, w, h end
		rawset(_G, name, f)
		boxes[name] = f
		return f
	end
	local manager = Frame("EditModeManagerFrame", 0, 0, 1, 1)
	manager:Hide()
	Frame("MainActionBar", 1011, 42, 562, 45)
	Frame("MultiBarBottomLeft", 1011, 89, 562, 45)
	Frame("MultiBarBottomRight", 1575, 42, 280, 92)
	Frame("PlayerCastingBarFrame", 1329, 100, 208, 11)
	Frame("EssentialCooldownViewer", 1384, 300, 98, 50)
	Frame("BottomManagedFrameContainer", 1329, 35, 208, 300)
	rawset(_G, "EditModeUtil", { GetBottomActionBarHeight = function() return 0 end })
	-- (Not placed till first shown: no box, as the game's.)
	for _, name in ipairs({ "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame",
		"UtilityCooldownViewer", "BuffIconCooldownViewer", "PersonalResourceDisplayFrame", "GroupLootContainer",
		"ExtraAbilityContainer", "TalkingHeadFrame", "StanceBar", "PetActionBar", "PossessActionBar",
		"MultiCastActionBarFrame", "MainStatusTrackingBarContainer",
		"SecondaryStatusTrackingBarContainer" }) do
		Frame(name):Hide()
	end
	local started = edit.activeLayout
	-- (The two game settings: on, as a player who uses them; off while the step reads.)
	local cvars, wentOff = { cooldownViewerEnabled = "1", showSwingTimer = "1" }, {}
	local get, set = GetCVar, SetCVar
	GetCVar = function(name) if cvars[name] then return cvars[name] end return get(name) end
	SetCVar = function(name, value)
		if not cvars[name] then return set(name, value) end
		cvars[name] = tostring(value)
		if cvars[name] == "0" then wentOff[name] = true end
		boxes.EssentialCooldownViewer:SetShown(cvars.cooldownViewerEnabled == "1")
		wow.Fire("CVAR_UPDATE", name, value)
	end
	ns.db.cooldownManagerOn = true
	ns.ProfileSwitchMarks().cdmTurnedOn = true
	ns.ProfileSwitchMarks().cdmLeftAlone = nil	local now, timers, tickers = 100, {}, {}
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	Screenshot = function() end
	ns.IsCineModeOn = function() return false end
	ns.GamepadUIOn = function() return false end
	ns.PadTestBoxHide = function() end
	local asked
	ns.PadTestBox = function(text) asked = tostring(text) end
	ns.HandleSlash("debug welcomewin barsonly")
	local casts = 0
	for _ = 1, 600 do
		now = now + 0.1
		if asked and asked:find("Cast your Hearthstone", 1, true) then
			asked, casts = nil, casts + 1
			if stop then
				ns.HandleSlash("debug welcomewin barsonly")
			else
				wow.Fire("UNIT_SPELLCAST_START", "target")
				wow.Fire("UNIT_SPELLCAST_START", "player")
			end
		end
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
	local log = CinematicDB.welcomeWinTestLog or {}
	local left
	for _, l in ipairs(edit.layouts) do if l.layoutName == "Cinematic probe" then left = true end end
	Check(label .. ": the scratch layout gone", not left)
	Check(label .. ": back on the layout it started on", edit.activeLayout == started, edit.activeLayout)
	local marks = ns.ProfileSwitchMarks()
	Check(label .. ": both game settings back on", cvars.cooldownViewerEnabled == "1" and cvars.showSwingTimer == "1",
		cvars.cooldownViewerEnabled .. " " .. cvars.showSwingTimer)
	Check(label .. ": ... and still the profile's, not yours", marks.cdmTurnedOn == true and not marks.cdmLeftAlone)
	if not edit.full then
		Check(label .. ": both were off for it", wentOff.cooldownViewerEnabled and wentOff.showSwingTimer)
	end
	for _, line in ipairs(log) do
		if line:find("verdict FAIL") or line:find("needed, not so") or line:find("error", 1, true) and line:find("attempt", 1, true) then
			Check(label .. ": " .. line, false)
		end
	end
	if os.getenv("SHOW") then for _, line in ipairs(log) do print("    | " .. line) end end
	GetCVar, SetCVar = get, set
	for name in pairs(boxes) do rawset(_G, name, nil) end
	return log, edit, probes, casts, ns
end

local function System(layout, system, index)
	for _, s in ipairs(layout and layout.systems or {}) do
		if s.system == system and s.systemIndex == index then return s end
	end
end
for label, edit in pairs({
	["on a game preset"] = { activeLayout = 1, layouts = {} },
	["on your own layout"] = { activeLayout = 4, layouts = { Mine("A"), Mine("B") } },
}) do
	local names = #edit.layouts
	local log, after, probes, casts, ns = Run(label, edit)
	Check(label .. ": ran to its end", Has(log, "DONE") ~= nil, #log .. " lines")
	Check(label .. ": one cast asked", casts == 1, casts)
	Check(label .. ": your layouts all there", #after.layouts == names, #after.layouts)
	Check(label .. ": two scratch layouts tried", #probes == 2, #probes)
	local ours, games = probes[1], probes[2]
	local kept, moved = true, true
	for _, row in ipairs(ns.EDIT_MODE_LAYOUTS[ns.LAYOUT_NAME].design) do
		local s = System(ours, row[1], row[2])
		if row[3] and not (s and not s.isInDefaultPosition and s.anchorInfo.offsetY == row[7]) then moved = false end
	end
	for _, layout in ipairs(probes) do
		for _, s in ipairs(layout.systems) do
			if (s.system == 1 or s.system == 20 or s.system == 29 or s.system == PRD) and not s.isInDefaultPosition then kept = false end
		end
	end
	local low = System(games, 0, 1)
	Check(label .. ": second try: bar 1 lower", low and low.anchorInfo.offsetY == 20, low and low.anchorInfo.offsetY)
	Check(label .. ": the cast bar, timers, cooldown rows and PRD left to the game", kept)
	Check(label .. ": our bars where ours has them", moved)
	local two = System(games, 0, 2)
	Check(label .. ": second try: bar 2 the game's", two and two.isInDefaultPosition)
	Check(label .. ": the cover named (the stand-in's cast bar is over bar 2)",
		Has(log, "PlayerCastingBarFrame (shown true) over MultiBarBottomLeft") ~= nil)
	Check(label .. ": the cooldown row, clear, not named", not Has(log, "EssentialCooldownViewer (shown true) over"))
end
Run("stopped at the cast", { activeLayout = 3, layouts = { Mine("A") } }, true)
local log, after, probes = Run("a full list", { activeLayout = 3, full = true,
	layouts = { Mine("A"), Mine("B"), Mine("C"), Mine("D"), Mine("E") } })
Check("a full list: skipped, nothing saved", Has(log, "no room for a scratch one") and #probes == 0 and #after.layouts == 5)
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
