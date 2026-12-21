-- /cine debug meteroff: whether the game's damage meter still counts with its
-- setting off (damageMeterEnabled 0), as other meters leave it (EnhanceQoL,
-- EllesmereUI, DaylightUI), and what Damage Vision and its page say then
-- (support B110, 2026-12-21). Set to 0 and a Reload (their state at login),
-- one mob, then the setting back on to see whether that fight is there.
-- Step "shows" (B110's fix): no Reload, the setting off at once, and Damage
-- Vision has no off card and comes up in a fight.
-- Ledger: Tools/tests/damage-vision-replacement-meter.md

local _, ns = ...

local CVAR = "damageMeterEnabled"
local Steps = ns.TestSteps

local function Game()
	local ok, value = pcall(GetCVar, CVAR)
	return ok and value or nil
end

-- The meter's own numbers for one session type: rows, your total (nil if
-- unreadable), as one line.
local function Read(sessionType)
	local ok, session = pcall(C_DamageMeter.GetCombatSessionFromType,
		Enum.DamageMeterSessionType[sessionType], Enum.DamageMeterType.DamageDone)
	if not ok then return "error " .. tostring(session), nil, 0 end
	local rows = type(session) == "table" and session.combatSources
	if type(rows) ~= "table" or (issecrettable and issecrettable(rows)) then return "no rows readable", nil, 0 end
	local mine, secret
	for _, row in ipairs(rows) do
		local me = row.isLocalPlayer
		if not (issecretvalue and issecretvalue(me)) and me then
			mine = Steps.Num(row.totalAmount)
			secret = issecretvalue and issecretvalue(row.totalAmount) or false
		end
	end
	return ("%d row(s), yours %s"):format(#rows, secret and "secret" or Steps.Show(mine)), mine, #rows
end

local function Sessions()
	local ok, list = pcall(C_DamageMeter.GetAvailableCombatSessions)
	if not ok or type(list) ~= "table" or (issecrettable and issecrettable(list)) then return nil end
	return #list
end

local function State(r, label)
	local window = rawget(_G, "DamageMeter")
	local okShown, shown = pcall(function() return window and window:IsShown() end)
	local okA, available = pcall(C_DamageMeter.IsDamageMeterAvailable)
	r:Log(("%s: %s=%s, available %s, game's window shown %s, sessions %s, Current %s, Overall %s"):format(
		label, CVAR, tostring(Game()), okA and tostring(available) or "error", okShown and tostring(shown) or "?",
		tostring(Sessions()), (Read("Current")), (Read("Overall"))))
end

ns.TestKit.Define({
	name = "meteroff",
	key = "meterOff",
	title = "Damage meter turned off",
	about = "Whether the game's damage meter still counts with its setting off (other meters turn it off), and what Damage Vision says then. A Reload and one mob",
	needs = "An easy mob nearby to kill",
	gamepad = false,
	settings = { "damageVision", "loadVisions", "damageVisionDuring", "damageVisionAlways" },
	cvars = { CVAR },
	files = { "Visions/DamageVision.lua", "Options.lua" },
	putBack = function(extra)
		if extra.meterCVar then
			pcall(SetCVar, CVAR, extra.meterCVar)
			return CVAR .. " back to " .. tostring(extra.meterCVar)
		end
		return "game setting untouched"
	end,
	steps = {
		{ key = "off", proven = "meteroff run q1825: the setting off, Reloaded", title = "The game's Damage Meter off, then a Reload", handsOff = false, seconds = 10, run = function(r)
			if not C_DamageMeter then return r:Skip("no damage meter on this client") end
			State(r, "as it was")
			r:Keep("meterCVar", Game())
			r:Set("damageVision", true)
			r:Set("loadVisions", true)
			SetCVar(CVAR, "0")
			r:Sleep(1)
			State(r, "setting off, before the Reload")
			r:WaitFor("Reload. It turns the game's Damage Meter off for this test and puts it back at the end.",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "fight", proven = "meteroff run q1825: the fight counted with it off", title = "One mob with the meter off", handsOff = false, seconds = 40, run = function(r)
			if not C_DamageMeter then return r:Skip("no damage meter on this client") end
			if Game() ~= "0" then
				return r:Fail("the setting is " .. tostring(Game()) .. " after the Reload, not 0 (another addon turned it on?)")
			end
			if not Steps.Need(r, "outOfFight") then return end
			r:Sleep(2)
			State(r, "after the Reload, before the fight")
			local _, before = Read("Overall")
			local sessions = Sessions()
			local events = 0
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED")
			watch:SetScript("OnEvent", function() events = events + 1 end)
			if not Steps.Need(r, "fight") then
				watch:UnregisterAllEvents()
				return
			end
			r:Sleep(3)
			State(r, "in the fight")
			r:WaitFor("Kill the mob. It goes on by itself.", { check = function() return not InCombatLockdown() end })
			r:Sleep(3)
			watch:UnregisterAllEvents()
			State(r, "after the fight")
			local _, after = Read("Overall")
			local now = Sessions()
			r:Log(("meter events %d; your Overall %s before, %s after; sessions %s before, %s after"):format(
				events, Steps.Show(before), Steps.Show(after), tostring(sessions), tostring(now)))
			r:Verdict(after ~= nil and after > (before or 0), "with the setting off, the meter counted this fight")
		end },
		{ key = "vision", proven = "meteroff run q1825: the page showed only the off card", title = "What Damage Vision and its page say with the meter off", handsOff = true, seconds = 15, run = function(r)
			if not C_DamageMeter then return r:Skip("no damage meter on this client") end
			if not (ns.DamageVisionDebug and ns.DamageVisionMeter) then
				return r:Skip("Damage Vision isn't loaded here")
			end
			local rows = ns.DamageVisionMeter.Rows(Enum.DamageMeterSessionType.Overall, ns.DamageVisionMeter.MeterType())
			r:Log("Damage Vision's own read of Overall: " .. (rows and (#rows .. " player row(s)") or "nothing"))
			ns.DamageVisionDebug()
			ns.OpenOptions("Damage Vision")
			r:Sleep(2)
			r:Log(("page: off card for a switch wanted %s, game setting %s (its card says the Damage Meter is off at 0)"):format(
				tostring(ns.PageOffCardWanted and ns.PageOffCardWanted("Damage Vision")), tostring(Game())))
			r:Shot("Damage Vision page with the meter off", { behind = _G.SettingsPanel })
			if _G.SettingsPanel then HideUIPanel(_G.SettingsPanel) end
			-- (Back on: whether the fight counted while it was off shows up.)
			SetCVar(CVAR, "1")
			r:Sleep(2)
			State(r, "setting back on")
		end },
		{ key = "shows", proven = "meteroff run q8279: shown in a fight with the setting off", title = "Meter off: Damage Vision's page and a fight", handsOff = false, seconds = 30, run = function(r)
			if not C_DamageMeter then return r:Skip("no damage meter on this client") end
			if not (ns.DamageVisionMeter and ns.DamageVisionMeter.MeterOn) then
				return r:Skip("Damage Vision isn't loaded here")
			end
			if not Steps.Need(r, "outOfFight") then return end
			r:Keep("meterCVar", Game())
			r:Set("damageVision", true)
			r:Set("damageVisionDuring", "all")
			-- (Its Show in row starts at dungeons and raids only: out here it never shows, run q33d0.)
			r:Set("damageVisionAlways", true)
			SetCVar(CVAR, "0")
			r:Sleep(1)
			r:Verdict(ns.DamageVisionMeter.MeterOn() == true, "the meter counts as on with its setting off")
			ns.OpenOptions("Damage Vision")
			r:Sleep(2)
			r:Verdict(not (ns.GAME_OPTION_PAGES and ns.GAME_OPTION_PAGES["Damage Vision"]),
				"the page has no Damage Meter off card")
			r:Shot("Damage Vision page, meter off", { behind = _G.SettingsPanel })
			if _G.SettingsPanel then HideUIPanel(_G.SettingsPanel) end
			if not Steps.Cine(r, true) then return end
			if not Steps.Need(r, "fight") then return end
			r:Sleep(4)
			local frame = rawget(_G, "CinematicDamageVision")
			local alpha = frame and Steps.Num(frame:GetAlpha())
			local want, why = ns.DamageVisionMeter.Allowed()
			r:Log("Damage Vision " .. (want and "wants to show" or ("is hidden: " .. tostring(why))))
			r:Verdict(frame ~= nil and frame:IsShown() and (alpha or 0) > 0.5,
				"Damage Vision shows in the fight (alpha " .. Steps.Show(alpha) .. ")")
			r:Shot("Damage Vision in a fight, meter off")
		end },
	},
})
