-- Combat Text Style and Text on You: on but unchanged costs nothing (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-inert-combat-text.md; Tools/inert-plan.md):
--   python -I Tools/offline/run.py Tools/offline/inertcombattextmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/inertcombattextmatrix.lua forever --base <ref>
-- Each cell a login of its own, the player's own game numbers setting off
-- ("0": they'd turned the game's damage numbers off), then two seconds pass
-- (the feature loops synced, each live ticker run).
-- state: off (the page off), game (page on, every Who draws the numbers row
-- "game"; Text on You: the game's text), changed (your damage ours; Text on
-- You: ours), back (changed, then every row the game's again, put back).
-- Each cell: its events (registered on the page's own frames), its 2 s loop
-- (refreshes in those two seconds), the game's numbers settings written in
-- them, and what's seen: the game's damage numbers setting (its own "0", or
-- held: "0 held"/"1"), and whether our numbers are on.
-- combat-text-plate-churn: plates coming and going (10 each) with no number
-- up: the mob reads (UnitGUID) they cost.
-- The rule (the user, 2026-12-03): page on with every look the game's costs
-- what page off costs: no event, no loop, nothing written; the player's own
-- setting stands (decision 2026-12-03: "game" lets go).
local client = arg and arg[1] or "forever"
local cvars, writes, tickers, srcOf, guidReads
local saved -- (a first login's settings, its once-only updates done)

local function Login(settings)
	cvars = { floatingCombatTextCombatDamage = "0", floatingCombatTextCombatDamage_v2 = "0",
		floatingCombatTextCombatHealing = "1", floatingCombatTextCombatHealing_v2 = "1", enableFloatingCombatText = "1" }
	writes, tickers, srcOf, guidReads = 0, {}, setmetatable({}, { __mode = "k" }), 0
	local function Install(wow)
		-- luacheck: push ignore 111 112 113 121 122
		GetCVar = function(name) return cvars[name] or "1" end
		SetCVar = function(name, value)
			if tostring(name):find("^floatingCombatText") or name == "enableFloatingCombatText" then writes = writes + 1 end
			cvars[name] = tostring(value)
		end
		C_CVar = C_CVar or {}
		C_CVar.GetCVar = GetCVar
		C_CVar.SetCVar = SetCVar
		C_Timer = {
			After = function() end,
			NewTimer = function() return { Cancel = function() end } end,
			NewTicker = function(_, fn)
				local t = { fn = fn, live = true }
				t.Cancel = function() t.live = false end
				tickers[#tickers + 1] = t
				return t
			end,
		}
		-- (Combat Text Style's own reads: other files' plate handlers read too.)
		UnitGUID = function()
			for level = 2, 4 do
				local info = debug.getinfo(level, "S")
				if info and info.source:find("CombatTextStyle", 1, true) then
					guidReads = guidReads + 1
					break
				end
			end
			return nil
		end
		-- (Each frame's maker: the page's own frames are the ones counted.)
		local make = wow.CreateFrame
		CreateFrame = function(...)
			local frame = make(...)
			-- (Past the profiler's ns.TimedFile, Modules.lua: its CreateFrame
			-- calls this one level deeper. 2026-12-03: no frame was the page's.)
			srcOf[frame] = "?"
			for level = 2, 6 do
				local info = debug.getinfo(level, "S")
				if not info then break end
				local source = info.source
				if not (source:find("Modules%.lua$") or source:find("Profiler%.lua$") or source == "=(tail call)") then
					srcOf[frame] = source
					break
				end
			end
			return frame
		end
		if settings then
			CinematicDB = {}
			for key, value in pairs(saved) do CinematicDB[key] = value end
			for key, value in pairs(settings) do CinematicDB[key] = value end
		end
		-- luacheck: pop
	end
	return dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
end
saved = Login().db

-- (How many the page's frames are registered for, those of play: PLAYER_LOGOUT,
-- once as you leave, not counted. And which, for a reader: kinds, sorted.)
local function Events(wow, file)
	local n, kinds = 0, {}
	for _, frame in ipairs(wow.frames) do
		local src = srcOf[frame]
		if src and src:find(file, 1, true) then
			for event in pairs(frame._events) do
				if event ~= "PLAYER_LOGOUT" then
					n = n + 1
					kinds[event] = true
				end
			end
		end
	end
	local list = {}
	for event in pairs(kinds) do list[#list + 1] = event end
	table.sort(list)
	return n, table.concat(list, ",")
end
local function TwoSeconds(ns, refreshName)
	local refreshes = 0
	local Refresh = ns[refreshName]
	ns[refreshName] = function(...)
		refreshes = refreshes + 1
		return Refresh(...)
	end
	for _ = 1, 2 do
		ns.SyncFeatureLoops()
		for i = 1, #tickers do
			if tickers[i].live then pcall(tickers[i].fn) end
		end
	end
	ns[refreshName] = Refresh
	return refreshes
end
local function Bump(ns)
	if ns.BumpSettings then ns.BumpSettings() end
end

local GAME = { combatTextDamageBy = "game", combatTextHealBy = "game", combatTextPetBy = "game" }
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "inert-combat-text",
	fixed = { client = client },
	dims = { { "state", { "off", "game", "changed", "back" } } },
	cell = function(c)
		local settings = { styleGeneral = true, combatTextStyle = c.state ~= "off", combatTextNumbers = true }
		for key, value in pairs(GAME) do settings[key] = value end
		if c.state == "changed" or c.state == "back" then settings.combatTextDamageBy = "ours" end
		local ns, wow = Login(settings)
		wow.Fire("PLAYER_ENTERING_WORLD", true, false)
		-- (One log line: resting, the log waits for its first line (whether this
		-- client sends them, learned once), then goes; "none" pins that it goes.)
		wow.Fire("COMBAT_LOG_MESSAGE", "|Ky1|k", 1, 1, 1, 0)
		ns.combatTextBlocked = nil
		ns.RefreshCombatTextStyle()
		if c.state == "back" then
			TwoSeconds(ns, "RefreshCombatTextStyle")
			ns.db.combatTextDamageBy = "game"
			Bump(ns)
			ns.RefreshCombatTextStyle()
		end
		writes = 0
		local loop = TwoSeconds(ns, "RefreshCombatTextStyle")
		local events = Events(wow, "CombatTextStyle")
		local numbers = (ns.CombatTextStateLine() or ""):match("^numbers on=(%a+)")
		local held = ns.COMBAT_TEXT_GAME_NUMBERS and ns.COMBAT_TEXT_GAME_NUMBERS.active
		return ("events=%s loop=%s writes=%d | game=%s%s ours=%s"):format(events > 0 and tostring(events) or "none",
			loop > 0 and "on" or "off", writes, cvars.floatingCombatTextCombatDamage, held and " held" or "",
			numbers == "true" and "on" or "off")
	end,
	pins = {
		-- (Off and all the game's: nothing heard, no loop, nothing written; the
		-- player's own "0" stands. Before: the game's row wrote "1" over it.)
		{ "state=off", "events=none loop=off writes=0 | game=0 ours=off" },
		{ "state=game", "events=none loop=off writes=0 | game=0 ours=off" },
		-- (A row of ours: as before: heard, held off, its loop on.)
		-- (55 on Forever: 40 plates, target, log, swings, shields, casts, totems...;
		-- retail adds its damage meter's.)
		-- (2026-12-03, the rest sleep: loop=off, the 2 s refresh gone, and one
		-- event more, CVAR_UPDATE (the game's numbers' settings, ours only,
		-- heard only while held): a refresh as they change, in the timer's
		-- place. Tools/offline/combattextrestmatrix.lua. Before: 55/56, loop=on.)
		{ "client=forever state=changed", "events=56 loop=off writes=0 | game=0 held ours=on" },
		{ "client=retail state=changed", "events=57 loop=off writes=0 | game=0 held ours=on" },
		-- (Back to the game's: let go once (before the two seconds), then nothing.)
		{ "state=back", "events=none loop=off writes=0 | game=0 ours=off" },
	},
})

Matrix.Run({
	name = "inert-self-text",
	fixed = { client = client },
	dims = { { "state", { "off", "game", "changed", "back" } } },
	cell = function(c)
		local ns, wow = Login({ styleGeneral = true, selfTextStyle = c.state ~= "off",
			selfTextBy = (c.state == "changed" or c.state == "back") and "ours" or "game" })
		ns.RefreshSelfTextStyle()
		wow.Fire("PLAYER_ENTERING_WORLD")
		if c.state == "back" then
			TwoSeconds(ns, "RefreshSelfTextStyle")
			ns.db.selfTextBy = "game"
			Bump(ns)
			ns.RefreshSelfTextStyle()
		end
		writes = 0
		local loop = TwoSeconds(ns, "RefreshSelfTextStyle")
		-- (An addon loading: the page's look again, then.)
		local before = 0
		local Refresh = ns.RefreshSelfTextStyle
		ns.RefreshSelfTextStyle = function(...) before = before + 1 return Refresh(...) end
		for _ = 1, 3 do wow.Fire("ADDON_LOADED", "Other") end
		ns.RefreshSelfTextStyle = Refresh
		local events = Events(wow, "SelfTextStyle")
		local state = ns.SelfTextState and ns.SelfTextState() or {}
		local _, kinds = Events(wow, "SelfTextStyle")
		return ("events=%s loop=%s writes=%d | by=%s"):format(events > 0 and kinds or "none", loop > 0 and "on" or "off", writes,
			tostring(state.by))
	end,
	pins = {
		{ "", "events=none loop=off writes=0 | by=game" },
		-- (Ours: its loading screen and addon watch, combo points and fights, its loop.)
		{ "state=changed",
			"events=ADDON_LOADED,PLAYER_ENTERING_WORLD,PLAYER_REGEN_DISABLED,UNIT_POWER_UPDATE loop=on writes=0 | by=ours" },
	},
})

Matrix.Run({
	name = "combat-text-plate-churn",
	fixed = { client = client },
	dims = { { "state", { "off", "game", "changed" } } },
	cell = function(c)
		local settings = { styleGeneral = true, combatTextStyle = c.state ~= "off", combatTextNumbers = true }
		for key, value in pairs(GAME) do settings[key] = value end
		if c.state == "changed" then settings.combatTextDamageBy = "ours" end
		local ns, wow = Login(settings)
		ns.combatTextBlocked = nil
		ns.RefreshCombatTextStyle()
		guidReads = 0
		for _ = 1, 10 do
			wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
			wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
		end
		return ("reads=%s"):format(guidReads)
	end,
	pins = {
		{ "", "reads=0" },
	},
})
