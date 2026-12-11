-- /cine debug healauras: can Heal Vision hide a healthy member's raid-style
-- frame and still leave its debuffs and dispel glow at full? (The user,
-- 2026-11-23: hiding the frame is great, hiding a cleansable debuff is bad.)
-- The idea (Visions/HealVisionFrames.lua's KeepAuras): fade the member's
-- parts instead of the whole frame; the aura icons and the dispel glow are
-- forbidden or drawn by the game (rules forever.dispeloverlay.forbidden,
-- forever.compactpartyframe.no-aura-icons), out of our reach, so they keep
-- the frame's full alpha. One run, A/B:
--   1 group   waits for a group with raid-style frames (a follower dungeon
--             works), a shot of the game's own frames (Heal Vision off),
--             turns Heal Vision on here with healthy members hidden
--             fully (opacity 0), checks it picked the members up
--   2 whole   today's way (the frame faded whole): each member's frame,
--             parts and auras logged, a screenshot
--   3 parts   the page's tick (Unit Frames tab: Debuffs, Show while hidden)
--             found, clear of everything, a shot, clicked on; then no
--             member faded whole, the frame itself left
--             at the game's alpha (1, or its range dimming), its parts
--             faded; every child and region logged forbidden or reached,
--             faded or not, its effective alpha; a screenshot
--   4 fight   pull a mob (or Skip step): the same in a fight (auras secret,
--             debuffs likelier), two screenshots
-- Settings put back at the end (a /reload too). Into
-- CinematicDB.healAurasTestLog. Dev copy only.
local _, ns = ...

local SETTLE = 2 -- seconds for a Scan and an Update to follow a setting

local ROLES = { "TANK", "HEALER", "DAMAGER" }
local HIDE = { healVisionMinAlpha = 0, healVisionTankAlpha = 0, healVisionHealerAlpha = 0, healVisionPetAlpha = 0,
	healVisionTankBelow = 0.95, healVisionTargetAlpha = 0 }
local SETTINGS = { "handleHealVision", "healVision", "healVisionKeepAuras" }
for key in pairs(HIDE) do SETTINGS[#SETTINGS + 1] = key end
for _, role in ipairs(ROLES) do SETTINGS[#SETTINGS + 1] = "healVisionOwn_" .. role end
for _, key in pairs(ns.HEAL_VISION_TABS or {}) do SETTINGS[#SETTINGS + 1] = key end

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) == true end
local function Show(value)
	if Secret(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function Ask(object, method)
	if not (object and object[method]) then return "-" end
	local ok, value = pcall(object[method], object)
	return ok and Show(value) or "error"
end
local function Reached(object) return ns.Reachable(object) and true or false end

-- The frames the members are in: raid-style party, else the raid's.
local function Holder()
	for _, name in ipairs({ "CompactPartyFrame", "CompactRaidFrameContainer" }) do
		local holder = _G[name]
		if holder and Reached(holder) then
			local ok, shown = pcall(holder.IsVisible, holder)
			if ok and not Secret(shown) and shown then return holder, name end
		end
	end
end

local function Members()
	local list = {}
	for frame, member in pairs(ns.HealVisionMembers and ns.HealVisionMembers() or {}) do
		local name = Ask(frame, "GetName")
		if name == "nil" then name = Ask(frame, "GetDebugName") end -- (retail's PartyFrame members have none)
		list[#list + 1] = { frame = frame, member = member, name = name }
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

-- A member's auras out of combat (in a fight the reads error: logged so).
local function AuraCount(unit, filter)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return "no api" end
	local n = 0
	for i = 1, 40 do
		local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
		if not ok then return "error (secret)" end
		if Secret(data) then return "secret" end
		if type(data) ~= "table" then break end
		n = n + 1
	end
	return n
end

-- Each member: its frame, how it's faded, its auras, every part reached or not.
local function LogMembers(r, label, deep)
	local list = Members()
	r:Log(("%s: %d member frame(s)"):format(label, #list))
	local whole, keptUp = 0, 0
	for _, entry in ipairs(list) do
		local frame, member = entry.frame, entry.member
		if member.whole then whole = whole + 1 end
		-- (Secret: the game's own range dimming set it, retail run 1: still the
		-- game's, not ours. Only a plain one below 0.5 is a frame we faded.)
		local okAlpha, alpha = pcall(frame.GetAlpha, frame)
		if okAlpha and (Secret(alpha) or (type(alpha) == "number" and alpha >= 0.5)) then keptUp = keptUp + 1 end
		r:Fields(entry.name, {
			unit = function() return member.unit end,
			whole = function() return member.whole and true or false end,
			ours = function() return member.alpha end,
			frameAlpha = function() return frame:GetAlpha() end,
			effective = function() return frame:GetEffectiveAlpha() end,
			parts = function() return #member.parts end,
			health = function() return UnitHealthPercent and UnitHealthPercent(member.unit) end,
			inRange = function() return UnitInRange(member.unit) end,
			buffs = function() return AuraCount(member.unit, "HELPFUL") end,
			debuffs = function() return AuraCount(member.unit, "HARMFUL") end,
			dispellable = function() return AuraCount(member.unit, "HARMFUL|RAID") end,
		})
		if deep then
			local faded = {}
			for _, part in ipairs(member.parts) do faded[part] = true end
			local auras = ns.HealVisionAuraParts(frame)
			-- The aura fields as the game names them, reachable or not.
			for _, key in ipairs({ "debuffFrames", "dispelDebuffFrames", "buffFrames", "DispelOverlay",
				"CenterDefensiveBuff", "PrivateAuraAnchors" }) do
				local value = rawget(frame, key)
				local text = type(value)
				if type(value) == "table" and not value.GetObjectType then
					local n, open = 0, 0
					for _, icon in pairs(value) do
						n = n + 1
						if type(icon) == "table" and Reached(icon) then open = open + 1 end
					end
					text = ("list of %d, %d reachable"):format(n, open)
				elseif type(value) == "table" then
					text = Reached(value) and "reachable" or "forbidden"
				end
				r:Log(("    %s.%s: %s"):format(entry.name, key, text))
			end
			local function Line(object, kind)
				local reached = Reached(object)
				local what = reached and Ask(object, "GetObjectType") or "?"
				local field = auras[object] and (" aura:" .. auras[object]) or ""
				r:Log(("    %s %s %s%s: %s, %s, alpha %s, effective %s, ignores parent %s"):format(entry.name, kind,
					reached and (Ask(object, "GetDebugName")) or "forbidden", field, what,
					faded[object] and "FADED" or "left", reached and Ask(object, "GetAlpha") or "?",
					reached and Ask(object, "GetEffectiveAlpha") or "?",
					reached and Ask(object, "IsIgnoringParentAlpha") or "?"))
			end
			local okRegions, regions = pcall(function() return { frame:GetRegions() } end)
			for _, region in ipairs(okRegions and regions or {}) do Line(region, "region") end
			local okChildren, children = pcall(function() return { frame:GetChildren() } end)
			for _, child in ipairs(okChildren and children or {}) do Line(child, "child") end
		end
	end
	return list, whole, keptUp
end

-- A settings control by its setting's key, under root.
local function FindKey(root, key)
	local function Walk(frame, depth)
		if depth > 30 then return nil end
		if frame.settingKey == key then return frame end
		local ok, children = pcall(function() return { frame:GetChildren() } end)
		for _, child in ipairs(ok and children or {}) do
			if Reached(child) then
				local hit = Walk(child, depth + 1)
				if hit then return hit end
			end
		end
	end
	return Walk(root, 0)
end

local function Apply(r)
	if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end
	r:Sleep(SETTLE)
end

local function Shot(r, label)
	local holder = Holder()
	r:Shot(label, holder and { behind = holder } or nil)
end

ns.TestKit.Define({
	name = "healauras",
	key = "healAurasTest",
	title = "Heal Vision: keep auras shown",
	about = "Heal Vision fading raid frames by parts so debuff icons and the dispel glow stay at full",
	needs = "A group with raid-style frames (a follower dungeon) and a mob to pull",
	settings = SETTINGS,
	cvars = { "useCompactPartyFrames", "raidFramesDisplayDebuffs", "raidFramesDisplayOnlyDispellableDebuffs" },
	context = function()
		local holder, name = Holder()
		return ("raid-style frames %s, group %s raid %s, role %s, visions loaded %s"):format(
			holder and name or "none shown", tostring(IsInGroup()), tostring(IsInRaid()),
			tostring(ns.PlayerRole and ns.PlayerRole()), tostring(ns.ApplyHealVisionFrames ~= nil))
	end,
	putBack = function(extra)
		if extra.rule ~= nil and ns.db then
			ns.db.frameRules = ns.db.frameRules or {}
			ns.db.frameRules.healVision = extra.rule ~= "<nil>" and extra.rule or nil
		end
		if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end
		return "Unit Frames row's rule put back, Heal Vision applied again"
	end,
	steps = {
		{ key = "group", title = "a group with raid-style frames", run = function(r)
			if not ns.ApplyHealVisionFrames then
				r:Fail("Visions isn't loaded (left out on the Profiles page?): nothing to test")
				return
			end
			if not Holder() then
				r:WaitFor("Join a group with raid-style party frames (a follower dungeon works)",
					{ check = function() return Holder() and true end })
			end
			-- The game's own look first (Heal Vision off): which icons it
			-- draws at all, so one missing later is ours, not its filter
			-- (run 1: no buff icons on hidden members, unknown if drawn).
			r:Set("handleHealVision", false)
			Apply(r)
			Shot(r, "the game's own: Heal Vision off, every icon the game draws")
			r:Set("handleHealVision", true)
			r:Set("healVision", true) -- (its row's Always)
			-- (Its row's rule decides over the ticks: "(dungeon or raid) and not
			-- dead" to start with. Anywhere for the run, put back after.)
			ns.db.frameRules = ns.db.frameRules or {}
			r:Keep("rule", ns.db.frameRules.healVision)
			ns.db.frameRules.healVision = "not dead"
			r:Log("Unit Frames row's rule for the run: not dead")
			for _, key in pairs(ns.HEAL_VISION_TABS) do
				if key ~= ns.HEAL_VISION_TABS.PLATES then r:Set(key, true) end
			end
			for _, role in ipairs(ROLES) do r:Set("healVisionOwn_" .. role, false) end
			for key, value in pairs(HIDE) do r:Set(key, value) end
			r:Set("healVisionKeepAuras", false)
			Apply(r)
			r:Probe("ns.HealVisionHere", ns.HealVisionHere, ns.db)
			local list, whole = LogMembers(r, "picked up")
			r:Verdict(#list > 0, #list .. " member frame(s) under Heal Vision")
			r:Verdict(whole > 0, whole .. " faded whole (raid-style), today's way")
		end },
		{ key = "whole", title = "today's way: the frame faded whole", run = function(r)
			LogMembers(r, "whole", true)
			Shot(r, "faded whole: healthy members gone, their auras too")
		end },
		{ key = "parts", title = "Debuffs: Show while hidden, ticked on the page", run = function(r)
			-- The tick on the Heal Vision page's Unit Frames tab (Default
			-- settings): on the page, clear of everything, and its click turns
			-- it on (as shown: Tools/tests rule test-menu-as-shown).
			r:Set("healVisionKeepAuras", false)
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			ns.OpenOptions("Heal Vision")
			r:Sleep(0.8)
			local canvas = ns.settingsCanvases and ns.settingsCanvases["Heal Vision"]
			local check = canvas and FindKey(canvas, "healVisionKeepAuras")
			if check and check:IsVisible() then
				local hits = r:Overlaps(check, check:GetParent())
				r:Verdict(#hits == 0, "the tick overlaps nothing: " .. (#hits > 0 and table.concat(hits, ", ") or "clear"))
				r:Verdict(not check:GetChecked(), "unticked to start (the test set it off, to click it on)")
				-- (Scrolled to it first: run 2's shot showed the page's top, the
				-- tick below Dead, out of sight.)
				local scroll = canvas.scroll
				local child = scroll and scroll.GetScrollChild and scroll:GetScrollChild()
				if child and child.GetTop and child:GetTop() and check:GetTop() then
					local range = tonumber(scroll:GetVerticalScrollRange()) or 0
					local at = math.max(0, math.min(range, child:GetTop() - check:GetTop() - 200))
					scroll:SetVerticalScroll(at)
					r:Log(("scrolled to %.0f of %.0f for the tick"):format(at, range))
					r:Sleep(0.3)
				end
				r:Shot("the Unit Frames tab: Debuffs, Show while hidden, under Ready check", { behind = check })
				if scroll and scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
				check:Click()
				r:Sleep(0.3)
				r:Verdict(ns.db.healVisionKeepAuras == true, "its click ticks it: " .. tostring(ns.db.healVisionKeepAuras))
			else
				r:Fail(("the tick isn't shown on the page (found %s): set here instead"):format(tostring(check ~= nil)))
				r:Set("healVisionKeepAuras", true)
			end
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			Apply(r)
			local list, whole, keptUp = LogMembers(r, "parts", true)
			r:Verdict(#list > 0 and whole == 0, ("%d of %d faded whole (0 wanted)"):format(whole, #list))
			r:Verdict(#list > 0 and keptUp == #list,
				("%d of %d frames left at the game's alpha (0.5 or more, or secret: its range dimming)"):format(keptUp, #list))
			Shot(r, "faded by parts: auras and dispel glow should stay on hidden members")
		end },
		{ key = "fight", title = "in a fight", run = function(r)
			if not InCombatLockdown() then
				r:WaitFor("Pull a mob (or Skip step): the frames in a fight", { events = { "PLAYER_REGEN_DISABLED" } })
			end
			r:Sleep(SETTLE)
			local list, whole = LogMembers(r, "fight")
			r:Verdict(#list > 0 and whole == 0, ("in a fight %d of %d faded whole (0 wanted)"):format(whole, #list))
			Shot(r, "in a fight, first")
			r:Sleep(3)
			LogMembers(r, "fight, later", true)
			Shot(r, "in a fight, a few seconds on")
		end },
	},
})

-- /cine debug hvpreview: the Heal Vision page's preview (HealVisionFrames.lua's
-- ns.MakeHealVisionPreview, 2026-12-11, the user: "helps people understand
-- it better"). Runs itself, nothing to do:
--   1 curve   the preview's curve (ns.HealVisionCurveAt) against the game's own
--             (C_CurveUtil, Evaluate) on the same points: lines, fade ranges,
--             opacities and healths across the board (PASS/FAIL)
--   2 page    Settings at Heal Vision: the preview shown above the tabs,
--             overlapping nothing, the tabs under it, a shot
--   3 rules   health set by hand, paused: each member's opacity as Rule goes
--             (below the line shown, fading, hidden; tanks at 100%; your
--             target; dead, offline, far away), on the tile too (PASS/FAIL)
--   4 role    the Tank tab with its own line: the preview goes by the tab
--             picked, Default's again after (PASS/FAIL)
--   5 plates  the Nameplates tab: its plates, the dead hidden, your target
--             shown, a shot (PASS/FAIL)
--   6 point   the Tanks row watched is the page's own; taken as pointed at,
--             both tanks outlined, no one else, the words about tanks, a shot
--   7 scroll  scrolled down: the preview still in sight, a shot
--   8 cost    100 ticks timed, memory before and after (logged, PASS under 0.2 ms)
-- Settings put back at the end. Into CinematicDB.hvPreviewTestLog. Dev copy only.
local PREVIEW_SETTINGS = { healVisionShowBelow = 0.8, healVisionMinAlpha = 0.25, healVisionFadeRange = 0.1,
	healVisionTankBelow = 1, healVisionTankAlpha = 0.25, healVisionHealerBelow = 0.7, healVisionHealerAlpha = 0.25,
	healVisionPetBelow = 0.35, healVisionPetAlpha = 0.25, healVisionTargetAlpha = 1, healVisionMouseoverAlpha = 0,
	healVisionDeadAlpha = 0.25, healVisionOfflineAlpha = 0.3, healVisionFarAlpha = 0.4, healVisionOwn_TANK = false,
	healVisionShowBelow_TANK = 0.5, healVisionPlateGroupBelow = 0.7, healVisionPlateGroupAlpha = 0,
	healVisionPlateOthersBelow = 0.5, healVisionPlateOthersAlpha = 0, healVisionPlatePetBelow = 0.35,
	healVisionPlatePetAlpha = 0, healVisionPlatesShow = "plates" }
local previewKeys = {}
for key in pairs(PREVIEW_SETTINGS) do previewKeys[#previewKeys + 1] = key end
table.sort(previewKeys)

local function Page() return ns.healVisionPage end
local function Preview() return ns.healVisionPage and ns.healVisionPage.preview end
-- A member's opacity on the preview against the one wanted (paused, drawn again first).
local function Expect(r, i, want, what)
	local preview = Preview()
	local alpha, state = preview:Look(i)
	local tile = preview:Tile(i)
	local shown = tile and tile:GetAlpha() or -1
	local name = preview:Members()[i][1]
	r:Verdict(alpha and math.abs(alpha - want) < 0.01 and math.abs(shown - want) < 0.01,
		("%s (%s): %.2f %s, tile %.2f, %.2f wanted"):format(name, what, alpha or -1, tostring(state), shown, want))
end
local function SetHealth(r, list)
	local preview = Preview()
	preview:Pause(true)
	for i, value in pairs(list) do preview:SetHealth(i, value) end
	preview:Refresh()
	r:Sleep(0.15)
end
-- (The page open, on its first tabs, for a step run alone: run q9722 ran
-- "scroll" alone, the page shut, and failed "no preview". The settings set
-- the same as the page step's.)
local function Opened(r)
	local preview = Preview()
	if preview and preview:IsVisible() then return preview end
	for key, value in pairs(PREVIEW_SETTINGS) do r:Set(key, value) end
	ns.OpenOptions("Heal Vision")
	r:Sleep(1)
	local page = Page()
	if page then
		page.topTabs[1]:Click()
		page.roleTabs[1]:Click()
	end
	r:Log("the page opened for this step (run alone)")
	return Preview()
end

local function ScrollTo(r, at)
	local canvas = Page() and Page().canvas
	local scroll = canvas and canvas.scroll
	if not scroll then return end
	local range = tonumber(scroll:GetVerticalScrollRange()) or 0
	scroll:SetVerticalScroll(math.max(0, math.min(range, at)))
	r:Log(("scrolled to %.0f of %.0f"):format(math.min(range, at), range))
end

ns.TestKit.Define({
	name = "hvpreview",
	key = "hvPreviewTest",
	title = "Heal Vision: the page's preview",
	about = "the Heal Vision page's preview: its curve against the game's, each rule, role tab, plates, pointing, scroll, cost",
	needs = "nothing: anywhere, out of a fight",
	gamepad = false,
	settings = previewKeys,
	steps = {
		{ key = "curve", title = "our curve against the game's", handsOff = true, run = function(r)
			if not (ns.HealVisionCurveAt and ns.HealVisionCurvePoints) then
				return r:Fail("no ns.HealVisionCurveAt (Visions not loaded?)")
			end
			local okMake = C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType
			if not okMake then return r:Skip("no C_CurveUtil.CreateCurve on this client") end
			local okProbe, probe = r:Probe("C_CurveUtil.CreateCurve", C_CurveUtil.CreateCurve)
			if not (okProbe and probe and probe.Evaluate) then return r:Fail("the game's curve has no Evaluate") end
			local checked, off, worst = 0, 0, ""
			for _, below in ipairs({ 0, 0.35, 0.5, 0.7, 0.8, 0.95, 0.999, 1 }) do
				for _, range in ipairs({ 0, 0.05, 0.1, 0.3 }) do
					for _, hidden in ipairs({ 0, 0.25, 0.6 }) do
						local curve = C_CurveUtil.CreateCurve()
						local smooth, x1, y1, x2, y2, x3, y3 = ns.HealVisionCurvePoints(below, range, 1, hidden)
						curve:SetType(smooth and Enum.LuaCurveType.Linear or Enum.LuaCurveType.Step)
						curve:AddPoint(x1, y1)
						if x2 then curve:AddPoint(x2, y2) end
						if x3 then curve:AddPoint(x3, y3) end
						for h = 0.013, 1, 0.05 do
							local game = curve:Evaluate(h)
							local ours = ns.HealVisionCurveAt(h, below, range, hidden)
							checked = checked + 1
							if math.abs(game - ours) > 0.002 then
								off = off + 1
								if off <= 5 then
									worst = worst .. ("[line %.3f range %.2f hidden %.2f health %.3f: game %.3f ours %.3f] ")
										:format(below, range, hidden, h, game, ours)
								end
							end
						end
						-- (At full health too: the frames' 100% case.)
						checked = checked + 1
						if math.abs(curve:Evaluate(1) - ns.HealVisionCurveAt(1, below, range, hidden)) > 0.002 then off = off + 1 end
					end
				end
			end
			r:Verdict(off == 0, ("%d of %d points differ from the game's curve %s"):format(off, checked, worst))
		end },
		{ key = "page", title = "the preview on the page", handsOff = true, run = function(r)
			for key, value in pairs(PREVIEW_SETTINGS) do r:Set(key, value) end
			ns.TestKit.CloseSettings()
			ns.OpenOptions("Heal Vision")
			r:Sleep(1)
			local page, preview = Page(), Preview()
			if not (page and preview) then return r:Fail("no preview on the page (ns.healVisionPage " .. tostring(page) .. ")") end
			page.topTabs[1]:Click()
			page.roleTabs[1]:Click()
			ScrollTo(r, 0)
			r:Sleep(0.5)
			r:Verdict(preview:IsVisible(), "the preview shows")
			r:Log(("preview %.0f x %.0f, top %s"):format(preview:GetWidth(), preview:GetHeight(), tostring(preview:GetTop())))
			local hits = r:Overlaps(preview, page.canvas)
			r:Verdict(#hits == 0, "the preview overlaps nothing: " .. (#hits > 0 and table.concat(hits, ", ") or "clear"))
			local tabTop, bottom = page.topTabs[1]:GetTop(), preview:GetBottom()
			r:Verdict(tabTop and bottom and tabTop <= bottom - 4,
				("the tabs under it: tab top %s, preview bottom %s"):format(tostring(tabTop), tostring(bottom)))
			r:Shot("Heal Vision page: the preview over the tabs", { behind = SettingsPanel })
		end },
		{ key = "rules", title = "each rule's opacity", handsOff = true, run = function(r)
			local preview = Opened(r)
			if not preview then return r:Fail("no preview") end
			for key, value in pairs(PREVIEW_SETTINGS) do r:Set(key, value) end
			SetHealth(r, { [1] = 1, [2] = 0.6, [3] = 1, [4] = 0.7, [5] = 0.85, [7] = 0.9, [8] = 0.95, [11] = 0.3, [13] = 1 })
			Expect(r, 4, 1, "damage at 70%, line 80%: shown")
			Expect(r, 5, 0.625, "damage at 85%: halfway through the 10% fade range")
			Expect(r, 8, 0.25, "damage at 95%: hidden at 25%")
			Expect(r, 1, 1, "tank, tanks at 100%: always shown")
			Expect(r, 2, 1, "healer at 60%, line 70%: shown")
			Expect(r, 7, 0.25, "healer at 90%: hidden")
			Expect(r, 11, 1, "pet at 30%, line 35%: shown")
			Expect(r, 3, 1, "your target at full health, target 100%: shown")
			Expect(r, 12, 0.25, "dead: the Dead opacity")
			Expect(r, 14, 0.3, "offline: the Offline opacity")
			Expect(r, 13, 0.4, "far away: the Far away opacity")
			r:Set("healVisionFarAlpha", 1)
			r:Set("healVisionTargetAlpha", 0.5)
			preview:Refresh()
			r:Sleep(0.15)
			Expect(r, 13, 0.25, "far away at 100%: by their health instead (full: hidden)")
			Expect(r, 3, 0.5, "your target, target 50%: hidden no fainter than 50%")
			local shown, fading, hidden = preview:Counts()
			r:Verdict(shown + fading + hidden == 15, ("counts: %d shown, %d fading, %d hidden"):format(shown, fading, hidden))
			r:Log("words: " .. tostring(preview.say:GetText()) .. " | " .. tostring(preview.counts:GetText()))
		end },
		{ key = "role", title = "the role tab picked", handsOff = true, run = function(r)
			local preview = Opened(r)
			local page = Page()
			if not preview then return r:Fail("no preview") end
			r:Set("healVisionOwn_TANK", true)
			r:Set("healVisionShowBelow_TANK", 0.5)
			page.roleTabs[2]:Click()
			SetHealth(r, { [4] = 0.7 })
			Expect(r, 4, 0.25, "Tank tab, its own line 50%: damage at 70% hidden")
			page.roleTabs[1]:Click()
			preview:Refresh()
			r:Sleep(0.15)
			Expect(r, 4, 1, "Default tab again, line 80%: shown")
		end },
		{ key = "plates", title = "the Nameplates tab", handsOff = true, run = function(r)
			local preview = Opened(r)
			local page = Page()
			if not preview then return r:Fail("no preview") end
			page.topTabs[2]:Click()
			r:Sleep(0.3)
			r:Verdict(#preview:Members() == 7, ("the plates shown: %d (7 wanted)"):format(#preview:Members()))
			SetHealth(r, { [1] = 0.6, [2] = 1, [3] = 1, [4] = 0.45, [5] = 0.95, [6] = 0.3 })
			Expect(r, 1, 1, "group member at 60%, line 70%: shown")
			Expect(r, 3, 0, "group member at full health: hidden")
			Expect(r, 2, 1, "your target's plate: always shown")
			Expect(r, 7, 0, "the dead's plate: hidden")
			Expect(r, 4, 1, "another player at 45%, line 50%: shown")
			Expect(r, 5, 0, "another player at 95%: hidden")
			Expect(r, 6, 1, "pet at 30%, line 35%: shown")
			r:Shot("Nameplates tab: the plates preview", { behind = SettingsPanel })
			page.topTabs[1]:Click()
			r:Sleep(0.3)
		end },
		-- (Hands off since run 2: in qfb85 the test box sat over the Tanks row, the
		-- user skipped it. The row watched is checked to be the page's Tanks row,
		-- then taken as pointed at: what the mouse does there is IsMouseOver.)
		{ key = "point", title = "the Tanks row pointed at", handsOff = true, run = function(r)
			local preview = Opened(r)
			if not preview then return r:Fail("no preview") end
			preview:Pause(false)
			local row = preview:WatchedRow("tank")
			local label
			for _, region in ipairs(row and { row:GetRegions() } or {}) do
				if region.GetText and region:GetText() then label = region:GetText() end
			end
			r:Verdict(row and row:IsVisible() and label and label:find(ns.L["Tanks"], 1, true) ~= nil,
				"the row watched for tanks is the page's Tanks row: " .. tostring(label))
			preview:ForcePoint("tank")
			r:Sleep(0.3)
			local function Outlined(i) return preview:Tile(i).edges[1]:IsShown() end
			r:Verdict(Outlined(1) and Outlined(6), "both tanks outlined (Varian, Darion)")
			local others = 0
			for i = 1, 15 do if i ~= 1 and i ~= 6 and Outlined(i) then others = others + 1 end end
			r:Verdict(others == 0, others .. " others outlined (0 wanted)")
			local words = tostring(preview.say:GetText())
			r:Verdict(words:find(ns.L["Tanks"], 1, true) ~= nil, "the words: " .. words)
			r:Shot("pointing at the Tanks row: tanks outlined", { behind = SettingsPanel })
			preview:ForcePoint(nil)
		end },
		{ key = "scroll", title = "scrolled down", handsOff = true, run = function(r)
			local preview = Opened(r)
			if not preview then return r:Fail("no preview") end
			local canvas = Page() and Page().canvas
			local range = canvas and canvas.scroll and canvas.scroll:GetVerticalScrollRange()
			ScrollTo(r, 500)
			r:Sleep(0.8)
			-- (Run 3 (qf733): the pin is made, but the hub's room over the page is
			-- 44 px: 0.06 of the preview, under the 0.1 it holds at, on every
			-- Style page too. Since 2026-12-11 it's held under the hub's top line,
			-- over the page's view (StylePages.lua's PinSpot): a PASS now, the same
			-- checks as every Style page's (ns.DevPinHeld, Dev/StyleStudioTest.lua).)
			local pin = preview.pin
			r:Verdict(not ns.StylePopout or pin ~= nil, "the Style pin made for the preview")
			if not (pin and ns.DevPinHeld) then return end
			local hubTop, viewTop = pin.hub:GetTop(), pin.scroll:GetTop()
			r:Log(("room over the page %s px"):format(tostring(hubTop and viewTop and hubTop - viewTop)))
			ns.DevPinHeld(r, preview, "Heal Vision")
			r:Shot("scrolled down: the preview held under the path bar", { behind = SettingsPanel })
			ScrollTo(r, 0)
			if ns.DevPinSettled then ns.DevPinSettled(r) else r:Sleep(0.5) end
			ns.DevPinBack(r, preview, "Heal Vision", range)
		end },
		-- (Run 3: why no pin in qfb85 and qe400 (pin nil both times, the
		-- Hide/Show fix didn't change it). Every condition StylePages.lua's
		-- PinParts and UpdateSticky ask, logged, and a Style page's preview
		-- (Bubble Style) the same way, A/B.)
		{ key = "pinprobe", title = "why the pin didn't hold: its conditions", handsOff = true, run = function(r)
			local function Chain(frame, label)
				local each, depth, hub, scroll = frame, 0, nil, nil
				while each and depth < 25 do
					local kind = each.GetObjectType and each:GetObjectType() or "?"
					if kind == "ScrollFrame" and not scroll then scroll = each end
					if each.hubSearch and not hub then hub = each end
					r:Log(("%s parent %d: %s %s visible %s hubSearch %s"):format(label, depth, kind,
						tostring(each.GetName and each:GetName()), tostring(each.IsVisible and each:IsVisible()),
						tostring(each.hubSearch ~= nil)))
					if each == UIParent then break end
					each = each.GetParent and each:GetParent()
					depth = depth + 1
				end
				return hub, scroll
			end
			local function Listed(preview)
				for _, each in ipairs(ns.STYLE_PREVIEWS or {}) do if each == preview then return true end end
				return false
			end
			local function Probe(preview, label)
				local hub, scroll = Chain(preview, label)
				r:Log(("%s: stackSpot %s, pin %s, popButton %s, in STYLE_PREVIEWS %s"):format(label,
					tostring(preview.stackSpot ~= nil), tostring(preview.pin ~= nil), tostring(preview.popButton ~= nil),
					tostring(Listed(preview))))
				if hub and scroll then
					local viewTop, hubTop, hubLeft = scroll:GetTop(), hub:GetTop(), hub:GetLeft()
					local searchLeft = hub.hubSearch:GetLeft()
					r:Log(("%s: hub top %s, view top %s, room above %s, hub left %s, search left %s (shown %s), preview %.0fx%.0f")
						:format(label, tostring(hubTop), tostring(viewTop),
						tostring(hubTop and viewTop and hubTop - viewTop), tostring(hubLeft), tostring(searchLeft),
						tostring(hub.hubSearch:IsShown()), preview:GetWidth(), preview:GetHeight()))
				end
				return scroll
			end
			ns.OpenOptions("Heal Vision")
			r:Sleep(0.8)
			local preview = Preview()
			if not preview then return r:Fail("no preview") end
			local scroll = Probe(preview, "heal")
			preview:Hide()
			preview:Show()
			r:Sleep(0.3)
			r:Log("heal after Hide/Show now: pin " .. tostring(preview.pin ~= nil))
			if scroll then
				scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
				r:Sleep(0.8)
				local pin = preview.pin
				r:Log(("heal scrolled to the bottom: pin %s, on %s, target %s"):format(tostring(pin ~= nil),
					tostring(pin and pin.on), tostring(pin and pin.target)))
				r:Shot("heal scrolled to the bottom (probe)", { behind = SettingsPanel })
				scroll:SetVerticalScroll(0)
			end
			ns.OpenOptions("Bubble Style")
			r:Sleep(0.8)
			local bubble
			for _, each in ipairs(ns.STYLE_PREVIEWS or {}) do
				if each:IsVisible() then bubble = each end
			end
			if not bubble then return r:Log("Bubble Style: no Style preview visible") end
			local bubbleScroll = Probe(bubble, "bubble")
			if bubbleScroll then
				bubbleScroll:SetVerticalScroll(bubbleScroll:GetVerticalScrollRange())
				r:Sleep(0.8)
				local pin = bubble.pin
				r:Log(("bubble scrolled to the bottom: pin %s, on %s, target %s"):format(tostring(pin ~= nil),
					tostring(pin and pin.on), tostring(pin and pin.target)))
				r:Shot("Bubble Style scrolled to the bottom (probe)", { behind = SettingsPanel })
				bubbleScroll:SetVerticalScroll(0)
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "cost", title = "its cost", handsOff = true, run = function(r)
			local preview = Opened(r)
			if not preview then return r:Fail("no preview") end
			preview:Pause(false)
			local tick = preview:GetScript("OnUpdate")
			local before = collectgarbage("count")
			local start = debugprofilestop()
			for _ = 1, 100 do tick(preview, 0.11) end
			local ms = (debugprofilestop() - start) / 100
			local kb = collectgarbage("count") - before
			r:Log(("100 ticks (a read every 5th): %.3f ms a tick, %.1f KB made (%.0f bytes a tick)"):format(ms, kb, kb * 1024 / 100))
			r:Verdict(ms < 0.2, ("%.3f ms a tick (under 0.2 wanted)"):format(ms))
			ns.TestKit.CloseSettings()
		end },
	},
})
