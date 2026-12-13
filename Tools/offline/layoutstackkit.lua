-- /cine debug welcomewin stackup, its Reload, then stackfight (Dev/WelcomeWinTest.lua), on the stand-in of
-- layoutstackgame.lua: both steps run to their end with every verdict a pass, the scratch layout gone and you back
-- on yours; a lift that's broken, or lost in a fight, fails them; a stop midway puts everything back.
--   python -I Tools/offline/run.py Tools/offline/layoutstackkit.lua < /dev/null       (SHOW=1: the logs)
-- luacheck: push ignore 111 112 113 121 122 212 431
local Game = dofile("Tools/offline/layoutstackgame.lua")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail ~= nil) and (" (" .. tostring(detail) .. ")") or ""))
end
local function Deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = Deep(x) end return o end
local function Has(log, text)
	for _, line in ipairs(log or {}) do if line:find(text, 1, true) then return line end end
end
-- ours: the rows our design places; with them, every frame it or an old copy of it places, in the game's own places.
local STACK = { { 1, nil, "PlayerCastingBarFrame" }, { 20, 1, "EssentialCooldownViewer" }, { 20, 2, "UtilityCooldownViewer" },
	{ 20, 3, "BuffIconCooldownViewer" }, { 29, 1, "SwingTimerMainHandFrame" }, { 29, 2 }, { 29, 3 } }
local function System(ours)
	local systems = {}
	for _, rows in ipairs(ours and { ours, STACK } or {}) do
		for _, row in ipairs(rows) do
			systems[#systems + 1] = { system = row[1], systemIndex = row[2], isInDefaultPosition = true, settings = {},
				anchorInfo = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = 0, offsetY = 0 } }
		end
	end
	return { layoutName = "?", layoutType = 1, systems = systems }
end

