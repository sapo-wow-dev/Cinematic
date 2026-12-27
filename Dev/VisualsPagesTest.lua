-- /cine debug visualspages: Visuals' and Audio's one-page pages (UI/CardKit.lua, Atmosphere/VisualsPages.lua) in the
-- game: Letterbox, Weather, Screen Effects, Graphics Boost, Audio. Offline (Tools/offline/effectpages.lua) every
-- control changes a setting and shows it; here what only the game shows: real letters, art and sliders, bars, cost.
--   1 update     the update of old saves ran (effectPagesV1); what yours became, logged
--   2 views      each page as it opens, each line opened, More, everything on: words and controls apart, none cut, shots
--   3 controls   every slider, switch and pick used by its own click or drag value (PASS/FAIL)
--   4 bars       the Letterbox page's own switch, in CineMode: on, the bars come; off, they go; its key with it off
--   5 graphics   a Graphics Boost slider moves the game's setting; its x puts the game's own back, also one at the
--                slider's most (run q60c3, 2026-12-25: retail's grass at 256 came back as 48, and the test passed)
--   6 pictures   each picture's eye plays and stops; a shot mid-way; what a frame of it costs
--   7 cost       a page made, laid out again, a setting changed: ms
--   8 scenes     the places behind the previews (ns.PREVIEW_SCENES): a shot of all five previews that show one (these
--                pages, each weather by its own row, Vitals Vision, a Style page with its scene on): look at each
--   9 weatherrows  Weather's three rows, each turned on by its own switch from all off: it opens, plays, ends by itself, its
--                main effects at 50%; a strength moved stops the demo; its last effect off turns it off; a shot of each
--  10 putback    your settings back, then every graphics setting the game has against how it was before the first change
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.visualsPagesTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local GONE = "<nil>"
local PAGES = { "Letterbox", "Weather", "Screen Effects", "Graphics+", "Audio" }

-- The pages' settings: plain ones by these names.
local OURS = { "^letterbox", "^weather", "^vignette", "^innGlow", "^dofScale$", "^depthOfField$", "^graphicsPlus", "^music",
	"^visualEffects$", "^screenEffectsPage$" }
local function Ours(key)
	if type(key) ~= "string" then return false end
	for _, pattern in ipairs(OURS) do if key:find(pattern) then return true end end
	for _, fx in ipairs({ "inn", "haze", "frost", "rainlens", "lightning", "density" }) do if key == fx .. "Always" then return true end end
	return false
end
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do if Ours(key) and type(value) ~= "table" then made[key] = value end end
	return made
end
local function PutBack(was)
	for key in pairs(Snap()) do if was[key] == nil then ns.db[key] = nil end end
	for key, value in pairs(was) do if value == GONE then ns.db[key] = nil else ns.db[key] = value end end
	if ns.BumpSettings then ns.BumpSettings() end
	ns.letterboxDirty = true
	if ns.RefreshTint then ns.RefreshTint() end
	if ns.ApplyGraphicsPlus then ns.ApplyGraphicsPlus() end
	for _, P in pairs(ns.cardPages or {}) do P.Layout() end
end
local function Changed(was)
	local now, count = Snap(), 0
	for key, value in pairs(now) do if was[key] ~= value then count = count + 1 end end
	for key in pairs(was) do if now[key] == nil then count = count + 1 end end
	return count
end
-- Every graphics setting the game has, as text: Graphics Boost's own, and all in its console's graphics part.
local function GraphicsNow()
	local made = {}
	local function Add(name)
		local ok, value = pcall(GetCVar, name)
		if ok and value ~= nil then made[name] = tostring(value) end
	end
	local List = _G.ConsoleGetAllCommands or (C_Console and C_Console.GetAllCommands)
	local ok, all = pcall(List or error)
	local part = Enum and Enum.ConsoleCategory and Enum.ConsoleCategory.Graphics or 1
	for _, each in ipairs(ok and type(all) == "table" and all or {}) do
		-- (Not the screenshot format: the test kit sets it for its shots and puts it back after the last step.)
		if each.category == part and (each.commandType or 0) == 0 and not each.command:lower():find("^screenshot") then Add(each.command) end
	end
	for _, setting in ipairs(ns.GRAPHICS_PLUS) do
		Add(setting.cvar)
		for _, cvar in ipairs(setting.also or {}) do Add(cvar) end
	end
	return made
