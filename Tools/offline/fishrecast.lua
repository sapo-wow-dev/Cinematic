-- Fishing's Quick recast and Use a lure when needed (Camera/Camera.lua;
-- ledger Tools/tests/fishing-recast-lures.md), on the addon's own watch and button:
--   python -I Tools/offline/run.py Tools/offline/fishrecast.lua [forever|retail] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local clock = Kit.Clock(1000)
local FISHING = 7731
local channel, mouseover, leftDown, combat = nil, false, false, false
local bags, onPole, rank, bonus, subzone = {}, false, 115, 0, "Pond"
local binds = {}

local function Install()
	clock.Install()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	local No = function() return false end
	for _, name in ipairs({ "UnitOnTaxi", "UnitAffectingCombat", "UnitIsAFK", "IsMounted", "UnitIsDeadOrGhost", "UnitIsDead",
		"IsFlying", "IsSwimming", "UnitInVehicle", "UnitCastingInfo", "IsMouselooking", "IsResting", "IsFalling", "IsStealthed", "IsKeyDown" }) do
		_G[name] = No
	end
	GetGameTime = function() return 12, 0 end
	C_PetBattles = { IsInBattle = No }
	HasFullControl = function() return true end
	InCombatLockdown = function() return combat end
	UnitExists = function(unit) return unit == "mouseover" and mouseover end
	IsMouseButtonDown = function(which) return which == "LeftButton" and leftDown end
	UnitChannelInfo = function()
		if not channel then return nil end
		return "Fishing", "", 1, 0, 0, false, false, channel
	end
	GetInventoryItemID = function() return 6256 end
	GetProfessions = function() return nil, nil, nil, 4 end
	GetProfessionInfo = function() return "Fishing", 1, rank, 150, 0, 0, 356, bonus end
	GetRealZoneText = function() return "Elwynn" end
	GetSubZoneText = function() return subzone end
	ERR_FISH_ESCAPED, ERR_FISH_NOT_HOOKED = "Your fish got away!", "No fish are hooked."
	C_Item = C_Item or {}
	C_Item.GetItemInfoInstant = function() return 6256, "", "", "", 0, 2, 20 end
	C_Item.GetItemCount = function(id) return bags[id] or 0 end
	C_Item.GetWeaponEnchantInfo = function() return { { hasEnchant = false }, { hasEnchant = onPole } } end
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
-- (Our cast button's own keys only: other features bind and clear theirs.)
local function Ours(owner) return owner == CinematicFishingCastButton end
SetOverrideBindingClick = function(owner, _, key) if Ours(owner) then binds[key] = "cast" end end
SetOverrideBinding = function(owner, _, key, to) if Ours(owner) then binds[key] = to and "reel" or nil end end
ClearOverrideBindings = function(owner) if Ours(owner) then binds = {} end end
local db = ns.db
db.enabled, db.handleFishing, db.fishRightClickCast, db.fishRightClickReel = true, true, true, true
db.fishMouse4Cast, db.fishVolume, db.fishSfxVolume = true, true, 1
Kit.Is("Quick recast is off by default", ns.DEFAULTS.fishQuickRecast, 0)
Kit.Is("lures are off by default", ns.DEFAULTS.fishLure, false)

local watch
for _, frame in ipairs(wow.frames) do
	local e = frame._events
	if e.PLAYER_LOGIN and e.PLAYER_REGEN_DISABLED and e.UNIT_SPELLCAST_CHANNEL_STOP then watch = frame end
end
if not CinematicFishingCastButton then wow.Fire("PLAYER_LOGIN") end
local button = CinematicFishingCastButton
-- (The stand-in's frames keep no attributes.)
local attributes = {}
button.SetAttribute = function(_, name, value) attributes[name] = value end
button.GetAttribute = function(_, name) return attributes[name] end
Kit.Check("the cast button is there", type(button) == "table" and button.GetScript and button:GetScript("PreClick") ~= nil)
wow.Fire("PLAYER_EQUIPMENT_CHANGED")
ns.SyncFeatureLoops()
local function Go(seconds) clock.Advance(seconds, { step = 0.05, frames = { watch } }) end
local function Cast() channel = FISHING; wow.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "x", FISHING); Go(0.05) end
local function Stop() channel = nil; wow.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "x", FISHING) end
local function Click() button:GetScript("PreClick")(button); return button:GetAttribute("type"), button:GetAttribute("item") end
local function Error(text) wow.Fire("UI_ERROR_MESSAGE", 1, text) end

