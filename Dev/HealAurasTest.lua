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

-- /cine debug vispreview: the live "what it does" previews on the main tab of
-- Vitals, Roll, Quest, Range, Emote, Damage and Duel Vision's pages (the user,
-- 2026-12-11, after Heal Vision's: "helps people understand it better"),
-- each on HealVisionFrames.lua's ns.MakeVisionPreview. Runs itself, nothing
-- to do. One step per Vision (it opens its own page, so any step runs alone):
--   the preview shown at the top of its page, overlapping nothing, a shot;
--   its rules (that Vision's section below: the scene set by hand, paused,
--   checked against the Vision's own rules, PASS/FAIL); each row it watches
--   is the page's real row (its label), taken as pointed at (ForcePoint) it
--   changes the words and lights its part; a shot pointing.
--   scroll   each page scrolled down: held under the path bar, back after
--   cost     100 ticks of each preview timed, memory before and after
--            (PASS under 0.2 ms a tick, logged bytes)
-- Settings put back at the end. Into CinematicDB.visPreviewTestLog. Dev copy only.
-- Each Vision's section: VP.<id> = { settings = { key = value } (set before
-- its page opens), points = { { id, label words of its row }, ... },
-- Rules = function(r, preview, entry) ... end, Lit = function(preview, id)
-- (true when the part that id covers is lit), optional }.
local VP = {}

