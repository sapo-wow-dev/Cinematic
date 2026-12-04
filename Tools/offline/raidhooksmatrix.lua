-- The raid frames' hooks with Raid Style and Interface Recolor off (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-11-25-raid-style-hooks.md):
--   python -I Tools/offline/run.py Tools/offline/raidhooksmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/raidhooksmatrix.lua forever --base <ref>
-- The game updates a party frame three times (CompactUnitFrame_UpdateName,
-- each hooked by Style/RaidStyle.lua). Enable Style, Raid Style and Interface
-- Recolor each on or off; the frame fresh, or dressed once with all on first.
-- Each cell: how many of the three updates ran our restyle (its name dressed).
-- The rule (page off = no cost): with neither page on, none, but one to put a
-- dressed frame back.
local client = arg and arg[1] or "forever"
local hooks = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	for _, name in ipairs({ "DefaultCompactUnitFrameSetup", "DefaultCompactMiniFrameSetup", "CompactUnitFrame_UpdateAll",
		"CompactUnitFrame_UpdateHealthColor", "CompactUnitFrame_UpdateName" }) do
		_G[name] = function() end
	end
	hooksecurefunc = function(a, b, c)
		if type(a) == "string" then
			hooks[a] = hooks[a] or {}
			table.insert(hooks[a], b)
		elseif type(a) == "table" and type(b) == "string" and type(c) == "function" then
			local old = a[b]
			a[b] = function(...)
				local r = { old(...) }
				c(...)
				return unpack(r)
			end
		end
	end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db

local frame = wow.CreateFrame("Button", "CompactPartyFrameMember1")
frame.unit, frame.displayedUnit = "party1", "party1"
frame.healthBar = wow.CreateFrame("StatusBar", nil, frame)
frame.name = frame:CreateFontString()
frame.background = frame:CreateTexture()
local work = 0
local DressName = ns.UnitStyleDressName
ns.UnitStyleDressName = function(...)
	work = work + 1
	return DressName(...)
end
local function Update()
	for _, fn in ipairs(hooks.CompactUnitFrame_UpdateName or {}) do pcall(fn, frame) end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "raid-style-hooks",
	fixed = { client = client },
	dims = {
		{ "general", { "on", "off" } },
		{ "raid", { "on", "off" } },
		{ "recolor", { "on", "off" } },
		{ "before", { "fresh", "dressed" } },
	},
	cell = function(c)
		if not hooks.CompactUnitFrame_UpdateName then return "no hook" end
		-- (Each cell from a frame put back: all off, updated till it's left be.)
		-- (Settings are cached, ns.SettingsGate: bumped after each change.)
		db.styleGeneral, db.rfStyle, db.irStyle = true, false, false
		ns.BumpSettings()
		for _ = 1, 3 do Update() end
		if c.before == "dressed" then
			db.rfStyle, db.irStyle = true, true
			ns.BumpSettings()
			Update()
		end
		db.styleGeneral, db.rfStyle, db.irStyle = c.general == "on", c.raid == "on", c.recolor == "on"
		ns.BumpSettings()
		work = 0
		for _ = 1, 3 do Update() end
		return ("restyled=%d"):format(work)
	end,
	pins = {
		-- (Expectation changed, OK'd by the user 2026-12-03: on but unchanged = off,
		-- Tools/inert-plan.md. The hooks are set only once a raid look isn't the
		-- game's or Recolor has a theme's ring; these states are all the game's
		-- look, theme "game": no hook. Were restyled=0, 1 (before=dressed) and 3
		-- (general=on with raid or recolor on). A changed look (rfTexture "flat")
		-- set first installs them, but then the recolor-only and dressed cells
		-- give 0, not the old 3 and 1: the put back now runs from the settings
		-- bump's refresh, and Recolor needs a theme's ring.)
		{ "", "no hook" },
	},
})

-- The game's health color set again as we left it (2026-12-03 idle keepers):
-- CompactUnitFrame_UpdateHealth calls CompactUnitFrame_UpdateHealthColor on
-- every health change, and each was a whole dress of the frame (~10 a second
-- solo at rest, /perf). Now one that leaves the bar's color as our last dress
-- left it does nothing; a color it changed is dressed again at once. Old
-- way: ns.perfOld.raidIdle. (A changed look first: the hooks go in then.)
do
	local fails = 0
	local function Check(name, ok, detail)
		if not ok then fails = fails + 1 end
		print((ok and "PASS " or "FAIL ") .. name .. " (" .. detail .. ")")
	end
	local bar = frame.healthBar
	local color = { 0, 1, 0 }
	bar.SetStatusBarColor = function(_, r, g, b) color[1], color[2], color[3] = r, g, b end
	bar.GetStatusBarColor = function() return color[1], color[2], color[3], 1 end
	db.styleGeneral, db.rfStyle, db.irStyle = true, true, false
	db.rfTexture = "flat"
	ns.BumpSettings()
	ns.RefreshRaidStyle()
	local function SetColor(times)
		work = 0
		for _ = 1, times do
			for _, fn in ipairs(hooks.CompactUnitFrame_UpdateHealthColor or {}) do pcall(fn, frame) end
		end
		return work
	end
	Check("the health color hook is in with a changed look", hooks.CompactUnitFrame_UpdateHealthColor ~= nil, "hooked")
	SetColor(1) -- (dressed once: what it left kept)
	ns.perfOld = { raidIdle = true }
	local old = SetColor(10)
	ns.perfOld = nil
	SetColor(1)
	local new = SetColor(10)
	Check("old way: each of the game's same health color sets dressed the frame", old == 10, old .. " of 10")
	Check("the same color set again as we left it: not dressed", new == 0, new .. " of 10")
	color[1], color[2], color[3] = 1, 0, 0 -- (the game's set changed it)
	Check("a color the game changed: dressed again", SetColor(1) == 1, "dressed")
	db.rfTexture, db.rfStyle = nil, false
	ns.BumpSettings()
	ns.RefreshRaidStyle()
	if fails > 0 then os.exit(1) end
end
