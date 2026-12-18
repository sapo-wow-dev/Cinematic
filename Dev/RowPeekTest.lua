-- /cine debug rowpeek: the mouse on a frames-table row in the settings brings
-- its frames up with an outline (UI/RowPeek.lua; Tools/offline/rowpeek.lua is
-- the offline half). Out of a fight, hands off: the run puts the hover on
-- through the same call the poll makes (the settings' rows can't be hovered by
-- a test) and checks what the frames pass does with it.
--   1 player   CineMode on, the Player frame's row not Always: its frame faded;
--              the hover brings it to full, an outline on it; leaving, faded again
--   2 ghost    no target: the Target row's hover draws the outline where the
--              frame will be, with its word, and the frame stays hidden
-- What's drawn: our own fade level, entry.alpha, not the frame's (its alpha
-- reads secret on Forever: rule forever.alpha.secret-sticks). The rows' lists
-- are copies for the run, put back after. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local function Drawn(name)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == name then return entry.alpha end
	end
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.03 end
-- (As the totem timers test sets the Player row up, run qa1a8, where its portrait
-- faded: the row's lists as copies without its entries, Always off, no hidden
-- alpha floor, the portrait not kept up for a share below full.)
local LISTS = { "cineShow", "frameRules", "rowFollow", "rowHiddenAlpha" }
local function PlayerRowOff(r)
	for _, name in ipairs(LISTS) do
		local list = {}
		for key, value in pairs(ns.db[name] or {}) do list[key] = value end
		list.player = nil
		if name == "cineShow" then list.player = false end
		r:Set(name, list)
	end
	r:Set("hiddenAlpha", 0)
	r:Set("mouseover", false)
	r:Set("portraitWhenNotFull", false)
	ns.BumpSettings()
end

