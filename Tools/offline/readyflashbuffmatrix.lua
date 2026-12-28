-- Flash on ready with the spell's own buff or totem up (fix card
-- Tools/audits/2026-12-28-ready-flash-buff.md; the audit kit's matrix):
--   python -I Tools/offline/run.py Tools/offline/readyflashbuffmatrix.lua [forever|retail] < /dev/null
-- The game puts the buff's times on the icon over the cooldown's while it's
-- up (Blizzard_CooldownViewer, CheckCacheCooldownValuesFromAura), its
-- isOnActualCooldown still the spell's. Each cell: when the icon first flashes
-- (s after the cast; the cooldown is 20 s), "none", or "look": left to the
-- 0.1 s look. buff: none, one of 60 s, one of 8 s, one with no end. came: with
-- the cast, or 2 s later. reset: the spell's cooldown reset at 5 s, or not.
-- told: the spell's own cooldown plain when asked, or hidden.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, told = 100, true
local cast, readyAt
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	C_Secrets = { ShouldSpellCooldownBeSecret = function() return not told end }
end)
rawset(_G, "hooksecurefunc", function(object, name, post)
	if type(object) == "string" then object, name, post = _G, object, name end
	local old = object[name]
	object[name] = function(...) old(...) post(...) end
end)
local timers = {}
rawset(C_Timer, "After", function(secs, fn) timers[#timers + 1] = { at = now + secs, fn = fn } end)
local function RunTimers()
	local due = {}
	for i = #timers, 1, -1 do
		if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
	end
	for _, t in ipairs(due) do t.fn() end
end
rawset(_G, "C_Spell", setmetatable({ GetSpellName = function(id) return "Spell" .. tostring(id) end,
	GetSpellCooldown = function()
		if cast and now < readyAt then return { startTime = cast, duration = readyAt - cast } end
		return { startTime = 0, duration = 0 }
	end }, { __index = function() return function() end end }))
local db = ns.db
for _, start in ipairs({ "handleCooldowns", ns.CDM_TABS.essential, ns.CDM_TABS.utility }) do
	local switch = start
	while switch do db[switch] = true switch = ns.PageSwitchOf(switch) end
end
local icons = {}
local viewer = CreateFrame("Frame", "EssentialCooldownViewer")
viewer:Show()
viewer.itemFramePool = { EnumerateActive = function()
	local i = 0
	return function() i = i + 1 return icons[i] end
end }
viewer.GetChildren = function() return unpack(icons) end
ns.managed[#ns.managed + 1] = { frame = viewer, name = "EssentialCooldownViewer", group = "cooldowns", alpha = 1, baseAlpha = 1 }
db.cooldownFlash = true

local LASTS = { long = 60, short = 8, endless = 0 }
local spell = 50000
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "readyflash-buff",
	fixed = { client = client },
	dims = {
		{ "buff", { "none", "long", "short", "endless" } },
		{ "came", { "cast", "later" } },
		{ "reset", { "no", "yes" } },
		{ "told", { "plain", "hidden" } },
	},
	cell = function(c)
		now, timers = now + 1000, {}
		spell = spell + 1
		told = c.told == "plain"
		cast, readyAt = nil, nil
		local icon = CreateFrame("Frame")
		local id = spell
		icon.GetSpellID = function() return id end
		icon.HasVisualDataSource_Charges = function() return false end
		icon:Show()
		icons = { icon }
		local buffAt, buffLasts
		-- (The game's own refresh, in its order: the spell's, then the buff's over it.)
		icon.RefreshData = function(self)
			local on = cast ~= nil and now < readyAt
			self.isOnActualCooldown, self.wasSetFromAura = on, false
			self.cooldownStartTime, self.cooldownDuration = on and cast or 0, on and readyAt - cast or 0
			if buffAt and (buffLasts == 0 or now < buffAt + buffLasts) then
				self.wasSetFromAura = true
				self.cooldownStartTime, self.cooldownDuration = buffLasts == 0 and 0 or buffAt, buffLasts
			end
		end
		db.cooldownFlashReady = { [id] = true }
		ns.WakeCooldownFlash()
		local before = ns.CooldownFlashUnhooked() -- (earlier cells' icons)
		cast, readyAt = now, now + 20
		local started = now
		local came = c.buff ~= "none" and (c.came == "cast" and 0 or 2) or nil
		if came == 0 then buffAt, buffLasts = now, LASTS[c.buff] end
		icon:RefreshData()
		local look = ns.CooldownFlashUnhooked() > before
		for step = 1, 700 do
			now = started + step / 10
			local t = step / 10
			RunTimers() -- (before the game's word of a buff's end, as at worst)
			if came == 2 and t == 2 then buffAt, buffLasts = now, LASTS[c.buff] icon:RefreshData() end
			if c.reset == "yes" and t == 5 then readyAt = now icon:RefreshData() end
			if buffAt and buffLasts > 0 and step == math.floor((buffAt - started + buffLasts) * 10 + 0.5) + 1 then
				icon:RefreshData()
			end
			if ns.CooldownFlashUnhooked() > before then look = true end
			if ns.CooldownIconFlashing(icon) then return ("%d s"):format(math.floor(t)) end
			if look then return "look" end
		end
		return "none"
	end,
	pins = {
		{ "", "20 s" },
		{ "reset=yes", "5 s" },
		-- (A buff up and the spell's own not told: the 0.1 s look.)
		{ "told=hidden buff=long", "look" },
		{ "told=hidden buff=short", "look" },
		{ "told=hidden buff=endless", "look" },
	},
})
-- luacheck: pop
