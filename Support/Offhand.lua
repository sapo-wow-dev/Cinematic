-- Cinematic: Offhand, the dual-screen / multi-monitor addon. A player spans
-- the WoW window across two monitors (its Companion app or Windows tools):
-- Offhand keeps the game on one of them (its "Mainhand" screen) and sends the
-- map, bags and chat to the other. UIParent stays the whole spanned window and
-- the game's world is moved onto the Mainhand screen only.
--
-- What that changes for us: every full-screen effect (the letterbox bars, the
-- tint and its edges, the death screen, Focus, low health, teleport, breath
-- and mana) covers UIParent, so it drew across both monitors, the letterbox
-- over the second one's top and bottom (a player, 2026-12-16: "only add the
-- letterbox to the mainhand monitor"). Here we tell the covers where the game
-- is (ns.GameScreen, Effects.lua: the frame, its width and height) and they sit
-- and size on it. Offhand's own frame for that area, OffhandMainhandFrame, is
-- only read: never moved, hidden or faded.
--
-- It gives us the area through Offhand.API.RegisterGeometryCallback, which
-- runs when the area changes (the span made or ended, a display change), so
-- nothing is read each frame: a stored frame and two numbers.
--
-- The letterbox page's "Draw the world between the bars" would move WorldFrame
-- over the whole window, against Offhand placing it on the Mainhand screen: it
-- stands aside while spanned (Atmosphere/Letterbox.lua, PlaceWorld). No
-- setting for either: the bars on the other monitor were never wanted.
--
-- What else sits on the screen by itself (the flight line, subtitles, the time of
-- day, Range Vision's mark, Quest Talk...) goes by that area too (Effects.lua's
-- ns.ScreenFrame, ns.ScreenRect, ns.ScreenShift; 2026-12-25). At the window's
-- top it was over a game screen set lower: every 2 s Offhand puts a shown frame
-- of one point whose top is above that screen in its middle
-- (Core/SeamRedirect.lua), and one we place again flashed (B105). A spot you
-- dragged something to stays a spot of the whole window, so none moves.
--
-- Its other 30 frames are windows, menus and helpers, left alone (listed with
-- why in Tools/offline/addon-frames/Offhand.txt).
local _, ns = ...
local L = ns.L

table.insert(ns.ADDON_NOTES, {
	addon = "Offhand", label = "Offhand",
	works = L["Keeps effects on the game screen"],
	about = L["With your window spanned across two monitors, the letterbox bars, tint and screen effects stay on the screen the game is on, not the second one."],
})

ns.WhenAddonLoads("Offhand", function()
	local owner = {}
	-- (frame: the Mainhand screen's, only while spanned; width, height: its
	-- size, and left, bottom: its corner from the window's, UIParent's units.)
	local area = {}

	local function Number(value)
		return type(value) == "number" and value == value and value or nil
	end

	local function Take(rect)
		local frame, width, height
		if type(rect) == "table" and rect.isSpanned then
			width, height = Number(rect.width), Number(rect.height)
			local api = _G.Offhand and _G.Offhand.API
			frame = api and api.GetMainhandFrame and api.GetMainhandFrame()
		end
		if frame and width and height and width >= 1 and height >= 1 then
			area.frame, area.width, area.height = frame, width, height
			area.left, area.bottom = Number(rect.left) or 0, Number(rect.bottom) or 0
		else
			area.frame, area.width, area.height, area.left, area.bottom = nil, nil, nil, nil, nil
		end
	end

	-- (Where the game is: nothing with the span off.)
	function ns.GameScreen()
		return area.frame, area.width, area.height, area.left, area.bottom
	end

	local function Changed(rect)
		Take(rect)
		ns.letterboxDirty = true
		ns.RefitWorldCovers()
		if ns.RestDirty then ns.RestDirty("Offhand: the game's screen changed") end
	end

	local api = _G.Offhand and _G.Offhand.API
	if not (api and api.RegisterGeometryCallback and api.GetMainhandRect) then return end
	api.RegisterGeometryCallback(owner, Changed)
	-- (What it already is: its first layout may come before this.)
	local ok, rect = pcall(api.GetMainhandRect)
	if ok then Changed(rect) end
end)
