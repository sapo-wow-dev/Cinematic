-- /cine debug platematch: the nameplate previews built on the game's own
-- plate (Plates/PlateCopy.lua), the confirm run (ledger:
-- Tools/tests/plate-preview-match.md; runs 1-3 probed the game's plate and
-- proved the recipe). One thing to do: target any mob. Steps:
--   1 templates  (proven in run 1) the client's plate templates
--   2 preview    Nameplate Style's preview made as its Look panels make it:
--                the game's plate in it, nothing up at rest (run 3's marker
--                sheet), its sizes the real plate's, each sample unit (shot),
--                each state alone through the State dropdown's ticks (shot:
--                target, focus, casting, can't interrupt, marker, elite, aggro,
--                debuffs), the State dropdown open (shot), the picks laid out
--                at 480, 380 and 300 wide
--   3 page       Combat Text Style opened (its preview is on the page), page
--                switch on and off: the preview shown, r:Overlaps on its two
--                dropdowns and Scene, a shot each
--   4 compare    target any mob: every readable size against the real plate,
--                then one texture put on both through the same code
--                (ns.StylePlateBar): the same fill; the real plate put back
--   5 layoutlive target any mob: every part moved on the real plates (shot),
--                kept through the game's own re-layout (debuff padding CVar),
--                no layout errors, switch off: all back (shot)
--   6 layoutfight (optional, Skip step) attack a mob: kept in a fight, no errors
-- (Nameplates > Style's own page: /cine debug platestyle, Dev/PlateStylePageTest.lua.)
--   colors       (hands off, 30 s near mobs and players) every color a plate's
--                bar can take: named threat colors, class + faction colors,
--                the plate options that pick, each selection type's color
--                (plain + extended) and each bar color seen, with its unit
-- Into CinematicDB.plateMatchTestLog. Dev copy only.
local _, ns = ...

local TEMPLATES = { "NamePlateUnitFrameTemplate", "BaseNamePlateUnitFrameTemplate", "NamePlatePreviewTemplate",
	"NameplateAuraItemTemplate", "NamePlateAuraListTemplate", "NamePlateFullBorderTemplate",
	"NamePlateSecondaryBarBorderTemplate", "NamePlateCastingBarTemplate" }
local CVARS = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriends", "nameplateShowFriendlyNPCs",
	"nameplateStyle", "nameplateSize", "nameplateGlobalScale", "nameplateSelectedScale", "nameplateLargerScale",
	"NamePlateHorizontalScale", "NamePlateVerticalScale", "nameplateResourceOnTarget", "nameplateShowDebuffsOnFriendly",
	"nameplateAuraScale", "nameplateMotion", "nameplateShowSelf", "nameplateShowOnlyNames", "nameplateUseClassColorForFriendlyPlayerUnitNames",
	"nameplateDebuffPadding" } -- (the layout steps lay plates out again by it)
local WALK_LINES, COPY_LINES = 140, 260
local copies = {} -- (our template copies, hidden at the end)

-- A wait in a step the test does, its box back to hands off after: it went on saying "Leave the fight
-- first." for the rest of step 9 after the fight, run qd774 ("im not in combat but it says i am").
local function AskThenHandsOff(r, text, opts)
	local results = { r:WaitFor(text, opts) }
	r:Prompt("Nothing to do: the test does this one. Hands off.", nil, nil, nil, true)
	return unpack(results)
end

-- Why Style's calls are missing: left out by its Load box, or ticked back on
-- but not loaded till the next /reload (the Gating test leaves it so).
local function NoStyle()
	if ns.ModuleWanted and ns.ModuleWanted("style") and ns.ModuleLoaded and not ns.ModuleLoaded("style") then
		return "Style isn't loaded till your next /reload (an earlier test left it out)"
	end
	return "Style isn't loaded"
end

-- Reads -------------------------------------------------------------------------

