-- What each nameplate gets from a player's saved settings, before and after the one-page
-- Nameplate Style (the audit kit's matrix, Tools/offline/matrix.lua; plan
-- Tools/plate-is-the-menu-plan.md, "Carrying over players' rules"):
--   python -I Tools/offline/run.py Tools/offline/plateonepagematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff "Tools/offline/plateonepagematrix.lua forever" --base <ref>
-- A second argument: 1 or 2, one half of the saves (the halves at once: many.py), or a SavedVariables
-- file, for the author's own settings in place of the made-up saves.
-- Every save is loaded as an update loads it (a player from before, its migrations run), so an update
-- that changes what any plate shows is a changed cell. The saves: one per row of the plan's table.
-- The plates: your target near and far, focus, mouseover, one on you, one on someone else, one far
-- away, one tagged by others, and each type at rest. In a fight and out of one.
-- Each cell: the mark, what colors each part, the opacity, the size, the look (name, bar, level box),
-- the parts hidden, the cast bar's look, and the layout its kind takes.
-- The rule: nothing an existing player sees changes (no pins but that no cell errors).

local client = arg and arg[1] or "forever"
local half = arg and tonumber(arg[2])
local savedPath = arg and not half and arg[2] or nil

-- The made-up saves: { settings, profile = a built-in's name }.
local ON = { targetArrowShow = true, mouseoverMarkShow = true, focusMarkShow = true }
local function With(base, more)
	local made = {}
	for key, value in pairs(base or {}) do made[key] = value end
	for key, value in pairs(more or {}) do made[key] = value end
	return made
end
local SMART_NEW = { markOrder = "tapped,targetOutOfRange,target,mouseover,focus,allPast40,allPast28,allIn11,npc,aggroother,aggro",
	smartRowsOldV1 = true, rowLookFollowsV1 = true }
local FADES = { allPast40MarkShow = true, allPast28MarkShow = true, allIn11MarkShow = true }
local SAVES = {
	untouched = SMART_NEW,
	marks = With(SMART_NEW, ON),
	fades = With(With(SMART_NEW, ON), FADES),
	aggro = With(With(SMART_NEW, ON), { aggroMarkShow = true, aggrootherMarkShow = true, tappedMarkShow = true,
		targetOutOfRangeMarkShow = true }),
	order = With(With(With(SMART_NEW, ON), FADES), { aggrootherMarkShow = true,
		markOrder = "aggroother,allPast40,mouseover,target,focus,tapped,targetOutOfRange,allPast28,allIn11,npc,aggro" }),
	older = { markOrder = "target,mouseover,focus,aggro", targetArrowShow = true, mouseoverMarkShow = true,
		focusMarkShow = true, aggroMarkShow = true },
	sized = With(With(SMART_NEW, ON), { plateStyleWidth = 1.2, plateStyleHeight = 0.75, focusMarkPlateWidth = 1.5,
		mouseoverMarkAlpha = 0.6, targetArrowAlpha = 0.9 }),
	looks = With(With(SMART_NEW, ON), { othersMarkLookTextSize = 0.8, othersMarkLookOutline = 2, othersMarkLookTexture = "smooth",
		focusMarkLookTextSize = 1.4, plateCastHeight = 1.7, plateCastIcon = false, plateNameColor = "same" }),
	hidden = With(SMART_NEW, { styleOver_platePartLevel = "hide", styleOver_platePartDebuffs = "hide",
		styleOver_platePartBuffs = "show", styleOver_platePartName = "hide" }),
	layout = With(SMART_NEW, { plateLayout = true, plateLayoutData = { all = { parts = { name = { inbar = true },
		debuffs = { x = 4, y = 7 } } }, hostile = { own = true, center = "balanced", parts = { level = { x = 12 } } } } }),
}
local SAVE_NAMES = { "untouched", "marks", "fades", "aggro", "order", "older", "sized", "looks", "hidden", "layout" }
if half then SAVE_NAMES = { unpack(SAVE_NAMES, half == 1 and 1 or 6, half == 1 and 5 or 10) } end
if savedPath then SAVE_NAMES = { "author" } end

local UNIT = "nameplate3"
local now, fight, at = 1000, true, nil
local PLATES = {
	target = { target = true, reaction = 2, enemy = true },
	targetfar = { target = true, reaction = 2, enemy = true, far = true },
	focus = { focus = true, reaction = 2, enemy = true },
	mouseover = { mouse = true, reaction = 2, enemy = true },
	onyou = { reaction = 2, enemy = true, threat = 3 },
	onother = { reaction = 2, enemy = true, threat = 0, victim = true },
	far = { reaction = 2, enemy = true, far = true },
	tagged = { reaction = 2, enemy = true, tapped = true },
	targettagged = { target = true, reaction = 2, enemy = true, tapped = true },
	hostile = { reaction = 2, enemy = true },
	neutral = { reaction = 4, enemy = true },
	friendly = { reaction = 5 },
	player = { reaction = 5, player = true },
}
local PLATE_NAMES = { "target", "targetfar", "focus", "mouseover", "onyou", "onother", "far", "tagged", "targettagged",
	"hostile", "neutral", "friendly", "player" }

-- luacheck: push ignore 111 112 113 121 122
local function Install()
	GetTime = function() return now end
	issecretvalue = function() return false end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function(unit) return unit == "player" and fight or unit == UNIT and at and at.enemy and fight or false end
	UnitGUID = function(unit) if unit == UNIT and at then return at.player and "Player-1-0002" or "Creature-0-1-2-3-4" end end
	UnitIsPlayer = function(unit) return unit == "player" or unit == UNIT and at and at.player or unit == UNIT .. "target" end
	UnitReaction = function(unit) return unit == UNIT and at and at.reaction or nil end
	UnitCanAttack = function(_, unit) return unit == UNIT and at and at.enemy or false end
	UnitIsFriend = function(_, unit) return unit == UNIT .. "target" or unit == UNIT and at and not at.enemy or false end
	UnitIsTapDenied = function(unit) return unit == UNIT and at and at.tapped or false end
	UnitThreatSituation = function(_, unit) return unit == UNIT and at and at.threat or nil end
	UnitExists = function(unit) return unit == "player" or unit == UNIT or unit == UNIT .. "target" and at and at.victim or false end
	UnitIsUnit = function(a, b) return a == b end
end

local function Up(fn, name)
	for i = 1, 255 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v end
	end
end

local loaded, loadedName
local plate
local function Load(name)
	if loadedName == name then return loaded end
	local db
	if savedPath then
		local saved = {}
		local chunk = assert(loadfile(savedPath))
		setfenv(chunk, saved)
		chunk()
		db = saved.CinematicDB or saved.CinematicDevDB
		assert(db, "no settings in " .. savedPath)
	else
		db = With(SAVES[name], { profile = "Mine", liveProfile = "Mine", profileChosen = true, plateNameFriendsV2 = true,
			markNames = {}, frameRules = {}, profiles = { Mine = {} } })
	end
	CinematicDB = db
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
	assert(not ns.newInstall, "loaded as a new install")
	db = ns.db
	db.styleGeneral, db.handlePlateStyle, db.plateMarks, db.handlePlates = true, true, true, true
	db.targetArrowAlways = true
	plate = CreateFrame("Frame")
	C_NamePlate.GetNamePlates = function() return plate and { plate } or {} end
	C_NamePlate.GetNamePlateForUnit = function(unit)
		if unit == UNIT or at and (unit == "target" and at.target or unit == "focus" and at.focus or unit == "mouseover" and at.mouse) then
			return plate
		end
	end
	ns.UnitInBand = function(_, band)
		if band == "OutOfRange" or band:find("Past") then return at.far and true or false end
		if band:find("^In") then return false end
		return nil
	end
	ns.PlateKindOf = function()
		return at.player and "Friends" or at.reaction == 5 and "FriendlyNPCs" or at.reaction == 4 and "NeutralNPCs" or "HostileNPCs"
	end
	local Facts = ns.RuleFactsNow
	ns.RuleFactsNow = function(...)
		local facts = {}
		for key, value in pairs(Facts and Facts(...) or {}) do facts[key] = value end
		facts[ns.RULE_WORDS.combat], facts[ns.RULE_WORDS.enemy] = fight, true
		facts[ns.RULE_WORDS.friendly], facts[ns.RULE_WORDS.nocombat] = true, not fight
		return facts
	end
	ns.BumpSettings() -- (the switches set by hand above: what's kept by the settings asked again)
	loaded, loadedName = ns, name
	return ns
end
-- luacheck: pop

local PARTS = { "HealthBarsContainer", "name", "CastBarsContainer", "PlayerLevelDiffFrame", "RaidTargetFrame",
	"ClassificationFrame", "WidgetContainer" }
local AURAS = { "BuffListFrame", "DebuffListFrame", "CrowdControlListFrame" }
local function NewPlate()
	local made = CreateFrame("Frame")
	local frame = CreateFrame("Button", nil, made)
	made.UnitFrame, made.namePlateUnitToken, frame.unit = frame, UNIT, UNIT
	for _, key in ipairs(PARTS) do
		frame[key] = key == "name" and frame:CreateFontString() or CreateFrame("Frame", nil, frame)
	end
	frame.healthBar = CreateFrame("StatusBar", nil, frame.HealthBarsContainer)
	frame.HealthBarsContainer.healthBar = frame.healthBar
	frame.AurasFrame = CreateFrame("Frame", nil, frame)
	for _, key in ipairs(AURAS) do frame.AurasFrame[key] = CreateFrame("Frame", nil, frame.AurasFrame) end
	return made
end

local function Num(value) return type(value) == "number" and ("%.2f"):format(value) or tostring(value) end
local function Flat(value, depth)
	if type(value) ~= "table" then return Num(value) end
	if (depth or 0) > 4 then return "..." end
	local keys, out = {}, {}
	for key in pairs(value) do keys[#keys + 1] = tostring(key) end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local each = value[key]
		if each == nil then each = value[tonumber(key)] end
		out[#out + 1] = key .. ":" .. Flat(each, (depth or 0) + 1)
	end
	return "{" .. table.concat(out, ",") .. "}"
end

local CAST = { "plateCastWidth", "plateCastHeight", "plateCastFill", "plateCastIcon", "plateCastText", "plateCastTimer",
	"plateCastTarget", "plateCastShield", "plateCastTextSize", "plateCastBorder" }

-- (kit: platetypes.lua's, a kind's own cast look asked for. Nil in the matrix: the old code has no kinds.)
local function Cell(c, kit)
	local ns = Load(c.save)
	fight, at = c.fight == "yes", PLATES[c.plate]
	plate = NewPlate()
	now = now + 5
	ns.RefreshTargetArrows()
	for _ = 1, 40 do
		now = now + 0.1
		ns.UpdatePlateParts(false, 0.5, true) -- (every part shown but what an override hides)
	end
	if ns.PlateLooksChanged then ns.PlateLooksChanged() end
	ns.RefreshTargetArrows()
	ns.ApplyPlateNow(plate)
	local frame, out = plate.UnitFrame, {}
	local refresh = Up(ns.RefreshPlateLook, "RefreshTargetArrow")
	local mark, kinds, _, opacity, size = Up(refresh, "PlateLook")(plate, UNIT)
	out[#out + 1] = "mark=" .. tostring(mark)
	for _, part in ipairs({ "name", "bar", "border" }) do
		local from = kinds and kinds[part]
		local how = from and from:sub(1, 1) ~= "@" and Num((ns.TargetPlateColour(UNIT, from))) or ""
		out[#out + 1] = part .. "=" .. tostring(from) .. how
	end
	out[#out + 1] = "opacity=" .. Num(opacity) .. "/" .. Num(ns.PlateStyleOpacity(plate))
	out[#out + 1] = "size=" .. (size and Num(size.width) .. "x" .. Num(size.height) or "own")
	out[#out + 1] = "look=" .. Flat(ns.PlateLookNow(plate))
	-- (What Cinematic holds each part at: the stand-in's GetAlpha always says 1.)
	local hidden, held = {}, ns.platePartsKept.held
	for _, key in ipairs(PARTS) do if (held[frame[key]] or 1) < 0.05 then hidden[#hidden + 1] = key end end
	for _, key in ipairs(AURAS) do if (held[frame.AurasFrame[key]] or 1) < 0.05 then hidden[#hidden + 1] = key end end
	out[#out + 1] = "hidden=" .. (#hidden > 0 and table.concat(hidden, "+") or "none")
	local look, cast = ns.PlateCastLook(kit and ns.PlateTypeOf(plate) or nil), {}
	for _, key in ipairs(CAST) do cast[#cast + 1] = Num(look[key]) end
	out[#out + 1] = "cast=" .. table.concat(cast, ",")
	out[#out + 1] = "layout=" .. Flat(ns.PlateLayoutFor and ns.PlateLayoutFor(ns.PlateLayoutKindOf(UNIT)))
	ns.PlateTintLeft(plate)
	return (table.concat(out, " "):gsub("%s+", " "))
end

-- (Tools/offline/platetypes.lua: the same stand-in plates, for what's new.)
if rawget(_G, "PLATE_KIT") then
	-- luacheck: push ignore 112 113
	PLATE_KIT.Load, PLATE_KIT.Cell, PLATE_KIT.SAVES, PLATE_KIT.With, PLATE_KIT.SMART_NEW, PLATE_KIT.ON, PLATE_KIT.FADES =
		Load, Cell, SAVES, With, SMART_NEW, ON, FADES
	-- luacheck: pop
	return
end
dofile("Tools/offline/matrix.lua").Run({
	name = "plate-one-page",
	fixed = { client = client },
	dims = { { "save", SAVE_NAMES }, { "fight", { "yes", "no" } }, { "plate", PLATE_NAMES } },
	cell = function(c) return Cell(c) end,
})
