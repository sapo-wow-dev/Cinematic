-- /cine debug frameshadow: does anything of a unit frame stay drawn once the
-- frame has faded in CineMode? (A player's report, 2026-12-22, bug list B139:
-- "Frame Style Bug": after the player and target frames fade, a dark
-- rectangle, "ghost shadowing", stays on the screen, and the bronze frame
-- looks shadowed on its left side. The art is the bronze plate of FlareUI's
-- Forever Style or one of our own looks; the version and addons are not
-- known. The PRD had the same kind of ghost before: our dark backdrop, a
-- child frame of each bar, drawn after the bars faded (bbdeb76e, 2026-12-10).)
--
-- Out of a fight. The player frame is checked (and the target frame, with
-- a target if you have one), and FlareUI's own frames when they are
-- there (FlareUI_UF_Player, FlareUI_UF_Target). For each frame the test
-- walks every child frame and region, with CineMode off (what is drawn up)
-- and again once the row has faded it out (what is STILL drawn, with its
-- name, size, colour, effective alpha, and which parent ignores its parent's
-- alpha). Steps, a screenshot and a verdict each:
--   1 asis       your frames and settings as they are
--   2 vanguard   Crimson Vanguard on (a style theme with a plate, a bridge
--                and a row shadow of our own)
-- The two shots are taken without a backing behind the frame: a backing would
-- hide the ghost. Your style and rows put back at the end (the kit's
-- undo; at the next login if a /reload cuts it short). Dev copy only.
local _, ns = ...

