-- Dev copy only (CinematicDev.toc; .pkgmeta leaves it out): /cine debug portal
-- shows the game's own portal and swirl models over the screen, one at a time,
-- to see which load on each client, how they sit in a model frame and what
-- they cost, before any is a Vitals Vision layer. Each: its file number (from
-- the game's file list) and what it is. Not every client has every one: the
-- low numbers are old enough for Classic. Notes: as each looked at distance -10, facing 0, on
-- retail (2026-11-02); "nothing" may be off screen or too big at that distance.
--
-- A kit test (Dev/TestKit.lua), two steps:
--   1 reel  hands off: each model in turn on its own, 4 seconds each, its
--           number, name and "loaded" or "not on this client" in the log and
--           over the model; a PASS with how many loaded here.
--   2 look  your turn: buttons move through the models (Next, Back) and place
--           the one shown (Nearer, Further, Up, Down, Turn, Tilt, Bigger,
--           Smaller, Fainter, Reset); its place in the log at each click;
--           Done ends it.
-- Words after the name (numbers are step numbers, so these have letters):
--   s<N>     seconds a model in the reel (s6: 6 seconds; 1 at the least)
--   file<N>  a file number of its own shown first in step 2 (file197007)
-- The model and its label hidden at the end. Into CinematicDB.portalTestLog.
local _, ns = ...

local MODELS = {
	{ 197007, "Dungeon portal (the old one)" },
	{ 197011, "Dungeon portal, red" }, -- (at -10: blue, like 197007)
	{ 197008, "Dungeon portal, green" }, -- (at -10: the screen tinted green)
	{ 240937, "Dungeon portal, purple (Wrath's)" }, -- (at -10: looks like 197007, blue; retail)
	{ 240933, "Dungeon portal, blue" }, -- (the same)
	{ 240935, "Dungeon portal, green (Wrath's)" }, -- (at -10: the whole screen green, too near)
	{ 240939, "Dungeon portal, red (Wrath's)" }, -- (looks like 197007)
	{ 165829, "Spell portal, purple" }, -- (at -10: a pink ring round you; at 1 its rim frames the screen)
	{ 165834, "Large spell portal, purple" }, -- (at -10: streaks off to the bottom left)
	{ 166523, "Mage portal" }, -- (at -10: like 165829, blue)
	{ 1713776, "Fel portal" }, -- (at -10: nothing on screen)
	{ 1624366, "Void portal (Argus)" }, -- (nothing)
	{ 5855151, "Dark swirl" }, -- (nothing)
	{ 5855152, "Dark swirl (2)" }, -- (nothing)
	{ 5855149, "Frost swirl" }, -- (nothing)
	{ 5855150, "Green swirl" }, -- (nothing)
	{ 7135867, "Void swirl" }, -- (a purple band across the top)
	{ 5873233, "Void swirly" }, -- (nothing)
	{ 6727368, "Portal (War Within)" }, -- (a blue portal with its frame, in the middle)
	{ 6839404, "Dark portal (War Within)" }, -- (nothing)
	{ 5870480, "Arcane portal" }, -- (a blue arc low down)
	{ 5906259, "Portal plane" }, -- (nothing)
}

local REEL_EVERY = 4 -- seconds a model, unless s<N> says

local model
local at = 0
-- Where it sits (the model frame's own units): how far from the camera, how
-- high, which way it faces and tilts, how big, how strong.
-- (Facing 90 and 270: the old dungeon portal is edge on, a beam down the middle (tested);
-- at 0 it faces the camera; at distance -10 its swirling rim frames the screen's edges, the
-- middle clear (tested, retail).)
local HOME = { distance = -10, up = 0, facing = 0, tilt = 0, scale = 1, alpha = 1 }
local place = {}
local function Home() for k, v in pairs(HOME) do place[k] = v end end
Home()
local shownFile

local function Apply()
	model:SetPosition(place.distance, 0, place.up)
	model:SetFacing(math.rad(place.facing))
	if model.SetPitch then pcall(model.SetPitch, model, math.rad(place.tilt)) end
	model:SetModelScale(place.scale)
	model:SetAlpha(place.alpha)
end

-- (Its number, name and file in the middle of the screen, over the model.)
local label
local function Label(text)
	if not label then
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:SetAllPoints(UIParent)
		holder:SetFrameStrata("DIALOG")
		holder:EnableMouse(false)
		label = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
		label:SetPoint("CENTER", 0, 120)
		label:SetShadowOffset(2, -2)
	end
	label:SetText(text)
	label:GetParent():SetShown(text ~= nil)
end

local function Model()
	if not model then
		model = CreateFrame("PlayerModel", nil, UIParent)
		model:SetAllPoints(UIParent)
		model:SetFrameStrata("BACKGROUND")
		model:EnableMouse(false)
	end
	return model
end

-- Shows a model; loaded(true/false) said a frame later (the file number
-- comes back once it has), to r's log and over the model.
local function Show(r, file, name, loaded)
	Model()
	model:ClearModel()
	model:SetModel(file)
	shownFile = file
	Apply()
	model:Show()
	C_Timer.After(0.2, function()
		if shownFile ~= file then return end
		local ok, got = pcall(model.GetModelFileID, model)
		local yes = ok and got == file
		Label(("%s\n%s\n|cffffd100%d|r%s"):format(at > 0 and (at .. " of " .. #MODELS) or "file", name or "?", file,
			yes and "" or "\n|cffff6060not on this client|r"))
		r:Log(("portal %s: %s (%d), %s"):format(at > 0 and (at .. " of " .. #MODELS) or "file", name or "?", file,
			yes and "loaded" or "not on this client"))
		ns.Log("portal", ("%d %s: loaded %s"):format(file, name or "?", tostring(ok and got)))
		if loaded then loaded(yes) end
	end)
end

local function Where(r)
	r:Log(("  distance %.1f, up %.1f, facing %d, tilt %d, scale %.2f, alpha %.2f"):format(place.distance,
		place.up, place.facing, place.tilt, place.scale, place.alpha))
end

local function Hide()
	if model then model:Hide() end
	if label then Label(nil) end
	shownFile = nil
end

-- A button that moves the one shown, then says where it is.
local function Mover(text, fn)
	return { label = text, fn = function(r)
		fn()
		if shownFile then Apply() end
		Where(r)
	end }
end

local function ShowAt(r, index)
	at = (index - 1) % #MODELS + 1
	Show(r, MODELS[at][1], MODELS[at][2])
end

ns.TestKit.Define({
	name = "portal",
	key = "portalTest",
	title = "Portal models",
	about = "the game's portal and swirl models over the screen: which load here, and how they sit (s6: seconds each)",
	files = { "Dev/PortalScout.lua" },
	finish = function() Hide() end,
	steps = {
		{ key = "reel", title = "each model in turn", handsOff = true, seconds = #MODELS * REEL_EVERY, run = function(r)
			local every = math.max(1, tonumber((r.arg or ""):match("%f[%w]s(%d+%.?%d*)")) or REEL_EVERY)
			Home()
			local loaded, said = 0, 0
			for i = 1, #MODELS do
				at = i
				r:Prompt(("Hands off: %d of %d, %s"):format(i, #MODELS, MODELS[i][2]), "The reel shows each model.",
					(#MODELS - i + 1) * every, nil, true)
				Show(r, MODELS[i][1], MODELS[i][2], function(yes)
					said = said + 1
					if yes then loaded = loaded + 1 end
				end)
				r:Sleep(every)
			end
			r:Verdict(said == #MODELS, ("%d of %d models loaded on this client (%d read)"):format(loaded, #MODELS, said))
		end },
		{ key = "look", title = "look through them yourself", run = function(r)
			local file = tonumber((r.arg or ""):match("file(%d+)"))
			Home()
			if file then
				at = 0
				Show(r, file, nil)
			else
				ShowAt(r, 1)
			end
			r:WaitFor("Look through the models: Next and Back move through them, the rest place the one shown. Done ends it.",
				{ buttons = {
					{ label = "Next", fn = function() ShowAt(r, at + 1) end },
					{ label = "Back", fn = function() ShowAt(r, at - 1) end },
					Mover("Nearer", function() place.distance = place.distance + 1 end),
					Mover("Further", function() place.distance = place.distance - 1 end),
					Mover("Up", function() place.up = place.up + 0.5 end),
					Mover("Down", function() place.up = place.up - 0.5 end),
					Mover("Turn", function() place.facing = (place.facing + 45) % 360 end),
					Mover("Tilt", function() place.tilt = (place.tilt + 45) % 360 end),
					Mover("Bigger", function() place.scale = place.scale * 1.25 end),
					Mover("Smaller", function() place.scale = place.scale / 1.25 end),
					Mover("Fainter", function() place.alpha = place.alpha > 0.3 and place.alpha - 0.25 or 1 end),
					Mover("Reset", Home),
					"Done",
				} })
			Where(r)
			r:Pass(("looked through, last shown %s"):format(at > 0 and ("%d (%s)"):format(MODELS[at][1], MODELS[at][2])
				or tostring(shownFile)))
		end },
	},
})
