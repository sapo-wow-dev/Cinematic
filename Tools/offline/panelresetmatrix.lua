-- The game's Nameplates options (Options > Nameplates) through CineMode going
-- on and off: a player sets every box there with CineMode on, switches it off,
-- sets them again, switches it on (support 2026-12-12: "resets that panel").
--   python -I Tools/offline/run.py Tools/offline/panelresetmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/panelresetmatrix.lua forever --base <ref>
-- The real plate and name passes (ns.UpdatePlates, ns.UpdateCVars) and held
-- settings on a stand-in game. A box is clicked as the game's options do it:
-- only one that shows something else than what's wanted is written.
-- Till 2026-12-12 the page showed CineMode's values, so a box that already
-- looked right got no click and yours from before came back. Now the page
-- shows yours while it's open (Core.lua's parked holds; fix card
-- Tools/audits/2026-12-12-friend-plates-retake.md). The page opens and closes
-- by the window's own events, as the game sends them.
-- panel-reset names the boxes that show something else than the player wants:
--   set    CineMode on, the page open, everything just set
--   off    the page closed, CineMode switched off (nothing touched since)
--   on     set again out of CineMode, then CineMode on and the page open
--   off2   closed, CineMode off again
-- panel-when: CineMode or a fight coming and going with the page open.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local BOXES = { -- (cvar, its short name)
	{ "nameplateShowAll", "always" }, { "nameplateShowEnemies", "enemies" },
	{ "nameplateShowEnemyMinions", "enemyMinions" }, { "nameplateShowEnemyMinus", "enemyMinor" },
	{ "nameplateShowFriendlyPlayers", "friends" }, { "nameplateShowFriendlyPlayerMinions", "friendMinions" },
	{ "nameplateShowOnlyNameForFriendlyPlayerUnits", "friendNameOnly" },
	{ "nameplateShowFriendlyNPCs", "friendlyNPCs" }, { "nameplateShowOffscreen", "offscreen" },
	{ "UnitNameOwn", "myName" }, { "UnitNameNPC", "npcAll" }, { "UnitNameHostleNPC", "npcHostile" },
	{ "UnitNameInteractiveNPC", "npcInteractive" }, { "UnitNameFriendlySpecialNPCName", "npcSpecial" },
	{ "UnitNameNonCombatCreatureName", "critters" }, { "UnitNameFriendlyPlayerName", "friendNames" },
	{ "UnitNameFriendlyMinionName", "friendMinionNames" }, { "UnitNameEnemyPlayerName", "enemyNames" },
	{ "UnitNameEnemyMinionName", "enemyMinionNames" },
}
local cvars = {}
for _, box in ipairs(BOXES) do cvars[box[1]] = "1" end
local now, cine, group, place, fight = 1000, false, false, nil, false
local PLATES, OTHER = { GetID = function() return 77 end }, { GetID = function() return 5 end }
local heard, timers, writes = {}, {}, 0
-- (As WoW Forever flags them, Tools/engine/api/forever-cvars.txt.)
local FREE = { nameplateShowEnemies = true, nameplateShowFriendlyPlayers = true, nameplateShowEnemyMinions = true,
	nameplateShowAll = true, nameplateShowOnlyNameForFriendlyPlayerUnits = true, nameplateShowFriendlyPlayerMinions = true,
	nameplateShowFriendlyNPCs = true }
