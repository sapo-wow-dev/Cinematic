-- /cine debug keysbars [steps]: one run checking the Keyboard Map, the Action
-- Bars style page and the style themes' way back to the game's look, in the
-- game. Each step acts, takes a screenshot (the box hidden for it, named in
-- the log) and logs what it found. A kit test (Dev/TestKit.lua), its steps:
--   1 map        the Keyboard Map opened: its layout, size, strata, each
--                kind's count and the names cut off on their keys;
--   2 german     the same on the German layout (its letters drawn by the font);
--   3 drop       you open the spellbook and drop a spell on a dark key: what
--                got bound (PASS: a key was), and whether the map was over the
--                spellbook;
--   4 clear      you right-click that key and click Yes: PASS when it's
--                unbound again and the box gone;
--   5 square     you close the spellbook; the action buttons go square with a
--                dark line;
--   6 round      round, and you press an ability with a cooldown: the sweep
--                against the icon;
--   7 game       back to the game's look, no /reload: the game's art back;
--   8 themecheck /cine debug themecheck: every theme pair, then the game's
--                (PASS: every part came back).
-- What it changes (map layout, action bar look, keys bound on the map) is
-- put back at the end, and at the next login if a /reload cuts it short (the
-- kit's undo and putBack); CineMode the kit's (off, it fades the bars). Into
-- CinematicDB.keysBarsLog (the kit's). Dev copy only (CinematicDev.toc).
local _, ns = ...

local WAIT = 3 -- seconds after a step acts, before its shot

local run -- { slots, keys, boundCombo, themecheck, print } (once a run)

local function Plain(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.1f"):format(value) end
	return tostring(value)
end
-- A shot with the box hidden for it, named in the log.
local function Shot(r, what)
	if ns.PadTestBoxHide then ns.PadTestBoxHide() end
	r:Shot(what)
	if ns.padTestBox then ns.padTestBox:Show() end
end

local function Bars(r, shape, edge)
	r:Set("abStyle", true)
	r:Set("abShape", shape)
	r:Set("abEdge", edge)
	if ns.RefreshActionBarStyle then ns.RefreshActionBarStyle() end
end
-- Keys bound from the map, kept by combo (false: was unbound), put back.
local function PutBackKeys()
	local kept = CinematicDB.keysBarsKeys
	if type(kept) ~= "table" or InCombatLockdown() then return 0 end
	local count = 0
	for combo, action in pairs(kept) do
		if (GetBindingAction(combo, true) or "") ~= (action or "") then
			if action then SetBinding(combo, action) else SetBinding(combo) end
			count = count + 1
		end
	end
	if count > 0 and SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
	CinematicDB.keysBarsKeys = nil
	return count
end

-- Every map key's binding now (combo = action, false for none).
local function Bindings()
	local out = {}
	for _, combo in ipairs(ns.KeyboardMapCombos and ns.KeyboardMapCombos() or {}) do
		local action = GetBindingAction(combo, true)
		out[combo] = (action and action ~= "") and action or false
	end
	return out
end
-- Each action slot's icon (a drop on a gold key puts the spell on its button).
local function Slots()
	local out = {}
	for slot = 1, 180 do out[slot] = GetActionTexture(slot) or false end
	return out
end
-- (Kept before the first step that can bind a key, here and for the next login.)
local function KeepKeys(r)
	run.slots = run.slots or Slots()
	run.keys = run.keys or Bindings()
	CinematicDB.keysBarsKeys = CinematicDB.keysBarsKeys or run.keys
	r:Keep("keys", true)
end
local function Changed()
	local now, list = Bindings(), {}
	for combo, was in pairs(run.keys or {}) do
		if now[combo] ~= was then list[#list + 1] = { combo = combo, was = was, now = now[combo] } end
	end
	return list
end

-- The spellbook's window (retail's or the classic clients').
local function Spellbook()
	for _, name in ipairs({ "PlayerSpellsFrame", "SpellBookFrame" }) do
		local frame = _G[name]
		if frame and frame:IsShown() then return frame, name end
	end
end
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7,
	TOOLTIP = 8 }
local function MapOverBook()
	local book, name = Spellbook()
	local map = _G.CinematicKeyboardMap
	if not book then return "spellbook not open" end
	if not (map and map:IsShown()) then return name .. " open, map not shown" end
	local over = (STRATA[map:GetFrameStrata()] or 0) > (STRATA[book:GetFrameStrata()] or 0)
		or (map:GetFrameStrata() == book:GetFrameStrata() and map:GetFrameLevel() > book:GetFrameLevel())
	return ("%s %s/%d, map %s/%d: map on top %s"):format(name, book:GetFrameStrata(), book:GetFrameLevel(),
		map:GetFrameStrata(), map:GetFrameLevel(), tostring(over))
end

-- A button's region against its icon: how far in each edge sits (+ = inside).
local function Against(region, icon)
	local l, r, t, b = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
	local il, ir, it, ib = icon:GetLeft(), icon:GetRight(), icon:GetTop(), icon:GetBottom()
	if not (l and il) then return "no spot" end
	return ("in by left %s right %s top %s bottom %s"):format(Plain(l - il), Plain(ir - r), Plain(it - t), Plain(b - ib))
end
-- The action buttons (bars 1 to 8) with a cooldown sweep showing: the sweep
-- against the icon, the first six.
local SWEEP_BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
	"MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }
local NO_SWEEP = "no sweep showing on bars 1 to 8"
local function Sweeps()
	local lines = {}
	for n = 1, #SWEEP_BARS * 12 do
		local i = (n - 1) % 12 + 1
		local button = #lines < 6 and _G[SWEEP_BARS[math.floor((n - 1) / 12) + 1] .. i]
		local cd = button and button.cooldown
		local shown = cd and cd:IsShown()
		if shown and issecretvalue and issecretvalue(shown) then shown = true end
		if shown and button.icon then
			local okMask, masks = pcall(function() return cd.GetNumMaskTextures and cd:GetNumMaskTextures() end)
			lines[#lines + 1] = ("%s sweep %s, masks %s"):format(button:GetName(), Against(cd, button.icon),
				okMask and Plain(masks) or "?")
		end
	end
	return #lines > 0 and table.concat(lines, "; ") or NO_SWEEP
end
local function BarState()
	local state = ns.ActionBarState and ns.ActionBarState() or "no ActionBarState"
	local layers = ns.ButtonLayers and ns.ButtonLayers() or ""
	local button = _G.ActionButton1
	local normal = button and button.GetNormalTexture and button:GetNormalTexture()
	local border = _G.MainMenuBar and _G.MainMenuBar.BorderArt
	return ("%s; %s; normal shown %s; bar 1 border art alpha %s"):format(state, layers,
		normal and tostring(normal:IsShown()) or "-", border and Plain(border:GetAlpha()) or "-")
end

-- themecheck's last line (its result), caught as it prints.
local function CatchPrints(r, on)
	if on and not run.print then
		run.print = ns.Print
		ns.Print = function(msg, ...)
			if type(msg) == "string" and msg:find("^themecheck:") then
				r:Log(msg)
				-- (Its end: the pairs tried, or stopped; not its first line.)
				if msg:find("theme pairs", 1, true) or msg:find("stopped", 1, true) then run.themecheck = msg end
			end
			return run.print(msg, ...)
		end
	elseif not on and run.print then
		ns.Print, run.print = run.print, nil
	end
end

-- Once a run (any step first): out of a fight, the pages there.
local function Ready(r)
	if run ~= nil then return run end -- (false: tried this run, not loaded)
	if InCombatLockdown() then
		r:WaitFor("Leave the fight: the test changes keys and bars, never in one.", { events = { "PLAYER_REGEN_ENABLED" } })
	end
	if not (ns.KeyboardMapOpen and ns.KeyboardMapTestInfo and ns.RefreshActionBarStyle) then
		run = false
		r:Fail("the Keyboard Map or Action Bars page isn't loaded")
		return nil
	end
	run = {}
	local db = ns.db
	local Loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	r:Log(("locale %s, map layout %s, bars %s/%s/%s, theme %s, Dominos/Masque %s"):format(tostring(GetLocale()),
		tostring(db.kbLayout), tostring(db.abStyle), tostring(db.abShape), tostring(db.abEdge), tostring(db.styleTheme),
		tostring(Loaded("Dominos") or Loaded("Masque"))))
	return run
end

local function Steps(r)
	return Ready(r) and true or false
end

local LOOK_KEYS = { "kbNumpad", "kbRound", "kbWidth", "kbHeight", "kbKeySize", "kbHideUnbound", "kbHideEmpty", "kbHideCommands" }
local STEPS = {
	{ key = "map", title = "the Keyboard Map opens on your keyboard", hands = true, run = function(r)
		KeepKeys(r)
		ns.KeyboardMapOpen(true)
		r:Log("opened, layout setting " .. tostring(ns.db.kbLayout))
		r:Sleep(WAIT)
		Shot(r, "map")
		r:Log(ns.KeyboardMapTestInfo())
	end },
	{ key = "german", title = "the map on the GERMAN keyboard (ß, Ü, Ö, Ä keys)", hands = true, run = function(r)
		local was = ns.db.kbLayout
		ns.KeyboardMapOpen(true)
		r:Set("kbLayout", "de")
		ns.KeyboardMapChanged()
		r:Sleep(WAIT)
		Shot(r, "german")
		r:Log(ns.KeyboardMapTestInfo())
		ns.db.kbLayout = was or "auto"
		ns.KeyboardMapChanged()
	end },
	-- (The settings pages' look, 2026-12-28: rounded keys, icons filling them, the "..." menu. A shot of each state.)
	{ key = "look", title = "the map's new look, five pictures", hands = true, seconds = 14, run = function(r)
		if InCombatLockdown() then return r:Skip("in a fight") end
		for _, key in ipairs(LOOK_KEYS) do r:Set(key, ns.DEFAULTS[key]) end
		r:Set("loadQoL", true)
		r:Set("keyboardMap", true)
		ns.KeyboardMapOpen(true)
		local map = _G.CinematicKeyboardMap
		if not (map and ns.KeyboardMapShown()) then return r:Fail("the map didn't open") end
		local function State(what, wait)
			ns.KeyboardMapChanged()
			r:Sleep(wait or 1.2)
			Shot(r, what)
			r:Log(what .. ": " .. ns.KeyboardMapTestInfo())
		end
		State("look: as it opens", 2)
		local key = ns.KeyboardMapKey("B")
		local cut = key.rim.GetTextureSliceMargins and { key.rim:GetTextureSliceMargins() } or {}
		r:Verdict(cut[1] == 8 and cut[4] == 8, "the keys' corners are cut from the picture: " .. table.concat(cut, " "))
		local over = 0
		for _, token in ipairs({ "1", "2", "3", "4", "5", "Q", "E", "R" }) do
			local f = ns.KeyboardMapKey(token)
			if f and f.icon:IsShown() and f:GetWidth() - f.icon:GetWidth() > 2.5 then over = over + 1 end
		end
		r:Verdict(over == 0, "icons are as big as their keys (whether they're drawn whole: the shot)")
		local shift = ns.KeyboardMapKey("shift")
		shift:Click("LeftButton")
		State("look: Shift kept down")
		r:Verdict((map.layer:GetText() or "") ~= "", "Shift named by the title: " .. tostring(map.layer:GetText()))
		shift:Click("LeftButton")
		map.search:SetText("map")
		State("look: searching")
		map.search:SetText("")
		r:Set("kbNumpad", true)
		r:Set("kbLayout", "de")
		State("look: German, numpad")
		r:Set("kbNumpad", false)
		r:Set("kbLayout", "auto")
		r:Set("kbRound", true)
		State("look: round")
		r:Set("kbRound", false)
		ns.KeyboardMapClose()
		r:Verdict(not ns.KeyboardMapShown(), "closed")
	end },
	{ key = "drop", title = "a spell dropped on a dark key", run = function(r)
		KeepKeys(r)
		ns.KeyboardMapOpen(true)
		r:Log("waiting for the drop; " .. MapOverBook())
		r:WaitFor("Press P for your SPELLBOOK. DRAG any spell from it and DROP it on a DARK key on the map (one "
			.. "with nothing on it). Leave the spellbook open.", { check = function()
				for _, each in ipairs(Changed()) do if not each.was and each.now then return true end end
			end, buttons = { "Can't do it" } })
		r:Sleep(1)
		Shot(r, "drop")
		local list = Changed()
		local lines = {}
		for _, each in ipairs(list) do
			lines[#lines + 1] = ("%s: %s > %s"):format(each.combo, tostring(each.was), tostring(each.now))
			if not each.was and each.now and not run.boundCombo then run.boundCombo = each.combo end
		end
		local slots, now = {}, Slots()
		for slot, was in pairs(run.slots or {}) do
			if now[slot] ~= was then slots[#slots + 1] = ("slot %d %s > %s"):format(slot, tostring(was), tostring(now[slot])) end
		end
		r:Log(("%d keys changed%s; %d action slots changed%s; %s"):format(#list,
			#lines > 0 and (" (" .. table.concat(lines, ", ") .. ")") or "", #slots,
			#slots > 0 and (" (" .. table.concat(slots, ", ") .. ")") or "", MapOverBook()))
		r:Verdict(run.boundCombo ~= nil, "a dark key got the spell: " .. tostring(run.boundCombo))
	end },
	{ key = "clear", title = "the key cleared by a right-click and Yes", run = function(r)
		if not run.boundCombo then return r:Skip("nothing was bound in step 3") end
		local function Cleared()
			local action = GetBindingAction(run.boundCombo, true)
			local popup = StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_KEYMAP_CLEAR")
			return (not action or action == "") and not popup
		end
		r:WaitFor(("RIGHT-CLICK the key you just dropped the spell on (%s), then click YES in the box that asks.")
			:format(run.boundCombo), { check = Cleared, buttons = { "Can't do it" } })
		local now = GetBindingAction(run.boundCombo, true)
		local popup = StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_KEYMAP_CLEAR")
		Shot(r, "clear")
		r:Verdict(Cleared(), ("%s now %s (cleared %s), clear box still up %s"):format(run.boundCombo, tostring(now),
			tostring(not now or now == ""), tostring(popup and true or false)))
	end },
	{ key = "square", title = "the action buttons SQUARE with a dark line", run = function(r)
		if Spellbook() then
			r:WaitFor("CLOSE the spellbook: then the map closes and your action buttons go SQUARE.",
				{ check = function() return not Spellbook() end })
		end
		ns.KeyboardMapClose()
		Bars(r, "square", "thin")
		r:Log("square, thin line")
		r:Sleep(WAIT)
		Shot(r, "square")
		r:Log(BarState())
	end },
	{ key = "round", title = "ROUND buttons, a cooldown's sweep", run = function(r)
		Bars(r, "round", "game")
		r:Log("round, game's outline")
		r:WaitFor("PRESS one ability that has a COOLDOWN (not just the short one every spell has).",
			{ check = function() return Sweeps() ~= NO_SWEEP end, buttons = { "No cooldown to press" } })
		r:Sleep(1)
		Shot(r, "round")
		r:Log(BarState() .. " || " .. Sweeps())
	end },
	{ key = "game", title = "the buttons back to the GAME'S look, without a reload", hands = true, run = function(r)
		Bars(r, "game", "game")
		r:Log("game's shape and outline")
		r:Sleep(WAIT)
		Shot(r, "game")
		r:Log(BarState() .. " || " .. Sweeps())
	end },
	{ key = "themecheck", title = "every style THEME tried and taken off (your frames flicker: that's it working)",
		hands = true, seconds = 80, run = function(r)
		if not ns.ThemeCheck then return r:Fail("no ThemeCheck") end
		run.themecheck = nil
		CatchPrints(r, true)
		ns.ThemeCheck()
		r:Log("themecheck started, target " .. tostring(UnitExists("target")))
		r:Sleep(30)
		Shot(r, "themecheck")
		r:WaitFor("Every style theme is tried, about a minute: hands off.", { handsOff = true, seconds = 50,
			check = function() return run.themecheck end })
		CatchPrints(r, false)
		local count = tonumber((run.themecheck or ""):match("(%d+) parts didn't come back"))
		r:Verdict(count == 0, run.themecheck or "themecheck hadn't finished")
	end },
}

local steps = {}
for i, spec in ipairs(STEPS) do
	steps[i] = { key = spec.key, title = spec.title, handsOff = spec.hands, seconds = spec.seconds or (spec.hands and 6),
		run = function(r) if Steps(r) then spec.run(r) else r:Skip("not set up") end end }
end

ns.TestKit.Define({
	name = "keysbars",
	key = "keysBars",
	title = "Keyboard Map and bars",
	about = "the Keyboard Map, the Action Bars style page and themecheck, in the game",
	needs = "Out of a fight, a target (anyone, or yourself), an ability with a cooldown on your bars",
	settings = { "kbLayout", "abStyle", "abShape", "abEdge", "loadQoL", "keyboardMap", "kbNumpad", "kbRound", "kbWidth", "kbHeight",
		"kbKeySize", "kbHideUnbound", "kbHideEmpty", "kbHideCommands" },
	files = { "QoL/KeyboardMap.lua", "Style/ActionBarStyle.lua", "Style/ThemeShots.lua" },
	putBack = function()
		if run and run.print then ns.Print, run.print = run.print, nil end
		run = nil
		if ns.KeyboardMapClose then pcall(ns.KeyboardMapClose) end
		local keys = PutBackKeys()
		if ns.RefreshActionBarStyle then pcall(ns.RefreshActionBarStyle) end
		if ns.KeyboardMapChanged then pcall(ns.KeyboardMapChanged) end
		return ("%d key(s) put back"):format(keys)
	end,
	steps = steps,
})
