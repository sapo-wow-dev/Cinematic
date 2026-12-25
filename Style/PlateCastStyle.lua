-- The Style hub's Cast bars page: how the cast bars look, on nameplates,
-- yours (and your pet's), your target's and focus's, and the bosses' and
-- arena enemies'. The game's own bars are restyled where they are (each
-- change put back on as the game sets its own again, on each cast): their
-- fill and its colors by what's cast (a cast, a channel, one that can't be
-- interrupted, one that was), a dark ground behind, a border, the spell's
-- icon, shield and spark, and the spell's name in a font of your own, with
-- the seconds left at the end. A Default row, and a row for each kind of bar
-- whose "These bars" dropdown picks its look: the game's (plateCastOn_<BAR>
-- off; not the nameplates'), the Default row's, or its own copy of each
-- setting (plateCastOwn_<BAR>, <key>_<BAR>). The bars past the nameplates'
-- start with the game's look, and keep
-- the game's size (yours is sized in Edit Mode). Whether the nameplates'
-- show (in CineMode): the Nameplates page's Plate parts grid. A preview at
-- the top, drawn by the same code as the real ones.

local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Style/PlateCastStyle.lua")
-- (The settings each kind of bar has a copy of, and the profiles' default for the nameplates'
-- copy: data, so above Style's code.)
-- The look's own settings (each kind of bar has its copy: BAR_KEYS).
local PRESET_KEYS = { "plateCastWidth", "plateCastHeight", "plateCastFill", "plateCastBack", "plateCastBorder", "plateCastSpark", "plateCastIcon", "plateCastIconSize",
	"plateCastShield", "plateCastImportant", "plateCastTarget", "plateCastText", "plateCastFont", "plateCastTextSize", "plateCastOutline", "plateCastShadow", "plateCastTextColor", "plateCastTextR", "plateCastTextG", "plateCastTextB",
	"plateCastTimer" }
local COLOR_KEYS = {
	cast = { "plateCastR", "plateCastG", "plateCastB" },
	channel = { "plateCastChannelR", "plateCastChannelG", "plateCastChannelB" },
	locked = { "plateCastLockedR", "plateCastLockedG", "plateCastLockedB" },
	stop = { "plateCastStopR", "plateCastStopG", "plateCastStopB" },
}
-- The settings each kind of bar has a copy of.
local BAR_KEYS = { "plateCastBorderSize", "plateCastBorderR", "plateCastBorderG", "plateCastBorderB" }
for _, key in ipairs(PRESET_KEYS) do BAR_KEYS[#BAR_KEYS + 1] = key end
for _, keys in pairs(COLOR_KEYS) do
	for _, key in ipairs(keys) do BAR_KEYS[#BAR_KEYS + 1] = key end
end
local OWN_KEY = {}
for _, key in ipairs(BAR_KEYS) do OWN_KEY[key] = true end
-- The nameplates' own copy of a setting's default for profiles, sharing and backups (Core's
-- MarkRowDefault): Default's default, so one of its kind is kept and a shared one comes in;
-- nil for any other key. (2026-11-26: with no default of their own (above), a profile switch
-- left them behind and carried them into the next profile, an export left them out, an older
-- string's were skipped "from a newer Cinematic", and Profiles' "(changed)" missed them.)
-- (Above Style's code since 2026-12-16: with Style left out, a profile switch left them behind
-- too. Their defaults are Modules.lua's copy then. Card Tools/audits/2026-12-16-ct-cast-profiles.md.)
function ns.CastPlateDefault(key)
	if type(key) ~= "string" or key:sub(-6) ~= "_PLATE" then return nil end
	local base = key:sub(1, -7)
	if not OWN_KEY[base] then return nil end
	return ns.DEFAULTS[base]
end

ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.plateCastStyle = true
DEFAULTS.unitCastStyle = true -- (the unit frames' cast bars' page, its own since 2026-11-17)
DEFAULTS.playerCastStyle = true -- (your cast bar's page: Your Cast Bar, its own tab since 2026-11-20)
DEFAULTS.plateCastWidth = 1        -- times the game's, about its middle
DEFAULTS.plateCastHeight = 1       -- times the game's, its top kept
DEFAULTS.plateCastPlayerWidth = 1  -- your cast bar's width, times the game's (the You tab, with its own look)
DEFAULTS.plateCastPlayerWidthUnit = "pct" -- ...or "px": plateCastPlayerWidthPx pixels on screen
DEFAULTS.plateCastPlayerWidthPx = 0
DEFAULTS.plateCastFill = "general" -- the fill: "game" (its own, and its colors) or a texture (general: General's)
DEFAULTS.plateCastR, DEFAULTS.plateCastG, DEFAULTS.plateCastB = 1, 0.7, 0                       -- a cast
DEFAULTS.plateCastChannelR, DEFAULTS.plateCastChannelG, DEFAULTS.plateCastChannelB = 0.25, 0.75, 0.35 -- a channel
DEFAULTS.plateCastLockedR, DEFAULTS.plateCastLockedG, DEFAULTS.plateCastLockedB = 0.6, 0.6, 0.65  -- can't be interrupted
DEFAULTS.plateCastStopR, DEFAULTS.plateCastStopG, DEFAULTS.plateCastStopB = 0.85, 0.15, 0.1     -- interrupted
DEFAULTS.plateCastBack = 0.6        -- the dark ground behind our fill, 0 to 1
DEFAULTS.plateCastBorder = "general" -- "game", "none", "thin", "thick", "custom" (general: General's)
DEFAULTS.plateCastSpark = true
DEFAULTS.plateCastIcon = true
DEFAULTS.plateCastIconSize = 1      -- the icon under the bar, times the game's
DEFAULTS.plateCastShield = true     -- the game's shield on casts that can't be interrupted
DEFAULTS.plateCastImportant = true  -- the game's mark on important casts
DEFAULTS.plateCastTarget = true     -- the game's who it's cast at (its mark and name)
DEFAULTS.plateCastText = true       -- the spell's name
DEFAULTS.plateCastFont = "general" -- QUEST_ITEM_FONTS (QuestItemButton.lua; general: General's)
DEFAULTS.plateCastTextSize = 1      -- times the game's size
DEFAULTS.plateCastOutline = "general" -- "game", "none", "thin" or "thick" (general: General's)
DEFAULTS.plateCastTextColor = "game" -- its text's color: "game" or "custom" (ns.SetTextColorOf)
DEFAULTS.plateCastTextR, DEFAULTS.plateCastTextG, DEFAULTS.plateCastTextB = 1, 1, 1
DEFAULTS.plateCastShadow = "general" -- "game", "on" or "none" (ns.SetTextShadow; general: General's)
DEFAULTS.plateCastTimer = false     -- the seconds left at the bar's right end
-- Your cast bar's Quick rows (the Your Cast Bar tab, 2026-12-09), over whatever look it has, the game's
-- too: where the spell's name is ("game": the game's spot, "inbar", "above", "hidden"), lined up in the
-- bar at its "center" or "left", and the seconds left at its right end. (PlayerQuick, below.)
DEFAULTS.playerCastName = "game"
DEFAULTS.playerCastNameAlign = "center"
DEFAULTS.playerCastTimer = false
-- Its themes (the user 2026-12-09: "make a cinematic theme and have that theme put the spell name in the
-- bar", as Nameplate Quick's): a value for each Quick row, left out = its default. The one picked kept;
-- edited while a row differs from it (CastQuickThemeNow).
DEFAULTS.playerCastQuickTheme = "game"
local QUICK_KEYS = { "playerCastName", "playerCastNameAlign", "playerCastTimer" }
local QUICK_THEMES = {
	{ key = "game", name = L["The game's"], values = {} },
	{ key = "cinematic", name = "Cinematic", values = { playerCastName = "inbar" } },
}
ns.CAST_QUICK_THEMES = QUICK_THEMES -- (the tests read them)


local FILLS = {
	flat = "Interface\\Buttons\\WHITE8X8",
	smooth = "Interface\\TargetingFrame\\UI-StatusBar",
	raid = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
}
-- (Any other of the Style pages' textures that's a file: ns.StyleTexturePath.
-- An atlas isn't: the game's fill shows for it.)
setmetatable(FILLS, { __index = function(_, value)
	if not ns.StyleTexturePath then return end
	local path, atlas = ns.StyleTexturePath(value)
	if path and not atlas then return path end
end })
-- (The game's own: none, as a plain false, so the most common read never calls the lookup above.
-- Read FILLS[x] as a yes or no, never against nil. Inert audit 2026-12-03.)
rawset(FILLS, "game", false)
local OUTLINE_LEVEL = { none = 0, thin = 1, thick = 2 }
-- The game's art on the bar our border and ground stand in for (not every
-- client has each), and the parts with a tickbox of their own.
local BORDER_ART = { "Border", "TextBorder" }

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end

local function Usable(region)
	return type(region) == "table" and region.SetAlpha and ns.Reachable(region)
end

-- [bar] = what's ours on it: its ground, border, overlay and timer, the
-- game's alphas for what's hidden, its fill and color as the game last set
-- them, the font it had, and what was last put on.
local states = setmetatable({}, { __mode = "k" })
local busy = false -- (while we set the bar: not the game setting its own)

local function State(bar)
	local state = states[bar]
	if not state then
		state = { hidden = {} }
		states[bar] = state
	end
	return state
end

-- A part of the game's shown (its own alpha back) or hidden (alpha 0).
local function ShowPart(state, region, shown)
	if not Usable(region) then
		return
	end
	local hidden = state.hidden
	if not shown then
		if hidden[region] == nil then
			local alpha = region:GetAlpha()
			hidden[region] = type(alpha) == "number" and Known(alpha) and alpha or 1
		end
		region:SetAlpha(0)
	elseif hidden[region] ~= nil then
		region:SetAlpha(hidden[region])
		hidden[region] = nil
	end
end

-- What the bar shows now: "cast", "channel", "locked" (can't be
-- interrupted) or "stop" (interrupted), and the can't-be-interrupted answer
-- when the game keeps it secret (then "cast" or "channel", the overlay
-- showing by it).
local function UnitLocked(bar)
	local unit = bar.unit
	if type(unit) ~= "string" then
		return nil
	end
	local ok, name, _, _, _, _, _, _, locked = pcall(UnitCastingInfo, unit)
	if ok and type(name) ~= "nil" then
		return locked
	end
	local okChannel, channel, _, _, _, _, _, channelLocked = pcall(UnitChannelInfo, unit)
	if okChannel and type(channel) ~= "nil" then
		return channelLocked
	end
	return nil
end

local function CastKind(bar)
	local kind = bar.barType
	if not (type(kind) == "string" and Known(kind)) then
		kind = nil
	elseif kind == "interrupted" then
		return "stop"
	elseif kind == "uninterruptable" or kind == "uninterruptible" then
		return "locked"
	end
	local base = (ns.Flag(bar.channeling) or ns.Flag(bar.reverseChanneling) or kind == "channel") and "channel"
		or "cast"
	local locked = bar.notInterruptible
	if locked == nil then
		locked = UnitLocked(bar)
	end
	if not Known(locked) then
		return base, locked
	end
	return locked and "locked" or base
end

local function Rgb(look, kind)
	local keys = COLOR_KEYS[kind]
	return look[keys[1]], look[keys[2]], look[keys[3]]
end

-- Each kind of bar (its id, as the settings name it, and its tab's name).
local BARS = {
	{ "PLATE", "Nameplates" },
	{ "PLAYER", "You" },
	{ "TARGET", "Target & focus" },
	{ "BOSS", "Boss & arena" },
}
-- Each copies BAR_KEYS (above Style's code; Default's are the plain keys), starting
-- as Default's; the shared ones (General's) shared under each's name too.
for _, info in ipairs(BARS) do
	local id = info[1]
	DEFAULTS["plateCastOwn_" .. id] = false
	DEFAULTS["plateCastGameAs_" .. id] = false -- (the other kind's game look: GameAs)
	if id ~= "PLATE" then DEFAULTS["plateCastOn_" .. id] = false end
	if id == "PLAYER" or id == "TARGET" then DEFAULTS["plateCastFrame_" .. id] = false end -- (the unit frame's look: FrameLooked)
	for _, key in ipairs(BAR_KEYS) do
		-- (The nameplates': no default of their own, empty means Default's: View.)
		if id ~= "PLATE" then DEFAULTS[key .. "_" .. id] = DEFAULTS[key] end
		local entry = ns.SHARED_STYLE[key]
		-- (Not the nameplates': each of theirs follows Default's till set (View); shared, a theme
		-- picked wrote every one of them, set them all, and the following stopped. 2026-11-26.)
		if entry and id ~= "PLATE" then
			ns.SHARED_STYLE[key .. "_" .. id] = entry.follows
				and { kind = entry.kind, follows = entry.follows .. "_" .. id } or entry
		end
	end
end

-- Whether a kind of bar is restyled: the page on, and for any but the
-- nameplates', its tab's Restyle these bars ticked. (db: the settings to
-- ask, for the options' tests.)
-- (Each page's bars by their own switch since 2026-11-17: the nameplates'
-- plateCastStyle (under the Nameplates style icon), the unit frames'
-- unitCastStyle (under the Unit Frames style icon). Their shared Default
-- look is either's while it's on.)
local function SwitchFor(id)
	if id == nil then
		return (ns.StyleOn("unitCastStyle") or not ns.StyleOn("plateCastStyle")) and "unitCastStyle" or "plateCastStyle"
	end
	if id == "PLAYER" then return "playerCastStyle" end
	return id == "PLATE" and "plateCastStyle" or "unitCastStyle"
end
local function Active(id, db)
	db = db or ns.db
	return ns.StyleOn(SwitchFor(id), db) and (id == "PLATE" or (db and db["plateCastOn_" .. id])) and true
		or false
end

-- A kind of bar's look (id nil: the Default tab's): its own settings while
-- its "Use default settings" is unticked, else Default's; each through the
-- Style pages' look (General's, and the game's with the page or General off).
local views = {}
local typeViews = {} -- [a kind of nameplate] = the nameplates' view with that kind's own values first (PlateTypes.lua)
-- (Yours and your target's can take their unit frame's look instead, its
-- fill, font and border: FRAME_LOOK, the rest Default's. Their border and
-- background are then the frame's own, drawn by UnitStyle.lua: ours off.)
local OUTLINE_NAMES = { [0] = "none", [1] = "thin", [2] = "thick" }
local FRAME_LOOK = {
	plateCastFill = function(frame) return frame.ufTexture end,
	plateCastBorder = function(frame) return frame.ufBorder == "game" and "game" or "none" end,
	plateCastBack = function() return 0 end,
	plateCastFont = function(frame) return frame.ufFont end,
	plateCastOutline = function(frame) return OUTLINE_NAMES[tonumber(frame.ufOutline)] or "game" end,
	plateCastShadow = function(frame) return frame.ufShadow end,
}
local FRAME_IDS = { PLAYER = true, TARGET = true }
-- (The cast editor's (Style/Studio/Frames/CombatBand.lua) ways in: it asked for these and
-- nothing gave them, so on the Cast Bars tab every setting stayed greyed and Look from
-- empty, run qb407 2026-11-25.)
ns.CastSwitchFor, ns.CastActive = SwitchFor, Active
function ns.CastFillOurs(fill)
	if ns.IsGeneralStyle and ns.IsGeneralStyle(fill) then fill = ns.GeneralStyleValue("plateCastFill") end
	return FILLS[fill] and true or false
end
local function FrameLooked(id, db)
	db = db or ns.db
	return FRAME_IDS[id] and db and db["plateCastFrame_" .. id] and Active(id, db) and ns.UnitFrameLook and true
		or false
end
local function View(id, plateType)
	local from, slot = views, id or "DEFAULT"
	if plateType then from, slot = typeViews, plateType end
	local view = from[slot]
	if not view then
		view = setmetatable({}, { __index = function(_, key)
			local look = ns.StyleLook(SwitchFor(id))
			local db = ns.db
			if plateType and OWN_KEY[key] and db and ns.StyleOn(SwitchFor(id)) then
				local own = ns.PlateTypeOwn(plateType, key)
				if own ~= nil then
					if ns.IsGeneralStyle and ns.IsGeneralStyle(own) and ns.GeneralStyleValue then
						return ns.GeneralStyleValue(key)
					end
					return own
				end
			end
			if FRAME_LOOK[key] and FrameLooked(id, db) then
				local value = FRAME_LOOK[key](ns.UnitFrameLook(id))
				if value ~= nil then return value end
			end
			-- (The nameplates': each setting its own where set, else Default's, the user 2026-11-25
			-- ("it locks everything"). The other kinds: all their own or all Default's, as before.)
			if id == "PLATE" and OWN_KEY[key] and db and ns.StyleOn(SwitchFor(id)) then
				local mine = db[key .. "_PLATE"]
				-- ("general" of their own: General's, as Default's goes there too)
				if mine ~= nil and not (ns.IsGeneralStyle and ns.IsGeneralStyle(mine)) then return look[key .. "_PLATE"] end
				return look[key]
			end
			if id and OWN_KEY[key] and db and ns.StyleOn(SwitchFor(id)) and db["plateCastOwn_" .. id] then
				return look[key .. "_" .. id]
			end
			return look[key]
		end })
		from[slot] = view
	end
	return view
end

-- A kind of bar in the other kind's game look (These bars' third pick,
-- 2026-11-19, user): the nameplates' as the unit frames' bars look in the
-- game ("unit"), the unit frames' as the nameplates' do ("plate"). nil
-- otherwise. Drawn on the bar by DressAs.
local function GameAs(id, db)
	db = db or ns.db
	if not (id and db and db["plateCastGameAs_" .. id] and Active(id, db)) then return nil end
	return id == "PLATE" and "unit" or "plate"
end
-- (Its look: the game's own settings, and which game look to dress it in.)
local asLooks = {}
local function AsLook(which)
	if not asLooks[which] then
		asLooks[which] = setmetatable({ plateCastGameAs = which }, { __index = function(_, key)
			return ns.StyleLook("plateCastStyle", true)[key]
		end })
	end
	return asLooks[which]
end

-- The look a kind of bar gets now: the game's while it isn't restyled.
-- (plateType: a nameplate's kind with values of its own, PlateTypes.lua; nil: none.)
local function Look(id, plateType)
	if id and not Active(id) then
		return ns.StyleLook("plateCastStyle", true)
	end
	local as = GameAs(id)
	if as then return AsLook(as) end
	return View(id, plateType)
end

function ns.PlateCastLook(plateType)
	return Look("PLATE", plateType)
end
-- (A nameplate's cast bar's look, by its plate's kind. [bar] = plate, as last dressed.)
local barPlates = setmetatable({}, { __mode = "kv" })
local function PlateBarLook(bar)
	return Look("PLATE", ns.PlateTypeOf and ns.PlateTypeOf(barPlates[bar]) or nil)
end

-- A part of the game's bar: by its key, or (the classic clients' older
-- bars) by its name, <bar's name><part>.
local function Part(bar, field)
	local part = bar[field]
	if part == nil and bar.GetName then
		local name = bar:GetName()
		part = type(name) == "string" and _G[name .. field] or nil
	end
	return part
end

-- Our pieces on a bar, made the first time it needs them.
local function Ground(bar, state)
	if not state.ground then
		state.ground = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
		state.ground:SetAllPoints()
		state.ground:SetColorTexture(0, 0, 0, 1)
	end
	return state.ground
end

-- A frame of 1-wide lines just outside around (r, g, b, a).
local LINES = {
	{ "TOPLEFT", -1, 1, "TOPRIGHT", 1, 1 }, { "BOTTOMLEFT", -1, -1, "BOTTOMRIGHT", 1, -1 },
	{ "TOPLEFT", -1, 1, "BOTTOMLEFT", -1, -1 }, { "TOPRIGHT", 1, 1, "BOTTOMRIGHT", 1, -1 },
}
local function Lines(around, r, g, b, a)
	local frame = CreateFrame("Frame", nil, around)
	frame:SetAllPoints()
	frame:SetFrameLevel(around:GetFrameLevel() + 2)
	for i, line in ipairs(LINES) do
		local texture = frame:CreateTexture(nil, "OVERLAY")
		texture:SetColorTexture(r, g, b, a)
		texture:SetPoint(line[1], around, line[1], line[2], line[3])
		texture:SetPoint(line[4], around, line[4], line[5], line[6])
		if i <= 2 then texture:SetHeight(1) else texture:SetWidth(1) end
	end
	return frame
end

local function Edge(bar, state)
	if not state.edge then
		state.edge = ns.MakeStyleEdges(bar)
	end
	return state.edge
end

-- The fill again in the can't-be-interrupted color, over the game's, showing
-- by an answer the game keeps secret (SetAlphaFromBoolean takes those).
local function Overlay(bar, state, fill)
	if not state.overlay then
		state.overlay = bar:CreateTexture(nil, "ARTWORK", nil, 7)
	end
	local overlay = state.overlay
	overlay:ClearAllPoints()
	overlay:SetAllPoints(fill)
	return overlay
end

local function Timer(bar, state)
	if not state.timer then
		local timer = bar:CreateFontString(nil, "OVERLAY")
		local text = Part(bar, "Text")
		-- (the game's font, not ours if the name has it already)
		local own = state.fonts and state.fonts.text
		local object = own and own.object or (Usable(text) and text.GetFontObject and text:GetFontObject())
		timer:SetFontObject(object or "GameFontHighlightSmall")
		timer:SetPoint("RIGHT", bar, "RIGHT", -2, 0)
		timer:SetJustifyH("RIGHT")
		state.timer = timer
	end
	return state.timer
end

-- The spell name's (and the timer's) font: the game's, or ours over it (a
-- family, so every alphabet's letters show: ns.SetPlateNameFont).
local function FontFile(look)
	return ns.StyleFontFile(look.plateCastFont)
end

-- (Its size: the page's Text size, the timer's times the bar's height too,
-- as it's on the bar.)
local function SetFontOnly(state, text, look, which)
	local scale = (look.plateCastTextSize or 1) * (which == "timer" and look.plateCastHeight or 1)
	local wanted = look.plateCastFont ~= "game" or look.plateCastOutline ~= "game"
		or math.abs(scale - 1) > 0.001
	local fonts = state.fonts or {}
	state.fonts = fonts
	local own = fonts[which]
	if not wanted then
		if own and own.ours then
			if own.object then
				text:SetFontObject(own.object)
			elseif own.file then
				pcall(text.SetFont, text, own.file, own.size, own.flags)
			end
			pcall(function() text:SetText(text:GetText()) end)
			own.ours, own.key = false, nil
		end
		return
	end
	if not own then
		local file, size, flags = text:GetFont()
		own = { object = text:GetFontObject(), file = file, size = size, flags = flags }
		fonts[which] = own
	end
	if not (own.file and own.size) then
		return
	end
	local flags = own.flags or ""
	if look.plateCastOutline ~= "game" then
		flags = ns.OutlinedFlags(flags, OUTLINE_LEVEL[look.plateCastOutline] or 1)
	end
	local file = FontFile(look) or own.file
	local key = file .. "|" .. flags .. "|" .. scale
	if own.key ~= key then
		ns.SetPlateNameFont(text, own.object, file, own.size, scale, flags)
		own.ours, own.key = true, key
	end
end
-- (Then its shadow, over what the font brought.)
local function SetFont(state, text, look, which)
	SetFontOnly(state, text, look, which)
	ns.SetTextShadow(text, look.plateCastShadow)
	ns.SetTextColorOf(text, look.plateCastTextColor, look.plateCastTextR, look.plateCastTextG, look.plateCastTextB)
end

-- The fill's color by what's cast, and the overlay for a secret answer.
local function Paint(bar, state, look)
	local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	if not fill then
		return
	end
	local kind, secret = CastKind(bar)
	state.kind = kind
	busy = true
	pcall(bar.SetStatusBarColor, bar, Rgb(look, kind))
	busy = false
	local overlay = state.overlay
	if secret ~= nil or overlay then
		overlay = Overlay(bar, state, fill)
		overlay:SetTexture(FILLS[look.plateCastFill])
		overlay:SetVertexColor(Rgb(look, "locked"))
		if secret ~= nil and overlay.SetAlphaFromBoolean then
			if not pcall(overlay.SetAlphaFromBoolean, overlay, secret, 1, 0) then
				overlay:SetAlpha(0)
			end
		else
			overlay:SetAlpha(0)
		end
	end
end

-- (The cast's own duration, secret or not, onto the timer: under pcall.)
local function DurationText(timer, unit)
	local duration = _G.UnitCastingDuration and _G.UnitCastingDuration(unit)
	if not duration and _G.UnitChannelDuration then
		duration = _G.UnitChannelDuration(unit)
	end
	timer:SetFormattedText("%.1f", duration:GetRemainingDuration())
end

-- The seconds left, when the game will say (its numbers can be secret in
-- fights): hidden otherwise.
local function UpdateTimer(bar, state)
	local timer = state.timer
	if not timer then
		return
	end
	local value, most = bar.value, bar.maxValue
	if not (type(value) == "number" and type(most) == "number" and Known(value) and Known(most)) then
		local ok, v = pcall(bar.GetValue, bar)
		local okRange, _, m = pcall(bar.GetMinMaxValues, bar)
		value, most = ok and v, okRange and m
	end
	if type(value) == "number" and type(most) == "number" and Known(value) and Known(most) and most > 0 then
		local left = (ns.Flag(bar.channeling) and value) or (most - value)
		if left >= 0 and state.kind ~= "stop" then
			-- (Written only as the tenth it shows changes: the same "%.1f" every
			-- frame for a tenth of a second before. 2026-12-03, fights;
			-- ns.perfOld.castHook: every frame.)
			local tenth = math.floor(left * 10 + 0.5)
			if tenth ~= state.timerTenth or not timer:IsShown() or (ns.perfOld and ns.perfOld.castHook) then
				timer:SetFormattedText("%.1f", tenth / 10)
				state.timerTenth = tenth
			end
			timer:Show()
			return
		end
	end
	state.timerTenth = nil
	-- (Retail's are secret in fights, the bar's and its fill's too: the
	-- cast's own duration then, secret, which the text can still take.)
	local unit = bar.unit
	if type(unit) == "string" and state.kind ~= "stop" then
		-- (A function made once, not a closure every frame.)
		if pcall(DurationText, timer, unit) then
			timer:Show()
			return
		end
	end
	timer:Hide()
end

-- The bar's size: its width and height times the page's, about its middle
-- (its top kept: the spell's name under it moves down with it). Retail
-- won't say where a plate's parts are, but the bar's anchors can be read:
-- each put back with its left or right side moved in or out and its bottom
-- down, and a side it isn't held by sized instead. Its own (as the game last
-- set it) kept, and put back at 100%. Not sized while its anchors can't be
-- read (state.sizeWhy says why, for /cine debug plates).
local function Number(ok, value)
	return ok and type(value) == "number" and Known(value) and value or nil
end

local function ReadPoints(bar)
	local count = Number(pcall(bar.GetNumPoints, bar))
	if not count then
		return nil, "its anchors are secret"
	end
	local points = {}
	for i = 1, count do
		local ok, point, relative, relativePoint, x, y = pcall(bar.GetPoint, bar, i)
		if not (ok and Known(point) and Known(relative) and Known(relativePoint) and Known(x) and Known(y)) then
			return nil, "its anchors are secret"
		end
		points[i] = { point, relative, relativePoint, x or 0, y or 0 }
	end
	return points
end

local function SamePoints(a, b)
	if not (a and b) or #a ~= #b then
		return false
	end
	for i, p in ipairs(a) do
		local q = b[i]
		if p[1] ~= q[1] or p[2] ~= q[2] or p[3] ~= q[3] or math.abs(p[4] - q[4]) > 0.01
			or math.abs(p[5] - q[5]) > 0.01 then
			return false
		end
	end
	return true
end

local function SetPoints(bar, points)
	pcall(bar.ClearAllPoints, bar)
	for _, p in ipairs(points) do
		pcall(bar.SetPoint, bar, p[1], p[2], p[3], p[4], p[5])
	end
end

-- Whether a size read back (now) is the game's own again rather than ours:
-- the game snaps sizes to whole pixels, so ours reads back a little off
-- (taking that for the game's own grew the bar on every cast, without end).
local function Reset(now, ours)
	return not ours or math.abs(now - ours) > math.max(1, ours * 0.05)
end

-- Retail's: the bar's own anchors and size are secret. The game holds it
-- at a height of its own on its container's bottom, the health bar on top
-- (a taller container only pushed the health bar up; scaling it moved it
-- off, its anchors' offsets scaled too: both tested). So its height's set,
-- growing up from its bottom, and its container grows by the same, the
-- health bar and name riding up on it. Its own height is read off its
-- ground, which fills it (the bar's own is secret); ours reads back there
-- too, so that's the game's own again only when clearly not ours. Its
-- width there is the health bar's: the Nameplate Style page's. All put
-- back at 100%.
local function OwnHeight(bar)
	local ground = bar.Background
	if Usable(ground) and ground.GetHeight then
		local height = Number(pcall(ground.GetHeight, ground))
		if height and height > 0 then
			return height
		end
	end
end

local function Room(bar, state, grow)
	local container = bar:GetParent()
	if not (Usable(container) and container.SetHeight) then
		return
	end
	local now = Number(pcall(container.GetHeight, container))
	if now and Reset(now, state.containerHeight) then
		state.containerOwn = now
	end
	local own = state.containerOwn
	if not grow then
		if state.containerHeight and own then
			pcall(container.SetHeight, container, own)
		end
		state.containerHeight = nil
		return
	end
	if own and own > 0 then
		state.containerHeight = own + grow
		pcall(container.SetHeight, container, state.containerHeight)
	end
end

local function HeightOnly(bar, state, height)
	local now = OwnHeight(bar)
	if now and Reset(now, state.barHeight) then
		state.ownHeight = now
	end
	local own = state.ownHeight
	if math.abs(height - 1) < 0.001 then
		if state.barHeight and own then
			pcall(bar.SetHeight, bar, own)
			Room(bar, state, nil)
		end
		state.barHeight, state.sizeWhy = nil, nil
		return
	end
	if not own then
		state.sizeWhy = "its anchors and height are secret"
		return
	end
	state.barHeight = own * height
	pcall(bar.SetHeight, bar, state.barHeight)
	-- (The bar sits on the icon's row, so a taller icon lifts it too, tested.)
	Room(bar, state, state.barHeight - own + (state.iconGain or 0))
	state.sizeWhy = nil
end

-- The bar's wide effects (the interrupt glow, its flashes and sparkles: a
-- texture or frame of the game's on it at least half its width, with a width
-- of its own, not pinned at both sides) widened as the bar is (ratio: its
-- width now over its own, own); the small ones (icon, spark, shield) and
-- text left. Each one's own width kept as the game last set it (it may set
-- one again as it plays: we follow on the bar's next event), put back at 1.
local function WidenEffectsOld(bar, state, ratio, own)
	if not (own and own > 0) then
		return
	end
	state.widened = true -- (the new way walks once after it: it can't tell what this left)
	state.effects = state.effects or setmetatable({}, { __mode = "k" })
	local ours = {}
	for _, value in pairs(state) do
		if type(value) == "table" then ours[value] = true end
	end
	local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	local pieces = {}
	pcall(function()
		for _, region in ipairs({ bar:GetRegions() }) do pieces[#pieces + 1] = region end
		for _, child in ipairs({ bar:GetChildren() }) do pieces[#pieces + 1] = child end
	end)
	for _, piece in ipairs(pieces) do
		local kind = piece.GetObjectType and piece:GetObjectType()
		if piece ~= fill and not ours[piece] and kind ~= "FontString" and Usable(piece) and piece.SetWidth then
			local points = ReadPoints(piece)
			local left, right = false, false
			for _, p in ipairs(points or {}) do
				if p[1]:find("LEFT") then left = true end
				if p[1]:find("RIGHT") then right = true end
			end
			local saved = state.effects[piece]
			local now = Number(pcall(piece.GetWidth, piece))
			if points and not (left and right) and now and now > 0 then
				if not saved or Reset(now, saved.ours) then
					saved = { own = now }
					state.effects[piece] = saved
				end
				if saved.own >= own * 0.5 then
					if math.abs(ratio - 1) < 0.001 then
						if saved.ours then pcall(piece.SetWidth, piece, saved.own) end
						saved.ours = nil
					else
						saved.ours = saved.own * ratio
						pcall(piece.SetWidth, piece, saved.ours)
					end
				end
			end
		end
	end
end

-- (A pcall's answers into list from n on: no table or closure made.)
local function Collect(list, n, ok, ...)
	if not ok then
		return n
	end
	local count = select("#", ...)
	for i = 1, count do
		list[n + i] = (select(i, ...))
	end
	return n + count
end

-- (Whether piece is one of ours: kept on state, as the old `ours` set was
-- every table on it.)
local function IsOurs(state, piece)
	for _, value in pairs(state) do
		if value == piece then return true end
	end
	return false
end

-- (Its anchors' sides, as ReadPoints reads them, without its tables:
-- readable (false when secret), held on its left, on its right.)
local function Sides(piece)
	local count = Number(pcall(piece.GetNumPoints, piece))
	if not count then
		return false
	end
	local left, right = false, false
	for i = 1, count do
		local ok, point, relative, relativePoint, x, y = pcall(piece.GetPoint, piece, i)
		if not (ok and Known(point) and Known(relative) and Known(relativePoint) and Known(x) and Known(y)) then
			return false
		end
		if point:find("LEFT") then left = true end
		if point:find("RIGHT") then right = true end
	end
	return true, left, right
end

-- As WidenEffectsOld, with no garbage: its pieces read into one kept list,
-- its anchors read without tables, and at 100% with nothing of ours left
-- widened, nothing walked (each Restyle made ~6.5 KB here, even after going
-- back to 100%: ~8 KB a second in a fight, one plate, /perf 2026-12-04).
-- (Skipped at 100%: there each piece's own width is only noted, and it's
-- noted afresh from the piece as it is whenever it's widened again.)
-- ns.perfOld.castWiden: as before.
local function WidenEffects(bar, state, ratio, own)
	if ns.perfOld and ns.perfOld.castWiden then
		return WidenEffectsOld(bar, state, ratio, own)
	end
	if not (own and own > 0) then
		return
	end
	local atOne = math.abs(ratio - 1) < 0.001
	if atOne and not state.widened then
		return
	end
	local effects = state.effects
	if not effects then
		effects = setmetatable({}, { __mode = "k" })
		state.effects = effects
	end
	local list = state.effectPieces
	if not list then
		list = {}
		state.effectPieces = list
	end
	local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	local n = Collect(list, 0, pcall(bar.GetRegions, bar))
	n = Collect(list, n, pcall(bar.GetChildren, bar))
	for i = #list, n + 1, -1 do
		list[i] = nil
	end
	for i = 1, n do
		local piece = list[i]
		local kind = piece.GetObjectType and piece:GetObjectType()
		if piece ~= fill and kind ~= "FontString" and Usable(piece) and piece.SetWidth and not IsOurs(state, piece) then
			local readable, left, right = Sides(piece)
			local saved = effects[piece]
			local now = Number(pcall(piece.GetWidth, piece))
			if readable and not (left and right) and now and now > 0 then
				if not saved then
					saved = { own = now, ours = false }
					effects[piece] = saved
				elseif Reset(now, saved.ours) then
					-- (Noted in place: a small piece is never ours, so this ran for
					-- each one every pass, a new table each.)
					saved.own, saved.ours = now, false
				end
				if saved.own >= own * 0.5 then
					if atOne then
						if saved.ours then pcall(piece.SetWidth, piece, saved.own) end
						saved.ours = false
					else
						saved.ours = saved.own * ratio
						pcall(piece.SetWidth, piece, saved.ours)
					end
				end
			end
		end
	end
	-- (Still widened: any piece left at ours, one unread this time included.)
	local widened = false
	for _, saved in pairs(effects) do
		if saved.ours then
			widened = true
			break
		end
	end
	state.widened = widened
end

-- The spell icon moved by dy, its own anchors kept (the game's, or Layout's kept ones while Layout
-- moves it: as the bar's, below), put back at 0. (The game's two-row cast area hangs the bar's
-- bottom on the icon's top: a taller bar moves the icon, and the spell name hung on it, down with
-- its bottom, not over them; the user 2026-12-01, the bar grown over the icon and name, run q5f17.)
local function MoveIcon(bar, state, dy)
	local icon = Part(bar, "Icon")
	if not (Usable(icon) and icon.SetPoint) then return end
	if math.abs(dy) < 0.001 then
		if state.iconMoved and state.iconPoints then SetPoints(icon, state.iconPoints) end
		state.iconMoved, state.iconPoints = nil, nil
		return
	end
	local points = ns.PlateLayoutHeldAnchors and ns.PlateLayoutHeldAnchors(icon)
	if not points then points = ReadPoints(icon) end
	if points and not SamePoints(points, state.iconMoved) then state.iconPoints = points end
	local own = state.iconPoints
	if not own then return end
	local mine = {}
	for i, p in ipairs(own) do mine[i] = { p[1], p[2], p[3], p[4], p[5] + dy } end
	SetPoints(icon, mine)
	state.iconMoved = mine
end

local function SizeBar(bar, state, look)
	local width, height = look.plateCastWidth or 1, look.plateCastHeight or 1
	local wanted = math.abs(width - 1) > 0.001 or math.abs(height - 1) > 0.001
	-- (Moved by Nameplate Style's Layout: the game's anchors it keeps, not the moved ones on the
	-- bar, or its move counts twice each pass. PlateLayout.lua's ns.PlateLayoutHeldAnchors.)
	local points, why = ns.PlateLayoutHeldAnchors and ns.PlateLayoutHeldAnchors(bar), nil
	if not points then points, why = ReadPoints(bar) end
	if not points and not state.sized then
		HeightOnly(bar, state, height)
		return
	end
	-- (The game's own again whenever what's on it isn't what we put on.)
	if points and not SamePoints(points, state.sizedPoints) then
		state.own = state.own or {}
		state.own.points = points
	end
	local own = state.own
	if own then
		local nowWidth = Number(pcall(bar.GetWidth, bar))
		local nowHeight = Number(pcall(bar.GetHeight, bar))
		if nowWidth and Reset(nowWidth, state.sizedWidth) then
			own.width = nowWidth
		end
		if nowHeight and Reset(nowHeight, state.sizedHeight) then
			own.height = nowHeight
		end
	end
	if not wanted then
		if state.sized and own and own.points then
			SetPoints(bar, own.points)
			if own.width and own.height then
				pcall(bar.SetSize, bar, own.width, own.height)
			end
		end
		if state.effects then WidenEffects(bar, state, 1, own and own.width) end
		-- (Its icon sized on its own (Cast Bars' icon Size) and the bar on its top: down by what it grew, so
		-- it grows down, not the bar up. SizeIcon's iconGain.)
		local icon, hung = Part(bar, "Icon"), false
		for _, p in ipairs(own and own.points or {}) do
			if icon and p[2] == icon and p[1]:find("BOTTOM") then hung = true end
		end
		MoveIcon(bar, state, hung and -(state.iconGain or 0) or 0)
		state.sized, state.sizedPoints, state.sizedWidth, state.sizedHeight, state.sizeWhy = false, nil, nil, nil, nil
		return
	end
	if not (own and own.points and own.width and own.height and own.width > 0 and own.height > 0) then
		state.sizeWhy = why or "no size yet"
		return
	end
	-- (Its sides in locals, its points into the last pass's tables: new ones
	-- each pass were garbage on every cast event.)
	local onLeft, onRight, onTop, onBottom = false, false, false, false
	for _, p in ipairs(own.points) do
		local point = p[1]
		if point:find("LEFT") then onLeft = true end
		if point:find("RIGHT") then onRight = true end
		if point:find("TOP") then onTop = true end
		if point:find("BOTTOM") then onBottom = true end
	end
	local dx = own.width * (1 - width) / 2
	local grow = own.height * (height - 1)
	local mine = state.sizedPoints
	if not mine or mine == own.points or (ns.perfOld and ns.perfOld.castWiden) then
		mine = {}
	end
	for i = #mine, #own.points + 1, -1 do
		mine[i] = nil
	end
	local icon, onIcon = Part(bar, "Icon"), false
	for _, p in ipairs(own.points) do
		if icon and p[2] == icon and p[1]:find("BOTTOM") then onIcon = true end
	end
	for i, p in ipairs(own.points) do
		local x, y = p[4], p[5]
		if p[1]:find("LEFT") then
			x = x + dx
		elseif p[1]:find("RIGHT") then
			x = x - dx
		end
		if p[1]:find("BOTTOM") then
			-- (Hung on its own icon: the icon goes down instead, the bar's bottom with it.)
			if not (icon and p[2] == icon) then y = y - grow end
		elseif onIcon and not p[1]:find("TOP") then
			-- (Its middle held too (the game's LEFT and RIGHT on its holder): down by half, so it grows down
			-- from its top, not up into the health bar too. Nameplate Quick's run q4d13: 3/4 and 7/8 went
			-- 3.2 and 5.3 over the health bar's bottom.)
			y = y - grow / 2
		end
		local slot = mine[i]
		if slot then
			slot[1], slot[2], slot[3], slot[4], slot[5] = p[1], p[2], p[3], x, y
		else
			mine[i] = { p[1], p[2], p[3], x, y }
		end
	end
	SetPoints(bar, mine)
	-- (Down by the bar's growth and its own: the bar sits on its top, and a taller icon (Cast Bars' icon
	-- Size, which Nameplate Quick's Cast bar height grows with the bar) pushed the bar up into the health
	-- bar, run q05ec: 3.2 and 5.3 over it at 3/4 and 7/8.)
	MoveIcon(bar, state, onIcon and -(grow + (state.iconGain or 0)) or 0)
	-- (What it'll read back, however it was sized: by its anchors too. Unrecorded when its anchors sized
	-- it (the Classic cast bar, its top left and bottom right on its holder), the next pass took the grown
	-- bar for the game's own and grew it again: 52.8 tall at 190%, Nameplate Quick's run qa29a.)
	state.sizedWidth, state.sizedHeight = own.width * width, own.height * height
	if not (onLeft and onRight) then
		pcall(bar.SetWidth, bar, state.sizedWidth)
	end
	if not (onTop and onBottom) then
		pcall(bar.SetHeight, bar, state.sizedHeight)
	end
	WidenEffects(bar, state, width, own.width)
	state.sized, state.sizedPoints, state.sizeWhy = true, mine, nil
end

-- The spell's icon at the page's size (its place the game's, its
-- size taken from its anchor). Its own size is the game's again whenever it
-- clearly isn't ours (read-backs snap to pixels).
local function SizeIcon(bar, state, height)
	local icon = Part(bar, "Icon")
	if not (Usable(icon) and icon.SetSize) then
		return
	end
	local width = Number(pcall(icon.GetWidth, icon))
	local tall = Number(pcall(icon.GetHeight, icon))
	if width and tall and width > 0 and tall > 0 then
		local ours = state.iconSize
		if not ours or Reset(width, ours[1]) or Reset(tall, ours[2]) then
			-- (Filled in place: at 100% it's noted each event, a new table each was garbage.)
			local kept = state.iconOwn
			if kept and not (ns.perfOld and ns.perfOld.castWiden) then
				kept[1], kept[2] = width, tall
			else
				state.iconOwn = { width, tall }
			end
		end
	end
	local own = state.iconOwn
	if math.abs(height - 1) < 0.001 then
		if state.iconSize and own then
			pcall(icon.SetSize, icon, own[1], own[2])
		end
		state.iconSize, state.iconGain = nil, nil
		return
	end
	if own then
		local size = state.iconSize
		if size and not (ns.perfOld and ns.perfOld.castWiden) then
			size[1], size[2] = own[1] * height, own[2] * height
		else
			state.iconSize = { own[1] * height, own[2] * height }
		end
		state.iconGain = own[2] * (height - 1)
		pcall(icon.SetSize, icon, state.iconSize[1], state.iconSize[2])
	end
end

-- Yours: its width alone (the You tab's own Width), set about the point it
-- hangs from, its anchors left be (Edit Mode's; PersonalMana.lua moves it
-- down under our mana bar). Pinned at both sides: left at the game's. Its
-- own width kept as the game last set it, put back at 100%.
-- (width: { scale = times the game's } or { px = pixels on screen }.)
local function WidthOnly(bar, state, width)
	local now = Number(pcall(bar.GetWidth, bar))
	if now and now > 0 and Reset(now, state.widthOnly) then
		state.widthOwn = now
	end
	local own = state.widthOwn
	local target = own and (width.px and ns.PixelsToUnits and ns.PixelsToUnits(bar, width.px)
		or own * (width.scale or 1))
	local points = ReadPoints(bar)
	local left, right = false, false
	for _, p in ipairs(points or {}) do
		if p[1]:find("LEFT") then left = true end
		if p[1]:find("RIGHT") then right = true end
	end
	if not target or math.abs(target - own) < 0.01 or (left and right) then
		if state.widthOnly and own then
			pcall(bar.SetWidth, bar, own)
		end
		if state.effects then WidenEffects(bar, state, 1, own) end
		state.widthOnly = nil
		return
	end
	state.widthOnly = target
	pcall(bar.SetWidth, bar, target)
	WidenEffects(bar, state, target / own, own)
end

local GAME_WIDTH = { scale = 1 }

-- (sized: the bar's own size too, the nameplates' alone; a table: its
-- width alone, as WidthOnly's (yours with a look of its own); the rest
-- keep the game's, yours set in Edit Mode.)
local UNSIZED = { plateCastWidth = 1, plateCastHeight = 1 }
local function Size(bar, state, look, sized)
	SizeIcon(bar, state, look.plateCastIconSize or 1)
	-- (Each way's own size back before the other reads it: a preview's
	-- sample, its tab changed.)
	if type(sized) ~= "table" and state.widthOnly then
		WidthOnly(bar, state, GAME_WIDTH)
	end
	if sized == true then
		SizeBar(bar, state, look)
	elseif state.sized or state.barHeight then
		SizeBar(bar, state, UNSIZED)
	end
	if type(sized) == "table" then
		WidthOnly(bar, state, sized)
	end
end

-- How a kind of bar is sized: the nameplates' wholly, yours by the You
-- tab's Width while it's restyled with a look of its own.
local function SizedAs(id, db)
	if id == "PLATE" then return true end
	db = db or ns.db
	if id == "PLAYER" and db and db.plateCastOwn_PLAYER and Active(id, db) then
		local px = db.plateCastPlayerWidthUnit == "px" and tonumber(db.plateCastPlayerWidthPx)
		if px and px > 0 then return { px = px } end
		return { scale = tonumber(db.plateCastPlayerWidth) or 1 }
	end
	return false
end

-- Your cast bar's width on screen now, in whole pixels (the page fills its
-- px box with it when picked).
local function PlayerBarPixels()
	local bar = _G.PlayerCastingBarFrame or _G.CastingBarFrame
	local width = bar and Number(pcall(bar.GetWidth, bar))
	local px = width and width > 0 and ns.UnitsToPixels and ns.UnitsToPixels(bar, width)
	return px and math.floor(px + 0.5)
end
ns.CastPlayerBarPixels = PlayerBarPixels -- (the cast editor's px width)

-- Puts the look on a bar (the game's where a setting says the game's). The
-- preview's bars too (sample: no game fill to put back). sized: a
-- nameplate's (or a sample of one), sized by the page.
local DressAs -- (below, with Pin: the other kind's game look)
local function Apply(bar, look, sample, sized)
	local state = State(bar)
	local ours = FILLS[look.plateCastFill]
	if ours then
		-- (The game's fill as it is before ours first goes on: the hooks below keep it only while ours
		-- is on, so one turned on again after resting at the game's look still has its own to put back.)
		if not (state.filled or sample) then
			local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
			local atlas = fill and fill.GetAtlas and fill:GetAtlas()
			if atlas and Known(atlas) then state.ownFill = atlas end
		end
		busy = true
		pcall(bar.SetStatusBarTexture, bar, ours)
		busy = false
		Paint(bar, state, look)
		state.filled = true
	elseif state.filled then
		state.filled = false
		if not sample and state.ownFill then
			busy = true
			pcall(bar.SetStatusBarTexture, bar, state.ownFill)
			if state.ownColor then
				pcall(bar.SetStatusBarColor, bar, unpack(state.ownColor))
			end
			busy = false
		end
		if state.overlay then state.overlay:SetAlpha(0) end
	end
	local ground = (ours and look.plateCastBack > 0) and Ground(bar, state) or state.ground
	if ground then
		ground:SetAlpha(look.plateCastBack)
		ground:SetShown((ours and look.plateCastBack > 0) and true or false)
	end
	ShowPart(state, Part(bar, "Background"), not ours)
	local border, size, br, bg, bb = ns.StyleBorder(look, "plateCastBorder")
	-- (The box the spell's name sits in goes with the name.)
	for _, field in ipairs(BORDER_ART) do
		ShowPart(state, Part(bar, field), border == "game" and (field ~= "TextBorder" or look.plateCastText))
	end
	if border == "line" then
		local edge = Edge(bar, state)
		ns.DressStyleEdges(edge, size, br, bg, bb, 1, true)
		edge:Show()
	elseif state.edge then
		state.edge:Hide()
	end
	ShowPart(state, Part(bar, "Spark"), look.plateCastSpark)
	ShowPart(state, Part(bar, "Icon"), look.plateCastIcon)
	ShowPart(state, Part(bar, "BorderShield"), look.plateCastShield)
	ShowPart(state, bar.ImportantCastIndicator, look.plateCastImportant)
	ShowPart(state, bar.CastTargetIndicator, look.plateCastTarget)
	ShowPart(state, bar.CastTargetNameText, look.plateCastTarget)
	local text = Part(bar, "Text")
	ShowPart(state, text, look.plateCastText)
	if Usable(text) and text.GetFont then
		SetFont(state, text, look, "text")
	end
	if look.plateCastTimer then
		local timer = Timer(bar, state)
		SetFont(state, timer, look, "timer")
		UpdateTimer(bar, state)
	elseif state.timer then
		state.timer:Hide()
	end
	Size(bar, state, look, sized)
	DressAs(bar, state, look.plateCastGameAs, look, sample)
	state.on = true
end
ns.StylePlateCastBar = Apply

-- The real bars: each hooked once, so whatever the game sets on it as a
-- cast starts, changes or ends, the look goes back on. A bar no longer
-- restyled gets the game's look back once, then is left be.
local hooked = setmetatable({}, { __mode = "k" })
local barIds = setmetatable({}, { __mode = "k" }) -- [bar] = its kind's id

-- With the unit frame's look, the bar is part of the frame: pinned just under
-- its lowest bar, as wide as it, the spell's icon in the frame's left edge,
-- and the frame's buffs that hang under it moved down to under the cast bar.
-- Yours only while Edit Mode has it locked to the player frame (else it's
-- where you put it). The game places these bars again as buffs come and go:
-- each time, ours goes back on a frame later. Not in fights where the game
-- locks the bar. Its own anchors (and the buffs') put back when turned off.
local PIN_GAP = 3 -- (under the frame's bar: past both borders)
local placing = false
local pinned = setmetatable({}, { __mode = "k" }) -- [bar or buff] = { own = its points, ours = ours }
local pinReport = {} -- [bar] = what the last try did (/cine debug unitframes)
local pinHooked = setmetatable({}, { __mode = "k" }) -- [region] = its SetPoint heard
local PlaceOnFrame -- (below)

-- (The game places it again: ours back on a frame later, once.)
local pinSoon = setmetatable({}, { __mode = "k" })
local function OnGamePoint(bar)
	if placing or not pinned[bar] or pinSoon[bar] then return end
	pinSoon[bar] = true
	C_Timer.After(0, function()
		pinSoon[bar] = nil
		if pinned[bar] and FrameLooked(barIds[bar]) then PlaceOnFrame(bar, true) end
	end)
end

local function OwnerOf(bar)
	if bar == _G.PlayerCastingBarFrame then
		return bar.attachedToPlayerFrame and _G.PlayerFrame or nil, "PLAYER"
	end
	for _, name in ipairs({ "TargetFrame", "FocusFrame" }) do
		local frame = _G[name]
		if frame and (frame.spellbar == bar or _G[name .. "SpellBar"] == bar) then
			return frame, name == "TargetFrame" and "TARGET" or "FOCUS"
		end
	end
end

local function Locked(region)
	return InCombatLockdown() and region.IsProtected and select(2, region:IsProtected())
end

-- (A region's points, ours on it, or the game's again: then kept as its own.)
local function Pin(region, points)
	local saved = pinned[region]
	local now = ReadPoints(region)
	if now and not (saved and SamePoints(now, saved.ours)) then
		saved = { own = now }
		pinned[region] = saved
	end
	if not saved or Locked(region) then return false end
	placing = true
	SetPoints(region, points)
	placing = false
	saved.ours = ReadPoints(region)
	return true
end

local function Unpin(region)
	local saved = pinned[region]
	if not saved then return end
	pinned[region] = nil
	local now = ReadPoints(region)
	if saved.own and now and SamePoints(now, saved.ours) and not Locked(region) then
		placing = true
		SetPoints(region, saved.own)
		placing = false
	end
end

-- The other kind's game look on a bar (GameAs), as the game's code lays each
-- out (Blizzard's CastingBarFrame.xml, SmallCastingBarFrameTemplate, and its
-- nameplate bar's ApplyStyleAndAnchoring, read 2026-11-19):
--   unit (on a plate's bar): the unit frames' border round it and the box
--     under it, the name centered on that box, the icon 20x20 at its left;
--   plate (on a unit frame's bar): no border nor box, the icon 12x12 (under
--     the bar at its left on retail, on it on Forever), the name beside it,
--     the nameplates' font, a thin bright spark.
-- The name and icon are copies of ours (asText, asIcon), placed as that look
-- has them, the game's own faded out under them (alpha only): the game's
-- stay where it puts them. Moving the game's didn't work where their place
-- is secret (Forever's target and boss bars, plates: the name stayed under
-- the bar, 2026-11-19). The copies take the game's words and icon as it sets
-- them (secret ones too: handed on, never read). Turned off: the copies
-- hidden, the game's shown again by Apply, the spark's size and blend back.
local AS_FONT = { unit = "SystemFont_Shadow_Small", plate = "SystemFont_NamePlateCastBar" }
local function Resize(region, w, h)
	if Usable(region) and Known(w) and Known(h) then pcall(region.SetSize, region, w, h) end
end
local function Art(bar, state, key, layer, atlas)
	if not state[key] then
		state[key] = bar:CreateTexture(nil, layer)
		pcall(state[key].SetAtlas, state[key], atlas)
	end
	return state[key]
end
-- (Whether the game shows its icon now: hidden for yours, and on a plate for
-- a cast that can't be interrupted.)
local function IconShown(icon)
	if not Usable(icon) then return false end
	local ok, shown = pcall(icon.IsShown, icon)
	return ok and Known(shown) and shown and true or false
end
local function ShowCopyIcon(state)
	if state.asIcon then state.asIcon:SetShown(state.as ~= nil and state.asIconWanted and IconShown(state.asGameIcon)) end
end
-- (The copies made once, and the game's name and icon followed from then on.)
local function Copies(bar, state)
	if state.asText then return state.asText, state.asIcon end
	local copy = bar:CreateFontString(nil, "OVERLAY")
	pcall(copy.SetFontObject, copy, _G.GameFontHighlightSmall)
	pcall(copy.SetWordWrap, copy, false)
	local copyIcon = bar:CreateTexture(nil, "OVERLAY", nil, 1)
	state.asText, state.asIcon = copy, copyIcon
	-- (For the Preview Match test: our copies, read like the game's parts.)
	bar.cinematicAsText, bar.cinematicAsIcon = copy, copyIcon
	local text, icon = Part(bar, "Text"), Part(bar, "Icon")
	state.asGameIcon = icon
	if Usable(text) then
		pcall(hooksecurefunc, text, "SetText", function(_, value)
			if state.as or state.quickName then pcall(copy.SetText, copy, value) end
		end)
	end
	if Usable(icon) then
		pcall(hooksecurefunc, icon, "SetTexture", function(_, value)
			if state.as then pcall(copyIcon.SetTexture, copyIcon, value) end
		end)
		for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
			pcall(hooksecurefunc, icon, method, function() ShowCopyIcon(state) end)
		end
	end
	return copy, copyIcon
end
function DressAs(bar, state, which, look, sample)
	local text, icon, spark = Part(bar, "Text"), Part(bar, "Icon"), Part(bar, "Spark")
	if state.as and state.as ~= which then
		-- (Off, or the other one: ours hidden; the game's name and icon are
		-- shown again by Apply's own pass, its spark put back here.)
		for _, key in ipairs({ "asBorder", "asBox", "asText", "asIcon" }) do
			if state[key] then state[key]:Hide() end
		end
		local own = state.asSpark
		if own and Usable(spark) then
			if own.w and own.h then pcall(spark.SetSize, spark, own.w, own.h) end
			if own.blend then pcall(spark.SetBlendMode, spark, own.blend) end
		end
		state.asSpark, state.as = nil, nil
	end
	if not which then return end
	state.as = which
	if Usable(spark) and not state.asSpark then
		local own = {}
		pcall(function()
			local w, h = spark:GetSize()
			-- (Only sizes we can read: a plate's are secret in fights.)
			if Known(w) and Known(h) then own.w, own.h = w, h end
			own.blend = spark:GetBlendMode()
		end)
		state.asSpark = own
	end
	local copy, copyIcon = Copies(bar, state)
	-- (The words and icon the game has now: handed on as they are.)
	pcall(copy.SetFontObject, copy, _G[AS_FONT[which]] or _G.GameFontHighlightSmall)
	if Usable(text) then
		pcall(function() copy:SetText(text:GetText()) end) -- (after the font: else boxes in Russian)
		local ok, r, g, b = pcall(text.GetTextColor, text)
		if ok and Known(r) and Known(g) and Known(b) and r then copy:SetTextColor(r, g, b) end
	end
	if Usable(icon) then pcall(function() copyIcon:SetTexture(icon:GetTexture()) end) end
	local showText = look.plateCastText ~= false and Usable(text)
	copy:SetShown(showText and true or false)
	state.asIconWanted = look.plateCastIcon ~= false
	ShowCopyIcon(state)
	ShowPart(state, text, false)
	ShowPart(state, icon, false)
	copy:ClearAllPoints()
	copyIcon:ClearAllPoints()
	if which == "unit" then
		local border = Art(bar, state, "asBorder", "OVERLAY", "UI-CastingBar-Frame")
		border:ClearAllPoints()
		border:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 2)
		border:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -2)
		border:Show()
		local box = Art(bar, state, "asBox", "BACKGROUND", "UI-CastingBar-TextBox")
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
		box:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, -12)
		-- (By the look's name tick: the name's alpha is secret on plates in
		-- fights, Forever 2026-11-19.)
		box:SetShown(showText and true or false)
		copy:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -8)
		copy:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -8)
		copy:SetHeight(16)
		copy:SetJustifyH("CENTER")
		copyIcon:SetSize(20, 20)
		copyIcon:SetPoint("RIGHT", bar, "LEFT", -2, -5)
		Resize(spark, 6, 16)
		if Usable(spark) then pcall(spark.SetBlendMode, spark, "BLEND") end
	else
		ShowPart(state, Part(bar, "Border"), false)
		ShowPart(state, Part(bar, "TextBorder"), false)
		-- (A preview's: as your nameplates lay theirs out, in the bar or under
		-- it by your nameplate style, ns.PlateCastLayout. The real bars keep
		-- v2.1.27's by client, whatever your nameplate settings: the user,
		-- 2026-11-23, "previews only"; card 2026-11-23-cast-plate-look-live.md.)
		local layout = sample and ns.PlateCastLayout()
			or { icon = 12, inside = not ns.isRetail, under = ns.isRetail and -1 or 0 }
		copyIcon:SetSize(layout.icon, layout.icon)
		if layout.classic then
			copyIcon:SetPoint("CENTER", bar, "LEFT", -9.25 * layout.h, 0)
		elseif layout.inside then
			copyIcon:SetPoint("LEFT", bar, "LEFT", 0, 0)
		else
			copyIcon:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, layout.under or 0)
		end
		-- (Beside the icon, or where it would be when the game shows none: yours.)
		if copyIcon:IsShown() and not layout.classic then
			copy:SetPoint("LEFT", copyIcon, "RIGHT", 2, 0)
		elseif layout.inside then
			copy:SetPoint("LEFT", bar, "LEFT", 2, 0)
		else
			copy:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 2, layout.under or 0)
		end
		copy:SetJustifyH("LEFT")
		Resize(spark, 4, 12)
		if Usable(spark) then pcall(spark.SetBlendMode, spark, "ADD") end
	end
end

local function Bottom(region)
	local ok, bottom = pcall(region.GetBottom, region)
	local okScale, scale = pcall(region.GetEffectiveScale, region)
	if ok and okScale and type(bottom) == "number" and Known(bottom) and Known(scale) then return bottom * scale end
end
local function Top(region)
	local ok, top = pcall(region.GetTop, region)
	local okScale, scale = pcall(region.GetEffectiveScale, region)
	if ok and okScale and type(top) == "number" and Known(top) and Known(scale) then return top * scale, scale end
end

-- The frame's buffs and debuffs that start a row under it: its small square
-- children held by the frame itself or by their holder (the rest of a row
-- hangs off those). Retail's and Forever's target and focus: in
-- TargetFrameContent.TargetFrameContentContextual.Auras (/cine debug
-- unitframes, 2026-11-17).
local function AuraHolder(frame)
	local content = frame.TargetFrameContent
	local contextual = content and content.TargetFrameContentContextual
	return contextual and contextual.Auras
end
local function BuffStarts(frame, bar)
	local list = {}
	local holder = AuraHolder(frame)
	for _, parent in ipairs({ frame, holder or false }) do
		local ok, children = pcall(function() return parent and { parent:GetChildren() } or {} end)
		for _, child in ipairs(ok and children or {}) do
			if child ~= bar and Usable(child) then
				local width = Number(pcall(child.GetWidth, child))
				local height = Number(pcall(child.GetHeight, child))
				local points = ReadPoints(child)
				local first = points and points[1]
				if width and height and width > 8 and width <= 40 and math.abs(width - height) < 3 and first
					and (first[2] == frame or (holder and first[2] == holder)) and first[1]:find("TOP") then
					list[#list + 1] = child
				end
			end
		end
	end
	return list
end

local buffsMoved = setmetatable({}, { __mode = "k" }) -- [frame] = { its buffs we moved }
local function PlaceBuffs(frame, bar, on)
	local moved = buffsMoved[frame] or {}
	buffsMoved[frame] = moved
	if not on then
		for buff in pairs(moved) do Unpin(buff) end
		wipe(moved)
		return 0
	end
	local floor = Bottom(bar)
	local count = 0
	for _, buff in ipairs(BuffStarts(frame, bar)) do
		local saved = pinned[buff]
		local own = saved and saved.own
		local now = ReadPoints(buff)
		if now and not (saved and SamePoints(now, saved.ours)) then own = now end
		local top, scale = Top(buff)
		if own and top and floor then
			-- (From where the game holds it: a frame's own place, not ours.)
			local shift = 0
			if saved and saved.ours and SamePoints(now, saved.ours) then
				shift = own[1][5] - now[1][5]
			end
			local ownTop = top + shift * scale
			local want = floor - PIN_GAP * scale
			if ownTop > want then
				local points = {}
				for i, p in ipairs(own) do
					points[i] = { p[1], p[2], p[3], p[4], p[5] - (ownTop - want) / scale }
				end
				if Pin(buff, points) then
					if not pinHooked[buff] then
						pinHooked[buff] = true
						hooksecurefunc(buff, "SetPoint", function() OnGamePoint(bar) end)
					end
					moved[buff] = true
					count = count + 1
				end
			elseif moved[buff] then
				Unpin(buff)
				moved[buff] = nil
			end
		end
	end
	return count
end

function PlaceOnFrame(bar, on)
	local frame, frameId = OwnerOf(bar)
	if not pinHooked[bar] then
		pinHooked[bar] = true
		hooksecurefunc(bar, "SetPoint", function(self) OnGamePoint(self) end)
	end
	local report = { frame = frameId or "none" }
	pinReport[bar] = report
	if not (on and frame) then
		Unpin(bar)
		if frame then PlaceBuffs(frame, bar, false) end
		report.why = not frame and "not on a unit frame (yours: not locked to the player frame)" or "off"
		return
	end
	local health, power = ns.UnitFrameBars(frame)
	local lowest = Usable(power) and power:IsShown() and power or health
	if not Usable(lowest) then
		report.why = "no health bar found"
		return
	end
	-- (The icon's at the bar's left, outside it: the bar starts that far in.)
	local icon = Part(bar, "Icon")
	local room = 0
	local iconWidth = Usable(icon) and Number(pcall(icon.GetWidth, icon))
	local iconAlpha = Usable(icon) and Number(pcall(icon.GetAlpha, icon))
	if iconWidth and iconAlpha and iconAlpha > 0 then room = iconWidth + 3 end
	local placed = Pin(bar, {
		{ "TOPLEFT", lowest, "BOTTOMLEFT", room, -PIN_GAP },
		{ "TOPRIGHT", lowest, "BOTTOMRIGHT", 0, -PIN_GAP },
	})
	report.placed = placed
	report.why = not placed and (Locked(bar) and "locked in a fight" or "its anchors can't be read") or nil
	report.buffs = placed and PlaceBuffs(frame, bar, true) or 0
end

function ns.UnitCastPinReport()
	local lines = {}
	for bar, report in pairs(pinReport) do
		local name = bar.GetName and bar:GetName() or "?"
		local anchors = {}
		for _, p in ipairs(ReadPoints(bar) or {}) do
			local okName, relative = pcall(function() return p[2] and p[2]:GetDebugName() end)
			anchors[#anchors + 1] = ("%s>%s %s %.1f,%.1f"):format(p[1], okName and Known(relative)
				and tostring(relative):match("[^.]*$") or "?", p[3], p[4], p[5])
		end
		local frame = OwnerOf(bar)
		local starts = {}
		for _, buff in ipairs(frame and BuffStarts(frame, bar) or {}) do
			local okName, buffName = pcall(buff.GetDebugName, buff)
			starts[#starts + 1] = okName and Known(buffName) and tostring(buffName):match("[^.]*$") or "?"
		end
		lines[#lines + 1] = ("cast pin %s: frame %s, placed %s, buffs moved %s%s; width %s; anchors %s; buff rows %s")
			:format(tostring(name), report.frame, tostring(report.placed or false), tostring(report.buffs or 0),
				report.why and (" (" .. report.why .. ")") or "", tostring(Number(pcall(bar.GetWidth, bar))),
				#anchors > 0 and table.concat(anchors, " + ") or "secret", #starts > 0 and table.concat(starts, ", ")
				or "none found")
	end
	return lines
end

-- Your cast bar's Quick rows (DEFAULTS.playerCastName...): on while its page is and one isn't the game's.
local function PlayerQuickOn(db)
	if not (db and ns.StyleOn("playerCastStyle", db)) then return false end
	return (db.playerCastName or "game") ~= "game" or db.playerCastTimer == true
end
ns.CastPlayerQuickOn = PlayerQuickOn -- (Tools/offline/castquick.lua)
-- The Quick themes: whether the rows are as a theme has them; the theme shown (the one picked while it
-- matches, else the first that does, else the one picked, edited); and a pick's writes. Asked as the page
-- draws, never while you play.
local function QuickThemeMatches(theme, db)
	for _, key in ipairs(QUICK_KEYS) do
		local want, now = theme.values[key], db[key]
		if want == nil then want = DEFAULTS[key] end
		if now == nil then now = DEFAULTS[key] end
		if now ~= want then return false end
	end
	return true
end
local function QuickThemeNow(db)
	local picked = QUICK_THEMES[1]
	for _, theme in ipairs(QUICK_THEMES) do if theme.key == db.playerCastQuickTheme then picked = theme end end
	if QuickThemeMatches(picked, db) then return picked, false end
	for _, theme in ipairs(QUICK_THEMES) do
		if theme ~= picked and QuickThemeMatches(theme, db) then return theme, false end
	end
	return picked, true
end
ns.CastQuickThemeNow = function()
	local db = ns.GetDB()
	if not db then return nil end
	local theme, edited = QuickThemeNow(db)
	return theme.key, edited
end
-- (Picking one writes each row as it has it; the one shown picked again puts your changes back.)
local function QuickThemeSet(key)
	local db = ns.GetDB()
	local theme = QUICK_THEMES[1]
	for _, each in ipairs(QUICK_THEMES) do if each.key == key then theme = each end end
	for _, k in ipairs(QUICK_KEYS) do
		local want = theme.values[k]
		if want == nil then want = DEFAULTS[k] end
		db[k] = want
	end
	db.playerCastQuickTheme = theme.key
end
-- (From outside the page, a test or the welcome window: its writes, then your bar as they have it.)
ns.CastQuickPickTheme = function(key)
	QuickThemeSet(key)
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshPlateCastStyle then ns.RefreshPlateCastStyle() end
end
-- (The page's Theme row's field: rows.Segments over it.)
local quickThemeField = {
	get = function() return (QuickThemeNow(ns.GetDB())).key end,
	set = QuickThemeSet,
}
-- (The game's words as they look now, the look's font already on them, onto our copy.)
local function CopyWords(copy, text)
	copy:SetFontObject(text:GetFontObject() or _G.GameFontHighlightSmall)
	local file, size, flags = text:GetFont()
	if file then copy:SetFont(file, size, flags) end
	copy:SetText(text:GetText()) -- (after the font: else boxes in Russian)
	-- (Its color without its alpha: the game's name is faded by us (ShowPart), and its color's alpha is
	-- its alpha (rule forever.fontstring.alpha-is-color-alpha): copied whole, ours read alpha 0 and was
	-- never drawn, runs q20e8 and qc1cc.)
	local r, g, b = text:GetTextColor()
	copy:SetTextColor(r, g, b, 1)
	copy:SetAlpha(1)
	copy:SetShadowOffset(text:GetShadowOffset())
	copy:SetShadowColor(text:GetShadowColor())
end
-- The name moved is our copy of it (Copies), the game's faded, as DressAs does: the game's own never
-- moved (its place can be secret, castlook.lua). With the other kind's look on (state.as) the copy is
-- that look's, placed again here after DressAs. The box under the bar goes while the name isn't in it.
-- Run at your bar's events (Restyle) and a preview's dressing; nothing while every row is the game's.
local function PlayerQuick(bar, state, look)
	local db = ns.db
	local on = PlayerQuickOn(db)
	if not (on or state.quick) then return end
	state.quick = on or nil
	local spot = on and db.playerCastName or "game"
	local timerOn = on and db.playerCastTimer == true
	state.quickTimer = timerOn
	local text = Part(bar, "Text")
	local moved = spot ~= "game" and Usable(text) and true or false
	local wasMoved = state.quickName
	state.quickName = moved or nil
	if moved then
		local copy = Copies(bar, state)
		if not state.as then
			pcall(CopyWords, copy, text)
			ShowPart(state, text, false)
		end
		-- (Placed by one point, its left end or its middle, as wide as its words: a justify changed on a
		-- box across the bar read LEFT and still drew centered, run q3755 (rule
		-- forever.fontstring.justify-change-not-redrawn). Narrowed to the room only when the words are
		-- wider, the end cut then.)
		copy:ClearAllPoints()
		copy:SetWordWrap(false)
		copy:SetWidth(0)
		local room
		local barW = Number(pcall(bar.GetWidth, bar))
		if spot == "inbar" then
			local left = db.playerCastNameAlign == "left"
			copy:SetJustifyH(left and "LEFT" or "CENTER")
			if left then
				copy:SetPoint("LEFT", bar, "LEFT", 4, 0)
			else
				copy:SetPoint("CENTER", bar, "CENTER", timerOn and -13 or 0, 0)
			end
			room = barW and barW - 8 - (timerOn and 26 or 0)
		else
			copy:SetJustifyH("CENTER")
			copy:SetPoint("BOTTOM", bar, "TOP", 0, 3)
			room = barW
		end
		local wide = Number(pcall(copy.GetStringWidth, copy))
		if room and wide and room > 0 and wide > room then copy:SetWidth(room) end
		copy:SetShown(spot ~= "hidden" and look.plateCastText ~= false)
		ShowPart(state, Part(bar, "TextBorder"), false)
	elseif wasMoved then
		if not state.as then
			if state.asText then state.asText:Hide() end
			ShowPart(state, text, look.plateCastText ~= false)
		end
		ShowPart(state, Part(bar, "TextBorder"), ns.StyleBorder(look, "plateCastBorder") == "game" and look.plateCastText ~= false)
	end
	if timerOn then
		local timer = Timer(bar, state)
		SetFont(state, timer, look, "timer")
		UpdateTimer(bar, state)
	elseif state.timer and not look.plateCastTimer then
		state.timer:Hide()
	end
end

-- On but unchanged costs nothing (the user, 2026-12-03: "if I have styling on but everything defaulted
-- to game, that should have no effect on performance"; Core.lua's ns.SettingsGate, Tools/inert-plan.md).
-- Whether a kind of bar's look changes anything Apply would put on it: its page and tab on, and a fill,
-- border, part, font, size, timer or look-like of its own, not the game's. Kept per kind, asked again
-- only once the settings may have changed. Not changing anything: no bar hooked, no event heard, and a
-- bar styled before put back at the game's look once (Restyle), its hooks then returning first.
local PART_TICKS = { "plateCastSpark", "plateCastIcon", "plateCastShield", "plateCastImportant", "plateCastTarget",
	"plateCastText" }
local function NotOne(value)
	return math.abs((tonumber(value) or 1) - 1) > 0.001
end
local function LookChanges(id)
	local db = ns.db
	if not (db and Active(id, db)) then return false end
	if GameAs(id, db) or FrameLooked(id, db) then return true end
	if id == "PLATE" and ns.PlateTypesOn and ns.PlateTypesOn() then
		for key in pairs(OWN_KEY) do if ns.PlateTypeAny(key) then return true end end
	end
	local look = Look(id)
	if FILLS[look.plateCastFill] then return true end
	if ns.StyleBorder(look, "plateCastBorder") ~= "game" then return true end
	for _, key in ipairs(PART_TICKS) do
		if look[key] == false then return true end
	end
	-- (As SetFont reads them: SetFontOnly, ns.SetTextShadow, ns.SetTextColorOf.)
	if look.plateCastFont ~= "game" or look.plateCastOutline ~= "game" or NotOne(look.plateCastTextSize) then return true end
	local shadow = look.plateCastShadow
	if shadow == "on" or shadow == "none" or shadow == "soft" then return true end
	if look.plateCastTextColor == "custom" or look.plateCastTimer then return true end
	if NotOne(look.plateCastIconSize) then return true end
	local sized = SizedAs(id, db)
	if sized == true then return NotOne(look.plateCastWidth) or NotOne(look.plateCastHeight) end
	if type(sized) == "table" then return sized.px ~= nil or NotOne(sized.scale) end
	return false
end
-- (Your bar changes too while a Quick row isn't the game's, whatever its look.)
local function Changes(id)
	return LookChanges(id) or (id == "PLAYER" and PlayerQuickOn(ns.db))
end
local liveAsk, liveAgain = {}, {}
for _, info in ipairs(BARS) do
	local id = info[1]
	liveAsk[id], liveAgain[id] = ns.SettingsGate(function() return Changes(id) end)
end
-- (Your bar's look alone, without its Quick rows: Restyle leaves Apply out while only they change it.)
local playerLookAsk
playerLookAsk, liveAgain.PLAYER_LOOK = ns.SettingsGate(function() return LookChanges("PLAYER") end)
local function Live(id)
	return liveAsk[id or "PLATE"]()
end
ns.PlateCastLive = Live -- (the offline matrix, Tools/offline/inertplatestylematrix.lua)

local function Restyle(bar)
	local id = barIds[bar] or "PLATE"
	local state = states[bar]
	local active = Live(id)
	if not active and not (state and (state.on or state.quick)) then
		return
	end
	-- (Your bar while only its Quick rows change it: its look left the game's, no Apply, unless ours
	-- is still on it to put back.)
	local player = id == "PLAYER"
	if not player or playerLookAsk() or (state and state.on) then
		Apply(bar, id == "PLATE" and PlateBarLook(bar) or Look(id), nil, SizedAs(id))
		if FRAME_IDS[id] then
			local framed = FrameLooked(id)
			if framed or (state and state.framed) then
				local _, frameId = OwnerOf(bar)
				ns.DressCastSkin(bar, framed and (frameId or id) or nil)
				PlaceOnFrame(bar, framed)
				states[bar].framed = framed
			end
		end
		if not active or (player and not playerLookAsk()) then
			states[bar].on = false
		end
	end
	if player then PlayerQuick(bar, State(bar), Look(id)) end
	if states[bar] then states[bar].lookStamp = nil end -- (its look asked afresh: each cast's events come here)
end

-- The bar's look, kept between its events (2026-12-03, fights: Look and its
-- timer setting were asked every frame of every cast bar shown, through two
-- lookup proxies). Asked afresh at the bar's next event or show (Restyle), on a
-- settings bump (a profile, a theme, a test), and every frame while our
-- settings window or Style Studio is open (anything can change there).
local function KeptLook(bar, state)
	local stamp = ns.settingsStamp
	local canvases = ns.shownSettingsCanvases
	local open = (canvases and next(canvases) ~= nil) or (ns.StudioOpen and ns.StudioOpen()) or false
	if open or state.lookStamp ~= stamp then
		state.lookStamp = not open and stamp or nil
		local id = barIds[bar] or "PLATE"
		state.look = id == "PLATE" and PlateBarLook(bar) or Look(id)
		state.timerOn = (state.look.plateCastTimer or state.quickTimer) and true or false
	end
	return state.look, state.timerOn
end

local onEvent = ns.Profiled("Plate cast bar style", Restyle)
local onUpdate = ns.Profiled("Plate cast bar style update", function(bar)
	local state = states[bar]
	local probe = ns.plateCastProbe -- (bench perf fightcost: which bars run, and how many restyled)
	if probe then
		local id = barIds[bar] or "PLATE"
		probe[id] = (probe[id] or 0) + 1
		if state and state.on then probe[id .. " on"] = (probe[id .. " on"] or 0) + 1 end
	end
	if not (state and (state.on or state.quick)) then
		return
	end
	local look, timerOn
	if ns.perfOld and ns.perfOld.castHook then
		look = Look(barIds[bar] or "PLATE")
		timerOn = look.plateCastTimer or state.quickTimer
	else
		look, timerOn = KeptLook(bar, state)
	end
	-- (What's cast can change mid-cast: an interrupt, a shield coming up.)
	if state.filled then
		local kind = CastKind(bar)
		if kind ~= state.kind then
			Paint(bar, state, look)
		end
	end
	if timerOn then
		UpdateTimer(bar, state)
	end
end)

local function Hook(bar, id)
	if hooked[bar] then
		return
	end
	hooked[bar] = true
	barIds[bar] = id
	bar:HookScript("OnEvent", onEvent)
	bar:HookScript("OnShow", onEvent)
	ns.HookOnUpdate(bar, onUpdate)
	-- (The game's own fill and color kept, for turning ours off again.)
	-- (Resting at the game's look, state.on false: nothing of ours to keep up, first line out. Apply
	-- keeps the game's fill as ours first goes on.)
	pcall(hooksecurefunc, bar, "SetStatusBarTexture", function(self, texture)
		local state = states[self]
		if busy or not (state and state.on) then
			return
		end
		local fill = self:GetStatusBarTexture()
		local atlas = fill and fill.GetAtlas and fill:GetAtlas()
		state.ownFill = (Known(atlas) and atlas) or (Known(texture) and texture) or state.ownFill
		-- (Only our fill back, and its color: the game sets its fill on each
		-- cast's start, end and interruptible change (CastingBarMixin's
		-- UpdateBarFillTexture), inside its OnEvent, and our OnEvent hook
		-- restyles the whole bar right after, so each cast restyled twice,
		-- ~6 KB each, /perf 2026-12-04. ns.perfOld.castRefill: restyled.)
		if ns.perfOld and ns.perfOld.castRefill then
			Restyle(self)
			return
		end
		local look = KeptLook(self, state)
		local ours = FILLS[look.plateCastFill]
		if ours and state.filled then
			busy = true
			pcall(self.SetStatusBarTexture, self, ours)
			busy = false
			Paint(self, state, look)
		elseif ours or state.filled then
			Restyle(self) -- (the fill turned ours or the game's since: the whole look)
		end
	end)
	pcall(hooksecurefunc, bar, "SetStatusBarColor", function(self, r, g, b, a)
		local state = states[self]
		if busy or not (state and state.on) then
			return
		end
		-- (Kept in one table per bar, filled in place: a new one each color the game set was garbage.)
		if Known(r) and Known(g) and Known(b) and Known(a) then
			local own = state.ownColor
			if not own then
				own = {}
				state.ownColor = own
			end
			own[1], own[2], own[3], own[4] = r, g, b, a or 1
		end
		if state.filled then
			Paint(self, state, KeptLook(self, state))
		end
	end)
end

-- A plate's cast bar (WoW Forever's in CastBarsContainer), or nil.
local function BarOf(unitFrame)
	if not Usable(unitFrame) then
		return nil
	end
	local container = unitFrame.CastBarsContainer
	local bar = unitFrame.castBar or (type(container) == "table" and container.castBar) or unitFrame.CastBar
	return Usable(bar) and bar.SetStatusBarTexture and bar or nil
end

local function PersonalPlate()
	return C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
end

local function StylePlate(plate)
	if not plate or plate == PersonalPlate() then
		return
	end
	local bar = BarOf(plate.UnitFrame)
	if not bar then
		return
	end
	barPlates[bar] = plate
	if Live("PLATE") then
		Hook(bar, "PLATE")
	end
	if hooked[bar] then
		Restyle(bar)
	end
end

-- A preview's plate (PlateCopy.lua: the game's own, in a frame standing in
-- for a nameplate): its cast bar dressed as the plates' are.
function ns.StylePlateCast(plate)
	local ok, err = pcall(StylePlate, plate)
	if not ok then ns.Log("plates", "preview cast style error: " .. tostring(err)) end
end

-- The game's other cast bars, by kind: yours (retail's, Classic's, the
-- pet's for vehicles and mind control, WoW Forever's gamepad one), the
-- target's and focus's (spellbar on every client; by its name too), and the
-- bosses' and arena enemies' (retail's arena frames, the classic clients'
-- by name). Untested: the arena ones.
local GAME_BARS = {
	PLAYER = function(add)
		for _, name in ipairs({ "PlayerCastingBarFrame", "OverlayPlayerCastingBarFrame", "CastingBarFrame",
			"PetCastingBarFrame", "GamepadPlayerCastingBarFrame" }) do
			add(_G[name])
		end
	end,
	TARGET = function(add)
		for _, name in ipairs({ "TargetFrame", "FocusFrame" }) do
			add(_G[name] and _G[name].spellbar)
			add(_G[name .. "SpellBar"])
		end
	end,
	BOSS = function(add)
		for i = 1, 8 do
			local boss = _G["Boss" .. i .. "TargetFrame"]
			add(boss and boss.spellbar)
			add(_G["Boss" .. i .. "TargetFrameSpellBar"])
			add(_G["ArenaEnemyFrame" .. i .. "CastingBar"])
			add(_G["ArenaEnemyMatchFrame" .. i .. "CastingBar"])
		end
		local arena = _G.CompactArenaFrame
		if type(arena) == "table" and type(arena.memberUnitFrames) == "table" then
			for _, member in ipairs(arena.memberUnitFrames) do
				add(type(member) == "table" and member.CastingBarFrame)
			end
		end
	end,
}

-- One kind's bars: hooked once it's restyled, each dressed again.
local function StyleGame(id)
	local seen = {}
	pcall(GAME_BARS[id], function(bar)
		if not (Usable(bar) and bar.SetStatusBarTexture and bar.HookScript) or seen[bar] then
			return
		end
		seen[bar] = true
		if Live(id) then
			Hook(bar, id)
		end
		if hooked[bar] then
			Restyle(bar)
		end
	end)
end

-- (The bosses' and arena's frames come as they're needed: looked for again
-- then.) Heard only while a kind's look changes something (Live): the
-- plates' added for the nameplates', a loading screen for any other kind's,
-- the bosses' and arena's own for theirs. Nothing changed: none registered.
local watcher = CreateFrame("Frame")
local watching = {} -- [event] = registered now
local anyLive = false
local function Watch(event, on)
	on = on and true or false
	if (watching[event] or false) == on then return end
	watching[event] = on
	pcall(on and watcher.RegisterEvent or watcher.UnregisterEvent, watcher, event)
end
local function Rewatch()
	local plates = Live("PLATE")
	local boss = Live("BOSS")
	local frames = boss or Live("PLAYER") or Live("TARGET")
	anyLive = plates or frames
	Watch("NAME_PLATE_UNIT_ADDED", plates)
	Watch("PLAYER_ENTERING_WORLD", frames)
	for _, event in ipairs({ "ADDON_LOADED", "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "ARENA_OPPONENT_UPDATE" }) do
		Watch(event, boss)
	end
end
-- (Logging in: the settings are there now. Once.)
watcher:RegisterEvent("PLAYER_LOGIN")

-- Every bar again (a change on the page): each kind asked again first (a
-- refresh runs after a setting's written), heard or not by it.
function ns.RefreshPlateCastStyle()
	if not ns.db then
		return
	end
	for _, again in pairs(liveAgain) do again() end
	Rewatch()
	for id in pairs(GAME_BARS) do
		StyleGame(id)
	end
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then
		return
	end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		StylePlate(plate)
	end
end

-- (A profile loaded, a theme picked, the settings closed: on now, or on
-- before (each bar put back at the game's look once), every bar again.)
ns.Listen("SETTINGS_CHANGED", function()
	if not ns.db then return end
	local was = anyLive
	Rewatch()
	if was or anyLive then ns.RefreshPlateCastStyle() end
end)

ns.plateSleep.OnWake(function(plate) if ns.db and Live("PLATE") then StylePlate(plate) end end)

watcher:SetScript("OnEvent", function(self, event, unit)
	if not ns.db then
		return
	end
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent(event)
		for _, again in pairs(liveAgain) do again() end
		Rewatch()
		return
	end
	if event == "NAME_PLATE_UNIT_ADDED" then
		if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Plate cast style plate events") end
		if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
			local plate = C_NamePlate.GetNamePlateForUnit(unit)
			-- (Showing nothing: styled as it wakes. PlateSleep.lua.)
			if not ns.PlateAsleep(plate) then StylePlate(plate) end
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		for id in pairs(GAME_BARS) do
			StyleGame(id)
		end
	elseif event == "ADDON_LOADED" then
		if unit == "Blizzard_ArenaUI" or unit == "Blizzard_CompactRaidFrames" then
			StyleGame("BOSS")
		end
	else
		StyleGame("BOSS")
	end
end)

-- The bar's size and anchors now, its container's size, ours on it, or why not.
local function SizeReport(bar, state)
	local function Num(value)
		return value and ("%.1f"):format(value) or "?"
	end
	local function Pair(size)
		return size and size[1] and size[2] and ("%sx%s"):format(Num(size[1]), Num(size[2])) or "?"
	end
	local points, why = ReadPoints(bar)
	local anchors = {}
	for _, p in ipairs(points or {}) do
		local okName, name = pcall(function() return p[2] and p[2]:GetDebugName() end)
		anchors[#anchors + 1] = ("%s>%s %s %s,%s"):format(p[1],
			okName and Known(name) and tostring(name):match("[^.]*$") or "?", p[3], Num(p[4]), Num(p[5]))
	end
	local container = bar:GetParent()
	local own = state and state.own
	return ("bar %sx%s, anchors %s; container %sx%s (own height %s, ours %s); bar height by its ground %s (own %s, ours %s); icon %s (own %s); own %sx%s; ours %s%s"):format(
		Num(Number(pcall(bar.GetWidth, bar))), Num(Number(pcall(bar.GetHeight, bar))),
		points and (#anchors > 0 and table.concat(anchors, " + ") or "none") or why,
		Num(container and Number(pcall(container.GetWidth, container))),
		Num(container and Number(pcall(container.GetHeight, container))),
		Num(state and state.containerOwn), Num(state and state.containerHeight),
		Num(OwnHeight(bar)), Num(state and state.ownHeight), Num(state and state.barHeight),
		Pair(bar.Icon and Usable(bar.Icon) and { Number(pcall(bar.Icon.GetWidth, bar.Icon)),
			Number(pcall(bar.Icon.GetHeight, bar.Icon)) }), Pair(state and state.iconOwn),
		Num(own and own.width), Num(own and own.height),
		tostring(state and state.sized or false), state and state.sizeWhy and (" (" .. state.sizeWhy .. ")") or "")
end

-- For /cine debug plates: where the target plate's cast bar is, its fields,
-- what it's casting as we read it, and what's ours on it.
function ns.DescribePlateCastBar(unitFrame)
	local bar = BarOf(unitFrame)
	if not bar then
		local container = unitFrame and unitFrame.CastBarsContainer
		return "none found (castBar " .. tostring(unitFrame and unitFrame.castBar ~= nil) .. ", container "
			.. tostring(container ~= nil) .. ")"
	end
	local function Say(value)
		if not Known(value) then
			return "secret"
		end
		return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
	end
	local fields = {}
	for field, value in pairs(bar) do
		if type(field) == "string" and type(value) == "table"
			and select(2, pcall(function() return value.GetObjectType ~= nil end)) == true then
			local okType, kind = pcall(value.GetObjectType, value)
			local okShown, shown = pcall(value.IsShown, value)
			local okAlpha, alpha = pcall(value.GetAlpha, value)
			fields[#fields + 1] = ("%s:%s%s a=%s"):format(field, okType and tostring(kind) or "?",
				(okShown and Known(shown) and not shown) and "(hidden)" or "", okAlpha and Say(alpha) or "?")
		end
	end
	table.sort(fields)
	local fill = bar:GetStatusBarTexture()
	local okAtlas, atlas = pcall(function() return fill and fill:GetAtlas() end)
	local okTexture, texture = pcall(function() return fill and fill:GetTexture() end)
	local kind, secret = CastKind(bar)
	local state = states[bar]
	return ("%s; barType=%s casting=%s channeling=%s notInterruptible=%s unit=%s value=%s/%s; we read %s%s; "
		.. "fill atlas=%s texture=%s; page %s, hooked %s, styled %s, game fill %s; size: %s; fields: %s"):format(
		bar == unitFrame.castBar and "castBar" or (bar == unitFrame.CastBar and "CastBar" or "CastBarsContainer.castBar"),
		Say(bar.barType), Say(bar.casting), Say(bar.channeling), Say(bar.notInterruptible), Say(bar.unit),
		Say(bar.value), Say(bar.maxValue), kind, secret ~= nil and " (can't-interrupt secret)" or "",
		okAtlas and Say(atlas) or "?", okTexture and Say(texture) or "?",
		tostring(Active("PLATE")), tostring(hooked[bar] == true), tostring(state and state.on),
		tostring(state and state.ownFill), SizeReport(bar, state), table.concat(fields, ", "))
end

-- The page.
-- (Each: its label, icon and spell, the spell's name in the game's own words.)
local SAMPLES = {
	{ "Casting", "Interface\\Icons\\Spell_Fire_FlameBolt", 133, "Fireball" },
	{ "Channeling", "Interface\\Icons\\Spell_Shadow_SiphonMana", 689, "Drain Life", channel = true },
	{ "Can't be interrupted", "Interface\\Icons\\Spell_Shadow_ShadowBolt", 686, "Shadow Bolt", locked = true },
}
local function SpellName(id, fallback)
	local ok, name = pcall(function()
		return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or (GetSpellInfo and GetSpellInfo(id))
	end)
	return ok and type(name) == "string" and name or fallback
end
local SAMPLE_TIME = 2.5 -- seconds a sample cast takes, over and over
local SAMPLE_W = 140 -- a sample plate's width (the game's are about 258 wide)
-- The game's own fills while a cast fills (its CastingBarTypeInfo, Forever
-- and retail: the same atlases on both, read in game 2026-11-19), the classic
-- smooth one where there's none.
local GAME_ATLAS = { cast = "ui-castingbar-filling-standard", channel = "ui-castingbar-filling-channel",
	locked = "ui-castingbar-uninterruptable" }
local GAME_COLORS = { cast = { 1, 0.7, 0 }, channel = { 0, 1, 0 }, locked = { 0.7, 0.7, 0.7 } }
local function GameAtlas(kind)
	local atlas = GAME_ATLAS[kind]
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) and atlas or nil
end

-- The game's nameplate cast bar layout for your nameplate settings, as its
-- own code lays it out (rules all.plate.castbar-layout-by-style and
-- all.plate.castbar-sizes: Blizzard_NamePlates' ApplyStyleAndAnchoring and
-- NamePlateConstants). Where the icon and name go is the nameplateStyle
-- CVar's pick, not the client's: Block, CastFocus and Classic put the name in
-- the bar, the rest under it beside the icon. Sizes are the constants times
-- the nameplateSize scale. The game's own constants where it has them, else
-- each client's (Forever's are its Camelot file's).
local PLATE_CONSTANTS = {
	forever = { width = 190, inset = 12, small = 6, icon = 10 },
	retail = { width = 230, inset = 12, small = 10, icon = 12 },
}
local PLATE_SCALES = { { 0.75, 0.8 }, { 1, 1 }, { 1.25, 1.25 }, { 1.4, 1.4 }, { 1.6, 1.6 } }
local STYLE = { modern = 0, thin = 1, block = 2, healthFocus = 3, castFocus = 4, legacy = 5, classic = 6 }
function ns.PlateCastLayout(style, size)
	local function CVarNumber(name)
		local ok, value = pcall(GetCVar, name)
		return ok and tonumber(value) or nil
	end
	style = style or CVarNumber("nameplateStyle") or STYLE.modern
	size = size or CVarNumber("nameplateSize") or 2
	if not PLATE_SCALES[size] then size = 2 end
	local own = PLATE_CONSTANTS[ns.isRetail and "retail" or "forever"]
	local live = type(_G.NamePlateConstants) == "table" and _G.NamePlateConstants or {}
	local function Constant(key, fallback)
		local value = live[key]
		return type(value) == "number" and value or fallback
	end
	local classic = style == STYLE.classic
	local h, v = PLATE_SCALES[size] and PLATE_SCALES[size][1] or 1, PLATE_SCALES[size] and PLATE_SCALES[size][2] or 1
	-- (Classic's own scale table: the same both ways, Small 0.8.)
	if classic and size == 1 then h = 0.8 end
	local scales = classic and live.NAME_PLATE_SCALES_CLASSIC_STYLE or live.NAME_PLATE_SCALES
	local scale = type(scales) == "table" and scales[size]
	if type(scale) == "table" and type(scale.horizontal) == "number" and type(scale.vertical) == "number" then
		h, v = scale.horizontal, scale.vertical
	end
	local inset = Constant("HORIZONTAL_INSET", own.inset)
	local plateW = classic and Constant("CLASSIC_NAME_PLATE_WIDTH", 152) or Constant("NAME_PLATE_WIDTH", own.width)
	local height
	if classic then
		height = Constant("CLASSIC_CAST_BAR_HEIGHT", 10)
	elseif style == STYLE.castFocus or style == STYLE.block then
		height = Constant("LARGE_CAST_BAR_HEIGHT", 16)
	else
		height = Constant("SMALL_CAST_BAR_HEIGHT", own.small)
	end
	local container = (plateW - 2 * inset) * h
	return {
		style = style, size = size, h = h, v = v, classic = classic,
		inside = classic or style == STYLE.block or style == STYLE.castFocus,
		-- (Classic's bar sits in its border: 20.75 in from the left, 3.5 from the right.)
		width = classic and container - 24.25 * h or container, container = container,
		height = height * v,
		icon = Constant("CAST_BAR_ICON_HEIGHT", own.icon) * v,
		shieldW = 10 * v, shieldH = 12 * v,
		hideIconLocked = not classic,
	}
end

-- The old stand-in for the game's bar, drawn by hand: a status bar with its
-- parts by the same names. Only where the game's template can't be made.
local function MakeDrawnSample(parent, info)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetSize(SAMPLE_W, 7)
	bar:SetMinMaxValues(0, 1)
	local background = bar:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 0.5)
	bar.Background = background
	bar.Border = Lines(bar, 0.75, 0.75, 0.75, 0.8)
	local icon = bar:CreateTexture(nil, "OVERLAY")
	-- (Laid out as the game's: retail's icon and spell name under the bar,
	-- at its left; elsewhere the icon at the bar's left, the name on it.)
	icon:SetSize(13, 13)
	if ns.isRetail then
		icon:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
	else
		icon:SetPoint("RIGHT", bar, "LEFT", -3, 0)
	end
	-- (The spell's own icon, the game's current art. Not filtered smooth: SetTexture with a
	-- filter mode crashed the game on retail as the page was made.)
	local art = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(info[3]) or info[2]
	icon:SetTexture(art)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	bar.Icon = icon
	local shield = bar:CreateTexture(nil, "OVERLAY", nil, 1)
	shield:SetSize(20, 24)
	shield:SetPoint("CENTER", icon, "CENTER", 0, -1)
	if not (shield.SetAtlas and pcall(shield.SetAtlas, shield, "nameplates-InterruptShield")) then
		shield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Small-Shield")
	end
	shield:SetShown(info.locked == true)
	bar.BorderShield = shield
	local spark = bar:CreateTexture(nil, "OVERLAY", nil, 2)
	spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
	spark:SetBlendMode("ADD")
	spark:SetSize(12, 16)
	bar.Spark = spark
	local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	if ns.isRetail then
		text:SetPoint("LEFT", icon, "RIGHT", 2, 0)
	else
		text:SetPoint("CENTER", bar, "CENTER", 0, 0)
	end
	text:SetText(SpellName(info[3], info[4]))
	bar.Text = text
	bar.channeling = info.channel or nil
	bar.casting = not info.channel or nil
	bar.notInterruptible = info.locked or false
	bar.barType = info.locked and "uninterruptable" or (info.channel and "channel" or "standard")
	return bar
end

-- The samples: the game's own cast bars, made from its templates (Preview
-- Match plan, Tools/preview-match-plan.md: both clients make these clean,
-- 2026-11-19), so a preview of the game's look is the game's bar, and our
-- styling dresses it by the same part names as the real ones. Its sizes and
-- layout as the game's code sets them (Blizzard's CastingBarFrame.xml and
-- SetLook, its nameplate bar's ApplyStyleAndAnchoring):
--   player: yours, CastingBarFrameTemplate in its CLASSIC look, 208x11, the
--     name centered under it on its box, no icon;
--   unit: target and focus, SmallCastingBarFrameTemplate at 150x10 (as
--     TargetSpellBarTemplate), the icon at its left, the name under it;
--   boss: the same at 120x10 (BossSpellBarTemplate);
--   plate: NamePlateCastingBarTemplate, as wide as a plate's (Forever read
--     207.5x7.5 in game), its icon and the name as the game places them.
local SAMPLE_KINDS = {
	player = { "CastingBarFrameTemplate", 208, 11, look = "CLASSIC" },
	unit = { "SmallCastingBarFrameTemplate", 150, 10 },
	boss = { "SmallCastingBarFrameTemplate", 120, 10 },
	-- (The plate's size is your nameplate settings': ns.PlateCastLayout.)
	plate = { "NamePlateCastingBarTemplate", 206, ns.isRetail and 10 or 7.5 },
}
-- (The parts our styling knows; the rest of the template's effects, its
-- glows and flakes, hidden: the game shows them only as a cast goes off.)
local SAMPLE_PARTS = { Background = true, Border = true, TextBorder = true, Text = true, Icon = true,
	Spark = true, BorderShield = true }
local function Quiet(bar)
	pcall(bar.UnregisterAllEvents, bar)
	for _, script in ipairs({ "OnEvent", "OnUpdate", "OnShow", "OnHide" }) do pcall(bar.SetScript, bar, script, nil) end
	for key, value in pairs(bar) do
		if type(key) == "string" and not SAMPLE_PARTS[key] and type(value) == "table" and value ~= bar
			and value.Hide and value.GetObjectType and value:GetObjectType() ~= "AnimationGroup" then
			pcall(value.Hide, value)
		end
	end
end
-- The plate's parts as the game's code places them for your nameplate style
-- (ns.PlateCastLayout; until 2026-11-23 placed by client, which put Forever's
-- name on the bar where your Thin style has it under the bar).
local function PlacePlateParts(bar)
	local layout = ns.PlateCastLayout()
	local icon, text, shield = bar.Icon, bar.Text, bar.BorderShield
	bar:SetSize(layout.width, layout.height)
	icon:SetSize(layout.icon, layout.icon)
	icon:ClearAllPoints()
	text:ClearAllPoints()
	if layout.classic then
		-- (The border's left end holds the icon: the border is the container's
		-- width, the bar inset in it.)
		icon:SetPoint("CENTER", bar, "LEFT", -9.25 * layout.h, 0)
		text:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -1 * layout.v)
		text:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, -1 * layout.v)
		text:SetJustifyH("CENTER")
	else
		if layout.inside then
			icon:SetPoint("LEFT", bar, "LEFT", 0, 0)
		else
			icon:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
		end
		text:SetPoint("LEFT", icon, "RIGHT", 2, 0)
		-- (The game never sets it: its font's own CENTER, which with one point
		-- reads the same as LEFT. CENTER in game, Preview Match 2026-11-23.)
		text:SetJustifyH("CENTER")
	end
	if shield then
		shield:ClearAllPoints()
		if layout.classic then
			pcall(shield.SetTexture, shield, "Interface\\CastingBar\\UI-CastingBar-Small-Shield")
			shield:SetPoint("TOPLEFT", bar, "TOPLEFT", -20 * layout.h, 11 * layout.v)
			shield:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 13 * layout.h, -13 * layout.v)
		else
			shield:SetSize(layout.shieldW, layout.shieldH)
			shield:SetPoint("RIGHT", icon, "RIGHT", 0, 0)
		end
	end
	-- (Classic's own border and spark: the others' bar has neither.)
	if layout.classic then
		local border = bar.classicBorder
		if not border then
			border = bar:CreateTexture(nil, "OVERLAY", nil, -1)
			border:SetTexture("Interface\\Tooltips\\Nameplate-Border-Castbar")
			border:SetTexCoord(0, 1, 0.5, 1)
			bar.classicBorder = border
		end
		border:ClearAllPoints()
		border:SetSize(128 * layout.h, 16 * layout.v)
		border:SetPoint("CENTER", bar, "CENTER", -8.625 * layout.h, -0.5 * layout.v)
		border:Show()
		if bar.Spark then
			bar.Spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
			bar.Spark:SetSize(32, 32)
		end
	elseif bar.classicBorder then
		bar.classicBorder:Hide()
	end
	bar.plateLayout = layout
	return layout
end
local sampleCount = 0
local function MakeSample(parent, info, kind)
	local spec = SAMPLE_KINDS[kind or "plate"] or SAMPLE_KINDS.plate
	-- (Named: the templates anchor parts to "$parent", which only finds a
	-- named bar; unnamed, the game warned "Couldn't find relative frame:
	-- $parent" and the icon had no place. Forever 2026-11-19.)
	sampleCount = sampleCount + 1
	-- (Yours locked to your player frame in Edit Mode: the game gives it its
	-- unit frame look, 150x10, the name over the bar and no text box (rule
	-- all.castbar.player-look-attached).)
	local look, width, height = spec.look, spec[2], spec[3]
	local real = kind == "player" and _G.PlayerCastingBarFrame
	local attached = type(real) == "table" and real.attachedToPlayerFrame == true
	if attached then look, width, height = "UNITFRAME", 150, 10 end
	local ok, bar = pcall(CreateFrame, "StatusBar", "CinematicCastSample" .. sampleCount, parent, spec[1])
	if not (ok and bar and bar.Text and bar.Icon and bar.Spark) then
		local drawn = MakeDrawnSample(parent, info)
		drawn.sampleKind = kind
		if kind == "plate" then
			local layout = PlacePlateParts(drawn)
			drawn.gameW = layout.width
			drawn.Icon:SetShown(not (info.locked and layout.hideIconLocked))
		elseif attached then
			drawn:SetSize(width, height)
			drawn.gameW, drawn.attached = width, true
		end
		return drawn
	end
	if look and bar.SetLook then pcall(bar.SetLook, bar, look) end
	Quiet(bar)
	bar:SetSize(width, height)
	bar.attached = attached or nil
	bar:SetMinMaxValues(0, 1)
	bar:Show()
	local layout = kind == "plate" and PlacePlateParts(bar)
	local art = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(info[3]) or info[2]
	bar.Icon:SetTexture(art)
	-- (Yours shows no icon in the game, nor a plate's that can't be interrupted,
	-- the shield in its place, but in the Classic plate style both show.)
	bar.Icon:SetShown(kind ~= "player" and not (layout and info.locked and layout.hideIconLocked))
	if bar.BorderShield then bar.BorderShield:SetShown(info.locked == true and kind ~= "player") end
	bar.Text:SetText(SpellName(info[3], info[4]))
	bar.Text:Show()
	bar.Spark:Show()
	-- (Your bar's spark glows on a plain cast: its StandardGlow, trailing
	-- behind the spark on the filled part, its right edge 2 px short of the
	-- spark's middle, as read off your real bar in game (Preview Match,
	-- Forever 2026-11-19: 37x12). Centered on the spark it stuck out past the
	-- fill and the bar's end.)
	local glow = bar.StandardGlow
	if kind == "player" and not attached and glow and not info.channel and not info.locked then
		glow:ClearAllPoints()
		glow:SetPoint("RIGHT", bar.Spark, "CENTER", -2, 0)
		glow:Show()
		bar.glow = glow
	end
	local fill = not (layout and layout.classic) and GameAtlas(info.locked and "locked" or (info.channel and "channel" or "cast"))
	if fill then bar:SetStatusBarTexture(fill) else bar:SetStatusBarTexture(FILLS.smooth) end
	bar.gameW, bar.fromTemplate, bar.sampleKind = layout and layout.width or width, spec[1], kind
	bar.channeling = info.channel or nil
	bar.casting = not info.channel or nil
	bar.notInterruptible = info.locked or false
	bar.barType = info.locked and "uninterruptable" or (info.channel and "channel" or "standard")
	return bar
end

-- A sample bar as a look says: the game's fill and colors where it has none.
-- (The pages' previews and the Preview Match test's, Dev/PreviewMatch.lua.)
local function DressSample(bar, info, look, sized)
	if not FILLS[look.plateCastFill] then
		local kind = info.locked and "locked" or (info.channel and "channel" or "cast")
		-- (A Classic style plate's bar is the plain bar tinted, as the game's
		-- classicStyleCastBar fill: CastingBarMixin.)
		local atlas = not (bar.plateLayout and bar.plateLayout.classic) and GameAtlas(kind)
		if atlas and bar.SetStatusBarTexture then
			bar:SetStatusBarTexture(atlas)
			bar:SetStatusBarColor(1, 1, 1)
		else
			bar:SetStatusBarTexture(FILLS.smooth)
			bar:SetStatusBarColor(unpack(GAME_COLORS[kind]))
		end
	end
	Apply(bar, look, true, sized)
	-- (Yours with its Quick rows, as your real bar has them.)
	if bar.sampleKind == "player" then PlayerQuick(bar, State(bar), look) end
	-- (Yours is the one the theme's Interface Recolor tints: its irCast row.)
	if bar.sampleKind == "player" and ns.RecolorLike then ns.RecolorLike(bar, "irCast") end
end

-- Dev copy's Preview Match test: a sample as a page's preview makes it (kind:
-- player, unit, boss or plate; sample 1 casting, 2 channeling, 3 can't be
-- interrupted), dressed as row id's look now (:Refresh), stopped at value.
function ns.MakeCastLookSample(parent, kind, sample, id, value)
	local info = SAMPLES[sample or 1]
	local bar = MakeSample(parent, info, kind)
	function bar:Refresh()
		DressSample(self, info, Look(id), not id or SizedAs(id, ns.GetDB()))
		self:SetValue(value or 0.4)
		self.Spark:SetPoint("CENTER", self, "LEFT", self:GetWidth() * (value or 0.4), 0)
	end
	bar:Refresh()
	return bar
end

local TAB_NAMES = {}
for _, info in ipairs(BARS) do TAB_NAMES[info[1]] = info[2] end

-- A cast bar page: a preview, then a row per kind of bar spec.ids has
-- (Default first, spec.default), each with its These bars pick and a Look
-- panel (the Style pages' template, StylePages.lua's rows.Look): Bar, Icon,
-- Text and Border. A kind's settings are its own copy (<key>_<ID>) while
-- These bars says Their own look, else the Default row's (its panel greyed)
-- or the game's. Two pages (2026-11-16): the unit frames' (Default, yours,
-- target & focus, boss & arena: the Unit Frames icon's Cast Style tab) and
-- the nameplates' (Cast Bar Style, the Nameplates hub's), its Default the
-- unit frames' page's. spec: page, title, intro, ids, default, tabs (the
-- page's icon's tabs: ns.ShowInTabs' key), defaultName (Default's, where
-- it isn't on this page).
-- (The parts' box in a plate's own units, from its top-left: { left, right,
-- top, bottom }, down counting up. nil while it isn't laid out.)
local function PlateBox(plate, parts)
	local pl, pt, ps = plate:GetLeft(), plate:GetTop(), plate:GetEffectiveScale()
	if not (pl and pt and ps and ps > 0) then return nil end
	local l, r, t, b
	for _, part in pairs(parts) do
		if type(part) == "table" and part.IsShown and part:IsShown() and part.GetLeft then
			local rl, rr, rt, rb = part:GetLeft(), part:GetRight(), part:GetTop(), part:GetBottom()
			if rl and rr and rt and rb then
				local k = part:GetEffectiveScale() / ps
				rl, rr, rt, rb = rl * k - pl, rr * k - pl, pt - rt * k, pt - rb * k
				l, r = math.min(l or rl, rl), math.max(r or rr, rr)
				t, b = math.min(t or rt, rt), math.max(b or rb, rb)
			end
		end
	end
	if not l then return nil end
	return { l, r, t, b }
end

-- A row's These bars: the game's look (all but the nameplates'), the
-- Default row's, or its own; one choice over plateCastOn_ and plateCastOwn_.
-- (Out of the page's build, 2026-12-03: the Style Studio's cast editor reads
-- them, ns.CastLookPick, with the pages made on first open.)
local function LookPick(id)
	local db = ns.GetDB()
	if not (db and id) then return nil end
	if id ~= "PLATE" and not db["plateCastOn_" .. id] then return "game" end
	if db["plateCastGameAs_" .. id] then return "other" end
	if FRAME_IDS[id] and db["plateCastFrame_" .. id] then return "frame" end
	return db["plateCastOwn_" .. id] and "own" or "default"
end
ns.CastLookPick = LookPick
local function PickLook(id, value)
	local db = ns.GetDB()
	if id ~= "PLATE" then db["plateCastOn_" .. id] = value ~= "game" end
	db["plateCastGameAs_" .. id] = value == "other"
	if FRAME_IDS[id] then db["plateCastFrame_" .. id] = value == "frame" end
	if value == "game" or value == "other" then return end
	if value == "frame" then
		db["plateCastOwn_" .. id] = false
		return
	end
	-- (Their own the first time: they start from Default's settings.)
	if value == "own" and not db["plateCastStarted_" .. id] then
		for _, key in ipairs(BAR_KEYS) do db[key .. "_" .. id] = db[key] end
		db["plateCastStarted_" .. id] = true
	end
	db["plateCastOwn_" .. id] = value == "own"
end
ns.CastPickLook = PickLook

local function BuildCastPage(kit, spec)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L[spec.title])
	if spec.tabs then
		local tabs = ns.PageTabs(content, ns.ShowInTabs(spec.tabs), ns.ShowInIndex(spec.tabs, spec.page))
		title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	else
		title:SetPoint("TOPLEFT", 16, -16)
	end
	local intro = kit.PageIntro(content, title, spec.intro)

	-- The row shown in the preview (nil: Default): the last one whose panel
	-- was opened (to start with: the page's own row, without a Default).
	local editing = (spec.tabs == "units" and spec.ids[1]) or (not spec.default and spec.ids[1]) or nil
	local preview -- (below: drawn again as each setting changes)
	local panels = {} -- [id or "DEFAULT"] = its panel's sample, once made
	local function Changed()
		ns.RefreshPlateCastStyle()
		if preview then preview:Refresh() end
		for _, sample in pairs(panels) do
			if sample:IsVisible() then sample:Refresh() end
		end
	end

	local switch = kit.PageSwitch(content, spec.switch, L["Enable Page"],
		L["When on, the cast bars look the way this page sets them. When off, they use the game's own look."], intro, Changed)
	-- (The nameplates' Cast Bars tab under Nameplate Style's mock chrome (Tools/style-studio/
	-- page-mock.html, 2026-11-25): its title and switch the chrome's, one plate casting on a
	-- plain stage, the cast editor's parts beside it as the Default tab's.)
	local mock = spec.tabs == "plates" and content.mockHead ~= nil and ns.StyleEditorPage ~= nil
	if mock then ns.MockPageHeader(content, spec.page, title, intro, switch) end
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md. Not indented
	-- a step more, to keep the change small.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local rows = ns.StyleRows(kit, content, stack, Changed, spec.switch)

	-- The preview: a cast, a channel and one that can't be interrupted, filling
	-- again and again, over the Style pages' scene.
	local PREVIEW_W, PREVIEW_H = 480, 150
	if mock then PREVIEW_W, PREVIEW_H = 268, 170 end
	preview = CreateFrame("Frame", nil, content)
	preview:SetSize(PREVIEW_W, PREVIEW_H)
	if mock then
		preview.fixedWidth, preview.minHeight = 268, 170 -- (beside the settings, as the Default tab's)
	end
	ns.castPreviews = ns.castPreviews or {} -- (by page: the offline checks find it, Tools/offline/castframe.lua)
	ns.castPreviews[spec.page] = preview
	stack:Add(preview, "label")
	ns.StylePopout(preview, kit.Tooltip) -- (StylePages.lua)
	local caption = kit.Label(preview, "GameFontDisableSmall", L["Preview"])
	caption:SetPoint("TOPLEFT", 6, -5)
	caption.searchSkip = true
	ns.StyleScene(preview, 0.6, 0.8) -- (StylePages.lua; Nameplate Style's tabs too, not black: the user 2026-11-25)
	if mock then
		caption:Hide()
		if ns.SoftEdge then ns.SoftEdge(preview) end -- (a thin soft line round it, the user 2026-11-26)
		-- (No scene button on its stage: it sat on the Preview list, the user 2026-11-25 "hide scenic
		-- button". The Default tab's has none either.)
		if preview.backButton then preview.backButton:Hide() end
		preview.backButton = nil
	end
	local samples = {}
	preview.samples = samples
	-- Three samples, each the game's own bar (MakeSample), as the game lays
	-- it out: on the nameplates' page three plates (the health bar with the
	-- unit's name in it, the cast bar under it) casting, channeling and
	-- casting what can't be interrupted; on the unit frames' page yours, your
	-- target's and a boss's, each under its unit frame's bars and dressed as
	-- its own row says (2026-11-19: they were three of one made-up bar).
	-- (Spread over the scene as plates over units, each scaled with however
	-- big the page makes the preview: in one row at one size they sat close
	-- together at its top, the rest of it empty.)
	-- (spec.slots: { row id, sample kind, which of SAMPLES } each; the plates'
	-- page's places as parts of the preview's width and height (SPOTS), the
	-- unit frames' pages' in a row (PlaceSamples). The unit frames' page: the
	-- target's and a boss's, under their frames' bars; Your Cast Bar's: yours
	-- alone, in the middle, as the game has it (its own tab since 2026-11-20,
	-- user: it isn't a unit frame's).)
	local units = spec.tabs == "units"
	local SLOTS = spec.slots or { { "PLATE", "plate", 1 }, { "PLATE", "plate", 2 }, { "PLATE", "plate", 3 } }
	local SPOTS = spec.spots or { { 0.24, 0.3 }, { 0.5, 0.58 }, { 0.76, 0.3 } }
	if mock then SLOTS, SPOTS = { { "PLATE", "plate", 1 } }, { { 0.5, 0.48 } } end -- (one plate casting)
	if spec.previewH then
		PREVIEW_H = spec.previewH
		preview:SetHeight(PREVIEW_H)
	end
	local plates = {}
	preview.plates = plates
	local function PlaceSamples(_, width, height)
		width, height = width or PREVIEW_W, height or PREVIEW_H
		-- (Plates are as wide as the game's, about 206: the two up top at
		-- the sides mustn't meet.)
		-- (A unit frame over its cast bar: side by side in a row, a gap between,
		-- as big as the row fits the preview under its caption, none on another.
		-- Until 2026-11-25 each had a share round a fixed spot, which let the
		-- target's frame run into the boss's.)
		if units then
			local GAP, PAD, TOP = 16, 8, 20
			local sumW, maxH = 0, 1
			for _, plate in ipairs(plates) do
				sumW = sumW + math.max(plate:GetWidth() or 0, 1)
				maxH = math.max(maxH, plate:GetHeight() or 0)
			end
			local scale = math.min(1.6, (width - 2 * PAD - GAP * (#plates - 1)) / sumW, (height - TOP - PAD) / maxH)
			scale = math.max(0.2, scale)
			local x = (width - sumW * scale - GAP * (#plates - 1)) / 2
			for _, plate in ipairs(plates) do
				local pw, ph = math.max(plate:GetWidth() or 0, 1), plate:GetHeight() or 0
				local y = TOP + (height - TOP - PAD - ph * scale) / 2
				plate:SetScale(scale)
				plate:ClearAllPoints()
				plate:SetPoint("TOPLEFT", preview, "TOPLEFT", x / scale, -y / scale)
				x = x + pw * scale + GAP
			end
			return
		end
		local most = 0.5 * width / ns.PlateCastLayout().container
		local scale = math.max(0.7, math.min(1.6, width / 340, most))
		-- (One plate on the narrow stage: as big as fits with a margin. 1.4 ran past its left
		-- edge, run q1a4c.)
		if mock and plates[1] then scale = math.min(1.4, 0.86 * width / math.max(plates[1]:GetWidth() or 1, 1)) end
		for i, plate in ipairs(plates) do
			plate:SetScale(scale)
			plate:ClearAllPoints()
			plate:SetPoint("CENTER", preview, "TOPLEFT", width * SPOTS[i][1] / scale, -height * SPOTS[i][2] / scale)
		end
	end
	local function SlotLabel(i, info)
		if not units then return L[info[1]] end
		return L[TAB_NAMES[SLOTS[i][1]] or SLOTS[i][1]]
	end
	for i, slot in ipairs(SLOTS) do
		local info = SAMPLES[slot[3]]
		local bar = MakeSample(preview, info, slot[2])
		bar.info = info
		local barW = bar.gameW or SAMPLE_W
		local plate = CreateFrame("Frame", nil, preview)
		plate:SetSize(barW, 26)
		plates[i] = plate
		bar:SetParent(plate)
		local health = CreateFrame("StatusBar", nil, plate)
		health:SetSize(barW, 13)
		health:SetPoint("TOP", plate, "TOP", 0, 0)
		plate.plateHealth = health -- (sized to its cast bar on the nameplates' page: preview:Refresh)
		health:SetStatusBarTexture(FILLS.flat)
		health:SetStatusBarColor(0.8, 0.1, 0.1)
		health:SetMinMaxValues(0, 1)
		health:SetValue(0.85 - (i - 1) * 0.2)
		local ground = health:CreateTexture(nil, "BACKGROUND")
		ground:SetAllPoints()
		ground:SetColorTexture(0, 0, 0, 0.6)
		Lines(health, 0, 0, 0, 1)
		local name = health:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		name:SetPoint("LEFT", 3, 0)
		name:SetPoint("RIGHT", -3, 0)
		name:SetJustifyH("LEFT")
		name:SetWordWrap(false)
		name:SetText(SlotLabel(i, info))
		name.searchSkip = true
		bar:SetPoint("TOP", health, "BOTTOM", 0, -2)
		bar.offset = (i - 1) * 0.3
		-- (Its unit frame, as the Unit Frames preview draws it: the game's own frame
		-- copied, or a theme's. The drawn bars over it only as a stand-in.)
		if units and ns.MakeUnitFrameSample then
			local frameId = slot[1] == "PLAYER" and "PLAYER" or "TARGET"
			-- (No target of target: the game's common case, your target alone (user
			-- 2026-11-25, its cast bar under its buffs). With one up the game moves
			-- the bar under it, a case the preview needn't show.)
			plate.unitFrame = ns.MakeUnitFrameSample(plate, frameId, slot[1] == "BOSS" and "BOSSCAST" or frameId, false)
			plate.caption = plate:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			plate.caption:SetText(SlotLabel(i, info))
			plate.caption.searchSkip = true
			health:Hide()
		end
		bar.slotId = units and slot[1] or editing
		samples[i] = bar
		-- (The unit frames' page: a unit frame's bars, health and mana, dressed as
		-- the Unit Frames page says, the cast bar under them: preview:Refresh.)
		if units then
			local power = CreateFrame("StatusBar", nil, plate)
			power:SetSize(barW, 5)
			power:SetPoint("TOP", health, "BOTTOM", 0, -2)
			power:SetMinMaxValues(0, 1)
			power:SetValue(0.6 + (i - 1) * 0.1)
			local powerGround = power:CreateTexture(nil, "BACKGROUND")
			powerGround:SetAllPoints()
			powerGround:SetColorTexture(0, 0, 0, 0.6)
			plate:SetHeight(42)
			plate.health, plate.power, plate.ground = health, power, ground
			if plate.unitFrame then power:Hide() end
			bar.frameBars = plate
		end
	end
	PlaceSamples(nil, PREVIEW_W, PREVIEW_H)
	preview:HookScript("OnSizeChanged", PlaceSamples)
	-- (A look with some settings in place of its own: a choice pointed at in a
	-- Look panel, never saved. General's picked: as the row's own resolves it.)
	local function LookOver(id, over)
		local look = Look(id)
		if not over then return look end
		return setmetatable({}, { __index = function(_, key)
			local value = over[key]
			if value == nil or ns.IsGeneralStyle(value) then return look[key] end
			return value
		end })
	end
	local Dress = DressSample
	-- (A sample's unit frame bars as that frame looks, and its cast bar under
	-- them: right under, in the frame's border, with the Unit frame's look.)
	-- (With its unit frame (MakeUnitFrameSample): the cast bar under the frame as
	-- the game has it, room for a row of buffs between; joined to it, under its
	-- bars. Yours alone when it isn't joined. The plate the size of it all.)
	local AURA_ROOM = 8 -- (under the frame's auras and its target of target, which its size takes in)
	-- (Edit Mode's lock on your bar can change while the page is up: each
	-- refresh follows it, its look and size as the game's then.)
	local function SyncAttached(bar)
		if bar.sampleKind ~= "player" then return end
		local real = _G.PlayerCastingBarFrame
		local attached = type(real) == "table" and real.attachedToPlayerFrame == true or nil
		if attached == bar.attached then return end
		bar.attached = attached
		if bar.fromTemplate and bar.SetLook then pcall(bar.SetLook, bar, attached and "UNITFRAME" or "CLASSIC") end
		local width = attached and 150 or SAMPLE_KINDS.player[2]
		bar:SetSize(width, attached and 10 or SAMPLE_KINDS.player[3])
		bar.gameW = width
		if bar.glow then bar.glow:SetShown(not attached) end
	end
	local function DressUnitFrame(bar, framed, id)
		SyncAttached(bar)
		local plate = bar.frameBars
		local sample = plate.unitFrame
		sample:Refresh()
		local unit = sample.unit
		-- (Yours locked to your frame in Edit Mode hangs under it, as the game's.)
		local alone = id == "PLAYER" and not framed and not bar.attached
		sample:SetShown(not alone)
		plate.caption:SetShown(not alone)
		bar:ClearAllPoints()
		sample:ClearAllPoints()
		sample:SetPoint("TOPLEFT", plate, "TOPLEFT", 0, -14)
		plate.caption:ClearAllPoints()
		plate.caption:SetPoint("BOTTOMLEFT", sample, "TOPLEFT", 2, 2)
		local barW = bar.gameW or SAMPLE_W
		local room = bar.Icon:IsShown() and bar.Icon:GetAlpha() > 0 and bar.Icon:GetWidth() + 4 or 0
		if alone then
			bar:SetWidth(barW)
			bar:SetPoint("TOP", plate, "TOP", 0, 0)
			plate:SetSize(barW, 26)
		elseif framed then
			bar:SetPoint("TOPLEFT", unit.power, "BOTTOMLEFT", room, -PIN_GAP)
			bar:SetPoint("TOPRIGHT", unit.power, "BOTTOMRIGHT", 0, -PIN_GAP)
			plate:SetSize(math.max(sample:GetWidth(), 1), 14 + sample:GetHeight() + 24)
		else
			-- (Where the game's own code hangs each one off its frame: rules
			-- all.castbar.target-boss-place and all.castbar.player-look-attached,
			-- TargetSpellBarMixin/BossSpellBarMixin:AdjustPosition and
			-- AnchorCastBarToPlayerFrame. Until 2026-11-23 it was under all of the
			-- sample, its auras and target of target, by the icon's width.)
			bar:SetWidth(barW)
			local frame = unit or sample
			-- (Off the game's frame, 232x100 round its art (the recipe's frame), not
			-- off the art: the game's offsets are the frame's. Our drawn frames: its
			-- own edges. 2026-11-25: off the art the target's bar sat 16 too high.)
			local box = unit and unit.copy and unit.copy.on and unit.copyRecipe and unit.copyRecipe.frame
			local s = box and unit.copyScale or 1
			local function FramePoint(point, x, y)
				if not box then
					bar:SetPoint(point, frame, point == "TOPRIGHT" and "BOTTOMRIGHT" or "BOTTOMLEFT", x, y)
				elseif point == "TOPRIGHT" then
					bar:SetPoint(point, frame, "TOPLEFT", (box.x + box.w + x) * s, -(box.y + box.h - y) * s)
				else
					bar:SetPoint(point, frame, "TOPLEFT", (box.x + x) * s, -(box.y + box.h - y) * s)
				end
			end
			-- (The aura row's bottom left: its lowest row's first icon.)
			local lowest
			for _, aura in ipairs(unit and unit.auras or {}) do
				if aura:IsShown() and aura:GetBottom() and aura:GetLeft() then
					if not lowest or aura:GetBottom() < lowest:GetBottom() - 0.5
						or (math.abs(aura:GetBottom() - lowest:GetBottom()) <= 0.5 and aura:GetLeft() < lowest:GetLeft()) then
						lowest = aura
					end
				end
			end
			local tot = sample.tot and sample.tot:IsShown()
			if id == "BOSS" then
				FramePoint("TOPRIGHT", -100, 17)
			elseif id == "PLAYER" then
				FramePoint("TOPRIGHT", -24, 12)
			elseif lowest and not tot then
				-- (TargetSpellBarMixin:AdjustPosition: buffs under the frame and no
				-- target of target, the bar off the aura row's bottom left +18,-10.)
				bar:SetPoint("TOPLEFT", lowest, "BOTTOMLEFT", 18 * s, -10 * s)
			else
				FramePoint("TOPLEFT", 43, tot and -46 or 5)
			end
			-- (The plate the size of the frame and its bar, measured: a boss's
			-- bar juts out past its frame's left, so the frame moves right.)
			local sw, sh = sample:GetWidth() or 0, sample:GetHeight() or 0
			local hung = PlateBox(plate, { bar, bar.Text, bar.Icon, bar.Border, bar.TextBorder, bar.BorderShield })
			if hung then
				local shift = math.max(-hung[1], 0)
				if shift > 0 then
					sample:ClearAllPoints()
					sample:SetPoint("TOPLEFT", plate, "TOPLEFT", shift, -14)
				end
				plate:SetSize(math.max(sw, hung[2]) + shift, math.max(14 + sh, hung[4]) + 4)
			else
				local frameH = frame:GetHeight() or 0
				local below = math.max(sh - frameH, 46) + AURA_ROOM + 24
				plate:SetSize(math.max(sw, 43 + barW), 14 + frameH + below)
			end
		end
		ns.DressCastSkin(bar, framed and (id == "PLAYER" and "PLAYER" or "TARGET") or nil)
	end
	local function DressFrameBars(bar, framed, id)
		local plate = bar.frameBars
		if plate and plate.unitFrame then return DressUnitFrame(bar, framed, id) end
		if not (plate and ns.UnitFrameLook) then return end
		local frameId = id == "PLAYER" and "PLAYER" or "TARGET"
		local view = ns.UnitFrameLook(frameId)
		for _, part in ipairs({ plate.health, plate.power }) do
			if not ns.SetBarTexture(part, view.ufTexture) then part:SetStatusBarTexture(FILLS.smooth) end
			ns.DressCastSkin(part, frameId)
		end
		plate.health:SetStatusBarColor(0.1, 0.8, 0.1)
		plate.power:SetStatusBarColor(0, 0.45, 1)
		plate.ground:SetShown(view.ufBorder == "game" or not ns.StyleOn("ufStyle"))
		bar:ClearAllPoints()
		-- (Yours sits under your frame only when it's joined to it: else alone.)
		local alone = id == "PLAYER" and not framed
		plate.health:SetShown(not alone)
		plate.power:SetShown(not alone)
		if alone then
			bar:SetWidth(bar.gameW or SAMPLE_W)
			bar:SetPoint("TOP", plate, "TOP", 0, 0)
		elseif framed then
			local room = bar.Icon:IsShown() and bar.Icon:GetAlpha() > 0 and bar.Icon:GetWidth() + 3 or 0
			bar:SetPoint("TOPLEFT", plate.power, "BOTTOMLEFT", room, -PIN_GAP)
			bar:SetPoint("TOPRIGHT", plate.power, "BOTTOMRIGHT", 0, -PIN_GAP)
		else
			bar:SetWidth(bar.gameW or SAMPLE_W)
			bar:SetPoint("TOP", plate.power, "BOTTOM", 0, -6)
		end
		ns.DressCastSkin(bar, framed and frameId or nil)
	end
	-- (Each sample as its own row says on the unit frames' page; the
	-- nameplates' as the row being looked at.)
	local function SlotId(bar) return units and bar.slotId or editing end
	function preview:Refresh()
		local db = ns.GetDB()
		for i, bar in ipairs(samples) do
			local id = SlotId(bar)
			Dress(bar, bar.info or SAMPLES[i], Look(id), not id or SizedAs(id, db))
			DressFrameBars(bar, FrameLooked(id, db), id)
			-- (A plate's health bar as wide as its cast bar, as the game's plates have them:
			-- left at the game's width, the two weren't even, the user 2026-11-25.)
			local plate = not units and plates[i]
			if plate and plate.plateHealth then
				local w = bar:GetWidth()
				if w and w > 1 then plate.plateHealth:SetWidth(w) end
			end
		end
		-- (Sized to their frames now: placed and fitted again.)
		if units then PlaceSamples(nil, self:GetWidth(), self:GetHeight()) end
	end
	local started = GetTime()
	local function Fill(bars, look)
		for _, bar in ipairs(bars) do
			local done = ((GetTime() - started) / SAMPLE_TIME + (bar.offset or 0)) % 1
			local value = bar.channeling and (1 - done) or done
			bar:SetValue(value)
			bar.value, bar.maxValue = value * SAMPLE_TIME, SAMPLE_TIME
			bar.Spark:SetPoint("CENTER", bar, "LEFT", bar:GetWidth() * value, 0)
			-- (The spark's glow trails behind it: not till there's room on the
			-- bar, else it hangs out past the bar's start.)
			if bar.glow then bar.glow:SetShown(bar:GetWidth() * value > bar.glow:GetWidth() + 2) end
			local own = look or Look(SlotId(bar))
			local state = states[bar]
			if state and (own.plateCastTimer or state.quickTimer) then UpdateTimer(bar, state) end
		end
	end
	ns.SetOnUpdate(preview, function() Fill(samples) end)
	kit.AddControl(preview)

	-- (Every setting the page has, Default's and each of its kinds', for its Reset.)
	if spec.default then
		for _, key in ipairs(BAR_KEYS) do kit.RecordKey(content, key) end
	end
	for _, id in ipairs(spec.ids) do
		kit.RecordKey(content, "plateCastOwn_" .. id)
		kit.RecordKey(content, "plateCastGameAs_" .. id)
		if id ~= "PLATE" then kit.RecordKey(content, "plateCastOn_" .. id) end
		if FRAME_IDS[id] then kit.RecordKey(content, "plateCastFrame_" .. id) end
		for _, key in ipairs(BAR_KEYS) do kit.RecordKey(content, key .. "_" .. id) end
	end

	-- (A row's These bars: LookPick and PickLook, above BuildCastPage.)

	-- A row's settings: Default's plain keys, a kind's own copy (<key>_<ID>).
	local fieldsOf = {}
	local function FieldOf(id)
		if not fieldsOf[id or "DEFAULT"] then
			local fields = {}
			fieldsOf[id or "DEFAULT"] = function(key)
				if type(key) ~= "string" or not OWN_KEY[key] then return key end
				if not fields[key] then
					local dbKey = id and key .. "_" .. id or key
					fields[key] = {
						get = function()
							local db = ns.GetDB()
							return db and db[dbKey]
						end,
						set = function(value) ns.GetDB()[dbKey] = value end,
					}
				end
				return fields[key]
			end
		end
		return fieldsOf[id or "DEFAULT"]
	end
	-- (A row's settings can change: Default's always, a kind's while it has its
	-- own look and is restyled.)
	local function EditableFor(id)
		return function(db)
			return ns.StyleOn(spec.switch, db) and (not id or (Active(id, db) and db["plateCastOwn_" .. id]))
				and true or false
		end
	end

	-- Where a row's setting comes from (the Look panel's tags).
	local function SourceOf(id)
		return function(key)
			if type(key) ~= "string" then return nil end -- (the Look from tab's own field)
			local db = ns.GetDB() or {}
			local pick = LookPick(id)
			if pick == "game" then return { text = L["The game's"] } end
			if pick == "other" then
				return { text = id == "PLATE" and L["Unit frames' game look"] or L["Nameplates' game look"] }
			end
			if pick == "frame" then
				return { text = FRAME_LOOK[key] and L["Unit frame's"] or L["Default row's"] }
			end
			if pick == "default" then return { text = L["Default row's"] } end
			local value = db[id and key .. "_" .. id or key]
			if ns.IsGeneralStyle and ns.IsGeneralStyle(value) then return { text = L["General's"] } end
			-- (What the main theme wrote, still as it wrote it: StyleThemes.lua's Casts().)
			if not id and ns.ThemeSetting then
				local themed = ns.ThemeSetting(key)
				local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
				if themed ~= nil and themed == value and theme then
					return { text = L["Set by theme: %s"]:format(L[theme.name]) }
				end
			end
			if value ~= nil and value ~= ns.DEFAULTS[key] then return { text = L["This row"], own = true } end
			return nil
		end
	end

	-- A row's Look panel, made the first time it's opened.
	local function MakePanel(id, label)
		local Editable = EditableFor(id)
		local Field = FieldOf(id)
		local function Filled(db)
			local fill = ns.StyleKeyGet(Field("plateCastFill"))
			if ns.IsGeneralStyle(fill) then fill = ns.GeneralStyleValue("plateCastFill") end
			return Editable(db) and FILLS[fill] and true or false
		end
		local hidden = { Add = function(_, control)
			control:Hide()
			return control
		end }
		local looks = ns.StyleRows(kit, content, hidden, Changed, spec.switch, Field)
		local button, pop = looks.Look("", L["Cast bars"] .. ": " .. label, {
			tabs = {
				default = function(key) return OWN_KEY[key] and ns.DEFAULTS[key] or nil end,
				source = SourceOf(id),
				copyKind = "castRow", copyName = label,
			},
			-- (Its sample: a cast as this row draws it.)
			preview = function(parent, width)
				local holder = CreateFrame("Frame", nil, parent)
				holder:SetSize(width, 70)
				ns.StyleScene(holder, 0.6, 0.85)
				local kind = id == "PLATE" and "plate" or id == "PLAYER" and "player" or id == "BOSS" and "boss"
					or (not id and spec.tabs ~= "units") and "plate" or "unit"
				local bar = MakeSample(holder, SAMPLES[1], kind)
				bar:SetScale(1.6)
				bar:SetPoint("CENTER", holder, "CENTER", 0, 4)
				local tag = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				tag:SetPoint("TOPRIGHT", -8, -6)
				tag.searchSkip = true
				local lookNow = Look(id)
				function holder.Refresh(_, over, note)
					tag:SetShown(over ~= nil)
					tag:SetText(note or L["Preview: not saved"])
					lookNow = LookOver(id, over)
					Dress(bar, SAMPLES[1], lookNow, not id or SizedAs(id, ns.GetDB()))
				end
				ns.SetOnUpdate(holder, function() Fill({ bar }, lookNow) end)
				holder:HookScript("OnShow", function(self) self:Refresh() end)
				panels[id or "DEFAULT"] = holder
				return holder
			end,
			-- (A row's first tab: what it goes by, 2026-11-16. Not on Default's.)
			uses = id and function(look)
				local list = {}
				if id ~= "PLATE" then
					list[#list + 1] = { "game", L["The game's"], L["Cinematic leaves these cast bars alone."] }
					list[#list + 1] = { "other", L["Nameplates'"], L["The game's nameplate cast bar look."] }
				else
					list[#list + 1] = { "other", L["Unit frames'"], L["The game's unit frame cast bar look."] }
				end
				list[#list + 1] = { "default", L["Default's"], L["They look as the Default row says."] }
				if FRAME_IDS[id] then
					list[#list + 1] = { "frame", L["Unit frame's"],
						L["Makes it part of the unit frame, with its fill, border and font, right under its bars."] }
				end
				list[#list + 1] = { "own", L["Their own"], L["These bars use their own look from the tabs here."] }
				look.Segments(L["These bars"], { get = function() return LookPick(id) end, set = function(value)
					PickLook(id, value)
					editing = id
				end }, list, L["Pick how these cast bars look."])
			end or nil,
			texture = { "plateCastFill", L["The bar's fill, including textures other addons share."], label = L["Fill:"], test = Editable,
				tint = { 1, 0.7, 0 } },
			barColor = function(look)
				look.Colors(L["Colors:"], {
					{ L["Casting"], COLOR_KEYS.cast, L["Pick the color of a cast."] },
					{ L["Channeling"], COLOR_KEYS.channel, L["Pick the color of a channel."] },
					{ L["Can't be interrupted"], COLOR_KEYS.locked,
						L["Pick the color of a cast or channel that can't be interrupted."] },
					{ L["Interrupted"], COLOR_KEYS.stop,
						L["Pick the color of an interrupted cast. The game doesn't report this in every fight."] },
				}, Filled)
			end,
			ground = function(look)
				look.Slider("plateCastBack", L["Dark ground"], 0, 100, 5, "%d%%", 100,
					L["How dark it is behind the fill. This only works with a fill of your own; the game's keeps its own."], Filled)
				-- (Its size: the nameplates' (and Default's, for them), and yours its width.)
				if not id or id == "PLATE" then
					if not ns.isRetail then
						look.Slider("plateCastWidth", L["Width"], 50, 150, 5, "%d%%", 100,
							L["Its width compared to the game's, growing out from its middle. Nameplates only."], Editable)
					end
					look.Slider("plateCastHeight", L["Height"], 50, 300, 10, "%d%%", 100,
						L["The cast bar's height compared to the game's."],
						Editable)
				elseif id == "PLAYER" then
					local playerSizes = look.Boxes()
					local widthTip = L["Your cast bar's width, growing out from where it's anchored. Its height and position come from " ..
						"Edit Mode."]
					playerSizes:Pick(L["Width"], "plateCastPlayerWidthUnit", "pct", L["Its width as a percent of the game's."],
						Editable)
					playerSizes:Box("", "plateCastPlayerWidth", 20, 200, 5, "%d", 100, widthTip,
						function(db) return Editable(db) and db.plateCastPlayerWidthUnit ~= "px" end, "%")
					playerSizes:Pick("", "plateCastPlayerWidthUnit", "px",
						L["Its width in screen pixels, so the same number gives two bars the same width."], Editable, function()
							local db = ns.GetDB()
							if (tonumber(db.plateCastPlayerWidthPx) or 0) <= 0 then
								db.plateCastPlayerWidthPx = PlayerBarPixels() or 200
							end
						end)
					playerSizes:Box("", "plateCastPlayerWidthPx", 10, 2000, 5, "%d", 1, widthTip,
						function(db) return Editable(db) and db.plateCastPlayerWidthUnit == "px" end, "px")
				end
				look.Check("plateCastSpark", L["The spark at the fill's end"], nil, Editable)
			end,
			icon = function(look)
				look.Check("plateCastIcon", L["The spell's icon"], nil, Editable)
				look.Slider("plateCastIconSize", L["Size"], 50, 300, 10, "%d%%", 100,
					L["The icon's size compared to the game's."],
					function(db) return Editable(db) and ns.StyleKeyGet(Field("plateCastIcon")) end)
				look.Check("plateCastShield", L["The shield on casts that can't be interrupted"],
					L["The game's shield over the icon while the cast can't be interrupted."], Editable)
				-- (Seen on retail's plates and game 11509's alike.)
				look.Check("plateCastImportant", L["The mark on important casts"],
					L["The game's mark on casts it counts as important, ones worth interrupting or getting out of."],
					Editable)
				look.Check("plateCastTarget", L["Who it's cast at"],
					L["The game's mark and name for who the spell is cast at."], Editable)
			end,
			font = function(look)
				look.Check("plateCastText", L["The spell's name"], nil, Editable)
				look.Font("plateCastFont", nil, Editable)
			end,
			textSize = function(look)
				look.Slider("plateCastTextSize", L["Size"], 50, 300, 10, "%d%%", 100, L["Its size, next to the game's."],
					Editable)
			end,
			outline = function(look)
				look.Choices(L["Outline:"], "plateCastOutline", {
					{ "general", L["General"], L["As the Style hub's General page says."] },
					{ "game", L["The game's"] },
					{ "none", L["None"] },
					{ "thin", L["Thin"] },
					{ "thick", L["Thick"] },
				}, Editable)
			end,
			outlineColor = false, -- (the game's text: its outline is always black)
			shadow = function(look)
				look.Choices(L["Shadow:"], "plateCastShadow", {
					{ "general", ns.SharedStyleSource("plateCastShadow"), L["As the Style hub's General page says."] },
					{ "game", L["The game's"] },
					{ "on", L["Shadow"], L["A dark shadow behind the letters, down and to the right."] },
					{ "none", L["None"] },
				}, Editable)
				look.Check("plateCastTimer", L["Seconds left at its right end"],
					L["Shows the seconds left at the cast bar's right end."], Editable)
			end,
			textColor = { "plateCastTextColor", L["The spell's name and seconds left in a color of your own."],
				keys = { "plateCastTextR", "plateCastTextG", "plateCastTextB" }, test = Editable },
			border = { "plateCastBorder", L["The cast bar's border: the game's or one of ours."], opts = { game = true }, test = Editable },
		})
		if button then button:Hide() end
		return pop
	end

	if mock then
		-- (The editor beside the stage: the cast frame's Nameplates variant alone, in the
		-- pickers look (parts as tabs, long lists one line, notes as tooltips).)
		-- (The stage: the game's own plate, casting, as the Default tab's (the user 2026-11-25:
		-- "real plate"; the drawn health bar over the game's cast bar wasn't as wide as it). Its
		-- cast bar dressed by StylePlateCast as every plate's is; the drawn plates stay where
		-- the game's plate can't be built (retail).)
		local lookC = false
		local inner = not ns.isRetail and ns.MakeGamePlate and ns.MakePlateRowLookPreview
			and ns.MakePlateRowLookPreview(preview, PREVIEW_W, "others", { oneList = true }) or nil
		-- (Its copy is built as it first shows (GamePlateReady): the stage switches over then.
		-- Checked at build time, it never did, run q023f.)
		if inner and inner.gamePlate then
			inner:ClearAllPoints()
			inner:SetAllPoints(preview)
			inner.zoomSkip = true
			inner:Hide()
			lookC = ns.LookCStage and ns.LookCStage(preview, inner) or false -- (look C: the wide stage over the settings)
			if not ns.PlatePreviewStates(inner).casting then ns.TogglePlatePreviewState("casting", inner) end
			local drawnRefresh = preview.Refresh
			local function CastBar()
				local game = inner.gamePlate
				if not (ns.GamePlateReady and ns.GamePlateReady(game)) then return nil end
				local copy = game.gameCopy
				return copy and copy.CastBarsContainer and copy.CastBarsContainer.castBar
			end
			local function Fit()
				local castBar = CastBar()
				inner:SetShown(castBar ~= nil)
				for _, plate in ipairs(plates) do plate:SetShown(castBar == nil) end
				if not castBar then return end
				preview.minHeight = nil
				preview.samples = { castBar } -- (the editor's parts: its bar, icon and spell name)
				preview.lookPreview = inner -- (the tests read it)
				-- (Popped out: fitted to the window's own height and width, as the Default tab's.)
				-- (Look C: fitted to the tabs' one stage height too, which stays put: grown to the plate, the
				-- stage ran over the part cards under it in Russian and Chinese, Menu Lab 2026-12-11.)
				inner.fitToHeight = ns.StylePreviewIsPopped and ns.StylePreviewIsPopped(preview) or lookC or nil
				local w = (inner.fitToHeight or lookC) and preview:GetWidth() or PREVIEW_W
				ns.PlatePreviewFit(inner, w, preview:GetHeight() or 170, inner.plateLift or 38)
				if ns.StylePlateCast then ns.StylePlateCast(inner.gamePlate) end
				if not inner.fitToHeight and inner.fitHeight and math.abs(inner.fitHeight - (preview.fixedHeight or 0)) > 1.5 then -- (not for a pixel: run q85bc)
					preview.fixedHeight = inner.fitHeight
					if ns.FitStylePreview then C_Timer.After(0, function() ns.FitStylePreview(preview) end) end
				end
			end
			function preview.Refresh(self, ...)
				drawnRefresh(self, ...)
				ns.Guard(Fit)
			end
			inner.onStates = function() preview:Refresh() end
			preview:HookScript("OnShow", function() C_Timer.After(0, function() preview:Refresh() end) end)
		end
		-- (Where the game's plate can't be built (retail): the drawn plates on the same wide stage.)
		if not lookC then lookC = ns.LookCStage and ns.LookCStage(preview) or false end
		local editor = ns.StyleEditorPage(kit, content, stack, "cast", { preview = preview, canvas = canvas, variant = "PLATE",
			only = true, side = not lookC, pickers = true, lookC = lookC or nil, width = lookC and 590 or nil })
		-- (Its variant the one the cast frame's lists and tests read: Look from's choices.)
		if ns.StudioPageHost then ns.StudioPageHost("cast", editor) end
		canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
		return
	end
	-- Your Cast Bar's Quick rows (the user 2026-12-09, "a way to put your spell name in the bar ... similar
	-- to the quick settings in nameplates"): over whatever look These bars picks, the game's too
	-- (PlayerQuick). Name in bar greyed unless the name is in the bar.
	if spec.quick then
		stack:Header(content, L["Quick"])
		-- (Theme first, as Nameplate Quick's Themes tab: "(edited)" after it while a row differs.)
		local lastTheme = rows.Segments(L["Theme"], quickThemeField, {
			{ "game", L["The game's"], L["Every quick setting as the game has it."] },
			{ "cinematic", "Cinematic", L["The look Cinematic's author plays with: the spell's name in the bar."] },
		}, L["A whole look for the Quick settings in one pick. Change any of them and it says edited; pick it again to undo that."])
		local edited = CreateFrame("Frame", nil, content)
		edited:SetSize(80, 22)
		edited:SetPoint("LEFT", lastTheme, "RIGHT", 8, 0)
		local editedText = kit.Label(edited, "GameFontDisableSmall", L["(edited)"])
		editedText:SetPoint("LEFT")
		function edited.Refresh(self)
			local _, isEdited = ns.CastQuickThemeNow()
			self:SetShown(isEdited and true or false)
		end
		kit.AddControl(edited)
		rows.Segments(L["Spell name"], "playerCastName", {
			{ "game", L["The game's spot"] },
			{ "inbar", L["In bar"] },
			{ "above", L["Above"] },
			{ "hidden", L["Hidden"] },
		}, L["Where your cast bar shows the spell's name: the game's spot, inside the bar, above it, or hidden."])
		rows.Segments(L["Name in bar"], "playerCastNameAlign", {
			{ "center", L["Center"] },
			{ "left", L["Left"] },
		}, L["Where the spell's name sits inside the bar."], function(db)
			return rows.On(db) and db.playerCastName == "inbar"
		end)
		rows.Segments(L["Seconds left"], "playerCastTimer", {
			{ false, L["Off"] },
			{ true, L["On"] },
		}, L["Shows the seconds left at your cast bar's right end."])
		for _, key in ipairs({ "playerCastQuickTheme", "playerCastName", "playerCastNameAlign", "playerCastTimer" }) do
			kit.RecordKey(content, key)
		end
	end
	-- The rows: Default first (where it's this page's), then each kind of bar.
	stack:Header(content, L["Cast bars"])
	local ids = spec.default and { false } or {}
	for _, id in ipairs(spec.ids) do ids[#ids + 1] = id end
	local pops = {}
	for _, id in ipairs(ids) do
		id = id or nil
		local label = id and L[TAB_NAMES[id]] or L["Default"]
		local name = stack:Add(kit.Label(content, "GameFontHighlight", label), "label")
		name:SetSize(130, 26)
		name:SetJustifyV("MIDDLE")
		-- One button a row, as Name Style's (2026-11-16): Default's opens its
		-- look; a row's says what it goes by, The game's or Default (grey) or
		-- Own (gold), and gives a menu to pick that and to edit its own look.
		local button = ns.PanelButton(content)
		button:SetHeight(22)
		button:SetPoint("LEFT", name, "RIGHT", 4, 0)
		button.searchLabel = label
		button.pageSwitch = false
		button.opensLook = true -- (opens a Look panel: /cine debug lookdock clicks one a page)
		local function OpenLook(shown)
			editing = shown
			if preview then preview:Refresh() end
			local key = shown or "DEFAULT"
			if not pops[key] then pops[key] = MakePanel(shown, shown and label or L["Default"]) end
			pops[key]:SetShown(not pops[key]:IsShown())
		end
		if id then
			kit.Tooltip(button, L["Click to pick how these cast bars look."])
			-- (Straight to its panel, 2026-11-16: its Look from tab picks the
			-- game's, Default's or its own.)
			button:SetScript("OnClick", function() OpenLook(id) end)
		else
			kit.Tooltip(button, L["The look every cast bar uses while its row is set to Default."])
			button:SetScript("OnClick", function() OpenLook(nil) end)
			-- (A line under it, as Name Style's: the rows below go by it.)
			local line = content:CreateTexture(nil, "ARTWORK")
			line:SetHeight(1)
			line:SetColorTexture(0.6, 0.5, 0.25, 0.6)
			line:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
			line:SetPoint("RIGHT", button, "RIGHT", 190, 0)
		end
		function button.Refresh(self)
			local db = ns.GetDB()
			local pickNow = id and LookPick(id)
			self:SetText(not id and L["Look"] or pickNow == "game" and L["The game's"] or pickNow == "default"
				and L["Default"] or pickNow == "frame" and L["Unit frame's"] or L["Own"])
			self:SetWidth(170)
			local words = self:GetFontString()
			if words then
				if id and pickNow ~= "own" then words:SetTextColor(0.6, 0.6, 0.6) else words:SetTextColor(1, 0.82, 0) end
			end
			self:SetEnabled(rows.On(db) and true or false)
		end
		kit.AddControl(button)
	end

	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, spec.page, MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, spec.page, L[spec.title])
end

-- The unit frames' cast bars (your target's and focus's, the bosses' and
-- arena enemies'), with the Default row every cast bar can follow: the Unit
-- Frames icon's Cast Bars tab. (Yours its own tab since 2026-11-20, below.)
function ns.CreateUnitCastStylePanel(kit)
	BuildCastPage(kit, { page = "Unit Cast Style", title = "Cast Style", tabs = "units", switch = "unitCastStyle",
		ids = { "TARGET", "BOSS" }, default = true,
		-- (The target's alone for now, user 2026-11-25. The boss's (slot { "BOSS",
		-- "boss", 3 }, the game's small boss frame: recipe BOSS) comes back once its
		-- level circle's place is read off a real boss frame.)
		slots = { { "TARGET", "unit", 2 } },
		intro = L["How the unit frames' cast bars look: your target's, your focus's, and those of bosses and " ..
		"arena enemies. Each row's These bars picks its look: the game's (the starting choice), the " ..
		"Default row's, or its own, set in its Look panel. The Default row is the base look for every " ..
		"cast bar, including yours and the nameplates' while they're set to use it. Changes show right " ..
		"away, here and on bars that are casting now."] })
end

-- Your cast bar: the Unit Frames icon's Your Cast Bar tab, its own since
-- 2026-11-20 (user: it isn't a unit frame's; the game moves it on its own in
-- Edit Mode). Its Default: the Cast Bars tab's Default row.
function ns.CreatePlayerCastStylePanel(kit)
	BuildCastPage(kit, { page = "Player Cast Style", title = "Your Cast Bar", tabs = "units", switch = "playerCastStyle",
		ids = { "PLAYER" }, defaultName = L["Default's (Cast Bars)"], quick = true,
		slots = { { "PLAYER", "player", 1 } }, previewH = 110,
		intro = L["How your cast bar looks: the game's (the starting choice), the Default row's (on the Cast Bars " ..
		"tab), the unit frame's, or its own, set in its Look panel. Changes show right away, here and " ..
		"on your casts."] })
end

-- One sample cast bar, for the General page's nameplate preview: dressed as
-- the page says (:Refresh), and filling again and again.
function ns.MakePlateCastSample(parent)
	local info = SAMPLES[1]
	local bar = MakeSample(parent, info, "plate")
	function bar:Refresh()
		local look = ns.PlateCastLook()
		if not FILLS[look.plateCastFill] then
			local atlas = not (self.plateLayout and self.plateLayout.classic) and GameAtlas("cast")
			if atlas and self.SetStatusBarTexture then
				self:SetStatusBarTexture(atlas)
				self:SetStatusBarColor(1, 1, 1)
			else
				self:SetStatusBarTexture(FILLS.smooth)
				self:SetStatusBarColor(unpack(GAME_COLORS.cast))
			end
		end
		Apply(self, look, true, true)
	end
	local started = GetTime()
	ns.HookOnUpdate(bar, function(self)
		local value = ((GetTime() - started) / SAMPLE_TIME) % 1
		self:SetValue(value)
		self.value, self.maxValue = value * SAMPLE_TIME, SAMPLE_TIME
		self.Spark:SetPoint("CENTER", self, "LEFT", self:GetWidth() * value, 0)
		if ns.PlateCastLook().plateCastTimer and states[self] then UpdateTimer(self, states[self]) end
	end)
	return bar
end
end) -- (ns.Module "style")
