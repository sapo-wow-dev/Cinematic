-- BetterBlizzPlates' ready recipe (Tools/addon-kit/addons/BetterBlizzPlates.md)
-- and /cine debug bbpsupport (dev copy only; ledger Tools/tests/bbp-quest-marks.md):
-- its quest marks on nameplates (Support/BetterBlizzPlates.lua,
-- Plates/PlateQuestMarks.lua). Its own Test option puts the mark on every
-- plate, so no quest is needed. What's on a plate can't be measured, so where
-- the mark sits is judged by what it's anchored to, and by the screenshots.
--   solo     BetterBlizzPlates alone with Cinematic (a Reload click)
--   name     CineMode, NPCs' names alone: each mark by its name, at its strength
--   update   BBP draws them again (a quest update): still by the name
--   before   the switch off: on BBP's spot, as in the player's report; on again
--   bar      CineMode off: back on BBP's own spot, at full
--   gone     plates that came and went: no mark held on a plate that isn't up
--   list     your addon list back (a Reload click)
-- Yours: stand by a few NPCs with names (a vendor, a trainer). Into
-- CinematicDB.bbpSupportTestLog.
local _, ns = ...
local Steps = ns.TestSteps
local ADDON = "BetterBlizzPlates"
local SETTING = "bbpMoveIcons"

local function Addon()
	local bbp, db = rawget(_G, "BBP"), rawget(_G, "BetterBlizzPlatesDB")
	if type(bbp) == "table" and type(bbp.QuestIndicator) == "function" and type(db) == "table" then return bbp, db end
end
local function Plates() return C_NamePlate.GetNamePlates() or {} end

-- BBP draws its mark on every plate that's up. Returns how many.
local function DrawAll()
	local bbp = Addon()
	local drawn = 0
	for _, plate in ipairs(Plates()) do
		local uf = ns.Reachable(plate) and plate.UnitFrame
		if uf and ns.Reachable(uf) and uf.unit then
			-- (Its settings as it read them for this plate: kept from before the option went on.)
			local own = uf.BetterBlizzPlates
			if type(own) == "table" and type(own.config) == "table" then own.config.questIndicator = true end
			bbp.QuestIndicator(uf)
			drawn = drawn + 1
		end
	end
	return drawn
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its Quest Indicator on, with its own Test option (a mark on every plate)",
	ready = function()
		local bbp, db = Addon()
		if not bbp then return false, "its settings aren't loaded yet" end
		if not (db.questIndicator and db.questIndicatorTestMode) then return false, "its Quest Indicator is off" end
		return true
	end,
	make = function(r)
		local bbp, db = Addon()
		if not bbp then return end
		r:Keep("bbpQuest", db.questIndicator and true or false)
		db.questIndicator, db.questIndicatorTestMode = true, true
		DrawAll()
		r:Sleep(1)
	end,
	putBack = function(extra)
		local bbp, db = Addon()
		if not bbp or type(extra) ~= "table" or extra.bbpQuest == nil then return nil end
		db.questIndicator, db.questIndicatorTestMode = extra.bbpQuest, nil
		for _, plate in ipairs(Plates()) do
			local uf = ns.Reachable(plate) and plate.UnitFrame
			if uf and ns.Reachable(uf) and uf.unit and uf.questIndicator then
				local own = uf.BetterBlizzPlates
				if type(own) == "table" and type(own.config) == "table" then own.config.questIndicator = extra.bbpQuest end
				bbp.QuestIndicator(uf)
			end
		end
		return "BetterBlizzPlates' Quest Indicator"
	end,
	guide = { "Type /bbp and tick Quest Indicator", "Open Advanced Settings and tick Test under Quest Indicator" },
})

local function Ready(r)
	if not ns.AddonUp(ADDON) then r:Skip("BetterBlizzPlates isn't loaded") return false end
	return r:AddonReady(ADDON)
end

-- What you see of a plate showing no bar: our name, or its title alone (the
-- name's there too then, see-through: qf554 took it for what shows, and
-- passed marks up and left of the title).
local function Seen(plate, text)
	local line = ns.PlateLine2Text and ns.PlateLine2Text(plate)
	local name = Steps.Num(text:GetAlpha()) or 0
	if line and name < 0.05 then return line, Steps.Num(line:GetAlpha()) or 0, "title" end
	return text, name, "name"
