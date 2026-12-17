-- /cine debug respectedit: the boxes and the NPC Names dropdown under the
-- Respect Blizzard setting rows (Options.lua's RespectBox, Plates/FollowGame.lua's
-- SetGame / SetNPCNames). Ledger: Tools/tests/respectedit.md. In CineMode, the
-- box ticked on each of the six tabs. Steps:
--   1 plates  Friendly, Friendly NPCs and Enemy tabs of Nameplates
--   2 names   Friendly, Enemy and Friendly NPCs tabs of Names
-- Each tab: opened as a player gets to it (ns.FindSetting), every box shown
-- with nothing over it (r:Overlaps), then each box clicked for real
-- (CheckButton:Click, its OnClick): your option reads flipped, the game's own
-- value is what CineMode holds or what you set (live for a free setting, saved
-- to put back for a held one), the box shows it; clicked back, as it was. The
-- NPC Names dropdown: each choice written the way its menu does, the game's
-- five settings checked against the game's own table, the dropdown's words,
-- and the menu opened once for a shot. A shot of every tab. Out of a fight.
-- Your options are put back (putBack). Into CinematicDB.respectEditTestLog.
-- Dev copy only. Offline: Tools/offline/followgameedit.lua.
local _, ns = ...

local TABS = {
	{ "Nameplates, Friendly", "followFriendlyPlates", "row:plate:Friends" },
	{ "Nameplates, Friendly NPCs", "followFriendlyNPCs", "row:plate:FriendlyNPCs" },
	{ "Nameplates, Enemy", "followEnemyPlates", "row:plate:EnemyNPCs" },
	{ "Names, Friendly", "followFriendlyNames", "row:name:Friends" },
	{ "Names, Enemy", "followEnemyNames", "row:name:Enemies" },
	{ "Names, Friendly NPCs", "followFriendlyNPCNames", "row:name:ServiceNPCs" },
}
local KEYS = {}
for _, tab in ipairs(TABS) do KEYS[#KEYS + 1] = tab[2] end

local kept = {} -- (the options kept this run, once each)
local function Yours(r, cvar)
	if kept[cvar] then return end
	kept[cvar] = true
	local value = ns.follow.Own(cvar)
	r:Keep("yours:" .. cvar, value == nil and "<nil>" or tostring(value))
end

local function Open(r, id)
	local asked = GetTime()
	local ok, text = pcall(ns.FindSetting, id)
	r:Log(("  /cine find %s said: %s"):format(id, ok and tostring(text) or ("error " .. tostring(text))))
	r:Sleep(0.3)
	for _ = 1, 47 do
		if (ns.findSettledAt or 0) >= asked then break end
		r:Sleep(0.1)
	end
	r:Sleep(0.4)
end

local function Line(cvar)
	local saved = ns.db.savedCVars and ns.db.savedCVars[cvar]
	return ("%s: live %s, saved to put back %s, held %s"):format(cvar, tostring(GetCVar(cvar)), tostring(saved),
		tostring(ns.IsCVarHeld and ns.IsCVarHeld(cvar)))
end

-- One box clicked and clicked back.
-- A click now asks first (ns.AskGameSetting): the box stays as it was, the popup says what changes, and
-- Accept (its apply, called here) writes it. Cancel = apply never called.
local function ClickAsked(r, item, tab, cvar, was)
	local kept, text, apply = ns.ShowPopup, nil, nil
	ns.ShowPopup = function(_, words, _, fn) text, apply = words, fn end
	item.check:Click()
	ns.ShowPopup = kept
	r:Verdict(text ~= nil and text:find(item.spec.label, 1, true) ~= nil and text:find("Change your game setting?", 1, true) ~= nil,
		("%s / %s: the click asks first, naming it"):format(tab, item.spec.label))
	r:Verdict(ns.follow.IsOn(cvar) == was and item.check:GetChecked() == was,
		("%s / %s: nothing changed before Accept"):format(tab, item.spec.label))
	if apply then apply() end
end
local function Click(r, item, tab)
	local cvar = item.cvar
	if not item.check:IsEnabled() then return r:Log(("  %s (%s): greyed under its parent, not clicked"):format(item.spec.label, cvar)) end
	Yours(r, cvar)
	local was = ns.follow.IsOn(cvar)
	local liveWas = GetCVar(cvar)
	local held = ns.IsCVarHeld and ns.IsCVarHeld(cvar) or false
	-- (Why a held one may be written live instead of saved: SetYourCVar's two ways, qa28b's Enemy nameplates.)
	r:Log(("  before the click: %s; kept as yours %s, a set holds it %s (by name as written: %s)"):format(Line(cvar),
		tostring(ns.db.cvarsLeftAlone and ns.db.cvarsLeftAlone[cvar]), tostring(ns.CVarHolder(cvar)),
		tostring(ns.CVarHolder(cvar:lower()))))
	ClickAsked(r, item, tab, cvar, was)
	r:Sleep(0.6)
	r:Log("  after the click: " .. Line(cvar))
	local want = was and "0" or "1"
	r:Verdict(ns.follow.IsOn(cvar) == not was, ("%s / %s: your option reads %s"):format(tab, item.spec.label, was and "off" or "on"))
	r:Verdict(item.check:GetChecked() == not was, ("%s / %s: the box shows it"):format(tab, item.spec.label))
	if held and ns.IsCVarHeld(cvar) then
		r:Verdict(GetCVar(cvar) == liveWas and ns.db.savedCVars[cvar] == want,
			("%s / %s: held by CineMode: ours stays (%s), yours (%s) saved to put back"):format(tab, item.spec.label,
			tostring(GetCVar(cvar)), tostring(ns.db.savedCVars[cvar])))
	elseif held then
		-- (q83a4's main log: with the game's Enemy nameplates off, the page's own follow logic lets the
		-- whole enemy set go at once ("nameplateShowEnemies back to 0"), so yours is the live value: by design.)
		r:Verdict(GetCVar(cvar) == want, ("%s / %s: its set let go by the follow logic, yours live (%s)"):format(
			tab, item.spec.label, tostring(GetCVar(cvar))))
	else
		r:Verdict(GetCVar(cvar) == want, ("%s / %s: written live (%s)"):format(tab, item.spec.label, tostring(GetCVar(cvar))))
	end
	ClickAsked(r, item, tab, cvar, not was)
	r:Sleep(0.6)
	r:Verdict(ns.follow.IsOn(cvar) == was and item.check:GetChecked() == was, ("%s / %s: clicked back, as it was"):format(tab, item.spec.label))
end

local function Dropdown(r, item, tab, enemy)
	local follow = ns.follow
	for _, cvar in ipairs(follow.NPC_ORDER) do Yours(r, cvar) end
	local menu = item.menu
	r:Verdict(menu and menu:IsVisible() or false, tab .. ": the NPC Names dropdown is shown")
	if not menu then return end
	local hits = r:Overlaps(menu, _G.SettingsPanel or UIParent)
	r:Verdict(#hits == 0, ("%s: nothing over the dropdown%s"):format(tab, #hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
	local names = { "NPC_NAMES_DROPDOWN_TRACKED", "NPC_NAMES_DROPDOWN_HOSTILE", "NPC_NAMES_DROPDOWN_INTERACTIVE",
		"NPC_NAMES_DROPDOWN_ALL", "NPC_NAMES_DROPDOWN_NONE" }
	for _, choice in ipairs({ 3, 1, 4, 5, 2 }) do
		local wrote = follow.SetNPCNames(choice)
		r:Sleep(0.7)
		local game = _G[names[choice]] or names[choice]
		local shown = menu.GetText and menu:GetText() or "?"
		r:Log(("  choice %d: wrote %s, reads %s, dropdown says %q (the game: %q)"):format(choice, tostring(wrote),
			tostring(follow.NPCChoice(enemy)), tostring(shown), tostring(game)))
		r:Verdict(wrote and follow.NPCChoice(enemy) == choice and shown == game,
			("%s: choice %d (%s) written, read back, and the dropdown says so"):format(tab, choice, game))
		-- (The game's own words for the five settings, from what it holds now.)
		local line = {}
		for _, cvar in ipairs(follow.NPC_ORDER) do line[#line + 1] = Line(cvar) end
		r:Log("    " .. table.concat(line, " | "))
	end
	local okOpen, err = pcall(function() menu:OpenMenu() end)
	r:Log(("  menu opened: %s"):format(okOpen and "yes" or tostring(err)))
	r:Sleep(0.8)
	r:Shot(tab .. ", the NPC Names menu open", { behind = _G.SettingsPanel })
	pcall(function() menu:CloseMenu() end)
	r:Sleep(0.3)
end

local function Tab(r, tab)
	local name, key, id = tab[1], tab[2], tab[3]
	if ns.db[key] ~= true then
		r:Set(key, true)
		ns.follow.SetBox(key, true)
	end
	Open(r, id)
	local items = ns.follow.edits and ns.follow.edits[key]
	if not items then return r:Fail(name .. ": no edit boxes made for " .. key) end
	local panel = _G.SettingsPanel or UIParent
	local shown, clear = 0, 0
	for _, item in ipairs(items) do
		local control = item.check or item.menu
		if control and control:IsVisible() then
			shown = shown + 1
			local hits = r:Overlaps(control, panel)
			if #hits == 0 then clear = clear + 1
			else r:Log(("  %s covers: %s"):format(item.spec and item.spec.label or "NPC names", table.concat(hits, ", "))) end
		end
	end
	r:Log(("%s: %d boxes/dropdown shown of %d made, %d with nothing over them"):format(name, shown, #items, clear))
	r:Verdict(shown > 0 and shown == clear, name .. ": its boxes shown with nothing over them")
	-- The grouping frame and its caption "Your game options": shown, the caption clear, every box inside it.
	local group, caption = items.group, items.caption
	r:Verdict(group and group:IsVisible() and caption and caption:IsVisible() or false, name .. ": the group frame and caption are shown")
	if group and caption then
		local hits = r:Overlaps(caption, panel)
		r:Verdict(#hits == 0, ("%s: nothing over the caption%s"):format(name, #hits > 0 and (": " .. table.concat(hits, ", ")) or ""))
		local gl, gr, gt, gb = group:GetLeft(), group:GetRight(), group:GetTop(), group:GetBottom()
		local out = 0
		for _, item in ipairs(items) do
			local control = item.check or item.menu
			if control and control:IsVisible() then
				local l, rr, t, b = control:GetLeft(), control:GetRight(), control:GetTop(), control:GetBottom()
				if item.text and item.text:IsVisible() then rr = math.max(rr or 0, item.text:GetRight() or 0) end
				if not (gl and l and l >= gl and rr <= gr and t <= gt and b >= gb) then
					out = out + 1
					r:Log(("  %s sticks out of the group frame"):format(item.spec and item.spec.label or "NPC names"))
				end
			end
		end
		r:Verdict(out == 0, name .. ": every box and its words inside the group frame")
	end
	r:Shot(name .. ", boxes", { behind = panel })
	for _, item in ipairs(items) do
		if item.check and item.check:IsVisible() then Click(r, item, name)
		elseif item.menu and item.menu:IsVisible() then Dropdown(r, item, name, key == "followEnemyNames") end
	end
end

local function Tabs(from, to)
	return function(r)
		if InCombatLockdown() then return r:Skip("in a fight: plate and name options can't change") end
		-- (The page is built when first opened: Tab opens it, then looks for its boxes. qa28b looked first.)
		if not (ns.IsCineModeOn() or ns.TestSteps.Cine(r, true, { keep = "cineWas" })) then return end
		for i = from, to do Tab(r, TABS[i]) end
	end
end

local function PutBack(extra)
	local wrong = {}
	for key, value in pairs(extra or {}) do
		local cvar = type(key) == "string" and key:match("^yours:(.+)$")
		if cvar and value ~= "<nil>" then
			ns.SetYourCVar(cvar, value)
			if not ns.follow.Own(cvar) or tostring(ns.follow.Own(cvar)) ~= tostring(value) then
				wrong[#wrong + 1] = cvar .. " " .. tostring(ns.follow.Own(cvar)) .. ", was " .. tostring(value)
			end
		end
	end
	kept = {}
	local was = extra and extra.cineWas
	if type(was) == "boolean" and ns.IsCineModeOn() ~= was and rawget(_G, "Cinematic_ToggleCineMode") then
		Cinematic_ToggleCineMode()
	end
	if SettingsPanel and SettingsPanel:IsShown() and ns.TestKit.CloseSettings then ns.TestKit.CloseSettings() end
	return #wrong == 0 and "your options put back, all as they were" or ("NOT as they were: " .. table.concat(wrong, ", "))
end

ns.TestKit.Define({
	name = "respectedit",
	key = "respectEditTest",
	title = "Respect Blizzard setting: edit your game options",
	about = "the boxes and NPC Names dropdown on six tabs, clicked in CineMode, read back, put back",
	needs = "Out of a fight",
	gamepad = false, -- (the gamepad UI's Settings opens its own way)
	cineMode = true, -- (on for the run: the held case)
	settings = KEYS,
	cvars = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyMinions", "nameplateShowEnemyMinus",
		"nameplateShowFriendlyPlayers", "nameplateShowFriends", "nameplateShowFriendlyPlayerMinions",
		"nameplateShowFriendlyMinions", "nameplateShowFriendlyNPCs", "UnitNameOwn", "UnitNameFriendlyPlayerName",
		"UnitNameFriendlyMinionName", "UnitNameEnemyPlayerName", "UnitNameEnemyMinionName",
		"UnitNameNonCombatCreatureName", "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC",
		"UnitNameInteractiveNPC", "UnitNameNPC", "ShowQuestUnitCircles" },
	files = { "Plates/FollowGame.lua", "Options.lua" },
	putBack = PutBack,
	finish = function() kept = {} end,
	steps = {
		{ key = "plates", title = "Nameplates: Friendly, Friendly NPCs, Enemy", seconds = 150, handsOff = true, run = Tabs(1, 3) },
		{ key = "names", title = "Names: Friendly, Enemy, Friendly NPCs", seconds = 150, handsOff = true, run = Tabs(4, 6) },
	},
})
