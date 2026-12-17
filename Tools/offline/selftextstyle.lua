-- Text on You (Style/SelfTextStyle.lua), offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selftextstyle.lua < /dev/null
-- On a stand-in of the game's CombatText: the page on hides the game's frame
-- (alpha 0, kept there) and copies each message it draws into ours with the
-- secret words as given; the event of the same instant gives the kind (before
-- or after the text), combo points by the power type, no event by what else
-- happened (Low Mana, +Combat); the game's color or the kind's own; a kind
-- hidden; crits bigger; the spot follows the Shoulder Cam and Side puts it
-- beside you; Who draws The game's / None; the page off puts the game's back;
-- the page builds. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 213
local ns, wow = dofile("Tools/offline/load.lua")("forever")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 100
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
local SECRET = {}
local function S(v) local t = { v = v } SECRET[t] = true return t end
issecretvalue = function(v) return SECRET[v] == true end
local shift = 0
ns.ShoulderYouShift = function() return shift end
UIParent.GetWidth = function() return 1920 end

-- The game's CombatText: a frame, its texts, an alpha.
local ct = CreateFrame("Frame")
ct._alpha = 1
ct.SetAlpha = function(self, a) self._alpha = a end
ct.GetAlpha = function(self) return self._alpha end
_G.CombatText = ct
local game = {}
for i = 1, 3 do
	local fs = ct:CreateFontString()
	fs._color = { 1, 1, 1 }
	fs.SetTextColor = function(self, r, g, b) self._color = { r, g, b } end
	fs.GetTextColor = function(self) return unpack(self._color) end
	game[i] = fs
