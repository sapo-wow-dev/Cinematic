-- /cine debug caves: the Vignette's Caves (Atmosphere/Caves.lua) and Screen Effects' new Show in, in the real game. Offline
-- (Tools/offline/caves.lua) has their rules; this has what only the game knows: what it calls a cave as you walk in, and
-- the names its caves have. Steps:
--   1 names   every area name the game has, for our own list of caves (hands off): CinematicDB.caveAreaDump
--   2 page    Screen Effects with Vignette open: Caves on, Always, then When...: clicked, shots (hands off)
--   3 in      you walk into a cave: each change of what the game says, and the edges go darker
--   4 out     you walk out: back to your strength
-- The cave's name goes on our list for the run alone, so the walk proves the real fade before the list is made.
-- Into CinematicDB.cavesTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local ROW = "effect:vignette"
local YOURS, CAVES = 0.1, 0.5 -- (far enough apart to see in a shot)

local function Text(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end
local function Flag(fn) return fn and ns.Flag(fn()) and true or false end
local function Drawn() return ns.tintDrawn and ns.tintDrawn.vignette or 0 end
local function Near(a, b) return math.abs(a - b) < 0.02 end
local function Place()
	local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	return ("sub %q, minimap %q, zone %q, indoors %s, outdoors %s, resting %s, map %s"):format(Text(GetSubZoneText()),
		Text(GetMinimapZoneText()), Text(GetRealZoneText()), tostring(Flag(IsIndoors)), tostring(Flag(IsOutdoors)),
		tostring(Flag(IsResting)), Text(map))
end

-- Each change of the place and each zone event, and the vignette's path, while a walk is on.
local watch
local eye = CreateFrame("Frame")
eye:SetScript("OnEvent", function(_, event)
	if watch and #watch.seen < 80 then
		watch.seen[#watch.seen + 1] = ("%.2f s event %s"):format(GetTime() - watch.at, event)
	end
end)
local function Watch()
	watch = { at = GetTime(), next = 0, seen = {}, path = {} }
	for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do eye:RegisterEvent(event) end
	eye:SetScript("OnUpdate", function()
		local w, t = watch, GetTime()
		if not w or t < w.next then return end
		w.next = t + 0.1
		local place = Place()
		if place ~= w.place and #w.seen < 80 then
			w.place = place
			w.seen[#w.seen + 1] = ("%.2f s %s"):format(t - w.at, place)
		end
		local drawn = ("%.2f"):format(Drawn())
		if drawn ~= w.path.last and #w.path < 80 then
			w.path.last = drawn
			w.path[#w.path + 1] = ("%s@%.1f"):format(drawn, t - w.at)
		end
	end)
end
local function StopWatch(r, what)
	eye:SetScript("OnUpdate", nil)
	eye:UnregisterAllEvents()
	local w = watch
	watch = nil
	if not (w and r) then return end
	for _, line in ipairs(w.seen) do r:Log(what .. ": " .. line) end
	r:Log(what .. ", the vignette's path: " .. table.concat(w.path, " "))
end

-- The settings every step needs, whatever yours are.
local function Setup(r)
	if not (ns.caves and ns.CardShowIn) then r:Skip("Atmosphere isn't loaded") return false end
	for key, value in pairs({ visualEffects = true, screenEffectsPage = true, vignette = true, vignetteAlways = true,
		vignetteStrength = YOURS, vignetteCavesOn = true, vignetteCaves = CAVES }) do r:Set(key, value) end
	ns.db.frameRules = ns.db.frameRules or {}
	if ns.db.frameRules[ROW] ~= nil then
		r:Keep("rule", ns.db.frameRules[ROW])
		ns.db.frameRules[ROW] = nil
	end
	ns.BumpSettings()
	ns.RefreshTint()
	return true
end
local function Settle(r, want, seconds)
	local till = GetTime() + seconds
	while not Near(Drawn(), want) and GetTime() < till do r:Sleep(0.2) end
	return Near(Drawn(), want)
end

local cave, listed -- the name of the one you walked into; on our list already
ns.TestKit.Define({
	name = "caves",
	key = "cavesTest",
	title = "Darker in caves",
	about = "the screen's edges go darker as you walk into a cave, and back as you leave",
	needs = "Stand outside a cave or mine in the open world you can walk into, not in a fight",
	gamepad = false,
	files = { "Atmosphere/Caves.lua", "Atmosphere/Tint.lua", "Atmosphere/VisualsPages.lua", "UI/ShowKit.lua" },
	putBack = function(extra)
		StopWatch()
		if cave and not listed and ns.caves then ns.caves.Names()[cave] = nil end
		cave = nil
		if extra and extra.rule ~= nil and ns.db.frameRules then ns.db.frameRules[ROW] = extra.rule end
		if ns.BumpSettings then ns.BumpSettings() end
		if ns.RefreshTint then ns.RefreshTint() end
	end,
	steps = {
		{ key = "names", proven = "run 1 (q3e8e): 1421 names kept", title = "the game's area names", run = function(r)
			if not (C_Map and C_Map.GetAreaInfo) then r:Fail("no C_Map.GetAreaInfo") return end
			local lines, part, count = {}, {}, 0
			for id = 1, 40000 do
				local name = C_Map.GetAreaInfo(id)
				if name and name ~= "" then
					count = count + 1
					part[#part + 1] = id .. "=" .. name
					if #part == 60 then
						lines[#lines + 1] = table.concat(part, "|")
						part = {}
					end
				end
				if id % 2500 == 0 then r:Sleep(0.05) end
			end
			if #part > 0 then lines[#lines + 1] = table.concat(part, "|") end
			CinematicDB.caveAreaDump = { client = ns.isRetail and "retail" or "forever", locale = GetLocale(),
				build = select(2, GetBuildInfo()), lines = lines }
			r:Verdict(count > 1000, ("area names kept: %d"):format(count))
		end },
		{ key = "page", proven = "run 1 (q3e8e): 7 passes and its shot", title = "its page", run = function(r)
			if not Setup(r) then return end
			ns.OpenOptions("Screen Effects")
			r:Sleep(1)
			local P = ns.cardPages and ns.cardPages["Screen Effects"]
			local line = P and P.controls["row:" .. ROW]
			if not line then r:Fail("Screen Effects isn't open, or has no Show in") return end
			local owner = line.list.owner
			P.Layout() -- (as the settings are now: its arrow is there only with Vignette on)
			if owner.list.open ~= owner then owner:Click() end
			r:Sleep(0.5)
			if owner.list.open ~= owner then r:Fail("a click on Vignette didn't open it") return end
			local answer, slider = owner.body.answer, P.controls.vignetteCaves
			r:Verdict(slider:IsVisible() and slider:GetEffectiveAlpha() > 0.9, "the Caves slider is seen")
			r:Verdict(answer.line:IsVisible() and answer.line:GetEffectiveAlpha() > 0.9, "Show in is seen")
			r:Shot("Vignette open, Always", { behind = SettingsPanel })
			local on = P.controls.vignetteCavesOn
			on:Click()
			r:Sleep(0.3)
			r:Verdict(ns.db.vignetteCavesOn == false and not slider:IsShown(), ("its switch clicked off (%s): the slider gone (%s)"):format(
				tostring(ns.db.vignetteCavesOn), tostring(slider:IsShown())))
			on:Click()
			r:Sleep(0.3)
			r:Verdict(ns.db.vignetteCavesOn == true and slider:IsVisible(), "clicked on: back")
			for _, button in ipairs(answer.line.bar.buttons) do
				if button.value == "when" then button:Click() end
			end
			r:Sleep(0.5)
			r:Verdict(ns.db.vignetteAlways == false and answer.combat:IsVisible() and answer.places:IsVisible(),
				"When... clicked: the two rows of choices")
			-- (Each chip inside the card, none over another.)
			local right, bad, shown = P.cards[1].frame:GetRight(), {}, {}
			for _, part in ipairs({ answer.combat, answer.places }) do
				for _, chip in ipairs(part.chips) do
					if chip:IsVisible() then
						shown[#shown + 1] = chip
						if chip:GetRight() > right - 4 then bad[#bad + 1] = chip.searchLabel .. " past the card" end
					end
				end
			end
			for i, a in ipairs(shown) do
				for j = i + 1, #shown do
					local b = shown[j]
					if a:GetLeft() < b:GetRight() - 0.5 and b:GetLeft() < a:GetRight() - 0.5
						and a:GetBottom() < b:GetTop() - 0.5 and b:GetBottom() < a:GetTop() - 0.5 then
						bad[#bad + 1] = a.searchLabel .. " over " .. b.searchLabel
					end
				end
			end
			r:Verdict(#shown == 10 and #bad == 0, ("%d choices, none over another or past the card %s"):format(#shown,
				table.concat(bad, "; ")))
			for _, button in ipairs(answer.line.bar.buttons) do
				if button.value == "always" then button:Click() end
			end
			r:Sleep(0.3)
			r:Verdict(ns.db.vignetteAlways == true, "Always clicked: back")
			ns.TestKit.CloseSettings()
		end },
		{ key = "in", proven = "run 1 (q3e8e): Skulk Rock, 0.25 to 0.66 in 2.1 s", title = "into a cave", run = function(r)
			if not Setup(r) then return end
			if not Steps.Cine(r, true) then return end
			r:Log("start: " .. Place())
			local yours, caves = ns.VignetteAlpha(YOURS), ns.VignetteAlpha(CAVES)
			local inside = Flag(IsIndoors)
			if not inside then
				r:Verdict(Settle(r, yours, 6), ("outside: your strength drawn (%.2f of %.2f)"):format(Drawn(), yours))
				r:Shot("outside")
			end
			Watch()
			if not inside then
				-- (Its button too: a cave the game doesn't call indoors is an answer, not a wait for ever.)
				local how = r:WaitFor("Walk well into the cave, then stop.", { buttons = { "I'm in the cave" },
					check = function() return Flag(IsIndoors) and not Flag(IsResting) and "indoors" end })
				r:Log("inside by: " .. tostring(how))
			end
			r:Sleep(2)
			local name = GetSubZoneText()
			r:Log("in the cave: " .. Place())
			r:Verdict(Flag(IsIndoors), "the game calls it indoors")
			if (issecretvalue and issecretvalue(name)) or not name or name == "" then
				StopWatch(r, "in")
				r:Fail("this cave has no name of its own here: our list can't have it")
				return
			end
			cave, listed = name, ns.caves.Names()[name] == true
			r:Log(("%s is %s our list"):format(name, listed and "on" or "not on"))
			ns.caves.Names()[name] = true
			local from = GetTime()
			local there = Settle(r, caves, 8)
			r:Verdict(there, ("%s: the caves' strength drawn (%.2f of %.2f) after %.1f s"):format(name, Drawn(), caves, GetTime() - from))
			StopWatch(r, "in")
			r:Shot("in the cave")
		end },
		{ key = "out", proven = "run 1 (q3e8e): 0.66 back to 0.25 in 2 s", title = "back outside", run = function(r)
			if not Setup(r) then return end
			if not cave then r:Skip("no cave from the step before") return end
			if not Steps.Cine(r, true) then return end
			local yours = ns.VignetteAlpha(YOURS)
			Watch()
			r:WaitFor("Walk back out of the cave, then stop.", { check = function() return not Flag(IsIndoors) and "outside" end })
			r:Log("outside: " .. Place())
			r:Verdict(Settle(r, yours, 8), ("back to your strength (%.2f of %.2f)"):format(Drawn(), yours))
			r:Sleep(2)
			r:Verdict(Near(Drawn(), yours), ("still there 2 s on (%.2f)"):format(Drawn()))
			StopWatch(r, "out")
			Steps.Cine(r, false)
		end },
	},
})
