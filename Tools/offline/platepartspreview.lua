-- Nameplates > Style > Parts: the plate shows every part that's on (Plates/PlatePage.lua's StageWants), both clients.
--   python -I Tools/offline/many.py "platepartspreview forever" "platepartspreview retail"
-- The user 2026-12-27, on retail: "how do i get debuffs to show?": its preview was a drawn plate without them.
-- 1. Opening Parts puts debuffs, buffs, crowd control and the raid marker on it, and a cast.
-- 2. Each part's switch off takes that part off the plate, on brings it back; the others stay.
-- 3. Pointing: the elite mark in the marker's place, the shield in the icon's; back as the mouse leaves. The rest
--    change nothing.
-- 4. Every other view asks for what it did before (code before this change).
-- 5. The plate keeps its size while rows are pointed at.
-- luacheck: ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/platepartspreview-" .. client .. ".json"
local real = dofile
dofile = function(p, ...) -- (the lab's window with the game's plate parts, as platepage.lua)
	local r = real(p, ...)
	if p:find("offline/load.lua", 1, true) then
		return function(c, toc, on)
			return r(c, toc, function(...)
				if on then on(...) end
				real("Tools/offline/gameplatelab.lua")()
			end)
		end
	end
	return r
end
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
local P = ns.platePage
ns.OpenOptions("Nameplate Style")
Flush(SettingsPanel, 0.6)
local function On()
	local list = {}
	for key, on in pairs(P.holder.states) do if on then list[#list + 1] = key end end
	table.sort(list)
	return table.concat(list, " ")
end
local ALL = "buffs casting crowd debuffs marker"

P.Go({ t = "parts" })
local copy = P.holder.gamePlate and P.holder.gamePlate.gameCopy
Check("the page's plate is the game's", copy ~= nil and P.holder.gamePlate:IsShown())
if not copy then return end
Check("Parts: every part at once", On() == ALL, On())
local lines = P.pages.parts.lines
Check("the parts have rows and switches", lines.debuffs and lines.debuffs.switch and lines.elite and lines.castShield and true)

-- 2. The switches.
local auras = copy.AurasFrame
local FRAMES = { debuffs = auras.DebuffListFrame, buffs = auras.BuffListFrame, crowd = auras.CrowdControlListFrame,
	marker = copy.RaidTargetFrame, name = copy.name, health = copy.HealthBarsContainer, cast = copy.CastBarsContainer }
local function Icons(frame)
	local n = 0
	for _, kid in ipairs({ frame:GetChildren() }) do if kid:IsShown() then n = n + 1 end end
	return n
end
Check("5 debuffs, 2 buffs and a root on it", Icons(FRAMES.debuffs) == 5 and Icons(FRAMES.buffs) == 2 and Icons(FRAMES.crowd) == 1,
	Icons(FRAMES.debuffs) .. ", " .. Icons(FRAMES.buffs) .. ", " .. Icons(FRAMES.crowd))
local function Seen()
	local out = {}
	for key, frame in pairs(FRAMES) do if frame:IsShown() and frame:GetAlpha() > 0 then out[#out + 1] = key end end
	table.sort(out)
	return table.concat(out, " ")
end
local everything = Seen()
Check("all of them seen", everything == "buffs cast crowd debuffs health marker name", everything)
for key in pairs(FRAMES) do
	P.TurnPart(key, "all")
	P.Draw()
	-- (Crowd control goes with Debuffs, unless its own switch says otherwise.)
	local want = {}
	for each in everything:gmatch("%S+") do
		if each ~= key and not (key == "debuffs" and each == "crowd") then want[#want + 1] = each end
	end
	Check(key .. " off: gone, the others there", Seen() == table.concat(want, " "), Seen())
	P.TurnPart(key, "all")
	P.Draw()
	Check(key .. " on: back", Seen() == everything, Seen())
end

-- 3 and 5. Pointing.
local scale, tall = P.holder.gameScale, P.holder.gameLift
local jump, moved = 0, 0
local WANT = { elite = "buffs casting crowd debuffs elite", castShield = "buffs crowd debuffs locked marker",
	softTarget = "buffs casting crowd debuffs marker quest" }
for part, row in pairs(lines) do
	row.onHover(true)
	Check("pointing at " .. part, On() == (WANT[part] or ALL), On())
	if part == "elite" then
		Check("the elite mark up, no marker", copy.ClassificationFrame:IsShown() and not copy.RaidTargetFrame:IsShown())
	end
	if part ~= "classIcon" and part ~= "softTarget" then -- (another unit, or an icon over the plate, only while pointed at)
		jump = math.max(jump, math.abs(P.holder.gameScale - scale))
		moved = math.max(moved, math.abs(P.holder.gameLift - tall))
	end
	row.onHover(false)
	Check("and away from it", On() == ALL, On())
end
Check("the plate keeps its size and place under the mouse", jump < 0.01 and moved < 1, ("scale %.3f, by %.3f; up %.1f"):format(scale, jump, moved))

-- (Nothing over anything else, and all of it inside the stage.)
P.Go({ t = "parts" })
local rects = {}
local function Rect(name, frame)
	local s = frame:GetEffectiveScale()
	rects[#rects + 1] = { name = name, l = frame:GetLeft() * s, r = frame:GetRight() * s, b = frame:GetBottom() * s, t = frame:GetTop() * s }
end
for _, key in ipairs({ "marker", "health", "name" }) do Rect(key, FRAMES[key]) end
for _, key in ipairs({ "debuffs", "buffs", "crowd" }) do Rect(key, FRAMES[key]) end
Rect("stage", P.stage)
local stage = table.remove(rects)
for i, one in ipairs(rects) do
	Check(one.name .. " inside the stage", one.l >= stage.l and one.r <= stage.r and one.b >= stage.b and one.t <= stage.t,
		("%.0f..%.0f x %.0f..%.0f in %.0f..%.0f x %.0f..%.0f"):format(one.l, one.r, one.b, one.t, stage.l, stage.r, stage.b, stage.t))
	for j = i + 1, #rects do
		local two = rects[j]
		local w, h = math.min(one.r, two.r) - math.max(one.l, two.l), math.min(one.t, two.t) - math.max(one.b, two.b)
		Check(one.name .. " clear of " .. two.name, w <= 1 or h <= 1, ("%.0f x %.0f over"):format(w, h))
	end
end

-- 4. The other views: as before.
local BEFORE = { buffs = "buffs casting debuffs", crowd = "casting crowd debuffs", marker = "casting debuffs marker",
	elite = "casting debuffs elite", castShield = "debuffs locked" }
P.Go({ t = "home" })
Check("home: a cast and debuffs, as before", On() == "casting debuffs", On())
for _, part in ipairs({ "health", "name", "cast", "castText", "debuffs", "buffs", "crowd", "marker", "elite", "castShield" }) do
	P.OpenPart(part)
	Check(part .. "'s page, as before", On() == (BEFORE[part] or "casting debuffs"), On())
end
P.Go({ t = "smart", line = "far" })
Check("Smart: no debuffs, as before", not P.holder.states.debuffs and not P.holder.states.marker, On())
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=nameplate style,on=handlePlates,on=handlePlateStyle")
os.remove(out)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
