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

-- Heal Vision on here, healthy members (your target too) hidden fully, faded
-- whole (raid-style). Shared by the group and outline steps.
local function HealOn(r)
	r:Set("handleHealVision", true)
	r:Set("healVision", true) -- (its row's Always)
	-- (Its row's rule decides over the ticks: "(dungeon or raid) and not
	-- dead" to start with. Anywhere for the run, put back after.)
	ns.db.frameRules = ns.db.frameRules or {}
	r:Keep("rule", ns.db.frameRules.healVision) -- (the first one kept wins: the player's)
	ns.db.frameRules.healVision = "not dead"
	r:Log("Unit Frames row's rule for the run: not dead")
	for _, key in pairs(ns.HEAL_VISION_TABS) do
		if key ~= ns.HEAL_VISION_TABS.PLATES then r:Set(key, true) end
	end
	for _, role in ipairs(ROLES) do r:Set("healVisionOwn_" .. role, false) end
	for key, value in pairs(HIDE) do r:Set(key, value) end
	r:Set("healVisionKeepAuras", false)
	Apply(r)
end

-- The member frame of your target, Heal Vision's, or nil.
local function TargetMember()
	for _, entry in ipairs(Members()) do
		local ok, same = pcall(UnitIsUnit, entry.member.unit, "target")
		if ok and not Secret(same) and same then return entry end
	end
end

-- The raid-style party member frame of your target (any, Heal Vision's or
-- not), or nil.
local function TargetFrame()
	local holder = Holder()
	if not holder then return nil end
	local function Find(parent, depth)
		for _, child in ipairs({ parent:GetChildren() }) do
			if Reached(child) then
				local unit = rawget(child, "displayedUnit") or rawget(child, "unit")
				if type(unit) == "string" and not Secret(unit) then
					local ok, same = pcall(UnitIsUnit, unit, "target")
					if ok and not Secret(same) and same then return child end
				elseif depth > 0 then
					local hit = Find(child, depth - 1)
					if hit then return hit end
				end
			end
		end
	end
	return Find(holder, 1)
end

-- CineMode's entry for a frame (Inspect's card is made from one), or nil.
local function ManagedEntry(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame and not entry.removed then return entry end
	end
end

ns.TestKit.Define({
	name = "healauras",
	key = "healAurasTest",
	title = "Heal Vision: keep auras shown",
	about = "Heal Vision fading raid frames by parts so debuff icons and the dispel glow stay at full",
	needs = "A group with raid-style frames (a follower dungeon) and a mob to pull",
	gamepad = false, -- (the outline step targets a member by a click)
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
		-- (The cineoutline step's Players rows' rules.)
		for _, row in ipairs({ "raidplayers", "rspartyplayers" }) do
			local kept = extra["rule:" .. row]
			if kept ~= nil and ns.db then
				ns.db.frameRules = ns.db.frameRules or {}
				ns.db.frameRules[row] = kept ~= "<nil>" and kept or nil
			end
		end
		-- (And its Target highlight and Ready check ticks.)
		for _, row in ipairs({ "raidtarget", "raidready" }) do
			local kept = extra["show:" .. row]
			if kept ~= nil and ns.db and ns.db.cineShow then
				-- (Not "x and kept or nil": a kept false (unticked) would come back nil, ticked.)
				if kept == "<nil>" then ns.db.cineShow[row] = nil else ns.db.cineShow[row] = kept end
			end
		end
		if ns.BumpSettings then ns.BumpSettings() end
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
			HealOn(r)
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
		-- (A player, 2026-12-11: targeting a hidden party member left the
		-- target's gold outline up alone, an empty box: CompactUnitFrame's
		-- selectionHighlight ignores its frame's alpha (the game's XML).
		-- HealVisionFrames.lua's Outline gives it the member's alpha now, and
		-- Inspect's card says what Heal Vision does (UI/Why.lua).)
		{ key = "outline", title = "your target hidden: its outline too, and Inspect says why", run = function(r)
			if not ns.HealVisionWhy then
				r:Fail("Visions isn't loaded (left out on the Profiles page?): nothing to test")
				return
			end
			if not Holder() then
				r:WaitFor("Join a group with raid-style party frames (a follower dungeon works)",
					{ check = function() return Holder() and true end })
			end
			HealOn(r)
			if not TargetMember() then
				r:WaitFor("Target a party member at full health (click them, or their frame)",
					{ check = function() return TargetMember() and true end })
				r:Sleep(SETTLE)
			end
			local entry = TargetMember()
			if not r:Require(entry ~= nil, "your target is a member Heal Vision fades") then return end
			local frame, member = entry.frame, entry.member
			-- (Retail's outline: not checked on disk (no UI export). One that
			-- follows its frame's alpha is one of the parts instead: logged so.)
			local outline = member.outline
			local asPart = false
			if not outline then
				local field = rawget(frame, "selectionHighlight")
				for _, part in ipairs(member.parts) do
					if part == field then asPart, outline = true, field end
				end
				r:Log(("selectionHighlight %s: %s"):format(field and "found" or "missing",
					asPart and "follows its frame's alpha here, faded as a part" or "not among the parts either"))
			end
			r:Fields(entry.name, {
				unit = function() return member.unit end,
				whole = function() return member.whole and true or false end,
				health = function() return UnitHealthPercent and UnitHealthPercent(member.unit) end,
				ours = function() return member.alpha end,
				frameAlpha = function() return frame:GetAlpha() end,
				outlineShown = function() return outline and outline:IsShown() end,
				outlineAlpha = function() return outline and outline:GetAlpha() end,
			})
			if not r:Require(outline ~= nil, "the member's target outline found (ignores its frame's alpha)") then return end
			local ours = member.alpha
			if Secret(ours) or type(ours) ~= "number" then
				r:Log("its alpha is secret here (health curve): compared by effective alpha only")
			else
				r:Verdict(ours == 0, ("the member is hidden (alpha %s, 0 wanted: at full health)"):format(Show(ours)))
				local okAlpha, alpha = pcall(outline.GetAlpha, outline)
				if asPart then okAlpha, alpha = pcall(frame.GetAlpha, frame) end -- (whole: the frame carries it)
				r:Verdict(okAlpha and not Secret(alpha) and math.abs(alpha - ours) < 0.01,
					("the outline has the member's alpha: %s (wanted %s)"):format(Show(alpha), Show(ours)))
			end
			-- (A texture has no GetEffectiveAlpha (rule forever.texture.no-effective-
			-- alpha, retail too: run q1151). Drawn alpha: its own, as it ignores its
			-- parent's; secret under a health curve, so the shot shows it then.)
			local okOwn, own = pcall(outline.GetAlpha, outline)
			if asPart then
				local okFrame, frameAlpha = pcall(frame.GetAlpha, frame)
				if okOwn and okFrame and not Secret(own) and not Secret(frameAlpha) then
					own = own * frameAlpha
				else
					own = frameAlpha
				end
			end
			if okOwn and not Secret(own) and type(own) == "number" then
				r:Verdict(own < 0.05, ("the outline isn't drawn on the hidden member: %s (under 0.05 wanted)"):format(Show(own)))
			else
				r:Log("the outline's drawn alpha is secret (health curve): the next shot shows whether it's drawn")
			end
			Shot(r, "your target hidden: no gold box where its frame was")
			-- Inspect: what Heal Vision says of the frame, and of the outline.
			r:Probe("ns.HealVisionWhy(frame)", ns.HealVisionWhy, frame)
			r:Probe("ns.HealVisionWhy(outline)", ns.HealVisionWhy, outline)
			local rule = ns.HealVisionWhy(outline)
			r:Verdict(rule ~= nil, "Heal Vision owns the outline too: rule " .. tostring(rule))
			for _, each in ipairs({ { frame, "member frame" }, { outline, "outline" } }) do
				local managed = ManagedEntry(each[1])
				if managed and ns.WhyExplainForTest then
					local title, status, reasons = ns.WhyExplainForTest(managed)
					local said
					for _, reason in ipairs(reasons or {}) do
						r:Log(("    %s card: [%s] %s"):format(each[2], tostring(reason.state), tostring(reason.text)))
						if tostring(reason.text):find("Heal Vision", 1, true) then said = reason end
					end
					r:Verdict(said ~= nil, ("Inspect's card for the %s (%s) names Heal Vision"):format(each[2], tostring(title)))
					if not Secret(ours) and ours == 0 then
						r:Verdict(status == "hidden", ("its status: %s (hidden wanted)"):format(tostring(status)))
					end
				else
					r:Log(("    %s: no CineMode entry, so Inspect can't pick it (managed list: %d)"):format(
						each[2], #(ns.managed or {})))
				end
			end
			-- Heal Vision off: the outline back to full (as the game has it).
			r:Set("handleHealVision", false)
			Apply(r)
			-- (Its GetAlpha stays secret once a secret alpha was set, even after
			-- the plain SetAlpha(1): rule forever.alpha.secret-sticks, retail too,
			-- run q1151. So: Heal Vision let it go, and the shot shows it back.)
			r:Verdict(ns.HealVisionWhy(outline) == nil, "Heal Vision off: it no longer holds the outline")
			local okBack, back = pcall(outline.GetAlpha, outline)
			if okBack and not Secret(back) then
				r:Verdict(back >= 0.99, ("Heal Vision off: the outline back at %s (1 wanted)"):format(Show(back)))
			else
				r:Log("the outline's alpha reads secret (it once took a secret one): the next shot shows it back")
			end
			Shot(r, "Heal Vision off: your target's frame and outline back")
		end },
		-- (The same player, 2026-12-11: "I had it disabled though". With Heal
		-- Vision off, CineMode hiding the party's Players row left the outline
		-- up alone: it ignores its frame's alpha and its own row (Target
		-- highlight) is Always ticked, so the Players fade never reached it.
		-- Frames.lua's followsRow now ties it (and the ready check mark) to
		-- its frame's row. Offline: Tools/offline/raidoutline.lua, old and new.)
		{ key = "cineoutline", title = "Heal Vision off, CineMode hides the party: no outline left", run = function(r)
			if not Holder() then
				r:WaitFor("Join a group with raid-style party frames (a follower dungeon works)",
					{ check = function() return Holder() and true end })
			end
			r:Set("handleHealVision", false)
			if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end
			-- The Players rows hidden in CineMode: a rule that's false while
			-- you're alive (rules decide over the ticks: Grouped keeps them up
			-- to start with). Both: raid frames' and the party's own rows.
			ns.db.frameRules = ns.db.frameRules or {}
			for _, row in ipairs({ "raidplayers", "rspartyplayers" }) do
				r:Keep("rule:" .. row, ns.db.frameRules[row])
				ns.db.frameRules[row] = "dead"
			end
			-- Target highlight and Ready check Always ticked for the run: unticked
			-- (run q1820's character), their own rows hide them whatever the
			-- Players row does, and the step proves nothing.
			ns.db.cineShow = ns.db.cineShow or {}
			for _, row in ipairs({ "raidtarget", "raidready" }) do
				r:Keep("show:" .. row, ns.db.cineShow[row])
				ns.db.cineShow[row] = true
			end
			r:Log(("Players rows' rule for the run: dead; Same as raid frames %s, Target highlight Always %s"):format(
				tostring(ns.db.raidStylePartySame), tostring(ns.IsCineShowOn and ns.IsCineShowOn("raidtarget"))))
			if ns.BumpSettings then ns.BumpSettings() end
			r.cineAllowed = true
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			if not TargetFrame() then
				r:WaitFor("Target a party member: click them in the world (keep the mouse off the party frames)",
					{ check = function() return TargetFrame() and true end })
			end
			r:Sleep(SETTLE)
			local frame = TargetFrame()
			if not r:Require(frame ~= nil, "your target is a raid-style party member") then return end
			local outline = rawget(frame, "selectionHighlight")
			local mark = ns.RaidReadyCheckIcon and ns.RaidReadyCheckIcon(frame)
			local member, line, markEntry = ManagedEntry(frame), outline and ManagedEntry(outline), mark and ManagedEntry(mark)
			-- (CineMode's own alpha for each (entry.alpha): GetAlpha can read
			-- secret here, rule forever.alpha.secret-sticks.)
			r:Fields("target's frame", {
				name = function() return frame:GetName() end,
				memberRow = function() return member and member.row end,
				memberAlpha = function() return member and member.alpha end,
				outlineShown = function() return outline and outline:IsShown() end,
				outlineRow = function() return line and line.row end,
				outlineAlpha = function() return line and line.alpha end,
				markAlpha = function() return markEntry and markEntry.alpha end,
			})
			r:Verdict(member ~= nil and member.alpha == 0, ("CineMode hides the member's frame: alpha %s (0 wanted)"):format(
				tostring(member and member.alpha)))
			r:Verdict(line ~= nil and line.alpha == 0, ("its outline goes with it: alpha %s (0 wanted)"):format(
				tostring(line and line.alpha)))
			if markEntry then
				r:Verdict(markEntry.alpha == 0, ("its ready check mark too: alpha %s (0 wanted)"):format(tostring(markEntry.alpha)))
			end
			Shot(r, "CineMode hides the party, Heal Vision off: no gold box where your target's frame was")
			-- Inspect on the outline: it says it goes with the Players row.
			if line and ns.WhyExplainForTest then
				-- (A note older than 1 s is dropped (Why.lua NOTE_FRESH), and the
				-- pass at rest is slower than that: run q1820 slept 2 s and read
				-- "Checking...". Asked again each check (each ask wakes a pass)
				-- until a note is in, 8 s at most.)
				ns.whyLook = { [line] = true }
				local status, reasons
				local untilAt = GetTime() + 8
				r:WaitFor(nil, { handsOff = true, check = function()
					local _
					_, status, reasons = ns.WhyExplainForTest(line)
					return status ~= "unknown" or GetTime() >= untilAt
				end })
				local said
				for _, reason in ipairs(reasons or {}) do
					r:Log(("    outline card: [%s] %s"):format(tostring(reason.state), tostring(reason.text)))
					if tostring(reason.text):find("goes with", 1, true) then said = true end
				end
				ns.whyLook = nil
				r:Verdict(status == "hidden" and said, ("Inspect: the outline hidden, going with its row (%s)"):format(
					tostring(status)))
			end
			-- Players back up (their rules put back): the outline with them.
			for _, row in ipairs({ "raidplayers", "rspartyplayers" }) do ns.db.frameRules[row] = "not dead" end
			if ns.BumpSettings then ns.BumpSettings() end
			r:Sleep(SETTLE)
			r:Verdict(member and member.alpha == 1 and line and line.alpha == 1,
				("Players up: frame %s, outline %s (1 and 1 wanted)"):format(tostring(member and member.alpha),
					tostring(line and line.alpha)))
			Shot(r, "Players up: your target's frame and outline back")
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
	},
})

-- /cine debug hvpreview: the Heal Vision page's preview (HealVisionFrames.lua's
-- ns.MakeHealVisionPreview, 2026-12-11, the user: "helps people understand
-- it better"). Runs itself, nothing to do:
--   1 curve   the preview's curve (ns.HealVisionCurveAt) against the game's own
--             (C_CurveUtil, Evaluate) on the same points: lines, fade ranges,
--             opacities and healths across the board (PASS/FAIL)
-- (The one-page redesign, 2026-12-25; its settings and views: Tools/offline/healpage.lua.)
--   2 page    the home: in sight, nothing covered, every bar's line where its setting is, a shot
--   3 views   each row clicked: its page, its shot, nothing covered, < back
--   4 clicks  its own controls clicked: the line moved, Critical glow, a role of its own, frames off and on
--   5 rules   health set by hand, paused: each member's opacity as Rule goes, on the tile too
--   6 plates  the Nameplates page's plates, Names drain with health, a shot
--   7 point   the Tanks row taken as pointed at: both tanks outlined, no one else
--   8 cost    100 ticks timed, memory before and after (logged, PASS under 0.3 ms)
-- Settings put back at the end. Into CinematicDB.hvPreviewTestLog. Dev copy only.
local PREVIEW_SETTINGS = { healVisionShowBelow = 0.8, healVisionMinAlpha = 0.25, healVisionFadeRange = 0.1,
	healVisionTankBelow = 1, healVisionTankAlpha = 0.25, healVisionHealerBelow = 0.7, healVisionHealerAlpha = 0.25,
	healVisionPetBelow = 0.35, healVisionPetAlpha = 0.25, healVisionTargetAlpha = 1, healVisionMouseoverAlpha = 0,
	healVisionDeadAlpha = 0.25, healVisionOfflineAlpha = 0.3, healVisionFarAlpha = 0.4, healVisionOwn_TANK = false,
	healVisionShowBelow_TANK = 0.5, healVisionPlateGroupBelow = 0.7, healVisionPlateGroupAlpha = 0,
	healVisionPlateOthersBelow = 0.5, healVisionPlateOthersAlpha = 0, healVisionPlatePetBelow = 0.35,
	healVisionPlatePetAlpha = 0, healVisionPlatesShow = "plates", handleHealVision = true, visionsAll = true,
	healVisionYou = false, healVisionCritical = false, healVisionCriticalBelow = 0.35, healVisionCountHeals = false,
	healVisionNameFill = false, healVisionOwn_HEALER = false, healVisionOwn_DAMAGER = false }
for _, key in pairs(ns.HEAL_VISION_TABS or {}) do PREVIEW_SETTINGS[key] = true end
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
	local shown = tile and tile.face:GetAlpha() or -1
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
-- (The page open at its home, for a step run alone too.)
local function Opened(r)
	for key, value in pairs(PREVIEW_SETTINGS) do r:Set(key, value) end
	local preview = Preview()
	if not (preview and preview:IsVisible()) then
		ns.OpenOptions("Heal Vision")
		r:Sleep(1)
	end
	local page = Page()
	if not page then return nil end
	page.SetRole(nil)
	page.OpenMore(false)
	page.Show("home")
	r:Sleep(0.2)
	return page.preview
end
local function ScrollTo(r, at)
	local scroll = Page() and Page().canvas.scroll
	if not scroll then return end
	local range = tonumber(scroll:GetVerticalScrollRange()) or 0
	scroll:SetVerticalScroll(math.max(0, math.min(range, at)))
	r:Log(("scrolled to %.0f of %.0f"):format(math.min(range, at), range))
end
-- Seen, not only shown: an off card fades the page (run qbbaf).
local function Seen(r, frame, what)
	local alpha = frame:GetEffectiveAlpha()
	r:Verdict(frame:IsVisible() and alpha > 0.9, ("%s in sight: visible %s, alpha %.2f"):format(what,
		tostring(frame:IsVisible()), alpha))
end
local function Clear(r, frame, what)
	local hits = r:Overlaps(frame, Page().canvas)
	r:Verdict(#hits == 0, what .. " covers nothing: " .. (#hits > 0 and table.concat(hits, ", ") or "clear"))
end

ns.TestKit.Define({
	name = "hvpreview",
	key = "hvPreviewTest",
	title = "Heal Vision: the new page",
	about = "the Heal Vision page: its picture, each view, its own controls clicked, each rule, plates, cost",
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
		{ key = "page", title = "the home", handsOff = true, run = function(r)
			ns.TestKit.CloseSettings()
			local preview = Opened(r)
			if not preview then return r:Fail("no page (ns.healVisionPage " .. tostring(Page()) .. ")") end
			preview:Pause(true)
			Seen(r, preview, "the picture")
			Clear(r, preview, "the picture")
			for _, key in ipairs({ "healVisionTankBelow", "healVisionHealerBelow", "healVisionShowBelow", "healVisionPetBelow" }) do
				local bar = Page().Control(key)
				Seen(r, bar, key)
				r:Verdict(bar:GetValue() == ns.HealVisionLine.FromSaved(PREVIEW_SETTINGS[key]), ("%s: line at %s, says %s"):format(
					key, tostring(bar:GetValue()), tostring(bar.valueText:GetText())))
			end
			local scroll = Page().canvas.scroll
			r:Log(("the page scrolls %.0f px"):format(tonumber(scroll:GetVerticalScrollRange()) or -1))
			r:Set("healVisionCritical", true)
			preview:SetHealth(8, 0.2)
			preview:SetHealth(11, 0.15)
			Page().Show("home")
			r:Sleep(0.3)
			r:Shot("the home, Critical glow on two members", { behind = SettingsPanel })
			Page().OpenMore(true)
			r:Sleep(0.3)
			ScrollTo(r, 500)
			r:Sleep(0.6)
			Seen(r, preview, "scrolled down, the picture")
			r:Shot("+ More, scrolled down: the picture stays", { behind = SettingsPanel })
			ScrollTo(r, 0)
		end },
		{ key = "views", title = "each page a row leads to", handsOff = true, run = function(r)
			local preview = Opened(r)
			if not preview then return r:Fail("no page") end
			preview:Pause(true)
			for _, id in ipairs({ "hidden", "frames", "plates", "platehidden" }) do
				if id == "hidden" then Page().hiddenRow:Click() else Page().Show(id) end
				r:Sleep(0.4)
				local frame = Page().views[id]
				r:Verdict(Page().View() == id and frame:IsVisible(), id .. ": opened")
				Seen(r, frame.head, id .. ": its name")
				Clear(r, frame.head, id .. ": its name")
				r:Shot("page " .. id, { behind = SettingsPanel })
				frame.back:Click()
				r:Verdict(Page().View() == (id == "platehidden" and "plates" or "home"), id .. ": < leads back")
			end
			Page().Show("home")
		end },
		{ key = "clicks", title = "its own controls", handsOff = true, run = function(r)
			local preview = Opened(r)
			if not preview then return r:Fail("no page") end
			local db, page = ns.GetDB(), Page()
			page.Control("healVisionTankBelow"):SetValue(60)
			r:Verdict(db.healVisionTankBelow == 0.6, "Tanks' line at 60%: saved " .. tostring(db.healVisionTankBelow))
			page.Control("healVisionTankBelow"):SetValue(101)
			r:Verdict(db.healVisionTankBelow == 0.999, "at any damage: saved " .. tostring(db.healVisionTankBelow))
			page.Control("healVisionCritical"):Click()
			r:Verdict(db.healVisionCritical == true and page.Control("healVisionCriticalBelow"):IsVisible(),
				"Critical glow on: its bar shows")
			page.Control("healVisionCritical"):Click()
			r:Verdict(not page.Control("healVisionCriticalBelow"):IsVisible(), "off: its bar goes")
			page.OpenMore(true)
			page.Control("healVisionOwn_HEALER"):Click()
			r:Verdict(page.Role() == "HEALER", "Healer gets its own: the page shows Healer's")
			local mine = db.healVisionShowBelow
			r:Set("healVisionShowBelow_HEALER", db.healVisionShowBelow_HEALER)
			page.Control("healVisionShowBelow"):SetValue(33)
			r:Verdict(db.healVisionShowBelow_HEALER == 0.33 and db.healVisionShowBelow == mine, "Damage at 33%: only Healer's changed")
			r:Sleep(0.3)
			r:Shot("a role of its own: the buttons by Show below", { behind = SettingsPanel })
			page.Control("healVisionOwn_HEALER"):Click()
			page.OpenMore(false)
			local frames = ns.HEAL_VISION_TABS.FRAMES
			page.Control(frames):Click()
			r:Verdict(db[frames] == false and not page.Control("healVisionTankBelow"):IsEnabled(), "frames off: the bars greyed")
			page.Control(frames):Click()
			r:Verdict(db[frames] == true and page.Control("healVisionTankBelow"):IsEnabled(), "and back on")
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
			r:Set("healVisionYou", true)
			SetHealth(r, { [2] = 1 })
			Expect(r, 2, 1, "you at full health, always shown")
			r:Set("healVisionCountHeals", true)
			preview:SetComing(4, 0.2)
			SetHealth(r, { [4] = 0.7 })
			Expect(r, 4, 0.25, "damage at 70%, a 20% heal on the way, line 80%: hidden")
		end },
		{ key = "plates", title = "the Nameplates page", handsOff = true, run = function(r)
			local preview = Opened(r)
			local page = Page()
			if not preview then return r:Fail("no preview") end
			page.Show("plates")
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
			page.Control("healVisionNameFill"):Click()
			r:Verdict(ns.GetDB().healVisionNameFill == true, "Names drain with health, clicked")
			r:Sleep(0.3)
			r:Shot("Nameplates page: names drained", { behind = SettingsPanel })
			page.Show("home")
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
			local label = row and row.words and row.words:GetText()
			r:Verdict(row and row:IsVisible() and label == ns.L["Tanks"],
				"the row watched for tanks is the page's Tanks row: " .. tostring(label))
			preview:ForcePoint("tank")
			r:Sleep(0.3)
			local function Outlined(i) return preview:Tile(i).edges[1]:IsShown() end
			r:Verdict(Outlined(1) and Outlined(6), "both tanks outlined (Varian, Darion)")
			local others = 0
			for i = 1, 15 do if i ~= 1 and i ~= 6 and Outlined(i) then others = others + 1 end end
			r:Verdict(others == 0, others .. " others outlined (0 wanted)")
			r:Shot("pointing at the Tanks row: tanks outlined", { behind = SettingsPanel })
			preview:ForcePoint(nil)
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
			r:Verdict(ms < 0.3, ("%.3f ms a tick (under 0.3 wanted, the bars' dots with it)"):format(ms))
			ns.TestKit.CloseSettings()
		end },
	},
})

-- /cine debug vispreview duel: Duel Vision's page. Runs itself, nothing to do.
-- Settings put back at the end. Into CinematicDB.visPreviewTestLog. Dev copy only.
-- Duel Vision's page (Visions/DuelPage.lua, 2026-12-25): its rules are checked offline (Tools/offline/duelpage.lua);
-- here, what only the game draws: the painting, the plates, the paused swipe, the switches and the eye's play.
local DUEL_SET = { duelPlates = true, duelCC = true, duelInstants = true, duelInstantNames = true, duelHideOthers = true }
local function VpDuelPage(r)
	for key, value in pairs(DUEL_SET) do r:Set(key, value) end
	ns.TestKit.CloseSettings()
	ns.OpenOptions("Duel Vision")
	r:Sleep(1)
	local P = ns.cardPages and ns.cardPages["Duel Vision"]
	if not (P and P.pictureFrame:IsVisible()) then return r:Fail("duel: the page didn't open on its picture") end
	local picture, plates = P.pictureFrame, P.plates
	r:Verdict(picture.scene:GetTexture() ~= nil, ("duel: the painting is there (%s)"):format(tostring(picture.scene:GetTexture())))
	local nameless = {}
	for i, plate in ipairs(plates.plates) do
		for n, art in ipairs(plate.art) do
			if art.name == "" then nameless[#nameless + 1] = i .. "." .. n end
		end
	end
	r:Verdict(#nameless == 0, ("duel: every spell has its name (without, plate.spell: %s)"):format(table.concat(nameless, ", ")))
	-- (Does this client have the ruins, Forever's own painting? Retail shows the keep in their place.)
	for _, place in ipairs({ "lordaeron", "shadowfang" }) do
		local path = "Interface\\Glues\\LoadingScreens\\" .. ns.PREVIEW_SCENES[place][1]
		r:Log(("duel: %s's file is %s"):format(place, GetFileIDFromPath and tostring(GetFileIDFromPath(path)) or "not askable"))
	end
	local function Still(what)
		local _, _, cc, instants, name = plates:Plate(1)
		r:Log(("duel, %s: held %s, instants %d, name %s, far duel %s / %s"):format(what, tostring(cc), instants, tostring(name),
			tostring((plates:Plate(3))), tostring((plates:Plate(4)))))
		return cc, instants, name
	end
	local cc, instants, name = Still("still")
	r:Verdict(cc and instants == 2 and name and plates:Plate(4) == "won", "duel: still, every part is on show")
	r:Verdict(plates.plates[1].cc.icon:GetTexture() ~= nil, "duel: the crowd control icon has its texture")
	r:Shot("duel: the page, still", { behind = SettingsPanel })
	r:Sleep(1)
	r:Verdict(select(3, plates:Plate(1)) == cc, "duel: still a second later")
	P.controls.duelCC:Click()
	for _, button in ipairs(P.controls.duelInstants.buttons) do
		if button.value == "off" then button:Click() end
	end
	r:Sleep(0.2)
	cc, instants = Still("both off")
	r:Verdict(not cc and instants == 0, "duel: both off, gone from the picture at once")
	r:Shot("duel: Crowd control and Instant spells off", { behind = SettingsPanel })
	for key, value in pairs(DUEL_SET) do r:Set(key, value) end
	P.Layout()
	if not picture.eye then return r:Fail("duel: no eye on the picture") end
	picture.eye:Click()
	r:Sleep(5.2)
	r:Verdict(picture.Playing(), "duel: its eye plays")
	r:Shot("duel: 5 seconds into the play", { behind = SettingsPanel })
	r:Sleep(4.2)
	r:Shot("duel: the near duel over", { behind = SettingsPanel })
	r:Sleep(math.max(0.5, plates.Seconds() - 9.4 + 0.8))
	r:Verdict(not picture.Playing(), "duel: the play ends by itself")
	Still("after the play")
	r:Verdict(select(6, plates:Plate(1)) == 1, "duel: back to its still picture")
end
local duelKeys = {}
for key in pairs(DUEL_SET) do duelKeys[#duelKeys + 1] = key end
table.sort(duelKeys)

ns.TestKit.Define({
	name = "vispreview",
	key = "visPreviewTest",
	title = "Duel Vision's page",
	about = "Duel Vision's page: its painting, plates, switches and the eye's play",
	needs = "nothing: anywhere, out of a fight",
	gamepad = false,
	settings = duelKeys,
	steps = {
		{ key = "duel", title = "Duel Vision's page", handsOff = true, run = VpDuelPage },
	},
})
