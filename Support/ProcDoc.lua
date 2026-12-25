-- Cinematic: ProcDoc, pulsing proc alerts for WoW Forever: a picture round the
-- middle of the screen when a class proc is up.
--
-- What draws on screen:
--   * its alert pieces and their "cap" pictures: frames of no name, made on
--     first use, hung from UIParent (anchored to its 1x1 ProcDocAlertFrame, which
--     holds nothing). Nothing global names them, so a scan finds them by the
--     fields they carry.
--   * in a fight, the game draws copies of the buff alerts itself inside
--     ProcDocAuraContainer (an aura container over the whole screen).
-- To a player both are the same alert, so they share one row on the Addons page
-- (the user's rule for DaylightUI's proc alerts, 2026-12-01: one thing, one row).
--
-- It never sets alpha on a piece or the container (only on its textures), has
-- no fade of its own and no mouseover rule, so the row simply fades them: no
-- own-alpha follow, no alpha hook. The other named frames are event holders,
-- windows or arrange mode: see Tools/offline/addon-frames/ProcDoc.txt.
-- Cost: with the row on, one pass over UIParent's children a scan round, two
-- field reads on each frame not yet found; nothing per frame or per event.
local _, ns = ...
local L = ns.L

local ROW = "procDocAlerts"

table.insert(ns.ADDON_FRAMES, {
	key = ROW, addon = "ProcDoc",
	label = "ProcDoc proc alerts", short = "ProcDoc alerts",
	about = L["its proc alerts around the middle of the screen"],
	names = { "ProcDocAuraContainer" }, noRectHover = true, -- (mid-screen: ns.HoverByRect)
})

-- An alert piece (CreatePiece) or a cap picture (Pips.CapLayout): the fields
-- they carry tell them from the game's own frames.
local function IsPiece(frame)
	if type(rawget(frame, "alert")) ~= "table" or type(rawget(frame, "bounds")) ~= "table" then return false end
	if type(rawget(frame, "timerFrame")) == "table" then return true end
	return type(rawget(frame, "flash")) == "table" and type(rawget(frame, "homeX")) == "number"
end

ns.WhenAddonLoads("ProcDoc", function()
	local group = "addon:" .. ROW
	ns.AddScanner(function()
		if not ns.IsAddonFramesOn(ROW) then return end
		for _, child in ipairs({ UIParent:GetChildren() }) do
			if not ns.IsFaded(child) and ns.Reachable(child) and not child:GetName() and IsPiece(child) then
				ns.AddFoundFrame(child, group, false, false)
			end
		end
	end)
end)
