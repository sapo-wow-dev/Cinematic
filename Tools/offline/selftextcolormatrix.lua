-- Text on You's copies of the game's combat text, every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix cards
-- Tools/audits/2026-12-03-self-text-merge-color.md and
-- Tools/audits/2026-12-03-self-text-copy-kind.md):
--   python -I Tools/offline/run.py Tools/offline/selftextcolormatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/selftextcolormatrix.lua forever --base <ref>
-- The game's CombatText as its code does it (Blizzard_CombatText,
-- CombatText.lua): its OnEvent works out the message and calls AddMessage,
-- which takes a line from its pool and sets its words, then its color.
-- One or two messages land in one frame (a), one more 0.2 s later (b):
-- a hit (-26, red), a mana gain (+20 Mana, blue), a rage gain (+15 Rage,
-- red: the game's power colors), Mana Low (the game's red). The game's
-- frame gets each event before ours or after (order: which frames registered
-- first, not ours to pick), its lines made before our hook or new from its
-- pool (lines), Merge repeats on or off (merge).
-- Each cell: the texts we show, oldest first, words and color.
-- What's right (the user, 2026-12-03, "mana gains sometimes blue sometimes
-- red"): every message once, in the game's own color, whatever the order or
-- the lines; Merge repeats joins only the same kind in the same color.

local client = arg and arg[1] or "forever"
local now = 100
local ct
local premade = {}
local lineMode, nextLine = "made", 0
local current -- the message the game's OnEvent draws now
local function Install(wow)
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	hooksecurefunc = function(obj, name, fn)
		if type(obj) == "string" then obj, name, fn = _G, obj, name end
		local old = obj[name]
		obj[name] = function(...)
			local a, b, c, d = old(...)
			fn(...)
			return a, b, c, d
		end
	end
	local M = wow.Methods
	function M:SetFont(file, size, flags) self._font = { file, size, flags } return true end
	function M:GetFont() return self._font and self._font[1] end
	function M:SetTextColor(r, g, b) self._color = { r, g, b } end
	function M:GetTextColor() return unpack(self._color or { 1, 1, 1 }) end
	function M:SetFormattedText(fmt, ...) self._text = fmt:format(...) end
	ct = wow.CreateFrame("Frame", "CombatText", UIParent)
	ct._alpha = 1
	rawset(ct, "SetAlpha", function(self, a) self._alpha = a end)
	rawset(ct, "GetAlpha", function(self) return self._alpha end)
	for i = 1, 6 do premade[i] = ct:CreateFontString() end
	-- (CombatTextMixin:AddMessage: a line from the pool, its words, then its color.)
	rawset(ct, "AddMessage", function(_, message, _, r, g, b)
		local line
		if lineMode == "new" then
			line = ct:CreateFontString()
		else
			nextLine = nextLine % #premade + 1
			line = premade[nextLine]
		end
		line:SetText(message)
		line:SetTextColor(r, g, b)
	end)
	-- (CombatTextMixin:OnEvent: the message for this event, if any.)
	ct:SetScript("OnEvent", function(self, event)
		if current and current.draw == event then self:AddMessage(current.words, nil, unpack(current.color)) end
	end)
	ct:RegisterEvent("COMBAT_TEXT_UPDATE")
	ct:RegisterEvent("UNIT_POWER_UPDATE")
	ct:RegisterEvent("UNIT_HEALTH")
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, Install)
local db = ns.db
db.styleGeneral, db.selfTextStyle, db.selfTextBy = true, true, "ours"
for _, frame in ipairs(ns.selfTextFrames) do frame._isEngine = true end
ns.RefreshSelfTextStyle()

local RED, RAGE, BLUE = { 1, 0.1, 0.1 }, { 1, 0, 0 }, { 0, 0, 1 }
-- Each message: the events the game sends for it, in order, and the one its
-- combat text draws on.
local MESSAGES = {
	hit = { words = "-26", color = RED, events = { { "UNIT_HEALTH", "player" }, { "COMBAT_TEXT_UPDATE", "DAMAGE" } },
		draw = "COMBAT_TEXT_UPDATE" },
	mana = { words = "+20 Mana", color = BLUE, draw = "COMBAT_TEXT_UPDATE",
		events = { { "UNIT_POWER_UPDATE", "player", "MANA" }, { "COMBAT_TEXT_UPDATE", "ENERGIZE" } } },
	rage = { words = "+15 Rage", color = RAGE, draw = "COMBAT_TEXT_UPDATE",
		events = { { "UNIT_POWER_UPDATE", "player", "RAGE" }, { "COMBAT_TEXT_UPDATE", "ENERGIZE" } } },
	manalow = { words = "Mana Low", color = RED, draw = "UNIT_POWER_UPDATE",
		events = { { "UNIT_POWER_UPDATE", "player", "MANA" } } },
}
local GROUP = { hit = "damage", mana = "power", rage = "power", manalow = "low" }

