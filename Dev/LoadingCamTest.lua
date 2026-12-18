-- /cine debug loadingcam: B88 (a player's game client crashes at loading
-- screens, and stops with Cinematic off). Camera/CameraScripts.lua's
-- heardFrame stops every move of a playing camera script as a loading screen
-- starts (LOADING_SCREEN_ENABLED / PLAYER_LEAVING_WORLD: Suspend sends the
-- game's MoveView...Stop calls and gives the camera speed settings back) and
-- carries it on after (Resume). Steps:
--   1 base   hands off: the camera speed settings as they are, nothing playing
--   2 cross  YOUR TURN, once: a long turn script plays; use a
--            Hearthstone, a portal or enter an instance. Logs, per loading
--            screen event, its time, whether the script was playing, and the
--            speed settings; then 3 s after you are in, the same again
--   3 back   hands off: the script stopped, the speed settings back to step 1
-- A client crash shows as a run with no DONE (the log is cut off at the step).
-- Into CinematicDB.loadingCamTestLog. Dev copy only.
local _, ns = ...

local CVARS = { "cameraYawMoveSpeed", "cameraPitchMoveSpeed", "cameraZoomSpeed" }
local EVENTS = { "LOADING_SCREEN_ENABLED", "PLAYER_LEAVING_WORLD", "LOADING_SCREEN_DISABLED", "PLAYER_ENTERING_WORLD" }

local base = {}

local function Speeds()
	local out = {}
	for _, name in ipairs(CVARS) do out[#out + 1] = ("%s=%s"):format(name, tostring(GetCVar(name))) end
	return table.concat(out, " ")
end

local function MakeScript()
	local turn = ns.NewCameraScriptStep("rotate")
	turn.deg, turn.secs = 720, 90
	turn.way = "left"
	local script = ns.CleanCameraScript({ name = "B88 loading screen probe", steps = { turn } }, "b88probe")
	script.name = "B88 loading screen probe"
	return script
end

ns.TestKit.Define({
	name = "loadingcam",
	key = "loadingCamTest",
	title = "Camera script across a loading screen (B88)",
	about = "a camera script turning as a loading screen starts: its moves stop and carry on; the client must not crash",
	needs = "a Hearthstone (or any portal or instance) off cooldown, out of combat",
	files = { "Camera/CameraScripts.lua" },
	context = function() return "speeds now: " .. Speeds() end,
	steps = {
		{ key = "base", title = "speed settings as they are", handsOff = true, run = function(r)
			base = {}
			for _, name in ipairs(CVARS) do base[name] = GetCVar(name) end
			r:Log("base: " .. Speeds())
			r:Log(("script playing now: %s; PlayCameraScript: %s"):format(tostring(ns.PlayingCameraScript() ~= nil),
				tostring(ns.PlayCameraScript ~= nil)))
			r:Verdict(ns.PlayCameraScript ~= nil and ns.NewCameraScriptStep("rotate") ~= nil
				, "the script calls the test needs exist")
		end },
		{ key = "cross", title = "a loading screen with a script turning", run = function(r)
			if InCombatLockdown() then r:Skip("in combat: a script can't start") return end
			local seen, enteredAt = {}, nil
			local watcher = CreateFrame("Frame")
			for _, event in ipairs(EVENTS) do pcall(watcher.RegisterEvent, watcher, event) end
			local t0 = GetTime()
			watcher:SetScript("OnEvent", function(_, event)
				local playing = ns.PlayingCameraScript() ~= nil
				seen[event] = (seen[event] or 0) + 1
				-- (q83e0: a hearth inside one city sent LOADING_SCREEN_ENABLED and DISABLED only, no
				-- LEAVING_WORLD or ENTERING_WORLD: the screen dropping is the end)
				if event == "PLAYER_ENTERING_WORLD" or event == "LOADING_SCREEN_DISABLED" then enteredAt = GetTime() end
				r:Log(("event %s at +%.2f in %s: script playing %s, %s"):format(event, GetTime() - t0,
					tostring(GetRealZoneText()), tostring(playing), Speeds()))
			end)
			local ok, why = ns.PlayCameraScript(MakeScript())
			r:Verdict(ok == true, "the script started (" .. tostring(why) .. ")")
			if not ok then watcher:UnregisterAllEvents() return end
			r:Sleep(2)
			r:Log("2 s into the script: " .. Speeds() .. ", playing " .. tostring(ns.PlayingCameraScript() ~= nil))
			r:WaitFor("The camera is turning. Use a Hearthstone, a portal or enter an instance, once. Wait here until you are in.",
				{ check = function() return enteredAt and GetTime() > enteredAt + 3 and true end })
			r:Log("3 s after you were in: " .. Speeds() .. ", script playing " .. tostring(ns.PlayingCameraScript() ~= nil))
			r:Log(("events counted: enabled %d, leaving %d, disabled %d, entering %d"):format(seen.LOADING_SCREEN_ENABLED or 0,
				seen.PLAYER_LEAVING_WORLD or 0, seen.LOADING_SCREEN_DISABLED or 0, seen.PLAYER_ENTERING_WORLD or 0))
			r:Verdict(((seen.LOADING_SCREEN_ENABLED or 0) + (seen.PLAYER_LEAVING_WORLD or 0)) > 0, "a loading screen came up")
			watcher:UnregisterAllEvents()
		end },
		{ key = "back", title = "speed settings back", handsOff = true, run = function(r)
			ns.StopCameraScript()
			r:Sleep(2)
			local after = Speeds()
			r:Log("after stop: " .. after)
			local same = true
			for _, name in ipairs(CVARS) do
				if base[name] ~= nil and GetCVar(name) ~= base[name] then same = false end
			end
			r:Verdict(same, "camera speed settings back to the start's")
			r:Verdict(ns.PlayingCameraScript() == nil, "no script playing")
		end },
	},
})
