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
--   list    your addon list back (a Reload click)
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

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its lights over nodes and loot on, so it asks the game for the interact nameplate",
	ready = function()
		local db = DB()
		if not db then return false, "its settings aren't loaded yet" end
		if db.nodeSparkle == false then return false, "its sparkles are off" end
		if db.lootBeacon ~= true then return false, "its loot beacons are off" end
		return true
	end,
	make = function(r)
		local db = DB()
		if not db then return end
		r:Keep("farmerSparkle", db.nodeSparkle ~= false)
		r:Keep("farmerLoot", db.lootBeacon == true)
		if db.nodeSparkle == false then Farm("sparkle on") end
		if db.lootBeacon ~= true then Farm("lootbeacon on") end
		r:Sleep(1)
	end,
	putBack = function(extra)
		if not DB() or type(extra) ~= "table" or extra.farmerLoot == nil then return nil end
		if extra.farmerLoot == false then Farm("lootbeacon off") end
		if extra.farmerSparkle == false then Farm("sparkle off") end
		return "Blackthornes Farmer's lights"
	end,
	guide = { "Type /farm sparkle on", "Type /farm lootbeacon on" },
})

local function Ready(r)
	if not ns.AddonUp(ADDON) then r:Skip("Blackthornes Farmer isn't loaded") return false end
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
local function InteractBack(extra)
	if extra and extra.softInteract ~= nil and not InCombatLockdown() then SetCVar(CVAR, extra.softInteract) end
end

ns.TestKit.Define({
	name = "farmersupport",
	key = "farmerSupportTest",
	title = "Blackthornes Farmer's nameplates",
	about = "a living mob's health bar comes back after both addons hid it",
	needs = "Mobs you can kill easily, two or more close together (outdoors)",
	gamepad = false,
	cvars = { CVAR, "SoftTargetNameplateInteract", "nameplateShowEnemies" },
	files = { "Support/BlackthornesFarmer.lua", "Plates/PlateParts.lua", "Dev/BlackthornesFarmerSupportTest.lua" },
	context = function()
		return ("Blackthornes Farmer loaded %s, bars put back so far %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(ns.farmerPlates.fixed))
	end,
	putBack = function(extra)
		ns.farmerPlates.off = false
		InteractBack(extra)
		return "the fix on, " .. CVAR
	end,
	steps = {
		{ key = "solo", title = "Blackthornes Farmer alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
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
		{ key = "body", title = "a body, the fix off", run = function(r)
			if not Ready(r) then return end
			ns.farmerPlates.off = true
			r:Set("questObjectGlow", false) -- (it holds the same interact settings)
			if not NamesAlone(r) then return end
			if not Steps.Need(r, "farmerBody") then return r:Skip("no body with other mobs in view") end
			r:Sleep(1)
			local plate = BodyPlate()
			r:Log("the body: " .. (plate and Line(plate.UnitFrame) or "its plate went"))
			r:Shot("CineMode, the fix off: a body and living mobs, names alone", { before = 0.3 })
		end },
		{ key = "clash", title = "both put the bar back, the fix off", handsOff = true, run = function(r)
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
			r:Keep("softInteract", GetCVar(CVAR))
			local was = GetCVar(CVAR)
			SetCVar(CVAR, "0")
			r:Sleep(1.5)
			r:Log("Farmer let go: " .. Line(unitFrame) .. ", its unit now " .. Steps.Show(unitFrame.unit))
			local alpha, held = Alpha(bar), Held(bar)
			SetCVar(CVAR, was)
			r:Verdict(alpha == 0 and not held, "the clash, in game: the bar left at 0 with neither addon hiding it")
			r:Sleep(1)
		end },
		{ key = "stuck", title = "living mobs' bars, the fix off then on", handsOff = true, run = function(r)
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
		{ key = "left", title = "the body stays Farmer's, the fix on", handsOff = true, run = function(r)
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
