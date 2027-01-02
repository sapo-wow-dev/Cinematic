-- Inspect (/cine why pick) on a unit: its nameplate, name or body, by the game's mouseover unit (UI/Why.lua's
-- UnitUnderCursor, Effects.lua's ns.PlateUnitWhy):
--   python -I Tools/offline/many.py --clients whyunits
-- luacheck: ignore 111 112 113 121 122 211 212 431
local client = arg and arg[1] or "forever"
local now, over, fight, place, dead = 1000, nil, false, nil, false
local U = { -- unit: name, friendly, player, reaction
	nameplate1 = { "Wolf", false, false, 2 }, nameplate2 = { "Brewmaster Drohn", true, false, 5 },
	nameplate3 = { "Stranger", true, true, 5 }, bare = { "Critter", true, false, 5 } }
local function R(u) return u == "mouseover" and over or u end
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	IsInInstance = function() return place ~= nil, place and "party" or "none" end
	UnitExists = function(u) u = R(u) return u == "player" or U[u] ~= nil end
	UnitName = function(u) u = R(u) return U[u] and U[u][1] or u == "player" and "Player" or nil end
	UnitIsPlayer = function(u) u = R(u) return u == "player" or U[u] and U[u][3] or false end
	UnitIsFriend = function(_, u) u = R(u) return u == "player" or U[u] and U[u][2] or false end
	UnitCanAttack = function(_, u) u = R(u) return U[u] and not U[u][2] or false end
	UnitIsEnemy = function(_, u) u = R(u) return U[u] and U[u][4] == 2 or false end
	UnitPlayerControlled = UnitIsPlayer
	UnitIsDead = function() return dead end
	UnitIsDeadOrGhost = function() return dead end
	UnitReaction = function(u) u = R(u) return U[u] and U[u][4] or 5 end
	UnitClassification = function() return "normal" end
	UnitGUID = function(u) u = R(u) return u and "Creature-0-0-0-0-" .. u or nil end
	UnitIsUnit = function(a, b) return R(a) ~= nil and R(a) == R(b) end
	GetCursorPosition = function() return 700, 500 end
