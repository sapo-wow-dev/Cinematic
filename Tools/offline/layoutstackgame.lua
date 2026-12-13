-- The game's bottom stack and bars, for layoutstackmatrix.lua and layoutstackkit.lua (not a check itself): its
-- placing as the game's own code does it (UIParentPanelManager.lua's ManageBottomFrameContainer, EditModeUtil.lua's
-- count, ManagedFrameSystem.lua's order), the sizes as measured in game (queues qe0e0, qeb51). Returns Game(opts):
-- a login with our addon on it.
-- luacheck: push ignore 111 112 113 121 122 212 431
local W, H = 1920, 1200 -- (UIParent as measured: 1920x1200, 1 unit a pixel)
local NAMES = { [0] = { [1] = "MainActionBar", [2] = "MultiBarBottomLeft", [3] = "MultiBarBottomRight", [11] = "StanceBar",
	[12] = "PetActionBar", [13] = "PossessActionBar" } }

-- One login with a stand-in game. opts: client, db (the Shoulder Cam's), locked (the stack protected), container
-- (false: none), placedFirst (Edit Mode placed it before our file), toc, saved (the saved variables), setup(g, F)
-- (more of the game, before our files), loose (frames that answer any call).
local function Game(opts)
	opts = opts or {}
	local g = { fight = false, locked = opts.locked, writes = 0, blocked = 0, cdm = true, swing = true, frames = {}, uiUp = true }
	local mades = {}
	local loose = opts.loose and { __index = function(_, key)
		for _, start in ipairs({ "^Get", "^Set", "^Is", "^Has", "^Hook", "^Register", "^Unregister", "^Show$", "^Hide$", "^Enable" }) do
			if type(key) == "string" and key:find(start) then return function() end end
		end
	end }
	local function Placed(name, width, height)
		local f = { w = width, h = height, up = true, points = {}, scale = 1, alpha = 1 }
		function f.GetName() return name end
		function f.ClearAllPoints(self) self.points = {} end
		function f.SetPoint(self, point, to, toPoint, x, y)
			for i, p in ipairs(self.points) do if p[1] == point then table.remove(self.points, i) break end end
			self.points[#self.points + 1] = { point, to or UIParent, toPoint or point, x or 0, y or 0 }
		end
		function f.GetNumPoints(self) return #self.points end
		function f.GetPoint(self, i) return unpack(self.points[i or 1] or {}) end
		function f.Edges(self)
			local p = self.points[1]
			if not p then return nil end
			local l, b, r, t = 0, 0, W, H
			if p[2] ~= UIParent then l, b, r, t = p[2]:Edges() end
			if not l then return nil end
			local function At(where, left, bottom, right, top)
				return where:find("LEFT") and left or where:find("RIGHT") and right or (left + right) / 2,
					where:find("TOP") and top or where:find("BOTTOM") and bottom or (bottom + top) / 2
			end
			local x, y = At(p[3], l, b, r, t)
			local ox, oy = At(p[1], 0, 0, self.w, self.h)
			x, y = x + p[4] - ox, y + p[5] - oy
			return x, y, x + self.w, y + self.h
		end
		function f.GetRect(self) local l, b = self:Edges() if l then return l, b, self.w, self.h end end
		function f.IsShown(self) return self.up end
		function f.IsVisible(self) return self.up and g.uiUp and not self.away end
		function f.GetEffectiveScale() return 1 end
		function f.GetScale() return 1 end
		function f.GetWidth(self) return self.w end
		function f.GetHeight(self) return self.h end
		function f.HookScript(self, what, fn) self[what] = fn end -- (one each: ours)
		function f.Turn(self, up) -- (shown or hidden, as the game does it: its script runs)
			if self.up == up then return end
			self.up = up
			local fn = self[up and "OnShow" or "OnHide"]
			if fn then fn(self) end
		end
		function f.IsProtected() return false end
		function f.GetEffectiveAlpha(self) return self.alpha end
		function f.IsInDefaultPosition(self) return self.default == true end
		mades[name], g.frames[name] = f, f
		if loose then setmetatable(f, loose) end
		return f
	end
	local stack = Placed("BottomManagedFrameContainer", 573, 1)
	stack.default = nil
	function stack.IsProtected() return g.locked or false, false end
	local rect = stack.GetRect
	function stack.GetRect(self) if not (loose and self.empty) then return rect(self) end end -- (the kit: nothing in it, no size, run q3d97)
	local set = stack.SetPoint
	function stack.SetPoint(self, ...)
		if g.fight and g.locked and not g.secure then g.blocked = g.blocked + 1 return end -- (the game's refusal)
		if not g.secure then g.writes = g.writes + 1 end
		return set(self, ...)
	end
	Placed("MainActionBar", 562, 45) Placed("MultiBarBottomLeft", 562, 45) Placed("MultiBarBottomRight", 280, 92)
	Placed("StanceBar", 160, 30).up = false
	Placed("PetActionBar", 318, 30).up = false
	Placed("PossessActionBar", 62, 30).up = false
	Placed("MultiCastActionBarFrame", 230, 38).up = false
	-- (Its frame 230 wide, its buttons 30, 8 apart, as MultiCastActionBarFrame.xml and .lua place them.)
	Placed("MultiCastSummonSpellButton", 30, 30)
	for i = 1, 4 do Placed("MultiCastSlotButton" .. i, 30, 30) end
	Placed("MultiCastRecallSpellButton", 30, 30)
	function g.Totems(slots, calls) -- the totems known, and with the call and recall buttons or not
		local F = g.frames
		local at = 3
		for _, name in ipairs({ "MultiCastSummonSpellButton", "MultiCastSlotButton1", "MultiCastSlotButton2", "MultiCastSlotButton3",
			"MultiCastSlotButton4", "MultiCastRecallSpellButton" }) do
			local f, slot = F[name], tonumber(name:match("SlotButton(%d)"))
			f.up = slot and slot <= slots or not slot and calls or false
			if f.up then
				f:ClearAllPoints()
				f:SetPoint("BOTTOMLEFT", F.MultiCastActionBarFrame, "BOTTOMLEFT", at, 3)
				g.totemsEnd, at = at + 30, at + 38
			end
		end
		if MultiCastActionBarFrame_Update then MultiCastActionBarFrame_Update() end
	end
	g.Totems(3, true)
	Placed("OverrideActionBar", 900, 90).up = false
	Placed("MicroMenuContainer", 250, 40)
	-- (The stack's, bottom up, as measured in qe0e0 and qcd00: 58, 50, 40, 30 and 6 lower, then the cast bar 8 over its slot.)
	local ORDER = { "UtilityCooldownViewer", "EssentialCooldownViewer", "BuffIconCooldownViewer", "SwingTimerMainHandFrame",
		"PlayerCastingBarFrame" }
	Placed("UtilityCooldownViewer", 98, 58) Placed("EssentialCooldownViewer", 98, 50)
	Placed("BuffIconCooldownViewer", 98, 40) Placed("SwingTimerMainHandFrame", 426, 30).pad = -6
	Placed("PlayerCastingBarFrame", 208, 11).pad = 8
	for _, name in ipairs(ORDER) do g.frames[name].default = true end
	local F = g.frames

	function g.Layout() -- VerticalLayoutFrame: the shown ones from the bottom, 10 apart
		local at = 0
		for _, name in ipairs(ORDER) do
			local f = F[name]
			if f.up and f.default then
				f:ClearAllPoints()
				f:SetPoint("BOTTOM", stack, "BOTTOM", 0, at + (f.pad or 0))
				at = at + f.h + (f.pad or 0) + 10
			end
		end
		stack.h = math.max(1, at - 10)
		stack.empty = at == 0
	end
	function g.Count()
		for _, name in ipairs({ "OverrideActionBar", "MultiBarBottomLeft", "MicroMenuContainer" }) do
			local f = F[name]
			if f:IsVisible() and (name == "OverrideActionBar" or f.default) then
				return math.abs(select(5, f:GetPoint(1)) or 0) + f.h
			end
		end
		return 0
	end
	function g.Manage()
		local height = g.Count()
		g.secure = true
		stack:ClearAllPoints()
		g.secure = false
		g.gameSets = true
		stack.SetPoint(stack, "BOTTOM", UIParent, "BOTTOM", 0, height > 0 and height + 35 or 35)
		g.Layout()
	end
	-- (The game's own set: allowed in a fight; a hook of ours after it isn't.)
	local inner = stack.SetPoint
	function stack.SetPoint(self, ...)
		if g.gameSets then
			g.gameSets, g.secure = false, true
			inner(self, ...)
			g.secure = false
			return
		end
		return inner(self, ...)
	end
	local manager = { layoutInfo = nil }
	function manager.IsShown() return g.editOpen == true end
	function manager.HookScript() end
	g.manager = manager

	local ns, wow = dofile("Tools/offline/load.lua")(opts.client or "forever", opts.toc, function()
		local saved = opts.saved or {}
		CinematicDB = saved.db or { profileChosen = true, cinematicLayoutV1 = true, editModeLayout = "" }
		CinematicCharDB = saved.char or {}
		for k, v in pairs(opts.db or {}) do CinematicDB[k] = v end
		hooksecurefunc = function(a, b, c)
			if type(a) == "string" then a, b, c = _G, a, b end
			local orig = a[b]
			if type(orig) ~= "function" then return end
			a[b] = function(...)
				local out = { orig(...) }
				c(...)
				return unpack(out)
			end
		end
		for name, f in pairs(mades) do rawset(_G, name, f) end
		if opts.container == false then rawset(_G, "BottomManagedFrameContainer", false) end
		rawset(_G, "EditModeManagerFrame", manager)
		InCombatLockdown = function() return g.fight end
		MultiCastActionBarFrame_Update = function() end
		Enum.CooldownViewerVisibleSetting = { Always = 0, InCombat = 1, Hidden = 2 }
		local bool = GetCVarBool
		GetCVarBool = function(name)
			if name == "cooldownViewerEnabled" then return g.cdm elseif name == "showSwingTimer" then return g.swing end
			return bool and bool(name)
		end
		rawset(UIParent, "GetWidth", function() return W end)
		rawset(UIParent, "GetHeight", function() return H end)
		rawset(UIParent, "GetEffectiveScale", function() return 1 end)
		rawset(UIParent, "IsVisible", function() return g.uiUp end)
		if opts.placedFirst then opts.placedFirst(g, stack) end
		if opts.setup then opts.setup(g, g.frames) end
	end)
	g.ns, g.wow, g.stack, g.manager = ns, wow, stack, manager
	-- A layout applied as the game does (layoutApplyInProgress: the stack placed once, at the end).
	local ours = { name = "Cinematic" }
	g.ours = ours
	function g.Apply(layout)
		g.layout = layout
		manager.layoutInfo = { activeLayout = 1, layouts = { { layoutName = layout.name, systems = {} } } }
		local design = g.ns.EDIT_MODE_LAYOUTS[g.ns.LAYOUT_NAME].design
		F.MainActionBar:ClearAllPoints() F.MainActionBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 4)
		F.MultiBarBottomLeft:ClearAllPoints() F.MultiBarBottomLeft:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 49)
		F.MultiBarBottomRight:ClearAllPoints() F.MultiBarBottomRight:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20, 300)
		for _, name in ipairs({ "StanceBar", "PetActionBar", "PossessActionBar", "MultiCastActionBarFrame" }) do
			F[name]:ClearAllPoints() F[name]:SetPoint("BOTTOMLEFT", F.MultiBarBottomLeft, "TOPLEFT", 0, 4)
		end
		F.OverrideActionBar:ClearAllPoints() F.OverrideActionBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
		F.MicroMenuContainer:ClearAllPoints()
		F.MicroMenuContainer:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -2, 2)
		F.MainActionBar.default, F.MultiBarBottomLeft.default, F.MultiBarBottomRight.default = true, true, true
		F.MicroMenuContainer.default = true
		for _, name in ipairs(ORDER) do F[name].default, F[name].ignoreFramePositionManager = true, nil end
		if layout.design ~= false and (layout == ours or layout.design) then
			for _, row in ipairs(design) do
				local name = NAMES[row[1]] and NAMES[row[1]][row[2]] or row[1] == 25 and "MultiCastActionBarFrame"
					or row[1] == 13 and "MicroMenuContainer"
				if name and not (layout.bar2 == "game" and name == "MultiBarBottomLeft") then
					F[name]:ClearAllPoints()
					F[name]:SetPoint(row[3], row[4] == "UIParent" and UIParent or F[row[4]], row[5], row[6], row[7])
					F[name].default = false
				end
			end
		end
		for name, place in pairs(layout.moved or {}) do
			F[name].default, F[name].ignoreFramePositionManager = false, true
			F[name]:ClearAllPoints()
			F[name]:SetPoint(unpack(place))
		end
		g.Manage()
	end
	function g.Settings(cdm, swing)
		g.cdm, g.swing = cdm, swing
		for _, name in ipairs({ "UtilityCooldownViewer", "EssentialCooldownViewer", "BuffIconCooldownViewer" }) do F[name]:Turn(cdm) end
		F.SwingTimerMainHandFrame:Turn(swing)
		g.Layout() -- (a managed frame shown or hidden: laid out again, the stack not placed)
	end
	function g.Bottom() return (select(2, stack:GetRect())) end
	function g.Cast() local _, b = F.PlayerCastingBarFrame:GetRect() return b end
	function g.Bar(name, up, width)
		F[name].up = up
		if width then F[name].w = width end
		g.Manage()
	end
	return g
end
-- luacheck: pop
return Game
