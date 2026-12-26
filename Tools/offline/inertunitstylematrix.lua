-- On but at the game's look costs what off does: the unit, raid and personal
-- resource pages, their mana parts and the breath bars (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-inert-unit-styles.md):
--   python -I Tools/offline/run.py Tools/offline/inertunitstylematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/inertunitstylematrix.lua forever --base <ref>
-- The user, 2026-12-03: "if I have styling on but everything defaulted to
-- game, that should have no effect on performance" (Tools/inert-plan.md).
-- Each cell a login of its own (a first login's settings, Style on):
--   part: unit (Unit Frames Style, the player frame), raid (Raid Frames Style,
--     a party member's compact frame), prd (Personal Resource Style),
--     manacost (Mana text, manaAfterCast), mana (our mana bar, prdMana:
--     retail's), mirror (the breath bars, parked).
--   page: off (its switch off), game (on, every look the game's), changed (on,
--     one look changed: the bars' texture Flat; for manacost and mana their
--     tick on), back (changed, then back to the game's, settled).
-- Then the game does what it does in play: a new target, its sets on the
-- bars (color, fill, value), a member's update, a cast. Each cell:
--   hooks: hooks the part set on the game's frames and functions (for good);
--   events: the events its frames listen to now;
--   work: our work in the game's step (dresses run, dresses queued, names and
--     bars dressed, writes on the game's bars);
--   look: what the player sees after: the health bar's fill (game / ours) and,
--     for unit, the bar numbers' size (game / fitted).
-- The rule: off, game and back cost the same (hooks set only once ever live,
-- resting after); changed works as before.
local client = arg and arg[1] or "forever"
local GAME_FILL = "Interface\\TargetingFrame\\UI-StatusBar-Game"
local GAME_FONT = { "Fonts\\FRIZQT__.TTF", 12, "" }

local FILES = { unit = { "UnitStyle", "UnitAuraLift" }, raid = { "RaidStyle" }, prd = { "PersonalStyle" },
	manacost = { "PersonalManaCost", "PersonalManaText" }, mana = { "PersonalMana" }, mirror = { "MirrorTimerStyle" } }
local function PartOf(source)
	if type(source) ~= "string" then return nil end
	for part, names in pairs(FILES) do
		for _, name in ipairs(names) do
			if source:find("Style[/\\]" .. name .. "%.lua$") then return part end
		end
	end
end

local hooks, timers, writes, gameSetting
local saved

local function Up(fn, wanted)
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == wanted then return value, i end
	end
end

-- A status bar the way the game's are, its sets counted (ours only: gameSetting off).
local function Bar(wow, name, parent)
	local bar = wow.CreateFrame("StatusBar", name, parent)
	local fill = bar:CreateTexture()
	rawset(fill, "_file", GAME_FILL)
	rawset(fill, "_color", { 1, 1, 1, 1 })
	rawset(fill, "SetTexture", function(self, file) self._file = file end)
	rawset(fill, "GetTexture", function(self) return self._file end)
	rawset(fill, "GetAtlas", function() return nil end)
	rawset(fill, "SetDesaturated", function(self, on) self._grey = on end)
	rawset(fill, "IsDesaturated", function(self) return self._grey or false end)
	rawset(fill, "SetVertexColor", function(self, r, g, b, a) self._color = { r, g, b, a or 1 } end)
	rawset(fill, "GetVertexColor", function(self) return unpack(self._color) end)
	rawset(fill, "GetDrawLayer", function() return "ARTWORK", 0 end)
	rawset(bar, "_color", { 0, 1, 0 })
	local function Count() if not gameSetting then writes.n = writes.n + 1 end end
	rawset(bar, "SetStatusBarTexture", function(_, file) Count() fill._file = file end)
	rawset(bar, "GetStatusBarTexture", function() return fill end)
	rawset(bar, "SetStatusBarColor", function(self, r, g, b) Count() self._color = { r, g, b } end)
	rawset(bar, "GetStatusBarColor", function(self) return self._color[1], self._color[2], self._color[3], 1 end)
	rawset(bar, "SetValue", function(self, v) self._value = v end)
	rawset(bar, "SetMinMaxValues", function() end)
	rawset(bar, "GetHeight", function() return 8 end)
	rawset(bar, "GetWidth", function() return 120 end)
	rawset(bar, "SetHeight", function() Count() end)
	rawset(bar, "SetWidth", function() Count() end)
	local text = bar:CreateFontString()
	rawset(text, "GetStatusBarTexture", false) -- (a font string: not a bar, as in the game)
	local object = { GetFont = function() return GAME_FONT[1], GAME_FONT[2], GAME_FONT[3] end }
	rawset(text, "_font", { GAME_FONT[1], GAME_FONT[2], GAME_FONT[3] })
	rawset(text, "SetFont", function(self, file, size, flags) Count() self._font = { file, size, flags } end)
	rawset(text, "GetFont", function(self) return self._font[1], self._font[2], self._font[3] end)
	rawset(text, "GetFontObject", function() return object end)
	-- (A font object of ours sets its own file and size, as in the game: ns.SetGameTextFont, since 5a91874b.)
	rawset(text, "SetFontObject", function(self, from)
		Count()
		local file, size, flags
		if type(from) == "table" and from.GetFont then file, size, flags = from:GetFont() end
		if type(size) ~= "number" then file, size, flags = GAME_FONT[1], GAME_FONT[2], GAME_FONT[3] end
		self._font = { file, size, flags }
	end)
	rawset(bar, "TextString", text)
	return bar
end

-- The file that set a hook: where its function was written. A timed file's
-- (ns.TimedFile) hook comes through Modules.lua as a tail call, so the
-- stack no longer names its file; its function is the profiler's timed
-- wrapper, the file's own as its upvalue fn. (2026-12-03: counted by the
-- caller, every unit hook read as 0.)
local function HookSource(fn)
	for _ = 1, 4 do
		if type(fn) ~= "function" then break end
		local source = debug.getinfo(fn, "S").source
		if not (source:find("Modules%.lua$") or source:find("Profiler%.lua$")) then return source end
		local inner
		for i = 1, 30 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "fn" and type(value) == "function" then inner = value end
		end
		fn = inner
	end
	return "?"
end

local function Login(settings)
	hooks, timers, writes, gameSetting = {}, {}, { n = 0 }, false
	local function Install(wow)
		-- luacheck: push ignore 111 112 113 121 122
		for _, name in ipairs({ "DefaultCompactUnitFrameSetup", "DefaultCompactMiniFrameSetup", "CompactUnitFrame_UpdateAll",
			"CompactUnitFrame_UpdateHealthColor", "CompactUnitFrame_UpdateName", "UnitFramePortrait_Update" }) do
			_G[name] = function() end
		end
		-- (Hooks run for real, and counted by the file that set them.)
		hooksecurefunc = function(a, b, c)
			local part = PartOf(HookSource(type(a) == "string" and b or c))
			if part then hooks[part] = (hooks[part] or 0) + 1 end
			local target, name, post = a, b, c
			if type(a) == "string" then target, name, post = _G, a, b end
			local old = target[name]
			if type(old) ~= "function" then return end
			rawset(target, name, function(...)
				local r = { old(...) }
				-- (What the hook writes is ours, even inside the game's call.)
				local was = gameSetting
				gameSetting = false
				post(...)
				gameSetting = was
				return unpack(r)
			end)
		end
		-- (Our font families say their font, as the game's.)
		rawset(_G, "CreateFontFamily", function(name, members)
			local family = wow.CreateFrame("Frame", name)
			rawset(family, "GetFont", function() return members[1].file, members[1].height, members[1].flags end)
			return family
		end)
		C_Timer.After = function(_, fn)
			local part = PartOf(HookSource(fn))
			if part then timers[part] = (timers[part] or 0) + 1 end
		end
		-- The game's frames: the player frame, a party member's compact frame,
		-- the personal resource display.
		local player = wow.CreateFrame("Button", "PlayerFrame", UIParent)
		player.unit = "player"
		player.healthbar = Bar(wow, nil, player)
		player.manabar = Bar(wow, nil, player)
		local member = wow.CreateFrame("Button", "CompactPartyFrameMember1", UIParent)
		member.unit, member.displayedUnit = "party1", "party1"
		member.healthBar = Bar(wow, nil, member)
		member.name = member:CreateFontString()
		member.background = member:CreateTexture()
		local prd = wow.CreateFrame("Frame", "PersonalResourceDisplayFrame", UIParent)
		prd.HealthBarsContainer = wow.CreateFrame("Frame", nil, prd)
		prd.HealthBarsContainer.healthBar = Bar(wow, nil, prd.HealthBarsContainer)
		prd.PowerBar = Bar(wow, nil, prd)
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

-- Events a part's frames listen to now (their handler's file; a profiler's wrap: its fn's).
local function Events(wow, part)
	local n = 0
	for _, frame in ipairs(wow.frames) do
		local script = frame._scripts and frame._scripts.OnEvent
		local source = script and debug.getinfo(script, "S").source
		if script and not PartOf(source) then
			local inner = Up(script, "fn")
			source = type(inner) == "function" and debug.getinfo(inner, "S").source or source
		end
		if script and PartOf(source) == part then
			for _ in pairs(frame._events) do n = n + 1 end
		end
	end
	return n
end

local SWITCH = { unit = "ufStyle", raid = "rfStyle", prd = "prdStyle", manacost = "prdStyle", mana = "prdStyle",
	mirror = "breathBar" }
-- The one setting changed, and the game's.
local CHANGE = { unit = { ufTexture = "flat" }, raid = { rfTexture = "flat" }, prd = { prdTexture = "flat" },
	manacost = { manaAfterCast = true }, mana = { prdMana = true }, mirror = { mirrorTexture = "flat" } }
local GAME = { unit = { ufTexture = "general" }, raid = { rfTexture = "general" }, prd = { prdTexture = "general" },
	manacost = { manaAfterCast = false }, mana = { prdMana = false }, mirror = { mirrorTexture = "game" } }

local function Refresh(ns, part, again)
	if part == "unit" then
		ns.RefreshUnitStyle(again)
	elseif part == "raid" then
		ns.RefreshRaidStyle()
	elseif part == "prd" or part == "mana" then
		ns.RefreshPersonalStyle()
	elseif part == "manacost" then
		if ns.UpdateManaCost then ns.UpdateManaCost() end
	elseif ns.ApplyMirrorTimers then
		ns.ApplyMirrorTimers()
	end
end

local function Set(ns, part, values)
	for key, value in pairs(values) do ns.db[key] = value end
	if ns.BumpSettings then ns.BumpSettings() end
	Refresh(ns, part)
	Refresh(ns, part, true) -- (unit: its settling pass, a moment later)
end

local function Cell(c)
	local settings = { styleGeneral = true }
	settings[SWITCH[c.part]] = c.page ~= "off"
	-- (Mana text and our mana bar: under the Personal Resources page, its keep up rows and the
	-- Standard Frames page over them, off on a fresh install.)
	if c.part == "manacost" or c.part == "mana" then
		settings.personalResources, settings.prdKeepUp, settings.handleFrames = true, true, true
		-- (Our mana bar's tick is on by default under them: off till changed.)
		if c.part == "mana" then settings.prdMana = false end
	end
	local ns, wow = Login(settings)
	if not ns.RefreshUnitStyle then return "no style" end
	Refresh(ns, c.part)
	if c.page == "changed" or c.page == "back" then Set(ns, c.part, CHANGE[c.part]) end
	if c.page == "back" then Set(ns, c.part, GAME[c.part]) end
	-- The game's step.
	local work = 0
	timers, writes.n = {}, 0
	-- (The refresh in the profiler's wrap, as since 068ba056: the real one is its fn.)
	local RefreshUnit = ns.RefreshUnitStyle
	if not Up(RefreshUnit, "DressFrame") then RefreshUnit = Up(RefreshUnit, "fn") or RefreshUnit end
	local DressFrame = Up(RefreshUnit, "DressFrame")
	if DressFrame and not Up(DressFrame, "GameFrames") then DressFrame = Up(DressFrame, "fn") end
	local GameFrames, at = nil, nil
	if DressFrame then GameFrames, at = Up(DressFrame, "GameFrames") end
	if at then debug.setupvalue(DressFrame, at, function(...) work = work + 1 return GameFrames(...) end) end
	local DressName, DressBar = ns.UnitStyleDressName, ns.UnitStyleDressBar
	ns.UnitStyleDressName = function(...) work = work + 1 return DressName(...) end
	ns.UnitStyleDressBar = function(...) work = work + 1 return DressBar(...) end
	local player, member, prd = _G.PlayerFrame, _G.CompactPartyFrameMember1, _G.PersonalResourceDisplayFrame
	if c.part == "unit" then
		wow.Fire("PLAYER_TARGET_CHANGED")
		gameSetting = true
		player.manabar:SetStatusBarColor(0, 0, 1)
		player.healthbar:SetStatusBarColor(0, 1, 0)
		player.healthbar:SetValue(5)
		player.manabar:SetValue(5)
		gameSetting = false
	elseif c.part == "raid" then
		wow.Fire("GROUP_ROSTER_UPDATE")
		_G.CompactUnitFrame_UpdateAll(member)
		_G.CompactUnitFrame_UpdateName(member)
		gameSetting = true
		member.healthBar:SetValue(5)
		gameSetting = false
	elseif c.part == "prd" or c.part == "mana" then
		gameSetting = true
		prd.PowerBar:SetStatusBarColor(0, 0, 1)
		prd.PowerBar:SetStatusBarTexture("Interface\\Game\\Rage")
		prd.HealthBarsContainer.healthBar:SetStatusBarColor(0, 1, 0)
		gameSetting = false
		wow.Fire("UNIT_POWER_FREQUENT", "player", "MANA")
	elseif c.part == "manacost" then
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", 133)
		wow.Fire("UNIT_POWER_FREQUENT", "player", "MANA")
		wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 133)
	else
		wow.Fire("MIRROR_TIMER_START", "BREATH")
	end
	for _, n in pairs(timers) do work = work + n end
	work = work + writes.n
	ns.UnitStyleDressName, ns.UnitStyleDressBar = DressName, DressBar
	-- What the player sees.
	local look = "-"
	local bar = c.part == "unit" and player.healthbar or c.part == "raid" and member.healthBar
		or c.part == "prd" and prd.HealthBarsContainer.healthBar
	if bar then
		look = bar:GetStatusBarTexture():GetTexture() == GAME_FILL and "game" or "ours"
		if c.part == "unit" then
			local _, size = bar.TextString:GetFont()
			look = look .. "/" .. (size == GAME_FONT[2] and "game" or "fitted")
		end
	end
	return ("hooks=%d events=%d work=%d look=%s"):format(hooks[c.part] or 0, Events(wow, c.part), work, look)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "inert-unit-styles",
	fixed = { client = client },
	dims = {
		{ "part", { "unit", "raid", "prd", "manacost", "mirror" } },
		{ "page", { "off", "game", "changed", "back" } },
	},
	cell = Cell,
	-- (What's right: off, game and back the same, but for the hooks a look once
	-- live set for good; changed: as it always worked.)
	pins = {
		{ "part=unit", "hooks=0 events=2 work=0 look=game/game" },
		-- (events 12: UNIT_TARGET, your target's target changing forgets the bars'
		-- last game sets, 2026-12-03 idle keepers; out again as the page rests.)
		{ "part=unit page=changed", "hooks=11 events=12 work=18 look=ours/fitted" },
		{ "part=unit page=back", "hooks=11 events=2 work=0 look=game/game" },
		{ "part=raid", "hooks=0 events=1 work=0 look=game" },
		{ "part=raid page=changed", "hooks=6 events=3 work=7 look=ours" },
		{ "part=raid page=back", "hooks=6 events=1 work=0 look=game" },
		{ "part=prd", "hooks=0 events=1 work=0 look=game" },
		{ "part=prd page=changed", "hooks=3 events=3 work=1 look=ours" },
		{ "part=prd page=back", "hooks=3 events=1 work=0 look=game" },
		-- (Mana text: a loading screen's event alone till its tick is on, then its 8 more.)
		{ "part=manacost", "hooks=0 events=1 work=0 look=-" },
		-- (events 10, work 1 since 2026-12-03, the rest sleep: read in the cast's
		-- window. Your mana's changes (UNIT_POWER_FREQUENT) are heard only from a
		-- cast's key press (UNIT_SPELLCAST_SENT, in the power event's place among
		-- the 8) or start till 2 s after its last event, the step's cast still in
		-- it: the 9 and the power event; work 1, the window's one timer to close.
		-- Out of a cast: 9, the power event let go (not measured here). Tools/offline/manacostrestmatrix.lua. Before: 9, 0.)
		{ "part=manacost page=changed", "hooks=0 events=10 work=1 look=-" },
		-- (The breath bars, parked: nothing, whatever the page.)
		{ "part=mirror", "hooks=0 events=0 work=0 look=-" },
	},
})

-- Our mana bar: retail's only (its own matrix, so a card's rows for it
-- name only retail's cells). Its mana ticks and casts heard only while ticked.
if client == "retail" then
	Matrix.Run({
		name = "inert-mana-bar",
		fixed = { client = client },
		dims = { { "page", { "off", "game", "changed", "back" } } },
		cell = function(c)
			c.part = "mana"
			return Cell(c)
		end,
		pins = {
			{ "", "hooks=0 events=5 work=0 look=-" },
			{ "page=changed", "hooks=0 events=7 work=0 look=-" },
		},
	})
	-- mana-height (release review 2026-12-03, card
	-- Tools/audits/2026-12-03-mana-height-live.md): our mana bar on, its
	-- Mana height left at the game's 65% or moved, every other look the
	-- game's. Moved: the page dresses (its hooks set), so the height is used.
	Matrix.Run({
		name = "mana-height",
		fixed = { client = client },
		dims = { { "height", { "default", "moved" } } },
		cell = function(c)
			local kept = CHANGE.mana
			CHANGE.mana = { prdMana = true, prdManaHeight = c.height == "moved" and 0.5 or nil }
			Cell({ part = "mana", page = "changed" })
			CHANGE.mana = kept
			-- (The page's hooks: PersonalStyle.lua's, counted as the prd part's.)
			return (hooks.prd or 0) > 0 and "dressed" or "game"
		end,
		pins = {
			{ "height=default", "game" },
			{ "height=moved", "dressed" },
		},
	})
end
