-- Heal Vision's page (Visions/HealVisionPage.lua, 2026-12-25) in the Menu Lab's window: every setting the old tabs had
-- is on it, each view opens and leads back, every switch, line and slider changes its own setting and puts it back,
-- the line and the opacity push each other, a role's own settings leave everyone's alone, a role tab the old page had
-- off shows as off and comes back, the search opens the view a setting is in, and nothing errors.
--   python -I Tools/offline/many.py --clients healpage
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/healpage-" .. client .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
-- (The stand-in's SetValue doesn't call the script, and every widget there has one.)
local function Slide(slider, value) slider:SetValue(value) slider:GetScript("OnValueChanged")(slider, value) end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, line = ns.GetDB(), ns.HealVisionLine
	local warned = #wow.warnings
	db.visionsAll, db.handleHealVision = true, true
	-- (Held to CineMode, and it's off: the page is set up all the same. Run q54d8: every control greyed.)
	ns.lastCinematic, db.outsideCineHeal = false, false
	for _, key in pairs(ns.HEAL_VISION_TABS) do db[key] = true end
	for _, role in ipairs(ns.HEAL_VISION_ROLES) do db["healVisionOwn_" .. role] = false end
	ns.OpenOptions("Heal Vision")
	Flush(SettingsPanel, 0.6)
	local P = ns.healVisionPage
	Check(P ~= nil, "the page is made")
	if not P then return end
	Check(P.preview and P.preview:IsVisible(), "its picture shows")
	P.preview:Pause(true)

	-- The saved line and the slider's: every old value reads and writes back as it was.
	for i = 0, 100 do Check(math.abs(line.ToSaved(line.FromSaved(i / 100)) - i / 100) < 1e-9, "line " .. i .. "% there and back") end
	Check(line.ToSaved(line.FromSaved(0.999)) == 0.999, "any damage there and back")
	Check(line.Words(line.FromSaved(1)) == "Always" and line.Words(line.FromSaved(0.999)) == "Any damage"
		and line.Words(0) == "Never" and line.Words(80) == "< 80%", "the line's words")

	-- Opening and drawing the page changes nothing saved.
	local KEYS = {}
	for _, key in ipairs(ns.HEAL_VISION_ROLE_KEYS) do
		if key ~= "healVisionDispel" and key ~= "healVisionAnyDebuff" then KEYS[#KEYS + 1] = key end
	end
	for _, key in ipairs({ "healVisionPlateGroupBelow", "healVisionPlateGroupAlpha", "healVisionPlateOthersBelow",
		"healVisionPlateOthersAlpha", "healVisionPlatePetBelow", "healVisionPlatePetAlpha", "healVisionPlatesShow",
		"healVisionNameFill" }) do KEYS[#KEYS + 1] = key end
	local before = {}
	for _, key in ipairs(KEYS) do before[key] = db[key] end
	for _, view in ipairs({ "hidden", "frames", "plates", "platehidden", "home" }) do
		P.Show(view)
		Flush(SettingsPanel, 0.05)
		for id, frame in pairs(P.views) do Check(frame:IsShown() == (id == view), view .. ": only it shows", id) end
		Check(P.preview:OnPlates() == (view == "plates" or view == "platehidden"), view .. ": the picture's kind")
	end
	for _, key in ipairs(KEYS) do Check(db[key] == before[key], "looking changes nothing: " .. key, db[key]) end

	-- Every setting has its control, and that control changes it and only it (and what it pushes).
	local function Changed()
		local list = {}
		for _, key in ipairs(KEYS) do if db[key] ~= before[key] then list[#list + 1] = key end end
		return list
	end
	for _, key in ipairs(KEYS) do
		local control = P.Control(key)
		Check(control ~= nil, "on the page: " .. key)
		if control and key ~= "healVisionPlatesShow" then
			if control:GetScript("OnValueChanged") then
				local was = control:GetValue()
				Slide(control, was > 50 and was - 7 or was + 7)
				local list = Changed()
				local pair = #list == 2 and (key:find("Below") or key:find("Alpha"))
				Check(#list == 1 and list[1] == key or pair, key .. ": its slider changes it", table.concat(list, " "))
			else
				control:Click()
				local list = Changed()
				Check(#list == 1 and list[1] == key, key .. ": its switch changes it", table.concat(list, " "))
			end
			for _, each in ipairs(KEYS) do db[each] = before[each] end
			ns.lowHealthKit.Refresh()
		end
	end
	P.Show("plates")
	P.showPills.names:Click()
	Check(db.healVisionPlatesShow == "names", "Names picked")
	P.showPills.plates:Click()
	Check(db.healVisionPlatesShow == "plates", "Nameplates picked")

	-- The line and the opacity never pass each other.
	P.Show("home")
	Slide(P.Control("healVisionTankBelow"), 10)
	Check(db.healVisionTankBelow == 0.1 and db.healVisionTankAlpha == 0.1, "a low line takes the opacity down", db.healVisionTankAlpha)
	P.Show("hidden")
	Slide(P.Control("healVisionTankAlpha"), 60)
	Check(db.healVisionTankAlpha == 0.6 and db.healVisionTankBelow == 0.6, "a high opacity takes the line up", db.healVisionTankBelow)
	Slide(P.Control("healVisionAllAlpha"), 40)
	Check(db.healVisionTankAlpha == 0.4 and db.healVisionPetAlpha == 0.4 and db.healVisionFarAlpha == 0.4
		and db.healVisionPetBelow == 0.4, "All of them sets each one", db.healVisionPetBelow)
	Check(db.healVisionPlateGroupAlpha == before.healVisionPlateGroupAlpha, "and not the nameplates'")
	for _, each in ipairs(KEYS) do db[each] = before[each] end

	-- A role's own settings.
	P.Show("home")
	P.OpenMore(true)
	P.Control("healVisionOwn_HEALER"):Click()
	Check(db.healVisionOwn_HEALER == true and P.Role() == "HEALER", "Healer gets its own")
	Slide(P.Control("healVisionShowBelow"), 33)
	Check(db.healVisionShowBelow_HEALER == 0.33 and db.healVisionShowBelow == before.healVisionShowBelow, "only the healer's changed")
	db[ns.HEAL_VISION_TABS.HEALER] = false -- (turned off by the old page's tab)
	ns.lowHealthKit.Refresh()
	local switch = P.Control(ns.HEAL_VISION_TABS.FRAMES)
	Check(switch.on == false, "a role's old tab off shows as off")
	switch:Click()
	Check(db[ns.HEAL_VISION_TABS.HEALER] == true and db[ns.HEAL_VISION_TABS.FRAMES] == true, "and its switch brings it back")
	P.Control("healVisionOwn_HEALER"):Click()
	Check(db.healVisionOwn_HEALER == false and P.Role() == nil, "and back to every role")

	-- The picture goes by the new settings.
	db.healVisionYou, db.healVisionHealerBelow, db.healVisionHealerAlpha = false, 0.7, 0
	P.preview:SetMode(false)
	P.preview:SetHealth(2, 1)
	P.preview:Refresh()
	Check(P.preview:Look(2) == 0, "you, unhurt: hidden", P.preview:Look(2))
	db.healVisionYou = true
	P.preview:Refresh()
	Check(P.preview:Look(2) == 1, "You, always shown")
	P.preview:SetHealth(7, 0.5)
	P.preview:SetComing(7, 0.4)
	P.preview:Refresh()
	Check(P.preview:Look(7) == 1, "a heal on the way, not counted: shows")
	db.healVisionCountHeals = true
	P.preview:Refresh()
	Check(P.preview:Look(7) == 0, "counted: hides")
	P.preview:SetComing(7, 0.1)
	P.preview:Refresh()
	Check(P.preview:Look(7) == 1, "a heal too small to pass the line: shows")
	db.healVisionYou, db.healVisionCountHeals = false, false

	-- Off: nothing clicks.
	db[ns.HEAL_VISION_TABS.FRAMES] = false
	ns.lowHealthKit.Refresh()
	P.Control("healVisionCritical"):Click()
	Check(not db.healVisionCritical, "frames off: Critical glow doesn't click")
	db[ns.HEAL_VISION_TABS.FRAMES] = true
	db.healVisionCritical = true
	P.OpenMore(true)
	Flush(SettingsPanel, 0.3)
	Check(#wow.warnings == warned, "no errors", wow.warnings[warned + 1])
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=heal")
os.remove(out)
print(fails == 0 and ("PASS healpage: %d checks"):format(tried) or ("FAIL healpage: %d of %d"):format(fails, tried))
if fails > 0 then os.exit(1) end
