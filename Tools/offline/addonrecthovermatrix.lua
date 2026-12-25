-- Another addon's frame that lets the mouse through, hovered by its rect
-- (Frames.lua: ns.HoverByRect; the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-24-addon-rect-hover.md, B156):
--   python -I Tools/offline/run.py Tools/offline/addonrecthovermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/addonrecthovermatrix.lua forever --base <ref>
-- Dims: whose frame (added by hand, a supported addon's row, an addon's frame in one
-- of the game's rows, the game's own, a cursor ring's row, each group with a hover of its
-- own); how it's built (lets the mouse through, takes it, has a part that takes
-- it, that part hidden, over half the screen, an answer the game won't say);
-- where the mouse is (on it, off it); what the game says is under it (the world, another frame, the frame's own
-- part or itself).
-- What's right: the mouse on something of the frame's counts, always. Over the
-- world, on its rect: only an addon's frame that lets the mouse through, with no shown
-- part taking it, not nearly the screen's size, outside the groups left out.
-- Each cell asks the pass's answer, the main check and the probe: they must agree.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cx, cy, now, focus = 0, 0, 100, nil
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	GetCursorPosition = function() return cx, cy end
	InCombatLockdown = function() return false end
end)
rawset(_G, "GetMouseFoci", function() return { focus or WorldFrame } end)
UIParent.GetWidth, UIParent.GetHeight = function() return 1600 end, function() return 900 end
UIParent.GetEffectiveScale = function() return 1 end
issecretvalue = function(v) return v == "secret" end
local function Make(name, parent, rect, motion)
	local frame = CreateFrame("Frame", name, parent)
	frame.shownHere, frame.children = true, {}
	frame.GetName = function() return name end
	frame.GetRect = function() return rect[1], rect[2], rect[3], rect[4] end
	frame.GetEffectiveScale = function() return 1 end
	frame.IsVisible = function(self) return self.shownHere end
	frame.IsShown = frame.IsVisible
	frame.IsMouseEnabled = function() return motion end
	frame.IsMouseMotionEnabled = frame.IsMouseEnabled
	frame.IsForbidden = function() return false end
	frame.GetParent = function() return parent end
	frame.GetChildren = function(self) return unpack(self.children) end
	frame.GetNumChildren = function(self) return #self.children end
	frame.IsMouseOver = function() return cx >= rect[1] and cx <= rect[1] + rect[3] and cy >= rect[2] and cy <= rect[2] + rect[4] end
	return frame
end
local other = Make("CineRectOther", UIParent, { 0, 0, 1600, 900 }, true)
local GROUP = { hand = "extra:CineRectHand", row = "addon:dlFlightTimer", ingame = "castbar", game = "castbar",
	ring = "addon:dlCursorRing", chat = "chat", buffs = "buffs", quests = "quests", minimap = "minimapheader" }
local count = 0
ns.db.mouseover = true
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "addon-rect-hover",
	fixed = { client = client },
	dims = {
		{ "whose", { "hand", "row", "ingame", "game", "ring", "chat", "buffs", "quests", "minimap" } },
		{ "built", { "through", "takes", "part", "hiddenpart", "huge", "secret" } },
		{ "mouse", { "on", "off" } },
		{ "under", { "world", "other", "own" } },
	},
	cell = function(c)
		count, now = count + 1, now + 10
		local motion = false
		if c.built == "takes" then motion = true elseif c.built == "secret" then motion = "secret" end
		local name = "CineRect" .. count
		local frame = Make(name, UIParent, c.built == "huge" and { 100, 100, 1200, 700 } or { 100, 100, 200, 60 }, motion)
		local part = Make(nil, frame, { 100, 100, 30, 30 }, true)
		part.shownHere = c.built == "part"
		if c.built == "part" or c.built == "hiddenpart" then frame.children[1] = part end
		-- (Handed over as a Support file does. The old code has no list of them.)
		if c.whose == "ingame" and ns.addonFrames then ns.addonFrames[name] = true end
		cx, cy = c.mouse == "on" and 200 or 1500, c.mouse == "on" and 130 or 850
		focus = c.under == "other" and other or c.under == "own" and frame or nil
		local entry = { frame = frame, name = name, group = GROUP[c.whose], row = GROUP[c.whose], alpha = 0 }
		ns.managed = { entry }
		ns.managedVersion = (ns.managedVersion or 0) + 1
		ns.FadedEntryCount = function() return 1 end
		local pass = ns.FrameEntryHovered(entry, focus) and true or false
		local main = ns.IsEntryHovered(entry) and true or false
		entry.hoverWas = nil
		ns.HoverProbe()
		local probe = entry.hoverWas and true or false
		if pass ~= main or pass ~= probe then
			return ("disagree: pass %s, check %s, probe %s"):format(tostring(pass), tostring(main), tostring(probe))
		end
		return pass and "hovered" or "not"
	end,
	expect = function(c)
		if c.whose == "chat" then return c.mouse == "on" and "hovered" or "not" end
		-- (By their icons, and the mouse is never near the part here: flarebuffhovermatrix.lua's.)
		if c.whose == "buffs" then return "not" end
		if c.under == "own" then
			return "hovered" -- (off its rect too: a part that sticks out)
		end
		if c.under == "world" and c.mouse == "on" and (c.built == "through" or c.built == "hiddenpart")
			and (c.whose == "hand" or c.whose == "row" or c.whose == "ingame") then
			return "hovered"
		end
		return "not"
	end,
})
-- luacheck: pop
