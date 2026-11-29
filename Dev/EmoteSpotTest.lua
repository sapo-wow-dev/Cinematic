-- /cine debug emotespot: a dragged Emote Vision card stays where it's dropped
-- with its Look tab and Enable Style off (a player, 2026-11-28: "it keeps
-- snapping back"; the spot was the Look tab's and reset with either off).
-- Its spot is now on the Works Everywhere tab. Hands off, three steps:
--   1 drag     Look and Enable Style off, the card held up with Move, moved
--              200 right and 100 up and let go (its own OnDragStop): saved as
--              yours, and the card still there after it's placed again
--              (PASS/FAIL), with a shot
--   2 look on  Look and Enable Style on again: the same spot (PASS/FAIL)
--   3 page     the Works Everywhere tab: its Position row (X, Y, Move, Reset)
--              shown with nothing over it, and not on the Look tab (PASS/FAIL),
--              a shot of each
-- Settings put back at the end. Into CinematicDB.emoteSpotTestLog. Dev copy only.
local _, ns = ...

local DX, DY = 200, 100

-- A visible button on the settings window with this text.
local function FindButton(root, text)
	if not root then return nil end
	if root.GetObjectType and root:GetObjectType() == "Button" and root:IsVisible() and root.GetText
		and root:GetText() == text then
		return root
	end
	for _, child in ipairs({ root:GetChildren() }) do
		local found = FindButton(child, text)
		if found then return found end
	end
end

-- The card's bottom middle from UIParent's bottom middle, in UIParent units.
local function Spot(card)
	local left, right, bottom = card:GetLeft(), card:GetRight(), card:GetBottom()
	if not (left and right and bottom) then return nil end
	local scale = card:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return math.floor((left + right) / 2 * scale - UIParent:GetWidth() / 2 + 0.5), math.floor(bottom * scale + 0.5)
end

-- The page scrolled so frame sits near the view's top (run 1, 2026-11-29: the
-- row was below the long Moments list, "past the edge" by 96 px; as
-- CardEventsTest's).
local function ScrollTo(frame)
	local scroll = frame:GetParent()
	while scroll and not scroll.SetVerticalScroll do scroll = scroll:GetParent() end
	local content = scroll and scroll.GetScrollChild and scroll:GetScrollChild()
	local top, frameTop = content and content:GetTop(), frame:GetTop()
	if not (top and frameTop) then return end
	local range = scroll:GetVerticalScrollRange() or 0
	scroll:SetVerticalScroll(math.max(0, math.min(range, top - frameTop - 40)))
end

local function Close()
	if ns.EmoteVisionMoving() then ns.MoveEmoteVision() end
	if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
end

local dropped -- { x, y } where step 1 left it

ns.TestKit.Define({
	name = "emotespot",
	key = "emoteSpotTest",
	title = "Emote Vision card keeps its dragged spot",
	about = "a dragged Emote card stays put with Look and Enable Style off; Position row on Works Everywhere",
	settings = { "emoteVision", "emoteStyle", "styleGeneral", "emoteVisionSpot", "emoteVisionX", "emoteVisionY" },
	context = function()
		local db = ns.db or {}
		return ("emoteVision %s, emoteStyle %s, styleGeneral %s, spot %s %s,%s"):format(tostring(db.emoteVision),
			tostring(db.emoteStyle), tostring(db.styleGeneral), tostring(db.emoteVisionSpot),
			tostring(db.emoteVisionX), tostring(db.emoteVisionY))
	end,
	steps = {
		{ key = "drag", title = "drag with Look and Enable Style off", handsOff = true, run = function(r)
			-- (The drag writes the spot itself: saved for the undo first, or
			-- run 1 left the card at its test spot, 2026-11-29.)
			for _, key in ipairs({ "emoteVisionSpot", "emoteVisionX", "emoteVisionY" }) do r:Set(key, ns.db[key]) end
			r:Set("emoteVision", true)
			r:Set("emoteStyle", false)
			r:Set("styleGeneral", false)
			if ns.RefreshEmoteVision then ns.RefreshEmoteVision() end
			if not ns.EmoteVisionMoving() then ns.MoveEmoteVision() end
			r:Sleep(1)
			local card = ns.EmoteVisionCard()
			if not (card and card:IsShown()) then r:Fail("no card held up by Move") return end
			local x0, y0 = Spot(card)
			r:Log(("before: %s,%s (spot %s)"):format(tostring(x0), tostring(y0), tostring(ns.db.emoteVisionSpot)))
			-- (as the drag leaves it: moved, then its own OnDragStop)
			local scale = card:GetEffectiveScale() / UIParent:GetEffectiveScale()
			card:ClearAllPoints()
			card:SetPoint("BOTTOM", UIParent, "BOTTOM", (x0 + DX) / scale, (y0 + DY) / scale)
			card:GetScript("OnDragStop")(card)
			if ns.RefreshEmoteVision then ns.RefreshEmoteVision() end
			r:Sleep(1)
			local x1, y1 = Spot(card)
			dropped = { x1, y1 }
			r:Verdict(ns.db.emoteVisionSpot == "own" and ns.EmoteOpt("emoteVisionSpot") == "own",
				("saved as yours: db %s, read %s"):format(tostring(ns.db.emoteVisionSpot),
				tostring(ns.EmoteOpt("emoteVisionSpot"))))
			r:Verdict(x1 and math.abs(x1 - (x0 + DX)) <= 2 and math.abs(y1 - (y0 + DY)) <= 2,
				("card stays where dropped: %s,%s (wanted %d,%d)"):format(tostring(x1), tostring(y1), x0 + DX, y0 + DY))
			r:Shot("card dropped, Look off", { behind = card })
		end },
		{ key = "lookon", title = "Look and Enable Style on again", handsOff = true, run = function(r)
			r:Set("styleGeneral", true)
			r:Set("emoteStyle", true)
			if ns.RefreshEmoteVision then ns.RefreshEmoteVision() end
			r:Sleep(1)
			local card = ns.EmoteVisionCard()
			local x, y
			if card then x, y = Spot(card) end
			r:Verdict(dropped and x and math.abs(x - dropped[1]) <= 2 and math.abs(y - dropped[2]) <= 2,
				("same spot: %s,%s (dropped at %s,%s)"):format(tostring(x), tostring(y),
				tostring(dropped and dropped[1]), tostring(dropped and dropped[2])))
			Close()
		end },
		{ key = "page", title = "the Position row on Works Everywhere", handsOff = true, run = function(r)
			local panel = _G.SettingsPanel or UIParent
			local ok, err = pcall(ns.OpenOptions, "Emote Vision")
			r:Sleep(1.5)
			r:Verdict(ok, "Works Everywhere opened " .. tostring(err or ""))
			local move, reset = FindButton(panel, "Move"), FindButton(panel, "Reset")
			r:Verdict(move ~= nil and reset ~= nil, ("Move %s, Reset %s shown"):format(tostring(move ~= nil),
				tostring(reset ~= nil)))
			if move then
				ScrollTo(move)
				r:Sleep(0.5)
			end
			for name, control in pairs({ Move = move, Reset = reset }) do
				local hits = r:Overlaps(control, panel)
				r:Verdict(#hits == 0, name .. " covers: " .. (#hits == 0 and "nothing" or table.concat(hits, ", ")))
			end
			if move then r:Shot("Works Everywhere: Position row", { behind = panel }) end
			ok = pcall(ns.OpenOptions, "Emote Vision Style")
			r:Sleep(1.5)
			r:Verdict(ok and FindButton(panel, "Move") == nil, "Look tab has no Move button now")
			r:Shot("Look tab", { behind = panel })
			Close()
		end },
	},
})
