-- /cine debug questspot: where the quest mark sits beside a name shown alone,
-- on real plates (the user, 2026-12-23: the mark far up-left of a big red
-- name; the name drawn at another scale than the bar). Hands off: needs a
-- plate with our name drawn (CineMode on or a target). Steps:
--   spot   CineMode on, then for each of up to 6 plates with a name drawn: a spare mark put at
--          QuestIconSpot's spot (kept name, body 0, all shown); its right edge
--          on screen must be 2 px left of the name's left edge, on its middle
--          line (PASS/FAIL), the scale ratios logged. Offline twin:
--          Tools/offline/questiconscale.lua. Into CinematicDB.questSpotTestLog.
local _, ns = ...
local Steps = ns.TestSteps

ns.TestKit.Define({
	name = "questspot",
	key = "questSpotTest",
	title = "Quest mark beside a name",
	about = "the quest mark's spot left of a name shown alone, on real plates, whatever scale the name is drawn at",
	files = { "Plates/PlateParts.lua" },
	needs = "A plate with a name over its head (a unit in view)",
	context = function() return "quest mark spot: spare marks on real plates, nothing shown to you" end,
	steps = {
		{ key = "spot", title = "mark's spot by the name", run = function(r)
			-- (CineMode ON, as a player has it: the kit turns it off, and with it off no name of ours is drawn alone. Run q5ce0.)
			if not Steps.Cine(r, true) then return end
			if not Steps.Need(r, "nameDrawn", { handsOff = false }) then return r:Skip("no name drawn") end
			if not ns.QuestIconSpot then return r:Fail("ns.QuestIconSpot missing") end
			local done, scaled = 0, 0
			ns.PlateNameEach(function(plate, text)
				if done >= 6 or not text.drawn then return end
				local unitFrame = plate.UnitFrame
				local bar = unitFrame and (unitFrame.HealthBarsContainer or unitFrame.healthBar or unitFrame)
				if not bar then return end
				local icon = CreateFrame("Frame", nil, unitFrame)
				icon:SetSize(20, 20)
				icon.bar = bar
				local x, y = ns.QuestIconSpot(icon, plate, 0, 1, 1, 1)
				-- (Every read through pcall: Forever's bar answers "Can't measure restricted regions", 2026-12-23, run qe3e9.)
				local function Read(frame, method)
					local ok, a, b = pcall(frame[method], frame)
					if ok then return Steps.Num(a), Steps.Num(b) end
					return nil, nil, tostring(a):sub(1, 60)
				end
				local barX, barY, barErr = Read(bar, "GetCenter")
				local barScale = Read(bar, "GetEffectiveScale")
				local iconScale = Read(icon, "GetEffectiveScale")
				local textScale = Read(text, "GetEffectiveScale")
				local left = Read(text, "GetLeft")
				local _, midY = Read(text, "GetCenter")
				r:Log(("plate %d reads: bar centre %s (%s), bar scale %s, text left %s, text mid %s; spot miss: %s"):format(done + 1,
					Steps.Show(barX), barErr or "ok", Steps.Show(barScale), Steps.Show(left), Steps.Show(midY), tostring(icon.spotMiss)))
				done = done + 1
				if not (x and barX and barY and barScale and iconScale and textScale and left and midY) then
					-- (Forever: plate regions can't be measured, run qc6bf. The mark is then put on our name by an anchor: checked by its state and a shot.)
					icon:Hide()
					local placed = CreateFrame("Frame", nil, unitFrame)
					placed:SetSize(20, 20)
					placed.bar = bar
					placed.texture = placed:CreateTexture(nil, "OVERLAY")
					placed.texture:SetAllPoints()
					ns.SetQuestMark(placed.texture)
					ns.PlaceQuestIcon(placed, plate, 0, 1, 1, 1)
					placed:SetAlpha(1)
					placed:Show()
					r:Log(("plate %d placed: anchor is our name %s, x %s, y %s"):format(done, tostring(placed.anchor == text),
						tostring(placed.x), tostring(placed.y)))
					r:Verdict(placed.anchor == text and placed.x == "left",
						("plate %d: unmeasurable, the mark is anchored left of our name"):format(done))
					if done == 1 then r:Shot("mark by the name") end
					placed:Hide()
					return
				end
				icon:Hide()
				if math.abs(textScale / barScale - 1) > 0.01 then scaled = scaled + 1 end
				local right = barX * barScale + x * iconScale + 10 * iconScale
				local wantRight = left * textScale - 2 * iconScale
				local lineY = barY * barScale + y * iconScale
				r:Log(("plate %d: text/bar scale %.3f, icon/bar %.3f, spot %.1f,%.1f"):format(done, textScale / barScale,
					iconScale / barScale, x, y))
				r:Verdict(math.abs(right - wantRight) < 1.5 and math.abs(lineY - midY * textScale) < 1.5,
					("plate %d: mark right edge %.1f vs name left-2 %.1f, line %.1f vs %.1f"):format(done, right, wantRight,
						lineY, midY * textScale))
			end)
			r:Log(("%d plates checked, %d with the name at another scale than the bar"):format(done, scaled))
			if done == 0 then r:Skip("no plate measured") end
		end },
	},
})
