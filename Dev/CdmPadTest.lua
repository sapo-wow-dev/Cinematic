-- /cine debug cdmpad: the user (Forever, gamepad UI, 2026-12-19): "controller
-- forever still has some CDM frames showing" (two icons, "1h" and "10m", up in
-- CineMode). Controller Forever draws them in aura containers on UIParent,
-- only anchored to its Buffs Up row, so the row's fade missed them (fixed,
-- Support/ControllerForever.lua; offline Tools/offline/controllerforever.lua
-- section 6). Run q8908 showed the game's Cooldown Manager bars all at 0.
-- This checks the real containers: hidden in CineMode, back out of it, hidden
-- again. Hands off. Into CinematicDB.cdmPadTestLog. Dev copy only.
local _, ns = ...

local Steps = ns.TestSteps

-- Its containers there now: { label, frame }.
local function Containers()
	local found = {}
	local cf = rawget(_G, "ControllerForever")
	if type(cf) ~= "table" then return found end
	local function Add(label, owner)
		local frame = type(owner) == "table" and rawget(owner, "container")
		if type(frame) == "table" then found[#found + 1] = { label, frame } end
	end
	local buffs, procs = rawget(cf, "MissingBuffs"), rawget(cf, "ProcAlerts")
	if buffs then
		Add("Buffs Up", rawget(buffs, "up"))
		for i, light in pairs(rawget(buffs, "lights") or {}) do Add("missing buff " .. tostring(i), light) end
	end
	if procs then Add("proc alerts", rawget(procs, "light")) end
	return found
end

local function Alpha(frame)
	return Steps.Num(frame:GetEffectiveAlpha())
end

local function Ours(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame then return entry end
	end
end

-- Every container's alpha; in CineMode each must be ours and at 0, out of it
-- Buffs Up must be seen again.
local function Check(r, label, cine)
	for _, each in ipairs(Containers()) do
		local name, frame = each[1], each[2]
		local entry = Ours(frame)
		r:Log(("%s %s: visible %s, alpha %s, effective %s, ours %s"):format(label, name,
			Steps.Show(frame:IsVisible()), Steps.Show(frame:GetAlpha()), Steps.Show(Alpha(frame)),
			entry and entry.group or "no"))
		if cine then
			local down = r:WaitStable(function() return (Alpha(frame) or 1) < 0.05 end, 0.5, 8)
			r:Verdict(down and entry ~= nil, ("%s: %s hidden (effective %s)"):format(label, name,
				Steps.Show(Alpha(frame))))
		elseif name == "Buffs Up" then
			local up = r:WaitStable(function() return (Alpha(frame) or 0) > 0.9 end, 0.5, 8)
			r:Verdict(up, ("%s: %s seen again (effective %s)"):format(label, name, Steps.Show(Alpha(frame))))
		end
	end
end

ns.TestKit.Define({
	name = "cdmpad",
	key = "cdmPadTest",
	title = "Controller Forever's buff icons hide with CineMode",
	about = "its Buffs Up, missing buff and proc icons",
	needs = "Your controller, the gamepad UI on, out of a fight, the two buffs on you",
	addons = { "ControllerForever" },
	gamepad = true,
	cineMode = true,
	files = { "Support/ControllerForever.lua", "Frames.lua" },
	steps = {
		{ key = "hide", title = "hidden, back, hidden", run = function(r)
			Steps.Cine(r, true)
			r:Prompt("Don't touch anything.", "Checking the buff icons.", nil, nil, true)
			local there = r:WaitStable(function() return #Containers() > 0 end, 1, 10)
			if not there then
				r:Fail("Controller Forever made no buff container (are the buffs on you?)")
				return
			end
			r:Sleep(6) -- (the next search for frames)
			Check(r, "CineMode", true)
			r:Shot("CineMode, icons hidden")
			Steps.Cine(r, false)
			Check(r, "out of CineMode", false)
			r:Shot("out of CineMode, icons back")
			Steps.Cine(r, true)
			Check(r, "CineMode again", true)
		end },
	},
})
