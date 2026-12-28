-- Plate Layout (Plates/PlateLayout.lua) on a stand-in with real anchor
-- geometry (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platelayout.lua < /dev/null
-- A small frame model (points, sizes, scales, rects; GetPoint refused on
-- "live" plates as the game refuses it) and a plate laid out the way
-- Forever's Blizzard_NamePlates lays one out (UpdateAnchors,
-- UpdateControlAnchors, the XML anchors). Checks, by where things end up:
-- nothing touched with no layout; a nudge moves only that part (and what
-- hangs on it); applying again or the game laying the plate out again never
-- doubles it; a part reset or the switch off puts back the game's exact
-- places; a plate laid out before we watched is seeded from the copy's
-- recipe; hanging on another part, the loop refused; sizing; Balanced
-- centering what's shown; parts counted while shown. PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 213 431 432
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.01 end

-- The frame model ------------------------------------------------------------
local Frame = {}
Frame.__index = Frame
local H = { LEFT = "L", RIGHT = "R", CENTER = "C", TOP = "C", BOTTOM = "C", TOPLEFT = "L", TOPRIGHT = "R",
	BOTTOMLEFT = "L", BOTTOMRIGHT = "R" }
local V = { LEFT = "C", RIGHT = "C", CENTER = "C", TOP = "T", BOTTOM = "B", TOPLEFT = "T", TOPRIGHT = "T",
	BOTTOMLEFT = "B", BOTTOMRIGHT = "B" }
local function New(parent)
	local f = setmetatable({ points = {}, w = 0, h = 0, scale = 1, shown = true, parent = parent, scripts = {},
		kids = {} }, Frame)
	if parent then parent.kids[#parent.kids + 1] = f end
	return f
end
function Frame:GetChildren() return unpack(self.kids) end
function Frame:GetParent() return self.parent end
function Frame:SetParent(p) self.parent = p end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:SetWidth(w) self.w = w end
function Frame:SetHeight(h) self.h = h end
function Frame:SetScale(s) self.scale = s end
function Frame:GetScale() return self.scale end
function Frame:GetEffectiveScale() return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1) end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:SetShown(on) self.shown = on and true or false end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:SetAlpha() end
function Frame:ClearAllPoints() self.points = {} end
function Frame:SetPoint(point, a, b, c, d)
	local rel, rp, x, y
	if type(a) == "number" then rel, rp, x, y = self.parent, point, a, b
	elseif a == nil and b == nil then rel, rp, x, y = self.parent, point, 0, 0
	else rel, rp, x, y = a or self.parent, b or point, c or 0, d or 0 end
	for i, each in ipairs(self.points) do
		if each[1] == point then table.remove(self.points, i) break end
	end
	self.points[#self.points + 1] = { point, rel, rp, x, y }
end
function Frame:SetAllPoints(rel)
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", rel, "TOPLEFT", 0, 0)
	self:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0)
end
function Frame:GetNumPoints()
	if self.restricted then error("Can't measure restricted regions") end
	return #self.points
end
function Frame:GetPoint(i)
	if self.restricted then error("Can't measure restricted regions") end
	local p = self.points[i or 1]
	if not p then return nil end
	return p[1], p[2], p[3], p[4], p[5]
end
-- The rect on the screen (screen units): left, right, bottom, top.
function Frame:Rect(depth)
	depth = (depth or 0) + 1
	if depth > 40 then error("anchor loop") end
	if self.root then return self.root[1], self.root[2], self.root[3], self.root[4] end
	if #self.points == 0 then return nil end
	local eff = self:GetEffectiveScale()
	local left, right, cx, bottom, top, cy
	for _, p in ipairs(self.points) do
		local l, r, b, t = p[2]:Rect(depth)
		if not l then return nil end
		local hx, vy = H[p[3]], V[p[3]]
		local ax = (hx == "L" and l or hx == "R" and r or (l + r) / 2) + p[4] * eff
		local ay = (vy == "B" and b or vy == "T" and t or (b + t) / 2) + p[5] * eff
		local mh, mv = H[p[1]], V[p[1]]
		if mh == "L" then left = ax elseif mh == "R" then right = ax else cx = ax end
		if mv == "B" then bottom = ay elseif mv == "T" then top = ay else cy = ay end
	end
	local W, Hh = self.w * eff, self.h * eff
	if left and not right then right = left + W elseif right and not left then left = right - W
	elseif not left then left, right = cx - W / 2, cx + W / 2 end
	if bottom and not top then top = bottom + Hh elseif top and not bottom then bottom = top - Hh
	elseif not bottom then bottom, top = cy - Hh / 2, cy + Hh / 2 end
	return left, right, bottom, top
end
function Frame:GetLeft() local l = self:Rect() return l and l / self:GetEffectiveScale() end
function Frame:GetRight() local _, r = self:Rect() return r and r / self:GetEffectiveScale() end
function Frame:GetBottom() local _, _, b = self:Rect() return b and b / self:GetEffectiveScale() end
function Frame:GetTop() local _, _, _, t = self:Rect() return t and t / self:GetEffectiveScale() end
function Frame:GetCenter()
	local l, r, b, t = self:Rect()
	if not l then return nil end
	local e = self:GetEffectiveScale()
	return (l + r) / 2 / e, (b + t) / 2 / e
end
function Frame:HookScript(name, fn) self.scripts[name] = fn end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:RegisterEvent() end
function Frame:CreateTexture() return New(self) end
function Frame:CreateFontString() return New(self) end

local UIParent = New(nil)
UIParent.root = { 0, 1000, 0, 800 }
UIParent.GetNumPoints = function() return 0 end

-- The game's plate on the model, laid out as Forever's code does ---------------
local function Field(root, path)
	local value = root
	for name in path:gmatch("[^.]+") do value = value and value[name] end
	return value