local function S(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then
		if value == math.floor(value) then return tostring(value) end
		return ("%.2f"):format(value)
	end
	if type(value) == "table" then return "table" end
	return tostring(value)
end

-- obj:method(...) in a pcall: "err" when it errors, the values joined by ",".
local function R(obj, method, ...)
	local fn = obj and obj[method]
	if type(fn) ~= "function" then return nil end
	local out = { pcall(fn, obj, ...) }
	if not out[1] then return "err" end
	if #out < 2 then return "nil" end
	local parts = {}
	for i = 2, #out do parts[#parts + 1] = S(out[i]) end
	return table.concat(parts, ",")
end

local function Secret(value) return issecretvalue and issecretvalue(value) or false end

local function KeyIn(parent, child)
	local ok, name = pcall(function()
		for k, v in pairs(parent) do
			if v == child and type(k) == "string" then return k end
		end
	end)
	return ok and name or nil
end

local function TypeOf(obj) local ok, t = pcall(obj.GetObjectType, obj); return ok and S(t) or "?" end

-- One piece's look on one line.
local function Look(obj, paths)
	local t = TypeOf(obj)
	local bits = { t }
	bits[#bits + 1] = "shown=" .. (R(obj, "IsShown") or "-") .. "/" .. (R(obj, "IsVisible") or "-")
	bits[#bits + 1] = "a=" .. (R(obj, "GetAlpha") or "-")
	bits[#bits + 1] = "size=" .. (R(obj, "GetSize") or "-")
	if obj.GetEffectiveScale and t ~= "Texture" and t ~= "FontString" and t ~= "MaskTexture" then
		bits[#bits + 1] = "scale=" .. (R(obj, "GetScale") or "-") .. "/eff " .. (R(obj, "GetEffectiveScale") or "-")
	end
	-- (Its points, with the frame each is on named by its path where we walked it.)
	local okN, n = pcall(obj.GetNumPoints, obj)
	if okN and not Secret(n) and type(n) == "number" then
		local pts = {}
		for i = 1, math.min(n, 4) do
			local ok, p, rel, rp, x, y = pcall(obj.GetPoint, obj, i)
			if not ok then pts[#pts + 1] = "err"; break end
			local relName = Secret(rel) and "secret" or (rel and (paths[rel] or (pcall(rel.GetDebugName, rel) and rel:GetDebugName()) or "?") or "nil")
			pts[#pts + 1] = ("%s>%s.%s %s,%s"):format(S(p), relName, S(rp), S(x), S(y))
		end
		bits[#bits + 1] = "pts=[" .. table.concat(pts, "; ") .. "]"
	elseif not okN then
		bits[#bits + 1] = "pts=err"
	end
	if t == "Texture" or t == "MaskTexture" then
		bits[#bits + 1] = "atlas=" .. (R(obj, "GetAtlas") or "-")
		bits[#bits + 1] = "tex=" .. (R(obj, "GetTexture") or "-")
		bits[#bits + 1] = "tc=" .. (R(obj, "GetTexCoord") or "-")
		if t == "Texture" then
			bits[#bits + 1] = "col=" .. (R(obj, "GetVertexColor") or "-")
			bits[#bits + 1] = "blend=" .. (R(obj, "GetBlendMode") or "-")
			bits[#bits + 1] = "desat=" .. (R(obj, "IsDesaturated") or "-")
			bits[#bits + 1] = "layer=" .. (R(obj, "GetDrawLayer") or "-")
		end
	elseif t == "FontString" then
		bits[#bits + 1] = "font=" .. (R(obj, "GetFont") or "-")
		bits[#bits + 1] = "text=" .. (R(obj, "GetText") or "-")
		bits[#bits + 1] = "col=" .. (R(obj, "GetTextColor") or "-")
		bits[#bits + 1] = "shadow=" .. (R(obj, "GetShadowOffset") or "-") .. "/" .. (R(obj, "GetShadowColor") or "-")
		bits[#bits + 1] = "justify=" .. (R(obj, "GetJustifyH") or "-")
		bits[#bits + 1] = "layer=" .. (R(obj, "GetDrawLayer") or "-")
	elseif t == "StatusBar" then
		local okF, fill = pcall(obj.GetStatusBarTexture, obj)
		if okF and fill and not Secret(fill) then
			bits[#bits + 1] = "FILL atlas=" .. (R(fill, "GetAtlas") or "-") .. " tex=" .. (R(fill, "GetTexture") or "-")
				.. " tc=" .. (R(fill, "GetTexCoord") or "-") .. " desat=" .. (R(fill, "IsDesaturated") or "-")
				.. " layer=" .. (R(fill, "GetDrawLayer") or "-")
		else
			bits[#bits + 1] = "FILL " .. (okF and S(fill) or "err")
		end
		bits[#bits + 1] = "barcol=" .. (R(obj, "GetStatusBarColor") or "-")
		bits[#bits + 1] = "minmax=" .. (R(obj, "GetMinMaxValues") or "-") .. " v=" .. (R(obj, "GetValue") or "-")
		bits[#bits + 1] = "orient=" .. (R(obj, "GetOrientation") or "-") .. " rev=" .. (R(obj, "GetReverseFill") or "-")
	end
	if t ~= "Texture" and t ~= "FontString" and t ~= "MaskTexture" then
		bits[#bits + 1] = "strata=" .. (R(obj, "GetFrameStrata") or "-") .. "/" .. (R(obj, "GetFrameLevel") or "-")
	end
	return table.concat(bits, " ")
end

local function Kids(obj)
	local out = {}
	for _, getter in ipairs({ "GetChildren", "GetRegions" }) do
		if type(obj[getter]) == "function" then
			local ok, list = pcall(function() return { obj[getter](obj) } end)
			if ok then for _, kid in ipairs(list) do out[#out + 1] = kid end end
		end
	end
	return out
end

local function IsShownPlain(obj)
	if type(obj) ~= "table" or not obj.IsShown then return "none" end
	local ok, shown = pcall(obj.IsShown, obj)
	if not ok then return "err" end
	if Secret(shown) then return "secret" end
	return shown and true or false
end

-- The whole tree of obj: a line per shown piece (all = hidden ones too, in
-- full), the hidden ones by name on one line. seen[path] = true for each
-- shown piece. Returns the line count.
local function Walk(r, obj, root, opts)
	opts = opts or {}
	local cap, lines, hidden, paths = opts.cap or WALK_LINES, 0, {}, {}
	paths[obj] = root
	local visited = {} -- (a piece can be both a child and a key of its parent: once)
	local function Visit(node, path, depth)
		if lines >= cap or visited[node] then return end
		visited[node] = true
		local shown = IsShownPlain(node)
		if shown == false and not opts.all then
			hidden[#hidden + 1] = path
		else
			lines = lines + 1
			r:Log(("    %s %s"):format(path, Look(node, paths)))
			if opts.seen and shown ~= false then opts.seen[path] = (opts.seen[path] or 0) + 1 end
		end
		if depth >= (opts.depth or 5) then return end
		local kids = Kids(node)
		for i, kid in ipairs(kids) do
			local name = KeyIn(node, kid) or ((pcall(kid.GetName, kid) and kid:GetName()) or ("#" .. i))
			paths[kid] = path .. "." .. tostring(name)
		end
		for _, kid in ipairs(kids) do Visit(kid, paths[kid], depth + 1) end
	end
	Visit(obj, root, 0)
	if #hidden > 0 then r:Log(("    hidden (%d): %s"):format(#hidden, table.concat(hidden, ", "))) end
	if lines >= cap then r:Log(("    (cut at %d lines)"):format(cap)) end
	return lines
end

-- Path to a piece of a plate ("HealthBarsContainer.healthBar.bgTexture").
local function Piece(root, path)
	local node = root
	for part in path:gmatch("[^%.]+") do
		if type(node) ~= "table" then return nil end
		node = node[part]
	end
	return node
end

-- The pieces we compare with a live plate (sizes and fonts read plain there
-- out of a fight; places don't: rule forever.plate.getpoint-restricted).
local COMPARE = { "HealthBarsContainer", "HealthBarsContainer.healthBar", "HealthBarsContainer.healthBar.bgTexture",
	"HealthBarsContainer.healthBar.deselectedOverlay", "HealthBarsContainer.healthBar.selectedBorder", "CastBarsContainer",
	"name", "RaidTargetFrame", "ClassificationFrame", "SoftTargetFrame" }

local function SizeOf(obj)
	if not obj then return nil end
	local ok, w, h = pcall(obj.GetSize, obj)
	if not ok or Secret(w) or Secret(h) or type(w) ~= "number" then return nil end
	return w, h
end

-- The shipped preview (Plates/PlateCopy.lua through ns.MakePlateRowLookPreview)
-- ------------------------------------------------------------------------------

local preview -- (made once for the run, top middle of the screen)

-- The unit pills and the state pills of a preview (its page pieces).
-- The picks under a preview: its Unit and State dropdowns and the Scene pick
-- (the controls to check for room), from its page pieces.
local function PicksOf(holder)
	local list = {}
	for i, piece in ipairs(holder.pagePieces or {}) do
		if i > 1 then list[#list + 1] = piece end -- (1: the "not saved" tag)
	end
	return list
end

-- Only this state on (nil: none), through what the State dropdown's ticks call.
local function OnlyState(holder, key)
	local plate = holder.gamePlate
	for _, state in ipairs(ns.GAME_PLATE_STATES) do
		if plate.states[state] then holder.ToggleState(state) end
	end
	if plate.states.casting then holder.ToggleState("casting") end
	if key then holder.ToggleState(key) end
end

local function MakePreview()
	if preview then return preview end
	local holder = ns.MakePlateRowLookPreview(UIParent, 480, "others")
	holder:SetFrameStrata("HIGH")
	-- (Left of the middle, clear of the test's box at the top (run 6's shots
	-- showed the box over it) and of your target's plate in the middle.)
	holder:SetPoint("CENTER", UIParent, "CENTER", -560, 120)
	holder:Show()
	preview = holder
	copies[#copies + 1] = holder
	return holder
end

-- The pills inside the preview and clear of each other, at a width.
local function PillLayout(r, width)
	local holder = ns.MakePlateRowLookPreview(UIParent, width, "others")
	holder:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20)
	holder:Show()
	local boxes, outside, overlaps = {}, 0, 0
	for _, piece in ipairs(holder.pagePieces or {}) do
		if piece.GetLeft and piece:IsShown() and piece.GetObjectType and piece:GetObjectType() ~= "FontString" then
			local l, b, w, h = piece:GetRect()
			local hl, hb, hw, hh = holder:GetRect()
			if l and b and w and h and hl and hb and hw and hh then
				boxes[#boxes + 1] = { l, b, l + w, b + h }
				if l < hl - 0.5 or l + w > hl + hw + 0.5 or b < hb - 0.5 or b + h > hb + hh + 0.5 then outside = outside + 1 end
			end
		end
	end
	for i = 1, #boxes do
		for j = i + 1, #boxes do
			local a, c = boxes[i], boxes[j]
			if a[1] < c[3] - 0.5 and c[1] < a[3] - 0.5 and a[2] < c[4] - 0.5 and c[2] < a[4] - 0.5 then overlaps = overlaps + 1 end
		end
	end
	r:Log(("  LAYOUT width %d: %d picks, %d outside the preview, %d overlapping, height %.1f, lift %s"):format(width, #boxes,
		outside, overlaps, holder:GetHeight(), tostring(holder.plateLift)))
	holder:Hide()
	if #boxes == 0 then return nil end -- (no places read: not a pass)
	return outside == 0 and overlaps == 0
end

-- Each state's piece that shows it on the game's plate.
local STATE_PIECE = {
	target = "HealthBarsContainer.healthBar.selectedBorder", focus = "HealthBarsContainer.healthBar.selectedBorder",
	casting = "CastBarsContainer.castBar.Icon", locked = "CastBarsContainer.castBar.BorderShield",
	channel = "CastBarsContainer.castBar", interrupted = "CastBarsContainer.castBar",
	important = "CastBarsContainer.castBar.ImportantCastIndicator", atyou = "CastBarsContainer.castBar.CastTargetIndicator",
	marker = "RaidTargetFrame", elite = "ClassificationFrame", rare = "ClassificationFrame",
	rareelite = "ClassificationFrame", boss = "PlayerLevelDiffFrame.highLevelTexture",
	aggro = "aggroHighlightBase", gaining = "aggroHighlightBase", tapped = "HealthBarsContainer.healthBar",
	debuffs = "AurasFrame.DebuffListFrame", buffs = "AurasFrame.BuffListFrame", -- (buffs: 2026-11-25)
	crowd = "AurasFrame.CrowdControlListFrame", -- (right of the level box: a real plate's root, 2026-11-23)
	quest = "SoftTargetFrame.Icon",
}
-- Whether a state shows as the game would draw it with your settings (some
-- parts only show when your settings ask for them: then, shown or not, it's
-- right when it matches). Gives right, what was expected, what was seen.
local function Bit(cvar, enum, which)
	local registry, constants = _G.CVarCallbackRegistry, _G.NamePlateConstants
	local values = Enum and Enum[enum]
	if not (registry and constants and values and constants[cvar]) then return nil end
	return registry:GetCVarBitfieldIndex(constants[cvar], values[which]) and true or false
end
local function StateShows(copy, state)
	local piece = Piece(copy, STATE_PIECE[state])
	local shown = piece and IsShownPlain(piece) == true or false
	local castBar = copy.CastBarsContainer.castBar
	local want, seen = true, shown
	if state == "channel" then
		seen = shown and castBar.channeling == true
	elseif state == "interrupted" then
		local okT, text = pcall(castBar.Text.GetText, castBar.Text)
		seen = okT and text == _G.INTERRUPTED
	elseif state == "important" then
		want = Bit("CAST_BAR_DISPLAY_CVAR", "NamePlateCastBarDisplay", "HighlightImportantCasts")
	elseif state == "atyou" then
		want = Bit("CAST_BAR_DISPLAY_CVAR", "NamePlateCastBarDisplay", "HighlightWhenCastTarget")
	elseif state == "elite" or state == "rare" or state == "rareelite" then
		want = Bit("INFO_DISPLAY_CVAR", "NamePlateInfoDisplay", "RarityIcon")
	elseif state == "buffs" then
		-- (The game's buff row on an enemy NPC only with Buffs in your enemy aura setting.)
		want = Bit("ENEMY_NPC_AURA_DISPLAY_CVAR", "NamePlateEnemyNpcAuraDisplay", "Buffs")
	elseif state == "aggro" or state == "gaining" then
		-- (The glow with Progressive on; else the bar in the threat color with Health Bar Color on.)
		want = copy.displayAggroHighlight and true or false
		if not want and copy.displayThreatHealthBarColor then
			local r, g = copy.HealthBarsContainer.healthBar:GetStatusBarColor()
			want, seen = true, (state == "aggro" and r > 0.99 and g < 0.01) or (state == "gaining" and r > 0.99 and g > 0.3)
		end
	elseif state == "tapped" then
		local r, g, b = copy.HealthBarsContainer.healthBar:GetStatusBarColor()
		-- (Colors come back as single floats: 0.9 reads 0.8999..., run 11.)
		local function Near(x, want) return type(x) == "number" and math.abs(x - want) < 0.01 end
		seen = Near(r, 0.9) and Near(g, 0.9) and Near(b, 0.9)
	elseif state == "quest" then
		local registry, constants = _G.CVarCallbackRegistry, _G.NamePlateConstants
		want = registry and constants and (registry:GetCVarNumberOrDefault(constants.SOFT_TARGET_NAMEPLATE_SIZE_CVAR) or 0) > 0
			and registry:GetCVarValueBool(constants.SOFT_TARGET_ICON_FRIEND_CVAR) and true or false
	end
	if want == nil then want = true end
	return (want and seen) or (not want and not seen), want, seen
end

-- The debuff row's top inside the preview's (run 12: the page's upper row's
-- icons ran past its top, the user). nil when places can't be read.
local function DebuffsInside(copy, frame)
	if ns.noRealLayout then return nil end -- (offline: every frame at one spot, nothing to judge)
	local list = copy.AurasFrame.DebuffListFrame
	local okL, top = pcall(list.GetTop, list)
	local okF, frameTop = pcall(frame.GetTop, frame)
	if not (okL and okF and type(top) == "number" and type(frameTop) == "number") then return nil end
	local scale = list:GetEffectiveScale() / frame:GetEffectiveScale()
	return top * scale <= frameTop + 0.5, top * scale, frameTop
end

-- An interrupted cast shows "Interrupted" a moment, then the game fades it
-- (run 11's shot came after the fade): wait for the plate's next cast, so the
-- shot (taken 1.5 s on) lands just after its cut at 1.2 s.
local function AwaitNextCast(r, plate)
	if not plate then return end
	local started = plate.castStarted
	r:WaitFor(nil, { check = function() return plate.castStarted ~= started and plate.castStarted and "cast" end })
end

-- A frame with a game plate preview under root (the Combat Text page's).
local function FindPreview(root, depth)
	if type(root) ~= "table" or depth > 12 then return nil end
	if rawget(root, "gamePlate") then return root end
	local ok, kids = pcall(function() return { root:GetChildren() } end)
	if not ok then return nil end
	for _, kid in ipairs(kids) do
		local found = FindPreview(kid, depth + 1)
		if found then return found end
	end
end

-- The test ----------------------------------------------------------------------

ns.TestKit.Define({
	name = "platematch",
	key = "plateMatchTest",
	title = "Nameplate preview match",
	about = "the nameplate previews built on the game's own plate: every sample and state, the page, a real plate",
	needs = "A mob with a nameplate to target, out of a fight",
	gamepad = false, -- (it opens and closes the Settings panel: its close path differs with the gamepad UI)
	cvars = CVARS,
	settings = { "combatTextStyle", "handlePlateStyle" },
	context = function()
		local ok, w, h = pcall(C_NamePlate.GetNamePlateSize)
		local setup = _G.NamePlateSetupOptions
		return ("plate size %s x %s; setup options %s (health %s, cast %s, inset %s, classic %s); Style loaded %s"):format(
			ok and S(w) or "err", ok and S(h) or "err", setup and "there" or "missing", setup and S(setup.healthBarHeight) or "-",
			setup and S(setup.castBarHeight) or "-", setup and S(setup.insetWidth) or "-",
			setup and S(setup.useClassicHealthBar) or "-", tostring(ns.ModuleLoaded and ns.ModuleLoaded("style")))
	end,
	putBack = function()
		for _, copy in ipairs(copies) do pcall(copy.Hide, copy) end
		return "our previews hidden"
	end,
	steps = {
		{ key = "templates", title = "the client's nameplate templates",
			proven = "platematch run 1 (2026-11-23): 21 nameplate templates listed, all 8 asked known", run = function(r)
			local xml = _G.C_XMLUtil
			local found = 0
			for _, name in ipairs(TEMPLATES) do
				local ok, info = pcall(xml.GetTemplateInfo, name)
				if ok and type(info) == "table" then found = found + 1 end
			end
			r:Verdict(found > 0, found .. " of " .. #TEMPLATES .. " plate templates known to this client")
		end },
		{ key = "preview", title = "Nameplate Style's preview on the game's plate: every sample and state",
			proven = "platematch runs 13-14 (2026-11-23): all 4 samples and 19 states as your settings draw them, debuffs inside, picks clear at 480/380/300",
			run = function(r)
			if not (ns.MakePlateRowLookPreview and ns.MakeGamePlate) then return r:Skip(NoStyle()) end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() and "out" end })
			end
			local holder = MakePreview()
			holder:Refresh()
			local plate = holder.gamePlate
			if not (plate and plate.gameCopy) then
				-- (Why, from the main log: run 4 and 5 said it there and the test didn't look.)
				local why = "none logged"
				for _, line in ipairs(CinematicDB.log or {}) do
					if tostring(line):find("game plate copy not used", 1, true) then why = tostring(line) end
				end
				return r:Fail("the preview built the game's plate; why not: " .. why)
			end
			r:Pass("the preview built the game's plate")
			r:Log("  " .. ns.GamePlateReport(plate))
			local copy = plate.UnitFrame
			-- (At rest: no marker sheet, soft-target icon or behind-camera icon: run 3's marker sheet.)
			for _, path in ipairs({ "RaidTargetFrame", "SoftTargetFrame.Icon", "behindCameraIcon" }) do
				r:Verdict(IsShownPlain(Piece(copy, path)) == false, path .. " hidden at rest")
			end
			-- (The sizes run 3 read off a real plate.)
			for _, want in ipairs({ { "HealthBarsContainer", 207.5, 15.83 }, { "HealthBarsContainer.healthBar.bgTexture", 215, 25 },
				{ "CastBarsContainer", 207.5, 20 } }) do
				local w, h = SizeOf(Piece(copy, want[1]))
				r:Verdict(w and math.abs(w - want[2]) <= 0.5 and math.abs(h - want[3]) <= 0.5,
					("%s %s x %s (a real plate's: %s x %s)"):format(want[1], S(w), S(h), want[2], want[3]))
			end
			Walk(r, copy, "P", { cap = COPY_LINES })
			-- Each sample unit.
			r:Verdict(holder.unitDropdown ~= nil and holder.stateDropdown ~= nil and holder.stateDropdown:IsShown(),
				"the Unit and State dropdowns under the plate (no rows of pills)")
			OnlyState(holder, nil)
			for i = 1, 4 do
				holder.PickSample(i) -- (what the Unit dropdown's choices call)
				local okC, cr, cg, cb = pcall(copy.HealthBarsContainer.healthBar.GetStatusBarColor, copy.HealthBarsContainer.healthBar)
				r:Log(("  SAMPLE %d %s: name %s, bar %s,%s,%s, level %s"):format(i, tostring(plate.kind), S(copy.name:GetText()),
					okC and S(cr) or "err", okC and S(cg) or "-", okC and S(cb) or "-",
					S(copy.PlayerLevelDiffFrame.playerLevelDiffText:GetText())))
				r:Verdict(copy.PlayerLevelDiffFrame:IsShown(), ("sample %s: the level box shown (Forever's, on NPCs too)"):format(
					tostring(plate.kind)))
				r:Shot("preview sample " .. tostring(plate.kind), { behind = holder })
			end
			holder.PickSample(1)
			-- Each state alone.
			local paths = {}
			for _, state in ipairs(ns.GAME_PLATE_STATES) do
				OnlyState(holder, state)
				local piece = Piece(copy, STATE_PIECE[state])
				if state == "interrupted" then r:Sleep(1.5) end -- (cut off 1.2 s into its cast)
				r:Log(("  STATE %s: G.%s %s"):format(state, STATE_PIECE[state], piece and Look(piece, paths) or "none"))
				local right, want, seen = StateShows(copy, state)
				r:Verdict(right, ("state %s: %s (your settings: %s, seen: %s)"):format(state, STATE_PIECE[state],
					want and "shown" or "not shown", tostring(seen)))
				if state == "debuffs" then
					r:Verdict(not copy.AurasFrame.BuffListFrame:IsShown(), "debuffs only: the buff list left out")
					local inside, top, frameTop = DebuffsInside(copy, holder)
					if inside == nil then r:Skip("debuff row's place not read") else
						r:Verdict(inside, ("the debuff row inside the preview (top %.0f, preview %.0f)"):format(top, frameTop))
					end
				end
				-- (Their times counting down, as a real plate's: an icon in the list with a cooldown going.)
				if state == "debuffs" or state == "crowd" then
					local timed = 0
					local ok, kids = pcall(function() return { piece:GetChildren() } end)
					for _, item in ipairs(ok and kids or {}) do
						local cd = item.Cooldown
						local okC, _, duration = pcall(function() return cd:GetCooldownTimes() end)
						if okC and type(duration) == "number" and duration > 0 and item:IsShown() then timed = timed + 1 end
					end
					r:Verdict(timed > 0, ("%s: %d icon(s) with their time counting down"):format(state, timed))
				end
				if state == "interrupted" then AwaitNextCast(r, plate) end
				r:Shot("preview state " .. state, { behind = holder })
			end
			OnlyState(holder, "casting")
			-- The State dropdown open, as you'd see it (its ticks, the menu over the page).
			local drop = holder.stateDropdown
			if drop and drop.OpenMenu then
				OnlyState(holder, "target")
				holder.ToggleState("debuffs")
				pcall(drop.OpenMenu, drop)
				r:Sleep(0.3)
				r:Verdict(drop.IsMenuOpen and drop:IsMenuOpen() or false, "the State dropdown opens")
				r:Shot("the State dropdown open (Target and Debuffs ticked)", { behind = holder })
				if drop.CloseMenu then pcall(drop.CloseMenu, drop) end
				OnlyState(holder, "casting")
			end
			-- The picks' layout at the widths the panels give it.
			for _, width in ipairs({ 480, 380, 300 }) do
				local fits = PillLayout(r, width)
				if fits == nil then
					r:Skip(("no pick places read at %d wide"):format(width))
				else
					r:Verdict(fits, ("picks inside the preview and clear of each other at %d wide"):format(width))
				end
			end
		end },
		{ key = "page", title = "Combat Text Style's page with the new preview",
			proven = "platematch runs 10-14 (2026-11-23): the preview on with nothing covered, the off card with the switch off",
			run = function(r)
			-- (Run 7 passed its checks, but its shots were taken with our preview over the window and the
			-- off state not redrawn: not proven till the shots are clean.)
			if not ns.OpenOptions then return r:Skip("no settings") end
			-- (The test's own preview away first: it sat over the settings window, run 7.)
			if preview then preview:Hide() end
			for _, on in ipairs({ true, false }) do
				-- (Closed, set, opened again: set while it's open, the page didn't redraw, run 7's
				-- "off" shot showed it on.)
				if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
				r:Sleep(0.5)
				r:Set("combatTextStyle", on)
				pcall(ns.OpenOptions, "Combat Text Style")
				r:Sleep(1)
				local panel = _G.SettingsPanel
				local found = panel and FindPreview(panel, 0)
				-- (Off: the game's off card over the page, its settings behind it; run 8 passed "the preview on
				-- the page" with the switch off, the preview hidden under the card.)
				local card = ns.PageOffCardWanted and ns.PageOffCardWanted("Combat Text Style")
				if on then
					r:Verdict(found ~= nil and found:IsVisible() and not card, "page switch on: the preview on the page, no off card")
				else
					r:Verdict(card == true, "page switch off: the off card shows in its place")
				end
				if found and on then
					-- (An off card depends on the Style switches above the page: logged, the shot shows it.)
					r:Log(("  off card wanted: %s"):format(tostring(ns.PageOffCardWanted and ns.PageOffCardWanted("Combat Text Style"))))
					local canvas = found:GetParent()
					local covered, failed = 0, nil
					local list = {}
					for _, pick in ipairs(PicksOf(found)) do
						if pick:IsShown() then list[#list + 1] = { pick, pick == found.unitDropdown and "Unit dropdown"
							or pick == found.stateDropdown and "State dropdown" or "Scene" } end
					end
					for _, each in ipairs(list) do
						-- (No "also" list: it takes label frames, not words; run 6 passed words and the kit erred.)
						local okO, hits = pcall(r.Overlaps, r, each[1], canvas)
						if not okO then failed = tostring(hits) break end
						if #hits > 0 then r:Log(("  %s covers: %s"):format(each[2], table.concat(hits, ", "))) end
						covered = covered + #hits
					end
					if ns.noRealLayout then
						r:Skip("no real layout to measure (offline)")
					elseif failed then
						r:Skip("couldn't measure the page: " .. failed)
					else
						r:Verdict(covered == 0, ("page switch %s: the picks cover nothing on the page (%d)"):format(tostring(on), covered))
					end
				end
				-- (The switch as the page shows it, so the shot can't claim a state the page didn't draw.)
				local switch = ns.StyleOn and ns.StyleOn("combatTextStyle") or nil
				r:Log(("  page switch drawn for %s; the setting %s, StyleOn %s"):format(on and "on" or "off",
					tostring(ns.db.combatTextStyle), tostring(switch)))
				r:Shot(("Combat Text Style, page switch %s"):format(on and "on" or "off"), { behind = panel })
			end
			pcall(HideUIPanel, _G.SettingsPanel)
		end },
		{ key = "compare", title = "the preview's plate next to a real one, dressed by the same code",
			proven = "platematch run 6 (2026-11-23): 9 of 9 readable sizes the same, one texture the same fill on both, the real plate put back",
			run = function(r)
			local holder = MakePreview()
			local plate = holder.gamePlate
			if not (plate and plate.gameCopy) then return r:Fail("no game plate to compare") end
			OnlyState(holder, "target")
			local live = r:WaitFor("Target any mob with a nameplate (no need to fight it).", { check = function()
				if InCombatLockdown() then return nil end
				local p = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
				return p and p.UnitFrame and p
			end })
			local copy = plate.UnitFrame
			-- (Sizes: a piece unreadable on the real plate isn't counted, the name's.)
			local same, total = 0, 0
			for _, path in ipairs(COMPARE) do
				local ow, oh = SizeOf(Piece(copy, path))
				local lw, lh = SizeOf(Piece(live.UnitFrame, path))
				local match = ow and lw and math.abs(ow - lw) <= 0.5 and math.abs(oh - lh) <= 0.5
				if lw then total = total + 1 end
				if match then same = same + 1 end
				r:Log(("  SIZE %s: ours %s x %s, the game's %s x %s %s"):format(path, S(ow), S(oh), S(lw), S(lh),
					match and "same" or (lw and "DIFFERENT" or "(not readable on the real plate)")))
			end
			r:Verdict(same == total, ("%d of %d pieces the same size as the real plate's"):format(same, total))
			-- (The same look through the same code on both: their fills the same.)
			local texture
			for _, choice in ipairs(ns.StyleTextureChoices and ns.StyleTextureChoices(nil, "LookTexture") or {}) do
				if choice.value ~= "game" and choice.value ~= "general" and choice.value ~= "default" then texture = choice.value break end
			end
			if not (texture and ns.StylePlateBar) then return r:Skip("no texture to try") end
			local look = { texture = texture }
			ns.StylePlateBar(plate, look)
			ns.StylePlateBar(live, look)
			local function Fill(bar)
				local fill = bar:GetStatusBarTexture()
				return fill and (S(fill:GetAtlas()) .. "/" .. S(fill:GetTexture())) or "none"
			end
			local ours, theirs = Fill(copy.HealthBarsContainer.healthBar), Fill(live.UnitFrame.HealthBarsContainer.healthBar)
			r:Log(("  FILL %s: ours %s, the real plate's %s"):format(texture, ours, theirs))
			r:Verdict(ours == theirs, "the same look gives the same fill on the preview and a real plate")
			r:Shot("the preview (top) and your target's plate, both in " .. texture, { behind = holder })
			ns.StylePlateBar(live, nil)
			ns.StylePlateBar(plate, nil)
			local back = Fill(live.UnitFrame.HealthBarsContainer.healthBar)
			r:Log("  the real plate's fill put back: " .. back)
			r:Verdict(back:find("UI-HUD-CoolDownManager-Bar", 1, true) ~= nil, "the real plate's own fill back")
			holder:Hide()
		end },
		{ key = "layoutlive", title = "a layout on your target's real plate: moved, kept, put back, no errors",
			proven = "platematch q6829 (2026-12-01): 14 moved, the Class icon's spot 4 up, kept through the game's re-layout, 0 errors, all back",
			run = function(r)
			if not ns.PlateLayoutApply then return r:Skip(NoStyle()) end
			r:WaitFor("Target any mob with a nameplate (no need to fight it).", { check = function()
				if InCombatLockdown() then return nil end
				local p = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
				return p and p.UnitFrame and p
			end })
			local logBefore = #(CinematicDB.log or {})
			local function Errors()
				local found = {}
				for i = logBefore + 1, #(CinematicDB.log or {}) do
					local line = tostring(CinematicDB.log[i])
					if line:find("plate layout:", 1, true) then found[#found + 1] = line end
				end
				return found
			end
			r:Set("styleGeneral", true)
			-- (The level box shown for this step: hidden, crowd control goes beside the bar in its place with the
			-- layout off too (ns.PlateLayoutLevelHidden, by design), and run q4853's "switch off: nothing moved"
			-- counted those three. Your Level box setting set aside, put back after.)
			r:Set("styleOver_platePartLevel", "show")
			-- (The Nameplates page on too: its looks, the layout one, go off with it since 813c496b, 2026-12-11.)
			r:Set("handlePlates", true)
			r:Set("handlePlateStyle", true)
			r:Set("plateLayout", true)
			r:Set("plateLayoutData", {})
			ns.PlateLayoutChanged()
			r:Sleep(0.5)
			r:Shot("your target's plate, the game's places", nil) -- (no panel: behind a plate it covered the plate, run qb095)
			-- Every part moved a little, the level box hung left of the marker, the marker bigger.
			local parts = {}
			for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do parts[part.key] = { y = 4 } end
			parts.level = { to = "marker", side = "left", gap = 4 }
			parts.marker = { scale = 1.5 }
			parts.name = { y = 10 }
			r:Set("plateLayoutData", { all = { center = "balanced", parts = parts } })
			ns.PlateLayoutChanged()
			r:Sleep(0.5)
			local report = ns.PlateLayoutReport()
			r:Log("  " .. report)
			local moved = tonumber(report:match("(%d+) moved")) or 0
			-- (Offline the stand-in's parts have no anchors to move: counted in game only.)
			if ns.noRealLayout then r:Skip("no real anchors offline: " .. moved .. " moved")
			else r:Verdict(moved >= 8, moved .. " parts moved on the plates (every part asked, on each plate up)") end
			r:Shot("your target's plate: name 10 up, the rest 4 up, level box left of a bigger marker, balanced",
				nil) -- (no panel: behind a plate it covered the plate, run qb095)
			-- The class icon's spot on a real plate (4 up with the rest), and any player's class icon
			-- up nearby placed there (none near: only the spot checked).
			local livePlate = C_NamePlate.GetNamePlateForUnit("target")
			local spot = livePlate and ns.PlateLayoutIconSpot and ns.PlateLayoutIconSpot(livePlate)
			r:Verdict(spot ~= nil and spot[1] == "RIGHT" and spot[4] == -3 and spot[5] == 4,
				"class icon spot on your target's plate: 4 up, left of the bar: " .. (spot and (tostring(spot[1]) .. " "
				.. S(spot[4]) .. "," .. S(spot[5])) or "none"))
			local icons, placedRight = 0, 0
			for _, each in ipairs(C_NamePlate.GetNamePlates() or {}) do
				local cls = ns.PlateIconFrames and ns.PlateIconFrames(each)
				if cls and cls:IsShown() then
					icons = icons + 1
					if cls.sp4 == -3 and cls.sp5 == 4 then placedRight = placedRight + 1 end
				end
			end
			r:Log(("  players' class icons up: %d, %d at the layout's spot"):format(icons, placedRight))
			if icons > 0 then r:Verdict(placedRight == icons, placedRight .. " of " .. icons .. " class icons at the layout's spot")
			else r:Skip("no player's class icon up nearby: the real icon's place not seen") end
			-- Kept: the game lays every plate out again when its debuff padding
			-- changes (its CVar callback runs the game's own UpdateAnchors, not
			-- through our hook: the stray re-anchor path, put right next frame).
			local padding = tonumber(GetCVar("nameplateDebuffPadding"))
			if padding then
				SetCVar("nameplateDebuffPadding", padding + 1)
				r:Sleep(0.5)
				SetCVar("nameplateDebuffPadding", padding)
				r:Sleep(0.5)
				report = ns.PlateLayoutReport()
				r:Log("  after the game laid the plates out again: " .. report)
				if not ns.noRealLayout then
					r:Verdict((tonumber(report:match("(%d+) moved")) or 0) >= 8, "still moved after the game's own re-layout")
				end
				r:Shot("after the game's re-layout: the same places as the shot before", nil) -- (no panel: behind a plate it covered the plate, run qb095)
			else
				r:Skip("no nameplateDebuffPadding CVar on this client: re-layout not tried")
			end
			local errs = Errors()
			r:Verdict(#errs == 0, #errs .. " plate layout errors" .. (errs[1] and (": " .. errs[1]) or ""))
			-- Switch off: every part back.
			r:Set("plateLayout", false)
			ns.PlateLayoutChanged()
			r:Sleep(0.5)
			report = ns.PlateLayoutReport()
			r:Log("  switch off: " .. report)
			r:Verdict(report:find(" 0 moved", 1, true) ~= nil, "switch off: nothing moved")
			local now = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
			if now then r:Shot("switch off: the game's places again", nil) end
			r:Set("plateLayout", true)
		end },
		{ key = "layoutfight", title = "a layout kept in a fight (optional: Skip step if you'd rather not fight)",
			proven = "platematch qb095, q2b06, q57bf (2026-11-25): kept in fights, 0 errors",
			run = function(r)
			if not ns.PlateLayoutApply then return r:Skip(NoStyle()) end
			if ns.noRealLayout then return r:Skip("no fight offline") end
			local logBefore = #(CinematicDB.log or {})
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			r:Set("plateLayout", true)
			-- (And the aura icons' looks, 2026-12-02: Debuff numbers off and crowd control in the middle, re-placed by
			-- us after each refresh of the game's in a fight. Run q213b: the icons' SetScale ours, the game's list
			-- layout on showing logged "Can't measure restricted regions", tainted by us, and this step's own
			-- check (log lines naming PlateLayout) missed it; since, every error and blocked line the kit counts.)
			local function Errors()
				local n = 0
				for _, kind in ipairs({ "error", "error (BugGrabber)", "blocked", "forbidden", "blocked (no event)", "blocked (chat line only)" }) do
					n = n + ((ns.DevErrorCount and ns.DevErrorCount(kind)) or 0)
				end
				return n
			end
			local errorsBefore = Errors()
			r:Set("plateLayoutData", { all = { parts = { level = { x = 15 }, name = { y = 8 }, crowd = { center = true } } } })
			r:Set("plateAuraNumbers", false)
			ns.PlateLayoutChanged()
			if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
			r:WaitFor("Attack a mob, with a DoT or a stun on it if you have one (Skip step to leave this out).", { check = function()
				return InCombatLockdown() and UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target") and "fight"
			end })
			-- (10 s of the fight: the auras refreshing, lists showing and hiding as they come and go.)
			r:Sleep(10)
			local live = C_NamePlate.GetNamePlateForUnit("target")
			local report = ns.PlateLayoutReport()
			r:Log("  in the fight: " .. report)
			-- (Crowd control on your target: each icon at the game's scale, its picture drawn bigger round it.)
			local auras = live and live.UnitFrame and live.UnitFrame.AurasFrame
			local crowdList = auras and auras.CrowdControlListFrame
			local okK, kids = pcall(function() return crowdList and { crowdList:GetChildren() } or {} end)
			local seen = 0
			for _, kid in ipairs(okK and kids or {}) do
				local okS, shown = pcall(kid.IsShown, kid)
				if okS and shown and kid.Icon then
					seen = seen + 1
					local okG, scale = pcall(kid.GetScale, kid)
					local okP, _, _, _, x = pcall(kid.Icon.GetPoint, kid.Icon, 1)
					-- (How the game holds the icon after us: restricted or secret anchors, any secret aspect.)
					local function Ask(method)
						if not kid[method] then return "none" end
						local okA, v = pcall(kid[method], kid)
						return okA and tostring(v) or "error"
					end
					r:Log(("    crowd control icon %d: scale %s (the game's %s), its picture's left %s; anchoring restricted %s, secret %s, any secret aspect %s"):format(seen,
						tostring(okG and scale), tostring(auras.auraItemScale), tostring(okP and x),
						Ask("IsAnchoringRestricted"), Ask("IsAnchoringSecret"), Ask("HasAnySecretAspect")))
					r:Verdict(okG and math.abs((scale or 0) - (tonumber(auras.auraItemScale) or 1)) < 0.001,
						"crowd control icon " .. seen .. ": the game's scale, not ours")
				end
			end
			r:Log("  crowd control icons on your target: " .. seen .. " (none: the frame check left out)")
			local errorsIn = Errors() - errorsBefore
			r:Verdict(errorsIn == 0, errorsIn .. " errors or blocked lines in the fight (any addon; the list above names each)")
			local errs = {}
			for i = logBefore + 1, #(CinematicDB.log or {}) do
				local line = tostring(CinematicDB.log[i])
				if line:find("plate layout:", 1, true) then errs[#errs + 1] = line end
			end
			r:Verdict(#errs == 0, #errs .. " plate layout errors in the fight" .. (errs[1] and (": " .. errs[1]) or ""))
			r:Verdict((tonumber(report:match("(%d+) moved")) or 0) >= 1, "parts still moved in the fight")
			if live then r:Shot("in a fight: level box 15 right, name 8 up, debuff numbers off, crowd control in the middle", nil) end
		end },
		-- Name in bar leaves a plate Cinematic shows as its name alone (the bar faded out, our own text hung on the
		-- game's name): the user 2026-12-02, two shots of a friendly NPC's name gone low with Name in bar on, "this
		-- should only apply to our nameplates". Its own small step (the user: "why do you need to run the full 3+
		-- minute test everytime"): Name in bar written, no page, no clicks; every such real plate around you
		-- measured, then a hostile one's name checked in its bar; your layout put back.
		{ key = "nameonly", title = "Name in bar and Health bar y: plates shown as their name alone keep the name where the game puts it", handsOff = true,
			run = function(r)
			if not (ns.PlateLayoutShowsOnlyName and ns.PlateLayoutChanged) then return r:Skip(NoStyle()) end
			if ns.isRetail then return r:Skip("Layout is Forever only") end
			local db = ns.GetDB()
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			r:Set("plateLayout", true)
			local saved = db.plateLayoutData
			local function Copy(t)
				if type(t) ~= "table" then return t end
				local out = {}
				for k, v in pairs(t) do out[k] = Copy(v) end
				return out
			end
			local layout = type(saved) == "table" and Copy(saved) or {}
			layout.all = type(layout.all) == "table" and layout.all or {}
			layout.all.parts = type(layout.all.parts) == "table" and layout.all.parts or {}
			layout.all.parts.name = type(layout.all.parts.name) == "table" and layout.all.parts.name or {}
			layout.all.parts.name.inbar = true
			-- (The health bar moved down too, which took name-only plates' names down with it: the user 2026-12-02,
			-- Master Mathias Shaw's name low, Health bar's y -12.5. Left at the game's place on those plates.)
			layout.all.parts.health = type(layout.all.parts.health) == "table" and layout.all.parts.health or {}
			layout.all.parts.health.y = -12.5
			-- (Through the kit's undo: your own layout back even if the step stops part way.)
			r:Set("plateLayoutData", layout)
			ns.PlateLayoutChanged()
			-- (CineMode on: its plates are the ones shown as the name alone, the kit runs with it off. The user at
			-- run q4287: "this step turns off cinemode which shows the name only". Off again at the step's end.)
			r.cineAllowed = true
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("  CineMode turned ON by the test")
			end
			r:Sleep(2)
			-- (One near you, waited for: run qad80's Stormwind plates all had their bars.)
			local function AnyAlone()
				for _, real in ipairs(C_NamePlate.GetNamePlates() or {}) do
					if real.UnitFrame and ns.PlateLayoutShowsOnlyName(real, real.UnitFrame) then return "alone" end
				end
			end
			if not AnyAlone() then
				AskThenHandsOff(r, "Go near a friendly NPC whose plate shows only its name (no bar).",
					{ check = AnyAlone, buttons = { "Leave it out" } })
			end
			-- (Anchors, not places: a real plate's places can't be read on Forever, run qad80 measured none of the
			-- four plates in its shot. Name in bar's anchors are the name's LEFT and RIGHT on the bar's, PlateLayout.lua.)
			-- (Nor its anchors, run q09fb: "anchor 1 unreadable" on both plates. So what Layout holds the name by:
			-- ns.PlateLayoutHeldAnchors is nil while the name is where the game puts it, else the game's anchors it
			-- moved it from. In the bar = held; left alone = not held.)
			local function InBar(name)
				local held = ns.PlateLayoutHeldAnchors and ns.PlateLayoutHeldAnchors(name)
				return held ~= nil, held and ("held by Layout, moved from %d game anchor(s)"):format(#held) or "the game's own"
			end
			local only, barred, all = 0, 0, 0
			for _, real in ipairs(C_NamePlate.GetNamePlates() or {}) do
				all = all + 1
				local uf = real.UnitFrame
				local hb = uf and uf.HealthBarsContainer
				hb = hb and (hb.healthBar or hb)
				local okT, text = pcall(function() return tostring(uf.name:GetText()) end)
				text = okT and text or "?"
				if not (uf and uf.name and hb) then
					r:Log("  plate " .. text .. ": no name or bar to read")
				elseif ns.PlateLayoutShowsOnlyName(real, uf) then
					only = only + 1
					local on, said = InBar(uf.name)
					r:Log(("  name alone: %s, its name's anchors %s"):format(text, tostring(said)))
					r:Verdict(on == false, text .. ": shown as its name alone, its name not hung in the bar")
					local moved, saidBar = InBar(uf.HealthBarsContainer)
					r:Log(("  name alone: %s, its health bar's anchors %s"):format(text, tostring(saidBar)))
					r:Verdict(moved == false, text .. ": shown as its name alone, its health bar (and the name on it) not moved down")
				elseif barred == 0 then
					barred = 1
					local on, said = InBar(uf.name)
					r:Log(("  with its bar: %s, its name's anchors %s"):format(text, tostring(said)))
					r:Verdict(on == true, text .. ": with its bar, its name hung in the bar")
					local moved, saidBar = InBar(uf.HealthBarsContainer)
					r:Log(("  with its bar: %s, its health bar's anchors %s"):format(text, tostring(saidBar)))
					r:Verdict(moved == true, text .. ": with its bar, its health bar moved down by Layout")
				end
			end
			r:Log(("  plates: %d; shown as their name alone: %d; with their bar checked: %d"):format(all, only, barred))
			if only == 0 then r:Verdict(false, "no plate shown as its name alone around you: nothing measured") end
			r:Shot("Name in bar: name-only plates and a plate with its bar", nil)
			if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
			db.plateLayoutData = saved
			ns.PlateLayoutChanged()
		end },
		-- Every color a plate's bar can take (CompactUnitFrame_UpdateHealthColor
		-- in the game's own UI code picks one by rules; the values are made by
		-- the game, not in its Lua). Named colors, class and faction colors,
		-- the plate options that choose, then 30 s of every unit on a plate:
		-- each selection type's color, plain and extended, and each bar color
		-- seen with the unit it was on. Asked 2026-12-08.
		{ key = "colors", title = "every nameplate color: named, class, each unit's selection color (30 s, stand near mobs and players)",
			handsOff = true, seconds = 32, run = function(r)
			local function C(v)
				if issecretvalue and issecretvalue(v) then return "secret" end
				return type(v) == "number" and ("%.3f"):format(v) or tostring(v)
			end
			local function RGB(cr, cg, cb, ca) return ("%s %s %s %s"):format(C(cr), C(cg), C(cb), C(ca)) end
			for _, name in ipairs({ "GAINING_THREAT_COLOR", "HIGH_THREAT_COLOR", "NO_THREAT_COLOR",
				"PLAYER_NAMEPLATE_ALTERNATE_HEALTH_COLOR" }) do
				local color = _G[name]
				r:Log(("  named %s: %s"):format(name, type(color) == "table" and color.GetRGBA
					and RGB(color:GetRGBA()) or ("missing (" .. type(color) .. ")")))
			end
			local threatColor = _G.GetThreatStatusColor
			if threatColor then
				for status = 0, 3 do r:Log(("  GetThreatStatusColor(%d): %s"):format(status, RGB(threatColor(status)))) end
			end
			local okRule, ruleOn = pcall(function()
				return _G.C_GameRules.IsGameRuleActive(Enum.GameRule.PlayerNameplateAlternateHealthColor)
			end)
			r:Log("  game rule PlayerNameplateAlternateHealthColor: " .. (okRule and C(ruleOn) or "err " .. tostring(ruleOn)))
			local classes = {}
			for class in pairs(RAID_CLASS_COLORS or {}) do classes[#classes + 1] = class end
			table.sort(classes)
			for _, class in ipairs(classes) do
				local color = RAID_CLASS_COLORS[class]
				r:Log(("  class %s: %s %s %s"):format(class, C(color.r), C(color.g), C(color.b)))
			end
			for reaction = 1, 8 do
				local color = _G.FACTION_BAR_COLORS and _G.FACTION_BAR_COLORS[reaction]
				if color then r:Log(("  FACTION_BAR_COLORS[%d]: %s %s %s"):format(reaction, C(color.r), C(color.g), C(color.b))) end
			end
			local FLAGS = { "useClassColors", "colorHealthBySelection", "colorHealthWithExtendedColors",
				"considerSelectionInCombatAsHostile", "brightenFriendlyPlayerHealth", "greyOutWhenTapDenied",
				"allowClassColorsForNPCs", "healthBarColorOverride" }
			for _, which in ipairs({ "NamePlateEnemyFrameOptions", "NamePlateFriendlyFrameOptions" }) do
				local options, parts = _G[which], {}
				for _, flag in ipairs(FLAGS) do parts[#parts + 1] = flag .. "=" .. C(options and options[flag]) end
				r:Log(("  %s: %s"):format(which, options and table.concat(parts, " ") or "missing"))
			end
			r:Log(("  CVars: nameplateShowClassColor %s, nameplateShowFriendlyClassColor %s"):format(
				tostring(GetCVar("nameplateShowClassColor")), tostring(GetCVar("nameplateShowFriendlyClassColor"))))

			local selections, bars, units = {}, {}, 0
			local function Who(unit)
				local okR, reaction = pcall(UnitReaction, "player", unit)
				-- (PvP, party, guild: run qd2c6 saw two friendly players on type 3 and 5)
				local okG, guild = pcall(function()
					local theirs = GetGuildInfo(unit)
					if issecretvalue and issecretvalue(theirs) then return "secret" end
					return theirs and (theirs == GetGuildInfo("player") and "same as yours" or "other") or "none"
				end)
				return ("%s, reaction %s, player %s, tap denied %s, dead %s, attackable %s, pvp %s, party %s, guild %s"):format(
					C(UnitName(unit)), okR and C(reaction) or "err", C(UnitIsPlayer(unit)), C(UnitIsTapDenied(unit)),
					C(UnitIsDead(unit)), C(UnitCanAttack("player", unit)), C(UnitIsPVP(unit)), C(UnitInParty(unit)),
					okG and guild or "err")
			end
			local function Sample(unit, plate)
				if not UnitExists(unit) then return end
				units = units + 1
				for _, extended in ipairs({ false, true }) do
					local okT, kind = true, "no UnitSelectionType"
					if _G.UnitSelectionType then okT, kind = pcall(_G.UnitSelectionType, unit, extended) end
					local key = (okT and C(kind) or "err") .. (extended and " extended" or " plain")
					if not selections[key] then
						local okC, cr, cg, cb, ca = pcall(UnitSelectionColor, unit, extended)
						selections[key] = true
						r:Log(("  selection type %s: %s (%s: %s)"):format(key, okC and RGB(cr, cg, cb, ca) or "err " .. tostring(cr),
							unit, Who(unit)))
					end
				end
				local bar = plate and plate.UnitFrame and plate.UnitFrame.healthBar
				if bar then
					local barColor = RGB(bar:GetStatusBarColor())
					if not bars[barColor] then
						bars[barColor] = true
						r:Log(("  plate bar color %s (%s: %s)"):format(barColor, unit, Who(unit)))
					end
				end
			end
			-- (Out of town: run q928b, asked for outside a town, ran in Stormwind and
			-- saw only friendly units. The 30 s start once you're out of a rest area.)
			if IsResting() then
				r:WaitFor("Leave town: go where neutral mobs, guards and players are (the 30 s start outside)",
					{ check = function() return not IsResting() and "out" end })
			end
			r:Log("  sampled at: " .. tostring(GetZoneText()) .. ", resting " .. tostring(IsResting()))
			Sample("player")
			-- (Forever's plates keep their unit in unitToken, Blizzard_NamePlateBase;
			-- namePlateUnitToken alone read no plate, run q931c.)
			local most, noUnit = 0, 0
			for _ = 1, 30 do
				Sample("target")
				local okP, plates = pcall(C_NamePlate.GetNamePlates)
				plates = okP and plates or {}
				if #plates > most then most = #plates end
				for _, plate in ipairs(plates) do
					local unit = plate.namePlateUnitToken or plate.unitToken or (plate.UnitFrame and plate.UnitFrame.unit)
					if unit then Sample(unit, plate) else noUnit = noUnit + 1 end
				end
				r:Sleep(1)
			end
			r:Log(("  plates: at most %d at once, %d plate reads with no unit"):format(most, noUnit))
			local nSel, nBars = 0, 0
			for _ in pairs(selections) do nSel = nSel + 1 end
			for _ in pairs(bars) do nBars = nBars + 1 end
			r:Log(("  %d unit reads, %d selection types (plain + extended), %d bar colors"):format(units, nSel, nBars))
			r:Verdict(nSel > 2 and nBars > 0, ("selection colors read: %d types, %d plate bar colors"):format(nSel, nBars))
		end },
	},
})
