-- /cine debug rollspot: why the game's roll frame (need / greed / pass,
-- GroupLootFrame1) came up low, over the action bars (2026-12-09, Forever,
-- gamepad UI off). The game stacks its roll frames up from GroupLootContainer's
-- bottom (GroupLootFrame.lua GroupLootContainer_Update), and lays the
-- container out with its other bottom frames above the action bars
-- (BottomManagedFrameTemplate). Cinematic (QoL/CenterPanels.lua PlaceRolls),
-- with Drag windows on, puts it back where it was dropped each time the game
-- lays it out, or left of the middle a third of the way down (ROLLS_X 0.26,
-- ROLLS_TOP 0.32) if never dropped; with Drag windows off it leaves it be.
-- A kit test (Dev/TestKit.lua), hands off, out of a fight:
--   1 state  the switches, the saved spots, the container's anchors, whether
--            it's protected, the action bars' top
--   2 show   the container shown as a roll would (only if no roll's up), every
--            SetPoint on it logged with who called it, then where it ended up
--            against where Cinematic means it to be (PASS / FAIL), over the
--            action bars or not; hidden again
--   3 vision Drag windows off, Popup location Down: the container shown with
--            Roll Vision's test drops under it; our panel's bottom against
--            the bars' top (PASS: clear of them); both closed again
--   4 beside Popup location Right, then Left: the same, our panels beside the
--            game's frames (272 tall, tops level): clear of the bars under
--            them and on the screen (card 2026-12-10-windows-clear-bars)
--   5 speech the speech-from-behind Move box and the lowest its lines sink
--            to, against the bars under them (never dropped: the rule)
--   6 bars   Q9/Q10: every bottom bar the shared rule reads (shown, edges,
--            counted under the rolls or not), and the lifted holder against
--            the extra action button, the alt power bar and the talking head
-- A real roll isn't needed: the game lays the container out as it shows,
-- rolls or not. Into CinematicDB.rollSpotTestLog. Dev copy only.
local _, ns = ...

local watching = false
local calls = {}
local hooked = false

local function Round(v)
	return type(v) == "number" and math.floor(v * 10 + 0.5) / 10 or v
end

local function Name(frame)
	if frame == nil then return "nil" end
	if frame == UIParent then return "UIParent" end
	return type(frame) == "table" and frame.GetName and frame:GetName() or tostring(frame)
end

-- The first AddOns file in the stack that isn't this one.
local function Caller()
	local stack = debugstack and debugstack(3, 14, 0) or ""
	for line in stack:gmatch("[^\n]+") do
		local file, at = line:match("AddOns[/\\]([^:%]\"]+%.lua)\"?%]?:(%d+)")
		if file and not file:find("RollSpotTest", 1, true) then
			return file .. ":" .. at
		end
	end
	return "(no addon file in the stack)"
end

local function Points(frame)
	local parts = {}
	for i = 1, ns.NumPoints(frame) do
		local p, rel, rp, x, y = frame:GetPoint(i)
		parts[#parts + 1] = ("%s %s %s %s %s"):format(tostring(p), Name(rel), tostring(rp), tostring(Round(x)), tostring(Round(y)))
	end
	return #parts > 0 and table.concat(parts, " | ") or "none"
end

local function Hook(box)
	if hooked then return end
	hooked = true
	hooksecurefunc(box, "SetPoint", function(_, point, rel, relPoint, x, y)
		if watching then
			calls[#calls + 1] = ("%s %s %s %s %s by %s"):format(tostring(point), Name(rel), tostring(relPoint),
				tostring(Round(x)), tostring(Round(y)), Caller())
		end
	end)
	hooksecurefunc(box, "ClearAllPoints", function()
		if watching then calls[#calls + 1] = "ClearAllPoints by " .. Caller() end
	end)
end

-- The action bar row nearest the bottom of the middle: its top, in UIParent's units.
local function BarsTop()
	local top
	for _, name in ipairs({ "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight" }) do
		local bar = _G[name]
		if type(bar) == "table" and bar.GetTop and ns.Flag(bar:IsVisible()) then
			local t = bar:GetTop()
			if type(t) == "number" then
				t = t * bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
				top = math.max(top or t, t)
			end
		end
	end
	return top
end

local function R(v) return tostring(Round(v)) end

-- Every bar the shared rule (ns.BottomBarsTop, AddonSupport.lua) reads, and
-- the game's frames over the bars the lifted rolls could cover (Q10).
local RULE_BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "OverrideActionBar",
	"StanceBar", "PetActionBar", "PossessActionBar", "StanceBarFrame", "PetActionBarFrame" }
local OVER_BARS = { "ExtraAbilityContainer", "ExtraActionBarFrame", "PlayerPowerBarAlt", "UIWidgetPowerBarContainerFrame",
	"TalkingHeadFrame" }

-- A frame's rect in UIParent's units (left, right, bottom, top), or nil.
local function Rect(frame)
	if type(frame) ~= "table" or not frame.GetLeft then return nil end
	local l, r, b, t = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
	if type(l) ~= "number" or type(r) ~= "number" or type(b) ~= "number" or type(t) ~= "number" then return nil end
	local s = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return l * s, r * s, b * s, t * s
end
local function RectText(frame)
	local l, r, b, t = Rect(frame)
	return l and ("%s-%s x %s-%s"):format(R(l), R(r), R(b), R(t)) or "no rect"
end

-- The highest top of a shown bottom bar (its bottom in the lower half) across
-- left..right, measured here apart from the rule: nil with none.
local function BarsTopUnder(left, right)
	local top
	local middle = UIParent:GetHeight() / 2
	for _, name in ipairs(RULE_BARS) do
		local bar = _G[name]
		-- (A bar faded out doesn't count, as in the rule (AddonSupport.lua's
		-- ns.BAR_SEEN): with CineMode's bars faded the windows sit low on
		-- purpose. A secret alpha counts. Checkup 2026-12-10, the user's pick.)
		local alpha = type(bar) == "table" and bar.GetEffectiveAlpha and bar:GetEffectiveAlpha()
		local faded = type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha))
			and alpha < (ns.BAR_SEEN or 0.05)
		if type(bar) == "table" and bar.IsVisible and ns.Flag(bar:IsVisible()) and not faded then
			local l, r, b, t = Rect(bar)
			if l and b < middle and l < right and r > left then top = math.max(top or t, t) end
		end
	end
	return top