ns.TestKit.Define({
	name = "rowpeek",
	key = "rowPeekTest",
	title = "Hover a row, see its frame",
	about = "A frames-table row's hover brings its frame up with an outline, and lets go",
	needs = "Out of a fight; no target for step 2 (it asks you to clear one)",
	gamepad = false,
	cineMode = true,
	files = { "Frames.lua", "UI/GridRows.lua", "UI/RowPeek.lua" },
	settings = { "cineShow", "frameRules", "rowFollow", "rowHiddenAlpha", "hiddenAlpha", "mouseover", "showInUnits",
		"portraitWhenNotFull" },
	steps = {
		{ key = "player", title = "the Player frame's row", run = function(r)
			r:Set("showInUnits", true)
			PlayerRowOff(r)
			r:Keep("cine", ns.IsCineModeOn() == true)
			if ns.IsCineModeOn() ~= true then _G.Cinematic_ToggleCineMode() end
			r:Verdict(ns.IsCineModeOn() == true, "CineMode on")
			r:Sleep(2.5)
			local base = Drawn("PlayerFrame")
			r:Log(("the Player frame before the hover: %s (forced by a key: %s, mouse over it: %s, in a fight: %s)"):format(
				tostring(base), tostring(ns.FrameForced and ns.FrameForced(ns.managed and (function()
					for _, e in ipairs(ns.managed) do if e.name == "PlayerFrame" then return e end end end)() or {}) or nil),
				tostring(_G.PlayerFrame and ns.Flag(_G.PlayerFrame:IsMouseOver())), tostring(InCombatLockdown())))
			r:Verdict(Near(base, 0), "faded to start: " .. tostring(base))
			ns.PeekSet({ key = "player", frames = { "PlayerFrame" } })
			r:Sleep(2)
			local up = Drawn("PlayerFrame")
			local out = ns.PeekOutline(1)
			r:Log(("hovered: frame %s, outline shown %s"):format(tostring(up), tostring(out and out:IsShown())))
			r:Verdict(Near(up, 1), "the frame comes up under the hover: " .. tostring(up))
			r:Verdict(out and out:IsShown() and true or false, "the outline is on it")
			r:Shot("the Player frame hovered")
			ns.PeekSet(nil)
			r:Sleep(2.5)
			local down = Drawn("PlayerFrame")
			r:Verdict(Near(down, 0), "faded again after the mouse leaves: " .. tostring(down))
			r:Verdict(not (ns.PeekOutline(1) and ns.PeekOutline(1):IsShown()), "the outline gone")
			r:Verdict(ns.peekFrames == nil, "nothing kept up")
		end },
		{ key = "ghost", title = "no target: the outline stands in", run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			-- (ClearTarget is the game's own click: ask, no code for it.)
			if UnitExists("target") then
				r:WaitFor("Clear your target (Escape)", { check = function() return not UnitExists("target") end })
			end
			r:Sleep(1)
			r:Verdict(not UnitExists("target"), "no target")
			ns.PeekSet({ key = "target", frames = { "TargetFrame" } })
			r:Sleep(1.5)
			local out, word = ns.PeekOutline(1)
			r:Log(("the Target row hovered: outline shown %s, word %q"):format(tostring(out and out:IsShown()), tostring(word)))
			r:Verdict(out and out:IsShown() and true or false, "an outline where the Target frame will be")
			r:Verdict(word ~= nil and word ~= "", "with its word: " .. tostring(word))
			r:Verdict(not ns.Flag(_G.TargetFrame:IsShown()), "the game's frame still hidden (nothing to show)")
			r:Shot("the Target frame's stand-in")
			ns.PeekSet(nil)
			r:Sleep(0.5)
			r:Verdict(not (ns.PeekOutline(1) and ns.PeekOutline(1):IsShown()), "the outline gone")
		end },
		-- (A user shot 2026-12-16: the Cast bar row's ghost sat in the screen's top left
		-- corner, after three boxes before the one-box rule. Where each of its frames
		-- is, hidden, is not known: this logs it, and judges what the outline does.)
		{ key = "cast", title = "the Cast bar row: one box, in its place", run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			local frames
			for _, item in ipairs(ns.COMBAT_SHOW) do
				if item.key == "castbar" then frames = item.frames end
			end
			r:Verdict(frames ~= nil and #frames > 0, "the Cast bar row lists frames: " .. tostring(frames and #frames))
			if not frames then return end
			for _, name in ipairs(frames) do
				local frame = _G[name]
				if not frame then
					r:Log(name .. ": no such frame")
				else
					local l, b, w, h = frame:GetRect()
					local point, rel, relPoint, x, y = frame:GetPoint(1)
					r:Log(("%s: shown %s, rect %s %s %s %s, anchor %s to %s %s at %s %s, scale %s, alpha %s, parent %s"):format(
						name, tostring(ns.Flag(frame:IsShown())), tostring(l), tostring(b), tostring(w), tostring(h),
						tostring(point), tostring(rel and rel.GetName and rel:GetName() or rel), tostring(relPoint),
						tostring(x), tostring(y), tostring(frame:GetScale()), tostring(frame:GetAlpha()),
						tostring(frame:GetParent() and frame:GetParent():GetName())))
				end
			end
			ns.PeekSet({ key = "castbar", frames = frames })
			r:Sleep(1.5)
			local count = 0
			for i = 1, 6 do
				local out, word = ns.PeekOutline(i)
				if out and out:IsShown() then
					count = count + 1
					local l, b, w, h = out:GetRect()
					r:Log(("outline %d: rect %s %s %s %s, word %q"):format(i, tostring(l), tostring(b), tostring(w), tostring(h), tostring(word)))
				end
			end
			-- (q1010, 2026-12-17: hidden, the player and overlay bars sit at the game's default
			-- anchor, TOPLEFT 0 0 and CENTER 0 0, and drew a ghost in the corner. Now a frame
			-- not placed yet gets none: no more than one outline, and none at the corner.)
			local unplaced = {}
			for _, name in ipairs(frames) do
				local frame = _G[name]
				if frame then unplaced[#unplaced + 1] = name .. "=" .. tostring(ns.PeekUnplaced(frame)) end
			end
			r:Log("unplaced by the rule: " .. table.concat(unplaced, ", "))
			local cornerOut = ns.PeekOutline(1)
			local corner = cornerOut and cornerOut:IsShown() and (cornerOut:GetLeft() or 1) <= 0
			r:Verdict(count <= 1 and not corner, "at most one outline for the row, none in the corner: " .. count)
			r:Shot("the Cast bar row hovered")
			ns.PeekSet(nil)
			r:Sleep(0.5)
		end },
	},
})
