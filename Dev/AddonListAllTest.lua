-- /cine debug addonlist: with "Default Addon list opening to All" on
-- (QoL/AddonListAll.lua), does the game's AddOns window open on All, and does
-- a change made there survive the window's own Reload UI? (2026-11-21: with
-- our secure cover over Reload UI on Forever, nothing was ever saved; the
-- cover's gone.) One addon is the test's (the first that isn't Cinematic or
-- Blizzard's); the test flips its tick itself, for All characters.
-- A kit test (Dev/TestKit.lua), its steps:
--   1 open     the window opened: PASS when its dropdown says All, put there by
--              our code, and no cover of ours is on the window. Its tick
--              flipped; then YOU click Reload UI (the window's own: the kit
--              picks up after it, as after its own Reload button).
--   2 saved    after that reload: PASS when the flip was kept. Flipped back;
--              YOU click Reload UI once more.
--   3 back     after that reload: PASS when it's back as it was.
-- Blocked actions in between: the kit's per-step counts. Into
-- CinematicDB.addonListLog (the kit's), with screenshots. The setting put
-- back at the end (the kit's undo), CineMode the kit's. Dev copy only.
local _, ns = ...

-- (Across the reloads: the test's addon and its ticks.)
local function State() return CinematicDB and CinematicDB.addonListTest end

-- Enabled for All characters: 0 none, 1 some, 2 all. And for you.
local function Enabled(name, character)
	local ok, value = pcall(C_AddOns.GetAddOnEnableState, name, character)
	return ok and value or nil
end
local function Flip(name, on)
	if on then C_AddOns.EnableAddOn(name) else C_AddOns.DisableAddOn(name) end
end
local function StateText(name)
	return ("All %s, you %s, loaded %s"):format(tostring(Enabled(name, nil)), tostring(Enabled(name, UnitName("player"))),
		tostring(C_AddOns.IsAddOnLoaded(name)))
end

local function DropdownText(list)
	local dropdown = list and list.Dropdown
	if not dropdown then return nil end
	local ok, text = pcall(function()
		return (dropdown.GetText and dropdown:GetText()) or (dropdown.Text and dropdown.Text:GetText())
	end)
	return ok and text or nil
end

local function Window()
	if not _G.AddonList and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_AddOnList") end
	return _G.AddonList
end

-- The window's own Reload UI: the rest of the run kept for the login (as the
-- kit's Reload button does), then a wait that only the reload ends.
local function AskReload(r, what)
	r:SaveResume()
	r:WaitFor(("%s Click Reload UI in the AddOns list (bottom right): the test picks up after it."):format(what),
		{ check = function() return false end })
end

-- Step 1: opened on All, the test addon flipped, waits for your Reload UI.
local function Open(r)
	if InCombatLockdown() then
		r:WaitFor("Leave the fight first: the AddOns window can't open in one.", { events = { "PLAYER_REGEN_ENABLED" } })
	end
	CinematicDB.addonListTest = nil
	r:Log(("you %s, setting was %s, Quality of life page %s"):format(tostring(UnitName("player")),
		tostring(ns.db.addonListAll), tostring(ns.db.handleQuality)))
	r:Set("addonListAll", true)
	if ns.db.handleQuality == false then
		return r:Fail("the Quality of life page is off: the setting can't work")
	end
	local list = Window()
	if not list then return r:Fail("no AddonList window on this client") end
	if list:IsShown() then list:Hide() end
	ns.AddonListAllRestart()
	ShowUIPanel(list)
	r:Sleep(1)
	local text = DropdownText(list)
	local secure, by = true, nil
	if issecurevariable then secure, by = issecurevariable(list, "shouldReload") end
	r:Log(("window shown %s, put on All by us %s, dropdown says %s (ALL %s), cover of ours %s"):format(
		tostring(list:IsShown()), tostring(ns.AddonListAllState().cleared), tostring(text), tostring(ALL),
		tostring(_G.CinematicAddonListReload ~= nil)))
	r:Log(("INFO shouldReload secure %s%s"):format(tostring(secure), by and (", by " .. by) or ""))
	r:Verdict(list:IsShown(), "the window opened")
	r:Verdict(ns.AddonListAllState().cleared, "our code put it on All")
	r:Verdict(text == ALL, "its dropdown says All: " .. tostring(text))
	r:Verdict(_G.CinematicAddonListReload == nil, "no cover of ours made")
	-- The test's addon flipped, for All characters.
	local name
	for i = 1, C_AddOns.GetNumAddOns() do
		local each = C_AddOns.GetAddOnInfo(i)
		if each and each ~= "Cinematic" and each ~= "CinematicDev" and not each:find("^Blizzard_") then
			name = each
			break
		end
	end
	if not name then
		list:Hide()
		return r:Skip("no other addon to flip: nothing more to check")
	end
	local before = Enabled(name, nil)
	local state = { addon = name, before = before, want = (before == 2) and 0 or 2 }
	CinematicDB.addonListTest = state
	r:Keep("addon", name)
	r:Log(("test addon %s before: %s"):format(name, StateText(name)))
	Flip(name, state.want == 2)
	if AddonList_Update then pcall(AddonList_Update) end
	r:Log(("flipped to %s: %s; button says %s"):format(state.want == 2 and "on" or "off", StateText(name),
		tostring(list.OkayButton and list.OkayButton:GetText())))
	r:Shot("open", { behind = list })
	AskReload(r, ("%s was turned %s for All characters."):format(name, state.want == 2 and "on" or "off"))
end

-- Step 2, after the first reload: kept? Then flipped back.
local function Saved(r)
	local state = State()
	if not state then return r:Skip("no flip from step 1 to check") end
	r:Sleep(1)
	local name = state.addon
	r:Log(("after the reload: %s"):format(StateText(name)))
	r:Verdict(Enabled(name, nil) == state.want, ("the change was kept: All %s, wanted %s"):format(
		tostring(Enabled(name, nil)), tostring(state.want)))
	local list = Window()
	ShowUIPanel(list)
	r:Sleep(1)
	Flip(name, state.before == 2)
	if AddonList_Update then pcall(AddonList_Update) end
	r:Log(("flipped back: %s; dropdown says %s; button says %s"):format(StateText(name), tostring(DropdownText(list)),
		tostring(list.OkayButton and list.OkayButton:GetText())))
	r:Shot("back", { behind = list })
	state.flippedBack = true
	AskReload(r, ("Putting %s back as it was."):format(name))
end

-- Step 3, after the second reload: back as it was?
local function Back(r)
	local state = State()
	if not (state and state.flippedBack) then return r:Skip("nothing flipped back in step 2 to check") end
	r:Sleep(1)
	local name = state.addon
	r:Log(("after the reload: %s"):format(StateText(name)))
	r:Verdict(Enabled(name, nil) == state.before, ("back as it was: All %s, was %s"):format(
		tostring(Enabled(name, nil)), tostring(state.before)))
	CinematicDB.addonListTest = nil
end

ns.TestKit.Define({
	name = "addonlist",
	key = "addonList",
	title = "AddOns list on All",
	about = "the AddOns list opens on All and a tick changed there survives its Reload UI (you click Reload UI twice)",
	needs = "Out of a fight, another addon installed (its tick is flipped and put back)",
	settings = { "addonListAll", "handleQuality" },
	files = { "QoL/AddonListAll.lua" },
	-- (A run cut short: the window closed, the test's addon as it was.)
	putBack = function()
		local said = {}
		local state = State()
		if state and state.addon and Enabled(state.addon, nil) ~= state.before then
			Flip(state.addon, state.before == 2)
			said[#said + 1] = state.addon .. " ticked as it was (saved at the next reload)"
		end
		CinematicDB.addonListTest = nil
		if _G.AddonList and _G.AddonList:IsShown() then
			if AddonList_Hide then pcall(AddonList_Hide, false) else _G.AddonList:Hide() end
		end
		return #said > 0 and table.concat(said, ", ") or "the window closed"
	end,
	steps = {
		{ key = "open", title = "the AddOns list opens on All; a tick flipped, then your Reload UI", run = Open },
		{ key = "saved", title = "after the reload: the flip kept; flipped back, then your Reload UI", run = Saved },
		{ key = "back", title = "after the reload: back as it was", handsOff = true, seconds = 2, run = Back },
	},
})
