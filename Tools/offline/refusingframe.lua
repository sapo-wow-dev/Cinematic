-- One frame the game won't measure ("Can't measure restricted regions": what hangs on a nameplate), put first
-- among the screen's frames and the ones Cinematic fades, through the main paths that walk them: the fades, the
-- hover checks, the hover probe, the pin, the frame picker, a settings row's outline and Inspect. None may error,
-- and each still does its job with the other frames (B356, B357: one such frame stopped the whole look).
--   python -I Tools/offline/run.py Tools/offline/refusingframe.lua [forever|retail] < /dev/null
-- A new feature that walks frames that aren't ours: a step here (Kit.Refuse, checkkit.lua).
-- luacheck: ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local clock = Kit.Clock(1000)
local cursorX, cursorY = 350, 150
local focus -- the frame under the mouse
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	clock.Install()
	GetCursorPosition = function() return cursorX, cursorY end
	IsMouselooking = function() return false end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	UnitExists = function(unit) return unit == "player" end
	GetMouseFoci = function() return { focus or WorldFrame } end
	GetMouseFocus = function() return focus or WorldFrame end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
UIPanelWindows, UISpecialFrames = {}, {}
issecurevariable = function() return false, "SomeAddon" end -- (each named frame another addon's)

-- What a guarded loop catches is an error all the same.
local caught = {}
ns.ReportError = function(err) caught[#caught + 1] = tostring(err) end
local function Runs(name, fn, ...)
	local before = #caught
	local ok, got = pcall(fn, ...)
	local err = not ok and got or caught[before + 1]
	Kit.Check(name .. ": no error", ok and #caught == before, err and tostring(err):match("^[^\n]*") or nil)
	return ok and got or nil
end

-- The screen: the refusing frame first and smallest, so a look that trusts it would stop there or pick it.
local function Frame(name, left, bottom, width, height)
	local f = CreateFrame("Frame", name, UIParent)
	local function Over() return cursorX >= left and cursorX <= left + width and cursorY >= bottom and cursorY <= bottom + height end
	for method, answer in pairs({ GetRect = function() return left, bottom, width, height end, IsMouseOver = Over,
		GetSize = function() return width, height end, GetWidth = function() return width end,
		GetHeight = function() return height end, IsVisible = function() return true end, IsShown = function() return true end,
		GetPoint = function() return "BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom end,
		GetCenter = function() return left + width / 2, bottom + height / 2 end }) do rawset(f, method, answer) end
	return f
end
local refuses = Kit.Refuse(Frame("RefusingFrame", 340, 140, 20, 20))
local other = Frame("OtherFrame", 300, 100, 100, 100)
rawset(UIParent, "GetChildren", function() return refuses, other end)
rawset(UIParent, "GetWidth", function() return 1920 end)
rawset(UIParent, "GetHeight", function() return 1080 end)
rawset(UIParent, "GetSize", function() return 1920, 1080 end)
rawset(UIParent, "IsMouseOver", function() return true end)

local db = ns.db
db.handleFrames, db.mouseover, db.mouseoverHold, db.hoverGroups = true, true, 0, {}
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.SpellbookOpen = function() return false end
local function Manage(refusing, answering)
	wipe(ns.managed)
	local a = { frame = refuses, name = refusing[1], group = refusing[2], alpha = 1 }
	local b = { frame = other, name = answering[1], group = answering[2], alpha = 1 }
	ns.managed[1], ns.managed[2] = a, b
	ns.managedVersion = (ns.managedVersion or 0) + 1
	return a, b
end

-- 1. The fades: out in CineMode, back in without it, the mouse away.
cursorX = 1500
local a, b = Manage({ "MultiBarBottomLeft", "bars" }, { "MultiBarBottomRight", "bars" })
for _, list in ipairs({ "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow", "worldShow",
	"cityShow", "groupShow", "instanceShow" }) do
	db[list] = db[list] or {}
	for _, row in ipairs({ "mainbar", "bottomleft", "bottomright" }) do db[list][row] = false end
end
ns.BumpSettings()
local function Passes(cine)
	for _ = 1, 30 do
		clock.now = clock.now + 0.2
		ns.UpdateFrames(cine, 0.2)
	end
end
Runs("fading out", Passes, true)
Kit.Is("fading out: both are gone", a.alpha == 0 and b.alpha == 0, true)
for i, x in ipairs({ 1500, 350, 352, 1500 }) do
	clock.now, cursorX = clock.now + 1, x
	Runs("the hover probe, look " .. i, ns.HoverProbe)
end
Runs("fading in", Passes, false)
Kit.Is("fading in: both are back", a.alpha == 1 and b.alpha == 1, true)

-- 2. The hover checks, each group with a way of its own.
cursorX = 350
for _, kind in ipairs({ { "PlayerFrame", "player" }, { "MultiBarBottomLeft", "bars" }, { "ChatFrame1", "chat" },
	{ "BuffFrame", "buffs" }, { "RefusingFrame", "extra:RefusingFrame" } }) do
	local entry = Manage(kind, { "OtherFrame", "extra:OtherFrame" })
	for _, over in ipairs({ "the world", "another frame" }) do
		focus, clock.now = over == "another frame" and other or nil, clock.now + 2
		Kit.Is(("hover, %s, the mouse on %s: not hovered"):format(kind[2], over),
			Runs(("hover, %s, the mouse on %s"):format(kind[2], over), ns.IsEntryHovered, entry) and true or false, false)
	end
end
focus, clock.now = nil, clock.now + 1 -- (the mouse's frame is kept for the moment: a new one)

-- 3. The pin takes the frame that answers.
Manage({ "RefusingFrame", "extra:RefusingFrame" }, { "OtherFrame", "extra:OtherFrame" })
local pick = Runs("the pin", ns.PinPick, nil)
Kit.Is("the pin: the other frame", pick and pick.entries[1] and pick.entries[1].frame, other)
Runs("the pin, pressed", ns.PinFrameUnderMouse, true)
db.frameForce = {}

-- 4. The picker too.
wipe(ns.managed)
db.extraFrames, db.ignoredFrames = {}, {}
Runs("the picker", ns.AddUnderMouse)
Kit.Is("the picker: the other frame", db.extraFrames.OtherFrame ~= nil and db.extraFrames.RefusingFrame == nil, true)
Runs("the picker, to keep one", ns.RemoveUnderMouse)

-- 5. A settings row's outline.
ns.PeekSet(nil)
Runs("a row's outline", ns.PeekSet, { key = "refusing", frames = { "RefusingFrame", "OtherFrame" } })
Kit.Is("a row's outline: the other frame is kept up", ns.peekFrames and ns.peekFrames.OtherFrame, true)
ns.PeekSet(nil)

-- 6. Inspect.
wipe(ns.managed)
ns.ToggleInspect()
local _, _, box, overlay = ns.why.Picked()
clock.now = clock.now + 1
Runs("Inspect", overlay:GetScript("OnUpdate"), overlay, 1)
Kit.Is("Inspect: finds the other frame", box.entry and box.entry.frame, other)
Runs("Inspect's debug print", ns.DebugInspect)
ns.ToggleInspect()

Kit.Done()
