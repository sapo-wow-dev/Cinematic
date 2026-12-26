-- /cine debug styleown: Enable Style off keeps names over heads, the Zones' tint and the Visions' looks
-- (2026-12-25, the user: "if someone disables style it will break a lot of things they dont intend"; card
-- Tools/audits/2026-12-25-style-only-the-games-frames.md, ledger Tools/tests/style-own.md). CineMode on. Every
-- switch is the real Enable Style, clicked. One need: a service NPC near (an innkeeper, a vendor). Steps:
--   1 setup   Style, Visions, Zones, Name Style on; the page opened; the control: our names drawn, the zone tint drawn
--   2 off     Enable Style clicked off: names still ours at the same size, the far names' hold still on (Forever),
--             the zone tint still drawn, the Visions' looks still on; the action bars' style off. A shot each way
--   3 before  as someone who had Style off before the update has it (the marker, Name Style off): the game's names,
--             no zone look; Enable Style clicked on: the marker gone, the zone look back; off again: it stays
-- Into CinematicDB.styleOwnTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local PAGE = "Style General"
local OURS = { "lowHealthStyle", "rollStyle", "emoteStyle", "visionsStyle", "tintStyle" }

local function Plain(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end
-- On screen: shown, and its own alpha times its parent's (a font string's own reads 1 under a faded plate).
local function Seen(region)
	if not region or not Plain(region.IsVisible, region) then return false end
	local parent = Plain(region.GetParent, region)
	local above = parent and parent.GetEffectiveAlpha and Plain(parent.GetEffectiveAlpha, parent) or 0
	return (Plain(region.GetAlpha, region) or 0) * above > 0.05
