-- /cine debug followrow: a bar set to Follow a row comes up with that row
-- under the mouse (a player, 2026-12-20: Action bar 6 following bar 2 didn't).
-- Ledger: Tools/tests/follow-row.md. You put the mouse on one bar and take it
-- off again; the test does the rest. Two bars that are up on your screen are
-- picked (a leader from the Action bars 2/3 rows, a follower from 6 to 8, the
-- side bars, else the micro menu or bags), put in two Mouseover groups of their own, faded every other
-- way, and put back after. Steps:
--   1 control  the mouse on the leader, nothing followed: the follower stays
--              faded (else step 2 proves nothing)
--   2 follow   following: it comes up too (a screenshot)
--   3 away     the mouse off: both fade again
-- Into CinematicDB.followRowTestLog. Dev copy only.
local _, ns = ...

local Steps = ns.TestSteps
local LEADERS = { "bottomleft", "bottomright" }
-- (A low character has no bar 6-8 or side bar, run q7a0f: the micro menu or
-- the bags stand in, always on screen.)
local FOLLOWERS = { "bar6", "bar7", "bar8", "right1", "right2", "bottomright", "micro", "bags" }
local LISTS = { "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
	"bgShow", "worldShow", "cityShow", "groupShow", "instanceShow", "frameRules", "rowFollow" }
local SETTINGS = { "mouseover", "mouseoverHold", "hoverGroups" }
for _, list in ipairs(LISTS) do SETTINGS[#SETTINGS + 1] = list end

local leader, follower -- { key, label, entry }, picked in step 1

local function Copy(t)
	local c = {}
	for k, v in pairs(t or {}) do c[k] = v end
	return c
end

-- The first of these rows with a bar on the screen.
local function Pick(keys, taken)
	for _, key in ipairs(keys) do
		for _, item in ipairs(ns.COMBAT_SHOW) do
			if item.key == key and not (taken and taken.key == key) then
				for _, name in ipairs(item.frames or {}) do
					for _, entry in ipairs(ns.managed) do
						if entry.name == name and Steps.Show(entry.frame:IsVisible()) == "true" then
							return { key = key, label = item.label, entry = entry }
						end
					end
				end
			end
		end
	end
end

local function Alphas()
	return ("%s %.2f (hovered %s), %s %.2f"):format(leader.label, leader.entry.alpha,
		tostring(ns.IsEntryHovered(leader.entry)), follower.label, follower.entry.alpha)
end

ns.TestKit.Define({
	name = "followrow",
	key = "followRowTest",
	title = "Follow a row under the mouse",
	about = "a bar following another comes up with it: you put the mouse on one bar, then take it off",
	needs = "Out of a fight, Action bar 2 or 3 on screen",
	settings = SETTINGS,
	files = { "Frames.lua" },
	cineMode = true,
	gamepad = false,
	putBack = function(extra)
		if extra.cine == false and ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
		return "CineMode as it was"
	end,
	steps = {
		{ key = "control", title = "nothing followed: only the bar under the mouse", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			if not Steps.Cine(r, true, { keep = "cine" }) then return r:Abort("CineMode didn't come on") end
			leader = Pick(LEADERS)
			follower = Pick(FOLLOWERS, leader)
			r:Require(leader ~= nil, "Action bar 2 or 3 on screen (turn one on in the game's Action Bars options)")
			r:Require(follower ~= nil, "a second bar, the micro menu or the bags on screen")
			r:Log(("leader %s (%s), follower %s (%s)"):format(leader.label, leader.entry.name,
				follower.label, follower.entry.name))
			-- (Both rows faded unless the mouse says so.)
			for _, list in ipairs(LISTS) do
				local t = Copy(ns.db[list])
				local off = false
				if list == "frameRules" then off = nil end
				for _, key in ipairs({ leader.key, follower.key, "mainbar" }) do t[key] = off end
				r:Set(list, t)
			end
			r:Set("mouseover", true)
			r:Set("mouseoverHold", 0)
			r:Set("hoverGroups", {
				{ name = "test leader", members = { leader.key }, triggers = {} },
				{ name = "test follower", members = { follower.key }, triggers = {} },
			})
			r:WaitFor(("Put the mouse on %s and leave it there till the next box"):format(leader.label),
				{ check = function() return ns.IsEntryHovered(leader.entry) and leader.entry.alpha > 0.95 end })
			r:Prompt("Keep the mouse there", nil, nil, nil, true)
			r:Sleep(2)
			r:Log(Alphas())
			r:Verdict(leader.entry.alpha > 0.95, leader.label .. " up under the mouse")
			r:Verdict(follower.entry.alpha < 0.05, follower.label .. " faded while nothing follows")
		end },
		{ key = "follow", title = "following: both up", run = function(r)
			r:Require(leader ~= nil and follower ~= nil, "the bars picked in step 1")
			r:Prompt("Keep the mouse on " .. leader.label, nil, nil, nil, true)
			local follows = Copy(ns.db.rowFollow)
			follows[follower.key] = leader.key
			r:Set("rowFollow", follows)
			r:Sleep(2)
			r:Log(Alphas())
			r:Require(ns.IsEntryHovered(leader.entry), "the mouse still on " .. leader.label)
			r:Verdict(follower.entry.alpha > 0.95, follower.label .. " up with " .. leader.label)
			r:Shot("both bars up", { behind = { leader.entry.frame, follower.entry.frame } })
		end },
		{ key = "away", title = "the mouse off: both fade", run = function(r)
			r:Require(leader ~= nil and follower ~= nil, "the bars picked in step 1")
			r:WaitFor("Take the mouse off the bars (to the middle of the screen)", { check = function()
				return not ns.IsEntryHovered(leader.entry) and not ns.IsEntryHovered(follower.entry)
			end })
			r:Prompt("Leave the mouse off the bars", nil, nil, nil, true)
			r:Sleep(4)
			r:Log(Alphas())
			r:Verdict(leader.entry.alpha < 0.05 and follower.entry.alpha < 0.05, "both faded again")
		end },
	},
})