local WAIT = 30 -- seconds to wait for the fade
-- (groupShow: the party and raid frames stay up "whenever you're grouped" by default, so the raid step has to untick it too; run qd0f1.)
local LISTS = { "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "groupShow", "cityShow", "worldShow" }
local ROWS = { "player", "target" }
local ROOTS = { "PlayerFrame", "FlareUI_UF_Player", "TargetFrame", "FlareUI_UF_Target" }
local MAXWALK, MAXLINES = 900, 24

local function Secret(value) return issecretvalue and issecretvalue(value) or false end
local function Num(value)
	if type(value) ~= "number" or Secret(value) then return nil end
	return value
end
-- A method's first result as a plain value (nil: missing, failed or secret).
local function Call(object, name, ...)
	if type(object) ~= "table" or type(object[name]) ~= "function" then return nil end
	local ok, value = pcall(object[name], object, ...)
	if not ok or Secret(value) then return nil end
	return value
end
local function Text(value)
	if value == nil then return "-" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end

-- A name for a frame or region: its global name, or the key its parent holds it by.
local function Id(object)
	local name = Call(object, "GetName")
	if type(name) == "string" and name ~= "" then return name end
	local parent = Call(object, "GetParent")
	if type(parent) == "table" then
		for key, value in pairs(parent) do
			if value == object and type(key) == "string" then return Id(parent) .. "." .. key end
		end
		return Id(parent) .. ".?"
	end
	return "?"
end

local function Roots()
	local list = {}
	for _, name in ipairs(ROOTS) do
		local frame = _G[name]
		if type(frame) == "table" and frame.GetChildren then list[#list + 1] = { name, frame } end
	end
	return list
end

-- Every frame and region under a root (the root too), up to a cap.
local function Walk(root)
	local frames, regions, stack = {}, {}, { root }
	while #stack > 0 and #frames + #regions < MAXWALK do
		local frame = table.remove(stack)
		frames[#frames + 1] = frame
		if not Call(frame, "IsForbidden") then
			for _, region in ipairs({ frame:GetRegions() }) do regions[#regions + 1] = region end
			for _, child in ipairs({ frame:GetChildren() }) do stack[#stack + 1] = child end
		end
	end
	return frames, regions
end

-- Effective alpha: the game's, or (Forever reads it secret on a frame in a
-- fight's reach, run q3fb2: "eff -" on all 126 regions, so nothing counted
-- as drawn even up) each own alpha multiplied up the parents, stopping at one
-- that ignores its parent's. nil: a secret alpha in the chain.
local function Eff(region)
	local eff = Num(Call(region, "GetEffectiveAlpha"))
	if eff then return eff end
	local total, object = 1, region
	for _ = 1, 20 do
		local alpha = Num(Call(object, "GetAlpha"))
		if not alpha then return nil end
		total = total * alpha
		if Call(object, "IsIgnoringParentAlpha") == true then break end
		object = Call(object, "GetParent")
		if type(object) ~= "table" then break end
	end
	return total
end

-- Drawn: shown, effective alpha above a hair, a real size.
-- (Visible, not just shown: q7484 counted Edit Mode's Selection highlight, a
-- shown region under a hidden frame, as "still drawn" on both target frames.)
-- Returns true, false (not drawn) or nil (visible, but a secret alpha in its
-- chain: FlareUI_UF_Player's reads secret on Forever, so only the shot says).
local function Drawn(region)
	if Call(region, "IsVisible") ~= true then return false end
	local w, h = Num(Call(region, "GetWidth")), Num(Call(region, "GetHeight"))
	if w and h and (w < 1 or h < 1) then return false end
	local eff = Eff(region)
	if not eff then return nil end
	return eff > 0.02
end

-- The parents (up to the root) that ignore their parent's alpha.
local function IgnoreChain(region)
	local names, parent = {}, region
	for _ = 1, 12 do
		if Call(parent, "IsIgnoringParentAlpha") == true then names[#names + 1] = Id(parent) end
		parent = Call(parent, "GetParent")
		if type(parent) ~= "table" then break end
	end
	return #names > 0 and table.concat(names, ", ") or "none"
end

local function Describe(region)
	local kind = Call(region, "GetObjectType") or "?"
	local w, h = Num(Call(region, "GetWidth")), Num(Call(region, "GetHeight"))
	local line = ("%s %s %sx%s eff %s own %s"):format(kind, Id(region), w and ("%.0f"):format(w) or "?",
		h and ("%.0f"):format(h) or "?", Text(Eff(region)), Text(Num(Call(region, "GetAlpha"))))
	if kind == "Texture" then
		local ok, red, green, blue, alpha = pcall(region.GetVertexColor, region)
		if ok and not Secret(red) and type(red) == "number" then
			line = line .. (" colour %.2f/%.2f/%.2f/%.2f"):format(red, green or 0, blue or 0, alpha or 1)
		end
		local file = Call(region, "GetTexture")
		line = line .. " tex " .. tostring(file or Call(region, "GetAtlas") or "-")
	end
	return line .. " ignoring parent alpha at: " .. IgnoreChain(region)
end

-- The set of regions drawn under a root, and how many frames there are.
local function Scan(root)
	local frames, regions = Walk(root)
	local drawn, unknown = {}, 0
	for _, region in ipairs(regions) do
		local is = Drawn(region)
		if is then drawn[region] = true elseif is == nil then unknown = unknown + 1 end
	end
	return drawn, #frames, #regions, unknown
end

local function Count(set)
	local n = 0
	for _ in pairs(set) do n = n + 1 end
	return n
end

-- Roots are faded once each is hidden or at no effective alpha (a target frame
-- with no target is hidden, which counts).
local function EntryOf(name)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == name then return entry end
	end
end
local function AllFaded(roots)
	roots = roots or Roots()
	if #roots == 0 then return false end
	for _, item in ipairs(roots) do
		local frame = item[2]
		if Call(frame, "IsShown") == true then
			local entry = EntryOf(item[1])
			local eff = entry and type(entry.alpha) == "number" and entry.alpha or Eff(frame)
			if not eff or eff >= 0.05 then return false end
		end
	end
	return true
end

local function KeepRows(r, rows)
	local db = ns.db
	rows = rows or ROWS
	for _, list in ipairs(LISTS) do
		for _, row in ipairs(rows) do
			if type(db[list]) == "table" and db[list][row] ~= false then
				local was = db[list][row]
				r:Keep("row|" .. list .. "|" .. row, was == nil and "<nil>" or was)
				db[list][row] = false
			end
		end
	end
	for _, row in ipairs(rows) do
		local was = db.cineShow[row]
		if was ~= false then
			r:Keep("row|cineShow|" .. row, was == nil and "<nil>" or was)
			db.cineShow[row] = false
		end
	end
	if ns.ForgetCombatShown then ns.ForgetCombatShown() end
end

local function Setup(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	if C_AddOns.IsAddOnLoaded("FlareUI") then
		r:AddonReady("FlareUI")
		local flare = _G.FlareUI
		local uf = type(flare) == "table" and type(flare.db) == "table" and type(flare.db.profile) == "table"
			and flare.db.profile.unitframes
		r:Log(("FlareUI unit frames: enabled %s, foreverStyle %s, plateStyle (Forever Style) %s"):format(
			tostring(type(uf) == "table" and uf.enabled), tostring(type(uf) == "table" and uf.foreverStyle),
			tostring(type(uf) == "table" and uf.plateStyle)))
		-- (q7484: FlareUI was on its FlareUI Style, round rings, not the bronze plate of the
		-- report: nothing of the plate was tested. Frame Style is picked in its own window.)
		if not (type(uf) == "table" and uf.plateStyle == true) then
			r:Log("WARNING: FlareUI is NOT on its Forever Style plate (FlareUI window > Unit Frames > Frame Style > Forever, "
				.. "then reload): the bronze plate of the report is not covered by this run")
		end
	end
	r:Log(("version %s, FlareUI loaded %s, theme %s, shape %s, layout %s, gamepad UI %s"):format(
		tostring(C_AddOns.GetAddOnMetadata("CinematicDev", "Version")), tostring(C_AddOns.IsAddOnLoaded("FlareUI")),
		tostring(ns.db.styleTheme), tostring(ns.db.ufShape), tostring(ns.ThemeLayout and ns.ThemeLayout()),
		tostring(ns.db.gamepadUI)))
	for _, item in ipairs(Roots()) do r:Log(("frame %s: shown %s"):format(item[1], tostring(Call(item[2], "IsShown")))) end
	KeepRows(r)
	if not UnitExists("target") then
		r:WaitFor("Click any mob or NPC to target it (not in a fight)", { check = function()
			return UnitExists("target") and "targeted" end })
	end
	r:Log("target: " .. tostring(UnitExists("target")))
	r:Pass(("rows player and target unticked everywhere, %d frame(s) to check"):format(#Roots()))
end

-- Whether a region sits under a root (its parent chain reaches it).
local function Under(region, root)
	local object = region
	for _ = 1, 40 do
		if object == root then return true end
		object = Call(object, "GetParent")
		if type(object) ~= "table" then return false end
	end
	return false
end

local function RectOf(object)
	if type(object) ~= "table" or type(object.GetRect) ~= "function" then return nil end
	local ok, left, bottom, width, height = pcall(object.GetRect, object)
	if ok and Num(left) and Num(bottom) and Num(width) and Num(height) then return left, bottom, width, height end
end

-- Audit (2026-12-23, B139): the walk above only sees children of a frame. A
-- piece parented to the screen, or to a frame that is not under the root, but
-- drawn over the frame's spot, is missed. Every visible, drawn texture on the
-- screen whose middle is inside a root's rectangle (20 px more all round) and
-- that is not under any root: listed, capped.
local function RectScan(r, label, roots)
	-- (One pass over every frame for all the roots: q2623's first version walked
	-- the screen once per root with one cap of 6000 for all, so the first root
	-- used it up and the rest looked at nothing.)
	local rects = {}
	for _, item in ipairs(roots) do
		local left, bottom, width, height = RectOf(item[2])
		if left and width > 1 then rects[#rects + 1] = { item[1], left - 20, bottom - 20, left + width + 20, bottom + height + 20, 0 } end
	end
	local seen, found, total = {}, 0, 0
	local frame = _G.EnumerateFrames()
	while frame do
		total = total + 1
		if not Call(frame, "IsForbidden") and Call(frame, "IsVisible") == true then
			local mine = false
			for _, other in ipairs(roots) do
				if Under(frame, other[2]) then mine = true break end
			end
			if not mine then
				for _, region in ipairs({ frame:GetRegions() }) do
					if not seen[region] and Call(region, "GetObjectType") == "Texture" and Drawn(region) then
						local rl, rb, rw, rh = RectOf(region)
						if rl and rw < 900 and rh < 600 then
							local cx, cy = rl + rw / 2, rb + rh / 2
							for _, box in ipairs(rects) do
								if cx >= box[2] and cx <= box[4] and cy >= box[3] and cy <= box[5] then
									seen[region] = true
									found = found + 1
									box[6] = box[6] + 1
									if box[6] <= MAXLINES then
										r:Log(("    OVER %s's SPOT, not under it: %s"):format(box[1], Describe(region)))
									end
									break
								end
							end
						end
					end
				end
			end
		end
		frame = _G.EnumerateFrames(frame)
	end
	for _, box in ipairs(rects) do
		if box[6] > MAXLINES then r:Log(("    ... and %d more over %s"):format(box[6] - MAXLINES, box[1])) end
	end
	r:Log(("%s: rectangle scan: %d visible texture(s) over %d frame spot(s) that are not under them (all %d frames looked at)")
		:format(label, found, #rects, total))
	return found
end

-- The faded frames, drawn counts and the rectangle scan: after a settings change.
local function Recheck(r, label, roots)
	local bad = 0
	for _, item in ipairs(roots) do
		local drawn = Scan(item[2])
		local n = Count(drawn)
		bad = bad + n
		for region in pairs(drawn) do
			if n <= MAXLINES then r:Log("    STILL DRAWN: " .. Describe(region)) end
		end
	end
	local outside = RectScan(r, label, roots)
	r:Verdict(bad == 0, ("%s: nothing under the frames drawn (%d)"):format(label, bad))
	r:Log(("%s: %d outside texture(s) over their spot (the chat window and the like are expected: read the lines)"):format(label, outside))
	r:Shot(label)
end

-- Every shadow setting a frame reads, each value, with the frames faded and
-- CineMode on: set, repaint, look. Then the values put back by the kit.
local SHADOWS = { { "ufShadow", "on" }, { "ufShadow", "none" }, { "ufShadow", "soft" }, { "ufShadow", "game" },
	{ "ufShadow", "general" }, { "styleShadow", "on" }, { "styleShadow", "none" } }
local function Sweep(r, label, roots)
	-- (The Unit Frames style page on, as a player who set a shadow has it: with it
	-- off, or on with every look the game's, a shadow does nothing at all.)
	for _, start in ipairs({ "ufStyle", "showInUnits" }) do
		local switch = start
		while switch do
			r:Set(switch, true)
			switch = ns.PageSwitchOf(switch)
		end
	end
	for _, pair in ipairs(SHADOWS) do
		if InCombatLockdown() then return r:Skip("a fight started") end
		r:Set(pair[1], pair[2])
		if ns.RefreshUnitStyle then ns.RefreshUnitStyle() end
		if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
		r:Sleep(1.6)
		Recheck(r, ("%s, faded, %s = %s"):format(label, pair[1], pair[2]), roots)
	end
	r:Set("ufShadow", "general")
	r:Set("styleShadow", "game")
end

-- One look: up with CineMode off, then faded with it on; what is drawn, logged.
local function Fade(r, label, sweep, roots, sweeper)
	if InCombatLockdown() then return r:Skip("a fight started") end
	r.cineAllowed = true
	if ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
	r:Sleep(3)
	roots = roots or Roots()
	local up = {}
	for _, item in ipairs(roots) do
		local drawn, frames, regions, unknown = Scan(item[2])
		up[item[1]] = drawn
		r:Log(("%s, up: %s: %d drawn, %d unreadable (secret alpha) of %d regions in %d frames (shown %s, eff %s)"):format(label,
			item[1], Count(drawn), unknown, regions, frames, tostring(Call(item[2], "IsShown")), Text(Eff(item[2]))))
	end
	r:Shot(label .. ": up, CineMode off")
	if not ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
	local start = GetTime()
	r:WaitFor("Hands off: stand still out of a fight while the frames fade", { handsOff = true, seconds = WAIT,
		check = function()
			if AllFaded(roots) then return "faded" end
			return GetTime() - start > WAIT and "not faded after " .. WAIT .. " s"
		end })
	r:Sleep(2) -- (the fade's tail)
	r:Verdict(AllFaded(roots), label .. ": every frame faded (shown, effective alpha under 0.05)")
	for _, item in ipairs(roots) do
		local name, frame = item[1], item[2]
		local drawn, frames, regions, unknown = Scan(frame)
		local lines = 0
		r:Log(("%s, faded: %s: %d drawn, %d unreadable (secret alpha) of %d regions in %d frames (shown %s, eff %s)"):format(label,
			name, Count(drawn), unknown, regions, frames, tostring(Call(frame, "IsShown")), Text(Eff(frame))))
		for region in pairs(drawn) do
			lines = lines + 1
			if lines <= MAXLINES then
				r:Log(("    STILL DRAWN%s: %s"):format(up[name] and up[name][region] and " (drawn up too)" or " (NOT drawn up)", Describe(region)))
			end
		end
		if lines > MAXLINES then r:Log(("    ... and %d more"):format(lines - MAXLINES)) end
		local okArt, art = pcall(function() return ns.UnitThemeArt and ns.UnitThemeArt(frame) or {} end)
			for i, piece in ipairs(okArt and type(art) == "table" and art or {}) do
			r:Log(("    our theme piece %d: %s shown %s eff %s"):format(i, Id(piece), tostring(Call(piece, "IsShown")),
				Text(Eff(piece))))
		end
		-- (A frame hidden itself has nothing drawn: that is the pass, not a miss.)
		r:Verdict(lines == 0, ("%s: %s: nothing of it drawn once faded (%d drawn, %d unreadable: look at the shot)"):format(label, name, lines, unknown))
	end
	RectScan(r, label .. ", faded", roots)
	r:Shot(label .. ": faded, a dark box or shadow left where the frames were = the bug")
	if sweep then (sweeper or Sweep)(r, label, roots) end
	if ns.IsCineModeOn() then Cinematic_ToggleCineMode() end
	r.cineAllowed = nil
end

local function Vanguard(r)
	ns.ApplyStyleTheme("vanguard", true)
	for _, start in ipairs({ "ufStyle", "showInUnits" }) do
		local switch = start
		while switch do
			r:Set(switch, true)
			switch = ns.PageSwitchOf(switch)
		end
	end
	if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
	if ns.RefreshAllStyles then ns.RefreshAllStyles() end
	r:Log(("theme now %s, shape %s, layout %s"):format(tostring(ns.db.styleTheme), tostring(ns.db.ufShape),
		tostring(ns.ThemeLayout and ns.ThemeLayout())))
	r:Sleep(1)
end

-- The personal resource bars (the "black bar with PRD" of bbdeb76e, 2026-12-10:
-- run q5f92 read their backdrop's alpha only as numbers, and its two shots were
-- under a full-screen window, so it was never seen). Their look is the report's
-- (Personal Resource Style page, custom border); the backdrop and outline are
-- our skin, a child frame of each bar (PersonalStyle.lua MakeSkin).
local PRD_ROWS = { "prd", "prdpower" }
local PRD_LOOK = {
	prdStyle = true, prdBorder = "custom", prdTexture = "castbar", prdGradient = "shade",
	prdPowerGradient = "shade", prdHealthWidth = 0.75, prdPowerWidth = 0.75, prdPowerHeight = 0.5,
}

local function PrdRoots()
	local frame = _G.PersonalResourceDisplayFrame
	if type(frame) == "table" and frame.GetChildren then return { { "PersonalResourceDisplayFrame", frame } } end
	return {}
end

-- run q27ed (2026-12-23) SAW the report: with the Darker (shade) gradient on
-- the PRD bars, a dark gradient bar stayed on the screen after they faded,
-- while every count said 0 drawn. Suspect: the fade layer of UnitStyle.lua
-- Layer/Paint is blended MOD, and a MOD blend ignores the texture's alpha, so
-- it keeps darkening what is behind it at alpha 0. Here: its report, then each
-- gradient way faded and repainted ("on" is a BLEND layer: the control).
local function LayerLines(r, label)
	local display = _G.PersonalResourceDisplayFrame
	local holder = display and display.HealthBarsContainer
	local health = holder and holder.healthBar
	for _, item in ipairs({ { "health", health }, { "power", display and display.PowerBar } }) do
		local bar = item[2]
		local fill = type(bar) == "table" and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
		if fill and ns.UnitStyleLayerReport then
			local ok, text = pcall(ns.UnitStyleLayerReport, fill)
			r:Log(("%s: %s bar fade layer: %s"):format(label, item[1], ok and text or ("error " .. tostring(text))))
		end
	end
end
local GRADIENTS = { { "off", "off" }, { "on", "on" }, { "shade", "shade" } }
local function PrdSweep(r, label, roots)
	LayerLines(r, label .. ", faded")
	for _, pair in ipairs(GRADIENTS) do
		if InCombatLockdown() then return r:Skip("a fight started") end
		r:Set("prdGradient", pair[1])
		r:Set("prdPowerGradient", pair[2])
		if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
		r:Sleep(1.6)
		LayerLines(r, ("%s, faded, gradient %s"):format(label, pair[1]))
		Recheck(r, ("%s, faded, gradient = %s"):format(label, pair[1]), roots)
	end
	r:Set("prdGradient", PRD_LOOK.prdGradient)
	r:Set("prdPowerGradient", PRD_LOOK.prdPowerGradient)
	if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
end

-- The unit frames' bars with the same gradients (the report's frames).
local function UnitGradSweep(r, label, roots)
	for _, pair in ipairs(GRADIENTS) do
		if InCombatLockdown() then return r:Skip("a fight started") end
		r:Set("ufGradient", pair[1])
		r:Set("ufPowerGradient", pair[2])
		if ns.RefreshUnitStyle then ns.RefreshUnitStyle() end
		if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
		r:Sleep(1.6)
		Recheck(r, ("%s, faded, ufGradient = %s"):format(label, pair[1]), roots)
	end
	r:Set("ufGradient", "off")
	r:Set("ufPowerGradient", "off")
end

local function UnitGradStep(r)
	if InCombatLockdown() then return r:Skip("in a fight") end
	for _, start in ipairs({ "ufStyle", "showInUnits" }) do
		local switch = start
		while switch do
			r:Set(switch, true)
			switch = ns.PageSwitchOf(switch)
		end
	end
	r:Set("ufGradient", "shade")
	r:Set("ufPowerGradient", "shade")
	if ns.RefreshUnitStyle then ns.RefreshUnitStyle() end
	if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
	r:Sleep(1)
	Fade(r, "unit frames, Darker gradient", true, nil, UnitGradSweep)
end

-- The party and raid frames (RaidStyle.lua), same gradients: they use the same
-- fade layer (ns.UnitStyleSetFade), and were never faded in a shot. Needs a group.
local RAID_ROWS = { "party", "raidplayers" }
-- (The game's holders are never faded, their members are: Frames.lua ScanPartyFrames; run q3a2f
-- waited 30 s for CompactPartyFrame itself and failed while its bars were gone.)
local function RaidRoots()
	local list = {}
	for i = 1, 5 do
		local name = "CompactPartyFrameMember" .. i
		local frame = _G[name]
		if type(frame) == "table" and frame.GetChildren and Call(frame, "IsShown") == true then
			list[#list + 1] = { name, frame }
		end
	end
	if #list == 0 then
		local frame = _G.CompactRaidFrameContainer
		if type(frame) == "table" and frame.GetChildren and Call(frame, "IsShown") == true then
			list[1] = { "CompactRaidFrameContainer", frame }
		end
	end
	return list
end

local function RaidSweep(r, label, roots)
	for _, pair in ipairs(GRADIENTS) do
		if InCombatLockdown() then return r:Skip("a fight started") end
		r:Set("rfGradient", pair[1])
		if ns.RefreshRaidStyle then ns.RefreshRaidStyle() end
		r:Sleep(1.6)
		Recheck(r, ("%s, faded, rfGradient = %s"):format(label, pair[1]), roots)
	end
	r:Set("rfGradient", "shade")
	if ns.RefreshRaidStyle then ns.RefreshRaidStyle() end
end

local function RaidStep(r)
	if InCombatLockdown() then return r:Skip("in a fight") end
	if not IsInGroup() then
		r:WaitFor("Join a party or raid (even with one other player), out of a fight", { check = function()
			return IsInGroup() and "in a group" end })
		r:Sleep(2) -- (the frames come up)
	end
	local switch = "rfStyle"
	while switch do
		r:Set(switch, true)
		switch = ns.PageSwitchOf(switch)
	end
	r:Set("rfGradient", "shade")
	KeepRows(r, RAID_ROWS)
	if ns.RefreshRaidStyle then ns.RefreshRaidStyle() end
	r:Sleep(1)
	local roots = RaidRoots()
	r:Log(("group members %d, %d raid/party root(s) shown"):format(GetNumGroupMembers(), #roots))
	r:Require(#roots > 0, "a shown party or raid frame")
	Fade(r, "raid frames, Darker gradient", true, roots, RaidSweep)
end

local function SkinsOn(bar)
	local n = 0
	if type(bar) ~= "table" or not bar.GetChildren then return n end
	for _, child in ipairs({ bar:GetChildren() }) do
		if type(child) == "table" and child.back and child.border then n = n + 1 end
	end
	return n
end

local function PrdStep(r)
	if InCombatLockdown() then return r:Skip("in a fight") end
	-- (q1e47: nameplateShowSelf was 0 on this character: set to 1 here, put back after.)
	local selfOn = GetCVar("nameplateShowSelf")
	if selfOn == "0" then
		r:Keep("showSelf", selfOn)
		SetCVar("nameplateShowSelf", "1")
		r:Log("nameplateShowSelf was 0: set to 1 (put back after)")
		r:Sleep(1.5)
	end
	r:Require(GetCVar("nameplateShowSelf") ~= "0", "the game's Personal Resource Display is on")
	r:Set("personalResources", true)
	for key, value in pairs(PRD_LOOK) do r:Set(key, value) end
	KeepRows(r, PRD_ROWS)
	if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
	r:Sleep(1)
	local roots = PrdRoots()
	r:Require(#roots > 0, "PersonalResourceDisplayFrame exists")
	local display = roots[1][2]
	local holder = display.HealthBarsContainer
	local skins = SkinsOn(holder and holder.healthBar) + SkinsOn(display.PowerBar)
	r:Verdict(skins > 0, ("our skin on the bars: %d (the backdrop of the report)"):format(skins))
	Fade(r, "PRD custom border", true, roots, PrdSweep)
end

ns.TestKit.Define({
	name = "frameshadow",
	key = "frameShadow",
	title = "Frames faded: anything left drawn",
	about = "the player and target frames (ours, the game's and FlareUI's) walked for what stays drawn after they fade",
	needs = "Out of a fight, near a mob or NPC to click; FlareUI off; a party or raid for the raid step",
	settings = { "styleTheme", "ufStyle", "showInUnits", "ufShadow", "styleShadow", "personalResources", "prdStyle",
		"prdBorder", "prdTexture", "prdGradient", "prdPowerGradient", "prdHealthWidth", "prdPowerWidth", "prdPowerHeight",
		"ufGradient", "ufPowerGradient", "rfStyle", "rfGradient" },
	cineMode = true,
	gamepad = false,
	context = function()
		return ("FlareUI loaded %s, theme %s, shape %s"):format(tostring(C_AddOns.IsAddOnLoaded("FlareUI")),
			tostring(ns.db.styleTheme), tostring(ns.db.ufShape))
	end,
	putBack = function(extra)
		local said = {}
		if extra.showSelf then
			SetCVar("nameplateShowSelf", extra.showSelf)
			said[#said + 1] = "nameplateShowSelf"
		end
		for key, value in pairs(extra) do
			local list, row = key:match("^row|(%w+)|(%w+)$")
			if list and type(ns.db[list]) == "table" then
				ns.db[list][row] = value ~= "<nil>" and value or nil
				said[#said + 1] = list .. "." .. row
			end
		end
		if extra.snapshot and ns.RestoreStyleSnapshot then
			ns.RestoreStyleSnapshot(extra.snapshot)
			said[#said + 1] = "your style"
		end
		if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			pcall(Cinematic_ToggleCineMode)
			said[#said + 1] = "CineMode off again"
		end
		if ns.ForgetCombatShown then ns.ForgetCombatShown() end
		if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
		return #said > 0 and (table.concat(said, ", ") .. " put back") or "nothing of its own"
	end,
	steps = {
		{ key = "setup", title = "rows unticked, a target", run = Setup },
		{ key = "asis", title = "your frames as they are", handsOff = true, run = function(r) Fade(r, "as it is", true) end },
		{ key = "prd", title = "personal resource bars, custom border", handsOff = true, run = PrdStep },
		{ key = "gradient", title = "unit frames, Darker gradient", handsOff = true, run = UnitGradStep },
		{ key = "raid", title = "party or raid frames, Darker gradient", run = RaidStep },
		{ key = "vanguard", title = "Crimson Vanguard on", handsOff = true, run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			Vanguard(r)
			Fade(r, "Crimson Vanguard", true)
		end },
	},
})
