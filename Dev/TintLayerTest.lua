-- /cine debug tintlayer (dev copy only): where can a screen wash sit so that
-- what's drawn over the world keeps its own colour? A strong red wash (MOD,
-- as the tint) is laid in each place a frame or texture of ours could go, one
-- at a time, with a screenshot of each. Whatever stays its own colour in a
-- shot is drawn over the wash there. Steps:
--   1 plates   nameplate names, hands off (proven 2026-11-12: only a texture
--              of WorldFrame's own draws under them, rule forever.plate.draw-order)
--   2 numbers  the game's damage numbers over a mob, in a fight: the place
--              the tint had before 2026-11-12 (a UIParent frame, BACKGROUND 0)
--              against today's (WorldFrame's own texture) and the others.
--              Red numbers in a shot = that wash colours them. The question:
--              did moving the tint start colouring them (2026-11-23: "i would
--              have noticed")? CineMode is off, so the real tint isn't drawn.
--   3 textcolor  who shifts a name's color a little: the druid orange (255, 124, 10)
--              set on our name over an NPC drew as 255, 123, 20 (q065e's shot), while
--              the solid panel behind it on the same plate drew exact. The same
--              orange on plain texts of the test's own (UIParent, WorldFrame, the
--              plate), then on our name, a shot each: the plain one on the plate off
--              too = the game draws a plate's text so; only ours off = it's ours.
-- Into CinematicDB.tintLayerTestLog. Dev copy only.
local _, ns = ...

-- parent: nil = none. strata nil = left as the parent gives it.
local PLACES = {
	{ key = "none", name = "no wash (reference)" },
	{ key = "uiparent", name = "UIParent frame, BACKGROUND 0 (the tint before 2026-11-12)",
		parent = "UIParent", strata = "BACKGROUND", level = 0 },
	{ key = "wfchild", name = "WorldFrame child, strata as given, level 0", parent = "WorldFrame", level = 0 },
	{ key = "wfworld", name = "WorldFrame child, WORLD 0", parent = "WorldFrame", strata = "WORLD", level = 0 },
	{ key = "wfback", name = "WorldFrame child, BACKGROUND 0", parent = "WorldFrame", strata = "BACKGROUND", level = 0 },
	{ key = "noworld", name = "no parent, WORLD 0", strata = "WORLD", level = 0 },
	{ key = "noback", name = "no parent, BACKGROUND 0", strata = "BACKGROUND", level = 0 },
	{ key = "texture", name = "a texture of WorldFrame's own, BACKGROUND layer (the tint today on Forever)",
		texture = "BACKGROUND" },
	{ key = "textureover", name = "a texture of WorldFrame's own, OVERLAY layer", texture = "OVERLAY" },
}
-- The fight step: the old place, today's, and one of each other kind.
local NUMBER_PLACES = { "none", "uiparent", "texture", "textureover", "wfchild", "noback", "none" }

local washes = {}

local function Where(frame)
	local okStrata, strata = pcall(frame.GetFrameStrata, frame)
	local okLevel, level = pcall(frame.GetFrameLevel, frame)
	return ("%s %s"):format(okStrata and tostring(strata) or "?", okLevel and tostring(level) or "?")
end

-- The nameplates up: how many, and each different strata+level seen on the
-- plates themselves and on their unit frames (where the name is).
local function Plates()
	local list = C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
	local seen, order = {}, {}
	local function Note(text)
		if not seen[text] then
			seen[text] = true
			order[#order + 1] = text
		end
	end
	for _, plate in ipairs(list) do
		Note("plate " .. Where(plate))
		local unitFrame = plate.UnitFrame
		if type(unitFrame) == "table" and unitFrame.GetFrameStrata then
			Note("its UnitFrame " .. Where(unitFrame))
		end
	end
	return ("%d plates: %s"):format(#list, #order > 0 and table.concat(order, ", ") or "none")
end

local function Wash(place)
	local wash = washes[place]
	if wash then return wash end
	if place.texture then
		wash = WorldFrame:CreateTexture(nil, place.texture)
	else
		local frame = CreateFrame("Frame", nil, place.parent and _G[place.parent] or nil)
		if place.strata then pcall(frame.SetFrameStrata, frame, place.strata) end
		pcall(frame.SetFrameLevel, frame, place.level)
		frame:EnableMouse(false)
		wash = frame:CreateTexture(nil, "BACKGROUND")
		wash.frame = frame
		frame:SetAllPoints(WorldFrame)
	end
	wash:SetAllPoints(wash.frame or WorldFrame)
	wash:SetColorTexture(1, 0.1, 0.1, 1)
	wash:SetBlendMode("MOD")
	washes[place] = wash
	return wash
end

local function HideAll()
	for _, wash in pairs(washes) do
		wash:Hide()
		if wash.frame then wash.frame:Hide() end
	end
end

-- One place's wash up; what it got, for the log.
local function Lay(place)
	HideAll()
	if not (place.parent or place.strata or place.texture) then return "-" end
	local ok, wash = pcall(Wash, place)
	if not ok then return "failed: " .. tostring(wash) end
	if wash.frame then wash.frame:Show() end
	wash:Show()
	return wash.frame and Where(wash.frame) or ("WorldFrame texture " .. tostring(place.texture))
end

local BY_KEY = {}
for _, place in ipairs(PLACES) do BY_KEY[place.key] = place end

local function CVar(name)
	local ok, value = pcall(GetCVar, name)
	return ok and tostring(value) or "?"
end

-- The textcolor step's plain texts, by where they hang, and its repaint of our name.
local ORANGE = { 255 / 255, 124 / 255, 10 / 255 }
local plain, painter = {}, nil
local function HidePlain()
	if painter then painter:Cancel() painter = nil end
	for _, text in pairs(plain) do text:Hide() end
end
local function PlainText(key, parent, font, size, flags)
	local text = plain[key]
	if not text then
		text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		plain[key] = text
	end
	if font then text:SetFont(font, size, flags) end
	text:SetShadowOffset(0, 0)
	text:SetText("HHHH " .. key)
	text:SetTextColor(ORANGE[1], ORANGE[2], ORANGE[3])
	text:ClearAllPoints()
	text:Show()
	return text
end
-- A plate whose name of ours is drawn, by our own flag (ns.PlateNameText). Not by the text's
-- IsVisible or GetAlpha: a plate's text can refuse to say on Forever (forever.plate.region-restricted),
-- and q916f waited for ever beside an NPC with its name up.
local function NamedPlate()
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		local text = ns.PlateNameText and ns.PlateNameText(plate)
		-- (Drawn at alpha 0 where a shopkeeper shows a title alone, qf326: only a plain low one is passed over.)
		local alpha = text and ns.TestSteps.Num(text:GetAlpha())
		if text and not (alpha and alpha < 0.95) then return plate, text end
	end
end
-- Any nameplate with a unit frame (CineMode off: the game's own).
local function AnyPlate()
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		if plate.UnitFrame then return plate end
	end
end
ns.TestSteps.DefineNeed("anyPlate", {
	ask = "Face an NPC close by, so its nameplate shows, and stand still.",
	read = function() return AnyPlate() ~= nil end,
	line = function() return ("%d nameplates near"):format(#(C_NamePlate.GetNamePlates() or {})) end,
})
ns.TestSteps.DefineNeed("ourName", {
	ask = "Face a vendor, trainer or innkeeper close by, so their name shows, and stand still.",
	read = function() return NamedPlate() ~= nil end,
	line = function()
		local plates, made, names = 0, 0, 0
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			plates = plates + 1
			if plate.UnitFrame then made = made + 1 end
			if ns.PlateNameText(plate) then names = names + 1 end
		end
		return ("%d nameplates near, %d with a unit frame, %d with our name; Name Style %s"):format(plates, made, names,
			tostring(ns.NameStyleOn and ns.NameStyleOn()))
	end,
})

ns.TestKit.Define({
	name = "tintlayer",
	key = "tintLayerTest",
	title = "Tint layer",
	about = "a red wash in each place a frame can sit, screenshots: nameplate names, then damage numbers in a fight",
	needs = "A mob or training dummy to keep hitting for about 40 seconds",
	cvars = { "floatingCombatTextCombatDamage_v2", "floatingCombatTextCombatDamage", "enableFloatingCombatText",
		"WorldTextScale_v2" },
	context = function()
		return ("WorldFrame %s, UIParent %s, CinematicTint %s"):format(Where(WorldFrame), Where(UIParent),
			_G.CinematicTint and (_G.CinematicTint:IsShown() and "shown" or "hidden") or "none")
	end,
	finish = function() HideAll() HidePlain() end,
	putBack = function() HideAll() HidePlain() end,
	steps = {
		{ key = "plates", title = "nameplate names under each wash",
			proven = "tintlayer run 1, 2026-11-12: only WorldFrame's own texture draws under the names",
			run = function(r)
				for index, place in ipairs(PLACES) do
					local got = Lay(place)
					r:Log(("plates %d/%d: %s | got %s | %s"):format(index, #PLACES, place.name, got, Plates()))
					r:Shot("plates: " .. place.name)
				end
				HideAll()
				r:Pass("one shot per place: names in their own colour = over the wash")
			end },
		{ key = "numbers", title = "damage numbers under each wash, in a fight",
			proven = "tintlayer queue qe41d, 2026-11-23: every wash colors the numbers (rule forever.worldtext.under-every-wash)",
			run = function(r)
			r:Probe("the real tint not drawn (CineMode off)", function()
				local drawn = ns.tintDrawn
				return _G.CinematicTint and _G.CinematicTint:IsShown() or false,
					drawn and ("last drawn: %s none=%s"):format(tostring(drawn.preset), tostring(drawn.none)) or "never drawn"
			end)
			r:Log(("number CVars: damage_v2=%s damage=%s floating=%s scale_v2=%s"):format(
				CVar("floatingCombatTextCombatDamage_v2"), CVar("floatingCombatTextCombatDamage"),
				CVar("enableFloatingCombatText"), CVar("WorldTextScale_v2")))
			local function InFight()
				return UnitAffectingCombat("player") and true or false
			end
			for index, key in ipairs(NUMBER_PLACES) do
				local place, got = BY_KEY[key]
				-- (In a fight when the shot is taken: else wait for one and lay it again.)
				repeat
					if not InFight() then
						HideAll()
						r:WaitFor(index == 1 and "Attack a mob or a training dummy and keep hitting it (the screen turns red at times)"
							or "The fight ended: hit something again and keep going", { check = InFight })
					end
					got = Lay(place)
					r:Sleep(1.5) -- (a few hits land under the wash)
				until InFight()
				r:Log(("numbers %d/%d: %s | got %s | target %s"):format(index, #NUMBER_PLACES, place.name,
					got, UnitExists("target") and "yes" or "none"))
				r:Shot("numbers: " .. place.name)
			end
			r:Pass(("%d shots, each laid in a fight"):format(#NUMBER_PLACES))
			HideAll()
			r:Log("numbers: red numbers in a shot = that wash colours them; white/yellow = drawn over it")
		end },
		{ key = "textcolor", title = "one orange on plain texts and on our name",
			proven = "tintlayer queue qa58e, 2026-12-26: plain text on a plate shifts as our name does (rule forever.plate.text-color-shift)",
			run = function(r)
			local Steps = ns.TestSteps
			-- (The two that need no NPC first, in the game's own font.)
			local ui = PlainText("UI", UIParent)
			ui:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
			r:Shot("textcolor UI: plain text on UIParent", { behind = ui })
			ui:Hide()
			local world = PlainText("WORLD", WorldFrame)
			world:SetPoint("CENTER", WorldFrame, "CENTER", 0, 120)
			r:Shot("textcolor WORLD: plain text on WorldFrame", { behind = world })
			world:Hide()
			-- (CineMode off: the same plain text on the game's own plate.)
			if not Steps.Need(r, "anyPlate") then return r:Skip("no nameplate came up") end
			local anyPlate = AnyPlate()
			if not anyPlate then return r:Fail("the nameplate went away before its shot") end
			local off = PlainText("OFF", anyPlate.UnitFrame)
			off:SetPoint("BOTTOM", anyPlate.UnitFrame, "TOP", 0, 30)
			r:Shot("textcolor OFF: plain text on the game's plate, CineMode off", { behind = off })
			off:Hide()
			r:Set("nameServiceShow", "name")
			r:Set("plateNameStyle", true)
			r:Set("handleNames", true)
			if not Steps.ServiceNames(r, ns.RefreshPlateNameStyle) then return end
			if not Steps.Need(r, "ourName") then
				Steps.Cine(r, false)
				return r:Skip("no name of ours came up")
			end
			r:Prompt("Hands off: 3 screenshots.", nil, 8, nil, true)
			world:Show()
			r:Shot("textcolor WORLDON: plain text on WorldFrame, CineMode on", { behind = world })
			world:Hide()
			local plate, ours = NamedPlate()
			if not plate then
				Steps.Cine(r, false)
				return r:Fail("the name went away before the plate's shots")
			end
			local font, size, flags = ours:GetFont()
			r:Log(("textcolor: our name's font %s %s %s, alpha %s, color %s; vignetteStrength %s"):format(ns.TestKit.Shown(font),
				ns.TestKit.Shown(size), ns.TestKit.Shown(flags), Steps.Show(ours:GetAlpha()), Steps.Show((ours:GetTextColor())),
				tostring(ns.db and ns.db.vignetteStrength)))
			local mine = PlainText("PLATE", ours:GetParent(), font, size, flags)
			mine:SetPoint("BOTTOM", ours, "TOP", 0, 30)
			r:Shot("textcolor PLATE: plain text on the plate, our name's font", { behind = mine })
			mine:Hide()
			-- (Our name repainted by its own redraws: the orange set again till the shot is taken.)
			local function Paint() ours:SetTextColor(ORANGE[1], ORANGE[2], ORANGE[3]) end
			Paint()
			painter = C_Timer.NewTicker(0.02, Paint)
			r:Shot("textcolor OURS: our own name", { behind = ours })
			local same = ns.PlateNameText(plate) == ours
			HidePlain()
			if ns.RefreshPlateNameStyle then ns.RefreshPlateNameStyle() end
			Steps.Cine(r, false)
			r:Verdict(same, "6 shots taken, our name in sight to the end (its color is read off the shots)")
		end },
	},
})
