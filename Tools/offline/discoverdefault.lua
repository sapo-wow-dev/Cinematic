-- Discovered and Zone cards on to start with (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/discoverdefault.lua < /dev/null
-- 2026-12-09, the user's screenshots: Cinematic reset, Card Vision turned on,
-- and the game's yellow "Discovered: Crushridge Hold" line and grey zone name
-- still showed: both cards were off to start with, so Card Vision stood in for
-- neither. Now on for a new install and a Reset; a player from before keeps
-- them as they were (the user: "New and resets only", Migrations.lua
-- discoverOnNewV1). On the stand-in: the update on a player from before (their
-- settings and own profiles off where unset, a copy that had them on kept,
-- built-ins' copies and reset points untouched, once), a profile's Reset
-- bringing both on, and then a "Discovered:" line with only Card Vision on:
-- our card, the game's line gone. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
local now = 100
local timers = {}

-- luacheck: push ignore 111 112 113 121 122 212
-- (A player from before: on their own profile, with a copy that had
-- Discovered on, a built-in's copy and a reset point.)
CinematicDB = {
	profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFriendsV2 = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { cardDiscoverOn = true }, Cinema = { combatOnEnter = true } },
	profileResetPoints = { Mine = { combatOnEnter = true } },
}
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	ERR_ZONE_EXPLORED = "Discovered: %s"
	ERR_ZONE_EXPLORED_XP = "Discovered %s: %d experience gained"
	GetRealZoneText = function() return "Alterac Mountains" end
	GetSubZoneText = function() return "" end
	-- (Hooks run, as in the game: the stand-in's never do. Without them only
	-- Discovered's second Clear took the line here, card 2026-12-11-discover-keeps-lines.md.)
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	-- The game's line frame: the lines on it now.
	local errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
	errors.lines = {}
	rawset(errors, "AddMessage", function(self, text) self.lines[#self.lines + 1] = text end)
	rawset(errors, "Clear", function(self) self.lines = {} end)
end)
-- luacheck: pop

local function Advance(seconds)
	local stop = now + seconds
	while now < stop - 1e-9 do
		now = math.min(stop, now + 0.1)
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now + 1e-9 then
				due[#due + 1] = timers[i]
				table.remove(timers, i)
			end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		local screen = _G.CinematicCard
		local update = screen and screen._scripts and screen._scripts.OnUpdate
		if update then pcall(update, screen, 0.1) end
	end
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
local KEYS = { "cardDiscoverOn", "storyZoneCard" }

-- 1: on for a new install.
for _, key in ipairs(KEYS) do
	Check(key .. " on to start with (DEFAULTS)", ns.DEFAULTS[key] == true, tostring(ns.DEFAULTS[key]))
end

-- 2: the update, on a player from before.
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
for _, key in ipairs(KEYS) do
	Check(key .. ": player from before keeps it off", db[key] == false, tostring(db[key]))
	Check(key .. ": ...in their own profile's copy", db.profiles.Mine[key] == false, tostring(db.profiles.Mine[key]))
	Check(key .. ": ...not in a built-in's copy (its modules turn it on)", db.profiles.Cinema[key] == nil,
		tostring(db.profiles.Cinema[key]))
	Check(key .. ": ...not in a reset point", db.profileResetPoints.Mine[key] == nil,
		tostring(db.profileResetPoints.Mine[key]))
end
Check("a copy that had Discovered on keeps it", db.profiles.Theirs.cardDiscoverOn == true)
Check("the update marked done", db.discoverOnNewV1 == true)
db.cardDiscoverOn = true
ns.RunMigrations()
Check("ticked after the update: stays on", db.cardDiscoverOn == true)
-- (Visions left out, on a built-in: the live settings unset stay unset, for
-- the built-in's on to fill in.)
local pretend = { liveProfile = "Cinema", profiles = {} }
ns.DiscoverOnForNewOnly(pretend)
Check("live on a built-in, unset: left for the built-in", pretend.cardDiscoverOn == nil and pretend.storyZoneCard == nil,
	tostring(pretend.cardDiscoverOn) .. "/" .. tostring(pretend.storyZoneCard))

-- 3: a Reset brings both on (their own profile, with its reset point from
-- before the update, then with none).
-- (The stand-in's Edit Mode gives a table for the active layout, the game a
-- number: a profile's layout switch isn't what's checked here.)
ns.SwitchProfileLayout = function() end
db.cardDiscoverOn, db.storyZoneCard = false, false
ns.SaveProfile()
ns.ResetProfile()
for _, key in ipairs(KEYS) do
	Check(key .. ": Reset to a reset point from before: on", ns.Setting(key) == true, tostring(ns.Setting(key)))
end
db.cardDiscoverOn, db.storyZoneCard = false, false
ns.SaveProfile()
db.profileResetPoints.Mine = nil
ns.ResetProfile()
for _, key in ipairs(KEYS) do
	-- (What the Reset stores: ns.Setting also asks the Cards heading's tick, off after a Reset since
	-- 5bfd869d, 2026-12-18: the Visions start on CineMode. The user OK'd the change 2026-12-19.)
	Check(key .. ": Reset with no reset point: on", db[key] == true, tostring(db[key]))
end

-- 4: then only Card Vision turned on: the game's "Discovered:" line goes for
-- our card (the user's screenshot), and the Zone card stands in for its name.
db.cards = true
db.outsideCineCards = true -- (a Reset turned the Cards heading's tick off: the Visions start on CineMode, 5bfd869d)
Check("Discovered card on with Card Vision on", ns.CardOn("discover"))
Check("Zone card on with Card Vision on", ns.CardOn("zone"))
local errors = _G.UIErrorsFrame
errors.lines = {}
local text = "Discovered: Crushridge Hold"
errors:AddMessage(text, 1, 1, 0)
wow.Fire("UI_INFO_MESSAGE", 372, text)
Advance(0.3)
local card = ns.Cards.Current()
Check("the line: our Discovered card", card and card.id == "discover" and card.name == "Crushridge Hold",
	tostring(card and card.id) .. " " .. tostring(card and card.name))
Check("the line: the game's line gone", #errors.lines == 0, table.concat(errors.lines, ", "))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
