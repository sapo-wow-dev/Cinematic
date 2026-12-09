-- Text on You's mirror: a text reused after its crit pop was cut (fix card
-- Tools/audits/2026-12-09-self-text-mirror-scale.md): the mirror's board had a
-- crit up (prior: at Size 1, the game's font calls, or Size 2, ours popped by
-- scale), cut mid-pop by At most 1 as the next message comes; every state of
-- that next one (the audit kit's matrix, Tools/offline/matrix.lua). Stand-in
-- and cell: selftextmirrormatrix.lua's, copied (each file whole: audit.py runs
-- one test file on the old code).
--   python -I Tools/offline/run.py Tools/offline/selftextmirrorscalematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/selftextmirrorscalematrix.lua forever --base <ref>
-- A stand-in of the game's CombatText as Blizzard_CombatText does it (its
-- AddMessage puts a new text last in activeFontStrings; its OnUpdate moves
-- them), the numbers of qf469 (start 384, end 609, a twin 53.3 tall).
-- Dimensions:
--   read: what the game's new text gives: "read" (all plain), "secret" (its
--     spacing secret: no start worked out), "nofont" (no CombatTextFont: no
--     twin), "none" (no list to read: a client without it), "dropped" (it drew
--     none: its 20 up)
--   motion: the look's motion, "game" (mirrored) or "up"
--   size: Size 1 (the game's own font calls) or 2 (our font, crits popped by scale)
--   msg: a hit or a crit
--   prior: what the mirror's board had up, cut by At most 1 as this one comes:
--     none, a crit at Size 1 mid-pop, a crit at Size 2 mid-pop
-- Each cell: where the new message is drawn (mirror, screen, nothing), its
-- scale half a second on (a crit's pop over), and the unread and dropped
-- counts it added.
-- What's right: the game's own text is hidden (alpha 0) whenever ours draw,
-- so a message is drawn by ours unless the game itself drew none and ours
-- mirrors it (dropped, motion The game's); one it can't mirror is drawn with
-- the worked-out motion on the screen's board; nothing left at a popped size.

local client = arg and arg[1] or "forever"
local now = 100
local ct
local SECRET = {}
local function S(v) local t = { v = v } SECRET[t] = true return t end
local FONT = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 25, "" end }
local TWIN = 53.3
local C = { NumCombatTextLines = 20, MessageScrollSpeed = 1.9, MessageFadeOutTime = 1.3, MessageHeight = 25,
	CriticalHitMaxHeight = 60, CriticalHitMinHeight = 30, CriticalHitScaleTime = 0.05, CriticalHitShrinkTime = 0.2 }
local readMode = "read"
local function Standard(frame, value)
	local t = value.scrollTime / C.MessageScrollSpeed
	return value.startX + (frame.textLocations.endX - frame.textLocations.startX) * t,
		value.startY + (value.endY - frame.textLocations.startY) * t
end
local function Install(wow)
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	issecretvalue = function(v) return SECRET[v] == true end
	hooksecurefunc = function(obj, name, fn)
		if type(obj) == "string" then obj, name, fn = _G, obj, name end
		local old = obj[name]
		obj[name] = function(...)
			local a, b, c, d = old(...)
			fn(...)
			return a, b, c, d
		end
	end
	_G.CombatTextFont = FONT
	_G.CombatTextConstants = C
	local W = wow.Methods
	local oldPoint = W.SetPoint
	-- (The twin's place: its top where it was put, 53.3 tall.)
	W.SetPoint = function(self, point, rel, rp, x, y, ...)
		if rel == _G.WorldFrame then rawset(self, "_wy", y) end
		if oldPoint then return oldPoint(self, point, rel, rp, x, y, ...) end
	end
	W.GetBottom = function(self)
		local y = rawget(self, "_wy")
		return y and y - TWIN or nil
	end
	W.GetStringHeight = function(self) return rawget(self, "_wy") and TWIN or 0 end
	ct = wow.CreateFrame("Frame", "CombatText", UIParent)
	ct._alpha = 1
	rawset(ct, "SetAlpha", function(self, a) self._alpha = a end)
	rawset(ct, "GetAlpha", function(self) return self._alpha end)
	ct.textLocations = { startX = 0, startY = 384, endX = 0, endY = 609 }
	ct.textSpacing, ct.textOffsetMax, ct.xDir = 10, 130, 1
	ct.activeFontStrings = {}
	-- (CombatTextMixin:AddMessage: its new text last in its list, or none.)
	rawset(ct, "AddMessage", function(self, _, scroll, _, _, _, displayType)
		if readMode == "dropped" or type(self.activeFontStrings) ~= "table" then return end
		if #self.activeFontStrings >= C.NumCombatTextLines then return end
		local crit = displayType == "crit"
		self.xDir = -self.xDir
		table.insert(self.activeFontStrings, { scrollTime = 0, scrollFunction = crit and Standard or scroll,
			isCrit = crit and 1 or nil, endY = crit and self.textLocations.startY or self.textLocations.endY,
			xDir = self.xDir, startX = 0, startY = S(384), yPos = S(384) })
	end)
	ct:SetScript("OnEvent", function(self, event, kind)
		if event == "COMBAT_TEXT_UPDATE" then
			self:AddMessage(kind, Standard, 1, 0.1, 0.1, kind:find("_CRIT$") and "crit" or nil)
		end
	end)
	ct:SetScript("OnUpdate", function(self, elapsed)
		local list = self.activeFontStrings
		if type(list) ~= "table" then return end
		for index = #list, 1, -1 do
			local text = list[index]
			if text.scrollTime >= C.MessageScrollSpeed then
				table.remove(list, index)
			else
				text.scrollTime = text.scrollTime + elapsed
			end
		end
	end)
	ct:RegisterEvent("COMBAT_TEXT_UPDATE")
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, nil, Install)
local db = ns.db

-- Ours, recorded: font, height, scale, words.
local lastSet
local function Recorded()
	local fs = {}
	fs.SetFont = function(self, file, size, flags) self.file, self.size, self.flags, self.fontObject = file, size, flags, nil end
	fs.SetFontObject = function(self, object) self.file, self.size, self.fontObject = "object", nil, object end
	fs.SetTextHeight = function(self, h) self.height = h end
	fs.SetTextColor = function(self, r, g, b) self.color = { r, g, b } end
	fs.SetText = function(self, words)
		if not self.file then error("FontString:SetText(): Font not set") end
		self.words = words
		lastSet = self
	end
	fs.SetFormattedText = fs.SetText
	fs.SetShadowColor = function() end
	fs.SetShadowOffset = function() end
	fs.ClearAllPoints = function() end
	fs.SetPoint = function(self, point, rel, _, x, y) self.point, self.rel, self.x, self.y = point, rel, x, y end
	fs.SetAlpha = function(self, a) self.alpha = a end
	fs.SetTextScale = function(self, s) self.scale = s end
	fs.Show = function(self) self.shown = true end
	fs.Hide = function(self) self.shown = false end
	return fs
end
_G.CinematicSelfText.CreateFontString = Recorded
_G.CinematicSelfTextMirror.CreateFontString = Recorded
for _, frame in ipairs(ns.selfTextFrames) do frame._isEngine = true end
-- (No CombatTextFont: the stand-in's _G gives a stub for any CamelCase name.)
local gmeta = getmetatable(_G)
local gIndex = gmeta.__index
gmeta.__index = function(t, key)
	if key == "CombatTextFont" then return nil end
	return gIndex(t, key)
end
db.styleGeneral, db.selfTextStyle, db.selfTextBy = true, true, "ours"
ns.RefreshSelfTextStyle()

-- One frame: the game's OnUpdate (ours hooked after it), then our frames.
local function Tick(seconds)
	for _ = 1, math.max(1, math.floor(seconds / 0.02 + 0.5)) do
		now = now + 0.02
		ct:GetScript("OnUpdate")(ct, 0.02)
		for _, frame in ipairs(ns.selfTextFrames) do
			local update = frame._scripts.OnUpdate
			if update and frame._shown then update(frame, 0.02) end
		end
	end
end
-- A message as the game's OnEvent draws it (ours hooked after it).
local function Draw(kind)
	ct:GetScript("OnEvent")(ct, "COMBAT_TEXT_UPDATE", kind)
end
local function On(board, text)
	for _, other in ipairs(board.live) do if other == text then return true end end
	return false
end
local function Reset()
	readMode = "read"
	_G.CombatTextFont = FONT
	ct.textSpacing = 10
	if type(ct.activeFontStrings) ~= "table" then ct.activeFontStrings = {} end
	db.selfTextMotion, db.selfTextSize, db.selfTextMost = "game", 1, 1
end

-- The pins both matrices share: what's right with nothing cut mid-pop.
local PINS = {
	-- Mirrored: the game's own text read, motion The game's.
	{ "read=read motion=game", "mirror scale=1.00 unread=+0 dropped=+0" },
	-- The look's own motion, or nothing to read: the screen's board.
	{ "motion=up", "screen scale=1.00 unread=+0 dropped=+0" },
	{ "read=none", "screen scale=1.00 unread=+0 dropped=+0" },
	-- Read but no start worked out: drawn with the worked-out motion, counted.
	{ "read=secret motion=game", "screen scale=1.00 unread=+1 dropped=+0" },
	{ "read=nofont motion=game", "screen scale=1.00 unread=+1 dropped=+0" },
	-- The game drew none (its 20 up): mirrored, so none of ours either.
	{ "read=dropped motion=game", "nothing unread=+0 dropped=+1" },
}

local function Run(name, dims, pins)
	local Matrix = dofile("Tools/offline/matrix.lua")
	local all = {}
	for _, pin in ipairs(PINS) do all[#all + 1] = pin end
	for _, pin in ipairs(pins or {}) do all[#all + 1] = pin end
	return Matrix.Run({
	name = name,
	fixed = { client = client },
	dims = dims,
	cell = function(c)
		Reset()
		ns.RefreshSelfTextStyle()
		if c.prior and c.prior ~= "none" then
			db.selfTextSize = c.prior == "lookcrit" and 2 or 1
			Draw("DAMAGE_CRIT")
			Tick(0.04) -- (mid-pop)
		end
		db.selfTextSize = tonumber(c.size)
		db.selfTextMotion = c.motion
		if c.read == "secret" then ct.textSpacing = S(10) end
		if c.read == "nofont" then _G.CombatTextFont = nil end
		if c.read == "none" then ct.activeFontStrings = nil end
		readMode = c.read
		-- (Dropped: the game's 20 up, the newest still the one ours read last.)
		local list = ct.activeFontStrings
		if c.read == "dropped" and #list > 0 then
			while #list < C.NumCombatTextLines do table.insert(list, 1, { scrollTime = 0 }) end
		end
		local stats = ns.SelfTextStats
		local unread, dropped = stats.mirrorUnread or 0, stats.dropped
		lastSet = nil
		Draw(c.msg == "crit" and "DAMAGE_CRIT" or "DAMAGE")
		local text = lastSet
		local where = text and (On(ns.SelfTextMirrorBoard, text) and "mirror"
			or On(ns.SelfTextScreenBoard, text) and "screen") or "nothing"
		Tick(0.5)
		local out = where
		if where ~= "nothing" then out = out .. (" scale=%.2f"):format(text.scale or 1) end
		out = out .. (" unread=+%d dropped=+%d"):format((stats.mirrorUnread or 0) - unread, stats.dropped - dropped)
		-- (All gone before the next cell.)
		Reset()
		Tick(4)
		return out
	end,
	pins = all,
	})
end

Run("selftext-mirror-scale", {
	{ "read", { "read", "secret", "nofont", "none", "dropped" } },
	{ "motion", { "game", "up" } },
	{ "size", { "1", "2" } },
	{ "msg", { "hit", "crit" } },
	{ "prior", { "exactcrit", "lookcrit" } },
}, {})