-- (Retail flags no name setting: a write in a fight takes, and sets off blocked
-- actions, rule retail.cvar.unitname-fight-blocked. noise: ours that did.)
local noise = 0
local function NoisyName(name) return client == "retail" and name:find("^UnitName") ~= nil end
local byGame = false -- (the game's own code writes: no fight stops it)
local ns, W

local function Install(w)
	W = w
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(name)
		if cvars[name] ~= nil then return cvars[name] end
		return gameGet(name)
	end
	C_CVar.SetCVar = function(name, value)
		value = tostring(value)
		if fight and not byGame and NoisyName(name) then
			noise = noise + 1
		elseif fight and not byGame and not FREE[name] then
			return
		end
		local was = cvars[name]
		writes = writes + 1
		cvars[name] = value
		if was ~= value then W.Fire("CVAR_UPDATE", name, value) end
	end
	GetCVar = C_CVar.GetCVar
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl and tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	C_CVar.GetCVarInfo = function(name) return C_CVar.GetCVar(name), "0", true, false, false, not FREE[name] and not NoisyName(name), false end
	Settings = Settings or {}
	Settings.NAMEPLATE_OPTIONS_CATEGORY_ID = 77
	EventRegistry = { RegisterCallback = function(_, event, fn)
		heard[event] = heard[event] or {}
		table.insert(heard[event], fn)
	end }
	IsInGroup = function() return group end
	UnitIsPVP = function() return false end
	IsInInstance = function() return false, "none" end
end
ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
ns.PlateSuffix = function() return place end
ns.GetPlaceType = function() return nil end
ns.db.handlePlates = true

local function Frame(step)
	now = now + step
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
	ns.UpdateCVars(cine)
	ns.UpdatePlates(cine, step)
	if cine ~= ns.lastCinematic then
		ns.lastCinematic = cine
		if ns.plates.FriendsYours then ns.plates.FriendsYours(cine) end
	end
end
local function Pass()
	if ns.BumpSettings then ns.BumpSettings() end
	for _ = 1, 24 do Frame(0.5) end
end
local function Say(event, ...) for _, fn in ipairs(heard[event] or {}) do fn(nil, ...) end end
-- (The window opens on its first page, then the Nameplates line is clicked.)
local function Open()
	Say("Settings.CategoryChanged", OTHER)
	if ns.PlatesPageClick then ns.PlatesPageClick(PLATES) end
	Say("Settings.CategoryChanged", PLATES)
	Frame(0.03)
end
local function Close()
	Say("SettingsPanel.OnHide")
	Frame(0.03)
end
local function Click(want)
	byGame = true
	for _, box in ipairs(BOXES) do
		if cvars[box[1]] ~= want then SetCVar(box[1], want) end
	end
	byGame = false
	Pass()
end
local function SetAll(want)
	Open()
	Click(want)
end
local function Wrong(want)
	local list = {}
	for _, box in ipairs(BOXES) do
		if cvars[box[1]] ~= want then list[#list + 1] = box[2] end
	end
	return #list == 0 and "none" or #list == #BOXES and "all" or table.concat(list, " ")
end

local function Cell(c)
	cine, place, group = false, nil, false
	ns.db.handlePlates, ns.db.handleNames = true, true
	Pass()
	ns.db.savedCVars, ns.db.cvarsBefore, ns.db.cvarsLeftAlone = {}, nil, {}
	for _, box in ipairs(BOXES) do SetCVar(box[1], c.before == "on" and "1" or "0") end
	group = false
	place = c.place == "dungeon" and "Instances" or nil
	Pass()
	local want = c.want == "on" and "1" or "0"
	if c.fix == "pages" or c.fix == "plates" then ns.db.handlePlates = false end
	if c.fix == "pages" then ns.db.handleNames = false end
	cine = true
	Pass()
	if arg[2] == "show" then
		local held = {}
		for _, box in ipairs(BOXES) do held[#held + 1] = box[2] .. "=" .. cvars[box[1]] .. (ns.IsCVarHeld(box[1]) and "h" or "") end
		print("IN CINE " .. table.concat(held, " "))
	end
	SetAll(want)
	if c.fix == "keep" then for _, box in ipairs(BOXES) do ns.KeepYourCVar(box[1]) end end
	local seen = { "set: " .. Wrong(want) }
	Close()
	Pass()
	cine = false
	Pass()
	seen[#seen + 1] = "off: " .. Wrong(want)
	SetAll(want)
	Close()
	cine = true
	Pass()
	Open()
	seen[#seen + 1] = "on: " .. Wrong(want)
	Close()
	cine = false
	Pass()
	seen[#seen + 1] = "off2: " .. Wrong(want)
	return table.concat(seen, "; ")
end

dofile("Tools/offline/matrix.lua").Run({
	name = "panel-reset",
	fixed = { client = client },
	dims = {
		{ "before", { "on", "off" } },
		{ "want", { "off", "on" } },
		{ "place", { "world", "dungeon" } },
		{ "fix", { "none", "plates", "pages", "keep" } },
	},
	cell = Cell,
	pins = { { "", "set: none; off: none; on: none; off2: none" } },
})

-- What comes with the page open: yours "1" for all or "0", every box then set
-- to the other value (or none touched). shows: the page after it, wrong boxes;
-- held: the page closed and CineMode on: are the plates CineMode needs on?;
-- after: CineMode off, wrong boxes.
local NEEDS = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyMinions", "nameplateShowFriendlyNPCs" }
local function Needs()
	for _, cvar in ipairs(NEEDS) do if cvars[cvar] ~= "1" then return "no" end end
	return "yes"
end
local function Fight(on)
	fight = on
	W.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
dofile("Tools/offline/matrix.lua").Run({
	name = "panel-when",
	fixed = { client = client },
	dims = {
		{ "own", { "on", "off" } },
		{ "touch", { "none", "all" } },
		-- (opened: CineMode goes on with the page open; toggled: off and on
		-- again; fightopen: opened and closed in a fight, fightin: a fight starts
		-- and ends with it open; fightclose: closed in one; other: another page
		-- picked, the window open; twice: opened, closed, opened; logout.)
		{ "way", { "plain", "opened", "toggled", "fightopen", "fightin", "fightclose", "other", "twice", "logout" } },
	},
	cell = function(c)
		if fight then Fight(false) end
		cine, place = false, nil
		Close()
		ns.db.handlePlates, ns.db.handleNames = true, true
		Pass()
		ns.db.savedCVars, ns.db.cvarsBefore, ns.db.cvarsLeftAlone = {}, nil, {}
		local own = c.own == "on" and "1" or "0"
		local want = c.touch == "all" and (own == "1" and "0" or "1") or own
		for _, box in ipairs(BOXES) do SetCVar(box[1], own) end
		Pass()
		if c.way ~= "opened" then
			cine = true
			Pass()
		end
		if c.way == "fightopen" then Fight(true) end
		Open()
		if c.way == "opened" then
			cine = true
			Pass()
		elseif c.way == "fightin" then Fight(true)
		elseif c.way == "twice" then
			Close()
			Open()
		end
		Click(want)
		if c.way == "toggled" then
			cine = false
			Pass()
			cine = true
			Pass()
		end
		local seen = { "shows: " .. Wrong(want) }
		if c.way == "fightin" then Fight(false) end
		if c.way == "fightclose" then Fight(true) end
		if c.way == "logout" then
			W.Fire("PLAYER_LOGOUT")
			return seen[1] .. "; saved: " .. Wrong(want)
		end
		if c.way == "other" then
			Say("Settings.CategoryChanged", OTHER)
			Frame(0.03)
		else
			Close()
		end
		Pass()
		if c.way == "fightopen" or c.way == "fightclose" then
			Fight(false)
			Pass()
		end
		seen[#seen + 1] = "held: " .. Needs()
		cine = false
		Pass()
		seen[#seen + 1] = "after: " .. Wrong(want)
		return table.concat(seen, "; ")
	end,
	pins = {
		{ "", "shows: none; held: yes; after: none" },
		{ "way=logout", "shows: none; saved: none" },
		-- (Known limit: opened in a fight, the ones the game locks then can't
		-- be put back to yours, so one that already looks right gets no click.
		-- enemyNames was one from f7f4aae2 till they start on Always, 2026-12-27: CineMode doesn't switch them off then.)
		{ "own=on touch=all way=fightopen",
			"shows: none; held: yes; after: myName npcAll npcInteractive npcSpecial critters friendMinionNames" },
		{ "own=off touch=all way=fightopen", "shows: none; held: yes; after: enemyMinor" },
	},
})

-- What it costs: nothing written with CineMode off, and nothing twice.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(detail) .. ")")
end
-- (45 blocked lines on Retail from the Options search box in a fight, 2026-12-29.)
Check("a fight: no name setting written that sets off blocked actions", noise == 0, noise)
for _, box in ipairs(BOXES) do SetCVar(box[1], "1") end
cine = false
Pass()
writes = 0
Open()
Close()
Check("CineMode off: the page open and closed writes nothing", writes == 0, writes)
cine = true
Pass()
writes = 0
Open()
local opened = writes
Pass()
Check("CineMode on: opening writes each changed box once, then nothing", opened > 0 and opened <= #BOXES and writes == opened,
	("%d, then %d"):format(opened, writes - opened))
Close()
Check("closing writes the same ones back once", writes == opened * 2, writes - opened)
Say("Settings.CategoryChanged", OTHER)
Close()
Check("another options page: nothing", writes == opened * 2, writes - opened * 2)
-- luacheck: pop
