-- Close the gaps: a cooldown bar's Layout hook (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-17-cooldown-bar-layout-hook.md):
--   python -I Tools/offline/run.py Tools/offline/cdmbarlayoutmatrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cdmbarlayoutmatrix.lua --base <ref>
-- (Both clients run the same Frames.lua code for the bars: retail's stand-in.)
-- Three stand-in bars (Essential, Utility, tracked buffs) of four icons, one
-- faded icon in the first two, centered by the ready pass. Then a change the
-- game makes while it lays bars out (an icon leaves the Utility bar's pool, or
-- the Essential bar's, or nothing changes) and the game lays out some bars:
-- one bar's Layout, or all three one after another (a target change). Each
-- cell: every bar's icons' places (x) once they have slid to rest.
local now = 100
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("retail", nil, function(wow)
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

local BARS = { Essential = "EssentialCooldownViewer", Utility = "UtilityCooldownViewer", Buffs = "BuffIconCooldownViewer" }
local ORDER = { "Essential", "Utility", "Buffs" }
local viewers = {}
for _, short in ipairs(ORDER) do
	local name = BARS[short]
	local viewer = CreateFrame("Frame", name)
	viewer:Show()
	viewer.Layout = function() end
	viewers[short] = viewer
	ns.managed[#ns.managed + 1] = { frame = viewer, name = name, group = "cooldowns", alpha = 1, baseAlpha = 1 }
end
for _, group in pairs(ns.COOLDOWN_CENTER_BARS) do db.cooldownGroupDefaults[group] = { center = true } end
_G.EditModeManagerFrame = { IsEditModeActive = function() return false end }

local nextId = 2000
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
local function Rest() for _ = 1, 40 do pcall(ns.SlideCooldownIcons, 10) end end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "cdm-bar-layout-hook",
	fixed = {},
	dims = {
		{ "fire", { "essential", "utility", "buffs", "all" } },
		{ "change", { "none", "utility-drop", "essential-drop" } },
	},
	cell = function(c)
		local bars = {}
		for _, short in ipairs(ORDER) do
			local icons = {}
			for i = 1, 4 do
				nextId = nextId + 1
				icons[i] = Placed(viewers[short], i, nextId)
				db.cooldownAlwaysShow[nextId] = true
				if i == 2 and short ~= "Buffs" then ns.SetCooldownCell("spell", nextId, g1.id, "never") end
			end
			bars[short] = icons
			local pool = {}
			function pool.GetNextActive(_, previous)
				local list = bars[short]
				if previous == nil then return list[1] end
				for i, item in ipairs(list) do
					if item == previous then return list[i + 1] end
				end
			end
			viewers[short].itemFramePool = pool
			viewers[short].GetChildren = function() return unpack(bars[short]) end
		end
		ns.perfOld = nil
		ns.CooldownRuleFactsStale()
		for _ = 1, 3 do
			now = now + 1
			ns.readyPace.due = true
			pcall(ns.UpdateReadyOnly, 0.1)
		end
		Rest()
		if c.change == "utility-drop" then table.remove(bars.Utility, 3) end
		if c.change == "essential-drop" then table.remove(bars.Essential, 3) end
		if c.fire == "all" then
			for _, short in ipairs(ORDER) do viewers[short]:Layout() end
		else
			viewers[c.fire:sub(1, 1):upper() .. c.fire:sub(2)]:Layout()
		end
		Rest()
		local out = {}
		for _, short in ipairs(ORDER) do
			local xs = {}
			for _, icon in ipairs(bars[short]) do
				local _, _, _, x = icon:GetPoint()
				xs[#xs + 1] = ("%d"):format(x)
			end
			out[#out + 1] = short:sub(1, 1) .. ":" .. table.concat(xs, ",")
		end
		-- (The icon that left: where it ended up, if it is still put somewhere.)
		return table.concat(out, " ")
	end,
	pins = {
		-- (Nothing changed, any hook: the bars as the ready pass left them.)
		{ "", "E:20,140,60,100 U:20,140,60,100 B:0,40,80,120" },
		-- (An icon left a bar and that bar was laid out: its icons close the gap.)
		{ "change=utility-drop fire=utility", "E:20,140,60,100 U:20,100,60 B:0,40,80,120" },
		{ "change=utility-drop fire=all", "E:20,140,60,100 U:20,100,60 B:0,40,80,120" },
		{ "change=essential-drop fire=essential", "E:20,100,60 U:20,140,60,100 B:0,40,80,120" },
		{ "change=essential-drop fire=all", "E:20,100,60 U:20,140,60,100 B:0,40,80,120" },
		-- (An icon left a bar and only ANOTHER bar was laid out: that bar waits for its
		-- own Layout, which the game runs whenever an icon leaves it, or the next ready
		-- pass (every second at rest). The other bar's hook doesn't place it.)
		{ "change=utility-drop fire=essential", "E:20,140,60,100 U:20,140,100 B:0,40,80,120" },
		{ "change=utility-drop fire=buffs", "E:20,140,60,100 U:20,140,100 B:0,40,80,120" },
		{ "change=essential-drop fire=utility", "E:20,140,100 U:20,140,60,100 B:0,40,80,120" },
		{ "change=essential-drop fire=buffs", "E:20,140,100 U:20,140,60,100 B:0,40,80,120" },
	},
})
