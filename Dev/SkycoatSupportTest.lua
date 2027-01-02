-- Skycoat's ready recipe (Tools/addon-kit/addons/Skycoat.md) and /cine debug skycoat (dev copy only;
-- ledger Tools/tests/skycoat.md): its snow is missing on the player frame, there on the target's
-- (the user, 2027-01-02). Skycoat draws nothing on a frame whose alpha it can't read, and the player
-- frame's can't be read once the game's secret health set it.
--   snow     the fix on: snow on the player frame, gone and back with the frame's row
--   cine     CineMode on a while: the frame's alpha stays readable, the snow is back after it
--   page     its setup window, known by name from an old login, isn't offered on the Addons page
--   control  the fix off (last: only a /reload undoes it): a secret alpha, and the snow goes
-- Into CinematicDB.skycoatSupportTestLog.
local _, ns = ...
local Steps = ns.TestSteps
local ADDON = "Skycoat"

local function Say(text)
	local run = SlashCmdList and SlashCmdList.SKYCOAT
	if run then run(text) end
end

-- Skycoat's panel on the player frame: an unnamed child of its art holder, marked ignoreInLayout.
-- Returns it and how many of its pictures show.
local function Panel()
	local frame = rawget(_G, "PlayerFrame")
	local holder = frame and frame.PlayerFrameContainer
	if not holder then return nil, 0 end
	for _, child in ipairs({ holder:GetChildren() }) do
		if child.ignoreInLayout == true and not child:GetName() then
			local shown = 0
			for _, region in ipairs({ child:GetRegions() }) do
				if region:GetObjectType() == "Texture" and ns.Flag(region:IsShown()) then shown = shown + 1 end
			end
			if ns.Flag(child:IsShown()) then return child, shown end
		end
	end
	return nil, 0
end
local function Snow() return select(2, Panel()) > 0 end
local function Until(r, want, seconds)
	local till = GetTime() + seconds
	while Snow() ~= want and GetTime() < till do r:Sleep(0.2) end
	return Snow() == want
end
-- The frame's alpha as Skycoat asks for it: a number, or nil when the game won't say.
local function Readable(frame)
	local ok, alpha = pcall(frame.GetEffectiveAlpha, frame)
	return ok and Steps.Num(alpha) or nil
end
local function LookAgain()
	local api = rawget(_G, "SkycoatWeatherProfiles")
	if api and api.Invalidate then api.Invalidate("player") end
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "heavy snow, its player part on",
	ready = function()
		local db = rawget(_G, "SkycoatDB")
		if type(db) ~= "table" then return false, "its saved table isn't there" end
		if db.enabled == false or db.player == false then return false, "its player part is off (/skycoat)" end
		if not ns.skycoatTestSnow then return false, "no snow asked for yet" end
		return true
	end,
	make = function(r)
		Say("test night snow heavy")
		ns.skycoatTestSnow = true
		r:Sleep(1)
	end,
	putBack = function()
		ns.skycoatTestSnow = nil
		Say("live")
		return "its real weather"
	end,
	guide = { "Type /skycoat and turn it and its Player Frame on" },
})

local function Force(r, state)
	local force = ns.db.frameForce
	if not force then
		force = {}
		ns.db.frameForce = force
	end
	r:Keep("force:player", force.player == nil and "unset" or force.player)
	force.player = state
	if ns.db.frameForceAt then ns.db.frameForceAt.player = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

