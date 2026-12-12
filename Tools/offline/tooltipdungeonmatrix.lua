-- Tooltips whose unit the game keeps secret (a dungeon mob's), old code against new (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-12-tooltip-dungeon-units.md):
--   python -I Tools/offline/run.py Tools/offline/tooltipdungeonmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tooltipdungeonmatrix.lua forever --base <ref>
-- The stand-in follows the engine rules forever.tooltip.unit-secret-in-instance and .world-fill-order:
-- in a dungeon a unit that isn't you has a secret name, GUID and tooltip unit, "mouseover" answers
-- plainly, and moving straight on refills the same tooltip with no hide or show, then the event.
--   tooltip-moves   one thing hovered straight after another: the kind words, shown or hidden, and how
--                   many times it was decided (its cost)
--   tooltip-kinds   one thing hovered, by whose tooltip it is, the page and CineMode on or off
--   tooltip-colors  Tooltip Style's name and border in the unit's color
--   tooltip-object  the objects' Quest row: whether a tooltip fades out and in again at the wait's end
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local function Refuse() error("a secret can't be used so", 2) end
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end, __concat = Refuse, __lt = Refuse,
	__le = Refuse, __add = Refuse, __sub = Refuse, __index = Refuse, __call = Refuse })
local postCalls = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	issecretvalue = function(value) return rawequal(value, SECRET) end
	Enum = Enum or {}
	rawset(Enum, "TooltipDataType", { Item = 0, Spell = 1, Unit = 2, Object = 4 })
	rawset(Enum, "TooltipDataLineType", { None = 0, UnitName = 2, QuestObjective = 8 })
	TooltipDataProcessor = { AllTypes = "ALL", AddTooltipPostCall = function(kind, fn)
		postCalls[#postCalls + 1] = { kind = kind, fn = fn }
	end }
	RAID_CLASS_COLORS = { MAGE = { r = 0.2, g = 0.8, b = 0.9 } }
	FACTION_BAR_COLORS = { [2] = { r = 0.8, g = 0.1, b = 0.1 }, [5] = { r = 0.1, g = 0.6, b = 0.1 } }
end)
local db = ns.db

-- The game.
local now, inside, fight, mo, focus = 100, false, false, nil, WorldFrame
local cursorX = 0
IsMouselooking = function() return false end
GetUnitSpeed, GetPlayerFacing = function() return 0 end, function() return 0 end
UnitPosition = function() return 0, 0 end
ns.OnTaxi = function() return false end
GetTime = function() return now end
IsInInstance = function() return inside, inside and "party" or "none" end
InCombatLockdown = function() return fight end
UnitAffectingCombat = function() return fight end
ns.CursorPosition = function() return cursorX, 0 end
local ME = { name = "Player", guid = "Player-1", me = true, player = true, reaction = 5, class = "MAGE" }
local framed -- (the unit of the unit frame hovered)
local function Unit(token)
	if issecretvalue(token) then error("secret unit refused") end
	if token == "player" then return ME end
	if token == "mouseover" then return mo end
	if token == "party1" then return framed end
end
local function Hidden(u) return inside and not u.me end
local function Plain(field, default)
	return function(token)
		local u = Unit(token)
		if not u or u[field] == nil then return default end
		return u[field]
	end
end
local function Identity(field)
	return function(token)
		local u = Unit(token)
		if not u then return nil end
		if Hidden(u) then return SECRET end
		return u[field]
	end
end
UnitExists = function(token) return Unit(token) ~= nil end
UnitName, UnitGUID, UnitCreatureType = Identity("name"), Identity("guid"), Identity("creature")
UnitClass = function(token)
	local u = Unit(token)
	if not u then return nil end
	if Hidden(u) then return SECRET, SECRET end
	return u.class, u.class
