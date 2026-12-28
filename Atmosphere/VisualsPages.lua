-- The Atmosphere hub's Visuals pages (Letterbox, Weather, Screen Effects, Graphics Boost) and Audio, one simple page
-- each (2026-12-25, the user: "think apple for design"): a picture that stays put, a card with a line per effect, + More.
-- As Tools/visuals-audio-menu-mock.html draws them; the lines are UI/CardKit.lua's. No tabs: how each effect looks,
-- how strong it is and where it shows are on its one line.
-- The pictures are drawn by the effects' own code where it can be asked (ns.DrawLetterbox, ns.SetVignette,
-- ns.WeatherColor), over the scene the other pages use. Drawn on a change; each frame only while an eye plays.
local _, ns = ...
local L = ns.L

ns.Module("atmosphere", function() -- (only with Atmosphere loaded, Modules.lua)

local W = ns.CARD_WIDTH

-- A page: its title, switch and lines. page: { id, title, key (its switch), tip, changed, switched(on), body(P, stackless)
-- }. Its body's made the first time it's needed (Options.lua's lazyPages).
local function MakePage(kit, page)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", page.title)
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	kit.PageSwitch(content, page.key, L["Enable Page"], page.tip, title, function(on)
		if page.switched then page.switched(on) end
		if page.changed then page.changed() end
	end)
	local Make = ns.LazyPageBody(canvas, page.id, function()
		local spec = { key = page.key, changed = page.changed }
		local P = ns.CardPage(kit, canvas, content, spec)
		page.body(P, spec, content)
		P.Done(page.id)
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, page.id, page.title)
	return Make
end

local EVERYWHERE = "Shows the whole time in CineMode, including fights and the Calm Timer after them."
local function DB() return ns.GetDB() end
local function Clamp(v) return math.max(0, math.min(1, v)) end
local function Refreshed()
	ns.letterboxDirty = true
	if ns.RefreshTint then ns.RefreshTint() end
end
-- A layer over a picture's scene, filled.
local function Layer(picture, sub, add)
	local layer = picture.fx:CreateTexture(nil, "ARTWORK", nil, sub)
	layer:SetAllPoints()
	if add then layer:SetBlendMode("ADD") end
	return layer
end

-- Letterbox --------------------------------------------------------------------------
function ns.CreateLetterboxPage(kit)
	local HEIGHT, HOLD = 230, 0.6 -- (the picture's; seconds its bars stay out while the eye plays)
	local function ByHeight() return DB().letterboxSizeBy ~= "aspect" end
	local function Linked() return DB().letterboxLinked ~= false end
	local function SetTop(value)
		local db = DB()
		db.letterboxSize = value
		if Linked() then db.letterboxSizeBottom = value end
	end
	local function BottomNow()
		local db = DB()
		return Linked() and db.letterboxSize or db.letterboxSizeBottom or db.letterboxSize
	end
	MakePage(kit, { id = "Letterbox", title = L["Letterbox"], key = "letterboxPage",
		tip = L["Black bars at the top and bottom of the screen in CineMode, like in a movie."],
		changed = Refreshed,
		-- (Its row's own switch, letterbox, with the page's: on is on, wherever it was turned off.)
		switched = function(on)
			local db = DB()
			db.letterboxKeyAlone = false -- (picked here: off is off for its key too)
			if not on then return end
			db.letterbox = true
			if not ns.RowOnAnywhere("effect:letterbox", db.letterboxAlways) then db.letterboxAlways = true end
		end,
		body = function(P)
			local screen, bars, drag
			local function OutTime() return math.max(0.05, ns.LetterboxTime(ns.LetterboxLook(), false)) end
			local function InTime() return math.max(0.05, ns.LetterboxTime(ns.LetterboxLook(), true)) end
			P.Picture({ height = HEIGHT, key = "letterbox_picture", name = L["Letterbox"],
				tip = L["Takes the bars out and brings them back in, like at the start and end of a fight."],
				seconds = function() return OutTime() + HOLD + InTime() end,
				-- (A little screen of your screen's own shape, the bars over it as the real ones are drawn.)
				made = function(picture)
					screen = CreateFrame("Button", nil, picture.fx)
					screen:SetPoint("CENTER")
					if screen.SetClipsChildren then screen:SetClipsChildren(true) end
					local scene = screen:CreateTexture(nil, "BACKGROUND", nil, -8)
					scene:SetAllPoints()
					picture.scene = scene
					bars = CreateFrame("Frame", nil, screen)
					bars:SetAllPoints()
					bars:SetFrameLevel(screen:GetFrameLevel() + 1)
					ns.MakeLetterboxBars(bars)
					-- A bar dragged: its height, both while they're the same.
					local function Drag()
						local _, y = GetCursorPosition()
						local top, tall = screen:GetTop(), screen:GetHeight()
						if not (y and top) then return end
						local share = (top - y / screen:GetEffectiveScale()) / tall
						if drag == "bottom" then share = 1 - share end
						share = math.floor(math.max(0, math.min(0.25, share)) * 100 + 0.5) / 100
						local db = DB()
						if share == (drag == "bottom" and BottomNow() or db.letterboxSize) then return end
						if drag == "bottom" and not Linked() then db.letterboxSizeBottom = share else SetTop(share) end
						P.Touched()
						for _, key in ipairs({ "letterboxSize", "letterboxSizeBottom" }) do
							if P.controls[key] then P.controls[key]:Refresh() end
						end
					end
					local dragger = CreateFrame("Frame", nil, screen) -- (its loop: only while the button's down)
					dragger:Hide()
					ns.SetOnUpdate(dragger, function()
						if not drag or not IsMouseButtonDown("LeftButton") then
							drag = nil
							dragger:Hide()
							return
						end
						Drag()
					end)
					screen:SetScript("OnMouseDown", function(self, button)
						if button ~= "LeftButton" or not P.On() or not ByHeight() or picture.Playing() then return end
						local _, y = GetCursorPosition()
						local _, middle = self:GetCenter()
						drag = y / self:GetEffectiveScale() < middle and "bottom" or "top"
						dragger:Show()
					end)
					screen:SetScript("OnMouseUp", function()
						drag = nil
						dragger:Hide()
					end)
					kit.Tooltip(screen, L["Drag a bar to set its height."])
					P.DragBar = function(which, share) -- (the tests')
						if which == "bottom" and not Linked() then DB().letterboxSizeBottom = share else SetTop(share) end
						P.Touched()
						kit.Refresh()
					end
				end,
				rounds = function() return screen end,
				draw = function(picture, t)
					local width, height = UIParent:GetWidth(), UIParent:GetHeight()
					local w, h = HEIGHT * width / math.max(height, 1), HEIGHT
					if w > W then w, h = W, W * height / math.max(width, 1) end
					screen:SetSize(w, h)
					if picture.shape ~= w / h then -- (cut to the screen's shape)
						picture.shape = w / h
						ns.PreviewScene(picture.scene, "lava", w / h, 0.5, 0.71)
					end
					local k = P.On() and 1 or 0
					if t and k == 1 then
						local out = OutTime()
						k = t < out and 1 - t / out or t < out + HOLD and 0 or Clamp((t - out - HOLD) / InTime())
					end
					bars:SetShown(k > 0)
					if k > 0 then
						ns.DrawLetterbox(bars, ns.LetterboxLook(), w, h, k * k * (3 - 2 * k), h / math.max(height, 1))
					end
				end })

			local card = P.Card()
			card:Line(L["Shape"], { picks = { key = "letterboxSizeBy", label = L["Shape"],
				choices = { { "height", L["Your own"], L["Each bar a share of the screen's height."] },
					{ 2.39, "2.39:1", L["Shapes the space between the bars like a movie screen, on any monitor."] },
					{ 2, "2:1", L["Shapes the space between the bars like a movie screen, on any monitor."] },
					{ 1.85, "1.85:1", L["Shapes the space between the bars like a movie screen, on any monitor."] } },
				get = function() return ByHeight() and "height" or DB().letterboxAspect end,
				set = function(value)
					local db = DB()
					if value == "height" then db.letterboxSizeBy = "height" return end
					db.letterboxSizeBy, db.letterboxAspect = "aspect", value
				end } })
			local content = card.frame:GetParent()
			for _, key in ipairs({ "letterbox", "letterboxAspect", "letterboxColor", "letterboxEdge" }) do
				kit.RecordKey(content, key)
			end
			local size = card:Line(L["Height"], { opens = true, when = ByHeight,
				slider = { key = "letterboxSize", min = 0, max = 25, step = 1, scale = 100, label = L["Top bar"],
					get = function() return DB().letterboxSize end, set = SetTop,
					tip = L["How tall the bars are, as a share of the screen's height."],
					changed = function()
						if P.controls.letterboxSizeBottom then P.controls.letterboxSizeBottom:Refresh() end
					end } })
			size.sub:Line(L["Same top and bottom"], { switch = { key = "letterboxLinked", get = Linked,
				tip = L["Both bars the same height, the top bar's."],
				set = function(on)
					-- (Apart: the bottom keeps the height it showed. Together again: the top's.)
					local db = DB()
					db.letterboxSizeBottom, db.letterboxLinked = db.letterboxSize, on
				end } })
			size.sub:Line(L["Bottom bar"], { when = function() return not Linked() end,
				slider = { key = "letterboxSizeBottom", min = 0, max = 25, step = 1, scale = 100, get = BottomNow,
					set = function(value)
						DB().letterboxSizeBottom = value
						if Linked() then DB().letterboxSize = value end
					end,
					tip = L["How tall the bottom bar is, as a share of the screen's height."] } })
			local look = card:Line(L["Look"], { opens = true })
			look.sub:Line(L["Color"], { colors = { { keys = { "letterboxR", "letterboxG", "letterboxB" },
				tip = L["Pick the bars' color."],
				get = function()
					local db = DB()
					if db.letterboxColor ~= "custom" then return 0, 0, 0 end
					return db.letterboxR, db.letterboxG, db.letterboxB
				end,
				after = function() DB().letterboxColor = "custom" end } } })
			look.sub:Line(L["Opacity"], { slider = { key = "letterboxAlpha", min = 10, max = 100, step = 5, scale = 100,
				tip = L["How see-through the bars are."] } })
			look.sub:Line(L["Soft edge"], { slider = { key = "letterboxFeather", min = 0, max = 80, step = 5,
				fmt = function(value) return value == 0 and L["Off"] or ("%d"):format(value) end,
				get = function() return DB().letterboxEdge == "soft" and DB().letterboxFeather or 0 end,
				set = function(value)
					local db = DB()
					db.letterboxEdge = value > 0 and "soft" or "hard"
					if value > 0 then db.letterboxFeather = value end
				end,
				tip = L["How far past the bars' edge they fade into the scene."] } })
			look.sub:Line(L["Line"], { picks = { key = "letterboxLine", tip = L["A line along the bars' inner edge."],
				choices = { { "none", L["None"] }, { "gold", L["Gold"] }, { "custom", L["Custom"] } } } })
			look.sub:Line(L["Line color"], { when = function() return DB().letterboxLine == "custom" end,
				colors = { { keys = { "letterboxLineR", "letterboxLineG", "letterboxLineB" }, tip = L["Pick the line's color."] } } })
			card:Line(L["New places"], {
				switch = { key = "letterboxOnDiscover", tip = L["Brings the bars in for a few seconds when you find a new place."] },
				slider = { key = "letterboxDiscoverTime", min = 2, max = 10, step = 1, fmt = L["%d sec"],
					tip = L["How long the bars stay when you find a new place."] } })

			local more = P.More()
			more:ShowIn({ ns.EffectShowRow("letterbox", L["Letterbox"], L[EVERYWHERE], Refreshed, L["Show in"]) }, L["Letterbox"])
			more:Line(L["Come in"], { picks = { key = "letterboxMotion", choices = {
				{ "slide", L["Slide"], L["The bars grow in from the screen's edges."] },
				{ "fade", L["Fade"], L["The bars fade in at their full height."] } } } })
			more:Line(L["How long"], { slider = { key = "letterboxTime", min = 0, max = 30, step = 1, scale = 10,
				fmt = function(value) return value == 0 and L["With the UI"] or L["%.1f sec"]:format(value / 10) end,
				tip = L["How long the bars take to come in or go. Set to 0 to match the UI's fade."] } })
			more:Line(L["Draw the world between the bars"], { switch = { key = "letterboxWorld",
				tip = L["Shows the whole view between the bars instead of hiding its top and bottom (it changes only out of fights)."] } })
		end })
end

-- Weather ----------------------------------------------------------------------------
-- One row per weather (2026-12-26, the user: "how come there isnt just a rain, snow, and sandstom control? this page is
-- confusing"): its switch, and opened, its parts (Core.lua's WEATHER_PARTS), each a switch and a strength. The picture is
-- the opened one's. Tools/weather-rows-mock.src.html.
local WEATHER_ROWS = { "weather", "frost", "rainlens", "lightning", "density" }
local ROW_LISTS = { "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow", "worldShow",
	"cityShow", "groupShow", "instanceShow" }
-- An effect's Show in, off this page since then: each shows in its own weather. A player's own from before is kept, and
-- told (Custom Show in, under More) till they turn it off. fn(list, key, what it is now, what it starts as).
local function EachRowSetting(fx, fn)
	local db, key = DB(), "effect:" .. fx
	fn(db, fx .. "Always", db[fx .. "Always"] and true or false, ns.DEFAULTS[fx .. "Always"] and true or false)
	for _, name in ipairs(ROW_LISTS) do
		local list = db[name]
		if type(list) == "table" then fn(list, key, list[key] and true or nil, ns.LIST_DEFAULTS[name][key] and true or nil) end
	end
	local rules = db.frameRules
	if type(rules) == "table" then fn(rules, key, rules[key] or "", ns.RULE_DEFAULTS[key] or "") end
end
local function RowCustom(fx)
	local custom = false
	EachRowSetting(fx, function(_, _, now, start) if now ~= start then custom = true end end)
	return custom
end
local function RowToStart(fx, kept)
	EachRowSetting(fx, function(list, key, now, start)
		if now == start then return end
		if kept then kept[#kept + 1] = { list, key, list[key] } end
		list[key] = start
	end)
end

function ns.CreateWeatherPage(kit)
	local sky = "Rain" -- (the picture's weather: the opened row's)
	MakePage(kit, { id = "Weather", title = L["Weather"], key = "weatherPage",
		tip = L["Rain, snow and sandstorms on the screen in CineMode, never under a roof."],
		changed = Refreshed,
		body = function(P, spec, content)
			local function Percent(value) return ("%d%%"):format(value) end
			local PLAY, IN, FLASH = 8, 2, 2.6 -- (the demo's seconds, those its effects come in over, and between its flashes)
			local STREAK_W, TILE = 90, 190
			local PLACES = { Rain = "storm", Snow = "winter", Sandstorm = "desert" }
			-- The weather itself, as the game has it: drawn whatever is on, so each button shows its weather and the effects
			-- show on top of it. (2026-12-26, the user: the demos "only seem to work if the feature is on".)
			local BITS, USUAL, SLANT = 60, 28, -1.15 -- (Heavier rain's levels add the rest)
			local HAS_VIEW = C_Weather and C_Weather.GetCurrentWeather and GetCVar("horizonStart") ~= nil
			local flakes, streaks, bitsOf, fogTex = {}, {}, nil, nil -- (snow; rain and sand, drawn as lines)
			local frostTex, dropsTex, streaksTex, flashTex
			local function DrawBits(t, count)
				local fresh, snow, sand = bitsOf ~= sky, sky == "Snow", sky == "Sandstorm"
				bitsOf = sky
				for i = 1, BITS do
					local flake, streak = flakes[i], streaks[i]
					local a, b = math.sin(i * 12.99) * 437.58 % 1, math.sin(i * 78.23) * 437.58 % 1 -- (each its own place and pace)
					if fresh then
						flake:SetSize(2 + 2.5 * b, 2 + 2.5 * b)
						flake:SetAlpha(0.5 + 0.4 * b)
						streak:SetThickness(sand and 1.5 or 1)
						if sand then streak:SetVertexColor(1, 0.84, 0.58) else streak:SetVertexColor(0.75, 0.85, 1) end
						streak:SetAlpha(0.2 + 0.25 * b)
					end
					flake:SetShown(snow and i <= count)
					streak:SetShown(not snow and i <= count)
					if i > count then -- (out)
					elseif snow then
						flake:SetPoint("CENTER", flake:GetParent(), "TOPLEFT", a * W + 10 * math.sin(t * 1.3 + i),
							-((b + t * (0.12 + 0.1 * a)) % 1) * 200)
					elseif sand then
						local x, y = (a + t * (0.7 + 0.6 * b)) % 1 * (W + 100) - 90, -b * 190 + 4 * math.sin(t * 2 + i)
						streak:SetStartPoint("TOPLEFT", streak:GetParent(), x, y)
						streak:SetEndPoint("TOPLEFT", streak:GetParent(), x + 24 + 60 * b, y - 2)
					else -- (slanted as the picture's own rain is)
						local down, long = (b + t * (1.6 + 0.8 * a)) % 1 * 230, 12 + 14 * b
						local x = a * (W + 260) + SLANT * down
						streak:SetStartPoint("TOPLEFT", streak:GetParent(), x - SLANT * long, long - down)
						streak:SetEndPoint("TOPLEFT", streak:GetParent(), x, -down)
					end
				end
			end
			local picture = P.Picture({ height = 190, scene = PLACES.Rain, key = "weather_picture", name = L["Weather"],
				tip = L["Plays this weather with every effect, even those you have off."], seconds = function() return PLAY end,
				made = function(picture)
					for i = 1, BITS do
						flakes[i] = picture.fx:CreateTexture(nil, "ARTWORK", nil, 1)
						flakes[i]:SetTexture(ns.HELP_DISC)
						streaks[i] = picture.fx:CreateLine(nil, "ARTWORK", nil, 1)
						streaks[i]:SetColorTexture(1, 1, 1, 1)
					end
					fogTex = Layer(picture, 0)
					fogTex:SetColorTexture(1, 1, 1, 1)
					frostTex, dropsTex = Layer(picture, 2), Layer(picture, 3)
					streaksTex, flashTex = Layer(picture, 4, true), Layer(picture, 5, true)
					frostTex:SetTexture(ns.TEXTURES .. "Frost")
					dropsTex:SetTexture(ns.TEXTURES .. "RainDrops", "REPEAT", "REPEAT")
					dropsTex:SetTexCoord(0, W / TILE, 0, 1)
					streaksTex:SetTexture(ns.TEXTURES .. "RainStreaks", "REPEAT", "REPEAT")
					streaksTex:SetTexCoord(0, W / STREAK_W, 0, 1)
					flashTex:SetColorTexture(0.85, 0.9, 1, 1)
				end,
				-- (Still: your own effects, as they are. Played: all of them, one that's off at a usual strength.)
				draw = function(picture, t)
					local on = P.On()
					local k = t and Clamp(t / IN) or 1
					local function Power(part, usual)
						local yours = on and ns.WeatherPart(sky, part) or 0
						return yours > 0 and yours or t and usual or 0
					end
					local color, strength = ns.WeatherColor(ns.WeatherTypeOf(sky)), Power("color", 0.6) * k
					picture.scene:SetVertexColor(1 - (1 - color[1]) * strength, 1 - (1 - color[2]) * strength, 1 - (1 - color[3]) * strength)
					if picture.place ~= sky then -- (each weather its own place)
						picture.place = sky
						ns.PreviewScene(picture.scene, PLACES[sky] or PLACES.Rain, W / 190)
					end
					local function Show(texture, alpha)
						texture:SetShown(alpha > 0)
						texture:SetAlpha(alpha)
					end
					local rain, sand = sky == "Rain", sky == "Sandstorm"
					local level = sand and 0 or Power("density", 3)
					DrawBits(t or 0, math.floor(USUAL + (BITS - USUAL) * math.min(level, 3) / 3 * k))
					-- (A sandstorm's dust, and Shorter view's haze.)
					local near = HAS_VIEW and Power("view", 0.5) * k or 0
					if sand then fogTex:SetVertexColor(0.78, 0.6, 0.38) else fogTex:SetVertexColor(0.55, 0.6, 0.68) end
					Show(fogTex, (sand and 0.18 or 0) + 0.4 * near)
					Show(frostTex, sky == "Snow" and Power("frost", 0.7) * k or 0)
					local wet = rain and Power("lens", 0.5) * k or 0
					Show(dropsTex, wet)
					Show(streaksTex, wet * 0.45)
					local v = t and -t * 0.06 % 1 or 0
					streaksTex:SetTexCoord(0, W / STREAK_W, v, v + 1)
					local since = t and (t + 1.2) % FLASH or 1
					Show(flashTex, rain and since < 0.5 and Power("lightning", 0.5) * 0.7 * (1 - since / 0.5) or 0)
				end })
			-- (The weather it starts on: the last one opened, shared with the weather the other previews show.)
			sky = DB() and DB().weatherPreviewKind or "Rain"
			if not PLACES[sky] then sky = "Rain" end
			P.Sky = function() return sky end -- (the tests')
			local function Still()
				if ns.ShowMeRunning("weather_picture") then ns.StopShowMe() end
				picture.Stop()
			end
			local playing = false -- (a weather just turned on: its demo stays)
			local function Play(name)
				Still()
				sky, DB().weatherPreviewKind = name, name
				picture.Play()
			end
			-- (A part changed while it plays: back to yours, so the change shows.)
			local Changed = spec.changed
			spec.changed = function()
				if playing then playing = false else Still() end
				Changed()
			end
			spec.opened = function(row) if row.weather then Play(row.weather) end end

			local card = P.Card()
			local LEVELS = { L["Light"], L["Medium"], L["Heavy"] }
			-- Each weather's parts: what it's called, its row (its Show in's, if it has one), where its slider starts, and
			-- whether a weather turned on with nothing of its own picked starts with it (main).
			local COLOR_TIP = L["Tints the scene, more strongly the heavier it gets."]
			local VIEW_TIP = L["Brings the view distance in, more the heavier it gets."]
			-- (Full strength in light weather too, for a player from before: weatherFrostFlat, weatherRainLensFlat.)
			local LENS_TIP = DB().weatherRainLensFlat and L["Drops and trails run down the screen."]
				or L["Drops and trails run down the screen, more the heavier it gets."]
			local FROST_TIP = DB().weatherFrostFlat and L["Frost creeps in on the screen's edges."]
				or L["Frost creeps in on the screen's edges, more the heavier it gets."]
			local HEAVY_TIP = L["Makes the game's own rain or snow thicker, and puts yours back after."]
			local LINES = {
				Rain = { { "color", L["Color"], COLOR_TIP, main = true },
					{ "lens", L["Rain on the lens"], LENS_TIP, fx = "rainlens", main = true },
					{ "lightning", L["Lightning"], L["Now and then a flash lights up heavy rain, with thunder."], fx = "lightning", main = true },
					{ "density", L["Heavier rain"], HEAVY_TIP, fx = "density" }, { "view", L["Shorter view"], VIEW_TIP } },
				Snow = { { "color", L["Color"], COLOR_TIP, main = true },
					{ "frost", L["Frost"], FROST_TIP, fx = "frost", main = true },
					{ "density", L["Heavier snow"], HEAVY_TIP, fx = "density" }, { "view", L["Shorter view"], VIEW_TIP } },
				-- (Heavier: only for a player whose old Heavier weather was on, so it can be turned off.)
				Sandstorm = { { "color", L["Color"], COLOR_TIP, main = true },
					{ "density", L["Heavier sandstorm"], HEAVY_TIP, fx = "density", kept = true }, { "view", L["Shorter view"], VIEW_TIP } },
			}
			P.weatherRows = {} -- (the tests')
			local function Weather(name, label)
				local parts, lines = ns.WEATHER_PARTS[name], {}
				local function TurnOn(line)
					local db, part = DB(), parts[line[1]]
					db[part.switch] = true
					if (tonumber(db[part.strength]) or 0) <= 0 then db[part.strength] = line[1] == "density" and 2 or 0.5 end
					local fx = line.fx or line[1] == "color" and "weather"
					if fx and not ns.RowOnAnywhere("effect:" .. fx, DB()[fx .. "Always"]) then RowToStart(fx) end
				end
				local function Has(line)
					local part = parts[line[1]]
					return DB()[part.switch] and (tonumber(DB()[part.strength]) or 0) > 0 or false
				end
				local function AnyOn()
					for _, line in ipairs(lines) do if Has(line) then return true end end
					return false
				end
				local row
				row = card:Line(label, { opens = true, wide = true,
					value = function()
						if card.open == row then return "" end
						local on = {}
						for _, line in ipairs(lines) do if Has(line) then on[#on + 1] = line[2] end end
						if #on > 2 then return ("%s, %s +%d"):format(on[1], on[2], #on - 2) end
						return table.concat(on, ", ")
					end,
					switch = { key = parts.on, tip = L["Shows this weather's effects while it's falling or blowing. Turned on, it opens."],
						set = function(on)
							DB()[parts.on] = on
							if not on then return end
							if not AnyOn() then for _, line in ipairs(lines) do if line.main then TurnOn(line) end end end
							card.open, playing = row, true
							Play(name)
						end } })
				row.weather = name
				P.weatherRows[name] = row
				for _, line in ipairs(LINES[name]) do
					local id, part = line[1], parts[line[1]]
					if id ~= "view" or HAS_VIEW then
						lines[#lines + 1] = line
						local o = { switch = { key = part.switch, tip = line[3], get = function() return Has(line) end,
							set = function(on)
								if on then return TurnOn(line) end
								DB()[part.switch] = false
								-- (Its last part off: the weather is. On and doing nothing read as broken.)
								if not AnyOn() then DB()[parts.on], card.open = false, nil end
							end } }
						if id == "density" then
							o.slider = { min = 1, max = 3, step = 1, fmt = function(value) return LEVELS[value] or "" end }
						else
							local step = line.fx and 1 or 5 -- (finer, as these three always were: nobody's own is rounded)
							o.slider = { min = step, max = 100, step = step, scale = 100, fmt = Percent }
						end
						o.slider.key, o.slider.tip = part.strength, line[3]
						o.slider.changed = function()
							if id == "color" then ns.PreviewEffect("weather", nil, ns.WeatherTypeOf(name))
							elseif id == "view" then ns.PreviewRainView(3, name)
							elseif id ~= "density" then ns.WeatherFxPreview(line.fx, 3) end
						end
						if id == "color" then
							o.colors = { right = 90, { keys = { "weather" .. name .. "R", "weather" .. name .. "G", "weather" .. name .. "B" },
								tip = L["Pick this weather's tint. White is no change; darker colors darken the scene more."] } }
						end
						if line.kept then
							local here = false -- (stays for the session once there: turned off by mistake, it can come back)
							o.when = function()
								here = here or Has(line)
								return here
							end
						end
						row.sub:Line(line[2], o)
					end
				end
			end
			for _, each in ipairs(ns.PreviewWeatherTypes()) do Weather(each[4], each[2]) end

			local more = P.More()
			more:Line(L["Hide in fights"], { switch = { key = "weatherHideInFights", tip = L["The weather's effects step aside in a fight, and come back after it."] } })
			more:Line(L["Fade in"], { slider = { key = "weatherBlendTime", min = 1, max = 20, step = 1, fmt = L["%d sec"],
				tip = L["How long the effects take to come in as the weather starts, or to go as it clears or you step inside."],
				changed = function() DB().weatherOldFades = false end } })
			-- (A Show in of their own, from before: said, and let go of here.)
			local kept
			local function Custom()
				for _, fx in ipairs(WEATHER_ROWS) do if RowCustom(fx) then return true end end
				return false
			end
			more:Line(L["Custom Show in"], { when = function() return kept ~= nil or Custom() end,
				switch = { tip = L["Some of these effects show where you once set them to. Turn this off to show each in its own weather."],
					get = Custom,
					set = function(on)
						if on then
							for _, was in ipairs(kept or {}) do was[1][was[2]] = was[3] end
							kept = nil
							return
						end
						kept = {}
						for _, fx in ipairs(WEATHER_ROWS) do RowToStart(fx, kept) end
					end } })
			-- (Reset page puts these back too.)
			for _, fx in ipairs(WEATHER_ROWS) do P.RowKeys("effect:" .. fx, fx .. "Always") end
			for _, key in ipairs({ "weatherOldFades", "weatherFrostFlat", "weatherRainLensFlat", "weatherLightningFlat" }) do
				kit.RecordKey(content, key)
			end
		end })
end

-- Screen Effects ---------------------------------------------------------------------
function ns.CreateScreenEffectsPage(kit)
	local Make = MakePage(kit, { id = "Screen Effects", title = L["Screen Effects"], key = "screenEffectsPage",
		tip = L["A dark vignette, a warm glow and a soft haze on the screen in CineMode."],
		changed = Refreshed,
		body = function(P, _, content)
			local EACH = 1.5 -- (the eye's seconds on each effect)
			local vignette = ns.EffectSwitch("vignette", "vignette", "vignetteStrength", 0.5, L["Darkens the edges of the screen."])
			local glow = ns.EffectSwitch("inn", "innGlow", "innGlowAmount", 0.02,
				L["A warm firelight glow, brightest low on the screen."])
			local haze = ns.EffectSwitch("haze", "depthOfField", "dofScale", 0.5, L["A light haze around the edges of the screen."])
			local hazeTex, glowTex, edges
			P.Picture({ height = 190, scene = "chasm", key = "screeneffects_picture", name = L["Screen Effects"],
				tip = L["Shows each effect in the picture, one after another."], seconds = function() return EACH * 3 end,
				made = function(picture)
					hazeTex, glowTex = Layer(picture, 1), Layer(picture, 2, true)
					hazeTex:SetTexture(ns.TEXTURES .. "Focus")
					glowTex:SetColorTexture(1, 1, 1, 1)
					local over = CreateFrame("Frame", nil, picture.fx)
					over:SetAllPoints()
					edges = ns.CreateVignette(over)
				end,
				draw = function(picture, t)
					local db = DB()
					local only = t and math.floor(t / EACH)
					local function Shown(how, n) return P.On() and how.get() and (not only or only == n) end
					hazeTex:SetShown(Shown(haze, 2))
					hazeTex:SetAlpha(Clamp(db.dofScale or 0))
					local amount = db.innGlowAmount or 0
					glowTex:SetShown(Shown(glow, 1))
					-- (Tint.lua's INN_GLOW_BOTTOM and _TOP, in a white zone.)
					ns.TintSetGradient(glowTex, "VERTICAL", { amount, 0.62 * amount, 0.23 * amount, 1 },
						{ 0.46 * amount, 0.27 * amount, 0.09 * amount, 1 })
					ns.SetVignette(edges, 0.25, Shown(vignette, 0) and ns.VignetteAlpha(db.vignetteStrength) or 0,
						nil, nil, nil, picture.width, picture.height)
				end })
			local card = P.Card()
			-- (extra: a line of its own under it, over its Show in.)
			local function Effect(fx, label, how, key, min, step, Preview, extra)
				local row = card:Line(label, { opens = true, switch = how,
					slider = { key = key, min = min, max = 100, step = step, scale = 100, tip = how.tip, changed = Preview } })
				if extra then extra(row.sub) end
				local show = ns.EffectShowRow(fx, label, nil, Refreshed)
				P.RowKeys(show.key, show.alwaysKey)
				local body = ns.CardShowIn(P, kit, content, row, { key = show.key, label = label, apply = show.apply,
					always = { get = show.alwaysOn, set = show.setAlways }, words = { nocombat = true, camera = true },
					combat = { "combat", "nocombat", "camera", "enemy", "friendly" } }, 200)
				local line = body.answer.line
				line.RowId, line.settingKey = function() return show.key end, show.alwaysKey
				line.searchLabel = L["Show in"]
				P.controls["row:" .. show.key] = line
				return row.slider
			end
			-- (The sliders: for /cine debug atmosphere, moved as a drag does. Each shows over the world a moment too.)
			ns.effectSliders = {
				vignette = Effect("vignette", L["Vignette"], vignette, "vignetteStrength", 5, 5,
					function() ns.PreviewEffect("vignette") end, function(sub)
						sub:Line(L["Caves"], {
							switch = { key = "vignetteCavesOn", tip = L["Darkens the edges of the screen this much in caves."] },
							slider = { key = "vignetteCaves", min = 5, max = 100, step = 5, scale = 100,
								tip = L["Darkens the edges of the screen this much in caves."],
								changed = function() ns.PreviewEffect("vignette", nil, nil, true) end } })
					end),
				inn = Effect("inn", L["Glow"], glow, "innGlowAmount", 1, 1, function() ns.PreviewEffect("inn") end),
				haze = Effect("haze", L["Haze"], haze, "dofScale", 1, 1, function(value) ns.FocusPreview(value / 100) end),
			}
		end })
	ns.lazyControlSources[#ns.lazyControlSources + 1] = Make
end

-- Graphics Boost: the game's graphics settings past its menu's most (Graphics.lua). ------------
function ns.CreateGraphicsPage(kit)
	local function Changed() ns.ApplyGraphicsPlus() end
	MakePage(kit, { id = "Graphics+", title = L["Graphics Boost"], key = "graphicsPlus",
		tip = L["The game's graphics settings past its own menu's most, shared by every profile on this computer. Higher costs frame rate, lower saves it."],
		changed = Changed,
		body = function(P, _, content)
			-- (Each line's short name, under its group's; its whole name, for the search; its tooltip.)
			local WORDS = {
				graphicsPlusClutter = { L["Density"], L["Ground clutter density"], L["How thickly grass, flowers and stones grow " ..
					"on the ground."] .. "\n\n" .. L["It shows once the ground around you loads again: move a little or /reload."] },
				graphicsPlusClutterDistance = { L["Distance"], L["Ground clutter distance"], L["How far away grass and flowers still " ..
					"show."] },
				graphicsPlusClutterFade = { L["Fade"], L["Ground clutter fade"],
					L["How far away grass and flowers start thinning out."] },
				graphicsPlusView = { L["View distance"], nil, L["How far the land is drawn in full; very demanding on frame rate."] },
				graphicsPlusHorizon = { L["Horizon"], L["Horizon distance"], L["How far the flat horizon past the land reaches."] },
				graphicsPlusTerrain = { L["Terrain detail"], L["Terrain detail distance"], L["How far away the land keeps its full shape " ..
					"before it turns low detail."] },
				graphicsPlusBuildings = { L["Building detail"], L["Building detail distance"], L["How far away buildings keep their full " ..
					"detail."] },
				graphicsPlusObjects = { L["Object detail"], L["Object detail distance"],
					L["How far away trees, rocks and other objects keep their full detail."] },
				graphicsPlusObjectFade = { L["Object fade"], L["Object fade distance"],
					L["How far away small objects stay before they fade out."] },
				graphicsPlusCreatures = { L["Creature detail"], L["Creature detail distance"],
					L["How far away creatures and characters keep their full detail."] },
				graphicsPlusShadows = { L["Sharpness"], L["Shadow sharpness"],
					L["Higher gives sharper shadow edges, lower saves frame rate."] },
				graphicsPlusSky = { L["Sky detail"], nil, L["How detailed the clouds and sky are."] },
				graphicsPlusVolumeFog = { L["Volumetric fog"], nil, L["Fog with depth in place of the usual distance fog."] },
				graphicsPlusReflections = { L["Water reflections"], nil, L["How much of the world water reflects."] },
				graphicsPlusRipples = { L["Water ripples"], nil, L["How detailed the ripples on water are."] },
				graphicsPlusParticles = { L["Particle density"], nil, L["How many particles spells and effects show."] },
				graphicsPlusGlow = { L["Full-screen glow"], nil, L["A soft glow around bright light."] },
				graphicsPlusDeathGrey = { L["Gray screen on death"], nil, L["The world turns gray while you're dead."] },
				graphicsPlusViolence = { L["Blood and gore"], nil, L["How much blood shows in fights, from none to the most."] },
				graphicsPlusSharpen = { L["Always sharpen"], nil, L["Sharpens the picture even at full render scale."] },
				graphicsPlusHDR = { L["HDR output"], nil,
					L["Sends HDR to your monitor; Windows HDR must be on and Auto HDR off."] },
				graphicsPlusHDRPeak = { L["Peak brightness"], nil, L["Your monitor's peak brightness, in nits."] },
				graphicsPlusHDRFactor = { L["HDR strength"], nil, L["How strong HDR is; works with peak brightness only."] },
				graphicsPlusHDRPaper = { L["Reference brightness"], nil, L["How bright white looks in HDR, in nits."] },
				graphicsPlusPlateDistance = { L["Nameplate distance"], nil, L["How far away nameplates show, in yards."] },
				graphicsPlusZoomMax = { L["Max zoom distance"], nil, L["How far out you can zoom the camera."] },
			}
			local GROUPS = {
				{ L["Ground clutter"], { "Clutter", "ClutterDistance", "ClutterFade" } },
				{ L["Distance"], { "View", "Horizon", "Terrain", "Buildings", "Objects", "ObjectFade", "Creatures" } },
				{ L["Shadows"], { "Shadows" } },
				{ L["Sky and water"], { "Sky", "VolumeFog", "Reflections", "Ripples" } },
				{ L["Effects"], { "Particles", "Glow", "DeathGrey", "Violence", "Sharpen" }, more = true },
				{ L["HDR"], { "HDR", "HDRPeakMode", "HDRPaperMode", "HDRPeak", "HDRFactor", "HDRPaper" }, more = true },
				{ L["Camera and nameplates"], { "PlateDistance", "ZoomMax" }, more = true },
			}
			local settings = {}
			for _, setting in ipairs(ns.GRAPHICS_PLUS) do
				if ns.GraphicsPlusExists(setting.cvar) then settings[setting.key] = setting end
			end
			-- (The game says "true" for a few of its on/off ones, the HDR brightness modes: on, not unread.)
			local function Own(setting)
				local own = ns.GraphicsPlusOwn(setting)
				if own == "true" then return 1 elseif own == "false" then return 0 end
				return tonumber(own) or setting.menu
			end
			-- (Yours, or nil: unmoved, or unticked back when each had a tick.)
			local function Mine(setting)
				return DB()[setting.key .. "On"] ~= false and tonumber(DB()[setting.key]) or nil
			end
			local function Set(setting, value)
				DB()[setting.key], DB()[setting.key .. "On"] = value, true
			end
			local function Differs(setting)
				local mine = Mine(setting)
				return mine ~= nil and math.abs(mine - Own(setting)) > 0.001
			end
			-- (A setting that takes only some values slides over their places.)
			local function Place(setting, value)
				local best = 1
				for i, v in ipairs(setting.values) do
					if math.abs(v - value) < math.abs(setting.values[best] - value) then best = i end
				end
				return best
			end
			local function Tip(setting, tip)
				-- (The game's name for it, as typed after /console: found by the search too.)
				local names = setting.cvar
				for _, cvar in ipairs(setting.also or {}) do names = names .. ", " .. cvar end
				return tip .. "\n\n|cff9d9d9d" .. names .. "|r"
			end
			local function PutBack(setting)
				return function(row)
					local button = CreateFrame("Button", nil, row)
					button:SetSize(22, 26)
					button:SetPoint("RIGHT", row, "RIGHT", -8, 0)
					button:SetFrameLevel(row:GetFrameLevel() + 2)
					local words = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					words:SetPoint("CENTER")
					words:SetText("\195\151") -- (×)
					words.searchSkip = true
					button.searchSkip = true
					button.Wanted = function() return Differs(setting) end
					kit.Tooltip(button, L["Back to the game's own"])
					button:SetScript("OnClick", function()
						if not P.On() then return end
						DB()[setting.key] = nil
						P.Touched()
						kit.Refresh()
					end)
					return button
				end
			end
			local function Add(list, setting, when)
				local words = WORDS[setting.key]
				local tip, name = Tip(setting, words[3]), words[2] or words[1]
				kit.RecordKey(content, setting.key)
				kit.RecordKey(content, setting.key .. "On")
				if setting.onOff then
					return list:Line(words[1], { when = when, button = PutBack(setting),
						switch = { key = setting.key, label = name, tip = tip,
							get = function() return (Mine(setting) or Own(setting)) == 1 end,
							set = function(on)
								Set(setting, on and 1 or 0)
								-- (HDR with neither brightness on turns the picture dark: Peak.)
								local peak, paper = settings.graphicsPlusHDRPeakMode, settings.graphicsPlusHDRPaperMode
								if on and setting.key == "graphicsPlusHDR" and peak and paper
									and (Mine(peak) or Own(peak)) ~= 1 and (Mine(paper) or Own(paper)) ~= 1 then
									Set(peak, 1)
								end
							end } })
				end
				local values = setting.values
				local number = setting.decimals and ("%." .. setting.decimals .. "f") or "%d"
				local row = list:Line(words[1], { when = when, button = PutBack(setting),
					slider = { key = setting.key, label = name, tip = tip,
						min = values and 1 or setting.min, max = values and #values or setting.max,
						step = values and 1 or setting.step,
						get = function()
							local value = Mine(setting) or Own(setting)
							return values and Place(setting, value) or value
						end,
						set = function(value) Set(setting, values and values[value] or value) end,
						own = function() return values and Place(setting, Own(setting)) or Own(setting) end,
						-- (Gray at the game's own, gold above it, blue below: it saves frame rate.)
						fmt = function(position)
							local value = values and values[position] or position
							local text = number:format(value + (setting.decimals and 0 or 0.0001))
							if not Differs(setting) then return "|r|cff909095" .. text end
							return value < Own(setting) and "|r|cff4fb3ff" .. text or text
						end } })
				-- (Its color goes by the value just set: written before its label's made.)
				local slider = row.slider
				slider:HookScript("OnValueChanged", function(self) if not self.refreshing then self:Refresh() end end)
				return row
			end

			local card, more = P.Card(), nil
			for _, group in ipairs(GROUPS) do
				local mine = {}
				for _, key in ipairs(group[2]) do mine[#mine + 1] = settings["graphicsPlus" .. key] end
				if #mine > 0 then
					if group.more and not more then more = P.More() end
					local line = (group.more and more or card):Line(group[1], { opens = true, value = function()
						local count = 0
						for _, setting in ipairs(mine) do if Differs(setting) then count = count + 1 end end
						return count > 0 and L["%d changed"]:format(count) or "", true
					end })
					local peak, paper = settings.graphicsPlusHDRPeakMode, settings.graphicsPlusHDRPaperMode
					local function HDROn()
						local hdr = settings.graphicsPlusHDR
						return hdr and (Mine(hdr) or Own(hdr)) == 1
					end
					local function ByPaper() return paper and (Mine(paper) or Own(paper)) == 1 end
					for _, setting in ipairs(mine) do
						if setting == peak then
							kit.RecordKey(content, setting.key)
							kit.RecordKey(content, setting.key .. "On")
							if paper then
								kit.RecordKey(content, paper.key)
								kit.RecordKey(content, paper.key .. "On")
								line.sub:Line(L["Brightness by"], { when = HDROn, picks = { key = peak.key, label = L["Brightness by"],
									choices = {
										{ "peak", L["Peak"], Tip(peak, L["Sets HDR by your monitor's peak brightness."]) },
										{ "paper", L["Reference"], Tip(paper, L["Sets HDR by a reference brightness in " ..
											"place of peak brightness."]) } },
									get = function() return ByPaper() and "paper" or "peak" end,
									set = function(value)
										Set(peak, value == "peak" and 1 or 0)
										Set(paper, value == "paper" and 1 or 0)
									end } })
							end
						elseif setting ~= paper then
							local when
							if setting.key == "graphicsPlusHDRPaper" then
								when = function() return HDROn() and ByPaper() end
							elseif setting.key == "graphicsPlusHDRPeak" or setting.key == "graphicsPlusHDRFactor" then
								when = function() return HDROn() and not ByPaper() end
							end
							Add(line.sub, setting, when)
						end
					end
				end
			end
			-- (Reset page: those marked so go back to the game's default, before the rest are put back.)
			kit.OnReset(content, ns.GraphicsPlusResetDefaults)
		end })
end

-- Audio: music in CineMode. ----------------------------------------------------------------
function ns.CreateAudioPage(kit)
	MakePage(kit, { id = "Audio", title = L["Audio"], key = "musicInCinematic",
		tip = L["Plays music when a camera starts in CineMode and fades it out when the UI returns."],
		body = function(P)
			-- The picture: a song's wave, coming in and going out over the fade time.
			local SONG, PLAY, BARS = 24, 6, 92 -- (seconds of song in it, the eye's seconds, its bars)
			local wave = {}
			local HEIGHT = 120
			P.Picture({ height = HEIGHT, key = "audio_picture", name = L["Audio"],
				tip = L["Plays the fade in the picture."], seconds = function() return PLAY end,
				made = function(picture)
					local step = (W - 68) / BARS
					for i = 1, BARS do
						local bar = picture.fx:CreateTexture(nil, "ARTWORK")
						bar:SetColorTexture(1, 1, 1, 1)
						bar:SetPoint("CENTER", picture.fx, "LEFT", 24 + (i - 0.5) * step, 0)
						bar:SetWidth(3)
						wave[i] = bar
					end
				end,
				draw = function(_, t)
					local fade, on = math.max(0.1, DB().musicFadeTime or 1), P.On()
					local head = t and t / PLAY * SONG
					for i, bar in ipairs(wave) do
						local at = (i - 1) / BARS * SONG
						if not t then
							local loud = Clamp(math.min(at / fade, (SONG - at) / fade))
							bar:SetHeight(math.max(2, 68 * loud * math.abs(0.45 + 0.3 * math.sin(i * 0.9) + 0.25 * math.sin(i * 2.3 + 1))))
						end
						if not on then
							bar:SetColorTexture(0.23, 0.23, 0.24)
						elseif not head or at <= head then
							bar:SetColorTexture(0.79, 0.59, 0)
						else
							bar:SetColorTexture(0.35, 0.29, 0.11)
						end
					end
				end })

			local card = P.Card()
			card:Line(L["Fade time"], { slider = { key = "musicFadeTime", min = 0.5, max = 10, step = 0.5, fmt = L["%.1f sec"],
				label = L["Music fade time"], tip = L["How long music takes to fade in or out with CineMode."] } })
			-- Starts with: the cameras whose Music tick is on, the same tick as on the Scenes page. (Not recorded as this
			-- page's: Reset page here leaves them.) Only with Cameras loaded.
			if ns.CameraRowOrder and ns.SceneRowLabel then
				local function Takes(id)
					local trigger = ns.CameraRowTrigger(id)
					return trigger ~= nil and trigger.music and true or false
				end
				local function Started()
					local list = {}
					for _, id in ipairs(ns.CameraRowOrder()) do
						if Takes(id) and ns.CameraRowValue(id, "music") then list[#list + 1] = id end
					end
					return list
				end
				local function Pick(id, on)
					ns.SetCameraRowValue(id, "music", on)
					ns.CameraRowsChanged()
					P.Layout()
					kit.Refresh()
				end
				local line = card:Line(L["Starts with"], { opens = true, value = function()
					local count = #Started()
					return count == 0 and L["None"] or count == 1 and L["1 camera"] or L["%d cameras"]:format(count)
				end })
				local part = line.sub:Part(CreateFrame("Frame", nil, line.sub.host))
				part.rows = {}
				local ROW = 30
				local function Row(i)
					local row = part.rows[i]
					if row then return row end
					row = CreateFrame("Frame", nil, part)
					row:SetSize(W - 8, ROW)
					row:SetPoint("TOPLEFT", part, "TOPLEFT", 0, -(i - 1) * ROW)
					row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
					row.text:SetPoint("LEFT", 28, 0)
					row.text:SetWidth(W - 100)
					row.text:SetJustifyH("LEFT")
					row.text:SetWordWrap(false)
					row.text.searchSkip = true
					row.off = CreateFrame("Button", nil, row)
					row.off:SetSize(22, 26)
					row.off:SetPoint("RIGHT", row, "RIGHT", -8, 0)
					row.off.searchSkip = true
					local words = row.off:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					words:SetPoint("CENTER")
					words:SetText("\195\151") -- (×)
					words.searchSkip = true
					kit.Tooltip(row.off, L["Stops this camera starting music."])
					row.off:SetScript("OnClick", function() if P.On() then Pick(row.id, false) end end)
					part.rows[i] = row
					return row
				end
				local add = CreateFrame("Button", nil, part)
				add:SetSize(120, 26)
				local addWords = add:CreateFontString(nil, "OVERLAY", "GameFontNormal")
				addWords:SetPoint("LEFT")
				addWords:SetText("+ " .. L["Add"])
				addWords.searchSkip = true
				kit.Tooltip(add, L["Pick a camera that starts music. One started by its key always does."])
				add:SetScript("OnClick", function(self)
					if not P.On() then return end
					ns.ContextMenu(self, function(_, root)
						for _, id in ipairs(ns.CameraRowOrder()) do
							if Takes(id) and not ns.CameraRowValue(id, "music") then
								root:CreateButton(ns.SceneRowLabel(id), function() Pick(id, true) end)
							end
						end
					end)
				end)
				function part.fit()
					local list, open = Started(), 0
					for i, id in ipairs(list) do
						local row = Row(i)
						row.id = id
						row.text:SetText(ns.SceneRowLabel(id))
						-- (Gray while its camera is None: no camera, no music. AFK's and Death's play anyway, as on Scenes.)
						local trigger = ns.CameraRowTrigger(id)
						local plays = trigger.key == "Death" or trigger.key == "AFK" or ns.CameraRowValue(id, "camera") ~= trigger.off
						row.text:SetTextColor(plays and 1 or 0.5, plays and 1 or 0.5, plays and 1 or 0.52)
						row:Show()
					end
					for i = #list + 1, #part.rows do part.rows[i]:Hide() end
					for _, id in ipairs(ns.CameraRowOrder()) do if Takes(id) then open = open + 1 end end
					add:SetShown(open > #list)
					add:ClearAllPoints()
					add:SetPoint("TOPLEFT", part, "TOPLEFT", 28, -#list * ROW - 2)
					return #list * ROW + (open > #list and ROW or 0)
				end
				P.StartsWith = { List = Started, Pick = Pick } -- (the tests')
			end

			local more = P.More()
			more:ShowIn({ { key = "music", label = L["Music"], shownAs = L["Show in"], alwaysKey = "musicAlways",
				alwaysOn = function() return DB().musicAlways end,
				setAlways = function(value) DB().musicAlways = value end,
				alwaysTip = L["Music can play any time in CineMode, so the other columns don't matter."] } }, L["Audio"])
			more:Line(L["Wait to play again"], { slider = { key = "musicFatigue", min = 0, max = 30, step = 0.5,
				fmt = function(value)
					if value == 0 then return L["Off"] end
					local minutes, seconds = math.floor(value), math.floor((value % 1) * 60 + 0.5)
					if minutes == 0 then return L["%d sec"]:format(seconds) end
					if seconds == 0 then return L["%d min"]:format(minutes) end
					return L["%d min %d sec"]:format(minutes, seconds)
				end,
				tip = L["After a camera starts music, no camera starts it again for this long."] } })
			more:Line(L["Stop music leaving a camera mode"], { switch = { key = "musicPauseWhenMoving",
				tip = L["Fades music out once you leave the camera modes and move on."] } })
		end })
end

end) -- (ns.Module "atmosphere")