ns.TestKit.Define({
	name = "skycoat",
	key = "skycoatSupportTest",
	title = "Skycoat support",
	about = "its snow shows on your player frame, and its setup window isn't offered with an Add that does nothing",
	needs = "Not in a fight, nor in a vehicle",
	gamepad = false,
	addons = { ADDON },
	settings = {},
	files = { "Support/Skycoat.lua", "Dev/SkycoatSupportTest.lua", "FrameGuess.lua", "UI/AddonsPage.lua" },
	context = function()
		return ("player frame kept readable %s, health %s of %s"):format(tostring(ns.NO_SECRET_ALPHA.PlayerFrame),
			Steps.Show(UnitHealth("player")), Steps.Show(UnitHealthMax("player")))
	end,
	putBack = function(extra)
		-- (the control step took the fix off; its frame reads secret till a /reload either way)
		if ns.skycoatControl then
			ns.skycoatControl = nil
			ns.NO_SECRET_ALPHA.PlayerFrame = true
		end
		local was, force = extra["force:player"], ns.db.frameForce
		if was ~= nil and force then
			if was == "unset" then force.player = nil else force.player = was end
			if ns.db.frameForceAt then ns.db.frameForceAt.player = nil end
		end
		ns.BuildManagedList()
		ns.RefreshFrameForce()
		return was ~= nil and "the player frame's row" or nil
	end,
	steps = {
		{ key = "snow", title = "snow on your player frame", handsOff = true, seconds = 30,
			gameOnly = "Skycoat isn't there offline", run = function(r)
				if InCombatLockdown() then return r:Abort("in a fight") end
				if not r:AddonReady(ADDON) then return end
				r:Verdict(ns.NO_SECRET_ALPHA.PlayerFrame == true, "Cinematic keeps the player frame's alpha readable")
				Force(r, "show")
				r:Sleep(3)
				r:Verdict(Readable(_G.PlayerFrame) ~= nil, "the player frame's alpha can be read: " .. Steps.Show(Readable(_G.PlayerFrame)))
				r:Verdict(Until(r, true, 15), ("snow on the player frame: %d pictures"):format(select(2, Panel())))
				r:Sleep(4) -- (it gathers)
				r:Shot("Skycoat: snow on the player frame", { behind = _G.PlayerFrame, pad = 20 })
				local panel = Panel()
				Force(r, "hide")
				r:Sleep(3)
				local hidden = panel and Readable(panel)
				r:Verdict(hidden ~= nil and hidden < 0.1, "the frame hidden by its row: the snow with it, alpha " .. Steps.Show(hidden))
				r:Shot("Skycoat: the player frame hidden", { behind = _G.PlayerFrame, pad = 20 })
				Force(r, "show")
				r:Sleep(4)
				panel = Panel()
				local back = panel and Readable(panel)
				r:Verdict(Snow() and back ~= nil and back > 0.9, "the frame back: the snow with it, alpha " .. Steps.Show(back))
				Force(r, nil)
			end },
		{ key = "cine", title = "CineMode on, then off: the snow is still there", handsOff = true, seconds = 30,
			gameOnly = "Skycoat isn't there offline", run = function(r)
				if not r:AddonReady(ADDON) then return end
				Force(r, nil)
				if not Steps.Cine(r, true) then return end
				local reads, unreadable = 0, 0
				for _ = 1, 30 do
					reads = reads + 1
					if Readable(_G.PlayerFrame) == nil then unreadable = unreadable + 1 end
					r:Sleep(0.2)
				end
				r:Verdict(unreadable == 0, ("CineMode on: the alpha stayed readable (%d of %d reads weren't)"):format(unreadable, reads))
				Steps.Cine(r, false)
				Force(r, "show")
				r:Sleep(4)
				r:Verdict(Until(r, true, 10), ("CineMode off: snow on the player frame, %d pictures"):format(select(2, Panel())))
				r:Shot("Skycoat: after CineMode", { behind = _G.PlayerFrame, pad = 20 })
				Force(r, nil)
			end },
		{ key = "page", title = "its setup window isn't offered", handsOff = true, seconds = 15, run = function(r)
			local AP, db = ns.AddonsPage, ns.GetDB()
			r:Log(("SkycoatOnboarding: on file %s, a frame now %s"):format(tostring(db.foundFrames.SkycoatOnboarding ~= nil),
				tostring(rawget(_G, "SkycoatOnboarding") ~= nil)))
			-- (any addon's: a name on file with no frame behind it, then with one)
			local name = "SkycoatTestGoneWindow"
			local addon = "CinematicTestAddon"
			db.foundFrames[name] = { addon = addon, byName = true }
			local gone = #AP.ScanOf(addon).named
			rawset(_G, name, CreateFrame("Frame", nil, UIParent))
			local there = #AP.ScanOf(addon).named
			rawset(_G, name, nil)
			db.foundFrames[name] = nil
			r:Verdict(gone == 0 and there == 1, ("a name with no frame isn't listed, one with its frame is: %d, %d"):format(gone, there))
			if not ns.AddonUp(ADDON) then return end
			ns.OpenOptions("Addons")
			r:Sleep(0.5)
			AP.Open(ADDON, "Frames")
			r:Sleep(0.5)
			local offered = 0
			for _, list in ipairs({ AP.ScanOf(ADDON).rows, AP.ScanOf(ADDON).named, AP.ScanOf(ADDON).folded }) do
				for _, found in ipairs(list) do if found.name == "SkycoatOnboarding" then offered = offered + 1 end end
			end
			r:Verdict(offered == 0 and AP.state.addon == ADDON, "Skycoat's page doesn't offer its setup window")
			r:Shot("Skycoat's page", { behind = AP.Panel() })
			ns.TestKit.CloseSettings()
		end },
		{ key = "control", title = "without the fix: the snow goes", seconds = 40,
			gameOnly = "secret values", run = function(r)
				if not r:AddonReady(ADDON) then return end
				Force(r, "show")
				r:Sleep(3)
				if not Until(r, true, 10) then return r:Skip("no snow to lose") end
				ns.skycoatControl = true
				ns.NO_SECRET_ALPHA.PlayerFrame = nil
				Force(r, nil)
				-- first what a player gets: CineMode's own fade
				Steps.Cine(r, true)
				r:Sleep(6)
				Steps.Cine(r, false)
				Force(r, "show")
				r:Sleep(3)
				local byItself = Readable(_G.PlayerFrame) == nil
				r:Log("after CineMode without the fix, the alpha is " .. (byItself and "unreadable" or "still readable"))
				if not byItself then
					ns.SetThresholdSecretAlpha(_G.PlayerFrame, { health = true, share = 0.5, range = 0, floor = 1 })
					r:Log("set once from your health: " .. (Readable(_G.PlayerFrame) == nil and "unreadable" or "still readable"))
				end
				r:Verdict(Readable(_G.PlayerFrame) == nil, "the player frame's alpha can't be read without the fix")
				LookAgain()
				r:Verdict(Until(r, false, 10), ("and the snow is gone: %d pictures"):format(select(2, Panel())))
				r:Shot("Skycoat: without the fix", { behind = _G.PlayerFrame, pad = 20 })
				r:WaitFor("Click Reload: the snow comes back", { check = function() return false end,
					buttons = { { kind = "reload" } } })
			end },
	},
})
