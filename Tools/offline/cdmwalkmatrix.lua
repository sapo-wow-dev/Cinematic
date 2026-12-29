-- The walk of the Cooldown Manager's icons, and the ready flash's 0.1 s look
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-28-cooldown-icon-walk.md):
--   python -I Tools/offline/run.py Tools/offline/cdmwalkmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cdmwalkmatrix.lua forever --base <ref>
-- The walk went through every icon's own parts, 3 deep, for the shown ones;
-- now it takes the bar's own list of icons in use and skips the hidden.
-- cdm-walk, each cell: whether one of a bar's three icons is visited, and how
--   many of the other two. pool: the bar's list as the game has it
--   (GetNextActive; EnumerateActive; none, an addon's own bar). icon: shown,
--   hidden (a tracked buff that's off you), released (handed back: hidden, out
--   of the list), respelled (another spell on it). all: hidden ones too.
-- cdm-flash-look, each cell: whether an icon left to the 0.1 s look (its
--   cooldown hidden from us, or no call of its own to hook) flashes as its
--   spell gets ready. joins: there from the start, or added later with its
--   own bar laid out, or with the other bar laid out after it too. other: the
--   other bar's icon, hooked or with no call to hook.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now = 100
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return true end
	C_Secrets = { ShouldSpellCooldownBeSecret = function() return true end }
end)
rawset(_G, "hooksecurefunc", function(object, name, post)
	if type(object) == "string" then object, name, post = _G, object, name end
	local old = object[name]
	object[name] = function(...) old(...) post(...) end
end)
local readyAt = {}
rawset(_G, "C_Spell", setmetatable({ GetSpellName = function(id) return "Spell" .. tostring(id) end,
	GetSpellCooldown = function(id)
		local at = readyAt[id]
		if at and now < at then return { startTime = at - 20, duration = 20 } end
		return { startTime = 0, duration = 0 }
	end }, { __index = function() return function() end end }))
local db = ns.db
for _, start in ipairs({ "handleCooldowns", ns.CDM_TABS.essential, ns.CDM_TABS.utility }) do
	local switch = start
	while switch do db[switch] = true switch = ns.PageSwitchOf(switch) end
end
db.cooldownFlash = true