-- What's lowest on a page's scroll child (Options.lua's ContentDepth reads the
-- same objects): its height, the preview's and its spot's, the 4 lowest.
local function VpLowest(content, preview)
	local list = {}
	local function Add(object, depth)
		if object:IsShown() and not object.depthSkip then
			local bottom = object:GetBottom()
			if bottom then list[#list + 1] = { bottom, object, depth } end
		end
	end
	for _, child in ipairs({ content:GetChildren() }) do
		Add(child, 1)
		if child:IsShown() and not child.depthSkip then
			for _, each in ipairs({ child:GetChildren() }) do Add(each, 2) end
			for _, each in ipairs({ child:GetRegions() }) do Add(each, 2) end
		end
	end
	for _, each in ipairs({ content:GetRegions() }) do Add(each, 1) end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	local top, said = content:GetTop() or 0, {}
	for i = 1, math.min(4, #list) do
		local object = list[i][2]
		local text = object.GetText and object:GetText()
		said[i] = ("%s%s%s %.1f deep (depth %d)"):format(object:GetObjectType(),
			object == preview and " (the preview)" or object == preview.stackSpot and " (its spot)" or "",
			type(text) == "string" and (" %q"):format(text:sub(1, 24)) or "", top - list[i][1], list[i][3])
	end
	local spot = preview.stackSpot
	return ("content %s tall, the preview %s, its spot %s; lowest: %s"):format(tostring(content:GetHeight()),
		tostring(preview:GetHeight()), tostring(spot and spot:GetHeight()), table.concat(said, ", "))
end

-- ==== VITALS ====
-- Vitals Vision (LowHealth.lua's ns.MakeVitalsVisionPreview): a small screen
-- whose edges close in as a made-up health (Health tab: big hits of 12% from
-- 1 s, small ones of 3% from 5 s, the fight over at 11 s at 16%, eating up
-- from 13 s), mana (Mana tab: 60% to 0 in a fight over 8 s, then drinking)
-- or breath (Breath tab: 100% to 0 under water over 12 s) runs down. Checked
-- against the real rules: LevelAt's Starts, Full and Ramp up (t ^ (1 + 3 x
-- ramp)), Strength out of combat, a flash on a big hit or hits adding up,
-- Lift speed easing in; Mana's and Breath's own LevelAt (eased), their
-- strength out of a fight, Breath's urgent beat and the hidden breath bar.
VP.vitals = {
	page = "Vitals Vision",
	settings = { lowHealth = true, lowHealthEdges = true, lowHealthStart = 0.75, lowHealthFull = 0.15, lowHealthRamp = 0.5,
		lowHealthCalm = 0.6, lowHealthFollow = 0.1, lowHealthLiftSpeed = 0.4, lowHealthFlashHit = 0.08,
		lowHealthFlashAdded = 0.2, lowHealthFollowGame = false,
		lowManaVisionStart = 0.3, lowManaVisionFull = 0.05, lowManaVisionCalm = 0.6,
		lowBreathStart = 0.7, lowBreathFull = 0.1, lowBreathCalm = 1, lowBreathPulse = true, lowBreathHideBar = true },
	points = {
		{ "edges", "Starts", mode = "health" },
		{ "flash", "A big hit takes", mode = "health" },
		{ "mstart", "Starts", mode = "mana", Before = function(_, entry) entry.Tab("mana") end },
		{ "bpulse", "Pulse near the end", mode = "breath", Before = function(_, entry) entry.Tab("breath") end },
	},
	Rules = function(r, preview, entry)
		local function Near(a, b, by) return type(a) == "number" and math.abs(a - b) < (by or 0.002) end
		-- (LowHealth.lua's LevelAt and Ramped; ManaVision.lua's and BreathVision.lua's Ease.)
		local function VitalsLevel(share, start, full, ramp)
			local t = math.max(0, math.min(1, (start - share) / (start - full)))
			return ramp <= 0 and t or t ^ (1 + 3 * ramp)
		end
		local function Ease(t) return t * t * (3 - 2 * t) end
		local sim, health, mana, breath, barBox = preview:Vitals()
		-- Health: the level each scene settles at (paused: where it'd settle).
		entry.Tab("health")
		preview:SetMode("health")
		local function At(t)
			preview:SetScene(t)
			preview:Refresh()
			return sim.share, health.level
		end
		for _, case in ipairs({ { 0.5, 1 }, { 2, 1 }, { 4.5, 1 }, { 8.6, 1 }, { 12, 0.6 } }) do
			local share, level = At(case[1])
			local want = VitalsLevel(share, 0.75, 0.15, 0.5) * case[2]
			r:Verdict(Near(level, want), ("vitals: health %.2f%s: level %.3f, wanted %.3f (Starts 75, Full 15, Ramp 50%s)")
				:format(share, case[2] < 1 and " out of a fight" or "", level or -1, want, case[2] < 1 and ", x Strength out of combat 60" or ""))
		end
		-- The edges on screen, not just a level (run qb077: no shot showed them).
		-- At 40% (Starts 75, Ramp 50) the real level is 0.26: drawn, faint; at
		-- 16% in a fight, near full: a shot to look at.
		local function EdgeSeen(label, t, darkest)
			At(t)
			local piece = health.edges and health.edges.topLeft
			local alpha, w, h
			if piece then
				alpha = select(4, piece:GetVertexColor())
				w, h = piece:GetSize()
			end
			r:Fields("vitals edges " .. label, {
				share = function() return sim.share end, level = function() return health.level end,
				layer = function() return ("shown %s visible %s alpha %.2f level %d (screen %d, preview %d)"):format(
					tostring(health.frame:IsShown()), tostring(health.frame:IsVisible()), health.frame:GetEffectiveAlpha(),
					health.frame:GetFrameLevel(), preview.stage:GetFrameLevel(), preview:GetFrameLevel()) end,
				corner = function() return ("visible %s alpha %s size %sx%s"):format(tostring(piece and piece:IsVisible()),
					tostring(alpha), tostring(w), tostring(h)) end,
				-- (The theme's look as drawn: a Vitals Style tab off gives its parts 0, ThemeLook.)
				look = function()
					local look = preview:DrawnLook()
					local tabs = ns.VITALS_TABS or {}
					return ("dark %s blood %s game %s reach %s; tabs general %s cinematic %s blizzard %s; page %s"):format(
						tostring(look and look.lowHealthDark), tostring(look and look.lowHealthBloodAlpha),
						tostring(look and look.lowHealthGameAlpha), tostring(look and look.lowHealthReach),
						tostring(ns.PageOn(tabs.general)), tostring(ns.PageOn(tabs.cinematic)), tostring(ns.PageOn(tabs.blizzard)),
						tostring(ns.GetDB().lowHealth))
				end,
			})
			local look = preview:DrawnLook()
			if look and (look.lowHealthDark or 0) <= 0 and (look.lowHealthBloodAlpha or 0) <= 0
				and (look.lowHealthGameAlpha or 0) <= 0 then
				-- (ThemeLook: each Vitals Style tab off gives its part 0; all off, the
				-- real screen draws no edges either. Facts in the fields line above.)
				return r:Skip(("vitals: %s: no edges to see, the theme's shadow and art all 0 (Vitals Style tabs or page off)")
					:format(label))
			end
			local shadow = piece and piece:IsVisible() and type(alpha) == "number" and alpha > (darkest or 0)
				and (w or 0) > 1 and (h or 0) > 1
			-- (A theme with no shadow (Darkness 0): its art is the edges.)
			local art = (look and (look.lowHealthDark or 0) <= 0) and (health.body:IsVisible() or health.glow:IsVisible()
				or health.theirs:IsVisible())
			r:Verdict(shadow or art, ("vitals: %s: the edges drawn: shadow visible %s, alpha %s (over %s wanted), size %sx%s; art %s")
				:format(label, tostring(piece and piece:IsVisible()), tostring(alpha), tostring(darkest or 0), tostring(w), tostring(h),
				tostring(art)))
		end
		-- (40%, level 0.26, not 64%: at 64% the level is 0.014 and the shadow's
		-- alpha came to 0 (run q682c), the real screen's as faint.)
		EdgeSeen("health 40% in a fight", 4.5, 0)
		EdgeSeen("health 16% in a fight", 8.6, 0.3)
		r:Shot("vitals: health 16%, the edges in", { behind = SettingsPanel })
		r:Set("lowHealthRamp", 0)
		local share, level = At(4.5)
		r:Verdict(Near(level, VitalsLevel(share, 0.75, 0.15, 0)), ("vitals: Ramp up 0: even, level %.3f at %.2f, wanted %.3f")
			:format(level, share, VitalsLevel(share, 0.75, 0.15, 0)))
		r:Set("lowHealthRamp", 0.5)
		r:Set("lowHealthEdges", false)
		share, level = At(8.6)
		r:Verdict(level == 0 and not health.frame:IsShown(), ("vitals: Screen edges off: none at %.2f, level %s shown %s")
			:format(share, tostring(level), tostring(health.frame:IsShown())))
		r:Set("lowHealthEdges", true)
		-- A flash: one 12% hit (A big hit takes 8%), none with it at 20%; small 3% hits adding up to 20%.
		local function Hit(from, steps, dt)
			At(from)
			local before = sim.flashes
			for _ = 1, steps do
				preview:Step(dt)
				preview:Refresh()
			end
			return sim.flashes - before
		end
		local flashes = Hit(0.95, 1, 0.1)
		r:Verdict(flashes == 1, ("vitals: a 12%% hit, big hit 8%%: one flash, got %d"):format(flashes))
		r:Set("lowHealthFlashHit", 0.2)
		flashes = Hit(0.95, 1, 0.1)
		r:Verdict(flashes == 0, ("vitals: a 12%% hit, big hit 20%%: no flash, got %d"):format(flashes))
		r:Set("lowHealthFlashHit", 0.08)
		flashes = Hit(5.2, 6, 0.5)
		r:Verdict(flashes == 0, ("vitals: six 3%% hits (18%%), adding up 20%%: no flash yet, got %d"):format(flashes))
		flashes = Hit(5.2, 7, 0.5)
		r:Verdict(flashes == 1, ("vitals: seven 3%% hits (21%%), adding up 20%%: one flash, got %d"):format(flashes))
		-- Lift: healed to full from the fight's end, it eases out (at most Lift speed, speeding up 0.8 a second).
		At(12)
		local was = health.level
		preview:SetScene(17.5)
		preview:Step(0.1)
		preview:Refresh()
		local wantLift = was - math.min(0.4, math.sqrt(2 * 0.8 * was), 0.8 * 0.1) * 0.1
		r:Verdict(Near(health.level, wantLift), ("vitals: healed to full: eases out, %.4f -> %.4f, wanted %.4f")
			:format(was, health.level, wantLift))
		-- Mana: its own eased LevelAt, as the frame's alpha; out of a fight times its strength out of combat.
		preview:SetMode("mana")
		for _, t in ipairs({ 4, 6, 7.5 }) do
			preview:SetScene(t)
			preview:Refresh()
			local s = sim.share
			local want = s >= 0.3 and 0 or s <= 0.05 and 1 or Ease((0.3 - s) / 0.25)
			r:Verdict(mana and Near(mana.frame:GetAlpha(), want, 0.01) and Near(ns.ManaVisionLevelAt(s), want),
				("vitals: mana %.2f: alpha %.3f, wanted %.3f"):format(s, mana and mana.frame:GetAlpha() or -1, want))
		end
		preview:SetScene(9) preview:Refresh()
		local fighting = mana and mana.strength
		preview:SetScene(11) preview:Refresh()
		local calm = mana and mana.strength
		r:Verdict(fighting and calm and Near(calm, fighting * 0.6), ("vitals: mana out of a fight: strength %s, wanted %s x 0.6")
			:format(tostring(calm), tostring(fighting)))
		-- Breath: its eased LevelAt; the urgent beat under 20% with Pulse on, none off; the bar hidden under water.
		preview:SetMode("breath")
		preview:SetScene(6) preview:Refresh()
		local want = Ease((0.7 - sim.share) / 0.6)
		r:Verdict(Near(sim.level, want), ("vitals: breath %.2f: level %.3f, wanted %.3f"):format(sim.share, sim.level or -1, want))
		preview:SetScene(11) preview:Step(0.1) preview:Refresh()
		r:Verdict(breath and (breath.urgent or 0) > 0 and breath.dark:IsShown(),
			("vitals: breath %.2f, Pulse on: urgent %s, dark %s"):format(sim.share, tostring(breath and breath.urgent),
				tostring(breath and breath.dark:IsShown())))
		r:Verdict(not barBox:IsShown(), "vitals: under water, Hide the game's breath bar: its bar hidden")
		r:Set("lowBreathPulse", false)
		preview:SetScene(11) preview:Step(0.1) preview:Refresh()
		r:Verdict(breath and (breath.urgent or 0) == 0, ("vitals: Pulse off: no urgent beat, got %s"):format(tostring(breath and breath.urgent)))
		r:Set("lowBreathPulse", true)
		r:Set("lowBreathHideBar", false)
		preview:Refresh()
		r:Verdict(barBox:IsShown(), "vitals: Hide the game's breath bar off: the bar stays")
		r:Set("lowBreathHideBar", true)
		entry.Tab("health")
		preview:SetMode("health")
		-- Held as the page scrolls and let go: the page as long as before (run
		-- qb077: 60 px shorter after). What's lowest on the page logged before,
		-- held and after (Options.lua's ContentDepth reads the same objects).
		local pin = preview.pin
		local scroll = pin and pin.scroll
		local content = scroll and scroll:GetScrollChild()
		if content and ns.DevPinSettled then
			local function Lowest() return VpLowest(content, preview) end
			scroll:SetVerticalScroll(0)
			ns.DevPinSettled(r)
			local before = scroll:GetVerticalScrollRange() or 0
			r:Log("vitals scroll before (range " .. ("%.2f"):format(before) .. "): " .. Lowest())
			scroll:SetVerticalScroll(math.min(before, 500))
			ns.DevPinSettled(r)
			r:Log(("vitals scroll held (on %s, range %.2f): %s"):format(tostring(pin.on), scroll:GetVerticalScrollRange() or 0,
				Lowest()))
			scroll:SetVerticalScroll(0)
			ns.DevPinSettled(r)
			local after = scroll:GetVerticalScrollRange() or 0
			r:Log("vitals scroll after (range " .. ("%.2f"):format(after) .. "): " .. Lowest())
			r:Verdict(math.abs(after - before) <= 1, ("vitals: held and let go, the page as long as before (range %.2f, %.2f before)")
				:format(after, before))
		end
	end,
	Lit = function(preview, id) return preview:LitPart((id == "flash" or id == "bbar") and "bar" or "screen") end,
	After = function(_, entry) entry.Tab("health") end,
}
-- ==== END VITALS ====

-- ==== ROLL ====
-- Roll Vision (RollWindow.lua's ns.MakeRollVisionPreview): four made-up
-- drops, the Party/Dungeon tab's five (Thrall, you, Jaina, Varian, Tyrande;
-- picks 0.6 s apart from 0.6, the roll at 6.5): Uncommon (you Need), Rare
-- (Thrall Need, you Greed, Jaina Need off spec, Varian Greed, Tyrande
-- Transmog), Epic (one you can't use, you're not on it), Legendary (you and
-- Varian Need; you roll 94 to his 87). Each card's call is the window's own
-- (NewDropCall, Panels, FillCard) with the page's settings: checked here
-- against what those rules say for that scene.
VP.roll = {
	page = "Roll Vision",
	quiet = true, -- (no words on it since 2026-12-21: pointing only lights the card)
	settings = { rollMaxPanels = 4, rollShowSelf = true, rollAlwaysNeed = true, rollFooterParty = false,
		rollShowPartyUncommon = "off", rollShowPartyRare = "all", rollShowPartyEpic = "all", rollShowPartyLegendary = "all",
		rollUsablePartyEpic = false, rollUsablePartyRare = false, rollUsablePartyLegendary = false,
		rollBestPartyRare = true, rollBestPartyLegendary = false, rollMaxPartyRare = 5, rollMaxPartyLegendary = 5,
		rollShowRaidRare = "all", rollBestRaidRare = false, rollMaxRaidRare = 3, rollUsableRaidRare = false },
	points = {
		{ "Rare", "Rare", mode = "Party" },
		{ "Epic", "Epic", mode = "Party" },
		{ "panels", "Items shown at once" },
		{ "self", "Always show your roll" },
	},
	Rules = function(r, preview)
		local you = preview:You()
		local function At(t, set)
			for key, value in pairs(set or {}) do r:Set(key, value) end
			preview:SetTime(t)
		end
		local function Rows(row, name)
			local card = preview:Drop(row)
			return preview:Listed(card, name)
		end
		preview:SetMode("Party")
		local _, _, quality = preview:Drop("Legendary")
		r:Verdict(quality == 5, ("roll: the window reads the made-up Legendary as quality 5, got %s"):format(tostring(quality)))
		-- Show Off: no card; Always show rolls I need: once you've needed it (1.3 s), it has one.
		At(5, { rollAlwaysNeed = false })
		local card, call = preview:Drop("Uncommon")
		r:Verdict(card == nil and call == "off", ("roll: Uncommon on Off: no card, got %s (%s), wanted none (off)"):format(tostring(card ~= nil), tostring(call)))
		At(5, { rollAlwaysNeed = true })
		card, call = preview:Drop("Uncommon")
		r:Verdict(card ~= nil, ("roll: Uncommon on Off, you needed it, Always show rolls I need: a card, got %s (%s)"):format(tostring(card ~= nil), tostring(call)))
		At(1)
		card, call = preview:Drop("Uncommon")
		r:Verdict(card == nil and call == "off", ("roll: Uncommon before you pick: no card, got %s (%s)"):format(tostring(card ~= nil), tostring(call)))
		-- Winner: none while it's rolled on, then just the winner (you, 94).
		At(5, { rollAlwaysNeed = false, rollShowPartyLegendary = "winner" })
		card, call = preview:Drop("Legendary")
		r:Verdict(card == nil and call == "wait", ("roll: Legendary on Winner while rolling: none, got %s (%s), wanted none (wait)"):format(tostring(card ~= nil), tostring(call)))
		At(7)
		local n, found = Rows("Legendary", you)
		r:Verdict(preview:Drop("Legendary") ~= nil and n == 1 and found, ("roll: Legendary on Winner once won: one row, yours, got %d rows (you %s)"):format(n, tostring(found)))
		At(5, { rollAlwaysNeed = true })
		r:Verdict(preview:Drop("Legendary") ~= nil, "roll: Legendary on Winner but you needed it, Always show rolls I need: a card while rolling")
		At(5, { rollShowPartyLegendary = "all" })
		-- Usable: the Epic you can't use (not yours to pick on) goes.
		At(5, { rollUsablePartyEpic = true })
		card, call = preview:Drop("Epic")
		r:Verdict(card == nil and call == "unusable", ("roll: Epic you can't use, Usable on: none, got %s (%s)"):format(tostring(card ~= nil), tostring(call)))
		At(5, { rollUsablePartyEpic = false })
		r:Verdict(preview:Drop("Epic") ~= nil, "roll: Epic you can't use, Usable off: a card")
		-- Hide Uncounted: Thrall's Need is best; Jaina's off spec Need, the greeds and transmog only counted.
		n, found = Rows("Rare", you)
		r:Verdict(n == 2 and found, ("roll: Rare, Hide Uncounted + Always show your roll: Thrall and you, got %d rows (you %s)"):format(n, tostring(found)))
		At(5, { rollShowSelf = false })
		n, found = Rows("Rare", you)
		r:Verdict(n == 1 and not found, ("roll: Rare, Hide Uncounted alone: Thrall only, got %d rows (you %s)"):format(n, tostring(found)))
		At(5, { rollBestPartyRare = false })
		n = Rows("Rare")
		r:Verdict(n == 5, ("roll: Rare, Hide Uncounted off: all five, got %d"):format(n))
		-- Max Players 2: you (4th or 5th by pick) only with Always show your roll.
		At(5, { rollMaxPartyRare = 2 })
		n, found = Rows("Rare", you)
		r:Verdict(n == 2 and not found, ("roll: Rare, Max 2: two rows, not you, got %d (you %s)"):format(n, tostring(found)))
		At(5, { rollShowSelf = true })
		n, found = Rows("Rare", you)
		r:Verdict(n == 3 and found, ("roll: Rare, Max 2 + Always show your roll: three rows with you, got %d (you %s)"):format(n, tostring(found)))
		-- The lines under the players (Party/Dungeon's tick): "and N more".
		At(5, { rollFooterParty = true })
		card = preview:Drop("Rare")
		r:Verdict(card and card.passed:IsShown(), ("roll: Rare cut, Show selected count Party on: lines under, got %s"):format(tostring(card and card.passed:GetText())))
		At(5, { rollFooterParty = false })
		card = preview:Drop("Rare")
		r:Verdict(card and not card.passed:IsShown(), "roll: Rare cut, Show selected count Party off: no lines under")
		-- Items shown at once.
		At(5, { rollMaxPanels = 2 })
		r:Verdict(preview:Shown() == 2, ("roll: Items shown at once 2: two cards, got %d"):format(preview:Shown()))
		At(5, { rollMaxPanels = 4 })
		r:Verdict(preview:Shown() == 4, ("roll: Items shown at once 4, every drop wanted: four cards, got %d"):format(preview:Shown()))
		-- The cards go LINGER (3 s) after the roll.
		At(10)
		r:Verdict(preview:Shown() == 0, ("roll: 3.5 s after the roll: no cards, got %d"):format(preview:Shown()))
		-- Raid's tab: its own row (Max 3 of eight).
		preview:SetMode("Raid")
		At(6, { rollShowSelf = false })
		n = Rows("Rare")
		r:Verdict(n == 3, ("roll: Raid tab, Rare Max 3, eight players: three rows, got %d"):format(n))
		r:Set("rollShowSelf", true)
		preview:SetMode("Party")
		At(5)
		preview:ForcePoint("Rare")
		r:Sleep(0.25)
		r:Verdict(preview:Lit(), "roll: pointing at Rare lights its card")
		-- (Shown whole on the stage: run qf22c's shot had Rare's card lit at the
		-- board's foot, its title only.)
		local lit = preview:Drop("Rare")
		local stage = preview.stage
		local cb, ct = lit and lit:GetBottom(), lit and lit:GetTop()
		local sb, st = stage:GetBottom(), stage:GetTop()
		local k = lit and lit:GetEffectiveScale() / stage:GetEffectiveScale() or 1
		r:Verdict(cb and sb and cb * k >= sb - 1 and ct * k <= st + 1, ("roll: Rare's card pointed at, whole on the stage (%s-%s in %s-%s)")
			:format(tostring(cb and math.floor(cb * k)), tostring(ct and math.floor(ct * k)), tostring(sb and math.floor(sb)),
			tostring(st and math.floor(st))))
		preview:ForcePoint(nil)
	end,
	Lit = function(preview) return preview:Lit() end,
}
-- ==== END ROLL ====

-- ==== QUEST ====
-- Quest Vision (QuestMobs.lua's ns.MakeQuestVisionPreview): each tick set by
-- hand, the scene checked against the Vision's own answers (ns.QuestMobsShow,
-- ns.QuestVisionSetting, ns.OwnSoftIconShows, ns.TalkWindowPlace), the
-- mark's spot as PlateParts' RefreshQuestIcon picks it (left of the bar, left
-- of a name shown alone, else alone), the crate's light by QuestGlow's times.
local function QuestCase(r, preview, label, ticks, want)
	for key, value in pairs(ticks) do r:Set(key, value) end
	preview:Refresh()
	preview:SetScene(1)
	local s = preview:State()
	for _, unit in ipairs({ "farmer", "boar" }) do
		local got = s[unit]
		r:Verdict(got.plate == want.plate and got.name == want.name and got.mark == want.mark,
			("quest %s, %s: plate %s name %s mark %s (wanted %s %s %s)"):format(label, unit, tostring(got.plate),
				tostring(got.name), tostring(got.mark), tostring(want.plate), tostring(want.name), tostring(want.mark)))
	end
	-- (And as the real calls say: the plate by Nameplate, the name by Nameplate or Name.)
	local up = ns.Setting("questVision") and ns.db.handlePlates
	r:Verdict(s.boar.plate == (up and ns.QuestMobsShow("plate") or false)
		and s.boar.name == (up and (ns.QuestMobsShow("plate") or ns.QuestMobsShow("name")) or false),
		("quest %s: the boar's plate and name as ns.QuestMobsShow says"):format(label))
end
VP.quest = {
	page = "Quest Vision",
	settings = { questVision = true, handlePlates = true, questMobsMark = true, questMobsPlate = false,
		questMobsName = false, targetQuestIcon = true, plateAlwaysPartQuestIcon = false, questObjectGlow = true,
		hideObjectIcons = false, questTalk = true, questTalkPadGame = true, questTalkPlace = "head" },
	points = {
		{ "shows", "Quest mark (!)" },
		{ "markicon", "Enemy" },
		{ "glow", "Glow on quest objects", Before = function(preview) preview:SetScene(1) end },
		{ "talk", "Custom dialogue frames", Before = function(preview) preview:SetScene(7) end },
	},
	Rules = function(r, preview)
		local off = { questMobsMark = false, questMobsPlate = false, questMobsName = false, plateAlwaysPartQuestIcon = false }
		-- The mark alone: where the plate is, no plate, no name.
		QuestCase(r, preview, "mark alone", { questMobsMark = true }, { plate = false, name = false, mark = "alone" })
		-- With the plate: left of its bar.
		QuestCase(r, preview, "mark + plate", { questMobsPlate = true }, { plate = true, name = true, mark = "bar" })
		-- With the name alone: left of the name.
		QuestCase(r, preview, "mark + name", { questMobsPlate = false, questMobsName = true },
			{ plate = false, name = true, mark = "name" })
		-- No Quest mark: the Quest Icon row's ! only beside a name or plate shown.
		QuestCase(r, preview, "name + icon row", { questMobsMark = false, plateAlwaysPartQuestIcon = true },
			{ plate = false, name = true, mark = "name" })
		QuestCase(r, preview, "icon row alone", { questMobsName = false }, { plate = false, name = false, mark = nil })
		QuestCase(r, preview, "plate, no icon", { questMobsPlate = true, plateAlwaysPartQuestIcon = false },
			{ plate = true, name = true, mark = nil })
		-- The Nameplates page off: none of it on plates.
		QuestCase(r, preview, "Nameplates off", { handlePlates = false, questMobsMark = true },
			{ plate = false, name = false, mark = nil })
		r:Set("handlePlates", true)
		-- The target frame's icon: your target (the boar) is a quest mob.
		for _, on in ipairs({ true, false }) do
			r:Set("targetQuestIcon", on)
			preview:Refresh()
			preview:SetScene(1)
			r:Verdict(preview:State().targetIcon == (ns.QuestVisionSetting("targetQuestIcon") and true or false)
				and preview:State().targetIcon == on, "quest: the target frame's icon with Unit frame " .. tostring(on))
		end
		-- The crate's glow: lit, fading, gone with its mark staying; off: nothing.
		r:Set("questObjectGlow", true)
		preview:Refresh()
		local lightTime, lightFade = ns.QUEST_GLOW_LIGHT_TIME, ns.QUEST_GLOW_LIGHT_FADE
		r:Log(("quest: QuestGlow's light %s s, fade %s s"):format(tostring(lightTime), tostring(lightFade)))
		for _, at in ipairs({ { 1, 1 }, { lightTime + lightFade / 2, 0.5 }, { lightTime + lightFade + 0.5, 0 } }) do
			preview:SetScene(at[1])
			local s = preview:State()
			r:Verdict(math.abs(s.light - at[2]) < 0.02 and s.glowMark == true,
				("quest: the crate at %.1f s: light %.2f (wanted %.2f), mark %s"):format(at[1], s.light, at[2], tostring(s.glowMark)))
		end
		r:Set("questObjectGlow", false)
		preview:Refresh()
		preview:SetScene(1)
		r:Verdict(preview:State().light == 0 and not preview:State().glowMark, "quest: glow off, the crate gets nothing")
		r:Set("questObjectGlow", true)
		-- The game's icon over the object: as your own settings show it, gone with Hide object icons.
		for _, hide in ipairs({ false, true }) do
			r:Set("hideObjectIcons", hide)
			preview:Refresh()
			preview:SetScene(1)
			local want = GetCVar("SoftTargetIconGameObject") ~= nil and ns.OwnSoftIconShows(true) and true or false
			r:Verdict(preview:State().gear == want and not (hide and want),
				("quest: the game's object icon with Hide object icons %s: %s (wanted %s)"):format(tostring(hide),
					tostring(preview:State().gear), tostring(want)))
		end
		-- The talk: ours at its Bubble position, or the game's window where Quest talk puts it.
		for _, case in ipairs({ { true, "head" }, { true, "opposite" }, { true, "fixed" }, { false, "opposite" }, { false, "head" } }) do
			r:Set("questTalk", case[1])
			r:Set("questTalkPlace", case[2])
			preview:Refresh()
			preview:SetScene(preview.talkAt + 1)
			local s = preview:State()
			local mode = case[1] and "ours" or "game"
			local spot = case[1] and case[2] or (ns.TalkWindowPlace() or "fixed")
			r:Verdict(s.talk == mode and s.talkSpot == spot,
				("quest: talk %s, place %s: %s at %s (wanted %s at %s)"):format(tostring(case[1]), case[2], tostring(s.talk),
					tostring(s.talkSpot), mode, spot))
		end
		-- Quest Vision off: nothing of it.
		r:Set("questVision", false)
		preview:Refresh()
		preview:SetScene(1)
		local s = preview:State()
		r:Verdict(not s.boar.mark and not s.farmer.mark and not s.targetIcon and not s.glowMark and s.light == 0,
			"quest: Quest Vision off, nothing of it shows")
		-- Back as the points want them.
		for key in pairs(off) do r:Set(key, false) end
		r:Set("questVision", true)
		r:Set("questMobsMark", true)
		r:Set("targetQuestIcon", true)
		r:Set("questTalk", true)
		r:Set("questTalkPlace", "head")
		preview:Refresh()
		preview:SetScene(1)
	end,
	Lit = function(preview, id)
		local parts = preview.parts
		if id == "shows" then return parts.farmer.lit.on and parts.boar.lit.on end
		if id == "markicon" or id == "icon" then return parts.farmer.markLit.on or parts.boar.markLit.on end
		if id == "glow" or id == "objicons" then return parts.crateLit.on end
		if id == "talk" or id == "place" then return parts.talkLit.on end
	end,
}
-- ==== END QUEST ====

-- ==== RANGE ====
-- Range Vision (RangeLooks.lua's ns.MakeRangeVisionPreview): the
-- walk sought to its moments (3 steps out, just come in, in range, just gone
-- out, a friend), each When checked on Under you's row against what it means,
-- and the When function itself (RangeHint.lua's ns.RangeWhenShows, the live
-- CheckPlace's) asked straight. The master gate: on the friend nothing fires,
-- no plate look, no click. Range Vision off: nothing.
VP.range = {
	page = "Range Vision",
	settings = { handleRangeHint = true, rangeLookYou = "trail:chevrons", rangeLookPlate = "brackets",
		rangeLookEdge = "vignette", rangeLookCamera = "none", rangeLookClick = "tracer", rangeLookClickRing = false,
		rangePlaceWhenYou = "out", rangePlaceWhenPlate = "out", rangePlaceWhenEdge = "leave",
		rangePlaceWhenCamera = "in", rangePlaceWhenSelf = "out", rangePlaceWhenClick = "any" },
	points = { { "You", "Under you" }, { "Plate", "Nameplate" }, { "Edge", "Screen edge" }, { "Click", "Click" } },
	Rules = function(r, preview)
		local at = preview.walkAt
		-- The When function itself: coming in held ns.RANGE_ARRIVE_HOLD s, then gone; a friend never.
		local hold = ns.RANGE_ARRIVE_HOLD
		local pl = { wasIn = nil, heldUntil = 0 }
		ns.RangeWhenShows(pl, "arrive", false, true, true, "out of range", false, 2, 0)
		local inNow = ns.RangeWhenShows(pl, "arrive", false, true, false, "in range", true, 0, 0.1)
		local later = ns.RangeWhenShows(pl, "arrive", false, true, false, "in range", true, 0, 0.1 + hold + 0.1)
		local friend = ns.RangeWhenShows(pl, "in", false, false, false, "not an enemy", nil, 0, 5)
		r:Verdict(inNow == true and later == false and friend == false,
			("range: ns.RangeWhenShows: coming in %s, %.1f s on %s, a friend %s (wanted true, false, false)")
				:format(tostring(inNow), hold + 0.1, tostring(later), tostring(friend)))
		-- Each When on Under you's row, at each moment of the walk.
		local MOMENTS = { "out", "arrive", "inside", "left", "friend" }
		local WANT = { -- [when] = shown at out, arrive, inside, left, friend
			out = { true, false, false, true, false }, ["in"] = { false, true, true, false, false },
			arrive = { false, true, false, false, false }, leave = { false, false, false, true, false },
		}
		for _, when in ipairs({ "out", "in", "arrive", "leave" }) do
			r:Set("rangePlaceWhenYou", when)
			preview:Refresh()
			for i, moment in ipairs(MOMENTS) do
				preview:Seek(at[moment])
				local steps, isFriend, foe = preview:Walk()
				local got = preview.whenOf.You.show
				r:Verdict(got == WANT[when][i], ("range: When %s, %s (%d steps out, friend %s, foe %s): shown %s, wanted %s")
					:format(when, moment, steps, tostring(isFriend), tostring(foe), tostring(got), tostring(WANT[when][i])))
			end
		end
		r:Set("rangePlaceWhenYou", "out")
		preview:Refresh()
		-- The plate's look on the enemy out of range; nothing of it on the friend, no click either.
		preview:Seek(at.out)
		r:Verdict(preview.rig.plate:IsShown(), "range: the plate's brackets show on the enemy, out of range")
		preview:Seek(at.friend)
		local any = false
		for _, each in pairs(preview.whenOf) do any = any or each.show end
		r:Verdict(not any and not preview.rig.plate:IsShown() and preview.rig.click == nil,
			("range: a friend targeted: nothing fires (any shown %s, plate %s, click %s)"):format(tostring(any),
				tostring(preview.rig.plate:IsShown()), tostring(preview.rig.click ~= nil)))
		-- Click's own When (2026-12-12): a click out of range at 0.3 s, one in at 4.8.
		for _, case in ipairs({ { "any", true, true }, { "out", true, false }, { "in", false, true } }) do
			r:Set("rangePlaceWhenClick", case[1])
			preview:Refresh()
			preview:Seek(0.5)
			local out = preview.rig.click
			local outOk = (out ~= nil) == case[2] and (out == nil or out.reaches == false)
			preview:Seek(5.0)
			local inside = preview.rig.click
			r:Verdict(outOk and (inside ~= nil) == case[3] and (inside == nil or inside.reaches == true),
				("range: Click's When %s: a click out of range %s, in range %s"):format(case[1],
				case[2] and "plays" or "doesn't", case[3] and "plays" or "doesn't"))
		end
		r:Set("rangePlaceWhenClick", "any")
		preview:Refresh()
		-- Range Vision off: nothing anywhere.
		r:Set("handleRangeHint", false)
		preview:Refresh()
		preview:Seek(at.out)
		any = false
		for _, each in pairs(preview.whenOf) do any = any or each.show end
		r:Verdict(not any, "range: Range Vision off, nothing shows")
		r:Set("handleRangeHint", true)
		preview:Refresh()
		preview:Seek(at.out)
	end,
	Lit = function(preview, id) return preview.outline[id] ~= nil and preview.outline[id].on == true end,
}
-- ==== END RANGE ====

-- ==== EMOTE ====
-- Emote Vision (EmoteVision.lua's ns.MakeEmoteVisionPreview): its own card,
-- laid out by the real card's ns.EmoteVisionLay, for each moment's sample.
-- Checked against the real rules: the buttons are the moment's saved list
-- in order (EmotesFor: none twice, at most six, Same back the one they did,
-- as ns.EmoteVisionEmotes lists them), a moment switched off greyed and
-- skipped by the cycle, each card held How long it stays then fading out.
VP.emote = {
	page = "Emote Vision",
	settings = { emoteVisionRes = true, emoteVisionEmote = true, emoteVisionTrade = true, emoteVisionHold = 10,
		emoteVisionResEmotes = "THANK,KNEEL,CHEER", emoteVisionEmoteEmotes = "SAME,WAVE,SMILE",
		emoteVisionTradeEmotes = "THANK,BOW", emoteVisionLook = "classic" },
	points = {
		{ "Res", "You're brought back to life" },
		{ "Emote", "Someone emotes at you" },
		{ "Trade", "A trade goes through" },
	},
	Rules = function(r, preview)
		-- On screen, not just laid out (run qb077: every rule passed, the stage
		-- empty in both shots): the card shown, its alpha, inside the stage, and
		-- over the preview's own backdrop (level, strata); each fact logged.
		local function OnScreen(label, wantAlpha)
			local card, holder, stage = preview:Card(), preview:Holder(), preview.stage
			local function Rect(f)
				local s, l, b, w, h = f:GetEffectiveScale(), f:GetRect()
				if not (l and w) then return nil end
				return l * s, (l + w) * s, b * s, (b + h) * s
			end
			r:Fields("emote " .. label, {
				preview = function() return ("level %d %s alpha %.2f"):format(preview:GetFrameLevel(), preview:GetFrameStrata(),
					preview:GetEffectiveAlpha()) end,
				holder = function() return ("level %d %s shown %s visible %s alpha %.2f"):format(holder:GetFrameLevel(),
					holder:GetFrameStrata(), tostring(holder:IsShown()), tostring(holder:IsVisible()), holder:GetEffectiveAlpha()) end,
				card = function() return ("level %d %s shown %s visible %s alpha %.2f scale %.2f size %dx%d"):format(
					card:GetFrameLevel(), card:GetFrameStrata(), tostring(card:IsShown()), tostring(card:IsVisible()),
					card:GetEffectiveAlpha(), card:GetScale(), card:GetWidth(), card:GetHeight()) end,
				rects = function()
					local cl, cr, cb, ct = Rect(card)
					local sl, sr, sb, st = Rect(stage)
					local hl, hr, hb, ht = Rect(holder)
					return ("card %s-%s x %s-%s, holder %s-%s x %s-%s, stage %s-%s x %s-%s"):format(tostring(cl), tostring(cr),
						tostring(cb), tostring(ct), tostring(hl), tostring(hr), tostring(hb), tostring(ht), tostring(sl), tostring(sr),
						tostring(sb), tostring(st))
				end,
				-- (Run qcab2: the card shown, sized, with no rect, after it was set
				-- on the holder's middle: each one's points, by name.)
				points = function()
					local function Points(f, what)
						local out = {}
						for i = 1, ns.NumPoints(f) do
							local point, rel, relPoint, x, y = f:GetPoint(i)
							local name = rel == holder and "holder" or rel == preview and "preview" or rel == stage and "stage"
								or rel == card and "card" or (rel and rel.GetName and rel:GetName()) or tostring(rel)
							out[#out + 1] = ("%s->%s.%s(%.0f,%.0f)"):format(tostring(point), tostring(name), tostring(relPoint),
								x or 0, y or 0)
						end
						return what .. " " .. ns.NumPoints(f) .. ": " .. table.concat(out, " ")
					end
					return Points(card, "card") .. "; " .. Points(holder, "holder") .. "; parents card "
						.. tostring(card:GetParent() == holder and "holder" or card:GetParent()) .. ", holder "
						.. tostring(holder:GetParent() == stage and "stage" or holder:GetParent()) .. "; guard fired "
						.. tostring(preview.emoteGuard or 0)
				end,
			})
			r:Verdict(card:IsVisible() and holder:IsVisible(), ("emote %s: the card shown (card %s, holder %s)"):format(label,
				tostring(card:IsVisible()), tostring(holder:IsVisible())))
			local alpha = card:GetEffectiveAlpha()
			r:Verdict(alpha > wantAlpha, ("emote %s: the card's alpha %.2f (over %.2f wanted)"):format(label, alpha, wantAlpha))
			local cl, cr, cb, ct = Rect(card)
			local sl, sr, sb, st = Rect(stage)
			r:Verdict(cl and sl and cl >= sl - 1 and cr <= sr + 1 and cb >= sb - 1 and ct <= st + 1 and cr - cl > 20,
				("emote %s: the card inside the stage, not a sliver (card %s-%s x %s-%s, stage %s-%s x %s-%s)"):format(label,
				tostring(cl), tostring(cr), tostring(cb), tostring(ct), tostring(sl), tostring(sr), tostring(sb), tostring(st)))
			r:Verdict(holder:GetFrameStrata() == preview:GetFrameStrata() and holder:GetFrameLevel() > preview:GetFrameLevel()
				and card:GetFrameLevel() > preview:GetFrameLevel(), ("emote %s: drawn over the preview's backdrop (levels: preview %d, holder %d, card %d; strata %s, %s)")
				:format(label, preview:GetFrameLevel(), holder:GetFrameLevel(), card:GetFrameLevel(), preview:GetFrameStrata(),
				holder:GetFrameStrata()))
		end
		preview:Pause(true)
		preview:ForcePoint(nil)
		preview:Refresh()
		OnScreen("cycling, paused", 0.5)
		preview:ForcePoint("Res")
		r:Sleep(0.25)
		OnScreen("Res pointed at", 0.5)
		r:Shot("emote: Res pointed at, its card", { behind = SettingsPanel })
		preview:ForcePoint(nil)
		local function Tokens(id)
			preview:ForcePoint(id)
			local _, buttons = preview:Card()
			local list = {}
			for i, button in ipairs(buttons or {}) do list[i] = tostring(button.token) end
			return table.concat(list, ",")
		end
		local function Set(key, value)
			r:Set(key, value)
			preview:Refresh()
		end
		Set("emoteVisionResEmotes", "BOW,THANK,CHEER,WAVE")
		local got = Tokens("Res")
		r:Verdict(got == "BOW,THANK,CHEER,WAVE" and got == table.concat(ns.EmoteVisionEmotes("Res"), ","),
			("emote: Res's buttons in its saved order: %s, wanted BOW,THANK,CHEER,WAVE (the real list: %s)")
				:format(got, table.concat(ns.EmoteVisionEmotes("Res"), ",")))
		Set("emoteVisionResEmotes", "BOW,THANK,CHEER,WAVE,SMILE,HUG,KNEEL")
		got = Tokens("Res")
		r:Verdict(got == "BOW,THANK,CHEER,WAVE,SMILE,HUG", ("emote: seven saved, six buttons at most: %s"):format(got))
		Set("emoteVisionResEmotes", "BOW,BOW,THANK")
		got = Tokens("Res")
		r:Verdict(got == "BOW,THANK", ("emote: none twice: %s, wanted BOW,THANK"):format(got))
		Set("emoteVisionEmoteEmotes", "SAME,SMILE")
		got = Tokens("Emote")
		r:Verdict(got == "WAVE,SMILE", ("emote: Same back is the one they did (Pip waves): %s, wanted WAVE,SMILE"):format(got))
		-- Off: greyed when pointed at, never in the cycle.
		Set("emoteVisionRes", false)
		preview:ForcePoint("Res")
		local card = preview:Card()
		r:Verdict(preview.shownOff and card:GetAlpha() < 0.5, ("emote: Res off, pointed at: greyed, alpha %.2f"):format(card:GetAlpha()))
		preview:ForcePoint(nil)
		local seenRes, seen = false, {}
		for _ = 1, 40 do
			local id = preview:Advance()
			if id == "Res" then seenRes = true end
			seen[#seen + 1] = tostring(id)
		end
		r:Verdict(not seenRes, "emote: Res off: not in the cycle (" .. table.concat(seen, " ", 1, math.min(#seen, 20)) .. ")")
		Set("emoteVisionRes", true)
		-- How long it stays 2 s: the same card at 1.5 s, the next once it's held 2 s and faded out (0.4 s).
		Set("emoteVisionHold", 2)
		local first = preview:Advance()
		preview:Refresh()
		for _ = 1, 15 do preview:Step(0.1) end
		preview:Refresh()
		local at15 = preview.shownId
		for _ = 1, 15 do preview:Step(0.1) end
		preview:Refresh()
		r:Verdict(at15 == first and preview.shownId ~= first, ("emote: Hold 2 s: %s at 1.5 s (wanted %s), %s at 3 s (wanted the next)")
			:format(tostring(at15), tostring(first), tostring(preview.shownId)))
		Set("emoteVisionHold", 10)
	end,
	Lit = function(preview) return preview:Lit() end,
}
-- ==== END EMOTE ====

-- ==== DAMAGE ====
-- Damage Vision (DamageVision.lua's ns.MakeDamageVisionPreview, the dev
-- copy's page): a copy of the display drawn by the real Draw for made-up
-- fights of five (you, Mage, Rogue, Hunter, Priest), set by hand here. Checked
-- against the real rules: your place (#2 of 5, #2, none), the gap bar's full
-- the one ahead, the crown at #1, Count from's session (SessionType), Boss
-- fights only and Stays after a fight (Allowed), the ladder's rows (FillRows:
-- you in the last row with your place when further down).
VP.damage = {
	page = "Damage Vision",
	settings = { damageVisionStyle = "gap", damageVisionPlace = true, damageVisionPlaceOf = true, damageVisionHold = 5,
		damageVisionDuring = "all", damageVisionFrom = "boss", damageVisionLadderRows = 3,
		damageVisionLadderNames = false, damageVisionLook = true, damageVisionCrown = true },
	points = {
		{ "hold", "Stays after a fight" },
		{ "place", "Show:" },
	},
	Rules = function(r, preview)
		local copy = preview:Copy()
		local L = ns.L
		local behind = { 900, 1000, 500, 400, 100 } -- (you #2, Mage ahead)
		local ahead = { 1200, 1000, 500, 400, 100 } -- (you #1)
		local function Fight(totals, fighting, boss, since)
			preview:Refresh()
			preview:SetFight(totals, fighting, boss, since)
		end
		local function Max(bar) local _, max = bar:GetMinMaxValues() return max end
		-- Your place, out of how many; the gap bar full at the one ahead (the run's: x3, Count from boss, not a boss).
		Fight(behind, true, false)
		r:Verdict(copy.place:GetText() == L["#%d of %d"]:format(2, 5) and copy.place:IsShown(),
			("damage: #2 of 5, got %q"):format(tostring(copy.place:GetText())))
		r:Verdict(preview:Counted() == "run" and Max(copy.gap) == 3000, ("damage: Count from boss, not a boss: the run's, gap full at 3000, got %s, %s")
			:format(preview:Counted(), tostring(Max(copy.gap))))
		r:Set("damageVisionPlaceOf", false)
		Fight(behind, true, false)
		r:Verdict(copy.place:GetText() == "#2", ("damage: Out of how many off: #2, got %q"):format(tostring(copy.place:GetText())))
		r:Set("damageVisionPlace", false)
		Fight(behind, true, false)
		r:Verdict(not copy.place:IsShown(), "damage: Your place off: no place shown")
		r:Set("damageVisionPlace", true)
		r:Set("damageVisionPlaceOf", true)
		-- You lead: #1, the crown, the bar full at yours.
		Fight(ahead, true, false)
		r:Verdict(copy.place:GetText() == L["#%d of %d"]:format(1, 5) and copy.crown:IsShown() and Max(copy.gap) == 3600,
			("damage: leading: %q, crown %s, gap full %s (wanted #1 of 5, shown, 3600)")
				:format(tostring(copy.place:GetText()), tostring(copy.crown:IsShown()), tostring(Max(copy.gap))))
		-- Count from: each fight's; a boss's own, during and after it.
		r:Set("damageVisionFrom", "fight")
		Fight(ahead, true, false)
		r:Verdict(preview:Counted() == "fight" and Max(copy.gap) == 1200, ("damage: Each fight: this fight's, got %s, %s")
			:format(preview:Counted(), tostring(Max(copy.gap))))
		r:Set("damageVisionFrom", "boss")
		Fight(ahead, true, true)
		local during = preview:Counted()
		Fight(ahead, false, true, 1)
		r:Verdict(during == "fight" and preview:Counted() == "fight", ("damage: This boss only, a boss: its own during (%s) and after (%s)")
			:format(during, preview:Counted()))
		r:Set("damageVisionFrom", "run")
		Fight(ahead, true, true)
		r:Verdict(preview:Counted() == "run", "damage: The whole run: the run's in a boss fight too")
		r:Set("damageVisionFrom", "boss")
		-- Boss fights only; Stays after a fight.
		r:Set("damageVisionDuring", "boss")
		Fight(behind, true, false)
		local trash = preview:Wanted()
		Fight(behind, true, true)
		r:Verdict(not trash and preview:Wanted(), ("damage: Boss fights only: a fight %s, a boss %s (wanted no, yes)")
			:format(tostring(trash), tostring(preview:Wanted())))
		r:Set("damageVisionDuring", "all")
		Fight(behind, false, false, 4)
		local still = preview:Wanted()
		Fight(behind, false, false, 6)
		r:Verdict(still and not preview:Wanted(), ("damage: Stays 5 s: 4 s after %s, 6 s after %s (wanted yes, no)")
			:format(tostring(still), tostring(preview:Wanted())))
		-- The ladder: three rows, you 5th in the last with your place (no names).
		r:Set("damageVisionStyle", "ladder")
		Fight({ 100, 1000, 900, 800, 700 }, true, false)
		local rows = copy.ladder.rows
		r:Verdict(copy.ladder:IsShown() and rows[3]:IsShown() and not rows[4]:IsShown() and rows[3].name:GetText() == "5.",
			("damage: ladder, Rows 3, you 5th: rows shown %s %s %s, last %q (wanted 5.)"):format(tostring(rows[2]:IsShown()),
				tostring(rows[3]:IsShown()), tostring(rows[4]:IsShown()), tostring(rows[3].name:GetText())))
		r:Set("damageVisionStyle", "race")
		Fight(behind, true, false)
		r:Verdict(copy.race:IsShown() and not copy.gap:IsShown(), "damage: Race track: the track, not the gap bar")
		r:Set("damageVisionStyle", "gap")
		Fight(behind, true, false)
	end,
	Lit = function(preview) return preview:Lit() end,
}
-- ==== END DAMAGE ====

-- ==== DUEL ====
-- Duel Vision (Effects.lua's ns.MakeDuelVisionPreview): Varian and Jaina's
-- made-up duel, ShowOverlay's parts by their ticks. Varian polymorphed 4-7 s;
-- instants: Varian 1.8, 3.0, 7.3 s, Jaina 2.6, 3.5, 6.0 s (each 4.5 s, the
-- last 3); over at 8.6 s, Varian wins (Jaina flees every other round), the
-- result 6 s, then the plates fade. A second duel at once (plates 3, 4:
-- Thrall and Sylvanas, its own color) ends at 6.2 s, Sylvanas the winner,
-- never fled, no crowd control; its plates fade at 12.2 s.
VP.duel = {
	page = "Duel Vision",
	settings = { duelCC = true, duelInstants = true, duelInstantNames = true, duelHideOthers = true },
	points = {
		{ "cc", "Crowd control" },
		{ "instants", "Instant spells" },
		{ "names", "Spell names" },
		{ "hide", "Hide other duels" },
	},
	Rules = function(r, preview)
		local function At(t, set, fled)
			for key, value in pairs(set or {}) do r:Set(key, value) end
			preview:SetTime(t, fled)
		end
		local function Plate(i) return preview:Plate(i) end
		At(1)
		local badge1, _, cc1 = Plate(1)
		local badge2 = Plate(2)
		r:Verdict(badge1 == "class" and badge2 == "class" and not cc1, ("duel: 1 s in: class badges, no crowd control, got %s/%s cc %s"):format(tostring(badge1), tostring(badge2), tostring(cc1)))
		-- Crowd control: with its tick, while held, never once it's over.
		At(5, { duelCC = true })
		_, _, cc1 = Plate(1)
		local _, _, cc2 = Plate(2)
		r:Verdict(cc1 and math.abs(cc1 - 2) < 0.05 and not cc2, ("duel: 5 s, Crowd control on: Varian's icon, 2 s left, none on Jaina, got %s / %s"):format(tostring(cc1), tostring(cc2)))
		-- (Run qb077's shot: a dark square. Its icon set, the swipe over 2/3 of it, as the real one's.)
		local art, ccShown, swipe = preview:CCArt(1)
		r:Verdict(ccShown and art ~= nil, ("duel: the crowd control icon shown has its texture, got %s (swipe %s)"):format(tostring(art), tostring(swipe)))
		At(5, { duelCC = false })
		_, _, cc1 = Plate(1)
		r:Verdict(not cc1, "duel: 5 s, Crowd control off: no icon")
		r:Set("duelCC", true)
		-- Instants: the last 3 used, each while its 4.5 s last; names with their tick.
		At(3.2, { duelInstants = true, duelInstantNames = true })
		local _, _, _, n1, name1 = Plate(1)
		local _, _, _, n2 = Plate(2)
		r:Verdict(n1 == 2 and n2 == 1 and name1, ("duel: 3.2 s: Varian 2 icons, Jaina 1, a name, got %d/%d name %s"):format(n1, n2, tostring(name1)))
		At(7.5)
		_, _, _, n1 = Plate(1)
		_, _, _, n2 = Plate(2)
		r:Verdict(n1 == 1 and n2 == 2, ("duel: 7.5 s: Varian 1 (3.0 s one just out), Jaina 2, got %d/%d"):format(n1, n2))
		At(3.2, { duelInstantNames = false })
		_, _, _, n1, name1 = Plate(1)
		r:Verdict(n1 == 2 and not name1, ("duel: Spell names off: icons, no name, got %d name %s"):format(n1, tostring(name1)))
		At(3.2, { duelInstants = false, duelInstantNames = true })
		_, _, _, n1, name1 = Plate(1)
		r:Verdict(n1 == 0 and not name1, ("duel: Instant spells off: no icons, no name, got %d name %s"):format(n1, tostring(name1)))
		r:Set("duelInstants", true)
		-- The end: crown and Won, cross and Lost (or Fled); no crowd control or instants.
		At(9)
		local b1, t1, c1, i1 = Plate(1)
		local b2, t2, c2, i2 = Plate(2)
		local L = ns.L
		r:Verdict(b1 == "won" and t1 == L["Won"] and b2 == "lost" and t2 == L["Lost"] and not c1 and not c2 and i1 == 0 and i2 == 0,
			("duel: over: Won / Lost, nothing else, got %s %s / %s %s, cc %s %s, instants %d %d"):format(tostring(b1), tostring(t1),
				tostring(b2), tostring(t2), tostring(c1), tostring(c2), i1, i2))
		At(9, nil, true)
		b2, t2 = Plate(2)
		r:Verdict(b2 == "fled" and t2 == L["Fled"], ("duel: fled: Jaina's Fled, got %s %s"):format(tostring(b2), tostring(t2)))
		-- The result held 6 s, then the plates fade.
		At(14)
		local a14 = select(6, Plate(1))
		At(16)
		local a16 = select(6, Plate(1))
		r:Verdict(a14 > 0.99 and a16 < a14, ("duel: plates held through the result (14 s %.2f), fading after (16 s %.2f)"):format(a14, a16))
		-- The second duel: there from the start, no crowd control, over on its own
		-- (at 7 s Sylvanas won, Thrall lost, Varian and Jaina still dueling), faded
		-- first, and never Fled (only the first duel's loser flees).
		At(1)
		local s3, s4 = Plate(3), Plate(4)
		r:Verdict(s3 == "class" and s4 == "class", ("duel: second duel shown at 1 s with class badges, got %s/%s"):format(tostring(s3), tostring(s4)))
		At(5, { duelCC = true })
		local _, _, cc3 = Plate(3)
		local _, _, cc4 = Plate(4)
		r:Verdict(not cc3 and not cc4, ("duel: 5 s: no crowd control in the second duel, got %s / %s"):format(tostring(cc3), tostring(cc4)))
		At(7)
		local v1, v2 = Plate(1), Plate(2)
		local w3, x3 = Plate(3)
		local w4, x4, _, i4 = Plate(4)
		r:Verdict(w4 == "won" and x4 == L["Won"] and w3 == "lost" and x3 == L["Lost"] and i4 == 0 and v1 == "class" and v2 == "class",
			("duel: 7 s: second duel over (Sylvanas %s %s, Thrall %s %s, instants %d) while the first goes on (%s/%s)"):format(tostring(w4),
				tostring(x4), tostring(w3), tostring(x3), i4, tostring(v1), tostring(v2)))
		At(7, nil, true)
		w3 = Plate(3)
		r:Verdict(w3 == "lost", ("duel: fled round: the second duel's loser still Lost, got %s"):format(tostring(w3)))
		At(13)
		local f1, f3 = select(6, Plate(1)), select(6, Plate(3))
		r:Verdict(f1 > 0.99 and f3 < 1, ("duel: 13 s: second duel fading (%.2f), first held (%.2f)"):format(f3, f1))
		At(5)
	end,
	Lit = function(preview, id) return preview:Lit(id) end,
}
-- ==== END DUEL ====

local VP_ORDER = { "vitals", "roll", "quest", "range", "emote", "damage", "duel" }
local vpKeys = {}
do
	local seen = {}
	for _, id in ipairs(VP_ORDER) do
		for key in pairs(VP[id] and VP[id].settings or {}) do
			if not seen[key] then seen[key] = true vpKeys[#vpKeys + 1] = key end
		end
	end
	for _, key in ipairs({ "stylePreviewOut" }) do
		if not seen[key] then seen[key] = true vpKeys[#vpKeys + 1] = key end
	end
	table.sort(vpKeys)
end

-- The page's canvas (Options.lua's CreateScrollPage: .scroll and .content).
local function VpCanvas(preview)
	local each = preview
	while each and not (each.scroll and each.content) do each = each:GetParent() end
	return each
end
-- The page open on the preview's tab, settled, scrolled to its top, paused.
local function VpOpened(r, id)
	local entry = ns.visionPreviews and ns.visionPreviews[id]
	if not (entry and entry.preview and entry.preview:IsVisible()) then
		r:Set("stylePreviewOut", nil) -- (popped out, it's off the page)
		for key, value in pairs(VP[id] and VP[id].settings or {}) do r:Set(key, value) end
		ns.TestKit.CloseSettings()
		local spec = VP[id] or {}
		ns.OpenOptions(spec.page or (entry and entry.page) or id)
		r:Sleep(1)
		entry = ns.visionPreviews and ns.visionPreviews[id]
	end
	if not (entry and entry.preview) then return nil end
	if entry.Main then entry.Main() end
	r:Sleep(0.3)
	local canvas = VpCanvas(entry.preview)
	if canvas and canvas.scroll then canvas.scroll:SetVerticalScroll(0) end
	r:Sleep(0.2)
	return entry, canvas
end
-- A row's words (its own and its children's, one level down).
local function VpLabel(row)
	local words = {}
	local function Regions(frame)
		for _, region in ipairs({ frame:GetRegions() }) do
			if region.GetText and region:IsVisible() then
				local text = region:GetText()
				if type(text) == "string" and text ~= "" then words[#words + 1] = text end
			end
		end
	end
	if row.GetText and row:GetText() then words[#words + 1] = row:GetText() end
	Regions(row)
	for _, child in ipairs({ row:GetChildren() }) do Regions(child) end
	return table.concat(words, " | ")
end

local function VpStep(r, id)
	local spec = VP[id]
	if not spec then return r:Fail(id .. ": no section in the test") end
	local entry, canvas = VpOpened(r, id)
	if not entry then return r:Fail(id .. ": no preview on its page (ns.visionPreviews." .. id .. ")") end
	local preview = entry.preview
	preview:Pause(true)
	preview:ForcePoint(nil)
	-- (A page behind its off card (entry.Gated: why, else nil; Damage Vision's
	-- with the game's Damage Meter off): the preview hidden with the page's
	-- rows, not held over the card (run qb077). The game's setting is left as
	-- the player has it: the kit has no put-back for a game option.)
	local gated = entry.Gated and entry.Gated()
	if gated then
		r:Verdict(not preview:IsShown() and not (preview.pin and preview.pin.on),
			("%s: %s: the preview hidden with the page (shown %s, held %s)"):format(id, gated, tostring(preview:IsShown()),
			tostring(preview.pin and preview.pin.on)))
		r:Shot(id .. ": its page behind the off card, no preview", { behind = SettingsPanel })
		r:Skip(id .. ": its rules and points: " .. gated .. " on this character (the test doesn't change the game's setting)")
		return
	end
	r:Verdict(preview:IsVisible(), id .. ": the preview shows")
	r:Log(("%s: preview %.0f x %.0f"):format(id, preview:GetWidth(), preview:GetHeight()))
	if canvas then
		local hits = r:Overlaps(preview, canvas)
		r:Verdict(#hits == 0, id .. ": the preview overlaps nothing: " .. (#hits > 0 and table.concat(hits, ", ") or "clear"))
	end
	-- (Every part of its stage shown has a spot on screen, 3 levels down: run
	-- q737f's Range stage drew nothing and every check passed. Fixes the
	-- preview made itself, and Emote's card guard, logged on their own: the
	-- run's fields line cut "guard fired" off.)
	r:Sleep(0.6) -- (a settings read: the stage mended once if it needs it)
	local lost = {}
	local function Walk(frame, depth, path)
		for i, child in ipairs({ frame:GetChildren() }) do
			if child:IsShown() and ns.NumPoints(child) > 0 then
				if not child:GetLeft() then lost[#lost + 1] = path .. "." .. i .. " " .. child:GetObjectType() end
				if depth < 3 then Walk(child, depth + 1, path .. "." .. i) end
			end
		end
	end
	if not preview.stage:GetLeft() then lost[#lost + 1] = "stage itself" end
	Walk(preview.stage, 1, "stage")
	r:Log(("%s: the stage itself set again %d (placed %s); its parts %d (the last one placed %s); Emote card guard %d")
		:format(id, preview.stageFixes or 0, tostring(preview.stageFixedOk), preview.rectFixes or 0,
		tostring(preview.rectFixedOk), preview.emoteGuard or 0))
	r:Verdict(#lost == 0, ("%s: every stage part shown has a spot on screen (%d without: %s)"):format(id, #lost,
		#lost > 0 and table.concat(lost, ", ") or "none"))
	r:Shot(id .. ": the preview on its page", { behind = SettingsPanel })
	-- (Called straight, not in a pcall: Rules sleep (r:Sleep yields), and a
	-- pcall can't be yielded across in 5.1. Run q682c: Vitals' and Emote's
	-- rules stopped there. The kit catches a step's error itself.)
	if spec.Rules then spec.Rules(r, preview, entry) end
	preview:Pause(true)
	local plain = tostring(preview.say:GetText())
	r:Log(id .. ": words, nothing pointed at: " .. plain)
	for i, point in ipairs(spec.points or {}) do
		local pid, label = point[1], point[2]
		if point.mode ~= nil and preview.SetMode then preview:SetMode(point.mode) end
		if point.Before then point.Before(preview, entry) end
		-- (Any row watched for it whose words carry the label, shown: run q682c,
		-- Range's place card's first watched part was a When pill, "While out".)
		local row, words = preview:WatchedRow(pid), ""
		for _, each in ipairs(preview:WatchedRows(pid)) do
			local text = VpLabel(each)
			if each:IsVisible() and text:find(label, 1, true) then row, words = each, text break end
			if words == "" then words = text end
		end
		r:Verdict(row and row:IsVisible() and words:find(label, 1, true) ~= nil,
			("%s: the row watched for %s is the page's own (%q in %q)"):format(id, pid, label, words))
		preview:ForcePoint(pid)
		r:Sleep(0.25)
		local said = tostring(preview.say:GetText())
		-- (Words naming the part, or new ones: run qcab2, Range's words with
		-- nothing pointed at already told of its Nameplate, its first one on.)
		r:Verdict(spec.quiet and said == "" or said ~= "" and (said ~= plain or said:find(label, 1, true) ~= nil),
			("%s: pointing at %s: %s"):format(id, pid, said))
		if spec.Lit then r:Verdict(spec.Lit(preview, pid), id .. ": " .. pid .. "'s part lit") end
		if i == 1 then r:Shot(id .. ": pointing at " .. pid, { behind = SettingsPanel }) end
		preview:ForcePoint(nil)
	end
	if spec.After then spec.After(preview, entry) end
	preview:Pause(false)
end

ns.TestKit.Define({
	name = "vispreview",
	key = "visPreviewTest",
	title = "Vision pages: their previews",
	about = "the live previews on Vitals, Roll, Quest, Range, Emote, Damage and Duel Vision's pages: placement, rules, pointing, scroll, cost",
	needs = "nothing: anywhere, out of a fight",
	gamepad = false,
	settings = vpKeys,
	steps = {
		{ key = "vitals", title = "Vitals Vision's preview", handsOff = true, run = function(r) VpStep(r, "vitals") end },
		{ key = "roll", title = "Roll Vision's preview", handsOff = true, run = function(r) VpStep(r, "roll") end },
		{ key = "quest", title = "Quest Vision's preview", handsOff = true, run = function(r) VpStep(r, "quest") end },
		{ key = "range", title = "Range Vision's preview", handsOff = true, run = function(r) VpStep(r, "range") end },
		{ key = "emote", title = "Emote Vision's preview", handsOff = true, run = function(r) VpStep(r, "emote") end },
		{ key = "damage", title = "Damage Vision's preview", handsOff = true, run = function(r) VpStep(r, "damage") end },
		{ key = "duel", title = "Duel Vision's preview", handsOff = true, run = function(r) VpStep(r, "duel") end },
		{ key = "scroll", title = "each page scrolled: the preview held, back after", handsOff = true, run = function(r)
			for _, id in ipairs(VP_ORDER) do
				local entry, canvas = VpOpened(r, id)
				local preview = entry and entry.preview
				local gated = entry and entry.Gated and entry.Gated()
				if gated then
					-- (Behind its off card: scrolled, nothing held over the card.)
					local scroll = canvas and canvas.scroll
					if scroll then
						scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange() or 0, 500))
						ns.DevPinSettled(r)
					end
					r:Verdict(not preview:IsShown() and not (preview.pin and preview.pin.on),
						("%s: %s, scrolled: the preview not held over the card (shown %s, held %s)"):format(id, gated,
						tostring(preview:IsShown()), tostring(preview.pin and preview.pin.on)))
					if scroll then scroll:SetVerticalScroll(0) ns.DevPinSettled(r) end
				elseif not (preview and canvas and canvas.scroll) then
					r:Fail(id .. ": no preview or page to scroll")
				elseif not preview.pin then
					r:Verdict(not ns.StylePopout, id .. ": a Style pin made for the preview")
				else
					-- (The pin's own scroll, the one DevPinBack reads after: run qcab2's
					-- before came from the page canvas's, on tabbed Vitals maybe another.)
					local scroll = preview.pin.scroll or canvas.scroll
					r:Log(("%s: the pin's scroll %s the page canvas's"):format(id,
						preview.pin.scroll == canvas.scroll and "is" or "is not"))
					-- (Steady first: run qcab2 took Vitals' 537.79 as the page, just
					-- opened, still laid itself out; 81 in its own step, 484.44 after.)
					local range, was = scroll:GetVerticalScrollRange() or 0, -1
					for _ = 1, 20 do
						if math.abs(range - was) < 0.5 then break end
						r:Sleep(0.1)
						was, range = range, scroll:GetVerticalScrollRange() or 0
					end
					r:Log(("%s: scroll range %.2f, steady"):format(id, range))
					-- (Which length is the page's: run q737f, Vitals 545.41 before, 457.17
					-- after; the shot held shows blank space under its last rows.)
					local content = scroll:GetScrollChild()
					local tall = content and content:GetHeight() or 0
					if content then
						r:Log(("%s: before (view %.1f): %s"):format(id, scroll:GetHeight() or 0, VpLowest(content, preview)))
					end
					scroll:SetVerticalScroll(math.min(range, 500))
					ns.DevPinSettled(r)
					local spotTop, viewTop = preview.stackSpot:GetTop(), scroll:GetTop()
					local past = spotTop and viewTop and spotTop > viewTop + 1
					if not past then
						r:Verdict(not preview.pin.on, ("%s: scrolls %d, its spot still in view: not held (on %s)")
							:format(id, range, tostring(preview.pin.on)))
					else
						ns.DevPinHeld(r, preview, ("%s (scrolled %d of %d)"):format(id, math.min(range, 500), range))
						r:Shot(id .. " scrolled: the preview held", { behind = SettingsPanel })
					end
					scroll:SetVerticalScroll(0)
					ns.DevPinSettled(r)
					-- (The page's length is its scroll child's height: run qfe9a, Vitals'
					-- content 634 before and after, the scroll range 545.76 then 451.07, the
					-- view's own height read off it. Range and view height logged.)
					if content then
						r:Log(("%s: after (range %.2f, view %.1f): %s"):format(id, scroll:GetVerticalScrollRange() or 0,
							scroll:GetHeight() or 0, VpLowest(content, preview)))
						r:Verdict(math.abs(content:GetHeight() - tall) <= 1, ("%s: the page as long as before (%.2f tall, %.2f before)")
							:format(id, content:GetHeight(), tall))
					end
					if past then ns.DevPinBack(r, preview, id, nil) end
				end
			end
		end },
		{ key = "cost", title = "each preview's cost", handsOff = true, run = function(r)
			for _, id in ipairs(VP_ORDER) do
				local entry = VpOpened(r, id)
				local preview = entry and entry.preview
				if not preview then
					r:Fail(id .. ": no preview")
				else
					preview:Pause(false)
					local tick = preview:GetScript("OnUpdate")
					-- (A warm-up first: the first reads may make a word table.)
					for _ = 1, 10 do tick(preview, 0.11) end
					local before = collectgarbage("count")
					local start = debugprofilestop()
					for _ = 1, 100 do tick(preview, 0.11) end
					local ms = (debugprofilestop() - start) / 100
					local kb = collectgarbage("count") - before
					r:Log(("%s: 100 ticks (a read every 5th): %.3f ms a tick, %.1f KB made (%.0f bytes a tick)")
						:format(id, ms, kb, kb * 1024 / 100))
					r:Verdict(ms < 0.2, ("%s: %.3f ms a tick (under 0.2 wanted)"):format(id, ms))
				end
			end
			ns.TestKit.CloseSettings()
		end },
	},
})