Go(12)
Kit.Is("nothing out: right-click casts", binds.BUTTON2, "cast")
Cast()
Kit.Is("Off: right-click reels straight after a cast, as before", binds.BUTTON2, "reel")
Kit.Is("Off: so does mouse 4", binds.BUTTON4, "reel")
Stop(); Go(2)

db.fishQuickRecast = 1
Cast()
Kit.Is("on: right-click casts again just after a cast", binds.BUTTON2, "cast")
Kit.Is("on: so does mouse 4", binds.BUTTON4, "cast")
Go(0.7)
Kit.Is("still at 0.75 sec", binds.BUTTON2, "cast")
-- The game's two orders of a recast, both seen in the log.
Cast(); wow.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "x", FISHING); Go(0.6)
Kit.Is("a recast starts the time over, its late stop too", binds.BUTTON2, "cast")
Go(0.6)
Kit.Is("after it: reels in", binds.BUTTON2, "reel")
Kit.Is("after it: mouse 4 reels in", binds.BUTTON4, "reel")
Stop(); Go(2); Cast(); mouseover = true; Go(0.1)
Kit.Is("on a player or NPC: right-click is theirs", binds.BUTTON2, nil)
mouseover = false; Go(0.1); leftDown = true; Go(0.1)
Kit.Is("left button held: right-click is the game's", binds.BUTTON2, nil)
leftDown = false
Stop(); Go(2)
db.fishRightClickCast = false; Cast()
Kit.Is("right-click not ticked to cast: it reels, never recasts", binds.BUTTON2, "reel")
db.fishRightClickCast = true
Stop(); Go(2); Cast()
Error(ERR_FISH_NOT_HOOKED); Stop(); Go(1.6)
Kit.Is("reeling in early is no miss: right-click casts again", binds.BUTTON2, "cast")
Error("Your cast didn't land in fishable water"); Go(0.1)
Kit.Is("a real miss still pauses", binds.BUTTON2, nil)
Go(12)

-- The volume: a recast whose stop came last leaves it up while the bobber's out.
Cast(); Cast(); wow.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "x", FISHING)
db.fishHeldVolume = { Sound_SFXVolume = { from = "0.2", to = "1.00" } }
Go(6)
Kit.Check("the volume stays up while the bobber is out", db.fishHeldVolume ~= nil)
Stop(); Go(6)
Kit.Is("and goes back after the last cast", db.fishHeldVolume, nil)

-- Lures.
if ns.isRetail then
	Kit.Is("no lures on retail", ns.canFishLure, false)
	Kit.Done()
end
bags[6529], bags[6532] = 3, 1
Error(ERR_FISH_ESCAPED)
Kit.Is("off: a fish that got away isn't kept", CinematicDB.fishGotAway, nil)
db.fishLure = true
Kit.Is("no fish got away here: the click casts", (Click()), "spell")
Error(ERR_FISH_ESCAPED)
Kit.Is("kept with your skill", CinematicDB.fishGotAway["Elwynn/Pond"], 115)
channel = FISHING
Kit.Is("bobber out: never a lure", (Click()), "spell")
channel = nil
local kind, item = Click()
Kit.Is("the next click is a lure", kind, "item")
Kit.Is("the strongest in the bags", item, "item:6532")
Kit.Is("onto the pole", button:GetAttribute("target-slot"), 16)
onPole, bonus = true, 75
kind, item = Click()
Kit.Is("the click after casts", kind, "spell")
Kit.Is("and leaves no item on the button", item, nil)
Go(20)
Kit.Is("a lure on: casts", (Click()), "spell")
onPole, bonus = false, 0
subzone = "Lake"
Kit.Is("another place, nothing lost there: no lure", (Click()), "spell")
subzone = "Pond"; rank = 116
Kit.Is("a higher skill than it got away at: no lure", (Click()), "spell")
rank = 115
Kit.Is("the lure ran out, skill still too low: a lure", (Click()), "item")
leftDown = true; Go(11)
Kit.Is("both mouse buttons: neither", (Click()), nil)
leftDown = false; Go(11)
Kit.Is("it didn't go on: tried once more", select(2, Click()), "item:6532"); Go(11)
Kit.Is("twice didn't go on: the next kind", select(2, Click()), "item:6529"); Go(11)
bags = {}
Kit.Is("none in the bags: casts", (Click()), "spell")
Kit.Done()
