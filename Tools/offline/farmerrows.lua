-- Blackthornes Farmer's rows, folded buttons, counts and lights (offline, Lua
-- 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/farmerrows.lua [log] < /dev/null
-- Farmer is a stand-in (its names and what its calls do, nothing of its code).
--   rows      eight, a frame each (the arrow's with its steps), what they follow,
--             and a window added by hand before keeps its settings
--   folded    a folded window's button is faded at once, by its window's row
--   counts    as far as the name or the bar shows; a count come up late; let go
--   lights    who plays by the Addon Conflicts pick, and Farmer's switched on
--             afresh as its are picked again
--   rehearsal /cine debug farmersupport's new steps on the stand-in, then its put
--             back with Farmer loaded and gone
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local ADDON = "Blackthornes_Farmer"
local PRE = "BlackthornesFarmer"
local GAME = { SoftTargetInteract = "1", SoftTargetNameplateInteract = "0", SoftTargetInteractRange = "10",
	SoftTargetInteractArc = "0", SoftTargetIconGameObject = "0", SoftTargetIconInteract = "0" }
local THEIRS = { SoftTargetInteract = "3", SoftTargetNameplateInteract = "1", SoftTargetInteractRange = "15",
	SoftTargetInteractArc = "2", SoftTargetIconGameObject = "1", SoftTargetIconInteract = "1" }

local function World()
	local w = { now = 100, timers = {}, plates = {}, loaded = true, cine = false, cvars = {}, asked = 0 }
	for name, value in pairs(GAME) do w.cvars[name] = value end
	local bf = {}
	w.bf = bf
	-- (A post-hook that runs, on Farmer's tables only.)
	local function Hook(target, name, post)
		if type(target) ~= "table" or not rawget(target, "farmers") then return end
		local before = target[name]
		target[name] = function(...)
			local a, b = before(...)
			post(...)
			return a, b
		end
	end
	w.ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(wow)
		wow.Methods.GetAlpha = function(self) return rawget(self, "a") or 1 end
		wow.Methods.GetEffectiveAlpha = wow.Methods.GetAlpha
		wow.Methods.SetAlpha = function(self, a) rawset(self, "a", a) end
		wow.Methods.IsShown = function(self) return not rawget(self, "hid") end
		wow.Methods.IsVisible = wow.Methods.IsShown
		wow.Methods.Show = function(self) rawset(self, "hid", nil) end
		wow.Methods.Hide = function(self) rawset(self, "hid", true) end
		wow.Methods.IsMouseOver = function() return false end
		hooksecurefunc = Hook
		GetTime = function() return w.now end
		C_Timer.After = function(delay, fn) w.timers[#w.timers + 1] = { at = w.now + (delay or 0), fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local ticker = {}
			function ticker:Cancel() self.off = true end
			function ticker:IsCancelled() return self.off == true end
			local function Tick()
				if ticker.off then return end
				fn(ticker)
				C_Timer.After(every, Tick)
			end
			C_Timer.After(every, Tick)
			return ticker
		end
		InCombatLockdown = function() return false end
		UnitAffectingCombat = function() return false end
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == ADDON and w.loaded end)
		-- Farmer.
		local db = { nodeSparkle = true, lootBeacon = true, arrowFollow = { me = "Peacebloom" }, windowSpots = {} }
		w.db = db
		rawset(_G, "BlackthornesFarmerDB", db)
		rawset(_G, PRE, bf)
		rawset(SlashCmdList, "BLACKTHORNESFARMER", function() end)
		local function Window(module, name, wanted, extra)
			local made = extra or {}
			made.frame = CreateFrame("Frame", PRE .. name, UIParent)
			rawset(_G, PRE .. name, made.frame)
			made.frame:Hide()
			made.Refresh = function(self) self.frame[wanted() and "Show" or "Hide"](self.frame) end
			made.Update, made.Draw = made.Update or made.Refresh, made.Refresh
			bf[module] = made
			return made
		end
		-- (A 3D face in the small Grind to 60 window, and one in a window without a row.)
		bf.MobFaces = { farmers = true, Model = function(_, face)
			face.s.model = face.s.model or CreateFrame("PlayerModel", nil, face)
			rawset(face.s.model, "farmers", true)
			return face.s.model
		end }
		function w.Face(window)
			local face = CreateFrame("Frame", nil, CreateFrame("Frame", nil, window))
			face.s = {}
			return bf.MobFaces:Model(face), face
		end
		local goals = {}
		Window("TrackerUI", "Tracker", function() return not db.trackerHidden end)
		Window("GoalsUI", "Goals", function() return #goals > 0 and not db.goalsHidden end)
		Window("LevelUpMini", "LevelUpMini", function() return db.levelUpMini == true end)
		Window("RouteWindow", "RouteWindow", function() return bf.GatherRoute.run ~= nil end)
		Window("ArrowUI", "Arrow", function() return db.arrowShown == true and bf.Arrow.grind ~= nil end)
		Window("TravelCard", "TravelCard", function() return false end, {
			Build = function(self) return self.frame end, Update = function(self) self:Hide() end, Hide = function(self) self.frame:Hide() end })
		Window("XPBarUI", "XPBar", function() return db.xpBar == true end, {
			SetOn = function(self, on) db.xpBar = on self:Refresh() end,
			SetHideGame = function(_, on) db.xpBarHideGame = on end, ApplyGameBar = function() end })
		Window("FarmHUD", "HUD", function() return db.farmHud == true end, {
			SetOn = function(self, on) db.farmHud = on or nil self:Refresh() end })
		Window("LootFeed", "LootFeed", function() return bf.LootFeed.moving end, {
			SetMoving = function(self, on) self.moving = on db.lootFeedX = 5 self:Refresh() end,
			-- (Full again with each new line; our hook on its alpha, run by the game, is taken as given here.)
			Layout = function(self) self.frame:SetAlpha(w.cine and 0 or 1) end })
		bf.Goals = { List = function() return goals end, Set = function(_, item) goals[1] = item end,
			Remove = function() goals[1] = nil bf.GoalsUI:Refresh() end }
		bf.LevelUp = { SetMini = function(_, on) db.levelUpMini = on or nil end }
		bf.GatherRoute = { Here = function() return 1, 0.5, 0.5 end, ZoneOf = function() return "Elwynn Forest" end,
			Camp = function(zone, spot) return { zone = zone, spot = spot } end, Changed = function() end,
			Stop = function(self) self.run = nil bf.RouteWindow:Refresh() end }
		bf.Arrow = { IsOn = function() return db.arrowShown == true end,
			Grind = function(self, camp) self.grind = camp db.arrowShown = true bf.ArrowUI:Refresh() end,
			StopGrind = function(self) self.grind = nil bf.ArrowUI:Refresh() end,
			SetOn = function(_, on, arrived)
				db.arrowShown = on
				if not on then db.arrowFollow = {} if not arrived then db.arrowTurnedOff = true end end
				bf.ArrowUI:Refresh()
			end }
		bf.FoldWindow = { farmers = true, rounds = {}, folded = {}, IsFolded = function(self, frame) return self.folded[frame] == true end,
			Fold = function(self, frame)
				local key = ADDON .. ":" .. (frame == bf.TrackerUI.frame and "KillsAndLoot" or "Goals")
				self.rounds[key] = self.rounds[key] or { button = CreateFrame("Button", nil, UIParent) }
				self.rounds[key].button:Show()
				self.folded[frame] = true
				db.foldedWindows = { [key] = true }
			end,
			Unfold = function(self, frame)
				self.folded[frame] = nil
				for _, round in pairs(self.rounds) do round.button:Hide() end
			end }
		local kills, quests = {}, {}
		local function Show(list) return function(_, plate, text)
			list[plate] = list[plate] or { frame = CreateFrame("Frame", nil, UIParent) }
			list[plate].shown = text
			list[plate].frame:Show()
		end end
		function w.Forget(plate) kills[plate], quests[plate] = nil, nil end
		bf.KillPlates = { farmers = true, Show = Show(kills), LabelOf = function(_, plate) return kills[plate] end, UpdateAll = function() end }
		bf.QuestMobs = { farmers = true, Show = Show(quests), LabelFor = function(_, plate)
			return quests[plate] and quests[plate].frame:IsShown() and quests[plate] or nil end }
		-- (Its settings: one found lower than it set it, taken for the player's own.)
		local lights
		lights = { Active = function() return db.nodeSparkle ~= false or db.lootBeacon == true end,
			IsEnabled = function() return db.nodeSparkle ~= false end, LootOn = function() return db.lootBeacon == true end,
			SafeRefresh = function() end,
			SetLoot = function() db.nodeSparkleCVarsLeft = nil lights:ApplySettings() end,
			SetEnabled = function(_, on) db.nodeSparkle = on db.nodeSparkleCVarsLeft = nil lights:ApplySettings() end,
			SettingsLoaded = function() w.asked = w.asked + 1 lights:ApplySettings(true) end,
			ApplySettings = function(_, fromGame)
				db.nodeSparkleCVars = db.nodeSparkleCVars or {}
				for name, value in pairs(THEIRS) do
					local left = db.nodeSparkleCVarsLeft
					if not (left and left[name]) and tonumber(w.cvars[name]) < tonumber(value) then
						if db.nodeSparkleCVars[name] and not fromGame then
							db.nodeSparkleCVarsLeft = left or {}
							db.nodeSparkleCVarsLeft[name], db.nodeSparkleCVars[name] = true, nil
						else
							db.nodeSparkleCVars[name] = db.nodeSparkleCVars[name] or w.cvars[name]
							w.cvars[name] = value
						end
					end
				end
			end }
		bf.NodeSparkle = lights
	end)
	local ns = w.ns
	local GetReal, SetReal = GetCVar, SetCVar
	GetCVar = function(name) return w.cvars[name] or GetReal(name) end
	SetCVar = function(name, value)
		if w.cvars[name] then w.cvars[name] = tostring(value) return true end
		return SetReal(name, value)
	end
	w.db.nodeSparkleCVars = nil
	for name, value in pairs(GAME) do w.cvars[name] = value end
	bf.NodeSparkle:ApplySettings()
	ns.Reachable = function(frame) return frame ~= nil end
	C_NamePlate.GetNamePlates = function() return w.plates end
	UnitCanAttack = function() return true end
	UnitIsDead = function() return false end
	UnitExists = function(unit) return unit ~= "target" end
	UnitIsUnit = function(a, b) return a == b end
	function w.Plate(unit)
		local plate = CreateFrame("Frame", nil, UIParent)
		local frame = CreateFrame("Button", nil, plate)
		frame.unit, plate.namePlateUnitToken = unit, unit
		for _, key in ipairs({ "CastBarsContainer", "PlayerLevelDiffFrame", "LevelFrame", "RaidTargetFrame", "ClassificationFrame",
			"WidgetContainer" }) do frame[key] = false end
		frame.HealthBarsContainer = CreateFrame("Frame", nil, frame)
		plate.UnitFrame = frame
		w.plates[#w.plates + 1] = plate
		return plate
	end
	function w.Run(seconds, till, each)
		for _ = 1, seconds / 0.05 do
			w.now = w.now + 0.05
			local due = {}
			for i = #w.timers, 1, -1 do if w.timers[i].at <= w.now then due[#due + 1] = table.remove(w.timers, i) end end
			table.sort(due, function(a, b) return a.at < b.at end)
			for _, timer in ipairs(due) do pcall(timer.fn) end
			if each then each() end
			if till and till() then return true end
		end
	end
	return w
end

local w = World()
local ns, bf, farmer = w.ns, w.bf, w.ns.farmerPlates

-- 1. Rows ---------------------------------------------------------------------
local ROWS = { bfKills = { "Tracker" }, bfGoals = { "Goals", "quests" }, bfGrind = { "LevelUpMini", "quests" },
	bfRoute = { "RouteWindow", "quests" }, bfArrow = { "Arrow" }, bfXP = { "XPBar", "xp" }, bfLoot = { "LootFeed" }, bfHUD = { "HUD" } }
local count = 0
for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.addon == ADDON then
		count = count + 1
		local want = ROWS[known.key]
		Check(known.key .. ": its frame, what it follows, its hand-added name", want and known.names[1] == PRE .. want[1]
			and #known.names == (known.key == "bfArrow" and 2 or 1) and known.follows == want[2] and known.from == known.names[1]
			and ns.ROW_FALLBACK["addon:" .. known.key] == want[2], known.names[1])
	end
end
Check("eight rows", count == 8, count)
ns.db.handleAddonFrames = true
for key in pairs(ROWS) do ns.db.addonFrames[key] = true end
ns.BuildManagedList()
for _, want in pairs(ROWS) do Check(want[1] .. " is taken to fade", ns.IsFaded(_G[PRE .. want[1]])) end
do -- a window added by hand before its row came, Always in CineMode off and a tick of its own
	local db = ns.db
	db.extraFrames[PRE .. "LootFeed"], db.addonsSeen, db.addonFrames.bfLoot = true, {}, nil
	db.combatShow["extra:" .. PRE .. "LootFeed"] = true
	local installed = ns.AddOnInstalled
	ns.AddOnInstalled = function() return true end
	ns.RowsFromHolders()
	ns.AddOnInstalled = installed
	Check("a window added by hand: still faded, its In combat kept", db.addonFrames.bfLoot == true and db.combatShow["addon:bfLoot"] == true)
	db.extraFrames[PRE .. "LootFeed"] = nil
end

-- 2. Folded -------------------------------------------------------------------
bf.FoldWindow:Fold(bf.TrackerUI.frame)
local button = bf.FoldWindow.rounds[ADDON .. ":KillsAndLoot"].button
local group
for _, entry in ipairs(ns.managed) do if entry.frame == button then group = entry.group end end
Check("a folded window's button: faded at once, by its row", group == "addon:bfKills", group)
bf.FoldWindow:Unfold(bf.TrackerUI.frame)
ns.db.addonFrames.bfGoals = false
bf.FoldWindow:Fold(bf.GoalsUI.frame)
Check("its row on Always: the button left alone", not ns.IsFaded(bf.FoldWindow.rounds[ADDON .. ":Goals"].button))
bf.FoldWindow:Unfold(bf.GoalsUI.frame)

-- 2b. The 3D face -------------------------------------------------------------
do
	local mini = bf.LevelUpMini.frame
	rawset(mini, "farmers", true)
	mini:SetAlpha(0)
	local model, face = w.Face(mini)
	Check("a face made in the faded window: hidden with it", ns.ModelFollowed(model) and model:GetAlpha() == 0, model:GetAlpha())
	mini:SetAlpha(0.5)
	Check("halfway", model:GetAlpha() == 0.5, model:GetAlpha())
	mini:SetAlpha(1)
	bf.MobFaces:Model(face) -- (asked for again at each fill)
	Check("back up with it", model:GetAlpha() == 1, model:GetAlpha())
	Check("a face in a window you open: left alone", not ns.ModelFollowed((w.Face(CreateFrame("Frame", nil, UIParent)))))
end

-- 3. Counts -------------------------------------------------------------------
local plate = w.Plate("nameplate1")
bf.KillPlates:Show(plate, "3/20")
bf.QuestMobs:Show(plate, "1/8")
local kill, quest = bf.KillPlates:LabelOf(plate).frame, bf.QuestMobs:LabelFor(plate).frame
local function Counts(name, want)
	Check("counts, " .. name, math.abs(kill:GetAlpha() - want) < 0.001 and math.abs(quest:GetAlpha() - want) < 0.001,
		("%.2f and %.2f, want %.2f"):format(kill:GetAlpha(), quest:GetAlpha(), want))
end
Check("the plates' fades reach them", ns.plateFaded == farmer.PlateFaded)
ns.plateFaded(plate, 0, 1, 0) Counts("the plate faded out", 0)
ns.plateFaded(plate, 0.5, 1, 0) Counts("halfway", 0.5)
ns.plateFaded(plate, 1, 0, 1) Counts("up for its name alone", 1)
ns.plateFaded(plate, 1, 0, 0) Counts("up for a mark alone", 0)
ns.plateFaded(plate, 1, 0, 1)
local sight = ns.PlateSightOf
ns.PlateSightOf = function() return 0.25 end
farmer.Look() Counts("its name out of sight", 0.25)
ns.PlateSightOf = sight
ns.plateFaded(plate, 0, 1, 0)
w.Forget(plate) -- (its counts made afresh)
bf.KillPlates:Show(plate, "4/20") bf.QuestMobs:Show(plate, "2/8")
kill, quest = bf.KillPlates:LabelOf(plate).frame, bf.QuestMobs:LabelFor(plate).frame
Counts("come up on a plate already faded", 0)
ns.plateFaded(plate, nil) Counts("the plate let go of", 1)
do -- through the real fade: the Style page's Opacity
	local opacity = ns.PlateStyleOpacity
	ns.PlateStyleOpacity = function() return 0.4 end
	ns.RefreshPlate(plate, "nameplate1") Counts("the real fade at 0.4", 0.4)
	ns.PlateStyleOpacity = opacity
	ns.RefreshPlate(plate, "nameplate1") Counts("the real fade let go", 1)
end
Check("our own plate clicks stay on with Farmer", ns.addonPlateAlpha == nil)

-- 4. Lights -------------------------------------------------------------------
ns.db.questVision, ns.db.hideObjectIcons, ns.db.questObjectGlow = true, true, true
local row
for _, each in ipairs(ns.CONFLICTS) do if each.addon == "Blackthornes Farmer" then row = each end end
Check("one Addon Conflicts row", row and row.key == "questObjectGlow")
Check("not picked: Farmer's play", not ns.QuestVisionSetting("questObjectGlow") and not ns.QuestVisionSetting("hideObjectIcons"))
ns.SetConflictPick(row, "ours")
Check("Cinematic's picked: ours play", ns.QuestVisionSetting("questObjectGlow") and ns.QuestVisionSetting("hideObjectIcons"))
w.cvars.SoftTargetIconGameObject = "0" -- (as Hide object icons holds it)
bf.NodeSparkle:ApplySettings()
Check("meanwhile Farmer takes the 0 for the player's", w.db.nodeSparkleCVarsLeft and w.db.nodeSparkleCVarsLeft.SoftTargetIconGameObject)
local asked = w.asked
ns.SetConflictPick(row, "theirs")
w.Run(1.5)
Check("Farmer's picked again: its lights on afresh, the 0 forgotten", w.asked == asked + 1 and w.db.nodeSparkleCVarsLeft == nil
	and w.cvars.SoftTargetIconGameObject == "1", w.cvars.SoftTargetIconGameObject)
ns.SetConflictPick(row, "ours")
w.cvars.SoftTargetIconGameObject = "0"
ns.SetConflictPick(row, "theirs")
w.Run(1.5)
Check("the same with the 0 not seen by Farmer meanwhile: your own value still the one kept", w.db.nodeSparkleCVarsLeft == nil
	and w.cvars.SoftTargetIconGameObject == "1" and w.db.nodeSparkleCVars.SoftTargetIconGameObject == "0")
do -- picked in a fight, then changed back before it ends
	local fighting = true
	InCombatLockdown = function() return fighting end
	asked = w.asked
	ns.SetConflictPick(row, "ours")
	ns.SetConflictPick(row, "theirs")
	w.Run(5)
	Check("picked in a fight: nothing asked of Farmer in it", w.asked == asked)
	fighting = false
	w.Run(3)
	Check("...asked once after it", w.asked == asked + 1, w.asked - asked)
	ns.SetConflictPick(row, "theirs")
	ns.SetConflictPick(row, "ours")
	w.Run(3)
	Check("changed back to ours at once: Farmer's not asked", w.asked == asked + 1, w.asked - asked)
end
w.db.nodeSparkle, w.db.lootBeacon = false, false
Check("Farmer's lights off: ours play whatever's picked", ns.QuestVisionSetting("questObjectGlow"))

-- 5. The game test, rehearsed --------------------------------------------------
do
	local w = World()
	local ns, bf, db = w.ns, w.bf, w.db
	ns.db.conflictPicks = {}
	ns.db.plateAlwaysNearbyEnemies = true -- (as the user's: keeps every enemy's plate up, run q5346)
	ns.db.outsideCineQuest = false -- (as the user's: Quest Vision off outside CineMode, run qe48b)
	rawset(bf.LevelUpMini.frame, "farmers", true)
	w.Face(bf.LevelUpMini.frame)
	-- (lootBeacon true, as run qd876 left it: put back off, once.)
	db.arrowTurnedOff = nil
	local rowsBefore = ns.db.addonFrames
	local function Text(value)
		if type(value) ~= "table" then return tostring(value) end
		local list = {}
		for key, each in pairs(value) do list[#list + 1] = tostring(key) .. "=" .. Text(each) end
		table.sort(list)
		return "{" .. table.concat(list, ",") .. "}"
	end
	local function All()
		local list = {}
		for key, value in pairs(db) do if not key:find("^nodeSparkleCVars") then list[#list + 1] = key .. "=" .. Text(value) end end
		table.sort(list)
		return table.concat(list, " ")
	end
	local before, rowsWere = All():gsub("lootBeacon=true", "lootBeacon=false"), Text(rowsBefore)
	ns.IsCineModeOn = function() return w.cine end
	Cinematic_ToggleCineMode = function() w.cine = not w.cine ns.lastCinematic = w.cine end
	ns.lastCinematic = false
	Screenshot = function() end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function() end
	for i = 1, 3 do w.Plate("nameplate" .. i) end
	ns.PlateNameLevel = function() return ns.db.nameAlwaysAllNames ~= false and (w.cine and not ns.db.nameAlwaysHostileNPCs and 0 or 1) or 0 end
	ns.PlateBodyLevel = function() return w.cine and not ns.db.plateAlwaysNearbyEnemies and 0 or 1 end
	local cardUpdate = bf.TravelCard.Update
	local function Pass() -- (the fades, as the game's passes would leave them)
		for _, entry in ipairs(ns.managed) do
			if entry.group:find("^addon:bf") then entry.frame:SetAlpha(w.cine and 0 or 1) end
		end
		for _, each in ipairs(w.plates) do ns.plateFaded(each, math.max(ns.PlateNameLevel(), ns.PlateBodyLevel()), ns.PlateBodyLevel(), ns.PlateNameLevel()) end
		if bf.ArrowUI.frame:IsShown() then bf.TravelCard:Update({}) end -- (the arrow drawn: a near place has no steps)
		if ns.QuestVisionSetting("hideObjectIcons") then w.cvars.SoftTargetIconGameObject = "0" end
	end
	local remove = ns.RemoveGroupFrames
	ns.RemoveGroupFrames = function(name)
		for _, entry in ipairs(ns.managed) do if entry.group == name then entry.frame:SetAlpha(1) end end
		return remove(name)
	end
	ns.HandleSlash("debug farmersupport rows folded counts lights back face")
	local log
	w.Run(400, function()
		log = CinematicDB.farmerSupportTestLog
		return log and tostring(log[#log]):find("DONE", 1, true)
	end, Pass)
	local bad, passed, done = 0, 0, false
	for _, line in ipairs(log or {}) do
		if line:find("DONE: ", 1, true) then done = true end
		if line:find("verdict FAIL", 1, true) then bad = bad + 1 end
		if line:find("verdict PASS", 1, true) then passed = passed + 1 end
	end
	Check("rehearsal: finished, no FAIL", done and bad == 0 and passed >= 20, passed .. " passed, " .. bad .. " failed")
	if arg and arg[1] == "log" or not done or bad > 0 then for _, line in ipairs(log or {}) do print("   | " .. line) end end
	Check("rehearsal: Farmer's settings as before (its beacons off again)", All() == before, All() .. "  WAS  " .. before)
	Check("rehearsal: the arrow's steps let go", bf.TravelCard.Update == cardUpdate and not bf.TravelCard.frame:IsShown())
	Check("rehearsal: the rows as before", Text(ns.db.addonFrames) == rowsWere)
	-- The put back's words, with Farmer gone and nothing back before that.
	local recipe = ns.TestKit.AddonReadyRecipe(ADDON)
	rawset(_G, "BlackthornesFarmerDB", nil)
	rawset(_G, PRE, nil)
	local said = recipe.putBack({ farmerKept = {} })
	Check("Farmer gone, nothing back yet: it says so", said:find("NOT put back", 1, true) ~= nil, said)
	Check("Farmer gone, all back before: it says so", recipe.putBack({ farmerKept = {}, farmerIsBack = true }):find("before the reload", 1, true) ~= nil)
	-- Your game settings, kept before Farmer loaded, back once it's gone.
	w.loaded = false
	ns.AddonUp = function() return false end
	CinematicDB.farmerSupportTestUndo = { extra = { lightCVars = GAME } }
	for name, value in pairs(THEIRS) do w.cvars[name] = value end
	local text = ns.TestKit.PutBack("farmersupport")
	local same = true
	for name, value in pairs(GAME) do same = same and w.cvars[name] == value end
	Check("your interact settings back after the last reload", same, text)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
