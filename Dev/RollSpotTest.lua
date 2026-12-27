-- /cine debug rollspot: why the game's roll frame (need / greed / pass,
-- GroupLootFrame1) came up low, over the action bars (2026-12-09, Forever,
-- gamepad UI off). The game stacks its roll frames up from GroupLootContainer's
-- bottom (GroupLootFrame.lua GroupLootContainer_Update), and lays the
-- container out with its other bottom frames above the action bars
-- (BottomManagedFrameTemplate). Cinematic (QoL/CenterPanels.lua PlaceRolls),
-- with Drag windows on, puts it back where it was dropped each time the game
-- lays it out, or up in the top-left area (ns.ROLLS_SPOT: 0.25 across, 0.12
-- down since 2026-12-11; was 0.26 / 0.32) if never dropped; with Drag
-- windows off it leaves it be.
--   7 look   what a player sees, Drag windows on (the default): a stand-in
--            for the game's roll frame (it won't show without a real roll:
--            GroupLootFrame_OnShow takes it off with no item) where the game
--            draws it in the holder, and Roll Vision's test drops at Popup
--            location Down, then Right (the new default): a shot of each,
--            on the screen, clear of the bars, the screen's middle and the
--            game's frames around it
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

-- The look step's stand-in for the game's first roll frame (made once, on
-- the step): a dark box with a gold edge and a label, the size of
-- GroupLootFrame1, where GroupLootContainer_Update puts a first roll: its
-- centre half a reservedSize (100) up from the holder's bottom, the holder
-- 100 tall.
local standIn
local function StandIn()
	if standIn then return standIn end
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetFrameStrata("DIALOG")
	local fill = f:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(0.05, 0.05, 0.08, 0.85)
	for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local edge = f:CreateTexture(nil, "BORDER")
		edge:SetColorTexture(1, 0.82, 0, 1)
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		if side[1] == "TOPLEFT" and side[2] == "BOTTOMLEFT" or side[1] == "TOPRIGHT" then edge:SetWidth(2) else edge:SetHeight(2) end
	end
	local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("CENTER")
	text:SetText("game's roll frame (stand-in)")
	standIn = f
	return f
end

-- Frames a roll spot shouldn't cover, when shown.
local AROUND = { "PlayerFrame", "TargetFrame", "FocusFrame", "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer",
	"MinimapCluster", "BuffFrame", "DebuffFrame", "ObjectiveTrackerFrame", "QuestWatchFrame", "ChatFrame1",
	"UIWidgetTopCenterContainerFrame", "PersonalResourceDisplayFrame" }

