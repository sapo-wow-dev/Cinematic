-- Cinematic: FlareUI, a whole-UI suite (one addon, a module per part). It
-- swaps the game's unit frames, buffs, quest tracker, party and raid frames
-- and XP bar for its own, which fade with the frames they stand in for and
-- follow the same rows on the Standard Frames page. It keeps the game's
-- action bars, minimap and damage meter, skinned. Its boss frames and data
-- bar, with no game frame to follow, get rows on the Advanced Frames page.
--
-- It sets alphas itself: its unit frames' fade-out (out of combat with no
-- target) and its quest items' are its own frames, so they're hooked; its
-- Show choices (Mouseover, Combat...) set the game's action bars, bag bar and
-- micro menu, and its damage meter fade the game's meter: followed. The
-- game's TargetFrame it keeps up, invisible, in the Gamepad UI is left alone.
-- Its minimap and tooltip looks each get an Addon Conflicts row against our
-- Style pages. Its minimap edge icons (durability, group finder eye, vehicle
-- exit) copy the minimap's alpha themselves, so they fade with the Minimap
-- row with nothing from us. Its windows, popups and hidden helpers are listed
-- in Tools/offline/addon-frames/FlareUI.txt.
local _, ns = ...
local L = ns.L

-- Advanced Frames rows: its frames with no game frame to follow.
table.insert(ns.ADDON_FRAMES, {
	key = "flareBoss", addon = "FlareUI",
	label = "FlareUI Boss Frames", short = "FlareUI bosses",
	about = L["its boss frames"],
	names = { "FlareUI_Boss" },
	hookAlpha = true,
})
-- Its row of icons for your class's missing buffs, out of fights (off in its
-- options to start with). It fades the row in and out itself: hooked.
table.insert(ns.ADDON_FRAMES, {
	key = "flareReminders", addon = "FlareUI",
	label = "FlareUI Buff Reminders", short = "FlareUI reminders",
	about = L["its icons for your missing buffs"],
	names = { "FlareUI_BuffReminders" },
	hookAlpha = true,
})
-- What you loot, floating up beside your character (off in its options to
-- start with).
table.insert(ns.ADDON_FRAMES, {
	key = "flareLootFeed", addon = "FlareUI",
	label = "FlareUI Loot Feed", short = "FlareUI loot feed",
	about = L["what you loot, beside your character"],
	names = { "FlareUI_LootFeed" },
})
-- Its data bar (7.4.8, off in its options to start with): micro menu, zone,
-- clock, bags, gold and more in one bar across the screen. No one game frame
-- it stands in for, so a row of its own. Its fader steps its alpha, and moving
-- its items sets it to full: hooked. (Its click areas: ReadyBarClicks below.)
table.insert(ns.ADDON_FRAMES, {
	key = "flareDataBar", addon = "FlareUI",
	label = "FlareUI Data Bar", short = "FlareUI data bar",
	about = L["its bar with the time, your bags, gold and more"],
	names = { "FlareUI_DataBar" },
	hookAlpha = true,
})

