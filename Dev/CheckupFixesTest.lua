-- /cine debug checkupfixes: four player fixes of v2.1.55 that shipped with
-- offline checks only, in game (Tools/checkups.md, 2026-12-12; ledger
-- Tools/tests/checkup-fixes.md). Nothing for you to do: about a minute, out
-- of a fight, CineMode as you have it. Steps:
--   1 follow  (47e4d8d9) the Player frame's Show in row set to follow the Pet
--             frame's, then the Totem timers' (as they start, and following
--             None): every list answers, as the Player frame's own ticks say;
--             then set for real, the game runs on and the frame shows or
--             fades as before; then a switch to another profile and back
--             (what a login does: the saved choice loaded)
--   2 reset   (a71f3304) Reset page on Scenes: a trigger of your own and a
--             copy you added keep their ticks, places and rule, a built-in
--             row goes back; Standard Frames: Threat percent's rule goes back
--   3 kept    (32fd82a6) a camera's switch on Camera > General, a real click:
--             off on one profile (a scene of it off by hand), off and on on
--             another, on again on the first: just the scenes that were on
--   4 bag     (18d8c572, Forever) the Sleeping bag's Style tab, only the Font
--             changed, then Align Right: Reset all's own click puts the line
--             back in the middle. Its stand-in line, no bag needed
--   5 back    everything as it was: settings, profiles, game settings
-- It all runs on two throwaway profiles, copies of yours. Every setting and
-- profile is copied into the undo before the first change and put back as it
-- was: at the end, on a stop or an error, or at the next login.
-- Step 1 can't hang the game: it asks under a guard first (a row asked for
-- over and over ends the circle), and a FAIL there means the choice is never
-- set for real.
-- ns.CheckupFixes: the same checks for /cine prerelease's smoke checks.
-- Into CinematicDB.checkupFixesTestLog. Dev copy only.
local _, ns = ...

local KEY = "checkupFixesTest"
local PROFILE_A, PROFILE_B = "Cinematic test A", "Cinematic test B"
local FONT = "Fonts\\MORPHEUS.TTF"
local NIL = "<nil>"
local Fixes = {}
ns.CheckupFixes = Fixes

-- Everything put back ---------------------------------------------------------

-- Not settings: logs and tests' own, and what the addon notes as you play.
-- (savedCVars and its kind say what the game's settings hold now: an old
-- copy of those would lose one. The game settings have their own check.)
local LIVE = { log = true, exploreIndex = true, flightTimes = true, pageTimes = true, profiler = true, selfTest = true,
	slashUsage = true, addonsSeen = true, goodSpeeds = true, npcTitles = true, savedCVars = true, cvarsBefore = true,
	cvarsOurs = true, cvarsOursChars = true, prerelease = true, sweepPending = true, cvarTraceDone = true }
local function Setting(key)
	if type(key) ~= "string" then return true end
	return not (LIVE[key] or key:find("Log$") or key:find("Trace$") or key:find("Test%u%l+$") or key:find("^testQueue")
		or key:find("^kitShot"))
