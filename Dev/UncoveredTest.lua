-- /cine debug uncoveredcheck: the uncovered-frames finder (Dev/Uncovered.lua,
-- /cine debug uncovered) proving itself. Nothing to do, gamepad UI on (the
-- frames it was made for, the LB prompt on the party frames, 2026-12-14).
-- Steps:
--   decoys    stand-ins of the game's frames: one drawing on UIParent, a box
--             drawing nothing with a drawing child named only by a global
--             table (as RaidTargetingFreeSelection.raidTargetingFooter.
--             inputLegend), and two children of a faded frame, one ignoring
--             its alpha. Listed: the drawing one, the child by its global
--             path, the one ignoring the fade. Not: the box, the plain child,
--             a frame of ours (PASS/FAIL)
--   rowsfade  CineMode on, the rows below hidden (2026-12-16, the finds of
--             run q9b1e and the rows made for them): the XP bar slot's art,
--             the minimap header's tracking square and zone bar read alpha
--             0; Raid warnings, the external defensives, the center-screen
--             widgets, the alternate power buff timers, the archaeology bar,
--             the text to speech button and the LB prompt (when the game has
--             made it) are ours and gone; where the bags' currency box sits
--             (PASS/FAIL; a frame the game hasn't shown is logged, not judged)
--   squares   CineMode on: the header kept and the tracking button and calendar
--             hidden, their dark squares gone with them; the other way round,
--             up with them (PASS/FAIL; a shot each)
--   real      a look at the real screen over frames, in that state: none of
--             ours or named Cinematic listed, nor run q9b1e's four, no slice
--             over 50 ms; how long, how many (PASS/FAIL)
--   again     the same screen looked at again: nothing new, so the kept
--             list's keys hold (PASS/FAIL)
--             nor the PRD's power bar the Personal resource bar row holds
--             (run qcd67 listed it: it ignores the display's alpha on purpose)
--   lbprompt  in a group with raid-style party frames, CineMode on: Players
--             hidden (its In a group, Battlegrounds and Instances ticks too), the LB prompt shown, faded by its row (effective alpha
--             0) and not listed; Players on Always, it's back up; a shot each.
--             Solo: SKIP, with why
-- Into CinematicDB.uncoveredTestLog. Dev copy only.
local ADDON_NAME, ns = ...

-- Whether the party frames are the raid-style ones (Edit Mode's setting).
local function RaidStyle()
	local editMode = rawget(_G, "EditModeManagerFrame")
	return editMode and editMode.UseRaidStylePartyFrames and editMode:UseRaidStylePartyFrames() or false
end

-- The place lists whose ticks start on for the raid frames' Players (Frames.lua PLACE_SHOW_DEFAULTS).
local PLACES = { "groupShow", "bgShow", "instanceShow" }

local DECOYS = "CinematicUncoveredDecoys" -- (a global holding a stand-in, as the game's footers are held)

local Steps = ns.TestSteps

-- The rows hidden for rowsfade (their Always tick off, no rule, following nothing).
local HIDE = { "xp", "gamepadxp", "minimapheader", "minimaptracking", "minimapzone", "raidwarning", "buffs",
	"encounter", "chat", "chattts", "raidplayers", "grouptargeting" }
-- Run q9b1e's four (listed with CineMode off): faded by our stand-ins, or no place.
local Q9B1E = { "BackpackTokenFrame.Border", "MainStatusTrackingBarContainer", "MinimapCluster.Tracking.Background",
	"MinimapCluster.ZoneTextButton.StateTexture" }

local function Copy(t)
	local out = {}
	for k, v in pairs(t or {}) do out[k] = v end
	return out
end
local function Num(v) return type(v) == "number" and ("%.2f"):format(v) or tostring(v) end
local function Field(root, ...)
	local step = root
	for i = 1, select("#", ...) do
		if type(step) ~= "table" then return nil end
		step = step[select(i, ...)]
	end
	return type(step) == "table" and step or nil
end

-- The alpha a texture is drawn at: the game's textures have no GetEffectiveAlpha
-- (engine rule forever.texture.no-effective-alpha, run q26ae).
local function Drawn(region)
	local own = region:GetAlpha()
	if region.IsIgnoringParentAlpha and ns.Flag(region:IsIgnoringParentAlpha()) then return own end
	local parent = region:GetParent()
	local above = parent and parent:GetEffectiveAlpha()
	if type(own) ~= "number" or type(above) ~= "number" then return nil end
	return own * above
end

local function Has(found, fn)
	for _, item in ipairs(found or {}) do
		if fn(item) then return item end
	end
end

-- The look, waited on. opts: ns.FindUncovered's.
local function Look(r, opts)
	local result
	ns.FindUncovered(function(res) result = res end, opts)
	if not result then
		r:WaitFor(nil, { check = function() return result ~= nil end })
	end
	return result
end

ns.TestKit.Define({
	name = "uncoveredcheck",
	key = "uncoveredTest",
	title = "Uncovered frames finder",
	about = "the uncovered-frames finder on stand-ins and on the real screen, nothing to do",
	gamepad = true,
	settings = { "cineShow", "frameRules", "rowFollow", "groupShow", "bgShow", "instanceShow" }, -- (rowsfade's and lbprompt's rows: put back after)
	context = function()
		return ("gamepad UI %s, %s, raid-style party %s, CineMode %s"):format(
			tostring(ns.IsGamePadOn and ns.IsGamePadOn()), IsInRaid() and "raid" or IsInGroup() and "party" or "solo",
			tostring(RaidStyle()), tostring(ns.lastCinematic))
	end,
	steps = {
		{ key = "decoys", title = "stand-ins listed or not, as they should be", handsOff = true, run = function(r)
			-- (Under UIParent, where the finder walks: Forever's Personal
			-- Resource Display isn't, and run qe287 hung the stand-ins on it,
			-- so neither was looked at.)
			local function UnderUIParent(frame)
				local step = frame:GetParent()
				for _ = 1, 12 do
					if step == UIParent then return true end
					if type(step) ~= "table" then return false end
					step = step:GetParent()
				end
				return false
			end
			local holder
			for _, entry in ipairs(ns.managed) do
				local frame = entry.frame
				if ns.Reachable(frame) and ns.Flag(frame:IsVisible()) and not entry.ownAlpha and entry.name
					and not ns.uncoveredOurs[frame] and not entry.nested and UnderUIParent(frame) then
					holder = frame
					break
				end
			end
			if not holder then return r:Fail("no faded frame on screen to hang a stand-in on") end
			r:Log("faded frame used: " .. tostring(holder:GetDebugName()))
			local made = {}
			local function Make(parent, draws)
				local f = CreateFrame("Frame", nil, parent)
				f:SetSize(40, 40)
				f:SetPoint("CENTER", parent, "CENTER", 0, 0)
				if draws then
					local t = f:CreateTexture(nil, "ARTWORK")
					t:SetAllPoints()
					t:SetColorTexture(1, 0, 1, 0.5)
				end
				ns.uncoveredOurs[f] = nil -- (made here: a stand-in of the game's)
				ns.uncoveredAsGame[f] = true
				made[#made + 1] = f
				return f
			end
			local alone = Make(UIParent, true)
			local box = Make(UIParent, false)
			local legend = Make(box, true)
			rawset(_G, DECOYS, { footer = { legend = legend } })
			local plain = Make(holder, true)
			local bright = Make(holder, true)
			bright:SetIgnoreParentAlpha(true)
			local mine = CreateFrame("Frame", nil, UIParent)
			mine:SetSize(40, 40)
			mine:SetPoint("CENTER")
			mine:CreateTexture():SetColorTexture(0, 1, 0, 0.5)
			made[#made + 1] = mine
			r:Verdict(ns.uncoveredOurs[mine] == true, "a frame our code made is known as ours")
			-- (Over frames, as players' looks: all at once, the walk through
			-- every global could pass the game's script time limit.)
			local result = Look(r, { noSave = true, watch = { [plain] = true, [bright] = true } })
			local watched = result and result.counts.watched or {}
			r:Verdict(watched[plain] and watched[bright],
				"both children of the faded frame were looked at (else the two checks on them tell nothing)")
			-- (How the walk saw each frame down to them: run qcb4a missed them
			-- under the Personal Resource Display and couldn't say why.)
			for _, line in ipairs(ns.UncoveredExplain(bright)) do r:Log("  path " .. line) end
			local found = result and result.found or {}
			local function Listed(f) return Has(found, function(item) return item.frame == f end) end
			r:Verdict(Listed(alone) ~= nil, "a drawing frame on UIParent is listed")
			r:Verdict(not Listed(box), "a box drawing nothing isn't")
			local item = Listed(legend)
			r:Verdict(item and item.hint == "CinematicUncoveredDecoys.footer.legend",
				"its drawing child is, by its global path: " .. tostring(item and item.hint))
			r:Verdict(not Listed(plain), "a child of a faded frame isn't")
			item = Listed(bright)
			r:Verdict(item and item.why:find("ignores", 1, true) ~= nil,
				"one ignoring that frame's alpha is: " .. tostring(item and item.why))
			r:Verdict(not Listed(mine), "ours isn't")
			for _, f in ipairs(made) do
				f:Hide()
				f:SetParent(nil)
			end
			rawset(_G, DECOYS, nil)
		end },
		{ key = "rowsfade", title = "CineMode on, the rows hidden: each part gone", handsOff = true, run = function(r)
			local show, rules, follow = Copy(ns.db.cineShow), Copy(ns.db.frameRules), Copy(ns.db.rowFollow)
			for _, key in ipairs(HIDE) do show[key], rules[key], follow[key] = false, nil, nil end
			-- (The LB prompt as it starts: following the raid frames' Players row.)
			show.grouptargeting = nil
			r:Set("cineShow", show)
			r:Set("frameRules", rules)
			r:Set("rowFollow", follow)
			if not Steps.Cine(r, true) then return end
			r:Sleep(2)
			-- A region we fade by its own alpha: shown, it must read 0.
			local function Gone(label, region)
				if not region then return r:Log("  " .. label .. ": not there") end
				local shown = ns.Flag(region:IsVisible())
				local alpha = region:GetAlpha()
				r:Log(("  %s: visible %s, alpha %s, effective %s"):format(label, tostring(shown), Num(alpha),
					Num(region.GetEffectiveAlpha and region:GetEffectiveAlpha())))
				if not shown then return end
				r:Verdict(type(alpha) == "number" and alpha < 0.05, label .. " gone: alpha " .. Num(alpha))
			end
			local slot = rawget(_G, "MainStatusTrackingBarContainer")
			Gone("XP bar slot's frame art", slot and ns.Flag(slot:IsVisible()) and slot.BarFrameTexture or nil)
			local cluster = rawget(_G, "MinimapCluster")
			-- (The square goes with its button's row, by the button's alpha, not its own.)
			local square = Field(cluster, "Tracking", "Background")
			if square and ns.Flag(square:IsVisible()) then
				local alpha = Drawn(square)
				r:Verdict(type(alpha) == "number" and alpha < 0.05,
					"minimap tracking square gone: drawn alpha " .. Num(alpha))
			end
			Gone("minimap zone bar", Field(cluster, "ZoneTextButton", "StateTexture"))
			-- The new rows' frames: ours, and gone while shown.
			local function Ours(label, frame)
				if not frame then return r:Log("  " .. label .. ": not made (the game hasn't shown it yet)") end
				r:Verdict(ns.IsFaded(frame), label .. " is faded by a row")
				Gone(label, frame)
			end
			for _, name in ipairs({ "RaidWarningFrame", "ExternalDefensivesFrame", "UIWidgetCenterScreenContainerFrame",
				"PlayerBuffTimerManager", "ArcheologyDigsiteProgressBar", "TextToSpeechButtonFrame" }) do
				Ours(name, rawget(_G, name))
			end
			Ours("the LB prompt", Field(rawget(_G, "RaidTargetingFreeSelection"), "raidTargetingFooter", "inputLegend"))
			Ours("the D-pad prompt", Field(rawget(_G, "GroupTargeting"), "targetingActiveDPadFooter", "inputLegend"))
			-- The bags' currency box: where it sits (no place: draws nothing).
			local token = rawget(_G, "BackpackTokenFrame")
			if token then
				local parent = token:GetParent()
				r:Log(("  BackpackTokenFrame: rect %s, shown %s, visible %s, parent %s"):format(
					tostring(token:GetRect() or "none"), tostring(token:IsShown()), tostring(token:IsVisible()),
					tostring(parent and parent:GetDebugName())))
			end
		end },
		-- (2026-12-19: the squares behind the header's buttons were on the header's
		-- row, so a hidden tracking button left its empty square on screen.)
		{ key = "squares", title = "the header buttons' squares go with their buttons", handsOff = true, run = function(r)
			local rules, follow = Copy(ns.db.frameRules), Copy(ns.db.rowFollow)
			for _, key in ipairs({ "minimap", "minimapheader", "minimaptracking", "minimapcalendar" }) do
				rules[key], follow[key] = nil, nil
			end
			r:Set("frameRules", rules)
			r:Set("rowFollow", follow)
			if not Steps.Cine(r, true) then return end
			local cluster, calendar = rawget(_G, "MinimapCluster"), rawget(_G, "GameTimeFrame")
			local squares = { { "tracking", Field(cluster, "Tracking", "Background") },
				{ "calendar", Field(calendar, "Background") } }
			local function Case(label, header, buttons)
				local show = Copy(ns.db.cineShow)
				show.minimap, show.minimapheader = true, header
				show.minimaptracking, show.minimapcalendar = buttons, buttons
				r:Set("cineShow", show)
				r:Sleep(3)
				for _, entry in ipairs(squares) do
					local name, square = entry[1], entry[2]
					if not square or not ns.Flag(square:IsVisible()) then
						r:Log(("  %s: no %s square on screen"):format(label, name))
					else
						local alpha = Drawn(square)
						r:Verdict(type(alpha) == "number" and (buttons and alpha > 0.95 or not buttons and alpha < 0.05),
							("%s: the %s square %s, drawn alpha %s"):format(label, name,
								buttons and "up with its button" or "gone with its button", Num(alpha)))
					end
				end
				r:Shot(label, { before = 0.5 })
			end
			Case("header kept, buttons hidden", true, false)
			Case("header hidden, buttons kept", false, true)
		end },
		{ key = "real", title = "the real screen, over frames", handsOff = true, run = function(r)
			local result = Look(r)
			if not result or not result.found then return r:Fail("the look didn't finish") end
			local found = result.found
			for _, path in ipairs(Q9B1E) do
				local item = Has(found, function(each) return (each.hint or each.path) == path end)
				r:Verdict(not item, path .. " isn't listed" .. (item and (": " .. item.why) or ""))
			end
			-- Run qcd67's: the PRD power bar the resource row holds (ignoring the display's alpha on purpose).
			local power = Field(rawget(_G, "PersonalResourceDisplayFrame"), "PowerBar")
			if power then
				local item = Has(found, function(each) return each.frame == power end)
				r:Log(("  PRD PowerBar: visible %s, held by its row %s, ignores parent alpha %s, alpha %s"):format(
					tostring(ns.Flag(power:IsVisible())), tostring(ns.IsHeldPowerBar(power)),
					tostring(ns.Flag(power:IsIgnoringParentAlpha())), Num(power:GetAlpha())))
				r:Verdict(not item, "the PRD power bar isn't listed"
					.. (item and (": " .. item.why) or ""))
			end
			r:Log(("%d found (%d new), %d frames looked at, %.1f ms over %d slices, max slice %.1f ms, situation %s"):format(
				#found, result.new or 0, result.counts.visited, result.ms, result.slices, result.maxSlice or -1,
				result.situation))
			for _, item in ipairs(found) do
				r:Log(("  %s [%s] %s, %s"):format(item.hint or item.path, item.owner, item.why, tostring(item.art)))
			end
			local bad = Has(found, function(item)
				return item.owner == ADDON_NAME or (item.hint or item.path):find("^Cinematic") ~= nil
			end)
			r:Verdict(not bad, "none of ours listed" .. (bad and (": " .. (bad.hint or bad.path)) or ""))
			r:Verdict((result.maxSlice or 0) < 50, ("no slice over 50 ms (%.1f)"):format(result.maxSlice or -1))
		end },
		{ key = "again", title = "the same screen again: nothing new", handsOff = true, run = function(r)
			local result = Look(r)
			if not result or not result.found then return r:Fail("the look didn't finish") end
			for _, item in ipairs(result.found) do
				if item.new then r:Log("  new: " .. (item.hint or item.path) .. " | " .. tostring(item.art)) end
			end
			r:Verdict((result.new or 0) == 0, ("nothing new the second time (%d new of %d)"):format(result.new or 0,
				#result.found))
		end },
		{ key = "lbprompt", title = "the LB prompt on the party frames", handsOff = true, run = function(r)
			-- (Shown by the game whenever the gamepad UI is on in a group with
			-- raid-style frames: RaidTargetDPAD.lua, UpdateVisibility. Not the LB press.)
			local raidStyle = RaidStyle()
			if not (ns.IsGamePadOn() and IsInGroup() and (IsInRaid() or raidStyle)) then
				return r:Skip(("needs the gamepad UI on, in a group with raid-style frames (gamepad %s, group %s, raid-style %s)")
					:format(tostring(ns.IsGamePadOn()), tostring(IsInGroup()), tostring(raidStyle)))
			end
			-- Players hidden, the prompt following it (its row's start). (Players'
			-- In a group, Battlegrounds and Instances ticks are on to start with:
			-- off too, or grouped, in a battleground or a dungeon it shows.)
			local show, rules, follow = Copy(ns.db.cineShow), Copy(ns.db.frameRules), Copy(ns.db.rowFollow)
			show.raidplayers, rules.raidplayers, follow.raidplayers = false, nil, nil
			show.grouptargeting, rules.grouptargeting, follow.grouptargeting = nil, nil, nil
			for _, list in ipairs(PLACES) do
				local place = Copy(ns.db[list])
				place.raidplayers, place.grouptargeting = false, nil
				r:Set(list, place)
			end
			r:Set("cineShow", show)
			r:Set("frameRules", rules)
			r:Set("rowFollow", follow)
			if not Steps.Cine(r, true) then return end
			r:Sleep(2)
			local legend = Field(rawget(_G, "RaidTargetingFreeSelection"), "raidTargetingFooter", "inputLegend")
			if not legend then return r:Fail("the game hasn't made the LB prompt (RaidTargetingFreeSelection.raidTargetingFooter.inputLegend)") end
			local function Read(label)
				local parent = legend:GetParent()
				local alpha, effective = legend:GetAlpha(), legend:GetEffectiveAlpha()
				r:Log(("  %s: shown %s, alpha %s, effective %s, parent %s (visible %s)"):format(label,
					tostring(ns.Flag(legend:IsShown())), Num(alpha), Num(effective),
					tostring(parent and parent:GetDebugName()), tostring(parent and ns.Flag(parent:IsVisible()))))
				return alpha, effective
			end
			local _, effective = Read("Players hidden")
			r:Verdict(ns.Flag(legend:IsShown()) == true, "the game shows the LB prompt in this group")
			r:Verdict(ns.IsFaded(legend), "the LB prompt is faded by a row")
			r:Verdict(type(effective) == "number" and effective < 0.05, "Players hidden: the LB prompt gone, effective " .. Num(effective))
			r:Shot("LB prompt, Players hidden: gone", { before = 0.5 })
			local result = Look(r, { noSave = true })
			local item = Has(result and result.found, function(each)
				return (each.hint or each.path or ""):find("raidTargetingFooter", 1, true) ~= nil
			end)
			r:Verdict(not item, "the LB prompt isn't listed" .. (item and (": " .. item.why) or ""))
			-- Players on Always: the prompt comes up with them.
			show = Copy(ns.db.cineShow)
			show.raidplayers = true
			r:Set("cineShow", show)
			r:Sleep(3)
			_, effective = Read("Players on Always")
			r:Verdict(type(effective) == "number" and effective > 0.95, "Players on Always: the LB prompt up, effective " .. Num(effective))
			r:Shot("LB prompt, Players on Always: up", { before = 0.5 })
		end },
	},
})