end
UnitIsDead, UnitIsPlayer, UnitReaction = Plain("dead", false), Plain("player", false), Plain("reaction", 5)
UnitIsDeadOrGhost, UnitPlayerControlled = UnitIsDead, UnitIsPlayer
UnitCanAttack = function(_, token) return Plain("attack", false)(token) end
UnitIsFriend = function(_, token) return not Plain("attack", false)(token) end
UnitIsUnit = function(a, b) return Unit(a) ~= nil and Unit(a) == Unit(b) end
C_QuestLog = { UnitIsRelatedToActiveQuest = function() return false end, GetNumQuestLogEntries = function() return 0 end,
	GetInfo = function() return nil end }
ns.IsQuestMob = function() return false end
if client == "retail" then
	GetMouseFoci = function() return { focus } end
else
	rawset(_G, "GetMouseFoci", false)
	GetMouseFocus = function() return focus end
end

-- The tooltip, filled as the game does: the data, the post calls, shown.
local tip, shown, data = GameTooltip, false, nil
local function Script(name) local fn = tip._scripts[name] if fn then fn(tip) end end
local TipHide = tip.Hide
rawset(tip, "IsShown", function() return shown end)
rawset(tip, "IsVisible", function() return shown end)
rawset(tip, "Show", function() if not shown then shown = true Script("OnShow") end end)
rawset(tip, "Hide", function(self)
	TipHide(self)
	data = nil
	if shown then shown = false Script("OnHide") end
end)
rawset(tip, "GetTooltipData", function() return data end)
rawset(tip, "GetUnit", function()
	if not data or data.type ~= 2 then return nil end
	if issecretvalue(data.guid) then return SECRET, SECRET, SECRET end
	return data.lines[1].leftText, data.token, data.guid
end)
rawset(tip, "GetItem", function() return nil end)
rawset(tip, "NumLines", function() return data and #data.lines or 0 end)
rawset(tip, "GetAlpha", function() return 1 end)
rawset(tip, "GetName", function() return "GameTooltip" end)
local nameColor
for i = 1, 2 do
	local line = UIParent:CreateFontString("GameTooltipTextLeft" .. i)
	_G["GameTooltipTextLeft" .. i] = line
	rawset(line, "GetText", function() return data and data.lines[i] and data.lines[i].leftText or nil end)
	rawset(line, "SetTextColor", function(_, r, g, b) if i == 1 then nameColor = ("%.1f %.1f %.1f"):format(r, g, b) end end)
	local right = UIParent:CreateFontString("GameTooltipTextRight" .. i)
	_G["GameTooltipTextRight" .. i] = right
	rawset(right, "GetText", function() return nil end)
end
local function Fill(new)
	data = new
	for _, each in ipairs(postCalls) do
		if each.kind == "ALL" or each.kind == new.type then each.fn(tip, new) end
	end
	tip:Show()
end
local serial = 0
local function Thing(kind, name)
	serial = serial + 1
	name = name or (kind .. " " .. serial)
	if kind == "me" then return ME end
	if kind == "object" then return { object = true, name = name } end
	return { name = name, guid = "Creature-" .. serial, creature = "Humanoid", attack = kind == "mob",
		reaction = kind == "mob" and 2 or 5 }
end
local function Data(u, token)
	if u.object then return { type = 4, lines = { { type = 0, leftText = u.name } } } end
	local hidden = Hidden(u)
	return { type = 2, token = token, guid = hidden and SECRET or u.guid, lines = {
		{ type = 2, leftText = hidden and SECRET or u.name }, { type = 0, leftText = hidden and SECRET or "Level 10" } } }
end
-- The mouse straight onto a thing in the world: the unit, the fill, then the events, one frame.
local function Hover(u)
	mo, focus, cursorX = not u.object and u or nil, WorldFrame, cursorX + 40
	if not shown then tip:SetOwner(UIParent) end
	Fill(Data(u, "mouseover"))
	wow.Fire("WORLD_CURSOR_TOOLTIP_UPDATE", 1)
	wow.Fire("UPDATE_MOUSEOVER_UNIT")
end
local function Tick(seconds) now = now + (seconds or 0.1) ns.UpdateTooltip() end
-- (Hide until the mouse is still puts a tooltip back itself: a unit by SetUnit, an object's noted lines.)
GameTooltip_SetDefaultAnchor = function(tooltip, parent) tooltip:SetOwner(parent) end
rawset(tip, "SetUnit", function(_, token) Fill(Data(Unit(token), token)) end)
rawset(tip, "AddLine", function(_, text)
	data = data or { type = 4, lines = {} }
	data.lines[#data.lines + 1] = { type = 0, leftText = text }
end)
local frame = CreateFrame("Frame", nil, UIParent) -- (a unit frame, or a button with no unit)
local function HoverFrame(u, unitFrame)
	frame.unit, framed, focus, cursorX = unitFrame and "party1" or nil, u, frame, cursorX + 40
	mo = nil -- (rule: "mouseover" isn't the frame's unit yet at the fill)
	tip:SetOwner(frame)
	Fill(Data(u, "party1"))
	if not u.object then mo = u end
	wow.Fire("UPDATE_MOUSEOVER_UNIT")
end

local timers = {}
C_Timer.NewTimer = function(_, fn)
	local t = { fn = fn }
	t.Cancel = function(self) self.fn = nil end
	timers[#timers + 1] = t
	return t
end
C_Timer.After = function() end

local PLAYERS = "nocombat or combat and not hoverdead and not tipenemy and not tipfriendly or calm and not hoverdead"
	.. " and not tipenemy and not tipfriendly" -- (the reported rule)
local decided = 0
local realRow = ns.RowOnNow
ns.RowOnNow = function(key, ...) if key == "tooltip:All" then decided = decided + 1 end return realRow(key, ...) end
local function Words()
	local words = {}
	for word in pairs((ns.lastTooltipWhy or { kinds = {} }).kinds) do words[#words + 1] = word end
	table.sort(words)
	return table.concat(words, " ")
end
local function Clear(c, rule)
	fight = false
	ns.TooltipFadeCancel()
	if shown then tip:Hide() end
	mo, framed, data = nil, nil, nil
	inside = c.place == "dungeon"
	db.enabled, db.handleTooltips, db.mouseover = true, c.page ~= "off", true
	db.tooltipStillMode, db.tooltipShowStill, db.tooltipFadeTime = c.still == "wait" and "show" or "off", 2, 0
	db.tooltipFullAfter, db.tooltipStyle = 0, false
	db.frameRules = { ["tooltip:All"] = rule == "players" and PLAYERS or "hover or not hover" }
	for _, part in ipairs(ns.TOOLTIP_PARTS) do
		db["tooltipShow" .. part .. "First"], db["tooltipShow" .. part .. "Later"] = true, true
	end
	ns.lastCinematic = c.cine ~= "off"
	if ns.lastTooltipWhy then wipe(ns.lastTooltipWhy.kinds) end
	ns.settingsStamp = (ns.settingsStamp or 0) + 1
	Tick(10)
	fight = rule == "players"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tooltip-moves",
	fixed = { client = client },
	dims = {
		{ "place", { "world", "dungeon" } },
		{ "still", { "off", "wait" } }, -- (Hide until the mouse is still)
		{ "rule", { "all", "players" } },
		{ "from", { "nothing", "mob", "npc", "object", "samename" } },
		{ "to", { "mob", "npc", "object", "me" } },
	},
	cell = function(c)
		Clear(c, c.rule)
		local to = Thing(c.to)
		if c.from ~= "nothing" then
			Hover(c.from == "samename" and Thing(c.to, to.name) or Thing(c.from))
			Tick() Tick(3) Tick()
			if c.rule == "all" and not shown then return "the first one isn't up" end
		end
		decided, now = 0, now + 0.02 -- (a frame of its own)
		Hover(to)
		Tick()
		return ("%s %s decided %d"):format(Words(), shown and "shown" or "hidden", decided)
	end,
	expect = function(c)
		local word = c.to == "mob" and "tipenemy" or c.to == "object" and "tipother" or "tipfriendly"
		local hidden = c.still == "wait" or c.rule == "players" and c.to ~= "object"
		return ("%s %s decided 1"):format(word, hidden and "hidden" or "shown")
	end,
})

Matrix.Run({
	name = "tooltip-kinds",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		{ "cine", { "on", "off" } },
		{ "place", { "world", "dungeon" } },
		{ "owner", { "world", "unitframe", "button" } },
		{ "unit", { "mob", "npc", "object", "me" } },
	},
	cell = function(c)
		Clear(c, "players")
		local u = Thing(c.unit)
		if c.owner == "world" then Hover(u) else HoverFrame(u, c.owner == "unitframe") end
		local words = Words() -- (as it fills: the tick after may ask again)
		Tick()
		-- (Page or CineMode off: nothing's decided, its words are the last tooltip's.)
		if c.page == "off" or c.cine == "off" then words = "-" end
		return ("%s %s"):format(words, shown and "shown" or "hidden")
	end,
	expect = function(c)
		local word = c.unit == "mob" and "tipenemy" or c.unit == "object" and "tipother" or "tipfriendly"
		-- (A button's tooltip has no unit frame to ask: not known in a dungeon.)
		if c.owner == "button" and c.place == "dungeon" and (c.unit == "mob" or c.unit == "npc") then word = "tipother" end
		if c.page == "off" or c.cine == "off" then return "- shown" end
		return ("%s %s"):format(word, word == "tipother" and "shown" or "hidden")
	end,
})

local edge
local realEdges = ns.DressStyleEdges
ns.DressStyleEdges = function(border, size, r, g, b, ...)
	edge = r and ("%.1f %.1f %.1f"):format(r, g, b) or "none"
	return realEdges(border, size, r, g, b, ...)
end
Matrix.Run({
	name = "tooltip-colors",
	fixed = { client = client },
	dims = {
		{ "place", { "world", "dungeon" } },
		{ "owner", { "world", "unitframe", "button" } },
		{ "unit", { "mob", "npc", "object", "me" } },
	},
	cell = function(c)
		Clear(c, "all")
		db.styleGeneral, db.tooltipStyle, db.tooltipEdge, db.tooltipNames = true, true, "colored", "class"
		ns.settingsStamp = (ns.settingsStamp or 0) + 1
		ns.RefreshTooltipStyle()
		nameColor, edge = "the game's", "none"
		local u = Thing(c.unit)
		if c.owner == "world" then Hover(u) else HoverFrame(u, c.owner == "unitframe") end
		return ("name %s edge %s"):format(nameColor, edge)
	end,
	expect = function(c)
		local color = c.unit == "mob" and "0.8 0.1 0.1" or c.unit == "npc" and "0.1 0.6 0.1" or c.unit == "me" and "0.2 0.8 0.9"
		if c.owner == "button" and c.place == "dungeon" and c.unit ~= "me" then color = nil end
		return color and ("name %s edge %s"):format(color, color) or "name the game's edge 0.6 0.6 0.6"
	end,
})

Matrix.Run({
	name = "tooltip-object",
	fixed = { client = client },
	dims = {
		{ "place", { "world", "dungeon" } },
		{ "later", { "cut", "kept" } }, -- (the After column's objects' Quest row)
		{ "unit", { "mob", "npc", "object", "me" } },
	},
	cell = function(c)
		Clear(c, "all")
		db.tooltipFullAfter, db.tooltipFadeTime = 2, 0.4
		db.tooltipShowObjQuestFirst, db.tooltipShowObjQuestLater = c.later == "cut", c.later ~= "cut"
		ns.settingsStamp = (ns.settingsStamp or 0) + 1
		timers = {}
		Hover(Thing(c.unit))
		local ran = 0
		for _, t in ipairs(timers) do if t.fn then ran = ran + 1 t.fn() end end
		if ran == 0 then return "no wait" end
		return ns.TooltipWaitState() and "stays" or "fades out and in"
	end,
	expect = function(c)
		return c.unit == "object" and c.later == "cut" and "fades out and in" or "stays"
	end,
})
-- luacheck: pop
