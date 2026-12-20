-- Cinematic: support for other addons. Each one's file (Support/) adds its rows
-- for the Advanced Frames page (plain data: the page lists them installed or
-- not) and any setup code, which only runs once that addon has loaded. So an
-- addon that isn't loaded costs nothing beyond its rows.
local ADDON_NAME, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("AddonSupport.lua")
local L = ns.L

-- Other addons' frames faded out of the box, listed on the Advanced Frames page.
-- Each fades as its own group ("addon:<key>") while its addon is loaded and
-- it isn't switched off (db.addonFrames[key] = false). names: its named
-- frames. about: what they are, for the options page (note: more to say there).
-- patterns: name patterns for top-level frames numbered per window.
-- match(frame): whether an unnamed frame on UIParent is one of its
-- own, for addons that don't name their frames (those can't be added with
-- /cine add, which saves frames by name). short: a shorter label, if needed.
-- suite: listed once, under this name, among the addons not installed.
-- hookAlpha: its frames set their own alpha all the time, so follow it at once
-- (see HookOwnAlpha in Frames.lua). loaded: set once its addon has loaded.
-- noBackoff: its frames set their alpha every frame by design, so they're never
-- let be for a few seconds when they pass 30 a second (Conflicts.lua, as Ours).
-- shownByDefault: its Always on to start with (left alone till you switch
-- it), for frames there to be read while they're up (Spoken's subtitles).
-- follows: a HUD row key whose ticks (Always too) it takes until set
-- (ns.ROW_FALLBACK), for frames that stood in for a game frame on its row
-- before getting their own (RestedXP's guide and the Quest tracker row).
ns.ADDON_FRAMES = {}
ns.ADDON_SHOWN_BY_DEFAULT = {} -- key -> true, from shownByDefault

-- Addons supported with no frames to list: on the Advanced Frames page all
-- the same, with what's done for them (works) in place of the columns. about:
-- the same said at more length, for its tooltip.
ns.ADDON_NOTES = {}

-- Whether another addon is in, for code outside a setup: ask it before any
-- of that addon's support runs, on every path (the frames' and plates'
-- passes, events, timers). Cheap: a yes is kept (an addon can't unload), a no
-- till the next addon loads, as one can load late (after this one, or on
-- demand after login). Tools/offline/noaddons.lua checks nothing of an
-- addon's support runs with it not loaded, and that this follows late loads.
do
	local up, notUp = {}, {}
	local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	-- (Its support switched off on the Addons page: as if it weren't in, so
	-- no path of ours reaches into it, not only its setup (ns.AddonSupportOn).
	-- Questie's plate marks, tooltip lines and item button still did. Audit
	-- 2026-11-22. As the box was at login, as it says (it counts after a
	-- reload): read live, unticking it stopped our own put-back code too, its
	-- hidden target icon and moved plate icons left so till the reload.)
	local offAtLoad
	local function OffAtLoad(name)
		if not offAtLoad then
			local db = ns.db or _G.CinematicDB
			if type(db) ~= "table" then return false end -- (saved settings not in yet: asked again)
			offAtLoad = {}
			for addon, off in pairs(type(db.addonSupportOff) == "table" and db.addonSupportOff or {}) do
				offAtLoad[addon] = off
			end
		end
		return offAtLoad[name] == true
	end
	-- (Tools/offline/questiegate.lua: a reload, the box read again.)
	function ns.ForgetAddonSupportAtLoad() offAtLoad = nil end
	-- (The same record for a setup's gate (OnLoaded): an addon loading late
	-- with its box changed since login ran its setup by the box as it is now,
	-- our paths into it as it was. 2026-11-23, questiegatematrix.)
	ns.AddonSupportOffAtLoad = OffAtLoad
	-- Whether an addon will be loaded this session: loaded already, or on for
	-- this character and loadable (asked as our pages are made, before it
	-- loads; never runs its code). Its Addon Support box off: no.
	function ns.AddonWillLoad(name)
		if OffAtLoad(name) then return false end
		if ns.AddonUp(name) then return true end
		local addons = _G.C_AddOns
		local enable = addons and addons.GetAddOnEnableState or _G.GetAddOnEnableState
		local loadable = addons and addons.IsAddOnLoadable or _G.IsAddOnLoadable
		if not (enable and loadable) then return false end
		-- (No character first: with one, Forever reads the wrong state. Engine
		-- rule forever.addons.enable-no-character. The older global: character first.)
		local okState, state = pcall(enable, name)
		if not okState or type(state) ~= "number" then
			okState, state = pcall(enable, nil, name)
		end
		if not (okState and type(state) == "number" and state > 0) then return false end
		local okLoad, can = pcall(loadable, name)
		return okLoad and (can == true or can == 1) or false
	end
	function ns.AddonUp(name)
		if OffAtLoad(name) then return false end
		if up[name] then return true end
		if notUp[name] or not isLoaded then return false end
		local ok, loaded = pcall(isLoaded, name)
		if ok and (loaded == true or loaded == 1) then
			up[name] = true
			return true
		end
		notUp[name] = true
		return false
	end
	-- (A frame of its own, made as this file loads: before the setups' and the
	-- features' frames, so each addon's ADDON_LOADED clears the no first.)
	local clearer = CreateFrame("Frame")
	clearer:RegisterEvent("ADDON_LOADED")
	clearer:SetScript("OnEvent", function() wipe(notUp) end)
end
-- (Their descriptions are made before the language is known: see Locales.lua.)
ns.OnLanguage(function()
	ns.TranslateFields(ns.ADDON_FRAMES, "about", "note")
	ns.TranslateFields(ns.ADDON_NOTES, "about", "works")
end)

-- Rows that held several frames were split into a row per frame (2026-11-12):
-- each new row names the old one (from), and starts with its settings. In
-- settings (the live ones, or a saved profile's), every row list's entry for
-- the old row ("addon:<key>"; addonFrames and addonsSeen by the bare key),
-- copied to each new row without one, the old entry dropped (unless a row
-- still has that key); in Mouseover groups the old row's place taken by the
-- new ones, and a row following it (rowFollow) follows the first. Safe to run
-- again: nothing's left to carry.
function ns.SplitAddonRows(settings)
	if type(settings) ~= "table" then return end
	local split, live = {}, {}
	for _, known in ipairs(ns.ADDON_FRAMES) do
		live[known.key] = true
		if known.from then
			split[known.from] = split[known.from] or {}
			table.insert(split[known.from], known.key)
		end
	end
	for old, keys in pairs(split) do
		local keep = live[old]
		local oldItem = "addon:" .. old
		for listName, list in pairs(settings) do
			if type(list) == "table" and listName ~= "hoverGroups" and listName ~= "profiles" then
				local bare = listName == "addonFrames" or listName == "addonsSeen"
				local from = bare and old or oldItem
				local value = list[from]
				if value ~= nil then
					for _, key in ipairs(keys) do
						local to = bare and key or "addon:" .. key
						if to ~= from and list[to] == nil then list[to] = value end
					end
					if not keep then list[from] = nil end
				end
				if listName == "rowFollow" and not keep then
					for row, followed in pairs(list) do
						if followed == oldItem then list[row] = "addon:" .. keys[1] end
					end
				end
			end
		end
		for _, group in ipairs(type(settings.hoverGroups) == "table" and settings.hoverGroups or {}) do
			local members = type(group) == "table" and group.members
			if type(members) == "table" then
				local at
				for i, member in ipairs(members) do
					if member == oldItem then at = i break end
				end
				if at then
					local has = {}
					for _, member in ipairs(members) do has[member] = true end
					if not keep then table.remove(members, at) else at = at + 1 end
					for _, key in ipairs(keys) do
						if not has["addon:" .. key] then
							table.insert(members, at, "addon:" .. key)
							at = at + 1
						end
					end
				end
			end
		end
	end
end

-- The addon kit's expectations (Tools/addon-kit/diff.py): with this addon
-- loaded, this probe's field is meant to differ from the no-addons baseline,
-- and why. ns.AddonKitExpect("DaylightUI_Chat", "chat.linesOnly", "linesOnly",
-- "off: its window comes up instead"). field "*": every field of the probe.
-- A difference no line here declares is a FAIL there. Literal strings only:
-- diff.py reads them from the Support files' text. Kept for the dev copy's
-- runner (Dev/AddonKit.lua); a table, nothing runs.
ns.ADDON_KIT_EXPECT = {}
function ns.AddonKitExpect(addon, probe, field, note)
	local list = ns.ADDON_KIT_EXPECT[addon] or {}
	ns.ADDON_KIT_EXPECT[addon] = list
	list[#list + 1] = { probe = probe, field = field, note = note }
end

-- Unnamed frames of another addon left alone on purpose, for the addon test's
-- coverage (Dev/AddonTest.lua): ns.LeaveAlone works by name. A window's
-- screen dim, a login effect: frames nothing of ours touches. Weak keys.
local leftAloneFrames = setmetatable({}, { __mode = "k" })
function ns.LeaveAloneFrame(frame)
	if type(frame) == "table" then leftAloneFrames[frame] = true end
end
function ns.IsLeftAloneFrame(frame)
	return leftAloneFrames[frame] == true
end

local setups = {} -- addon name -> setup functions still to run
local supported = {} -- addon name -> true: has a setup (loaded or not)
local started = false -- (Cinematic itself loaded: the setups can run)

function ns.WhenAddonLoads(addon, setup)
	supported[addon] = true
	setups[addon] = setups[addon] or {}
	table.insert(setups[addon], setup)
end

-- Support switched off on the Addons page (db.addonSupportOff, the
-- account's: addon -> true): its setup doesn't run. Read at load, so a
-- change counts after a /reload (a setup that ran can't be taken back).
-- (CinematicDB itself while ns.db isn't set yet: its ADDON_LOADED may come first.)
function ns.AddonSupportOn(addon)
	local db = ns.db or _G.CinematicDB
	local off = type(db) == "table" and db.addonSupportOff
	return not (type(off) == "table" and off[addon])
end

-- Whether the addon has setup code here (so its support can be switched off).
function ns.HasAddonSetup(addon)
	return supported[addon] or false
end

-- Whether Support/ has anything for the addon: rows, a note or a setup.
function ns.IsSupportedAddon(addon)
	if supported[addon] then
		return true
	end
	for _, list in ipairs({ ns.ADDON_FRAMES, ns.ADDON_NOTES }) do
		for _, known in ipairs(list) do
			if known.addon == addon then
				return true
			end
		end
	end
	return false
end

-- Loaded, or ticked on for this character and so loading this session: for
-- pages built as Cinematic loads, before addons later in the alphabet are in.
function ns.AddOnWillLoad(addon)
	if ns.AddOnLoaded(addon) then return true end
	if not ns.AddOnInstalled(addon) then return false end
	local state = C_AddOns and C_AddOns.GetAddOnEnableState or _G.GetAddOnEnableState
	if not state then return false end
	-- (Its arguments the other way round on older clients.)
	local ok, value = pcall(state, addon, UnitName("player"))
	if not ok or type(value) ~= "number" then ok, value = pcall(state, UnitName("player"), addon) end
	return ok and type(value) == "number" and value > 0
end

local function IsLoaded(addon)
	local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	return isLoaded and isLoaded(addon) and true or false
end

local function OnLoaded(addon)
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.addon == addon then
			known.loaded = true
		end
	end
	local list = setups[addon]
	setups[addon] = nil
	if list and ns.AddonSupportOffAtLoad(addon) then
		ns.Log("support", ("support for %s is switched off (Addons page): its setup didn't run"):format(addon))
		return
	end
	for _, setup in ipairs(list or {}) do
		local ok, err = pcall(setup)
		if not ok then
			ns.Log("error", ("support for %s: %s"):format(addon, tostring(err)))
		end
	end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_LOADED")
watcher:SetScript("OnEvent", function(_, _, addon)
	if addon == ADDON_NAME then
		-- Addons loaded before this one, now that all of its files are in.
		started = true
		local loaded = {}
		for _, known in ipairs(ns.ADDON_FRAMES) do
			loaded[known.addon] = true
		end
		for name in pairs(setups) do
			loaded[name] = true
		end
		for name in pairs(loaded) do
			if IsLoaded(name) then
				OnLoaded(name)
			end
		end
	elseif started then
		OnLoaded(addon)
	end
end)

-- Helpers for the setups ------------------------------------------------------

-- Quest trackers of other addons that do the Quest tracker page's "Show just
-- that quest" (and "Close the gaps") their own way: each tick the game's
-- tracker does it, fn(othersAlpha, quests, timers, active) runs too (quests:
-- quest ID -> true, the ones a reveal shows; timers: the same for a running
-- timer, or nil; active: just those wanted now). It returns whether it has
-- any of them, and sets ns.questFocusOthersUp while it has anything faded or
-- moved, so it's called again till it's all back (Frames.lua).
-- shown(), if given, says whether that addon's tracker is up now (it keeps
-- its own list of quests, so quest progress reveals for any quest then).
ns.QUEST_FOCUS_TRACKERS = {}
ns.questFocusTrackerNames = {} -- (fn -> the addon's name, for /cine debug framepass)
local trackerShown = {}
function ns.AddQuestFocusTracker(fn, name, shown)
	table.insert(ns.QUEST_FOCUS_TRACKERS, fn)
	ns.questFocusTrackerNames[fn] = name
	if shown then trackerShown[#trackerShown + 1] = shown end
end
function ns.QuestTrackerOfAddonUp()
	for _, shown in ipairs(trackerShown) do
		local ok, up = pcall(shown)
		if ok and up then return true end
	end
	return false
end

-- Parts other addons put on Quest talk's bubble (CinematicQuestTalkBubble),
-- e.g. a voice-over addon's Listen button, for buttons they'd otherwise pin
-- to the game's quest window (parked off the screen while ours is up). Each
-- part is { make = fn(bubble), shown = fn(bubble) }: make runs once, when the
-- bubble is first built; shown each time a screen of ours opens.
ns.QUEST_TALK_PARTS = {}
function ns.AddQuestTalkPart(part)
	table.insert(ns.QUEST_TALK_PARTS, part)
end

-- Party and raid frames an addon draws itself, for Heal Vision to fade like the
-- game's (Visions/HealVisionFrames.lua, Scan). fn() returns the global names
-- of the frames HOLDING its member frames (a member = a child with a plain
-- `unit` string, not a `fake` one), or nil while Heal Vision isn't to touch
-- them (its Addon Conflicts pick). Asked at each Heal Vision scan (5 s, and a
-- setting change): keep it to a table read, no garbage.
ns.HEAL_VISION_CELLS = {}
function ns.AddHealVisionCells(fn)
	table.insert(ns.HEAL_VISION_CELLS, fn)
end

-- Another addon's party frames on the Party frames row, in place of the
-- game's: the Party tab's "In use" tags go by it (the game's Edit Mode says
-- nothing about them, so it tagged the row they follow "Not in use" with
-- raid-style party frames on: a player's HealKit, 2026-12-20). state() ->
-- drawing (its party frames are made and on), gameKept (the game's are drawn
-- too). Asked as that page is laid out.
ns.partyStandIns = {}
function ns.AddPartyStandIn(addon, state)
	table.insert(ns.partyStandIns, { addon = addon, state = state })
end
-- The first one drawing now: its name, and whether the game's are drawn too.
function ns.PartyStandIn()
	for _, standIn in ipairs(ns.partyStandIns) do
		local drawing, gameKept = standIn.state()
		if drawing then return standIn.addon, gameKept and true or false end
	end
	return nil
end

-- The same for its raid frames: the Raid card's "Drawn by". state() ->
-- drawing.
ns.raidStandIns = {}
function ns.AddRaidStandIn(addon, state)
	table.insert(ns.raidStandIns, { addon = addon, state = state })
end
function ns.RaidStandIn()
	for _, standIn in ipairs(ns.raidStandIns) do
		if standIn.state() then return standIn.addon end
	end
	return nil
end

-- Features another addon has its own version of: the Addon Conflicts page and
-- window pick whose plays, per feature (Conflicts.lua). Picks, saved for the
-- account in db.conflictPicks by row id ("<addon>:<key>"): "theirs" (the
-- default, and what an unpicked row does: Cinematic's stands aside while
-- theirs is on), "ours" (Cinematic's plays and theirs is hidden at alpha 0
-- while ours is on, its settings left be) or "both".
-- ns.AddConflict(row) lists one: row.key (the feature), addon, label, group
-- ("scenes", "quest" or "style"), about (a line on what it is), theirs (fn:
-- true while the addon's own version is on), ours (fn: true while
-- Cinematic's is; theirs is hidden only then), hide (their frames' global
-- names, or fn returning frames: held at alpha 0 for "ours"), noBoth (one
-- look wins: no Both), styleSwitch (a Style page's switch that stands aside
-- for "theirs": ns.StyleOn), onPick (fn after its pick changes).
ns.CONFLICTS = {}
local conflictById = {}
local PICKS = { theirs = true, ours = true, both = true }
function ns.AddConflict(row)
	row.id = row.addon .. ":" .. row.key
	if conflictById[row.id] then return conflictById[row.id] end
	conflictById[row.id] = row
	table.insert(ns.CONFLICTS, row)
	if ns.OnConflictAdded then ns.OnConflictAdded(row) end
	return row
end

-- A row's pick, and whether the player made it (an unpicked row plays theirs,
-- or its row.default: one that had a pick of its own before, RareScanner's).
function ns.ConflictPick(row)
	local picks = ns.db and ns.db.conflictPicks
	local pick = type(picks) == "table" and picks[row.id]
	if not PICKS[pick] or (pick == "both" and row.noBoth) then
		return row.default or "theirs", false
	end
	return pick, true
end

-- Whether the addon's own version is on now.
function ns.ConflictTheirsOn(row)
	local ok, on = pcall(row.theirs)
	return ok and on and true or false
end

-- Whether Cinematic's version is on now (a row with no ours check: yes).
function ns.ConflictOursOn(row)
	if not row.ours then return true end
	local ok, on = pcall(row.ours)
	return ok and on and true or false
end

-- The row for a feature whose other addon's version is on now, its pick and
-- that addon, or nil.
function ns.ConflictState(key)
	for _, row in ipairs(ns.CONFLICTS) do
		if row.key == key and ns.ConflictTheirsOn(row) then
			return row, (ns.ConflictPick(row)), row.addon
		end
	end
	return nil
end

-- Whether Cinematic's version of a feature stands aside now: an addon's own
-- is on and its row's pick is theirs.
function ns.ConflictStandsAside(key)
	for _, row in ipairs(ns.CONFLICTS) do
		if row.key == key and ns.ConflictPick(row) == "theirs" and ns.ConflictTheirsOn(row) then
			return row
		end
	end
	return nil
end

-- A Style page's switch standing aside: an addon's own look is on and its
-- row's pick is theirs. (Only the rows for that switch are gone over, listed
-- by switch as rows are added: asked about 400 times a frame through
-- ns.StyleOn while plates came and went turning the camera fast, each going
-- over every conflict row, 2026-11-15. Picks and the addons' own switches
-- are still asked each time: they can change at any moment.)
local rowsBySwitch, rowsListed = {}, 0
-- A Style page standing aside for good, no pick and no row (an addon that
-- draws that thing itself, so ours can't show: DaylightUI's chat bubbles).
-- fn() returns the addon's name while its own is on. Its page isn't shown
-- then (ns.StylePageGone). One per switch.
local styleYields, goneRows = {}, {}
function ns.AddStyleYield(switchKey, fn)
	styleYields[switchKey] = fn
end
local function YieldedForGood(switchKey)
	local fn = styleYields[switchKey]
	if not fn then return nil end
	local ok, who = pcall(fn)
	if not (ok and who) then return nil end
	local row = goneRows[switchKey]
	if not row or row.addon ~= who then
		row = { addon = who, forGood = true, styleSwitch = switchKey }
		goneRows[switchKey] = row
	end
	return row
end
ns.StylePageGone = YieldedForGood

-- Settings pages left out this session, by name (when the page is made, at
-- our load: before the other addon loads, so fn decides by ns.AddonWillLoad).
-- Its hub icon, search, Show in tab and Style General row all go with it.
local pagesGone = {}
function ns.AddPageGone(page, fn)
	pagesGone[page] = fn
end
function ns.PageGone(page)
	local fn = pagesGone[page]
	if not fn then return false end
	local ok, gone = pcall(fn)
	return ok and gone and true or false
end
function ns.StyleSwitchYielded(switchKey)
	if styleYields[switchKey] then
		local row = YieldedForGood(switchKey)
		if row then return row end
	end
	local rows = ns.CONFLICTS
	if rowsListed ~= #rows then
		wipe(rowsBySwitch)
		for _, row in ipairs(rows) do
			if row.styleSwitch then
				rowsBySwitch[row.styleSwitch] = rowsBySwitch[row.styleSwitch] or {}
				table.insert(rowsBySwitch[row.styleSwitch], row)
			end
		end
		rowsListed = #rows
	end
	local list = rowsBySwitch[switchKey]
	if not list then return nil end
	for _, row in ipairs(list) do
		if ns.ConflictPick(row) == "theirs" and ns.ConflictTheirsOn(row) then
			return row
		end
	end
	return nil
end

-- Features gated by a pick (ns.FeatureYieldedTo): "card:<event id>"
-- (Cards.lua), "scene:<trigger key>" (camera scenes: CameraRows.lua),
-- "questObjectGlow" and "hideObjectIcons" (Quest Vision's soft-target
-- settings: Core.lua). fn() returns the addon's name while its version is
-- on; row (ns.AddConflict's fields, its key the feature's unless it shares a
-- row: row.key) lists it on the page.
local featureYields = {}
ns.FEATURE_YIELDS = featureYields -- (read by the addon kit's probes, Dev/AddonKitProbes.lua)
function ns.AddFeatureYield(feature, fn, row)
	row = row or {}
	row.key = row.key or feature
	row.theirs = row.theirs or fn
	if row.addon then row = ns.AddConflict(row) end
	featureYields[feature] = featureYields[feature] or {}
	table.insert(featureYields[feature], { fn = fn, row = row.id and row or nil })
end

-- The addon whose own version of a feature plays instead of Cinematic's now
-- (on, and its row's pick theirs), and its row; or nil.
function ns.FeatureYieldedTo(feature)
	local list = featureYields[feature]
	if not list then
		return nil
	end
	for _, each in ipairs(list) do
		local ok, who = pcall(each.fn)
		if ok and who and (not each.row or ns.ConflictPick(each.row) == "theirs") then
			return who, each.row
		end
	end
	return nil
end

-- Why a feature stands aside, in words (Cards' reasons, /cine why), or nil.
function ns.FeatureYieldReason(feature)
	local who, row = ns.FeatureYieldedTo(feature)
	if not who then return nil end
	local picked = false
	if row then picked = select(2, ns.ConflictPick(row)) end
	if picked then
		return L["%s shows its own (Addon Conflicts: Theirs)"]:format(who)
	end
	return L["%s shows its own (Addon Conflicts: not picked yet, so Theirs)"]:format(who)
end

-- Its frames standing in for the game's, by Standard Frames row: each row is
-- { row, fade group, frame names... }. They set their own alpha and are its
-- own frames, so they're hooked. Their names are kept by row too
-- (ns.rowStandIns.player = { "FlareUI_UF_Player", ... }), for what needs an
-- addon's frame in place of the game's: Keep the shoulder when selecting
-- yourself (ShoulderCam.lua) clicks on its frame of you, and puts its target
-- frame of you where its target frame is.
ns.rowStandIns = {}
function ns.FadeWithRows(rows)
	for _, row in ipairs(rows) do
		ns.FadeWithRow(row[1], row[2], { unpack(row, 3) }, true, true)
		if row[1] then
			local list = ns.rowStandIns[row[1]] or {}
			ns.rowStandIns[row[1]] = list
			for i = 3, #row do list[#list + 1] = row[i] end
		end
	end
end

-- Windows clear of the bottom action bars (plan Tools/features/windows-clear-
-- bars.md, card Tools/audits/2026-12-10-windows-clear-bars.md): ONE rule for
-- every window Cinematic places itself near the bottom (Roll Vision, the
-- game's roll frames' lift, Emote Vision, Quest Talk, Time of day...). Here,
-- not in a module: it answers with Quality of life or Visions left out. Its
-- bars: the game's bottom rows, the stance, pet and vehicle bars, FlareUI's
-- rows and every addon's stand-ins for the Main and Bottom rows
-- (ns.rowStandIns); a bar counts when it's shown and not faded out, its bottom in the screen's
-- lower half (a bar moved to the top isn't under anything) and it's across
-- from the window (a bar up a side isn't under it). Runs per placing (a
-- window shown or laid out), never per frame: a constant list, no garbage.
ns.BARS_GAP = 15 -- (the game's own margin over its bars, UIParent's units)
local BOTTOM_BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
	"OverrideActionBar", "StanceBar", "PetActionBar", "PossessActionBar", "StanceBarFrame", "PetActionBarFrame",
	"FlareUI_ActionBar1", "FlareUI_ActionBar2", "FlareUI_ActionBar3" }
local BAR_ROWS = { "mainbar", "bottomleft", "bottomright" }
local NOT_BARS = { BT4BarVehicle = true, VehicleLeaveButtonHolder = true } -- (leave buttons' holders, shown with no bar)

local function Plain(value)
	if type(value) ~= "number" or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end

-- How a frame's units turn into UIParent's.
local function ToUI(frame)
	local scale = frame.GetEffectiveScale and Plain(frame:GetEffectiveScale())
	local uiScale = Plain(UIParent:GetEffectiveScale())
	return scale and uiScale and scale > 0 and uiScale > 0 and scale / uiScale or 1
end

-- A bar faded out (CineMode's fade, its parent's, another addon's) is shown
-- but not seen: it doesn't count (card Tools/audits/2026-12-10-bars-faded-
-- dont-count.md). Below this, a fade's last frames too. A secret alpha
-- can't be read: it counts.
local BAR_SEEN = 0.05
ns.BAR_SEEN = BAR_SEEN -- (Frames.lua's fades: a bar crossing it places the windows again)

-- top, or this bar's top if it counts and is higher.
local function BarTop(name, top, left, right, middle)
	local bar = _G[name]
	if type(bar) ~= "table" or not bar.GetTop or not ns.Flag(bar:IsVisible()) then return top end
	local alpha = bar.GetEffectiveAlpha and Plain(bar:GetEffectiveAlpha())
	if alpha and alpha < BAR_SEEN then return top end
	local toUI = ToUI(bar)
	local barTop = Plain(bar:GetTop())
	if not barTop then return top end
	local barBottom = bar.GetBottom and Plain(bar:GetBottom())
	if barBottom and barBottom * toUI >= middle then return top end
	if left and right and bar.GetLeft then
		local barLeft, barRight = Plain(bar:GetLeft()), Plain(bar:GetRight())
		if barLeft and barRight and not (barLeft * toUI < right and barRight * toUI > left) then return top end
	end
	barTop = barTop * toUI
	return (top and top > barTop) and top or barTop
end

-- The highest top of the bottom bars under left..right (UIParent's units; nil
-- for any across), or nil with none.
function ns.BottomBarsTop(left, right)
	local height = Plain(UIParent:GetHeight())
	if not height then return nil end
	local middle, top = height / 2, nil
	for _, name in ipairs(BOTTOM_BARS) do top = BarTop(name, top, left, right, middle) end
	local standIns = ns.rowStandIns
	if standIns then
		for _, row in ipairs(BAR_ROWS) do
			local names = standIns[row]
			if names then
				for _, name in ipairs(names) do
					if not NOT_BARS[name] then top = BarTop(name, top, left, right, middle) end
				end
			end
		end
	end
	return top
end

-- Windows placed by this rule placed again when a bottom bar fades in or out
-- across BAR_SEEN (card Tools/audits/2026-12-10-bars-fade-replace.md): each
-- caller's fn (ns.OnBottomBarsSeen) re-places only what Cinematic placed
-- itself, never a spot the player dropped. Told by Cinematic's own fades
-- (Frames.lua's ApplyAlpha: once per frame crossing the line, never per
-- frame drawn), for a counted bar or a frame holding one (a parent faded
-- for its bars). Every crossing in one frame: one call, the next frame.
local barsSeenFns, barsSeenDue = {}, false
function ns.OnBottomBarsSeen(fn)
	barsSeenFns[#barsSeenFns + 1] = fn
end
local function RunBarsSeen()
	barsSeenDue = false
	for _, fn in ipairs(barsSeenFns) do
		local ok, err = pcall(fn)
		if not ok and ns.Log then ns.Log("error", "bars faded, a window placed again: " .. tostring(err)) end
	end
end
-- (Whether frame is the bar named, or holds it.)
local function Holds(frame, name)
	local object = _G[name]
	local depth = 0
	while type(object) == "table" and depth < 8 do
		if object == frame then return true end
		if object == UIParent or not object.GetParent then return false end
		object, depth = object:GetParent(), depth + 1
	end
	return false
end
function ns.BarSeenChanged(frame)
	if barsSeenDue or not barsSeenFns[1] or type(frame) ~= "table" then return end
	local counted = false
	for _, name in ipairs(BOTTOM_BARS) do
		if Holds(frame, name) then counted = true break end
	end
	local standIns = not counted and ns.rowStandIns
	if standIns then
		for _, row in ipairs(BAR_ROWS) do
			local names = standIns[row]
			if names then
				for _, name in ipairs(names) do
					if not NOT_BARS[name] and Holds(frame, name) then counted = true break end
				end
			end
			if counted then break end
		end
	end
	if not counted then return end
	barsSeenDue = true
	C_Timer.After(0, RunBarsSeen)
end

-- How far up (UIParent's units) a box must go for its bottom to sit gap
-- (ns.BARS_GAP) over the bars under it, or on the screen's bottom with no
-- bars under it: 0 when it's clear already, and 0 when that would take its
-- top past the screen's top (then it stays: better on the bars than off the
-- screen).
function ns.BarsLift(left, right, bottom, top, gap)
	if not bottom then return 0 end
	local barsTop = ns.BottomBarsTop(left, right)
	local floor = barsTop and barsTop + (gap or ns.BARS_GAP) or 0
	if bottom >= (barsTop or 0) then return 0 end
	local lift = floor - bottom
	local height = Plain(UIParent:GetHeight())
	if top and height and top + lift > height then return 0 end
	return lift
end

-- A window that just placed itself (never one the player dropped: the
-- caller's call) moved up clear of the bars, if it's on them. Its one anchor
-- moved by the lift (or all of them, AdjustPointsOffset). Returns the lift,
-- in UIParent's units (0: left as it was). lowest: a frame that hangs from it
-- (a card under a bubble), shown: its bottom and width count too.
function ns.KeepAboveBars(frame, gap, lowest)
	if type(frame) ~= "table" or not frame.GetBottom then return 0 end
	if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then return 0 end
	local toUI = ToUI(frame)
	local bottom, top = Plain(frame:GetBottom()), Plain(frame:GetTop())
	if not bottom then return 0 end
	local left, right = Plain(frame:GetLeft()), Plain(frame:GetRight())
	bottom, left, right, top = bottom * toUI, left and left * toUI, right and right * toUI, top and top * toUI
	if type(lowest) == "table" and lowest.GetBottom and ns.Flag(lowest:IsShown()) then
		local under = ToUI(lowest)
		local b, l, r = Plain(lowest:GetBottom()), Plain(lowest:GetLeft()), Plain(lowest:GetRight())
		if b and b * under < bottom then bottom = b * under end
		if l and left and l * under < left then left = l * under end
		if r and right and r * under > right then right = r * under end
	end
	local lift = ns.BarsLift(left, right, bottom, top, gap)
	if lift <= 0 then return 0 end
	if ns.NumPoints(frame) == 1 then
		local point, rel, relPoint, x, y = frame:GetPoint(1)
		frame:SetPoint(point, rel, relPoint, x or 0, (y or 0) + lift / toUI)
	elseif frame.AdjustPointsOffset then
		frame:AdjustPointsOffset(0, lift / toUI)
	else
		return 0
	end
	return lift
end

-- Its named frames that fade in a group found by scans, not names (the raid
-- frames' Players and Pets): picked up by each scan once they exist. Its own
-- frames, so hooked.
function ns.FadeFoundByName(group, names)
	ns.AddScanner(function()
		for _, name in ipairs(names) do
			local frame = _G[name]
			if type(frame) == "table" and not ns.IsFaded(frame) then
				ns.AddFoundFrame(frame, group, true, true)
			end
		end
	end)
end

-- Nameplate addons drawing plates of their own (see ns.SetPlateAlpha in
-- Effects.lua). Each joins the ones already there, as more than one can be
-- loaded (a whole-UI suite with its nameplates part, and Plater).
-- fn(plate, alpha, bodyAlpha): alpha nil to let go of the plate. bodyAlpha:
-- how far all but the name shows, on a plate kept up for its name alone (nil:
-- as alpha).
-- sleeps: it only adds parts to the game's own plate, so one that shows
-- nothing may sleep (Plates/PlateSleep.lua), the game's unit frame hidden.
function ns.AddPlateAlpha(fn, sleeps)
	local other = ns.addonPlateAlpha
	ns.addonPlateAlpha = other and function(plate, alpha, bodyAlpha)
		other(plate, alpha, bodyAlpha)
		fn(plate, alpha, bodyAlpha)
	end or fn
	if not sleeps then ns.addonPlatesAwake = true end
end

-- fn(plate): true if it keeps the game's unit frame at alpha 0 under its own.
function ns.AddPlateHidden(fn)
	local other = ns.addonPlateHidden
	ns.addonPlateHidden = other and function(plate)
		return other(plate) or fn(plate)
	end or fn
end

-- An addon's own frame on a plate, which sets its own alpha (range and target
-- fading): hooked, so while the plate is faded its alpha is ours times its
-- own, and at full it's left to it again. On the frame: cinematicPlateAlpha,
-- ours while faded (nil at full); cinematicOwnAlpha, the alpha it last set
-- itself (nil when it can't be known: set from a secret value).
do
	local applying = false

	local function Known(value)
		return not (issecretvalue and issecretvalue(value))
	end

	local function Apply(frame)
		applying = true
		frame:SetAlpha((frame.cinematicOwnAlpha or 1) * (frame.cinematicPlateAlpha or 1))
		applying = false
	end

	-- label: what the hook is called on the Profiler page.
	function ns.HookPlateFrame(frame, label)
		if frame.cinematicHooked then
			return
		end
		frame.cinematicHooked = true
		local alpha = frame:GetAlpha()
		frame.cinematicOwnAlpha = Known(alpha) and alpha or nil
		hooksecurefunc(frame, "SetAlpha", ns.Profiled(label, function(self, own)
			if applying then
				return
			end
			self.cinematicOwnAlpha = type(own) == "number" and Known(own) and own or nil
			if self.cinematicPlateAlpha then
				Apply(self)
			end
		end))
		if frame.SetAlphaFromBoolean then
			hooksecurefunc(frame, "SetAlphaFromBoolean", function(self)
				self.cinematicOwnAlpha = nil
				if self.cinematicPlateAlpha then
					Apply(self)
				end
			end)
		end
	end

	-- alpha: the plate's fade, nil or 1 at full (back to its own alpha; one it
	-- can't tell is put right at its next update).
	function ns.SetPlateFrameAlpha(frame, alpha, label)
		alpha = alpha and alpha < 1 and alpha or nil
		if alpha then
			ns.HookPlateFrame(frame, label)
		end
		if frame.cinematicPlateAlpha ~= alpha then
			frame.cinematicPlateAlpha = alpha
			Apply(frame)
		end
	end
end

-- fn(plate) runs on each new plate after the addon's own handler for it (it
-- puts its frames on the plate in that, which runs after ours: Effects), so
-- they get the plate's alpha before they're drawn. Called from the addon's
-- setup: a watcher made then is called after the addon's own.
function ns.AfterPlateAdded(fn)
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	watcher:SetScript("OnEvent", function(_, _, unit)
		if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Addon support plate added") end
		local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
		if type(plate) == "table" and ns.Reachable(plate) then
			fn(plate)
		end
	end)
end

-- A nameplate addon that writes the game's "which plates show" settings
-- itself (at login, after a fight) from code that can't be wrapped like
-- Plater's passes: its writes count as its own passes (ns.OTHERS_CVAR_ADDONS,
-- Core.lua: settings held stay held), and one that changes a setting the
-- Nameplates page's rows decide switches those rows on again after it, as
-- for Plater. folder: its AddOns folder; label: its name, for the log.
do
	local ROW_CVARS = {}
	for _, cvar in ipairs({
		"nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyMinions", "nameplateShowEnemyPets",
		"nameplateShowEnemyGuardians", "nameplateShowEnemyTotems", "nameplateShowEnemyMinus",
		"nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs",
		"nameplateShowFriendlyMinions", "nameplateShowFriendlyPets", "nameplateShowFriendlyGuardians",
		"nameplateShowFriendlyTotems", "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets",
		"nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems",
	}) do
		ROW_CVARS[cvar:lower()] = true
	end
	local watched = {} -- [folder] = label
	local pending = false
	local hooked = false
	-- Each setting's last value, from every write (ours, the game's options,
	-- the addon's): what it was just before the addon's write. And the ones
	-- its pass switched off: [lowercased cvar] = true.
	local known = {}
	local switchedOff = {}

	local function OnWrite(name)
		if type(name) ~= "string" or not ROW_CVARS[name:lower()] then
			return
		end
		local key = name:lower()
		local was, now = known[key], GetCVar(name)
		known[key] = now
		local stack = ns.Stack():gsub("\\", "/")
		for folder, label in pairs(watched) do
			if stack:find("AddOns/" .. folder .. "/", 1, true) then
				-- Only a setting it switched off is put back on: one that was
				-- off already stays off (the game's options, your choice).
				-- Till 2026-11-29 every ticked row went on after its write,
				-- undoing plates switched off in the game's options at each
				-- login (a player's report).
				if tonumber(was) == 1 and tonumber(now) == 0 then
					switchedOff[key] = true
				end
				if pending then
					return
				end
				pending = true
				-- (After the rest of its pass: it writes several at once.)
				C_Timer.After(0, function()
					pending = false
					local only = switchedOff
					switchedOff = {}
					if next(only) and ns.db and ns.db.handlePlates then
						local names = {}
						for cvar in pairs(only) do names[#names + 1] = cvar end
						table.sort(names)
						ns.Log("cvar", label .. " switched off " .. table.concat(names, ", ")
							.. ": back on where the Nameplates page's rows show them")
						ns.EnsurePlateRows(only)
					end
				end)
				return
			end
		end
	end

	function ns.FollowOthersPlateWrites(folder, label)
		watched[folder] = label
		ns.OTHERS_CVAR_ADDONS[folder] = true
		if hooked then
			return
		end
		hooked = true
		local function Refresh()
			for key in pairs(ROW_CVARS) do known[key] = GetCVar(key) end
		end
		Refresh()
		-- (Again once the game has set its stored settings, which it does
		-- without a SetCVar we'd see: a stale "off" missed the addon's switch
		-- off. Release review 2026-11-29.)
		local refresher = CreateFrame("Frame")
		refresher:RegisterEvent("VARIABLES_LOADED")
		refresher:RegisterEvent("PLAYER_LOGIN")
		refresher:SetScript("OnEvent", Refresh)
		-- (Once a write: the game's SetCVar calls C_CVar.SetCVar, so both hooks
		-- ran for it; SetCVar's skips the one its C_CVar hook just saw. Core.lua's
		-- cvarHook says more. 2026-11-28 audit.)
		local timed = ns.Profiled("Nameplate addon SetCVar hook", OnWrite)
		local viaC = {}
		if C_CVar and C_CVar.SetCVar then
			hooksecurefunc(C_CVar, "SetCVar", function(name)
				viaC.name, viaC.at = name, GetTime()
				timed(name)
			end)
		end
		hooksecurefunc("SetCVar", function(name)
			local forwarded = viaC.name == name and viaC.at == GetTime()
			viaC.name = nil
			if not forwarded then timed(name) end
		end)
	end
end
