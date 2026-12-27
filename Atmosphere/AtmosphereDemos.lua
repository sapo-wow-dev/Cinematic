-- The Atmosphere list's demos (its rows' eyes, UI/OverviewPage.lua; mock: Tools/atmosphere-demos-mock.html): each effect
-- drawn over the world a few seconds, step by step, the steps named on the notice (UI/DemoEye.lua, ns.DemoSteps). Letterbox's
-- is ShowMe.lua's own ("bars"); Graphics Boost has none: it would have to change your real graphics settings.
-- Drawn on a layer of their own with the effects' own textures and colors, the real effects out meanwhile
-- (ns.effectsDemo, nothing in it): so they look the same whatever is on, and no setting is touched. Only Audio changes
-- something, the game's music (saved and put back as Cinematic's music is, a /reload in the middle too).
-- (The user 2026-12-26: "audio and screen effects are hard to see". Screen Effects was the vignette alone, at your strength.)
--
-- Cost: nothing till an eye is clicked. The layer's 14 textures are made at the first play, a sandstorm's 110 streaks at
-- its first, Audio's 93 at its own. While one plays: one update a frame, a few alphas and one gradient (the sandstorm's 4
-- seconds: its streaks moved too, no garbage); a string only as a step's words change.
local _, ns = ...
local L = ns.L

