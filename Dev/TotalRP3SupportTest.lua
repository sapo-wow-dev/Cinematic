-- Total RP 3's ready recipe (Tools/addon-kit/addons/totalRP3.md) and
-- /cine debug trp3support (dev copy only): the Names grid's TRP3 players row
-- (Support/TotalRP3.lua, Effects.lua). Hands off but for Reload clicks (Total
-- RP 3 alone with Cinematic first, your addon list back last, only when it
-- isn't loaded) and the ready recipe's one click (target yourself):
--   solo/back  Total RP 3 alone for the run, then your addons back
--   1 ready    its toolbar up, and its target bar (you targeted)
--   2 api      its real answers through ns.IsTRP3Player: you, and each
--              friendly player plate up now; the cost of an unkept ask
--   3 showin   CineMode on, a friendly player near you made a roleplayer for
--              the test (ns.trp3PlayerStandIn, by GUID, in place of TRP3's
--              register): friendly player plates held on for the row only
--              while it's ticked (every other row's want held off), and the
--              row brings that player's name up and no other's
--   4 barhide  its target bar's row hidden: the bar's alpha, and every frame
--              still drawn over its spot (run qfcfe's shot showed the box)
--   5 blink    a player, 2026-12-12: TRP3's plate name blinks over ours as the
--              mouse goes onto a roleplayer. TRP3's own color put on the
--              stand-in's plate by its own calls, then your mouse over people:
--              the held name's alpha each frame after the game's repaint,
--              without Support/TotalRP3.lua's fix and with it
-- Into CinematicDB.trp3SupportTestLog.
local _, ns = ...

local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return "error: " .. tostring(value) end
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end
local function Shown(name)
	local frame = rawget(_G, name)
	return type(frame) == "table" and ns.Flag(frame:IsShown()) or false
end
local function Config()
	local api = rawget(_G, "TRP3_API")
	return type(api) == "table" and api.configuration or nil
end

-- Ready: its toolbar up (on by default; its Visibility option can hide it,
-- Modules/Toolbar/ToolbarFrame.lua:141) and its target bar up, which it shows
-- while you target yourself (Modules/TargetFrame/TargetFrame.lua:253; its
-- "target_use" option, 1 by default). make: the toolbar's Visibility set to
-- Always show (put back after). The target needs your click.
ns.TestKit.DefineAddonReady("totalRP3", {
	about = "its toolbar and its target bar up",
	ready = function()
		if not Shown("TRP3_ToolbarFrame") then return false, "its toolbar is hidden" end
		if not Shown("TRP3_TargetFrame") then return false, "its target bar is hidden: target yourself" end
		return true
	end,
	make = function(r)
		local config, keys = Config(), rawget(_G, "TRP3_ToolbarConfigKeys")
		local options = rawget(_G, "TRP3_ToolbarVisibilityOption")
		if not (config and keys and options) or Shown("TRP3_ToolbarFrame") then return end
		local was = config.getValue(keys.Visibility)
		if was ~= options.AlwaysShow then
			r:Keep("trp3ToolbarVisibility", was)
			pcall(config.setValue, keys.Visibility, options.AlwaysShow)
			r:Sleep(0.5)
		end
	end,
	putBack = function(extra)
		local config, keys = Config(), rawget(_G, "TRP3_ToolbarConfigKeys")
		if extra.trp3ToolbarVisibility == nil or not (config and keys) then return end
		pcall(config.setValue, keys.Visibility, extra.trp3ToolbarVisibility)
		return "Total RP 3's toolbar visibility"
	end,
	guide = {
		"Target yourself (your Target Self key, F1): Total RP 3's bar shows over your target.",
	},
})

-- (Friendly players' plates up now, not you, not your group: { plate, unit, guid, name }.)
local function FriendlyPlayerPlates()
	local out = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local okGuid, guid = pcall(UnitGUID, unit or "")
		if okGuid and type(guid) == "string" and not (issecretvalue and issecretvalue(guid)) and guid:find("^Player%-")
			and Ask(UnitIsUnit, unit, "player") ~= "true" and Ask(UnitIsFriend, "player", unit) == "true"
			and Ask(UnitInParty, unit) ~= "true" and Ask(UnitInRaid, unit) ~= "true" then
			out[#out + 1] = { plate = plate, unit = unit, guid = guid, name = Ask(UnitName, unit) }
		end
	end
	return out
end
-- (A player's plate again by GUID: plates come and go.)
local function Fresh(each)
	for _, now in ipairs(FriendlyPlayerPlates()) do
		if now.guid == each.guid then each.plate, each.unit = now.plate, now.unit return true end
	end
	return false
end
-- (Our name on a plate: how far it shows, and its words: TRP3's [OOC] comes with them.)
local function NameRead(each)
	if not Fresh(each) then return 0, "gone" end
	local text = ns.PlateNameText and ns.PlateNameText(each.plate)
	if not text then return 0, "none" end
	local owner = text:GetParent()
	local alpha = text:GetAlpha() * (owner and owner.GetEffectiveAlpha and owner:GetEffectiveAlpha() or 1)
	return text:IsVisible() and alpha or 0, Ask(text.GetText, text)
end

local function Api(r)
	if not ns.TRP3_NAMES_ON then return r:Skip("Total RP 3 isn't on for this character: no row") end
	ns.TRP3PlayersChanged()
	local api = rawget(_G, "TRP3_API")
	if type(api) ~= "table" then return r:Fail("Total RP 3's TRP3_API isn't there") end
	local id = Ask(api.utils.str.getUnitID, "player")
	r:Log(("you: TRP3 id %s, known %s, profile %s; ns.IsTRP3Player %s"):format(tostring(id),
		Ask(api.register.isUnitIDKnown, id), Ask(api.register.getUnitIDProfileID, id), Ask(ns.IsTRP3Player, "player")))
	r:Verdict(ns.IsTRP3Player("player") ~= nil, "its register answers for you (not an error or nothing)")
	local players, rp = FriendlyPlayerPlates(), 0
	for i, each in ipairs(players) do
		local yes = ns.IsTRP3Player(each.unit)
		if yes then rp = rp + 1 end
		if i <= 25 or yes then
			local _, words = NameRead(each)
			r:Log(("plate %s: %s; roleplayer %s; its name now %q"):format(each.unit, each.name, tostring(yes), tostring(words)))
		end
	end
	r:Log(("%d friendly player plates up, %d of them roleplayers by its register"):format(#players, rp))
	-- (The cost of an unkept ask: its name lookup and register reads.)
	local before, kb = debugprofilestop(), collectgarbage("count")
	for _ = 1, 1000 do ns.TRP3PlayersChanged() ns.IsTRP3Player("player") end
	local ms, garbage = debugprofilestop() - before, collectgarbage("count") - kb
	r:Log(("1000 unkept asks: %.3f ms (%.4f ms each), %.1f KB garbage"):format(ms, ms / 1000, garbage))
	before = debugprofilestop()
	for _ = 1, 1000 do ns.IsTRP3Player("player") end
	r:Log(("1000 kept asks: %.3f ms"):format(debugprofilestop() - before))
	ns.TRP3PlayersChanged()
end

local stub -- (the real FriendRowWanted and Emote Vision's want, while the stand-in is up)
local function StubOff()
	if not stub then return false end
	ns.trp3PlayerStandIn = nil
	ns.plates.FriendRowWanted = stub.wanted
	ns.EmoteWantsPlates = stub.emote
	stub = nil
	ns.TRP3PlayersChanged()
	if ns.plates.friendWants then ns.plates.friendWants.at = -math.huge end
	return true
end

local function ShowIn(r)
	if not ns.TRP3_NAMES_ON then return r:Skip("Total RP 3 isn't on for this character: no row") end
	if InCombatLockdown() then return r:Skip("in a fight: plate settings can't change") end
	r.cineAllowed = true
	r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() or false)
	if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then
		pcall(Cinematic_ToggleCineMode)
		r:Log("CineMode turned ON by the test")
	end
	r:Sleep(1.5)
	stub = { wanted = ns.plates.FriendRowWanted, emote = ns.EmoteWantsPlates }
	if ns.EmoteWantsPlates then ns.EmoteWantsPlates = function() return false end end
	if ns.db.duelPlates then r:Set("duelPlates", false) end
	-- (Every other row's want off: only TRP3 players' can turn friendly player plates on here.)
	local Wanted = stub.wanted
	ns.plates.FriendRowWanted = function(rows, ...)
		if rows == ns.plates.FRIEND_ROWS.trp3 then return Wanted(rows, ...) end
		return false
	end
	-- (Friendly players' names off for the step, so only the TRP3 players row can bring a name up.)
	for _, key in ipairs({ "nameAlwaysFriends", "nameKeepFriends", "nameInCitiesFriends", "nameGroupFriends",
		"nameTargetFriendlyFriends", "nameTargetEnemyFriends" }) do
		if ns.db[key] then r:Set(key, false) end
	end
	local function Held(what)
		ns.TRP3PlayersChanged()
		ns.plates.friendWants.at = -math.huge
		if ns.plates.seen then ns.plates.seen.at = nil end
		r:Sleep(2)
		local set = ns.plates.FRIEND_PLAYER_CVARS
		local held = set and set.active and true or false
		local w = ns.plates.friendWants
		local heal = ns.HealVisionPlatesOn and ns.HealVisionPlatesOn() or false
		local target = Ask(UnitIsPlayer, "target") == "true" and Ask(UnitIsFriend, "player", "target") == "true"
		r:Log(("%s: row wants %s, TRP3 up %s, friendly player plates held %s, setting %s, %d friendly player plates up; " ..
			"Heal Vision %s, friendly target %s"):format(what, tostring(w.trp3), tostring(ns.TRP3PlayersHere()), tostring(held),
			tostring(GetCVar("nameplateShowFriendlyPlayers")), #FriendlyPlayerPlates(), tostring(heal), tostring(target)))
		if heal or target then
			r:Log("  (something else holds them: this verdict goes by the row's own want)")
			return w.trp3 and true or false
		end
		return held
	end
	r:Set("nameAlwaysTRP3Players", false)
	r:Verdict(not Held("unticked"), "unticked: no friendly player plates held for the TRP3 players row")
	r:Set("nameAlwaysTRP3Players", true)
	r:Verdict(Held("ticked"), "ticked: friendly player plates held on for the TRP3 players row")
	local players = FriendlyPlayerPlates()
	if #players == 0 then
		r:WaitFor("Stand near a friendly player (not in your group), out of a fight. Hands off", { handsOff = true,
			seconds = 30, check = function() return #FriendlyPlayerPlates() > 0 or nil end })
		players = FriendlyPlayerPlates()
	end
	if #players == 0 then
		StubOff()
		r.cineAllowed = nil
		return r:Skip("no friendly player plate near: the name untested")
	end
	-- (The nearest one: least likely to walk out of plate range in the step.)
	local rp, nearest = players[1], math.huge
	for _, each in ipairs(players) do
		local ok, d = pcall(UnitDistanceSquared, each.unit)
		if ok and type(d) == "number" and not (issecretvalue and issecretvalue(d)) and d < nearest then
			rp, nearest = each, d
		end
	end
	for i, each in ipairs(players) do
		if each == rp then table.remove(players, i) table.insert(players, 1, rp) break end
	end
	ns.trp3PlayerStandIn = rp.guid
	ns.TRP3PlayersChanged()
	r:Log(("the stand-in roleplayer: %s (%s), %d other friendly players up; real answers for the others now"):format(
		rp.name, rp.unit, #players - 1))
	r:Sleep(2)
	local function Others()
		local up = 0
		for i = 2, math.min(#players, 12) do
			local shown = NameRead(players[i])
			if shown > 0.5 then up = up + 1 end
		end
		return up
	end
	local shownOn, words = NameRead(rp)
	local othersOn = Others()
	r:Log(("ticked: the roleplayer's name shown %.2f, %q; %d others up"):format(shownOn, tostring(words), othersOn))
	r:Shot("the stand-in roleplayer's name, TRP3 players ticked", { behind = ns.PlateNameText(rp.plate) or rp.plate })
	r:Set("nameAlwaysTRP3Players", false)
	r:Sleep(2)
	local shownOff = NameRead(rp)
	local othersOff = Others()
	r:Log(("unticked: the roleplayer's name shown %.2f; %d others up"):format(shownOff, othersOff))
	r:Verdict(shownOn > 0.5 and shownOff < 0.5, ("the TRP3 players row brings the roleplayer's name up: %.2f ticked, %.2f unticked")
		:format(shownOn, shownOff))
	r:Verdict(othersOn == othersOff, ("no other name comes up with it: %d others up ticked, %d unticked"):format(othersOn,
		othersOff))
	StubOff()
	if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r.cineAllowed = nil
end

local BAR_FORCE = "addon:trp3TargetBar" -- (its row's force key: its group)

-- (A frame's name for the log: its global name, else its debug name.)
local function FrameName(frame)
	local name = frame.GetName and frame:GetName()
	if name then return name end
	local ok, debug = pcall(frame.GetDebugName, frame)
	return ok and tostring(debug) or tostring(frame)
end
-- (Some game frames' rects are secret on Forever, run q7a70: those can't be
-- compared, so they're left out.)
local function Overlaps(a, b)
	local al, ab, aw, ah = a:GetScaledRect()
	local bl, bb, bw, bh = b:GetScaledRect()
	if not (al and bl) then return false end
	if issecretvalue then
		for _, v in ipairs({ al, ab, aw, ah, bl, bb, bw, bh }) do
			if issecretvalue(v) then return false end
		end
	end
	return al < bl + bw and bl < al + aw and ab < bb + bh and bb < ab + ah
end

-- Run qfcfe: its target bar's row read alpha 0 (effective) while hidden, yet
-- the box was in the hidden shot (121026_194101). Hides the row as the addon
-- test does and lists every frame still drawn over the bar's spot.
local function BarHide(r)
	local bar = rawget(_G, "TRP3_TargetFrame")
	if type(bar) ~= "table" then return r:Fail("no TRP3_TargetFrame") end
	if not bar:IsShown() then
		r:WaitFor("Target yourself (your Target Self key, F1): Total RP 3's bar shows over your target", {
			seconds = 30, check = function() return bar:IsShown() or nil end })
	end
	if not bar:IsShown() then return r:Skip("its target bar isn't up: nothing to hide") end
	ns.db.frameForce = ns.db.frameForce or {}
	-- (Its force key is its group, "addon:<key>", as the addon test's: run
	-- q6a85 used the bare key and hid nothing.)
	r:Keep("trp3BarForce", ns.db.frameForce[BAR_FORCE] or false)
	local function Line(what)
		local glance = rawget(_G, "TRP3_GlanceBar")
		local button = rawget(_G, "TRP3_TargetFrameButton1")
		r:Log(("%s: bar shown %s visible %s alpha %.2f effective %.2f; glance parent %s effective %s; button 1 effective %s"):format(
			what, tostring(bar:IsShown()), tostring(bar:IsVisible()), bar:GetAlpha(), bar:GetEffectiveAlpha(),
			glance and FrameName(glance:GetParent()) or "none", glance and ("%.2f"):format(glance:GetEffectiveAlpha()) or "none",
			button and ("%.2f"):format(button:GetEffectiveAlpha()) or "none"))
	end
	-- (Its row on for the step, as the addon kit does: a newly installed
	-- addon's rows start off, so a hide alone did nothing in run q7a70.)
	if ns.IsAddonFramesOn and not ns.IsAddonFramesOn("trp3TargetBar") then
		local was = ns.db.addonFrames.trp3TargetBar
		r:Keep("trp3BarRowWas", was == nil and "unset" or was)
		ns.db.addonFrames.trp3TargetBar = true
		if ns.BuildManagedList then ns.BuildManagedList() end
		r:Log("its target bar's row on for the step (off till now)")
		r:Sleep(1)
	end
	Line("before")
	ns.db.frameForce[BAR_FORCE] = "hide"
	ns.RefreshFrameForce()
	r:Sleep(2)
	Line("hidden")
	-- (Everything drawn over its spot now: visible, not see-through.)
	local drawn, frame = {}, EnumerateFrames()
	while frame do
		if frame ~= bar and frame:IsVisible() and frame:GetEffectiveAlpha() > 0.05 and Overlaps(frame, bar) then
			drawn[#drawn + 1] = ("%s (alpha %.2f, %s, parent %s)"):format(FrameName(frame), frame:GetEffectiveAlpha(),
				tostring(frame:GetFrameStrata()), frame:GetParent() and FrameName(frame:GetParent()) or "none")
		end
		frame = EnumerateFrames(frame)
	end
	r:Log(("%d frame(s) drawn over its spot: %s"):format(#drawn, table.concat(drawn, "; ", 1, math.min(#drawn, 20))))
	r:Shot("its target bar's row hidden (the box should be gone)")
	local trp3 = 0
	for _, line in ipairs(drawn) do if line:find("TRP3") then trp3 = trp3 + 1 end end
	r:Verdict(bar:GetEffectiveAlpha() < 0.05, ("its target bar at alpha %.2f with its row hidden"):format(bar:GetEffectiveAlpha()))
	r:Verdict(trp3 == 0, ("no Total RP 3 frame still drawn over its spot: %d"):format(trp3))
	ns.db.frameForce[BAR_FORCE] = nil
	ns.RefreshFrameForce()
	r:Sleep(1)
	Line("back")
	r:Verdict(bar:GetEffectiveAlpha() > 0.5, ("its target bar comes back: alpha %.2f"):format(bar:GetEffectiveAlpha()))
end

-- (Support/TotalRP3.lua's hold on a name TRP3 colors, off for the before half.)
local blink = {}
local function BlinkOff()
	ns.trp3NameHoldOff = nil
	if blink.watch then blink.watch:SetScript("OnUpdate", nil) end
	local trp, unit, plate = rawget(_G, "TRP3_BlizzardNamePlates"), blink.unit, blink.plate
	blink.unit, blink.plate = nil, nil
	if not (trp and unit) then return false end
	pcall(trp.SetUnitDisplayInfo, trp, unit, nil)
	pcall(trp.UpdateNamePlate, trp, plate)
	return true
end
local function AlphaOf(region)
	local ok, alpha = pcall(region.GetAlpha, region)
	if not ok or (issecretvalue and issecretvalue(alpha)) then return nil end
	return alpha
end

local function Blink(r)
	local trp, api = rawget(_G, "TRP3_BlizzardNamePlates"), rawget(_G, "TRP3_API")
	if not (ns.TRP3_NAMES_ON and trp and api) then return r:Skip("no Total RP 3 nameplates here") end
	if InCombatLockdown() then return r:Skip("in a fight: plate settings can't change") end
	r.cineAllowed = true
	r:Keep("cineWas", ns.IsCineModeOn and ns.IsCineModeOn() or false)
	if ns.IsCineModeOn and not ns.IsCineModeOn() then pcall(Cinematic_ToggleCineMode) end
	r:Set("nameAlwaysTRP3Players", true)
	ns.plates.friendWants.at = -math.huge
	r:Sleep(3)
	if #FriendlyPlayerPlates() == 0 then
		r:WaitFor("Waiting for a friendly player near. Hands off", { handsOff = true, seconds = 30,
			check = function() return #FriendlyPlayerPlates() > 0 or nil end })
	end
	local players = FriendlyPlayerPlates()
	local rp, nearest = players[1], math.huge
	for _, each in ipairs(players) do
		local ok, d = pcall(UnitDistanceSquared, each.unit)
		if ok and type(d) == "number" and not (issecretvalue and issecretvalue(d)) and d < nearest then
			rp, nearest = each, d
		end
	end
	if not rp then r.cineAllowed = nil return r:Skip("no friendly player plate near") end
	stub = { wanted = ns.plates.FriendRowWanted, emote = ns.EmoteWantsPlates } -- (StubOff puts the stand-in back)
	ns.trp3PlayerStandIn = rp.guid
	ns.TRP3PlayersChanged()
	r:Sleep(2)
	local held = ns.platePartsKept.held
	local function Dress()
		if not Fresh(rp) then return nil end
		blink.unit, blink.plate = rp.unit, rp.plate
		trp:SetUnitDisplayInfo(rp.unit, { isPlayerUnit = true, isRoleplayUnit = true, name = rp.name,
			shouldColorName = true, color = api.CreateColorFromHexString("fff58cba") })
		trp:UpdateNamePlate(rp.plate)
		return rp.plate.UnitFrame.name
	end
	-- One go: TRP3's update of the plate, then the game's repaint as your mouse
	-- moves: the held name's most alpha at any frame's end, and for how long.
	local function Go(what, ask)
		local name = Dress()
		if not name then r:Skip(what .. ": the stand-in walked off") return nil end
		local updated = AlphaOf(name)
		blink.updated = not ns.trp3NameHoldOff and held[name] == 0 and updated or nil
		r:Log(("%s: our name shown %.2f; the game's name held at %s, after TRP3's own update %s"):format(what,
			(NameRead(rp)), tostring(held[name]), tostring(updated)))
		if held[name] ~= 0 then r:Skip(what .. ": the game's name isn't held at 0 here") return nil end
		r:Sleep(0.7)
		local others = {}
		for _, each in ipairs(FriendlyPlayerPlates()) do
			local other = each.plate.UnitFrame and each.plate.UnitFrame.name
			if other and other ~= name and held[other] == 0 and not rawget(other, "TRP3_overrideColor") then
				others[#others + 1] = other
			end
		end
		local most, up, last, plain, frames = 0, 0, GetTime(), 0, 0
		local atRest = AlphaOf(name)
		blink.watch = blink.watch or CreateFrame("Frame")
		blink.watch:SetScript("OnUpdate", function()
			local now, alpha = GetTime(), AlphaOf(name) or -1
			frames = frames + 1
			if alpha > 0.01 then up = up + now - last end
			-- (A shot of it there and then: r:Shot's 1.5 s wait would miss it.)
			if alpha > 0.5 and most <= 0.5 and Screenshot then Screenshot() end
			if alpha > most then most = alpha end
			for _, other in ipairs(others) do
				if held[other] == 0 then plain = math.max(plain, AlphaOf(other) or 0) end
			end
			last = now
		end)
		local woke = r:WaitFor(ask, { events = { "UPDATE_MOUSEOVER_UNIT" }, seconds = 60,
			filter = function() return ns.Flag(UnitExists("mouseover")) end })
		r:Sleep(1)
		blink.watch:SetScript("OnUpdate", nil)
		local still = rawget(name, "TRP3_overrideColor") ~= nil and Fresh(rp) and rp.plate.UnitFrame.name == name
		r:Log(("%s: woke by %s; at rest %s; the held name's most alpha %.2f, up for %.2f s of %d frames; %d names without " ..
			"TRP3's color, most %.2f; the stand-in still dressed %s"):format(what, tostring(woke), tostring(atRest), most, up,
			frames, #others, plain, tostring(still)))
		if not still then r:Skip(what .. ": the stand-in changed during the go") return nil end
		return most
	end
	local ask = "Move your mouse over a few people near you"
	ns.trp3NameHoldOff = true
	local before = Go("without the fix", ask)
	ns.trp3NameHoldOff = nil
	local after = Go("with the fix", ask .. ", once more")
	BlinkOff()
	StubOff()
	if before then r:Verdict(before > 0.5, ("reproduced: the mouse brings TRP3's name up over ours (%.2f)"):format(before)) end
	if blink.updated then
		r:Verdict(blink.updated < 0.01, ("with the fix, TRP3's own update of the plate leaves it hidden (%.2f)"):format(blink.updated))
	end
	if after then r:Verdict(after < 0.01, ("with the fix it stays hidden (%.2f)"):format(after)) end
	if ns.IsCineModeOn and ns.IsCineModeOn() then pcall(Cinematic_ToggleCineMode) end
	r.cineAllowed = nil
end

ns.TestKit.Define({
	name = "trp3support",
	key = "trp3SupportTest",
	title = "Total RP 3 support",
	about = "its ready recipe, its register's answers, and the Names grid's TRP3 players row on a stand-in roleplayer",
	needs = "out of a fight, near friendly players (a city works)",
	gamepad = false,
	settings = { "duelPlates", "nameAlwaysTRP3Players", "nameAlwaysFriends", "nameKeepFriends", "nameInCitiesFriends",
		"nameGroupFriends", "nameTargetFriendlyFriends", "nameTargetEnemyFriends" },
	cvars = { "nameplateShowFriendlyPlayers", "nameplateShowFriends" },
	files = { "Support/TotalRP3.lua", "Effects.lua", "Plates/PlateParts.lua" },
	putBack = function(extra)
		local said = {}
		if BlinkOff() then said[#said + 1] = "TRP3's color off the stand-in's plate" end
		if StubOff() then said[#said + 1] = "the stand-in roleplayer gone" end
		if extra.trp3BarForce ~= nil and ns.db.frameForce then
			ns.db.frameForce[BAR_FORCE] = extra.trp3BarForce or nil
			if ns.RefreshFrameForce then ns.RefreshFrameForce() end
			said[#said + 1] = "its target bar's row as it was"
		end
		if extra.trp3BarRowWas ~= nil and ns.db.addonFrames then
			if extra.trp3BarRowWas == "unset" then ns.db.addonFrames.trp3TargetBar = nil
			else ns.db.addonFrames.trp3TargetBar = extra.trp3BarRowWas end
			if ns.BuildManagedList then ns.BuildManagedList() end
			said[#said + 1] = "its target bar's row off again"
		end
		if extra.cineWas ~= nil and ns.IsCineModeOn and Cinematic_ToggleCineMode
			and (ns.IsCineModeOn() and true or false) ~= (extra.cineWas == true) then
			pcall(Cinematic_ToggleCineMode)
			said[#said + 1] = "CineMode as it was"
		end
		return table.concat(said, ", ")
	end,
	steps = {
		-- (Total RP 3 alone with Cinematic for the run, as the addon kit does,
		-- only when it isn't loaded: your addon list back at the end.)
		{ key = "solo", title = "Total RP 3 loaded", run = function(r)
			if ns.AddonUp("totalRP3") then return r:Log("Total RP 3 already loaded") end
			if not ns.SoloAddons then return r:Skip("no solo here") end
			ns.SoloAddons("totalRP3", true)
			CinematicDB.trp3SupportSolo = true
			r:Log("solo for Total RP 3: " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for Total RP 3 alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "ready", title = "its toolbar and target bar up", run = function(r) r:AddonReady("totalRP3") end },
		{ key = "api", title = "its register's answers, and their cost", handsOff = true, run = Api },
		{ key = "showin", title = "a stand-in roleplayer near you: plates held, the name up only with the row",
			handsOff = true, seconds = 40, run = ShowIn },
		{ key = "barhide", title = "its target bar's row hidden: nothing of it left on screen", handsOff = true,
			seconds = 20, run = BarHide },
		{ key = "blink", title = "TRP3's name over ours as the mouse moves, without and with the fix", run = Blink },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.trp3SupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.trp3SupportSolo = nil
			ns.SoloAddons("off", true)
			r:Log("addon list put back")
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
