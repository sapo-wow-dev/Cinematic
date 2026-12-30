-- Heal Vision's "Keep ready checks in sight" on a hidden raid-style member (the audit kit's matrix; card
-- Tools/audits/2026-12-29-heal-ready-check.md):
--   python -I Tools/offline/run.py Tools/offline/healreadymatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/healreadymatrix.lua forever --base <ref>
-- The game's ready check mark ignores its frame's alpha, so it is faded by itself. ready: the row on or off. auras: "Keep
-- debuffs in sight" on (the member faded by its parts) or off (whole). member: hidden (healthy) or up. Each cell: the mark's
-- alpha, after a turn with the row the other way first (nothing left behind), then with Heal Vision off again.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local health = 0
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	IsInGroup, IsInRaid = function() return true end, function() return false end
	UnitExists, UnitIsConnected = function() return true end, function() return true end
	UnitIsDeadOrGhost, InCombatLockdown = function() return false end, function() return false end
	UnitIsUnit = function(a, b) return a == b end
	UnitInRange = function() return true, true end
	UnitGroupRolesAssigned = function() return "DAMAGER" end
end)
UnitHealthPercent = function() return health end -- (what the page's curve gives for that health)
wow.Methods.IsIgnoringParentAlpha = function() return false end
wow.Methods.SetAlpha = function(self, alpha) self._alpha = alpha end
wow.Methods.GetAlpha = function(self) return self._alpha or 1 end
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
local holder = CreateFrame("Frame", "CompactPartyFrame", UIParent)
holder:Show()
local member = CreateFrame("Button", "CompactPartyFrameMember1", holder)
member.unit, member.displayedUnit = "party1", "party1"
member:Show()
member.background = member:CreateTexture()
member.healthBar = CreateFrame("StatusBar", nil, member)
local mark = member:CreateTexture()
mark.IsIgnoringParentAlpha = function() return true end
member.readyCheckIcon = mark
rawset(mark, "Icon", false) -- (none inside it: the stand-in would answer with a stub)
local db = ns.db
db.visions, db.handleHealVision, db.healVision, db.healVisionMinAlpha = true, true, true, 0
ns.IsCineModeOn = function() return false end
db.frameRules = db.frameRules or {}
db.frameRules.healVision = "not dead"
local function Apply(c, ready)
	db.handleHealVision = true
	db.healVisionKeepAuras, db.healVisionReadyCheck = c.auras == "on", ready
	ns.BumpSettings()
	ns.ApplyHealVisionFrames()
end
Matrix.Run({
	name = "heal-ready",
	fixed = { client = client },
	dims = { { "ready", { "on", "off" } }, { "auras", { "on", "off" } }, { "member", { "hidden", "up" } } },
	cell = function(c)
		health = c.member == "up" and 1 or 0
		Apply(c, c.ready ~= "on")
		Apply(c, c.ready == "on")
		local seen = mark:GetAlpha()
		db.handleHealVision = false
		ns.BumpSettings()
		ns.ApplyHealVisionFrames()
		return ("mark %g, page off %g"):format(seen, mark:GetAlpha())
	end,
	pins = { { "", "mark 1, page off 1" }, { "ready=off member=hidden", "mark 0, page off 1" } },
})