end

-- Our panels (Roll Vision's test drops) by the game's holder at a Popup
-- location, Drag windows off: clear of the bars under them, on the screen.
local function PanelsAt(r, place)
	local box = GroupLootContainer
	r:Set("dragPanels", false)
	r:Set("rollPlace", place)
	box:Show()
	ns.TestRollWindow(true)
	r:Sleep(0.6) -- (our panel follows the holder a frame later, then the lift)
	local window = _G.CinematicRolls
	local l, rr, b, t = Rect(window)
	local barsTop = l and BarsTopUnder(l, rr)
	r:Fields(place, {
		window = function() return RectText(window) end,
		holder = function() return RectText(box) end,
		barsTopUnder = function() return Round(barsTop) end,
		panelBottom = function() return Round((ns.RollPanelBottom())) end,
		screen = function() return Round(UIParent:GetHeight()) end,
	})
	r:Shot("Roll Vision's panels, Popup location " .. place)
	if ns.CloseRollWindow then ns.CloseRollWindow() end
	box:Hide()
	if not l then return r:Fail(place .. ": no rect for our panels") end
	local roomy = (barsTop or 0) + 15 + (t - b) + 8 < UIParent:GetHeight()
	r:Verdict(b >= -0.5 and t <= UIParent:GetHeight() + 0.5, ("%s: on the screen (%s-%s)"):format(place, R(b), R(t)))
	r:Verdict(not roomy or not barsTop or b >= barsTop - 0.5,
		("%s: our panels' bottom %s, the bars' top under them %s (room: %s)"):format(place, R(b), R(barsTop), tostring(roomy)))
end

ns.TestKit.Define({
	name = "rollspot",
	key = "rollSpotTest",
	title = "Roll frame spot",
	about = "where the game's roll frames come up and who put them there (the game's layout or Cinematic's Drag windows spot)",
	files = { "QoL/CenterPanels.lua", "Visions/RollWindow.lua" },
	gamepad = false, -- (the gamepad UI lists rolls in its own list: forever.gamepad.roll-list)
	steps = {
		{ key = "state", title = "switches and anchors", handsOff = true, run = function(r)
			local box = GroupLootContainer
			if not box then return r:Skip("no GroupLootContainer on this client") end
			local db = ns.db or {}
			local saved = db.panelSpots and db.panelSpots.GroupLootContainer
			local function Spot(t)
				if type(t) ~= "table" then return tostring(t) end
				local parts = {}
				for k, v in pairs(t) do parts[#parts + 1] = tostring(k) .. "=" .. tostring(Round(v)) end
				table.sort(parts)
				return table.concat(parts, " ")
			end
			r:Fields("switches", {
				dragPanels = function() return ns.Setting("dragPanels") end,
				centerPanels = function() return ns.Setting("centerPanels") end,
				rollWindow = function() return ns.Setting("rollWindow") end,
				rollPlace = function() return ns.Setting("rollPlace") end,
				savedContainer = function() return Spot(saved) end,
				rollSpot = function() return Spot(db.rollSpot) end,
			})
			r:Fields("container", {
				shown = function() return ns.Flag(box:IsShown()) end,
				protected = function() return box:IsProtected() end,
				parent = function() return Name(box:GetParent()) end,
				points = function() return Points(box) end,
				size = function() return ("%s x %s"):format(tostring(Round(box:GetWidth())), tostring(Round(box:GetHeight()))) end,
				managedBy = function() return Name(_G.BottomManagedFrameContainer) .. " " .. (_G.BottomManagedFrameContainer and Points(_G.BottomManagedFrameContainer) or "") end,
				barsTop = function() return Round(BarsTop()) end,
				screen = function() return ("%s x %s"):format(Round(UIParent:GetWidth()), Round(UIParent:GetHeight())) end,
			})
			-- The game's own count (run 1, q7da5: the container sat at 35 over
			-- bars up to 134). Forever's ManageBottomFrameContainer puts it at
			-- the first of these that's visible, set up and in its Edit Mode
			-- default spot: |its y| + its height + 15 (Blizzard_EditMode/
			-- Camelot/EditModeUtil.lua GetBottomActionBarHierarchy, Shared/
			-- EditModeUtil.lua GetBarsLayoutSize).
			for _, name in ipairs({ "OverrideActionBar", "MultiBarBottomLeft", "MicroMenuContainer", "MainActionBar", "MultiBarBottomRight" }) do
				local bar = _G[name]
				if type(bar) == "table" and bar.GetPoint then
					r:Fields(name, {
						visible = function() return ns.Flag(bar:IsVisible()) end,
						-- (tostring: "x and y() or z" printed z for a false y(), run q058b)
						initialized = function() return bar.IsInitialized and tostring(bar:IsInitialized()) or "no method" end,
						default = function() return bar.IsInDefaultPosition and tostring(bar:IsInDefaultPosition()) or "no method" end,
						points = function() return Points(bar) end,
						height = function() return Round(bar:GetHeight()) end,
						bottomTop = function()
							local s = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
							local b, t = bar:GetBottom(), bar:GetTop()
							return b and t and ("%s-%s"):format(Round(b * s), Round(t * s)) or "nil"
						end,
					})
				else
					r:Log(name .. ": none")
				end
			end
			-- The game's own sum (0: it counted no bar; the holder then sits at 0 + the
			-- overlay rule + 15).
			r:Fields("game", {
				bottomBarsHeight = function() local util = _G.EditModeUtil return util and util.GetBottomActionBarHeight and Round(util:GetBottomActionBarHeight()) end,
				overlayRule = function()
					local rules = _G.C_GameRules
					return rules and Enum.GameRule and Enum.GameRule.CustomActionbarOverlayHeightOffset
						and rules.GetGameRuleAsFloat(Enum.GameRule.CustomActionbarOverlayHeightOffset)
				end,
			})
			r:Fields("layout", {
				cinematicEditModeLayout = function() return ns.Setting("editModeLayout") end,
				activeLayout = function()
					local ok, layouts = pcall(C_EditMode.GetLayouts)
					if not ok or type(layouts) ~= "table" then return "?" end
					local active = layouts.activeLayout
					local info = type(layouts.layouts) == "table" and layouts.layouts[active - 2]
					return ("%s %s"):format(tostring(active), info and tostring(info.layoutName) or (active == 1 and "Modern" or active == 2 and "Classic" or ""))
				end,
			})
		end },
		-- (Run 1, q7da5, proved the old rule: Drag windows off, the game's spot
		-- at 35, never moved. Since card 2026-12-09-rolls-above-bars, a spot
		-- under the bars is lifted above them: checked again, unproven.)
		{ key = "show", title = "the container shown", handsOff = true,
			run = function(r)
			local box = GroupLootContainer
			if not box then return r:Skip("no GroupLootContainer on this client") end
			if InCombatLockdown() then
				r:WaitFor("Waiting for the fight to end (hands off)", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			if ns.Flag(box:IsShown()) then
				return r:Skip("a roll is up: not touching the game's roll frames")
			end
			Hook(box)
			wipe(calls)
			watching = true
			box:Show()
			r:Sleep(0.5) -- (Cinematic places again a frame later)
			watching = false
			for i, line in ipairs(calls) do r:Log(("move %d: %s"):format(i, line)) end
			if #calls == 0 then r:Log("nothing moved it as it showed") end
			local toUI = box:GetEffectiveScale() / UIParent:GetEffectiveScale()
			local left, top, bottom, width = box:GetLeft(), box:GetTop(), box:GetBottom(), box:GetWidth()
			local barsTop = BarsTop()
			r:Fields("after", {
				points = function() return Points(box) end,
				leftTopBottom = function() return ("%s, %s, %s (its units, x%s)"):format(tostring(Round(left)), tostring(Round(top)), tostring(Round(bottom)), tostring(Round(toUI))) end,
				-- (the roll frames sit centred on its bottom and stack up: the first one's middle)
				firstRollMiddle = function() return bottom and Round((bottom + (box.reservedSize or 0) * 0.5) * toUI) end,
				barsTop = function() return Round(barsTop) end,
			})
			r:Shot("roll container's spot (empty)", { behind = box, pad = 40 })
			box:Hide()
			-- Where Cinematic means it to be.
			if not ns.Setting("dragPanels") then
				-- (The game's spot, or, when that's under the bars' top, just
				-- above them: QoL/CenterPanels.lua PlaceRolls.)
				local last = calls[#calls] or "nothing"
				local lifted = last:find("CenterPanels", 1, true) ~= nil
				r:Log(("Drag windows off: %s (last move: %s)"):format(lifted and "lifted above the bars" or "the game's spot", last))
				local first = _G.GroupLootFrame1
				local rollHeight = first and first:GetHeight() or 0
				local rollBottom = bottom and (bottom + (box.reservedSize or 0) * 0.5 - rollHeight / 2) * toUI
				r:Verdict(rollBottom and barsTop and rollBottom >= barsTop - 0.5,
					("the first roll frame's bottom %s, the bars' top %s (at or above wanted)"):format(tostring(Round(rollBottom)), tostring(Round(barsTop))))
				return
			end
			local wantLeft, wantTop
			local spot = ns.PanelSpot and ns.PanelSpot("GroupLootContainer")
			if spot then
				wantLeft, wantTop = spot[3], spot[4]
				r:Log(("saved spot: %s %s %s %s"):format(tostring(spot[1]), tostring(spot[2]), tostring(Round(spot[3])), tostring(Round(spot[4]))))
			else
				wantLeft = UIParent:GetWidth() * 0.26 - (width or 0) / 2
				wantTop = UIParent:GetHeight() * (1 - 0.32)
				r:Log("no saved spot: Cinematic's own (left of the middle, a third down)")
			end
			local near = left and top and math.abs(left - wantLeft) < 2 and math.abs(top - wantTop) < 2
			r:Verdict(near, ("Cinematic's spot: want %s, %s, is %s, %s; last move %s"):format(tostring(Round(wantLeft)), tostring(Round(wantTop)),
				tostring(Round(left)), tostring(Round(top)), tostring(calls[#calls])))
			if barsTop and bottom then
				r:Verdict(bottom * toUI > barsTop, ("its bottom %s above the action bars' top %s"):format(tostring(Round(bottom * toUI)), tostring(Round(barsTop))))
			end
		end },
		-- (2026-12-10, a player's shot, bars unmoved: the game's roll frame
		-- just above the bars, Roll Vision's panel hanging under it over them.
		-- Card Tools/audits/2026-12-10-rolls-lift-roll-vision.md: with Popup
		-- location Down the lift counts our panel's bottom too.)
		{ key = "vision", title = "Roll Vision's panels under the rolls", handsOff = true,
			run = function(r)
			local box = GroupLootContainer
			if not box then return r:Skip("no GroupLootContainer on this client") end
			if not (ns.TestRollWindow and ns.RollPanelBottom and ns.LiftRolls) then
				return r:Skip("Roll Vision or Quality of life isn't loaded (loadVisions / loadQoL)")
			end
			if InCombatLockdown() then
				r:WaitFor("Waiting for the fight to end (hands off)", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			if ns.Flag(box:IsShown()) then
				return r:Skip("a roll is up: not touching the game's roll frames")
			end
			r:Set("dragPanels", false)
			r:Set("rollPlace", "down")
			Hook(box)
			wipe(calls)
			watching = true
			box:Show() -- (the game lays it out: above unmoved bars, low over moved ones)
			ns.TestRollWindow(true) -- (three test drops: our panel at its tallest)
			r:Sleep(0.6) -- (our panel follows the holder a frame later)
			watching = false
			for i, line in ipairs(calls) do r:Log(("move %d: %s"):format(i, line)) end
			local window = _G.CinematicRolls
			local scale = window and window:GetEffectiveScale() / UIParent:GetEffectiveScale()
			local windowBottom = window and ns.Flag(window:IsShown()) and window:GetBottom()
			windowBottom = type(windowBottom) == "number" and windowBottom * scale or nil
			local toUI = box:GetEffectiveScale() / UIParent:GetEffectiveScale()
			local boxBottom = box:GetBottom()
			local barsTop = BarsTop()
			r:Fields("after", {
				boxBottom = function() return boxBottom and Round(boxBottom * toUI) end,
				panelBottom = function() return Round(ns.RollPanelBottom()) end,
				windowBottom = function() return Round(windowBottom) end,
				windowHeight = function() return window and Round(window:GetHeight() * scale) end,
				barsTop = function() return Round(barsTop) end,
				screen = function() return Round(UIParent:GetHeight()) end,
			})
			r:Shot("Roll Vision's panels under the roll holder")
			if ns.CloseRollWindow then ns.CloseRollWindow() end
			box:Hide()
			if not (windowBottom and barsTop) then
				return r:Fail("no panel bottom or bars' top to compare")
			end
			-- (No room under the screen's top: the old rule, the holder alone above the bars.)
			local roomy = barsTop + 15 + (window:GetHeight() * scale) + 8 < UIParent:GetHeight()
			r:Verdict(not roomy or windowBottom >= barsTop - 0.5,
				("our panel's bottom %s, the bars' top %s (at or above wanted; room under the screen's top: %s)"):format(
					tostring(Round(windowBottom)), tostring(Round(barsTop)), tostring(roomy)))
		end },
		-- (Card Tools/audits/2026-12-10-windows-clear-bars.md: Right and Left
		-- reached the bars, read from code and the sweep
		-- Tools/offline/windowsclearbars.lua; here, in game.)
		{ key = "beside", title = "Roll Vision's panels beside the rolls", handsOff = true,
			run = function(r)
			local box = GroupLootContainer
			if not box then return r:Skip("no GroupLootContainer on this client") end
			if not (ns.TestRollWindow and ns.RollPanelBottom) then
				return r:Skip("Roll Vision isn't loaded (loadVisions)")
			end
			if InCombatLockdown() then
				r:WaitFor("Waiting for the fight to end (hands off)", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			if ns.Flag(box:IsShown()) then
				return r:Skip("a roll is up: not touching the game's roll frames")
			end
			PanelsAt(r, "right")
			PanelsAt(r, "left")
		end },
		{ key = "speech", title = "the speech box and its sinking lines", handsOff = true,
			run = function(r)
			if not ns.SpeechBehindSpot then return r:Skip("no speech from behind (UI/Speech.lua)") end
			local db = ns.db or {}
			if db.speechBehindX and db.speechBehindY then
				r:Log("the Move box was dropped: the player's spot, not the rule's")
			end
			local left, bottom, width, height, floor = ns.SpeechBehindSpot()
			if type(left) ~= "number" then return r:Fail("no spot") end
			local barsTop = BarsTopUnder(left, left + width)
			r:Fields("speech", {
				box = function() return ("%s-%s x %s-%s"):format(R(left), R(left + width), R(bottom), R(bottom + height)) end,
				sinkFloor = function() return Round(floor) end,
				chat = function() return RectText(_G.ChatFrame1) end,
				barsTopUnder = function() return Round(barsTop) end,
			})
			if db.speechBehindX and db.speechBehindY then return end
			r:Verdict(not barsTop or bottom >= barsTop - 0.5, ("the box's bottom %s, the bars' top under it %s"):format(R(bottom), R(barsTop)))
			r:Verdict(not barsTop or (floor or 0) >= barsTop - 0.5, ("the lines sink no lower than %s, the bars' top %s"):format(R(floor), R(barsTop)))
		end },
		-- Q9: the real bars' edges as the rule reads them (counted: shown,
		-- bottom in the lower half, across from the holder). Q10: the lifted
		-- holder against the game's frames stacked over the bars.
		{ key = "bars", title = "the bars the rule reads, and the frames over them", handsOff = true,
			run = function(r)
			local box = GroupLootContainer
			if not box then return r:Skip("no GroupLootContainer on this client") end
			if InCombatLockdown() then
				r:WaitFor("Waiting for the fight to end (hands off)", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			if ns.Flag(box:IsShown()) then
				return r:Skip("a roll is up: not touching the game's roll frames")
			end
			r:Set("dragPanels", false)
			box:Show()
			r:Sleep(0.5)
			local hl, hr, hb, ht = Rect(box)
			r:Log(("holder %s; rule's bars' top under it %s; measured here %s"):format(RectText(box),
				tostring(Round(ns.BottomBarsTop and hl and ns.BottomBarsTop(hl, hr))), tostring(Round(hl and BarsTopUnder(hl, hr)))))
			local middle = UIParent:GetHeight() / 2
			for _, name in ipairs(RULE_BARS) do
				local bar = _G[name]
				if type(bar) == "table" and bar.IsVisible then
					local l, rr, b = Rect(bar)
					local counted = ns.Flag(bar:IsVisible()) and l and b < middle and hl and l < hr and rr > hl
					r:Log(("bar %s: shown %s, %s, counted under the rolls %s"):format(name, tostring(ns.Flag(bar:IsVisible())),
						RectText(bar), tostring(counted and true or false)))
				end
			end
			local covered = {}
			for _, name in ipairs(OVER_BARS) do
				local frame = _G[name]
				if type(frame) == "table" and frame.IsVisible then
					local l, rr, b, t = Rect(frame)
					local over = l and hl and l < hr and rr > hl and b < ht and t > hb
					r:Log(("over-bars frame %s: shown %s, %s, overlaps the holder %s"):format(name, tostring(ns.Flag(frame:IsVisible())),
						RectText(frame), tostring(over and true or false)))
					if over and ns.Flag(frame:IsVisible()) then covered[#covered + 1] = name end
				else
					r:Log("over-bars frame " .. name .. ": none")
				end
			end
			r:Shot("the holder and the bars")
			box:Hide()
			r:Log(("Q10: shown frames the holder covers: %s"):format(#covered > 0 and table.concat(covered, ", ") or "none"))
		end },
	},
})
