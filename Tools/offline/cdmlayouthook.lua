-- Close the gaps: a bar's own Layout hook places only that bar (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/cdmlayouthook.lua < /dev/null
-- /perf 2026-12-17: a target change lays the Essential, Utility and tracked
-- buffs bars out one after another in a frame, and each Layout hook ran the
-- pass over all three bars: 3 x 3 bar walks, 0.4 to 1.3 ms each. Now a bar's
-- hook takes and places that bar only (ns.CenterCooldownIcons(name)). Checked
-- on three stand-in bars with one faded icon in two of them: the three hooks
-- leave every icon where three full passes leave it (the old way), each hook
-- walks its own bar only (3 walks, not 9), an icon that left a bar is put
-- back by its own bar's hook, and another bar's hook leaves it where it is.
-- PASS or FAIL.
local now = 100
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("retail", arg and arg[1], function(wow)
	GetTime = function() return now end
	InCombatLockdown = function() return true end
	hooksecurefunc = function(target, method, fn)
		if type(target) == "string" then target, method, fn = _G, target, method end
		local orig = target[method]
		if type(orig) ~= "function" then return end
		target[method] = function(...)
			local r = orig(...)
			fn(...)
			return r
		end
	end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
for _, start in ipairs({ "handleCooldowns", ns.CDM_TABS.essential, ns.CDM_TABS.utility, ns.CDM_TABS.buffs }) do
	local switch = start
	while switch do
		db[switch] = true
		switch = ns.PageSwitchOf(switch)
	end
end
local facts = { nocombat = false, combat = true, calm = false, dungeon = true }
ns.RuleFactsNow = function() return facts end
ns.CooldownRuleFactsStale()

local g1 = ns.AddCooldownGroup()
g1.places, g1.combat = { dungeon = true }, "in"
local BARS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer" }
local walks = {}
local viewers = {}
for _, name in ipairs(BARS) do
	local viewer = CreateFrame("Frame", name)
	viewer:Show()
	viewer.Layout = function() end
	viewers[name] = viewer
	ns.managed[#ns.managed + 1] = { frame = viewer, name = name, group = "cooldowns", alpha = 1, baseAlpha = 1 }
end
for _, group in pairs(ns.COOLDOWN_CENTER_BARS) do db.cooldownGroupDefaults[group] = { center = true } end
local editMode = _G.EditModeManagerFrame
_G.EditModeManagerFrame = { IsEditModeActive = function() return false end }

local nextId = 1000
local function Placed(viewer, i, id)
	local icon = CreateFrame("Frame")
	icon.GetSpellID = function() return id end
	icon:Show()
	icon.layoutIndex = i
	local pt = { "TOPLEFT", viewer, "TOPLEFT", (i - 1) * 40, 0 }
	icon.GetNumPoints = function() return 1 end
	icon.IsProtected = function() return false end
	icon.GetPoint = function() return pt[1], pt[2], pt[3], pt[4], pt[5] end
	icon.SetPoint = function(_, p, rel, rp, x, y) pt = { p, rel, rp, x, y } end
	icon.alpha = 1
	icon.SetAlpha = function(self, a) self.alpha = a end
	icon.GetAlpha = function(self) return self.alpha end
	return icon
end

-- One scenario: fresh icons, a full pass, the target change's three Layouts
-- (mode "new": each bar's hook; "old": a full pass for each, as before),
-- then the icons slid to rest. Returns where every icon is.
local function Run(mode, change)
	local bars = {}
	for _, name in ipairs(BARS) do
		local icons = {}
		for i = 1, 4 do
			nextId = nextId + 1
			icons[i] = Placed(viewers[name], i, nextId)
			db.cooldownAlwaysShow[nextId] = true -- (else the Utility bar's When ready fades them all)
			if i == 2 and name ~= "BuffIconCooldownViewer" then
				ns.SetCooldownCell("spell", nextId, g1.id, "never") -- (the gap to close)
			end
		end
		bars[name] = icons
		local pool = {}
		function pool.GetNextActive(_, previous)
			walks[name] = (walks[name] or 0) + 1
			local list = bars[name]
			if previous == nil then return list[1] end
			for i, item in ipairs(list) do
				if item == previous then return list[i + 1] end
			end
		end
		viewers[name].itemFramePool = pool
		viewers[name].GetChildren = function() return unpack(bars[name]) end
	end
	ns.perfOld = nil
	ns.CooldownRuleFactsStale()
	local pace = ns.readyPace
	for _ = 1, 3 do
		now = now + 1
		pace.due = true
		pcall(ns.UpdateReadyOnly, 0.1)
	end
	for _ = 1, 40 do pcall(ns.SlideCooldownIcons, 10) end
	-- (The target change.)
	if change then change(bars) end
	walks = {}
	for _, name in ipairs(BARS) do
		if mode == "new" then
			viewers[name]:Layout()
		else
			ns.CenterCooldownIcons()
		end
	end
	for _ = 1, 40 do pcall(ns.SlideCooldownIcons, 10) end
	local rows = {}
	for _, name in ipairs(BARS) do
		for i, icon in ipairs(bars[name]) do
			local _, _, _, x, y = icon:GetPoint()
			rows[#rows + 1] = ("%s%d@%.2f,%.2f"):format(name:sub(1, 3), i, x, y)
		end
	end
	return table.concat(rows, " "), bars
end

local oldRows = Run("old")
local oldWalks = (walks.EssentialCooldownViewer or 0) + (walks.UtilityCooldownViewer or 0) + (walks.BuffIconCooldownViewer or 0)
local newRows = Run("new")
local newWalks = (walks.EssentialCooldownViewer or 0) + (walks.UtilityCooldownViewer or 0) + (walks.BuffIconCooldownViewer or 0)
Check("three bar hooks leave every icon where three full passes leave it", newRows == oldRows,
	newRows ~= oldRows and (newRows .. " | old " .. oldRows) or nil)
do
	local game = {}
	for _, name in ipairs(BARS) do
		for i = 1, 4 do game[#game + 1] = ("%s%d@%.2f,0.00"):format(name:sub(1, 3), i, (i - 1) * 40) end
	end
	local moved = {}
	for _, name in ipairs(BARS) do
		moved[name] = false
		for i = 1, 4 do
			local at = ("%s%d@%.2f,0.00"):format(name:sub(1, 3), i, (i - 1) * 40)
			if not newRows:find(at, 1, true) then moved[name] = true end
		end
	end
	Check("the gaps are closed: icons moved off the game's places in Essential and Utility",
		moved.EssentialCooldownViewer and moved.UtilityCooldownViewer, newRows)
end
Check("each hook walks its own bar: fewer pool walks than three full passes", newWalks > 0 and newWalks < oldWalks,
	("%d walks, old %d"):format(newWalks, oldWalks))
Check("one walk of each bar's pool per hook", walks.EssentialCooldownViewer == walks.UtilityCooldownViewer
	and walks.UtilityCooldownViewer == walks.BuffIconCooldownViewer, ("%s/%s/%s"):format(tostring(walks.EssentialCooldownViewer),
	tostring(walks.UtilityCooldownViewer), tostring(walks.BuffIconCooldownViewer)))

-- An icon leaves the Utility bar (the game gave it up): its own bar's hook
-- puts it back where the game had it, and the same end as the full passes.
local function Drop(bars)
	local list = bars.UtilityCooldownViewer
	bars.dropped = table.remove(list, 3)
end
local oldDrop = Run("old", Drop)
local newDrop, newBars = Run("new", Drop)
Check("an icon left a bar: the same places as the full passes", newDrop == oldDrop,
	newDrop ~= oldDrop and (newDrop .. " | old " .. oldDrop) or nil)
local _, _, _, dx = newBars.dropped:GetPoint()
Check("and it is back at the game's place", dx == 80, dx)

-- Another bar's hook leaves a bar's icons alone.
do
	local _, bars = Run("none")
	local before = {}
	for i, icon in ipairs(bars.EssentialCooldownViewer) do local _, _, _, x = icon:GetPoint() before[i] = x end
	local sets = 0
	for _, icon in ipairs(bars.EssentialCooldownViewer) do
		local set = icon.SetPoint
		icon.SetPoint = function(...) sets = sets + 1 return set(...) end
	end
	viewers.UtilityCooldownViewer:Layout()
	local same = true
	for i, icon in ipairs(bars.EssentialCooldownViewer) do local _, _, _, x = icon:GetPoint() if x ~= before[i] then same = false end end
	Check("the Utility hook leaves the Essential icons where they are", same and sets == 0, sets)
end

-- The same bar laid out again and again in one frame, as at a pull (/perf 2026-12-29, fix card
-- Tools/audits/2026-12-29-bar-placed-once.md): the game sets every icon on its own place and calls Layout, six
-- times, one thing changed before the third. Placed each time (ns.perfOld.barRelaid) or once and then only on a
-- change: every icon must be in the same place right after, a pass later and slid to rest.
do
	local ESS = "EssentialCooldownViewer"
	local order -- (the game's places: list position -> icon)
	local function GameLays(bars, wide)
		order = bars[ESS]
		for i, icon in ipairs(order) do
			icon.layoutIndex = i
			icon:SetPoint("TOPLEFT", viewers[ESS], "TOPLEFT", (i - 1) * (wide or 40), 0)
		end
		viewers[ESS]:Layout()
	end
	local CHANGES = {
		nothing = function() end,
		gone = function(bars) table.remove(bars[ESS], 3) end,
		new = function(bars)
			nextId = nextId + 1
			db.cooldownAlwaysShow[nextId] = true
			bars[ESS][5] = Placed(viewers[ESS], 5, nextId)
		end,
		swapped = function(bars) local l = bars[ESS] l[1], l[4] = l[4], l[1] end,
		hidden = function(bars) bars[ESS][4]:Hide() end,
		wider = function() return 50 end,
		edit = function() _G.EditModeManagerFrame.open = true end,
		reused = function(bars) bars[ESS][3].cooldownID = 77 end,
	}
	_G.EditModeManagerFrame = { IsEditModeActive = function(self) return self and self.open or false end }
	local function Rounds(change, old)
		local _, bars = Run("new")
		if old then ns.perfOld = { barRelaid = true } end
		now = now + 1
		local out, wide = {}, nil
		local function Look()
			local row = {}
			for i = 1, 5 do
				local icon = bars[ESS][i]
				if icon then local _, _, _, x = icon:GetPoint() row[#row + 1] = ("%.1f"):format(x) end
			end
			out[#out + 1] = table.concat(row, ",")
		end
		walks = {}
		local runs, skipped = 0, 0
		if ns.CooldownLaidCounts then runs, skipped = ns.CooldownLaidCounts() end
		for i = 1, 6 do
			if i == 3 then wide = CHANGES[change](bars) end
			GameLays(bars, wide)
			Look()
		end
		local r, s = 0, 0
		if ns.CooldownLaidCounts then r, s = ns.CooldownLaidCounts() end
		now = now + 0.1
		ns.CenterCooldownIcons()
		Look()
		for _ = 1, 40 do pcall(ns.SlideCooldownIcons, 10) end
		Look()
		_G.EditModeManagerFrame.open = false
		ns.perfOld = nil
		return table.concat(out, " | "), r - runs, s - skipped
	end
	local names = {}
	for name in pairs(CHANGES) do names[#names + 1] = name end
	table.sort(names)
	for _, change in ipairs(names) do
		local was, _, oldSkips = Rounds(change, true)
		local is, runs, skips = Rounds(change, false)
		Check(("six layouts in a frame, %s: every icon as when placed each time"):format(change), was == is,
			was ~= is and (is .. "   OLD " .. was) or is)
		Check(("%s: placed %d times, left %d"):format(change, runs, skips), oldSkips == 0
			and (change == "edit" or runs == (change == "nothing" and 1 or 2) and skips == 6 - runs))
	end
	-- (The next frame: placed again, whatever the last one had.)
	local _, bars = Run("new")
	now = now + 1
	GameLays(bars)
	now = now + 0.02
	local runs = ns.CooldownLaidCounts()
	GameLays(bars)
	Check("a layout in the next frame places the bar again", ns.CooldownLaidCounts() == runs + 1)
end

_G.EditModeManagerFrame = editMode
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