-- Its frames standing in for the game's, by Standard Frames row: the row,
-- the fade group, and the frames. (Its health bar under your character is
-- the personal health bar; its power, druid mana and combo points the
-- personal resource bar.)
local ROWS = {
	{ "player", "player", "FlareUI_UF_Player", "FlareUI_Totems" },
	{ "petframe", "player", "FlareUI_UF_Pet" },
	{ "target", "target", "FlareUI_UF_Target" },
	{ "tot", "target", "FlareUI_UF_TargetOfTarget" },
	{ "focus", "target", "FlareUI_UF_Focus", "FlareUI_UF_TargetOfFocus" },
	{ "castbar", "castbar", "FlareUI_UF_PlayerCastBar" },
	{ "prd", "prd", "FlareUI_Resource_health" },
	{ "prdpower", "prdpower", "FlareUI_Resource_power", "FlareUI_Resource_mana", "FlareUI_Resource_combo" },
	{ "swing", "swing", "FlareUI_Resource_swingMain", "FlareUI_Resource_swingOff", "FlareUI_Resource_swingRanged" },
	{ "buffs", "buffs", "FlareUI_Buffs", "FlareUI_Debuffs" },
	{ "quests", "quests", "FlareUI_ObjectiveTracker" },
	{ "party", "party", "FlareUI_Party" },
	{ "xp", "bars", "FlareUI_XPBar" },
	-- (The panel its minimap's buttons are gathered into.)
	{ "minimap", "minimap", "FlareUI_MinimapBag" },
	-- In battlegrounds: its flag carrier tiles, in place of the game's.
	{ "flags", "flags", "FlareUI_FlagCarriers" },
	-- The box it draws behind the game's event boxes at the top of the screen.
	{ "topcenter", "topcenter", "FlareUI_BattlegroundObjectivesBox" },
	-- Its own action bars 1-8 and gryphons (7.3.4: bars of its own, the game's
	-- parked under a hidden parent): each with the game's bar it stands for.
	-- Only the game's faded before, so in CineMode its bars stayed up, out of
	-- combat too (the user, 2026-12-10; run q76af: bars 1-3 at 1.00, ours
	-- not on them). Their buttons are named as the game's are
	-- (FlareUI_ActionBar1Button1...), so the empty slots hover by name.
	{ "mainbar", "bars", "FlareUI_ActionBar1" },
	{ "bottomleft", "bars", "FlareUI_ActionBar2" },
	{ "bottomright", "bars", "FlareUI_ActionBar3" },
	{ "right1", "sidebars", "FlareUI_ActionBar4" },
	{ "right2", "sidebars", "FlareUI_ActionBar5" },
	{ "bar6", "bars", "FlareUI_ActionBar6" },
	{ "bar7", "bars", "FlareUI_ActionBar7" },
	{ "bar8", "bars", "FlareUI_ActionBar8" },
	{ "art", "barart", "FlareUI_GryphonLeft", "FlareUI_GryphonRight" },
	-- Its small bars beside them (ActionBarsSmall.lua: the game's buttons
	-- moved into frames of its own, the game's bars parked), missed above:
	-- the stance bar stayed up in CineMode (the user, 2026-12-10). The
	-- possess bar has no row of ours (the game's fades with the bars group
	-- only), so the same here.
	{ "stance", "bars", "FlareUI_StanceBar" },
	{ "pet", "bars", "FlareUI_PetBar" },
	{ "totems", "totems", "FlareUI_TotemBar" },
	{ false, "bars", "FlareUI_PossessBar" },
}

-- The game's frames its Show choices and damage meter fade.
local FOLLOWED = {
	"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
	"MultiBar5", "MultiBar6", "MultiBar7", "PetActionBar", "StanceBar", "BagsBar", "MicroMenuContainer",
	"DamageMeter",
}

-- In the Gamepad UI it can't park the game's TargetFrame (the gamepad's
-- target menu opens on it and closes if it's hidden), so it keeps it shown,
-- at alpha 0, events off and mouse off, over its own target frame. We used to
-- fade it with the Target row like any game frame: each time the row came
-- back, it was put back to full, a frozen copy of the game's target frame
-- drawn over FlareUI's ("super glitchy", a player's report 2026-11-23). So
-- once it's kept that way, it's left alone and back at 0. (Without the
-- Gamepad UI it's hidden for good: nothing to do.)
local keptTarget = false
local function LeaveKeptTargetAlone()
	local frame = _G.TargetFrame
	if keptTarget or not frame or not rawget(frame, "FlareUI_Hidden") or not ns.Flag(frame:IsShown()) then
		return
	end
	keptTarget = true
	-- (Letting go puts it back to the alpha it had when first faded: 1.)
	ns.LeaveAlone({ "TargetFrame" })
	ns.SetFrameAlpha(frame, 0)
end
ns.FlareKeptTarget = function() return keptTarget end -- (Dev/FlareUISupportTest.lua)

-- Its buffs or debuffs, the mouse inside their holder: true near a shown icon
-- (within the buffs' hover pad), false with icons shown but none near, nil
-- with none to read (its container missing or none shown: the holder's rect
-- then, as before). Asked only with the mouse inside the holder.
-- (Its icons kept per container, listed again only when its child count
-- changes: one pass a look. Till 2026-12-10 select(i, ...) over GetChildren's
-- returns, a pass per icon: a full Max Buffs grid's 40 made 1600 steps a frame.
-- Checkup 2026-12-10. Garbage: a list per container per count change.)
local kidsOf = setmetatable({}, { __mode = "k" })
local function AuraNear(padX, padY, kids)
	local seen
	for i = 1, kids.n do
		local icon = kids[i]
		local ok, shown = pcall(icon.IsVisible, icon)
		if ok and ns.Flag(shown) then
			local okOver, over = pcall(icon.IsMouseOver, icon, padY, -padY, -padX, padX)
			if okOver and ns.Flag(over) then return true end
			seen = false
		end
	end
	return seen
end
local function NearShownAura(holder)
	local box = holder.container
	if type(box) ~= "table" or not box.GetChildren then return nil end
	local count = box.GetNumChildren and box:GetNumChildren() or -1
	local kids = kidsOf[box]
	if not kids or kids.count ~= count or count < 0 then
		kids = { box:GetChildren() }
		kids.n, kids.count = #kids, count
		kidsOf[box] = kids
	end
	return AuraNear(ns.db.buffHoverPadX or 20, ns.db.buffHoverPadY or 20, kids)
end

-- While its own quest tracker is on, it keeps the game's at alpha 0 (and at a
-- thousandth of its size outside the Gamepad UI), set on entering the world
-- and after each fight. We faded the game's with the Quests row like any
-- game frame: a quest's progress brought the row up and put it back to full
-- (run q799d 2026-12-10: alpha 0 to 1), the game's tracker drawn over
-- FlareUI's (a player's report, 2.1.49). So once FlareUI's tracker shows,
-- the game's is left alone and back at 0, as the target frame above.
-- (Asked with each scan, as the target frame, and not again once done.)
local keptTracker = false
local function LeaveGameTrackerAlone()
	local ours, game = _G.FlareUI_ObjectiveTracker, _G.ObjectiveTrackerFrame
	if keptTracker or not (ours and game) or not ns.Flag(ours:IsShown()) then
		return
	end
	keptTracker = true
	ns.LeaveAlone({ "ObjectiveTrackerFrame" })
	ns.SetFrameAlpha(game, 0)
end
ns.FlareKeptTracker = function() return keptTracker end -- (Dev/FlareUISupportTest.lua)

-- Its click button (FlareUI.ObjectiveTracker.secureClick: an unnamed secure
-- button on UIParent that it lays over the quest line the mouse enters) takes
-- the mouse, outside its tracker: the hover dropped and the tracker faded under
-- the mouse while its Quests row was on Mouseover (run q1bc2: 16 of 24 samples
-- not hovered, alpha 1.00 to 0.00 in 3 s). It stands in for the tracker, set
-- as it's placed over a line: one table compare per placing, no garbage.
ns.WhenAddonLoads("FlareUI", function()
	local flare = _G.FlareUI
	local ot = type(flare) == "table" and flare.ObjectiveTracker
	if type(ot) == "table" and type(ot.ShowSecureClick) == "function" then
		hooksecurefunc(ot, "ShowSecureClick", function()
			local overlay, tracker = ot.secureClick, _G.FlareUI_ObjectiveTracker
			if overlay and tracker and ns.hoverStandIn[overlay] ~= tracker then
				ns.hoverStandIn[overlay] = tracker
				ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1
			end
		end)
	end
end)

-- Its Nameplates module (FlareUI.Nameplates, on by its own switch, from 7.3):
-- it keeps the game's unit frame hidden on each plate and draws its own plate
-- and names in a holder frame it parents to that game plate. The fade went on
-- the game's frame only, so CineMode never reached them. The holder is found
-- by the plate's unit (Nameplates.byUnit, one lookup), and it sets its alpha
-- itself (range fading), so it's hooked (ns.SetPlateFrameAlpha). Per plate
-- add and fade step, no per-frame work at rest; one hook per holder.
ns.WhenAddonLoads("FlareUI", function()
	local function Holder(plate)
		local flare = _G.FlareUI
		local np = type(flare) == "table" and flare.Nameplates
		if type(np) ~= "table" or np.standDown or type(np.byUnit) ~= "table" then return nil end
		local unit = plate.namePlateUnitToken or plate.unitToken
		if not unit and plate.UnitFrame then unit = plate.UnitFrame.unit end
		if type(unit) ~= "string" or (issecretvalue and issecretvalue(unit)) then return nil end
		local p = np.byUnit[unit]
		if type(p) == "table" and p.gamePlate == plate and type(p.holder) == "table" and ns.Reachable(p.holder) then
			return p.holder
		end
	end
	ns.AddPlateAlpha(function(plate, alpha)
		local holder = Holder(plate)
		if holder then
			ns.SetPlateFrameAlpha(holder, alpha, "FlareUI plate alpha")
		end
	end)
	ns.AddPlateHidden(function(plate)
		return Holder(plate) ~= nil
	end)
	-- Its handler for the new plate runs before ours, but it doesn't always claim the plate then: a crowd
	-- of plates is claimed later (retries, its reclaim pass), after our alpha went to nobody (run qc184:
	-- one plate of two stayed at full opacity in CineMode, our fade nil). So the fade goes on again as
	-- each claim finishes: one lookup per claim, no garbage.
	ns.AfterPlateAdded(function(plate)
		if ns.db and ns.db.enabled then
			ns.RefreshPlateAlpha(plate)
		end
	end)
	local flare = _G.FlareUI
	local np = type(flare) == "table" and flare.Nameplates
	if type(np) == "table" and type(np.Claim) == "function" then
		hooksecurefunc(np, "Claim", function(unit)
			if type(unit) ~= "string" or (issecretvalue and issecretvalue(unit)) then return end
			local plate = C_NamePlate.GetNamePlateForUnit(unit)
			if type(plate) == "table" and ns.Reachable(plate) and ns.db and ns.db.enabled then
				ns.RefreshPlateAlpha(plate)
			end
		end)
	end
end)

-- Its click button over the health bar under your character (7.3.14,
-- ResourceBars.lua: a secure button on UIParent that copies the bar's place,
-- and hides while the bar is faded to nothing). Secure, so it can't be shown
-- in a fight: faded out when one started, the bar came up with no clicks for
-- the whole fight. PLAYER_REGEN_DISABLED comes just before the lock, so it's
-- placed there, as FlareUI places it. Once per fight, no garbage.
local CLICK = "FlareUI_ResourceHealthClick"
local ASKED = { name = "FlareUI_Resource_health", group = "prd" }
-- FlareUI's own Show choices that keep the bar away in a fight.
local NOT_IN_FIGHTS = { never = true, mouseover = true, nocombat = true, ["mouseover,nocombat"] = true }
-- A frame's entry in the frames pass, or nil: not ours to fade.
local function EntryOf(frame)
	for i = 1, #ns.managed do
		if ns.managed[i].frame == frame then return ns.managed[i] end
	end
end
-- Whether the bar comes up in the fight that's starting.
local function HealthUpInFight(bar)
	local visibility = type(_G.FlareUI) == "table" and _G.FlareUI.Visibility
	if type(visibility) == "table" and visibility.GetShow and NOT_IN_FIGHTS[visibility:GetShow("rb_health")] then
		return false
	end
	-- (Its row's key, or a key group's: over all the rest.)
	local entry = EntryOf(bar)
	local forced = entry and ns.FrameForced(entry)
	if forced then return forced == "show" end
	if not ns.IsCineModeOn() or not ns.StaysInCombat() or ns.IsCombatShowOn("prd") then return true end
	return ns.KeepYourFrameUp ~= nil and ns.KeepYourFrameUp("prdWhenNotFull", ASKED, false, true) or false
end
local function ReadyHealthClick()
	local bar, button = _G.FlareUI_Resource_health, _G[CLICK]
	if not (bar and button and ns.db) or InCombatLockdown() or not ns.IsFaded(bar) then return end
	if not ns.Flag(bar:IsVisible()) then return end
	if HealthUpInFight(bar) then
		local left, bottom, width, height = bar:GetRect()
		if not left or width <= 0 then return end
		local scale = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
		button:SetFrameLevel(bar:GetFrameLevel() + 8)
		button:ClearAllPoints()
		button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
		button:SetSize(width * scale, height * scale)
		button:Show()
	else
		-- (Not coming up: a button left on, the game drawing the faded bar from
		-- your secret health, would take clicks over nothing all fight.)
		local alpha = bar:GetEffectiveAlpha()
		if (issecretvalue and issecretvalue(alpha)) or alpha <= 0 then
			button:Hide()
		end
	end
end

-- The data bar's click areas (FlareUIDataBarClick1, 2...: secure buttons on
-- UIParent over its cells). Out of a fight FlareUI hides them itself once the
-- bar is under 5%, ours counted; in one they're up as its own Show says, so a
-- bar we keep hidden took clicks, unseen, all fight (B308). Their clicks go off
-- at PLAYER_REGEN_DISABLED, just before the lock, and come back as it ends. A
-- bar the mouse brings up mid-fight has none till then: they can't be changed.
-- Once at a fight's start and end, a few buttons, no garbage.
local BAR_ROW = "addon:flareDataBar"
local barClicksOff = 0 -- (how many, from the first)
-- Whether the bar is on the screen in the fight that's starting.
local function BarUpInFight(bar)
	local entry = EntryOf(bar)
	if not entry then return true end -- (not ours to fade)
	local forced = ns.FrameForced(entry)
	if forced then return forced == "show" end
	if not ns.IsCineModeOn() or not ns.StaysInCombat() or ns.ExitRowOn() then return true end
	-- (Opacity while hidden: its faint look still takes clicks, as every frame's.)
	return (entry.hiddenFloor or ns.RowOnNow(BAR_ROW)) and true or false
end
local function ReadyBarClicks(event)
	if InCombatLockdown() then return end
	if event == "PLAYER_REGEN_ENABLED" then
		for i = 1, barClicksOff do _G["FlareUIDataBarClick" .. i]:SetMouseClickEnabled(true) end
		barClicksOff = 0
		return
	end
	local bar = _G.FlareUI_DataBar
	if not (bar and ns.db) or barClicksOff > 0 or not _G.FlareUIDataBarClick1 or BarUpInFight(bar) then return end
	while _G["FlareUIDataBarClick" .. (barClicksOff + 1)] do
		barClicksOff = barClicksOff + 1
		_G["FlareUIDataBarClick" .. barClicksOff]:SetMouseClickEnabled(false)
	end
end

-- Its writes to the game's frames, followed as it makes them. Till 2026-12-28 every own-alpha frame (~90) was
-- checked every frame instead, and the update tick could never sleep. Four places write:
--   its fader (Visibility.lua, one frame for every element): hooked after each run. `fading` says it wrote,
--     a group with no `settled` which; only those frames are looked at.
--   Visibility:Refresh (a setting, a login): any of them. Every followed frame once.
--   Chat:SetChatFrameAlpha: one window a call.
--   the damage meter's own fade, a frame we can't reach: it asks DamageMeter.FadeSpeed before each step, so
--     the meter is checked every frame for as long as it does.
-- And in the Gamepad UI the chat isn't written but held by a looping animation (FadeBlizzard), which no
-- hook sees: those windows are checked every frame while one plays.
-- ns.perfOld.flareSync: every frame checked, as before. Fix card
-- Tools/audits/2026-12-28-flareui-own-alpha-on-its-fades.md.
-- Cost: at rest one hook call per run of its loop (nothing when that sleeps), no garbage.
local FollowWrites
do
	local OLD = "flareSync"
	local EVEN = 0.005 -- (its own: closer than this, a fade is done)
	local hurried = setmetatable({}, { __mode = "k" }) -- a member of its fader -> its own Show Speed

	local function Old() return ns.perfOld ~= nil and ns.perfOld[OLD] ~= nil and ns.perfOld[OLD] ~= false end

	-- Its Show Speeds back, on every frame we no longer hold (all: on every one).
	local function GiveSpeedsBack(all)
		for data, fadeIn in pairs(hurried) do
			local _, held = ns.SyncFrameAlpha(data.frame)
			if all or not held then
				data.fadeIn = fadeIn
				hurried[data] = nil
			end
		end
	end

	-- One member after a step. True: at the alpha its group is going to. Second: we hold it lower.
	-- It steps from the alpha it reads back, ours in it, so a bar we hide and it wants shown never arrived:
	-- its loop ran every frame for as long as CineMode hid the bar, and its own alpha was taken for that one
	-- step (0.08), so with an opacity while hidden the bar was all but gone, and faint as it came back. Such
	-- a bar goes to its alpha at once, its Show Speed 0 till we let go.
	local function Arrived(data, shows)
		local frame = data.frame
		local target = shows and (data.maxAlpha or 1) or data.minAlpha
		local value, held = ns.SyncFrameAlpha(frame)
		if data.apply then
			value, held = data.value, false -- (it keeps these itself)
		elseif frame.FlareUI_FadeAlpha then
			value, held = frame.FlareUI_FadeAlpha, false
		elseif not value then
			value = frame:GetAlpha()
		end
		if type(value) ~= "number" or (issecretvalue and issecretvalue(value)) or type(target) ~= "number" then return false end
		if math.abs(value - target) <= EVEN then return true, held end
		if held and target > value then
			if hurried[data] == nil then hurried[data] = data.fadeIn or 0 end
			data.fadeIn = 0
			ns.SetOwnAlpha(frame, target) -- (it writes it itself on its next run, with all that goes with it)
		end
		return false, held
	end

	-- A group gone to hidden while we hold its bar at 0: it reads our 0, finds it there already and writes
	-- nothing, so the alpha we knew it to want stayed full, and the bar flashed as we let go, till its look a
	-- second later (B300). Asked once each time a group settles, 5 to 20 times a second at most, no garbage.
	local down = {}
	local function SettledDown(fader)
		for name in pairs(down) do
			if fader.settled[name] ~= false then down[name] = nil end
		end
		for name, shown in pairs(fader.settled) do
			if shown == false and not down[name] then
				down[name] = true
				local members = fader.groups[name]
				for i = 1, members and #members or 0 do
					local data = members[i]
					if not data.external and not data.apply and not data.frame.FlareUI_FadeAlpha and type(data.minAlpha) == "number" then
						local own, held = ns.SyncFrameAlpha(data.frame)
						if held and own > data.minAlpha + EVEN then ns.SetOwnAlpha(data.frame, data.minAlpha) end
					end
				end
			end
		end
	end

	local function AfterFader(fader)
		if Old() then
			if next(hurried) then GiveSpeedsBack(true) end
			return
		end
		if fader.updateTimer == 0 then SettledDown(fader) end
		-- (updateTimer 0: it has just looked at its conditions, 5 to 20 times a second.)
		if fader.updateTimer == 0 and next(hurried) then GiveSpeedsBack(false) end
		if not fader.fading then return end
		local busy = false
		for name, members in pairs(fader.groups) do
			if fader.settled[name] == nil then
				local shows = fader.shows[name]
				local arrived, holding = true, false
				for i = 1, #members do
					local data = members[i]
					if not data.external then
						local there, held = Arrived(data, shows)
						arrived = arrived and there
						holding = holding or held
					end
				end
				-- (Only a group we hold: any other finds it has arrived itself, on its next run.)
				if arrived and holding then fader.settled[name] = shows else busy = true end
			end
		end
		if not busy then fader.fading = false end
	end

	-- What's checked every frame, while it has to be: the damage meter in a fade, the Gamepad UI's chat.
	local watch, meterFrames, padRegions = nil, 0, {}
	local function OnWatch(self)
		if Old() then return end
		if meterFrames > 0 then
			meterFrames = meterFrames - 1
			if _G.DamageMeter then ns.SyncFrameAlpha(_G.DamageMeter) end
		end
		for region in pairs(padRegions) do ns.SyncFrameAlpha(region) end
		if meterFrames == 0 and not next(padRegions) then self:Hide() end
	end
	-- (Two frames: its fade can step after ours looked, the last one is seen on the next.)
	local function MeterFades()
		meterFrames = 2
		watch:Show()
	end
	local meterHooked = false
	-- (The meter shown at its Faded Opacity: written just before, with no fade. Asked with each scan till it's made.)
	function ns.FlareWatchMeter()
		local meter = _G.DamageMeter
		if meterHooked or not watch or type(meter) ~= "table" or not meter.HookScript then return end
		meterHooked = true
		meter:HookScript("OnShow", MeterFades)
	end

	-- Its fader is a frame with no name, kept local: found by its fields, one walk over the frames, at login.
	local function FindFader()
		local frame = EnumerateFrames and EnumerateFrames()
		while frame do
			if type(rawget(frame, "UpdateScript")) == "function" and type(rawget(frame, "SafetyTick")) == "function"
				and type(rawget(frame, "groups")) == "table" and type(rawget(frame, "shows")) == "table"
				and type(rawget(frame, "settled")) == "table" and type(rawget(frame, "updateTimer")) == "number"
				and rawget(frame, "fading") ~= nil then
				return frame
			end
			frame = EnumerateFrames(frame)
		end
	end

	-- True once every write is followed; false (nothing hooked) when a part isn't as known.
	function FollowWrites()
		local flare = _G.FlareUI
		if type(flare) ~= "table" then return false end
		local visibility, chat, meter = flare.Visibility, flare.Chat, flare.DamageMeter
		if type(visibility) ~= "table" or type(visibility.Refresh) ~= "function"
			or type(chat) ~= "table" or type(chat.SetChatFrameAlpha) ~= "function"
			or type(meter) ~= "table" or type(meter.FadeSpeed) ~= "function" or type(meter.SetChatTabAlpha) ~= "function"
			or type(flare.FadeBlizzard) ~= "function" then
			return false
		end
		local ok, fader = pcall(FindFader)
		-- (Its loop already going: it keeps the unhooked function. Its modules start at PLAYER_LOGIN, after this.)
		if not ok or not fader or fader:GetScript("OnUpdate") then return false end
		watch = ns.TimedFrame("Support/FlareUI.lua")
		watch:Hide()
		watch:SetScript("OnUpdate", OnWatch)
		ns.TimedHook("Support/FlareUI.lua", fader, "UpdateScript", AfterFader)
		ns.TimedHook("Support/FlareUI.lua", visibility, "Refresh", function()
			wipe(hurried) -- (its members are new ones now, with their own speeds)
			if not Old() then ns.SyncOwnAlphas() end
		end)
		ns.TimedHook("Support/FlareUI.lua", chat, "SetChatFrameAlpha", function(_, window)
			if window and not Old() then ns.SyncFrameAlpha(window) end
		end)
		ns.TimedHook("Support/FlareUI.lua", meter, "FadeSpeed", MeterFades)
		ns.TimedHook("Support/FlareUI.lua", meter, "SetChatTabAlpha", MeterFades)
		ns.TimedHook("Support/FlareUI.lua", flare, "FadeBlizzard", function(region, alpha)
			if not region then return end
			padRegions[region] = alpha ~= nil or nil
			if alpha ~= nil then watch:Show() end
		end)
		ns.syncOldFlag = OLD
		-- (Dev/FlareSyncTest.lua: its fader, and what's watched every frame now.)
		function ns.FlareSyncState()
			local pads = 0
			for _ in pairs(padRegions) do pads = pads + 1 end
			return fader, watch:IsShown(), pads
		end
		return true
	end
end

ns.WhenAddonLoads("FlareUI", function()
	local fight = ns.TimedFrame("Support/FlareUI.lua")
	fight:RegisterEvent("PLAYER_REGEN_DISABLED")
	fight:RegisterEvent("PLAYER_REGEN_ENABLED")
	fight:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_DISABLED" then ReadyHealthClick() end
		ReadyBarClicks(event)
	end)
	ns.FadeWithRows(ROWS)
	ns.AddPartyStandIn("FlareUI", function() return _G.FlareUI_Party ~= nil end)
	ns.AddRaidStandIn("FlareUI", function() return _G.FlareUI_Raid ~= nil end)
	-- Kept up by the Health & Resources page like the game's frames (Show
	-- below, Opacity while hidden...): before, its player frame stayed faded
	-- after a fall or a fight, as only its HUD row's ticks counted.
	ns.AddPortraitFrame("FlareUI_UF_Player")
	ns.AddPetFrame("FlareUI_UF_Pet")
	ns.AddPortraitFrame("FlareUI_Resource_health", true)
	ns.AddPortraitFrame("FlareUI_Resource_power", true)
	ns.AddPortraitFrame("FlareUI_Resource_mana", true)
	-- Its XP bar stops taking the mouse when faded below 5% (its own SetAlpha
	-- hook), so the mouse never lands on it: hovered by its rect instead.
	ns.HOVER_BY_RECT.FlareUI_XPBar = true
	ns.HOVER_BY_RECT.FlareUI_DataBar = true -- (its cells the same, and it has no mouse itself)
	-- Its buffs and debuffs: icons the game's flow container draws, never under
	-- the mouse as far as the game says while faded (run qd39c 2026-12-10: the
	-- mouse on them 13 s, the world under it), so the Buffs hover group never
	-- came up. Hovered by their rect too.
	ns.HOVER_BY_RECT.FlareUI_Buffs = true
	ns.HOVER_BY_RECT.FlareUI_Debuffs = true
	-- (Their holder is as big as Max Buffs' whole grid: only near a shown icon
	-- counts, when one can be read. Checkup 2026-12-10.)
	ns.HOVER_ICONS.FlareUI_Buffs = NearShownAura
	ns.HOVER_ICONS.FlareUI_Debuffs = NearShownAura
	-- (A bar set to a Show choice other than Always is stepped towards its
	-- alpha every frame, so it's faded again after each step: FollowWrites.)
	ns.FollowOwnAlpha(FOLLOWED)
	-- Its fade group writes the minimap's alpha too (Visibility.lua:341, from any of its refreshes: a
	-- raid roster change, its unit frames' setup). Only checked by the frames pass, ours came back
	-- 2.3 s late at a reload and 3.4 s late on a roster refresh: the map up blank in FlareUI's black
	-- backing for that long (run qb87a, 2026-12-17). Hooked, ours goes back on in the same call. One
	-- hook per frame, run per write, no garbage.
	ns.FollowOwnAlpha({ "MinimapCluster", "Minimap" }, true)
	-- (Its writes followed as it makes them; if any part of it can't be reached, a newer FlareUI say, every
	-- own-alpha frame checked every frame, with EllesmereUI's subset or not, as before 2026-12-28.)
	if not FollowWrites() then
		ns.syncEveryFrame = true
		ns.syncAllFrames = true
		ns.Log("support", "FlareUI: its fader isn't as known, every frame checked instead")
	end
	-- Its raid frames (the main tanks' apart) fade with the game's, as Players.
	ns.FadeFoundByName("raidplayers", { "FlareUI_Raid", "FlareUI_RaidTanks" })
	ns.AddScanner(function()
		-- (It keeps the TargetFrame at login or, after a /reload in a fight, once
		-- the fight ends: checked with each scan till then.)
		LeaveKeptTargetAlone()
		LeaveGameTrackerAlone()
		ns.FlareWatchMeter()
		-- The mouse on its click button is on the health bar: the button sits
		-- beside the bar, not in it (made at login, after this file loads).
		local click, bar = _G[CLICK], _G.FlareUI_Resource_health
		if click and bar and ns.hoverStandIn[click] ~= bar then
			ns.hoverStandIn[click] = bar
			ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1
		end
		-- Its quest item buttons, numbered as they're made (on UIParent: they're
		-- secure, so not in the tracker).
		local i = 1
		while _G["FlareUI_TrackerItem" .. i] do
			local button = _G["FlareUI_TrackerItem" .. i]
			if not ns.IsFaded(button) then
				ns.AddFoundFrame(button, "quests", true, true)
			end
			i = i + 1
		end
		-- The bar behind its minimap's zone name and clock (unnamed, in the
		-- minimap cluster): the Minimap header row.
		local flare = _G.FlareUI
		local header = type(flare) == "table" and type(flare.Minimap) == "table" and flare.Minimap.Header
		if type(header) == "table" and header.GetAlpha and not ns.IsFaded(header) then
			ns.AddFoundFrame(header, "minimapheader", false, false)
		end
	end)
end)

-- Its own settings, or nil before it's set up (FlareUI's namespace is its
-- global, its AceDB profile in .db).
local function FlareModule(name)
	local flare = _G.FlareUI
	local profile = type(flare) == "table" and type(flare.db) == "table" and flare.db.profile
	local mod = type(profile) == "table" and profile[name]
	return type(mod) == "table" and mod or nil
end

ns.WhenAddonLoads("FlareUI", function()
	-- Its minimap (its Minimap module, off to start with) takes the game's map
	-- and draws its own frame, header and edge icons on it, round or square.
	-- Theirs: the Minimap Style page stands aside; Ours: it's dressed anyway.
	ns.AddConflict({ key = "style:minimap", addon = "FlareUI", label = "Minimap look", group = "style",
		noBoth = true, styleSwitch = "minimapStyle",
		about = "Its minimap: left as FlareUI draws it, or also styled by the Style hub's Minimap page",
		theirs = function()
			local mod = FlareModule("minimap")
			return mod and mod.enabled and true or false
		end,
		ours = function() return ns.StyleOn("minimapStyle") end,
		onPick = function() if ns.RefreshMinimapStyle then ns.RefreshMinimapStyle() end end })
	-- Its action bars (its Action Bars module, off to start with) put a frame of its own on each of the game's buttons
	-- in place of theirs (its Skin Action Bars tick, on in it). Theirs: the Action Bars look stands aside, its opacity
	-- too. Ours: its frames held hidden, while our look draws one of its own.
	-- (Most often it builds bars of its own, the game's parked out of sight: ours can't reach those, so no pick, ours
	-- stands aside, on the stance and pet buttons it keeps too. The pick is for the game's buttons: the Gamepad UI, or
	-- another bar addon beside it. Run q7929, 2026-12-26.)
	local function FlareSkinsBars()
		local mod = FlareModule("actionbars")
		return mod and mod.enabled and mod.flareBorders and true or false
	end
	local function FlareOwnBars()
		local own = _G.FlareUI.OwnBars
		return type(own) == "table" and type(own.Active) == "function" and own.Active() == true
	end
	ns.AddStyleYield("abStyle", function() return FlareSkinsBars() and FlareOwnBars() and "FlareUI" or nil end)
	function ns.ButtonFrameTheirs(button)
		return button.FlareUI_Bordered and FlareSkinsBars() and ns.StyleSwitchYielded("abStyle") ~= nil or false
	end
	ns.AddConflict({ key = "style:actionBars", addon = "FlareUI", label = "Action button look", group = "style",
		noBoth = true, styleSwitch = "abStyle",
		about = "How your action buttons look: the Style hub's Action Bars page, or FlareUI's frames",
		theirs = function() return FlareSkinsBars() and not FlareOwnBars() end,
		ours = function() return ns.StyleOn("abStyle") and ns.ActionBarsOwnFrame ~= nil and ns.ActionBarsOwnFrame() end,
		hide = function() return ns.ActionBarsFrames and ns.ActionBarsFrames("FlareUI_Border") or {} end,
		onPick = function() if ns.RefreshActionBarStyle then ns.RefreshActionBarStyle() end end })
	-- Its tooltips (its Tooltips module, off to start with) color the game's
	-- tooltip border and background.
	ns.AddConflict({ key = "style:tooltip", addon = "FlareUI", label = "Tooltip look", group = "style",
		noBoth = true, styleSwitch = "tooltipStyle",
		about = "How tooltips look: the Interface hub's Tooltip Style page, or FlareUI's tooltips",
		theirs = function()
			local mod = FlareModule("tooltips")
			return mod and mod.enabled and true or false
		end,
		ours = function() return ns.StyleOn("tooltipStyle") end })
	-- Its scrolling combat text (7.3, off to start with): the game's messages
	-- about you in three boxes of its own, the game's CombatText frame hidden.
	-- Text on You copies what that frame draws, and hidden it draws nothing.
	-- Theirs: Text on You stands aside. Ours: its boxes hidden, the game's
	-- frame shown again (at alpha 0) for Text on You to copy
	-- (Style/SelfTextStyle.lua, WakeGame). Only while Text on You does draw:
	-- left to the game's text (its Show in row), FlareUI's boxes stay.
	ns.AddConflict({ key = "style:selftext", addon = "FlareUI", label = "Combat text on you", group = "style",
		noBoth = true, styleSwitch = "selfTextStyle",
		about = "Your combat text: the Style hub's Text on You page, or FlareUI's Scrolling Combat Text",
		theirs = function()
			local mod = FlareModule("tweaks")
			return mod and mod.enabled and mod.scrollingText and true or false
		end,
		ours = function() return ns.SelfTextBy ~= nil and ns.SelfTextBy() ~= "game" end,
		hide = { "FlareUI_ScrollingText_damage", "FlareUI_ScrollingText_healing", "FlareUI_ScrollingText_other" },
		onPick = function() if ns.RefreshSelfTextStyle then ns.RefreshSelfTextStyle() end end })
end)

-- The addon kit (Tools/addon-kit): what differs from the no-addons baseline
-- with FlareUI loaded, and why it's meant.
-- The game frames its own stand in for: parked on its hidden parent, or
-- hidden. Its frames fade with their rows instead (ROWS above).
ns.AddonKitExpect("FlareUI", "frame.buffs", "BuffFrame.*", "its buff bar stands in: the game's parked hidden")
ns.AddonKitExpect("FlareUI", "frame.buffs", "DebuffFrame.*", "its debuff bar stands in: the game's parked hidden")
ns.AddonKitExpect("FlareUI", "touch.BuffFrame", "*", "its buff bar stands in: the game's parked hidden")
ns.AddonKitExpect("FlareUI", "touch.DebuffFrame", "*", "its debuff bar stands in: the game's parked hidden")
ns.AddonKitExpect("FlareUI", "frame.player", "PlayerFrame.*", "its player frame stands in: the game's parked hidden")
ns.AddonKitExpect("FlareUI", "touch.PlayerFrame", "*", "its player frame stands in: the game's parked hidden")
ns.AddonKitExpect("FlareUI", "frame.petframe", "PetFrame.parent", "its pet frame stands in: the game's parked")
ns.AddonKitExpect("FlareUI", "touch.PetFrame", "parent", "its pet frame stands in: the game's parked")
ns.AddonKitExpect("FlareUI", "frame.target", "TargetFrame.parent", "its target frame stands in: the game's parked")
ns.AddonKitExpect("FlareUI", "touch.TargetFrame", "parent", "its target frame stands in: the game's parked")
ns.AddonKitExpect("FlareUI", "frame.focus", "FocusFrame.parent", "its focus frame stands in: the game's parked")
ns.AddonKitExpect("FlareUI", "touch.FocusFrame", "parent", "its focus frame stands in: the game's parked")
ns.AddonKitExpect("FlareUI", "frame.castbar", "PlayerCastingBarFrame.parent", "its cast bar stands in: the game's parked")
ns.AddonKitExpect("FlareUI", "touch.PlayerCastingBarFrame", "parent", "its cast bar stands in: the game's parked")
ns.AddonKitExpect("FlareUI", "frame.totems", "TotemFrame.parent", "the game's totems moved into FlareUI_Totems (Player row)")
ns.AddonKitExpect("FlareUI", "touch.TotemFrame", "parent", "the game's totems moved into FlareUI_Totems (Player row)")
ns.AddonKitExpect("FlareUI", "frame.quests", "ObjectiveTrackerFrame.*", "its quest tracker stands in: the game's hidden")
ns.AddonKitExpect("FlareUI", "touch.ObjectiveTrackerFrame", "*", "its quest tracker stands in: the game's hidden")
ns.AddonKitExpect("FlareUI", "frame.xp", "MainStatusTrackingBarContainer.*", "its XP bar stands in: the game's hidden")
ns.AddonKitExpect("FlareUI", "frame.gamepadxp", "MainStatusTrackingBarContainer.*", "its XP bar stands in: the game's hidden")
ns.AddonKitExpect("FlareUI", "touch.MainStatusTrackingBarContainer", "*", "its XP bar stands in: the game's hidden")
ns.AddonKitExpect("FlareUI", "touch.PartyFrame", "*", "its party frames stand in: the game's parked hidden")
ns.AddonKitExpect("FlareUI", "touch.CompactRaidFrameContainer", "parent", "its raid frames stand in: the game's parked")
ns.AddonKitExpect("FlareUI", "touch.Boss_TargetFrame", "parent", "its boss frames stand in: the game's parked")
ns.AddonKitExpect("FlareUI", "touch.CombatText", "*", "its scrolling combat text stands in, when it's on: the game's hidden")
-- Its chat: the game's tab dock hidden behind tabs of its own (which fade
-- with the chat), and the chat buttons moved onto its own bar (each still on
-- its row).
ns.AddonKitExpect("FlareUI", "frame.chattabs", "GeneralDockManager.alpha", "its own chat tabs: the game's dock at 0")
ns.AddonKitExpect("FlareUI", "touch.GeneralDockManager", "alpha", "its own chat tabs: the game's dock at 0")
ns.AddonKitExpect("FlareUI", "touch.ChatFrame_Tab", "alpha", "its own chat tabs: the game's at 0")
ns.AddonKitExpect("FlareUI", "frame.chatmenu", "ChatFrameMenuButton.parent", "moved onto its chat button bar")
ns.AddonKitExpect("FlareUI", "touch.ChatFrameMenuButton", "parent", "moved onto its chat button bar")
ns.AddonKitExpect("FlareUI", "frame.chatchannels", "ChatFrameChannelButton.parent", "moved onto its chat button bar")
ns.AddonKitExpect("FlareUI", "touch.ChatFrameChannelButton", "parent", "moved onto its chat button bar")
ns.AddonKitExpect("FlareUI", "frame.chatquickjoin", "QuickJoinToastButton.parent", "moved onto its chat button bar")
ns.AddonKitExpect("FlareUI", "touch.QuickJoinToastButton", "parent", "moved onto its chat button bar")
-- Its minimap: the compass ring off, and the game's addon drawer hidden
-- while its minimap bag lists the same entries (ours too).
ns.AddonKitExpect("FlareUI", "touch.MinimapCompassTexture", "*", "its minimap look: the compass ring off")
ns.AddonKitExpect("FlareUI", "touch.AddonCompartmentFrame", "*", "its minimap bag lists the drawer's entries instead")
-- Game functions it post-hooks (hooksecurefunc or AceHook's SecureHook): the
-- function is a new object, and ours still run.
ns.AddonKitExpect("FlareUI", "hook.ChatFrame1.AddMessage", "state", "its post-hook rewriting lines: ours still runs")
ns.AddonKitExpect("FlareUI", "hook.FCF_*", "state", "its post-hooks on the chat windows: ours still run")
ns.AddonKitExpect("FlareUI", "touch.FCF_*", "sameAsLogin", "its post-hooks on the chat windows: ours still run")
ns.AddonKitExpect("FlareUI", "hook.Minimap.SetMaskTexture", "state", "its post-hook keeping its map shape: ours still runs")
ns.AddonKitExpect("FlareUI", "hook.StaticPopup_Show", "state", "its post-hook: ours still runs")
ns.AddonKitExpect("FlareUI", "touch.StaticPopup_Show", "sameAsLogin", "its post-hook: ours still runs")
ns.AddonKitExpect("FlareUI", "hook.UpdateContainerFrameAnchors", "state", "its post-hook placing bags: ours still runs")
ns.AddonKitExpect("FlareUI", "touch.UpdateContainerFrameAnchors", "sameAsLogin", "its post-hook placing bags: ours still runs")
ns.AddonKitExpect("FlareUI", "hook.UpdateUIPanelPositions", "state", "its post-hook placing windows: ours still runs")
ns.AddonKitExpect("FlareUI", "touch.UpdateUIPanelPositions", "sameAsLogin", "its post-hook placing windows: ours still runs")
ns.AddonKitExpect("FlareUI", "touch.GameTooltip_SetDefaultAnchor", "sameAsLogin", "its post-hook placing tooltips: ours still runs")
ns.AddonKitExpect("FlareUI", "touch.PlayerFrame_To*Art", "sameAsLogin", "its post-hooks re-attaching its player extras")
