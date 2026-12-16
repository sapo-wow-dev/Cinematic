-- /cine debug overlaystack: the test kit's own frames (its box, the big Reload
-- under it, the small buttons up top, a banner like the SOLO one) must not
-- cover each other. The user, 2026-12-16: the SOLO banner sat over the box
-- and the Reload button. Nothing for you to do: it shows them, measures every
-- pair of rectangles on screen and says PASS or FAIL per pair. Steps:
--   1 banner  the box with a real Reload button under it, a banner up:
--             no two of box, Reload, small buttons, banner overlap
--   2 more    the More menu open: its buttons in the row, none over the box
--   3 later   the banner again once the box grows (a long line): still under
-- Into CinematicDB.overlayStackTestLog. Dev copy only.
local _, ns = ...

local Kit = ns.TestKit
local function Banner(msg, seconds) return (Kit.RawTestPrompt or ns.TestPrompt)(msg, seconds) end
-- (During a run ns.TestPrompt puts its words on the kit's box instead of a banner: Kit.RawTestPrompt
-- is the banner itself, as the SOLO notice at login, which comes before any run.)

-- A frame's rectangle on screen (left, right, top, bottom, in screen units), or nil.
local function Rect(frame)
	if not (frame and frame.GetLeft and frame.IsShown and frame:IsShown()) then return nil end
	local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	local s = frame:GetEffectiveScale()
	if not (l and r and t and b and s) then return nil end
	return { l = l * s, r = r * s, t = t * s, b = b * s }
end

local function Overlap(a, b)
	return a.l < b.r - 1 and b.l < a.r - 1 and a.b < b.t - 1 and b.b < a.t - 1
end

-- Everything of the kit's on screen now: name -> rect.
local function Pieces(run)
	local out = {}
	out.box = Rect(ns.padTestBox)
	local banner = ns.testPromptFrame
	local words = banner and banner.text
	out.banner = words and banner:IsShown() and Rect(words) or nil
	for label, button in pairs(run.buttons or {}) do
		local rect = Rect(button)
		if rect then out["button " .. label] = rect end
	end
	return out
end

local function Compare(r, pieces)
	local names = {}
	for name in pairs(pieces) do names[#names + 1] = name end
	table.sort(names)
	local clashes = {}
	for i = 1, #names do
		local a = pieces[names[i]]
		r:Log(("  %s: left %.0f right %.0f top %.0f bottom %.0f"):format(names[i], a.l, a.r, a.t, a.b))
		for j = i + 1, #names do
			if Overlap(a, pieces[names[j]]) then clashes[#clashes + 1] = names[i] .. " over " .. names[j] end
		end
	end
	return names, clashes
end

ns.TestKit.Define({
	name = "overlaystack",
	key = "overlayStackTest",
	title = "Overlay stack",
	about = "the kit's box, big Reload, small buttons and a SOLO-style banner on screen together: none covers another",
	-- (Hands off: the Reload button is shown, not asked for; nothing is clicked.)
	context = function() return "overlay stack: shows the kit's frames together and measures them" end,
	steps = {
		{ key = "banner", title = "box, Reload, buttons and a banner: no overlap", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: the secure Reload button can't be shown (Requeue out of one)") end
			-- (The real thing: the secure Reload under the box, as a test asking for it.)
			r:Prompt("HANDS OFF: showing the box, Reload and a banner together. Don't click Reload.", nil, 4,
				{ { kind = "reload" } }, true)
			Banner("SOLO: only OverlayStack, CinematicDev (a banner for the layout check, /cine debug solo off brings the rest back)", 12)
			r:Sleep(1.5) -- (the banner finds its spot at its next 0.25 s tick)
			local names, clashes = Compare(r, Pieces(r))
			r:Verdict(Kit.StackBottom() ~= nil, "the kit knows its lowest edge")
			local have = {}
			for _, name in ipairs(names) do have[name] = true end
			r:Verdict(have.box and have.banner and have["button Reload"], "box, banner and Reload all on screen (" .. table.concat(names, ", ") .. ")")
			r:Verdict(#clashes == 0, #clashes == 0 and "no two overlap" or ("overlap: " .. table.concat(clashes, "; ")))
			-- (No screenshot: the kit keeps its own frames and the banner out of shots.)
		end },
		{ key = "more", title = "the More menu open", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			r:Prompt("HANDS OFF: opening the More menu. Don't click Reload.", nil, 3, { { kind = "reload" } }, true)
			local more = r.buttons and r.buttons.More
			if not more then return r:Skip("no More button on this row") end
			Kit.ToggleMore()
			r:Sleep(0.4)
			local names, clashes = Compare(r, Pieces(r))
			local shown = 0
			for _, name in ipairs(names) do if name:find("^button ") then shown = shown + 1 end end
			r:Verdict(r.buttons["Report issue"] == nil or r.buttons["Report issue"]:IsShown(),
				"More open: the menu's buttons are shown (" .. shown .. " buttons on screen)")
			r:Verdict(#clashes == 0, #clashes == 0 and "open: no two overlap" or ("open: overlap: " .. table.concat(clashes, "; ")))
			Kit.ToggleMore()
			r:Sleep(0.3)
			r:Verdict(not (r.buttons["Report issue"] and r.buttons["Report issue"]:IsShown()), "Less: the menu closed again")
		end },
		{ key = "later", title = "a long line in the box: the banner stays under it", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			r:Prompt("HANDS OFF: a long line so the box grows taller. " .. ("More words to make it wrap onto lines. "):rep(5), nil, 4,
				{ { kind = "reload" } }, true)
			Banner("SOLO: the banner once more, after the box grew", 10)
			r:Sleep(1.5)
			local _, clashes = Compare(r, Pieces(r))
			r:Verdict(#clashes == 0, #clashes == 0 and "taller box: no two overlap" or ("taller box: overlap: " .. table.concat(clashes, "; ")))
			Banner("", 0.1)
		end },
	},
})