end
-- { "name: was -> now" } of those not as they were; and how many were looked at.
local function GraphicsMoved(was)
	local now, moved, count = GraphicsNow(), {}, 0
	for name, value in pairs(was) do
		count = count + 1
		if now[name] ~= value and not (tonumber(value) and tonumber(value) == tonumber(now[name])) then
			moved[#moved + 1] = ("%s: %s -> %s"):format(name, value, tostring(now[name]))
		end
	end
	table.sort(moved)
	return moved, count
end
-- Yours kept, once a run, before the first change; every page on.
local kept, graphicsWas, settingsWas
local function KeepYours(r)
	if kept ~= r then
		kept = r
		graphicsWas, settingsWas = GraphicsNow(), Snap()
		r:Keep("graphics", graphicsWas)
		r:Keep("was", settingsWas)
	end
	for _, key in ipairs({ "visualEffects", "letterboxPage", "letterbox", "weatherPage", "screenEffectsPage", "graphicsPlus", "musicInCinematic" }) do
		ns.db[key] = true
	end
end
local function Open(r, page)
	if ns.MakeLazyPages then ns.MakeLazyPages("visualspages test", { { canvas = ns.SettingsPageCanvas(page) } }) end
	local P = ns.cardPages and ns.cardPages[page]
	if not P then r:Fail(page .. ": no page") return nil end
	ns.OpenOptions(page)
	local up = r:WaitStable(function() return P.cards[1].frame:IsVisible() end, 0.3, 6, 0.1)
	if not r:Verdict(up, page .. ": the page is up") then return nil end
	P.moreOpen = false
	for _, card in ipairs(P.cards) do card.open = nil end
	P.Layout()
	return P
end
local function Rows(P, fn)
	local function Walk(list, under, parent)
		for _, row in ipairs(list.lines) do
			fn(row, under, parent)
			if row.sub then Walk(row.sub, under .. (row.label or "") .. " > ", row) end
		end
	end
	for _, card in ipairs(P.cards) do Walk(card, card.more and "More > " or "") end
end
local function AllOn(P)
	P.moreOpen = true
	P.Layout()
	Rows(P, function(row)
		if row.switch and not row.switch.On() and row.switch.settingKey ~= "letterboxLinked" then row.switch:Click() end
	end)
	P.moreOpen = false
	P.Layout()
end
local SHOTS = { ["Letterbox as it opens"] = true, ["Letterbox Height"] = true, ["Letterbox Look"] = true, ["Letterbox More"] = true,
	["Weather as it opens"] = true, ["Weather Rain"] = true, ["Weather Snow"] = true, ["Weather Sandstorm"] = true, ["Weather More"] = true, ["Screen Effects as it opens"] = true,
	["Screen Effects Vignette"] = true, ["Graphics+ as it opens"] = true, ["Graphics+ Ground clutter"] = true, ["Graphics+ More"] = true,
	["Audio as it opens"] = true, ["Audio Starts with"] = true, ["Audio More"] = true }

ns.TestKit.Define({
	name = "visualspages",
	key = "visualsPagesTest",
	title = "Visuals and Audio: the new pages",
	about = "Letterbox, Weather, Screen Effects, Graphics Boost and Audio: every view, control, the bars, the pictures and the cost",
	needs = "Out of a fight",
	gamepad = false,
	files = { "UI/CardKit.lua", "Atmosphere/VisualsPages.lua", "Atmosphere/Letterbox.lua", "UI/GridRows.lua" },
	putBack = function(extra)
		if not (extra and extra.was) then return "nothing changed" end
		PutBack(extra.was)
		-- (Whatever Graphics Boost's still aren't, a stopped run's or a bug's: written back here. The putback step
		-- has said so by then.)
		local wrote = 0
		for _, setting in ipairs(extra.graphics and not InCombatLockdown() and ns.GRAPHICS_PLUS or {}) do
			for _, cvar in ipairs({ setting.cvar, unpack(setting.also or {}) }) do
				local was = extra.graphics[cvar]
				if was and GetCVar(cvar) ~= was and not (tonumber(was) and tonumber(was) == tonumber(GetCVar(cvar))) then
					SetCVar(cvar, was)
					wrote = wrote + 1
				end
			end
		end
		return "your Visuals and Audio settings back" .. (wrote > 0 and (", %d graphics setting(s) written back"):format(wrote) or "")
	end,
	steps = {
		{ key = "update", title = "your own settings after the update", handsOff = true, run = function(r)
			if not ns.CreateLetterboxPage then return r:Skip("Atmosphere left out") end
			local db = ns.db
			r:Verdict(db.effectPagesV1 == true, "the update of old saves ran")
			for _, key in ipairs({ "letterboxPage", "letterbox", "letterboxAlways", "letterboxKeyAlone", "letterboxStyle", "weatherStyle",
				"styleGeneral", "letterboxSizeBy", "letterboxSize", "weatherRowsV1", "weatherRainOn", "weatherSnowOn", "weatherSandstormOn",
				"weatherRainTintStrength", "weatherFrostStrength", "weatherFrostFlat", "weatherOldFades" }) do
				r:Log(("  yours: %s = %s"):format(key, tostring(db[key])))
			end
			r:Verdict(db.letterboxStyle ~= false and db.weatherStyle ~= false, "no look left off with no switch to turn it on")
			r:Verdict(not db.letterboxPage or db.letterbox or db.letterboxOnDiscover or db.chatCamImmersive, "the Letterbox page's switch says what shows")
		end },
		{ key = "views", title = "every page, every line open", handsOff = true, run = function(r)
			KeepYours(r)
			for _, page in ipairs(PAGES) do
				local P = Open(r, page)
				if P then
					AllOn(P)
					local count, bad = 0, 0
					local function Look(name)
						r:Sleep(0.05)
						count = count + 1
						local content = P.cards[1].frame:GetParent()
						local lines = Steps.Collisions(content, { inside = content, slack = 2 })
						if not ns.noRealLayout and #lines > 0 then
							bad = bad + 1
							r:Fail(name .. ": " .. table.concat(lines, " | "):sub(1, 500))
						end
						if SHOTS[name] then r:Shot(name, { behind = _G.SettingsPanel }) end
					end
					Look(page .. " as it opens")
					for _, card in ipairs(P.cards) do
						if card.more then
							P.moreOpen = true
							P.Layout()
							Look(page .. " More")
						end
						for _, row in ipairs(card.lines) do
							if row.sub and row:IsShown() then
								P.Open(row, true)
								Look(page .. " " .. row.label)
								P.Open(row, false)
							end
						end
					end
					r:Verdict(bad == 0, ("%s: %d views, %d wrong"):format(page, count, bad))
				end
			end
		end },
		{ key = "controls", title = "every control used", handsOff = true, run = function(r)
			KeepYours(r)
			for _, page in ipairs(PAGES) do
				local P = Open(r, page)
				if P then
					AllOn(P)
					P.moreOpen = true
					P.Layout()
					local used, bad = 0, 0
					local list = {}
					Rows(P, function(row, under, parent)
						if row.label == ns.L["Custom Show in"] then return end -- (only for a player with one of their own)
						local name = page .. " > " .. under .. (row.label or "")
						if row.slider then
							list[#list + 1] = { name, function()
								local s = row.slider
								local lo, hi = s:GetMinMaxValues()
								s:SetValue(s:GetValue() - lo < (hi - lo) / 2 and hi or lo)
							end, parent }
						end
						if row.switch then list[#list + 1] = { name .. " switch", function() row.switch:Click() end, parent } end
						if row.picks then
							list[#list + 1] = { name, function()
								for _, b in ipairs(row.picks.buttons) do
									-- (The picked one's words are white, the others gray: gold told them apart till 3ead0848, q5c53.)
									if (b.words:GetTextColor()) < 0.9 then b:Click() return end
								end
							end, parent }
						end
					end)
					for _, each in ipairs(list) do
						-- (Its line opened first, as a player must: a closed line's controls aren't drawn, so they don't
						-- show your setting yet. Run q221a, 2026-12-25: Opacity and Line "changed nothing".)
						if each[3] and each[3].list.open ~= each[3] then P.Open(each[3], true) end
						local was = Snap()
						used = used + 1
						local ok, err = pcall(each[2])
						if not ok then
							bad = bad + 1
							r:Fail(each[1] .. ": " .. tostring(err))
						elseif not ns.noRealLayout and Changed(was) == 0 then
							bad = bad + 1
							r:Fail(each[1] .. ": changes nothing")
						end
						PutBack(was)
						r:Sleep(0.02) -- (a frame between: no long freeze)
					end
					r:Verdict(used > 2 and bad == 0, ("%s: %d controls used, %d wrong"):format(page, used, bad))
				end
			end
			if ns.StopEffectPreview then ns.StopEffectPreview() end
		end },
		{ key = "bars", title = "the Letterbox page's switch, in CineMode", handsOff = true, cineMode = true, run = function(r)
			KeepYours(r)
			local db = ns.db
			local P = Open(r, "Letterbox")
			if not P then return end
			-- (As a new install: the page off, its row anywhere; switched on by its own switch.)
			db.letterboxPage, db.letterbox, db.letterboxAlways, db.letterboxSizeBy, db.letterboxSize = false, false, true, "height", 0.08
			db.letterboxKeyAlone, db.letterboxLinked, db.letterboxOffInCombat = false, true, false
			if ns.BumpSettings then ns.BumpSettings() end
			Steps.Cine(r, true)
			r:Sleep(1)
			local function Up() return ns.LetterboxUp() and true or false end
			r:Verdict(not Up(), "page off, CineMode on: no bars")
			ns.FlipSettingKey("letterboxPage")
			local came = r:WaitStable(Up, 0.3, 6, 0.1)
			r:Verdict(db.letterboxPage == true and came, ("switched on: the bars come (page %s, row %s)"):format(tostring(db.letterboxPage), tostring(db.letterbox)))
			r:Sleep(1.5)
			local tall = Steps.Num(ns.letterbox.top:GetHeight())
			local _, screenH = ns.CoverSize()
			local all = screenH + (ns.letterbox.gap or 0) -- (the notch strip the bars reach over, as UpdateLetterbox adds it)
			r:Verdict(tall and math.abs(tall - all * 0.08) < 1, ("8%% tall: %s of %s"):format(tostring(tall), tostring(all)))
			r:Shot("the page beside the real bars", { behind = _G.SettingsPanel })
			ns.FlipSettingKey("letterboxPage")
			r:Verdict(r:WaitStable(function() return not Up() end, 0.3, 8, 0.1), "switched off: the bars go")
			Cinematic_ToggleLetterbox()
			r:Sleep(1)
			r:Verdict(not Up(), "off: its key brings none")
			-- (Who had the page on for its key alone, before the update.)
			db.letterboxKeyAlone = true
			Cinematic_ToggleLetterbox()
			r:Verdict(r:WaitStable(Up, 0.3, 6, 0.1), "off by the update: its key still brings them")
			Cinematic_ToggleLetterbox()
			r:Verdict(r:WaitStable(function() return not Up() end, 0.3, 8, 0.1), "...and takes them out")
			Steps.Cine(r, false)
		end },
		{ key = "graphics", title = "a Graphics Boost slider and the game's setting", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r, "Graphics+")
			if not P then return end
			local group = P.cards[1].lines[1]
			P.Open(group, true)
			local row = group.sub.lines[1]
			local setting
			for _, each in ipairs(ns.GRAPHICS_PLUS) do if each.key == row.slider.settingKey then setting = each end end
			if not setting then return r:Fail("no setting behind the first slider") end
			if row.button:IsShown() then row.button:Click() end
			r:Sleep(0.3)
			local own = tonumber(GetCVar(setting.cvar))
			local lo, hi = row.slider:GetMinMaxValues()
			row.slider:SetValue(row.slider:GetValue() > lo and lo or hi)
			r:Sleep(0.5)
			local moved = tonumber(GetCVar(setting.cvar))
			r:Verdict(own and moved and moved ~= own and row.button:IsShown(), ("%s: %s, moved to %s, its x shown %s, %q"):format(setting.cvar,
				tostring(own), tostring(moved), tostring(row.button:IsShown()), tostring(group.value:GetText())))
			r:Shot("Graphics Boost: one moved", { behind = _G.SettingsPanel })
			row.button:Click()
			r:Sleep(0.5)
			r:Verdict(tonumber(GetCVar(setting.cvar)) == own and not row.button:IsShown(), ("its x: back to %s"):format(tostring(GetCVar(setting.cvar))))
			-- (The same with the game's own at the slider's most.)
			SetCVar(setting.cvar, tostring(setting.max))
			r:Sleep(0.7)
			local most = tonumber(GetCVar(setting.cvar))
			row.slider:SetValue(lo)
			r:Sleep(0.7)
			local low = tonumber(GetCVar(setting.cvar))
			row.button:Click()
			r:Sleep(0.7)
			local back = tonumber(GetCVar(setting.cvar))
			SetCVar(setting.cvar, tostring(own))
			r:Verdict(most == setting.max and low ~= most and back == most, ("the game's own at the most: %s, moved to %s, its x: back to %s"):format(
				tostring(most), tostring(low), tostring(back)))
			r:Sleep(0.7)
		end },
		{ key = "pictures", title = "each picture's eye", handsOff = true, run = function(r)
			KeepYours(r)
			for _, page in ipairs({ "Letterbox", "Weather", "Screen Effects", "Audio" }) do
				local P = Open(r, page)
				if P then
					AllOn(P)
					local picture = P.pictureFrame
					local function Click() picture.eye:GetScript("OnClick")(picture.eye, "LeftButton") end
					Click()
					r:Sleep(1.2)
					r:Verdict(picture.Playing(), page .. ": its eye plays the picture")
					r:Shot(page .. " playing", { behind = _G.SettingsPanel })
					if picture.Playing() then Click() end
					r:Sleep(0.4)
					r:Verdict(not picture.Playing(), page .. ": again: it stopped")
				end
			end
		end },
		{ key = "cost", title = "what the pages cost", handsOff = true, run = function(r)
			KeepYours(r)
			for _, page in ipairs(PAGES) do
				local P = Open(r, page)
				if P then
					AllOn(P)
					local N, at, kb = 20, debugprofilestop(), collectgarbage("count")
					for _ = 1, N do P.Layout() end
					local ms = (debugprofilestop() - at) / N
					r:Verdict(ms < 5, ("%s: laid out and drawn again: %.2f ms, %.1f KB"):format(page, ms, (collectgarbage("count") - kb) / N))
				end
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		{ key = "scenes", title = "the places behind the previews", handsOff = true, run = function(r)
			KeepYours(r)
			-- (Whether a file is in the client only a shot shows: SetTexture doesn't answer false for a missing one, run
			-- q2288 2026-12-25, both clients.)
			-- (Each weather's own look on: how clear it is over its place is what the shots are for. putback puts yours back.)
			for key, value in pairs({ weatherRainOn = true, weatherSnowOn = true, weatherSandstormOn = true, weatherRainTint = true,
				weatherRainTintStrength = 0.5, weatherSnowTint = true, weatherSnowTintStrength = 0.5, weatherSandstormTint = true,
				weatherSandstormTintStrength = 0.5, weatherFrost = true, weatherFrostStrength = 0.7,
				weatherRainLens = true, weatherRainLensStrength = 0.55 }) do ns.db[key] = value end
			for _, page in ipairs({ "Letterbox", "Weather", "Screen Effects" }) do
				local P = Open(r, page)
				local scene = P and P.pictureFrame.scene
				if scene and page == "Weather" then
					local seen = {}
					for _, sky in ipairs({ "Rain", "Snow", "Sandstorm" }) do
						P.Open(P.weatherRows[sky], true)
						P.pictureFrame.Stop()
						r:Sleep(0.5)
						local file = tostring(scene:GetTexture())
						r:Verdict(P.Sky() == sky and not seen[file], ("Weather, %s: a place of its own (%s)"):format(sky, file))
						seen[file] = true
						r:Shot("scene: Weather " .. sky)
					end
				elseif scene then
					r:Sleep(0.5)
					r:Verdict(scene:IsVisible() and scene:GetTexture() ~= nil, page .. ": its place shows")
					r:Shot("scene: " .. page)
				end
			end
			r:Set("visionsAll", true)
			r:Set("lowHealth", true)
			ns.OpenOptions("Vitals Vision")
			r:Sleep(1)
			local vitals = ns.settingsCanvases and ns.settingsCanvases["Vitals Vision"]
			r:Verdict(vitals and vitals:IsVisible(), "Vitals Vision is up")
			r:Shot("scene: Vitals Vision")
			-- A Style page's preview, its scene turned on.
			r:Set("stylePreviewBack", "scene")
			-- (Your themes: Style General is one new page without it since 582e050f. Made first: offline no OnShow does.)
			if ns.MakeLazyPages then ns.MakeLazyPages("visualspages test", { { canvas = ns.SettingsPageCanvas("Style Themes") } }) end
			ns.OpenOptions("Style Themes")
			r:Sleep(1)
			local shown = 0
			local function Walk(frame)
				if frame.styleScene and not frame.lookD and frame:IsVisible() then
					ns.RecutStyleScene(frame)
					shown = shown + 1
				end
				for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
			end
			local style = ns.settingsCanvases and ns.settingsCanvases["Style Themes"]
			if style then Walk(style) end
			r:Sleep(0.5)
			r:Verdict(shown > 0, ("Style Themes: %d preview(s) with the scene"):format(shown))
			r:Shot("scene: Style Themes")
			ns.TestKit.CloseSettings()
		end },
		-- (2026-12-26, the user: "how come there isnt just a rain, snow, and sandstom control? this page is confusing".)
		{ key = "weatherrows", title = "each weather's row, from all off", handsOff = true, run = function(r)
			KeepYours(r)
			local db = ns.db
			for _, parts in pairs(ns.WEATHER_PARTS) do
				db[parts.on] = false
				for id, part in pairs(parts) do if id ~= "on" then db[part.switch], db[part.strength] = false, 0 end end
			end
			local P = Open(r, "Weather")
			if not P then return end
			local picture = P.pictureFrame
			local function Count()
				local count = 0
				for _, region in ipairs({ picture.fx:GetRegions() }) do if region:IsShown() then count = count + 1 end end
				return count
			end
			r:Verdict(#P.cards[1].lines == 3, ("three rows: %d"):format(#P.cards[1].lines))
			r:Shot("weather: all off", { behind = _G.SettingsPanel })
			for _, name in ipairs({ "Rain", "Snow", "Sandstorm" }) do
				local row, parts = P.weatherRows[name], ns.WEATHER_PARTS[name]
				row.switch:Click()
				r:Sleep(2.5) -- (its effects are all in after 2)
				local played = Count()
				r:Verdict(db[parts.on] and P.cards[1].open == row and P.Sky() == name and picture.Playing(),
					name .. " on: open, and its demo plays")
				r:Verdict(ns.WeatherPart(name, "color") == 0.5 and ns.WeatherPart(name, "density") == 0, name .. ": its color at 50%, not heavier")
				-- What a frame of it costs.
				for _, child in ipairs({ picture:GetChildren() }) do
					local run = picture.Playing() and child:GetScript("OnUpdate")
					if run then
						local N, at, kb = 50, debugprofilestop(), collectgarbage("count")
						for _ = 1, N do run(child, 0.016) end
						local ms = (debugprofilestop() - at) / N
						r:Verdict(ms < 1, ("%s: a frame of it: %.3f ms, %.2f KB"):format(name, ms, (collectgarbage("count") - kb) / N))
					end
				end
				r:Shot("weather: " .. name .. " just turned on", { behind = _G.SettingsPanel })
				local ended = r:WaitFor("The demo ends by itself", { handsOff = true, check = function() return not picture.Playing() end })
				local still = Count()
				r:Verdict(ended and still > 20 and played >= still, ("%s: ended by itself, the weather still shows: %d parts, %d while it played")
					:format(name, still, played))
			end
			-- Closed, each says what's on.
			P.Open(P.cards[1].open, false)
			for _, name in ipairs({ "Rain", "Snow", "Sandstorm" }) do
				local row = P.weatherRows[name]
				r:Verdict((row.value:GetText() or "") ~= "", ("%s closed: %q"):format(name, tostring(row.value:GetText())))
			end
			r:Shot("weather: all on, closed", { behind = _G.SettingsPanel })
			-- A strength moved while it plays; its effects off one by one.
			local snow = ns.WEATHER_PARTS.Snow
			P.Open(P.weatherRows.Snow, true)
			r:Sleep(0.5)
			local was = picture.Playing()
			P.controls[snow.frost.strength]:SetValue(100)
			r:Sleep(0.1)
			r:Verdict(was and not picture.Playing() and ns.WeatherPart("Snow", "frost") == 1, "Frost moved to 100% while it plays: the demo stops")
			r:Shot("weather: Snow open, Frost at 100%", { behind = _G.SettingsPanel })
			for _, id in ipairs({ "color", "frost" }) do P.controls[snow[id].switch]:Click() end
			r:Verdict(not db[snow.on] and P.cards[1].open == nil, "Snow's last effect off: it's off, and closed")
			-- A year-round frost from before: told, under More.
			db.frostAlways = true
			P.moreOpen = true
			P.Layout()
			r:Sleep(0.3)
			r:Shot("weather: More, with a Show in of your own", { behind = _G.SettingsPanel })
			db.frostAlways = false
			P.moreOpen = false
			P.Layout()
			ns.TestKit.CloseSettings()
		end },
		{ key = "putback", title = "every graphics setting as it was", handsOff = true, run = function(r)
			KeepYours(r)
			PutBack(settingsWas)
			local moved, count
			r:WaitStable(function() moved, count = GraphicsMoved(graphicsWas) return #moved == 0 end, 1, 8, 0.5)
			for _, line in ipairs(moved) do r:Log("  not back: " .. line) end
			r:Verdict(#moved == 0, ("%d graphics settings compared with before, %d not back%s"):format(count, #moved,
				moved[1] and (": " .. moved[1]) or ""))
		end },
	},
})
