-- Quick recast with the Interact key casting too: what the key does just after a cast (Camera/Camera.lua's
-- castFree; fix card Tools/audits/2026-12-31-fishing-interact-by-npc.md; B352):
--   python -I Tools/offline/run.py Tools/offline/fishinteractmatrix.lua [forever|retail] < /dev/null
-- cast: our button's click, or your own from an action bar. at: something to interact with near at that click, or
-- not. then: near now (an NPC, or the bobber as the pick), or not. again: the first cast, or cast over once more
-- with the bobber near. late: within Quick recast's time, or after it. Each cell: cast, or the game's Interact.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local clock = Kit.Clock(1000)
local FISHING = 7731
local channel, near, binds = nil, false, {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	clock.Install()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	local No = function() return false end
	for _, name in ipairs({ "UnitOnTaxi", "UnitAffectingCombat", "UnitIsAFK", "IsMounted", "UnitIsDeadOrGhost", "UnitIsDead", "IsFlying",
		"IsSwimming", "UnitInVehicle", "UnitCastingInfo", "IsMouselooking", "IsResting", "IsFalling", "IsStealthed", "IsKeyDown",
		"InCombatLockdown", "IsMouseButtonDown" }) do _G[name] = No end
	GetGameTime = function() return 12, 0 end
	C_PetBattles = { IsInBattle = No }
	HasFullControl = function() return true end
	UnitExists = function(unit) return unit == "softinteract" and near end
	UnitChannelInfo = function()
		if channel then return "Fishing", "", 1, 0, 0, false, false, channel end
	end
	GetInventoryItemID = function() return 6256 end
	GetBindingKey = function(command) if command == "INTERACTTARGET" then return "F" end end
	C_Item = C_Item or {}
	C_Item.GetItemInfoInstant = function() return 6256, "", "", "", 0, 2, 20 end
end)
local function Ours(owner) return owner == CinematicFishingCastButton end
SetOverrideBindingClick = function(owner, _, key) if Ours(owner) then binds[key] = "cast" end end
SetOverrideBinding = function(owner, _, key, to) if Ours(owner) then binds[key] = to end end
ClearOverrideBindings = function(owner) if Ours(owner) then binds = {} end end
local db = ns.db
db.enabled, db.handleFishing, db.fishRightClickCast, db.fishInteractCast, db.fishQuickRecast = true, true, true, true, 1
local watch
for _, frame in ipairs(wow.frames) do
	local e = frame._events
	if e.PLAYER_LOGIN and e.PLAYER_REGEN_DISABLED and e.UNIT_SPELLCAST_CHANNEL_STOP then watch = frame end
end
if not CinematicFishingCastButton then wow.Fire("PLAYER_LOGIN") end
CinematicFishingCastButton.SetAttribute = function() end
wow.Fire("PLAYER_EQUIPMENT_CHANGED")
ns.SyncFeatureLoops()
local function Go(seconds) clock.Advance(seconds, { step = 0.05, frames = { watch } }) end
local function Cast(ours)
	if ours then CinematicFishingCastButton:GetScript("PreClick")(CinematicFishingCastButton) end
	channel = FISHING
	wow.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "x", FISHING)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "fish-interact",
	fixed = { client = client },
	dims = { { "cast", { "ours", "own" } }, { "at", { "free", "near" } }, { "then", { "free", "near" } },
		{ "again", { "no", "yes" } }, { "late", { "no", "yes" } } },
	cell = function(c)
		channel, near = nil, false
		wow.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "x", FISHING)
		Go(15)
		near = c.at == "near"
		Go(0.1)
		Cast(c.cast == "ours")
		Go(0.3)
		if c.again == "yes" then
			near = true
			Cast(c.cast == "ours")
			Go(0.3)
		end
		near = c["then"] == "near"
		Go(c.late == "yes" and 1.5 or 0.1)
		return binds.F == "cast" and "cast" or "interact"
	end,
	pins = {
		{ "", "interact" },
		{ "cast=ours at=free late=no", "cast" },
	},
})