end
local classicNames = false -- (the game's Classic style: a name hung by one middle point)
local function BuildUnitFrame(plate, live)
	local uf = New(plate)
	uf:SetAllPoints(plate)
	uf.HealthBarsContainer = New(uf)
	uf.HealthBarsContainer.healthBar = New(uf.HealthBarsContainer)
	local bar = uf.HealthBarsContainer.healthBar
	bar.Text = New(bar)
	uf.name = New(uf)
	uf.name:SetSize(120, 14)
	uf.CastBarsContainer = New(uf)
	uf.CastBarsContainer.castBar = New(uf.CastBarsContainer)
	local cast = uf.CastBarsContainer.castBar
	cast.Icon, cast.Text, cast.BorderShield = New(cast), New(cast), New(cast)
	cast.Icon:SetSize(12, 12)
	cast.Text:SetSize(60, 10)
	cast.BorderShield:SetSize(10, 12)
	uf.RaidTargetFrame = New(uf)
	uf.RaidTargetFrame:SetSize(22, 22)
	uf.ClassificationFrame = New(uf)
	uf.ClassificationFrame:SetSize(20, 20)
	uf.ClassificationFrame:SetPoint("RIGHT", uf.RaidTargetFrame, "LEFT") -- (XML)
	uf.AurasFrame = New(uf)
	uf.AurasFrame:SetAllPoints(uf)
	local auras = uf.AurasFrame
	auras.DebuffListFrame, auras.BuffListFrame, auras.CrowdControlListFrame = New(auras), New(auras), New(auras)
	auras.DebuffListFrame:SetSize(100, 20)
	auras.DebuffListFrame:SetPoint("LEFT", uf.HealthBarsContainer, "LEFT") -- (XML)
	auras.BuffListFrame:SetSize(40, 20)
	auras.BuffListFrame:SetPoint("RIGHT", uf.ClassificationFrame, "LEFT", -5, 0) -- (XML)
	auras.CrowdControlListFrame:SetSize(20, 20)
	uf.PlayerLevelDiffFrame = New(uf)
	uf.PlayerLevelDiffFrame:SetWidth(20)
	uf.PlayerLevelDiffFrame:SetPoint("TOPLEFT", bar, "TOPRIGHT", 5, 3) -- (XML)
	uf.PlayerLevelDiffFrame:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", 5, -2)
	uf.SoftTargetFrame = New(uf)
	uf.SoftTargetFrame:SetSize(24, 24)
	uf.SoftTargetFrame:SetPoint("BOTTOM", uf, "TOP", 0, -8) -- (XML)
	function uf:UpdateControlAnchors()
		local list = self.AurasFrame.CrowdControlListFrame
		list:ClearAllPoints()
		if self.PlayerLevelDiffFrame:IsShown() then
			list:SetPoint("LEFT", self.PlayerLevelDiffFrame, "RIGHT", 5, 0)
		else
			list:SetPoint("LEFT", self.HealthBarsContainer, "RIGHT", 5, 0)
		end
	end
	function uf:UpdateAnchors()
		local c = self.CastBarsContainer
		c:ClearAllPoints()
		c:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 12, 0)
		c:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -12, 0)
		c:SetHeight(20)
		local castBar = c.castBar
		castBar:ApplyStyleAndAnchoring()
		local hbc = self.HealthBarsContainer
		hbc:ClearAllPoints()
		hbc:SetPoint("BOTTOMLEFT", c, "TOPLEFT", 0, 4)
		hbc:SetPoint("BOTTOMRIGHT", c, "TOPRIGHT", 0, 4)
		hbc:SetHeight(15)
		self.name:ClearAllPoints()
		hbc.healthBar:ClearAllPoints()
		hbc.healthBar:SetPoint("TOPLEFT", hbc, "TOPLEFT", 0, 0)
		hbc.healthBar:SetPoint("BOTTOMRIGHT", hbc, "BOTTOMRIGHT", 0, 0)
		if classicNames then
			self.name:SetPoint("BOTTOM", hbc, "TOP", 0, 2)
		else
			self.name:SetPoint("BOTTOMLEFT", hbc, "TOPLEFT", 0, 2)
			self.name:SetPoint("RIGHT", hbc, "RIGHT", 0, 0)
		end
		self.RaidTargetFrame:ClearAllPoints()
		self.RaidTargetFrame:SetPoint("RIGHT", hbc, "LEFT", 0, 0)
		self.AurasFrame.DebuffListFrame:SetPoint("BOTTOM", self.name, "TOP", 0, 4)
		self:UpdateControlAnchors()
	end
	function cast:ApplyStyleAndAnchoring()
		self:ClearAllPoints()
		self.Icon:ClearAllPoints()
		self.Text:ClearAllPoints()
		self.BorderShield:ClearAllPoints()
		self.Icon:SetPoint("BOTTOMLEFT", self:GetParent(), "BOTTOMLEFT", 0, 0)
		self:SetPoint("BOTTOM", self.Icon, "TOP", 0, 0)
		self:SetPoint("LEFT", self:GetParent(), "BOTTOMLEFT", 0, 0)
		self:SetPoint("RIGHT", self:GetParent(), "BOTTOMRIGHT", 0, 0)
		self:SetHeight(7.5)
		self.Text:SetPoint("LEFT", self.Icon, "RIGHT", 2, 0)
		self.BorderShield:SetPoint("RIGHT", self.Icon, "RIGHT", 0, 0)
	end
	uf:UpdateAnchors()
	if live then
		-- (A live plate: its places can't be read.)
		local function Lock(f)
			if type(f) ~= "table" or getmetatable(f) ~= Frame or f.restricted then return end
			f.restricted = true
			for _, v in pairs(f) do if type(v) == "table" and getmetatable(v) == Frame and v.parent == f then Lock(v) end end
		end
		Lock(uf)
		uf.CastBarsContainer.castBar.restricted = true
	end
	return uf
end

local plateCount = 0
local function MakePlate(live, x)
	local plate = New(UIParent)
	plate:SetSize(237.5, 85)
	plateCount = plateCount + 1
	plate:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x or 500, 400)
	plate.UnitFrame = BuildUnitFrame(plate, live)
	plate.UnitFrame.unit = "nameplate" .. plateCount
	return plate
end

-- The addon's world, enough for PlateLayout.lua --------------------------------
local hooks = 0
hooksecurefunc = function(obj, name, fn)
	local orig = obj[name]
	hooks = hooks + 1
	obj[name] = function(...)
		local a, b, c, d, e, f = orig(...)
		fn(...)
		return a, b, c, d, e, f
	end
