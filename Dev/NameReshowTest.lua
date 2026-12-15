-- /cine debug namereshow [steps]: a name shown again, frame by frame. The user's
-- video (2026-12-15, Cinematic Showcase/raw/2026-12-15 11-53-47.mp4): a service
-- NPC's name blinks on and off; on two of its returns its FIRST frame was drawn
-- about 1.5x its size, the next frame normal. Run q0e03 (2026-12-15): our size,
-- pixel height and measure were the SAME on every frame; what moved was the
-- text's effective scale on screen: 1.0 (25 px, 1.56x) on the first frame(s) or
-- all of a show, 0.41 (10 px) settled in two, 0.64 (16 px, right) in the first.
-- The owner is likely ns.plateNameCounter.Apply (PlateParts.lua: the name
-- ignoring its plate's scale, drawn at the UI's). This logs, for the first 8
-- frames after every show, the whole scale chain, and every Apply call with
-- what it did, then runs the same cycles with the counter off (ns.plateNameNoCounter,
-- the old way) to see whether the spikes go.
--   1 cycle   hands off: Name Style off and on again 6 times (the names hide and
--             come back, each a fresh show), counter on; the same 6 times with
--             the counter off; then 20 s of the names left alone (the game's own
--             blinking, as in the video), counter on
-- (Run q9600: 39 re-shows of plates that stayed, counter on and off: none
-- spiked. A third phase takes the plates away and back, nameplateMaxDistance 1.)
-- PASS (per phase): no show's first 6 frames drew a height 20% off its settled
-- one (frames 7-8), and every show settled at one height. FAIL lists each (plate,
-- frame, drawn vs settled) with the chain.
-- Into CinematicDB.nameReshowLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local FRAMES, SPIKE = 8, 0.2
local CYCLES, WATCH = 6, 20
-- (The target groups: a name's bottom edge on screen this many px off its settled
-- spot is a spike too. The video 2026-12-15 13-27-19: the first frame 1.5x wide
-- AND ~40 px lower, the same centre.)
local POSPX = 6
local TARGETS = 8 -- the user's targets in the target step
local POSGROUPS = { target = true, switch = true }

