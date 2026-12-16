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
--   real      a look at the real screen over frames: none of ours or named
--             Cinematic listed, no slice over 50 ms; how long, how many
--             (PASS/FAIL)
--   again     the same screen looked at again: nothing new, so the kept
--             list's keys hold (PASS/FAIL)
--   lbprompt  in a group with raid-style party frames: the LB prompt is
--             listed by its global path; else SKIP, with why
-- Into CinematicDB.uncoveredTestLog. Dev copy only.
local ADDON_NAME, ns = ...

-- Whether the party frames are the raid-style ones (Edit Mode's setting).
local function RaidStyle()
	local editMode = rawget(_G, "EditModeManagerFrame")
	return editMode and editMode.UseRaidStylePartyFrames and editMode:UseRaidStylePartyFrames() or false
end

local DECOYS = "CinematicUncoveredDecoys" -- (a global holding a stand-in, as the game's footers are held)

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
		{ key = "real", title = "the real screen, over frames", handsOff = true, run = function(r)
			local result = Look(r)
			if not result or not result.found then return r:Fail("the look didn't finish") end
			local found = result.found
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
			local raidStyle = RaidStyle()
			if not (ns.IsGamePadOn() and IsInGroup() and (IsInRaid() or raidStyle)) then
				return r:Skip(("needs the gamepad UI on, in a group with raid-style frames (gamepad %s, group %s, raid-style %s)")
					:format(tostring(ns.IsGamePadOn()), tostring(IsInGroup()), tostring(raidStyle)))
			end
			local result = Look(r)
			local item = Has(result and result.found, function(each)
				return (each.hint or ""):find("^RaidTargetingFreeSelection%.raidTargetingFooter") ~= nil
			end)
			r:Verdict(item ~= nil, "the LB prompt is listed: " .. tostring(item and (item.hint .. ", " .. item.why)))
		end },
	},
})