end
local madeFrames = {}
CreateFrame = function(_, _, parent)
	local f = New(parent or UIParent)
	madeFrames[#madeFrames + 1] = f
	return f
end
local clock = 100
GetTime = function() return clock end
C_Timer = { NewTicker = function() return {} end, After = function(_, fn) fn() end }
issecretvalue = function() return false end
_G.UIParent = UIParent
local live = {}
C_NamePlate = {
	GetNamePlates = function() return live end,
	GetNamePlateForUnit = function(unit) for _, p in ipairs(live) do if p.UnitFrame.unit == unit then return p end end end,
}
local ns = { db = { plateLayout = true }, isRetail = false, L = setmetatable({}, { __index = function(_, k) return k end }) }
function ns.Module(_, fn) fn() end
function ns.StyleOn(key)
	if ns.db.styleGeneral == false then return false end -- (Style's own switch, over every page)
	if key == nil then return true end
	return ns.db[key] and true or false
end
-- (Core.lua's kept answers, asked live here: Tools/offline/keptanswers.lua proves the keeping.)
function ns.StyleOnKept(key) return ns.StyleOn(key) end
function ns.FrameKeptDrop() end
function ns.Reachable() return true end
function ns.Guard(fn, ...) fn(...) end
function ns.SetOnUpdate(frame, fn) frame:SetScript("OnUpdate", fn) end
-- (Diagnostics.lua's feature loops: on while wanted() says so, as the game's.)
local loops = {}
function ns.FeatureLoop(frame, fn, wanted)
	loops[frame] = { fn = fn, wanted = wanted }
	frame:SetScript("OnUpdate", wanted() and fn or nil)
end
function ns.WakeFeatureLoop(frame)
	local loop = loops[frame]
	if loop then frame:SetScript("OnUpdate", loop.wanted() and loop.fn or nil) end
end
function ns.Log(_, text) print("  log: " .. text) end
function ns.PlateKindOf(unit) return unit == "friend" and "FriendlyNPCs" or "EnemyNPCs" end
function ns.MakeGamePlate(parent)
	local plate = New(parent)
	plate:SetSize(237.5, 85)
	plate.gamePlate = true
	return plate
end
function ns.GamePlateReady(plate)
	if not plate.gameCopy then
		plate.gameCopy = BuildUnitFrame(plate, false)
		plate.UnitFrame = plate.gameCopy
	end
	return true
end
function ns.SetGamePlateUnit() end
function ns.SetGamePlateLevel(plate, shown)
	plate.gameCopy.PlayerLevelDiffFrame:SetShown(shown)
	plate.gameCopy:UpdateControlAnchors()
end
function ns.SetGamePlateStates() end

assert(loadfile("Tools/offline/timedstubs.lua"))(ns)
local chunk = assert(loadfile("Plates/PlateLayout.lua"))
chunk("Cinematic", ns)
local inner = ns.plateLayoutInner
local function Flush() inner.Flush() end
local function L(frame) return (frame:Rect()) end
local function R(frame) local _, r = frame:Rect() return r end
local function B(frame) local _, _, b = frame:Rect() return b end
local function CX(frame) local l, r = frame:Rect() return (l + r) / 2 end
local function Snapshot(uf)
	local shot = {}
	for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do
		if not part.own then -- (the class icon: Cinematic's, section 11)
			local f = Field(uf, part.path)
			local l, r, b, t = f:Rect()
			shot[part.key] = { l, r, b, t }
		end
	end
	return shot
end
local function Same(a, b)
	for key, rect in pairs(a) do
		for i = 1, 4 do
			if not Near(rect[i], b[key][i]) then return false, key .. " " .. i .. " " .. tostring(rect[i]) .. " vs " ..
				tostring(b[key][i]) end
		end
	end
	return true
end
local function Set(layout)
	ns.db.plateLayoutData = { all = layout }
	ns.PlateLayoutChanged()
	Flush()
end

-- 1. No layout: nothing watched -----------------------------------------------
local plateA = MakePlate(true, 300)
live[1] = plateA
local ufA = plateA.UnitFrame
local game = Snapshot(ufA)
local hooksBefore = hooks
ns.PlateLayoutChanged()
Flush()
Check("no layout: no hooks on the plate", hooks == hooksBefore, hooks - hooksBefore)
Check("no layout: the game's places", Same(game, Snapshot(ufA)))

-- 2. A nudge: the level box only (and crowd control, which hangs on it) --------
Set({ parts = { level = { x = 10, y = -3 } } })
local now = Snapshot(ufA)
Check("nudge: level box moved 10 right", Near(now.level[1], game.level[1] + 10), now.level[1] - game.level[1])
Check("nudge: level box moved 3 down", Near(now.level[3], game.level[3] - 3), now.level[3] - game.level[3])
Check("nudge: crowd control follows the level box", Near(now.crowd[1], game.crowd[1] + 10))
Check("nudge: the bar stays", Near(now.health[1], game.health[1]) and Near(now.health[2], game.health[2]))
Check("nudge: the name stays", Near(now.name[3], game.name[3]))
Check("seeded from the copy's recipe (live plate unreadable)", ns.PlateLayoutReport():find("recipe read") ~= nil,
	ns.PlateLayoutReport())

-- 3. Again, and the game laying the plate out again: never doubled -------------
ns.PlateLayoutChanged()
Flush()
Check("applied again: not doubled", Near(L(ufA.PlayerLevelDiffFrame), game.level[1] + 10))
ufA:UpdateAnchors()
Flush()
Check("game's UpdateAnchors: still +10", Near(L(ufA.PlayerLevelDiffFrame), game.level[1] + 10),
	L(ufA.PlayerLevelDiffFrame) - game.level[1])
Check("game's UpdateAnchors: crowd control still follows", Near(L(ufA.AurasFrame.CrowdControlListFrame), game.crowd[1] + 10))
-- The game laying the plate out over and over (a plate given a unit each time it comes, turning in a crowd):
-- the anchors kept are filled again, not made anew (run qfb78: the layout loop 180 KB a second turning), and
-- the places stay right.
do
	local function Made(uf)
		collectgarbage("collect")
		collectgarbage("stop")
		local kb0 = collectgarbage("count")
		for _ = 1, 50 do uf:UpdateAnchors() end
		local kb = collectgarbage("count") - kb0
		collectgarbage("restart")
		return kb
	end
	-- (The stand-in's own layout makes tables too: a plate Layout never touched, the same 50 passes.)
	local bare = Made(MakePlate(true, 900).UnitFrame)
	local kb = Made(ufA)
	Flush()
	Check("game's UpdateAnchors x50: still +10", Near(L(ufA.PlayerLevelDiffFrame), game.level[1] + 10),
		L(ufA.PlayerLevelDiffFrame) - game.level[1])
	-- (Ours beyond the stand-in's: the hooks and Layout's own pass after each. 13 KB a pass before the reuse
	-- and the aura look's and shown parts' skips, 2026-12-02.)
	local ours = (kb - bare) / 50
	Check("game's UpdateAnchors x50: Layout's share of the garbage, KB a pass", ours < 3,
		("%.2f KB a pass (all %.1f KB, the stand-in's own %.1f)"):format(ours, kb, bare))
end

-- 4. Name moved: the debuffs (on the name) follow; again after a re-layout -----
Set({ parts = { name = { y = 6 } } })
now = Snapshot(ufA)
Check("name up 6", Near(now.name[3], game.name[3] + 6))
Check("debuffs follow the name", Near(now.debuffs[3], game.debuffs[3] + 6))
Check("level box back where the game had it", Near(now.level[1], game.level[1]) and Near(now.level[3], game.level[3]))
ufA:UpdateAnchors()
Flush()
Check("re-layout: name still +6, debuffs too", Near(B(ufA.name), game.name[3] + 6)
	and Near(B(ufA.AurasFrame.DebuffListFrame), game.debuffs[3] + 6))

-- 5. Reset: exactly the game's ------------------------------------------------
Set({ parts = {} })
Check("reset: the game's places, every part", Same(game, Snapshot(ufA)))

-- 6. Hung on another part ------------------------------------------------------
Set({ parts = { level = { to = "marker", side = "left", gap = 4 } } })
Check("level hung left of the marker, gap 4", Near(R(ufA.PlayerLevelDiffFrame), L(ufA.RaidTargetFrame) - 4),
	tostring(R(ufA.PlayerLevelDiffFrame)) .. " vs " .. tostring(L(ufA.RaidTargetFrame) - 4))
Check("loop refused: the marker on the elite mark (which hangs on the marker)",
	ns.PlateLayoutWouldLoop(plateA, "marker", "elite") == true)
Set({ parts = { marker = { to = "elite", side = "right" } } })
Check("a looping hang leaves the part where the game puts it", Near(L(ufA.RaidTargetFrame), game.marker[1]))
Set({ parts = { castIcon = { to = "health", side = "inleft", gap = 3 } } })
Check("spell icon inside the bar's left", Near(L(ufA.CastBarsContainer.castBar.Icon), game.health[1] + 3))

-- (The cast bar laid out again on its own (its style, a cast): put right on
-- the next frame, through the dirty list.)
Set({ parts = { castText = { x = 5 } } })
local castText = ufA.CastBarsContainer.castBar.Text
local gameTextL = game.castText[1]
Check("spell name 5 right", Near(L(castText), gameTextL + 5))
ufA.CastBarsContainer.castBar:ApplyStyleAndAnchoring()
Check("cast bar laid out again: the game's place till the next frame", Near(L(castText), gameTextL))
Flush()
Check("next frame: 5 right again, not 10", Near(L(castText), gameTextL + 5), L(castText) - gameTextL)

-- (Past the range, as a shared or older layout could hold: held to it. Audit 2026-11-25.)
Set({ parts = { level = { x = 400 } } })
Check("a saved 400 right lands 250 right (the range)", Near(L(ufA.PlayerLevelDiffFrame), game.level[1] + 250),
	L(ufA.PlayerLevelDiffFrame) - game.level[1])
Set({ center = "custom", cx = -999, parts = {} })
Check("a custom shift past the range is held to it too", Near(L(ufA.HealthBarsContainer), game.health[1] - 250))

-- 7. Sized ---------------------------------------------------------------------
Set({ parts = { marker = { scale = 1.5 } } })
now = Snapshot(ufA)
Check("marker 1.5 times as big", Near(now.marker[2] - now.marker[1], (game.marker[2] - game.marker[1]) * 1.5),
	now.marker[2] - now.marker[1])
Check("sized from its anchor: its right edge stays on the bar", Near(now.marker[2], game.marker[2]))
Set({ parts = {} })
Check("size put back", Same(game, Snapshot(ufA)))

-- 8. Balanced: what's shown centered on the unit --------------------------------
local function UnitCX() return CX(ufA) end
local function GroupCX(keys)
	local l, r
	for _, key in ipairs(keys) do
		local f
		for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do if part.key == key then f = Field(ufA, part.path) end end
		local fl, fr = f:Rect()
		l, r = l and math.min(l, fl) or fl, r and math.max(r, fr) or fr
	end
	return (l + r) / 2
end
local ALL = {}
for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do if not part.own then ALL[#ALL + 1] = part.key end end
-- (These checks count every part, as all did by default before 2026-11-25: the parts
-- that only sometimes show set to Always counts. The new default after them.)
local ALWAYS = { count = "always" }
Set({ center = "balanced", parts = { marker = ALWAYS, elite = ALWAYS, buffs = ALWAYS, crowd = ALWAYS } })
Check("balanced: the whole plate's middle on the unit", Near(GroupCX(ALL), UnitCX()), GroupCX(ALL) - UnitCX())
-- (ns.PlateLayoutBarShift: Range Vision's beacon goes back over the unit by it,
-- the user 2026-12-12. Each way the bar moves, against where it ends up; the
-- beacon's spot, the bar's middle less the shift, is the unit's every time.)
for _, case in ipairs({
	{ "no layout moves", { parts = {} } },
	{ "only the level box moved", { parts = { level = { x = 12 } } } },
	{ "balanced", { center = "balanced", parts = { marker = ALWAYS, elite = ALWAYS, buffs = ALWAYS, crowd = ALWAYS } } },
	{ "custom center 30", { center = "custom", cx = 30, parts = {} } },
	{ "the bar 14 left", { parts = { health = { x = -14 } } } },
	{ "custom 30 and the bar 14 left", { center = "custom", cx = 30, parts = { health = { x = -14 } } } },
}) do
	Set(case[2])
	local shift, off = ns.PlateLayoutBarShift(plateA), CX(ufA.HealthBarsContainer) - UnitCX()
	Check("the bar's shift, " .. case[1] .. ": the bar less it is over the unit", Near(shift, off), shift .. " vs " .. off)
end
Check("the bar's shift: no plate, none", ns.PlateLayoutBarShift(nil) == 0 and ns.PlateLayoutBarShift({}) == 0)
Set({ center = "balanced", parts = { level = { count = "never" }, crowd = { count = "never" }, marker = ALWAYS,
	elite = ALWAYS, buffs = ALWAYS } })
local rest = {}
for _, key in ipairs(ALL) do if key ~= "level" and key ~= "crowd" then rest[#rest + 1] = key end end
Check("balanced, level and crowd control not counted: the rest centered", Near(GroupCX(rest), UnitCX()),
	GroupCX(rest) - UnitCX())
Check("the parts keep their places to each other", Near(L(ufA.PlayerLevelDiffFrame) - R(ufA.HealthBarsContainer),
	game.level[1] - game.health[2]))
-- (Counted while shown: the level box hidden on this plate, so not counted.)
Set({ center = "balanced", parts = { level = { count = "shown" }, crowd = { count = "never" }, marker = ALWAYS,
	elite = ALWAYS, buffs = ALWAYS } })
ufA.PlayerLevelDiffFrame:Hide()
ufA.PlayerLevelDiffFrame.scripts.OnHide()
Flush()
Check("counted while shown, hidden: left out", Near(GroupCX(rest), UnitCX()), GroupCX(rest) - UnitCX())
ufA.PlayerLevelDiffFrame:Show()
ufA.PlayerLevelDiffFrame.scripts.OnShow()
Flush()
local withLevel = {}
for _, key in ipairs(rest) do withLevel[#withLevel + 1] = key end
withLevel[#withLevel + 1] = "level"
Check("counted while shown, shown: counted", Near(GroupCX(withLevel), UnitCX()), GroupCX(withLevel) - UnitCX())
-- (The default since 2026-11-25: the marker, elite mark, buffs and crowd control count
-- only while they're up; the game never draws crowd control or buffs on a friendly NPC's
-- plate, so they never count there.)
local STEADY = { "health", "name", "level", "debuffs", "cast", "castIcon", "castText", "castShield", "softTarget" }
ufA.RaidTargetFrame:Hide()
ufA.ClassificationFrame:Hide()
Set({ center = "balanced", parts = {} })
Check("the default: no marker, elite mark, buffs or crowd control up, the rest centered",
	Near(GroupCX(STEADY), UnitCX()), GroupCX(STEADY) - UnitCX())
local icon = New(ufA.AurasFrame.CrowdControlListFrame) -- (a root on it: the row up)
ns.PlateLayoutChanged()
Flush()
local withCrowd = {}
for _, key in ipairs(STEADY) do withCrowd[#withCrowd + 1] = key end
withCrowd[#withCrowd + 1] = "crowd"
Check("the default, crowd control up on a hostile mob: counted", Near(GroupCX(withCrowd), UnitCX()),
	GroupCX(withCrowd) - UnitCX())
ufA.unit = "friend"
ns.PlateLayoutChanged()
Flush()
Check("the same on a friendly NPC's plate: not counted (the game never draws it there)",
	Near(GroupCX(STEADY), UnitCX()), GroupCX(STEADY) - UnitCX())
ufA.unit = "nameplate1"
icon:Hide()
ufA.RaidTargetFrame:Show()
ufA.ClassificationFrame:Show()
Set({ center = "custom", cx = 7, cy = -2, parts = {} })
now = Snapshot(ufA)
Check("custom: everything 7 right, 2 down", Near(now.health[1], game.health[1] + 7) and Near(now.level[3], game.level[3] - 2)
	and Near(now.softTarget[1], game.softTarget[1] + 7))

-- 9. Kinds, the switch, a new plate ----------------------------------------------
ns.db.plateLayoutData = { all = { parts = { level = { x = 10 } } }, friendly = { own = true, parts = { level = { x = -30 } } } }
local plateB = MakePlate(true, 700)
plateB.UnitFrame.unit = "friend"
live[2] = plateB
local gameB = Snapshot(plateB.UnitFrame)
ns.PlateLayoutChanged()
Flush()
Check("hostile plate: All plates' layout", Near(L(ufA.PlayerLevelDiffFrame), game.level[1] + 10))
Check("friendly plate: its own", Near(L(plateB.UnitFrame.PlayerLevelDiffFrame), gameB.level[1] - 30))
ns.db.plateLayout = false
ns.PlateLayoutChanged()
Flush()
Check("switch off: plate A the game's", Same(game, Snapshot(ufA)))
Check("switch off: plate B the game's", Same(gameB, Snapshot(plateB.UnitFrame)))
-- (Off, the game laying plates out again wakes nothing of ours: no loop running. The
-- gating audit, 2026-11-25, saw it still running with every switch off.)
ufA:UpdateAnchors()
plateB.UnitFrame:UpdateAnchors()
ufA.CastBarsContainer.castBar:ApplyStyleAndAnchoring()
Check("switch off: the game's re-layouts leave no loop of ours running",
	inner.Driver:GetScript("OnUpdate") == nil and not inner.Waiting())
Check("switch off: still the game's places after its re-layouts", Same(game, Snapshot(ufA)))
-- (A level box hidden by Cinematic, then Style off: crowd control back beside the box,
-- and the game's re-layouts wake nothing. Gating run 2, 2026-11-25.)
ns.PlateLayoutLevelHidden(plateA, true)
Check("level box hidden, Style on: crowd control beside the bar", Near(L(ufA.AurasFrame.CrowdControlListFrame),
	R(ufA.HealthBarsContainer) + 5))
ns.db.styleGeneral = false
ns.PlateLayoutChanged()
Flush()
Check("Style off: crowd control back where the game has it", Near(L(ufA.AurasFrame.CrowdControlListFrame), game.crowd[1]))
ufA:UpdateAnchors()
Check("Style off: the game's re-layouts leave no loop of ours running", inner.Driver:GetScript("OnUpdate") == nil
	and not inner.Waiting())
ns.db.styleGeneral = nil
ns.PlateLayoutLevelHidden(plateA, false)
ns.db.plateLayout = true
ns.PlateLayoutChanged()
Flush()
Check("switch on again: moved again", Near(L(ufA.PlayerLevelDiffFrame), game.level[1] + 10))

-- 10. The preview's copy: a layout of its own, kept through the game's passes ---
local preview = ns.MakeGamePlate(UIParent)
preview:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
ns.GamePlateReady(preview)
local gameP = Snapshot(preview.UnitFrame)
ns.PlateLayoutApply(preview, { parts = { marker = { x = -8 } } })
Check("preview: its own layout", Near(L(preview.UnitFrame.RaidTargetFrame), gameP.marker[1] - 8))
ns.SetGamePlateLevel(preview, true)
Flush()
Check("preview: kept after the game's control pass", Near(L(preview.UnitFrame.RaidTargetFrame), gameP.marker[1] - 8))
ns.PlateLayoutApply(preview, false)
Check("preview: put back", Same(gameP, Snapshot(preview.UnitFrame)))

-- 11. The class icon: Cinematic's own part, placed straight ----------------------
local FrameMeta = getmetatable(UIParent)
function FrameMeta:SetFrameLevel(level) self.level = level end
function FrameMeta:GetFrameLevel() return self.level or 0 end
function FrameMeta:SetTexture() end
function FrameMeta:SetTexCoord() end
CLASS_ICON_TCOORDS = { WARRIOR = { 0, 0.25, 0, 0.25 } }
local placed = {}
ns.PlacePlateIcons = function(plate) placed[plate] = (placed[plate] or 0) + 1 end
local hbcA = ufA.HealthBarsContainer
Set({ parts = {} })
local spot, scale = ns.PlateLayoutIconSpot(plateA)
Check("class icon, no layout: just left of the bar", spot and spot[1] == "RIGHT" and spot[2] == hbcA and spot[3] == "LEFT"
	and spot[4] == -3 and spot[5] == 0 and scale == 1)
Check("class icon: placed again on every layout change", (placed[plateA] or 0) >= 1, placed[plateA])
Set({ parts = { classIcon = { x = 10, y = 4, scale = 1.5 } } })
spot, scale = ns.PlateLayoutIconSpot(plateA)
Check("class icon moved and sized: the layout on", ns.PlateLayoutActive() and spot[2] == hbcA and spot[4] == 7
	and spot[5] == 4 and scale == 1.5, spot and (tostring(spot[4]) .. "," .. tostring(spot[5]) .. " x" .. tostring(scale)))
Set({ parts = { classIcon = { to = "name", side = "above", gap = 2 } } })
spot = ns.PlateLayoutIconSpot(plateA)
Check("class icon hung above the name", spot[1] == "BOTTOM" and spot[2] == ufA.name and spot[3] == "TOP" and spot[4] == 0
	and spot[5] == 2)
ns.db.plateLayout = false
ns.PlateLayoutChanged()
spot = ns.PlateLayoutIconSpot(plateA)
Check("switch off: the class icon's own spot", spot[2] == hbcA and spot[4] == -3)
ns.db.plateLayout = true
-- (Nothing hangs on it: a part asked to stays where the game has it.)
ufA.cinematicClassIcon = New(ufA)
Set({ parts = { marker = { to = "classIcon", side = "left" } } })
local markerNow = Snapshot(ufA).marker
Check("nothing hangs on the class icon", Near(markerNow[1], game.marker[1]) and Near(markerNow[2], game.marker[2]))
ufA.cinematicClassIcon = nil
Set({ parts = {} })
-- The preview's stand-in: on a player sample only, where the layout puts it.
preview.unitClass = "WARRIOR"
ns.PlateLayoutApply(preview, { parts = { classIcon = { x = -6 } } })
local stand = preview.UnitFrame.cinematicClassIcon
Check("preview: a stand-in class icon on a player", stand ~= nil and stand:IsShown())
if stand then
	Check("preview: the stand-in 6 further left of the bar", Near(R(stand), L(preview.UnitFrame.HealthBarsContainer) - 9),
		R(stand) - L(preview.UnitFrame.HealthBarsContainer))
end
ns.PlateLayoutApply(preview, false)
Check("preview, no layout: its own spot", stand and Near(R(stand), L(preview.UnitFrame.HealthBarsContainer) - 3))
preview.unitClass = nil
ns.PlateLayoutApply(preview, false)
Check("preview, not a player: no class icon", stand and not stand:IsShown())

-- Name in bar leaves a plate Cinematic shows as its name alone (PlateParts' ApplyPlate tells): the user
-- 2026-12-02, a friendly NPC's name gone low with Name in bar on, "this should only apply to our nameplates".
Set({ parts = { name = { inbar = true } } })
local inBarB = B(ufA.name)
Check("name in bar: the name moved off the game's place", not Near(inBarB, game.name[3]), inBarB)
Check("name in bar: the name held by Layout", ns.PlateLayoutHeldAnchors(ufA.name) ~= nil)
ns.PlateLayoutNameOnly(plateA, true)
Check("name in bar, Cinematic's name-only plate: the game's place", Near(B(ufA.name), game.name[3]),
	tostring(B(ufA.name)) .. " vs " .. tostring(game.name[3]))
Check("name-only: the layout's own test of it says so", ns.PlateLayoutShowsOnlyName(plateA, ufA) == true)
-- (What the kit's nameonly step reads, a real plate's anchors unreadable: nil = the game's own.)
Check("name-only: the name not held by Layout", ns.PlateLayoutHeldAnchors(ufA.name) == nil)
ns.PlateLayoutNameOnly(plateA, false)
Check("name in bar again once the plate shows its bar", Near(B(ufA.name), inBarB), B(ufA.name))
ns.PlateLayoutNameOnly(plateA, nil)
Set({ parts = {} })
Check("name back where the game had it", Near(B(ufA.name), game.name[3]))
-- The health bar moved down takes the name hung on it: not on a name-only plate (the user 2026-12-02,
-- Master Mathias Shaw's name low with Health bar's y -12.5).
Set({ parts = { health = { y = -12.5 } } })
Check("health bar down: the name with it on a plate with its bar", Near(B(ufA.name), game.name[3] - 12.5), B(ufA.name))
ns.PlateLayoutNameOnly(plateA, true)
Check("health bar down, name-only plate: the name at the game's place", Near(B(ufA.name), game.name[3]),
	tostring(B(ufA.name)) .. " vs " .. tostring(game.name[3]))
Check("health bar down, name-only plate: the bar not held by Layout", ns.PlateLayoutHeldAnchors(ufA.HealthBarsContainer) == nil)
ns.PlateLayoutNameOnly(plateA, false)
Check("health bar down again once the plate shows its bar", Near(B(ufA.name), game.name[3] - 12.5), B(ufA.name))
ns.PlateLayoutNameOnly(plateA, nil)
Set({ parts = {} })

-- A plate the game gives a unit, seen before (hooked): laid out ONCE that frame, whichever comes first, the
-- game's layout pass (its UpdateAnchors hook) or our NAME_PLATE_UNIT_ADDED; and the frame's flush finds
-- nothing left to do. (The turning bench, 2026-12-03: three times, the hook, the event and the flush its
-- SetPoints marked, ~16 plates a second turning in Stormwind.) A part the game moves later still caught.
do
	local events
	for _, f in ipairs(madeFrames) do
		if f.scripts.OnEvent then events = f end -- (the last file loaded's: PlateLayout.lua's)
	end
	Set({ parts = { level = { x = 10 } } })
	local plateC = MakePlate(true, 600)
	live[#live + 1] = plateC
	local ufC = plateC.UnitFrame
	local gameC = Snapshot(ufC)
	clock = clock + 1
	events.scripts.OnEvent(events, "NAME_PLATE_UNIT_ADDED", ufC.unit) -- (first sight: applied, hooked)
	Flush()
	local applies = 0
	local HookAuras = ns.PlateHookAuras
	ns.PlateHookAuras = function(...) applies = applies + 1 return HookAuras(...) end
	local function Placed() return Near(L(ufC.PlayerLevelDiffFrame), gameC.level[1] + 10) end
	-- The game's pass first, then our event, then the frame's flush.
	clock = clock + 1
	applies = 0
	ufC:UpdateAnchors()
	events.scripts.OnEvent(events, "NAME_PLATE_UNIT_ADDED", ufC.unit)
	Flush()
	-- (1: the game's UpdateAnchors hook; the UpdateControlAnchors inside it only marks the plate, and that
	-- apply clears the mark (run q3275, 2026-12-04: it was 2, both hooks applying, ~1.2 KB each); nothing more
	-- from our event or the flush. Was 4 before 2026-12-03.)
	Check("plate given a unit, the game's pass first: laid out once by its pass", applies == 1, applies)
	Check("plate given a unit, the game's pass first: the level box at the layout's place", Placed(),
		L(ufC.PlayerLevelDiffFrame) - gameC.level[1])
	-- Our event first, then the game's pass, then the flush.
	clock = clock + 1
	applies = 0
	events.scripts.OnEvent(events, "NAME_PLATE_UNIT_ADDED", ufC.unit)
	ufC:UpdateAnchors()
	Flush()
	Check("plate given a unit, our event first: laid out once (the game's pass; was 2)", applies == 1, applies)
	Check("plate given a unit, our event first: the level box at the layout's place", Placed(),
		L(ufC.PlayerLevelDiffFrame) - gameC.level[1])
	-- Our event alone (no pass of the game's): still laid out, by the next flush.
	clock = clock + 1
	applies = 0
	events.scripts.OnEvent(events, "NAME_PLATE_UNIT_ADDED", ufC.unit)
	Flush()
	Check("plate given a unit with no layout pass: laid out by the flush", applies == 1, applies)
	-- The game's UpdateControlAnchors alone (no pass round it): still laid out, by the flush.
	clock = clock + 1
	applies = 0
	ufC:UpdateControlAnchors()
	Check("UpdateControlAnchors alone: waits for the flush, not applied at once", applies == 0, applies)
	Flush()
	Check("UpdateControlAnchors alone: laid out by the flush, the level box at the layout's place",
		applies == 1 and Placed(), applies)
	-- A frame later the game moves the level box on its own: put right by the flush.
	clock = clock + 1
	applies = 0
	ufC.PlayerLevelDiffFrame:ClearAllPoints()
	ufC.PlayerLevelDiffFrame:SetPoint("TOPLEFT", ufC.HealthBarsContainer.healthBar, "TOPRIGHT", 5, 3)
	ufC.PlayerLevelDiffFrame:SetPoint("BOTTOMLEFT", ufC.HealthBarsContainer.healthBar, "BOTTOMRIGHT", 5, -2)
	Flush()
	Check("the game moving a part later: put back at the layout's place", applies == 1 and Placed(), applies)
	Check("nothing waiting after", not ns.plateLayoutInner.Waiting())
	ns.PlateHookAuras = HookAuras
	table.remove(live)
	Set({ parts = {} })
end

-- The measuring plate is one plate, kept: while the game's options aren't filled
-- yet it's asked again, and once its build failed it's given up on. (The replay
-- bench, with no options, saw a new one made on each measure: 6601 in 41 s.)
do
	local Make, Ready = ns.MakeGamePlate, ns.GamePlateReady
	local made, ready, fail = 0, false, false
	ns.MakeGamePlate = function(parent)
		made = made + 1
		return Make(parent)
	end
	ns.GamePlateReady = function(plate)
		if fail then
			plate.failed = true
			return false
		end
		if not ready then return false end
		return Ready(plate)
	end
	assert(loadfile("Plates/PlateLayout.lua"))("Cinematic", ns)
	for _ = 1, 5 do ns.PlateLayoutRecipe() end
	Check("measuring, the game's options not filled yet: one plate made, asked again", made == 1
		and ns.PlateLayoutRecipe() == nil, made)
	ready = true
	Check("measuring, the options filled: that same plate built and read", ns.PlateLayoutRecipe() ~= nil and made == 1,
		made)
	made, ready, fail = 0, false, true
	assert(loadfile("Plates/PlateLayout.lua"))("Cinematic", ns)
	for _ = 1, 5 do ns.PlateLayoutRecipe() end
	fail = false
	Check("measuring, its build failed: one plate made, never a new one", made == 1 and ns.PlateLayoutRecipe() == nil,
		made)
	ns.MakeGamePlate, ns.GamePlateReady = Make, Ready
end

-- The aura icons' looks (AuraLook, after each RefreshList): Debuff numbers hidden on every shown debuff and
-- crowd control icon, Crowd control Center's one row in the game's order (layoutIndex), crowd control grown,
-- back on turning it off, nothing touched with both at their defaults, and nothing made a call (it made
-- 1.4 KB a refresh turning in Stormwind, run 7c0d2c09 2026-12-03).
do
	local Look = ns.PlateAuraLook
	local uf = New(nil)
	uf.AurasFrame = New(uf)
	local auras = uf.AurasFrame
	auras.DebuffListFrame, auras.BuffListFrame, auras.CrowdControlListFrame = New(auras), New(auras), New(auras)
	local laidOut = 0
	for _, list in ipairs({ auras.DebuffListFrame, auras.CrowdControlListFrame }) do
		function list:Layout() laidOut = laidOut + 1 end
	end
	local function Icon(list, index, shown)
		local kid = New(list)
		kid.layoutIndex, kid.shown = index, shown
		kid.Icon, kid.Cooldown, kid.CountFrame = New(kid), New(kid), New(kid)
		kid.CountFrame.Count = New(kid.CountFrame)
		function kid.Cooldown:SetHideCountdownNumbers(on) self.hideNumbers = on end
		return kid
	end
	-- (The pool's order isn't the game's: 3, 1, hidden, 2.)
	local d3, d1 = Icon(auras.DebuffListFrame, 3, true), Icon(auras.DebuffListFrame, 1, true)
	local hidden, d2 = Icon(auras.DebuffListFrame, 4, false), Icon(auras.DebuffListFrame, 2, true)
	local cc, buff = Icon(auras.CrowdControlListFrame, 1, true), Icon(auras.BuffListFrame, 1, true)
	local plate = { gameCopy = true, layoutNow = { parts = { crowd = { center = true } } } }
	local db = ns.db
	local wasStyle, wasNumbers = db.handlePlateStyle, db.plateAuraNumbers
	db.handlePlateStyle, db.plateAuraNumbers = true, false
	Look(plate, uf)
	local function Hidden(kid) return kid.Cooldown.hideNumbers == true and kid.CountFrame.Count.shown == false end
	Check("aura numbers hidden: on every debuff and crowd control icon shown", Hidden(d1) and Hidden(d2) and Hidden(d3)
		and Hidden(cc))
	Check("aura numbers hidden: not on a hidden icon nor a buff", not Hidden(hidden) and not Hidden(buff))
	-- (25 an icon, a gap of 2, crowd control 5 out each side: 4 * 27 - 2 + 10 = 116 wide, from -58.)
	local function X(kid)
		local p = kid.points[1]
		return p and p[1] == "BOTTOMLEFT" and p[2] == auras.DebuffListFrame and p[3] == "BOTTOM" and p[4], p and p[5]
	end
	local x1, x2, x3, xc, yc = X(d1), X(d2), X(d3), X(cc), select(2, X(cc))
	Check("crowd control center: one row in the game's order, crowd control after half the debuffs",
		Near(x1, -58) and Near(xc, -26) and Near(yc, 5) and Near(x2, 6) and Near(x3, 33),
		("%s %s %s %s"):format(tostring(x1), tostring(xc), tostring(x2), tostring(x3)))
	local p = cc.Icon.points[1]
	Check("crowd control center: the crowd control icon's insides grown 5 each side", p and p[1] == "TOPLEFT"
		and Near(p[4], -5) and Near(p[5], 5))
	-- Nothing made: a refresh as the game's, the numbers put back first by its SetAura.
	-- (The stand-in's anchoring makes tables of its own: off while measured.)
	local function Quiet() end
	for _, kid in ipairs({ d1, d2, d3, cc }) do
		kid.Cooldown.hideNumbers, kid.CountFrame.Count.shown = false, true
		kid.ClearAllPoints, kid.SetPoint = Quiet, Quiet
	end
	collectgarbage("collect")
	collectgarbage("stop")
	local k0 = collectgarbage("count")
	for _ = 1, 100 do Look(plate, uf) end
	local kb = (collectgarbage("count") - k0) / 100
	collectgarbage("restart")
	for _, kid in ipairs({ d1, d2, d3, cc }) do kid.ClearAllPoints, kid.SetPoint = nil, nil end
	Check("aura look: nothing made a refresh, numbers hidden and crowd control centered", kb < 0.01,
		("%.3f KB a call"):format(kb))
	Check("aura look: the numbers hidden again on the next refresh", Hidden(d1) and Hidden(cc))
	-- Debuff numbers turned back on (qb72e 2026-12-22: still hidden 1.5 s after, back at 6.5 s): the numbers
	-- put back at once, as the game last had them (an aura over 60 s keeps its countdown hidden, a count the
	-- game hid stays hidden); the icons we never hid are left alone.
	d1.Cooldown:SetHideCountdownNumbers(false) d1.CountFrame.Count:Show()
	d2.Cooldown:SetHideCountdownNumbers(true) d2.CountFrame.Count:Hide() -- (the game's own: over 60 s, one stack)
	Look(plate, uf) -- (hidden by us, the game's values kept first)
	db.plateAuraNumbers = true
	ns.RefreshPlateAuraLooks()
	Check("debuff numbers back on: the countdown and count back at once, as the game had them",
		d1.Cooldown.hideNumbers == false and d1.CountFrame.Count.shown == true,
		("%s %s"):format(tostring(d1.Cooldown.hideNumbers), tostring(d1.CountFrame.Count.shown)))
	Check("debuff numbers back on: what the game hid stays hidden (over 60 s, no stack)",
		d2.Cooldown.hideNumbers == true and d2.CountFrame.Count.shown == false)
	db.plateAuraNumbers = false
	-- Crowd control Center off: grown back, the preview's lists laid out by the game's at once.
	plate.layoutNow.parts.crowd.center = false
	Look(plate, uf)
	p = cc.Icon.points[1]
	Check("crowd control center off: crowd control back to its size, the copy's lists laid out", p and Near(p[4], 0)
		and laidOut == 2, laidOut)
	-- Both at their defaults: nothing touched.
	db.plateAuraNumbers = nil
	for _, kid in ipairs({ d1, cc }) do kid.Cooldown.hideNumbers, kid.CountFrame.Count.shown = false, true end
	Look(plate, uf)
	Check("aura numbers shown, crowd control not centered: nothing touched", not Hidden(d1) and not Hidden(cc)
		and laidOut == 2)
	db.handlePlateStyle, db.plateAuraNumbers = wasStyle, wasNumbers
end

-- A unit frame moved to another plate (2026-12-06): the game's unit frames come from a
-- pool of their own (Forever's NamePlateDriverMixin:AcquireUnitFrame), set on the new
-- plate (SetNamePlateFrame) before its layout pass. The UpdateAnchors hook lays out the
-- plate it's on now, not the one it was first hooked on; old way (ns.perfOld.layoutOwner):
-- the first plate, kept in track.
do
	-- (The file as loaded last: the measuring section above loads it again.)
	local now = ns.plateLayoutInner
	ns.db.plateLayout, ns.db.styleGeneral = true, nil
	ns.db.plateLayoutData = { all = { parts = { level = { x = 10, y = -3 } } } }
	local function Moved(old)
		local from = MakePlate(true, 600)
		local uf = from.UnitFrame
		live[#live + 1] = from
		ns.PlateLayoutChanged()
		now.Flush()
		for i = #live, 1, -1 do if live[i] == from then table.remove(live, i) end end
		local to = MakePlate(true, 900)
		to.UnitFrame, from.UnitFrame = uf, nil
		uf.namePlateFrame = to
		ns.perfOld = old and { layoutOwner = true } or nil
		uf:UpdateAnchors()
		ns.perfOld = nil
		return now.track[uf] and now.track[uf].plate, from, to
	end
	local owner, from, to = Moved(true)
	Check("old way: a moved unit frame's layout pass still names its first plate (the bug)", owner == from,
		owner == nil and "not tracked" or owner == to and "the new one" or nil)
	local owner2, from2, to2 = Moved(false)
	Check("a moved unit frame's layout pass lays out the plate it's on now", owner2 == to2,
		owner2 == nil and "not tracked" or owner2 == from2 and "the old one" or nil)
end

-- The name from any setup to any other (Name in bar, Name width, Name alignment): where a plate that only
-- ever had the second has it. (2026-12-24: Cinematic's theme, in the bar and 80% wide, back to The game's: the
-- layout put the name back over the bar, then the width put back the place it had kept, in the bar.)
-- With the game's two styles of name (hung by both sides; Classic's by one middle point), and with the
-- game laying the plate out again in between.
do
	local wasSize, wasOptions = C_NamePlate.GetNamePlateSize, _G.NamePlateSetupOptions
	C_NamePlate.GetNamePlateSize = function() return 237.5, 85 end
	_G.NamePlateSetupOptions = { insetWidth = 12 }
	local SETUPS = {
		{ "game" },
		{ "bar", { inbar = true } },
		{ "width", { width = 0.8 } },
		{ "bar+width", { inbar = true, width = 0.8 } },
		{ "left", { align = "left" } },
		{ "left+width", { align = "left", width = 0.8 } },
		{ "bar+left+width", { inbar = true, align = "left", width = 0.8 } },
	}
	local function Plate(classic)
		local plate = ns.MakeGamePlate(UIParent)
		plate:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 500, 400)
		ns.GamePlateReady(plate)
		local uf = plate.gameCopy
		uf.name.justify = "CENTER"
		uf.name.GetJustifyH = function(self) return self.justify end
		uf.name.SetJustifyH = function(self, how) self.justify = how end
		if classic then
			local anchors = uf.UpdateAnchors
			uf.UpdateAnchors = function(self)
				anchors(self)
				self.name:ClearAllPoints()
				self.name:SetPoint("BOTTOM", self.HealthBarsContainer, "TOP", 0, 2)
			end
			uf:UpdateAnchors()
		end
		return plate, uf
	end
	local function Put(plate, setup) ns.PlateLayoutApply(plate, setup[2] and { parts = { name = setup[2] } } or false) end
	local function Where(uf)
		local l, r, b, top = uf.name:Rect()
		return ("%.1f %.1f %.1f %.1f %s"):format(l, r, b, top, uf.name.justify)
	end
	local looks = {}
	for _, classic in ipairs({ false, true }) do
		for _, again in ipairs({ false, true }) do
			local wrong, tried = {}, 0
			for _, from in ipairs(SETUPS) do
				for _, to in ipairs(SETUPS) do
					local plate, uf = Plate(classic)
					Put(plate, from)
					if again then uf:UpdateAnchors() end
					Put(plate, to)
					local fresh, freshUf = Plate(classic)
					Put(fresh, to)
					tried = tried + 1
					looks[Where(freshUf)] = true
					if Where(uf) ~= Where(freshUf) then
						wrong[#wrong + 1] = ("%s to %s: %s, not %s"):format(from[1], to[1], Where(uf), Where(freshUf))
					end
				end
			end
			Check(("name, any setup to any other (%s%s): as if it only ever had the second"):format(
				classic and "Classic" or "both sides", again and ", laid out again between" or ""), #wrong == 0,
				#wrong == 0 and tried or #wrong .. " of " .. tried .. " wrong; " .. table.concat(wrong, "; "))
		end
	end
	-- Several setups in a row, as working a theme out goes through them (its size, then its width, then in the
	-- bar), and back to the game's: the kept place was read while the name's width had it moved. (Run q2b46,
	-- 2026-12-24: the Theme view's big plate left with its name in the bar, The game's picked.)
	for _, classic in ipairs({ false, true }) do
		local want = {}
		for i, to in ipairs(SETUPS) do
			local fresh, freshUf = Plate(classic)
			Put(fresh, to)
			want[i] = Where(freshUf)
		end
		local wrong, tried, seed = {}, 0, 7
		local function Pick(n) seed = (seed * 1103515245 + 12345) % 2147483648 return math.floor(seed / 65536) % n + 1 end
		for walk = 1, 300 do
			local plate, uf = Plate(classic)
			local path = {}
			for step = 1, 5 do
				-- (The first walk: the theme's own order.)
				local i = walk == 1 and ({ 3, 4, 4, 1, 1 })[step] or step == 5 and Pick(2) == 1 and 1 or Pick(#SETUPS)
				path[step] = SETUPS[i][1]
				if walk > 1 and Pick(3) == 1 then
					uf:UpdateAnchors()
					path[step] = "laid out, " .. path[step]
				end
				Put(plate, SETUPS[i])
				if Pick(2) == 1 then Put(plate, SETUPS[i]) end
				tried = tried + 1
				if Where(uf) ~= want[i] then
					wrong[#wrong + 1] = table.concat(path, " > ") .. ": " .. Where(uf) .. ", not " .. want[i]
					break
				end
			end
		end
		Check(("name, setups in a row (%s): as if it only ever had the last"):format(classic and "Classic" or "both sides"),
			#wrong == 0, #wrong == 0 and tried or #wrong .. " of 300 walks wrong; " .. table.concat(wrong, "; ", 1, math.min(6, #wrong)))
	end
	local count = 0
	for _ in pairs(looks) do count = count + 1 end
	Check("name setups: they do differ, or the four above prove nothing", count >= 8, count)
	C_NamePlate.GetNamePlateSize, _G.NamePlateSetupOptions = wasSize, wasOptions
end

-- The same on a real plate, which won't say where its name is: every setup drawn as the preview draws it. (The
-- user 2026-12-28: Name width 80%, the preview 80% wide, the real plate's name still the whole bar. The checks
-- above only had copies, which read.)
do
	local wasSize, wasOptions, wasData, wasLive = C_NamePlate.GetNamePlateSize, _G.NamePlateSetupOptions,
		ns.db.plateLayoutData, live
	C_NamePlate.GetNamePlateSize = function() return 237.5, 85 end
	_G.NamePlateSetupOptions = { insetWidth = 12 }
	ns.db.plateLayout, ns.db.styleGeneral = true, nil
	local SETUPS = {
		{ "game" }, { "bar", { inbar = true } }, { "width 80", { width = 0.8 } }, { "width 50", { width = 0.5 } },
		{ "bar+80", { inbar = true, width = 0.8 } }, { "bar+50", { inbar = true, width = 0.5 } },
		{ "left", { align = "left" } }, { "center", { align = "center" } }, { "right", { align = "right" } },
		{ "left+80", { align = "left", width = 0.8 } }, { "bar+right+80", { inbar = true, align = "right", width = 0.8 } },
	}
	local function Just(uf)
		uf.name.justify = "CENTER"
		uf.name.GetJustifyH = function(self) return self.justify end
		uf.name.SetJustifyH = function(self, how) self.justify = how end
		return uf
	end
	local function Copy()
		local plate = ns.MakeGamePlate(UIParent)
		plate:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 500, 400)
		ns.GamePlateReady(plate)
		return plate, Just(plate.gameCopy)
	end
	local function Real()
		local plate = MakePlate(true, 500)
		live = { plate }
		return plate, Just(plate.UnitFrame)
	end
	local function PutReal(setup)
		ns.db.plateLayoutData = { all = { parts = { name = setup[2] } } }
		ns.PlateLayoutChanged()
		ns.plateLayoutInner.Flush()
	end
	local function Where(uf)
		local l, r, b, top = uf.name:Rect()
		return ("%.1f %.1f %.1f %.1f %s"):format(l, r, b, top, uf.name.justify)
	end
	local function Share(uf)
		local l, r = uf.name:Rect()
		local bl, br = uf.HealthBarsContainer.healthBar:Rect()
		return (r - l) / (br - bl)
	end
	for _, classic in ipairs({ false, true }) do
		classicNames = classic
		local style = classic and "Classic" or "both sides"
		assert(loadfile("Plates/PlateLayout.lua"))("Cinematic", ns) -- (its recipe read again, in this style)
		local want = {}
		for i, setup in ipairs(SETUPS) do
			local plate, uf = Copy()
			ns.PlateLayoutApply(plate, setup[2] and { parts = { name = setup[2] } } or false)
			want[i] = Where(uf)
		end
		local shares = {}
		for _, i in ipairs({ 3, 4, 5, 6, 10, 11 }) do
			local _, uf = Real()
			PutReal(SETUPS[i])
			shares[#shares + 1] = ("%s %.0f%%"):format(SETUPS[i][1], Share(uf) * 100)
			if not Near(Share(uf), SETUPS[i][2].width) then shares.bad = true end
		end
		Check(("a real plate's name (%s): its Width's share of the bar"):format(style), not shares.bad, table.concat(shares, ", "))
		local wrong, tried = {}, 0
		for _, again in ipairs({ false, true }) do
			for f, from in ipairs(SETUPS) do
				for t, to in ipairs(SETUPS) do
					local _, uf = Real()
					PutReal(from)
					if again then uf:UpdateAnchors() ns.plateLayoutInner.Flush() end
					local first = Where(uf)
					PutReal(to)
					if again then uf:UpdateAnchors() ns.plateLayoutInner.Flush() end
					tried = tried + 1
					if first ~= want[f] or Where(uf) ~= want[t] then
						wrong[#wrong + 1] = ("%s to %s%s: %s, not %s"):format(from[1], to[1], again and " (laid out again)" or "",
							Where(uf), want[t])
					end
				end
			end
		end
		Check(("a real plate's name (%s), any setup to any other: as the preview has it"):format(style), #wrong == 0,
			#wrong == 0 and tried or #wrong .. " of " .. tried .. " wrong; " .. table.concat(wrong, "; ", 1, math.min(4, #wrong)))
		-- What it costs: the game laying the plate out again (turning in a crowd), and an apply with nothing changed.
		local function Made(fn)
			collectgarbage("collect")
			collectgarbage("stop")
			local kb0 = collectgarbage("count")
			for _ = 1, 50 do fn() end
			local kb = collectgarbage("count") - kb0
			collectgarbage("restart")
			return kb / 50
		end
		PutReal(SETUPS[1])
		local plain = MakePlate(true, 900).UnitFrame
		local bare = Made(function() plain:UpdateAnchors() end)
		local real, uf = Real()
		PutReal(SETUPS[2])
		local barOnly = Made(function() uf:UpdateAnchors() end) - bare
		PutReal(SETUPS[5])
		local narrowed = Made(function() uf:UpdateAnchors() end) - bare
		Check(("a real plate laid out again (%s): the width's garbage, KB a pass"):format(style), narrowed - barOnly < 1,
			("%.2f in the bar, %.2f with its width"):format(barOnly, narrowed))
		local sets = 0
		local SetPoint = uf.name.SetPoint
		uf.name.SetPoint = function(...) sets = sets + 1 return SetPoint(...) end
		for _ = 1, 10 do ns.PlateLayoutApply(real, ns.db.plateLayoutData.all) end
		Check(("a real plate (%s), nothing changed: its name left alone"):format(style), sets == 0, sets)
		Check(("a real plate (%s): still 80%%"):format(style), Near(Share(uf), 0.8), Share(uf))
	end
	classicNames = false
	live = wasLive
	ns.db.plateLayoutData = wasData
	C_NamePlate.GetNamePlateSize, _G.NamePlateSetupOptions = wasSize, wasOptions
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