-- One event to every frame registered for it: the game's first or last.
local function Send(order, event, ...)
	local others = {}
	for _, frame in ipairs(wow.frames) do
		if frame ~= ct and frame._events[event] and frame._scripts.OnEvent then others[#others + 1] = frame end
	end
	local a1, a2 = ...
	local function Game()
		if ct._events[event] then ct._scripts.OnEvent(ct, event, a1, a2) end
	end
	if order == "gamefirst" then Game() end
	for _, frame in ipairs(others) do pcall(frame._scripts.OnEvent, frame, event, a1, a2) end
	if order == "oursfirst" then Game() end
end
local function Land(order, name)
	local message = MESSAGES[name]
	current = message
	for _, event in ipairs(message.events) do Send(order, unpack(event)) end
	current = nil
end
local function Frame(seconds)
	for _ = 1, math.max(1, math.floor(seconds / 0.02 + 0.5)) do
		now = now + 0.02
		for _, frame in ipairs(ns.selfTextFrames) do
			local update = frame._scripts.OnUpdate
			if update and frame._shown then pcall(update, frame, 0.02) end
		end
	end
end
local function ColorName(c)
	if not c then return "none" end
	local function Is(want) return c[1] == want[1] and c[2] == want[2] and c[3] == want[3] end
	return Is(RED) and "red" or Is(RAGE) and "ragered" or Is(BLUE) and "blue" or table.concat(c, ",")
end
local function Shown()
	local parts = {}
	for _, text in ipairs(ns.SelfTextScreenBoard.live) do
		parts[#parts + 1] = ("%s %s"):format(tostring(text._text), ColorName(text._color))
	end
	return #parts > 0 and table.concat(parts, " | ") or "nothing"
end

local function Split(a) local list = {} for name in a:gmatch("[^+]+") do list[#list + 1] = name end return list end

-- What's right: each message once in its own color; with Merge repeats, one
-- of the same kind and color within the window joins the newest such text.
local function Right(c)
	local texts = {}
	local list = Split(c.a)
	if c.b ~= "none" then list[#list + 1] = c.b end
	for _, name in ipairs(list) do
		local message = MESSAGES[name]
		local into
		if c.merge == "on" then
			for i = #texts, 1, -1 do
				if texts[i].group == GROUP[name] and texts[i].color == message.color then into = texts[i] break end
			end
		end
		if into then
			into.count = into.count + 1
			into.words = ("%s x%d"):format(message.words, into.count)
		else
			texts[#texts + 1] = { group = GROUP[name], color = message.color, words = message.words, count = 1 }
		end
	end
	local parts = {}
	for _, text in ipairs(texts) do parts[#parts + 1] = ("%s %s"):format(text.words, ColorName(text.color)) end
	return table.concat(parts, " | ")
end

local DIMS = {
	{ "order", { "gamefirst", "oursfirst" } },
	{ "lines", { "made", "new" } },
	{ "merge", { "on", "off" } },
	{ "a", { "hit", "mana", "rage", "hit+mana", "mana+hit", "rage+mana" } },
	{ "b", { "none", "mana", "hit", "manalow" } },
}
-- Every cell pinned to what's right (worked out above, the same for every cell).
local pins = {}
local function Walk(depth, c, pattern)
	if depth > #DIMS then
		pins[#pins + 1] = { pattern, Right(c) }
		return
	end
	local dim = DIMS[depth]
	for _, value in ipairs(dim[2]) do
		c[dim[1]] = value
		Walk(depth + 1, c, (pattern == "" and "" or pattern .. " ") .. dim[1] .. "=" .. value)
	end
end
Walk(1, {}, "")

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "selftext-color",
	fixed = { client = client },
	dims = DIMS,
	cell = function(c)
		db.selfTextMerge = c.merge == "on"
		lineMode = c.lines
		-- (Lines made before: hooked as ours would at its refresh.)
		ns.RefreshSelfTextStyle()
		for _, name in ipairs(Split(c.a)) do Land(c.order, name) end
		Frame(0.02)
		Frame(0.2)
		if c.b ~= "none" then Land(c.order, c.b) end
		Frame(0.04)
		local out = Shown()
		-- (All gone before the next cell.)
		Frame(5)
		return out
	end,
	pins = pins,
})