end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end
local function Same(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
local function Snapshot()
	-- (The favorites list is made empty by its first read, by itself, never by a change of yours: read it first,
	-- or a save that never starred a page shows "favorites (new)" at the end. 2026-12-16.)
	if ns.Favorites then ns.Favorites() end
	local snap = { db = {}, char = ns.chardb and ns.chardb.profile or NIL }
	for k, v in pairs(ns.db) do
		if Setting(k) then snap.db[k] = Copy(v) end
	end
	return snap
end
-- What isn't as it was, sorted.
local function Differs(snap)
	local keys = {}
	for k, v in pairs(snap.db) do
		if not Same(v, ns.db[k]) then keys[#keys + 1] = tostring(k) end
	end
	for k in pairs(ns.db) do
		if Setting(k) and snap.db[k] == nil then keys[#keys + 1] = tostring(k) end
	end
	if ns.chardb and (ns.chardb.profile or NIL) ~= snap.char then keys[#keys + 1] = "the character's profile" end
	table.sort(keys)
	return keys
end
-- A table made what it was in place (code may hold the table itself).
local function Put(into, from)
	for k in pairs(into) do if from[k] == nil then into[k] = nil end end
	for k, v in pairs(from) do
		if type(v) == "table" and type(into[k]) == "table" then
			Put(into[k], v)
		elseif not Same(into[k], v) then
			into[k] = Copy(v)
		end
	end
end
-- The addon told: every setting read again. In a fight: once it ends.
local function Tell()
	if InCombatLockdown() then
		local wait = CreateFrame("Frame")
		wait:RegisterEvent("PLAYER_REGEN_ENABLED")
		wait:SetScript("OnEvent", function(self)
			self:UnregisterAllEvents()
			Tell()
		end)
		return
	end
	if ns.SyncCustomTriggers then ns.Guard(ns.SyncCustomTriggers, true) end
	if ns.CameraRowsChanged then ns.Guard(ns.CameraRowsChanged) end
	if ns.SettingsChanged then ns.Guard(ns.SettingsChanged) end
end
-- Back to the snapshot: the names of what was put back.
local function Restore(snap)
	local changed = Differs(snap)
	if #changed == 0 then return changed end
	for k in pairs(ns.db) do
		if Setting(k) and snap.db[k] == nil then ns.db[k] = nil end
	end
	for k, v in pairs(snap.db) do
		if type(v) == "table" and type(ns.db[k]) == "table" then Put(ns.db[k], v)
		elseif ns.db[k] ~= v then ns.db[k] = Copy(v) end
	end
	-- (Two settings sharing one table: the second write undid the first. A copy each.)
	for k, v in pairs(snap.db) do
		if not Same(ns.db[k], v) then ns.db[k] = Copy(v) end
	end
	if ns.chardb then ns.chardb.profile = snap.char ~= NIL and snap.char or nil end
	Tell()
	return changed
end
-- Edit Mode layouts left alone while the profiles switch (copies of yours have
-- yours; nothing here is about layouts).
local switchLayout
local function LayoutsHeld(on)
	if on and not switchLayout then
		switchLayout = ns.SwitchProfileLayout
		ns.SwitchProfileLayout = function() end
	elseif not on and switchLayout then
		ns.SwitchProfileLayout, switchLayout = switchLayout, nil
	end
end
-- fn in one go (no waits in it), then every setting as before it, whatever
-- it did. Gives fn's answers; an error in it: false and its words.
function Fixes.Hold(fn, ...)
	local snap, held = Snapshot(), switchLayout ~= nil
	LayoutsHeld(true)
	local ok, a, b, c = pcall(fn, ...)
	Restore(snap)
	LayoutsHeld(held)
	if not ok then return false, "error: " .. tostring(a) end
	return a, b, c
end

-- 1: rows following rows ------------------------------------------------------

-- Every lookup that goes round asks ns.FollowKey each turn: counted there, and
-- past the limit in one frame the circle's cut (the Player frame follows
-- nothing), so the lookup ends instead of hanging the game.
local guard
local function GuardOff()
	if not guard then return end
	ns.FollowKey = guard.real
	guard = nil
end
local function GuardOn(limit)
	GuardOff()
	local real = ns.FollowKey
	local mine = { real = real, limit = limit, count = 0, at = GetTime() }
	guard = mine
	ns.FollowKey = function(key)
		local now = GetTime()
		if now ~= mine.at then mine.at, mine.count = now, 0 end
		mine.count = mine.count + 1
		if mine.count > mine.limit and not mine.cut then
			mine.cut = tostring(key)
			if ns.db.rowFollow then ns.db.rowFollow.player = nil end
			return key
		end
		return real(key)
	end
	return mine
end

local LISTS = { "combatShow", "enemyShow", "friendlyShow", "cineShow", "quietShow", "bgShow", "worldShow", "cityShow",
	"groupShow", "instanceShow" }
local ROWS = { "player", "petframe", "totemtimers" }
local ASK = { combatShow = "IsCombatShowOn", enemyShow = "IsEnemyShowOn", friendlyShow = "IsFriendlyShowOn",
	cineShow = "IsCineShowOn", quietShow = "IsQuietShowOn" }
local function Ask(list, key)
	if ASK[list] then return ns[ASK[list]](key) and true or false end
	return ns.IsPlaceShowOn(list, key) and true or false
end
-- (v2.1.54, which this is run against offline, has no ns.SetRowLeader.)
local function Lead(key, leader)
	if ns.SetRowLeader then ns.SetRowLeader(key, leader) else ns.db.rowFollow[key] = leader end
end
local CHOICES = {
	{ name = "the Pet frame", leader = "petframe" },
	{ name = "the Totem timers as they start", leader = "totemtimers" },
	{ name = "the Totem timers, following None", leader = "totemtimers", none = true },
}
-- The three rows with nothing of their own but the Player frame's ticks (on:
-- every other list ticked, or the rest), then the choice.
local function Rows(on)
	local db = ns.db
	for _, key in ipairs(ROWS) do
		for _, list in ipairs(LISTS) do db[list][key] = nil end
		db.rowFollow[key] = nil
		db.frameRules[key] = nil
		if db.rowHiddenAlpha then db.rowHiddenAlpha[key] = nil end
	end
	for i, list in ipairs(LISTS) do db[list].player = (i % 2 == 0) == on end
end
-- (Step 1's: only Always decides, wherever you are.)
local function OnlyAlways(on)
	Rows(true)
	for _, list in ipairs(LISTS) do ns.db[list].player = false end
	ns.db.cineShow.player = on
end
local function Choose(choice)
	if choice.none then Lead("totemtimers", nil) end
	Lead("player", choice.leader)
end
-- Every list asked for the three rows: what isn't the Player frame's own tick,
-- or what never ended.
local function Answers(limit, on)
	local wrong = {}
	for i, list in ipairs(LISTS) do
		local want = (i % 2 == 0) == on
		for _, key in ipairs(ROWS) do
			if guard then guard.limit, guard.count = limit, 0 end
			local ok, said = pcall(Ask, list, key)
			if guard and guard.cut then
				wrong[#wrong + 1] = ("%s of %s never ended (the game would have frozen)"):format(list, key)
				return wrong
			end
			if not ok or said ~= want then
				wrong[#wrong + 1] = ("%s of %s: %s, not %s"):format(list, key, tostring(said), tostring(want))
			end
		end
	end
	return wrong
end
-- The choices under the guard, nothing drawn or kept (the caller puts the
-- settings back): what's wrong, and how many answers were right.
function Fixes.Follow()
	local wrong, right = {}, 0
	for _, choice in ipairs(CHOICES) do
		for _, on in ipairs({ true, false }) do
			Rows(on)
			GuardOn(1000)
			local ok, err = pcall(Choose, choice)
			local found = ok and Answers(1000, on) or { tostring(err) }
			GuardOff()
			for _, text in ipairs(found) do wrong[#wrong + 1] = choice.name .. ": " .. text end
			right = right + #LISTS * #ROWS - #found
		end
	end
	return wrong, right
end

-- 2: Reset page ---------------------------------------------------------------

local THREAT = "unitPartTargetThreat"
-- A row's own When in the shared lists, and the same after the reset.
local WHEN = { combatShow = true, worldShow = false, cityShow = true, instanceShow = false, frameRules = "combat" }
local function Content(page)
	local canvas = ns.PageCanvas and ns.PageCanvas(page) or ns.settingsCanvases and ns.settingsCanvases[page]
	return canvas and canvas.content
end
-- These pages' controls made now, if they aren't yet (not every page's).
local function MakePages(...)
	local pages = {}
	for i, page in ipairs({ ... }) do pages[i] = { canvas = ns.PageCanvas(page) } end
	ns.MakeLazyPages("checkup fixes", pages)
end
local function ResetPage(page)
	-- (What the popup's Yes does; the popup itself isn't opened.)
	StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, Content(page))
end
-- Rows of your own made, set, both pages reset: what's wrong, and a line
-- saying what was found. Nil and why when it can't be checked here.
function Fixes.Reset()
	if not (ns.AddCustomTrigger and ns.CopyCameraRow and ns.CameraRowKey and ns.CAMERA_TRIGGERS) then
		return nil, "Cameras isn't loaded"
	end
	local db, builtin = ns.db, nil
	for _, trigger in ipairs(ns.CAMERA_TRIGGERS) do
		-- (Not a cast Teleport Vision's page has the camera of: no row on Scenes since 2026-12-24.)
		if not trigger.custom and not builtin and not (ns.TeleportPageCast and ns.TeleportPageCast(trigger.key))
			and ns.FreeCameraRow(trigger.key) then
			builtin = trigger.key
		end
	end
	local mine = ns.AddCustomTrigger("key:1", "move", "cozy", "Checkup test")
	local copy = builtin and ns.CopyCameraRow(builtin)
	if not (mine and copy) then return nil, "no room for a trigger or a copy of a row" end
	MakePages("Scenes", "Standard Frames")
	if ns.RefreshOptions then ns.RefreshOptions() end -- (the new rows on the page)
	local scenes = Content("Scenes")
	if not (scenes and Content("Standard Frames")) then return nil, "no Scenes or Standard Frames page" end
	-- (A page knows the rows there were as it was made. A trigger you have since
	-- before a login is one of them, and that's when its ticks were lost; made
	-- after the page it'd be kept whatever the reset does.)
	for list in pairs(WHEN) do ns.GRID_KIT.RecordRow(scenes, list, ns.CameraRowKey(mine)) end
	local rows = { { "your own trigger", mine, true }, { "a copy of a row", copy, true }, { "a built-in row", builtin } }
	for _, row in ipairs(rows) do
		for list, value in pairs(WHEN) do db[list][ns.CameraRowKey(row[2])] = value end
	end
	-- (Every value but the ones it starts with, or a reset shows nothing.)
	local base = ns.ResetBase()
	for list in pairs(WHEN) do
		if list ~= "frameRules" then
			local key = ns.CameraRowKey(builtin)
			local was = type(base[list]) == "table" and base[list][key] or nil
			db[list][key] = was == nil and true or not was
		end
	end
	db.frameRules[THREAT] = "combat"
	local threat = db.combatShow[THREAT]
	local set = {}
	for _, row in ipairs(rows) do
		set[row[2]] = {}
		for list in pairs(WHEN) do set[row[2]][list] = db[list][ns.CameraRowKey(row[2])] end
	end
	local wrong, said = {}, {}
	ResetPage("Scenes")
	for _, row in ipairs(rows) do
		local kept, back = {}, {}
		for list, value in pairs(set[row[2]]) do
			local same = db[list][ns.CameraRowKey(row[2])] == value
			table.insert(same and kept or back, list)
		end
		table.sort(kept)
		table.sort(back)
		local bad = row[3] and back or kept
		said[#said + 1] = ("%s (%s): %d kept, %d back"):format(row[1], row[2], #kept, #back)
		if #bad > 0 then
			wrong[#wrong + 1] = ("%s: %s %s"):format(row[1], table.concat(bad, ", "), row[3] and "lost" or "not reset")
		end
	end
	local there = {}
	for _, id in ipairs(ns.CameraRowOrder()) do there[id] = true end
	if not (there[mine] and there[copy]) then wrong[#wrong + 1] = "your own rows are gone from Scenes" end
	ResetPage("Standard Frames")
	said[#said + 1] = "Threat percent's rule: " .. tostring(db.frameRules[THREAT])
	if db.frameRules[THREAT] ~= nil then
		wrong[#wrong + 1] = ("Threat percent's rule stayed (its tick was %s)"):format(tostring(threat))
	end
	return wrong, table.concat(said, "; ")
end

-- 3: what a switch turned off, each profile's -----------------------------------

local function Make(name)
	if ns.ProfileExists(name) then ns.DeleteProfile(name) end
	return ns.NewProfile(name) and ns.ActiveProfile() == name
end
-- The memory alone, for prerelease (in game the test clicks the switch).
function Fixes.Kept()
	if not (Make(PROFILE_A) and Make(PROFILE_B)) then return { "no test profiles made" } end
	local wrong = {}
	local function On(name)
		if not ns.SetProfile(name) then wrong[#wrong + 1] = "couldn't switch to " .. name end
		return type(ns.db.groupKept) == "table" and ns.db.groupKept["camera:checkup"] or nil
	end
	ns.db.groupKept = { ["camera:checkup"] = { two = true } } -- (B's)
	if On(PROFILE_A) then wrong[#wrong + 1] = "another profile's came along" end
	ns.db.groupKept = { ["camera:checkup"] = { one = true } }
	if not Same(On(PROFILE_B), { two = true }) then wrong[#wrong + 1] = "the second profile's own was lost" end
	ns.db.groupKept = {} -- (turned on again there: used up)
	if not Same(On(PROFILE_A), { one = true }) then wrong[#wrong + 1] = "the first profile's own was lost" end
	return wrong
end

-- 4: the Sleeping bag's Reset all -----------------------------------------------

local function Shown(frame, top)
	while frame and frame ~= top do
		if not frame:IsShown() then return false end
		frame = frame:GetParent()
	end
	return true
end
local function ResetAll(content)
	local function Walk(frame, depth)
		for _, child in ipairs({ frame:GetChildren() }) do
			if child:IsShown() then
				-- ("Reset (2)", by the card's Look, since 2026-12-21.)
				local text = child.GetText and child:GetText()
				if type(text) == "string" and text:find("^" .. ns.L["Reset (%d)"]:gsub(" ?%(.*", "") .. " %(")
					and child:GetScript("OnClick") then return child end
				local found = depth < 14 and Walk(child, depth + 1)
				if found then return found end
			end
		end
	end
	return Walk(content, 1)
end
-- The Card Style tab open at the bag, as a "Card Vision" link opens it.
local link
local function OpenBag()
	if not link then
		local holder = ns.CardsLink(UIParent, "", "sleepBag")
		holder:SetAlpha(0)
		holder:Hide()
		for _, child in ipairs({ holder:GetChildren() }) do
			if child:GetScript("OnClick") then link = child end
		end
	end
	link:GetScript("OnClick")(link)
	ns.OpenOptions("Card Style") -- (the old name: the card picked, "Only this card")
	ns.OpenOptions("Card Vision") -- (the page itself, which the offline stand-in shows)
	MakePages("Card Vision")
	if ns.lowHealthKit then ns.lowHealthKit.Refresh() end
end
local function BagHere()
	if ns.isRetail then return nil, "the bag is a Forever item" end
	if not (ns.CardsLink and ns.CardKey and ns.SleepBagTest) then return nil, "Visions isn't loaded" end
	return true
end
-- The line with its settings as they come, its page's switches on.
local function BagStart()
	local db = ns.db
	for _, key in ipairs({ "visions", "cards", "styleGeneral", "cardSleepBagOn", "cardPages" }) do
		if ns.DEFAULTS[key] ~= nil or db[key] ~= nil then db[key] = true end
	end
	for key, value in pairs(ns.DEFAULTS) do
		if key:find("^card") and key:find("_sleepBag$") then db[key] = value end
	end
	if ns.BumpSettings then ns.BumpSettings() end
end
local BAG = { { "only the Font changed", "Font", FONT }, { "Align Right picked", "Align", "right" } }
-- One change, then Reset all's own click: nil, or what's wrong.
local function BagReset(change)
	local align, font = ns.CardKey("Align", "sleepBag"), ns.CardKey("Font", "sleepBag")
	local content = Content("Card Vision")
	local button = content and ResetAll(content)
	if not button then return change[1] .. ": no Reset button on the page" end
	button:GetScript("OnClick")(button, "LeftButton")
	if ns.db[align] ~= "center" or ns.db[font] ~= "default" then
		return ("%s: Align %s, Font %s after Reset all"):format(change[1], tostring(ns.db[align]), tostring(ns.db[font]))
	end
end
function Fixes.Bag()
	local here, why = BagHere()
	if not here then return nil, why end
	local wrong = {}
	for _, change in ipairs(BAG) do
		BagStart()
		ns.db[ns.CardKey(change[2], "sleepBag")] = change[3]
		OpenBag()
		wrong[#wrong + 1] = BagReset(change)
	end
	return wrong
end

-- The test ----------------------------------------------------------------------

local function List(wrong) return #wrong > 0 and ": " .. table.concat(wrong, "; ") or "" end
local function Calm(r) r:Require(not InCombatLockdown(), "out of a fight") end
local function Go(r, name)
	r:Require(ns.SetProfile(name) and ns.ActiveProfile() == name, "on the profile " .. name)
	r:Sleep(0.4)
end
-- The Player frame's fade level (1 shown, 0 faded), nil when it isn't ours to fade.
local function Level()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == "PlayerFrame" and type(entry.alpha) == "number" then return entry.alpha end
	end
end
-- Once its fade's done (your fade times are your own): no change for 0.8 s, 8 s at most.
local function Settled(r)
	local last, still, waited = Level(), 0, 0
	r:Sleep(0.6)
	while last and still < 0.8 and waited < 8 do
		r:Sleep(0.2)
		local level = Level()
		still = level and math.abs(level - last) < 0.001 and still + 0.2 or 0
		last, waited = level, waited + 0.2
	end
	return Level()
end
local function Words(level) return level and ("%.2f"):format(level) or "not faded by us" end

-- Step 3's: a camera's scenes, and its tile's switch on Camera > General.
local function Scenes(camera)
	local list = {}
	for _, row in ipairs(ns.CameraRowOrder()) do
		if tostring(ns.CameraRowValue(row, "camera")) == camera then list[#list + 1] = row end
	end
	return list
end
local function Ticks(camera)
	local said = {}
	for i, row in ipairs(Scenes(camera)) do said[i] = ns.CameraRowOn(row) and "1" or "0" end
	return table.concat(said)
end
local function SetScenes(camera, firstOff)
	for i, row in ipairs(Scenes(camera)) do
		ns.EditScene(row, function() ns.SetCameraRowOn(row, not (firstOff and i == 1)) end)
	end
	ns.db.groupKept = {}
end
local function Flip(r, camera)
	ns.db.cameraModes, ns.db.cameraScenes = true, true
	if ns.BumpSettings then ns.BumpSettings() end
	local canvas = ns.settingsCanvases["Camera/Cameras"] -- (Auto Cams' page: the cameras, since 2026-12-18)
	-- (Its tabs exist once the page has been opened; a fresh login, or the offline kit, has not.)
	if not canvas.cameraGrid and ns.OpenOptions then ns.OpenOptions("Camera/Cameras") end
	canvas.PickCameraTab(1)
	canvas.cameraGrid.Refresh()
	for _, tile in ipairs(canvas.cameraTiles or {}) do
		local switch = tile.switch
		if tile:IsShown() and tile.script and tile.script.id == camera and switch and switch:IsShown() then
			switch:GetScript("OnClick")(switch, "LeftButton")
			r:Sleep(0.3)
			return true
		end
	end
	r:Fail("no switch on the " .. camera .. " camera's tile")
	return false
end

-- The stand-in line up, and how far its middle is from the screen's (pixels,
-- less where the cards' row has it moved aside).
local function BagLine(r, label)
	if not ns.SleepBagTestRunning() then ns.SleepBagTest() end
	r:Sleep(1.5)
	local state = ns.SleepBagState()
	local line, off = state.frame, nil
	local x = line and line:GetCenter()
	if x and state.shown and not (issecretvalue and issecretvalue(x)) then
		local scale = line:GetEffectiveScale()
		off = (x - (state.shift or 0)) * scale - UIParent:GetCenter() * UIParent:GetEffectiveScale()
	end
	r:Log(("%s: align %s, shown %s, alpha %.2f, in the bar %s, moved aside %.0f, middle off by %s%s"):format(label,
		tostring(state.align), tostring(state.shown), state.alpha or 0, tostring(state.inBar), state.shift or 0,
		off and ("%.1f px"):format(off) or "?", state.allowed and "" or " (may not show here: " .. tostring(state.why) .. ")"))
	if state.shown then r:Shot("the Sleeping bag line, " .. label, { behind = line }) end
	if ns.SleepBagTestRunning() then ns.SleepBagTest() end
	r:Sleep(0.3)
	return state.align, off
end

local function Undo() return CinematicDB[KEY .. "Undo"] and CinematicDB[KEY .. "Undo"].extra or {} end

ns.TestKit.Define({
	name = "checkupfixes",
	key = KEY,
	title = "Checkup fixes",
	about = "four v2.1.55 fixes: rows following rows, Reset page, a camera's switch per profile, the Sleeping bag's Reset all",
	cineMode = true, -- (left as it is: the player's is on, and the rows' fades are CineMode's)
	gamepad = false,
	files = { "Frames.lua", "Options.lua", "Profiles/Profiles.lua", "Camera/CameraManager.lua", "Camera/CameraRows.lua",
		"Visions/CardsPage.lua", "Visions/SleepingBag.lua" },
	context = function() return ("profile %s, the character's %s"):format(tostring(ns.ActiveProfile()),
		tostring(ns.chardb and ns.chardb.profile)) end,
	setup = function(r)
		Calm(r)
		r:Require(ns.ProfileChosen() and ns.db.enabled ~= false, "Cinematic on, a profile picked")
		if ns.ProfileExists(PROFILE_A) or ns.ProfileExists(PROFILE_B) then
			r:Abort("a profile named " .. PROFILE_A .. " or " .. PROFILE_B .. " is there already: delete it first")
		end
		-- (The undo first, then the first change.)
		r:Keep("snap", Snapshot())
		-- (Not the kit's own two: its shots are png for the run, yours back after
		-- the last step. Run 1, q2732, failed on them.)
		local cvars = ns.SweepCVars and ns.SweepCVars() or {}
		cvars.screenshotFormat, cvars.screenshotQuality = nil, nil
		r:Keep("cvars", cvars)
		LayoutsHeld(true)
		r:Require(Make(PROFILE_A) and Make(PROFILE_B), "two throwaway profiles made, copies of yours")
		Go(r, PROFILE_A)
	end,
	steps = {
		{ key = "follow", proven = "run 1 (q2732, Forever): every choice answers, the Player frame as before, the game ran on",
			title = "the Player frame's row following the Pet frame's and the Totem timers'", seconds = 22,
			run = function(r)
			Calm(r)
			local wrong, right = Fixes.Hold(Fixes.Follow)
			if not wrong then return r:Fail(tostring(right)) end
			r:Verdict(#wrong == 0, ("every choice answers, as the Player frame's own ticks: %d right%s"):format(right, List(wrong)))
			if #wrong > 0 then return r:Log("not set for real: it could hang the game") end
			-- For real, the guard still up: a circle anywhere else in the addon is cut too.
			local watch
			local levels = {}
			for _, always in ipairs({ true, false }) do
				OnlyAlways(always)
				ns.SettingsChanged(true)
				r:Sleep(1)
				local before = Settled(r)
				levels[always] = before
				for _, choice in ipairs(CHOICES) do
					OnlyAlways(always)
					watch = GuardOn(300000)
					Choose(choice)
					ns.SettingsChanged(true)
					local after, cut = Settled(r), watch.cut
					GuardOff()
					local what = ("following %s, Always %s"):format(choice.name, always and "ticked" or "unticked")
					r:Verdict(not cut, what .. (cut and ": the game went round and round, cut by the test" or ": the game runs on"))
					if before then
						r:Verdict(after and math.abs(before - after) < 0.05, ("%s: the Player frame as before it followed: %s (%s)"):format(
							what, Words(after), Words(before)))
					end
					if cut then return end
				end
			end
			-- (Always alone decides here: told apart, or the two checks above say little.)
			if not levels[true] then
				r:Log("the Player frame isn't one Cinematic fades here: its level not checked")
			elseif ns.IsCineModeOn() and levels[true] - (levels[false] or 1) < 0.05 then
				r:Log(("ticked and unticked look the same (%s): something else shows the frame now"):format(Words(levels[true])))
			end
			-- What a login does: the saved choice loaded with its profile.
			Rows(true)
			watch = GuardOn(300000)
			Choose(CHOICES[#CHOICES])
			Go(r, PROFILE_B)
			Go(r, PROFILE_A)
			r:Sleep(1)
			local cut = watch.cut
			local after = cut and {} or Answers(300000, true)
			GuardOff()
			r:Verdict(not cut and ns.db.rowFollow.player == "totemtimers" and #after == 0,
				("the saved choice loaded with its profile, as at a login: still there (%s), the game runs on%s"):format(
				tostring(ns.db.rowFollow.player), List(after)))
			Rows(true)
			ns.SettingsChanged(true)
		end },
		{ key = "reset", proven = "run 1 (q2732, Forever): yours kept, the page's own back",
			title = "Reset page keeps your own triggers and copies", seconds = 4, run = function(r)
			Calm(r)
			ns.OpenOptions("Scenes")
			r:Sleep(1)
			local wrong, said = Fixes.Hold(Fixes.Reset)
			if wrong == nil then return r:Skip(said) end
			if not wrong then return r:Fail(tostring(said)) end
			r:Log(said)
			r:Verdict(#wrong == 0, "Reset page: yours kept, the page's own rows and a part's rule back" .. List(wrong))
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
		end },
		{ key = "kept", proven = "run 1 (q2732, Forever): 01, off, 01 again with a switch between",
			title = "a camera's switch, each profile's own scenes", seconds = 10, run = function(r)
			Calm(r)
			if not (ns.CameraRowOrder and ns.EditScene and ns.SetCameraRowOn) then return r:Skip("Cameras isn't loaded") end
			ns.OpenOptions("Cameras")
			r:Sleep(1)
			local camera
			for _, each in ipairs({ "cozy", "vista", "afk", "chat", "quest", "tele" }) do
				if not camera and #Scenes(each) > 1 then camera = each end
			end
			if not camera then return r:Skip("no camera several scenes play in this profile") end
			SetScenes(camera, true)
			local before = Ticks(camera)
			r:Require(before:find("0", 1, true) and before:find("1", 1, true),
				("the %s camera's scenes, one off by hand: %s"):format(camera, before))
			if not Flip(r, camera) then return end
			r:Verdict(not Ticks(camera):find("1", 1, true), "its switch off: " .. Ticks(camera))
			Go(r, PROFILE_B)
			SetScenes(camera, false)
			if not (Flip(r, camera) and Flip(r, camera)) then return end
			r:Verdict(not Ticks(camera):find("0", 1, true), "off and on again on the other profile: " .. Ticks(camera))
			Go(r, PROFILE_A)
			if not Flip(r, camera) then return end
			r:Verdict(Ticks(camera) == before, ("on again on the first: just the scenes that were on (%s, before %s)"):format(
				Ticks(camera), before))
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
		end },
		{ key = "bag", proven = "run 1 (q2732, Forever): Align Center, the line 0.0 px off, two shots",
			title = "the Sleeping bag's Style tab: Reset all", seconds = 22, run = function(r)
			Calm(r)
			local here, why = BagHere()
			if not here then return r:Skip(why) end
			for _, change in ipairs(BAG) do
				BagStart()
				ns.db[ns.CardKey(change[2], "sleepBag")] = change[3]
				OpenBag()
				r:Sleep(0.8)
				local content = Content("Card Vision")
				local button = content and ResetAll(content)
				r:Log(("%s: Reset all %s"):format(change[1], button and (Shown(button, content) and "on the tab" or "hidden") or "missing"))
				local wrong = BagReset(change)
				r:Sleep(0.4)
				ns.TestKit.CloseSettings()
				r:Verdict(not wrong, wrong or (change[1] .. ", Reset all: Align Center and its type's font, as it comes"))
				local align, off = BagLine(r, "after Reset all, " .. change[1])
				if not off then
					r:Verdict(align == "center", "the line set to the middle (not on screen here: " .. tostring(align) .. ")")
				else
					r:Verdict(align == "center" and math.abs(off) < 3, ("the line in the middle of the screen (off by %.1f px)"):format(off))
				end
			end
		end },
		{ key = "back", title = "everything as it was", seconds = 5, run = function(r)
			local extra = Undo()
			local changed = Restore(extra.snap)
			r:Log(("put back: %d (%s)"):format(#changed, table.concat(changed, ", ", 1, math.min(#changed, 30))))
			r:Sleep(3)
			local left = Differs(extra.snap)
			r:Verdict(#left == 0, "every setting and profile as before, 3 s on" .. List(left))
			r:Verdict(not ns.ProfileExists(PROFILE_A) and not ns.ProfileExists(PROFILE_B) and
				ns.ActiveProfile() == (extra.snap.db.liveProfile or ns.ActiveProfile()),
				"the test profiles gone, on " .. tostring(ns.ActiveProfile()))
			local game, held = ns.PrereleaseCVarsBack(extra.cvars)
			if #held > 0 then r:Log("the music's, held while it plays: " .. table.concat(held, ", ")) end
			r:Verdict(#game == 0, "the game's settings as before" .. (#game > 0 and " (put back now)" or "") .. List(game))
		end },
	},
	finish = function()
		GuardOff()
		if ns.SleepBagTestRunning and ns.SleepBagTestRunning() then ns.SleepBagTest() end
	end,
	putBack = function(extra)
		GuardOff()
		if not extra.snap then return "nothing changed yet" end
		local changed = Restore(extra.snap)
		LayoutsHeld(false)
		local left = Differs(extra.snap)
		-- (The game's settings once the addon has taken yours up again.)
		local cvars = extra.cvars
		if #changed > 0 and cvars then C_Timer.After(3, function() ns.PrereleaseCVarsBack(cvars) end) end
		return ("%d setting(s) and profiles back as they were%s"):format(#changed,
			#left > 0 and ", NOT back: " .. table.concat(left, ", ") or "")
	end,
})