ns.Module("atmosphere", function() -- (only with Atmosphere loaded, Modules.lua)

local TEX = ns.TEXTURES
local ONE, NONE = { 1, 1, 1 }, { 0, 0, 0 }
local CLASSIC_BOOST = 1.4 -- (Tint.lua's)
local GLIDE = 0.7         -- seconds a color takes to become the next
local function Clamp(v) return math.max(0, math.min(1, v)) end
local function Ease(v)
	v = Clamp(v)
	return v * v * (3 - 2 * v)
end
local function Mix(a, b, k) return a + (b - a) * k end

-- The layer ---------------------------------------------------------------------------------------
local layer
local function Layer()
	if layer then return layer end
	layer = CreateFrame("Frame", "CinematicAtmosphereDemo", UIParent)
	ns.CoverWorld(layer)
	layer:SetFrameStrata("BACKGROUND")
	layer:SetFrameLevel(3)
	layer:EnableMouse(false)
	ns.AddOverlay(layer)
	local function Texture(name, draw, sub, blend)
		local texture = layer:CreateTexture(nil, draw, nil, sub)
		texture:SetAllPoints()
		if blend then texture:SetBlendMode(blend) end
		texture:Hide()
		layer[name] = texture
		return texture
	end
	Texture("tint", "BACKGROUND", 0, "MOD"):SetColorTexture(1, 1, 1, 1)
	Texture("light", "BACKGROUND", 1, "ADD"):SetColorTexture(1, 1, 1, 1)
	Texture("dust", "ARTWORK", 0):SetColorTexture(0.78, 0.6, 0.38, 1) -- (as on the Weather page's picture)
	Texture("haze", "ARTWORK", 1):SetTexture(TEX .. "Focus")
	Texture("frost", "ARTWORK", 2):SetTexture(TEX .. "Frost")
	Texture("drops", "ARTWORK", 3):SetTexture(TEX .. "RainDrops", "REPEAT", "REPEAT")
	Texture("streaks", "ARTWORK", 4, "ADD"):SetTexture(TEX .. "RainStreaks", "REPEAT", "REPEAT")
	Texture("flash", "OVERLAY", 0, "ADD"):SetColorTexture(0.85, 0.9, 1, 1)
	layer.edges = ns.CreateVignette(layer)
	return layer
end

local low, high = { 1, 1, 1, 1 }, { 1, 1, 1, 1 } -- (filled each draw, none made)
local function Wash(texture, top, bottom, add)
	local plain = add and 0 or 1
	local shown = false
	for c = 1, 3 do
		low[c], high[c] = bottom[c], top[c]
		if low[c] ~= plain or high[c] ~= plain then shown = true end
	end
	if shown then ns.TintSetGradient(texture, "VERTICAL", low, high) end
	texture:SetShown(shown)
end
local function Fade(texture, alpha)
	texture:SetAlpha(alpha or 0)
	texture:SetShown((alpha or 0) > 0)
end

-- What's drawn now: filled by a step's at, wiped before each.
local look = { top = { 1, 1, 1 }, bottom = { 1, 1, 1 }, lightTop = { 0, 0, 0 }, lightBottom = { 0, 0, 0 } }
ns.atmosphereDemoLook = look -- (the tests')
local function Wipe()
	for c = 1, 3 do
		look.top[c], look.bottom[c], look.lightTop[c], look.lightBottom[c] = 1, 1, 0, 0
	end
	look.vignette, look.glow, look.haze, look.frost, look.rain, look.flash, look.sand = 0, 0, 0, 0, 0, 0, 0
end
-- A sandstorm's dust and blowing sand: soft streaks, each its own place, length and pace (the Weather page's picture has
-- lines: over the whole screen they looked like scratches). (2026-12-26, the user: it "doesnt do anything": its color
-- alone, lost in any warm light.)
local GRAINS, DUST = 110, 0.25
local grains
local function DrawSand(t, amount)
	Fade(layer.dust, DUST * amount)
	if amount <= 0 then
		if grains and grains.shown then
			grains.shown = false
			for i = 1, GRAINS do grains[i]:Hide() end
		end
		return
	end
	if not grains then
		grains = {}
		for i = 1, GRAINS do
			local grain = layer:CreateTexture(nil, "ARTWORK", nil, 1)
			local a, b = math.sin(i * 12.99) * 437.58 % 1, math.sin(i * 78.23) * 437.58 % 1
			grain.a, grain.b, grain.down, grain.long = a, b, a * 61.7 % 1, 50 + 150 * b
			grain:SetTexture(TEX .. "CraftStreak") -- (its head to the right, the way it blows)
			grain:SetVertexColor(1, 0.84, 0.58)
			grain:SetSize(grain.long, 3 + 5 * b)
			grain:Hide()
			grains[i] = grain
		end
		ns.atmosphereDemoSand = grains -- (the tests')
	end
	local w, h = layer:GetSize()
	for i = 1, GRAINS do
		local grain = grains[i]
		local b, long = grain.b, grain.long
		grain:SetPoint("TOPLEFT", layer, "TOPLEFT", (grain.a + t * (0.7 + 0.6 * b)) % 1 * (w + long) - long,
			-grain.down * h + 10 * math.sin(t * 2 + i))
		grain:SetAlpha((0.35 + 0.4 * b) * amount)
		if not grains.shown then grain:Show() end
	end
	grains.shown = true
end
local DROPS, STREAK_W, STREAK_H, STREAK_SPEED = 420, 200, 420, 0.06 -- (WeatherFX.lua's)
local function Draw(t)
	local glow = look.glow
	if glow > 0 then -- (Tint.lua's INN_GLOW_TOP and _BOTTOM)
		look.lightTop[1], look.lightTop[2], look.lightTop[3] = 0.46 * glow, 0.27 * glow, 0.09 * glow
		look.lightBottom[1], look.lightBottom[2], look.lightBottom[3] = glow, 0.62 * glow, 0.23 * glow
	end
	Wash(layer.tint, look.top, look.bottom)
	Wash(layer.light, look.lightTop, look.lightBottom, true)
	ns.SetVignette(layer.edges, 0.25, ns.VignetteAlpha(look.vignette))
	Fade(layer.haze, look.haze)
	Fade(layer.frost, look.frost)
	Fade(layer.drops, look.rain)
	Fade(layer.streaks, look.rain * 0.45)
	if look.rain > 0 then
		local w, h = layer:GetSize()
		w, h = math.max(w, 1), math.max(h, 1)
		local v = -t * STREAK_SPEED % 1
		layer.drops:SetTexCoord(0, w / DROPS, 0, h / DROPS)
		layer.streaks:SetTexCoord(0, w / STREAK_W, v, v + h / STREAK_H)
	end
	Fade(layer.flash, look.flash)
	DrawSand(t, look.sand)
end

-- The player ---------------------------------------------------------------------------------------
-- A step: { name, sec, at = fn(k, step), k its seconds so far; says = fn(k, step): the words beside the steps }.
local player = CreateFrame("Frame")
local playing -- { key, steps, startAt, index, says, stop }
local function Total(steps)
	local sum = 0
	for _, step in ipairs(steps) do sum = sum + step.sec end
	return sum
end
local function Stop()
	local was = playing
	if not was then return end
	playing = nil
	ns.SetOnUpdate(player, nil)
	player:UnregisterEvent("PLAYER_REGEN_DISABLED")
	if layer then layer:Hide() end
	if was.stop then was.stop() end
end
-- The moment t (seconds in) drawn; false past the end.
local function Paint(t)
	local run, k = playing, t
	local index = 1
	while run.steps[index] and k >= run.steps[index].sec do
		k = k - run.steps[index].sec
		index = index + 1
	end
	local step = run.steps[index]
	if not step then return false end
	if run.layer then
		Wipe()
		step.at(k, step)
		Draw(t)
	else
		step.at(k, step, t)
	end
	local says = step.says and step.says(k, step) or ""
	if index ~= run.index or says ~= run.says then
		run.index, run.says = index, says
		ns.DemoNoticeStep(index, says)
	end
	return true
end
-- (The tests': the demo playing held t seconds in, for a shot; its time cap, ShowMe.lua's, runs on.)
function ns.AtmosphereDemoAt(t) if playing then playing.hold = t end end
local function Update()
	if playing and not Paint(playing.hold or GetTime() - playing.startAt) then Stop() end
end
-- (A fight: it ends before the lock, the Settings window with it.)
player:SetScript("OnEvent", function() if playing then ns.StopShowMe() end end)

-- demo: { steps = fn() -> its steps, layer = drawn over the world, begin = fn(steps), stop, blocked, wide }
local function Add(key, demo)
	local function Steps()
		demo.made = demo.steps()
		return demo.made
	end
	ns.DemoSteps[key] = function() return demo.made or Steps(), demo.wide end
	ns.ShowMeAdd(key, { fade = true, effects = {}, blocked = demo.blocked,
		seconds = function() return Total(Steps()) + 0.5 end,
		start = function()
			local steps = demo.made or Steps()
			if demo.layer then
				Layer():Show()
				Wipe()
				Draw(0)
			end
			if demo.begin then demo.begin(steps) end
			playing = { key = key, steps = steps, startAt = GetTime(), layer = demo.layer, stop = demo.stop }
			player:RegisterEvent("PLAYER_REGEN_DISABLED")
			ns.SetOnUpdate(player, Update, Stop)
		end,
		running = function() return playing ~= nil and playing.key == key end,
		stop = Stop })
end

-- Colors: each glides from the one before it (the first from none) ------------------------------------
local function Boost(color) -- (Classic boost, as the tint has it)
	local boost = not ns.isRetail and ns.db.tintClassicBoost and CLASSIC_BOOST or 1
	local out = {}
	for c = 1, 3 do out[c] = math.max(0, 1 - (1 - color[c]) * boost) end
	return out
end
local function ColorAt(k, step)
	local e, from = Ease(k / GLIDE), step.from
	for c = 1, 3 do
		look.top[c] = Mix(from and from.top[c] or 1, step.top[c], e)
		look.bottom[c] = Mix(from and from.bottom[c] or 1, step.bottom[c], e)
		local light = Mix(from and from.light[c] or 0, step.light[c], e)
		look.lightTop[c], look.lightBottom[c] = light, light
	end
end
local function Colors(list)
	for i, step in ipairs(list) do
		step.at, step.from = ColorAt, list[i - 1]
		step.bottom, step.light = step.bottom or step.top, step.light or NONE
	end
	return list
end

local DAY = { { "Dawn", "6:30", 2.4 }, { "Day", "12:00", 1.6 }, { "Golden hour", "18:30", 2.4 }, { "Dusk", "20:00", 2.4 },
	{ "Night", "1:00", 2.4 } }
local function SaysClock(_, step) return step.clock end
Add("atmoTime", { layer = true, wide = 44, steps = function() -- (your own colors and strengths of each time)
	local phases, list = {}, {}
	for _, phase in ipairs(ns.GetTimePhases()) do phases[phase.name] = phase end
	for i, stop in ipairs(DAY) do
		local phase, color = phases[stop[1]], {}
		for c = 1, 3 do color[c] = math.max(0, 1 - (1 - phase.color[c]) * phase.strength) end
		list[i] = { name = L[stop[1]], clock = stop[2], sec = stop[3], top = Boost(color), says = SaysClock }
	end
	return Colors(list)
end })

local ZONES = { "snow", "desert", "swamp", "volcanic", "deeptwilight" }
Add("atmoZones", { layer = true, steps = function()
	local moods, list = {}, {}
	for _, mood in ipairs(ns.GetZoneMoods()) do moods[mood.key] = mood end
	for i, key in ipairs(ZONES) do list[i] = { name = moods[key].label, sec = 2, top = Boost(moods[key].color) } end
	return Colors(list)
end })

local TINTS = { "warm", "cool", "dusk", "sepia", "dreamy" }
Add("atmoColor", { layer = true, steps = function()
	local presets, list = {}, {}
	for _, preset in ipairs(ns.TINT_PRESETS) do presets[preset.key] = preset end
	for i, key in ipairs(TINTS) do
		local preset = presets[key]
		local step = { name = preset.label, sec = 2 }
		if preset.mode == "ADD" then
			step.top, step.light = ONE, preset.color
		else
			step.top, step.bottom = Boost(preset.top or preset.color), Boost(preset.bottom or preset.color)
		end
		list[i] = step
	end
	return Colors(list)
end })

-- Weather: strong, as in a downpour --------------------------------------------------------------------
local FLASH_AT = 2.4 -- seconds into the rain
local function WeatherTint(kind, from, e, amount)
	local color, was = ns.WeatherColor(ns.WeatherTypeOf(kind)), from and ns.WeatherColor(ns.WeatherTypeOf(from)) or ONE
	for c = 1, 3 do
		local value = Mix(1 - (1 - was[c]) * amount, 1 - (1 - color[c]) * amount, e)
		look.top[c], look.bottom[c] = value, value
	end
end
Add("atmoWeather", { layer = true, steps = function() return {
	{ name = L["Rain"], sec = 4.4, at = function(k)
		local e, since = Ease(k / 0.8), k - FLASH_AT
		WeatherTint("Rain", nil, e, 0.7)
		look.rain = 0.6 * e
		-- (WeatherFX.lua's strike: twice, then fading)
		if since >= 0 and since < 0.9 then
			look.flash = 0.45 * (since < 0.06 and 1 or since < 0.12 and 0.3 or since < 0.18 and 0.9 or 0.9 * (1 - (since - 0.18) / 0.72))
		end
	end },
	{ name = L["Snow"], sec = 3.4, at = function(k)
		local e = Ease(k / 0.9)
		WeatherTint("Snow", "Rain", e, 0.7)
		look.rain, look.frost = 0.6 * (1 - e), 0.7 * e
	end },
	{ name = L["Sandstorm"], sec = 4, at = function(k)
		local e = Ease(k / 0.8)
		WeatherTint("Sandstorm", "Snow", e, 0.7)
		look.frost, look.sand = 0.7 * (1 - e), e
	end },
} end })

-- Screen Effects: each off, strong, then as you have it -----------------------------------------------------
local function EffectAt(k, step)
	look[step.key] = k < 0.4 and 0 or k < 2 and Mix(0, step.strong, Ease((k - 0.4) / 0.6))
		or Mix(step.strong, step.yours, Ease((k - 2) / 0.6))
end
local function SaysEffect(k, step) return k < 0.4 and L["Off"] or k < 2.3 and L["Strong"] or step.words end
Add("screenEffects", { layer = true, wide = 96, steps = function()
	local db, list = ns.db, {}
	local page = db.screenEffectsPage ~= false and db.visualEffects ~= false
	for i, each in ipairs({ { "vignette", L["Vignette"], 0.7, db.vignette, db.vignetteStrength },
		{ "glow", L["Glow"], 0.3, db.innGlow, db.innGlowAmount }, { "haze", L["Haze"], 0.8, db.depthOfField, db.dofScale } }) do
		local yours = page and each[4] and Clamp(tonumber(each[5]) or 0) or 0
		list[i] = { key = each[1], name = each[2], sec = 3.6, strong = math.max(each[3], yours), yours = yours,
			at = EffectAt, says = SaysEffect,
			words = yours > 0 and L["Yours: %d%%"]:format(math.floor(yours * 100 + 0.5)) or L["Yours: off"] }
	end
	return list
end })

-- Audio: the game's music brought in and taken out as a camera does it, its volume drawn as a song's wave. Your own
-- music on already: down, then back up. ----------------------------------------------------------------------
local BARS, WAVE_W, WAVE_H, GAP = 92, 640, 84, 24
local HOLD, OUT, QUIET, AFTER = 6, 1, 0.5, 3 -- seconds: held; your own's way down, its silence, and held after
local wave, song -- song: { volume, on, fade, total, written, lit }
local function VolumeAt(t) -- (0 to 1: the share of your own volume)
	local s = song
	if s.on then return t < OUT and 1 - t / OUT or Clamp((t - OUT - QUIET) / s.fade) end
	return Clamp(math.min(t / s.fade, (s.total - t) / s.fade))
end
local function Wave()
	if wave then return wave end
	wave = CreateFrame("Frame", nil, nil) -- (as the notice: not UIParent's, which CineMode fades)
	wave:SetFrameStrata("FULLSCREEN_DIALOG")
	wave:SetSize(WAVE_W + GAP * 2, 112)
	wave:SetPoint("BOTTOM", ns.ScreenFrame(), "BOTTOM", 0, 64)
	ns.CardBox(wave, { 0.07, 0.07, 0.08, 0.92 }, { 1, 1, 1, 0.12 }, 14)
	wave.bars = {}
	for i = 1, BARS do
		local bar = wave:CreateTexture(nil, "ARTWORK")
		bar:SetPoint("CENTER", wave, "LEFT", GAP + (i - 0.5) * WAVE_W / BARS, 0)
		bar:SetWidth(4)
		wave.bars[i] = bar
	end
	wave.head = wave:CreateTexture(nil, "OVERLAY")
	wave.head:SetColorTexture(1, 1, 1, 1)
	wave.head:SetSize(2, 92)
	return wave
end
local function SongAt(_, _, t)
	local volume = song.volume * VolumeAt(t)
	-- (Written only as it moves: each write costs the game.)
	if math.abs(volume - song.written) >= 0.005 or (volume == 0 and song.written ~= 0) then
		song.written = volume
		SetCVar("Sound_MusicVolume", ("%.3f"):format(volume))
	end
	wave.head:SetPoint("CENTER", wave, "LEFT", GAP + t / song.total * WAVE_W, 0)
	while song.lit < BARS and song.lit / BARS * song.total <= t do
		song.lit = song.lit + 1
		wave.bars[song.lit]:SetColorTexture(0.79, 0.59, 0)
	end
end
local function SaysSong()
	if song.silent then return song.silent end
	return ("%d%%"):format(math.floor(song.written * 100 + 0.5))
end
Add("atmoAudio", { wide = 150,
	steps = function()
		local fade = math.max(0.5, tonumber(ns.db.musicFadeTime) or 3)
		local list
		if GetCVar("Sound_EnableMusic") == "1" then
			list = { { name = L["Fades out"], sec = OUT + QUIET }, { name = L["Fades in"], sec = fade }, { name = L["Plays"], sec = AFTER } }
		else
			list = { { name = L["Fades in"], sec = fade }, { name = L["Plays"], sec = HOLD }, { name = L["Fades out"], sec = fade } }
		end
		for _, step in ipairs(list) do step.at, step.says = SongAt, SaysSong end
		list.fade = fade
		return list
	end,
	begin = function(steps)
		local volume = tonumber(GetCVar("Sound_MusicVolume")) or 1
		song = { volume = volume, on = GetCVar("Sound_EnableMusic") == "1", fade = steps.fade, total = Total(steps), lit = 0,
			silent = GetCVar("Sound_EnableAllSound") == "0" and L["Your sound is off"]
				or volume < 0.005 and L["Your music is at 0"] or nil }
		ns.musicDemoing = true
		ns.SaveCVar("Sound_EnableMusic")
		ns.SaveCVar("Sound_MusicVolume")
		song.written = song.on and volume or 0
		if not song.on then
			SetCVar("Sound_MusicVolume", "0")
			SetCVar("Sound_EnableMusic", 1)
		end
		Wave():SetScale(UIParent:GetEffectiveScale())
		for i, bar in ipairs(wave.bars) do
			local loud = VolumeAt((i - 1) / BARS * song.total)
			bar:SetHeight(math.max(3, WAVE_H * loud * math.abs(0.45 + 0.3 * math.sin(i * 0.9) + 0.25 * math.sin(i * 2.3 + 1))))
			bar:SetColorTexture(0.35, 0.29, 0.11)
		end
		wave.head:SetPoint("CENTER", wave, "LEFT", GAP, 0)
		wave:Show()
	end,
	stop = function()
		ns.RestoreCVar("Sound_EnableMusic")
		ns.RestoreCVar("Sound_MusicVolume")
		ns.musicDemoing = nil
		if wave then wave:Hide() end
	end,
	-- (Cinematic holding the music, a camera's or a fight's: two fades at once would write over each other.)
	blocked = function()
		if ns.musicPace and not ns.musicPace.Still() then return L["CineMode has your music now: try again in a moment."] end
	end })
function ns.AtmosphereDemoWave() return wave, song end -- (the tests')

end) -- (ns.Module "atmosphere")