end

-- Standing still with NPC texts up at full, whatever their marks do: a mark
-- missing there is the check's to say, not a wait that never ends. (Run
-- q36c7: the player was running through a city, nothing in view, 0 looks.)
Steps.DefineNeed("stillByNames", {
	ask = "Stand still, facing two or more NPCs (vendors, trainers). It goes on by itself.",
	read = function(opts, info)
		info.texts, info.speed = 0, Steps.Num(GetUnitSpeed("player")) or 0
		ns.PlateNameEach(function(plate, text)
			if not text.drawn or not ns.Reachable(plate) then return end
			local _, alpha = Seen(plate, text)
			if alpha >= 0.95 then info.texts = info.texts + 1 end
		end)
		return info.speed == 0 and info.texts >= (opts.count or 2)
	end,
	line = function(info) return ("%d NPC texts at full, speed %.1f"):format(info.texts or 0, info.speed or 0) end,
})

-- Looks at every plate for some seconds. on: true = where only our name or
-- title is drawn, the mark must be beside it; false = on BBP's own spot.
local function Judge(r, label, seconds, on)
	if not Steps.Need(r, "stillByNames") then return r:Skip(label .. ": no NPC texts to look at") end
	local looks, wrong, why, plates, titles = 0, 0, nil, {}, 0
	local faint, bare = 0, 0 -- (left out: a text not at full; a text with no mark of BBP's showing)
	for _ = 1, seconds * 5 do
		ns.PlateNameEach(function(plate, text)
			if not text.drawn or not ns.Reachable(plate) then return end
			local uf = plate.UnitFrame
			local mark = uf and uf.questIndicator
			local seen, alpha, kind = Seen(plate, text)
			-- (A name on its way in or out: left for the next look.)
			if alpha < 0.95 then faint = faint + 1 return end
			if not mark or not ns.Flag(mark:IsShown()) then bare = bare + 1 return end
			looks = looks + 1
			plates[plate] = true
			if kind == "title" then titles = titles + 1 end
			local held = ns.plateQuestMarks.Of(SETTING, plate) == mark
			local moved = held and mark.cineOn ~= nil
			local strength = Steps.Num(mark:GetAlpha())
			local ours = strength == 0 -- (our own mark up over it)
			-- (Beside what shows: a measured spot is held to the bar, right by its numbers; else to the text itself.)
			local icon = moved and mark.cineOn
			local beside = not icon or icon.anchor == seen or (icon.anchor == icon.bar and type(icon.x) == "number" and kind == "name")
			if moved ~= on or not beside or not (ours or (strength and strength > 0.9)) then
				wrong = wrong + 1
				why = ("a %s: held %s, on our spot %s, beside it %s, strength %s"):format(kind, tostring(held), tostring(moved),
					tostring(beside), tostring(strength))
			end
		end)
		r:Sleep(0.2)
	end
	local count = 0
	for _ in pairs(plates) do count = count + 1 end
	r:Log(("%s: %d looks at %d plates with only a name or title, %d looks at titles; left out: %d not at full, %d with no mark of its own showing"):format(label, looks,
		count, titles, faint, bare))
	if looks == 0 then return r:Fail(label .. ": no plate with only a name or title and BBP's mark (see left out): nothing proven") end
	r:Verdict(wrong == 0, ("%s: every mark %s (%d wrong%s)"):format(label, on and "beside its name" or "on BBP's own spot",
		wrong, why and ", last: " .. why or ""))
end

-- CineMode on with NPCs' names alone, BBP's marks drawn.
local function Names(r)
	if not Ready(r) then return false end
	if not Steps.ServiceNames(r) then return false end
	if not Steps.Need(r, "nameDrawn", { ask = "Stand by a few NPCs (a vendor, a trainer). It goes on by itself." }) then
		r:Skip("no NPC name up")
		return false
	end
	r:Log(("BBP drew its mark on %d plates"):format(DrawAll()))
	r:Sleep(1)
	return true
end

ns.TestKit.Define({
	name = "bbpsupport",
	key = "bbpSupportTest",
	title = "Better Blizz Plates' quest icons",
	about = "its quest icons go beside the name when only the name shows, and back when the bar does",
	needs = "A few NPCs with names near you (a vendor, a trainer)",
	gamepad = false,
	files = { "Plates/PlateQuestMarks.lua", "Support/BetterBlizzPlates.lua", "Plates/PlateParts.lua",
		"Dev/BetterBlizzPlatesSupportTest.lua" },
	context = function()
		return ("BetterBlizzPlates loaded %s, marks on %s, switch %s"):format(tostring(ns.AddonUp(ADDON)),
			tostring(ns.plateQuestMarks.up), tostring(ns.Setting(SETTING)))
	end,
	steps = {
		{ key = "solo", title = "BetterBlizzPlates alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
			if type(CinematicDB.soloAddons) == "table" then
				if CinematicDB.bbpSupportSolo then return r:Log("already alone with Cinematic") end
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("BetterBlizzPlates isn't installed on this client") end
			CinematicDB.bbpSupportSolo = true
			r:WaitFor("Reload, for BetterBlizzPlates alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "name", title = "names alone", run = function(r)
			r:Set(SETTING, true)
			if not Names(r) then return end
			r:Verdict(ns.plateQuestMarks.up, "its support is on")
			Judge(r, "names alone", 4, true)
			r:Shot("CineMode: each mark right beside its NPC's name", { before = 0.3 })
		end },
		{ key = "update", title = "its own update", handsOff = true, run = function(r)
			if not Names(r) then return end
			for _ = 1, 3 do
				DrawAll()
				r:Sleep(0.3)
			end
			Judge(r, "after its updates", 2, true)
		end },
		{ key = "before", title = "the switch off, then on", handsOff = true, run = function(r)
			if not Names(r) then return end
			r:Set(SETTING, false)
			for _, plate in ipairs(Plates()) do ns.RefreshPlateLook(plate) end
			r:Sleep(1)
			Judge(r, "switch off", 2, false)
			r:Shot("switch off: as the player saw it, the mark off to the left of the name", { before = 0.3 })
			r:Set(SETTING, true)
			r:Sleep(1.5)
			Judge(r, "switch on again", 2, true)
		end },
		{ key = "bar", title = "CineMode off", handsOff = true, run = function(r)
			if not Ready(r) or not Steps.Cine(r, false) then return end
			DrawAll()
			r:Sleep(1)
			local seen, moved, faint = 0, 0, 0
			for _, plate in ipairs(Plates()) do
				local uf = ns.Reachable(plate) and plate.UnitFrame
				local mark = uf and ns.Reachable(uf) and uf.questIndicator
				if mark and ns.Flag(mark:IsShown()) then
					seen = seen + 1
					if mark.cineOn then moved = moved + 1 end
					if (Steps.Num(mark:GetAlpha()) or 0) < 0.99 and (mark.cineAlpha or 1) ~= 0 then faint = faint + 1 end
				end
			end
			if seen == 0 then return r:Fail("CineMode off: no plate with its mark: nothing proven") end
			r:Verdict(moved == 0 and faint == 0, ("CineMode off: %d marks, %d not on BBP's own spot, %d not at full"):format(seen, moved, faint))
			r:Shot("CineMode off: the marks where BBP puts them", { before = 0.3 })
		end },
		{ key = "gone", title = "plates that went", handsOff = true, run = function(r)
			if not Names(r) then return end
			local up = {}
			for _, plate in ipairs(Plates()) do up[plate] = true end
			local double, stray, on = 0, 0, {}
			for _, plate in ipairs({ WorldFrame:GetChildren() }) do
				local mark = ns.Reachable(plate) and ns.plateQuestMarks.Of(SETTING, plate)
				if mark then
					if not up[plate] then stray = stray + 1 end
					if on[mark] then double = double + 1 end
					on[mark] = true
				end
			end
			r:Verdict(double == 0 and stray == 0, ("no mark held on a plate that's gone (%d) or on two (%d)"):format(stray, double))
			Steps.Cine(r, false)
		end },
		{ key = "list", title = "your addon list back", run = function(r)
			if not CinematicDB.bbpSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.bbpSupportSolo = nil
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
