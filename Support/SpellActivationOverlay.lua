-- Cinematic: SpellActivationOverlay, proc alerts for the Classic-style
-- clients (WoW Forever): the curved glows round the middle of the screen when
-- a proc is up, like the game's own spell alerts, and glowing action buttons.
--
-- Its glows all sit in one frame, SpellActivationOverlayContainerFrame, in
-- the middle of the screen (its glows, their timers and its aura container
-- are inside it), so that one frame gets a row of its own on the Addons page:
-- the game's spell alerts have no row of ours to follow. It sets the frame's
-- alpha itself to its Opacity option, so it's hooked: faded, it's ours times
-- its own. Its out-of-fight dimming is on a frame inside, left to it.
-- Its button glows sit on the action buttons and fade with the bars' rows.
--
-- Over your shoulder, the same frame slides with you as part of Shoulder
-- Cam's "Spell alerts" pick (Camera/ShoulderCam.lua, FOLLOW_GROUPS): it
-- stands in for the game's spell alerts, which it asks to turn off.
local _, ns = ...
local L = ns.L

table.insert(ns.ADDON_FRAMES, {
	key = "spellActivationOverlay", addon = "SpellActivationOverlay", suite = "SpellActivationOverlay",
	label = "SpellActivationOverlay alerts", short = "Proc alerts",
	about = L["its proc alerts around the middle of the screen"],
	note = L["Its glowing action buttons fade with your action bars."],
	names = { "SpellActivationOverlayContainerFrame" }, noRectHover = true, -- (mid-screen: ns.HoverByRect)
	hookAlpha = true,
})
