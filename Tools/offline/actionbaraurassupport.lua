-- ActionBar Auras support (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/actionbaraurassupport.lua forever < /dev/null
--   python -I Tools/offline/run.py Tools/offline/actionbaraurassupport.lua retail < /dev/null
--   ... forever without < /dev/null     (the addon not on: nothing of ours runs)
-- Support/ActionBarAuras.lua with Cinematic's real fades (Frames.lua's
-- ns.UpdateFrames) on a stand-in of the addon: its two holders, a slot per
-- button, its calls as it makes them. The bars fade by CineMode; the holders'
-- opacity and each slot are read every pass. How the game's own holders
-- answer is run qbc5f's (Tools/tests/actionbarauras.md). PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local without = arg and arg[2] == "without"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now, timers, holders, calls = 100, {}, {}, 0
local refuse = false
local function Holder(unit)
	local h = { unit = unit, slots = {}, alpha = 1 }
	h.IsForbidden = function() return false end
	h.GetParent = function() return nil end
	h.AddAuraSlot = function(self, key) self.slots[key] = false end
	h.SetAlpha = function(self, a)
		if refuse then error("refused", 0) end
		self.alpha = a
	end
	h.SetAuraSlotEnabled = function(self, key, on)
		if refuse then error("refused", 0) end
		calls = calls + 1
		self.slots[key] = on
	end
	holders[#holders + 1] = h
	return h
end
local player, target = Holder("player"), Holder("target")
local F = dofile("Tools/style-lab/frames.lua")
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end -- (the stub says yes)
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	EnumerateFrames = function(after)
		if not after then return holders[1] end
		for i, h in ipairs(holders) do if h == after then return holders[i + 1] end end
	end
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "ActionBarAuras" and not without end)
	local function Bar(name, prefix)
		local bar = CreateFrame("Frame", name, UIParent)
		bar:SetSize(540, 44)
		bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 12)
		bar.CinematicDrift = false
		for i = 1, 12 do CreateFrame("Button", prefix .. i, bar) end
	end
	Bar("MainMenuBar", "ActionButton")
	Bar("MultiBarBottomLeft", "MultiBarBottomLeftButton")
	Bar("MultiBarBottomRight", "MultiBarBottomRightButton")
	CreateFrame("Button", "SomeOtherBarButton1", CreateFrame("Frame", "SomeOtherBar", UIParent))
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
rawset(_G, "ChatFrame1", nil)
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end

if without then
	Check("the addon not on: no hook in the fades", ns.EntryDrawn == nil)
	Check("its holders left alone", rawget(player, "SetAuraSlotEnabled") ~= nil and player.alpha == 1)
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
	os.exit(fails == 0 and 0 or 1)
end
Check("setup ran (the fades tell it)", ns.EntryDrawn ~= nil)

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.cineShow = db.cineShow or {}
db.hiddenAlpha = 0
local function Rows(main, left, right)
	db.cineShow.mainbar, db.cineShow.bottomleft, db.cineShow.bottomright = main, left, right
	ns.BumpSettings()
end
Rows(false, false, false)
ns.BuildManagedList()

local most = 0 -- (the most slots switched by us in one frame)
local function Frame(cine)
	now = now + 0.05
	local due = timers
	timers = {}
	local before = calls
	for _, fn in ipairs(due) do
		local fine, why = pcall(fn)
		if not fine and tostring(why):find("ActionBarAuras") then Check("no error in the support", false, why) end
	end
	most = math.max(most, calls - before)
	ns.UpdateFrames(cine, 0.05)
end
local function Run(cine, seconds) for _ = 1, seconds / 0.05 do Frame(cine) end end

