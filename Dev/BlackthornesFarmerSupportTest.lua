-- Blackthornes Farmer's ready recipe (Tools/addon-kit/addons/Blackthornes_Farmer.md)
-- and /cine debug farmersupport (dev copy only; ledger
-- Tools/tests/blackthornes-farmer.md): a mob left with its name and no health
-- bar, as both addons hide the same nameplate parts (Support/BlackthornesFarmer.lua).
--   solo    Farmer alone with Cinematic (a Reload click)
--   body    the fix OFF, CineMode on with enemies' names alone: kill one mob near
--           others and stay by its body (your one action)
--   clash   the fix OFF: CineMode off while Farmer hides the body's bar, then the
--           interact key off so Farmer puts its alpha back: 0, and nobody holds it
--   stuck   living mobs' bars left as the clash leaves them: still gone with the
--           fix OFF, back with it ON
--   left    the fix ON: the body's bar stays Farmer's to hide, no living mob without
--   rows    its windows up by the test: CineMode hides each, each stays hidden as
--           Farmer draws it again, Always brings it back
--   face    the 3D face in the Grind to 60 window fades with it
--   folded  Kills & Loot and Goals folded: their buttons go with their rows
--   counts  its counts by the names: as far as the name or the bar shows
--   lights  its lights or Quest Vision's icons, by the Addon Conflicts pick
--   back    Farmer's settings back as they were, while it's still loaded
--   list    your addon list back (a Reload click), then your game settings
-- Into CinematicDB.farmerSupportTestLog.
local _, ns = ...
local Steps = ns.TestSteps
local ADDON = "Blackthornes_Farmer"
local SOFT = "softinteract"
local CVAR = "SoftTargetInteract"
local PARTS = { "HealthBarsContainer", "PlayerLevelDiffFrame" }

local function DB()
	local db = rawget(_G, "BlackthornesFarmerDB")
	return type(db) == "table" and db or nil
end
local function Farm(words)
	local slash = SlashCmdList and SlashCmdList.BLACKTHORNESFARMER
	if slash then slash(words) end
end

local function Part(name)
	local theirs = rawget(_G, "BlackthornesFarmer")
	return type(theirs) == "table" and theirs[name] or nil
end

-- Its windows with a row, and the row.
local WINDOWS = {
	{ "bfKills", "BlackthornesFarmerTracker" }, { "bfGoals", "BlackthornesFarmerGoals" },
	{ "bfGrind", "BlackthornesFarmerLevelUpMini" }, { "bfRoute", "BlackthornesFarmerRouteWindow" },
	{ "bfArrow", "BlackthornesFarmerArrow" }, { "bfArrow", "BlackthornesFarmerTravelCard" },
	{ "bfXP", "BlackthornesFarmerXPBar" }, { "bfLoot", "BlackthornesFarmerLootFeed" }, { "bfHUD", "BlackthornesFarmerHUD" },
}
-- What setting it up changes of its saved settings.
local SAVED = { "trackerHidden", "goalsHidden", "levelUpTab", "levelUpMini", "routeWindow", "xpBar", "xpBarHideGame",
	"farmHud", "arrowShown", "arrowTurnedOff", "arrowFollow", "lootFeedX", "lootFeedY", "foldedWindows", "windowSpots",
	"nodeSparkle", "lootBeacon", "killPlates" }
local GOAL = "Copper Ore"

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, each in pairs(value) do copy[key] = Copy(each) end
	return copy
