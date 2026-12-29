-- Interface > Cooldown Manager's one page (Style/CooldownPage.lua), in the Menu Lab's window with a shaman's spells:
-- every view opens clean and fits; every control changes a saved setting and Undo puts all of it back; what players had
-- (the old page or a tab off, a bar off, a scene's rule) shows as it did, and picking a look changes only that look.
--   python -I Tools/offline/many.py --all "cooldownpage forever views" "cooldownpage forever use sample" "cooldownpage retail use new" ...
-- arg 2: views (arg 3: a language: long, deDE...), use (arg 3: sample, scene, new), keep, cost, kit (the in-game test on the stand-in; arg 3: sample,
--   new, or a saved-settings file to rehearse on that player's), or shot:<view>[:new][:full] to leave it open for a picture.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3]
local shot = what:find("^shot:") ~= nil
local out = "Tools/style-lab/out/cooldownpage-" .. client .. "-" .. what:gsub("%W", "-") .. (lang or ""):gsub("%W", "-") .. ".json"
local fails, tried, said = 0, 0, {}
local function Check(ok, text, more)
	tried = tried + 1
	if ok then return end
	fails = fails + 1
	if not said[text] then said[text] = true print("FAIL " .. text .. (more and " (" .. tostring(more) .. ")" or "")) end
end
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, words = {}, {}
	for key in pairs(v) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do words[#words + 1] = tostring(key) .. "=" .. Ser(v[key]) end
	return "{" .. table.concat(words, ",") .. "}"
end
-- A shaman's: { id, bar, name, icon, cooldown (seconds), aura, ring }.
local SPELLS = {
	{ 8050, "essential", "Flame Shock", "Spell_Fire_FlameShock", 6, "target" }, { 8042, "essential", "Earth Shock", "Spell_Nature_EarthShock", 6 },
	{ 17364, "essential", "Stormstrike", "Ability_Shaman_Stormstrike", 10 }, { 421, "essential", "Chain Lightning", "Spell_Nature_ChainLightning", 6 },
	{ 403, "essential", "Lightning Bolt", "Spell_Nature_Lightning", 0 }, { 8177, "utility", "Grounding Totem", "Spell_Nature_GroundingTotem", 15 },
	{ 2484, "utility", "Earthbind Totem", "Spell_Nature_StrengthOfEarthTotem02", 15 }, { 8143, "utility", "Tremor Totem", "Spell_Nature_TremorTotem", 0 },
	{ 2645, "utility", "Ghost Wolf", "Spell_Nature_SpiritWolf", 0 }, { 16188, "utility", "Nature's Swiftness", "Spell_Nature_RavenForm", 180 },
	{ 324, "buffs", "Lightning Shield", "Spell_Nature_LightningShield", 0, nil, true }, { 24398, "buffs", "Water Shield", "Ability_Shaman_WaterShield", 0, nil, true },
	{ 16280, "buffs", "Flurry", "Ability_GhoulFrenzy" }, { 16166, "buffs", "Elemental Mastery", "Spell_Nature_WispHeal" },
	{ 2825, "bars", "Bloodlust", "Spell_Nature_BloodLust" }, { 16190, "bars", "Mana Tide Totem", "Spell_Frost_SummonWaterElemental" },
}
local FULL = { essential = 9, utility = 7, buffs = 6, bars = 4 }
local OTHER = { 8056, "other", "Frost Shock", "Spell_Frost_FrostShock", 6 }
local BY = { [8056] = OTHER }
for _, s in ipairs(SPELLS) do BY[s[1]] = s end
local function Spells(ns, full, none)
	local list = {}
	for _, s in ipairs(none and {} or SPELLS) do list[#list + 1] = { id = s[1], group = s[2] } end
	if full then
		for bar, n in pairs(FULL) do
			for i = 1, n do
				local id = 90000 + #list
				BY[id] = { id, bar, "Fire Elemental " .. i, "Spell_Fire_FireBolt", 30 }
				list[#list + 1] = { id = id, group = bar }
			end
		end
	end
	ns.CooldownManagerSpells = function() return list end
end
local function Fake(ns)
	C_Spell = C_Spell or {}
	C_ClassColor = { GetClassColor = function() return { r = 0, g = 0.44, b = 0.87 } end }
	RAID_CLASS_COLORS = { SHAMAN = C_ClassColor.GetClassColor() }
	UnitClass = function() return "Shaman", "SHAMAN", 7 end
	C_Spell.GetSpellName = function(id) return BY[id] and BY[id][3] or "Spell " .. tostring(id) end
	C_Spell.GetSpellTexture = function(id) return "Interface\\Icons\\" .. (BY[id] and BY[id][4] or "INV_Misc_QuestionMark") end
	GetSpellBaseCooldown = function(id) return BY[id] and (BY[id][5] or 0) * 1000 or 0 end
	ns.CooldownSpellAura = function(id) return BY[id] and BY[id][6] or nil end
	ns.CooldownRingFits = function(id) return BY[id] and BY[id][7] or false end
	ns.CooldownTicksFits = client == "forever" and function(id) return BY[id] and BY[id][6] ~= nil end or function() return false end
	ns.CooldownSpellIsYours = function() return true end
	ns.ReadSpellKeys = function() return { [8050] = "1", [8042] = "2", [17364] = "3", [421] = "4", [403] = "5", [8177] = "F" } end
end
local CDM = { "cooldownReadyOnly", "cooldownReadyEarly", "cooldownEarlyOn", "cooldownRechargeOnly", "cooldownNeedsPower", "cooldownReadyAnyTime",
	"cooldownGroupDefaults", "cooldownProcOnly", "cooldownMissingOnly", "cooldownAlwaysShow", "cooldownNeverShow", "cooldownBuffMode",
	"cooldownBuffGroups", "cooldownFlashReady", "cooldownPlaceGroups", "cooldownSpellCells", "cooldownBuffCells", "cooldownGroupCells", "cooldownRowSettings" }
local function Copy(v)
	if type(v) ~= "table" then return v end
	local t = {}
	for k, each in pairs(v) do t[k] = Copy(each) end
	return t
end
-- As the mock's sample: two scenes, a few choices of its own.
local function Sample(ns, kind)
	local db = ns.GetDB()
	for _, name in ipairs(CDM) do db[name] = Copy(ns.DEFAULTS[name]) or {} end
	for _, tab in pairs(ns.CDM_TABS) do db[tab] = true end
	db.cdmStyle, db.styleGeneral = false, true
	for i = 1, 3 do db["tabOn:" .. ns.CDM_STYLE_TABS .. ":" .. i] = nil end
	for key, value in pairs(ns.DEFAULTS) do if type(key) == "string" and (key:find("^cdm") or key:find("^cooldownFlash")) and type(value) ~= "table" then db[key] = value end end
	if kind == "new" then return end
	local a, b = ns.AddCooldownGroup(), ns.AddCooldownGroup()
	a.name, a.combat, a.places = "Dungeon fights", "combat", { dungeon = true }
	b.name, b.combat, b.places = "Raid bosses", "combat", { raid = true }
	if kind == "full" then
		for i, name in ipairs({ "Raid pulls", "Dungeon runs", "Arena" }) do
			local g = ns.AddCooldownGroup()
			g.name, g.places = name, i == 1 and { raid = true } or i == 2 and { dungeon = true } or {}
		end
	end
	ns.CooldownSetOtherwise("spell", 421, "essential", "ready")
	ns.CooldownSetReadyPart("spell", 421, "essential", "power", true)
	ns.CooldownSetOtherwise("spell", 2645, "utility", "never")
	ns.CooldownSetOtherwise("spell", 8056, "other", "ready")
	ns.CooldownSetOtherwise("group", "utility", "utility", "ready")
	ns.SetCooldownBuffGroup({ 324, 24398 })
	ns.CooldownSetOtherwise("buff", 324, "buffs", "missing")
	ns.CooldownLookSet("ring", "buff", 324, "on")
	ns.CooldownLookSet("notBuff", "spell", 8050, "both")
	ns.CooldownLookSet("keybinds", "group", "essential", true)
	ns.CooldownLookSet("flash", "spell", 421, true)
	ns.SetCooldownCell("spell", 421, a.id, "always")
	ns.SetCooldownCell("buff", 16280, a.id, "hidden")
	ns.SetCooldownCell("group", "utility", b.id, "never")
end
local function Views(P)
	local list = { { "home" }, { "icons" }, { "drain" }, { "both" }, { "flash" }, { "gradient" }, { "amount" } }
	if #P.bars.other > 0 then list[#list + 1] = { "other" } end
	for _, tab in ipairs({ "essential", "utility", "buffs", "bars" }) do
		list[#list + 1] = { "sel", tab }
		list[#list + 1] = { "showin", tab }
	end
	list[#list + 1] = { "showin", "all" }
	for uid, item in pairs(P.items) do if item.id and item.id < 90000 then list[#list + 1] = { "sel", uid } end end
	return list
end
local function Open(P, view)
	P.Home()
	if view[2] == "all" then P.pages.home.showin:Click()
	elseif view[1] == "sel" or view[1] == "showin" then
		P.Pick(view[2])
		if view[1] == "showin" then P.Go("showin", view[2]) end
	elseif view[1] ~= "home" then P.Go(view[1], view[2]) end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db = ns.GetDB()
	local P = ns.cooldownPage
	if not P then return Check(false, "the page is there") end
	if shot then return end
	local warned = #wow.warnings
	local function Snap()
		local made = {}
		for key, value in pairs(db) do if key ~= "log" and key ~= "hubLastTab" and key ~= "hubLastLook" and key ~= "cooldownGroupNextId" and type(key) == "string" then made[key] = Ser(value) end end
		return made
	end
	local function Diff(a, b)
		local words = {}
		for key, value in pairs(a) do if b[key] ~= value then words[#words + 1] = key .. ": " .. value .. " > " .. tostring(b[key]) end end
		for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. value end end
		return words
	end
	local function State(kind)
		Sample(ns, kind)
		Spells(ns, kind == "full")
		if ns.BumpSettings then ns.BumpSettings() end
		P.scene = 0
		P.List()
		P.Home()
	end
	Fake(ns)
	Spells(ns)
	Sample(ns, "sample")
	ns.OpenOptions(P.PAGE)
	Flush(SettingsPanel, 0.6)
	Check(P.under and P.under:IsVisible(), "the page opens")
	if not (P.under and P.under:IsVisible()) then return end
	-- The words and controls of a page's rows, apart and inside it.
	local function Rows(frame, list)
		list = list or {}
		for _, child in ipairs({ frame:GetChildren() }) do
			if child:IsShown() then
				if type(child.name) == "table" and child.name.GetStringWidth and child:GetWidth() > 100 then list[#list + 1] = child end
				Rows(child, list)
			end
		end
		return list
	end
	if what == "views" then
		for _, kind in ipairs({ "sample", "new", "full" }) do
			State(kind)
			local before = Snap()
			local views = Views(P)
			for _, group in ipairs(ns.CooldownPlaceGroups()) do views[#views + 1] = { "scene", group.id } end
			for _, scene in ipairs({ 0, ns.CooldownPlaceGroups()[1] and ns.CooldownPlaceGroups()[1].id or 0 }) do
				P.scene = scene
				for _, view in ipairs(views) do
					Open(P, view)
					Flush(SettingsPanel, 0.05)
					local name = kind .. " " .. view[1] .. " " .. tostring(view[2] or "")
					local page = P.pages[view[1]]
					Check(P.View().t == view[1] and page and page:IsShown(), name .. " opens", P.View().t)
					if view[1] ~= "other" then Check((P.canvas.scroll:GetVerticalScrollRange() or 0) < 1, name .. ": no scroll bar", P.canvas.scroll:GetVerticalScrollRange()) end
					for _, row in ipairs(Rows(page)) do
						local words, right = row.name:GetStringWidth(), nil
						if row.name:GetWidth() > 0 then words = math.min(words, row.name:GetWidth()) end
						for _, at in ipairs({ row.control or row.switch or row.box or row.sum or false, row.chips and row.chips[1] or false }) do
							if at and at ~= true and at.GetLeft and at:IsShown() and at:GetLeft() then
								local left = at.words and not at.dots and at.words.GetStringWidth and at == row.sum and at:GetRight() - at:GetStringWidth() or at:GetLeft()
								right = math.min(right or 1e9, left)
							end
						end
						if right and row.name:IsShown() and row.name:GetLeft() then
							Check(right - row.name:GetLeft() - words >= 2, name .. " > " .. tostring(row.name:GetText()) .. ": its name and control apart", ("%.0f"):format(right - row.name:GetLeft() - words))
						end
					end
					-- (All the bars inside the stage.)
					for _, tab in ipairs({ "essential", "utility", "buffs", "bars" }) do
						Check(#P.bars[tab] > 0, kind .. ": " .. tab .. " has its icons")
					end
				end
			end
			Check(#Diff(before, Snap()) == 0, kind .. ": opening views changes nothing", table.concat(Diff(before, Snap()), " | "):sub(1, 300))
		end
		State("new")
		Spells(ns, false, true)
		P.List()
		P.Home()
		Check(P.none:IsShown(), "no spells: says so")
	elseif what == "use" then
		local function Try(name, fn, same)
			local before = Snap()
			local ok, err = pcall(fn)
			if not ok then return Check(false, name, err) end
			if #Diff(before, Snap()) == 0 then return Check(same, name .. ": changes nothing") end
			Check(ns.CanUndoEdit(ns.EditsPage()), name .. ": Undo is there")
			local n = 0
			while ns.CanUndoEdit(ns.EditsPage()) and #Diff(before, Snap()) > 0 and n < 3 do ns.UndoHere() n = n + 1 end
			local left = Diff(before, Snap())
			Check(#left == 0 and n == 1, name .. ": Undo puts it back", n .. ": " .. table.concat(left, " | "):sub(1, 300))
		end
		local function Press(b) return function() b:Click() end end
		-- (arg 3: sample, scene or new, a third of the clicks each, to run side by side; the rest with new.)
		for _, kind in ipairs(lang == "new" and { "new" } or { "sample" }) do
			State(kind)
			local list = Views(P)
			local first = ns.CooldownPlaceGroups()[1]
			for _, scene in ipairs({ lang == "scene" and first.id or 0 }) do
				P.scene = scene
				for _, view in ipairs(list) do
					local name = kind .. (scene ~= 0 and " scene " or " ") .. view[1] .. " " .. tostring(view[2] or "")
					local function Each(find)
						Open(P, view)
						local n = #find(P.pages[view[1]])
						for i = 1, n do
							Open(P, view)
							local each = find(P.pages[view[1]])[i]
							if each then Try(name .. " > " .. each[1], each[2], each[3]) end
						end
					end
					if view[1] == "sel" then
						Each(function(page)
							local found = {}
							local off = page.when.shield and page.when.shield:IsShown()
							if off then return found end
							for _, b in ipairs(page.when.choices) do
								if b:IsShown() then found[#found + 1] = { "mode " .. b.mode, Press(b), b.mine:IsShown() } end
							end
							for _, row in ipairs(Rows(page)) do
								local label = tostring(row.name:GetText())
								local control = row.control or row.switch
								if row.own and row.own:IsShown() then found[#found + 1] = { label .. " dot", Press(row.own) } end
								if control and control:IsShown() and not rawget(control, "SetWords") then found[#found + 1] = { label, Press(control) }
								elseif control and control:IsShown() then
									found[#found + 1] = { label .. " list", function()
										local values = {}
										local real = ns.Studio.C.OpenList
										ns.Studio.C.OpenList = function(_, options, now, pick) values = { options, now, pick } end
										control:Click()
										ns.Studio.C.OpenList = real
										for _, o in ipairs(values[1] or {}) do if o.value ~= values[2] then return values[3](o.value) end end
									end }
								elseif row.box then
									found[#found + 1] = { label, function() row.box.was = nil row.box:SetText("2.5") row.box:GetScript("OnEditFocusLost")(row.box) end }
								end
								for _, mini in ipairs(row.minis or {}) do if mini:IsShown() then found[#found + 1] = { label .. " " .. mini.item.id, Press(mini) } end end
							end
							if page.when.own:IsShown() then found[#found + 1] = { "mode dot", Press(page.when.own) } end
							if page.head.switch and page.head.switch:IsShown() then found[#found + 1] = { "the bar's switch", Press(page.head.switch) } end
							return found
						end)
					elseif view[1] == "showin" then
						Each(function(page)
							local found = { { "Always", Press(page.always.switch) } }
							for _, row in ipairs({ page.combat, page.place, page.owns:IsShown() and page.owns or nil }) do
								for _, chip in ipairs(row.chips) do if chip:IsShown() then found[#found + 1] = { "chip " .. chip.words:GetText(), Press(chip) } end end
							end
							return found
						end)
					elseif view[1] == "home" then
						Each(function(page)
							local found = {}
							for _, row in ipairs(Rows(page)) do if row.switch then found[#found + 1] = { "switch", Press(row.switch) } end end
							for _, line in ipairs(page.lines) do if line.own:IsShown() then found[#found + 1] = { line.view .. " dot", Press(line.own) } end end
							return found
						end)
					elseif P.ROWS[view[1]] then
						Each(function(page)
							local found = {}
							for _, frame in ipairs(page.box.rows) do
								local row, control = frame.row, frame.control
								if frame:IsShown() then
									for _, b in ipairs(control and (control.buttons or control.dots) or {}) do
										if b:IsShown() and not b.on and b.value ~= nil then found[#found + 1] = { row.l .. " " .. tostring(b.value), Press(b) } end
									end
									if row.t == "sw" then found[#found + 1] = { row.l, Press(control) } end
									if row.t == "slide" then
										found[#found + 1] = { row.l, function()
											local s = control.slider
											local lo, hi = s:GetMinMaxValues()
											s:SetValue(lo + (hi - lo) * (math.abs(s:GetValue() - (lo + hi) * 0.5) < 0.1 and 0.75 or 0.5))
											s:GetScript("OnMouseUp")(s, "LeftButton")
										end }
									end
									if frame.own and frame.own:IsShown() then found[#found + 1] = { row.l .. " dot", Press(frame.own) } end
								end
							end
							if page.head.switch and page.head.switch:IsShown() then found[#found + 1] = { "its switch", Press(page.head.switch) } end
							return found
						end)
					end
				end
			end
		end
		if lang == "new" then
		-- Scenes: added, changed, moved, deleted.
		State("sample")
		local groups = ns.CooldownPlaceGroups()
		Try("a scene added", P.AddScene)
		Check(P.View().t == "home" and P.scene == 0, "its Undo: back home", P.View().t)
		local id = groups[1].id
		local function Scene() P.Home() P.PickScene(id) P.Go("scene", id) return P.pages.scene end
		local page = Scene()
		for _, row in ipairs({ page.combat, page.place }) do
			for _, chip in ipairs(row.chips) do if chip:IsShown() then Scene() Try("scene chip " .. chip.words:GetText(), Press(chip), chip.on and row == page.combat) end end
		end
		Scene()
		Try("scene renamed", function() page.name.box:SetText("Mine") page.name.box:GetScript("OnEditFocusLost")(page.name.box) end)
		Scene()
		Try("scene later", Press(page.order.later))
		Scene()
		page.del:Click()
		Check(P.sure and #ns.CooldownPlaceGroups() == 2, "Delete asks first")
		Try("scene deleted", Press(page.del))
		-- Picking round.
		State("sample")
		id = ns.CooldownPlaceGroups()[1].id
		P.Pick("essential:421")
		P.Pick("essential:8050")
		Check(#P.sel == 2 and P.View().t == "sel", "two picked together")
		Try("two at once", function() for _, b in ipairs(P.pages.sel.when.choices) do if b.mode == "recharge" then b:Click() end end end)
		P.Pick("essential:8050")
		P.Pick("essential:421")
		Check(P.View().t == "home", "the last one clicked again: home")
		P.Pick("buffs:16280")
		P.Pick("buffs:16166")
		for _, row in ipairs(Rows(P.pages.sel)) do if row.minis then Try("two buffs count as one", Press(row.switch)) end end
		P.Pick("essential:421")
		Check(#P.sel == 1 and P.sel[1].id == 421, "one of another kind: alone")
		P.pages.sel.copy:Click()
		P.Pick("essential:421")
		P.Pick("utility:8143")
		Check(P.pages.sel.paste:IsShown(), "Paste is there")
		Try("pasted", Press(P.pages.sel.paste))
		P.pages.sel.paste:Click()
		Check(ns.CooldownOtherwise("spell", 8143, "utility") == "ready" and ns.CooldownGridCell("spell", 8143, "utility", id) == "always"
			and ns.CooldownReadyParts("spell", 8143, "utility") == true, "pasted: the same settings")
		P.Go("flash")
		P.Back()
		Check(P.View().t == "sel", "Back goes one step")
		P.stage:Click()
		Check(P.View().t == "home", "the stage's background: home")
		-- The old names, and each bar's Show in by its row.
		ns.OpenOptions("Cooldown Manager Style")
		Flush(SettingsPanel, 0.3)
		Check(P.under:IsVisible() and P.View().t == "icons", "the old Style page's name: its icons", P.View().t)
		for _, old in ipairs({ "HUD:cdm", "Cooldown Settings" }) do
			ns.OpenOptions("Minimap")
			Flush(SettingsPanel, 0.3)
			Check(not P.under:IsVisible(), "another page")
			ns.OpenOptions(old)
			Flush(SettingsPanel, 0.3)
			Check(P.under:IsVisible() and P.View().t == "home", old .. " opens the page", P.View().t)
		end
		for _, each in ipairs({ { "cdmRingScale", "drain" }, { "cooldownFlashTime", "flash" }, { "row:cooldownsbuffs", "showin" }, { "handleCooldowns", "home" } }) do
			ns.OpenOptions("Minimap")
			Flush(SettingsPanel, 0.3)
			Check(ns.OpenSettingByKey(each[1]), each[1] .. " is found")
			Flush(SettingsPanel, 0.6)
			Check(P.under:IsVisible() and P.View().t == each[2], each[1] .. " opens where it is", P.View().t)
		end
		end
	elseif what == "keep" then
		-- What a player had, looked at as the icons read it, before and after a look is picked.
		local LOOKS = { "cdmRingStyle", "cdmRingScale", "cdmRingTrack", "cdmRingColor", "cdmAmountSize", "cdmIconShape", "cdmBothLook", "cdmBothPips", "cdmBothColor" }
		local MINE = { cdmRingStyle = "smooth", cdmRingScale = 1.5, cdmRingTrack = 0.3, cdmRingColor = "grad", cdmAmountSize = 18, cdmIconShape = "round", cdmBothLook = "row", cdmBothPips = 12, cdmBothColor = "class" }
		local TAB = { cdmRing = 1, cdmAmou = 1, cdmIcon = 2, cdmBoth = 3 }
		local function Seen()
			local seen = {}
			for _, key in ipairs(LOOKS) do seen[key] = ns.StyleLook("cdmStyle", not ns.CdmStyleTabOn(TAB[key:sub(1, 7)]))[key] end
			return seen
		end
		for page = 0, 1 do
			for tabs = 0, 7 do
				for _, pick in ipairs({ { "cdmRingScale", 1.7 }, { "cdmIconShape", "square" }, { "cdmBothPips", 4 } }) do
					State("sample")
					for key, value in pairs(MINE) do db[key] = value end
					db.cdmStyle = page == 1
					for i = 1, 3 do db["tabOn:" .. ns.CDM_STYLE_TABS .. ":" .. i] = math.floor(tabs / 2 ^ (i - 1)) % 2 == 1 end
					local name = ("page %d tabs %d %s"):format(page, tabs, pick[1])
					local before, was = Seen(), Snap()
					P.Write("test", { pick })
					local after = Seen()
					Check(after[pick[1]] == pick[2], name .. ": the pick shows", after[pick[1]])
					for _, key in ipairs(LOOKS) do if key ~= pick[1] then Check(after[key] == before[key], name .. ": " .. key .. " stays", tostring(before[key]) .. " > " .. tostring(after[key])) end end
					ns.UndoHere()
					Check(#Diff(was, Snap()) == 0, name .. ": Undo", table.concat(Diff(was, Snap()), " | "):sub(1, 300))
				end
			end
		end
		-- A bar's tab off: as it was, everything always; a scene's rule kept.
		State("sample")
		db[ns.CDM_TABS.utility] = false
		P.Home()
		P.Pick("utility")
		Check(P.pages.sel.head.switch:IsShown() and P.pages.sel.when.shield:IsShown(), "a bar off: its switch, the rest grey")
		P.pages.sel.head.switch:Click()
		Check(db[ns.CDM_TABS.utility] == true and not P.pages.sel.when.shield:IsShown(), "its switch turns it on")
		local group = ns.CooldownPlaceGroups()[1]
		ns.SetCooldownGroupText(group, "raid and combat")
		P.Home()
		P.PickScene(group.id)
		P.Go("scene", group.id)
		Check(not P.pages.scene.combat:IsShown() and not P.pages.scene.place:IsShown(), "a scene by a rule: no chips")
		-- A frame's rule or leader decides: its chips are grey.
		db.frameRules = db.frameRules or {}
		db.frameRules.cooldowns = "combat"
		P.Home()
		P.Pick("essential")
		P.Go("showin", "essential")
		Check(P.pages.showin.combat.shield:IsShown(), "a bar by a rule: its chips grey")
		db.frameRules.cooldowns = nil
		-- Show in on the first view: every bar at once, one with its own left alone (every mix of the three with their own or not,
		-- each kind of change), Undo, and Own's chips bringing one in.
		local BAR_KEYS = { "cooldownsutility", "cooldownsbuffs", "cooldownsbars" }
		local TAB_KEY = { utility = 1, buffs = 2, bars = 3 }
		local lists = P.showLists
		local column = {}
		for _, c in ipairs(ns.FRAME_COLUMNS) do column[c[3]] = c[2] end
		local function Shown(key)
			local at = ns.FollowKey(key)
			local rule = db.frameRules[at]
			if type(rule) == "string" and rule:find("%S") then return "rule " .. rule end
			if ns.IsCineShowOn(at) then return "always" end
			local words = {}
			for name, On in pairs(column) do if On(at) then words[#words + 1] = name end end
			table.sort(words)
			return table.concat(words, " ")
		end
		local function Clear()
			for _, name in ipairs(lists) do
				db[name] = db[name] or {}
				for _, key in ipairs({ "cooldowns", BAR_KEYS[1], BAR_KEYS[2], BAR_KEYS[3] }) do db[name][key] = nil end
			end
		end
		local OWN = {
			ticks = function(key) db.cineShow[key], db.cityShow[key] = false, true end,
			rule = function(key) db.frameRules[key] = "mounted" end,
			away = function(key) db.rowFollow[key] = "player" end,
		}
		local function Rule(typed)
			local open, target = ns.OpenRuleEditor
			ns.OpenRuleEditor = function(t) target = t end
			P.pages.showin.rule:Click()
			ns.OpenRuleEditor = open
			Check(target ~= nil, "Rule opens the editor")
			target.SetText(typed)
			target.Close(typed)
			return target
		end
		local function Chip1(row, n) return function() row().chips[n]:Click() end end
		local CHANGES = {
			always = function() P.pages.showin.always.switch:Click() end,
			combat = Chip1(function() return P.pages.showin.combat end, 1),
			place = Chip1(function() return P.pages.showin.place end, 2),
			rule = function() Rule("combat and raid") end,
			ruleback = function() Rule("combat and raid") Rule("combat") end,
		}
		for kind, Give in pairs(OWN) do
			for mix = 0, 7 do
				for change, Make in pairs(CHANGES) do
					Clear()
					local has = {}
					for i, key in ipairs(BAR_KEYS) do if math.floor(mix / 2 ^ (i - 1)) % 2 == 1 then has[i] = true Give(key) end end
					local name = ("all bars, %s own %d, %s"):format(kind, mix, change)
					local was, before = Snap(), {}
					for i, key in ipairs(BAR_KEYS) do before[i] = Shown(key) end
					local lead = Shown("cooldowns")
					P.Home()
					P.pages.home.showin:Click()
					Check(P.View().t == "showin" and P.pages.showin.owns:IsShown() == (mix > 0), name .. ": Own is there for the bars with theirs")
					Make()
					Check(Shown("cooldowns") ~= lead, name .. ": Essentials changed", lead)
					for i, key in ipairs(BAR_KEYS) do
						if has[i] then Check(Shown(key) == before[i], name .. ": " .. key .. " keeps its own", before[i] .. " > " .. Shown(key))
						else Check(Shown(key) == Shown("cooldowns"), name .. ": " .. key .. " goes along", Shown(key) .. " / " .. Shown("cooldowns")) end
					end
					for _ = 1, change == "ruleback" and 2 or 1 do ns.UndoHere() end
					Check(#Diff(was, Snap()) == 0, name .. ": Undo", table.concat(Diff(was, Snap()), " | "):sub(1, 300))
					Make()
					for _ = 1, 3 do
						local chip = P.pages.showin.owns:IsShown() and P.pages.showin.owns.chips[1]
						if chip then
							local tab = chip.value
							chip:Click()
							Check(Shown(BAR_KEYS[TAB_KEY[tab]]) == Shown("cooldowns"), name .. ": " .. tab .. " brought in", Shown(BAR_KEYS[TAB_KEY[tab]]) .. " / " .. Shown("cooldowns"))
						end
					end
					Check(not P.pages.showin.owns:IsShown() and #select(2, P.Together()) == 0, name .. ": none left with their own")
				end
			end
		end
		-- The rule opened and closed as it was: nothing written. Essentials following a bar: that one leads. The usual way back.
		Clear()
		P.Home()
		P.pages.home.showin:Click()
		local quietly = Snap()
		do
			local open, target = ns.OpenRuleEditor
			ns.OpenRuleEditor = function(t) target = t end
			P.pages.showin.rule:Click()
			ns.OpenRuleEditor = open
			Check(target.follow == nil, "all bars: no row to follow offered")
			target.Close(target.Text())
		end
		Check(#Diff(quietly, Snap()) == 0, "all bars: the rule closed untouched writes nothing", table.concat(Diff(quietly, Snap()), " | "):sub(1, 300))
		db.rowFollow.cooldowns = "cooldownsutility"
		P.Draw()
		Rule("raid")
		Check(Shown("cooldowns") == "rule raid" and Shown("cooldownsutility") == "rule raid", "Essentials follows Utility: both by the rule", Shown("cooldowns"))
		Clear()
		P.Draw()
		Rule("raid")
		P.pages.showin.always.own:Click()
		for _, key in ipairs({ "cooldowns", BAR_KEYS[1], BAR_KEYS[2], BAR_KEYS[3] }) do
			local usual = ns.Studio.ProfileDefault("frameRules")
			Check(db.frameRules[key] == (type(usual) == "table" and usual[key] or nil), "all bars: the dot puts " .. key .. " back")
		end
		Clear()
		-- Style itself off: the looks grey, the rest as ever.
		db.styleGeneral = false
		P.Home()
		Check(P.pages.home.lines[1].shield:IsShown() and not (P.pages.home.lines[4].shield and P.pages.home.lines[4].shield:IsShown()), "Style off: its looks grey, Flash not")
		db.styleGeneral = true
		-- Spell icons off (an older setup's): the page isn't covered, Show in still opens, More has the switch.
		db.handleCooldowns = false
		ns.BumpSettings()
		P.Home()
		Check(not ns.PageOffCardWanted("Cooldown Manager"), "Spell icons off: no off card")
		Check(P.title:GetEffectiveAlpha() == 0 or not P.title:IsVisible(), "the page's name isn't drawn under the scenes")
		Check(P.pages.home.icons:IsShown() and P.pages.home.lines[2].shield:IsShown(), "Spell icons off: its switch in More, the looks grey")
		P.Pick("essential")
		local sel = P.pages.sel
		Check(sel.when.shield:IsShown() and sel.head.switch.shield:IsShown(), "Spell icons off: when it shows and the bar's switch grey")
		Check(sel.showin:GetFrameLevel() > sel.when.shield:GetFrameLevel(), "Spell icons off: Show in over the cover")
		P.Home()
		P.pages.home.icons.switch:Click()
		Check(db.handleCooldowns == true and not P.pages.home.icons:IsShown(), "Spell icons on: the switch is gone")
		-- Reset page: every setting of the page's back, its switches as they were.
		for key, value in pairs(MINE) do db[key] = value end
		db.cooldownFlashTime, db.cooldownStacks, db.cooldownSmartDefaults = 4.5, true, not ns.ResetBase().cooldownSmartDefaults
		StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, P.content)
		local base, left = ns.ResetBase(), {}
		for key in pairs(Snap()) do if (key:find("^cooldown") or key:find("^cdm")) and not key:find("V%d+$") and key ~= "cooldownGroupNextId" then
			local mine, was = db[key], base[key]
			local none = (mine == nil or type(mine) == "table" and next(mine) == nil) and (was == nil or type(was) == "table" and next(was) == nil)
			if not none and type(mine) ~= "table" and mine ~= was then left[#left + 1] = key end
			if type(mine) == "table" and next(mine) ~= nil and (was == nil or next(was) == nil) then left[#left + 1] = key end
		end end
		Check(#left == 0, "Reset page puts every setting back", table.concat(left, ", "))
	elseif what == "kit" then
		State(lang == "new" and "new" or "sample")
		if lang and lang:find("%.lua$") then
			local env = {}
			setfenv(assert(loadfile(lang)), env)()
			local mine = env.CinematicDB
			for key, value in pairs(mine) do
				if type(key) == "string" and (key:find("^cdm") or key:find("^cooldown") or key:find("^tabOn:Cooldown")) then db[key] = value end
			end
			print("  yours: " .. #(mine.cooldownPlaceGroups or {}) .. " scenes, cdmStyle " .. tostring(mine.cdmStyle) .. ", handleCooldowns " .. tostring(mine.handleCooldowns))
		end
		-- (off: the game's Cooldown Manager off, its off card up; q1702 passed under that card.)
		local viewer, GetReal, SetReal = lang == "off" and "0" or "1", GetCVar, SetCVar
		GetCVar = function(name) if name == "cooldownViewerEnabled" then return viewer end return GetReal(name) end
		SetCVar = function(name, value)
			if name ~= "cooldownViewerEnabled" then return SetReal(name, value) end
			viewer = tostring(value)
			ns.PaintPageSwitches()
		end
		ns.PaintPageSwitches()
		local covered = P.under:GetEffectiveAlpha()
		if lang == "off" then Check(covered < 0.9, "the game's option off: its card covers the page", covered) end
		local before = Snap()
		local now, timers = 1000, {}
		GetTime = function() return now end
		debugprofilestop = function() return os.clock() * 1000 end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
			timers[#timers + 1] = t
			return t
		end
		Screenshot = function() end
		StaticPopup_Visible, StaticPopup_Hide = function() end, function() end
		ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
		local cine = false
		ns.IsCineModeOn = function() return cine end
		Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
		ns.lastCinematic = false
		CooldownViewerSettings = CreateFrame("Frame", "CooldownViewerSettings", UIParent)
		CooldownViewerSettings:SetSize(400, 500)
		CooldownViewerSettings:SetPoint("CENTER")
		CooldownViewerSettings:Hide()
		ShowUIPanel = function(frame) frame:Show() end
		HideUIPanel = function(frame) if frame ~= SettingsPanel then frame:Hide() end end -- (the window stays: the stand-in opens it once)
		P.opener.Place() -- (its window is only there now)
		ns.HandleSlash("debug cooldownpage")
		local log, done
		for _ = 1, 40000 do
			now = now + 0.05
			for i = #timers, 1, -1 do
				local t = timers[i]
				if t.off then table.remove(timers, i)
				elseif t.at <= now then
					if t.every then t.at = now + t.every else table.remove(timers, i) end
					t.fn(t)
				end
			end
			Flush(SettingsPanel, 0.05)
			log = CinematicDB.cooldownPageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do if not line:find("  set ", 1, true) then print("  | " .. line:sub(1, 230)) end end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		Check(viewer == (lang == "off" and "0" or "1"), "the game's option as it was", viewer)
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			if not line:find("^cooldownPageTest") and not line:find("^testQueue") and not line:find("^slashUsage")
				and not line:find("^cameraRows") and not line:find("^tabOn:Camera") and not line:find("^cdmRingCharges") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	elseif what == "cost" then
		State("full")
		local function Cost(name, times, fn)
			fn(1)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for i = 1, times do fn(i) end
			print(("COST %s: %.2f ms, %.1f KB"):format(name, (os.clock() - at) * 1000 / times, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		local tick = P.stage:GetScript("OnUpdate")
		Cost("the stage drawn", 30, function() P.DrawStage() end)
		Cost("the first page drawn", 30, function() P.Home() end)
		Cost("ten times a second", 200, function() tick(P.stage, 0.11) end)
		Cost("one mode changed", 30, function(i) P.Do("test", function() ns.CooldownSetOtherwise("spell", 403, "essential", i % 2 == 0 and "ready" or "never") end) end)
	end
	State("new")
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s cooldownpage %s %s%s: %d checked, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, lang and " " .. lang or "", tried, fails))
end
if shot then
	local real = dofile
	dofile = function(path, ...)
		local made = real(path, ...)
		if not path:find("offline/load.lua", 1, true) then return made end
		return function(...)
			local all = { made(...) }
			local ns = all[1]
			local P = ns.cooldownPage
			local draw, set = P.List, false
			function P.List()
				if not set then
					set = true
					Fake(ns)
					CooldownViewerSettings = CreateFrame("Frame", "CooldownViewerSettings", UIParent)
					CooldownViewerSettings:Hide()
					Sample(ns, what:find(":new") and "new" or what:find(":full") and "full" or "sample")
					Spells(ns, what:find(":full") ~= nil)
				end
				return draw()
			end
			local moved = P.Draw
			local opened = false
			function P.Draw()
				if not opened and #P.stack == 1 and P.under and P.under:IsVisible() and P.bars.essential then
					opened = true
					local view, id = what:match("^shot:([^:]+):?([^:]*)")
					if view == "scene" then id = ns.CooldownPlaceGroups()[1].id P.scene = id P.Go("scene", id)
					elseif view == "sel" or view == "showin" then
						local uid = id == "" and "essential" or id:gsub("%.", ":")
						P.Pick(uid)
						if view == "showin" then P.Go("showin", uid) end
					elseif view == "two" then P.Pick("buffs:324") P.Pick("buffs:16280")
					elseif view ~= "home" then P.Go(view) end
					opened = false
				end
				return moved()
			end
			return unpack(all)
		end
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=cooldown manager,on=handleCooldowns,on=showInCooldowns,on=handleFrames,on=styleGeneral" .. (lang and what ~= "use" and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