local function Plain(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.3f"):format(value) end
	return tostring(value)
end

-- A call's answer, plain: nil on an error.
local function Ask(object, method, ...)
	local fn = object and object[method]
	if not fn then return nil end
	local ok, value = pcall(fn, object, ...)
	if ok then return value end
end

local function Drawn(text)
	local ok, _, size = pcall(text.GetFont, text)
	local okScale, es = pcall(text.GetEffectiveScale, text)
	local _, high = GetPhysicalScreenSize()
	if ok and okScale and type(size) == "number" and type(es) == "number" and high then
		return size * es * high / 768, es
	end
end

local function CineOn(on)
	if (ns.lastCinematic and true or false) ~= on and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
end

-- The scale chain of a text now.
local function Chain(plate, text)
	local parent = text.GetParent and text:GetParent()
	local counter = ns.plateNameCounter
	return {
		scale = Ask(text, "GetScale"), ignoring = Ask(text, "IsIgnoringParentScale"), flag = text.counterIgnore,
		wanted = counter and counter.Wanted and Ask(counter, "Wanted", text),
		parentScale = Ask(parent, "GetScale"), parentEs = Ask(parent, "GetEffectiveScale"),
		plateScale = Ask(plate, "GetScale"), plateEs = Ask(plate, "GetEffectiveScale"), ui = UIParent:GetEffectiveScale(),
	}
end

-- A text's bottom edge on screen, in pixels of the physical screen height.
local function Bottom(text)
	-- (Run q2452: GetBottom was nil on every row. Tried in turn: the text's bottom, its
	-- top, its centre, the line's anchor's bottom. Whichever answers, the SAME one is
	-- read each frame; Place says which.)
	local es = Ask(text, "GetEffectiveScale")
	local _, high = GetPhysicalScreenSize()
	if type(es) ~= "number" or not high then return end
	local y = Ask(text, "GetBottom")
	local how = "bottom"
	if type(y) ~= "number" then y, how = Ask(text, "GetTop"), "top" end
	if type(y) ~= "number" then
		local _, cy = Ask(text, "GetCenter")
		y, how = cy, "center"
	end
	if type(y) ~= "number" then
		local frame = text:GetParent()
		y, how = Ask(frame and frame.name, "GetBottom"), "name bottom"
	end
	if type(y) == "number" then return y * es * high / 768, how end
end

local rec -- the recording: { shows = {}, list = {}, calls = {}, frame = n, applies = {}, ring = {}, pre = {} }
local watcher = CreateFrame("Frame")
watcher:Hide()

local function Sample(plate, text, show)
	local drawn, es = Drawn(text)
	local okAlpha, alpha = pcall(text.GetAlpha, text)
	show.rows[#show.rows + 1] = {
		n = #show.rows + 1, frame = rec.frame, drawn = drawn, es = es,
		size = text.size, px = text.px, pxPer = text.pxPer, ratio = text.scaleRatio,
		minPx = text.minPx, maxPx = text.maxPx, chain = Chain(plate, text),
		alpha = okAlpha and alpha or nil, calls = rec.calls[plate] or 0, y = Bottom(text), place = select(2, Bottom(text)),
		pre = #show.rows == 0 and rec.pre[plate] and { unpack(rec.pre[plate]) } or nil,
	}
	rec.calls[plate] = 0
end

local function Tick()
	if not rec then return end
	rec.frame = rec.frame + 1
	local plates = C_NamePlate.GetNamePlates() or {}
	for _, plate in ipairs(plates) do
		local text = ns.PlateNameText(plate)
		local show = rec.shows[plate]
		if text then
			if not (show and show.open) then
				-- (A text shown now that wasn't the frame before: a show.)
				local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
				local name = unit and UnitName(unit)
				show = { open = true, rows = {}, at = GetTime(), plate = plate, first = rec.frame,
					who = (type(name) == "string" and not (issecretvalue and issecretvalue(name))) and name or "?",
					phase = rec.phase, group = rec.group }
				rec.shows[plate] = show
				rec.list[#rec.list + 1] = show
			end
			if #show.rows < FRAMES then Sample(plate, text, show) end
		elseif show and show.open then
			show.open = false
			rec.shows[plate] = nil
		end
		-- (The plate's own scale for the 3 frames before a name shows: in the
		-- video the plate and the name were one scale too big together.)
		if not text then
			local ring = rec.ring[plate] or {}
			rec.ring[plate] = ring
			ring[#ring + 1] = { frame = rec.frame, scale = Ask(plate, "GetScale"), es = Ask(plate, "GetEffectiveScale"),
				unitFrame = Ask(plate.UnitFrame, "GetScale"), shown = plate:IsShown() }
			if #ring > 3 then table.remove(ring, 1) end
			rec.pre[plate] = ring
		end
	end
	-- (A plate that went away: its show closed.)
	for plate, show in pairs(rec.shows) do
		if not (plate.UnitFrame and plate:IsShown()) then show.open = false; rec.shows[plate] = nil end
	end
end
watcher:SetScript("OnUpdate", Tick)

local function Chains(c)
	return ("text scale %s ignoring %s flag %s wanted %s | UnitFrame scale %s eff %s | plate scale %s eff %s | UI %s")
		:format(Plain(c.scale), Plain(c.ignoring), Plain(c.flag), Plain(c.wanted), Plain(c.parentScale),
			Plain(c.parentEs), Plain(c.plateScale), Plain(c.plateEs), Plain(c.ui))
end

-- One group's verdict: "on" (counter on) or "off".
local function Judge(r, group)
	local bad, complete, unsettled = 0, 0, 0
	for index, show in ipairs(rec.list) do
		local rows = show.rows
		if show.group == group and #rows >= FRAMES then
			complete = complete + 1
			local a, b = rows[FRAMES - 1].drawn, rows[FRAMES].drawn
			local settled = a and b and (a + b) / 2
			local spiked
			if settled and settled > 0 then
				for i = 1, FRAMES - 2 do
					local d = rows[i].drawn
					-- (A frame at alpha 0 is not seen: the first frame of a show is held there
					-- while its scale settles, ns.plateNameSettle.)
					local seen = not (type(rows[i].alpha) == "number" and rows[i].alpha < 0.05)
					if seen and d and math.abs(d / settled - 1) > SPIKE then spiked = spiked or {}; spiked[#spiked + 1] = i end
				end
			end
			if POSGROUPS[group] then
				local ya, yb = rows[FRAMES - 1].y, rows[FRAMES].y
				local sy = ya and yb and (ya + yb) / 2
				if sy then
					for i = 1, FRAMES - 2 do
						local y = rows[i].y
						if y and math.abs(y - sy) > POSPX then
							spiked = spiked or {}
							spiked[#spiked + 1] = i
						end
					end
				end
			end
			-- (Settled at a height other than the one the size and measure make: our
			-- px held 16 and the text drew 25 or 10 in run q0e03.)
			local held = rows[FRAMES].px
			local off = settled and held and held > 0 and math.abs(settled / held - 1)
			if spiked or (off and off > SPIKE) then bad = bad + 1 end
			r:Log(("[%s] show %d (%s, %s) %s: settled %.1f px; first frames %s"):format(group, index, show.who, show.phase,
				spiked and ("SPIKE at frames " .. table.concat(spiked, ",")) or (off and off > SPIKE and "SETTLED OFF its held px" or "steady"), settled or 0,
				(function()
					local out = {}
					for i = 1, FRAMES do out[i] = rows[i].drawn and ("%.1f"):format(rows[i].drawn) or "-" end
					return table.concat(out, " ")
				end)()))
			if spiked or (off and off > SPIKE) then
				if not spiked then unsettled = unsettled + 1 end
				for i = 1, FRAMES do
					local x = rows[i]
					r:Log(("  frame %d (+%d): drawn %s es %s size %s px %s pxPer %s ratio %s alpha %s bottom %s OwnName x%d | %s")
						:format(i, x.frame - rows[1].frame, Plain(x.drawn), Plain(x.es), Plain(x.size), Plain(x.px),
						Plain(x.pxPer), Plain(x.ratio), Plain(x.alpha), Plain(x.y) .. "/" .. tostring(x.place), x.calls, Chains(x.chain)))
				end
				for _, p in ipairs(rows[1].pre or {}) do
					r:Log(("  before the show, frame %d: plate scale %s eff %s UnitFrame scale %s shown %s"):format(
						p.frame - rows[1].frame, Plain(p.scale), Plain(p.es), Plain(p.unitFrame), Plain(p.shown)))
				end
				-- (Every Apply of this plate's text from a frame before the show to its 8th.)
				for _, call in ipairs(rec.applies[show.plate] or {}) do
					if call.frame >= show.first - 1 and call.frame <= show.first + FRAMES then
						r:Log(("  Apply at frame +%d: wanted %s changed %s | after: %s"):format(call.frame - show.first,
							Plain(call.wanted), Plain(call.changed), Chains(call.after)))
					end
				end
			end
		end
	end
	r:Log(("[%s] %d shows seen, %d with all %d frames, %d spiked"):format(group, #rec.list, complete, FRAMES, bad))
	if complete == 0 then
		-- (The target group's own text may never show: a hostile target with its bar up
		-- is the game's name; tname judges that one.)
		return r:Skip(group .. ": no name of ours was shown with its frames recorded")
	end
	r:Verdict(bad == 0, ("[%s] no show's first frames were drawn %d%% off their settled size (%d of %d spiked)")
		:format(group, SPIKE * 100, bad, complete))
end

-- (Tools/offline/namereshowjudge.lua: the verdict on made-up recordings.)
ns.NameReshow = { Tick = Tick, Judge = Judge,
	Start = function(phase, group)
		rec = { shows = {}, list = {}, calls = {}, frame = 0, phase = phase, group = group or "on", applies = {}, ring = {}, pre = {} }
	end }

local realApply
local function Stop()
	watcher:Hide()
	if ns.NameReshow and ns.NameReshow.TargetStop then ns.NameReshow.TargetStop() end
	ns.plateNameTrail = nil
	ns.plateNameNoCounter = nil
	if realApply and ns.plateNameCounter then ns.plateNameCounter.Apply = realApply end
	realApply = nil
	rec = nil
end

-- How many plates show a name of ours now.
local function Showing()
	local count = 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		if ns.PlateNameText(plate) then count = count + 1 end
	end
	return count
end

-- Name Style off and on again, CYCLES times, each a fresh show.
local function Cycle(r, group)
	for i = 1, CYCLES do
		rec.phase, rec.group = group .. " cycle " .. i, group
		r:Set("plateNameStyle", false)
		if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
		r:Sleep(0.6)
		r:Set("plateNameStyle", true)
		if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
		r:Sleep(1)
		r:Log(("  %s cycle %d: %d name(s) showing again"):format(group, i, Showing()))
	end
end

-- The recording on: a fresh one, the trail of OwnName calls, and every Apply of the
-- scale counter (its plate, whether it wanted the name ignoring its plate's scale,
-- whether it changed anything, and the chain right after; DrawName calls it
-- through the table). Returns the counter.
local function Hook(r, phase, group)
	ns.NameReshow.Start(phase, group)
	ns.plateNameTrail = function(plate, what)
		if rec and what and what:find("own name at", 1, true) then rec.calls[plate] = (rec.calls[plate] or 0) + 1 end
		local trail = ns.NameReshow and ns.NameReshow.Trail
		if trail then trail(plate, what) end
	end
	local counter = ns.plateNameCounter
	if counter and counter.Apply then
		realApply = counter.Apply
		counter.Apply = function(text)
			local wanted = counter.Wanted and Ask(counter, "Wanted", text)
			local changed = realApply(text)
			if rec and text.plate then
				local list = rec.applies[text.plate] or {}
				rec.applies[text.plate] = list
				if #list >= 60 then table.remove(list, 1) end
				list[#list + 1] = { frame = rec.frame, wanted = wanted, changed = changed, after = Chain(text.plate, text) }
			end
			return changed
		end
	else
		r:Log("no ns.plateNameCounter on this client: the phases run without its calls")
	end
	watcher:Show()
	return counter
end

-- The units of the plates up that can be targeted: not you.
local function Targets()
	local units = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local ok, me = pcall(UnitIsUnit, unit, "player")
		if type(unit) == "string" and ok and not (issecretvalue and issecretvalue(me)) and not me then units[#units + 1] = unit end
	end
	return units
end

-- THE TARGET'S NAME, WHOEVER DRAWS IT (run q5911: a hostile target with its bar up
-- showed no text of OURS at all; ours is drawn only while the plate is name-only,
-- PlateParts.lua ApplyPlate's nameOnly, and the game's own UnitFrame.name is the
-- name otherwise). From every PLAYER_TARGET_CHANGED to a unit, 10 frames of BOTH
-- names (the game's and ours), the bar and the plate's scale. A frame counts where
-- that name is visible (effective alpha over 5%).
local TG_FRAMES, TG_VISIBLE = 10, 0.05
local tg = { list = {}, cur = nil, frame = 0 }
local tgWatcher = CreateFrame("Frame")
local function NameRead(fs)
	if not fs then return { shown = false } end
	local drawn, es = Drawn(fs)
	return { shown = Ask(fs, "IsShown"), alpha = Ask(fs, "GetAlpha"), drawn = drawn, es = es, y = Bottom(fs) }
end
local function TgSample()
	local cur = tg.cur
	if not cur or #cur.rows >= TG_FRAMES then return end
	tg.frame = tg.frame + 1
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	local uf = plate and plate.UnitFrame
	local bar = uf and (uf.healthBar or uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar)
	cur.rows[#cur.rows + 1] = {
		n = #cur.rows + 1, frame = tg.frame, plate = plate and true or false,
		game = NameRead(uf and uf.name), ours = NameRead(plate and ns.PlateNameText(plate)),
		bar = bar and Ask(bar, "GetEffectiveAlpha"), barShown = bar and Ask(bar, "IsVisible"),
		plateScale = Ask(plate, "GetScale"), plateEs = Ask(plate, "GetEffectiveScale"), ui = UIParent:GetEffectiveScale(),
	}
end
tgWatcher:SetScript("OnEvent", function()
	if not UnitExists("target") then tg.cur = nil return end
	local name = UnitName("target")
	tg.cur = { rows = {}, who = (type(name) == "string" and not (issecretvalue and issecretvalue(name))) and name or "?",
		hostile = ns.IsEnemyUnit and ns.IsEnemyUnit("target") }
	tg.list[#tg.list + 1] = tg.cur
	TgSample()
end)
tgWatcher:SetScript("OnUpdate", function() if tg.cur then TgSample() end end)
local function Visible(x) return x.shown and type(x.alpha) == "number" and x.alpha > TG_VISIBLE end
local function TgJudge(r, list)
	local bad, complete = 0, 0
	for index, ev in ipairs(list) do
		local rows = ev.rows
		if #rows >= TG_FRAMES then
			complete = complete + 1
			local spikes = {}
			for _, who in ipairs({ "game", "ours" }) do
				local settled, count = 0, 0
				for i = TG_FRAMES - 2, TG_FRAMES do
					local x = rows[i][who]
					if Visible(x) and x.drawn then settled, count = settled + x.drawn, count + 1 end
				end
				settled = count > 0 and settled / count or nil
				local sy
				local last = rows[TG_FRAMES][who]
				if Visible(last) then sy = last.y end
				for i = 1, TG_FRAMES - 3 do
					local x = rows[i][who]
					if Visible(x) and settled and x.drawn and math.abs(x.drawn / settled - 1) > SPIKE then
						spikes[#spikes + 1] = ("%s frame %d size %.1f vs %.1f"):format(who, i, x.drawn, settled)
					elseif Visible(x) and sy and x.y and math.abs(x.y - sy) > POSPX then
						spikes[#spikes + 1] = ("%s frame %d place %.0f vs %.0f"):format(who, i, x.y, sy)
					end
				end
			end
			local function Line(row)
				local g, o = row.game, row.ours
				return ("f%d bar %s%s plate %s/%s | game: shown %s a %s px %s y %s | ours: shown %s a %s px %s y %s"):format(
					row.n, Plain(row.bar), row.barShown and "" or "(hidden)", Plain(row.plateScale), Plain(row.plateEs),
					tostring(g.shown), Plain(g.alpha), Plain(g.drawn), Plain(g.y), tostring(o.shown), Plain(o.alpha), Plain(o.drawn), Plain(o.y))
			end
			r:Log(("[tname] event %d (%s, hostile %s) %s | frame 1: %s | frame %d: %s"):format(index, ev.who, tostring(ev.hostile),
				#spikes > 0 and ("SPIKE: " .. table.concat(spikes, "; ")) or "steady", Line(rows[1]), TG_FRAMES, Line(rows[TG_FRAMES])))
			if #spikes > 0 then
				bad = bad + 1
				for _, row in ipairs(rows) do r:Log("  " .. Line(row)) end
			end
		end
	end
	r:Log(("[tname] %d target events, %d with all %d frames, %d spiked"):format(#list, complete, TG_FRAMES, bad))
	if complete == 0 then return r:Skip("tname: no target event recorded its frames") end
	r:Verdict(bad == 0, ("[tname] the target's name (the game's or ours) never drew %d%% off its size or %d px off its place, %d of %d events")
		:format(SPIKE * 100, POSPX, bad, complete))
end
ns.NameReshow.TargetJudge, ns.NameReshow.TargetList = TgJudge, function() return tg.list end
ns.NameReshow.TargetStop = function() tgWatcher:UnregisterAllEvents(); tg.cur = nil end

-- OUR TEXT FOR 90 FRAMES FROM EVERY TARGET (runs qc29b, q0332: the first target of a
-- run drew its name 1.56x its held px for all 8 recorded frames, alpha rising 0.03 to
-- 0.24, the scale chain right). Does that state last, end, or only happen unseen?
-- A frame counts where alpha is over 5% (seen); off = drawn 20% off the px we hold.
local LG_FRAMES = 90
local lg = { list = {}, cur = nil, frame = 0 }
local lgWatcher = CreateFrame("Frame")
-- (What ApplyPlate and OwnName said for your target's plate, with the frame: the first
-- 60 lines of an event.)
ns.NameReshow.Trail = function(plate, what)
	local cur = lg.cur
	if cur and #cur.trail < 60 and plate == C_NamePlate.GetNamePlateForUnit("target") then
		cur.trail[#cur.trail + 1] = ("f%d %s"):format(lg.frame, tostring(what))
	end
end
local function LgSample()
	local cur = lg.cur
	if not cur or #cur.rows >= LG_FRAMES then return end
	lg.frame = lg.frame + 1
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	local text = plate and ns.PlateNameText(plate)
	local row = { n = #cur.rows + 1, frame = lg.frame, shown = text and true or false }
	if text then
		local drawn, es = Drawn(text)
		row.drawn, row.es, row.px, row.pxPer, row.size, row.ratio = drawn, es, text.px, text.pxPer, text.size, text.scaleRatio
		row.alpha = Ask(text, "GetAlpha")
		row.scale, row.plateScale = Ask(text, "GetScale"), Ask(plate, "GetScale")
		-- (The font as the game holds it against what our numbers ask for: GetFont's
		-- size is the font's height in UI units, text.size x pxBase x rowMul/size
		-- what DrawName was to set. Differing: a stale font, or the wrong size.)
		local okFont, _, fs = pcall(text.GetFont, text)
		row.fs = okFont and fs or nil
		row.want = type(text.size) == "number" and type(text.pxBase) == "number" and text.size * text.pxBase or nil
		row.pxBase, row.rowMul, row.dirty, row.ignore = text.pxBase, text.rowMul, text.dirty, text.counterIgnore
		row.bar = Ask(plate.UnitFrame and (plate.UnitFrame.healthBar or plate.UnitFrame.HealthBarsContainer and plate.UnitFrame.HealthBarsContainer.healthBar), "GetAlpha")
	end
	cur.rows[#cur.rows + 1] = row
end
lgWatcher:SetScript("OnEvent", function()
	if not UnitExists("target") then lg.cur = nil return end
	local name = UnitName("target")
	lg.cur = { rows = {}, trail = {}, who = (type(name) == "string" and not (issecretvalue and issecretvalue(name))) and name or "?" }
	lg.list[#lg.list + 1] = lg.cur
	LgSample()
end)
lgWatcher:SetScript("OnUpdate", function() if lg.cur then LgSample() end end)
local function LgOff(row)
	return row.shown and type(row.alpha) == "number" and row.alpha > TG_VISIBLE and type(row.drawn) == "number"
		and type(row.px) == "number" and row.px > 0 and math.abs(row.drawn / row.px - 1) > SPIKE
end
local function LgJudge(r, list)
	local bad, complete = 0, 0
	for index, ev in ipairs(list) do
		local rows = ev.rows
		if #rows >= LG_FRAMES then
			complete = complete + 1
			local first, last, count, maxAlpha, firstAlpha
			for i, row in ipairs(rows) do
				if LgOff(row) then
					first = first or i
					firstAlpha = firstAlpha or row.alpha
					last, count = i, (count or 0) + 1
					if not maxAlpha or row.alpha > maxAlpha then maxAlpha = row.alpha end
				end
			end
			local at = rows[1]
			local settled = rows[LG_FRAMES]
			r:Log(("[long] event %d (%s) %s | frame 1 alpha %s drawn %s px %s | frame %d alpha %s drawn %s px %s"):format(index, ev.who,
				count and ("OFF PX in %d seen frames, first %d last %d, alpha %.2f at first, up to %.2f"):format(count, first, last, firstAlpha, maxAlpha) or "steady",
				Plain(at.alpha), Plain(at.drawn), Plain(at.px), LG_FRAMES, Plain(settled.alpha), Plain(settled.drawn), Plain(settled.px)))
			if count then
				bad = bad + 1
				for _, line in ipairs(ev.trail or {}) do r:Log("  trail " .. line) end
				for i = 1, LG_FRAMES do
					local row = rows[i]
					if i <= 10 or i % 5 == 0 then r:Log(("  f%d: alpha %s drawn %s px %s pxPer %s size %s ratio %s es %s scale %s plate %s bar %s | font %s (wants %s) pxBase %s rowMul %s dirty %s ignore %s"):format(i, Plain(row.alpha),
						Plain(row.drawn), Plain(row.px), Plain(row.pxPer), Plain(row.size), Plain(row.ratio), Plain(row.es),
						Plain(row.scale), Plain(row.plateScale), Plain(row.bar), Plain(row.fs), Plain(row.want), Plain(row.pxBase), Plain(row.rowMul),
						tostring(row.dirty), tostring(row.ignore))) end
				end
			end
		end
	end
	r:Log(("[long] %d target events, %d with all %d frames, %d drawn off their held px while seen"):format(#list, complete, LG_FRAMES, bad))
	if complete == 0 then return r:Skip("long: no target event recorded its frames") end
	r:Verdict(bad == 0, ("[long] our name never drew %d%% off its held px while seen, %d of %d events"):format(SPIKE * 100, bad, complete))
end
ns.NameReshow.LongJudge = LgJudge
local prevStop = ns.NameReshow.TargetStop
ns.NameReshow.TargetStop = function() prevStop(); lgWatcher:UnregisterAllEvents(); lg.cur = nil end

ns.TestKit.Define({
	name = "namereshow",
	key = "nameReshow",
	title = "A name shown again, frame by frame",
	about = "names hidden and shown again: the first frames' size, scale chain and the scale counter, a one-frame size jump",
	needs = "Out of a fight, a few NPC or player names showing over heads nearby (a flight master or a city is best)",
	cineMode = true, -- (it turns CineMode on itself: names are shown alone then)
	gamepad = false, -- (nothing is clicked or pressed)
	settings = { "plateNameStyle", "nameAlwaysYourTarget" },
	cvars = { "nameplateMaxDistance" },
	files = { "Plates/PlateParts.lua" },
	context = function()
		return ("plates up %d, Name Style %s, Min size %s, Max size %s, Far names step %s"):format(
			#(C_NamePlate.GetNamePlates() or {}), tostring(ns.NameStyleOn and ns.NameStyleOn()),
			tostring(ns.NameLookValue and ns.NameLookValue("all", "MinPx")),
			tostring(ns.NameLookValue and ns.NameLookValue("all", "MaxPx")), tostring(ns.db.plateNameFarStep))
	end,
	putBack = function(extra)
		Stop()
		if extra.maxDist ~= nil and extra.maxDist ~= "<nil>" then pcall(C_CVar.SetCVar, "nameplateMaxDistance", extra.maxDist) end
		if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
		if ns.plateNameCounter and ns.plateNameCounter.Watch then pcall(ns.plateNameCounter.Watch) end
		local was = extra.cine
		if was ~= nil and was ~= "<nil>" then CineOn(was) end
		return "recording stopped, counter back on, names drawn as the settings say"
	end,
	steps = {
		{ key = "cycle", title = "names hidden and shown again (counter on, off), then left alone", handsOff = true,
			run = function(r)
				r:Keep("cine", ns.lastCinematic and true or false)
				CineOn(true)
				r:Sleep(1.5)
				-- (Run q8c5c: one plate up, its name never showing, nothing recorded:
				-- the run waits for names to be on screen first.)
				if Showing() < 2 then
					r:WaitFor("Walk to where two or more names show over heads (a flight master, a city, a camp)."
						.. " It goes on by itself.", { check = function() local n = Showing(); return n >= 2 and n end })
					r:Sleep(1)
				end
				r:Log(("names showing: %d of %d plate(s)"):format(Showing(), #(C_NamePlate.GetNamePlates() or {})))
				local counter = Hook(r, "setup", "on")
				r:Log(("CineMode %s, plates up %d, Name Style %s, counter %s"):format(tostring(ns.lastCinematic),
					#(C_NamePlate.GetNamePlates() or {}), tostring(ns.NameStyleOn()), counter and "there" or "missing"))
				r:Sleep(1)
				Cycle(r, "on")
				-- Phase 2: the counter off (the old way). Its texts are given back
				-- their plain scale by a refresh; ours go on being recorded.
				ns.plateNameNoCounter = true
				if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
				r:Sleep(1)
				Cycle(r, "off")
				ns.plateNameNoCounter = nil
				if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
				r:Sleep(1)
				-- Phase 3: a PLATE coming and going, as at the edge of the nameplate range
				-- (the video's blinking NPC, if its plate is made again each time: a new
				-- plate scales in, which a name hidden and shown again never does).
				-- nameplateMaxDistance down to 1 yard takes every plate away, up again
				-- brings them back; put back at the end. (q9600: 39 re-shows of plates
				-- that stayed, none spiked.)
				local maxDist = C_CVar.GetCVar("nameplateMaxDistance")
				r:Keep("maxDist", maxDist)
				r:Log(("nameplateMaxDistance %s, plates up %d"):format(tostring(maxDist), #(C_NamePlate.GetNamePlates() or {})))
				for i = 1, CYCLES do
					rec.phase, rec.group = "range cycle " .. i, "range"
					C_CVar.SetCVar("nameplateMaxDistance", 1)
					r:Sleep(1)
					local gone = #(C_NamePlate.GetNamePlates() or {})
					C_CVar.SetCVar("nameplateMaxDistance", maxDist)
					r:Sleep(1.5)
					r:Log(("  range cycle %d: %d plate(s) up with the range at 1, %d back, %d name(s) showing"):format(i, gone,
						#(C_NamePlate.GetNamePlates() or {}), Showing()))
				end
				rec.phase, rec.group = "left alone", "alone"
				r:Prompt("Hands off: watching the names for " .. WATCH .. " s", nil, WATCH, nil, true)
				r:Sleep(WATCH)
				watcher:Hide()
				Judge(r, "on")
				Judge(r, "off")
				Judge(r, "range")
				Judge(r, "alone")
				Stop()
			end },
		-- The user's video 2026-12-15 13-27-19 (a Stonetusk Boar targeted): two of four
		-- targets drew the name's FIRST frame 1.5x wide and ~40 px lower (the same
		-- centre), the next frame right. Not caught by the cycles above: those hide and
		-- show the name; this one makes the game target and untarget a unit, so the
		-- plate's own scale eases (nameplateSelectedScale) as the name is first drawn.
		{ key = "target", title = "targeting an NPC: the name's first frames, size and place",
			-- (Run q878c: TargetUnit / ClearTarget from the step's timer were FORBIDDEN, 19 blocked,
			-- nothing targeted. The game takes targeting only from the player: the user does it,
			-- as in the video.)
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight") end
				r:Keep("cine", ns.lastCinematic and true or false)
				CineOn(true)
				r:Sleep(1.5)
				if #Targets() < 2 then
					r:WaitFor("Walk to where two or more NPCs or mobs have plates up near you (Goldshire's road is fine)."
						.. " It goes on by itself.", { handsOff = true, check = function() local n = #Targets(); return n >= 2 and n end })
					r:Sleep(1)
				end
				r:Log(("targets: %d unit(s); Name Style %s; Always show your target's name %s; nameplateSelectedScale %s")
					:format(#Targets(), tostring(ns.NameStyleOn and ns.NameStyleOn()), tostring(ns.db.nameAlwaysYourTarget),
					tostring(C_CVar.GetCVar("nameplateSelectedScale"))))
				Hook(r, "setup", "target")
				tg.list, tg.cur, tg.frame = {}, nil, 0
				tgWatcher:RegisterEvent("PLAYER_TARGET_CHANGED")
				lg.list, lg.cur, lg.frame = {}, nil, 0
				lgWatcher:RegisterEvent("PLAYER_TARGET_CHANGED")
				r:Sleep(1)
				r:Set("nameAlwaysYourTarget", true)
				if ns.RefreshPlateNameStyle then pcall(ns.RefreshPlateNameStyle) end
				r:Sleep(0.5)
				r:Log("Always show your target's name on for the run (undone at the end)")
				for i = 1, TARGETS do
					rec.phase, rec.group = "target " .. i, "target"
					r:WaitFor(("Target (%d of %d): press Tab to target a HOSTILE mob (red or yellow name), or walk up to one and Tab as its plate appears. Then leave it a second."):format(i, TARGETS),
						{ check = function() return UnitExists("target") and true or false end })
					r:Sleep(2.2)
					r:Log(("  target %d: %s, %d name(s) showing"):format(i, tostring(UnitName("target")), Showing()))
					r:WaitFor("Press Escape to clear your target.", { check = function() return not UnitExists("target") end })
					r:Sleep(0.8)
				end
				tgWatcher:UnregisterAllEvents()
				lgWatcher:UnregisterAllEvents()
				Judge(r, "target")
				TgJudge(r, tg.list)
				LgJudge(r, lg.list)
				Stop()
			end },
	},
})