end
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, each in pairs(a) do if not Same(each, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end
local function Up(name)
	local frame = rawget(_G, name)
	return frame and frame:IsVisible() and frame or nil
end

-- The arrow's steps show for a place far off only, and go again each time the arrow
-- draws (run qcc4d waited on them for good): held up for the test.
local heldCard
local function HoldCard(on)
	local card = Part("TravelCard")
	if not card or (heldCard ~= nil) == on then return end
	if on then
		heldCard = { Update = rawget(card, "Update"), Hide = rawget(card, "Hide") }
		card.Update = function(self) self:Build():Show() if self.Hang then self:Hang() end end
		card.Hide = function() end
		card:Update()
	else
		card.Update, card.Hide, heldCard = heldCard.Update, heldCard.Hide, nil
		card:Hide()
	end
end
local setUp -- (its windows asked up once: one that didn't come is a FAIL, not a wait for you)

-- Its settings back, and what the test put up taken down. Only while it's
-- loaded: the names that didn't come back, or nil when it isn't.
local function FarmerBack(kept)
	local db = DB()
	if not db or type(kept) ~= "table" then return nil end
	local route, arrow, feed, goals = Part("GatherRoute"), Part("Arrow"), Part("LootFeed"), Part("Goals")
	local fold = Part("FoldWindow")
	for _, window in ipairs(WINDOWS) do
		local frame = rawget(_G, window[2])
		if fold and frame and fold:IsFolded(frame) then fold:Unfold(frame) end
	end
	if route and route.run then route:Stop() route.page = nil route:Changed() end
	if arrow and arrow.grind then arrow:StopGrind() end
	if arrow and arrow.IsOn() and kept.arrowShown ~= true then arrow:SetOn(false, true) end
	if feed and feed.moving then feed:SetMoving(false) end
	if goals and kept.goalAdded then goals:Remove(GOAL) end
	HoldCard(false)
	setUp = nil
	for _, key in ipairs(SAVED) do db[key] = Copy(kept[key]) end
	for _, each in ipairs({ "TrackerUI", "GoalsUI", "LevelUpMini", "XPBarUI", "ArrowUI", "RouteWindow" }) do
		local window = Part(each)
		if window and window.Refresh then window:Refresh(true) end
	end
	local hud, bar, lights = Part("FarmHUD"), Part("XPBarUI"), Part("NodeSparkle")
	if hud then hud:Update() end
	if bar then bar:ApplyGameBar() end
	if lights then lights:SafeRefresh() end
	local left = {}
	for _, key in ipairs(SAVED) do if not Same(db[key], kept[key]) then left[#left + 1] = key end end
	return left
end

-- Its settings as they are now, kept before any step changes one (the first time
-- is the one that counts: r:Keep).
local function KeepFarmer(r)
	local db, goals = DB(), Part("Goals")
	if not db then return end
	local kept = { goalAdded = goals ~= nil and #goals:List() == 0 }
	for _, key in ipairs(SAVED) do kept[key] = Copy(db[key]) end
	-- (Run qd876 left the beacons on: they were off before it.)
	if not CinematicDB.farmerSupportCVarsBack and kept.lootBeacon == true then kept.lootBeacon = false end
	r:Keep("farmerKept", kept)
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its windows up: Kills & Loot, Goals with a goal, Grind to 60, a route, the arrow, XP bar, loot feed and Farm HUD",
	ready = function()
		local db = DB()
		if not db then return false, "its settings aren't loaded yet" end
		if db.nodeSparkle == false then return false, "its sparkles are off" end
		for _, window in ipairs(WINDOWS) do
			if not setUp and not Up(window[2]) then return false, window[2] .. " isn't up" end
		end
		return true
	end,
	make = function(r)
		local db = DB()
		if not db or not Part("GatherRoute") then return end
		local goals, route, arrow = Part("Goals"), Part("GatherRoute"), Part("Arrow")
		KeepFarmer(r)
		if db.nodeSparkle == false then Farm("sparkle on") end
		db.trackerHidden, db.goalsHidden, db.levelUpTab, db.routeWindow = false, false, nil, nil
		Part("TrackerUI"):Refresh(true)
		if #goals:List() == 0 then goals:Set(GOAL, 9999) end
		Part("GoalsUI"):Refresh()
		Part("LevelUp"):SetMini(true)
		Part("LevelUpMini"):Refresh()
		Part("XPBarUI"):SetOn(true)
		Part("FarmHUD"):SetOn(true, true)
		Part("LootFeed"):SetMoving(true)
		-- (A route needs places you've gathered at: one with none is enough for its window.)
		route.page = "herb"
		route.run = { visited = {}, picked = {}, started = 0 }
		Part("RouteWindow"):Refresh()
		local map, x, y = route.Here()
		if map and x and y then
			local zone = route.ZoneOf(map)
			if zone then arrow:Grind(route.Camp(zone, { map = map, x = x > 0.5 and x - 0.2 or x + 0.2, y = y, node = "Peacebloom" })) end
		end
		r:Sleep(1.5)
		HoldCard(true)
		r:Sleep(0.5)
		setUp = true
		for _, window in ipairs(WINDOWS) do if not Up(window[2]) then r:Log(window[2] .. " didn't come up") end end
	end,
	putBack = function(extra)
		if type(extra) ~= "table" then return nil end
		if extra.farmerIsBack then return "Blackthornes Farmer's settings: back before the reload" end
		local left = FarmerBack(extra.farmerKept)
		if not left then return "Blackthornes Farmer's settings NOT put back: it isn't loaded" end
		return #left == 0 and "Blackthornes Farmer's settings" or ("Blackthornes Farmer NOT put back: " .. table.concat(left, ", "))
	end,
	guide = { "Nothing for you to do: the test couldn't set it up. Press Stop" },
})

local function Ready(r)
	if not ns.AddonUp(ADDON) then r:Skip("Blackthornes Farmer isn't loaded") return false end
	KeepFarmer(r)
	return r:AddonReady(ADDON)
end

local function Alpha(frame)
	return type(frame) == "table" and frame.GetAlpha and Steps.Num(frame:GetAlpha()) or nil
end
local function Held(frame) return frame ~= nil and ns.platePartsKept.held[frame] ~= nil end
local function Bar(unitFrame) return type(unitFrame) == "table" and unitFrame.HealthBarsContainer or nil end
local function Line(unitFrame)
	local bar = Bar(unitFrame)
	return ("bar %s, held by us %s, its own alpha as we read it %s"):format(Steps.Show(Alpha(bar)), tostring(Held(bar)),
		Steps.Show(bar and ns.platePartsKept.own[bar]))
end

-- The body's plate (the interact key's pick, dead), or nil.
local function BodyPlate()
	if not ns.Flag(UnitIsDead(SOFT)) then return nil end
	local plate = C_NamePlate.GetNamePlateForUnit(SOFT)
	return plate and ns.Reachable(plate) and plate.UnitFrame and plate or nil
end
-- Living enemies' plates now: { unit frames }.
local function Living()
	local list = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unitFrame = ns.Reachable(plate) and plate.UnitFrame
		local unit = unitFrame and unitFrame.unit
		if unit and Bar(unitFrame) and ns.Flag(UnitCanAttack("player", unit)) and not ns.Flag(UnitIsDead(unit)) then
			list[#list + 1] = unitFrame
		end
	end
	return list
end

-- Counts living enemies' bars gone with nobody of ours holding them.
local function Gone(list)
	local gone, seen = 0, 0
	for _, unitFrame in ipairs(list) do
		local unit = unitFrame.unit
		if unit and not ns.Flag(UnitIsDead(unit)) and not Held(Bar(unitFrame)) then
			seen = seen + 1
			if Alpha(Bar(unitFrame)) == 0 then gone = gone + 1 end
		end
	end
	return gone, seen
end

Steps.DefineNeed("farmerBody", {
	ask = "Kill any mob that has other mobs near it, then stay by its body, facing it and the others. Don't loot it. "
		.. "It goes on by itself.",
	read = function(_, info)
		info.fight = InCombatLockdown() and true or false
		info.body = BodyPlate() ~= nil
		info.living = #Living()
		return info.body and info.living > 0 and not info.fight
	end,
	line = function(info)
		return ("the body's plate %s, %d living enemies in view, %s"):format(info.body and "up" or "not up",
			info.living or 0, info.fight and "in a fight" or "out of a fight")
	end,
})

-- CineMode on, enemies' names kept and their bars hidden, as the player had it.
local function NamesAlone(r)
	for _, kind in ipairs({ "HostileNPCs", "NeutralNPCs" }) do
		r:Set("plateAlways" .. kind, false)
		r:Set("nameAlways" .. kind, true)
	end
	r:Set("styleOver_platePartHealth", "hide")
	r:Set("styleOver_platePartLevel", "hide")
	return Steps.Cine(r, true)
end
local function BarsBack(r)
	r:Set("styleOver_platePartHealth", "row")
	r:Set("styleOver_platePartLevel", "row")
	return Steps.Cine(r, false)
end
-- Your game settings its lights use, read before it loads (step solo) and put
-- back once it's gone: with it loaded they're its own to put back, at logout, and
-- a lower one written over it is taken as your choice.
local LIGHT_CVARS = { CVAR, "SoftTargetNameplateInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
	"SoftTargetIconGameObject", "SoftTargetIconInteract" }
local function KeepLightCVars(r)
	-- (Already loaded, a run started again: what Farmer found before it set each.)
	local db = ns.AddonUp(ADDON) and DB()
	local found = db and type(db.nodeSparkleCVars) == "table" and db.nodeSparkleCVars or {}
	local yours = {}
	for _, name in ipairs(LIGHT_CVARS) do yours[name] = found[name] or GetCVar(name) end
	-- (Run qd876 left it at Farmer's 3: it was 1 before.)
	if not CinematicDB.farmerSupportCVarsBack and yours[CVAR] == "3" then yours[CVAR] = "1" end
	r:Keep("lightCVars", yours)
end
local function LightCVarsBack(extra)
	local yours = type(extra) == "table" and extra.lightCVars
	if type(yours) ~= "table" then return "no game settings of yours kept" end
	if ns.AddonUp(ADDON) then return "your interact settings left to Farmer, still loaded" end
	if InCombatLockdown() then return "your interact settings NOT put back: in a fight" end
	local left = {}
	for name, value in pairs(yours) do
		if GetCVar(name) ~= value then SetCVar(name, value) end
		if GetCVar(name) ~= value then left[#left + 1] = name end
	end
	if #left == 0 then CinematicDB.farmerSupportCVarsBack = true end -- (once really back, not as the last step starts: qcc4d)
	return #left == 0 and "your interact settings" or ("NOT put back: " .. table.concat(left, ", "))
end

local function Entry(frame)
	for _, entry in ipairs(ns.managed) do if entry.frame == frame then return entry end end
end
local function RowsOn(on)
	for _, window in ipairs(WINDOWS) do ns.SetAddonFramesOn(window[1], on) end
end
-- Each window's reading, and the ones up / not up.
local function Look(r, label)
	local up, down, line = {}, {}, {}
	for _, window in ipairs(WINDOWS) do
		local frame = rawget(_G, window[2])
		local name = window[2]:gsub("BlackthornesFarmer", "")
		if not (frame and frame:IsVisible()) then
			line[#line + 1] = name .. " not on screen"
		else
			local alpha = Steps.Num(frame:GetEffectiveAlpha()) or -1
			line[#line + 1] = ("%s %.2f%s"):format(name, alpha, frame:IsMouseOver() and " (mouse on it)" or "")
			if alpha > 0.05 then up[#up + 1] = name end
			if alpha < 0.5 then down[#down + 1] = name end
		end
	end
	r:Log(label .. ": " .. table.concat(line, ", "))
	return up, down
end
local function Named(list, none) return #list == 0 and none or table.concat(list, ", ") end

local function AnyPlates()
	local list = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unitFrame = ns.Reachable(plate) and plate.UnitFrame
		local unit = unitFrame and unitFrame.unit
		if unit and not ns.Flag(UnitIsUnit(unit, "player")) then list[#list + 1] = { plate = plate, unit = unit } end
	end
	return list
end
Steps.DefineNeed("farmerPlates", {
	ask = "Stand where you can see two or more mobs, out of a fight, with nothing targeted (Escape). It goes on by itself.",
	read = function(_, info)
		info.fight, info.living = InCombatLockdown() and true or false, #Living()
		info.target = ns.Flag(UnitExists("target")) and true or false
		return info.living >= 2 and not info.fight and not info.target
	end,
	line = function(info)
		return ("%d living enemies in view, %s, %s"):format(info.living or 0, info.fight and "in a fight" or "out of a fight",
			info.target and "a target picked" or "no target")
	end,
})
-- A count of Farmer's put up on each plate in view, then each against what of the
-- plate shows: { off = how many are wrong, hidden, up, none = without a count }.
local function Counts(r, label)
	local kills = Part("KillPlates")
	local got = { off = 0, hidden = 0, up = 0, none = 0 }
	for _, each in ipairs(AnyPlates()) do
		kills:Show(each.plate, "12/20")
		local entry = kills:LabelOf(each.plate)
		local alpha = entry and entry.frame:IsShown() and Steps.Num(entry.frame:GetAlpha())
		if not alpha then
			got.none = got.none + 1
		else
			local name = ns.PlateNameLevel(each.unit, each.plate) * (ns.PlateSightOf and ns.PlateSightOf(each.plate) or 1)
			local want = ns.db.enabled and math.max(name, ns.PlateBodyLevel(each.unit, each.plate)) or 1
			if math.abs(alpha - want) > 0.1 then
				got.off = got.off + 1
				if got.off <= 4 then r:Log(("%s: a count at %.2f, its plate shows %.2f"):format(label, alpha, want)) end
			end
			if alpha > 0.05 and ns.db.nameAlwaysHostileNPCs == false and ns.IsCineModeOn() then
				r:Log(label .. ", up: " .. tostring(ns.DescribePlateNameKept(each.unit, each.plate)))
			end
			if alpha <= 0.05 then got.hidden = got.hidden + 1 elseif alpha >= 0.95 then got.up = got.up + 1 end
		end
	end
	r:Log(("%s: %d up, %d hidden, %d unlike their plate, %d without"):format(label, got.up, got.hidden, got.off, got.none))
	return got
end

ns.TestKit.Define({
	name = "farmersupport",
	key = "farmerSupportTest",
	title = "Blackthornes Farmer support",
	about = "its windows and counts fade in CineMode, and a living mob's health bar comes back",
	needs = "Outdoors, two or more mobs in view",
	gamepad = false,
	cvars = { CVAR, "SoftTargetNameplateInteract", "nameplateShowEnemies" },
	files = { "Support/BlackthornesFarmer.lua", "Plates/PlateParts.lua", "Dev/BlackthornesFarmerSupportTest.lua" },
	context = function()
		return ("Blackthornes Farmer loaded %s, bars put back so far %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(ns.farmerPlates.fixed))
	end,
	putBack = function(extra)
		ns.farmerPlates.off = false
		if extra.rowsWere then ns.db.addonFrames = extra.rowsWere ns.BuildManagedList() end
		if extra.picksWere then ns.db.conflictPicks = extra.picksWere end
		-- (Its windows already up: its ready recipe had nothing to set up, so puts nothing back.)
		if not extra.farmerIsBack and FarmerBack(extra.farmerKept) then ns.farmerPlates.off = false end
		return "the fix on, " .. LightCVarsBack(extra)
	end,
	steps = {
		{ key = "solo", title = "Blackthornes Farmer alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
			KeepLightCVars(r)
			if type(CinematicDB.soloAddons) == "table" then
				if CinematicDB.farmerSupportSolo then return r:Log("already alone with Cinematic") end
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("Blackthornes Farmer isn't installed on this client") end
			CinematicDB.farmerSupportSolo = true
			r:WaitFor("Reload, for Blackthornes Farmer alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "body", title = "a body, the fix off", proven = "Q1-Q3, run qd876", run = function(r)
			if not Ready(r) then return end
			if DB().lootBeacon ~= true then Farm("lootbeacon on") end -- (a body gets the interact plate only with these)
			ns.farmerPlates.off = true
			r:Set("questObjectGlow", false) -- (it holds the same interact settings)
			if not NamesAlone(r) then return end
			if not Steps.Need(r, "farmerBody") then return r:Skip("no body with other mobs in view") end
			r:Sleep(1)
			local plate = BodyPlate()
			r:Log("the body: " .. (plate and Line(plate.UnitFrame) or "its plate went"))
			r:Shot("CineMode, the fix off: a body and living mobs, names alone", { before = 0.3 })
		end },
		{ key = "clash", title = "both put the bar back, the fix off", handsOff = true, proven = "Q1-Q3, run qd876", run = function(r)
			if not Ready(r) then return end
			ns.farmerPlates.off = true
			local plate = BodyPlate()
			if not plate then return r:Skip("no body's plate up") end
			local unitFrame = plate.UnitFrame
			local bar = Bar(unitFrame)
			if not Held(bar) then
				r:Log("we don't hold the body's bar: " .. Line(unitFrame))
				if not NamesAlone(r) then return end
			end
			r:Log("both hiding it: " .. Line(unitFrame))
			if not BarsBack(r) then return end
			r:Log("we let go: " .. Line(unitFrame))
			local was = GetCVar(CVAR)
			SetCVar(CVAR, "0")
			r:Sleep(1.5)
			r:Log("Farmer let go: " .. Line(unitFrame) .. ", its unit now " .. Steps.Show(unitFrame.unit))
			local alpha, held = Alpha(bar), Held(bar)
			SetCVar(CVAR, was)
			r:Verdict(alpha == 0 and not held, "the clash, in game: the bar left at 0 with neither addon hiding it")
			r:Sleep(1)
		end },
		{ key = "stuck", title = "living mobs' bars, the fix off then on", handsOff = true, proven = "Q1-Q3, run qd876", run = function(r)
			if not Ready(r) or not BarsBack(r) then return end
			ns.farmerPlates.off = true
			local list = Living()
			if #list == 0 then return r:Fail("no living enemy in view: nothing proven") end
			for _, unitFrame in ipairs(list) do
				for _, key in ipairs(PARTS) do
					if unitFrame[key] and not Held(unitFrame[key]) then unitFrame[key]:SetAlpha(0) end
				end
			end
			r:Sleep(2.5)
			local gone, seen = Gone(list)
			r:Verdict(seen > 0 and gone == seen, ("the fix off: %d of %d living mobs still have no bar after 2.5 s"):format(gone, seen))
			r:Shot("the fix off: names with no bar, as in the player's picture", { before = 0.2 })
			local before = ns.farmerPlates.fixed
			ns.farmerPlates.off = false
			r:Sleep(1.2)
			gone, seen = Gone(list)
			r:Verdict(seen > 0 and gone == 0, ("the fix on: %d of %d living mobs have no bar (%d parts put back)"):format(gone,
				seen, ns.farmerPlates.fixed - before))
			r:Shot("the fix on: every living mob has its bar and level", { before = 0.2 })
		end },
		{ key = "left", title = "the body stays Farmer's, the fix on", handsOff = true, proven = "Q1-Q3, run qd876", run = function(r)
			if not Ready(r) then return end
			ns.farmerPlates.off = false
			local plate = BodyPlate()
			if not plate then
				r:Skip("the body's plate isn't up: whether its bar stays hidden isn't proven")
			else
				local shown, looks = 0, 0
				for _ = 1, 15 do
					local now = BodyPlate()
					if now then
						looks = looks + 1
						if (Alpha(Bar(now.UnitFrame)) or 0) > 0 then shown = shown + 1 end
					end
					r:Sleep(0.2)
				end
				r:Log("the body: " .. Line(plate.UnitFrame))
				r:Verdict(looks > 0 and shown == 0, ("the body's bar stays hidden: up in %d of %d looks"):format(shown, looks))
			end
			-- (The player's own way round: names alone, then the bars back.)
			if not NamesAlone(r) or not BarsBack(r) then return end
			r:Sleep(1)
			local gone, seen = Gone(Living())
			r:Verdict(seen > 0 and gone == 0, ("after CineMode on and off, %d of %d living mobs have no bar"):format(gone, seen))
		end },
		{ key = "face", title = "the 3D face in the Grind to 60 window", handsOff = true, proven = "Q9, run q5346", run = function(r)
			if not Ready(r) then return end
			r:Keep("rowsWere", Copy(ns.db.addonFrames))
			RowsOn(true)
			-- Every 3D model in its windows: { window, model }. (A model's own alpha: its effective one reads
			-- as its window's and it's drawn at full all the same.)
			local models = {}
			local function Find(name, frame, depth)
				for _, child in ipairs({ frame:GetChildren() }) do
					if child:IsObjectType("PlayerModel") then models[#models + 1] = { name, child }
					elseif depth < 8 then Find(name, child, depth + 1) end
				end
			end
			local function Faces(label, want)
				models = {}
				for _, window in ipairs(WINDOWS) do
					local frame = rawget(_G, window[2])
					if frame then Find(window[2]:gsub("BlackthornesFarmer", ""), frame, 1) end
				end
				local shown, wrong = 0, {}
				for _, each in ipairs(models) do
					local alpha = Steps.Num(each[2]:GetAlpha())
					if each[2]:IsVisible() then
						shown = shown + 1
						if not alpha or math.abs(alpha - want) > 0.05 then
							wrong[#wrong + 1] = ("%s %s"):format(each[1], Steps.Show(alpha))
						end
					end
				end
				r:Log(("%s: %d 3D models in its windows, %d shown"):format(label, #models, shown))
				r:Verdict(shown > 0 and #wrong == 0, ("%s: every 3D face at %d: %s"):format(label, want,
					shown == 0 and "none shown to test" or Named(wrong, "yes")))
			end
			-- (Made as the game has the creature loaded, a few seconds after the window: run q5346.)
			for _ = 1, 40 do
				models = {}
				Find("Grind to 60", rawget(_G, "BlackthornesFarmerLevelUpMini"), 1)
				if #models > 0 and models[1][2]:IsVisible() then break end
				r:Sleep(0.2)
			end
			Faces("CineMode off", 1)
			if not Steps.Cine(r, true) then return end
			Faces("CineMode on", 0)
			r:Shot("CineMode on: no 3D face left", { before = 0.2 })
			ns.SetAddonFramesOn("bfGrind", false)
			r:Sleep(1.5)
			Faces("CineMode on, Always", 1)
			r:Shot("CineMode on, Always: the 3D face back", { before = 0.2 })
			ns.SetAddonFramesOn("bfGrind", true)
			if not Steps.Cine(r, false) then return end
			Faces("CineMode off again", 1)
		end },
		{ key = "rows", title = "its windows' rows", handsOff = true, proven = "Q4, run qe48b", run = function(r)
			if not Ready(r) then return end
			r:Keep("rowsWere", Copy(ns.db.addonFrames))
			local seen = {}
			for _, window in ipairs(WINDOWS) do
				local _, leader = nil, ns.ROW_FALLBACK["addon:" .. window[1]]
				seen[#seen + 1] = ("%s %s%s"):format(window[1], tostring(ns.db.addonFrames[window[1]]),
					leader and (" (follows " .. leader .. ")") or "")
			end
			r:Log("your rows as they start: " .. table.concat(seen, ", "))
			RowsOn(true)
			local missing = {}
			for _, window in ipairs(WINDOWS) do if not Up(window[2]) then missing[#missing + 1] = window[2] end end
			r:Verdict(#missing == 0, "every window is up to be tested: " .. Named(missing, "all nine"))
			Look(r, "CineMode off")
			r:Shot("CineMode off: all of Farmer's windows", { before = 0.3 })
			-- (Its XP bar with the game's hidden by it: our fade must not bring the game's back.)
			Part("XPBarUI"):SetHideGame(true)
			r:Sleep(0.5)
			local game = rawget(_G, "MainStatusTrackingBarContainer")
			local gameWas = game and Alpha(game)
			if not Steps.Cine(r, true) then return end
			local up = Look(r, "CineMode on")
			r:Verdict(#up == 0, "CineMode hides every window: " .. Named(up, "none left up"))
			-- Drawn again by Farmer while hidden: a fade in, a new line of loot, the rest redrawn.
			local tracker, goals = Part("TrackerUI"), Part("GoalsUI")
			tracker.frame:Hide()
			tracker:Refresh(true)
			goals.frame:Hide()
			goals:Refresh()
			Part("LootFeed"):Layout()
			Part("XPBarUI"):Refresh()
			Part("LevelUpMini"):Refresh()
			Part("FarmHUD"):Update()
			local most = {}
			for _ = 1, 20 do
				for _, window in ipairs(WINDOWS) do
					local frame = Up(window[2])
					local alpha = frame and Steps.Num(frame:GetEffectiveAlpha()) or 0
					if alpha > 0.05 then most[window[2]] = math.max(most[window[2]] or 0, alpha) end
				end
				r:Sleep(0.1)
			end
			local back = {}
			for name, alpha in pairs(most) do back[#back + 1] = ("%s %.2f"):format(name, alpha) end
			r:Verdict(#back == 0, "each stays hidden as Farmer draws it again: " .. Named(back, "none came up"))
			r:Shot("CineMode on: Farmer's windows hidden", { before = 0.2 })
			RowsOn(false)
			r:Sleep(1.5)
			local _, down = Look(r, "CineMode on, their rows on Always")
			r:Verdict(#down == 0, "Always brings each back in CineMode: " .. Named(down, "none missing"))
			r:Shot("CineMode on, Always: Farmer's windows up", { before = 0.2 })
			RowsOn(true)
			r:Sleep(2)
			local feed, hud = Entry(rawget(_G, "BlackthornesFarmerLootFeed")), Entry(rawget(_G, "BlackthornesFarmerHUD"))
			if feed then Part("LootFeed").frame:EnableMouse(false) feed.rectAt = nil end
			r:Log(("by the mouse over their place: loot feed %s, Farm HUD %s"):format(tostring(feed and ns.HoverByRect(feed)),
				tostring(hud and ns.HoverByRect(hud))))
			r:Verdict(hud and not ns.HoverByRect(hud), "the Farm HUD doesn't come up by the mouse mid-screen")
			if not Steps.Cine(r, false) then return end
			_, down = Look(r, "CineMode off again")
			r:Verdict(#down == 0, "all back with CineMode off: " .. Named(down, "none missing"))
			local gameNow = game and Alpha(game)
			r:Verdict(gameNow == gameWas, ("the game's XP bar stays as Farmer left it: %s, then %s"):format(Steps.Show(gameWas),
				Steps.Show(gameNow)))
		end },
		{ key = "folded", title = "folded windows", handsOff = true, proven = "Q5, run qe48b", run = function(r)
			if not Ready(r) then return end
			r:Keep("rowsWere", Copy(ns.db.addonFrames))
			RowsOn(true)
			local fold, buttons = Part("FoldWindow"), {}
			for _, each in ipairs({ { "BlackthornesFarmerTracker", "KillsAndLoot" }, { "BlackthornesFarmerGoals", "Goals" } }) do
				fold:Fold(rawget(_G, each[1]))
				local round = fold.rounds[ADDON .. ":" .. each[2]]
				local button = round and round.button
				buttons[#buttons + 1] = button
				r:Verdict(button and button:IsVisible() and ns.IsFaded(button), each[2] .. "'s button is ours to fade at once")
			end
			if #buttons < 2 then return end
			r:Shot("folded, CineMode off", { before = 0.3 })
			local function Both(want)
				for _, button in ipairs(buttons) do
					local alpha = Steps.Num(button:GetEffectiveAlpha())
					if not alpha or (want and alpha < 0.95) or (not want and alpha > 0.05) then return false end
				end
				return true
			end
			if not Steps.Cine(r, true) then return end
			r:Verdict(Both(false), "CineMode hides both buttons")
			RowsOn(false)
			r:Sleep(1.5)
			r:Verdict(Both(true), "Always brings both back")
			RowsOn(true)
			if not Steps.Cine(r, false) then return end
			fold:Unfold(rawget(_G, "BlackthornesFarmerTracker"))
			fold:Unfold(rawget(_G, "BlackthornesFarmerGoals"))
			r:Sleep(0.5)
			r:Verdict(Up("BlackthornesFarmerTracker") and Up("BlackthornesFarmerGoals"), "both open again")
		end },
		{ key = "counts", title = "its counts by the names", proven = "Q6, runs qc4a7 and q273c", handsOff = true, run = function(r)
			if not Ready(r) then return end
			if not Steps.Need(r, "farmerPlates") then return r:Skip("no mobs in view") end
			if DB().killPlates == false then Farm("plates on") end
			Steps.PlatesDown(r)
			local got = Counts(r, "CineMode off")
			r:Verdict(got.up > 0 and got.off == 0, "CineMode off: every count up")
			if not Steps.Cine(r, true) then return end
			got = Counts(r, "CineMode, no names kept")
			r:Verdict(got.hidden > 0 and got.off == 0, ("CineMode: counts go with their plates (%d hidden)"):format(got.hidden))
			r:Shot("CineMode, no names kept: no counts", { before = 0.2 })
			Steps.PlatesDown(r, true)
			r:Sleep(2.5)
			got = Counts(r, "CineMode, names kept")
			r:Verdict(got.up > 0 and got.off == 0, ("names kept: counts stay by them (%d up)"):format(got.up))
			r:Shot("CineMode, names kept: counts by the names", { before = 0.2 })
			if not Steps.Cine(r, false) then return end
			got = Counts(r, "CineMode off again")
			r:Verdict(got.up > 0 and got.off == 0, "CineMode off again: every count up")
			Part("KillPlates"):UpdateAll()
		end },
		{ key = "lights", title = "its lights or Quest Vision's", handsOff = true, proven = "Q7, run q5346", run = function(r)
			if not Ready(r) then return end
			if InCombatLockdown() then r:WaitFor("Get out of the fight", { check = function() return not InCombatLockdown() end }) end
			local row
			for _, each in ipairs(ns.CONFLICTS) do
				if each.key == "questObjectGlow" and each.addon == "Blackthornes Farmer" then row = each end
			end
			if not r:Verdict(row ~= nil, "Addon Conflicts has the row") then return end
			r:Keep("picksWere", Copy(ns.db.conflictPicks))
			r:Set("questVision", true)
			r:Set("hideObjectIcons", true)
			if not Steps.Cine(r, true) then return end -- (Quest Vision can be off outside it: run qe48b)
			local ICON = "SoftTargetIconGameObject"
			local function Pick(pick, want, says)
				if pick then ns.SetConflictPick(row, pick) else ns.db.conflictPicks[row.id] = nil ns.WakeQuestGlow() end
				r:Sleep(2.5)
				local left = DB().nodeSparkleCVarsLeft
				r:Log(("%s: %s=%s, range %s, arc %s, given up by Farmer: %s"):format(pick or "not picked", ICON, tostring(GetCVar(ICON)),
					tostring(GetCVar("SoftTargetInteractRange")), tostring(GetCVar("SoftTargetInteractArc")),
					type(left) == "table" and next(left) and tostring(next(left)) or "none"))
				r:Verdict(GetCVar(ICON) == want, says)
			end
			Pick(nil, "1", "not picked: Farmer's lights play")
			Pick("ours", "0", "Cinematic picked: Quest Vision's play")
			Pick("theirs", "1", "Farmer picked: its lights play again")
			local left = DB().nodeSparkleCVarsLeft
			r:Verdict(not (type(left) == "table" and next(left)), "Farmer took none of it for your own choice")
			Steps.Cine(r, false)
		end },
		{ key = "back", title = "Farmer's settings back", handsOff = true, run = function(r)
			local undo = CinematicDB.farmerSupportTestUndo
			local extra = undo and undo.extra
			if not (extra and extra.farmerKept) then return r:Log("nothing of Farmer's was changed") end
			local left = FarmerBack(extra.farmerKept)
			if r:Verdict(left and #left == 0, "Farmer's settings are back while it's loaded: "
				.. (left and Named(left, "all") or "it isn't loaded")) then
				r:Keep("farmerIsBack", true)
			end
		end },
		{ key = "list", title = "your addon list back", run = function(r)
			ns.farmerPlates.off = false
			if not CinematicDB.farmerSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.farmerSupportSolo = nil
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
