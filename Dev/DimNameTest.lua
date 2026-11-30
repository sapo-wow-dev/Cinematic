-- /cine debug dimname [steps]: one run checking the Action Bar Style page's
-- Opacity and the Unit Frames page's Name background (a player's two asks,
-- 2026-11-18), in the game. A kit test (Dev/TestKit.lua), timed steps;
-- each acts, takes a screenshot (named in the log) and logs what it found:
--   1 CineMode off, buttons at 50%: each bar's first button's alpha;
--   2 back to 100%: the game's alpha back;
--   3 circle portrait, Name background Auto: the strip hidden;
--   4 Custom purple, you Tab to someone new: the color held;
--   5 The game's: its color back;
--   6 Hidden;
--   7 50% with CineMode on, you hit a dummy: the buttons' and bars' alpha in
--     the fight (last: a fight carried on into the next steps skipped them).
-- What it changes is put back at the end, and at the next login if a /reload
-- cuts it short (the kit's undo). Into CinematicDB.dimNameLog. Dev copy only
-- (CinematicDev.toc).
local _, ns = ...

local SETUP, STEP, WAIT = 10, 12, 4 -- seconds: before the first step, a step's usual length, before it acts

local SETTINGS = { "abStyle", "abAlpha", "styleTheme", "styleOver_unitPartTargetNameBack",
	"styleOver_unitPartFocusNameBack", "ufStyle", "ufOwn_TARGET", "ufOwn_FOCUS", "ufShape", "ufNameBack",
	"ufNameBackR", "ufNameBackG", "ufNameBackB" }

local function Plain(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end

local function Refresh()
	if ns.RefreshActionBarStyle then ns.RefreshActionBarStyle() end
	if ns.RefreshUnitStyle then ns.RefreshUnitStyle() end
end
local function CineOn() return ns.lastCinematic and true or false end
local function CineMode(r, on)
	r:Keep("cineWas", CineOn())
	if CineOn() == on then return end
	if Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
end

-- Each bar's first button: its alpha, its bar's, what it shows as.
local BUTTONS = { "ActionButton1", "MultiBarBottomLeftButton1", "MultiBarBottomRightButton1", "MultiBarRightButton1",
	"MultiBar5Button1", "PetActionButton1", "StanceButton1" }
local function Buttons()
	local list = {}
	local function Add(name, button)
		if not button then return end
		local parent = button:GetParent()
		list[#list + 1] = ("%s %s (bar %s, on screen %s, shown %s)"):format(name, Plain(button:GetAlpha()),
			parent and Plain(parent:GetEffectiveAlpha()) or "-", Plain(button:GetEffectiveAlpha()),
			tostring(button:IsVisible()))
	end
	for _, name in ipairs(BUTTONS) do Add(name, _G[name]) end
	local pad = _G.GamepadMainActionBarFrame
	if pad and type(pad.actionButtons) == "table" then Add("gamepad 1", pad.actionButtons[1]) end
	return ("%s || in fight %s, CineMode %s"):format(table.concat(list, "; "), tostring(InCombatLockdown()),
		tostring(ns.lastCinematic and true or false))
end

-- The target's (and focus's) name strip: shown, alpha, color, what we hold.
local function Strips()
	local list = {}
	for _, name in ipairs({ "TargetFrame", "FocusFrame" }) do
		local frame = _G[name]
		local strip, cleared, tint = ns.UnitNameStrip(frame) -- (a plain call: "a and f()" keeps only its first value)
		if strip then
			local r, g, b = strip:GetVertexColor()
			-- (A texture has no GetEffectiveAlpha: its own times its frame's.)
			local holder = strip:GetParent()
			local alpha, frameAlpha = strip:GetAlpha(), holder and holder:GetEffectiveAlpha()
			local onScreen = (Plain(alpha) ~= "secret" and Plain(frameAlpha) ~= "secret" and frameAlpha)
				and alpha * frameAlpha or nil
			list[#list + 1] = ("%s strip shown %s alpha %s on screen %s color %s %s %s, ours: cleared %s tint %s"):format(name,
				Plain(strip:IsVisible()), Plain(alpha), Plain(onScreen), Plain(r), Plain(g),
				Plain(b), Plain(cleared), tint and ("%s %s %s"):format(Plain(tint[1]), Plain(tint[2]), Plain(tint[3])) or "none")
		elseif frame then
			list[#list + 1] = name .. ": no strip found"
		end
	end
	local view = ns.UnitStyleView and ns.UnitStyleView("TARGET")
	return ("target %s (%s); %s || page on %s, nameBack %s, shape %s, override %s"):format(
		Plain(UnitName("target")), Plain(UnitReaction and UnitReaction("player", "target")),
		table.concat(list, "; "), tostring(ns.StyleOn and ns.StyleOn("ufStyle")), tostring(view and view.ufNameBack),
		tostring(view and view.ufShape), tostring(ns.StyleOverride and ns.StyleOverride("unitPartTargetNameBack")))
end
-- (The player's setup: the game's frames, no theme, a round portrait. A theme
-- draws its own band behind the name and hides the game's strip by the Overrides
-- tab: under one, every step looked the same, 2026-11-18 on Forever.)
local function NameBack(r, mode)
	r:Set("styleTheme", "game")
	r:Set("styleOver_unitPartTargetNameBack", false)
	r:Set("styleOver_unitPartFocusNameBack", false)
	r:Set("ufStyle", true)
	r:Set("ufOwn_TARGET", false)
	r:Set("ufOwn_FOCUS", false)
	r:Set("ufShape", "circle")
	r:Set("ufNameBack", mode)
	r:Set("ufNameBackR", 0.6)
	r:Set("ufNameBackG", 0.1)
	r:Set("ufNameBackB", 0.8)
	Refresh()
end

local STEPS = {
	{ key = "half", say = "CineMode turns off and your ACTION BUTTONS go HALF see-through. Just watch: hands off.",
		act = function(r)
			CineMode(r, false)
			r:Set("abStyle", true)
			r:Set("abAlpha", 0.5)
			Refresh()
			return "opacity 50%"
		end,
		after = Buttons },
	{ key = "full", say = "The action buttons go back to FULL. Just watch: hands off.",
		act = function(r)
			r:Set("abAlpha", 1)
			Refresh()
			return "opacity 100%"
		end,
		after = Buttons },
	{ key = "auto", seconds = 16, say = "TARGET an NPC who has a colored strip behind their " ..
		"name (any mob or vendor). Your target's portrait goes ROUND and the strip should go away.",
		act = function(r)
			NameBack(r, "auto")
			return "circle, Auto"
		end,
		shotAt = 11,
		after = Strips },
	{ key = "custom", seconds = 16, say = "The strip turns PURPLE. After the screenshot, press TAB to " ..
		"target someone else: it should stay purple.",
		act = function(r)
			NameBack(r, "custom")
			return "Custom purple"
		end,
		shotAt = 11,
		after = Strips },
	{ key = "game", say = "The strip goes back to the GAME'S color (red, yellow or green). Just watch: hands off.",
		act = function(r)
			NameBack(r, "game")
			return "the game's"
		end,
		after = Strips },
	{ key = "hide", say = "The strip is HIDDEN. Just watch: hands off.",
		act = function(r)
			NameBack(r, "hide")
			return "hidden"
		end,
		after = Strips },
	{ key = "fight", seconds = 35, fightShot = true, say = "CineMode turns on, buttons at half. ATTACK the " ..
		"training dummy now so your bars come up, and KEEP HITTING it until the step's done.",
		act = function(r)
			r:Set("abAlpha", 0.5)
			Refresh()
			CineMode(r, true)
			return "opacity 50%, CineMode on"
		end,
		shotAt = 30,
		after = Buttons },
}

-- One timed step: get ready, act, a shot (a fight step's a few seconds into
-- the fight), then what it found, read near its end.
local function Step(step)
	return function(r)
		local length = step.seconds or STEP
		local began = GetTime()
		r:Sleep(WAIT)
		local acted
		if InCombatLockdown() then
			acted = "skipped: in a fight"
		else
			local ok, result = pcall(step.act, r)
			acted = ok and tostring(result) or ("error: " .. tostring(result))
		end
		r:Log(acted)
		if acted:find("^skipped") then return r:Skip(acted) end
		local shotAt = step.shotAt or (length - 5)
		local fightAt
		if step.fightShot then
			-- (Its shot and reading a few seconds into the fight.)
			r:WaitFor(nil, { check = function()
				local into = GetTime() - began
				return into >= shotAt or (InCombatLockdown() and into >= WAIT + 4)
			end })
			fightAt = GetTime() - began
		else
			r:Sleep(math.max(0, shotAt - (GetTime() - began)))
		end
		r:Shot(step.key)
		local readAt = fightAt and (fightAt + 2) or (length - 1.5)
		r:Sleep(math.max(0, readAt - (GetTime() - began)))
		local ok, found = pcall(step.after)
		r:Log(("found %s; %s"):format(acted, ok and tostring(found) or ("error: " .. tostring(found))))
		r:Sleep(math.max(0, length - (GetTime() - began)))
	end
end

ns.TestKit.Define({
	name = "dimname",
	key = "dimName",
	title = "Opacity and name background",
	about = "Action Bar Style's Opacity and Unit Frames' Name background, CineMode off and on, in a fight",
	needs = "Out of a fight, near a training dummy (and an NPC with a colored name strip)",
	cineMode = true, -- (it switches CineMode itself)
	settings = SETTINGS,
	files = { "Style/ActionBarStyle.lua", "Style/UnitStyle.lua" },
	context = function()
		local IsLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
		return ("Dominos/Masque %s"):format(tostring(IsLoaded("Dominos") or IsLoaded("Masque")))
	end,
	setup = function(r)
		if not (ns.RefreshActionBarStyle and ns.RefreshUnitStyle and ns.UnitNameStrip) then
			r:Fail("the Action Bars or Unit Frames page isn't loaded")
			return ns.TestKit.Finish(r, false)
		end
		-- (Caught: an error here left the run half started, and the next try only stopped it.)
		for _, Read in ipairs({ Buttons, Strips }) do
			local ok, result = pcall(Read)
			r:Log("before: " .. (ok and tostring(result) or ("error: " .. tostring(result))))
		end
		r:Prompt("Hands off for now: it starts in a moment (somewhere calm, out of a fight, near something you can"
			.. " attack, a training dummy is best). Some steps ask you to do one thing.", ("Starts in %d s"):format(SETUP),
			SETUP, nil, true)
		r:Sleep(SETUP)
	end,
	-- (The kit puts the settings back first; then they're applied, and CineMode as it was.)
	putBack = function(extra)
		Refresh()
		local said = { "bars and frames refreshed" .. (InCombatLockdown() and " (buttons after the fight)" or "") }
		local was = extra.cineWas
		if was ~= nil and was ~= "<nil>" then
			local function Back()
				if CineOn() ~= was and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
			end
			-- (At the login after a cut-off run: once CineMode has settled.)
			if ns.TestKit.Running() then Back() else C_Timer.After(3, Back) end
			said[#said + 1] = "CineMode " .. (was and "on" or "off") .. " as it was"
		end
		return table.concat(said, ", ")
	end,
	-- (Each step's say is STEPS' words, on the box as it starts, with its length.)
	steps = {
		{ key = "half", title = "CineMode off, buttons at 50%", say = STEPS[1].say, seconds = STEP, handsOff = true,
			run = Step(STEPS[1]) },
		{ key = "full", title = "buttons back to 100%", say = STEPS[2].say, seconds = STEP, handsOff = true,
			run = Step(STEPS[2]) },
		{ key = "auto", title = "circle portrait, Name background Auto: you target an NPC", say = STEPS[3].say,
			seconds = STEPS[3].seconds, run = Step(STEPS[3]) },
		{ key = "custom", title = "Custom purple: you Tab to someone new", say = STEPS[4].say,
			seconds = STEPS[4].seconds, run = Step(STEPS[4]) },
		{ key = "game", title = "the game's color", say = STEPS[5].say, seconds = STEP, handsOff = true,
			run = Step(STEPS[5]) },
		{ key = "hide", title = "Hidden", say = STEPS[6].say, seconds = STEP, handsOff = true, run = Step(STEPS[6]) },
		{ key = "fight", title = "50% with CineMode on: you hit a dummy", say = STEPS[7].say,
			seconds = STEPS[7].seconds, run = Step(STEPS[7]) },
	},
})
