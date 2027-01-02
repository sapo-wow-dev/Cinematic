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
--   icons    its target and friend icons, drawn on every plate: on the name you see,
--            on BBP's spot with the switch off and with CineMode off
--   players  its class icon and party pointer on friendly players: gone with the
--            plate and with its bar, back with them
--   rangetext  Range Vision's distance and icon over BBP's own debuffs; Right, Left and the beacon only looked at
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

-- The other four, on every plate that takes them, with nobody in a group or on
-- the friends list: BBP's own code draws each, only its answers to "in your
-- group?" and "in your guild?" are ours, for the moment of the draw.
local ICONS = { "targetIndicator", "friendIndicator", "classIndicator", "partyPointer" }
local function DrawIcons(r)
	local bbp, db = Addon()
	local kept = {}
	for _, key in ipairs(ICONS) do kept[key] = db[key] and true or false end
	r:Keep("bbpIcons", kept)
	for _, key in ipairs(ICONS) do db[key] = true end
	bbp.classIndicatorZoneOn, bbp.partyPointerZoneOn = true, true
	local guild, group = bbp.isUnitGuildmate, bbp.VisibilityGroupRow
	bbp.isUnitGuildmate, bbp.VisibilityGroupRow = function() return true end, function() return true end
	local drawn, errors = 0, {}
	local function Try(fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then errors[#errors + 1] = tostring(err) end
	end
	for _, plate in ipairs(Plates()) do
		local uf = ns.Reachable(plate) and plate.UnitFrame
		local own = uf and ns.Reachable(uf) and uf.unit and uf.BetterBlizzPlates
		if type(own) == "table" and type(own.config) == "table" then
			for _, key in ipairs(ICONS) do own.config[key] = true end
			drawn = drawn + 1
		end
	end
	Try(bbp.RefreshAllNameplates)
	for _, plate in ipairs(Plates()) do
		local uf = ns.Reachable(plate) and plate.UnitFrame
		-- (Its arrow shows on your target alone, and the pointer by role: shown on all, to look at.)
		if uf and ns.Reachable(uf) then
			if uf.targetIndicator then uf.targetIndicator:Show() end
			-- (Its quest mark, drawn on all by the recipe, stood over the friend icon in q96f8's shot: never both on one unit.)
			if uf.questIndicator then uf.questIndicator:Hide() end
			if uf.partyPointer and ns.Flag(UnitIsPlayer(uf.unit or "none")) then uf.partyPointer:Show() end
		end
	end
	bbp.isUnitGuildmate, bbp.VisibilityGroupRow = guild, group
	r:Log(("BBP drew its icons on %d plates%s"):format(drawn, errors[1] and ("; ERROR in its code: " .. errors[1]) or ""))
	r:Sleep(1)
end
local function IconsBack(kept)
	local bbp, db = Addon()
	if not bbp or type(kept) ~= "table" then return end
	for _, key in ipairs(ICONS) do db[key] = kept[key] end
	for _, plate in ipairs(Plates()) do
		local uf = ns.Reachable(plate) and plate.UnitFrame
		if uf and ns.Reachable(uf) then
			local own = uf.BetterBlizzPlates
			for _, key in ipairs(ICONS) do
				if type(own) == "table" and type(own.config) == "table" then own.config[key] = kept[key] end
				if uf[key] and not kept[key] then uf[key]:Hide() end
			end
		end
	end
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
		if type(extra) == "table" then IconsBack(extra.bbpIcons) end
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

-- Its target and friend icons by the texts you see: held on that text at full
-- (on), or on BBP's own spot at full (not on).
local function JudgeIcons(r, label, on)
	if not Steps.Need(r, "stillByNames") then return r:Skip(label .. ": no NPC texts to look at") end
	-- (Drawn now, standing still: drawn before, NPCs that came into view since had none, run qc4e2's three FAILs.)
	DrawIcons(r)
	local looks, wrong, why = { targetIndicator = 0, friendIndicator = 0 }, 0, nil
	for _ = 1, 10 do
		ns.PlateNameEach(function(plate, text)
			if not text.drawn or not ns.Reachable(plate) then return end
			local seen, alpha, kind = Seen(plate, text)
			if alpha < 0.95 then return end
			for key in pairs(looks) do
				local icon = plate.UnitFrame and plate.UnitFrame[key]
				if icon and ns.Flag(icon:IsShown()) then
					looks[key] = looks[key] + 1
					local held, set = ns.PlateExtraOf(icon)
					local want = nil
					if on then want = seen end
					if held ~= want or not set or set < 0.9 then
						wrong = wrong + 1
						why = ("%s by a %s: held on %s, strength %s"):format(key, kind,
							held == nil and "BBP's spot" or held == seen and "the text" or "another text", tostring(set))
					end
				end
			end
		end)
		r:Sleep(0.2)
	end
	r:Log(("%s: %d looks at target icons, %d at friend icons"):format(label, looks.targetIndicator, looks.friendIndicator))
	if looks.targetIndicator == 0 or looks.friendIndicator == 0 then return r:Fail(label .. ": one of the icons never showed: nothing proven") end
	r:Verdict(wrong == 0, ("%s: every icon %s (%d wrong%s)"):format(label, on and "on the text you see" or "on BBP's own spot",
		wrong, why and ", last: " .. why or ""))
end

-- Its class icon and pointer on friendly players, against how much of each
-- plate's bar shows. want: "up" or "gone" = what at least one must be.
-- names: at least one player's name must be up by itself.
local function JudgePlayers(r, label, want, names)
	local named = 0
	local seen, right, wrong, why = { classIndicator = 0, partyPointer = 0 }, 0, 0, nil
	for _, plate in ipairs(Plates()) do
		local uf = ns.Reachable(plate) and plate.UnitFrame
		if uf and ns.Reachable(uf) then
			local body, name, text = ns.PlateExtraShares(plate)
			if text and name > 0.9 and ns.Flag(UnitIsPlayer(uf.unit or "none")) then named = named + 1 end
			local bar = body * (uf.cinematicAlpha or 1)
			for key in pairs(seen) do
				local icon = uf[key]
				if icon and ns.Flag(icon:IsShown()) then
					seen[key] = seen[key] + 1
					local _, set, own = ns.PlateExtraOf(icon)
					local now = Steps.Num(icon:GetAlpha()) or set -- (one the game won't say: as we set it)
					if not now or math.abs(now - bar * (own or 1)) > 0.05 then
						wrong = wrong + 1
						why = ("%s at %s, its bar at %.2f"):format(key, tostring(now), bar)
					elseif (want == "up" and bar > 0.95) or (want == "gone" and bar < 0.05) then
						right = right + 1
					end
				end
			end
		end
	end
	r:Log(("%s: %d class icons, %d pointers, %d of them %s, %d players' names alone"):format(label, seen.classIndicator,
		seen.partyPointer, right, want, named))
	if names and named == 0 then return r:Fail(label .. ": no player's name up by itself: nothing proven") end
	if seen.classIndicator == 0 or seen.partyPointer == 0 or right == 0 then
		return r:Fail(label .. ": no class icon and pointer there on a plate that's " .. want .. ": nothing proven")
	end
	r:Verdict(wrong == 0, ("%s: class icons and pointers go with their bar (%d wrong%s)"):format(label, wrong, why and ", last: " .. why or ""))
end

Steps.DefineNeed("friendlyPlayerPlates", {
	ask = "Stand near two or more friendly players (a bank, an auction house). It goes on by itself.",
	read = function(opts, info)
		info.players = 0
		for _, plate in ipairs(Plates()) do
			local unit = Steps.UnitOf(plate)
			if unit and ns.Reachable(plate) and ns.Flag(UnitIsPlayer(unit)) and ns.Flag(UnitIsFriend("player", unit))
				and not ns.Flag(UnitIsUnit(unit, "player")) then info.players = info.players + 1 end
		end
		return info.players >= (opts.count or 2)
	end,
	line = function(info) return ("%d friendly players' plates"):format(info.players or 0) end,
})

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
	title = "Better Blizz Plates' icons",
	about = "its quest, target and friend icons go by the name when only the name shows; its class icon and party pointer fade with the bar",
	needs = "A few NPCs with names near you (a vendor, a trainer); for the players step, two friendly players",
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
		{ key = "icons", title = "target and friend icons", run = function(r)
			r:Set(SETTING, true)
			if not Names(r) then return end
			JudgeIcons(r, "names alone", true)
			r:Shot("CineMode: an arrow over each NPC's name or title, a friend icon left of it", { before = 0.3 })
			r:Set(SETTING, false)
			for _, plate in ipairs(Plates()) do ns.RefreshPlateLook(plate) end
			JudgeIcons(r, "switch off", false)
			r:Shot("switch off: as BBP puts them, by the bar that's gone", { before = 0.3 })
			r:Set(SETTING, true)
			for _, plate in ipairs(Plates()) do ns.RefreshPlateLook(plate) end
			JudgeIcons(r, "switch on again", true)
			if not Steps.Cine(r, false) then return end
			DrawIcons(r)
			local held, faint, count = 0, 0, 0
			for _, plate in ipairs(Plates()) do
				local uf = ns.Reachable(plate) and plate.UnitFrame
				for _, key in ipairs({ "targetIndicator", "friendIndicator" }) do
					local icon = uf and ns.Reachable(uf) and uf[key]
					if icon and ns.Flag(icon:IsShown()) then
						count = count + 1
						local on, set = ns.PlateExtraOf(icon)
						if on then held = held + 1 end
						if not set or set < 0.99 then faint = faint + 1 end
					end
				end
			end
			if count == 0 then return r:Fail("CineMode off: no plate with its icons: nothing proven") end
			r:Verdict(held == 0 and faint == 0, ("CineMode off: %d icons, %d not on BBP's own spot, %d not at full"):format(count, held, faint))
		end },
		{ key = "players", title = "class icon and party pointer", run = function(r)
			if not Ready(r) or not r:PlateSetup("crowd") then return end
			if not Steps.Cine(r, false) then return end
			if not Steps.Need(r, "friendlyPlayerPlates") then
				r:PlateSetupEnd()
				return r:Skip("no friendly players' plates")
			end
			DrawIcons(r)
			JudgePlayers(r, "CineMode off", "up")
			r:Shot("CineMode off: class icons and pointers over players, plates up", { before = 0.3 })
			if Steps.Cine(r, true) then
				-- (Run q96f8 had no player's name up: these hold them back or ask for them.)
				Steps.FriendRows(r, false, true)
				for _, key in ipairs({ "nameAlwaysAllNames", "namesAlone" }) do r:Set(key, true) end
				for _, key in ipairs({ "followFriendlyNames", "followFriends" }) do
					if ns.db[key] ~= nil then r:Set(key, false) end
				end
				ns.follow.Changed()
				if not Steps.Need(r, "playerName") then r:Fail("no player's name came up") end
				DrawIcons(r)
				JudgePlayers(r, "players' names alone", "gone", true)
				r:Shot("CineMode, players' names alone: no class icon, no pointer over them", { before = 0.3 })
				Steps.FriendRows(r, false, false)
				DrawIcons(r)
				JudgePlayers(r, "players' plates hidden", "gone")
				r:Shot("CineMode, players' plates hidden: nothing left over them", { before = 0.3 })
			end
			Steps.Cine(r, false)
			JudgePlayers(r, "CineMode off again", "up")
			r:PlateSetupEnd()
		end },
		-- Range Vision's distance and icons over BBP's own debuffs (a player, 2027-01-02, B358; ledger Tools/tests/bbp-range-text.md).
		-- What may hang on BBP's row was proven by run q6422 (rule forever.auracontainer.who-may-hang-on-it). Their size is secret, so
		-- clear or not is judged by the shots. Right, Left and the beacon are only looked at: not part of the fix.
		{ key = "rangetext", title = "Range Vision's distance and icon over its debuffs", seconds = 35,
			proven = "q1410 2027-01-02 (Forever): distance and icon clear over BBP's debuffs, in a fight too",
			needs = "an enemy you can put a debuff on, its nameplate showing",
			gameOnly = "the game's own aura container: its secret size and who may hang on it", run = function(r)
			if not ns.AddonUp(ADDON) then return r:Skip("BetterBlizzPlates isn't loaded") end
			if not ns.rangeMarkBoxes then return r:Skip("Range Vision not loaded") end
			if not r:Verdict(ns.PlateOwnDebuffs ~= nil, "its support for BBP's debuffs is on") then return end
			r:Set("handleRangeHint", true) r:Set("outsideCineRange", true)
			for _, look in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(look.key, "none") end
			r:Set("rangeCopyPlate3", false)
			r:Set(ns.RANGE_OFF_KEY.Plate, false)
			for _, place in ipairs({ "Plate", "Plate2" }) do
				r:Set("rangePlaceAlways" .. place, true) r:Set("rangePlaceWhen" .. place, "always")
				r:Set(ns.RangeHintSpellKey(place), "auto")
			end
			r:Set("rangeYardsPlateText", "range") r:Set("rangeYardsPlateSize", 1) r:Set("rangeYardsPlateAlign", "center")
			for _, key in ipairs({ "X", "Y", "OffX", "OffY" }) do r:Set("rangeSpotPlate" .. key, 0) end
			local function Show(side, icon)
				r:Set("rangeSpotPlate", side)
				r:Set("rangeLookPlate", icon and "spell" or "yards")
				r:Set("rangeCopyPlate2", icon and true or false) r:Set("rangeLookPlate2", icon and "yards" or "none")
				ns.RangeHintRefresh() ns.RangeLooksRefresh()
				r:Sleep(0.4)
			end
			local function Plate() return C_NamePlate.GetNamePlateForUnit("target") end
			local function Set()
				local plate = Plate()
				local uf = plate and ns.Reachable(plate) and plate.UnitFrame
				return uf and ns.Reachable(uf) and rawget(uf, "bbpAuraSet") or nil
			end
			local function Ready()
				return ns.Flag(UnitExists("target")) and not ns.RangeTargetWhyNot() and Plate() ~= nil and Set() ~= nil
			end
			-- Shown, and hung on BBP's top row: its debuffs, or the buffs it stacks on them.
			local function Hung(label, icon)
				local box, set = ns.rangeMarkBoxes.Plate, Set()
				local plate = Plate()
				local want = plate and ns.PlateOwnDebuffs(plate)
				local words, art = box and box.words[1], box and box.icons[1]
				local up = words and words:IsVisible() and (not icon or art and art:IsVisible()) or false
				r:Log(("%s: on %s, %s off it, counted %s higher, the buff row %s, in a fight %s"):format(label,
					box and box.row and set and (box.row == set.debuffs and "BBP's debuffs" or box.row == set.buffrow and "BBP's buffs over them" or "another row") or "the bar",
					Steps.Show(box and box.off), Steps.Show(box and box.over), set and set.buffrow and tostring(set.buffrow.bbpWanted) or "none", tostring(InCombatLockdown())))
				r:Verdict(up and want ~= nil and box.row == want, label .. ": shown, and hung over BBP's row")
			end
			Show("above")
			r:WaitFor("Target an enemy whose nameplate shows, no attack yet", { handsOff = Ready() or nil, check = Ready })
			r:Sleep(0.6)
			Hung("no debuff yet")
			r:Shot("no debuff yet: the distance a little over the bar", { before = 0.3 })
			r:WaitFor("Put a lasting debuff on your target (two or three if you can)", { events = { "UNIT_AURA" }, filter = function(_, unit)
				return unit == "target" and InCombatLockdown()
			end })
			r:Sleep(0.8)
			Hung("a debuff landed")
			r:Shot("a debuff landed: the distance clear over the icons", { before = 0.3 })
			Show("above", true)
			Hung("a spell icon and the distance, set in the fight", true)
			r:Shot("a spell icon and the distance, clear over the debuffs", { before = 0.3 })
			-- (Moved up over the bar off its side, and dragged there: a frame between it and the row, refused or not.)
			-- (Where the debuffs' middle is, and over the first ones: at 24 it stood under them, nothing to clear, run qcd7e.)
			local box, plate = ns.rangeMarkBoxes.Plate, Plate()
			local row, foot, tall = nil, nil, nil
			if plate then row, foot, tall = ns.PlateOwnDebuffs(plate) end
			if not (row and box.bar) then return r:Skip("the target or its debuffs are gone: a longer fight needed") end
			local by = row:GetEffectiveScale() / box:GetEffectiveScale()
			local barBy = box.bar:GetEffectiveScale() / box:GetEffectiveScale()
			local up = math.floor(box.bar:GetHeight() * barBy / 2 + (foot + tall / 2) * by + 0.5)
			local across = -math.floor(box.bar:GetWidth() * barBy / 4)
			r:Log(("the debuffs' middle: %d over the bar's, moved %d across"):format(up, across))
			for key, value in pairs({ OffY = up, Y = up, OffX = across, X = across }) do r:Set("rangeSpotPlate" .. key, value) end
			Show("on")
			Hung("On it, moved up onto them")
			r:Shot("On it, moved up onto them: the distance clear over the debuffs", { before = 0.3 })
			Show("free")
			Hung("dragged onto them")
			r:Shot("dragged onto them: the distance clear over the debuffs", { before = 0.3 })
			for _, key in ipairs({ "X", "Y", "OffX", "OffY" }) do r:Set("rangeSpotPlate" .. key, 0) end
			-- (Only looked at.)
			Show("above", true)
			r:Set("rangeLookPlate", "beacon")
			ns.RangeHintRefresh() ns.RangeLooksRefresh()
			r:Sleep(0.4)
			r:Shot("LOOK ONLY: the beacon with the distance", { before = 0.3 })
			for _, side in ipairs({ "right", "left" }) do
				Show(side)
				local box = ns.rangeMarkBoxes.Plate
				local set = Set()
				r:Log(("%s: on %s; BBP's buffs %s, crowd control %s"):format(side, box and box.row and "a row of the game's" or "the bar",
					set and set.buffs and tostring(set.buffs.bbpWanted) or "none", set and set.cc and tostring(set.cc.bbpWanted) or "none"))
				r:Shot("LOOK ONLY: the distance " .. side, { before = 0.3 })
			end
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
