-- Cinematic: WeakAuras. Its auras sit in one screen-sized frame (and two
-- small ones for auras attached to the mouse or the personal resource
-- display), so fading those fades them all. Auras anchored to another frame
-- are that frame's children and fade with it. It leaves those frames' alpha
-- alone, so they aren't hooked.
-- ForeverAuras (WoW Forever's port, folder ForeverAuras) makes the same frames
-- under the same names, so it gets the same rows under its own keys: a row is
-- there while its addon is, and the two are never in together. Before this
-- (2026-12-16) it had none, so its auras under WeakAurasFrame (the Screen
-- anchor, most imports) stayed up whatever the Find frames "@ForeverAuras"
-- row said: that row only holds the auras anchored to UIParent.
local _, ns = ...
local L = ns.L

-- One frame a row. (from: the row that held all three till 2026-11-12, whose
-- settings each starts with: ns.SplitAddonRows.)
for _, known in ipairs({
	{
		key = "weakauras", label = "WeakAuras auras", short = "WeakAuras",
		about = L["its auras"],
		note = L["Auras anchored to another frame fade with that frame."],
		names = { "WeakAurasFrame" },
	},
	{
		key = "weakaurasMouse", from = "weakauras",
		label = "WeakAuras on the mouse", short = "WeakAuras on mouse",
		about = L["its auras attached to the mouse"],
		names = { "WeakAurasAttachToMouseFrame" }, noRectHover = true,
	},
	{
		key = "weakaurasPRD", from = "weakauras",
		label = "WeakAuras on the personal resource display", short = "WeakAuras on PRD",
		about = L["its auras attached to the personal resource display"],
		names = { "WeakAurasAttachToPRD" },
	},
}) do
	known.addon, known.suite = "WeakAuras", "WeakAuras"
	table.insert(ns.ADDON_FRAMES, known)
end

-- ForeverAuras: the same three, its own keys (new rows, nothing of anyone's
-- saved settings moves).
for _, known in ipairs({
	{
		key = "foreverauras", label = "ForeverAuras auras", short = "ForeverAuras",
		about = L["its auras"],
		note = L["Auras anchored to another frame fade with that frame."],
		names = { "WeakAurasFrame" },
	},
	{
		key = "foreveraurasMouse",
		label = "ForeverAuras on the mouse", short = "ForeverAuras on mouse",
		about = L["its auras attached to the mouse"],
		names = { "WeakAurasAttachToMouseFrame" }, noRectHover = true,
	},
	{
		key = "foreveraurasPRD",
		label = "ForeverAuras on the personal resource display", short = "ForeverAuras on PRD",
		about = L["its auras attached to the personal resource display"],
		names = { "WeakAurasAttachToPRD" },
	},
}) do
	known.addon, known.suite = "ForeverAuras", "ForeverAuras"
	table.insert(ns.ADDON_FRAMES, known)
end
