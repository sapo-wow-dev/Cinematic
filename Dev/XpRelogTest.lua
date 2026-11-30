-- /cine debug xprelog: does a relog (out to character select and back in,
-- no game restart) change the font the game draws its floating text in (the
-- "XP: 58" over you, and its damage numbers: one font, DAMAGE_TEXT_FONT)?
-- We only ever tested /reload, which keeps the font from the game's start.
-- A player saw XP text come back "sometimes after a relog" (2026-11-20).
-- A kit test (Dev/TestKit.lua), three steps:
--   1 now:    you kill one enemy; screenshots of the XP text as the game
--             draws it now (the font from the game's start, or last login).
--   2 relog:  the test sets the OTHER font (blank if it's the game's, the
--             game's if it's blank) for that one login only, at the addon's
--             load, after each addon loads and at login (as Core does).
--             You log out to character select and back in (the kit picks up
--             at step 3 after the login).
--   3 after:  you kill one more enemy; screenshots again. XP text changed
--             between 1 and 3 = the game reads the font at each login, so
--             the "needs a full restart" note is wrong for relogs.
-- Into CinematicDB.xpRelogTestLog; the screenshots are named in it, and I
-- read them. The next login after the test uses your settings again (its
-- worldTextLive put back by the kit). Dev copy only.
local ADDON_NAME, ns = ...

local BLANK = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Fonts\\Blank.ttf"
local SHOT_TIMES = { 0.3, 1.0 } -- seconds after the XP comes in

local function Saved() return CinematicDB and CinematicDB.xpRelogTest end
local function IsBlank(font)
	return type(font) == "string" and font:lower() == BLANK:lower()
end
local function FontName(font)
	if IsBlank(font) then return "blank (ours)" end
	return tostring(font)
end
local function CVar(name)
	local value = GetCVar and GetCVar(name)
	return value == nil and "-" or tostring(value)
end

-- Everything that decides the font, as a line.
local function State(r, label)
	local db = ns.db or {}
	r:Log(("%s: DAMAGE_TEXT_FONT %s; game's own %s; Core's blank %s; hideWorldText %s, combatTextStyle %s,"
		.. " styleGeneral %s, worldTextLive %s; damage numbers %s/%s, enableFloatingCombatText %s;"
		.. " level %s of %s, CineMode %s"):format(label, FontName(DAMAGE_TEXT_FONT), tostring(ns.gameDamageTextFont),
		tostring(ns.blankWorldFont ~= nil), tostring(db.hideWorldText), tostring(db.combatTextStyle),
		tostring(db.styleGeneral), tostring(db.worldTextLive), CVar("floatingCombatTextCombatDamage"),
		CVar("floatingCombatTextCombatDamage_v2"), CVar("enableFloatingCombatText"), tostring(UnitLevel("player")),
		tostring(GetMaxPlayerLevel and GetMaxPlayerLevel()), tostring(ns.IsCineModeOn and ns.IsCineModeOn())))
end

-- Waits (no time limit) for the next XP gain, then takes the shots.
local function KillAndShoot(r, step, prompt)
	r:WaitFor(prompt, { events = { "PLAYER_XP_UPDATE" } })
	r:Log(("XP came in (step %d): %d now"):format(step, UnitXP("player") or -1))
	State(r, ("step %d at the kill"):format(step))
	local waited = 0
	for _, delay in ipairs(SHOT_TIMES) do
		r:Sleep(delay - waited)
		waited = delay
		r:Shot(("step %d, %.1f s after the XP"):format(step, delay))
	end
	Saved()["shot" .. step] = true
end

-- After the test's login: the other font, set at every point Core sets its own.
local hook = CreateFrame("Frame")
hook:RegisterEvent("ADDON_LOADED")
hook:RegisterEvent("PLAYER_LOGIN")
hook:RegisterEvent("PLAYER_ENTERING_WORLD")
hook:SetScript("OnEvent", function(self, event, arg1, arg2)
	local saved = Saved()
	if not (saved and saved.stage == "relog") then
		if event == "PLAYER_ENTERING_WORLD" then self:UnregisterAllEvents() end
		return
	end
	if event ~= "PLAYER_ENTERING_WORLD" then
		DAMAGE_TEXT_FONT = saved.flipTo
		return
	end
	self:UnregisterAllEvents()
	DAMAGE_TEXT_FONT = saved.flipTo
	saved.stage = "after"
	saved.login = ("logged in again: initial login %s, reloading UI %s%s"):format(tostring(arg1), tostring(arg2),
		arg2 and " (a /reload, not a relog: this still tells whether a /reload reads the font)" or "")
end)

ns.TestKit.Define({
	name = "xprelog",
	key = "xpRelogTest",
	title = "XP text after a relog",
	about = "whether a relog changes the floating text font (XP text): a kill, a relog, a kill",
	needs = "A character below the top level, near enemies that give XP; a relog (character select and back)",
	settings = { "worldTextLive" },
	cvars = { "floatingCombatTextCombatDamage", "floatingCombatTextCombatDamage_v2", "enableFloatingCombatText" },
	files = { "Core.lua", "Dev/XpRelogTest.lua" },
	putBack = function()
		if not Saved() then return "nothing of its own to put back" end
		CinematicDB.xpRelogTest = nil
		return "the test's font left for this login only (a relog puts yours back)"
	end,
	steps = {
		{ key = "now", title = "XP text now", run = function(r)
			local level, top = tonumber((UnitLevel("player"))), GetMaxPlayerLevel and tonumber((GetMaxPlayerLevel()))
			if level and top and level >= top then
				CinematicDB.xpRelogTest = nil
				return r:Skip("you're at the top level, so no XP text shows: try a lower character")
			end
			local before = DAMAGE_TEXT_FONT
			CinematicDB.xpRelogTest = { stage = "now", before = before,
				flipTo = IsBlank(before) and (ns.gameDamageTextFont or "Fonts\\FRIZQT__.TTF") or BLANK }
			-- (Its login notes the font Core set, not the test's: put back by the kit.)
			r:Set("worldTextLive", ns.db.worldTextLive)
			State(r, "before")
			KillAndShoot(r, 1, "Kill one enemy that gives XP. Just that.")
		end },
		{ key = "relog", title = "the other font, at the next login", run = function(r)
			local saved = Saved()
			if not saved then return r:Skip("step 1 didn't run (top level, or left out)") end
			saved.stage = "relog"
			r:Log(("next login draws in %s"):format(FontName(saved.flipTo)))
			r:SaveResume() -- (the login picks up at step 3)
			r:WaitFor("Log out to character select and log back in (not /reload). The test carries on by itself.",
				{ check = function() return false end })
		end },
		{ key = "after", title = "XP text after the relog", run = function(r)
			local saved = Saved()
			if not (saved and saved.stage == "after") then
				return r:Skip("no relog since step 2 (its font wasn't set at a login)")
			end
			r:Log(saved.login or "logged in again")
			State(r, "after the relog")
			KillAndShoot(r, 3, "Kill one more enemy that gives XP. Just that.")
			r:Log(("XP text in step 1 shots drawn in %s; in step 3 shots in %s (set at this login)."
				.. " Shown in one and gone in the other = a relog reads the font again; the same in both = it keeps"
				.. " the one from the game's start"):format(FontName(saved.before), FontName(saved.flipTo)))
			r:Verdict(saved.shot1 and saved.shot3, "the XP text shot before and after the relog (the shots tell)")
			r:Log("If the XP text changed, log out and in once more to put it back.")
		end },
	},
})