end)
ns.PlateSuffix = function() return place end
ns.UnitWithinYards = function() return false end
ns.PlateServiceMatch = function() return false, false end
local plates = {}
for u in pairs(U) do
	if u ~= "bare" then
		local p = CreateFrame("Frame") p.UnitFrame = CreateFrame("Frame")
		p.UnitFrame.unit, p.namePlateUnitToken = u, u
		plates[u] = p
	end
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function() local out = {} for _, p in pairs(plates) do out[#out + 1] = p end return out end
C_NamePlate.GetNamePlateForUnit = function(u) return plates[R(u)] end
local fails, checks = 0, 0
local function Check(name, ok, detail)
	checks = checks + 1
	if not ok then fails = fails + 1 print("FAIL " .. client .. " " .. name .. ": " .. tostring(detail)) end
end
local function Pass(cine)
	for _ = 1, 16 do now = now + 0.5 ns.UpdatePlates(cine, 0.5) end
	ns.lastCinematic = cine
end
local function Texts(reasons)
	local out = {}
	for _, reason in ipairs(reasons or {}) do out[#out + 1] = reason.text end
	return table.concat(out, " | ")
end

-- 1. What the card says, unit by unit, CineMode off and on, its row on and off.
ns.db.handlePlates = true
for _, cine in ipairs({ false, true }) do
	for _, always in ipairs({ false, true }) do
		for _, kind in ipairs(ns.PLATE_KINDS) do ns.db["plateAlways" .. kind] = always end
		ns.BumpSettings()
		if ns.plates.seen then ns.plates.seen.at = nil end
		Pass(cine)
		for u, p in pairs(plates) do
			local title, status, reasons = ns.PlateUnitWhy(u, p)
			local cell = ("%s cine %s always %s"):format(u, tostring(cine), tostring(always))
			Check(cell .. " title", title:find(U[u][1], 1, true), title)
			Check(cell .. " has reasons", #reasons > 0, status)
			if not cine then
				Check(cell .. " CineMode off said", Texts(reasons):find("CineMode is off", 1, true), Texts(reasons))
			elseif always then
				Check(cell .. " shown by its row", status == "shown" and Texts(reasons):find("shows it", 1, true),
					status .. ": " .. Texts(reasons))
			end
		end
	end
end
-- 2. No nameplate: why, by what's true.
local function None(name, unit, want)
	over = unit
	local _, status, reasons = ns.PlateUnitWhy("mouseover")
	Check(name, status == "hidden" and Texts(reasons):find(want, 1, true), Texts(reasons))
end
None("no plate", "bare", "gave it no nameplate")
None("yourself", "player", "It's you")
dead = true
None("a corpse", "bare", "It's dead")
dead = false

-- 3. The picker: pointing, clicking, the plate taken away, over a frame.
local overlay, ticks
over = nil
ns.ToggleInspect()
local _, _, box
_, _, box, overlay = ns.why.Picked()
local motion = true
overlay.SetMouseMotionEnabled = function(_, on) motion = on end
-- (The lab's frames have no real places: no frame is ever under the cursor but the one put there below.)
-- (But the game's Countdown, as big as the screen and empty: always under it. Game run qb228, 2026-12-27.)
local managed = ns.managed
local WIDE, HIGH = 1600, 900
UIParent.GetWidth, UIParent.GetHeight = function() return WIDE end, function() return HIGH end
UIParent.GetEffectiveScale = function() return 1 end
local function Placed(name, left, bottom, width, height)
	local frame = CreateFrame("Frame", nil, UIParent)
	frame.IsVisible = function() return true end
	frame.GetRect = function() return left, bottom, width, height end
	frame.GetEffectiveScale = function() return 1 end
	return { frame = frame, name = name, group = name }
end
local countdown = Placed("TimerTracker", 0, 0, WIDE, HIGH)
ns.managed = { countdown }
ticks = overlay:GetScript("OnUpdate")
Check("the layer's tick", ticks ~= nil, "none")
local function Look() ticks(overlay, 0.1) end
over = nil
Look()
Check("over nothing: motion through", motion == false, motion)
Check("over nothing: nothing to click", box.entry == nil, box.entry)
over = "nameplate2"
Look()
local entry = box.entry
Check("over a unit: its entry", entry and entry.unit and entry.plate == plates.nameplate2, entry and entry.token)
Check("over a unit: box on its plate", box.overPlate and box.overPlate:IsShown() and not box:IsShown(), "no box")
Look()
Check("the same unit: the same entry", box.entry == entry, "a new one")
overlay:GetScript("OnMouseUp")(overlay, "LeftButton")
local picked, card = ns.why.Picked()
Check("clicked: its card", picked == entry and card and card:IsShown(), tostring(picked))
-- (The stand-in's GetPoint is always CENTER: the placing itself, on a second click.)
local near, cardX
card.SetPoint = function(_, point, _, _, x) near, cardX = point, x end
overlay:GetScript("OnMouseUp")(overlay, "LeftButton")
Check("its card clear of the plate, the cursor at 700", tostring(near):find("LEFT", 1, true) and (cardX or 0) >= 700 + WIDE * 0.13,
	tostring(near) .. " " .. tostring(cardX))
Check("its card's title", tostring(card and card.title:GetText()):find("Brewmaster Drohn", 1, true), card and card.title:GetText())
local small = Placed("Small", 650, 450, 200, 100)
ns.managed = { countdown, small }
Look()
Check("over a frame: the frame, not the unit or the countdown", box.entry == small, box.entry and box.entry.name)
Check("over a frame: motion ours again", motion == true, motion)
small.frame.GetRect = function() return 0, 100, WIDE, HIGH / 2 end
Look()
Check("a frame of exactly half the screen: still picked", box.entry == small, box.entry and box.entry.name)
ns.managed = { countdown }
over = "nameplate1"
Look()
Check("another unit after: a new entry, the card kept", box.entry ~= entry and ns.why.Picked() == entry, "mixed up")
over = nil
Look()
Check("the mouse off it: the card kept", ns.why.Picked() == entry, "lost")
local title = card.title:GetText()
overlay:GetScript("OnEvent")(overlay, "NAME_PLATE_UNIT_REMOVED", "nameplate2")
U.nameplate2[1] = "Somebody Else" -- (its frame another unit's now)
card:GetScript("OnUpdate")(card, 1)
Check("its plate gone: the card keeps its unit", picked.gone and card.title:GetText() == title, card.title:GetText())
Look()
Check("its plate gone: no box", not (box.picked.overPlate and box.picked.overPlate:IsShown()), "still up")
over = "bare"
Look()
Check("a unit with no plate: a box by the cursor", box.entry and box.entry.unit and not box.entry.plate and box.entry.x == 700,
	box.entry and box.entry.x)
-- (Another addon's frame under the mouse, with one in front of it that can't be measured, "Can't measure restricted
-- regions", what hangs on a nameplate: that one is skipped, the other named. B357.)
do
	local function Addon(name, size)
		local f = CreateFrame("Frame", name, UIParent)
		f.IsVisible, f.IsMouseOver = function() return true end, function() return true end
		f.GetSize = function() return size, size end
		f.GetEffectiveAlpha = function() return 1 end
		f.GetRect = function() return 650, 450, size, size end
		return f
	end
	local refuses, other = Addon("WhyRefuses", 20), Addon("WhyOther", 100)
	refuses.IsMouseOver = function() error("Can't measure restricted regions") end
	local childrenWas, secureWas = UIParent.GetChildren, issecurevariable
	rawset(UIParent, "GetChildren", function() return refuses, other end)
	issecurevariable = function() return false, "SomeAddon" end
	over = nil
	Look()
	Check("an addon's frame refuses: the other one is still found", box.entry and box.entry.frame == other,
		box.entry and (box.entry.name or box.entry.group) or "nothing")
	local said, printWas, overWas = {}, print, rawget(UIParent, "IsMouseOver")
	rawset(UIParent, "IsMouseOver", function() return true end)
	print = function(text) said[#said + 1] = tostring(text) end
	pcall(ns.DebugInspect)
	print = printWas
	rawset(UIParent, "IsMouseOver", overWas)
	Check("an addon's frame refuses: the debug print lists the other", table.concat(said, "\n"):find("visible: WhyOther", 1, true) ~= nil,
		table.concat(said, " / "))
	rawset(UIParent, "GetChildren", childrenWas)
	issecurevariable = secureWas
end
-- (The Mouseover rows are paused while picking.)
ns.db.plateAlwaysYourMouseover = true
ns.BumpSettings()
over = "nameplate1"
Check("picking: no Mouseover hold", ns.plates.HoverPlate() == nil, "held")
ns.ToggleInspect()
now = now + 1
Check("stopped: nothing picked", ns.why.Picked() == nil and not overlay:IsShown(), "still on")
Check("stopped: the Mouseover row works again", ns.plates.HoverPlate() == plates.nameplate1, "nil")
ns.managed = managed
print(("%s whyunits %s: %d checks, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, checks, fails))
if fails > 0 then os.exit(1) end
