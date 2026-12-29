-- Name Style > Size and distance, control by control (offline): each one worked by its own click on the page, then the
-- letters read off a name on a stand-in nameplate, near (5 yards) and far (40), in screen pixels: font height x scale
-- x screen height / 768, not the setting.
--   python -I Tools/offline/run.py Tools/offline/namesizeuse.lua forever [table] < /dev/null
-- Judged: each control does what it says, the one moved last wins, the preview says what the plate draws, nobody's names
-- change till they move one, Undo and Reset page. table: every control in every mode, zoom, UI scale and screen, printed.
-- Player report 2026-12-28 (Tools/tests/player-names-look.md): sizes that couldn't be turned off.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what = arg and arg[1] or "forever", arg and arg[2] or "check"
local out = "Tools/style-lab/out/namesizeuse-" .. client .. "-" .. what .. ".json"
local total, wrong = 0, 1 -- (wrong till the checks have all run)
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, P = ns.GetDB(), ns.namePage
	local now, yards, zoom, high, ui = 1000, 5, 4, 1440, 0.64
	GetTime = function() return now end
	GetCameraZoom = function() return zoom end
	GetPhysicalScreenSize = function() return math.floor(high * 16 / 9), high end
	InCombatLockdown = function() return false end
	CheckInteractDistance = function() return true end
	local uiScale = UIParent.GetEffectiveScale
	local cvars = { nameplateMinScale = "0.98", nameplateMaxScale = "1", nameplateMinScaleDistance = "0", nameplateMaxScaleDistance = "0",
		nameplateMaxDistance = "60" }
	local realGet = GetCVar
	GetCVar = function(name) return cvars[name] or realGet(name) end
	-- The plate, as the game scales it (rule forever.plate.scale-gives-camera-distance).
	local function PlateScale()
		local low, top = tonumber(cvars.nameplateMinScale), tonumber(cvars.nameplateMaxScale)
		return ui * (top - (top - low) * math.min(1, yards / 46))
	end
	local plate = CreateFrame("Frame", nil, UIParent)
	plate:SetSize(120, 40)
	plate:SetPoint("CENTER")
	local frame = CreateFrame("Button", nil, plate)
	frame:SetAllPoints()
	plate.UnitFrame, plate.namePlateUnitToken, frame.unit = frame, "nameplate1", "nameplate1"
	frame.healthBar = CreateFrame("StatusBar", nil, frame) -- (every plate has one; without it the stand-in made one up)
	frame.name = frame:CreateFontString()
	local FONT = 17.5 -- (21 px per 1.0 of size at 0.64 on a 1440 screen: name-sizing.md Q4)
	frame.name:SetFont("Fonts\\FRIZQT__.TTF", FONT, "")
	frame.name:SetPoint("CENTER")
	frame.name:SetText("Gothor Brumn")
	rawset(plate, "GetScale", function() return PlateScale() end)
	rawset(plate, "GetEffectiveScale", function() return PlateScale() end)
	rawset(frame, "GetEffectiveScale", function() return PlateScale() end)
	rawset(plate, "GetAlpha", function() return 1 end)
	C_NamePlate.GetNamePlateForUnit = function(unit) if unit == "nameplate1" then return plate end end
	C_NamePlate.GetNamePlates = function() return { plate } end
	UnitName = function() return "Gothor Brumn" end
	local units = 0
	UnitGUID = function() return "Player-1-" .. units end
	UnitIsPlayer = function() return true end
	UnitExists = function(unit) return unit == "nameplate1" or unit == "player" end
	UnitIsUnit = function(a, b) return a == b end
	GetGuildInfo = function() return nil end
	ns.Reachable = function() return true end
	ns.namesTestNoSight = true
	ns.GameOwnsObjectPlate = function() return false end
	db.styleGeneral, db.plateNameStyle, db.handleNames = true, true, true
	local _, watch = debug.getupvalue(ns.WatchFarNames, 1)
	local loop = watch:GetScript("OnUpdate")
	local function Run(seconds)
		for _ = 1, math.floor(seconds * 30 + 0.5) do
			now = now + 1 / 30
			loop(watch, 1 / 30)
		end
	end
	local function Up()
		wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
		units = units + 1
		wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
		ns.SetPlateBody(plate, 0, 1, nil, nil, 0)
	end
	-- The letters on screen, and how far the name sits up from where it starts.
	local function Read()
		local text = ns.PlateNameText(plate)
		if not text then return nil end
		local _, size = text:GetFont()
		local own = text.GetTextScale and text:GetTextScale() or 1
		return size * own * ui * high / 768, text.y, text
	end
	local function At(where)
		yards = where == "far" and 40 or 5
		Up()
		Run(1.2)
		return Read()
	end
	local function Page(t)
		P.Go({ t = t, r = "all" })
		Flush(SettingsPanel, 0.05)
		for _, page in pairs(P.pages) do if page:IsShown() then return page end end
	end
	local function Row(t, words)
		for _, f in ipairs(Page(t).box.rows) do if f.row.l == words then return f end end
	end
	-- A slider dragged to a value and let go; a segment clicked.
	local function Slide(t, words, value)
		local s = Row(t, words).control.slider
		s:SetValue(value)
		s:GetScript("OnMouseUp")(s, "LeftButton")
	end
	local function Pick(t, words, value)
		for _, b in ipairs(Row(t, words).control.buttons) do if b:IsShown() and b.value == value then b:Click() end end
	end
	local KEYS = { "plateNameSizeBy", "plateNameSizeFree", "plateNameFarStep", "plateNameMinPx", "plateNameMaxPx", "plateNameCloseY", "plateNameFarY", "plateNameSizePx" }
	local function Fresh() for _, key in ipairs(KEYS) do db[key] = ns.DEFAULTS[key] end end
	local function Screen(h, scale)
		high, ui = h, scale
		UIParent.GetEffectiveScale = function() return ui end
	end
	ns.OpenOptions("Name Style")
	Flush(SettingsPanel, 0.6)
	local bad, done = 0, 0
	local function Check(ok, words, more)
		done = done + 1
		if ok and what ~= "table" then return end
		if not ok then bad = bad + 1 end
		print((ok and "ok   " or "FAIL ") .. words .. (more and "  (" .. tostring(more) .. ")" or ""))
	end
	local function Near(a, b) return a and b and math.abs(a - b) < 0.6 end
	-- What the plate draws near and far, beside what the preview says of the same (5 and 40 yards at this zoom).
	local function Say(words)
		P.who, P.cam = "Friends", zoom
		local a, ya = At("near")
		local b, yb = At("far")
		Page("size")
		P.DrawStage()
		local n, f = P.stage.units[1], P.stage.units[3]
		Check(n.px and Near(n.px, a) and Near(f.px, b), words .. ": the preview says what is drawn", ("near %.1f / %s, far %.1f / %s"):format(a, n.px, b, f.px))
		if what == "table" then
			print(("%-44s near %5.1f far %5.1f px  up %3d / %3d  %s %s"):format(words, a, b, ya, yb, n.held or "", f.held or ""))
		end
		return a, b, ya, yb, n, f
	end
	local function Number(t, words) return Row(t, words).control.slider:GetValue() end
	local function Shown(t, words) local row = Row(t, words) return row and row:IsShown() end
	for _, screen in ipairs({ { 1440, 0.64 }, { 1440, 1 }, { 1080, 0.71 }, { 1080, 1 }, { 2160, 0.64 } }) do
		Screen(screen[1], screen[2])
		zoom = 4
		local k = high / 1440
		local at = ("%d at %.2f: "):format(high, ui)
		local function Is(words, wantNear, wantFar)
			local a, b, ya, yb, n, f = Say(at .. words)
			Check(Near(a, wantNear) and Near(b, wantFar), at .. words, ("near %.1f want %.1f, far %.1f want %.1f"):format(a, wantNear, b, wantFar))
			return n, f, ya, yb
		end
		-- As it starts: what it drew before this page (recorded 2026-12-29), and called what it is.
		Fresh()
		local START = { ["1440/0.64"] = { 20, 14 }, ["1440/1"] = { 20, 16 }, ["1080/0.71"] = { 15, 14 }, ["1080/1"] = { 15, 14 }, ["2160/0.64"] = { 24, 20 } }
		local start = START[("%d/%g"):format(high, ui)]
		Is("as it starts", start[1], start[2])
		Check(Row("size", "Names are").control.value == "far" or P.ROWS.size()[1].now() == "far", at .. "called Smaller far away")
		Check(math.abs(Number("size", "Size") - math.floor(20 * k + 0.5)) < 0.01, at .. "Size says what is drawn", Number("size", "Size"))
		-- One size: no jump up close, one size at any zoom, distance and Size.
		Pick("size", "Names are", "one")
		Is("One size", math.floor(20 * k + 0.5), math.floor(20 * k + 0.5))
		Check(not Shown("size", "Far names") and not Shown("sizeMore", "Never smaller than") and not Shown("sizeMore", "Never bigger than"), at .. "One size: no Far names, no limits")
		for _, px in ipairs({ 6, 12, 40, 80 }) do
			Slide("size", "Size", px)
			for _, z in ipairs({ 0, 15 }) do
				zoom = z
				Is("One size, Size " .. px .. ", zoom " .. z, px, px)
			end
			zoom = 4
		end
		-- And back: 40 stays 40.
		Slide("size", "Size", 40)
		Pick("size", "Names are", "far")
		Is("40 px, back to Smaller far away", 40, 40 * 0.67)
		Fresh()
		Pick("size", "Names are", "one")
		Pick("size", "Names are", "far")
		Check(math.abs(ns.NameLookValue("all", "SizePx") - 20) < 0.01, at .. "One size and back: the Size it had", ns.NameLookValue("all", "SizePx"))
		-- Size, past the limits both ways.
		for _, px in ipairs({ 40, 60, 12, 8 }) do
			Fresh()
			Slide("size", "Size", px)
			local a, b = Say(at .. "Size " .. px)
			Check(Near(a, px) and b <= a + 0.1, at .. "Size " .. px .. " draws it", ("%.1f, %.1f"):format(a, b))
			Check(math.abs(Number("size", "Size") - px) < 0.01, at .. "Size " .. px .. " keeps its number", Number("size", "Size"))
		end
		Fresh()
		Slide("sizeMore", "Never smaller than", 25)
		Slide("size", "Size", 12)
		local a = Say(at .. "Never smaller 25, then Size 12")
		Check(Near(a, 12), at .. "Never smaller 25, then Size 12: Size wins", a)
		-- Far names: each step does something, down to 8 px.
		for _, z in ipairs({ 4, 1 }) do
			zoom = z
			for _, mode in ipairs({ "far", "zoom" }) do
				local last
				for _, step in ipairs({ 0.9, 0.8, 0.7, 0.6, 0.5 }) do
					Fresh()
					if mode == "zoom" then Pick("size", "Names are", "zoom") end
					Slide("size", "Size", 24)
					Slide("size", "Far names", step)
					local near, far, _, _, n = Say(("%s%s zoom %d, Far names %d%%"):format(at, mode, z, step * 100))
					-- (Zoomed right in, Never bigger holds the near one, and says so: the step is of what it would be.)
					local held = n.held == "max"
					Check(held and mode == "zoom" or math.abs(far - math.max(8, near * step)) <= 1, ("%s%s zoom %d, Far names %d%% of near"):format(at, mode, z, step * 100), ("%.1f of %.1f"):format(far, near))
					Check(not last or far < last or held and Near(far, 24) and Near(last, 24), ("%s%s zoom %d, Far names %d%%: smaller than the last step"):format(at, mode, z, step * 100), far)
					last = far
				end
			end
		end
		zoom = 4
		Fresh()
		Slide("size", "Far names", 1)
		Check(P.ROWS.size()[1].now() == "one", at .. "Far names 100% is One size")
		-- The limits.
		Fresh()
		Slide("sizeMore", "Never smaller than", 25)
		local n, f = Is("Never smaller 25", math.max(25, math.min(24, 20 * k)), 25)
		Check(f.held == "min" and (k > 1.2 or n.held == "min"), at .. "Never smaller 25: said", tostring(n.held) .. " " .. tostring(f.held))
		Fresh()
		Slide("sizeMore", "Never smaller than", 30)
		Slide("sizeMore", "Never bigger than", 16)
		Is("Never smaller 30, then Never bigger 16", 16, 16)
		Slide("sizeMore", "Never smaller than", 28)
		Is("then Never smaller 28", 28, 28)
		Fresh()
		Slide("sizeMore", "Never bigger than", 12)
		n = Is("Never bigger 12", 12, 12)
		Check(n.held == "max", at .. "Never bigger 12: said", n.held)
		-- Raise: every name alike, and one number.
		Fresh()
		Slide("sizeMore", "Raise", 30)
		local _, _, up, upFar = Is("Raise 30", start[1], start[2])
		Check(up == upFar and up == math.floor(30 * 0.64 / ui + 0.5), at .. "Raise 30: near and far alike", up .. ", " .. upFar)
		Check(Number("sizeMore", "Raise") == 30, at .. "Raise keeps its number", Number("sizeMore", "Raise"))
	end
	Screen(1440, 0.64)
	-- A kind's own Size over the limit, and its own size through One size on a 1080 screen.
	Fresh()
	P.who = "Friends"
	Screen(1080, 0.71)
	db.nameLookEnemiesSizePx = 40
	Pick("size", "Names are", "one")
	Check(db.nameLookEnemiesSizePx == 30 and ns.NameLookValue("all", "SizePx") == 15, "One size at 1080: a kind's own Size drawn as it was", tostring(db.nameLookEnemiesSizePx))
	Pick("size", "Names are", "far")
	Check(math.abs(db.nameLookEnemiesSizePx - 40) < 0.01, "and back", tostring(db.nameLookEnemiesSizePx))
	db.nameLookEnemiesSizePx, db.nameLookEnemiesMaxPx, db.nameLookEnemiesMinPx = nil, nil, nil
	Screen(1440, 0.64)
	-- Settings from before this page, untouched: as they drew, and called what they are.
	local OLD = {
		{ "the old One size at 100%", { plateNameFarStep = 1 }, "one", 20, 20 },
		{ "Exact pixels 16", { plateNameSizeBy = "flat", plateNameSizePx = 16 }, "one", 16, 16 },
		{ "Size 40 held at 24", { plateNameSizePx = 40 }, "far", 24, 24 },
		{ "the raises apart", { plateNameCloseY = 0 }, "far", 20, 14 },
		{ "Never smaller 9 picked", { plateNameMinPx = 9 }, "far", 20, 13.4 },
	}
	for _, each in ipairs(OLD) do
		Fresh()
		for key, value in pairs(each[2]) do db[key] = value end
		local a, b, ya, yb = Say(each[1])
		Check(Near(a, each[4]) and Near(b, each[5]) and P.ROWS.size()[1].now() == each[3], each[1] .. ": as before", ("%.1f, %.1f, %s"):format(a, b, P.ROWS.size()[1].now()))
		for key, value in pairs(each[2]) do Check(db[key] == value, each[1] .. ": its setting left alone") end
		if db.plateNameCloseY == 0 then Check(ya == yb and ya == Number("sizeMore", "Raise"), "the raises apart: Raise says where names are", ya .. " / " .. Number("sizeMore", "Raise")) end
	end
	-- One step of Undo for all a control moved.
	Fresh()
	Slide("size", "Size", 40)
	Check(db.plateNameMaxPx == 40, "Size 40 takes Never bigger with it", db.plateNameMaxPx)
	ns.Studio.Undo()
	Check(ns.NameLookValue("all", "SizePx") == 20 and ns.NameLookValue("all", "MaxPx") == 24, "Undo: both back in one step")
	-- A slider being dragged saves nothing; the camera never does.
	local slider = Row("size", "Size").control.slider
	slider:SetValue(50)
	slider:GetScript("OnValueChanged")(slider, 50)
	Check(P.stage.units[1].px == 50, "dragged: the preview follows", P.stage.units[1].px)
	slider:GetScript("OnMouseUp")(slider, "LeftButton")
	ns.Studio.Undo()
	Check(ns.NameLookValue("all", "SizePx") == 20 and ns.NameLookValue("all", "MaxPx") == 24, "let go and undone: as it was")
	local cam = P.stage.walk.cam.slider
	cam:SetValue(15)
	cam:GetScript("OnValueChanged")(cam, 15)
	Check(P.cam == 15 and P.stage.units[1].px == 14, "the camera at 15: the one 5 yards away is far", P.stage.units[1].px)
	cam:SetValue(4)
	cam:GetScript("OnValueChanged")(cam, 4)
	-- People with no nameplate (2026-12-29): past the game's range, and those a crowd leaves without. Every range the
	-- page's Render slider gives, every kind, both views, the switch and the game's own name settings on and off.
	do
		local heads = { nameplatePlayerMaxDistance = "40", UnitNameFriendlyPlayerName = "1", UnitNameEnemyPlayerName = "1",
			UnitNameHostleNPC = "1", UnitNameNPC = "0" }
		for key, value in pairs(heads) do cvars[key] = value end
		local FRIENDLY = { Friends = true, GroupMembers = true, RecentAllies = true }
		local HIDES = { "hidePlayerHeadNames", "hideHeadNamesEnemies", "hideHeadNamesNPCs" }
		local function HideOf(who) return HIDES[FRIENDLY[who] and 1 or who == "Enemies" and 2 or 3] end
		local own = ns.follow.Own
		ns.follow.Own = function(cvar) return cvars[cvar] or own(cvar) end
		local views = P.stage.walk.views
		local function View(value) for _, b in ipairs(views.buttons) do if b.value == value then b:Click() end end end
		local function Judge(words)
			local reach = tonumber(cvars[FRIENDLY[P.who] and "nameplatePlayerMaxDistance" or P.who == "Enemies" and "nameplatePlayerMaxDistance" or "nameplateMaxDistance"])
			reach = math.min(reach, 45) -- (past it the game shows none: rule forever.plate.range-stops-at-45)
			local named = not db[HideOf(P.who)] and (FRIENDLY[P.who] and cvars.UnitNameFriendlyPlayerName == "1"
				or P.who == "Enemies" and cvars.UnitNameEnemyPlayerName == "1"
				or (P.who == "HostileNPCs" or P.who == "Target") and (cvars.UnitNameHostleNPC == "1" or cvars.UnitNameNPC == "1")
				or P.who:find("NPCs") and cvars.UnitNameNPC == "1") or false
			local count, bare, wrong, last = 0, 0, nil, nil
			for _, unit in ipairs(P.stage.units) do
				if unit:IsShown() then
					count = count + 1
					local text = unit.sample.text:GetText() or ""
					if unit.yards > reach and not unit.none then wrong = unit.yards .. " yd has a nameplate" end
					if unit.none then
						bare = bare + 1
						if (text ~= "") ~= named then wrong = unit.yards .. " yd: name " .. (text ~= "" and "up" or "gone") end
						if named and unit.px ~= math.max(1, math.floor(325 / math.max(1, P.cam + unit.yards) * high / 1440 + 0.5)) then wrong = "the game's " .. tostring(unit.px) .. " px" end
					elseif text == "" or unit.px ~= ns.NameDrawnAt(P.who, P.cam, unit.yards) then
						wrong = unit.yards .. " yd: ours " .. tostring(unit.px)
					end
					if not P.street and last and unit.x - unit.w / 2 < last.x + last.w / 2 then wrong = "names in each other" end
					if unit.w > 611 or unit.h > 70 then wrong = "too big" end
					last = unit
				end
			end
			Check(not wrong and count == (P.street and 12 or 5) and (not P.street or bare >= 5), words, (wrong or "") .. " / " .. count .. " people, " .. bare .. " without")
			return bare
		end
		Page("size")
		Check(views:IsShown() and not P.stage.walk.key:IsShown(), "the two views are up, the key in Crowd alone")
		for _, row in ipairs(P.MAIN) do
			for _, reach in ipairs({ 10, 25, 40, 60, 85, 100 }) do
				for _, on in ipairs({ "1", "0" }) do
					for _, hide in ipairs({ false, true, "others" }) do -- (others: every kind's but this one's)
						for _, street in ipairs({ false, true }) do
							P.who, P.street = row, street and row:find("NPC") == nil and row ~= "Target"
							cvars.nameplatePlayerMaxDistance, cvars.nameplateMaxDistance = tostring(reach), tostring(reach)
							for _, key in ipairs({ "UnitNameFriendlyPlayerName", "UnitNameEnemyPlayerName", "UnitNameHostleNPC", "UnitNameNPC" }) do cvars[key] = on end
							for _, key in ipairs(HIDES) do db[key] = hide == "others" end
							db[HideOf(row)] = hide == true
							for _, camera in ipairs({ 0, 4, 15 }) do
								P.cam = camera
								P.DrawStage()
								local bare = Judge(("%s, range %d, game names %s, hide %s, %s, camera %d"):format(row, reach, on, tostring(hide), P.street and "crowd" or "line", camera))
								if not P.street then
									local walk = P.stage.walk
									local words = walk.words:IsShown() and walk.words:GetText()
									local hidden = not ns.HeadNameShown(row)
									Check(bare == (reach < 15 and 4 or reach < 30 and 3 or 2) and walk.grab:IsShown() and walk.ground:IsShown(), "where nameplates end: " .. reach)
									Check(words == (hidden and "Hidden" or "Blizzard's names")
										and walk.lock:IsShown() == not hidden and walk.lock2:IsShown() == not hidden, ("its words at %d: %s"):format(reach, tostring(words)))
									-- (The line stands between the last with a nameplate and the first without.)
									local x = select(4, walk.grab:GetPoint(1))
									for _, unit in ipairs(P.stage.units) do
										if unit:IsShown() then Check(unit.none == (unit.x > x + 0.01), ("%d yd is on its side of the line at %d"):format(unit.yards, reach)) end
									end
								else
									Check(not P.stage.walk.grab:IsShown() and not P.stage.walk.ground:IsShown() and not P.stage.walk.words:IsShown() and P.stage.walk.key:IsShown(), "Crowd: no line, its key")
								end
							end
						end
					end
				end
			end
		end
		cvars.nameplatePlayerMaxDistance, cvars.nameplateMaxDistance, P.cam, db.hidePlayerHeadNames = "40", "60", 4, false
		for _, key in ipairs(HIDES) do db[key] = false end
		for _, key in ipairs({ "UnitNameFriendlyPlayerName", "UnitNameEnemyPlayerName", "UnitNameHostleNPC", "UnitNameNPC" }) do cvars[key] = "1" end
		-- By its own clicks: from an NPC, Crowd goes to players; an NPC picked goes back to Distance; the switch.
		P.who = "HostileNPCs"
		View("street")
		Check(P.street and P.who == "Friends", "Crowd, from an NPC: friendly players", P.who)
		Judge("Crowd clicked")
		Check(not P.stage.units[1].tag:IsShown() and not P.stage.units[1].size:IsShown(), "Crowd: no yards under them")
		View("line")
		Check(not P.street and P.stage.units[1].tag:IsShown(), "Distance again")
		-- (The switch is the kind's in the picture, and its alone; the picture stays with it.)
		for _, who in ipairs({ "NeutralNPCs", "HostileNPCs", "Enemies", "Friends", "GroupMembers" }) do
			-- (Another kind picked with the page up: the switch is that one's at once.)
			P.chosen = true
			P.Go({ t = "size", r = "all" })
			P.who = who
			P.Draw()
			Flush(SettingsPanel, 0.05)
			local switch
			for _, page in pairs(P.pages) do
				if page:IsShown() then for _, f in ipairs(page.box.rows) do if f:IsShown() and f.row.l == "Blizzard's names in CineMode" then switch = f end end end
			end
			switch.control:Click()
			for _, key in ipairs(HIDES) do Check(db[key] == (key == HideOf(who)), who .. ", the switch clicked off: its own setting alone", key) end
			Check(P.who == who, "and the picture stays", P.who)
			Check(P.stage.units[5].none and P.stage.units[5].sample.text:GetText() == "" and P.stage.units[5].size:GetText() == "" and P.stage.walk.words:GetText() == "Hidden", who .. ", off: the far one has no name", P.stage.units[5].size:GetText())
			ns.Studio.Undo()
			Check(db[HideOf(who)] == false and P.stage.units[5].sample.text:GetText() ~= "", who .. ", Undo: on, the name back")
		end
		-- Nameplate range, by the row's slider and by the line itself: only the picture follows a drag, the game's setting is
		-- written once, let go. Players' and NPCs' are two; Undo and Reset page put yours back; not in a fight.
		do
			local W, set, cursor, wrote, fight = ns.PlateWithin, SetCVar, 0, {}, false
			local MINE = { nameplatePlayerMaxDistance = true, nameplateMaxDistance = true }
			SetCVar = function(name, value, ...)
				if not MINE[name] then return set(name, value, ...) end
				wrote[#wrote + 1] = name .. " " .. value
				cvars[name] = tostring(value)
			end
			GetCursorPosition = function() return cursor, 0 end
			local calm = InCombatLockdown
			InCombatLockdown = function() return fight end
			local stage, walk = P.stage, P.stage.walk
			local left = stage.GetLeft
			rawset(stage, "GetLeft", function() return 100 end)
			rawset(stage, "GetEffectiveScale", function() return 0.64 end)
			local function To(x) cursor = (100 + x) * 0.64 walk.grab:GetScript("OnUpdate")(walk.grab, 0.03) end
			local function Value() return Row("size", "Nameplate range").control.slider:GetValue() end
			ns.chardb = ns.chardb or {}
			ns.chardb.renderNotes = nil
			P.who, P.chosen = "Friends", true
			Page("size")
			Check(Value() == 40, "the slider: players' range", Value())
			local s = Row("size", "Nameplate range").control.slider
			s:SetValue(20)
			s:GetScript("OnValueChanged")(s, 20)
			Check(#wrote == 0 and P.stage.units[3].none and not P.stage.units[2].none, "the slider dragged to 20: the picture alone")
			s:GetScript("OnMouseUp")(s, "LeftButton")
			Check(#wrote == 1 and wrote[1] == "nameplatePlayerMaxDistance 20" and cvars.nameplateMaxDistance == "60", "let go: players' written once", table.concat(wrote, ", "))
			ns.Studio.Undo()
			Check(cvars.nameplatePlayerMaxDistance == "40" and not next(ns.chardb.renderNotes or {}), "Undo: yours")
			P.who, wrote = "HostileNPCs", {}
			Page("size")
			Check(Value() == 45 and #wrote == 0 and cvars.nameplateMaxDistance == "60", "an NPC picked: NPCs' range, set past the most: shown as the most, left as it is", Value())
			-- The line: held, moved across the whole stage and past both ends, let go.
			Check(not walk.grab:GetScript("OnUpdate"), "the line: nothing runs till it's held")
			walk.grab:GetScript("OnMouseDown")(walk.grab, "RightButton")
			Check(not walk.grab:GetScript("OnUpdate"), "a right click doesn't take it")
			walk.grab:GetScript("OnMouseDown")(walk.grab, "LeftButton")
			local seen, last = {}, nil
			for x = -40, 700, 2 do
				To(x)
				local at = Value()
				Check(at % 5 == 0 and at >= 10 and at <= 45 and (not last or at >= last), "dragged to " .. x, at)
				if at ~= last then seen[#seen + 1] = at end
				last = at
			end
			Check(#seen == 8 and #wrote == 0, "every 5 yards from 10 to 45, nothing written", #seen .. " / " .. #wrote)
			To(select(4, walk.grab:GetPoint(1)))
			Check(Value() == 45, "held still, it stays")
			To(0.29 * 611)
			walk.grab:GetScript("OnMouseUp")(walk.grab, "LeftButton")
			Check(#wrote == 1 and wrote[1] == "nameplateMaxDistance 15" and Value() == 15 and not walk.grab:GetScript("OnUpdate") and cvars.nameplatePlayerMaxDistance == "40",
				"let go: NPCs' written once, players' as it was", table.concat(wrote, ", "))
			-- Reset page.
			StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, P.content)
			Check(cvars.nameplateMaxDistance == "60", "Reset page: yours back", cvars.nameplateMaxDistance)
			Page("size")
			-- The page closed mid-drag: nothing kept.
			wrote = {}
			walk.grab:GetScript("OnMouseDown")(walk.grab, "LeftButton")
			To(60)
			walk.grab:GetScript("OnHide")(walk.grab)
			Check(#wrote == 0 and P.range == nil and not walk.grab:GetScript("OnUpdate"), "closed mid-drag: nothing written, nothing left running")
			-- A fight: the line isn't taken; one that starts mid-drag keeps yours.
			fight = true
			walk.grab:GetScript("OnMouseDown")(walk.grab, "LeftButton")
			Check(not walk.grab:GetScript("OnUpdate"), "in a fight: not taken")
			s = Row("size", "Nameplate range").control.slider
			s:SetValue(20)
			s:GetScript("OnValueChanged")(s, 20)
			s:GetScript("OnMouseUp")(s, "LeftButton")
			Flush(SettingsPanel, 0.2)
			Check(#wrote == 0 and P.range == nil and Value() == 45, "nor the slider, back where it was", Value())
			fight = false
			walk.grab:GetScript("OnMouseDown")(walk.grab, "LeftButton")
			To(60)
			fight = true
			walk.grab:GetScript("OnMouseUp")(walk.grab, "LeftButton")
			fight = false
			Check(#wrote == 0 and P.range == nil and cvars.nameplateMaxDistance == "60", "a fight mid-drag: yours stays")
			SetCVar, InCombatLockdown, P.chosen = set, calm, nil
			rawset(stage, "GetLeft", left)
			rawset(stage, "GetEffectiveScale", nil)
			for _, key in ipairs({ "nameplateMaxDistance", "nameplatePlayerMaxDistance" }) do
				local entry = ns.FindEntryOf(key)
				Check(entry and entry.page.name == "Nameplates & Names", "/cine find " .. key .. ": as before", entry and entry.page.name)
			end
			Page("size")
		end
		-- (The names part left to the game: the switch holds nothing there.)
		P.chosen = nil
		db.hidePlayerHeadNames, db.handleNames = true, false
		Check(ns.HeadNameShown("Friends"), "the names part off: the switch hides nothing")
		db.hidePlayerHeadNames, db.handleNames = false, true
		-- Names taken by the game's drawing are ours again on the other pages, and can be clicked.
		P.SetStreet(true)
		Page("size")
		local clicks = {} -- (the stand-in always says no to IsMouseEnabled)
		for i, unit in ipairs(P.stage.units) do rawset(unit, "EnableMouse", function(_, on) clicks[i] = on end) end
		P.Go({ t = "home" })
		Check(P.stage.walk.under:GetFrameLevel() > P.stage:GetFrameLevel() and P.stage.walk.under:GetFrameLevel() < P.stage.units[#P.stage.units]:GetFrameLevel(),
			"the figures: over the stage's backdrop, under every name")
		Check(not P.stage.walk.views:IsShown() and not P.stage.walk.scene:IsShown(), "the first page: no street left")
		Check(clicks[1] == true and clicks[3] == true, "the first page: every name clicks")
		P.SetStreet(false)
		-- /cine find still goes where it did.
		for _, key in ipairs({ "hidePlayerHeadNames", "hideHeadNamesFriendlyMinions", "hideHeadNamesEnemies", "hideHeadNamesEnemyMinions", "hideHeadNamesNPCs" }) do
			local entry = ns.FindEntryOf(key)
			Check(entry and entry.page.name == "Nameplates & Names", "/cine find " .. key .. ": + More", entry and entry.page.name)
		end
		Page("size")
	end
	-- Off: the preview gives way to the note, and other pages are as high as they were.
	db.plateNameStyle = false
	ns.NameStyleOffNote()
	Check(not P.stage.walk.cam:IsShown() and not P.stage.units[1]:IsShown(), "Name Style off: no preview of sizes that aren't ours")
	db.plateNameStyle = true
	ns.NameStyleOffNote()
	Page("size")
	Check(P.stage:GetHeight() == 236, "Size and distance: the higher stage")
	Page("name")
	Check(P.stage:GetHeight() == 140 and not P.stage.walk.cam:IsShown() and not P.stage.walk.figures[1]:IsVisible(), "the other pages: the stage as it was")
	print(("%s: %d checks, %d failed"):format(bad == 0 and "PASS" or "FAIL", done, bad))
	-- The same with the name up all along, as in the game (run qe65e, 2026-12-29: each Up above took a fresh measure,
	-- and hid that a new Size under twice the old one kept the old one's: 8.4 px drawn, not 12).
	Screen(1440, 0.64)
	local function Live(words)
		Run(1.2)
		P.who, P.cam = "Friends", zoom
		Page("size")
		P.DrawStage()
		local px, unit = Read(), P.stage.units[yards > 18 and 3 or 1]
		-- (A pixel off is the hold on a whole pixel, PIXEL_HOLD: 13.4 stays 14 where it was 14.)
		Check(px and math.abs(px - unit.px) < 1.05, words .. ": the name on screen as the preview says", ("%.1f / %s"):format(px or 0, unit.px))
	end
	-- (The rows' own say on the plate left out: this stand-in's rows hide it as settings change.)
	local setBody = ns.SetPlateBody
	local MOVES = {
		{ "Size 12", function() Slide("size", "Size", 12) end },
		{ "Size 30", function() Slide("size", "Size", 30) end },
		{ "Size 40", function() Slide("size", "Size", 40) end },
		{ "One size", function() Pick("size", "Names are", "one") end },
		{ "Follow zoom", function() Pick("size", "Names are", "zoom") end },
		{ "Smaller far away", function() Pick("size", "Names are", "far") end },
		{ "Never smaller 25", function() Slide("sizeMore", "Never smaller than", 25) end },
		{ "Never bigger 12", function() Slide("sizeMore", "Never bigger than", 12) end },
		{ "Reset", function() Fresh() ns.Studio.frames.names.refresh() ns.RefreshPlateNameStyle() end },
	}
	for _, where in ipairs({ 5, 40 }) do
		for _, camera in ipairs({ 4, 12 }) do
			Fresh()
			zoom, yards = camera, where
			ns.SetPlateBody = setBody
			Up()
			ns.SetPlateBody = function() end
			Run(1.2)
			for i, a in ipairs(MOVES) do
				for j, b in ipairs(MOVES) do
					if i ~= j and Shown(a[1]:find("Never") and "sizeMore" or "size", a[1]:find("Never b") and "Never bigger than" or "Names are") then
						MOVES[#MOVES][2]()
						a[2]()
						if not (b[1] == "Never bigger 12" and not Shown("sizeMore", "Never bigger than") or b[1] == "Never smaller 25" and not Shown("sizeMore", "Never smaller than")) then
							b[2]()
							Live(("live, %d yd, camera %d: %s, then %s"):format(where, camera, a[1], b[1]))
						end
					end
				end
			end
		end
	end
	ns.SetPlateBody = setBody
	UIParent.GetEffectiveScale = uiScale
	for _, w in ipairs(wow.warnings) do Check(false, "a warning", w) end
	total, wrong = done, bad
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=name style,on=handlePlates,on=handleNames")
os.remove(out)
-- (The end the prerelease reads: the live checks after the first count, and warnings, are in it.)
print(("%s namesizeuse %s: %d checks, %d failed"):format(wrong == 0 and "ALL PASS" or "FAILED", client, total, wrong))
if wrong > 0 then os.exit(1) end