-- Two bars, each with its list in use and its parts.
local icons, viewers = {}, {}
for _, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer" }) do
	local viewer = CreateFrame("Frame", name)
	viewer:Show()
	viewer.Layout = function() end
	icons[name], viewers[name] = {}, viewer
	viewer.GetChildren = function()
		local all = {}
		for _, icon in ipairs(icons[name]) do all[#all + 1] = icon end
		for _, icon in ipairs(icons[name].released or {}) do all[#all + 1] = icon end
		return unpack(all)
	end
	ns.managed[#ns.managed + 1] = { frame = viewer, name = name, group = "cooldowns", alpha = 1, baseAlpha = 1 }
end
local POOLS = {
	next = function(name)
		return { GetNextActive = function(_, previous)
			local list = icons[name]
			if previous == nil then return list[1] end
			for i, icon in ipairs(list) do if icon == previous then return list[i + 1] end end
		end }
	end,
	enumerate = function(name)
		return { EnumerateActive = function()
			local i = 0
			return function() i = i + 1 return icons[name][i] end
		end }
	end,
	none = function() end,
}
local function Pools(kind)
	for name, viewer in pairs(viewers) do viewer.itemFramePool = POOLS[kind](name) end
end
local spell = 70000
local function Icon(hookable)
	spell = spell + 1
	local icon = CreateFrame("Frame")
	icon.id = spell
	icon.GetSpellID = function(self) return self.id end
	icon.HasVisualDataSource_Charges = function() return false end
	-- (Its own parts, as the game's: a swipe, a picture's frame with a text's.)
	local swipe, inner, deeper = CreateFrame("Frame"), CreateFrame("Frame"), CreateFrame("Frame")
	swipe.GetObjectType = function() return "Cooldown" end
	swipe:Show()
	swipe.GetCooldownTimes = function() -- (what the look reads, the spell's own hidden: a 20 s one, in ms)
		local at = readyAt[icon.id]
		if not at then return 0, 0 end
		return (at - 20) * 1000, 20000
	end
	icon.GetChildren = function() return swipe, inner end
	inner.GetChildren = function() return deeper end
	icon:Show()
	if hookable then
		icon.RefreshData = function(self)
			local at = readyAt[self.id]
			self.isOnActualCooldown, self.wasSetFromAura = at ~= nil and now < at, true
			self.cooldownStartTime, self.cooldownDuration = 0, 0
		end
	else
		icon.RefreshData = false
	end
	return icon
end
local E, U = "EssentialCooldownViewer", "UtilityCooldownViewer"

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "cdm-walk",
	fixed = { client = client },
	dims = {
		{ "pool", { "next", "enumerate", "none" } },
		{ "icon", { "shown", "hidden", "released", "respelled" } },
		{ "all", { "no", "yes" } },
	},
	cell = function(c)
		Pools(c.pool)
		local a, b, d = Icon(true), Icon(true), Icon(true)
		icons[E], icons[U] = { a, b, d }, {}
		local want = b.id
		ns.EachCooldownIcon(function() end, true)
		if c.icon == "hidden" then b:Hide() end
		if c.icon == "released" then
			b:Hide()
			icons[E] = { a, d, released = { b } }
		end
		if c.icon == "respelled" then b.id = b.id + 5000 want = b.id end
		local seen, others = 0, 0
		ns.EachCooldownIcon(function(icon, id, bar)
			if bar ~= E then others = others + 100 end
			if icon == b then seen = seen + (id == want and 1 or 10) else others = others + 1 end
		end, c.all == "yes" or nil)
		return ("%s, others %d"):format(seen == 1 and "visited" or seen == 0 and "not visited" or "wrong " .. seen, others)
	end,
	pins = {
		{ "", "visited, others 2" },
		{ "icon=hidden all=no", "not visited, others 2" },
		{ "icon=released", "not visited, others 2" },
		-- (No list to say which are in use: every one of its parts, as asked.)
		{ "icon=released pool=none all=yes", "visited, others 2" },
	},
})

-- (The flash's own table, for its look: ns.WakeCooldownFlash's upvalue.)
local ready
for i = 1, 20 do
	local name, value = debug.getupvalue(ns.WakeCooldownFlash, i)
	if name == "ready" then ready = value end
end
ns.CooldownViewersShown = function() return true end
Matrix.Run({
	name = "cdm-flash-look",
	fixed = { client = client },
	dims = {
		{ "icon", { "hooked", "nocall" } },
		{ "joins", { "start", "ownbar", "thenother" } },
		{ "other", { "hooked", "nocall" } },
		{ "shown", { "yes", "no" } },
	},
	cell = function(c)
		now = now + 1000
		Pools("next")
		icons[E], icons[U] = {}, {}
		db.cooldownFlashReady = {}
		local other = Icon(c.other == "hooked")
		icons[U] = { other }
		local icon = Icon(c.icon == "hooked")
		db.cooldownFlashReady = { [other.id] = true, [icon.id] = true }
		if c.joins == "start" then icons[E] = { icon } end
		ns.WakeCooldownFlash()
		if c.joins ~= "start" then
			icons[E] = { icon }
			viewers[E]:Layout()
		end
		if c.joins == "thenother" then viewers[U]:Layout() end
		readyAt[icon.id], readyAt[other.id] = now + 3, now + 5
		local mine, theirs
		local started = now
		if icon.RefreshData then icon:RefreshData() end
		if other.RefreshData then other:RefreshData() end
		if c.shown == "no" then icon:Hide() end
		for step = 1, 70 do
			now = started + step / 10
			ready.LookAll()
			if not mine and ns.CooldownIconFlashing(icon) then mine = math.floor(now - started) end
			if not theirs and ns.CooldownIconFlashing(other) then theirs = math.floor(now - started) end
		end
		return ("%s, other %s"):format(mine and mine .. " s" or "none", theirs and theirs .. " s" or "none")
	end,
	pins = {
		{ "", "3 s, other 5 s" },
		{ "shown=no", "none, other 5 s" },
	},
})
-- luacheck: pop