-- The addon: a slot per button in each holder, then its update.
local wanted = {} -- button -> on? (yours; the target's: off, no target)
local all = { "SomeOtherBarButton1" }
for i = 1, 12 do
	for _, prefix in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton" }) do
		all[#all + 1] = prefix .. i
		wanted[prefix .. i] = i ~= 12 -- (an empty slot on each bar)
	end
end
local function AddonUpdate()
	for _, name in ipairs(all) do
		player:SetAuraSlotEnabled(name, wanted[name] or false)
		target:SetAuraSlotEnabled(name, false)
	end
end
for _, name in ipairs(all) do player:AddAuraSlot(name) target:AddAuraSlot(name) end
AddonUpdate()
Run(false, 1)
local function On(prefix)
	local n = 0
	for i = 1, 12 do if player.slots[prefix .. i] then n = n + 1 end end
	return n
end
local function Slots() return ("%d %d %d"):format(On("ActionButton"), On("MultiBarBottomLeftButton"), On("MultiBarBottomRightButton")) end
Check("bars up: holders at full, every wanted slot on", player.alpha == 1 and target.alpha == 1 and Slots() == "11 11 11", Slots())

-- 1 Every bar fades together: the holders' opacity goes with them, no switch.
local was, between = calls, false
for _ = 1, 100 do
	Frame(true)
	local bar = _G.MainMenuBar:GetAlpha()
	if bar > 0.1 and bar < 0.9 then
		between = between or math.abs(player.alpha - bar) < 0.01
		if math.abs(player.alpha - bar) >= 0.01 then Check("fading: the squares at the bar's opacity", false, player.alpha .. " / " .. bar) end
	end
end
Check("CineMode: every bar gone, the squares with them", player.alpha == 0 and target.alpha == 0, player.alpha)
Check("half way: the squares at the bar's own opacity", between)
Check("all together: not one slot switched", calls == was, calls - was)
Run(false, 5)
Check("CineMode off: back at full", player.alpha == 1 and target.alpha == 1 and Slots() == "11 11 11", Slots())

-- 2 One bar stays up: its squares stay, the others' go.
Rows(false, true, false)
Run(true, 5)
Check("bar 2 up, 1 and 3 hidden: only bar 2's squares", player.alpha == 1 and Slots() == "0 11 0", Slots())
Check("spread out: 12 slots a frame at most", most > 0 and most <= 12, most)
AddonUpdate()
Check("the addon's update brings no hidden square back", Slots() == "0 11 0", Slots())
was = calls
Run(true, 2)
Check("at rest: nothing switched again", calls == was, calls - was)
-- (What it asks for while hidden is what comes back.)
wanted.ActionButton3, wanted.ActionButton12 = false, true
AddonUpdate()
Run(false, 5)
Check("back: what the addon last asked for", Slots() == "11 11 11" and player.slots.ActionButton3 == false
	and player.slots.ActionButton12 == true, Slots())

-- 3 From mixed to all hidden and back up together.
Rows(false, true, false)
Run(true, 5)
Rows(false, false, false)
Run(true, 5)
Check("then bar 2 goes too: the squares gone", player.alpha == 0, player.alpha)
Run(false, 5)
Check("all back", player.alpha == 1 and Slots() == "11 11 11", Slots())

-- 4 A button on a bar Cinematic doesn't fade: always up.
wanted.SomeOtherBarButton1 = true
AddonUpdate()
Run(true, 5)
Check("a bar of no row stays up, the hidden bars' squares go", player.alpha == 1 and player.slots.SomeOtherBarButton1
	and Slots() == "0 0 0", Slots())
wanted.SomeOtherBarButton1 = false
AddonUpdate()
Run(true, 1)
Check("nothing wanted there any more: gone with the bars", player.alpha == 0, player.alpha)
Run(false, 5)

-- 5 The game refusing a switch: no error out of the fades, put right later.
Rows(false, true, false)
refuse = true
local ok, err = pcall(Run, true, 5)
Check("a refused switch breaks nothing", ok and player.alpha == 1, err)
refuse = false
Run(false, 5)
AddonUpdate()
Check("and the squares are right after", Slots() == "11 11 11", Slots())

Rows(false, false, false)
refuse = true
ok, err = pcall(Run, true, 0.5)
Check("the holders' opacity refused: the bars still fade", ok and _G.MainMenuBar:GetAlpha() < 1 and player.alpha == 1, err)
refuse = false
Run(true, 5)
Check("taken again: the squares gone with the bars", player.alpha == 0, player.alpha)
Run(false, 5)

-- 6 The bars' page switched off while they're hidden: let go, squares up.
Rows(false, false, false)
Run(true, 5)
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = false end
ns.BumpSettings()
ns.BuildManagedList()
Run(true, 2)
Check("the bars let go by their page: the squares back", player.alpha == 1 and Slots() == "11 11 11",
	player.alpha .. " / " .. Slots())
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
ns.BumpSettings()
ns.BuildManagedList()
Run(true, 5)
Check("the page on again: gone with the bars", player.alpha == 0, player.alpha)
Run(false, 5)

-- 7 A button made later (a bar addon's).
CreateFrame("Button", "LateBarButton1", _G.MultiBarBottomLeft)
player:AddAuraSlot("LateBarButton1")
player:SetAuraSlotEnabled("LateBarButton1", true)
Rows(true, false, false)
Run(true, 5)
Check("a late button goes with its bar", player.slots.LateBarButton1 == false and Slots() == "11 0 0", Slots())
Run(false, 5)
Check("and comes back", player.slots.LateBarButton1 == true and player.alpha == 1)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
