-- Darker in caves (2026-12-28): the Vignette's own strength in a cave. (Its line: VisualsPages.lua's Screen Effects;
-- drawn by Tint.lua, which asks ns.caves.Update here as it runs.)
-- No game call tells a cave from a house: IsIndoors is true in both, and WoW Forever's maps have no kind for caves
-- (types 2, 3 and 6 only). So a cave is a place by a name on our list with a roof over you: the name alone is the hill
-- around it too. The list is area ids, their names asked from the game (C_Map.GetAreaInfo), so it works in any
-- language, as Core.lua's CITY_AREA_IDS. Open world only: a dungeon has its own Location choices.
-- Cost: only while the Vignette shows and Caves is on: one name read and one table look a pass (5 a second at most); at
-- a listed cave IsIndoors too, asked again every 0.5 s (a roof has no event: ns.RestAt). Else nothing.
local _, ns = ...
local caves = { level = 0, fading = false }
ns.caves = caves

local LOOK = 0.5 -- seconds between looks at the roof, at a listed cave
local FADE = 2   -- seconds into the cave's strength and back

-- Our own list, picked from the area names Forever gave /cine debug caves (2026-12-28): caves, mines, barrow dens and tunnels.
-- Places that are houses too are left out. (An id a client doesn't have is skipped; one name under two ids is here once.)
caves.IDS = {
	-- Eastern Kingdoms
	34, -- Echo Ridge Mine
	54, -- Jasperlode Mine
	57, -- Fargodeep Mine
	98, -- Rethban Caverns
	93, -- Vul'Gol Ogre Mound
	111, -- Jangolode Mine
	113, -- Gold Coast Quarry
	105, -- Mosh'Ogg Ogre Mound
	310, -- Crystalvein Mine
	134, -- Gol'Bolar Quarry
	135, -- Frostmane Hold
	136, -- The Grizzled Den
	800, -- Coldridge Pass
	149, -- Silver Stream Mine
	1021, -- Thelgen Rock
	347, -- Dustbelch Grotto
	198, -- The Weeping Cave
	2626, -- Terrorweb Tunnel
	155, -- Night Web's Hollow
	226, -- The Skittering Dark
	231, -- Beren's Peril
	213, -- Deep Elem Mine
	1837, -- Witherbark Caverns
	277, -- The Foothill Caverns
	283, -- Slaughter Hollow
	1683, -- Growless Cave
	288, -- Azurelode Mine
	351, -- Skulk Rock
	1443, -- The Slag Pit
	1777, -- Itharius's Cave
	1817, -- Stagalbog Cave
	2161, -- Roland's Doom
	-- Kalimdor
	257, -- Shadowthread Cave
	258, -- Fel Rock
	262, -- Ban'ethil Barrow Den
	360, -- The Venture Co. Mine
	818, -- Palemane Rock
	365, -- Burning Blade Coven
	371, -- Dustwind Cave
	817, -- Skull Rock
	381, -- Boulder Lode Mine
	2138, -- Dreadmist Den
	1276, -- The Talondeep Path
	2160, -- Windshear Mine
	468, -- The Talon Den
	3157, -- Boulderslide Cavern
	432, -- The Dor'Danil Barrow Den
	455, -- Blackwood Den
	1768, -- Irontree Cavern
	1769, -- Timbermaw Hold
	1770, -- Shadow Hold
	488, -- The Weathered Nook
	487, -- Roguefeather Den
	498, -- Bloodfen Burrow
	499, -- Darkmist Cavern
	509, -- The Den of Flame
	2158, -- Emberstrife's Den
	540, -- The Slithering Scar
	542, -- Fungal Rock
	981, -- The Gaping Chasm
	982, -- The Noxious Lair
	986, -- Zalashji's Den
	1941, -- Caverns of Time
	1101, -- The Writhing Deep
	1115, -- Rage Scar Hold
	2520, -- Woodpaw Den
	3117, -- Shalzaru's Lair
	3139, -- Moon Horror Den
	3140, -- Scalebeard's Cave
	2245, -- Mazthoril
	2254, -- Ban'Thallow Barrow Den
	2363, -- Stormrage Barrow Dens
	1957, -- Blackchar Cave
	2742, -- Hive'Ashi
	2743, -- Hive'Zora
	2744, -- Hive'Regal
	-- WoW Forever's own places
	15540, -- Demon Fall Barrow
	16672, -- Shriekling Den
	16673, -- Thendal Cave
	16720, -- Nightclaw Cavern
	16762, -- Emberstone Mine
	16871, -- The Barrow Deeps
	17179, -- Shimmering Cavern
	17183, -- Blackmaw Den
	17186, -- Lucent Grotto
	17310, -- Festering Grotto
}

local names
function caves.Names()
	if not names then
		names = {}
		for _, id in ipairs(caves.IDS) do
			local name = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(id)
			if name and name ~= "" then names[name] = true end
		end
	end
	return names
end

-- At a listed cave (its name, roof or not), and in it.
function caves.At()
	local name = GetSubZoneText()
	if not name or (issecretvalue and issecretvalue(name)) or not caves.Names()[name] then return false end
	return not IsInInstance()
end
function caves.In() return caves.At() and ns.Flag(IsIndoors()) and true or false end

-- How dark the vignette is now: your strength, the caves' as far as it has faded in.
function caves.Alpha(db, strength)
	local alpha = ns.VignetteAlpha(strength)
	if caves.level <= 0 then return alpha end
	return alpha + (ns.VignetteAlpha(db.vignetteCaves or 0) - alpha) * caves.level
end

-- One step. wanted: the vignette's to show; shown: it's on screen now (else the level just jumps). preview: Tint.lua's.
-- True when the level changed.
function caves.Update(db, elapsed, wanted, shown, preview)
	local was, want, at = caves.level, 0, false
	if preview.kind == "vignette" then
		want = preview.cave and 1 or 0
		shown = false -- (at once, as a slider's move shows)
	elseif db.vignetteCavesOn and (wanted or shown) then
		at = caves.At()
		want = at and ns.Flag(IsIndoors()) and 1 or 0
	end
	if ns.RestAt and (at or caves.asked) then
		ns.RestAt(at and GetTime() + LOOK or nil, "tint: a cave's roof")
		caves.asked = at
	end
	if was == want then
		caves.fading = false
		return false
	end
	if shown then
		local step = elapsed / FADE
		caves.level = want > was and math.min(want, was + step) or math.max(want, was - step)
	else
		caves.level = want
	end
	caves.fading = caves.level ~= want
	return true
end
