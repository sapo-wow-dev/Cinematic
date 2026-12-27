-- The game's Options window searched in CineMode (B230, 2026-12-27): a search lists the
-- nameplate and name options with no page picked, so it showed CineMode's values, and a
-- click there turned the player's own off. Yours are in place from the click into the box.
--   python -I Tools/offline/run.py Tools/offline/optionssearchmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/optionssearchmatrix.lua forever --base <ref>
-- (The stand-in game is panelresetmatrix.lua's; fix card Tools/audits/2026-12-12-friend-plates-retake.md.)
--   drawn  which boxes show something else than yours as the first result is drawn
--   set    which aren't as clicked, the search still up
--   ours   as it ends, CineMode still on: its enemy plates on and held again
--   end    which aren't as the player wants, CineMode off
-- type: by a click into the box (focus), or text put in with none (pad).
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
		if fight and not byGame and not FREE[name] then return end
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
	C_CVar.GetCVarInfo = function(name) return C_CVar.GetCVar(name), "0", true, false, false, not FREE[name], false end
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
local function Wrong(want)
	local list = {}
	for _, box in ipairs(BOXES) do
		if cvars[box[1]] ~= want then list[#list + 1] = box[2] end
	end
	return #list == 0 and "none" or #list == #BOXES and "all" or table.concat(list, " ")
end

local scripts, text, focus = {}, "", false
local box = { GetText = function() return text end, HasFocus = function() return focus end,
	HookScript = function(_, script, fn) scripts[script] = scripts[script] or {} table.insert(scripts[script], fn) end }
SettingsPanel = SettingsPanel or {}
SettingsPanel.SearchBox = box
local function Script(script) for _, fn in ipairs(scripts[script] or {}) do fn(box) end end
local function Type(words) text = words Script("OnTextChanged") Frame(0.03) end
local function Focus(on) focus = on Script(on and "OnEditFocusGained" or "OnEditFocusLost") Frame(0.03) end

dofile("Tools/offline/matrix.lua").Run({
	name = "options-search",
	fixed = { client = client },
	dims = {
		{ "cine", { "on", "off" } },
		{ "yours", { "0", "1" } },
		{ "click", { "none", "0", "1" } },
		{ "type", { "focus", "pad" } },
		{ "leave", { "clear", "close", "other", "plates" } },
	},
	cell = function(c)
		cine, text, focus = false, "", false
		Say("SettingsPanel.OnHide")
		Pass()
		byGame = true
		for _, each in ipairs(BOXES) do SetCVar(each[1], c.yours) end
		byGame = false
		Pass()
		cine = c.cine == "on"
		Pass()
		Say("Settings.CategoryChanged", OTHER) -- (the window opens on its first page)
		Frame(0.03)
		if c.type == "focus" then Focus(true) end
		-- (No click into the box: the first result is drawn before we hear of it; its boxes follow the settings after.)
		local drawn = c.type == "pad" and "-" or Wrong(c.yours)
		Type("nameplate")
		local want = c.yours
		if c.click ~= "none" then
			want = c.click
			byGame = true
			for _, each in ipairs(BOXES) do if cvars[each[1]] ~= want then SetCVar(each[1], want) end end
			byGame = false
		end
		Pass()
		local set = Wrong(want)
		if c.leave == "clear" then
			Type("")
			if focus then Focus(false) end
		elseif c.leave == "close" then
			text, focus = "", false
			Say("SettingsPanel.OnHide")
		else
			-- (Another page picked: the game empties the box, its script a frame later.)
			local page = c.leave == "plates" and PLATES or OTHER
			if c.leave == "plates" then ns.PlatesPageClick(PLATES) end
			text = ""
			Say("Settings.CategoryChanged", page)
			Script("OnTextChanged")
			if focus then Focus(false) end
			if c.leave == "plates" then
				Pass()
				if Wrong(want) ~= "none" then set = set .. ", page " .. Wrong(want) end
				Say("SettingsPanel.OnHide")
			end
		end
		Pass()
		local ours = c.cine == "off" and "-" or cvars.nameplateShowEnemies == "1" and ns.IsCVarHeld("nameplateShowEnemies") and "yes" or "NO"
		cine = false
		Pass()
		return ("drawn %s; set %s; ours %s; end %s"):format(drawn, set, ours, Wrong(want))
	end,
	expect = function(c)
		return ("drawn %s; set none; ours %s; end none"):format(c.type == "pad" and "-" or "none", c.cine == "on" and "yes" or "-")
	end,
})
-- luacheck: pop