end
_G.CombatTextFont = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 127291, "FILTER" end }
-- (As the game draws, Blizzard_CombatText: its OnEvent works out the message
-- for the event and calls AddMessage, which sets a line's words, then its
-- color. Audit 2026-12-03: this stand-in set a line's words with no
-- AddMessage, which the game never does.)
local current -- the message the game draws: { words, color, draw = its event, or "any" }
ct.AddMessage = function(self, message, scroll, r, g, b, displayType, isStaggered)
	local region = game[1]
	region:SetText(message)
	region:SetTextColor(r, g, b)
	-- (Section 18: the game's own new text, as its AddMessage leaves it.)
	if self.MirrorGame then self:MirrorGame(scroll, displayType, isStaggered) end
end
ct:SetScript("OnEvent", function(self, event)
	if current and (current.draw == event or current.draw == "any") then
		local message = current
		current = nil
		self:AddMessage(message.words, self.scrollFunction, message.color[1], message.color[2], message.color[3],
			message.display, message.staggered)
	end
end)
for _, event in ipairs({ "COMBAT_TEXT_UPDATE", "UNIT_POWER_UPDATE", "UNIT_HEALTH", "PLAYER_REGEN_DISABLED" }) do
	ct:RegisterEvent(event)
end

-- Ours, recorded.
local layer = _G.CinematicSelfText
local made, lastSet = {}, nil
layer.CreateFontString = function()
	local fs = {}
	fs.SetFont = function(self, file, size, flags) self.file, self.size, self.flags, self.fontObject = file, size, flags, nil end
	fs.SetFontObject = function(self, object) self.file, self.size, self.flags, self.fontObject = "object", nil, nil, object end
	fs.SetTextHeight = function(self, h) self.height = h self.heights = (self.heights or 0) + 1 end
	fs.SetTextColor = function(self, r, g, b) self.color = { r, g, b } end
	fs.SetText = function(self, words)
		-- (As the game: no font yet, an error. Forever 2026-11-21.)
		if not self.file then error("FontString:SetText(): Font not set") end
		self.words = words
		self.history = self.history or {}
		self.history[#self.history + 1] = words
		lastSet = self
	end
	fs.SetShadowColor = function(self, _, _, _, a) self.shadowAlpha = a end
	fs.SetFormattedText = function(self, fmt, ...)
		if not self.file then error("FontString:SetText(): Font not set") end
		self.formatted = { fmt, ... }
		lastSet = self
	end
	fs.SetShadowOffset = function(self, x) self.shadow = x end
	fs.ClearAllPoints = function() end
	fs.SetPoint = function(self, point, rel, _, x, y) self.point, self.rel, self.x, self.y = point, rel, x, y end
	fs.SetAlpha = function(self, a) self.alpha = a end
	fs.SetTextScale = function(self, s) self.scale = s end
	fs.Show = function(self) self.shown = true end
	fs.Hide = function(self) self.shown = false end
	made[#made + 1] = fs
	return fs
end
-- (The mirror's board, its own frame: the same recorded texts.)
_G.CinematicSelfTextMirror.CreateFontString = layer.CreateFontString
-- luacheck: pop

local function Frame(seconds)
	for _ = 1, math.max(1, math.floor((seconds or 0.02) / 0.02 + 0.5)) do
		now = now + 0.02
		for _, frame in ipairs(ns.selfTextFrames) do
			local update = frame._scripts.OnUpdate
			if update and frame._shown then pcall(update, frame, 0.02) end
		end
	end
end
local function Live()
	local list = {}
	for _, fs in ipairs(made) do if fs.shown then list[#list + 1] = fs end end
	return list
end
local function Newest() return lastSet end
-- A message as the game draws it: its COMBAT_TEXT_UPDATE (kind), or with
-- none the event extra() sends (Low Mana on your power, +Combat on the fight
-- starting). gameFirst: the game's frame gets the event before ours (else
-- after: every frame of ours was made before it).
local function Send(gameFirst, event, ...)
	if gameFirst then ct:GetScript("OnEvent")(ct, event, ...) end
	for _, frame in ipairs(wow.frames) do
		local handler = frame ~= ct and frame._events[event] and frame._scripts.OnEvent
		if handler then pcall(handler, frame, event, ...) end
	end
	if not gameFirst then ct:GetScript("OnEvent")(ct, event, ...) end
end
local function Message(kind, words, color, extra, gameFirst)
	current = { words = words, color = color, draw = kind and "COMBAT_TEXT_UPDATE" or "any" }
	if extra then extra() end
	if kind then Send(gameFirst, "COMBAT_TEXT_UPDATE", kind) end
	current = nil
	Frame(0.04)
end

local db = ns.db
db.styleGeneral, db.selfTextStyle = true, true
-- The defaults (2026-12-09): the game's own text, mirrored, over you, no merging.
Check("defaults: motion The game's, over you, merge off", ns.DEFAULTS.selfTextMotion == "game"
	and ns.DEFAULTS.selfTextSide == "over" and ns.DEFAULTS.selfTextMerge == false)
-- (Sections 1-17 were written for the look before: Up, Free side; 13 turns
-- merging on itself. 18 checks the mirror, the default.)
local OLD_LOOK = { selfTextMotion = "up", selfTextSide = "free", selfTextMerge = false }
for key, value in pairs(OLD_LOOK) do db[key] = value end
ns.RefreshSelfTextStyle()
local state = ns.SelfTextState()
Check("page on: on", state.on == true and state.by == "ours")
Check("the game's frame hidden", ct._alpha == 0, ct._alpha)
Check("its drawing hooked", state.hooked == true, state.hooked)
ct:SetAlpha(1)
Check("kept hidden if the game sets it", ct._alpha == 0, ct._alpha)

-- 1. A hit: the secret words as given, the game's color, its kind.
local words = S("-26")
Message("DAMAGE", words, { 1, 0.1, 0.1 })
local hit = Newest()
Check("hit copied", hit and hit.words == words and hit.shown)
Check("hit in the game's color", hit and hit.color[1] == 1 and hit.color[2] == 0.1, hit and table.concat(hit.color, " "))
Check("hit's kind counted", ns.SelfTextStats.kinds.DAMAGE == 1)
Check("game's font when Game's", hit and hit.file == "Fonts\\FRIZQT__.TTF", hit and hit.file)
Check("a hit's size", hit and hit.size == 24, hit and hit.size)
Check("game's shadow", hit and hit.flags == "" and (hit.shadow or 0) > 0)

-- 2. A crit, bigger; the earlier text pushed up out of its way.
local before = hit.y
Message("DAMAGE_CRIT", S("-74"), { 1, 0.1, 0.1 })
local crit = Newest()
Frame(0.02)
Check("crit bigger", crit and crit.size == 36, crit and crit.size)
Check("older text pushed along", hit.y > before + 30, ("%s -> %s"):format(tostring(before), tostring(hit.y)))

-- 3. Combo points come as ENERGIZE, told by the power type then.
db.selfText_comboColor, db.selfText_comboR, db.selfText_comboG, db.selfText_comboB = "custom", 0.2, 0.4, 0.6
Message("ENERGIZE", S("<2 Combo Points>"), { 1, 1, 1 }, function() wow.Fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS") end)
local combo = Newest()
Check("combo points in combo's own color", combo and combo.color[1] == 0.2 and combo.color[3] == 0.6,
	combo and table.concat(combo.color, " "))
Message("ENERGIZE", S("+20 Mana"), { 0.3, 0.5, 1 }, function() wow.Fire("UNIT_POWER_UPDATE", "player", "MANA") end)
Check("mana stays power (the game's color)", Newest().color[3] == 1)

-- 4. No event: Low Mana by your power then, +Combat by the fight starting.
local count = #made
Message(nil, S("Mana Low"), { 1, 0.1, 0.1 }, function() wow.Fire("UNIT_POWER_UPDATE", "player", "MANA") end)
Check("no-event text still drawn", #made == count + 1 or Newest().words ~= nil)
db.selfText_lowColor = "off"
local shownBefore = ns.SelfTextStats.shown
Message(nil, S("Health Low"), { 1, 0.1, 0.1 }, function() wow.Fire("UNIT_HEALTH", "player") end)
Check("low hidden: dropped", ns.SelfTextStats.shown == shownBefore)
db.selfText_lowColor = "game"
db.selfText_combatColor = "custom"
db.selfText_combatR, db.selfText_combatG, db.selfText_combatB = 0, 1, 1
Message(nil, S("+Combat"), { 1, 1, 1 }, function() wow.Fire("PLAYER_REGEN_DISABLED") end)
Check("+Combat as combat", Newest().color[1] == 0 and Newest().color[2] == 1, table.concat(Newest().color, " "))

-- 5. The game's frame getting the event before ours: still its kind.
db.selfText_healColor = "custom"
db.selfText_healR, db.selfText_healG, db.selfText_healB = 0.5, 0.5, 0
Message("HEAL", S("+120 [Sapo]"), { 0.1, 1, 0.1 }, nil, true)
Check("the game's frame first: its kind", Newest().color[1] == 0.5, table.concat(Newest().color, " "))

-- 6. The spot: the Shoulder Cam's slide, eased; Free side away from the middle; Over you.
shift = -400
Frame(1)
Message("DAMAGE", S("-9"), { 1, 0.1, 0.1 })
local spotHit = Newest()
Frame(0.02)
Check("follows you, on your free side", spotHit.x < -480 and spotHit.x > -500, spotHit.x)
db.selfTextSide = "over"
Message("DAMAGE", S("-8"), { 1, 0.1, 0.1 })
Frame(0.02)
Check("over you", math.abs(Newest().x + 400) < 2, Newest().x)
db.selfTextSide = "split"
Message("HEAL", S("+50"), { 0.1, 1, 0.1 })
Frame(0.02)
Check("split: gained on the other side", math.abs(Newest().x + 310) < 2, Newest().x)
db.selfTextSide = "free"
db.selfTextFollow = false
Frame(1)
Message("DAMAGE", S("-7"), { 1, 0.1, 0.1 })
Frame(0.02)
Check("follow off: over you in the middle (no side to be free on)", math.abs(Newest().x) < 2, Newest().x)
shift = 0
db.selfTextFollow = true
Frame(1)
Message("DAMAGE", S("-6"), { 1, 0.1, 0.1 })
Frame(0.02)
Check("no Shoulder Cam: over you, centered", math.abs(Newest().x) < 2, Newest().x)
db.selfTextSide = "split"
Message("HEAL", S("+40"), { 0.1, 1, 0.1 })
Frame(0.02)
Check("split in the middle: gained on the left", Newest().x < -80, Newest().x)
Message("DAMAGE", S("-5"), { 1, 0.1, 0.1 })
Frame(0.02)
Check("split in the middle: taken on the right", Newest().x > 80, Newest().x)
shift = -400
Frame(1)
db.selfTextSide, db.selfTextFollow = "free", true

-- 7. Texts go after their time.
Frame(2)
Check("all gone after their time", #Live() == 0, #Live())

-- 8. Who draws: None hides it all; The game's gives the game's back.
db.selfTextBy = "none"
ns.RefreshSelfTextStyle()
count = ns.SelfTextStats.shown
Message("DAMAGE", S("-5"), { 1, 0.1, 0.1 })
Check("none: nothing drawn, game's hidden", ns.SelfTextStats.shown == count and ct._alpha == 0)
db.selfTextBy = "game"
ns.RefreshSelfTextStyle()
Check("game's: its frame back", ct._alpha == 1, ct._alpha)
local copied = ns.SelfTextStats.copied
Message("DAMAGE", S("-4"), { 1, 0.1, 0.1 })
Check("game's: nothing copied", ns.SelfTextStats.copied == copied)
db.selfTextBy = "ours"
ns.RefreshSelfTextStyle()
Check("ours again: hidden", ct._alpha == 0)

-- 9. A Style font, a size.
db.selfTextFont, db.selfTextSize, db.selfTextEdge = "bebas", 2, "edge"
Message("DAMAGE", S("-3"), { 1, 0.1, 0.1 })
Check("size 2", Newest().size == 48, Newest().size)
Check("outline", Newest().flags == "OUTLINE", Newest().flags)
db.selfTextFont, db.selfTextSize, db.selfTextEdge = "game", 1, "game"

-- 10. The page off: the game's back, ours gone.
db.selfTextStyle = false
ns.RefreshSelfTextStyle()
Check("page off: the game's frame back", ct._alpha == 1)
Check("page off: ours gone", #Live() == 0)
db.styleGeneral, db.selfTextStyle = false, true
ns.RefreshSelfTextStyle()
Check("Style hub off: the game's frame back", ct._alpha == 1)

-- 11. The sample.
db.styleGeneral = true
ns.RefreshSelfTextStyle()
ns.SelfTextSample("Overpower!", "alert")
Check("sample drawn", Newest().words == "Overpower!" and Newest().shown)

-- 11b. A reused text blanked before its new words; the game's floating text held on while ours draw.
do
	local reused
	for _, fs in ipairs(made) do if fs.history and #fs.history >= 4 then reused = fs break end end
	local blanked = reused ~= nil
	if reused then
		for i = 1, #reused.history, 2 do if reused.history[i] ~= "" then blanked = false end end
	end
	Check("a reused text blanked before each use", blanked)
	Check("the game's floating text held on while ours draw", ns.SELF_TEXT_GAME_ON.active == true)
	db.selfTextBy = "game"
	ns.RefreshSelfTextStyle()
	Check("and let go for The game's", not ns.SELF_TEXT_GAME_ON.active)
	db.selfTextBy = "ours"
	ns.RefreshSelfTextStyle()
end

-- 11c. BattleText Forever and MSBT: their rows; theirs (the default) makes the page stand aside.
do
	local loadedAddons = { BattleTextForever = true, MikScrollingBattleText_Forever = true }
	C_AddOns.IsAddOnLoaded = function(name) return loadedAddons[name] or false end -- luacheck: ignore 122
	IsAddOnLoaded = C_AddOns.IsAddOnLoaded -- luacheck: ignore 121
	wow.Fire("ADDON_LOADED", "BattleTextForever")
	wow.Fire("ADDON_LOADED", "MikScrollingBattleText_Forever")
	local rows = {}
	for _, row in ipairs(ns.CONFLICTS) do if row.key == "style:selftext" then rows[row.addon] = row end end
	Check("BattleText Forever row", rows["BattleText Forever"] ~= nil)
	Check("MSBT row", rows["MikScrollingBattleText"] ~= nil)
	ns.RefreshSelfTextStyle()
	Check("theirs by default: Text on You stands aside", not ns.StyleOn("selfTextStyle") and ct._alpha == 1)
	db.conflictPicks = { ["BattleText Forever:style:selftext"] = "ours" }
	_G.MikSBT = { IsModDisabled = function() return true end }
	ns.RefreshSelfTextStyle()
	Check("BattleText picked Ours, MSBT off: Text on You draws", ns.StyleOn("selfTextStyle") and ct._alpha == 0)
	Check("Ours: BattleText's incoming listed to hide", type(rows["BattleText Forever"].hide) == "table"
		and rows["BattleText Forever"].hide[1] == "BattleTextForeverIncoming")
	db.conflictPicks = nil
	_G.BattleTextForeverDB = { enabled = false }
	ns.RefreshSelfTextStyle()
	Check("BattleText switched off in its options: Text on You draws", ns.StyleOn("selfTextStyle"))
	-- (A character with settings of its own: its switch is in its own table,
	-- not the shared one. 2026-11-25, read from 1.43.0.)
	_G.BattleTextForeverDB = { enabled = true }
	_G.BattleTextForeverCharDB = { own = true, settings = { enabled = false } }
	ns.RefreshSelfTextStyle()
	Check("BattleText off in this character's own settings: Text on You draws", ns.StyleOn("selfTextStyle"))
	_G.BattleTextForeverCharDB = { own = true, settings = { enabled = true } }
	_G.BattleTextForeverDB = { enabled = false }
	ns.RefreshSelfTextStyle()
	Check("BattleText on in this character's own settings, off shared: it stands aside",
		not ns.StyleOn("selfTextStyle") and ct._alpha == 1)
	_G.BattleTextForever = { db = { enabled = false } }
	ns.RefreshSelfTextStyle()
	Check("BattleText's live settings off: Text on You draws", ns.StyleOn("selfTextStyle"))
	_G.BattleTextForever, _G.BattleTextForeverCharDB = nil, nil
	_G.BattleTextForeverDB = { enabled = false }
	_G.MikSBT = nil
	ns.RefreshSelfTextStyle()
	Check("MSBT on: Text on You stands aside", not ns.StyleOn("selfTextStyle") and ct._alpha == 1)
	_G.MikSBT = { IsModDisabled = function() return true end }
	ns.RefreshSelfTextStyle()
end

-- 11d. FlareUI's scrolling combat text: it hides the game's frame (Hide), and
-- hidden the game draws nothing to copy. Theirs: left hidden. Ours: shown
-- again at alpha 0, its three boxes held; hidden again for Theirs, for The
-- game's and with the page off.
do
	local Loaded = C_AddOns.IsAddOnLoaded
	C_AddOns.IsAddOnLoaded = function(name) return name == "FlareUI" or Loaded(name) end -- luacheck: ignore 122
	IsAddOnLoaded = C_AddOns.IsAddOnLoaded -- luacheck: ignore 121
	local tweaks = { enabled = true, scrollingText = true }
	_G.FlareUI = { db = { profile = { tweaks = tweaks } } }
	local boxes = {}
	for _, key in ipairs({ "damage", "healing", "other" }) do
		local box = CreateFrame("Frame", "FlareUI_ScrollingText_" .. key)
		box._alpha = 1
		box.SetAlpha = function(self, a) self._alpha = a end
		box.GetAlpha = function(self) return self._alpha end
		_G["FlareUI_ScrollingText_" .. key] = box
		boxes[#boxes + 1] = box
	end
	local function Boxes(alpha)
		for _, box in ipairs(boxes) do if box._alpha ~= alpha then return false end end
		return true
	end
	ct:Hide()
	wow.Fire("ADDON_LOADED", "FlareUI")
	local row
	for _, each in ipairs(ns.CONFLICTS) do
		if each.key == "style:selftext" and each.addon == "FlareUI" then row = each end
	end
	Check("FlareUI row, with no Both", row ~= nil and row.noBoth == true)
	db.conflictPicks = {}
	ns.RefreshSelfTextStyle()
	ns.UpdateConflictHolds()
	Check("FlareUI, Theirs by default: Text on You stands aside, its boxes up, the game's frame left hidden",
		not ns.StyleOn("selfTextStyle") and Boxes(1) and not ct:IsShown())
	ns.SetConflictPick(row, "ours")
	Check("FlareUI, Ours: the game's frame shown again at alpha 0, its boxes hidden",
		ns.SelfTextBy() == "ours" and ct:IsShown() and ct._alpha == 0 and Boxes(0))
	ct:Hide() -- (As FlareUI does when the game's combat text loads late.)
	ns.RefreshSelfTextStyle()
	Check("FlareUI, Ours: hidden again by FlareUI, it's shown again", ct:IsShown() and ct._alpha == 0)
	db.selfTextBy = "game"
	ns.RefreshSelfTextStyle()
	ns.UpdateConflictHolds()
	Check("FlareUI, Ours but The game's text picked: FlareUI's boxes draw it, the game's frame hidden again",
		Boxes(1) and not ct:IsShown() and ct._alpha == 1)
	db.selfTextBy = "ours"
	ns.RefreshSelfTextStyle()
	ns.UpdateConflictHolds()
	Check("FlareUI, Ours: back on", Boxes(0) and ct:IsShown())
	db.selfTextStyle = false
	ns.RefreshSelfTextStyle()
	ns.UpdateConflictHolds()
	Check("FlareUI, Ours, Text on You off: its boxes up, the game's frame hidden again", Boxes(1) and not ct:IsShown())
	db.selfTextStyle = true
	ns.RefreshSelfTextStyle()
	ns.SetConflictPick(row, "theirs")
	Check("FlareUI, back to Theirs: its boxes up, the game's frame hidden again at its own alpha",
		Boxes(1) and not ct:IsShown() and ct._alpha == 1)
	tweaks.scrollingText = false
	ct:Show() -- (A login with it off: FlareUI never hid it.)
	ns.RefreshSelfTextStyle()
	Check("FlareUI's text off: Text on You draws as ever", ns.StyleOn("selfTextStyle") and ct._alpha == 0)
	db.selfTextBy = "game"
	ns.RefreshSelfTextStyle()
	Check("a frame we didn't show isn't hidden by us", ct:IsShown())
	db.selfTextBy = "ours"
	db.conflictPicks = nil
	_G.FlareUI = false -- (nil: the stand-in game would make one up)
	ns.RefreshSelfTextStyle()
end

-- 13. The look's new parts (2026-11-21, the page's redesign).
local NewText = layer.CreateFontString
local function Fresh()
	for _, key in ipairs({ "selfTextMerge", "selfTextMost", "selfTextSticky", "selfTextShadow", "selfTextFade",
		"selfTextAcross", "selfTextSide", "selfTextMotion", "selfTextSize", "selfTextCrit", "selfTextFont", "selfTextEdge",
		"selfTextLife", "selfTextHeight", "selfTextFollow", "selfTextAlways", "selfTextBy" }) do
		db[key] = ns.DEFAULTS[key]
	end
	db.selfTextMotion, db.selfTextSide, db.selfTextMerge = "up", "free", true -- (the look these sections were written for)
	for _, group in ipairs(ns.SELF_TEXT_GROUPS) do
		for _, part in ipairs(ns.SELF_TEXT_PARTS) do
			local key = "selfText_" .. group.id .. part
			db[key] = ns.DEFAULTS[key]
		end
	end
	shift = 0
	Frame(3)
end
db.styleGeneral, db.selfTextStyle = true, true
ns.RefreshSelfTextStyle()
Fresh()

-- Merge repeats: the same kind within half a second, one text "x2"; a crit,
-- another kind, or after the window: its own.
local first = ns.SelfTextSample("-5", "damage")
now = now + 0.1
local merged = ns.SelfTextSample("-6", "damage")
Check("merge: the second merged into the first", merged == nil and first.formatted ~= nil
	and first.formatted[1] == "%s x%d" and first.formatted[2] == "-6" and first.formatted[3] == 2)
local critText = ns.SelfTextSample("-50", "damage", true)
Check("merge: a crit has its own", critText ~= nil)
Check("merge: another kind has its own", ns.SelfTextSample("+5", "heal") ~= nil)
now = now + 0.6
Check("merge: after the window its own", ns.SelfTextSample("-7", "damage") ~= nil)
db.selfTextMerge = false
Check("merge off: each its own", ns.SelfTextSample("-8", "damage") ~= nil and ns.SelfTextSample("-9", "damage") ~= nil)
Fresh()

-- At most: the oldest go.
db.selfTextMost, db.selfTextMerge = 3, false
for i = 1, 5 do ns.SelfTextSample("-" .. i, "damage") end
Check("at most 3 at once", #Live() == 3, #Live())
Fresh()

-- Two of a kind over you at once (<2 Combo Points>): the 2nd beside the 1st,
-- not stacked in the middle; Over you keeps both there.
db.selfTextMerge, db.selfTextSide = false, "lanes"
local combo1 = ns.SelfTextSample("<1 Combo Points>", "combo")
local combo2 = ns.SelfTextSample("<2 Combo Points>", "combo")
Frame(0.04)
Check("two combo texts on Lanes: the 1st in the middle, the 2nd beside it",
	math.abs(combo1.x) < 1 and math.abs(combo2.x) >= 80, ("%s, %s"):format(tostring(combo1.x), tostring(combo2.x)))
Fresh()
db.selfText_comboSide, db.selfTextMerge, db.selfTextSide = "over", false, "lanes"
combo1 = ns.SelfTextSample("<1 Combo Points>", "combo")
combo2 = ns.SelfTextSample("<2 Combo Points>", "combo")
Frame(0.04)
Check("combo set to Over you: both stay in the middle", math.abs(combo1.x) < 1 and math.abs(combo2.x) < 1)
db.selfText_comboSide, db.selfTextSide = "general", "free"
Fresh()

-- A kind's own parts.
db.selfTextMerge = false
db.selfText_damageSize = 2
Check("kind size 2", ns.SelfTextSample("-1", "damage").size == 48)
db.selfText_damageSize = 1
db.selfText_healCrit = 3
Check("kind crit size", ns.SelfTextSample("+1", "heal", true).size == 72)
db.selfText_damageFont = "bebas"
local fontText = ns.SelfTextSample("-2", "damage")
Check("kind font", tostring(fontText.file):find("Bebas", 1, true) ~= nil, fontText.file)
db.selfText_damageFont = "general"
db.selfText_missSide = "left"
local leftText = ns.SelfTextSample("Dodge", "miss")
Frame(0.04)
Check("kind side left", leftText.x < -80, leftText.x)
db.selfText_missMotion = "down"
local downText = ns.SelfTextSample("Parry", "miss")
Frame(0.04)
local y1 = downText.y
Frame(0.3)
Check("kind motion down", downText.y < y1, ("%s -> %s"):format(tostring(y1), tostring(downText.y)))
db.selfText_shieldShow = false
Check("kind switched off: not drawn", ns.SelfTextSample("Absorb", "shield") == nil)
db.selfText_shieldShow, db.selfText_shieldColor = true, "off"
Check("kind's old Hidden color: not drawn", ns.SelfTextSample("Absorb", "shield") == nil)
db.selfText_shieldColor = "custom"
db.selfText_shieldR, db.selfText_shieldG, db.selfText_shieldB = 0.1, 0.2, 0.3
local ownText = ns.SelfTextSample("Absorb", "shield")
Check("kind's own color", ownText.color[1] == 0.1 and ownText.color[3] == 0.3)
Fresh()

-- Crits stay: a crit lasts its time and STICK more, and barely moves.
db.selfTextSticky, db.selfTextLife, db.selfTextMerge = true, 1, false
local stay = ns.SelfTextSample("-90", "damage", true)
local plain = ns.SelfTextSample("-9", "damage")
Frame(0.04)
local stayY = stay.y
Frame(0.4)
Check("a staying crit barely moves", math.abs(stay.y - stayY) < 5, ("%s -> %s"):format(tostring(stayY), tostring(stay.y)))
Frame(0.8)
Check("past its time: the hit gone, the crit still up", not plain.shown and stay.shown)
Frame(1.2)
Check("then the crit goes too", not stay.shown)
Fresh()

-- Shadow strength, fade, across.
db.selfTextShadow = 0.5
Check("shadow strength", ns.SelfTextSample("-1", "damage").shadowAlpha == 0.5)
Fresh()
db.selfTextFade, db.selfTextLife = 0.3, 1
local fading = ns.SelfTextSample("-1", "damage")
Frame(0.5)
Check("fades from 30%", fading.alpha < 1 and fading.alpha > 0, fading.alpha)
Fresh()
db.selfTextAcross, db.selfTextSide = 100, "over"
local acrossText = ns.SelfTextSample("-1", "damage")
Frame(0.04)
Check("across 100", math.abs(acrossText.x - 100) < 1, acrossText.x)
Fresh()

-- The Show in row: not Always, and the row says no here: the game's text.
db.selfTextAlways = false
local rowSays = false
ns.RowOnNow = function(key) return key == ns.SELF_TEXT_ROW and rowSays end
now = now + 1
ns.RefreshSelfTextStyle()
Check("Show in off here: the game's", ns.SelfTextState().by == "game" and ct._alpha == 1)
rowSays = true
now = now + 1
ns.RefreshSelfTextStyle()
Check("Show in on here: ours", ns.SelfTextState().by == "ours" and ct._alpha == 0)
db.selfTextAlways = true
Fresh()

-- Sounds: a kind's, once per 0.3 s, the screen's only.
local played = {}
SOUNDKIT = { MAP_PING = 101, RAID_WARNING = 102, IG_MAINMENU_OPTION_CHECKBOX_ON = 103 } -- luacheck: ignore 121
PlaySound = function(kit) played[#played + 1] = kit end -- luacheck: ignore 121
db.selfText_lowSound, db.selfTextMerge = "alarm", false
ns.SelfTextSample("Mana Low", "low")
ns.SelfTextSample("Mana Low", "low")
Check("a kind's sound, once in 0.3 s", #played == 1 and played[1] == 102, #played)
now = now + 0.4
ns.SelfTextSample("Mana Low", "low")
Check("and again after", #played == 2)
Fresh()

-- The game's Text on Me ticks, read only.
local cvars = { floatingCombatTextComboPoints_v2 = "0", floatingCombatTextAuras_v2 = "1",
	floatingCombatTextRepChanges_v2 = "0", floatingCombatTextHonorGains_v2 = "1" }
local setAny = false
local realGet, realSet = GetCVar, SetCVar
GetCVar = function(name) return cvars[name] end -- luacheck: ignore 121
SetCVar = function(...) setAny = true return realSet(...) end -- luacheck: ignore 121
Check("tick off", ns.SelfTextGameTick("combo") == "off")
Check("tick on", ns.SelfTextGameTick("aura") == "on")
Check("either of two ticks on", ns.SelfTextGameTick("reward") == "on")
Check("no tick: nil", ns.SelfTextGameTick("damage") == nil)
Check("ticks never set", not setAny)
GetCVar, SetCVar = realGet, realSet -- luacheck: ignore 121

-- This fight's counts: a new fight starts them over.
ns.SelfTextStats.fight.copied = 9
wow.Fire("PLAYER_REGEN_DISABLED")
Check("a new fight's counts", ns.SelfTextStats.fight.copied == 0)

-- The preview's board: its own texts, scaled, placed from its anchor, no
-- sounds or counts.
do
	local previewLayer = CreateFrame("Frame")
	previewLayer.CreateFontString = NewText
	local anchor = CreateFrame("Frame")
	local board = ns.SelfTextNewBoard(previewLayer, anchor, 0.5, function() return -200 end)
	local shownBefore = ns.SelfTextStats.shown
	played = {}
	db.selfText_lowSound, db.selfTextMerge = "alarm", false
	local t = ns.SelfTextSample("Mana Low", "low", false, board)
	Check("preview: drawn on its board", t ~= nil and #board.live == 1 and #ns.SelfTextScreenBoard.live == 0)
	Check("preview: scaled", t and t.size == 12, t and t.size)
	Check("preview: no counts, no sound", ns.SelfTextStats.shown == shownBefore and #played == 0)
	local update = previewLayer._scripts.OnUpdate
	update(previewLayer, 5) -- (eased straight to you)
	update(previewLayer, 0.02)
	Check("preview: from its anchor, your spot scaled", t and math.abs(t.x - (-200 - 90) * 0.5) < 2, t and t.x)
	local g = ns.SelfTextGameSample("-26", "damage", board)
	Check("preview: the game's look, over you, its size", g and g.side == 0 and g.size == 12 and db.selfTextSize == 1)
	board:Clear()
	Check("preview: cleared", #board.live == 0)
end
Fresh()

-- 14. From the in-game run 2 (2026-11-21): Pop's texts kept a line apart;
-- the game's look in the middle, not over you; a board's lift.
db.selfTextMotion, db.selfTextMerge, db.selfTextSide = "pop", false, "over"
local p1 = ns.SelfTextSample("-1", "damage")
local p2 = ns.SelfTextSample("-2", "damage")
Frame(0.1)
Check("pop: texts on a side a line apart", math.abs(p1.y - p2.y) >= p2.line * 0.95,
	("%.1f apart, a line %.1f"):format(math.abs(p1.y - p2.y), p2.line))
Fresh()
do
	local previewLayer = CreateFrame("Frame")
	previewLayer.CreateFontString = NewText
	local board = ns.SelfTextNewBoard(previewLayer, previewLayer, 0.5, function() return -200 end, -40)
	db.selfTextAcross, db.selfTextHeight = 60, 30
	local mine = ns.SelfTextSample("-3", "damage", false, board)
	local game = ns.SelfTextGameSample("-26", "damage", board)
	local update = previewLayer._scripts.OnUpdate
	update(previewLayer, 5)
	update(previewLayer, 0.01)
	Check("the game's look: in the middle, not over you", math.abs(game.x) < 1, game.x)
	-- (The game's look at the board's middle spot, no lift: MIDDLE_Y, 50, here.)
	Check("the game's look: no Across, Height or lift", math.abs(game.y - 50 * 0.5) < 3, game.y)
	Check("ours: your spot, Across, Height and the lift", math.abs(mine.x - (-200 + 60 + 90 * -1) * 0.5) < 2
		and mine.y > (30 - 40) * 0.5 - 1, ("%s %s"):format(tostring(mine.x), tostring(mine.y)))
	board:Clear()
end
Fresh()

-- 15. From run 3: a staying crit in a lane of its own, so a hit climbs past it.
db.selfTextSticky, db.selfTextMerge, db.selfTextSide = true, false, "over"
local held = ns.SelfTextSample("-74", "damage", true)
local passing = ns.SelfTextSample("-20", "damage")
Frame(0.1)
Check("a staying crit sits out of the hits' way", math.abs(held.x - passing.x) >= 40,
	("%s vs %s"):format(tostring(held.x), tostring(passing.x)))
Fresh()

-- 16. The board sets only what changed (2026-12-03, fights): a run of
-- texts (popping and staying crits, plain hits, fading, retired, pooled again,
-- the Shoulder Cam's spot moving) frame by frame, old (ns.perfOld.selfTextBoard:
-- every call every frame) and new: every text's place, alpha and scale the same
-- after every frame, and fewer calls.
do
	local function Run(old)
		ns.perfOld = old and { selfTextBoard = true } or nil
		db.selfTextMotion, db.selfTextMerge, db.selfTextSide, db.selfTextSticky = "pop", false, "free", true
		ns.SelfTextScreenBoard.youX = nil -- (each run from the same spot: the last one's eased spot stays)
		local calls, frames = 0, {}
		local counted = {}
		local function Count(fs)
			if counted[fs] then return end
			counted[fs] = true
			for _, name in ipairs({ "ClearAllPoints", "SetPoint", "SetAlpha", "SetTextScale" }) do
				local real = fs[name]
				fs[name] = function(...) calls = calls + 1 return real(...) end
			end
		end
		local texts = {}
		for step = 1, 140 do
			if step == 1 or step == 30 or step == 60 or step == 95 then
				texts[#texts + 1] = ns.SelfTextSample("-" .. step, "damage", step % 2 == 1)
				texts[#texts + 1] = ns.SelfTextSample("+" .. step, "heal", false)
			end
			shift = step < 70 and 0 or 200 -- (the Shoulder Cam swapped sides mid-run)
			for _, fs in ipairs(made) do Count(fs) end
			Frame(0.02)
			local snap = {}
			for _, fs in ipairs(texts) do
				snap[#snap + 1] = ("%s %.3f %.3f %.3f %.3f"):format(tostring(fs.shown), fs.x or 0, fs.y or 0, fs.alpha or 0,
					fs.scale or 0)
			end
			frames[step] = table.concat(snap, "|")
		end
		ns.perfOld = nil
		shift = 0
		Fresh()
		return frames, calls
	end
	local oldFrames, oldCalls = Run(true)
	local newFrames, newCalls = Run(false)
	local same, first = 0, nil
	for step = 1, #oldFrames do
		if oldFrames[step] == newFrames[step] then same = same + 1 elseif not first then first = step end
	end
	Check("board: the same place, alpha and scale every frame, old and new", same == #oldFrames,
		("%d of %d frames, first apart %s"):format(same, #oldFrames, tostring(first)))
	Check("board: fewer calls (only what changed)", newCalls < oldCalls * 0.6, ("%d calls, old %d"):format(newCalls, oldCalls))
end

-- 17. Motion The game's (2026-12-09): the game's own climb, timing, crits and
-- stacking (Blizzard_CombatText, numbers logged by /cine debug gametextmove,
-- q8506: WorldFrame 1834.7 x 768, UIParent 1200 tall at UI scale 0.64), from
-- your Shoulder Cam spot. Through the copy path (Message: the game's kinds).
do
	Fresh()
	db.selfTextMerge, db.selfTextSide, db.selfTextMotion, db.selfTextLife = false, "over", "game", 4
	local wf, ui = _G.WorldFrame, _G.UIParent
	local wfH, wfW, uiH = wf.GetHeight, wf.GetWidth, ui.GetHeight
	wf.GetHeight, wf.GetWidth = function() return 768 end, function() return 1834.67 end
	ui.GetHeight = function() return 1200 end
	local mode = "1"
	local realGet = GetCVar
	GetCVar = function(name) -- luacheck: ignore 121
		if name == "floatingCombatTextFloatMode_v2" then return mode end
		return realGet(name)
	end
	local G = ns.SELF_TEXT_GAME_MOTION
	Frame(5)
	-- The pure steps first: a hit's climb, its fade, a crit's pop.
	local plain = { gx0 = 0, gy0 = 0, gclimb = 225, gdir = 1 }
	local _, y, alpha = ns.SelfTextGameAt(plain, 0.95)
	Check("game: half the climb at half its life", math.abs(y - 112.5) < 0.01, y)
	Check("game: whole till 1.3 s", alpha == 1, alpha)
	_, _, alpha = ns.SelfTextGameAt(plain, 1.6)
	Check("game: half faded at 1.6 s", math.abs(alpha - 0.5) < 0.01, alpha)
	local crit = { gx0 = 0, gy0 = 0, gclimb = 0, gdir = 1, gcrit = true }
	local _, _, _, scale = ns.SelfTextGameAt(crit, 0.05)
	Check("game: a crit pops to 60 (twice its 30)", math.abs(scale - 2) < 0.01, scale)
	_, _, _, scale = ns.SelfTextGameAt(crit, 0.3)
	Check("game: settled back by 0.2 s", scale == 1, scale)

	-- A hit, on the screen: 25 tall, its top 384 up from the bottom (-216
	-- from the middle) less its height, staggered up to 10.
	Message("DAMAGE", S("-26"), { 1, 0.1, 0.1 })
	local hit = Newest()
	Check("game: a hit is 25", hit.size == 25, hit.size)
	local startY = G.start - 600 - G.drop - 12.5 -- (its middle at birth)
	Check("game: starts where the game starts it", math.abs(hit.y - startY) < 8, ("%.1f, want about %.1f"):format(hit.y, startY))
	Check("game: a hit staggered at most 10", math.abs(hit.x) <= 10.01, hit.x)
	local y1 = hit.y
	Frame(0.94)
	Check("game: climbs 225 over 1.9 s", math.abs(hit.y - y1 - 225 * 0.94 / 1.9) < 4, hit.y - y1)
	-- The next one starts under it (16 + 10 under its top).
	Message("HEAL", S("+120"), { 0.1, 1, 0.1 })
	local heal = Newest()
	Check("game: the next one under the one up", heal.y < hit.y - 20, ("%.1f under %.1f"):format(heal.y, hit.y))
	Check("game: a heal isn't staggered", math.abs(heal.x) < 0.01, heal.x)
	Frame(1.0)
	Check("game: Time shown doesn't change it (gone by 1.9 s)", not hit.shown, hit.shown)

	-- A crit: 30, popping, staying where it starts.
	Frame(2)
	Message("DAMAGE_CRIT", S("-74"), { 1, 0.1, 0.1 })
	local big = Newest()
	Check("game: a crit is 30", big.size == 30, big.size)
	local y0 = big.y
	Frame(0.6)
	Check("game: a crit doesn't climb", math.abs(big.y - y0) < 0.01, big.y - y0)
	Check("game: a crit settled", big.scale == 1, big.scale)
	Check("game: a shield crit is a crit (HEAL_CRIT_ABSORB)", (function()
		Message("HEAL_CRIT_ABSORB", S("+90"), { 0.1, 1, 0.1 })
		return Newest().size == 30
	end)(), Newest().size)

	-- Many at once: past 130 under the start the next sits aside (80 x 1.79).
	Frame(2)
	local wide = 0
	for i = 1, 8 do
		Message("HEAL", S("+" .. i), { 0.1, 1, 0.1 })
		if math.abs(Newest().x) > 140 then wide = wide + 1 end
	end
	Check("game: too many, set aside like the game's", wide >= 1, wide .. " aside")

	-- The Shoulder Cam's spot: the game's motion, beside you.
	Frame(2)
	shift = -114
	Frame(1)
	Message("HEAL", S("+5"), { 0.1, 1, 0.1 })
	local beside = Newest()
	Frame(0.6) -- (the spot eases only while texts are up)
	Check("game: follows the Shoulder Cam", math.abs(beside.x + 114) < 3, beside.x)
	shift = 0
	Frame(2)

	-- Mode 2 falls; mode 3, the fountain, curves out.
	mode = "2"
	Message("HEAL", S("+6"), { 0.1, 1, 0.1 })
	local fall = Newest()
	local f0 = fall.y
	Frame(0.5)
	Check("game: Float mode 2 falls", fall.y < f0 - 30, fall.y - f0)
	Frame(2)
	mode = "3"
	Message("HEAL", S("+7"), { 0.1, 1, 0.1 })
	local fount = Newest()
	local x0, fy0 = fount.x, fount.y
	Frame(1)
	Check("game: the fountain curves out", math.abs(fount.x - x0) > 20 and fount.y > fy0 + 50,
		("x %.1f, y %.1f"):format(fount.x - x0, fount.y - fy0))

	GetCVar = realGet -- luacheck: ignore 121
	wf.GetHeight, wf.GetWidth, ui.GetHeight = wfH, wfW, uiH
	Frame(3)
	Fresh()
end

-- 18. The mirror (2026-12-09, the default): ours made from the game's own
-- new text (its startX, endY, xDir, crit, scroll; its place secret), with the
-- game's font calls, its start from a plain twin's bottom, moved by the
-- game's own OnUpdate. A stand-in of the game's AddMessage and OnUpdate (the
-- numbers of qf469: start 384, end 609, twin 53.3 tall).
do
	Fresh()
	for _, key in ipairs({ "selfTextMotion", "selfTextSide", "selfTextMerge" }) do db[key] = ns.DEFAULTS[key] end
	db.selfTextLife = 1.6
	local W = wow.Methods
	local oldPoint, oldBottom, oldHeight = W.SetPoint, W.GetBottom, W.GetStringHeight
	local TWIN = 53.3
	W.SetPoint = function(self, point, rel, rp, x, y, ...)
		if rel == _G.WorldFrame then rawset(self, "_wy", y) end
		if oldPoint then return oldPoint(self, point, rel, rp, x, y, ...) end
	end
	W.GetBottom = function(self)
		local y = rawget(self, "_wy")
		if y then return y - TWIN end
		return oldBottom(self)
	end
	W.GetStringHeight = function(self)
		if rawget(self, "_wy") then return TWIN end
		return oldHeight(self)
	end
	local C = { NumCombatTextLines = 20, MessageScrollSpeed = 1.9, MessageFadeOutTime = 1.3, MessageHeight = 25,
		CriticalHitMaxHeight = 60, CriticalHitMinHeight = 30, CriticalHitScaleTime = 0.05, CriticalHitShrinkTime = 0.2 }
	_G.CombatTextConstants = C
	local function Standard(frame, value)
		local t = value.scrollTime / C.MessageScrollSpeed
		return value.startX + (frame.textLocations.endX - frame.textLocations.startX) * t,
			value.startY + (value.endY - frame.textLocations.startY) * t
	end
	ct.scrollFunction = Standard
	ct.textLocations = { startX = 0, startY = 384, endX = 0, endY = 609 }
	ct.textSpacing, ct.textOffsetMax, ct.textOffsetAdjustment, ct.xDir = 10, 130, 80, 1
	ct.activeFontStrings = {}
	local staggerNext = 0
	function ct:MirrorGame(scroll, displayType, isStaggered)
		if #self.activeFontStrings >= C.NumCombatTextLines then return end
		local crit = displayType == "crit"
		self.xDir = -self.xDir
		local text = { scrollTime = 0, scrollFunction = crit and Standard or scroll, isCrit = crit and 1 or nil,
			endY = crit and self.textLocations.startY or self.textLocations.endY, xDir = self.xDir,
			startX = self.textLocations.startX + (isStaggered and staggerNext or 0), startY = S(384), yPos = S(384) }
		table.insert(self.activeFontStrings, text)
	end
	ct:SetScript("OnUpdate", function(self, elapsed)
		for index = #self.activeFontStrings, 1, -1 do
			local text = self.activeFontStrings[index]
			if text.scrollTime >= C.MessageScrollSpeed then
				table.remove(self.activeFontStrings, index)
			else
				text.scrollTime = text.scrollTime + elapsed
			end
		end
	end)
	ns.RefreshSelfTextStyle()
	Check("mirror: hooked on the game's OnUpdate", ns.SelfTextState().mirrorHooked == true)
	local board = ns.SelfTextMirrorBoard
	-- One frame: the game's OnUpdate (ours hooked after it), then our frames.
	local function Tick(seconds)
		for _ = 1, math.max(1, math.floor((seconds or 0.02) / 0.02 + 0.5)) do
			now = now + 0.02
			ct:GetScript("OnUpdate")(ct, 0.02)
			for _, frame in ipairs(ns.selfTextFrames) do
				local update = frame._scripts.OnUpdate
				if update and frame._shown then update(frame, 0.02) end
			end
		end
	end
	-- A message, drawn as the game's OnEvent draws it, no frame after.
	local function Draw(kind, words, color, display, staggered, extra)
		current = { words = words, color = color, draw = "COMBAT_TEXT_UPDATE", display = display, staggered = staggered }
		if extra then extra() end
		Send(false, "COMBAT_TEXT_UPDATE", kind)
		current = nil
		return Newest()
	end

	-- A hit: the same frame, the game's font calls, its place from the twin.
	staggerNext = -7
	local hit = Draw("DAMAGE", S("-22"), { 1, 0.1, 0.1 }, nil, 1)
	Check("mirror: drawn in the game's frame", #board.live == 1 and board.live[1] == hit, #board.live)
	Check("mirror: the game's font object, height 25", hit.fontObject == _G.CombatTextFont and hit.height == 25,
		("%s %s"):format(tostring(hit.fontObject), tostring(hit.height)))
	Check("mirror: its top pinned to WorldFrame's bottom", hit.point == "TOP" and hit.rel == _G.WorldFrame,
		tostring(hit.point))
	Check("mirror: the game's startX (its stagger)", hit.x == -7, hit.x)
	Check("mirror: the twin's bottom (384 less 53.3)", math.abs(hit.y - (384 - TWIN)) < 0.01, hit.y)
	Check("mirror: the game's color, secret words", hit.words ~= nil and hit.color[1] == 1 and hit.color[2] == 0.1)
	-- The next in the same frame: under it, as the game's.
	staggerNext = 3
	local second = Draw("DAMAGE", S("-23"), { 1, 0.1, 0.1 }, nil, 1)
	-- (Born together: the line's missing height added, the user 2026-12-16, two
	-- combo texts touched at the game's 16 + 10. Seconds apart: the game's own.)
	Check("mirror: the next, born together, under the one up (16 + 10 + the line less 16)",
		math.abs(second.y - (384 - TWIN - 26 - (TWIN - 16))) < 0.01, second.y)
	Tick(0.5)
	local apart = Draw("DAMAGE", S("-24"), { 1, 0.1, 0.1 }, nil, 1)
	local lowestUp = math.min(hit.yPos, second.yPos)
	Check("mirror: one born 0.5 s later under the lowest at the game's 16 + 10",
		math.abs(apart.y - (lowestUp - 26)) < 0.01, ("%s vs %s"):format(tostring(apart.y), tostring(lowestUp - 26)))
	Tick(0.46)
	Check("mirror: climbs as the game's scroll (225 over 1.9 s)", math.abs(hit.y - (384 - TWIN + 225 * 0.96 / 1.9)) < 0.01,
		hit.y)
	Check("mirror: whole till 1.3 s", hit.alpha == 1, hit.alpha)
	Tick(0.64)
	Check("mirror: fading as the game's (1.3 s to 1.9 s)", hit.alpha and math.abs(hit.alpha - 0.5) < 0.04, hit.alpha)
	Tick(0.4)
	Check("mirror: gone after 1.9 s", not hit.shown and not second.shown, #board.live)
	Tick(0.6) -- (the one born 0.5 s later, gone too)

	-- A crit: 30, popping to 60 and back, no climb (its endY the start).
	Tick(1)
	local crit = Draw("DAMAGE_CRIT", S("-74"), { 1, 0.1, 0.1 }, "crit")
	Check("mirror: a crit starts at 30", crit.height == 30, crit.height)
	local y0 = crit.y
	Tick(0.04)
	Check("mirror: pops toward 60 by 0.05 s", crit.height >= 45, crit.height)
	Tick(0.3)
	Check("mirror: back by 0.2 s", crit.height <= 31, crit.height)
	local sets = crit.heights
	Tick(0.2)
	Check("mirror: then left as it is", crit.heights == sets, ("%s -> %s"):format(tostring(sets), tostring(crit.heights)))
	Check("mirror: a crit doesn't climb", math.abs(crit.y - y0) < 0.01, crit.y - y0)
	Tick(2)

	-- The Shoulder Cam: the only thing added.
	shift = -114
	Tick(1)
	Draw("HEAL", S("+46"), { 0.1, 1, 0.1 })
	local healed = Newest()
	Tick(0.6)
	Check("mirror: moved by the Shoulder Cam, nothing else", math.abs(healed.x - (-114)) < 3, healed.x)
	shift = 0
	Tick(3)

	-- A power gain waits a frame (combo points), then starts as far along.
	Draw("ENERGIZE", S("+20 Mana"), { 0.3, 0.5, 1 })
	Check("mirror: a power gain not drawn at once", #board.live == 0, #board.live)
	Tick(0.02)
	Check("mirror: drawn the next frame", #board.live == 1, #board.live)
	local energized = board.live[1]
	Check("mirror: as far along as the game's", energized and energized.scrollTime and energized.scrollTime >= 0.02,
		energized and energized.scrollTime)
	Tick(3)

	-- The game's 20 up: it drops the new one, so does ours.
	for i = 1, 20 do Draw("HEAL", S("+" .. i), { 0.1, 1, 0.1 }) end
	local up = #board.live
	local dropped = ns.SelfTextStats.dropped
	Draw("HEAL", S("+21"), { 0.1, 1, 0.1 })
	Check("mirror: 20 up, the game drops the new one, so do we", #board.live == up and ns.SelfTextStats.dropped == dropped + 1,
		("%d -> %d up"):format(up, #board.live))
	Tick(3)

	-- A look of ours: its own font at its size, crits popped by scale.
	db.selfTextSize = 2
	local big = Draw("DAMAGE_CRIT", S("-90"), { 1, 0.1, 0.1 }, "crit")
	Check("mirror: Size 2 uses our font at 60", big.fontObject == nil and big.size == 60, big.size)
	Tick(0.04)
	Check("mirror: and pops by scale", big.scale and big.scale > 1.4, big.scale)
	db.selfTextSize = 1
	Tick(3)

	-- The Follow HUD's row (2026-12-13): the page off, the game's text slid with
	-- the frames, in the game's look whatever the page has saved; the game's
	-- setting and a frame hidden by someone else left as they are.
	do
		local realSpot = ns.ShoulderTextSpot
		local spotX, spotY = -100, 30
		-- (CineMode on: the Shoulder Cam's off outside it, unless you allow it there.)
		local realSetting = ns.Setting
		ns.Setting = function(key) if key == "shoulderCam" then return db.shoulderCam end return realSetting(key) end
		ns.ShoulderTextSpot = function() return spotX, spotY end
		Check("row: ticked to start with, Frames follow you too", ns.DEFAULTS.shoulderCamFollowSelfText == true
			and ns.DEFAULTS.shoulderCamFrames == true)
		db.selfTextStyle = false
		db.selfTextSize, db.selfTextAcross, db.selfTextHeight, db.selfText_healShow = 2, 77, 55, false
		db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFollowSelfText = true, true, false
		ns.ShoulderUpdateFollow()
		ns.RefreshSelfTextStyle()
		Check("row: unticked, the page off: the game's as it is", ns.SelfTextState().by == "game" and ct._alpha == 1)
		db.shoulderCamFollowSelfText = true
		ns.ShoulderUpdateFollow() -- (what its tick runs)
		local now2 = ns.SelfTextState()
		Check("row: ticked, the page off: ours at once", now2.row and now2.by == "ours" and ct._alpha == 0)
		Check("row: the game's setting not held", not ns.SELF_TEXT_GAME_ON.active)
		Check("row: not counted as the page's draw", ns.SelfTextBy() == "game" and not ns.SelfTextPageDraws())
		Draw("HEAL", S("+60"), { 0.1, 1, 0.1 })
		local slid = Newest()
		Check("row: drawn in the game's look, a kind the page hides too", slid.words ~= nil and #board.live == 1
			and slid.fontObject == _G.CombatTextFont and slid.height == 25, slid.height)
		Check("row: at the Follow HUD's spot at once", math.abs(slid.x - (-100)) < 0.01
			and math.abs(slid.y - (384 - TWIN + 30)) < 0.01, ("%s %s"):format(slid.x, slid.y))
		spotX, spotY = 140, -20
		Tick(0.96)
		-- (Placed in the game's OnUpdate, the spot read in ours after it: a frame behind at most.)
		Check("row: follows as the camera swaps, climbing on", math.abs(slid.x - 140) < 0.01
			and math.abs(slid.y - (384 - TWIN - 20 + 225 * 0.96 / 1.9)) < 0.01, ("%s %s"):format(slid.x, slid.y))
		Check("row: the page's own settings read as saved", ns.SelfTextPart("heal", "Show") == false)
		Tick(3)
		-- Two combo texts born together, the row's defaults (Over you), the user
		-- 2026-12-16: the 1st and the 2nd both over you, one lane (2026-12-17); one a second after
		-- over you too; a lone one over you too.
		db.selfTextMerge, db.selfTextSide = false, "over"
		-- (A real screen's scale: the stub WorldFrame here is ~20 tall, its 130 reach
		-- 3 units and a 2nd text was set aside, not under the 1st.)
		local wf = _G.WorldFrame
		local wfH, wfW = wf.GetHeight, wf.GetWidth
		wf.GetHeight, wf.GetWidth = function() return 768 end, function() return 1024 end
		local c1 = ns.SelfTextSample("<1 Combo Point>", "combo")
		local c2 = ns.SelfTextSample("<2 Combo Points>", "combo")
		wf.GetHeight, wf.GetWidth = wfH, wfW
		Tick(0.04)
		-- (The user 2026-12-17: one lane, not two; apart by a line, 16 + 10 + the line less 16.)
		Check("row: two combo texts born together, one lane over you, a line apart",
			c1 and c2 and c1.side == 0 and c2.side == 0 and c1.gy and c2.gy and c1.gy - c2.gy >= 35 - 0.01,
			("%s, %s, gy %s, %s, gy0 %s, %s, motion %s, %s"):format(tostring(c1 and c1.side), tostring(c2 and c2.side),
				tostring(c1 and c1.gy), tostring(c2 and c2.gy), tostring(c1 and c1.gy0), tostring(c2 and c2.gy0),
				tostring(c1 and c1.motion), tostring(c2 and c2.motion)))
		Tick(1)
		local c3 = ns.SelfTextSample("<3 Combo Points>", "combo")
		Tick(0.04)
		Check("row: a combo text a second after, over you again", c3 and c3.side == 0, tostring(c3 and c3.side))
		Tick(3)
		local heal1 = ns.SelfTextSample("-5", "damage")
		local heal2 = ns.SelfTextSample("-6", "damage")
		Tick(0.04)
		Check("row: other kinds born together stay over you", heal1 and heal2 and heal1.side == 0
			and heal2.side == 0, ("%s, %s"):format(tostring(heal1 and heal1.side), tostring(heal2 and heal2.side)))
		Tick(3)
		db.selfTextStyle = true
		ns.RefreshSelfTextStyle()
		Check("row: the page on takes over", not ns.SelfTextState().row and ns.SelfTextState().by == "ours"
			and ns.SelfTextPageDraws())
		db.selfTextStyle = false
		ns.RefreshSelfTextStyle()
		Check("row: the page off again, the row's", ns.SelfTextState().row == true)
		for _, key in ipairs({ "shoulderCamFollowSelfText", "shoulderCamFrames", "shoulderCam" }) do
			db[key] = false
			ns.ShoulderUpdateFollow()
			Check("row: " .. key .. " off: the game's back", ns.SelfTextState().by == "game" and ct._alpha == 1)
			db[key] = true
			ns.ShoulderUpdateFollow()
		end
		local refreshes, real = 0, ns.RefreshSelfTextStyle
		ns.RefreshSelfTextStyle = function(...) refreshes = refreshes + 1 return real(...) end
		for _ = 1, 5 do ns.ShoulderUpdateFollow() end
		Check("row: nothing changed, no refresh", refreshes == 0, refreshes)
		ns.RefreshSelfTextStyle = real
		db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFollowSelfText = false, false, false
		db.selfTextStyle, db.selfTextSize, db.selfTextAcross, db.selfTextHeight, db.selfText_healShow = true, 1, 0, 0, true
		ns.ShoulderUpdateFollow()
		ns.RefreshSelfTextStyle()
		ns.ShoulderTextSpot, ns.Setting = realSpot, realSetting
		Tick(3)
	end

	-- A kind's own motion: the screen's board, the look's motion.
	db.selfText_healMotion = "up"
	Draw("HEAL", S("+50"), { 0.1, 1, 0.1 })
	Check("mirror: a kind on Up isn't mirrored", #board.live == 0 and #ns.SelfTextScreenBoard.live >= 1, #board.live)
	db.selfText_healMotion = "general"
	Tick(3)

	-- No new text to read (a client without the game's list): worked out, as before.
	ct.activeFontStrings, ct.MirrorGame = nil, nil
	ct:SetScript("OnUpdate", function() end)
	Draw("HEAL", S("+51"), { 0.1, 1, 0.1 })
	Check("mirror: none to read, the worked-out motion draws it", #board.live == 0 and #ns.SelfTextScreenBoard.live >= 1)
	Tick(3)

	ct.MirrorGame, ct.activeFontStrings = nil, nil
	W.SetPoint, W.GetBottom, W.GetStringHeight = oldPoint, oldBottom, oldHeight
	Fresh()
end

-- 12. The page builds, its controls refresh.
do
	local kit, controls = ns.lowHealthKit, {}
	local page = setmetatable({
		AddControl = function(control) controls[#controls + 1] = control end,
		RegisterSubpage = function(_, id) controls.id = id end,
		Refresh = function() for _, control in ipairs(controls) do if control.Refresh then pcall(control.Refresh, control) end end end,
	}, { __index = kit })
	local ok, err = pcall(ns.CreateSelfTextStylePanel, page)
	Check("page builds", ok, err)
	Check("registered as Self Text Style", controls.id == "Self Text Style", controls.id)
end

for _, warning in ipairs(wow.warnings) do
	if warning:find("SelfText", 1, true) then Check("load: " .. warning, false) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
