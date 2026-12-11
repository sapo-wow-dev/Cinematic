-- On but unchanged costs nothing, on the nameplates' cast bars, health bars and aura icons (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-inert-plate-styles.md):
--   python -I Tools/offline/run.py Tools/offline/inertplatestylematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/inertplatestylematrix.lua forever --base <ref>
-- The user, 2026-12-03: "if I have styling on but everything defaulted to game, that should have no
-- effect on performance." The states: Style (off: Enable Style off; inert: on, every look the game's,
-- a fresh install's defaults; changed: one look not the game's; back: changed, a plate styled, then
-- that look back to the game's), which look (cast: the nameplates' cast bar fill Flat; health: plate
-- theme Clean; auras: Debuff numbers off), what happens (added: a plate comes, then the game refreshes
-- its debuffs; cast: a plate already up starts a cast, the game setting its bar's fill and color and
-- its event firing, then its debuffs refreshed). The client.
-- Each cell, what it costs: hooks on the plate's cast bar / health bar / aura frame (hooks can't be taken
-- off: one put on while a look was changed stays, returning first after), our writes to the plate's
-- bars as it happened (a full restyle is about 25), events our three files hear (cast/health/layout);
-- and what's seen: the cast fill, the health fill, the debuff icon's numbers.
-- The rule: inert costs what off costs (no hooks, no writes, no events beyond Layout's own); changed
-- costs what it needs and shows ours; back shows the game's, writes nothing more, hears nothing more.

local client = arg and arg[1] or "forever"
local parts = dofile("Tools/offline/gameplate_parts.lua")(function() end)

-- (Hooks counted per thing hooked, and frames by the file that made them.)
local hookCount = setmetatable({}, { __mode = "k" })
local made = {} -- { frame, file }
local OURS = { "PlateCastStyle", "PlateHealthStyle", "PlateLayout" }
-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	issecretvalue = function() return false end
	parts.Install()
	CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl[name]
		hookCount[tbl] = (hookCount[tbl] or 0) + 1
		rawset(tbl, name, function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end)
	end
	local real = CreateFrame
	CreateFrame = function(...)
		local frame = real(...)
		-- (The addon wraps CreateFrame too (Checks.lua...): its caller a few levels up.)
		for level = 2, 6 do
			local info = debug.getinfo(level, "S")
			local source = info and info.source or ""
			local mine
			for _, file in ipairs(OURS) do
				if source:find(file .. ".lua", 1, true) then mine = file end
			end
			if mine then
				made[#made + 1] = { frame, mine }
				break
			end
		end
		return frame
	end
end)
-- luacheck: pop
local db = ns.db
-- (Nameplates' own switch, the plate looks' feature since 813c496b: off on a fresh
-- install till a profile's picked.)
db.handlePlates = true

-- The plate: the game's template's parts, its cast bar given a fill as the health bar's.
local GAME_CAST, GAME_HEALTH = "ui-castingbar-filling-standard", "game-health"
local gameCall = false -- (the next write is the game's own: not counted)
local writes = 0
local COUNTED = { "SetStatusBarTexture", "SetStatusBarColor", "SetAlpha", "SetShown", "Show", "Hide", "SetPoint",
	"ClearAllPoints", "SetWidth", "SetHeight", "SetSize", "SetFont", "SetFontObject", "SetTextColor", "SetShadowOffset",
	"SetShadowColor", "SetVertexColor", "SetTexture", "SetDesaturated", "SetGradient", "SetAtlas" }
local function Count(object)
	for _, method in ipairs(COUNTED) do
		local orig = object[method]
		if type(orig) == "function" then
			rawset(object, method, function(...)
				if gameCall then gameCall = false else writes = writes + 1 end
				return orig(...)
			end)
		end
	end
	local hook = object.HookScript
	rawset(object, "HookScript", function(self, ...)
		hookCount[self] = (hookCount[self] or 0) + 1
		return hook(self, ...)
	end)
end
local function Game(object, method, ...)
	gameCall = true
	object[method](object, ...)
	gameCall = false
end

local plateNow
local function NewPlate()
	local copy = CreateFrame("Frame", nil, UIParent)
	parts.Parts(copy)
	local plate = CreateFrame("Frame", nil, UIParent)
	plate.UnitFrame, copy.unit = copy, "nameplate1"
	local cast = copy.CastBarsContainer.castBar
	local fill = cast:CreateTexture()
	fill.GetAtlas = function(self) return self._atlas end
	fill.GetTexture = function(self) return self._file or self._atlas end
	rawset(cast, "GetStatusBarTexture", function() return fill end)
	rawset(cast, "SetStatusBarTexture", function(_, texture)
		if type(texture) == "string" and not texture:find("\\", 1, true) then fill._atlas, fill._file = texture, nil
		else fill._atlas, fill._file = nil, texture end
	end)
	rawset(cast, "SetStatusBarColor", function(self, r, g, b) self._color = { r, g, b } end)
	cast.unit = "nameplate1"
	local health = copy.HealthBarsContainer.healthBar
	for _, object in ipairs({ cast, fill, cast.Icon, cast.BorderShield, cast.Text, cast.ImportantCastIndicator,
		cast.CastTargetIndicator, health, health:GetStatusBarTexture(), copy.AurasFrame }) do
		Count(object)
	end
	Game(cast, "SetStatusBarTexture", GAME_CAST)
	Game(health, "SetStatusBarTexture", GAME_HEALTH)
	plateNow = plate
	return plate, cast, health
end
rawset(_G, "C_NamePlate", setmetatable({
	GetNamePlateForUnit = function(unit) return unit ~= "player" and plateNow or nil end,
	GetNamePlates = function() return { plateNow } end,
}, { __index = C_NamePlate }))

-- The settings: a fresh install's (every look the game's), Style on or off, and one look changed.
-- (Every page switch over the three on, as a fresh install has them; Enable Style is the state's.)
for _, key in ipairs({ "plateCastStyle", "handlePlateStyle", "plateLayout" }) do
	local switch = key
	while switch do
		db[switch] = true
		switch = ns.PageSwitchOf and ns.PageSwitchOf(switch)
	end
end
local base = {}
local LOOK_KEYS = { "styleGeneral", "plateCastFill", "plateTheme", "plateAuraNumbers" }
for _, key in ipairs(LOOK_KEYS) do base[key] = db[key] end
base.plateCastFill, base.plateTheme, base.plateAuraNumbers = "general", "main", true
db.styleTexture, db.styleBorder = "game", "game" -- (General at the game's: "general" follows it there)
local CHANGE = { cast = { plateCastFill = "flat" }, health = { plateTheme = "clean" }, auras = { plateAuraNumbers = false },
	layout = {} }
local function Settings(on, look)
	for _, key in ipairs(LOOK_KEYS) do db[key] = base[key] end
	db.styleGeneral = on
	for key, value in pairs(look and CHANGE[look] or {}) do db[key] = value end
	-- (Layout: All plates balanced on their unit, a layout that moves something (WoW Forever's alone).)
	db.plateLayoutData = look == "layout" and { all = { center = "balanced" } } or nil
	-- (Written by hand: every kept answer asked again, and each part's own refresh, as a page's row does.)
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
	ns.RefreshPlateCastStyle()
	ns.RefreshPlateHealthStyle()
	if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
end

-- The game: a plate added; a cast on it; its debuffs refreshed (an icon with numbers).
local function Added()
	wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
end
local function Cast(cast)
	Game(cast, "SetStatusBarTexture", GAME_CAST)
	Game(cast, "SetStatusBarColor", 1, 0.7, 0)
	cast.casting = true
	Game(cast, "Show")
	local onEvent = cast:GetScript("OnEvent")
	if onEvent then onEvent(cast, "UNIT_SPELLCAST_START", "nameplate1") end
	local onUpdate = cast:GetScript("OnUpdate")
	if onUpdate then onUpdate(cast, 0.02) end
end
local icon
local function Auras(plate)
	local auras = plate.UnitFrame.AurasFrame
	for _, kid in ipairs({ auras.DebuffListFrame:GetChildren() }) do kid:Hide() end
	auras:RefreshList(auras.DebuffListFrame, { { duration = 10, expirationTime = 20 } })
	local kids = { auras.DebuffListFrame:GetChildren() }
	icon = kids[#kids]
	icon.Icon = icon:CreateTexture()
	icon.CountFrame = { Count = icon:CreateFontString() }
	icon.Cooldown.SetHideCountdownNumbers = function(self, on) self.hidden = on end
	-- (The game lays the list out after filling it: as the hook hears it, again now the icon's whole.)
	auras:RefreshList(auras.DebuffListFrame, {})
end

-- (How often each part's work ran as it happened: the cast bar's Apply (it reads the border once), the
-- health bar's look (the plate theme read once a plate), the aura icons' look (run guarded).)
local runs = { cast = 0, health = 0, auras = 0 }
do
	local border, themeBar, guard = ns.StyleBorder, ns.PlateThemeBar, ns.Guard
	ns.StyleBorder = function(look, key, ...)
		if key == "plateCastBorder" then runs.cast = runs.cast + 1 end
		return border(look, key, ...)
	end
	ns.PlateThemeBar = function(...)
		runs.health = runs.health + 1
		return themeBar(...)
	end
	ns.Guard = function(fn, ...)
		if fn == ns.PlateAuraLook then runs.auras = runs.auras + 1 end
		return guard(fn, ...)
	end
end

local function Events()
	local counts = {}
	for _, file in ipairs(OURS) do counts[file] = 0 end
	for _, entry in ipairs(made) do
		for _ in pairs(rawget(entry[1], "_events") or {}) do counts[entry[2]] = counts[entry[2]] + 1 end
	end
	return ("%d/%d/%d"):format(counts.PlateCastStyle, counts.PlateHealthStyle, counts.PlateLayout)
end

local function Fill(texture, game)
	local now = texture and (texture._atlas or texture._file)
	return now == game and "game" or (now and "ours" or "none")
end

-- What's right, cell by cell.
-- (Off: nothing of ours, Layout's three events (plates added, CVars, loading screens) too.)
local OFF = "hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown"
local pins = {
	{ "", OFF },
	-- (Inert: what off costs, the game's look.)
	{ "style=inert", OFF },
	-- (Changed: that look's hooks, runs and writes, its events, ours seen. The cast bar: hooked as the plate
	-- comes, restyled as it comes and on the cast's texture and event; plates added heard. The aura look:
	-- Layout's three events heard, for the plates' lists hooked as they come.)
	{ "style=changed look=cast event=added", "hooks=5/0/0 runs=1/0/0 writes=2 events=1/0/0 ; cast=ours health=game numbers=shown" },
	-- (runs 2 -> 1, 2026-12-04, the user OK'd /perf fix 2: the game's own fill set only puts ours back,
	-- the bar's OnEvent restyles it; was restyled for both, ~6 KB each.)
	{ "style=changed look=cast event=cast", "hooks=5/0/0 runs=1/0/0 writes=5 events=1/0/0 ; cast=ours health=game numbers=shown" },
	{ "style=changed look=health event=added", "hooks=0/1/0 runs=0/2/0 writes=1 events=0/1/0 ; cast=game health=ours numbers=shown" },
	{ "style=changed look=health event=cast", "hooks=0/1/0 runs=0/0/0 writes=0 events=0/1/0 ; cast=game health=ours numbers=shown" },
	{ "style=changed look=auras", "hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/3 ; cast=game health=game numbers=hidden" },
	-- (Back: the game's look; what was hooked stays hooked, returning first: nothing run, written or
	-- heard. The aura hook's look runs and returns at its own first check, nothing of ours left.)
	{ "style=back look=cast", "hooks=5/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown" },
	{ "style=back look=health", "hooks=0/1/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown" },
	{ "style=back look=auras", "hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/0 ; cast=game health=game numbers=shown" },
	-- (A layout (WoW Forever's alone; on retail every layout cell is off's): Layout's three events heard,
	-- its own hooks on the cast bar and the aura list as the plate's laid out; the aura look run as the
	-- plate's laid out, not on the cast. Back: its hooks stay, nothing run or heard.)
	{ "client=forever style=changed look=layout event=added", "hooks=3/0/1 runs=0/0/5 writes=0 events=0/0/3 ; cast=game health=game numbers=shown" },
	{ "client=forever style=changed look=layout event=cast", "hooks=3/0/1 runs=0/0/0 writes=0 events=0/0/3 ; cast=game health=game numbers=shown" },
	{ "client=forever style=back look=layout", "hooks=3/0/1 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown" },
}

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "inert-plate-styles-" .. client, -- (by client: a layout is WoW Forever's alone)
	fixed = { client = client },
	dims = {
		{ "style", { "off", "inert", "changed", "back" } },
		{ "look", { "cast", "health", "auras", "layout" } },
		{ "event", { "added", "cast" } },
	},
	cell = function(c)
		local plate, cast, health = NewPlate()
		if c.style == "back" then
			Settings(true, c.look)
			Added()
			Cast(cast)
			Auras(plate)
		end
		Settings(c.style ~= "off", c.style == "changed" and c.look or nil)
		if c.event == "cast" then Added() end
		writes = 0
		for key in pairs(runs) do runs[key] = 0 end
		if c.event == "added" then Added() else Cast(cast) end
		Auras(plate)
		local counted = writes
		local hooks = ("%d/%d/%d"):format(hookCount[cast] or 0, hookCount[health] or 0,
			hookCount[plate.UnitFrame.AurasFrame] or 0)
		local numbers = icon and icon.Cooldown.hidden and "hidden" or "shown"
		return ("hooks=%s runs=%d/%d/%d writes=%d events=%s ; cast=%s health=%s numbers=%s"):format(hooks, runs.cast,
			runs.health, runs.auras, counted, Events(),
			Fill(cast:GetStatusBarTexture(), GAME_CAST), Fill(health:GetStatusBarTexture(), GAME_HEALTH), numbers)
	end,
	pins = pins,
})
