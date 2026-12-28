-- /cine debug craftcast (dev copy only): how a profession craft (or cooking)
-- shows itself to an addon, for a crafting animation (Tools/features/requests.md,
-- 2026-12-22 "animations like hearthstone"). Open: which event says "a craft
-- began" and "it ended" on each client, whether the spell id is readable, whether
-- C_TradeSkillUI knows the recipe by that id, and how long the cast bar runs.
-- Then Craft Vision (Dev/CraftVision.lua, built on its answers, 2026-12-22):
--   looks  plays each of the eight looks on screen (a shot each, hands off), checks
--          what each draws
--   craft  (with Craft Vision on) records TRADE_SKILL_CRAFT_BEGIN, the UNIT_SPELLCAST_* events (own
--          casts), CRAFT_RESULT / ITEM_PUSH timing; verdicts per fact
local _, ns = ...

local EVENTS = { "TRADE_SKILL_CRAFT_BEGIN", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "TRADE_SKILL_CRAFT_RESULT",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_FAILED" }

-- Craft Vision's looks this client has (Inscription and Jewelcrafting: not on Forever or Classic Era; First Aid: not on retail).
local function ThisClientsLooks()
	local list = {}
	for _, look in ipairs(ns.CRAFT_VISION_LOOKS or {}) do
		if ns.CraftVisionHas(look) then list[#list + 1] = look end
	end
	return list
end

-- 24 models of you facing us on a dark board (3 rows of 8), each with a label for its animation id.
local function ModelGrid(facing)
	local grid = CreateFrame("Frame", nil, UIParent)
	grid:SetFrameStrata("DIALOG")
	grid:SetSize(8 * 150, 3 * 200)
	grid:SetPoint("CENTER")
	local back = grid:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.05, 0.05, 0.07, 1)
	local cells = {}
	for i = 1, 24 do
		local m = CreateFrame("PlayerModel", nil, grid)
		m:SetSize(150, 200)
		m:SetPoint("TOPLEFT", ((i - 1) % 8) * 150, -math.floor((i - 1) / 8) * 200)
		pcall(m.SetUnit, m, "player")
		pcall(m.SetFacing, m, facing or 0)
		local label = grid:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		label:SetPoint("TOPLEFT", m, "TOPLEFT", 6, -4)
		cells[i] = { model = m, label = label }
	end
	return grid, cells
end

-- Every animation id the model has, 24 to a shot, seen from behind (how a craft is seen): to match the real character's
-- crafting pose (run 20's shots) against an id. Ids are the same as run 15's, 288 of 341 (12 shots).
local function AnimsFromBehind(r)
	local grid, cells = ModelGrid(math.pi)
	r:Sleep(1)
	local probe = cells[1].model
	local ids = {}
	if type(probe.HasAnimation) == "function" then
		for id = 0, 1500 do
			local ok, yes = pcall(probe.HasAnimation, probe, id)
			if ok and yes then ids[#ids + 1] = id end
		end
	end
	local per = 24
	local shots = math.min(12, math.ceil(#ids / per))
	for p = 1, shots do
		for i, cell in ipairs(cells) do
			local id = ids[(p - 1) * per + i]
			if id then
				cell.model:Show()
				pcall(cell.model.SetAnimation, cell.model, id)
				cell.label:SetText(tostring(id))
			else
				cell.model:Hide()
				cell.label:SetText("")
			end
		end
		r:Shot(("from behind %d of %d"):format(p, shots), { before = 0.9 })
	end
	grid:Hide()
	r:Verdict(#ids > 0, ("%d animation ids shot from behind in %d shots"):format(#ids, shots))
end

local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
local function Show(v) if not Plain(v) then return "<secret>" end return tostring(v) end

local function SpotRun(r, focus)
	r:Verdict(ns.ShoulderCraftSpot ~= nil and ns.CraftVisionFollowsShoulder, "the row's spot is loaded (dev copy)")
	if not ns.ShoulderCraftSpot then return end
	r:Set("craftVision", true) r:Set("outsideCineCraft", true)
	r:Set("craftVisionCamera", focus) -- (focus: the swing to the front; the shift stays there too, 2026-12-23)
	r:Set("shoulderCam", true)
	r:Set("shoulderCamFrames", true)
	r:Set("shoulderCamFollowCraftVision", true)
	-- (q6a0b: in Ironforge the Shoulder Cam's own Show in row paused it, the offset 0; its 5 s demo was over before the craft, q6ec1.
	-- Always holds it on wherever you stand, as RangeHintTest's follow step does.)
	r:Set("shoulderCamAlways", true)
	-- (As RangeHintTest's follow step: Always counts only while the row has no rule, and nothing is written till its
	-- notice is answered; q8116: the offset stayed 0 and the row off without these.)
	if type(ns.db.frameRules) == "table" and ns.db.frameRules["shoulder:cam"] then
		local rules = {}
		for k, v in pairs(ns.db.frameRules) do rules[k] = v end
		r:Log("Shoulder Cam's row rule lifted for the step: " .. tostring(rules["shoulder:cam"]))
		rules["shoulder:cam"] = nil
		r:Set("frameRules", rules)
	end
	r:Set("shoulderCamNoticed", true)
	r:Set("outsideCineCameras", true)
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	local giveUp = GetTime() + 8
	r:WaitFor(nil, { handsOff = true, check = function()
		return (math.abs(ns.ShoulderYouShift and ns.ShoulderYouShift() or 0) > 5 or GetTime() > giveUp) or nil
	end })
	r:Sleep(1.5)
	r:Log(("the offset now: %s, the row follows: %s"):format(tostring(GetCVar("test_cameraOverShoulder")), tostring(ns.ShoulderCraftFollows())))
	local function Mark(red)
		local f = CreateFrame("Frame", nil, UIParent)
		f:SetSize(12, 12)
		f:SetFrameStrata("TOOLTIP")
		f.tex = f:CreateTexture(nil, "OVERLAY")
		f.tex:SetAllPoints()
		f.tex:SetColorTexture(red and 1 or 0.2, red and 0.1 or 0.4, red and 0.1 or 1, 1)
		f:Hide()
		return f
	end
	local red, blue = Mark(true), Mark(false)
	local first, last, followed, spotSeen, held, began, frontMax
	local samples, nextAt = {}, 0
	local watch = CreateFrame("Frame")
	watch:SetScript("OnUpdate", function()
		local st = ns.CraftVisionState()
		if not (st.running and st.hx) then red:Hide() blue:Hide() return end
		local cw, ch = ns.CoverSize()
		local k, l = UIParent:GetWidth() / cw, UIParent:GetHeight() / ch
		red:ClearAllPoints()
		red:SetPoint("CENTER", UIParent, "BOTTOMLEFT", st.hx * k, st.hy * l)
		red:Show()
		blue:ClearAllPoints()
		blue:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cw * 0.5 * k, ch * 0.57 * l)
		blue:Show()
		followed = followed or ns.ShoulderCraftFollows()
		if not spotSeen then spotSeen = select(1, ns.ShoulderCraftSpot()) end
		first = first or { x = st.hx - cw * 0.5, y = st.hy - ch * 0.57 }
		last = { x = st.hx - cw * 0.5, y = st.hy - ch * 0.57 }
		began = began or GetTime()
		local t = GetTime() - began
		frontMax = math.max(frontMax or 0, st.front or 0)
		if focus and t >= nextAt and #samples < 14 then -- (every half second through the swing and the hold)
			nextAt = nextAt + 0.5
			local spot = ns.ShoulderCraftSpot()
			samples[#samples + 1] = ("%.1fs front %.2f cvar %s you %+.0f spot %+.0f hands %+.0f"):format(t, st.front or 0, tostring(GetCVar("test_cameraOverShoulder")),
				ns.ShoulderYouShift and ns.ShoulderYouShift() or 0, spot, last.x)
		end
		if focus and (st.front or 0) >= 0.95 and not held then held = { x = last.x, spot = (ns.ShoulderCraftSpot()) * cw / UIParent:GetWidth() } end
	end)
	-- (q5031: a cast start came at once but Craft Vision drew only from a later craft, so the step waits for Craft Vision itself.)
	r:WaitFor("Craft one item (linen bandages is fine). Then wait for it to finish",
		{ check = function() return ns.CraftVisionState().running or nil end })
	if focus then -- (q7eac: the shots came with the camera behind; wait for the swing to reach the front)
		local giveUpFront = GetTime() + 6
		r:WaitFor(nil, { handsOff = true, check = function() return ((frontMax or 0) >= 0.95 or GetTime() > giveUpFront) or nil end })
		r:Shot("over your shoulder, camera in front (blue: the usual place, red: where it draws)", { before = 0.3 })
		r:Shot("over your shoulder, camera in front: a moment later", { before = 0.8 })
	else
		r:Shot("over your shoulder: early in the craft (blue: the usual place, red: where it draws)", { before = 0.25 })
		r:Shot("over your shoulder: mid-craft", { before = 1.5 })
	end
	r:Sleep(12)
	watch:SetScript("OnUpdate", nil)
	red:Hide()
	blue:Hide()
	r:Log(("the spot: %+.0f across, %+.0f up (cover units) at the start, %+.0f, %+.0f at the end; the row's own spot %s"):format(
		first and first.x or 0, first and first.y or 0, last and last.x or 0, last and last.y or 0, tostring(spotSeen)))
	if focus then for _, line in ipairs(samples) do r:Log("front: " .. line) end end
	r:Verdict(followed == true, "the row was on while the craft showed")
	if focus then
		r:Verdict((frontMax or 0) >= 0.95, "the camera reached the front during the craft: " .. ("%.2f"):format(frontMax or 0))
		r:Verdict(held and math.abs(held.x) > 1 or false, "with the camera in front the hands are off the usual place: " .. (held and ("%+.0f"):format(held.x) or "never held"))
		r:Verdict(held and math.abs(held.x - held.spot) < 2 or false, "and they sit at the row's spot in front: " .. (held and ("%+.0f vs %+.0f"):format(held.x, held.spot) or "-"))
	end
	r:Verdict(first and (math.abs(first.x) > 1 or math.abs(first.y) > 1) or false, "over your shoulder the hands moved off the usual place")
end

ns.TestKit.Define({
	name = "craftcast",
	key = "craftCastTest",
	title = "Craft cast probe",
	about = "which events and ids a profession craft gives an addon (for a crafting animation)",
	needs = "A profession recipe you can craft in a few seconds (or cooking)",
	gamepad = false,
	putBack = function(extra) -- (the farcam step's: the zoom speed, the farthest zoom, its reader)
		if ns.farCamReader then ns.farCamReader:SetScript("OnUpdate", nil) end
		ns.farCamWatch = nil
		if extra.farcam then
			if ns.CraftVisionShow then ns.CraftVisionShow(false) end
			SetCVar("cameraZoomSpeed", extra.farcam.speed)
			SetCVar("cameraDistanceMaxZoomFactor", extra.farcam.factor)
		end
	end,
		settings = { "craftVision", "craftVisionCamera", "craftVisionStay", "craftVisionEdge", "craftVisionStrength", "shoulderCam", "shoulderCamFrames", "shoulderCamFollowCraftVision", "shoulderCamAlways",
		"shoulderCamNoticed", "outsideCineCameras", "frameRules" },
	steps = {
		-- (Focused Crafting's screen edge, one per profession over its own look: one shot each, and the world without one.)
		{ key = "edges", title = "Craft Vision's screen edge, per profession", handsOff = true, run = function(r)
				r:Verdict(ns.CraftEdgeDemo ~= nil, "the screen edge demo is loaded (dev copy)")
				if not ns.CraftEdgeDemo then return end
				if _G.SettingsPanel and _G.SettingsPanel:IsShown() and _G.HideUIPanel then pcall(_G.HideUIPanel, _G.SettingsPanel) end
				r:Sleep(0.5)
				local first = ThisClientsLooks()[1]
				ns.CraftVisionDemo(first, 3.5, true)
				r:Shot("Craft Vision edge: none (" .. first .. ")", { before = 2.4 })
				r:Sleep(3)
				for _, look in ipairs(ThisClientsLooks()) do
					ns.CraftEdgeDemo(look)
					r:Shot("Craft Vision edge " .. look, { before = 2.4 })
					local st = ns.CraftEdgeState()
					r:Verdict(st.shown and st.alpha > 0.1, ("%s's edge is up, darkest piece %.2f"):format(look, st.alpha))
					r:Sleep(4.2)
					r:Verdict(not ns.CraftEdgeState().shown, look .. "'s edge ended by itself")
				end
			end },
		-- (The +1 of a skill-up: set on a demo, as the game's line would; it floats up with the finish. The line itself is offline.)
		{ key = "skillup", title = "Craft Vision's +1 on a skill-up", handsOff = true, run = function(r)
				r:Verdict(ns.CraftVisionDemoUp ~= nil, "the +1's test hook is there")
				if not ns.CraftVisionDemoUp then return end
				local look = ThisClientsLooks()[1]
				for _, q in ipairs({ 1, 5 }) do
					ns.CraftVisionDemo(look, 1.5, true, nil, q)
					ns.CraftVisionDemoUp(1)
					r:Sleep(1.5 + 0.2)
					r:Verdict(ns.CraftVisionState().upShown == false, ("quality %d: the +1 waits for the finish's first half second"):format(q))
					r:Shot(("Craft Vision: the +1 rising at quality %d (%s)"):format(q, look), { before = 0.9 })
					local st = ns.CraftVisionState()
					r:Verdict(st.upShown == true and st.drawn <= 64, ("quality %d: the +1 shows (%d pieces, pool %d)"):format(q, st.drawn, st.pool))
					r:Sleep(0.4)
					ns.CraftVisionStop()
				end
				ns.CraftVisionDemo(look, 1.5, true)
				r:Sleep(2.4)
				r:Verdict(ns.CraftVisionState().up == nil and ns.CraftVisionState().upShown == false, "the next demo has no +1 left over")
				ns.CraftVisionStop()
			end },
		-- (The demo command, /cine debug crafts: every profession by itself with a title card. One shot each of a plain beat and of
		-- Jewelcrafting's x3, Inscription's three items and Blacksmithing's skill-up, taken once that card has its caption.)
		{ key = "show", title = "Craft Vision: the demo show and its title cards", handsOff = true, run = function(r)
				r:Verdict(ns.CraftVisionShow ~= nil, "the demo show is loaded")
				if not ns.CraftVisionShow then return end
				if _G.SettingsPanel and _G.SettingsPanel:IsShown() and _G.HideUIPanel then pcall(_G.HideUIPanel, _G.SettingsPanel) end
				r:Sleep(0.5)
				local n = ns.CraftVisionShow(true)
				r:Verdict(n == 10, "ten beats, one for each profession (" .. tostring(n) .. ")")
				local function Wait(name, caption)
					for _ = 1, 80 do
						local sh = ns.CraftVisionShowState()
						if sh.card == name and sh.alpha > 0.95 and ((caption == nil and (sh.cap or "") == "") or (sh.cap == caption and sh.capAlpha > 0.95)) then return sh end -- (the caption comes with the finish)
						r:Sleep(0.25)
					end
				end
				local plain = Wait("Alchemy")
				r:Verdict(plain ~= nil, "Alchemy's title card is up, no caption")
				r:Shot("Craft Vision show: the title card (Alchemy)", { before = 0.3 })
				for _, beat in ipairs({ { "Blacksmithing", "Skill up +1" }, { "Jewelcrafting", "x3" }, { "Inscription", "3 items" } }) do
					local sh = Wait(beat[1], beat[2])
					r:Verdict(sh ~= nil, beat[1] .. "'s title card is up with " .. beat[2])
					r:Sleep(0.9) -- (the +1 rises and the count and items are in by about a second into the finish)
					r:Shot("Craft Vision show: " .. beat[1] .. ", " .. beat[2], { before = 0.1 })
				end
				ns.CraftVisionShow(false)
				r:Sleep(0.3)
				r:Verdict(not ns.CraftVisionShowState().on and ns.CraftVisionShowState().card == nil, "stopped by hand, the card is gone")
			end },
		-- (More than one thing: a count on the item, and different items side by side; set on a demo as the game's results would. The results themselves are offline.)
		{ key = "multi", title = "Craft Vision: more than one item", handsOff = true, run = function(r)
				r:Verdict(ns.CraftVisionDemoMore ~= nil, "the test hook is there")
				if not ns.CraftVisionDemoMore then return end
				local look = ThisClientsLooks()[1]
				for _, q in ipairs({ 1, 5 }) do
					ns.CraftVisionDemo(look, 1.5, true, nil, q)
					ns.CraftVisionDemoMore(3, 1)
					r:Sleep(1.5 + 0.2)
					r:Verdict(ns.CraftVisionState().cntShown == false, ("quality %d: the count waits for the finish's first half second"):format(q))
					r:Shot(("Craft Vision: x3 on the item at quality %d (%s)"):format(q, look), { before = 0.9 })
					local st = ns.CraftVisionState()
					r:Verdict(st.cntShown == true and st.n1 == 3 and st.drawn <= 64, ("quality %d: the count shows (%d pieces, pool %d)"):format(q, st.drawn, st.pool))
					r:Sleep(0.4)
					ns.CraftVisionStop()
					ns.CraftVisionDemo(look, 1.5, true, nil, q)
					ns.CraftVisionDemoMore(1, 3)
					ns.CraftVisionDemoUp(1)
					r:Sleep(1.5 + 0.2)
					r:Shot(("Craft Vision: three different items with a +1 at quality %d (%s)"):format(q, look), { before = 0.9 })
					st = ns.CraftVisionState()
					r:Verdict(st.kinds == 3 and st.icon2Shown == true and st.cntShown == false and st.drawn <= 64, ("quality %d: three items side by side, no count (%d pieces)"):format(q, st.drawn))
					r:Sleep(0.4)
					ns.CraftVisionStop()
				end
				ns.CraftVisionDemo(look, 1.5, true)
				r:Sleep(2.4)
				local st = ns.CraftVisionState()
				r:Verdict((st.kinds or 0) == 0 and st.cntShown == false and st.icon2Shown == false, "the next demo has no count or second item left over")
				ns.CraftVisionStop()
			end },
		{ key = "looks", title = "Craft Vision's looks (this client's)", handsOff = true, run = function(r)
				r:Verdict(ns.CraftVisionDemo ~= nil, "Craft Vision is loaded (dev copy)")
				if not ns.CraftVisionDemo then return end
				for _, look in ipairs(ThisClientsLooks()) do
					ns.CraftVisionDemo(look, 3.5, true)
					r:Shot("Craft Vision: " .. look, { before = 1.6 })
					-- (A second shot for the looks that come in beats: a strike or a flash the first may miss.)
					if look == "blacksmithing" or look == "engineering" or look == "leatherworking" then
						r:Shot("Craft Vision: " .. look .. " again", { before = 0.2 })
					end
					local st = ns.CraftVisionState()
					r:Verdict(st.running and st.drawn > 0 and st.drawn <= 64,
						("%s draws %d pieces (pool %d)"):format(look, st.drawn, st.pool))
					-- (The finish: 1.2 s after the end at 3.5 s, the item risen with its flourish.)
					r:Shot("Craft Vision: " .. look .. ", finishing", { before = 3.1 })
					r:Sleep(1.5)
					ns.CraftVisionStop()
				end
				r:Verdict(not ns.CraftVisionState().running, "every look ends")
				-- (The base look by item quality: the same look mid-craft at common, rare and legendary.)
				local baseLook, baseN = ThisClientsLooks()[1], {}
				for _, q in ipairs({ 1, 3, 5 }) do
					ns.CraftVisionDemo(baseLook, 3.5, true, nil, q)
					r:Shot(("Craft Vision: %s mid-craft at quality %d"):format(baseLook, q), { before = 1.8 })
					baseN[q] = ns.CraftVisionState().drawn
					r:Sleep(0.2)
					ns.CraftVisionStop()
				end
				r:Verdict(baseN[5] > baseN[1], ("the base look draws more at legendary (%d) than at common (%d)"):format(baseN[5], baseN[1]))
				-- (The finish by item quality: the same look, one demo per quality, 0.9 s after its end.)
				local looks = ThisClientsLooks()
				local ladder, prev = looks[1], 0
				for q = 1, 5 do
					ns.CraftVisionDemo(ladder, 1.5, true, nil, q)
					r:Shot(("Craft Vision: finish at quality %d (%s)"):format(q, ladder), { before = 2.4 })
					local n = ns.CraftVisionState().drawn
					r:Verdict(n >= prev, ("quality %d draws %d pieces (at least the %d before)"):format(q, n, prev))
					prev = n
					r:Sleep(1.2)
					ns.CraftVisionStop()
				end
			end },
			-- (The page's picture: a model of you facing us, doing a crafting pose. Which animation ids a model of
			-- you has and plays, and whether SetFacing(0) faces us: 24 models to a shot, each with its id on it.)
			{ key = "anims", title = "the model facing us: the animations it has", handsOff = true, run = function(r)
				local grid, cells = ModelGrid()
				r:Sleep(1)
				local probe = cells[1].model
				r:Verdict(type(probe.SetAnimation) == "function", "a model has SetAnimation")
				local has = type(probe.HasAnimation) == "function"
				r:Verdict(has, "a model has HasAnimation (says which animation ids exist)")
				local ids = {}
				if has then
					for id = 0, 1500 do
						local ok, yes = pcall(probe.HasAnimation, probe, id)
						if ok and yes then ids[#ids + 1] = id end
					end
				end
				r:Log(("HasAnimation: %d id(s) of 0-1500"):format(#ids))
				for from = 1, #ids, 40 do
					r:Log("ids: " .. table.concat(ids, " ", from, math.min(#ids, from + 39)))
				end
				local per, maxShots = 24, 12
				local shots = math.min(maxShots, math.ceil(#ids / per))
				for p = 1, shots do
					for i, cell in ipairs(cells) do
						local id = ids[(p - 1) * per + i]
						if id then
							cell.model:Show()
							pcall(cell.model.SetAnimation, cell.model, id)
							cell.label:SetText(tostring(id))
						else
							cell.model:Hide()
							cell.label:SetText("")
						end
					end
					r:Shot(("animations %d of %d"):format(p, shots), { before = 0.9 })
				end
				if #ids > shots * per then r:Log(("%d more id(s) not shot (the cap is %d shots)"):format(#ids - shots * per, maxShots)) end
				grid:Hide()
				r:Verdict(#ids > 0 or not has, "some animation ids exist (" .. #ids .. ")")
			end },
			-- (Run q1e9d's 341 ids, 288 shot standing still: these 24 of them are the ones with the hands working
			-- in front of the body or a directed cast, shot six times 0.6 s apart so the motion shows.)
			{ key = "poses", title = "the candidate crafting poses, in motion", handsOff = true, run = function(r)
				local ids = { 16, 51, 52, 56, 57, 114, 115, 118, 119, 133, 134, 138, 476, 477, 478, 482, 484, 500,
					810, 812, 822, 826, 830, 836 }
				local grid, cells = ModelGrid()
				r:Sleep(1)
				for i, cell in ipairs(cells) do
					cell.label:SetText(tostring(ids[i]))
					pcall(cell.model.SetAnimation, cell.model, ids[i])
				end
				for n = 1, 6 do
					r:Shot(("poses %d of 6"):format(n), { before = n == 1 and 0.2 or 0.6 })
				end
				grid:Hide()
				r:Verdict(true, "24 candidate poses shot six times")
			end },
			-- (Run 17: pose 133 raises the equipped weapon across the face. Which way takes the held items off a
				-- model of you: 8 models, pose 133 on all, each a different way; the methods each has are logged.)
				{ key = "items", title = "hiding the held items on the model", handsOff = true, run = function(r)
					local grid = CreateFrame("Frame", nil, UIParent)
					grid:SetFrameStrata("DIALOG")
					grid:SetSize(8 * 150, 200)
					grid:SetPoint("CENTER")
					local back = grid:CreateTexture(nil, "BACKGROUND")
					back:SetAllPoints()
					back:SetColorTexture(0.05, 0.05, 0.07, 1)
					local NAMES = { "Player", "Player +Undress slot", "DressUp", "DressUp -16", "DressUp -16 -17", "DressUp -16 -17 -18",
						"DressUp Undress()", "DressUp -16 later" }
					local cells = {}
					for i = 1, 8 do
						local kind = (i <= 2) and "PlayerModel" or "DressUpModel"
						local ok, m = pcall(CreateFrame, kind, nil, grid)
						if ok and m then
							m:SetSize(150, 200)
							m:SetPoint("TOPLEFT", (i - 1) * 150, 0)
							pcall(m.SetUnit, m, "player")
							pcall(m.SetFacing, m, 0)
							cells[i] = m
						end
						local label = grid:CreateFontString(nil, "OVERLAY", "GameFontNormal")
						label:SetPoint("TOPLEFT", (i - 1) * 150 + 4, -4)
						label:SetText(i .. " " .. NAMES[i])
						label:SetWidth(142)
					end
					for _, name in ipairs({ "Undress", "UndressSlot", "TryOn", "SetItem", "GetItemTransmogInfo", "SetUseTransmogSkin" }) do
						r:Log(("PlayerModel.%s: %s; DressUpModel.%s: %s"):format(name, tostring(cells[1] and type(cells[1][name])),
							name, tostring(cells[3] and type(cells[3][name]))))
					end
					r:Verdict(cells[3] ~= nil, "a DressUpModel can be created")
					r:Sleep(1.5)
					local function Try(i, fn, ...)
						local m = cells[i]
						if not (m and type(m[fn]) == "function") then r:Log(("cell %d: no %s"):format(i, fn)) return end
						local ok, err = pcall(m[fn], m, ...)
						if not ok then r:Log(("cell %d: %s failed: %s"):format(i, fn, tostring(err))) end
					end
					Try(2, "UndressSlot", 16) Try(2, "UndressSlot", 17)
					Try(4, "UndressSlot", 16)
					Try(5, "UndressSlot", 16) Try(5, "UndressSlot", 17)
					Try(6, "UndressSlot", 16) Try(6, "UndressSlot", 17) Try(6, "UndressSlot", 18)
					Try(7, "Undress")
					r:Sleep(0.5)
					for i = 1, 8 do Try(i, "SetAnimation", 133) end
					r:Shot("held items, pose 133 (first look)", { before = 0.8 })
					Try(8, "UndressSlot", 16)
					r:Shot("held items, pose 133 (cell 8 hid its weapon after the pose)", { before = 0.8 })
					r:Shot("held items, pose 133 (again)", { before = 0.6 })
					grid:Hide()
					r:Verdict(true, "8 ways of hiding the held items shot")
				end },
				-- (The user asked: what animation does the character play while it crafts? Which model calls read an
				-- animation, what they say before and during a real craft, and shots of the character and of a model of
				-- you beside it, to match the character's motion with the ids from runs 15 and 16.)
				{ key = "liveanim", title = "the animation while you craft", run = function(r)
					local box = CreateFrame("Frame", nil, UIParent)
					box:SetFrameStrata("DIALOG")
					box:SetSize(300, 200)
					box:SetPoint("TOPLEFT", 40, -80)
					local back = box:CreateTexture(nil, "BACKGROUND")
					back:SetAllPoints()
					back:SetColorTexture(0.05, 0.05, 0.07, 1)
					local m = CreateFrame("DressUpModel", nil, box)
					m:SetSize(150, 200)
					m:SetPoint("LEFT")
					pcall(m.SetUnit, m, "player")
					pcall(m.SetFacing, m, 0)
					local meta = getmetatable(m)
					local index = meta and type(meta.__index) == "table" and meta.__index or nil
					local names = {}
					for k in pairs(index or {}) do
						if type(k) == "string" and (k:find("Anim") or k:find("Sequence") or k:find("Motion")) then names[#names + 1] = k end
					end
					table.sort(names)
					r:Log("model methods naming an animation: " .. (#names > 0 and table.concat(names, ", ") or "(none found)"))
					r:Log("globals naming the player's animation: " .. tostring(_G.UnitAnimation or _G.GetPlayerAnimation or _G.C_PlayerAnimation))
					r:Verdict(index ~= nil, "a model's method list could be read")
					local function Read(tag)
						for _, name in ipairs(names) do
							if name:find("^Get") or name:find("^Is") or name:find("^Has") and name ~= "HasAnimation" then
								local ok, a, b = pcall(m[name], m)
								r:Log(("%s %s() -> %s %s"):format(tag, name, ok and Show(a) or "error", ok and Show(b) or ""))
							end
						end
					end
					r:Sleep(1)
					Read("idle")
					r:WaitFor("Craft one item (a profession window, or cook something), then wait for it to finish",
						{ events = { "TRADE_SKILL_CRAFT_BEGIN", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" } })
					for n = 1, 4 do
						r:Sleep(0.8)
						Read("craft " .. n)
						r:Shot("while crafting " .. n, { before = 0 })
					end
					r:Sleep(8)
					Read("after")
					box:Hide()
					r:Verdict(true, "animation reads and four shots taken while crafting")
				end },
				{ key = "animsback", title = "the animations, seen from behind", handsOff = true, run = AnimsFromBehind },
				-- (Its page: opens, and each profession this client has has a tick that starts on.)
				{ key = "page", title = "the Craft Vision page", handsOff = true, run = function(r)
					r:Set("craftVision", true) r:Set("outsideCineCraft", true) -- (off, the page shows only "Turn on Craft Vision": its controls are what's judged)
					local ok, err = pcall(ns.OpenOptions, "Craft Vision")
					r:Sleep(1)
					r:Verdict(ok, "the page opened" .. (ok and "" or (": " .. tostring(err))))
					r:Shot("Craft Vision page", { behind = _G.SettingsPanel or UIParent })
					local want, ticks = 0, 0
					for _, look in ipairs(ThisClientsLooks()) do
						want = want + 1
						if ns.DEFAULTS[ns.CraftVisionShowKey(look)] == true then ticks = ticks + 1 end
					end
					r:Verdict(want >= 8 and ticks == want, ("a tick for each of this client's %d professions (%d on)"):format(want, ticks))
					local eyes = 0
					for _, look in ipairs(ThisClientsLooks()) do
						if ns.ShowMeAvailable("craft_" .. look) then eyes = eyes + 1 end
					end
					r:Verdict(eyes == want, ("an eye (a demo) for each of them (%d of %d)"):format(eyes, want))
					r:Verdict(ns.DEFAULTS[ns.CraftVisionLookKey("craftVisionFinish", ThisClientsLooks()[1])] == nil, "the finish ring has no switch (it is always on)")
					r:Verdict(ns.DEFAULTS.craftVisionCamera == true and ns.DEFAULTS.craftVisionStay == true and ns.DEFAULTS.craftVisionEdge == true and ns.DEFAULTS.craftVisionFocus == nil,
						"Camera, Stay until you move and Screen edge are on by default (Focused Crafting is gone)")
					-- (The list: the professions this character has learned; a last row shows the rest; nothing open until a click.)
					local P = ns.CraftVisionPageTest
					r:Verdict(P ~= nil, "the page's test hooks are there")
					if P then
						local raw = {}
						if _G.GetProfessions and _G.GetProfessionInfo then
							local l = { GetProfessions() }
							for i = 1, 5 do
								if l[i] then
									local info = { pcall(GetProfessionInfo, l[i]) }
									raw[#raw + 1] = ("%s:%s"):format(tostring(info[2]), tostring(info[8]))
								end
							end
						end
						local learned = ns.CraftVisionLearned()
						local names, mine = {}, 0
						for look in pairs(learned or {}) do names[#names + 1] = look end
						table.sort(names)
						local mined = learned and learned.mining and not learned.blacksmithing -- (a miner's row: Blacksmithing's look, named Mining)
						for _, look in ipairs(ThisClientsLooks()) do
							if not learned or learned[look] or (mined and look == "blacksmithing") then mine = mine + 1 end
						end
						r:Log(("professions: raw [%s]; learned looks: %s"):format(table.concat(raw, ", "), learned and table.concat(names, ",") or "unknown"))
						P.ShowAll(false)
						local st = P.State()
						r:Verdict(st.open == nil and not st.detail, "nothing is open until a profession is clicked")
						r:Verdict(st.shown == mine, ("only the learned professions are listed (%d of %d)"):format(st.shown, want))
						if mined then
							local said = table.concat(st.names, ", ")
							r:Verdict(said:find(learned.mining, 1, true) ~= nil and not said:find(ns.L["Blacksmithing"], 1, true),
								"a miner who is no blacksmith sees Mining, not Blacksmithing (" .. said .. ")")
						end
						r:Verdict(st.eyes <= 1, "the eyes show only when a row is pointed at (" .. st.eyes .. " showing)")
						P.ShowAll(true)
						st = P.State()
						r:Verdict(st.shown == want, ("Show all lists every profession (%d of %d)"):format(st.shown, want))
						r:Shot("Craft Vision page, Show all", { behind = _G.SettingsPanel or UIParent })
						local own = ThisClientsLooks()[1]
						local was = ns.GetDB().craftVisionFilter
						ns.GetDB().craftVisionFilter = { [own] = { items = { [858] = "Lesser Healing Potion", [2996] = "Bolt of Linen Cloth" } } } -- (two items skipped: the list drawn)
						P.Open(own)
						r:Sleep(0.5)
						st = P.State()
						r:Verdict(st.open == ThisClientsLooks()[1] and st.detail and st.height > 150, "a click opens that profession's options (" .. tostring(st.height) .. " high)")
						P.Scroll(0.5)
						r:Sleep(0.3)
						r:Shot("Craft Vision page, " .. own .. " open, middle", { behind = _G.SettingsPanel or UIParent })
						P.Scroll(1)
						r:Sleep(0.3)
						r:Shot("Craft Vision page, " .. own .. " open, bottom", { behind = _G.SettingsPanel or UIParent })
						P.Scroll(0)
						ns.GetDB().craftVisionFilter = was
						P.Open(nil)
						P.ShowAll(false)
						r:Verdict(not P.State().detail, "a second click closes them")
					end
					-- (General: Strength and Hidden while crafting; + More folds the rest. The frame hider's list opens under its row.)
					if P then
						local g = P.General()
						r:Verdict(not g.more and not g.hider, "General: + More and the hidden frames list start closed")
						r:Verdict(g.strength == 0.8, "Strength: one for all, 80% to start with (" .. tostring(g.strength) .. ")")
						P.OpenMore(true)
						P.OpenHider(true)
						r:Sleep(0.4)
						g = P.General()
						r:Verdict(g.more and g.hider and g.moreH > 150 and g.hiderH > 60, ("+ More and the list open (%d and %d high)"):format(g.moreH, g.hiderH))
						P.Scroll(1)
						r:Sleep(0.3)
						r:Shot("Craft Vision page, General with + More and the list open", { behind = _G.SettingsPanel or UIParent })
						local H, db = ns.FrameHider, ns.GetDB()
						local h1 = P.General().hiderH
						H.Add("craft", "bags")
						r:Sleep(0.3)
						local h2 = P.General().hiderH
						r:Verdict(H.Has("craft", "bags") and h2 > h1, ("adding a frame lists it, the list grows (%d -> %d)"):format(h1, h2))
						P.Scroll(1)
						r:Sleep(0.3)
						r:Shot("Craft Vision page, a frame added to the list", { behind = _G.SettingsPanel or UIParent })
						H.Reset("craft")
						r:Sleep(0.3)
						r:Verdict(H.IsDefault("craft") and P.General().hiderH == h1, "Reset puts the starting list back")
						-- (Stay until you move waits on Camera: a click while Camera is off changes nothing.)
						local camWas, stayWas = db.craftVisionCamera, db.craftVisionStay
						db.craftVisionCamera, db.craftVisionStay = false, true
						local sw = P.Switch("craftVisionStay")
						local click = sw and sw:GetScript("OnClick")
						if click then click(sw) end
						r:Verdict(click ~= nil and db.craftVisionStay == true, "Stay until you move: a click while Camera is off changes nothing")
						db.craftVisionCamera, db.craftVisionStay = camWas, stayWas
						P.OpenMore(false)
						P.OpenHider(false)
						P.Scroll(0)
					end
					-- (An eye's click, as a player's: the look plays in the page's picture, the settings not faded.)
					local first = ThisClientsLooks()[1]
					local started = ns.ShowMe("craft_" .. first, nil, true, nil, true)
					r:Sleep(1.8)
					local st = ns.CraftVisionState()
					r:Verdict(started and ns.ShowMeRunning("craft_" .. first) and st.running and st.drawn > 0,
						("an eye plays " .. first .. " in the picture (drawn %d)"):format(st.drawn or 0))
					r:Shot("Craft Vision page, playing " .. first, { behind = _G.SettingsPanel or UIParent })
					r:Sleep(2.4) -- (4.2 s in: 0.7 s into the finish, the item up)
					r:Shot("Craft Vision page, finishing " .. first, { behind = _G.SettingsPanel or UIParent })
					ns.StopShowMe()
					r:Sleep(0.3)
					r:Verdict(not ns.CraftVisionState().running, "stopping the demo ends the look")
				end },
				{ key = "craft", title = "craft one item", run = function(r)
				r:Set("craftVision", true) r:Set("outsideCineCraft", true)
				r:Set("craftVisionCamera", true)
				r:Set("craftVisionEdge", true)
				r:Set("craftVisionStay", false) -- (Stay holds the camera after a craft by design: this step checks it is put back, the held step checks the hold)
				-- (Craft Vision's own look while the craft runs: what it chose and drew; the cast bar's alpha with it.)
				local shown, hidden, runningSeen, itemRead, iconSeen, startQ, startSeen
				local zoomBefore, frontSeen, minZoom = GetCameraZoom and GetCameraZoom() or 0, false, 99
				local barBefore = (_G.PlayerCastingBarFrame or _G.CastingBarFrame or { GetAlpha = function() end }):GetAlpha()
					local edgeSeen
				local winHidden, winBefore, winName -- (the open profession window: hidden while the look shows, its alpha back after)
				local watch = CreateFrame("Frame")
				watch:SetScript("OnUpdate", function()
					local st = ns.CraftVisionState and ns.CraftVisionState()
					if st and st.running and (not shown or st.drawn > shown.drawn) then
						shown = { look = st.look, drawn = st.drawn }
					end
					if st and st.running and ns.CraftEdgeState and ns.CraftEdgeState().shown then edgeSeen = math.max(edgeSeen or 0, ns.CraftEdgeState().alpha) end
					if st and st.item and not itemRead then itemRead = { icon = st.item.icon, quality = st.item.quality } end
					if st and st.running and not startSeen then startSeen, startQ = true, st.q end -- (the quality the base look had at its first frame)
					if st and st.running and st.iconShown then iconSeen = true end
					local cam = ns.PlayingCameraScript and ns.PlayingCameraScript()
					if cam and cam.id == "craftfront" then -- (the camera swung round to the front)
						frontSeen = true
						minZoom = math.min(minZoom, GetCameraZoom())
					end
					for _, n in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }) do
						local w = _G[n]
						if w and w:IsShown() then
							winName = winName or n
							if st and st.running then
								if w:GetAlpha() == 0 then winHidden = true end
							elseif not winBefore then
								winBefore = w:GetAlpha()
							end
						end
					end
					local bar = _G.PlayerCastingBarFrame or _G.CastingBarFrame
					if bar and st and st.running then
						runningSeen = true
						if bar:GetAlpha() == 0 then hidden = true end
					end
				end)
			local seen, t0 = {}, nil
			local f = CreateFrame("Frame")
			for _, e in ipairs(EVENTS) do pcall(f.RegisterEvent, f, e) end
			f:SetScript("OnEvent", function(_, event, unit, _, spellID)
				if event:find("^UNIT_") and unit ~= "player" then return end
				t0 = t0 or GetTime()
				local id = event:find("^UNIT_") and spellID or unit
				local trade = _G.C_TradeSkillUI
				local info = Plain(id) and tonumber(id) and trade and trade.GetRecipeInfo and trade.GetRecipeInfo(tonumber(id))
				local name, _, _, startMs, endMs = UnitCastingInfo("player")
				seen[#seen + 1] = { event = event, id = id, recipe = info and true or false }
				if event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" and type(unit) == "table" then -- (what the result carries)
					local keys = {}
					for k, v in pairs(unit) do keys[#keys + 1] = tostring(k) .. "=" .. (Plain(v) and type(v) ~= "table" and tostring(v) or type(v)) end
					table.sort(keys)
					r:Log("crafted result: " .. table.concat(keys, ", "))
				end
				r:Log(("%+.2fs %s id=%s recipe=%s cast=%s %s s"):format(GetTime() - t0, event, Show(id),
					tostring(info and info.name or nil), Show(name),
					(Plain(startMs) and Plain(endMs) and startMs and endMs) and ("%.1f"):format((endMs - startMs) / 1000) or "-"))
			end)
			r:WaitFor("Craft one item from a profession window (or cook something). Not Disenchant, not gathering. Then wait for it to finish",
				{ events = { "TRADE_SKILL_CRAFT_BEGIN", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" } })
			-- (The camera is round and in by now: its swing takes 1.4 s from the start of the craft.)
			r:Shot("Craft Vision: the camera in front, mid-craft", { before = 2.2 })
			-- (q6394: waiting on the first SUCCEEDED ended on an instant First Aid cast, id 3273,
			-- before any craft; so wait for a START and then out the cast.)
			r:Sleep(15)
			f:UnregisterAllEvents()
				watch:SetScript("OnUpdate", nil)
				local info, look
				for _, e in ipairs(seen) do
					if e.event == "TRADE_SKILL_CRAFT_BEGIN" and ns.CraftVisionLookOfSpell then
						look, info = ns.CraftVisionLookOfSpell(tonumber(e.id))
						break
					end
				end
				r:Log(("Craft Vision looked for %s, showed %s, drew up to %s; profession info: %s"):format(tostring(look),
					tostring(shown and shown.look), tostring(shown and shown.drawn),
					info and ("%s / %s"):format(tostring(info.parentProfessionID), tostring(info.professionID)) or "none"))
				r:Verdict(shown ~= nil and shown.drawn > 0, "Craft Vision showed during the craft")
				r:Verdict(itemRead ~= nil, "the crafted item was read from the result (icon " .. tostring(itemRead and itemRead.icon) ..
					", quality " .. tostring(itemRead and itemRead.quality) .. ")")
				r:Verdict(iconSeen == true, "the item's icon showed in the finish")
				-- (The base look by quality needs the recipe's item at the start: GetRecipeOutputItemData.)
				r:Verdict(startQ ~= nil, "the recipe's item quality was known at the start of the craft: " .. tostring(startQ) ..
					" (the made item's: " .. tostring(itemRead and itemRead.quality) .. ")")
				local bar = _G.PlayerCastingBarFrame or _G.CastingBarFrame
				r:Verdict(runningSeen and hidden == true, "the cast bar was hidden while the look showed")
				if winName then
					local w = _G[winName]
					r:Verdict(winHidden == true, "the profession window (" .. winName .. ") was hidden while the look showed")
					r:Verdict(w and w:GetAlpha() == winBefore, ("...and its alpha is back after (%s, was %s)"):format(
						tostring(w and w:GetAlpha()), tostring(winBefore)))
				else
					r:Verdict(false, "no profession window was open to check (craft from its window)")
				end
				r:Verdict(frontSeen, "the camera script swung round to the front")
			r:Verdict((edgeSeen or 0) > 0.1, ("the screen edge came in during the craft (darkest piece %.2f)"):format(edgeSeen or 0))
			r:Verdict(not ns.CraftEdgeState().shown, "the screen edge is gone after the craft")
				if zoomBefore > 5 then
					r:Verdict(minZoom < 4.8, ("...and zoomed in to %.1f yards (from %.1f)"):format(minZoom, zoomBefore))
				end
				r:Verdict(not (ns.PlayingCameraScript and ns.PlayingCameraScript()) and math.abs(GetCameraZoom() - zoomBefore) < 0.6,
					("...and put back after the craft (zoom %.1f, was %.1f)"):format(GetCameraZoom(), zoomBefore))
				r:Verdict(bar and bar:GetAlpha() == barBefore and not ns.CraftVisionState().running,
					("...and its alpha is back after (%s, was %s)"):format(tostring(bar and bar:GetAlpha()), tostring(barBefore)))
				r:Verdict(info ~= nil, "the profession is read from the recipe (GetProfessionInfoByRecipeID)")
				-- (The filter's read at the start of a craft: the item.)
				local lastId = look and ns.CraftVisionLastItem(look)
				r:Log(("filter: the craft's item %s"):format(tostring(lastId)))
				r:Verdict(lastId ~= nil, "the craft's item was known at the start (" .. tostring(lastId) .. ")")
			local has = {}
			for _, s in ipairs(seen) do has[s.event] = s end
			r:Verdict(has.TRADE_SKILL_CRAFT_BEGIN ~= nil, "TRADE_SKILL_CRAFT_BEGIN fires for the craft")
			r:Verdict(has.UNIT_SPELLCAST_START ~= nil or has.UNIT_SPELLCAST_CHANNEL_START ~= nil, "a cast start event fires")
			local start = has.UNIT_SPELLCAST_START or has.UNIT_SPELLCAST_CHANNEL_START
			r:Verdict(start and Plain(start.id) and true or false, "the cast's spell id is readable")
			r:Verdict(start and start.recipe or false, "C_TradeSkillUI.GetRecipeInfo knows that id (a craft can be told from other casts)")
			r:Verdict(has.UNIT_SPELLCAST_SUCCEEDED ~= nil or has.UNIT_SPELLCAST_STOP ~= nil, "an end event fires")
		end },
		-- (A Disenchant, as a probe: does it send CRAFT_BEGIN or an ITEM_CRAFTED_RESULT, or only loot? What does each carry, and when? The findings are in the log lines; the verdicts only say it was captured.)
		{ key = "disenchant", title = "disenchant one item: which events, what they carry", run = function(r)
			r:Set("craftVision", true) r:Set("outsideCineCraft", true)
			local known = _G.IsPlayerSpell and _G.IsPlayerSpell(13262) or (_G.IsSpellKnown and _G.IsSpellKnown(13262))
			r:Log("Disenchant (13262) known: " .. tostring(known))
			local DE = { "TRADE_SKILL_CRAFT_BEGIN", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "TRADE_SKILL_CRAFT_RESULT", "TRADE_SKILL_CURRENCY_REWARD_RESULT",
				"UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED",
				"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_FAILED",
				"LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "CHAT_MSG_LOOT", "ITEM_PUSH" }
			local seen, counts, t0 = {}, {}, nil
			local startedSeen, kindsMax, lootSlots, iconSeen2, castOn, lootLines = false, 0, 0, false, false, 0
			local f = CreateFrame("Frame")
			for _, e in ipairs(DE) do pcall(f.RegisterEvent, f, e) end
			f:SetScript("OnEvent", function(_, event, a, b, c, d)
				if event:find("^UNIT_") and a ~= "player" then return end
				if event == "UNIT_SPELLCAST_START" and c == 13262 then castOn = true end
				t0 = t0 or GetTime()
				counts[event] = (counts[event] or 0) + 1
				local st = ns.CraftVisionState and ns.CraftVisionState()
				if st and st.running and st.dis then startedSeen = true end
				if st and (st.kinds or 0) > kindsMax then kindsMax = st.kinds end
				if st and st.icon2Shown then iconSeen2 = true end
				local line = ("%+.2fs %s"):format(GetTime() - t0, event)
				if event:find("^UNIT_") then
					local sid = event == "UNIT_SPELLCAST_SENT" and d or c -- (SENT: unit, target, castGUID, spellID; the rest: unit, castGUID, spellID)
					local nm = Plain(sid) and type(sid) == "number" and _G.C_Spell and _G.C_Spell.GetSpellName and _G.C_Spell.GetSpellName(sid)
					line = line .. (" spell=%s (%s)"):format(Show(sid), tostring(nm))
					if event == "UNIT_SPELLCAST_SENT" then line = line .. " target=" .. Show(b) end
				elseif event == "CHAT_MSG_LOOT" then
					line = line .. " text=" .. Show(a)
					if castOn and Plain(a) and type(a) == "string" and a:find("receive loot", 1, true) then lootLines = lootLines + 1 end -- (only loot lines after the cast: qf43b counted the player's own item lines from before it)
				elseif event == "ITEM_PUSH" then
					line = line .. (" bag=%s icon=%s"):format(Show(a), Show(b))
				elseif (event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" or event == "TRADE_SKILL_CURRENCY_REWARD_RESULT") and type(a) == "table" then
					local keys = {}
					for k, v in pairs(a) do keys[#keys + 1] = tostring(k) .. "=" .. (Plain(v) and type(v) ~= "table" and tostring(v) or type(v)) end
					table.sort(keys)
					line = line .. " {" .. table.concat(keys, ", ") .. "}"
				elseif (event == "LOOT_OPENED" or event == "LOOT_READY") and _G.GetNumLootItems then
					local n = _G.GetNumLootItems()
					if Plain(n) and type(n) == "number" and n > lootSlots then lootSlots = n end
					line = line .. " slots=" .. Show(n)
					for i = 1, (Plain(n) and type(n) == "number") and math.min(n, 6) or 0 do
						local _, name, qty = _G.GetLootSlotInfo(i)
						line = line .. (" [%d: %s x%s]"):format(i, Show(name), Show(qty))
					end
				end
				line = line .. (" | Craft Vision running=%s look=%s items=%s n1=%s"):format(tostring(st and st.running), tostring(st and st.look),
					tostring(st and st.kinds), tostring(st and st.n1))
				seen[#seen + 1] = event
				r:Log(line)
			end)
			r:WaitFor("Disenchant one item (Enchanting > Disenchant, then click an item), and wait until it is done and looted",
				{ events = { "UNIT_SPELLCAST_START" }, filter = function(_, unit, _, spell) return unit == "player" and spell == 13262 end }) -- (only the Disenchant: q81b4's wait ended on another cast, and its shot came a second early)
			r:Shot("Craft Vision: a Disenchant finishing", { before = 3.9 })
			r:Sleep(10)
			f:UnregisterAllEvents()
			local parts = {}
			for _, e in ipairs(DE) do if counts[e] then parts[#parts + 1] = e .. " x" .. counts[e] end end
			r:Log("events seen: " .. (#parts > 0 and table.concat(parts, ", ") or "none"))
			r:Verdict(counts.UNIT_SPELLCAST_START ~= nil or counts.UNIT_SPELLCAST_CHANNEL_START ~= nil, "a cast started (the events are in the log)")
			r:Verdict(counts.UNIT_SPELLCAST_SUCCEEDED ~= nil or counts.UNIT_SPELLCAST_STOP ~= nil, "the cast ended (the events are in the log)")
			r:Log(("second icon shown: %s (it should be only with 2 or more kinds of loot)"):format(tostring(iconSeen2)))
			r:Verdict(startedSeen, "Craft Vision started on the Disenchant cast")
			r:Verdict(kindsMax >= 1 and kindsMax == math.min(math.max(lootSlots, lootLines), 3),
				("the loot was read: %d kind(s) for %d slot(s) and %d loot chat line(s)"):format(kindsMax, lootSlots, lootLines))
			r:Verdict(not ns.CraftVisionState().running, "it ended by itself")
		end },
		-- (A player's clips, 2026-12-27, B249: a craft begun with the camera far out ran it into first person. Hands off: the demo show's
		-- first beat plays the real camera.)
		{ key = "farcam", title = "Craft Vision's camera from far out", handsOff = true, run = function(r)
			if InCombatLockdown() or (IsMounted and IsMounted()) then r:Skip("in a fight or mounted") return end
			if not (ns.CraftVisionShow and ns.PlayCameraScript and ns.CatchZoomIn) then r:Skip("the show or Cameras isn't loaded") return end
			r:Keep("farcam", { speed = GetCVar("cameraZoomSpeed"), factor = GetCVar("cameraDistanceMaxZoomFactor") })
			r:Set("craftVision", true) r:Set("outsideCineCraft", true) r:Set("craftVisionCamera", true)
			r:Set("shoulderCam", false) r:Set("outsideCineCameras", true)
			SetCVar("cameraDistanceMaxZoomFactor", 2.6)
			r:Sleep(1)
			local yours = GetCVar("cameraZoomSpeed")
			local function Zoom() return GetCameraZoom() end
			local function Place(yards)
				-- (The way back before it over and your zoom speed yours again: asked at the crawl, it doesn't get there and spoils the next.)
				local untilAt = GetTime() + 15
				while (ns.PlayingCameraScript() or math.abs((tonumber(GetCVar("cameraZoomSpeed")) or 0) - (tonumber(yours) or 0)) > 0.01) and GetTime() < untilAt do r:Sleep(0.25) end
				for _ = 1, 4 do
					local by = Zoom() - yards
					if math.abs(by) < 0.1 then break end
					if by > 0 then CameraZoomIn(by) else CameraZoomOut(-by) end
					r:Sleep(1.5)
				end
				return Zoom()
			end
			-- The first asks with the zoom and speed they were sent at; ten times a second the zoom and what was asked since the last.
			if not ns.farCamHooked then
				ns.farCamHooked = true
				for name, sign in pairs({ CameraZoomIn = -1, CameraZoomOut = 1 }) do
					hooksecurefunc(name, function(amount)
						local w = ns.farCamWatch
						if not w then return end
						w.n, w.sum = w.n + 1, w.sum + sign * (tonumber(amount) or 0)
						if #w.asks < 12 then w.asks[#w.asks + 1] = ("%.2f:%+.2f@%.1f/%s"):format(GetTime() - w.t0, sign * (tonumber(amount) or 0), Zoom(), tostring(GetCVar("cameraZoomSpeed"))) end
					end)
				end
			end
			local reader = ns.farCamReader or CreateFrame("Frame")
			ns.farCamReader = reader
			local function Watch(goal)
				local w = { t0 = GetTime(), n = 0, sum = 0, told = 0, asks = {}, path = {}, next = 0, from = Zoom(), low = Zoom() }
				ns.farCamWatch = w
				reader:SetScript("OnUpdate", function()
					local t, z = GetTime() - w.t0, Zoom()
					if z < w.low then w.low, w.lowAt = z, t end
					-- (Standing still on the way: past the slow start, not there yet.)
					if math.abs(z - (w.last or z)) < 0.001 and math.abs(w.from - z) > 0.5 and math.abs(z - goal) > 0.3 then w.still = (w.still or 0) + t - w.at else w.still = 0 end
					w.stood, w.last, w.at, w.frames = math.max(w.stood or 0, w.still), z, t, (w.frames or 0) + 1
					if not w.there and math.abs(z - goal) < 0.3 then w.there = t end
					if t >= w.next and #w.path < 80 then w.next = w.next + 0.1 w.path[#w.path + 1] = ("%.2f(%.2f)"):format(z, w.sum - w.told) w.told = w.sum end
				end)
				return w
			end
			local function Done(label, w)
				reader:SetScript("OnUpdate", nil)
				ns.farCamWatch = nil
				w.held = Zoom()
				r:Log(("farcam %s: from %.2f, lowest %.2f at %s s, held %.2f; %d asks, %.2f in all, moved %.2f"):format(label, w.from, w.low,
					w.lowAt and ("%.2f"):format(w.lowAt) or "-", w.held, w.n, w.sum, w.held - w.from))
				r:Log("farcam " .. label .. " path: " .. table.concat(w.path, " "))
				r:Log("farcam " .. label .. " asks: " .. table.concat(w.asks, "  "))
				return w
			end
			-- The craft camera from two distances, nothing in its way (its zoom asked every frame); then the camera shoved in to about a
			-- yard, as the player's ran in: with the path running, as it settles, and after it has stopped. It has to come back to 4.2.
			-- Last a scroll of yours after it: that one stays. (B249, Camera/ZoomGuard.lua's CatchZoomIn and WatchZoomIn.)
			local function Shove(what)
				local by, guard = Zoom() - 1, ns.zoomGuard
				local at, asks = guard and guard.oursAt, guard and guard.asks
				if what == "scroll" then CameraZoomIn(1.5) return end -- (a plain call counts as yours)
				ns.CallCameraFunction("CameraZoomIn", by)
				if guard then guard.oursAt, guard.asks = at, asks end -- (the shove isn't one of our cameras')
			end
			-- (Proved in run qcb4b: end, after, scroll and the quest cam; again with ns.farCamAll = true. That run's asks landed short,
			-- a stop of half a second at 6.1 yards and a way back 1.4 short, q7deb's too: so how long it stands still, when it's there, where it's back.)
			local cases = { { 15 }, { 38 }, { 38 }, { 15, "mid", 0.8 } }
			if ns.farCamAll then
				for _, more in ipairs({ { 15, "end", 1.8 }, { 15, "after", 3 }, { 15, "scroll", 3 } }) do cases[#cases + 1] = more end
			end
			for _, case in ipairs(cases) do
				local far, what, when = case[1], case[2], case[3]
				local label = ("craft from %d yd, %s"):format(far, what and "shoved: " .. what or "left alone")
				local at = Place(far)
				r:Verdict(math.abs(at - far) < 0.5, ("%s: it starts there (%.2f)"):format(label, at))
				local w = Watch(4.2)
				ns.CraftVisionShow(true)
				local playing = ns.PlayingCameraScript()
				local ours = playing and playing.id == "craftfront"
				if when then
					r:Sleep(when)
					w.shoved = Zoom()
					Shove(what)
					r:Sleep(what == "scroll" and 5.5 or what == "after" and 4 or 3)
				else
					r:Sleep(3)
				end
				if what == "end" then r:Shot("farcam " .. label, { before = 0.1 }) end
				Done(label, w)
				r:Verdict(ours or false, label .. ": the craft camera played")
				if what == "scroll" then
					r:Verdict(math.abs(w.held - (w.shoved - 1.5)) < 0.5, ("%s: your scroll stays (%.2f to %.2f)"):format(label, w.shoved, w.held))
				else
					if what then r:Verdict(w.low < 3.75, ("%s: the shove took it in (closest %.2f)"):format(label, w.low)) end
					r:Verdict(math.abs(w.held - 4.2) < 0.3 and (what or w.low > 3.7), ("%s: it ends at 4.2 (held %.2f, closest %.2f)"):format(label, w.held, w.low))
				end
				if not what then
					r:Verdict((w.stood or 9) < 0.15 and w.there and w.there < 1.7, ("%s: no stop on the way (stood still %.2f s, near 4.2 after %s s, %d frames)"):format(label, w.stood or -1, w.there and ("%.2f"):format(w.there) or "-", w.frames or 0))
				end
				local back = Watch(at)
				ns.CraftVisionShow(false)
				local untilAt = GetTime() + 8
				while ns.PlayingCameraScript() and GetTime() < untilAt do r:Sleep(0.25) end
				Done(label .. ", way back", back)
				if what == "scroll" then
					r:Log(("farcam %s: back at %.2f"):format(label, Zoom()))
				else
					r:Verdict(math.abs(Zoom() - at) < 0.3 and (back.stood or 9) < 0.15, ("%s: back where it began (%.2f, began %.2f), no stop on the way (%.2f s, there after %s s)"):format(
						label, Zoom(), at, back.stood or -1, back.there and ("%.2f"):format(back.there) or "-"))
				end
			end
			-- What one small zoom ask of ours costs (a camera script asks one a frame now, ten a second before): 100 out and in.
			if debugprofilestop and ns.farCamAll then
				Place(8)
				local from = debugprofilestop()
				for _ = 1, 50 do
					ns.CallCameraFunction("CameraZoomOut", 0.02)
					ns.CallCameraFunction("CameraZoomIn", 0.02)
				end
				r:Log(("farcam cost: 100 zoom asks of 0.02 took %.3f ms"):format(debugprofilestop() - from))
			end
			-- The quest cam's zoom (the Chat Cam's too), shoved as it settles.
			if ns.QuestCamZoomTo and ns.farCamAll then
				local at = Place(12)
				local w = Watch(5)
				ns.QuestCamZoomTo(5, 1.5, "test")
				if ns.QuestCamWake then ns.QuestCamWake() end
				r:Sleep(1.7)
				Shove("end")
				r:Sleep(3)
				Done("quest cam", w)
				r:Verdict(w.low < 4.55, ("quest cam: the shove took it in (from %.2f, closest %.2f)"):format(at, w.low))
				r:Verdict(math.abs(w.held - 5) < 0.3, ("quest cam: it ends at 5 (held %.2f)"):format(w.held))
			end
			Place(8)
		end },
		-- (The camera stays in front after a craft: two real casts (a craft or a Disenchant, one after the other), then one jump. The game says which of the jump's signs it sends.)
		{ key = "held", title = "the camera stays in front after a craft, until you jump", run = function(r)
			r:Set("craftVision", true) r:Set("outsideCineCraft", true)
			r:Set("craftVisionCamera", true)
			r:Set("craftVisionStay", true)
			ns.CraftProbeJumps = ns.CraftProbeJumps or 0
			if not ns.CraftProbeJumpHooked and _G.hooksecurefunc and _G.JumpOrAscendStart then
				ns.CraftProbeJumpHooked = true
				hooksecurefunc("JumpOrAscendStart", function() ns.CraftProbeJumps = ns.CraftProbeJumps + 1 end)
			end
			local jumps0, moved
			local t0 = GetTime()
			jumps0 = ns.CraftProbeJumps
			local function Zoom() return _G.GetCameraZoom and _G.GetCameraZoom() or -1 end
			local function Where(label)
				local st = ns.CraftVisionState()
				local cs = ns.CameraScriptState and ns.CameraScriptState()
				r:Log(("%+.2fs %s: zoom %.2f running=%s held=%s front=%s | script %s phase %s t=%s | moving=%s falling=%s jumps=%d"):format(GetTime() - t0, label, Zoom(),
					tostring(st.running), tostring(st.held), tostring(st.front), cs and cs.script and tostring(cs.script.id) or "none", cs and tostring(cs.phase) or "-",
					cs and ("%.1f"):format(cs.t or 0) or "-", tostring(ns.playerMoving), tostring(_G.IsFalling and _G.IsFalling()), ns.CraftProbeJumps - jumps0))
			end
			local f = CreateFrame("Frame")
			for _, e in ipairs({ "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED" }) do pcall(f.RegisterEvent, f, e) end
			f:SetScript("OnEvent", function(_, event, unit)
				if event:find("^UNIT_") and unit ~= "player" then return end
				if event == "PLAYER_STARTED_MOVING" then moved = true end
				Where(event)
			end)
			local zoom0 = Zoom()
			Where("start")
			r:WaitFor("Craft one thing (or Disenchant one item) and wait for it to finish. Then craft a second thing, and wait. Then jump once.", { events = { "UNIT_SPELLCAST_START" }, filter = function(_, unit) return unit == "player" end })
			local first = ns.PlayingCameraScript and ns.PlayingCameraScript()
			r:Verdict(first ~= nil and first.id == "craftfront", "the first craft played the front camera")
			r:WaitFor(nil, { check = function() return ns.CraftVisionState().held end })
			r:Sleep(2)
			Where("first craft over")
			local cs = ns.CameraScriptState and ns.CameraScriptState()
			r:Verdict(ns.CraftVisionState().held and cs and cs.script and cs.script.id == "craftfront" and cs.phase == "steps", "after the craft the front camera stays (held, still playing its steps)")
			local zoomHeld = Zoom()
			r:Verdict(zoomHeld < zoom0 - 1 or zoomHeld < 5, ("and it is still zoomed in (%.2f, was %.2f)"):format(zoomHeld, zoom0))
			r:Shot("Craft Vision: the camera stays in front after a craft")
			r:WaitFor("Craft (or Disenchant) a second thing now, and wait", { events = { "UNIT_SPELLCAST_START" }, filter = function(_, unit) return unit == "player" end })
			r:Sleep(1.5)
			Where("second craft")
			r:Verdict(ns.PlayingCameraScript and ns.PlayingCameraScript() == first and not ns.CraftVisionState().held and ns.CraftVisionState().running,
				"the second craft kept the same camera (no new swing)")
			r:Verdict(math.abs(Zoom() - zoomHeld) < 0.6, ("with no zoom in or out between them (%.2f to %.2f)"):format(zoomHeld, Zoom()))
			r:Verdict(ns.CraftVisionState().front == 1, "and the hands drawn for the camera in front")
			r:WaitFor(nil, { check = function() return ns.CraftVisionState().held end })
			r:Sleep(1.5)
			Where("second craft over")
			r:Verdict(ns.CraftVisionState().held, "held again after the second craft")
			jumps0, moved = ns.CraftProbeJumps, false -- (qf049/q7a53: "moved" was true from walking earlier, so the wait was stale and never ended)
			r:WaitFor("Jump once (stay where you are)", { check = function() return ns.CraftProbeJumps > jumps0 or moved or (_G.IsFalling and _G.IsFalling()) end })
			r:Log(("the jump: hook saw it %s, PLAYER_STARTED_MOVING %s, IsFalling %s"):format(tostring(ns.CraftProbeJumps > jumps0), tostring(moved), tostring(_G.IsFalling and _G.IsFalling())))
			r:Sleep(0.5)
			Where("just after the jump")
			r:Sleep(3)
			Where("3 s after the jump")
			r:Shot("Craft Vision: the camera back after the jump")
			local after = ns.CameraScriptState and ns.CameraScriptState()
			r:Verdict(not ns.CraftVisionState().held and not (after and after.script and after.script.id == "craftfront" and after.phase == "steps"), "the jump ended the hold (it went back)")
			r:Verdict(Zoom() > zoomHeld + 1 or Zoom() >= zoom0 - 0.5, ("and the zoom is back out (%.2f, was %.2f before the crafts)"):format(Zoom(), zoom0))
			f:UnregisterAllEvents()
		end },
		-- (The recording mode, /cine debug craftsreal: one real craft of anything plays the first look, named; the next craft would play the second.)
		{ key = "record", title = "recording: a craft plays the next look", run = function(r)
			r:Verdict(ns.CraftVisionRecord ~= nil, "the recording mode is loaded (dev copy)")
			if not ns.CraftVisionRecord then return end
			r:Set("craftVision", true) r:Set("outsideCineCraft", true)
			ns.HandleSlash("debug craftsreal") -- (the real-craft recording a video of real crafts is started with)
			local n = ns.CraftVisionRecordState().n
			local first = ThisClientsLooks()[1]
			r:Verdict(n == 10 and ns.CraftVisionRecordState().on, "/cine debug craftsreal arms one step per profession, the retail-only two too: " .. tostring(n))
			local seenLook, seenQ, seenCard
			local watch = CreateFrame("Frame")
			watch:SetScript("OnUpdate", function()
				local st = ns.CraftVisionState()
				if st.running and not seenLook then seenLook, seenQ, seenCard = st.look, st.q, ns.CraftVisionRecordState().card end
			end)
			r:WaitFor("Craft one item (linen bandages is fine). Then wait for it to finish",
				{ events = { "TRADE_SKILL_CRAFT_BEGIN", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" } })
			r:Shot("Craft Vision recording: the title card on the screen", { before = 1.5 })
			r:Sleep(12)
			watch:SetScript("OnUpdate", nil)
			local st = ns.CraftVisionRecordState()
			ns.CraftVisionRecord(false)
			r:Verdict(seenLook == first and seenQ == 4, ("the craft played the first look at Epic (%s, quality %s)"):format(tostring(seenLook), tostring(seenQ)))
			r:Verdict(seenCard == "Alchemy", "its title card was on the screen: " .. tostring(seenCard))
			r:Verdict(st.at == 2, "the finished craft moved on to step " .. tostring(st.at))
			r:Verdict(not ns.CraftVisionRecordState().on and not ns.CraftVisionState().running, "stopping ends the recording")
		end },
		-- (The Follow HUD's Craft Vision row: the hands drawn round where you stand over your shoulder. A blue mark at the usual
		-- place, a red one where Craft Vision draws now; shots behind you and from the front, to see how it sits on the player.)
		{ key = "spot", title = "Craft Vision over your shoulder (the Follow HUD row)", run = function(r) SpotRun(r, false) end },
		-- (The same with the swing to the front: the offset is the camera's sideways, so you stand on the same side from the front.)
		{ key = "spotfront", title = "Craft Vision over your shoulder, camera in front", run = function(r) SpotRun(r, true) end },
	},
})
