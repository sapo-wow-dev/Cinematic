-- Keep the shoulder when selecting yourself with another addon's unit frames
-- (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selfaddonframes.lua <forever|retail> < /dev/null
-- The user 2026-12-10: FlareUI's frames first. Its Support file's Player and
-- Target rows (ns.FadeWithRows) are kept by row (ns.rowStandIns): its player
-- frame (a secure unit button, left-click "target") gets the /cleartarget
-- left-click out of fights while the option's on, as the game's party frames
-- of you do, and its own back when it's off; solo, that doesn't keep the
-- quarter second look going (party frames only). The target frame of you
-- (ours) goes at its target frame's top-left, kept while that one's hidden.
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local client = ... or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local caught = {}
local report = ns.ReportError
ns.ReportError = function(err, ...)
	caught[#caught + 1] = tostring(err)
	if report then return report(err, ...) end
end
local fight = false
InCombatLockdown = function() return fight end
GetCVar = function(name) if name == "autoSelfCast" then return "1" end end
UnitExists = function(unit) return unit == "player" end
UnitIsUnit = function(a, b) return a == b end
ns.ShoulderCamUnlocked = function() return true end
local setting = ns.Setting
ns.Setting = function(key, ...) if key == "shoulderCam" then return true end return setting(key, ...) end
-- luacheck: pop

-- A unit button as FlareUI makes them (Modules/UnitFrames.lua CreateUnitFrame).
local function UnitButton(name, unit)
	local frame = CreateFrame("Button", name, UIParent)
	local attrs = { unit = unit, ["*type1"] = "target", ["*type2"] = "togglemenu" }
	frame.SetAttribute = function(_, key, value) attrs[key] = value end
	frame.GetAttribute = function(_, key) return attrs[key] end
	frame:Show()
	return frame, attrs
end
local playerFrame, pAttrs = UnitButton("FlareUI_UF_Player", "player")
-- Its ring's invisible button, a child doing what the frame does (FlareUI
-- Modules/UnitFramesRing.lua NewHitButton; q1c1b: a click on it selected
-- you), and a plain child with no unit (left alone).
local ring = CreateFrame("Button", nil, playerFrame)
local rAttrs = { unit = "player", ["*type1"] = "target", ["*type2"] = "togglemenu" }
ring.SetAttribute = function(_, key, value) rAttrs[key] = value end
ring.GetAttribute = function(_, key) return rAttrs[key] end
ring:Show()
local plain = CreateFrame("Frame", nil, playerFrame)
plain:Show()
playerFrame.GetChildren = function() return ring, plain end
playerFrame.GetNumChildren = function() return 2 end
local target = UnitButton("FlareUI_UF_Target", "target")
local left, top, scale = 600, 700, 0.8
target.GetLeft = function() return left end
target.GetTop = function() return top end
target.GetEffectiveScale = function() return scale end
-- (Its rows as its Support file gives them, a frame with no unit among them.)
ns.FadeWithRows({
	{ "player", "player", "FlareUI_UF_Player", "FlareUI_Totems" },
	{ "target", "target", "FlareUI_UF_Target" },
})
Check("rows kept by name", ns.rowStandIns.player and ns.rowStandIns.player[1] == "FlareUI_UF_Player"
	and ns.rowStandIns.target[1] == "FlareUI_UF_Target")

local db = ns.db
db.shoulderCam, db.shoulderCamFakeSelf = true, false
local function Tick() wow.Fire("PLAYER_REGEN_ENABLED") end
Tick()
Check("off: its left-click its own", pAttrs["*type1"] == "target", pAttrs["*type1"])

-- 1 On: its frame of you set up, solo, the quarter second look not kept going.
db.shoulderCamFakeSelf = true
Tick()
local state = ns.ShoulderFakeSelfState()
Check("on: wanted", state.want, state.why)
Check("on: its left-click a macro", pAttrs["*type1"] == "macro" and pAttrs.type1 == "macro", pAttrs["*type1"])
Check("on: the macro clears the target", pAttrs["*macrotext1"] == "/cleartarget", pAttrs["*macrotext1"])
Check("on: its right-click untouched", pAttrs["*type2"] == "togglemenu", pAttrs["*type2"])
local names = ns.ShoulderSelfPartyFrames()
Check("on: named as covered", table.concat(names, ","):find("FlareUI_UF_Player", 1, true) ~= nil, table.concat(names, ", "))
Check("on: counted as set up", state.anyArmed)
Check("on: not a party frame (no quarter second look solo)", not state.partyArmed)
Check("on: its ring's button set up too", rAttrs["*type1"] == "macro" and rAttrs["*macrotext1"] == "/cleartarget",
	rAttrs["*type1"])
Check("on: the ring's right-click untouched", rAttrs["*type2"] == "togglemenu", rAttrs["*type2"])
Check("on: two covered (the frame and its ring)", #names == 2, table.concat(names, ", "))

-- 2 In a fight: left as it is.
fight = true
db.shoulderCamFakeSelf = false
Tick()
Check("in a fight: still set up", pAttrs["*type1"] == "macro", pAttrs["*type1"])
fight = false

-- 3 Off: its own back.
Tick()
state = ns.ShoulderFakeSelfState()
Check("off: its left-click its own again", pAttrs["*type1"] == "target", pAttrs["*type1"])
Check("off: no macro left", pAttrs["*macrotext1"] == nil and pAttrs.type1 == nil, pAttrs["*macrotext1"])
Check("off: nothing set up", not state.anyArmed)
Check("off: the ring's own left-click back", rAttrs["*type1"] == "target" and rAttrs["*macrotext1"] == nil,
	rAttrs["*type1"])

-- 4 Its target frame's spot, in UIParent's units, at the game's size.
local ui = UIParent:GetEffectiveScale()
local l, t, s = state.addonSpot()
Check("spot: its top-left", l == left * scale / ui and t == top * scale / ui, ("%s %s"):format(tostring(l), tostring(t)))
Check("spot: UIParent's scale", s == ui, s)
-- Hidden with no target (no place): the spot last seen.
target.GetLeft = function() return nil end
local l2, t2 = state.addonSpot()
Check("spot: kept while it has no place", l2 == l and t2 == t, tostring(l2))
-- A target row frame not showing "target": not used.
ns.rowStandIns.target = { "FlareUI_UF_Player" }
Check("spot: only a frame showing your target", state.addonSpot() == nil)

Check("no errors", #caught == 0, caught[1])
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