-- The game's roll frame (the stand-in) and Roll Vision's test drops at a
-- Popup location, Drag windows on: shot and judged.
local function LookAt(r, place, box)
	r:Set("rollPlace", place)
	box:SetHeight(box.reservedSize or 100) -- (one roll: the game's own height for it)
	box:Show()
	local first = _G.GroupLootFrame1
	local w, h = first and first:GetWidth() or 0, first and first:GetHeight() or 0
	local f = StandIn()
	f:SetScale(box:GetEffectiveScale() / UIParent:GetEffectiveScale())
	f:SetSize(w > 0 and w or 243, h > 0 and h or 84)
	f:ClearAllPoints()
	f:SetPoint("CENTER", box, "BOTTOM", 0, (box.reservedSize or 100) * 0.5)
	f:Show()
	r:Keep("lookStandIn", true)
	ns.rollFramesStandIn = f -- (Roll Vision places by it as by a real roll frame: RollFramesBox)
	ns.TestRollWindow(true)
	r:Sleep(0.8) -- (our panel follows the holder a frame later)
	local window = _G.CinematicRolls
	local wl, wr, wb, wt = Rect(window)
	local sl, sr, sb, st = Rect(f)
	r:Fields("look " .. place, {
		holder = function() return RectText(box) end,
		holderPoints = function() return Points(box) end,
		standIn = function() return RectText(f) end,
		rollVision = function() return RectText(window) end,
		screen = function() return ("%s x %s"):format(R(UIParent:GetWidth()), R(UIParent:GetHeight())) end,
	})
	r:Shot(("Look: the game's roll frame (gold, stand-in) and Roll Vision, Popup location %s"):format(place))
	-- (The holder on Cinematic's own spot, unless a dropped one is read.)
	local own = ns.ROLLS_SPOT
	local dropped = ns.Setting("dragPanels") and ns.PanelSpot and ns.PanelSpot("GroupLootContainer")
	if own and not dropped then
		local bl, br, _, bt = Rect(box)
		local wantX, wantTop = UIParent:GetWidth() * own.x, UIParent:GetHeight() * (1 - own.top)
		r:Verdict(bl and math.abs((bl + br) / 2 - wantX) < 2 and math.abs(bt - wantTop) < 2,
			("%s: the holder's top centre %s, %s; Cinematic's spot %s, %s"):format(place, R(bl and (bl + br) / 2), R(bt), R(wantX), R(wantTop)))
	end
	-- (Judged with both up, then closed.)
	local W, H = UIParent:GetWidth(), UIParent:GetHeight()
	local covered = {}
	for _, name in ipairs(AROUND) do
		local other = _G[name]
		if type(other) == "table" and other.IsVisible and ns.Flag(other:IsVisible()) then
			local ol, orr, ob, ot = Rect(other)
			for _, rect in ipairs({ { sl, sr, sb, st }, { wl, wr, wb, wt } }) do
				local l, rr, b, t = rect[1], rect[2], rect[3], rect[4]
				if ol and l and l < orr - 1 and rr > ol + 1 and b < ot - 1 and t > ob + 1 then
					covered[#covered + 1] = ("%s %s"):format(name, RectText(other))
					break
				end
			end
		end
	end
	if ns.CloseRollWindow then ns.CloseRollWindow() end
	ns.rollFramesStandIn = nil
	f:Hide()
	box:SetHeight(1)
	box:Hide()
	if not (wl and sl) then return r:Fail(place .. ": no rect for the stand-in or Roll Vision") end
	local left, right, bottom, top = math.min(sl, wl), math.max(sr, wr), math.min(sb, wb), math.max(st, wt)
	r:Verdict(left >= -0.5 and right <= W + 0.5 and bottom >= -0.5 and top <= H + 0.5,
		("%s: both on the screen (%s-%s x %s-%s)"):format(place, R(left), R(right), R(bottom), R(top)))
	local barsTop = BarsTopUnder(left, right)
	r:Verdict(not barsTop or bottom >= barsTop - 0.5, ("%s: their bottom %s, the bars' top under them %s"):format(place, R(bottom), R(barsTop)))
	-- (Your character: the screen's middle fifth, across and down.)
	local mid = left < W * 0.6 and right > W * 0.4 and bottom < H * 0.6 and top > H * 0.4
	r:Verdict(not mid, ("%s: clear of the screen's middle (where your character stands)"):format(place))
	r:Log(("%s: shown frames they cover: %s"):format(place, #covered > 0 and table.concat(covered, ", ") or "none"))
	if place == "right" then
		r:Verdict(#covered == 0, "right (the new default): covers none of the game's frames around it")
	end
end

-- Roll Vision's top panel's dock button (RollWindow.lua DockButton), found
-- among its panels: the one shown.
local function DockButtonShown(window)
	for _, card in ipairs({ window:GetChildren() }) do
		if card.dock and card:IsShown() and card.dock:IsShown() then return card.dock, card end
	end
end

-- The dock step: Right, the stand-in up, the button clicked to Detach, then
-- to Dock; each state shot and judged.
local function DockClicks(r, box)
	r:Set("rollWindow", true)
	r:Set("rollPlace", "right")
	r:Set("rollSpot", ns.db and ns.db.rollSpot) -- (Detach writes it: put back after)
	box:SetHeight(box.reservedSize or 100)
	box:Show()
	local first = _G.GroupLootFrame1
	local f = StandIn()
	f:SetScale(box:GetEffectiveScale() / UIParent:GetEffectiveScale())
	f:SetSize(first and first:GetWidth() > 0 and first:GetWidth() or 243, first and first:GetHeight() > 0 and first:GetHeight() or 84)
	f:ClearAllPoints()
	f:SetPoint("CENTER", box, "BOTTOM", 0, (box.reservedSize or 100) * 0.5)
	f:Show()
	r:Keep("lookStandIn", true)
	ns.rollFramesStandIn = f
	ns.TestRollWindow(true)
	r:Sleep(0.8)
	local window = _G.CinematicRolls
	-- (not "window and DockButtonShown(window)": "and" keeps only the first value)
	local dock, card
	if window then dock, card = DockButtonShown(window) end
	local function Done()
		if ns.CloseRollWindow then ns.CloseRollWindow() end
		ns.rollFramesStandIn = nil
		f:Hide()
		box:SetHeight(1)
		box:Hide()
	end
	if not dock then
		Done()
		return r:Fail("no dock button shown on Roll Vision's top panel")
	end
	local _, sr, _, st = Rect(f)
	local function State(label)
		local wl, _, _, wt = Rect(window)
		r:Fields(label, {
			rollPlace = function() return tostring(ns.db.rollPlace) end,
			docked = function() return tostring(dock.docked) end,
			window = function() return RectText(window) end,
			button = function() return RectText(dock) end,
			itemRightGap = function()
				-- (a FontString has no GetEffectiveScale: its panel's)
				local ir = card.item:GetRight()
				ir = type(ir) == "number" and ir * card:GetEffectiveScale() / UIParent:GetEffectiveScale()
				local bl = Rect(dock)
				return ir and bl and R(bl - ir)
			end,
		})
		return wl, wt
	end
	-- Docked (Right): beside the stand-in, the button says Detach.
	local wl, wt = State("docked")
	r:Verdict(dock.docked == true and wl and math.abs(wl - (sr + 8)) < 3 and math.abs(wt - st) < 3,
		("docked: Roll Vision's left %s beside the roll frame's right %s, tops %s / %s"):format(R(wl), R(sr), R(wt), R(st)))
	r:Shot("Roll Vision's top panel: the dock button (Detach), left of its x", { behind = card, pad = 12 })
	-- Detach: Separate, kept where it was.
	dock:Click()
	r:Sleep(0.5)
	local dl, dt = State("detached")
	r:Verdict(ns.db.rollPlace == "separate" and dock.docked == false, "Detach: Popup location Separate, the button now says Dock")
	r:Verdict(dl and wl and math.abs(dl - wl) < 1.5 and math.abs(dt - wt) < 1.5,
		("Detach: the window stays put (%s, %s; was %s, %s)"):format(R(dl), R(dt), R(wl), R(wt)))
	r:Verdict(type(ns.db.rollSpot) == "table", "Detach: its spot saved (rollSpot)")
	r:Shot("Detached: the dock button (Dock)", { behind = card, pad = 12 })
	-- Dock again: Right, beside the roll frame.
	dock:Click()
	r:Sleep(0.5)
	local bl, bt = State("docked again")
	r:Verdict(ns.db.rollPlace == "right" and dock.docked == true, "Dock: Popup location Right, the button says Detach again")
	r:Verdict(bl and math.abs(bl - (sr + 8)) < 3 and math.abs(bt - st) < 3,
		("Dock: back beside the roll frame (%s, %s)"):format(R(bl), R(bt)))
	r:Shot("Docked again: Roll Vision beside the game's roll frame (stand-in)")
	Done()
end

ns.TestKit.Define({
	name = "rollspot",
	key = "rollSpotTest",
	title = "Roll frame spot",
	about = "where the game's roll frames come up and who put them there (the game's layout or Cinematic's Drag windows spot)",
	files = { "QoL/CenterPanels.lua", "Visions/RollWindow.lua" },
	gamepad = false, -- (the gamepad UI lists rolls in its own list: forever.gamepad.roll-list)
	-- (Stopped mid look step: the stand-in off and the holder back to the
	-- game's empty height, unless a real roll's up.)
	putBack = function(extra)
		if not extra.lookStandIn then return nil end
		ns.rollFramesStandIn = nil
		if standIn then standIn:Hide() end
		local box = GroupLootContainer
		if box and not (_G.GroupLootFrame1 and _G.GroupLootFrame1:IsShown()) then
			box:SetHeight(1)
			box:Hide()
		end
		if ns.CloseRollWindow then ns.CloseRollWindow() end
		return "roll stand-in hidden"
	end,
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
				local own = ns.ROLLS_SPOT or { x = 0.25, top = 0.12 }
				wantLeft = UIParent:GetWidth() * own.x - (width or 0) / 2
				wantTop = UIParent:GetHeight() * (1 - own.top)
				r:Log(("no saved spot: Cinematic's own (%s across, %s down)"):format(tostring(own.x), tostring(own.top)))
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
		-- (2026-12-11, the user: loot to roll on is hard to get, so a run they
		-- can watch: the new top-left spot with Roll Vision beside it, and the
		-- old Down for a side by side.)
		{ key = "look", title = "what you see: the roll frame and Roll Vision (Down, then Right)", handsOff = true, seconds = 6,
			run = function(r)
			local box = GroupLootContainer
			if not box then return r:Skip("no GroupLootContainer on this client") end
			if not ns.TestRollWindow then return r:Skip("Roll Vision isn't loaded (loadVisions)") end
			if InCombatLockdown() then
				r:WaitFor("Waiting for the fight to end (hands off)", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			if ns.Flag(box:IsShown()) then
				return r:Skip("a roll is up: not touching the game's roll frames")
			end
			-- (q4da6: Drag windows read off with dragPanels true saved: a switch
			-- over it was off. Each logged as saved, then all on for the look:
			-- Drag windows is under Quality of life's page switch, handleQuality.)
			local db = ns.db or {}
			r:Fields("gates before", {
				handleQuality = function() return tostring(db.handleQuality) end,
				centerPanels = function() return tostring(db.centerPanels) end,
				dragPanels = function() return tostring(db.dragPanels) end,
				dragPanelsAsRead = function() return tostring(ns.Setting("dragPanels")) end,
				qolLoaded = function() return tostring(ns.ModuleLoaded and ns.ModuleLoaded("qol")) end,
			})
			-- (qdbc6: Quality of Life left out, so Drag windows read off. Since
			-- then Roll Vision on puts the rolls top-left itself (ns.RollsTopLeft):
			-- the switches left as they are, the player's own path.)
			r:Set("rollWindow", true)
			r:Log(("Roll Vision places the rolls: %s; Drag windows as read: %s"):format(
				tostring(ns.RollsTopLeft and ns.RollsTopLeft()), tostring(ns.Setting("dragPanels"))))
			if not (ns.RollsTopLeft and ns.RollsTopLeft()) then
				return r:Fail("Roll Vision reads off with rollWindow on (a switch over it: outside CineMode?)")
			end
			local spot = ns.Setting("dragPanels") and ns.PanelSpot and ns.PanelSpot("GroupLootContainer")
			r:Log(spot and ("your dropped spot is used, not the default: %s %s %s %s"):format(tostring(spot[1]), tostring(spot[2]), R(spot[3]), R(spot[4]))
				or "no dropped spot: Cinematic's own")
			LookAt(r, "down", box)
			LookAt(r, "right", box)
		end },
		-- (2026-12-11, the user: dock / detach buttons on Roll Vision. Clicked
		-- by the step: the button's own OnClick, both ways.)
		{ key = "dock", title = "Roll Vision's dock button: Detach, then Dock", handsOff = true, seconds = 5,
			run = function(r)
			local box = GroupLootContainer
			if not box then return r:Skip("no GroupLootContainer on this client") end
			if not ns.TestRollWindow then return r:Skip("Roll Vision isn't loaded (loadVisions)") end
			if InCombatLockdown() then
				r:WaitFor("Waiting for the fight to end (hands off)", { handsOff = true, check = function() return not InCombatLockdown() end })
			end
			if ns.Flag(box:IsShown()) then
				return r:Skip("a roll is up: not touching the game's roll frames")
			end
			DockClicks(r, box)
		end },
		-- (2026-12-27, a player's wish: need / greed / pass on Roll Vision's own
		-- cards, the game's roll frames out of sight. Does the game take the calls
		-- from us? Asked with a roll that doesn't exist, so nothing is rolled on.)
		{ key = "takeover", title = "may Cinematic roll for you: the game's roll calls, with a made-up roll", handsOff = true, seconds = 4,
			run = function(r)
			local active = _G.GetActiveLootRollIDs and _G.GetActiveLootRollIDs() or {}
			if #active > 0 then return r:Skip("a real roll is up: not touching it") end
			local FAKE = 990001
			local caught = {}
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
			watch:RegisterEvent("ADDON_ACTION_BLOCKED")
			watch:SetScript("OnEvent", function(_, event, addon, fn)
				caught[#caught + 1] = ("%s %s %s"):format(event, tostring(addon), tostring(fn))
			end)
			r:Log("in a fight: " .. tostring(InCombatLockdown()))
			for _, call in ipairs({ { "RollOnLoot", FAKE, 0 }, { "ConfirmLootRoll", FAKE, 0 }, { "GetLootRollItemInfo", FAKE },
				{ "GetLootRollItemLink", FAKE }, { "GetLootRollTimeLeft", FAKE } }) do
				local fn = _G[call[1]]
				if type(fn) ~= "function" then
					r:Fail(call[1] .. " is not on this client")
				else
					local before = #caught
					local ok, answer = pcall(fn, call[2], call[3])
					r:Sleep(0.3)
					r:Log(("%s: ran %s, answer %s"):format(call[1], tostring(ok), tostring(answer)))
					r:Verdict(#caught == before, ("the game lets us call %s%s"):format(call[1],
						#caught > before and (" (" .. caught[#caught] .. ")") or ""))
				end
			end
			-- (Out of sight: see-through and no mouse, so they come back at once.)
			for i = 1, 4 do
				local frame = _G["GroupLootFrame" .. i]
				if not frame then
					r:Fail("no GroupLootFrame" .. i)
				else
					local before, alpha, mouse = #caught, frame:GetAlpha(), frame:IsMouseEnabled()
					r:Log(("GroupLootFrame%d: protected %s, alpha %s, mouse %s, Need button %s"):format(i,
						tostring(frame:IsProtected()), tostring(alpha), tostring(mouse),
						tostring(frame.LootButtonContainer and frame.LootButtonContainer.NeedButton ~= nil)))
					frame:SetAlpha(0)
					frame:EnableMouse(false)
					local hidden = frame:GetAlpha() == 0 and not frame:IsMouseEnabled()
					frame:SetAlpha(alpha)
					frame:EnableMouse(mouse)
					r:Verdict(hidden and #caught == before, ("GroupLootFrame%d can be put out of sight"):format(i))
				end
			end
			watch:UnregisterAllEvents()
			for _, line in ipairs(caught) do r:Log("caught: " .. line) end
		end },
	},
})
