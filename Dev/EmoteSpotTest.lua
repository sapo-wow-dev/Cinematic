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

-- The first visible text on the window with this words (a heading, a row's name).
local function FindText(root, text)
	if not root then return nil end
	for _, region in ipairs({ root:GetRegions() }) do
		if region.GetText and region:IsVisible() and region:GetText() == text then return region end
	end
	for _, child in ipairs({ root:GetChildren() }) do
		local found = FindText(child, text)
		if found then return found end
	end
end

-- The master row's rule set for the test: yours kept, put back by the def's putBack.
local function SetMasterRule(r, rule)
	ns.db.frameRules = ns.db.frameRules or {}
	r:Keep("rule:emote:all", ns.db.frameRules["emote:all"])
	ns.db.frameRules["emote:all"] = rule
end

ns.TestKit.Define({
	name = "emotespot",
	key = "emoteSpotTest",
	title = "Emote Vision card keeps its dragged spot",
	about = "a dragged Emote card stays put with Look and Enable Style off; Position row on Works Everywhere",
	-- (Every Emote Vision card was gated behind the one Show in row, 2026-12-16: its steps below.)
	gamepad = false,
	settings = { "emoteVision", "emoteStyle", "styleGeneral", "emoteVisionSpot", "emoteVisionX", "emoteVisionY",
		"emoteVisionAllAlways" },
	putBack = function(extra)
		local n = 0
		for key, rule in pairs(extra) do
			if key == "rule:emote:all" then
				ns.db.frameRules = ns.db.frameRules or {}
				ns.db.frameRules["emote:all"] = rule ~= "<nil>" and rule or nil
				n = n + 1
			end
		end
		return n .. " row rule(s) put back"
	end,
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
		-- (The one Show in row over every moment, 2026-12-16: its rule "" and
		-- Always off says no to every moment, the boss kill's Dungeon and Boss
		-- too; Always on is not what holds any of them. Offline:
		-- Tools/offline/emoteallrow.lua. Here the real game's rows.)
		{ key = "master", title = "the master Show in row gates every moment", handsOff = true, run = function(r)
			r:Set("emoteVision", true)
			SetMasterRule(r, "")
			r:Set("emoteVisionAllAlways", false)
			ns.BumpSettings()
			local keys = ns.EmoteVisionRowKeys and ns.EmoteVisionRowKeys() or {}
			r:Verdict(#keys > 10, "rows listed: " .. #keys)
			local held, notHeld = 0, {}
			for _, key in ipairs(keys) do
				local id = key:match("^emote:(.+)$")
				if id and id ~= "all" then
					local why = ns.EmoteVisionWhy({ kind = id })
					r:Log(("  Always off: %s -> %s"):format(id, tostring(why)))
					if type(why) == "string" and why:find("Emote Vision Show in row", 1, true) then
						held = held + 1
					else
						notHeld[#notHeld + 1] = id
					end
				end
			end
			r:Verdict(#notHeld == 0 and held == #keys - 1,
				("master off holds every moment: %d of %d (not held: %s)"):format(held, #keys - 1,
				table.concat(notHeld, ", ")))
			r:Set("emoteVisionAllAlways", true)
			ns.BumpSettings()
			local blamed = {}
			for _, key in ipairs(keys) do
				local id = key:match("^emote:(.+)$")
				if id and id ~= "all" then
					local why = ns.EmoteVisionWhy({ kind = id })
					if type(why) == "string" and why:find("Emote Vision Show in row", 1, true) then blamed[#blamed + 1] = id end
				end
			end
			r:Verdict(#blamed == 0, "master Always on: held by it: " .. (#blamed == 0 and "none" or table.concat(blamed, ", ")))
			-- (As new installs have it: the rule "not bg" in the open world says yes.)
			SetMasterRule(r, "not bg")
			ns.BumpSettings()
			-- (The game's own word for where you are: a battleground or arena says "pvp"/"arena".)
			local _, kind = IsInInstance()
			local inPvp = kind == "pvp" or kind == "arena"
			local on = ns.RowOnNow("emote:all", nil, true)
			r:Log(("  rule not bg here (instance type %s): master row %s"):format(tostring(kind), tostring(on)))
			r:Verdict(on == (not inPvp),
				("not bg: the master row says %s here (%s)"):format(on and "yes" or "no", inPvp and "a battleground or arena" or "not one"))
		end },
		{ key = "masterpage", title = "the master row on the page", handsOff = true, run = function(r)
			local panel = _G.SettingsPanel or UIParent
			local ok = pcall(ns.OpenOptions, "Emote Vision")
			r:Sleep(1.5)
			r:Verdict(ok, "Emote Vision opened")
			local header = FindText(panel, "Show in")
			-- (The page's title says Emote Vision too: the one under the header.)
			local row
			local function Under(root)
				for _, region in ipairs({ root:GetRegions() }) do
					if region.GetText and region:IsVisible() and region:GetText() == "Emote Vision" and header
						and region:GetTop() and region:GetTop() < header:GetTop() then
						row = row or region
					end
				end
				for _, child in ipairs({ root:GetChildren() }) do Under(child) end
			end
			if header then Under(panel) end
			r:Verdict(header ~= nil, "a Show in header is on the page")
			r:Verdict(row ~= nil, "the Emote Vision row is under it")
			-- (Under its header, over the Moments header: the column headings sit between
			-- the header and the row, so no fixed distance. q8875 run 1 failed an 80 px guess.)
			-- (The breadcrumb at the top says Moments too, q2bb8: the one under the row.)
			local moments
			local function Below(root)
				for _, region in ipairs({ root:GetRegions() }) do
					if region.GetText and region:IsVisible() and region:GetText() == "Moments" and row
						and region:GetTop() and region:GetTop() < row:GetTop() then
						moments = moments or region
					end
				end
				for _, child in ipairs({ root:GetChildren() }) do Below(child) end
			end
			if row then Below(panel) end
			if header and row then
				r:Verdict(row:GetTop() < header:GetTop() and moments ~= nil,
					("the row sits under its header (%d px) and over the Moments header (%s)"):format(
					math.floor(header:GetTop() - row:GetTop()), moments and "found below it" or "none below it"))
			end
			r:Shot("Emote Vision page: Show in row", { behind = panel })
			Close()
		end },
	},
})
