-- The real nameplates' health bars, as the Style hub's General page says: its
-- bar texture and border, so a style theme reaches them (and they match the
-- General page's preview). Their colors stay the game's: our fills are grey, so
-- they take its colors, and nothing here reads a value the game keeps secret.
-- A full-color fill (Neon Coast's Sunset) is the one exception: its fill's kept
-- white and the game's color goes on a thin strip under it (ns.DressPlateFullColor).
-- With General on the game's look nothing's touched. Each bar is hooked once,
-- as the cast bars are (PlateCastStyle.lua): the game sets its fill again as
-- plates are reused. Plates the game keeps from addons are skipped.

local _, ns = ...
local _, hooksecurefunc = ns.TimedFile("Style/PlateHealthStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)

ns.DEFAULTS.stylePlate = "game" -- the game's nameplate Style: "game" (left alone) or its number, 0 up

-- The game's own Style setting, as the General page says: held like any other
-- game setting of ours (yours saved and put back, a change of yours in its
-- Options wins), so it's on the Held Game Settings page too. Only while Style's on.
local STYLE_NAMES = { "Modern", "Thin Bars", "Blocky Bars", "Clean Health", "Blocky Cast", "Legacy Red" }
local STYLE_SET = ns.CVarSet("Nameplate style", "Style hub's General page: the nameplate style picked there",
	{ secure = true, playerWins = true, values = { nameplateStyle = "0" } })

-- The styles' names, on a client whose menu has them (nil: not this one).
function ns.GamePlateStyles()
	local ok, value = pcall(GetCVar, "nameplateStyle")
	if ok and STYLE_NAMES[(tonumber(value) or -1) + 1] then return STYLE_NAMES end
end
-- The styles this client's own Options offer, in its order and its words: { { value =, text = } }
-- (Blizzard_SettingsDefinitions_Frame's NameplatesOverrides: Forever's is Thin, Modern, Block and Cast
-- Focus, retail's all six but Classic). Our fixed list offered Forever two its menu doesn't (Clean
-- Health, Legacy Red: audit 2026-12-10). Its own list where that can't be read. A pick of the old list
-- this client doesn't offer stays, named as before (keep: the value saved). Made on each menu open.
function ns.GamePlateStyleChoices(keep)
	if not ns.GamePlateStyles() then return nil end
	local list, seen = {}, {}
	local overrides = _G.NameplatesOverrides
	local ok, data = pcall(function() return overrides.GetNameplateStyleOptions() end)
	if ok and type(data) == "table" then
		for _, entry in ipairs(data) do
			local value, text = tonumber(entry.value), entry.text or entry.label
			if value and type(text) == "string" and not seen[value] then
				seen[value] = true
				list[#list + 1] = { value = value, text = text }
			end
		end
	end
	if #list == 0 then
		for i, name in ipairs(STYLE_NAMES) do
			seen[i - 1] = true
			list[#list + 1] = { value = i - 1, text = ns.L[name] }
		end
	end
	keep = tonumber(keep)
	if keep and not seen[keep] and STYLE_NAMES[keep + 1] then
		list[#list + 1] = { value = keep, text = ns.L[STYLE_NAMES[keep + 1]] }
	end
	return list
end

-- (The player changed a held setting in the game's own Options: theirs wins, and our setting turns to
-- The game's, so the next login doesn't take the hold over it again. Core's CheckHeldCVar calls it.)
local function TurnToGames(key)
	return function(cvar, now)
		if not ns.db or ns.db[key] == "game" then return end
		ns.db[key] = "game"
		ns.Log("cvar", ("%s: you changed it in the game's options (%s): %s is The game's now"):format(cvar,
			tostring(now), key))
		if ns.BumpSettings then ns.BumpSettings() end
	end
end
STYLE_SET.onPlayerChange = TurnToGames("stylePlate")

local function HoldPlateStyle()
	local db = ns.db
	-- (Stopped for the session: let go, not held again till /cine resume.)
	-- (Nor after a reset, its reload still to come: ns.ResetAddon gave yours back.)
	if ns.resetUnderWay or (ns.IsSuspended and ns.IsSuspended()) then return end
	if not (db and ns.GamePlateStyles()) then return end
	-- (In a fight the game won't change it: left as held, worked out again at its end (the watcher's
	-- PLAYER_REGEN_ENABLED, heard while held or picked: Rewatch). A pick changed meanwhile went into
	-- STYLE_SET.values with the write refused, so its end found nothing to do and the old one stayed.
	-- Checkup 2026-12-11, fix card Tools/audits/2026-12-11-plate-holds-fight-change.md.)
	if STYLE_SET.secure and InCombatLockdown() then return end
	local value = db.styleGeneral and db.stylePlate ~= "game" and tostring(db.stylePlate) or nil
	if STYLE_SET.active and value ~= STYLE_SET.values.nameplateStyle then ns.ApplyCVarSet(STYLE_SET, false) end
	if value then STYLE_SET.values.nameplateStyle = value end
	if not (STYLE_SET.active and not value) then ns.ApplyCVarSet(STYLE_SET, value ~= nil) end
end

-- The game's own nameplate settings the Nameplate Style pages let you pick ("respect" versions, the user
-- 2026-12-10: "we cant create respect versions of these settings?"): each one of our settings, "game"
-- (left alone, the default) or a pick held while its page and tab are on (ns.MasterOff), yours saved
-- and put back as it lets go, at logout and at /cine stop, taken again at login. A change of yours in
-- the game's Options wins, and ours turns to The game's (TurnToGames). Plate and aura settings can't be
-- held in a fight (our name rule, Core's SecureCVar): tried again as it ends.
-- Numbers go through ns.ApplyCVarSet as every hold does. The tick settings (several switches packed in
-- one setting, Blizzard_NamePlateConstants' Enum.NamePlate*) are one of our settings per tick ("game",
-- "on" or "off"), held one tick at a time (C_CVar.SetCVarBitfield, the game's own call, not
-- CVarCallbackRegistry: that's the Options panel's and ours would taint it): yours per tick in
-- db.savedCVarBits, so a tick left to the game stays yours, and putting back writes only ours.
-- (Cost: worked out on a settings change, login, a fight's end and a loading screen; CVAR_UPDATE
-- heard only while a tick is held, loading screens only while one is picked, held or waiting. No
-- plate, no frame.)
do
	-- (master: the page or tab switch it's under, ns.SetPageMaster, so ns.MasterOff finds it.)
	ns.GAME_PLATE_SETTINGS = {
		{ key = "plateGameSize", cvar = "nameplateSize", master = "handlePlateStyle" },
		{ key = "plateGameAuraScale", cvar = "nameplateAuraScale", master = "plateAuras" },
		{ key = "plateGameDebuffPadding", cvar = "nameplateDebuffPadding", master = "plateAuras" },
		{ cvar = "nameplateEnemyNpcAuraDisplay", master = "plateAuras", ticks = {
			{ 1, "plateGameNpcBuffs" }, { 2, "plateGameNpcDebuffs" }, { 3, "plateGameNpcCrowd" } } },
		{ cvar = "nameplateEnemyPlayerAuraDisplay", master = "plateAuras", ticks = {
			{ 1, "plateGameEnemyBuffs" }, { 2, "plateGameEnemyDebuffs" }, { 3, "plateGameEnemyBig" } } },
		{ cvar = "nameplateFriendlyPlayerAuraDisplay", master = "plateAuras", ticks = {
			{ 1, "plateGameFriendBuffs" }, { 2, "plateGameFriendDebuffs" }, { 3, "plateGameFriendBig" } } },
		{ cvar = "nameplateCastBarDisplay", master = "plateCastStyle", ticks = {
			{ 4, "plateGameCastImportant" }, { 5, "plateGameCastAtYou" } } },
		{ cvar = "nameplateThreatDisplay", master = "plateMarks", ticks = {
			{ 1, "plateGameThreatProgressive" }, { 2, "plateGameThreatFlash" }, { 3, "plateGameThreatBar" } } },
		{ cvar = "nameplateInfoDisplay", master = "handlePlateStyle", ticks = {
			{ 1, "plateGameInfoPercent" }, { 2, "plateGameInfoValue" }, { 3, "plateGameInfoRarity" } } },
		{ cvar = "nameplateStackingTypes", master = "plateLayout", ticks = {
			{ 1, "plateGameStackEnemy" }, { 2, "plateGameStackFriendly" } } },
		{ cvar = "nameplateSimplifiedTypes", master = "plateLayout", ticks = {
			{ 1, "plateGameSimpleMinion" }, { 2, "plateGameSimpleMinor" }, { 3, "plateGameSimpleFriendPlayer" },
			{ 4, "plateGameSimpleFriendNpc" } } },
	}
	local byKey = {}
	for _, entry in ipairs(ns.GAME_PLATE_SETTINGS) do
		local keys = {}
		if entry.ticks then
			for _, tick in ipairs(entry.ticks) do keys[#keys + 1] = tick[2] byKey[tick[2]] = entry end
		else
			keys[1] = entry.key
			byKey[entry.key] = entry
			entry.set = ns.CVarSet("Nameplates: " .. entry.cvar, "Nameplate Style: the game's setting picked there",
				{ secure = true, playerWins = true, values = { [entry.cvar] = "0" } })
			entry.set.onPlayerChange = TurnToGames(entry.key)
		end
		for _, key in ipairs(keys) do ns.DEFAULTS[key] = "game" end
		ns.SetPageMaster(keys, entry.master)
	end
	ns.GamePlateSetting = function(key) return byKey[key] end
	-- (Each as the game loaded it, before any hold of this session: what the last logout saved, so
	-- the give-back at logout can be told saved (Dev/PlateGameHoldsTest.lua). Once, at load.)
	ns.gamePlateAtLoad = {}
	for _, entry in ipairs(ns.GAME_PLATE_SETTINGS) do
		local ok, value = pcall(GetCVar, entry.cvar)
		if ok then ns.gamePlateAtLoad[entry.cvar] = value end
	end
	do
		local ok, value = pcall(GetCVar, "nameplateStyle")
		if ok then ns.gamePlateAtLoad.nameplateStyle = value end
	end

	-- (The client has it: GetCVar nil where it doesn't, as on the classic clients.)
	local function Has(entry)
		local ok, value = pcall(GetCVar, entry.cvar)
		return ok and value ~= nil
	end
	-- A setting's pick now: nil for left alone (The game's, its page or tab off, stopped, the client
	-- without it); a number's text, or a tick's true/false.
	local function Wanted(entry, key)
		local db = ns.db
		local value = db and db[key]
		if value == nil or value == "game" or ns.resetUnderWay then return nil end
		if (ns.IsSuspended and ns.IsSuspended()) or not ns.StyleOn(nil) or ns.MasterOff(key) or not Has(entry) then
			return nil
		end
		if entry.ticks then
			if value == "on" then return true elseif value == "off" then return false end
			return nil
		end
		return tonumber(value) and tostring(value) or nil
	end
	ns.GamePlateWanted = function(key) local entry = byKey[key] return entry and Wanted(entry, key) end
	-- A tick of the game's setting as it is now (true/false; nil: can't be read).
	local function Tick(cvar, index)
		local ok, on = pcall(C_CVar.GetCVarBitfield, cvar, index)
		if not ok or on == nil then return nil end
		return on and true or false
	end
	ns.GamePlateTick = Tick

	local heldTicks = {} -- [key] = the tick held now, true/false
	local writing = false
	local pending = false -- (a hold or let-go waiting for a fight's end)
	local events = CreateFrame("Frame")
	-- Yours per tick, kept till put back: db.savedCVarBits[cvar][index] (make: made if missing; else
	-- nil, nothing made on a read).
	local function Saved(cvar, make)
		local db = ns.db
		local all = db.savedCVarBits
		if not all then
			if not make then return nil end
			all = {}
			db.savedCVarBits = all
		end
		local bits = all[cvar]
		if not bits and make then
			bits = {}
			all[cvar] = bits
		end
		return bits
	end
	local function WriteTick(cvar, index, on)
		writing = true
		local ok, err = pcall(C_CVar.SetCVarBitfield, cvar, index, on)
		writing = false
		if not ok then ns.Log("cvar", ("%s tick %d: not written (%s)"):format(cvar, index, tostring(err))) end
		return ok
	end
	-- One tick held at want (true/false) or let go (nil): yours saved first, put back as it lets go.
	-- Also puts back one of yours left over (a logout in a fight couldn't). False: wait for a fight's end.
	local function HoldTick(entry, index, key, want)
		local cvar = entry.cvar
		if want == nil then
			local saved = Saved(cvar)
			local theirs = saved and saved[index]
			if theirs == nil then
				heldTicks[key] = nil
				return true
			end
			if InCombatLockdown() then return false end
			if Tick(cvar, index) ~= theirs then WriteTick(cvar, index, theirs) end
			saved[index] = nil
			heldTicks[key] = nil
			ns.LogDetail("cvar", ("%s tick %d: yours back (%s)"):format(cvar, index, tostring(theirs)))
			return true
		end
		if heldTicks[key] == want then
			-- (Held, but the game reads it otherwise: changed outside us with no CVAR_UPDATE heard (whether
			-- SetCVarBitfield sends one is what the in-game run checks). Yours: as Changed does.)
			local now = Tick(cvar, index)
			if now ~= nil and now ~= want and not InCombatLockdown() then
				local saved = Saved(cvar)
				if saved then saved[index] = nil end
				heldTicks[key] = nil
				TurnToGames(key)(cvar .. " tick " .. index, tostring(now))
			end
			return true
		end
		if InCombatLockdown() then return false end
		local now = Tick(cvar, index)
		if now == nil then return true end
		local saved = Saved(cvar, true)
		if saved[index] == nil then saved[index] = now end
		if now ~= want then WriteTick(cvar, index, want) end
		heldTicks[key] = want
		ns.LogDetail("cvar", ("%s tick %d: ours held (%s, yours %s)"):format(cvar, index, tostring(want),
			tostring(saved[index])))
		return true
	end
	-- A held tick changed by someone else (the game's Options, a /run, another addon): yours now. Ours
	-- let go (yours kept, nothing written) and turned to The game's. (Our own writes: the flag inside
	-- the call, else the tick still as held.) Only the ticks that changed: the others stay held.
	local function Changed(name)
		if writing or type(name) ~= "string" then return end
		name = name:lower()
		for _, entry in ipairs(ns.GAME_PLATE_SETTINGS) do
			if entry.ticks and entry.cvar:lower() == name then
				for _, tick in ipairs(entry.ticks) do
					local index, key = tick[1], tick[2]
					local held = heldTicks[key]
					if held ~= nil then
						local now = Tick(entry.cvar, index)
						if now ~= nil and now ~= held then
							local saved = Saved(entry.cvar)
							if saved then saved[index] = nil end
							heldTicks[key] = nil
							TurnToGames(key)(entry.cvar .. " tick " .. index, tostring(now))
						end
					end
				end
			end
		end
	end
	-- (Loading screens heard only while one is picked, held or waiting: all at The game's, nothing to
	-- work out there (a settings change, login and /cine resume still ask). Checkup 2026-12-11, fix card
	-- Tools/audits/2026-12-11-plate-holds-inert.md: before, heard always, with Style off too.)
	local picked = false
	local function Rewatch()
		local any = next(heldTicks) ~= nil
		pcall(any and events.RegisterEvent or events.UnregisterEvent, events, "CVAR_UPDATE")
		pcall(pending and events.RegisterEvent or events.UnregisterEvent, events, "PLAYER_REGEN_ENABLED")
		local loading = picked or any or pending
		if not loading then
			for _, entry in ipairs(ns.GAME_PLATE_SETTINGS) do
				if entry.set and entry.set.active then loading = true break end
			end
		end
		pcall(loading and events.RegisterEvent or events.UnregisterEvent, events, "PLAYER_ENTERING_WORLD")
	end
	-- Every one as its setting says now (a settings change, login, a fight's end, a loading screen).
	function ns.ApplyStyleHolds()
		local db = ns.db
		if not db then return end
		pending = false
		picked = false
		for _, entry in ipairs(ns.GAME_PLATE_SETTINGS) do
			if entry.ticks then
				for _, tick in ipairs(entry.ticks) do
					local key = tick[2]
					if not picked and db[key] ~= nil and db[key] ~= "game" then picked = true end
					if not HoldTick(entry, tick[1], key, Wanted(entry, key)) then pending = true end
				end
			else
				local value = db[entry.key]
				if not picked and value ~= nil and value ~= "game" then picked = true end
				local want = Wanted(entry, entry.key)
				local set = entry.set
				if set.secure and InCombatLockdown() then
					-- (In a fight: left as held, its values too, and done at its end. A pick changed
					-- meanwhile went into set.values with the write refused, so its end found nothing to
					-- do and the old one stayed. Checkup 2026-12-11, fix card
					-- Tools/audits/2026-12-11-plate-holds-fight-change.md.)
					if (want ~= nil) ~= (set.active or false) or (want and want ~= set.values[entry.cvar]) then
						pending = true
					end
				else
					if set.active and want ~= set.values[entry.cvar] then ns.ApplyCVarSet(set, false) end
					if want then set.values[entry.cvar] = want end
					if not (set.active and not want) then ns.ApplyCVarSet(set, want ~= nil) end
					if (want ~= nil) ~= (set.active or false) then pending = true end
				end
			end
		end
		Rewatch()
	end
	-- Yours back, every hold of these and the nameplate Style (logout, /cine stop): Core.lua.
	function ns.ReleaseStyleHolds(why)
		for _, entry in ipairs(ns.GAME_PLATE_SETTINGS) do
			if entry.ticks then
				for _, tick in ipairs(entry.ticks) do HoldTick(entry, tick[1], tick[2], nil) end
			elseif entry.set.active then
				ns.ApplyCVarSet(entry.set, false)
			end
		end
		if STYLE_SET.active then ns.ApplyCVarSet(STYLE_SET, false) end
		ns.LogDetail("cvar", "the Style pages' game settings let go: " .. tostring(why))
		Rewatch()
	end
	-- (Login: Core.lua's PLAYER_LOGIN calls ns.ApplyStyleHolds, so nothing here is heard for good.)
	events:SetScript("OnEvent", function(_, event, name)
		if event == "CVAR_UPDATE" then
			Changed(name)
		else
			ns.ApplyStyleHolds()
		end
	end)
	ns.Listen("SETTINGS_CHANGED", function() ns.ApplyStyleHolds() end)
end

local states = setmetatable({}, { __mode = "k" }) -- [bar] = { game's fill, our edges, on }
local hooked = setmetatable({}, { __mode = "k" })
local busy = false -- (while we set the fill: not the game setting its own)

local function Known(value)
	return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function Usable(region)
	if type(region) ~= "table" or not region.SetAlpha then return false end
	return ns.Reachable(region)
end

local function BarOf(plate)
	local unitFrame = plate and plate.UnitFrame
	if not (Usable(plate) and Usable(unitFrame)) then return nil end
	local container = unitFrame.HealthBarsContainer
	local bar = (Usable(container) and container.healthBar) or unitFrame.healthBar
	return Usable(bar) and bar.SetStatusBarTexture and bar or nil
end

-- A full-color fill (Sunset's, ns.StyleTextureFull) in its own colors: the fill
-- kept white whatever color the bar's given, and that color on a thin strip along
-- the bar's bottom, so hostile, neutral and friendly still read at a glance. on:
-- false takes it off. r, g, b: the bar's color (nil: the strip's kept); it may be
-- secret, and is only passed on. Shared with the previews (General, Plate themes).
-- The strip shows only once a color's reached it: with none it would be white, a
-- bar that means nothing (seen on a Young Wolf, Forever, 2026-11-18). Gives
-- whether a color went on.
local strips = setmetatable({}, { __mode = "k" })
local stripColored = setmetatable({}, { __mode = "k" })
-- (bar -> true: its fill whitened by a full-color texture, whether or not its
-- strip got a color. Audit 2026-11-22: only a shown strip's bar got its color
-- back, so a plate whose strip never got one stayed white after Sunset.)
local whitened = setmetatable({}, { __mode = "k" })
local STRIP = 2

-- The style theme's own color for a reaction ("hostile", "neutral",
-- "friendly", "friends": friendly players), from its reaction list: nil
-- without one. Neon Coast's sunset coral, gold, mint and cyan.
function ns.ThemeReactionColor(kind)
	local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
	local color = theme and theme.reaction and theme.reaction[kind]
	if color then return color[1], color[2], color[3] end
end

-- A unit's reaction in the theme's colors (nil: no theme list, or the game
-- keeps it secret).
local function ThemeReaction(unit)
	if not unit then return nil end
	local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
	if not (theme and theme.reaction) then return nil end
	local okPlayer, player = pcall(UnitIsPlayer, unit)
	if okPlayer and Known(player) and player then
		local okAttack, attack = pcall(UnitCanAttack, "player", unit)
		if not (okAttack and Known(attack)) then return nil end
		return ns.ThemeReactionColor(attack and "hostile" or "friends")
	end
	local ok, reaction = pcall(UnitReaction, unit, "player")
	if not (ok and Known(reaction) and type(reaction) == "number") then return nil end
	return ns.ThemeReactionColor(reaction <= 3 and "hostile" or reaction == 4 and "neutral" or "friendly")
end
function ns.DressPlateFullColor(bar, on, r, g, b)
	local strip = strips[bar]
	if not on then
		if strip then strip:Hide() end
		whitened[bar] = nil
		return
	end
	if not strip then
		strip = bar:CreateTexture(nil, "OVERLAY", nil, 6)
		strip:SetTexture("Interface\\Buttons\\WHITE8X8")
		strip:SetPoint("BOTTOMLEFT")
		strip:SetPoint("BOTTOMRIGHT")
		strip:SetHeight(STRIP)
		strips[bar] = strip
	end
	local fill = bar:GetStatusBarTexture()
	if fill then pcall(fill.SetVertexColor, fill, 1, 1, 1, 1) end
	whitened[bar] = true
	local colored = false
	if r ~= nil then colored = pcall(strip.SetVertexColor, strip, r, g, b, 1) end
	if colored then stripColored[strip] = true end
	strip:SetShown(stripColored[strip] == true)
	return colored
end

-- A bar's Nameplate Style row Look, over General's (PlateRowLook.lua):
-- [bar] = { texture ("game": the game's fill), border = { kind, size, r, g, b } }.
local overrides = setmetatable({}, { __mode = "k" })

-- The plate theme's texture (nil: the game's) and its border's kind, size
-- and color: General's while it follows General (PlateThemes.lua); a bar's
-- row Look over them (bar: the one asked about).
local function Look(bar)
	local own = bar and overrides[bar]
	-- (A preview's plate can show a theme pointed at, not saved: own.theme.)
	local texture, kind, size, r, g, b = ns.PlateThemeBar(own and own.theme)
	if own then
		if own.texture ~= nil then texture = own.texture ~= "game" and own.texture or nil end
		if own.border then kind, size, r, g, b = unpack(own.border) end
	end
	return texture, kind, size, r, g, b
end

-- The game's fill as it is now, to put back.
local function RememberFill(bar, state)
	local fill = bar:GetStatusBarTexture()
	if not fill then return end
	local atlas = fill.GetAtlas and fill:GetAtlas()
	local file = fill.GetTexture and fill:GetTexture()
	state.atlas = Known(atlas) and atlas or nil
	state.file = Known(file) and file or nil
end

local function Dress(bar)
	local state = states[bar]
	if not state then
		state = {}
		states[bar] = state
	end
	local texture, kind, size, r, g, b = Look(bar)
	busy = true
	if texture then
		if not state.on then RememberFill(bar, state) end
		state.on = ns.SetBarTexture(bar, texture, true) or state.on
	elseif state.on then
		local game = state.atlas or state.file
		if game then
			bar:SetStatusBarTexture(game)
			local fill = bar:GetStatusBarTexture()
			if fill and fill.SetDesaturated then fill:SetDesaturated(false) end
		end
		state.on = false
	end
	busy = false
	state.full = texture and state.on and ns.StyleTextureFull(texture) or false
	ns.DressThemeVeil(bar, texture and "plate" or nil)
	-- (A plate theme's ground behind the fill and its bar shape, PlateThemes.lua.
	-- The shape masks the fill and the ground: the game's own rounding off
	-- the fill first, ns.DressBarShape. Square again once it's left.)
	local own = overrides[bar]
	local shape, ground = ns.PlateThemeExtras(own and own.theme)
	if ground then
		state.ground = state.ground or bar:CreateTexture(nil, "BACKGROUND", nil, -1)
		state.ground:SetAllPoints()
		state.ground:SetColorTexture(ground[1], ground[2], ground[3], ground[4] or 0.7)
		state.ground:Show()
	elseif state.ground then
		state.ground:Hide()
	end
	local back = state.ground or bar.bgTexture
	if back and back.GetParent and (shape or state.shaped) then
		state.shaped = ns.DressBarShape(bar, back, not shape, nil, nil, shape) or nil
	end
	if kind == "line" then
		state.edges = state.edges or ns.MakeStyleEdges(bar)
		ns.DressStyleEdges(state.edges, size, r, g, b, 1, true)
		state.edges:Show()
	elseif state.edges then
		state.edges:Hide()
	end
end

-- A row Look's gradient on a bar's fill: from the color the game (or our
-- row colors) gave it, left to right, to the gradient's. r, g, b: that
-- color, as just set (else read). A secret color is left flat.
local function Shade(bar, r, g, b)
	local state = states[bar]
	local fade = state and state.gradient
	if not fade then return end
	-- (Not given: the color the game last set, else read. WoW Forever reads
	-- a plate bar's color back as white.)
	if r == nil and state.color then r, g, b = unpack(state.color) end
	if r == nil then
		r, g, b = bar:GetStatusBarColor()
		-- (Kept, as Full does: with none kept, a gradient taken off left the bar white. Forever's white reading isn't one.)
		if state.color == nil and Known(r) and Known(g) and Known(b) and r and not (r > 0.99 and g > 0.99 and b > 0.99) then
			state.color = { r, g, b }
		end
	end
	if not (Known(r) and Known(g) and Known(b) and r) then return end
	local fill = bar:GetStatusBarTexture()
	if not (fill and fill.SetGradient and CreateColor) then return end
	-- (Fade's Darker and Lighter (the mock, 2026-11-25): worked out from the bar's own color.)
	local fr, fg, fb = fade[1], fade[2], fade[3]
	if fade.mode == "darker" then
		fr, fg, fb = r * 0.3, g * 0.3, b * 0.3
	elseif fade.mode == "lighter" then
		fr, fg, fb = r + (1 - r) * 0.6, g + (1 - g) * 0.6, b + (1 - b) * 0.6
	end
	pcall(fill.SetGradient, fill, "HORIZONTAL", CreateColor(r, g, b, 1), CreateColor(fr, fg, fb, 1))
end
local colorHooked = setmetatable({}, { __mode = "k" })
local function ColorSet(bar, r, g, b)
	if busy then return end
	-- (Kept: the bar's color as the game set it, for going flat again.)
	local state = states[bar]
	if state and Known(r) and Known(g) and Known(b) and type(r) == "number" then state.color = { r, g, b } end
	Shade(bar, r, g, b)
	if state and state.full and not state.gradient then
		local tr, tg, tb = ThemeReaction(state.unit)
		if tr then
			ns.DressPlateFullColor(bar, true, tr, tg, tb)
			state.stripFrom = "theme's set"
		else
			local ok = ns.DressPlateFullColor(bar, true, r, g, b)
			state.stripFrom = ("game%s %s"):format(Known(r) and "" or " (secret)", ok and "set" or "refused")
		end
	end
end

-- A full-color fill on or off (state.full, from Dress), with the strip in the
-- bar's color: the game's last, else read (WoW Forever reads white: none), else
-- the unit's own reaction color. unit: the plate's, if known.
local function Full(bar, state, unit)
	if not (state.full and not state.gradient) then
		if whitened[bar] or (strips[bar] and strips[bar]:IsShown()) then
			ns.DressPlateFullColor(bar, false)
			local color, fill = state.color, bar:GetStatusBarTexture()
			if color and fill and not state.gradient then pcall(fill.SetVertexColor, fill, color[1], color[2], color[3], 1) end
		end
		return
	end
	if not colorHooked[bar] then
		colorHooked[bar] = true
		hooksecurefunc(bar, "SetStatusBarColor", ColorSet)
	end
	-- (Worked out again for each unit: a plate's reused, and its last unit's
	-- color mustn't stay on the strip.)
	if strips[bar] then stripColored[strips[bar]] = nil end
	-- (The bar's color read, else the unit's own, else the game's last on this
	-- bar: last, as that can be the plate's unit before this one.)
	local r, g, b, from = ThemeReaction(unit)
	if r then from = "theme's" end
	if r == nil then
		local ok, rr, gg, bb = pcall(bar.GetStatusBarColor, bar)
		if ok and Known(rr) and Known(gg) and Known(bb) and rr and not (rr > 0.99 and gg > 0.99 and bb > 0.99) then
			r, g, b, from = rr, gg, bb, "read"
			-- (Kept too: the way back puts state.color on the fill, and the game
			-- may not set the bar's color again before the look's left.)
			state.color = { rr, gg, bb }
		else
			from = ok and (Known(rr) and "read white" or "read secret") or "read error"
		end
	end
	if r == nil and unit and UnitSelectionColor then
		local ok, rr, gg, bb = pcall(UnitSelectionColor, unit)
		if ok then r, g, b = rr, gg, bb end
		from = from .. (ok and (Known(rr) and ", unit's" or ", unit's (secret)") or ", unit's error")
	elseif r == nil then
		from = from .. (unit and ", no UnitSelectionColor" or ", no unit")
	end
	if r == nil and state.color then -- (a secret color's still passed on: the game may take it)
		r, g, b = state.color[1], state.color[2], state.color[3]
		from = from .. ", kept"
	end
	local done = ns.DressPlateFullColor(bar, true, r, g, b)
	state.stripFrom = from .. (done and " set" or r == nil and " none" or " refused")
end

-- A preview's kind of unit for Default's Fade (nil: a real plate, its unit's): its sample's
-- (PlateCopy.lua's ns.SetGamePlateUnit, plate.kind), Not your kill with its Tapped state on.
-- (2026-11-26: a preview has no unit, and PlateKindFade(nil) is the hostile NPCs': a friendly
-- player's or neutral NPC's sample faded as a hostile NPC.)
local PREVIEW_KINDS = { hostile = "hostileNpcs", neutral = "neutralNpcs", friendly = "friendlyNpcs",
	player = "friendlyPlayers", ["enemy player"] = "enemyPlayers", ["friendly player"] = "friendlyPlayers" }
local function PreviewKind(plate)
	if not (plate and plate.gamePlate) then return nil end
	if plate.states and plate.states.tapped then return "tapped" end
	return PREVIEW_KINDS[plate.kind] or "hostileNpcs"
end

local function Gradient(bar, state)
	local own = overrides[bar]
	local fade = own and own.gradient or nil
	-- (No row's: Default's Fade for the unit's kind, Nameplate Style's Colors. A row's own
	-- "off" (false) keeps it flat.)
	-- (A preview: its sample's kind, state.kind, as it has no unit.)
	if fade == nil and (not own or own.gradient == nil) and ns.PlateKindFade then fade = ns.PlateKindFade(state.unit, state.kind) end
	if fade then
		if not colorHooked[bar] then
			colorHooked[bar] = true
			hooksecurefunc(bar, "SetStatusBarColor", ColorSet)
		end
		-- (Its true color, heard by the hook, not one of ours read back.)
		if state.color == nil and state.unitFrame and ns.GameColorsPlateBar then ns.GameColorsPlateBar(state.unitFrame) end
		state.gradient = fade
		Shade(bar)
	elseif state.gradient then
		-- (Flat again: its color set on the fill itself, as the bar's color set
		-- again the same doesn't clear the gradient. The color the game last
		-- set, not the one read back: WoW Forever reads a plate bar's as white,
		-- and that went on the fill, a white bar flashing until the game
		-- painted it again, 2026-11-14. None known: left for the game's next.)
		state.gradient = nil
		local color = state.color
		local fill = bar:GetStatusBarTexture()
		if color and fill then pcall(fill.SetVertexColor, fill, color[1], color[2], color[3], 1) end
	end
end

local function GameSet(bar)
	if busy then return end
	local state = states[bar]
	if not (state and state.on) then return end
	-- (The game's own again, on a plate come back: ours over it, its noted.)
	state.on = false
	pcall(Dress, bar)
	pcall(Shade, bar) -- (a new fill: its gradient again)
	pcall(Full, bar, state, state.unit)
end

local function StylePlate(plate)
	if not plate then return end
	local personal = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
	if plate == personal then return end
	local bar = BarOf(plate)
	if not bar then return end
	local texture, kind = Look(bar)
	local unitFrame = plate.UnitFrame
	local unit = unitFrame and unitFrame.unit
	unit = Known(unit) and unit or nil
	-- (Left quite alone until there's something to do: a look, a row's gradient, or
	-- Default's Fade for this unit's kind; a preview's, its sample's kind.)
	local previewKind = not unit and PreviewKind(plate) or nil
	local kindFade = ns.PlateKindFade and (unit or previewKind) and ns.PlateKindFade(unit, previewKind)
	if not (texture or kind ~= "game" or states[bar] or (overrides[bar] and overrides[bar].gradient) or kindFade) then return end
	if not hooked[bar] then
		hooked[bar] = true
		hooksecurefunc(bar, "SetStatusBarTexture", GameSet)
	end
	Dress(bar)
	-- (Its unit first: Gradient reads Default's Fade by it, a preview's by its kind.)
	states[bar].unit, states[bar].kind, states[bar].unitFrame = unit, previewKind, unitFrame
	Gradient(bar, states[bar])
	Full(bar, states[bar], states[bar].unit)
end

-- (An error isn't swallowed: the log keeps the first of each, for /cine log.)
local logged = {}
local function TryPlate(plate)
	local ok, err = pcall(StylePlate, plate)
	if not ok and not logged[tostring(err)] then
		logged[tostring(err)] = true
		ns.Log("plates", "health style error: " .. tostring(err))
	end
end

-- A plate's row Look (nil: none), from PlateRowLook.lua: its bar dressed again.
function ns.SetPlateBarOverride(plate, look)
	local bar = BarOf(plate)
	if not bar then return end
	if not look and not overrides[bar] then return end
	overrides[bar] = look and { texture = look.texture, border = look.border, gradient = look.gradient } or nil
	TryPlate(plate)
end

-- A preview's plate (PlateCopy.lua's copy of the game's, in a frame standing
-- in for a nameplate): dressed as a real plate is, with this look over the
-- plate theme's (nil: none). Always drawn again: a preview's look changes as
-- a choice is pointed at.
-- theme: a plate theme's key to show in place of the saved one (the page's
-- Theme list, pointed at).
function ns.StylePlateBar(plate, look, theme)
	local bar = BarOf(plate)
	if not bar then return end
	local has = look and (look.texture or look.border or look.gradient ~= nil)
	-- (A row's Fade off (false) kept, as a live plate's (SetPlateBarOverride): "has and
	-- look.gradient or nil" made it nil, and the preview faded as Default's for its kind. 2026-11-26.)
	local gradient
	if has then gradient = look.gradient end
	overrides[bar] = (has or theme) and { texture = has and look.texture or nil, border = has and look.border or nil,
		gradient = gradient, theme = theme } or nil
	TryPlate(plate)
end

-- On but unchanged costs nothing (the user, 2026-12-03: "if I have styling on but everything defaulted
-- to game, that should have no effect on performance"; Core.lua's ns.SettingsGate, Tools/inert-plan.md).
-- Whether any plate's bar gets a look of ours from the settings: the plate theme's (or General's)
-- texture, border, shape or ground, or a kind's Fade. Kept, asked again only once the settings may have
-- changed. Not: no plate added nor woken heard (a row's own Look still comes, PlateRowLook.lua's
-- ns.SetPlateBarOverride), and every bar styled before put back once.
local FADE_KINDS = { "enemyPlayers", "friendlyPlayers", "hostileNpcs", "neutralNpcs", "friendlyNpcs", "tapped" }
local Live, LiveAgain = ns.SettingsGate(function()
	if not ns.db then return false end
	local texture, kind = ns.PlateThemeBar()
	if texture or kind ~= "game" then return true end
	local shape, ground = ns.PlateThemeExtras()
	if shape or ground then return true end
	if ns.PlateKindFade then
		for _, each in ipairs(ns.PLATE_UNIT_KINDS or FADE_KINDS) do
			if ns.PlateKindFade(nil, each) then return true end
		end
	end
	return false
end)
ns.PlateHealthLive = Live -- (the offline matrix, Tools/offline/inertplatestylematrix.lua)

-- (Plates added, heard only while Live; a loading screen and a fight's end only while the game's
-- nameplate Style is held or was: HoldPlateStyle.)
local watcher = CreateFrame("Frame")
local watching = {}
local function Watch(event, on)
	on = on and true or false
	if (watching[event] or false) == on then return end
	watching[event] = on
	pcall(on and watcher.RegisterEvent or watcher.UnregisterEvent, watcher, event)
end
local anyLive = false
local function Rewatch()
	anyLive = Live()
	Watch("NAME_PLATE_UNIT_ADDED", anyLive)
	local db = ns.db
	local hold = (db and db.styleGeneral and db.stylePlate ~= "game") or STYLE_SET.active
	Watch("PLAYER_ENTERING_WORLD", hold)
	Watch("PLAYER_REGEN_ENABLED", hold)
end

function ns.RefreshPlateHealthStyle()
	HoldPlateStyle()
	LiveAgain()
	Rewatch()
	if not (ns.db and C_NamePlate and C_NamePlate.GetNamePlates) then return end
	if anyLive then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do TryPlate(plate) end
		return
	end
	-- (Nothing of the settings': every bar styled before, shown or kept by the game for later, put
	-- back once, a row's own Look kept. Nothing styled: nothing to walk.)
	for bar, state in pairs(states) do
		pcall(Dress, bar)
		pcall(Gradient, bar, state)
		pcall(Full, bar, state, state.unit)
	end
end

-- (A profile loaded, a theme picked, the settings closed: on now, or on before, every plate again.)
ns.Listen("SETTINGS_CHANGED", function()
	if not ns.db then return end
	local was = anyLive
	Rewatch()
	if was or anyLive then ns.RefreshPlateHealthStyle() end
end)

-- Why a plate is as it is, for the log.
local function WhyPlate(plate)
	if not Usable(plate) then return "plate kept from addons" end
	local unitFrame = plate.UnitFrame
	if not Usable(unitFrame) then return "UnitFrame " .. (unitFrame and "kept from addons" or "missing") end
	local container = unitFrame.HealthBarsContainer
	local bar = BarOf(plate)
	if not bar then
		return ("no bar: container %s, its healthBar %s, unitFrame.healthBar %s"):format(tostring(container ~= nil),
			tostring(type(container) == "table" and container.healthBar ~= nil), tostring(unitFrame.healthBar ~= nil))
	end
	local state = states[bar]
	local fill = bar:GetStatusBarTexture()
	local file = fill and fill.GetTexture and fill:GetTexture()
	local atlas = fill and fill.GetAtlas and fill:GetAtlas()
	-- (A full-color fill's strip: where its color came from, and whether it shows.)
	local strip = strips[bar]
	return ("bar: hooked %s, styled %s, edges %s, fill %s, atlas %s, full %s, strip %s (%s)"):format(
		tostring(hooked[bar] == true), tostring(state and state.on or false), tostring(state and state.edges ~= nil or false),
		Known(file) and tostring(file) or "secret", Known(atlas) and tostring(atlas) or "secret",
		tostring(state and state.full or false), strip and (strip:IsShown() and "shown" or "hidden") or "none",
		tostring(state and state.stripFrom or "-"))
end

-- /cine debug plates: what's styled, and what the game keeps from us; each
-- plate's reason in the log. quiet: the log alone (the screenshot run).
function ns.ReportPlateHealthStyle(quiet)
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	local texture, kind = Look()
	local total, styled, kept = 0, 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		total = total + 1
		local okWhy, why = pcall(WhyPlate, plate)
		if total <= 12 then ns.Log("plates", ("health style %d: %s"):format(total, tostring(why) .. (okWhy and "" or " (error)"))) end
		local bar = BarOf(plate)
		if not bar then
			kept = kept + 1
		elseif states[bar] and states[bar].on then
			styled = styled + 1
		end
	end
	local line = ("plate health style: texture %s, border %s, theme %s; %d plates, %d styled, %d kept from addons, in instance %s, style %s (picked %s, held %s)"):format(
		tostring(texture or "game"), tostring(kind), ns.ActiveStyleTheme().key, total, styled, kept,
		tostring((IsInInstance())), tostring(GetCVar("nameplateStyle")), tostring(ns.db and ns.db.stylePlate),
		tostring(STYLE_SET.active or false))
	ns.Log("plates", line)
	if not quiet then ns.Print(line) end
end

-- (A held setting can't change in a fight: tried again as one ends. Logging in: the settings are
-- there now, what's heard worked out once.)
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function(self, event, unit)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent(event)
		LiveAgain()
		HoldPlateStyle()
		Rewatch()
		return
	end
	if event ~= "NAME_PLATE_UNIT_ADDED" then
		HoldPlateStyle()
		Rewatch() -- (let go: no longer heard)
		return
	end
	if not (ns.db and C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
	if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Plate health style plate events") end
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	-- (Showing nothing: dressed as it wakes. PlateSleep.lua.)
	if not ns.PlateAsleep(plate) then TryPlate(plate) end
end)
ns.plateSleep.OnWake(function(plate) if ns.db and Live() then TryPlate(plate) end end)
end) -- (ns.Module "style")
