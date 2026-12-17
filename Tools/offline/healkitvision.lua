-- Heal Vision on HealKit's frames (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/healkitvision.lua forever < /dev/null
-- Stand-ins of HealKit's holders (1x1 frames, a click button inside each, its
-- own `content` part in each button) with Support/HealKit.lua and the real
-- Heal Vision (Visions/HealVisionFrames.lua):
--   * Both (the default): each cell is faded whole by its member's health, its
--     `content` (HealKit's own range fade and opacity) left alone, a settings
--     stand-in (`fake`) and the extra frames (target...) never picked up;
--   * Ours: no cell touched, put back to full; Theirs: none, and Heal Vision
--     told to stand aside; Theirs with HealKit keeping the game's frames:
--     not aside;
--   * the mouse on a cell brings everyone up, off it they go again.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now, over = 100, nil
local timers, tickers = {}, {}
local cells, contents = {}, {}
local fake
local F = dofile("Tools/style-lab/frames.lua")
local all, ticking = {}, {}
local ns
ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function() return false end
	w.Methods.IsMouseOver = function(self) return self == over end
	w.Methods.SetAlpha = function(self, alpha) self._alpha = alpha end -- (the stand-in keeps no alpha)
	w.Methods.GetAlpha = function(self) return self._alpha or 1 end
	GetTime = function() return now end
	local make = CreateFrame
	CreateFrame = function(...)
		local frame = make(...)
		all[#all + 1] = frame
		return frame
	end
	InCombatLockdown = function() return false end
	IsInGroup = function() return true end
	IsInRaid = function() return false end
	UnitExists = function() return true end
	UnitIsConnected = function() return true end
	UnitIsDeadOrGhost = function() return false end
	UnitIsUnit = function(a, b) return a == b end
	UnitInRange = function() return true, true end
	UnitHealthPercent = function() return 0 end -- (full health: the curve's hidden end)
	UnitGroupRolesAssigned = function() return "DAMAGER" end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "HealKit" end)
	rawset(_G, "HealKitDB", { showFrames = "always", keepBlizzard = false })
	local anchor = CreateFrame("Frame", "HealKitAnchor", UIParent)
	anchor:SetSize(1, 1)
	for name, units in pairs({ HealKitParty = { "party1", "party2" }, HealKitPets = { "partypet1" },
		HealKitRaid = {}, HealKitRaidPets = {}, HealKitTarget = { "target" } }) do
		local holder = CreateFrame("Frame", name, anchor)
		holder:SetSize(1, 1)
		holder:Show()
		for i, unit in ipairs(units) do
			local cell = CreateFrame("Button", name .. i, holder)
			cell:SetSize(110, 54)
			cell.unit = unit
			cell:Show()
			local content = CreateFrame("Frame", nil, cell)
			content:SetAlpha(0.6) -- (HealKit's own range fade)
			cell.content = content
			cells[unit], contents[unit] = cell, content
		end
	end
	-- (Its settings window's stand-in: `fake`, in the party holder.)
	fake = CreateFrame("Button", "HealKitPreviewCell", _G.HealKitParty)
	fake.unit, fake.fake = "party3", true
	fake:Show()
end)

local db = ns.db
Screenshot = function() end
ns.IsCineModeOn = function() return false end
-- (Heal Vision's loop is an OnUpdate on its own frame: the ones set by waking it.)
local function FindLoop()
	local before = {}
	for _, frame in ipairs(all) do before[frame] = frame:GetScript("OnUpdate") end
	ns.ApplyHealVisionFrames()
	for _, frame in ipairs(all) do
		local fn = frame:GetScript("OnUpdate")
		if fn and fn ~= before[frame] then ticking[#ticking + 1] = frame end
	end
end

local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do pcall(due[i].fn) end
		for _, frame in ipairs(ticking) do pcall(frame:GetScript("OnUpdate"), frame, 0.1) end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				pcall(t.fn, t)
			end
		end
	end
end
local function Members() return ns.HealVisionMembers() end
local function Pick(pick)
	db.conflictPicks = db.conflictPicks or {}
	db.conflictPicks["HealKit:healVisionFrames"] = pick
	ns.ApplyHealVisionFrames()
end

db.handleHealVision, db.healVision = true, true
db.healVisionMinAlpha = 0
db.frameRules = db.frameRules or {}
db.frameRules.healVision = "not dead" -- (as healauras.lua does: its default says dungeon or raid)

-- Both: the default.
local row
for _, each in ipairs(ns.CONFLICTS) do
	if each.addon == "HealKit" and each.key == "healVisionFrames" then row = each end
end
Check("its Addon Conflicts row is in", row ~= nil)
Check("no Both-less row: Both is a pick", row and not row.noBoth)
Check("the default pick is Both", row and ns.ConflictPick(row) == "both", row and ns.ConflictPick(row))
FindLoop()
Check("Heal Vision's loop found", #ticking > 0, #ticking)
local list = Members()
local n = 0
for _ in pairs(list) do n = n + 1 end
Check("Both: the two party cells and the pet's picked up (the preview and the target's not)", n == 3, n)
Check("Both: a cell is a whole member without parts", list[cells.party1] and list[cells.party1].whole
	and list[cells.party1].cell and #list[cells.party1].parts == 0)
Check("Both: the settings stand-in left alone", list[fake] == nil)
Check("Both: the target frame left alone", list[cells.target] == nil)
Check("Both: a healthy member's cell faded out", cells.party1:GetAlpha() == 0, cells.party1:GetAlpha())
Check("Both: HealKit's own range fade on `content` untouched", contents.party1:GetAlpha() == 0.6,
	contents.party1:GetAlpha())
Check("Both: the target's frame at full", cells.target:GetAlpha() == 1)
Check("Both: Heal Vision doesn't stand aside", ns.FeatureYieldedTo("healVisionFrames") == nil)

-- The mouse on a cell: everyone up, off it gone again.
over = cells.party1
Advance(3)
Check("the mouse on a cell: its members up", cells.party2:GetAlpha() > 0.9, cells.party2:GetAlpha())
over = nil
Advance(4)
Check("off it: gone again", cells.party2:GetAlpha() == 0, cells.party2:GetAlpha())

-- Ours: the game's frames only.
Pick("ours")
n = 0
for _, member in pairs(Members()) do if member.cell then n = n + 1 end end
Check("Ours: no cell picked up", n == 0, n)
Check("Ours: the cell put back to full", cells.party1:GetAlpha() == 1, cells.party1:GetAlpha())
Check("Ours: Heal Vision doesn't stand aside", ns.FeatureYieldedTo("healVisionFrames") == nil)

-- Theirs: none.
Pick("theirs")
Check("Theirs: no cell picked up", next(Members()) == nil)
Check("Theirs: Heal Vision stands aside", ns.FeatureYieldedTo("healVisionFrames") == "HealKit")
_G.HealKitDB.keepBlizzard = true
Check("Theirs with the game's frames kept: not aside", ns.FeatureYieldedTo("healVisionFrames") == nil)
_G.HealKitDB.keepBlizzard = false

-- Back to Both.
Pick("both")
Check("Both again: faded", cells.party1:GetAlpha() == 0, cells.party1:GetAlpha())
-- Heal Vision off: everything back.
db.handleHealVision = false
ns.ApplyHealVisionFrames()
Check("Heal Vision off: the cell back to full", cells.party1:GetAlpha() == 1, cells.party1:GetAlpha())
Check("Heal Vision off: content still its own", contents.party1:GetAlpha() == 0.6, contents.party1:GetAlpha())

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
