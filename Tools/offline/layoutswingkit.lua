-- /cine debug welcomewin swingwidth (Dev/WelcomeWinTest.lua) on the stand-in game of layoutstackgame.lua: hands off,
-- every verdict a pass, the scratch layout gone and you back on yours at its own width; a layout that leaves the
-- swing timers as wide as the game's, or places them itself, fails it.
--   python -I Tools/offline/run.py Tools/offline/layoutswingkit.lua < /dev/null       (SHOW=1: the logs)
-- luacheck: push ignore 111 112 113 121 122 212 431
local Game = dofile("Tools/offline/layoutstackgame.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail ~= nil) and (" (" .. tostring(detail) .. ")") or ""))
end
local function Deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = Deep(x) end return o end
local preset = { layoutName = "Modern", systems = {} }
for system = 0, 30 do
	for index = system == 29 and 1 or 0, system == 29 and 3 or 13 do
		preset.systems[#preset.systems + 1] = { system = system, systemIndex = index > 0 and index or nil, isInDefaultPosition = true,
			settings = system == 29 and { { setting = 3, value = 213 } } or {}, anchorInfo = { point = "CENTER", relativeTo = "UIParent",
			relativePoint = "CENTER", offsetX = 0, offsetY = 0 } }
	end
end

-- One run. break_: what's done to our design first (nil: nothing).
local function Run(label, break_)
	local mine = Deep(preset)
	mine.layoutName, mine.layoutType = "Mine", 1
	local edit = { activeLayout = 3, layouts = { mine } }
	local cvars = { cooldownViewerEnabled = "1", showSwingTimer = "0" }
	local now, timers, tickers, asked, g = 100, {}, {}, nil, nil
	local function On()
		local layout = edit.activeLayout > 2 and edit.layouts[edit.activeLayout - 2] or preset
		local moved = {}
		for _, s in ipairs(layout.systems) do
			if s.system == 29 and s.systemIndex == 1 then
				g.frames.SwingTimerMainHandFrame.w = 213 + s.settings[1].value
				if not s.isInDefaultPosition then moved.SwingTimerMainHandFrame = { "BOTTOM", UIParent, "BOTTOM", 0, 300 } end
			end
		end
		g.Apply({ name = layout.layoutName, design = layout.layoutName == "Cinematic probe", moved = moved })
	end
	g = Game({ toc = "CinematicDev.toc", loose = true, saved = { db = { profileChosen = true, editModeLayout = "" } }, setup = function(game, F)
		g = game
		F.PlayerCastingBarFrame.up = false
		for _, name in ipairs({ "SwingTimerOffHandFrame", "SwingTimerRangedFrame", "PersonalResourceDisplayFrame",
			"ExtraAbilityContainer", "GroupLootContainer", "TalkingHeadFrame" }) do
			rawset(_G, name, false)
		end
		Enum.EditModeSystem = { ActionBar = 0, CastBar = 1, UnitFrame = 3, PersonalResourceDisplay = 30 }
		Enum.EditModeLayoutType = { Account = 1 }
		Constants.EditModeConsts = { EditModeMaxLayoutsPerType = 5 }
		C_EditMode = {
			GetLayouts = function() return Deep(edit) end,
			SaveLayouts = function(info) edit = Deep(info) end,
			SetActiveLayout = function(i) edit.activeLayout = i On() end,
		}
		EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function()
			local classic = Deep(preset)
			classic.layoutName = "Classic"
			return { Deep(preset), classic }
		end }
		local get, set = GetCVar, SetCVar
		GetCVar = function(name) return cvars[name] or get(name) end
		SetCVar = function(name, value)
			if not cvars[name] then return set(name, value) end
			cvars[name] = tostring(value)
			game.Settings(cvars.cooldownViewerEnabled == "1", cvars.showSwingTimer == "1")
		end
	end })
	local ns, wow = g.ns, g.wow
	GetTime = function() return now end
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
	ns.PadTestBox = function(text) asked = tostring(text) end
	g.Settings(true, false)
	On()
	wow.Fire("PLAYER_ENTERING_WORLD", false, true)
	if break_ then
		for _, row in ipairs(ns.EDIT_MODE_LAYOUTS[ns.LAYOUT_NAME].design) do if row[1] == 29 then break_(row) end end
	end
	ns.HandleSlash("debug welcomewin swingwidth")
	for _ = 1, 400 do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
	local log, bad, done = CinematicDB.welcomeWinTestLog or {}, {}, false
	for _, line in ipairs(log) do
		if os.getenv("SHOW") then print("    | " .. line) end
		if line:find("FAIL", 1, true) and not line:find("fail=0", 1, true) then bad[#bad + 1] = line end
		if line:find("DONE", 1, true) then done = true end
	end
	Check(label .. ": ran to its end", done, #log .. " lines")
	Check(label .. ": your layout alone, on, 426 wide", #edit.layouts == 1 and edit.activeLayout == 3
		and g.frames.SwingTimerMainHandFrame.w == 426, #edit.layouts)
	Check(label .. ": both settings back", cvars.cooldownViewerEnabled == "1" and cvars.showSwingTimer == "0")
	return bad, asked
end
local bad = Run("as it's made")
Check("as it's made: all passes", #bad == 0, table.concat(bad, " || "))
bad = Run("width left out", function(row) row[8] = {} end)
Check("width left out: the step says so", #bad > 0 and bad[1]:find("width 213", 1, true) ~= nil, bad[1])
bad = Run("placed by us", function(row) row[3], row[4], row[5], row[6], row[7] = "BOTTOM", "MultiBarBottomLeft", "TOP", 141, 40 end)
Check("placed by us: the step says so", #bad > 0 and bad[1]:find("the game's own place false", 1, true) ~= nil, bad[1])
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