end
-- The names on plates now: how many are ours, how many the game's, and the size of ours' text seen (the name, else its
-- title), by unit. (qe3a6: by plate, and the unseen name's: 14 read as 17 with every title the same to the pixel.)
-- (Ours: our text in use on the plate, and it or its title seen. qb832: an innkeeper showing the title alone has our
-- name at alpha 0, read as "none of ours", and the game's name under a faded plate as drawn.)
local function Names()
	local ours, game, sizes = 0, 0, {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local text = ns.PlateNameText and ns.PlateNameText(plate)
		if text and (Seen(text) or Seen(ns.PlateLine2Text(plate))) then
			ours = ours + 1
			local seen = Seen(text) and text or ns.PlateLine2Text(plate)
			local ok, _, height = pcall(seen.GetFont, seen)
			local unit = Steps.UnitOf(plate)
			local guid = unit and Plain(UnitGUID, unit)
			if guid then sizes[guid] = ok and Steps.Num(height) or nil end
		elseif not text and (Seen(plate.UnitFrame and plate.UnitFrame.name) or Seen(ns.PlateLine2Text(plate))) then
			game = game + 1
		end
	end
	return ours, game, sizes
end
local function FindSwitch(root, key, depth)
	if (depth or 0) > 16 then return end
	if root.key == key and root.GetScript and root:GetScript("OnClick") then return root end
	for _, kid in ipairs({ root:GetChildren() }) do
		if not (kid.IsForbidden and kid:IsForbidden()) then
			local found = FindSwitch(kid, key, (depth or 0) + 1)
			if found then return found end
		end
	end
end
local function OpenPage(r)
	for _ = 1, 3 do
		pcall(ns.OpenOptions, PAGE)
		r:Sleep(1.5)
		local canvas = ns.settingsCanvases and ns.settingsCanvases[PAGE]
		if canvas and canvas:IsVisible() then return canvas end
	end
	r:Fail(PAGE .. " didn't open")
end
-- Enable Style put to want by a click on its own switch, then the settings closed.
local function Click(r, want, shot)
	local canvas = OpenPage(r)
	if not canvas then return false end
	local switch = FindSwitch(canvas, "styleGeneral") or (_G.SettingsPanel and FindSwitch(_G.SettingsPanel, "styleGeneral"))
	if not switch then r:Fail("no Enable Style switch found") return false end
	if (ns.db.styleGeneral and true or false) ~= want then switch:Click("LeftButton") end
	r:Sleep(1)
	if shot then r:Shot(shot, { behind = _G.SettingsPanel }) end
	if _G.SettingsPanel and not InCombatLockdown() then HideUIPanel(_G.SettingsPanel) end
	r:Sleep(4) -- (the tint's fade and tick, the names redrawn)
	local took = (ns.db.styleGeneral and true or false) == want
	r:Verdict(took, "Enable Style clicked " .. (want and "on" or "off"))
	return took
end
local function State(r, label)
	local ours, game, sizes = Names()
	local size = select(2, next(sizes))
	local far = ns.plates and ns.plates.FAR_NAME_CVARS
	local tint = ns.tintDrawn or {}
	local s = { ours = ours, game = game, sizes = sizes, held = far and far.active and true or false,
		level = Steps.Num(tint.level) or 0, preset = tint.preset, looks = {} }
	for _, key in ipairs(OURS) do s.looks[key] = ns.StyleOn(key, ns.db) and true or false end
	s.bars = ns.StyleOn("abStyle", ns.db) and true or false
	r:Log(("%s: names ours %d game's %d size %s, far hold %s (nameplateMinScale %s), tint %s at %.3f, bars %s, looks %s, marker %s"):format(
		label, ours, game, tostring(size), tostring(s.held), tostring(GetCVar("nameplateMinScale")), tostring(s.preset), s.level,
		tostring(s.bars), table.concat((function()
			local out = {}
			for _, key in ipairs(OURS) do out[#out + 1] = key .. "=" .. tostring(s.looks[key]) end
			return out
		end)(), " "), tostring(ns.db.styleOffOld)))
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		if unit and ns.PlateServiceKind(plate, unit) then
			r:Log(("  %s: %s; our text in use %s, seen %s, title seen %s"):format(label, tostring(Plain(ns.DescribePlateNameKept, unit, plate)),
				tostring(ns.PlateNameText(plate) ~= nil), tostring(Seen(ns.PlateNameText(plate))), tostring(Seen(ns.PlateLine2Text(plate)))))
		end
	end
	r:Shot(label)
	return s
end
local before -- step 1's state, the control

ns.TestKit.Define({
	name = "styleown",
	key = "styleOwnTest",
	title = "Enable Style off keeps our own looks",
	about = "Enable Style clicked off: names over heads, the zone tint and the Visions keep their looks",
	needs = "a service NPC near (an innkeeper, a vendor), out of combat",
	cineMode = true,
	gamepad = false, -- (a settings page clicked with the mouse)
	files = { "Core.lua", "Style/StylePages.lua", "Style/StyleThemes.lua", "Style/GeneralStyle.lua" },
	settings = { "styleGeneral", "styleOffOld", "plateNameStyle", "handleNames", "visionsAll", "visualEffects", "tintStyle", "tintPage",
		"tintAlways", "tintPreset", "tintStrength", "tintPreviewHour", "abStyle", "lowHealthStyle", "rollStyle", "emoteStyle", "visionsStyle" },
	steps = {
		{ key = "setup", title = "everything on, and the control", run = function(r)
			if not ns.ModuleLoaded("style") then return r:Skip("Style is left out: nothing to turn off") end
			for _, key in ipairs({ "styleGeneral", "plateNameStyle", "handleNames", "visionsAll", "visualEffects", "tintStyle", "tintPage",
				"tintAlways", "abStyle", "lowHealthStyle", "rollStyle", "emoteStyle", "visionsStyle" }) do r:Set(key, true) end
			r:Set("styleOffOld", false)
			r:Set("tintPreset", "zonetime")
			r:Set("tintStrength", 1)
			r:Set("tintPreviewHour", -1)
			ns.RefreshTint()
			if not Steps.ServiceNames(r, ns.RefreshPlateNameStyle) then return end
			if not Steps.Need(r, "serviceName") then return end
			r:Sleep(3)
			before = State(r, "Style on")
			r:Verdict(before.ours > 0, "control: our names drawn")
			r:Verdict(before.preset == "zonetime" and before.level > 0.02, "control: the zone tint drawn")
			r:Verdict(before.bars, "control: the action bars' style on")
		end },
		{ key = "off", title = "Enable Style off", run = function(r)
			if not before then return r:Skip("step 1 didn't get to its control") end
			if not Click(r, false, "Style General, Enable Style off") then return end
			local now = State(r, "Style off")
			if before.ours > 0 then
				r:Verdict(now.ours > 0, "names over heads still ours")
				-- (The same unit's, within 10%: a name's size goes by the camera's distance.)
				local same, was, is = 0, nil, nil
				for guid, size in pairs(now.sizes) do
					local old = before.sizes[guid]
					if old then
						same = same + 1
						if not was or math.abs(size / old - 1) > math.abs(is / was - 1) then was, is = old, size end
					end
				end
				if same == 0 then r:Skip("no name up both times to compare its size")
				else r:Verdict(math.abs(is / was - 1) < 0.1, ("their size the same on %d units, most changed %.2f, was %.2f"):format(same, is, was)) end
			else
				r:Skip("names: none of ours up in step 1")
			end
			r:Verdict(now.held == before.held, "the far names' hold as before: " .. tostring(now.held))
			r:Verdict(now.preset == before.preset and now.level > 0.02, "the zone tint still drawn")
			for _, key in ipairs(OURS) do r:Verdict(now.looks[key], key .. " still on") end
			r:Verdict(not now.bars, "the action bars' style off")
			Click(r, true)
		end },
		{ key = "before", title = "who had Style off before the update", run = function(r)
			if not before then return r:Skip("step 1 didn't get to its control") end
			if not Click(r, false) then return end
			r:Set("plateNameStyle", false)
			r:Set("styleOffOld", true)
			ns.RefreshPlateNameStyle()
			ns.RefreshTint()
			r:Sleep(4)
			local old = State(r, "Style off since before")
			r:Verdict(old.ours == 0 and not ns.NameStyleOn(), "names the game's, as they had them")
			-- (The zone tint itself stays, in its usual colors: Tint.lua's parts go by tintStyle's own tick, never by Enable
			-- Style, before the update too. qe3a6 wanted it gone.)
			r:Verdict(not old.looks.tintStyle and old.level > 0.02, "their own zone colors not used, the usual tint drawn, as they had it")
			if not Click(r, true) then return end
			r:Verdict(ns.db.styleOffOld == false, "Enable Style on: the marker gone")
			r:Verdict(ns.StyleOn("tintStyle", ns.db), "the zone look on")
			if not Click(r, false) then return end
			local after = State(r, "Style off again")
			r:Verdict(after.looks.tintStyle and after.preset == "zonetime", "off again: the zone look stays")
			Click(r, true)
		end },
	},
})