-- One session. state: what outlives it (edit: Edit Mode's layouts; saved; cvars). step: typed, or nil: picked up by
-- itself. acts: what you do, by the words asked. how: { broken, locked, stopAt, totems }.
local function Session(state, step, how)
	local now, timers, tickers, pending, asked = 100, {}, {}, nil, nil
	local g
	local function On()
		local n = state.edit.activeLayout
		if n <= 2 then g.Apply({ name = n == 1 and "Modern" or "Classic" }) return end
		local name, moved = state.edit.layouts[n - 2].layoutName, {}
		for _, system in ipairs(state.edit.layouts[n - 2].systems) do
			for _, row in ipairs(STACK) do
				if row[3] and row[1] == system.system and row[2] == system.systemIndex and not system.isInDefaultPosition then
					moved[row[3]] = { "BOTTOM", UIParent, "BOTTOM", 0, 300 }
				end
			end
		end
		g.Apply({ name = name, design = name == "Cinematic" or name == "Cinematic probe", moved = moved })
	end
	g = Game({ toc = "CinematicDev.toc", saved = state.saved, loose = true, locked = how.locked, setup = function(game, F)
		g = game
		if how.broken then F.BottomManagedFrameContainer.points[1] = nil end
		F.PlayerCastingBarFrame.up = false
		F.MultiCastActionBarFrame.up = how.totems == true
		for _, name in ipairs({ "SwingTimerOffHandFrame", "SwingTimerRangedFrame", "PersonalResourceDisplayFrame",
			"ExtraAbilityContainer", "GroupLootContainer", "TalkingHeadFrame" }) do
			rawset(_G, name, false)
		end
		Enum.EditModeSystem = { ActionBar = 0, CastBar = 1, UnitFrame = 3, PersonalResourceDisplay = 30 }
		Enum.EditModeLayoutType = { Account = 1 }
		Constants.EditModeConsts = { EditModeMaxLayoutsPerType = 5 }
		C_EditMode = {
			GetLayouts = function() return Deep(state.edit) end,
			SaveLayouts = function(info) state.edit = Deep(info) end,
			SetActiveLayout = function(i) state.edit.activeLayout = i On() end,
		}
		EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function()
			local def = how.full and g.ns and g.ns.EDIT_MODE_LAYOUTS[g.ns.LAYOUT_NAME]
			local modern, classic = System(def and def.design), System()
			modern.layoutName, classic.layoutName = "Modern", "Classic"
			return { modern, classic }
		end }
		local get, set = GetCVar, SetCVar
		GetCVar = function(name) return state.cvars[name] or get(name) end
		SetCVar = function(name, value)
			if not state.cvars[name] then return set(name, value) end
			state.cvars[name] = tostring(value)
			game.Settings(state.cvars.cooldownViewerEnabled == "1", state.cvars.showSwingTimer == "1")
		end
		ManageFramePositions = function() game.Manage() end
	end })
	local ns, wow = g.ns, g.wow
	if how.full then -- (your own Cinematic layout, as we made it)
		local ours = System(ns.EDIT_MODE_LAYOUTS[ns.LAYOUT_NAME].design).systems
		for i, row in ipairs(ns.EDIT_MODE_LAYOUTS[ns.LAYOUT_NAME].design) do
			if row[3] then
				ours[i].isInDefaultPosition = false
				ours[i].anchorInfo = { point = row[3], relativeTo = row[4], relativePoint = row[5], offsetX = row[6], offsetY = row[7] }
			end
		end
		state.edit.layouts[1].systems = ours
	end
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	Screenshot = function() end
	if how.broken then -- (the lift gone: the game's height put back each time)
		local lifted = g.stack.SetPoint
		hooksecurefunc(g.stack, "SetPoint", function(self) self.points[1][5] = g.Count() > 0 and g.Count() + 35 or 35 end)
		Check("broken on purpose", lifted ~= nil)
	end
	ns.IsCineModeOn = function() return false end
	ns.GamepadUIOn = function() return false end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function(text) asked = tostring(text) end
	g.Settings(state.cvars.cooldownViewerEnabled == "1", state.cvars.showSwingTimer == "1")
	On()
	wow.Fire("PLAYER_ENTERING_WORLD", false, true)
	if step then ns.HandleSlash("debug welcomewin " .. step) end
	local asks, run = {}, nil
	for _ = 1, 900 do
		now = now + 0.1
		run = ns.TestKit.Running() or run
		if asked then
			local text = asked
			asked = nil
			local function Is(words) return text:find(words, 1, true) ~= nil end
			if Is("Cast your Hearthstone") then
				asks[#asks + 1] = "cast"
				if how.stopAt == "cast" then
					ns.HandleSlash("debug welcomewin " .. step)
				else
					g.frames.PlayerCastingBarFrame.up = true
					g.Layout()
					wow.Fire("UNIT_SPELLCAST_START", "player")
				end
			elseif Is("Move now to stop") then
				g.frames.PlayerCastingBarFrame.up = false
				g.Layout()
			elseif Is("Open Edit Mode with") then asks[#asks + 1] = "edit mode" g.editOpen = true pending = 0.3
			elseif Is("Close Edit Mode") then g.editOpen = false
			elseif Is("Click Reload") then
				asks[#asks + 1] = "reload"
				run:SaveResume()
				state.saved = { db = CinematicDB, char = CinematicCharDB }
				return asks, CinematicDB.welcomeWinTestLog, ns
			elseif Is("Hit a training dummy") then asks[#asks + 1] = "fight" g.fight = true
			elseif Is("Finish the fight") then
				g.fight = false
				wow.Fire("PLAYER_REGEN_ENABLED")
			end
		end
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
	state.saved = { db = CinematicDB, char = CinematicCharDB }
	return asks, CinematicDB.welcomeWinTestLog, ns, pending
end
local function Fresh(on)
	local ours = System() ours.layoutName = "Cinematic"
	local mine = System() mine.layoutName = "Mine"
	return { edit = { activeLayout = on or 3, layouts = { ours, mine } },
		cvars = { cooldownViewerEnabled = "1", showSwingTimer = "0" },
		saved = { db = { profileChosen = true, cinematicLayoutV1 = true, editModeLayout = "Retail Inspired" }, char = { layoutOwn = "Mine" } } }
end
local function Show(log) if os.getenv("SHOW") then for _, line in ipairs(log or {}) do print("    | " .. line) end end end
local function Failed(log)
	local out = {}
	for _, line in ipairs(log or {}) do if line:find("FAIL", 1, true) and not line:find("fail=0", 1, true) then out[#out + 1] = line end end
	return out
end
local function Back(label, state, ns)
	local left = false
	for _, l in ipairs(state.edit.layouts) do if l.layoutName == "Cinematic probe" then left = true end end
	Check(label .. ": the scratch layout gone", not left)
	Check(label .. ": back on yours", state.edit.activeLayout == 3 and #state.edit.layouts == 2, state.edit.activeLayout)
	Check(label .. ": your settings back", state.cvars.cooldownViewerEnabled == "1" and state.cvars.showSwingTimer == "0")
	Check(label .. ": your profile's layout back", ns.db.editModeLayout == "Retail Inspired", ns.db.editModeLayout)
	Check(label .. ": your own to go back to, back", ns.chardb.layoutOwn == "Mine", ns.chardb.layoutOwn)
	Check(label .. ": the test's name off the lift", ns.db.layoutStackTest == nil, ns.db.layoutStackTest)
end

for _, locked in ipairs({ false, true }) do
	local label = locked and "the stack locked in fights" or "the stack free in fights"
	local state = Fresh()
	local asks, log = Session(state, "stackup stackfight", { locked = locked })
	Show(log)
	Check(label .. ": stackup asks for a cast, Edit Mode and a reload", table.concat(asks, ", ") == "cast, edit mode, reload",
		table.concat(asks, ", "))
	Check(label .. ": stackup all passes", #Failed(log) == 0, table.concat(Failed(log), " || "))
	local ns
	asks, log, ns = Session(state, nil, { locked = locked })
	Show(log)
	Check(label .. ": stackfight picked up, asks for one fight", table.concat(asks, ", ") == "fight", table.concat(asks, ", "))
	Check(label .. ": ran to its end", Has(log, "DONE") ~= nil, #(log or {}) .. " lines")
	if locked then
		Check(label .. ": ... the only fails, the stack down in the fight", #Failed(log) >= 1
			and Failed(log)[1]:find("placed again by the game in the fight", 1, true) ~= nil, table.concat(Failed(log), " || "))
		Check(label .. ": ... and up after it", Has(log, "PASS stackfight: after the fight") ~= nil)
	else
		Check(label .. ": stackfight all passes", #Failed(log) == 0, table.concat(Failed(log), " || "))
	end
	Back(label, state, ns)
end
-- A shaman's totem bar, beside the stack and under nothing in it: no lift for it (run qcd00 had 42 more).
do
	local state = Fresh()
	local _, log = Session(state, "stackup stackfight", { totems = true })
	Show(log)
	Check("totem bar: stackup all passes", #Failed(log) == 0, table.concat(Failed(log), " || "))
	Check("totem bar: the stack 144 up", Has(log, "our layout on: the stack's bottom 144.0 up, 10 over the highest bar under it 144.0") ~= nil)
	Check("totem bar: logged to its last button, 723", Has(log, "MultiCastActionBarFrame 538-723 across") ~= nil)
	_, log = Session(state, nil, { totems = true })
	Show(log)
	Check("totem bar: stackfight all passes, to its end", #Failed(log) == 0 and Has(log, "DONE") ~= nil, table.concat(Failed(log), " || "))
end
local state = Fresh()
local _, log, ns = Session(state, "stackup stackfight", { stopAt = "cast" })
Show(log)
Back("stopped at the cast", state, ns)
state = Fresh()
_, log = Session(state, "stackup", { broken = true })
Check("the lift broken: the step says so", Has(log, "FAIL stackup: our layout on") ~= nil, (Failed(log)[1]))
-- An old copy, and ours known without its mark: hands off.
do
	state = Fresh()
	local asks
	asks, log, ns = Session(state, "oldcopy", { full = true })
	Show(log)
	Check("oldcopy: asks for nothing", #asks == 0, table.concat(asks, ", "))
	Check("oldcopy: all passes, to its end", #Failed(log) == 0 and Has(log, "DONE") ~= nil and not Has(log, "SKIP"),
		table.concat(Failed(log), " || "))
	Check("oldcopy: the stack down on it, up again after", Has(log, "PASS oldcopy: an old copy: the stack at the game's own height") ~= nil
		and Has(log, "PASS oldcopy: and back to it as it's made now") ~= nil)
	Check("oldcopy: 12 frames moved, still ours", Has(log, "PASS oldcopy: ours with 12 frames moved") ~= nil)
	Check("oldcopy: the mark back", ns.db.cinematicLayoutV1 == true, ns.db.cinematicLayoutV1)
	Back("oldcopy", state, ns)
end
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
