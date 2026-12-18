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
--   4 stylepage  Nameplate Style's own page opened, switch on and off: four
--                game plates in its preview, each state on them (a shot each),
--                a theme pointed at (not saved, shot), the Theme list and
--                Customize right under the preview covering nothing,
--                Customize opening the Look panel; off: the off card
--   5 compare    target any mob: every readable size against the real plate,
--                then one texture put on both through the same code
--                (ns.StylePlateBar): the same fill; the real plate put back
--   6 layoutpage Nameplate Style's Layout tab (PlateLayoutPage.lua): built,
--                no keyboard held, the game plate with its parts clickable, a
--                nudge (level box 12 right, read off the copy), Balanced
--                (what's shown centered on the unit), overlaps, switch off:
--                the off card; a shot each
--   7 layoutlive target any mob: every part moved on the real plates (shot),
--                kept through the game's own re-layout (debuff padding CVar),
--                no layout errors, switch off: all back (shot)
--   8 layoutfight (optional, Skip step) attack a mob: kept in a fight, no errors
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

-- The Style previews on their pages for the run: your Pop out choice (account-wide,
-- stylePreviewOut) set aside (the kit puts it back at the end) and a popped one put
-- back. (Run q53fe, 2026-11-25: popped out, every page check read "past the edge".)
local function PreviewsOnPage(r)
	if ns.db and ns.db.stylePreviewOut then r:Set("stylePreviewOut", nil) end
	local popped = ns.StylePreviewDebug and ns.StylePreviewDebug()
	local click = popped and popped.popButton and popped.popButton:GetScript("OnClick")
	if click then
		click(popped.popButton)
		r:Log("  a popped-out preview put back on its page for the run")
	end
	if ns.db then ns.db.stylePreviewOut = nil end
end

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
-- The crowd control icon's right edge inside the preview's (run 14: the page's
-- right column's ran past its right edge, the user). nil when unread.
local function CrowdInside(copy, frame)
	if ns.noRealLayout then return nil end
	local list = copy.AurasFrame.CrowdControlListFrame
	local okL, right = pcall(list.GetRight, list)
	local okF, frameRight = pcall(frame.GetRight, frame)
	if not (okL and okF and type(right) == "number" and type(frameRight) == "number") then return nil end
	local scale = list:GetEffectiveScale() / frame:GetEffectiveScale()
	return right * scale <= frameRight + 0.5, right * scale, frameRight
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

-- A frame under root with a field set (rawget: not a method).
local function FindWith(root, field, depth)
	depth = depth or 0
	if type(root) ~= "table" or depth > 14 then return nil end
	if rawget(root, field) ~= nil then return root end
	local ok, kids = pcall(function() return { root:GetChildren() } end)
	if not ok then return nil end
	for _, kid in ipairs(kids) do
		local found = FindWith(kid, field, depth + 1)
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
		{ key = "stylepage", title = "Nameplate Style's own page: one big game plate, the Theme list and Customize", run = function(r)
			if not ns.OpenOptions then return r:Skip("no settings") end
			PreviewsOnPage(r)
			if preview then preview:Hide() end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() and "out" end })
			end
			-- (Switch off: proven runs 11-14; full runs it again.)
			for _, on in ipairs(r:Proven("Nameplate Style's off card (runs 11-14)") and { true } or { true, false }) do
				-- (Closed, set, opened again: the page draws its switch's state, run 7's lesson.)
				if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
				r:Sleep(0.5)
				r:Set("handlePlateStyle", on)
				pcall(ns.OpenOptions, "Nameplate Style")
				r:Sleep(1)
				local panel = _G.SettingsPanel
				-- (q25c2, 2026-12-18: the window came up on the Nameplates page's Show tab, not
				-- its Style tab, and the preview wasn't found. Say what's up, and ask for the
				-- Style tab by name, as a click on it does (ns.ShowHubPage), once, if it isn't.)
				if on and panel and not FindWith(panel, "lookPreview") then
					r:Log(("  Nameplate Style's preview not up after OpenOptions; asking for its tab (ShowHubPage %s)")
						:format(tostring(ns.ShowHubPage)))
					if ns.ShowHubPage then pcall(ns.ShowHubPage, "Nameplate Style") end
					r:Sleep(1)
					r:Log("  after ShowHubPage the preview is " .. (FindWith(panel, "lookPreview") and "up" or "still not up"))
				end
				local card = ns.PageOffCardWanted and ns.PageOffCardWanted("Nameplate Style")
				if not on then
					r:Verdict(card == true, "page switch off: the off card shows in its place")
					r:Shot("Nameplate Style, switch off", { behind = panel })
				else
					-- (By its previewer: the Look panel's, one big game plate with its
					-- Unit and State lists, the user 2026-11-23: "the same previewer in both".)
					local page = panel and FindWith(panel, "lookPreview")
					local content = panel and FindWith(panel, "plateEditor") -- (the Style Studio's editor, 2026-11-25)
					r:Verdict(page ~= nil and page:IsVisible() and not card, "page switch on: the preview on the page, no off card")
					local inner = page and page.lookPreview
					if inner then
						page:Refresh()
						r:Verdict(page.gameMode == true and inner:IsShown(), "the preview on the game's plate (" .. tostring(page.gameMode) .. ")")
						local game = inner.gamePlate
						local copy = game and game.gameCopy
						r:Log(("  page preview %s x %s, plate scale %s"):format(S(page:GetWidth()), S(page:GetHeight()),
							S(game and game:GetScale())))
						-- (As big as the 268-wide stage allows with its level box, about 0.91 (the mock's stage
						-- beside the settings, 2026-11-25); bigger than 1 before, on a 560-wide one.)
						r:Verdict(copy ~= nil and game:IsShown() and (ns.noRealLayout or (inner.gameScale or 0) >= 0.85),
							("one game plate, as big as the stage allows (scale %s)"):format(S(inner.gameScale)))
						-- (Its lists inside it, covering nothing.)
						local covered = 0
						-- (One Preview list since 2026-11-25, the mock: the unit and states together.)
						for _, each in ipairs(inner.oneList and { { inner.unitDropdown, "Preview list" } }
							or { { inner.unitDropdown, "Unit list" }, { inner.stateDropdown, "State list" } }) do
							r:Verdict(each[1] ~= nil and each[1]:IsVisible(), each[2] .. " shown on the preview")
							local okO, hits = pcall(r.Overlaps, r, each[1], page)
							if okO and #hits > 0 then r:Log(("  %s covers: %s"):format(each[2], table.concat(hits, ", "))) end
							covered = covered + (okO and #hits or 0)
						end
						if ns.noRealLayout then r:Skip("no real layout to measure (offline)") else
							r:Verdict(covered == 0, ("its lists inside the preview, covering nothing (%d)"):format(covered))
						end
						-- (Each unit with what reaches past a plate on: the debuffs over it,
						-- crowd control right of its level box, the cast under it.)
						local states = ns.PlatePreviewStates()
						local function Only(list)
							for _, other in ipairs(ns.GAME_PLATE_STATES) do
								if states[other] then ns.TogglePlatePreviewState(other) end
							end
							for _, key in ipairs(list) do ns.TogglePlatePreviewState(key) end
						end
						Only({ "casting", "debuffs", "crowd" })
						for i, unit in ipairs({ "Hostile", "Neutral", "Friendly", "Player" }) do
							inner.PickSample(i)
							page:Refresh()
							r:Sleep(0.3)
							local inD, top, frameTop = DebuffsInside(copy, page)
							local inC, right, frameRight = CrowdInside(copy, page)
							if inD == nil or inC == nil then r:Skip(unit .. ": places not read") else
								r:Verdict(inD and inC, ("%s: debuffs and crowd control inside (top %.0f of %.0f, right %.0f of %.0f)"):format(
									unit, top, frameTop, right, frameRight))
							end
							r:Shot("Nameplate Style, " .. unit .. ": casting, debuffs, crowd control", { behind = panel })
						end
						inner.PickSample(1)
						-- (Each state: the previewer's own, proven in the preview step; full runs them here too.)
						if not r:Proven("each state on the page's plate: the same previewer as the preview step's (platematch run 10 and the full run, 2026-11-23)") then
							for _, state in ipairs(copy and ns.GAME_PLATE_STATES or {}) do
								Only({ state })
								page:Refresh()
								if state == "interrupted" then r:Sleep(1.5) end
								local right, want, seen = StateShows(copy, state)
								r:Verdict(right, ("page state %s: as your settings draw it (%s, seen %s)"):format(state,
									want and "shown" or "not shown", tostring(seen)))
								if state == "interrupted" then AwaitNextCast(r, game) end
								r:Shot("Nameplate Style state " .. state, { behind = panel })
							end
						end
						Only({ "casting" })
						page:Refresh()
						-- (A theme pointed at in the Theme list: on the previewer, not saved.)
						local saved = ns.db.plateTheme
						page.hoverTheme = "game"
						page:Refresh()
						r:Verdict(ns.db.plateTheme == saved and inner.hoverTheme == "game",
							"a theme pointed at: on the previewer, the saved one left alone")
						r:Shot("Nameplate Style, The game's theme pointed at (not saved)", { behind = panel })
						page.hoverTheme = nil
						page:Refresh()
					end
					-- (The Theme list and Customize: the Style Studio's editor since 2026-11-25,
					-- its Plate part's Theme tiles first.)
					if content then
						local editor = content.plateEditor
						local holder = editor and editor.holder
						r:Verdict(holder ~= nil and holder:IsVisible(), "the editor shown")
						-- (Beside the preview since 2026-11-25, the mock: its top level with the preview's, right of it.)
						local top, previewTop = holder and holder:GetTop(), page and page:GetTop()
						local left, previewRight = holder and holder:GetLeft(), page and page:GetRight()
						r:Log(("  editor top %s left %s, preview top %s right %s"):format(S(top), S(left), S(previewTop), S(previewRight)))
						-- (Under the preview since the Style page's one column, 2026-12-11: q1b23's shot, 2026-12-18,
						-- the editor's top below the preview's bottom, inside its width. Was: right of it.)
						local previewBottom, previewLeft = page and page:GetBottom(), page and page:GetLeft()
						if ns.noRealLayout then r:Skip("the editor under the preview (no real layout offline)") else
							r:Verdict(top and previewBottom and left and previewLeft and top <= previewBottom + 2
								and left >= previewLeft - 1 and left < previewRight or false, "the editor under the preview")
						end
						local okO, hits = pcall(r.Overlaps, r, holder, content)
						if ns.noRealLayout then
							r:Skip("no real layout to measure (offline)")
						else
							r:Verdict(okO and #hits == 0, ("the editor covers nothing (%s)"):format(okO and table.concat(hits, ", ") or tostring(hits)))
						end
						r:Shot("Nameplate Style, the editor", { behind = panel })
					else
						r:Fail("the editor on the page")
					end
				end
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
		-- Plate Layout (PlateLayout.lua, PlateLayoutPage.lua: Nameplate Style's
		-- Layout tab, 2026-11-25). Your layout is set aside for the run (the
		-- kit's undo puts it back) and test layouts put on in its place.
		{ key = "layoutpage", title = "Nameplate Style's Layout tab: the plate, its parts, balance, the keyboard",
			-- (Rebuilt look, 2026-11-25: the user, "this looks like shit"; proven again in run q2e75.)
			-- (Its guides rebuilt as marks off the plate, 2026-11-25, proven in run q2431; then
			-- picking a part shows it and the Buffs sample: to prove again.)
			proven = "platematch q6829 (2026-12-01): guides, balance, every part picked shows, the Class icon moved, sized, hung and mirrored, popped out, no keyboard held",
			run = function(r)
			-- (Its level box as its page says: your own Hidden takes it off the preview and out of the
			-- readout, run q38ce read "Centered" where the test wants it 26 right.)
			r:Set("styleOver_platePartLevel", "row")
			if not (ns.OpenOptions and ns.PlateLayoutApply) then return r:Skip(NoStyle()) end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() and "out" end })
			end
			-- (Every switch over the page on: style-switch-chain.)
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			r:Set("plateLayout", true)
			r:Set("plateLayoutData", {})
			ns.PlateLayoutChanged()
			PreviewsOnPage(r)
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Sleep(0.5)
			pcall(ns.OpenOptions, "Nameplate Layout")
			-- (Till it's built and shown, 15 s at most: the settings are made a few ms a frame
			-- now (lazy pages), and run q0d55's 1.2 s came before the page was there.)
			local openedAt = GetTime()
			r:WaitFor(nil, { check = function()
				local made = ns.plateLayoutPage
				if made and made.canvas:IsVisible() then return "up" end
				if GetTime() - openedAt > 15 then return "timeout" end
			end })
			r:Log(("  the Layout page up after %.1f s"):format(GetTime() - openedAt))
			r:Sleep(0.3)
			local page = ns.plateLayoutPage
			local panel = _G.SettingsPanel
			r:Verdict(page ~= nil and page.canvas:IsVisible(), "the Layout page built and shown")
			if not page then return end
			page.Redraw()
			local keys = page.keys
			local okK, kb = pcall(keys.IsKeyboardEnabled, keys)
			-- (Pointing at a part turns the arrows on, rightly: run q369c opened the window
			-- under the mouse, on a part. Held only then.)
			local onPart = false
			for _, hit in pairs(page.hits) do
				local okM, over = pcall(hit.IsMouseOver, hit)
				if okM and over and hit:IsVisible() then onPart = true end
			end
			local held = keys:GetScript("OnKeyDown") ~= nil or (okK and kb == true)
			r:Verdict(onPart or not held, ("the arrow-key frame holds no keyboard unless the mouse is on a part (held %s, on a part %s; the first build took every key)")
				:format(tostring(held), tostring(onPart)))
			local plate = page.holder.gamePlate
			local copy = plate and plate.gameCopy
			r:Verdict(copy ~= nil and plate:IsShown(), "the preview is the game's plate: " .. tostring(ns.GamePlateReport(plate)))
			if not copy then return end
			-- (Offline the stand-in places nothing: the measured checks skip there.)
			local measured = not ns.noRealLayout
			local count = 0
			for _, hit in pairs(page.hits) do if hit:IsShown() then count = count + 1 end end
			if measured then r:Verdict(count >= 4, count .. " parts clickable on the preview")
			else r:Skip("no real layout to measure (offline): parts clickable") end
			for _, each in ipairs({ { page.holder.unitDropdown, "Unit list" }, { page.holder.stateDropdown, "State list" } }) do
				if each[1] then
					local okO, hits = pcall(r.Overlaps, r, each[1], panel)
					r:Verdict(okO and #hits == 0, each[2] .. " covers nothing: " .. (okO and table.concat(hits, ", ") or tostring(hits)))
				end
			end
			-- The one Preview list, as the Default tab's (the user 2026-11-25: "why dont they use the 1
			-- dropdown?"): shown with All plates and with a kind's layout, a kind's without its unit
			-- choices (holder.hideUnits), the plate always the kind being laid out.
			local h, unitD = page.holder, page.holder.unitDropdown
			if h and unitD and page.Edit then
				r:Verdict(h.oneList and unitD:IsShown() and not h.stateDropdown and not h.hideUnits,
					"All plates: the one Preview list, its units in it")
				page.Edit("hostile")
				r:Sleep(0.2)
				r:Verdict(unitD:IsShown() and h.hideUnits == true, "a kind's layout: the Preview list, no unit choices")
				r:Shot("Layout tab, Hostile's layout: the one Preview list", { behind = panel })
				page.Edit("all")
				r:Sleep(0.2)
			else
				r:Fail("the preview's Preview list read (Edit)")
			end
			-- (The guides' names at the page's own size, the user: "so small no one would know".)
			local okF, _, nameSize = pcall(function() return page.marks.unit.name:GetFont() end)
			r:Verdict(okF and (nameSize or 0) >= 12, ("the guides' names readable (size %s)"):format(tostring(nameSize)))
			r:Shot("Layout tab, the game's places", { behind = panel })
			-- A nudge on the preview: the level box 12 right, read off our copy.
			local box = copy.PlayerLevelDiffFrame
			-- (Read against the plate's own bar, not the screen: the stage keeps every part in view,
			-- so a box pushed past its edge moves the whole plate over, and the box's place on screen
			-- stayed put, run q48e4 (the 268-wide stage beside the settings, 2026-11-25).)
			local bar = copy.HealthBarsContainer
			local function BoxLeft()
				local l, br = box:GetLeft(), bar and bar:GetRight()
				return l and br and (l - br) or nil
			end
			local before = BoxLeft()
			r:Set("plateLayoutData", { all = { parts = { level = { x = 12 } } } })
			ns.PlateLayoutChanged()
			page.Select("level")
			page.Redraw()
			if page.Refresh then page.Refresh() end -- (its pills and fields as the test's layout)
			r:Sleep(0.3)
			local after = BoxLeft()
			local moved = before and after and (after - before) * box:GetEffectiveScale() / copy:GetEffectiveScale()
			r:Log(("  level box left %s -> %s (plate units %s)"):format(S(before), S(after), S(moved)))
			-- (1.5: a screen pixel is ~1.4 of the plate's own units at the stage's size, run q1d53 read 12.76)
			if measured then r:Verdict(moved and math.abs(moved - 12) < 1.5, "the level box 12 right on the preview")
			else r:Skip("no real layout to measure (offline): the nudge") end
			-- The guides (the user, 2026-11-25: lines over the bar but under the cast bar, "wtf is
			-- that"): marks over and under the plate, never on a part of it, over every frame of it,
			-- and the status in words. Checked in each mode, every part up for the busiest.
			local marks = page.marks
			local function Box(region)
				local ok, l, rt, b, t, eff = pcall(function()
					return region:GetLeft(), region:GetRight(), region:GetBottom(), region:GetTop(), region:GetEffectiveScale()
				end)
				if not (ok and l and rt and b and t) then return nil end
				return l * eff, rt * eff, b * eff, t * eff
			end
			local LISTS = { debuffs = true, buffs = true, crowd = true }
			local function PartShown(frame, key)
				if not (frame and frame:IsVisible()) then return false end
				-- (The soft target's frame is up with nothing in it: its icon decides, run q0fbf.)
				if key == "softTarget" then return frame.Icon and frame.Icon:IsVisible() or false end
				if not LISTS[key] then return true end
				for _, kid in ipairs({ frame:GetChildren() }) do if kid:IsVisible() then return true end end
				return false
			end
			-- (What of the guides lies on a part of the plate: "<guide> on <part>" each.)
			local function GuidesOnParts()
				local on = {}
				-- (The lines themselves cross the plate behind it since 2026-11-25 (the user: "lines
				-- behind the plate and cast bar that show its anchor point"): only their names, the
				-- joining line and the status must keep off its parts.)
				local guides = { { marks.unit.name, "Unit's name" }, { marks.middle.name, "middle's name" },
					{ marks.span, "the joining line" }, { page.readout, "the status" } }
				for _, guide in ipairs(guides) do
					if guide[1]:IsVisible() then
						local gl, gr, gb, gt = Box(guide[1])
						for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do
							local f = copy
							for name in part.path:gmatch("[^.]+") do f = f and f[name] end
							if gl and PartShown(f, part.key) then
								local pl, pr, pb, pt = Box(f)
								-- (Text frames reach past their words: a part's box is taken as it is.)
								if pl and gl < pr - 0.5 and gr > pl + 0.5 and gb < pt - 0.5 and gt > pb + 0.5 then
									on[#on + 1] = guide[2] .. " on " .. part.label
								end
							end
						end
					end
				end
				return on
			end
			local function TopOf(frame, depth)
				local top = frame:GetFrameLevel()
				if depth < 4 then for _, kid in ipairs({ frame:GetChildren() }) do top = math.max(top, TopOf(kid, depth + 1)) end end
				return top
			end
			local function CheckGuides(mode)
				if not (marks and measured) then return end
				local on = GuidesOnParts()
				r:Verdict(#on == 0, mode .. ": no guide on a part of the plate" .. (#on > 0 and (": " .. table.concat(on, "; ")) or ""))
				local okT, top = pcall(TopOf, copy, 0)
				r:Verdict(okT and page.overlay:GetFrameLevel() > top, ("%s: the guides over every frame of the plate (%s over %s)")
					:format(mode, tostring(page.overlay:GetFrameLevel()), tostring(top)))
				-- (the lines behind the plate, across and down through its anchor)
				local behind = ns.platePreviewGuides
				local plateLevel = page.holder and page.holder.gamePlate and page.holder.gamePlate:GetFrameLevel()
				r:Verdict(behind and plateLevel and behind:GetFrameLevel() < plateLevel and marks.unit.top:IsVisible()
					and marks.unit.across and marks.unit.across:IsVisible(),
					("%s: the lines behind the plate, across and down (%s under %s)"):format(mode,
					tostring(behind and behind:GetFrameLevel()), tostring(plateLevel)))
			end
			-- (The game's place: one mark, Unit, and the status says how far off and what centers it.)
			local words = page.readout and page.readout:GetText() or ""
			if marks and measured then
				r:Verdict(marks.unit.top:IsVisible() and not marks.middle.top:IsVisible() and not marks.span:IsVisible()
					and words:find("right of unit", 1, true) ~= nil, -- (the short line since 2026-11-26)
					"the game's place: the Unit mark alone, the status: " .. words)
			end
			CheckGuides("the game's place")
			r:Shot("Layout tab, level box 12 right, the game's place: Unit mark, status", { behind = panel })
			-- (Custom: both marks, named, joined, and the status says by how much.)
			r:Set("plateLayoutData", { all = { center = "custom", cx = 15, parts = { level = { x = 12 } } } })
			ns.PlateLayoutChanged()
			page.Redraw()
			if page.Refresh then page.Refresh() end
			r:Sleep(0.3)
			words = page.readout and page.readout:GetText() or ""
			if marks and measured then
				r:Verdict(marks.unit.name:IsVisible() and marks.middle.name:IsVisible() and marks.span:IsVisible()
					and (marks.unit.name:GetText() or ""):find("Unit", 1, true) ~= nil
					and (marks.middle.name:GetText() or ""):find("Plate's middle", 1, true) ~= nil
					and words:find("right of unit", 1, true) ~= nil, -- (the short line since 2026-11-26)
					("Custom: both marks named (%q, %q), joined, the status: %s"):format(marks.unit.name:GetText() or "",
					marks.middle.name:GetText() or "", words))
				local covered = {}
				for _, tag in ipairs({ marks.unit.name, marks.middle.name, page.readout }) do
					-- (Against the preview's own controls (the toggles, the part boxes).)
					local okT, over = pcall(r.Overlaps, r, tag, page.overlay)
					if okT and #over > 0 then covered[#covered + 1] = (tag:GetText() or "?") .. ": " .. table.concat(over, ", ") end
				end
				r:Verdict(#covered == 0, #covered == 0 and "the names and status clear of the toggles and part boxes"
					or table.concat(covered, "; "))
			end
			CheckGuides("Custom")
			r:Shot("Layout tab, Custom 15 right: both marks, joined", { behind = panel })
			-- Balanced, the level box and crowd control left out: what's left centered on the unit,
			-- with every part up on the preview (All parts up), as Balanced measures them (run qb095:
			-- checked with only a cast up, the marker's room counted but not shown: 23 off).
			-- (Layout's own preview named: with none, "the last one used" could be another tab's,
			-- run q97d6 in a session where Default's ran first.)
			local lh = page.holder
			local statesNow = ns.PlatePreviewStates and ns.PlatePreviewStates(lh) or {}
			local wasStates = {}
			for key, on in pairs(statesNow) do wasStates[key] = on end
			-- (Buffs too since the Buffs state: Balanced measures their row, run qd5a8 read 31 off without it.)
			local ALL_UP = { "casting", "marker", "debuffs", "buffs", "crowd", "quest" }
			for _, key in ipairs(ALL_UP) do
				if not statesNow[key] and ns.TogglePlatePreviewState then ns.TogglePlatePreviewState(key, lh) end
			end
			r:Set("plateLayoutData", { all = { center = "balanced", parts = { level = { count = "never" },
				crowd = { count = "never" } } } })
			ns.PlateLayoutChanged()
			page.Redraw()
			if page.Refresh then page.Refresh() end
			-- (Up to 2 s for it to settle: read once after 0.3 s it said 51 right in a crowded zone, run
			-- q97d6.)
			for _ = 1, 8 do
				r:Sleep(0.25)
				if (page.readout and page.readout:GetText() or ""):find("Anchor is on unit", 1, true) then break end
			end
			local unitX = copy:GetCenter()
			local l, rr
			for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do
				if part.key ~= "level" and part.key ~= "crowd" then
					local f = copy
					for name in part.path:gmatch("[^.]+") do f = f and f[name] end
					local okR, fl, fr, eff = pcall(function() return f:GetLeft(), f:GetRight(), f:GetEffectiveScale() end)
					if okR and fl and f:IsVisible() and fr - fl > 1 then
						fl, fr = fl * eff / copy:GetEffectiveScale(), fr * eff / copy:GetEffectiveScale()
						l, rr = l and math.min(l, fl) or fl, rr and math.max(rr, fr) or fr
					end
				end
			end
			local off = l and unitX and (l + rr) / 2 - unitX
			r:Log(("  shown parts %s..%s, unit middle %s, off by %s"):format(S(l), S(rr), S(unitX), S(off)))
			-- (The page's readout says so too, counting as Balanced does: run q2b06 it said 38 right.)
			words = page.readout and page.readout:GetText() or ""
			if measured then r:Verdict(words:find("Anchor is on unit", 1, true) ~= nil, "the status says centered: " .. words) end
			CheckGuides("Balanced, every part up")
			if measured then r:Verdict(off and math.abs(off) < 1, "Balanced: what's shown centered on the unit (within 1)")
			else r:Skip("no real layout to measure (offline): Balanced") end
			r:Shot("Layout tab, Balanced, every part up", { behind = panel })
			-- (The preview's states back as they were: the next preview opened shows the same.)
			for _, key in ipairs(ALL_UP) do
				if (statesNow[key] or false) ~= (wasStates[key] or false) and ns.TogglePlatePreviewState then
					ns.TogglePlatePreviewState(key, lh)
				end
			end
			-- The page's own controls: none covering another.
			if measured then
				local okO, hits = pcall(r.Overlaps, r, page.holder, panel)
				r:Verdict(okO and #hits == 0, "the preview covers nothing: " .. (okO and table.concat(hits, ", ") or tostring(hits)))
				-- (Every control of the rebuilt page: shown where it should be, covering nothing.)
				-- (Each checked with the page scrolled so it's in the window: the parts panel sits
				-- below the first screen, run qc3be read it "past the edge".)
				local bad = {}
				local scroll = page.canvas.scroll
				for _, each in ipairs(page.controls or {}) do
					local control, name = each[1], each[2]
					if control and control:IsVisible() then
						-- (Scrolled only as far as brings it in, to the view's bottom: the preview is
						-- held at the view's top as you scroll (every Style page's), so scrolled to the
						-- top a control sat under it, run q8f7e.)
						if scroll and scroll.GetVerticalScrollRange then
							local bottom, contentTop = control:GetBottom(), page.canvas.content:GetTop()
							local depth = bottom and contentTop and (contentTop - bottom) or 0
							local want = math.max(0, depth - (scroll:GetHeight() or 0) + 12)
							scroll:SetVerticalScroll(math.min(want, scroll:GetVerticalScrollRange()))
						end
						local okC, over = pcall(r.Overlaps, r, control, panel)
						if okC and #over > 0 then bad[#bad + 1] = name .. " covers " .. table.concat(over, ", ") end
					end
				end
				r:Verdict(#bad == 0, #bad == 0 and "every page control covers nothing" or table.concat(bad, "; "))
				-- (The parts panel, scrolled into view.)
				if scroll and scroll.GetVerticalScrollRange then scroll:SetVerticalScroll(scroll:GetVerticalScrollRange()) end
				r:Shot("Layout tab, the parts panel", { behind = panel })
				if scroll then scroll:SetVerticalScroll(0) end
			end
			-- Every part, picked: on the preview where the game would draw it, or the page says your
			-- game's settings hide it (the user, 2026-11-25: Debuffs picked, none showed; "everything
			-- should be previewable"). The preview's states start bare, so each pick has to bring
			-- its part up itself.
			if measured then
				local statesNow2 = ns.PlatePreviewStates and ns.PlatePreviewStates() or {}
				local before2 = {}
				for key, on in pairs(statesNow2) do if on then before2[#before2 + 1] = key end end
				local missing, noted, rowWrong = {}, {}, {}
				for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do
					local on = {}
					for key, value in pairs(statesNow2) do if value then on[#on + 1] = key end end
					for _, key in ipairs(on) do if statesNow2[key] then ns.TogglePlatePreviewState(key) end end
					page.Select(part.key)
					page.Redraw()
					r:Sleep(0.2)
					local f = copy
					for name in part.path:gmatch("[^.]+") do f = f and f[name] end
					local seen = f and PartShown(f, part.key)
					local hiddenBy = ns.PlateLayoutHiddenBySettings and ns.PlateLayoutHiddenBySettings(part.key)
					if hiddenBy then noted[#noted + 1] = part.label .. " (" .. hiddenBy .. ")" end
					if not seen and not hiddenBy then missing[#missing + 1] = part.label end
					-- (Its row says so: white on the preview, "off" when your settings hide it. Audit 2026-11-25.)
					local row = page.rows and page.rows[part.key]
					if row then
						local red = row.text:GetTextColor()
						if hiddenBy and not row.off:IsShown() then rowWrong[#rowWrong + 1] = part.label .. " (no off)" end
						if seen and not hiddenBy and red < 0.95 then rowWrong[#rowWrong + 1] = part.label .. " (not white)" end
					end
					if part.key == "debuffs" or part.key == "buffs" or part.key == "softTarget" or part.key == "castShield" then
						r:Shot("Layout tab, " .. part.label .. " picked from bare: on the preview", { behind = panel })
					end
				end
				r:Log("  hidden by your game's settings (the page says so): " .. (#noted > 0 and table.concat(noted, ", ") or "none"))
				r:Verdict(#missing == 0, #missing == 0 and "every part picked shows on the preview (or the page says your settings hide it)"
					or ("picked but not shown: " .. table.concat(missing, ", ")))
				r:Verdict(#rowWrong == 0, #rowWrong == 0 and "every part's row says how it is (white on the preview, off when hidden)"
					or ("rows wrong: " .. table.concat(rowWrong, ", ")))
				-- (The preview's states back as they were.)
				local now2 = {}
				for key, value in pairs(statesNow2) do if value then now2[#now2 + 1] = key end end
				for _, key in ipairs(now2) do ns.TogglePlatePreviewState(key) end
				for _, key in ipairs(before2) do if not statesNow2[key] then ns.TogglePlatePreviewState(key) end end
				page.Redraw()
			end
			-- The class icon, Cinematic's own part (2026-12-01): picked from All plates, the preview
			-- turns to a player with the icon just left of the bar; moved and sized, hung over the
			-- name, mirrored; then put back. (Its real plates: layoutlive.)
			if measured then
				page.Edit("all")
				page.Select("classIcon")
				page.Redraw()
				r:Sleep(0.3)
				local icon = copy.cinematicClassIcon
				local hbc = copy.HealthBarsContainer
				local cs = copy:GetEffectiveScale()
				-- (The icon's right edge to the bar's left, in the plate's units: 3 as the game's spot.)
				local function IconGap()
					local okG, ir, bl = pcall(function()
						return icon:GetRight() * icon:GetEffectiveScale(), hbc:GetLeft() * hbc:GetEffectiveScale()
					end)
					return okG and ir and bl and (bl - ir) / cs or nil
				end
				r:Verdict(icon ~= nil and icon:IsVisible() and page.holder.gamePlate.unitClass ~= nil,
					("class icon picked: a player on the preview (%s), its icon shown"):format(
					tostring(page.holder.gamePlate.unitClass)))
				if icon then
					local g0 = IconGap()
					r:Verdict(g0 ~= nil and math.abs(g0 - 3) < 1.5, ("class icon: just left of the bar, %s off it"):format(S(g0)))
					r:Verdict(page.hits.classIcon ~= nil and page.hits.classIcon:IsShown(), "class icon: clickable on the preview")
					r:Shot("Layout tab, Class icon picked: a player, its icon left of the bar", { behind = panel })
					local base = 22 * (ns.db.plateIconSize or 1)
					r:Set("plateLayoutData", { all = { parts = { classIcon = { x = 12, scale = 1.5 } } } })
					ns.PlateLayoutChanged()
					page.Redraw()
					if page.Refresh then page.Refresh() end
					r:Sleep(0.3)
					local g1, w1 = IconGap(), icon:GetWidth()
					r:Verdict(g1 ~= nil and math.abs(g1 + 9) < 1.5 and math.abs(w1 - base * 1.5) < 0.5,
						("class icon 12 right and 150%%: %s off the bar (want -9), %s wide (want %s)"):format(S(g1), S(w1),
						S(base * 1.5)))
					r:Shot("Layout tab, Class icon 12 right, 150%", { behind = panel })
					r:Set("plateLayoutData", { all = { parts = { classIcon = { to = "name", side = "above", gap = 2 } } } })
					ns.PlateLayoutChanged()
					page.Redraw()
					r:Sleep(0.3)
					local okH, ib, nt = pcall(function()
						return icon:GetBottom() * icon:GetEffectiveScale(), copy.name:GetTop() * copy.name:GetEffectiveScale()
					end)
					local up = okH and ib and nt and (ib - nt) / cs or nil
					r:Verdict(up ~= nil and math.abs(up - 2) < 1.5, ("class icon hung above the name: %s over it (want 2)"):format(S(up)))
					r:Shot("Layout tab, Class icon hung above the name", { behind = panel })
					-- (Mirrored: across the bar's middle, right of the bar.)
					-- (Measured off the preview as it's drawn: back at its own spot first. Run q0ae6 mirrored
					-- it while still hung over the name, its middle on the bar's: moved by 0.)
					r:Set("plateLayoutData", { all = { parts = {} } })
					ns.PlateLayoutChanged()
					page.Redraw()
					r:Sleep(0.3)
					ns.PlateLayoutMirror(ns.PlateLayoutGet("all", true), "classIcon", page.holder.gamePlate)
					ns.PlateLayoutChanged()
					page.Redraw()
					r:Sleep(0.3)
					local okM, il, br = pcall(function()
						return icon:GetLeft() * icon:GetEffectiveScale(), hbc:GetRight() * hbc:GetEffectiveScale()
					end)
					local past = okM and il and br and (il - br) / cs or nil
					r:Verdict(past ~= nil and math.abs(past - 3) < 1.5, ("class icon mirrored: right of the bar, %s off it (want 3)")
						:format(S(past)))
					r:Shot("Layout tab, Class icon mirrored", { behind = panel })
					-- (Hung on nothing: the class icon isn't in another part's Hang on list.)
					local inList = false
					for _, part in ipairs(ns.PLATE_LAYOUT_PARTS) do
						if part.key == "classIcon" then inList = not part.noTarget end
					end
					r:Verdict(not inList, "nothing hangs on the class icon (not a Hang on choice)")
				end
				r:Set("plateLayoutData", {})
				ns.PlateLayoutChanged()
				if page.holder.PickSample then page.holder.PickSample(1) end
				page.Select("level")
				page.Redraw()
				r:Sleep(0.2)
			end
			-- The shared preview frame (the user, 2026-11-25: "i cant pop it out"): popped out into
			-- its window, the plate and its parts still there and clickable, then put back. Your
			-- pop-out choice (account-wide) as it was after.
			local frame = page.preview
			r:Verdict(frame and frame.popButton ~= nil, "the Layout preview is the Style pages' shared preview (a pop-out button)")
			if frame and frame.popButton and ns.StylePreviewDebug then
				local wasOut = ns.db.stylePreviewOut
				local click = frame.popButton:GetScript("OnClick")
				local poppedNow = ns.StylePreviewDebug()
				if poppedNow ~= frame and click then click(frame.popButton) end
				r:Sleep(0.8)
				poppedNow = ns.StylePreviewDebug()
				page.Redraw()
				local shown = 0
				for _, hit in pairs(page.hits) do if hit:IsVisible() then shown = shown + 1 end end
				r:Verdict(poppedNow == frame and shown >= 4,
					("popped out: %s, %d parts clickable in its window"):format(tostring(poppedNow == frame), shown))
				r:Shot("Layout preview popped out", { behind = { panel, frame } })
				if ns.StylePreviewDebug() == frame and click then click(frame.popButton) end
				r:Sleep(0.6)
				ns.db.stylePreviewOut = wasOut
				r:Verdict(ns.StylePreviewDebug() ~= frame, "put back on the page")
			end
			-- Page switch off: the off card.
			pcall(HideUIPanel, panel)
			r:Sleep(0.5)
			r:Set("plateLayout", false)
			pcall(ns.OpenOptions, "Nameplate Layout")
			r:Sleep(1)
			local card = ns.PageOffCardWanted and ns.PageOffCardWanted("Nameplate Layout")
			r:Verdict(card == true, "switch off: the off card (" .. tostring(card) .. ")")
			r:Shot("Layout tab, switch off", { behind = _G.SettingsPanel })
			pcall(HideUIPanel, _G.SettingsPanel)
			r:Set("plateLayout", true)
			okK, kb = pcall(keys.IsKeyboardEnabled, keys)
			r:Verdict(not (okK and kb == true), "settings closed: no keyboard held")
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
		-- Nameplate Style's Quick tab (Plates/PlateQuickPage.lua, 2026-12-01): second in the tabs,
		-- its four sub-tabs shown and covering nothing, each switch clicked as a player clicks it,
		-- what it does measured on the preview's copy of the game's plate (the name in the bar,
		-- the spell name in the cast bar, the icon as tall as it, the cast bar as wide as the
		-- health bar, the marker left of the bar, crowd control over the name, thinner bars), Off
		-- putting back the settings, every switch on at once on your target's plate if you have
		-- one. Nothing to do: hands off.
		{ key = "quickpage", title = "Nameplate Style's Quick tab: every switch clicked and measured", handsOff = true,
			-- (The icon check read IsVisible in that run; its alpha since, the shot showed it gone.)
			proven = "platematch q338e (2026-12-01): 194 of 196 (the cast bar top check since set to 2), every switch and list measured, off, every list box whole",
			run = function(r)
			if not (ns.OpenOptions and ns.CreatePlateQuickPage) then return r:Skip(NoStyle()) end
			if InCombatLockdown() then
				AskThenHandsOff(r,"Leave the fight first.", { check = function() return not InCombatLockdown() and "out" end })
			end
			local db = ns.GetDB()
			local SW = ns.PLATE_QUICK_SWITCHES
			-- (Every setting a switch writes, set aside for the run: the kit puts them back.)
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			r:Set("plateCastStyle", true)
			r:Set("styleOverrides", true)
			r:Set("plateLayout", false)
			r:Set("plateLayoutData", {})
			-- (And what Cast bar height writes along with its own (its follow): the spell's icon and text sizes. Run
			-- q310c started from the user's icon size 1.9 and the cast bar's gap under the health bar grew with
			-- each height, 1.08 to 3.25; it read 1.82 at each from the game's.)
			r:Log(("  your own cast sizes, set aside: icon %s, text %s, height %s"):format(S(db.plateCastIconSize),
				S(db.plateCastTextSize), S(db.plateCastHeight)))
			r:Set("plateCastIconSize", ns.DEFAULTS.plateCastIconSize)
			r:Set("plateCastTextSize", ns.DEFAULTS.plateCastTextSize)
			for _, sw in ipairs(SW) do
				local lines = {}
				for _, line in ipairs(sw.on or {}) do lines[#lines + 1] = line end
				for _, line in ipairs(sw.retailOn or {}) do lines[#lines + 1] = line end
				for _, choice in ipairs(sw.choices or {}) do
					for _, line in ipairs(choice[3]) do lines[#lines + 1] = line end
				end
				for _, line in ipairs(lines) do
					if type(line[1]) == "string" then r:Set(line[1], ns.DEFAULTS[line[1]]) end
				end
			end
			if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
			if ns.RefreshPlateCastStyle then ns.RefreshPlateCastStyle() end
			PreviewsOnPage(r)
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Sleep(0.5)
			pcall(ns.OpenOptions, "Nameplate Quick")
			local openedAt = GetTime()
			r:WaitFor(nil, { check = function()
				local made = ns.plateQuickPage
				if made and made.canvas:IsVisible() then return "up" end
				if GetTime() - openedAt > 15 then return "timeout" end
			end })
			r:Log(("  the Quick page up after %.1f s"):format(GetTime() - openedAt))
			r:Sleep(0.5)
			local page = ns.plateQuickPage
			local panel = _G.SettingsPanel
			r:Verdict(page ~= nil and page.canvas:IsVisible(), "the Quick page built and shown")
			if not page then return end
			r:Verdict(not (ns.PageOffCardWanted and ns.PageOffCardWanted("Nameplate Quick")), "no off card over the Quick page")
			-- Its place in the row of looks (the Nameplates icon's Style tab's, since 2026-12-11).
			local frames = page.content.lookTabs or {}
			local labels = {}
			for i, tab in ipairs(frames) do
				local okT, text = pcall(function() return tab.text and tab.text:GetText() or tab:GetText() end)
				labels[i] = okT and tostring(text) or "?"
			end
			-- (First since 2026-12-02, the user: "i think I want quick first in the tab now".)
			r:Verdict(labels[1] == ns.L["Quick"] and labels[2] == ns.L["Default"], "Quick first in the row of looks: " .. table.concat(labels, ", "))
			-- The preview: the game's plate, casting. (Its copy is built as it first shows: 3 s at most.)
			local holder = page.holder
			page.Redraw() -- (as its page's OnShow does a frame after)
			local builtAt = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function()
				local p = holder and holder.gamePlate
				if p and p.gameCopy and p:IsVisible() then return "built" end
				if GetTime() - builtAt > 3 then return "timeout" end
			end })
			local plate = holder and holder.gamePlate
			local copy = plate and plate.gameCopy
			-- (Retail draws its own plate (PlateCopy.lua's MakeGamePlate is Forever's): nothing to measure.)
			if ns.isRetail and not copy then return r:Skip("retail: the preview's drawn plate, no game plate to measure") end
			r:Verdict(copy ~= nil and plate:IsVisible(), "the preview is the game's plate: " .. tostring(ns.GamePlateReport and ns.GamePlateReport(plate)))
			if not copy then return end
			-- (Probe, the user 2026-12-02: "the previewer nameplate width looks really small"; run qec60 had the bar
			-- 31 wide on another character. The widths up the chain on screen, their anchors, the game's size
			-- settings, Cinematic's Size, Width and Layout.)
			do
				local function Wide(region)
					local ok, l, rt = pcall(function()
						local e = region:GetEffectiveScale()
						return region:GetLeft() * e, region:GetRight() * e
					end)
					return ok and l and ("%.1f..%.1f"):format(l, rt) or "?"
				end
				local function Pts(region)
					local out = {}
					local okN, n = pcall(region.GetNumPoints, region)
					for i = 1, (okN and n or 0) do
						local okP, pt, rel, rp, x, y = pcall(region.GetPoint, region, i)
						if okP then out[#out + 1] = ("%s on %s %s %s,%s"):format(tostring(pt), rel == copy and "plate"
							or rel == copy.CastBarsContainer and "cast holder" or tostring(rel and rel.GetName and rel:GetName() or rel),
							tostring(rp), S(x), S(y)) end
					end
					return table.concat(out, "; ")
				end
				local container = copy.HealthBarsContainer
				local okS, sizeCVar = pcall(GetCVar, "nameplateSize")
				local okT, styleCVar = pcall(GetCVar, "nameplateStyle")
				local so = _G.NamePlateSetupOptions or {}
				local health = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts
					and db.plateLayoutData.all.parts.health
				local given = {}
				for k, v in pairs(health or {}) do given[#given + 1] = k .. "=" .. tostring(v) end
				r:Log(("  PROBE widths: stage %s, plate %s, bar holder %s (%s), bar %s, cast holder %s (%s); nameplateSize %s, nameplateStyle %s, the game's healthBarWidth %s horizontalScale %s; Size %s, Width %s, Layout's health %s"):format(
					Wide(page.holder), Wide(copy), Wide(container), Pts(container), Wide(container.healthBar or container),
					Wide(copy.CastBarsContainer), Pts(copy.CastBarsContainer), tostring(okS and sizeCVar), tostring(okT and styleCVar),
					tostring(so.healthBarWidth), tostring(so.horizontalScale), tostring(ns.PlateQuickState("width")) .. "/" .. tostring(ns.PlateQuickState("height")), tostring(db.plateStyleWidth),
					#given > 0 and table.concat(given, ",") or "none"))
				r:Shot("the Quick tab's preview as it opens", { behind = panel })
				-- The width guide (the user 2026-12-02: "lets add a guide that shows width"): shown, the bar you see
				-- wide end to end, under the plate's lowest part, its words inside the stage over the Preview
				-- list, the same number as Size's Medium.
				-- (The Nameplate tabs' shared guides since 2026-12-02, "lets standardize the guide": PlateRowLook.lua.)
				local g = page.holder and page.holder.guides
				local seen = container.healthBar or container
				-- Its button over the Preview list, and the Unit's middle lines (Layout's own on Layout).
				-- (On for this step: off to start since look D, 2026-12-11. Off again after the tabs' guides below.)
				if ns.PlateGuidesSet then ns.PlateGuidesSet(true) end
				if g then
					r:Verdict(g.button ~= nil and g.button:IsVisible() and (g.button.text and g.button.text:GetText() or "") == ns.L["Guides"],
						"the Quick tab's preview has the Guides button")
					r:Verdict(g.down:IsVisible() and g.across:IsVisible() and g.name:IsVisible(), "the Unit's middle lines shown, named")
				end
				local function Box4(region)
					local ok, l, rt, b, t = pcall(function()
						local e = region:GetEffectiveScale()
						return region:GetLeft() * e, region:GetRight() * e, region:GetBottom() * e, region:GetTop() * e
					end)
					if ok then return l, rt, b, t end
				end
				if g then
					local gl, gr, _, gt = Box4(g.line)
					local sl, sr = Box4(seen)
					local _, _, tb, tt = Box4(g.text)
					local low
					for _, region in ipairs({ copy, copy.CastBarsContainer, copy.CastBarsContainer and copy.CastBarsContainer.castBar
						and copy.CastBarsContainer.castBar.Icon }) do
						local _, _, b = Box4(region)
						if b then low = math.min(low or b, b) end
					end
					local list = page.holder.unitDropdown
					local listTop
					if list then listTop = select(4, Box4(list)) end -- (not "list and Box4": its first value only)
					-- (Placed and the rows come later in this step: their own here.)
					local function Placed(ok, text)
						if ns.noRealLayout then return r:Skip("no real layout to measure (offline): " .. text) end
						return r:Verdict(ok, text)
					end
					local words = tostring(g.text:GetText())
					r:Log(("  width guide: %q, line %s..%s (the bar %s..%s), its top %s, the plate's lowest %s, its words %s..%s, the Preview list's top %s"):format(
						words, S(gl), S(gr), S(sl), S(sr), S(gt), S(low), S(tb), S(tt), S(listTop)))
					r:Verdict(g.line:IsVisible() and g.text:IsVisible(), "the width guide shown")
					Placed(gl and sl and math.abs(gl - sl) <= 1 and math.abs(gr - sr) <= 1, "the width guide as wide as the bar you see")
					Placed(gt and low and gt <= low, "the width guide under the plate, across no part")
					Placed(tb and listTop and tb >= listTop, "the width guide's words over the Preview list")
					-- (A Size list's 100%'s pixels: Width's or Height's, since 2026-12-02.)
					local function Hundred(label)
						local opts
						for _, part in ipairs(ns.Studio.frames.platequick.parts) do
							for _, group in ipairs(part.groups) do
								for _, prop in ipairs(group.props) do
									if prop.label == label and prop.kind == "drop" then opts = prop.options end
								end
							end
						end
						opts = type(opts) == "function" and opts() or opts or {}
						for _, o in ipairs(opts) do if o[1] == "p100" then return tostring(o[2]):match("%((%d+) px%)") end end
					end
					local medium = Hundred(ns.L["Width"])
					if medium then
						r:Verdict(words == medium .. " px", ("the width guide says Width's 100%%: %s, %s px"):format(words, medium))
					end
					-- The height guide (the user 2026-12-02: "maybe also a guide for height"): up the bar you see's
					-- right, as tall as it, right of every part on the plate's right, Height's 100% in words.
					local hl, _, hb, ht = Box4(g.tall)
					local _, _, sb, st = Box4(seen)
					-- (Left of the plate since run q3dc5: past the level box it fell off the stage's right edge, the
					-- line at 1350 with the stage's edge at 1349; the user 2026-12-02 "moved a bit out of the way".)
					local leftmost
					local castBars = copy.CastBarsContainer
					for _, region in ipairs({ copy, container, castBars, castBars and castBars.castBar and castBars.castBar.Icon,
						copy.RaidTargetFrame }) do
						if region and region:IsVisible() then
							local ll = Box4(region)
							if ll then leftmost = math.min(leftmost or ll, ll) end
						end
					end
					local tallWords = tostring(g.tallText:GetText())
					local stageL, stageR = Box4(page.holder)
					r:Log(("  height guide: %q, line %s..%s at %s (the bar %s..%s), the plate's leftmost %s, the stage %s..%s"):format(
						tallWords, S(hb), S(ht), S(hl), S(sb), S(st), S(leftmost), S(stageL), S(stageR)))
					r:Verdict(g.tall:IsVisible() and g.tallText:IsVisible(), "the height guide shown")
					Placed(hb and sb and math.abs(hb - sb) <= 1 and math.abs(ht - st) <= 1, "the height guide as tall as the bar you see")
					Placed(hl and leftmost and hl <= leftmost - 4, "the height guide left of the plate, 4 or more clear")
					Placed(hl and stageL and stageR and hl >= stageL and hl <= stageR, "the height guide's line inside the stage")
					-- (Its words whole inside the stage: it cut them to "6", the user 2026-12-02.)
					local wl, wr = Box4(g.tallText)
					Placed(wl and stageL and stageR and wl >= stageL and wr <= stageR, ("the height guide's words inside the stage (%s..%s)"):format(
						S(wl), S(wr)))
					local hundred = Hundred(ns.L["Height"])
					if hundred then
						r:Verdict(tallWords == hundred .. " px", ("the height guide says Height's 100%%: %s, %s px"):format(tallWords, hundred))
					end
				end
			end
			local function Want(state)
				local states = ns.PlatePreviewStates(holder)
				if not states[state] then ns.TogglePlatePreviewState(state, holder) end
			end
			Want("casting")
			page.Redraw()
			r:Sleep(0.3)
			-- A region's box on screen: left, right, bottom, top (nil: not readable).
			local function Box(region)
				local ok, l, rt, b, t, eff = pcall(function()
					return region:GetLeft(), region:GetRight(), region:GetBottom(), region:GetTop(), region:GetEffectiveScale()
				end)
				if not (ok and l and rt and b and t) then return nil end
				return l * eff, rt * eff, b * eff, t * eff
			end
			local function BoxText(region)
				local l, rt, b, t = Box(region)
				return l and ("%d..%d x %d..%d"):format(l, rt, b, t) or "unreadable"
			end
			local bar = copy.HealthBarsContainer
			local cast = copy.CastBarsContainer and copy.CastBarsContainer.castBar
			-- The rows, sub-tab by sub-tab: shown, covering nothing.
			local editor = page.editor
			local f = ns.Studio.frames.platequick
			local rowOf = {}
			for _, part in ipairs(f.parts) do
				editor:Pick(part.id)
				r:Sleep(0.3)
				local shownRows = 0
				for _, group in ipairs(part.groups) do
					for _, prop in ipairs(group.props) do
						local row = editor.body.rows[prop]
						local want = ns.Studio.Shown(prop, db, false)
						for _, sw in ipairs(SW) do if sw.label == prop.label then rowOf[sw.id] = { row = row, prop = prop, part = part } end end
						if want then
							r:Verdict(row ~= nil and row:IsVisible() and row.control and row.control:IsVisible(),
								part.label .. ": the " .. prop.label .. " switch on show")
							if row and row.control then
								local okO, hits = pcall(r.Overlaps, r, row.control, panel)
								r:Verdict(okO and #hits == 0, prop.label .. "'s switch covers nothing: " .. (okO and table.concat(hits, ", ") or tostring(hits)))
							-- (Run qae0d's shot: the long labels were cut short by the label column.)
							local okT, cut = pcall(function() return row.label:IsTruncated() end)
							if okT and type(cut) == "boolean" then
								r:Verdict(cut == false, prop.label .. ": its label shown whole")
							else
								r:Log("  " .. prop.label .. ": whether its label is cut can't be read here")
							end
								shownRows = shownRows + 1
							end
						else
							r:Verdict(not (row and row:IsVisible()), part.label .. ": " .. prop.label .. " hidden on this client")
						end
					end
				end
				r:Log(("  %s: %d switches shown"):format(part.label, shownRows))
				r:Shot("Quick tab, " .. part.label .. " sub-tab: switches off, the preview casting", { behind = panel })
			end
			-- Each switch clicked on, as a player clicks it; what it does read off the preview.
			local function Click(id)
				local each = rowOf[id]
				if not (each and each.row and each.row.control) then return false end
				editor:Pick(each.part.id)
				r:Sleep(0.2)
				-- (Its own OnClick, as a click runs it: the stand-in's Click() runs nothing.)
				local onClick = each.row.control:GetScript("OnClick")
				if onClick then onClick(each.row.control, "LeftButton") end
				r:Sleep(0.4)
				page.Redraw()
				r:Sleep(0.2)
				return true
			end
			local function On(id, label)
				if not rowOf[id] or not ns.Studio.Shown(rowOf[id].prop, db, false) then
					r:Log("  " .. id .. ": not on this client")
					return false
				end
				if ns.PlateQuickState(id) == "on" then Click(id) end -- (one that starts on: off first)
				Click(id)
				local state = ns.PlateQuickState(id)
				r:Verdict(state == "on", ("%s: clicked on, reads %s"):format(label, tostring(state)))
				return state == "on"
			end
			local function Mid(a, b) return a and b and (a + b) / 2 end
			-- Alpha times every parent's (run q7887: Forever's FontStrings have no GetEffectiveAlpha).
			local function SeenAlpha(region)
				local a = 1
				while region do
					a = a * (region:GetAlpha() or 1)
					region = region.GetParent and region:GetParent()
				end
				return a
			end
			-- (Where a part ends up: measured in game; offline the stand-in places nothing.)
			local function Placed(ok, text)
				if ns.noRealLayout then return r:Skip("no real layout to measure (offline): " .. text) end
				return r:Verdict(ok, text)
			end
			-- (Probe, run qa055: the spell name and crowd control stayed where the game puts them
			-- although their hangs work on the offline model. Each one's anchors on the copy (it can
			-- be read), whether Layout calls the hang a loop, and what the copy was last given.)
			local NAMES = { [copy] = "plate", [bar] = "health bar", [cast or false] = "cast bar", [copy.name] = "name",
				[copy.PlayerLevelDiffFrame or false] = "level box", [copy.CastBarsContainer or false] = "cast bars' holder",
				[cast and cast.Icon or false] = "spell icon", [copy.RaidTargetFrame or false] = "marker" }
			local function Anchors(region)
				local out = {}
				local okN, n = pcall(region.GetNumPoints, region)
				for i = 1, (okN and n or 0) do
					local okP, p, rel, rp, x, y = pcall(region.GetPoint, region, i)
					if okP then out[#out + 1] = ("%s on %s's %s %s,%s"):format(tostring(p), NAMES[rel] or tostring(rel and rel.GetName
						and rel:GetName() or rel), tostring(rp), S(x), S(y)) end
				end
				return #out > 0 and table.concat(out, "; ") or "none"
			end
			local function Probe(key, to, region)
				local now = plate.layoutNow and plate.layoutNow.parts and plate.layoutNow.parts[key]
				local given = {}
				for field, value in pairs(now or {}) do given[#given + 1] = field .. "=" .. tostring(value) end
				r:Log(("  PROBE %s: anchors %s; a loop to %s: %s; the copy's layout part: %s"):format(key, Anchors(region), to,
					tostring(ns.PlateLayoutWouldLoop and ns.PlateLayoutWouldLoop(plate, key, to)),
					#given > 0 and table.concat(given, ",") or "none"))
			end
			-- 1. Name inside the bar.
			if On("nameIn", "Name inside the bar") then
				local nl, nr, nb, nt = Box(copy.name)
				local bl, br, bb, bt = Box(bar)
				r:Log(("  name %s, bar %s; name %s tall, bar %s tall; name %s wide, bar %s wide"):format(BoxText(copy.name),
					BoxText(bar), S(nt and nt - nb), S(bt and bt - bb), S(nr and nr - nl), S(br and br - bl)))
				Placed(nb and bb and math.abs(Mid(nb, nt) - Mid(bb, bt)) < 2, "the name's middle on the bar's middle")
				-- (Not known before this run: does the name fit the bar's height, and does a long one run past its ends?)
				r:Log(("  the name fits the bar's height: %s; within its ends: %s"):format(tostring(nt and bt and nt - nb <= bt - bb + 0.5),
					tostring(nl and bl and nl >= bl - 0.5 and nr <= br + 0.5)))
				local lay = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts or {}
				r:Log(("  wrote name y %s, debuffs y %s, Layout's switch %s"):format(S(lay.name and lay.name.y),
					S(lay.debuffs and lay.debuffs.y), tostring(db.plateLayout)))
				r:Shot("Quick: Name inside the bar", { behind = panel })
				-- 1a. Not on a plate that shows only the name (the user 2026-12-02: "name in bar should only affect
				-- nameplates not names"; a friendly player's name low on its body): the copy put in the game's
				-- show-only-name mode (its own flag, the copy ours), laid out again: the name on none of the bar's.
				if copy.UpdateShowOnlyName and ns.PlateLayoutApply then
					local was = copy.showOnlyName
					copy.showOnlyName = true
					-- (Its own layout given: none given lays none on, and any name would pass.)
					local laid = plate.layoutNow
					r:Log("  the copy's layout: name in bar " .. tostring(type(laid) == "table" and laid.parts and laid.parts.name
						and laid.parts.name.inbar))
					pcall(ns.PlateLayoutApply, plate, laid, plate.layoutRootOff)
					local onBar = false
					local okN, n = pcall(copy.name.GetNumPoints, copy.name)
					for i = 1, (okN and n or 0) do
						local _, rel = copy.name:GetPoint(i)
						if rel == bar or rel == copy.HealthBarsContainer then onBar = true end
					end
					local anchors = {}
					for i = 1, (okN and n or 0) do
						local p, rel, rp, x, y = copy.name:GetPoint(i)
						anchors[#anchors + 1] = ("%s on %s %s %s,%s"):format(tostring(p), rel == bar and "the bar" or rel == copy and "the plate"
							or tostring(rel and rel.GetName and rel:GetName() or rel), tostring(rp), S(x), S(y))
					end
					-- (Where it sits, not what it hangs on: the game's own name hangs on the bar's top too, run q5b23.)
					local _, _, ob, ot = Box(copy.name)
					local _, _, barB, barT = Box(bar)
					r:Log(("  name-only plate, Name in bar on: the name's anchors %s; on the bar %s; the name %s..%s, the bar %s..%s"):format(
						table.concat(anchors, "; "), tostring(onBar), S(ob), S(ot), S(barB), S(barT)))
					Placed(ob and barT and ob >= barT - 0.5, "Name in bar: a plate that shows only the name keeps its name out of the bar")
					copy.showOnlyName = was
					pcall(ns.PlateLayoutApply, plate, laid, plate.layoutRootOff)
					local _, _, nb2, nt2 = Box(copy.name)
					local _, _, bb2, bt2 = Box(bar)
					Placed(nb2 and bb2 and math.abs(Mid(nb2, nt2) - Mid(bb2, bt2)) < 2, "Name in bar again once the plate shows its bar")
				end
				-- (1b. Cinematic's own name-only plates: the nameonly step, on its own.)
			end
			-- (1b. No name, now the Name opacity list's Hidden: with the lists, below.)
			-- 2. Level box (was No level box; the user 2026-12-01: "call the setting Level Box and invert the logic
			-- so its on by default like the games"): starts on, clicked off hides it, on again shows it.
			if rowOf.levelBox and ns.Studio.Shown(rowOf.levelBox.prop, db, false) then
				r:Verdict(ns.PlateQuickState("levelBox") == "on", "Level box starts on: " .. tostring(ns.PlateQuickState("levelBox")))
				Click("levelBox")
				r:Verdict(ns.PlateQuickState("levelBox") == "off" and ns.StyleOverride("platePartLevel") == "hide",
					"Level box clicked off: the override hides it")
				-- (The preview hides an overridden part by its alpha (PlateRowLook.lua): IsVisible stays true,
				-- run qf59a read "shown" while the shot had it gone.)
				local box = copy.PlayerLevelDiffFrame
				Placed(box and (not box:IsVisible() or SeenAlpha(box) < 0.01), "the preview's level box hidden")
				Click("levelBox")
				r:Verdict(ns.PlateQuickState("levelBox") == "on" and ns.StyleOverride("platePartLevel") ~= "hide",
					"Level box clicked on again: shown")
				Placed(box and box:IsVisible() and SeenAlpha(box) > 0.5, "the preview's level box shown")
			end
			-- 6. Show the cast's target: starts on; off and on again.
			-- (The user 2026-12-01, "i cant seem to preview it": a plain cast's target is the game's own
			-- preview name (SimulateCast's default), shown only with Spell Target ticked in the game's
			-- nameplate cast bar display. Both read here.)
			if cast and cast.CastTargetNameText then
				local okB, spellTarget = pcall(function()
					return _G.CVarCallbackRegistry:GetCVarBitfieldIndex("nameplateCastBarDisplay", Enum.NamePlateCastBarDisplay.SpellTarget)
				end)
				local name = cast.CastTargetNameText
				local okN, text = pcall(name.GetText, name)
				r:Log(("  PROBE cast's target: the game's Spell Target ticked %s; on a plain cast the name %q, shown %s, alpha %s"):format(
					okB and tostring(spellTarget) or "unreadable", okN and tostring(text) or "?", tostring(name:IsShown()), S(name:GetAlpha())))
			end
			if rowOf.castTarget then
				Click("castTarget")
				r:Verdict(db.plateCastTarget == false and ns.PlateQuickState("castTarget") == "off", "Show the cast's target: clicked off")
				On("castTarget", "Show the cast's target")
				r:Verdict(db.plateCastTarget == true, "the cast's target back on")
			end
			-- 7. Cast timer.
			if On("castTimer", "Cast timer") then r:Verdict(db.plateCastTimer == true, "Cast Bars' timer on") end
			-- 8. Can't interrupt (was Gray if locked, the user 2026-12-01): the shield on a cast that
			-- can't be interrupted. Starts on; off and on again, on a locked cast.
			if rowOf.castShield and cast then
				Want("locked")
				page.Redraw()
				r:Sleep(0.3)
				local shield = cast.BorderShield
				local function ShieldUp() return shield and shield:IsVisible() and shield:GetAlpha() > 0 end
				r:Log("  a locked cast, the shield up at the start: " .. tostring(ShieldUp()))
				Click("castShield")
				r:Verdict(db.plateCastShield == false and ns.PlateQuickState("castShield") == "off", "Can't interrupt: clicked off")
				Placed(not ShieldUp(), "the preview's shield hidden")
				r:Shot("Quick: a locked cast, no shield", { behind = panel })
				On("castShield", "Can't interrupt")
				Placed(ShieldUp(), "the preview's shield shown")
				r:Shot("Quick: a locked cast with its shield", { behind = panel })
				Want("locked") -- (off again)
			end
			-- 8b. No cast bar: the Style hub's Overrides hide it.
			if On("noCastBar", "No cast bar") then
				r:Verdict(ns.StyleOverride("platePartCastBar") == "hide", "the cast bar's override: hidden")
				-- (By alpha, as the level box: run qf59a's shot had it gone, its IsVisible true.)
				Placed(cast and (not cast:IsVisible() or SeenAlpha(cast) < 0.01), "the preview's cast bar hidden")
				r:Shot("Quick: no cast bar", { behind = panel })
			end
			-- (9. Debuffs only: now the Buffs list's Hidden, 2026-12-02; with the lists, after Crowd control.)
			-- The lists (the user 2026-12-01): each value picked as the dropdown picks it (Studio.Set),
			-- read back, and where its part lands measured. The game's value first.
			local function Pick(id, value)
				local each = rowOf[id]
				if not each then return false end
				editor:Pick(each.part.id)
				r:Sleep(0.2)
				ns.Studio.Set(f, each.prop, false, value, each.part)
				r:Sleep(0.3)
				page.Redraw()
				r:Sleep(0.3)
				local state = ns.PlateQuickState(id)
				-- (A measured choice (Cast bar height's shares) writes nothing offline: no plate to read.)
				if ns.noRealLayout then
					for _, sw in ipairs(SW) do
						if sw.id == id then
							for _, choice in ipairs(sw.choices or {}) do
								if choice[1] == value and choice[3][1] and choice[3][1].measured then
									r:Skip(("no plate to measure offline: %s %s reads %s"):format(id, value, tostring(state)))
									return false
								end
							end
						end
					end
				end
				r:Verdict(state == value, ("%s: %s picked, reads %s"):format(id, value, tostring(state)))
				return state == value
			end
			local nameBox = function() return Box(copy.name) end
			-- 9b. Name alignment (the user 2026-12-01): Left, Center (the game's), Right; the name's own
			-- alignment, kept through the game's next layout pass (it sets its own in UpdateAnchors).
			if rowOf.nameAlign and ns.Studio.Shown(rowOf.nameAlign.prop, db, false) and copy.name then
				local name = copy.name
				r:Log("  the game's name alignment: " .. tostring(name:GetJustifyH()))
				-- (No name off for these shots: run qf4b8's showed no name. The level box shown as the
				-- user had it, 2026-12-01: "name alignment not working", Left picked, the name centered.)
				-- (The name shown whole: Name opacity's Shown, was No name off, 2026-12-02.)
				local hidden = ns.PlateQuickState("nameOpacity")
				if hidden ~= "shown" then Pick("nameOpacity", "shown") else hidden = nil end
				local levelHidden = ns.PlateQuickState("levelBox") == "off"
				if levelHidden then Click("levelBox") end
				r:Log("  Name in bar: " .. tostring(ns.PlateQuickState("nameIn")))
				for _, value in ipairs({ "center", "left", "right", "center" }) do
					if Pick("nameAlign", value) then
						local want = ({ left = "LEFT", center = "CENTER", right = "RIGHT" })[value]
						local nl, nr = Box(name)
						local okW, sw = pcall(name.GetStringWidth, name)
						local k = name:GetEffectiveScale()
						r:Log(("  name %s: %s, its text %s wide, aligned %s"):format(value, BoxText(name),
							S(okW and sw and sw * k), tostring(name:GetJustifyH())))
						-- (Probe: what the name hangs on, whether it counts as a name-only plate here, the
						-- copy's layout part, and any other text over the bar saying the same.)
						local okO, only = pcall(function() return copy.IsShowOnlyName and copy:IsShowOnlyName() end)
						local now = plate.layoutNow and plate.layoutNow.parts and plate.layoutNow.parts.name
						local given = {}
						for f, v in pairs(now or {}) do given[#given + 1] = f .. "=" .. tostring(v) end
						local okT, text = pcall(name.GetText, name)
						local others = {}
						local function Look(frame, depth)
							if depth > 6 then return end
							for _, region in ipairs({ frame:GetRegions() }) do
								if region ~= name and region.GetText and region:IsVisible() then
									local okR, t = pcall(region.GetText, region)
									if okR and okT and t and text and t == text then others[#others + 1] = BoxText(region) end
								end
							end
							for _, kid in ipairs({ frame:GetChildren() }) do Look(kid, depth + 1) end
						end
						pcall(Look, page.holder, 0)
						r:Log(("  PROBE name %s: anchors %s; name-only %s, centered by CineMode %s; layout part %s; other texts with its words: %s"):format(
							value, Anchors(name), okO and tostring(only) or "?", tostring(ns.PlateNameCentred and ns.PlateNameCentred(name)),
							#given > 0 and table.concat(given, ",") or "none", #others > 0 and table.concat(others, "; ") or "none"))
						Placed(name:GetJustifyH() == want, ("the name aligned %s: %s"):format(want, tostring(name:GetJustifyH())))
						if value ~= "center" then
							pcall(copy.UpdateAnchors, copy)
							r:Sleep(0.2)
							Placed(name:GetJustifyH() == want, ("still %s after the game's own layout pass: %s"):format(want,
								tostring(name:GetJustifyH())))
							r:Log(("  wider than its text: %s"):format(tostring(nl and okW and sw and (nr - nl) > sw * k + 4)))
							r:Shot("Quick: the name aligned " .. value, { behind = panel })
						end
					end
				end
				-- (As the user picks: the dropdown opened by its own click, Left picked off its list, then
				-- two seconds for the preview's own passes; the user 2026-12-01 saw it stay centered.)
				local each = rowOf.nameAlign
				local drop = each.row and each.row.control
				if drop and drop:GetScript("OnClick") then
					editor:Pick(each.part.id)
					r:Sleep(0.2)
					drop:GetScript("OnClick")(drop, "LeftButton")
					r:Sleep(0.3)
					local list = _G.CinematicStudioList
					local picked = list and list:IsShown() and list.onPick
					if picked then
						list.onPick("left")
						list:Hide()
					end
					r:Sleep(2)
					local nl = Box(name)
					r:Log(("  picked off the list: %s; name %s, aligned %s, reads %s"):format(tostring(picked ~= nil and picked ~= false),
						BoxText(name), tostring(name:GetJustifyH()), tostring(ns.PlateQuickState("nameAlign"))))
					Placed(picked and name:GetJustifyH() == "LEFT" and nl, "Left picked off the dropdown: the name aligned left two seconds on")
					r:Shot("Quick: Left picked off the dropdown", { behind = panel })
					Pick("nameAlign", "center")
				end
				if hidden then Pick("nameOpacity", hidden) end
				if levelHidden then Click("levelBox") end
			end
			-- 9c. Name width (the user 2026-12-02: "max size of nameplate width ... like 80% of the width ... and it
			-- will ellipse if its too long"): each share at each alignment, the name's box that share of the bar
			-- you see (within 2) at its alignment's end; a long name cut short.
			if rowOf.nameWidth and ns.Studio.Shown(rowOf.nameWidth.prop, db, false) and copy.name then
				local name, seen = copy.name, bar.healthBar or bar
				local okW, barW = pcall(function() return ns.PlateSeenBarWidth and ns.PlateSeenBarWidth(plate) end)
				local sl, sr = Box(seen)
				-- (The bar's width from the game's numbers, what a real plate's name width goes by, against the
				-- preview's own: the same, or the shares come out off on real plates.)
				local own = sl and (sr - sl) / seen:GetEffectiveScale()
				r:Log(("  the bar's width from the game's numbers %s, the preview's own %s"):format(S(okW and barW), S(own)))
				Placed(okW and barW and own and math.abs(barW - own) <= 1, ("the bar's width from the game's numbers is the preview's (%s, %s)"):format(
					S(okW and barW), S(own)))
				for _, value in ipairs({ "p90", "p80", "p70", "p60" }) do
					local share = ({ p90 = 0.9, p80 = 0.8, p70 = 0.7, p60 = 0.6 })[value]
					for _, side in ipairs({ "left", "center", "right" }) do
						Pick("nameAlign", side)
						if Pick("nameWidth", value) then
							local nl, nr = Box(name)
							local bl, br = Box(seen)
							local wide = nl and bl and (nr - nl) / (br - bl)
							local ok
							-- (At its end, the game's own inset in from it: Name in bar's 4, the name's units.)
							local inset = (ns.PlateQuickState("nameIn") == "on" and 4 or 0) * name:GetEffectiveScale()
							if side == "left" then ok = nl and math.abs(nl - bl - inset) <= 2
							elseif side == "right" then ok = nr and math.abs(br - nr - inset) <= 2
							else ok = nl and math.abs((nl + nr) / 2 - (bl + br) / 2) <= 2 end
							r:Log(("    name width %s, %s: box %s..%s, the bar %s..%s, its share %s"):format(value, side, S(nl), S(nr),
								S(bl), S(br), S(wide)))
							Placed(wide and math.abs(wide - share) <= 0.03 and ok, ("Name width %s, %s: the name's box %s of the bar at its end"):format(
								value, side, S(wide)))
						end
					end
				end
				-- (A long name cut short, the game's "...".)
				local okL = pcall(name.SetText, name, "A Very Long Name To Cut Short Here")
				local okT, cut = pcall(name.IsTruncated, name)
				Placed(okL and okT and cut == true, "Name width 60%: a long name cut short")
				r:Shot("Quick: Name width 60%, a long name", { behind = panel })
				Pick("nameWidth", "full")
				Pick("nameAlign", "center")
				page.Redraw()
				r:Sleep(0.3)
			end
			-- 9d. Name opacity (was No name; the user 2026-12-02: "opacity would be good too. could combine that with
			-- no name"): each value's alpha on the preview's name, Hidden the override's.
			if rowOf.nameOpacity and copy.name then
				for _, value in ipairs({ "a75", "a50", "a25", "hidden", "shown" }) do
					if Pick("nameOpacity", value) then
						local want = ({ a75 = 0.75, a50 = 0.5, a25 = 0.25, hidden = 0, shown = 1 })[value]
						local seen = SeenAlpha(copy.name)
						-- (Its parentheses: StyleOverride returns nothing at all while the override's off.)
						r:Log(("    name opacity %s: alpha %s, the override %s"):format(value, S(seen), tostring((ns.StyleOverride("platePartName")))))
						Placed(math.abs(seen - want) <= 0.05, ("Name opacity %s: the preview's name at %s"):format(value, S(seen)))
						if value == "hidden" then
							r:Verdict(ns.StyleOverride("platePartName") == "hide", "Name opacity Hidden: the name's override hides it, as No name did")
						end
						if value == "a50" then r:Shot("Quick: Name opacity 50%", { behind = panel }) end
					end
				end
			end
			-- (9d2. Name size: its own step since 2026-12-02, 12 namesize, so a fix to it runs in seconds, not this
			-- whole step: the user, "why have we done this test 100 times".)
			-- 9e. Debuff numbers (the user 2026-12-02: "an option to hide debuff/cc numbers"): off, every debuff's and
			-- crowd control's countdown and stack count hidden on the preview; on again, back.
			if rowOf.auraNumbers and copy.AurasFrame then
				Want("debuffs")
				Want("crowd")
				page.Redraw()
				r:Sleep(0.5)
				local function Numbers()
					local shown, icons = 0, 0
					for _, list in ipairs({ copy.AurasFrame.DebuffListFrame, copy.AurasFrame.CrowdControlListFrame }) do
						for _, kid in ipairs({ list:GetChildren() }) do
							if kid:IsShown() and kid.Icon then
								icons = icons + 1
								local okF, font = pcall(function() return kid.Cooldown:GetCountdownFontString() end)
								if okF and font and font:IsShown() and (font:GetText() or "") ~= "" then shown = shown + 1 end
								local count = kid.CountFrame and kid.CountFrame.Count
								if count and count:IsShown() then shown = shown + 1 end
							end
						end
					end
					return shown, icons
				end
				local before, icons = Numbers()
				Click("auraNumbers")
				page.Redraw()
				r:Sleep(0.5)
				local after = Numbers()
				r:Log(("    debuff numbers: %d shown on %d icons with it on, %d with it off (%s)"):format(before, icons,
					after, tostring(ns.PlateQuickState("auraNumbers"))))
				Placed(icons > 0 and before > 0 and after == 0, ("Debuff numbers off: none shown (%d of %d icons' before)"):format(before, icons))
				r:Shot("Quick: Debuff numbers off", { behind = panel })
				Click("auraNumbers")
				page.Redraw()
				r:Sleep(0.5)
				local again = Numbers()
				Placed(again > 0, ("Debuff numbers on again: shown (%d)"):format(again))
			end
			-- 9f. Crowd control Center (the user 2026-12-02: "make it bigger and push the other debuffs to the side ...
			-- like xxXxx"): crowd control in the middle of the debuff row at 140%, half the debuffs each side, one row.
			if rowOf.crowd and copy.AurasFrame then
				Want("debuffs")
				Want("crowd")
				if Pick("crowd", "center") then
					page.Redraw()
					r:Sleep(0.5)
					local auras = copy.AurasFrame
					local function Icons(list)
						local out = {}
						for _, kid in ipairs({ list:GetChildren() }) do
							if kid:IsShown() and kid.Icon then
								-- (What's drawn, its picture; and the icon's own frame, the game's size since the
								-- q213b fix: only its insides grow.)
								local l, rt, b = Box(kid.Icon)
								local fl, fr = Box(kid)
								if l then out[#out + 1] = { l = l, r = rt, b = b, w = rt - l, frameW = fl and (fr - fl) } end
							end
						end
						table.sort(out, function(a, c) return a.l < c.l end)
						return out
					end
					local debuffIcons, crowdIcons = Icons(auras.DebuffListFrame), Icons(auras.CrowdControlListFrame)
					local cc = crowdIcons[1]
					local leftOf, rightOf, bottoms = 0, 0, true
					for _, d in ipairs(debuffIcons) do
						if cc and d.r <= cc.l + 0.5 then leftOf = leftOf + 1 end
						if cc and d.l >= cc.r - 0.5 then rightOf = rightOf + 1 end
						if cc and math.abs(d.b - cc.b) > 1 then bottoms = false end
					end
					local ratio = cc and debuffIcons[1] and cc.w / debuffIcons[1].w
					r:Log(("    crowd control center: %d debuffs, %d crowd control; %d left of it, %d right; its size %s of a debuff's"):format(
						#debuffIcons, #crowdIcons, leftOf, rightOf, S(ratio)))
					Placed(cc and ratio and math.abs(ratio - 1.4) <= 0.05, ("Crowd control Center: crowd control at 140%% (%s)"):format(S(ratio)))
					local frameRatio = cc and cc.frameW and debuffIcons[1] and debuffIcons[1].frameW and cc.frameW / debuffIcons[1].frameW
					Placed(frameRatio and math.abs(frameRatio - 1) <= 0.05, ("Crowd control Center: its frame the game's size, only what's drawn bigger (%s)"):format(S(frameRatio)))
					Placed(cc and leftOf == math.floor(#debuffIcons / 2) and rightOf == #debuffIcons - leftOf and bottoms,
						("Crowd control Center: %d debuffs left of it, %d right, one row"):format(leftOf, rightOf))
					r:Shot("Quick: crowd control in the middle of the debuffs", { behind = panel })
					Pick("crowd", "right")
					page.Redraw()
					r:Sleep(0.5)
					local back = Icons(auras.CrowdControlListFrame)[1]
					local backRatio = back and debuffIcons[1] and back.w / debuffIcons[1].w
					Placed(backRatio and math.abs(backRatio - 1) <= 0.05, ("Crowd control Right again: its own size (%s)"):format(S(backRatio)))
				end
			end
			-- 9g. Where the game's own options already hide a part, the row says so (the user 2026-12-02: "making sure
			-- ours dont overlap"): the game's Spell Target flag turned off for a moment, Cast's target's row reads
			-- "Game: off"; its own value back after.
			-- (In game only: offline the stand-in has no game settings registry.)
			if rowOf.castTarget and ns.PlateQuickGameOff and not ns.noRealLayout then
				local reg = _G.CVarCallbackRegistry
				local okR, was = pcall(function() return reg:GetCVarBitfieldIndex("nameplateCastBarDisplay", Enum.NamePlateCastBarDisplay.SpellTarget) end)
				if okR then
					pcall(function() reg:SetCVarBitfieldIndex("nameplateCastBarDisplay", Enum.NamePlateCastBarDisplay.SpellTarget, false) end)
					r:Sleep(0.3)
					local row = rowOf.castTarget.row
					if row then row:Update() end
					local tag = row and row.tag and row.tag:IsShown() and row.tag:GetText()
					r:Log(("    the game's Spell Target off: Game off reads %s, the row's tag %q"):format(tostring(ns.PlateQuickGameOff("castTarget")),
						tostring(tag)))
					r:Verdict(ns.PlateQuickGameOff("castTarget") and tag == ns.L["Game: off"], "Cast's target: the row says the game's option has it off")
					pcall(function() reg:SetCVarBitfieldIndex("nameplateCastBarDisplay", Enum.NamePlateCastBarDisplay.SpellTarget, was) end)
					if row then row:Update() end
				end
			end
			-- 10. Marker: Left (the game's), Top (over the name), Right (past the level box), Bottom (under
			-- the cast bar).
			if rowOf.marker and ns.Studio.Shown(rowOf.marker.prop, db, false) then
				Want("marker")
				page.Redraw()
				r:Sleep(0.3)
				local m = copy.RaidTargetFrame
				for _, side in ipairs({ "left", "above", "right", "below" }) do
					if Pick("marker", side) then
						local ml, mr, mb, mt = Box(m)
						local bl, br, bb, bt = Box(bar)
						local nl, nr, _, nt = nameBox()
						local _, lr = Box(copy.PlayerLevelDiffFrame)
						local _, _, cb = Box(cast)
						r:Log(("  marker %s: %s (bar %s, name %s)"):format(side, BoxText(m), BoxText(bar), BoxText(copy.name)))
						-- (Probe, run qb763: the marker stayed left on every side although each read back.)
						local HUNG_ON = { above = "name", right = "level", below = "cast" }
						if HUNG_ON[side] then Probe("marker", HUNG_ON[side], m) end
						local ok
						if side == "left" then ok = mr and bl and mr <= bl + 0.5 and math.abs(Mid(mb, mt) - Mid(bb, bt)) < 2
						elseif side == "above" then ok = mb and nt and mb >= nt - 0.5 and math.abs(Mid(ml, mr) - Mid(nl, nr)) < 2
						elseif side == "right" then ok = ml and lr and ml >= lr - 0.5 and ml > br
						else ok = mt and cb and mt <= cb + 0.5 end
						Placed(ok, "the marker on the " .. side .. " side")
						if side == "above" then r:Shot("Quick: the marker on top", { behind = panel }) end
					end
				end
			end
			-- 11. Crowd control: Right (the game's), Left, Top (over the name), Bottom (under the cast bar).
			-- Up on the preview first, as its moves are measured where it is.
			if rowOf.crowd and ns.Studio.Shown(rowOf.crowd.prop, db, false) then
				Want("crowd")
				page.Redraw()
				r:Sleep(0.3)
				local crowd = copy.AurasFrame and copy.AurasFrame.CrowdControlListFrame
				for _, side in ipairs({ "right", "left", "above", "below" }) do
					local picked = crowd and Pick("crowd", side)
					if crowd and not picked then
						-- (Probe, run qb763: Left and Top read Custom. Where it went, what was written, what
						-- it measures now.)
						local lay = db.plateLayoutData.all.parts.crowd or {}
						local again = {}
						for _, w in ipairs(ns.PlateQuickWrites("crowd", side) or {}) do again[#again + 1] = S(w[2]) end
						r:Log(("  PROBE crowd control %s: %s, its x %s y %s; measured again %s; anchors %s"):format(side,
							BoxText(crowd), S(lay.x), S(lay.y), table.concat(again, ","), Anchors(crowd)))
					end
					if picked then
						local cl, cr, cb, ct = Box(crowd)
						local bl, br, bb, bt = Box(bar)
						local nl, nr, _, nt = nameBox()
						local _, _, castB = Box(cast)
						local lay = db.plateLayoutData.all.parts.crowd or {}
						r:Log(("  crowd control %s: %s, its x %s y %s"):format(side, BoxText(crowd), S(lay.x), S(lay.y)))
						local ok
						if side == "right" then ok = cl and br and cl >= br - 0.5
						elseif side == "left" then ok = cr and bl and cr <= bl + 0.5 and math.abs(Mid(cb, ct) - Mid(bb, bt)) < 2
						elseif side == "above" then ok = cb and nt and cb >= nt - 0.5 and cb <= nt + 4 and math.abs(Mid(cl, cr) - Mid(nl, nr)) < 2
						else ok = ct and castB and ct <= castB + 0.5 and math.abs(Mid(cl, cr) - Mid(bl, br)) < 2 end
						Placed(ok, "crowd control on the " .. side .. " side")
						if side == "left" then r:Shot("Quick: crowd control on the left", { behind = panel }) end
					end
				end
			end
			-- 11a. Buffs (the user 2026-12-02: "add buffs to the quick parts page ... as well as add a dropdown option
			-- to hide"): Left (the game's), Top (over the name), Right (past the level box), Bottom (under the cast bar),
			-- Hidden (the Style hub's override, as Debuffs only was). Up on the preview first.
			local buffs = copy.AurasFrame and copy.AurasFrame.BuffListFrame
			if rowOf.buffs and buffs and ns.Studio.Shown(rowOf.buffs.prop, db, false) then
				Want("buffs")
				page.Redraw()
				r:Sleep(0.3)
				for _, side in ipairs({ "left", "above", "right", "below" }) do
					if Pick("buffs", side) then
						local fl, fr, fb, ft = Box(buffs)
						local _, br = Box(bar)
						local nl, nr, _, nt = nameBox()
						local _, lr = Box(copy.PlayerLevelDiffFrame)
						local _, _, castB = Box(cast)
						r:Log(("  buffs %s: %s (bar %s, name %s)"):format(side, BoxText(buffs), BoxText(bar), BoxText(copy.name)))
						local ok
						if side == "left" then ok = fl ~= nil -- (the game's own place: logged, shot)
						elseif side == "above" then ok = fb and nt and fb >= nt - 0.5 and math.abs(Mid(fl, fr) - Mid(nl, nr)) < 2
						elseif side == "right" then ok = fl and lr and fl >= lr - 0.5 and fl > br
						else ok = ft and castB and ft <= castB + 0.5 end
						Placed(ok, "buffs on the " .. side .. " side")
						if side == "above" then r:Shot("Quick: buffs on top", { behind = panel }) end
					end
				end
				Pick("buffs", "left")
			end
			-- 11c. Hidden on Buffs, Debuffs and Marker (the user 2026-12-02): each the Style hub's override for its
			-- part, the preview's part gone (by alpha, as the level box), then the game's choice back.
			for _, each in ipairs({ { "buffs", "platePartBuffs", buffs, "left" },
				{ "debuffSide", "platePartDebuffs", copy.AurasFrame and copy.AurasFrame.DebuffListFrame, "left" },
				{ "marker", "platePartRaidMarker", copy.RaidTargetFrame, "left" } }) do
				local id, over, region, back = each[1], each[2], each[3], each[4]
				if rowOf[id] and ns.Studio.Shown(rowOf[id].prop, db, false) and Pick(id, "hidden") then
					r:Verdict(ns.StyleOverride(over) == "hide", ("%s Hidden: the %s override hides it"):format(id, over))
					Placed(region and (not region:IsVisible() or SeenAlpha(region) < 0.01), ("%s Hidden: gone from the preview"):format(id))
					if id == "buffs" then r:Shot("Quick: buffs hidden", { behind = panel }) end
					Pick(id, back)
					r:Verdict(ns.StyleOverride(over) ~= "hide", ("%s back to %s: its override let go"):format(id, back))
				end
			end
			-- 11b. Spell name and Spell icon (the user 2026-12-01: lists of Default, In bar, Hidden, in place of
			-- Spell in bar, Icon in bar, No spell icon and No spell name; Icon in bar had hidden Spell in bar
			-- and left a gap between the health bar and the cast bar). The cast bar shown for the shots.
			if rowOf.spellIcon and rowOf.spellName and cast and cast.Icon and cast.Text then
				local castHidden = ns.PlateQuickState("noCastBar") == "on"
				if castHidden then Click("noCastBar") end
				Pick("spellIcon", "default")
				Pick("spellName", "default")
				local k = copy:GetEffectiveScale()
				local function Gap()
					local _, _, bb = Box(bar)
					local _, _, _, ct = Box(cast)
					return bb and ct and (bb - ct) / k
				end
				local gap0 = Gap()
				r:Log("  the game's gap between the health bar and the cast bar: " .. S(gap0))
				-- The spell name's letters (not its box), bottom and top, as Box gives them: by its JustifyV.
				local function Letters()
					local _, _, tb, tt = Box(cast.Text)
					local okH, h = pcall(function() return cast.Text:GetStringHeight() * cast.Text:GetEffectiveScale() end)
					if not (tb and okH and type(h) == "number") then return nil end
					local v = cast.Text:GetJustifyV()
					if v == "TOP" then return tt - h, tt elseif v == "BOTTOM" then return tb, tb + h end
					return Mid(tb, tt) - h / 2, Mid(tb, tt) + h / 2
				end
				-- (The user 2026-12-02, two shots: on the bar's middle the name reached up over the health bar.)
				-- On the bar's bottom: letters shorter than the bar, their bottom on its bottom; taller, their top on
				-- its top. Either way never over the bar's top, so never up over the health bar.
				local function OnBottom(what)
					local lb, lt = Letters()
					local _, _, cb, ct = Box(cast)
					r:Log(("  %s: letters %s to %s, cast bar %s to %s, spell name y %s"):format(what, S(lb), S(lt), S(cb), S(ct),
						S(db.plateLayoutData.all.parts.castText and db.plateLayoutData.all.parts.castText.y)))
					if not (lb and cb) then return false end
					if lt - lb <= ct - cb then return math.abs(lb - cb) < 1 and lt <= ct + 0.5 end
					return math.abs(lt - ct) < 1
				end
				-- The spell name in the bar (the icon the game's): moved up onto the bar's bottom.
				if Pick("spellName", "inbar") then
					local tl = Box(cast.Text)
					local cl, cr = Box(cast)
					r:Log(("  spell name %s, cast bar %s"):format(BoxText(cast.Text), BoxText(cast)))
					Placed(tl and cl and tl >= cl - 0.5 and tl < cr and OnBottom("Spell name In bar"),
						"Spell name In bar: inside the cast bar, on its bottom")
					r:Shot("Quick: the spell name in the bar", { behind = panel })
				end
				-- Then the icon in the bar, as the user did: the name stays In bar (on the bar's bottom), the icon
				-- in the bar's left end as tall as it, and no gap but the game's under the health bar.
				if Pick("spellIcon", "inbar") then
					local lay = db.plateLayoutData.all.parts
					r:Verdict(ns.PlateQuickState("spellName") == "inbar",
						("Spell name still In bar: %s, y %s"):format(tostring(ns.PlateQuickState("spellName")),
						S(lay.castText and lay.castText.y)))
					local il, ir, ib, it = Box(cast.Icon)
					local cl, cr, cb, ct = Box(cast)
					local _, _, tb = Box(cast.Text)
					local gap = Gap()
					r:Log(("  icon %s, cast bar %s, spell name %s; icon scale %s, cast bar y %s, health bar y %s; gap %s (the game's %s)"):format(
						BoxText(cast.Icon), BoxText(cast), BoxText(cast.Text), S(lay.castIcon and lay.castIcon.scale),
						S(lay.cast and lay.cast.y), S(lay.health and lay.health.y), S(gap), S(gap0)))
					Placed(il and cl and il >= cl - 0.5 and ir <= cr and math.abs(Mid(ib, it) - Mid(cb, ct)) < 1.5,
						"Spell icon In bar: inside the cast bar's left end, on its middle")
					Placed(it and ct and math.abs((it - ib) - (ct - cb)) < 1.5, "Spell icon In bar: as tall as the cast bar (within 1.5)")
					Placed(tb and OnBottom("icon In bar"), "the spell name in the bar too, on its bottom")
					-- Picked again: measured from where it is. (Run q2dba: the first pick again moved it -2.50 to
					-- -2.80, 0.15 px on screen: Spell icon In bar works its move out from the game's heights, a pick
					-- measures the preview. So the first may settle it by under half a pixel; after that, no move.)
					local y0 = lay.castText and lay.castText.y
					Pick("spellName", "inbar")
					local y1 = lay.castText and lay.castText.y
					Pick("spellName", "inbar")
					local y2 = lay.castText and lay.castText.y
					-- (Run q139a: -2.50, -2.80, -2.10, measured again each time; kept now when on the bottom already.)
					Placed(y0 == y1 and y1 == y2 and OnBottom("Spell name In bar picked again twice"),
						("Spell name In bar picked again twice: no move (y %s, %s, %s)"):format(S(y0), S(y1), S(y2)))
					Placed(gap and gap0 and math.abs(gap - gap0) <= 1.5, ("no gap but the game's under the health bar: %s (the game's %s)"):format(
						S(gap), S(gap0)))
					local nameOpts = rowOf.spellName.prop.options
					nameOpts = type(nameOpts) == "function" and nameOpts() or nameOpts or {}
					local ids = {}
					for _, o in ipairs(nameOpts) do ids[#ids + 1] = o[1] end
					r:Verdict(table.concat(ids, ",") == "inbar,hidden", "Spell name offers In bar and Hidden then: " .. table.concat(ids, ","))
					r:Shot("Quick: the spell icon and name in the bar", { behind = panel })
				end
				-- Hidden, each: Cast Bars' Icon and Spell name off (hidden by their alpha).
				if Pick("spellIcon", "hidden") then
					r:Verdict(db.plateCastIcon == false, "Spell icon Hidden: Cast Bars' Icon off")
					Placed(not cast.Icon:IsVisible() or cast.Icon:GetAlpha() == 0, "the preview's spell icon hidden")
				end
				if Pick("spellName", "hidden") then
					r:Verdict(db.plateCastText == false, "Spell name Hidden: Cast Bars' spell name off")
					Placed(not cast.Text:IsVisible() or cast.Text:GetAlpha() == 0, "the preview's spell name hidden")
					r:Shot("Quick: spell icon and name hidden", { behind = panel })
				end
				-- Back to both in the bar for Cast bar height below.
				Pick("spellName", "default")
				Pick("spellIcon", "inbar")
				if castHidden then Click("noCastBar") end
			end
			-- 12. Size: Small, Medium (the game's), Large, Larger: the cast bar's height grows in that order;
			-- the preview's health bar stays the game's (the user 2026-12-01: sized, the preview broke), each
			-- choice's width in pixels in its name instead.
			-- (Width and Height since 2026-12-02, the user: "size could use width and height?". Width's steps here,
			-- Height's below, with your target's real plate as tall as it says on Forever, where it's new.)
			if rowOf.width then
				local seen = {}
				local NAMES = { p100 = "medium", p80 = "small", p120 = "large", p140 = "larger" }
				for _, step in ipairs({ "p100", "p80", "p120", "p140" }) do
					local value = NAMES[step]
					if Pick("width", step) then
						local bl, br, bb, bt = Box(bar)
						local _, _, cb, ct = Box(cast)
						-- (In the plate's own units: the preview fits a bigger plate to its stage, run qf62a.)
						local k = copy:GetEffectiveScale()
						seen[value] = { w = bl and (br - bl) / k, h = bt and (bt - bb) / k, c = ct and (ct - cb) / k,
							gap = bb and ct and (bb - ct) / k }
						r:Log(("  size %s: health bar %s x %s, cast bar %s tall"):format(value, S(seen[value].w), S(seen[value].h), S(seen[value].c)))
						-- (Probe, the user 2026-12-01 "the size changes of the previewer just kind of break": at
						-- Larger the plate went to the stage's top and the cast bar far under it, runs qb763 and
						-- qf4b8. Where each sits, the cast bar's anchors, the stage's shift and scale.)
						local holder = page.holder
						r:Log(("  PROBE size %s: bar %s; cast bar %s, anchors %s; cast bars' holder %s; plate %s; stage %s, shift %s, scale %s, lift %s"):format(
							value, BoxText(bar), BoxText(cast), Anchors(cast), BoxText(copy.CastBarsContainer), BoxText(copy),
							BoxText(holder), S(holder and holder.gameShift), S(holder and holder.gameScale), S(holder and holder.debuffLift)))
					end
				end
				-- (Size leaves the cast bar's height to Cast bar height, the user 2026-12-01.)
				local castSame = seen.small and seen.larger and seen.small.c and math.abs(seen.small.c - seen.larger.c) < 0.5
				Placed(castSame, "Width: the cast bar's height left as it is")
				-- (Within 2%: read off screen pixels at the preview's scale, run qf4b8 208.3 to 207.0.)
				local same = seen.small and seen.larger and seen.small.w and math.abs(seen.small.w - seen.larger.w) <= seen.small.w * 0.02
				Placed(same, "Width: the preview's health bar the game's width at each step")
				-- Each list's choices with the bar's pixels, growing; 100%'s the preview's own bar.
				local function Choices(sw, ownSize)
					local opts = rowOf[sw].prop.options
					opts = type(opts) == "function" and opts() or opts or {}
					local texts, sizes = {}, {}
					for _, o in ipairs(opts) do
						texts[#texts + 1] = tostring(o[2])
						sizes[#sizes + 1] = tonumber(tostring(o[2]):match("%((%d+) px%)"))
					end
					r:Log(("  %s's choices: %s"):format(sw, table.concat(texts, ", ")))
					local grows = #sizes == 4
					for i = 2, #sizes do grows = grows and sizes[i] and sizes[i - 1] and sizes[i] > sizes[i - 1] end
					r:Verdict(grows, sw .. "'s choices name their pixels, growing: " .. table.concat(texts, ", "))
					local hundred = sizes[2]
					r:Verdict(hundred and ownSize and math.abs(hundred - ownSize) <= math.max(1, ownSize * 0.02),
						("%s's 100%% (%s px) is the preview's bar (%s)"):format(sw, tostring(hundred), S(ownSize)))
				end
				if (ns.plateSizes or {}).width then Choices("width", seen.medium and seen.medium.w) end
				r:Shot("Quick: everything on, Width 140%", { behind = panel })
				Pick("width", "p100")
				-- Height: the preview's bar the game's height at each step (as Width's), the choices in pixels, and
				-- your target's real plate (if you have one) that much taller: its health bar container, the one the
				-- size goes by (PlateParts.lua's ApplySize), read plain where its place can't be.
				if rowOf.height and (ns.plateSizes or {}).height then
					local tall = {}
					-- (A target with a plate, out of a fight: asked for if there's none, run qd774 had none then.)
					if not (UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")) and not ns.noRealLayout then
						AskThenHandsOff(r, "Target anything with a nameplate, out of a fight, for the Height check.", {
							check = function()
								return not InCombatLockdown() and UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target") and "target"
							end, buttons = { "Leave it out" } })
					end
					local target = C_NamePlate.GetNamePlateForUnit("target")
					local realBar = target and target.UnitFrame and target.UnitFrame.HealthBarsContainer
					local function RealHeight()
						if not realBar then return nil end
						local ok, h = pcall(realBar.GetHeight, realBar)
						return ok and type(h) == "number" and h or nil
					end
					local realOwn
					for _, step in ipairs({ "p100", "p75", "p125", "p150" }) do
						if Pick("height", step) then
							local _, _, bb, bt = Box(bar)
							local k = copy:GetEffectiveScale()
							tall[step] = bb and (bt - bb) / k
							-- (The real plate eases to its size: a second to get there.)
							r:Sleep(1)
							local real = RealHeight()
							if step == "p100" then realOwn = real end
							r:Log(("  height %s: the preview's health bar %s tall, your target's plate's %s"):format(step, S(tall[step]), S(real)))
							local times = ({ p75 = 0.75, p125 = 1.25, p150 = 1.5 })[step]
							if times and realOwn and real then
								Placed(math.abs(real - realOwn * times) <= 0.5, ("Height %s: your target's plate's bar %s tall, %s times its own %s"):format(
									step, S(real), S(times), S(realOwn)))
							end
						end
					end
					if not realBar then r:Log("  no target's plate: the real plate's height check left out") end
					local sameH = tall.p75 and tall.p150 and math.abs(tall.p75 - tall.p150) <= math.max(0.5, tall.p75 * 0.02)
					Placed(sameH, "Height: the preview's health bar the game's height at each step")
					Choices("height", tall.p100)
					r:Shot("Quick: Height 150%", { behind = panel })
					Pick("height", "p100")
				end
			end
			-- 13. Cast bar height (the user 2026-12-01): the game's, 1/3, 1/2, 3/4, 7/8 of the health bar's
			-- height, measured; with Icon in bar on, the cast bar's gap under the health bar the same
			-- at each (run q4c8f: Icon in bar's move counted again each time Cast Bars sized the bar).
			if rowOf.castHeight and cast then
				local SHARES = { game = false, third = 1 / 3, half = 1 / 2, threeQuarters = 3 / 4, sevenEighths = 7 / 8 }
				r:Log("  Spell icon: " .. tostring(ns.PlateQuickState("spellIcon")))
				local gaps, steady, firstGap = {}, true, nil
				for _, value in ipairs({ "game", "third", "half", "threeQuarters", "sevenEighths", "game" }) do
					local picked = Pick("castHeight", value)
					-- (Probe, run qa493: 3/4 and 7/8 read Custom, and the gap grew by 4.6 after them.)
					local again = {}
					for _, w in ipairs(ns.PlateQuickWrites("castHeight", value) or {}) do again[#again + 1] = S(w[2]) end
					r:Log(("  PROBE cast bar height %s: Height %s, measured again %s; cast bar %s, anchors %s; icon %s, anchors %s"):format(
						value, S(db.plateCastHeight), table.concat(again, ","), BoxText(cast), Anchors(cast),
						BoxText(cast.Icon), Anchors(cast.Icon)))
					if picked then
						local _, _, bb, bt = Box(bar)
						local _, _, cb, ct = Box(cast)
						local _, _, ib, it = Box(cast.Icon)
						local k = copy:GetEffectiveScale()
						local share = bt and ct and (ct - cb) / (bt - bb)
						local gap = bb and ct and (bb - ct) / k
						r:Log(("  cast bar height %s: cast bar %s tall, health bar %s, share %s, icon %s tall; Height %s; gap %s"):format(
							value, S(ct and (ct - cb) / k), S(bt and (bt - bb) / k), S(share), S(it and (it - ib) / k),
							S(db.plateCastHeight), S(gap)))
						-- (Icon in bar on: its icon scaled with the bar, run q7279 had it stay 7.29 tall. Within
						-- 15%: the bar doesn't grow quite in proportion, run q253b's 3/4 had 10.94 to 12.76.)
						if ns.PlateQuickState("spellIcon") == "inbar" then
							Placed(it and ct and math.abs((it - ib) - (ct - cb)) <= (ct - cb) * 0.15,
								("Cast bar height %s: the icon as tall as the cast bar (%s, %s)"):format(value,
								S(it and (it - ib) / k), S(ct and (ct - cb) / k)))
							-- (The spell name kept on the bar's bottom at each height, the user 2026-12-02: its letters'
							-- bottom on the bar's, or their top on its top when taller; never over the bar's top.)
							local _, _, tb, tt = Box(cast.Text)
							local okH, h = pcall(function() return cast.Text:GetStringHeight() * cast.Text:GetEffectiveScale() end)
							if tb and okH and type(h) == "number" and cast.Text:GetAlpha() > 0 then
								local v = cast.Text:GetJustifyV()
								local lb = v == "TOP" and tt - h or v == "BOTTOM" and tb or Mid(tb, tt) - h / 2
								local lt = lb + h
								local fits = h <= ct - cb
								Placed(fits and math.abs(lb - cb) < 1 and lt <= ct + 0.5 or not fits and math.abs(lt - ct) < 1,
									("Cast bar height %s: the spell name on the bar's bottom (letters %s to %s, bar %s to %s, y %s)"):format(
									value, S(lb), S(lt), S(cb), S(ct), S(db.plateLayoutData.all.parts.castText
									and db.plateLayoutData.all.parts.castText.y)))
							end
						end
						if SHARES[value] then
							Placed(share and math.abs(share - SHARES[value]) <= 0.06,
								("Cast bar height %s: the cast bar %s of the health bar"):format(value, S(share)))
						end
						gaps[#gaps + 1] = value .. " " .. S(gap)
						firstGap = firstGap or gap
						if not (gap and firstGap and math.abs(gap - firstGap) <= 1.5) then steady = false end
					end
				end
				Placed(steady, "the cast bar's gap under the health bar the same at each height: " .. table.concat(gaps, ", "))
			end
			-- 13a. Probe (the user 2026-12-01, a shot: "cast bar height placement does not make the icon and
			-- text look good"; Spell icon Default, the bar grown over the icon and the spell name). Each
			-- height with the icon and name the game's: where the bar, icon and name sit, the bar's anchors.
			if rowOf.castHeight and rowOf.spellIcon and cast and cast.Icon and cast.Text then
				local castHidden = ns.PlateQuickState("noCastBar") == "on"
				if castHidden then Click("noCastBar") end
				Pick("spellIcon", "default")
				Pick("spellName", "default")
				local top0, under0
				for _, value in ipairs({ "game", "third", "half", "threeQuarters", "sevenEighths" }) do
					Pick("castHeight", value)
					local _, _, cb, ct = Box(cast)
					local _, _, _, it = Box(cast.Icon)
					local _, _, hb = Box(bar)
					local under = hb and ct and hb - ct
					top0, under0 = top0 or ct, under0 or under
					-- (Run q2d2d: at 3/4 and 7/8 its top stood 3.7 and 5.3 over the game's on screen. Whether the bar
					-- grew up or the preview moved wasn't known: the gap under the health bar read too. The rule is
					-- the gap: it mustn't grow into the health bar.)
					r:Log(("    cast bar %s: its top %s (the game's %s), under the health bar by %s (the game's %s)"):format(value,
						S(ct), S(top0), S(under), S(under0)))
					-- (Probe, run q0816: moving its middle down with the icon changed nothing, to the hundredth. What
					-- holds it here: its anchors and the icon's, Cast Bars' Height and the spell icon's state.)
					r:Log(("    PROBE cast bar %s: Height %s, Spell icon %s; bar %s; icon %s"):format(value, S(db.plateCastHeight),
						tostring(ns.PlateQuickState("spellIcon")), Anchors(cast), Anchors(cast.Icon)))
					-- (Cast Bars moves the icon down with the bar's bottom now: PlateCastStyle.lua's MoveIcon.)
					Placed(cb and it and cb >= it - 0.5, ("cast bar %s, the icon the game's: the bar's bottom on the icon's top, not over it (%s, %s)"):format(
						value, S(cb), S(it)))
					Placed(under and under0 and under >= under0 - 1, ("cast bar %s: not grown into the health bar (the gap under it %s, the game's %s)"):format(
						value, S(under), S(under0)))
					r:Log(("  PROBE icon default, height %s (Height %s): health bar %s; cast bar %s, anchors %s; icon %s, anchors %s; name %s"):format(
						value, S(db.plateCastHeight), BoxText(bar), BoxText(cast), Anchors(cast), BoxText(cast.Icon),
						Anchors(cast.Icon), BoxText(cast.Text)))
					if value == "sevenEighths" then r:Shot("Quick: cast bar 7/8, the icon the game's", { behind = panel }) end
				end
				Pick("castHeight", "game")
				if castHidden then Click("noCastBar") end
			end
			-- 13b. A list reading Custom (the user 2026-12-01, a screenshot: "Custo" cut off past the reset x):
			-- Cast bar height set by hand to no share; its tag shown whole, before the reset x, on the panel.
			-- Every other list row: room for the tag after its dropdown.
			if rowOf.castHeight and rowOf.castHeight.row then
				local row = rowOf.castHeight.row
				editor:Pick(rowOf.castHeight.part.id)
				r:Sleep(0.2)
				r:Set("plateCastHeight", 1.37)
				if ns.Studio.Notify then ns.Studio.Notify() end
				row:Update()
				r:Sleep(0.3)
				local text = row.control and row.control.text
				local state = ns.PlateQuickState("castHeight")
				local okT, cut = pcall(function() return text:IsTruncated() end)
				r:Log(("  Custom in the list's box: state %s, its text %q, cut %s"):format(tostring(state),
					tostring(text and text:GetText()), tostring(okT and cut)))
				r:Verdict(state == "custom" and text and text:GetText() == ns.L["Custom"], "Cast bar height by hand: its box says Custom")
				Placed(okT and not cut, "Cast bar height's Custom shown whole in its box")
				r:Shot("Quick: Cast bar height reading Custom", { behind = panel })
				r:Set("plateCastHeight", 1)
				row:Update()
				-- Every list's box shows its value whole (the user 2026-12-01: "Medium (20..." cut off), Size
				-- at each of its values.
				for _, sw in ipairs(SW) do
					local each = sw.choices and rowOf[sw.id]
					if each then
						editor:Pick(each.part.id)
						r:Sleep(0.2)
					end
					if each and each.row and each.row.control and each.row:IsShown() then
						for _, choice in ipairs(sw.measure and sw.choices or { false }) do
							if choice then Pick(sw.id, choice[1]) end
							each.row:Update()
							local text = each.row.control.text
							local okC, cut = pcall(function() return text:IsTruncated() end)
							Placed(okC and not cut, ("%s: its box shows %q whole"):format(sw.id, tostring(text:GetText())))
						end
					end
				end
				Pick("width", "p100")
				Pick("height", "p100")
			end
			-- Every switch on at once: no two undo each other (the lists left as picked).
			local allOn = {}
			for _, sw in ipairs(SW) do
				if not sw.choices and rowOf[sw.id] and ns.Studio.Shown(rowOf[sw.id].prop, db, false)
					and ns.PlateQuickState(sw.id) ~= "on" then
					allOn[#allOn + 1] = sw.id
				end
			end
			r:Verdict(#allOn == 0, "every switch still on with the rest on" .. (#allOn > 0 and (": not " .. table.concat(allOn, ", ")) or ""))
			-- Your target's real plate with everything on, if you have one (nothing waited for).
			local live = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
			-- (Not in a fight: closing the settings there is blocked, "Interface action failed", run qd774.)
			if live and InCombatLockdown() then
				AskThenHandsOff(r, "Leave the fight first (for the shot of your target's plate).", { check = function()
					return not InCombatLockdown() and "out" end })
				live = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
			end
			if live then
				if _G.SettingsPanel then pcall(HideUIPanel, _G.SettingsPanel) end
				r:Sleep(0.8)
				r:Shot("your target's plate with every Quick switch on", nil) -- (no panel: it covered the plate, run qb095)
				pcall(ns.OpenOptions, "Nameplate Quick")
				r:Sleep(1)
			else
				r:Skip("no target with a plate: the real plate not shot (nothing waited for)")
			end
			-- Every switch off again: each reads Off, its settings back.
			for _, sw in ipairs(SW) do
				if sw.choices then
					-- (A list back to the game's value.)
					if rowOf[sw.id] and ns.Studio.Shown(rowOf[sw.id].prop, db, false) then
						local first = sw.default or sw.choices[1][1]
						Pick(sw.id, first)
					end
				elseif rowOf[sw.id] and ns.Studio.Shown(rowOf[sw.id].prop, db, false) then
					Click(sw.id)
					local state = ns.PlateQuickState(sw.id)
					-- (A measured switch with nothing to change (the cast bar already the health bar's width):
					-- its On and Off write the same, so it reads On either way.)
					local same = true
					local onW, offW = ns.PlateQuickWrites(sw.id, true), ns.PlateQuickWrites(sw.id, false)
					for i, w in ipairs(offW) do if not (onW[i] and onW[i][2] == w[2]) then same = false end end
					if state ~= "off" and same then
						r:Log("  " .. sw.label .. ": nothing to change on this plate (On and Off write the same)")
					else
						r:Verdict(state == "off", sw.label .. ": clicked off, reads " .. tostring(state))
					end
				end
			end
			local lay = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts or {}
			local left = {}
			for key, part in pairs(lay) do for field in pairs(part) do left[#left + 1] = key .. "." .. field end end
			r:Verdict(#left == 0, "every layout part back to the game's" .. (#left > 0 and (": " .. table.concat(left, ", ")) or ""))
			-- (What the Cast Bars switches hid, back: by alpha, as Cast Bars hides them.)
			page.Redraw()
			r:Sleep(0.3)
			if cast and cast.Text and cast.Icon then
				Placed(cast.Text:GetAlpha() > 0 and cast.Icon:GetAlpha() > 0, "the spell name and icon back")
			end
			r:Shot("Quick tab, every switch off again", { behind = panel })
			-- Every Nameplate tab's preview with the same guides (the user 2026-12-02: "lets standardize the guide
			-- ... they all should have the button and it should show the lines / width"): Default, Quick, Layout
			-- and Cast Bars opened in turn, each its Guides button (Layout's own), the Unit's middle lines (Layout's
			-- own) and the width under the plate; then off on one, off on all; on again. (Smart's previews are in
			-- its rows' drawers, opened one at a time: not here.)
			local TABS = { "Nameplate Style", "Nameplate Quick", "Nameplate Layout", "Cast Bar Style" }
			local function Shown(holder)
				local ok, v = pcall(holder.IsVisible, holder)
				return ok and v
			end
			local function OnPage()
				for _, holder in ipairs(ns.PlateGuideHolders and ns.PlateGuideHolders() or {}) do
					if Shown(holder) and holder.guides then return holder end
				end
			end
			local seenHolders = {}
			for _, name in ipairs(TABS) do
				if name ~= "Nameplate Layout" or not ns.isRetail then
					pcall(ns.OpenOptions, name)
					r:Sleep(1.5)
					local holder = OnPage()
					local g = holder and holder.guides
					local button = g and (g.button or (holder.ownGuides and ns.plateLayoutPage and ns.plateLayoutPage.controls
						and ns.plateLayoutPage.controls[2] and ns.plateLayoutPage.controls[2][1]))
					local unit = g and (holder.ownGuides or (g.down:IsVisible() and g.name:IsVisible()))
					local width = g and g.line:IsVisible() and g.text:IsVisible()
					r:Log(("  %s: a preview with guides %s, its button %s, the Unit's middle %s, the width %q"):format(name, tostring(holder ~= nil),
						tostring(button and button:IsVisible()), tostring(unit), tostring(g and g.text:GetText())))
					if not ns.noRealLayout then
						r:Verdict(holder ~= nil and button ~= nil and button:IsVisible() and unit and width,
							name .. ": the Guides button, the Unit's middle lines and the width")
					end
					if holder then seenHolders[#seenHolders + 1] = holder end
					r:Shot(name .. ": its preview's guides", { behind = _G.SettingsPanel })
				end
			end
			-- Off on one tab: off on every one; on again.
			if ns.PlateGuidesSet and #seenHolders > 0 then
				ns.PlateGuidesSet(false)
				r:Sleep(0.3)
				local stillOn = 0
				for _, holder in ipairs(seenHolders) do
					local g = holder.guides
					if g and (g.line:IsShown() or g.down:IsShown()) then stillOn = stillOn + 1 end
				end
				r:Verdict(stillOn == 0, "Guides off: off on every tab's preview (" .. stillOn .. " still on)")
				r:Sleep(0.3)
			end
			-- The Preview list's picks on every tab (the user 2026-12-02: "going from one tab to another does not
			-- keep any preview values i selected from the dropdown"): Neutral, your target and debuffs picked as the
			-- list's clicks pick them on Quick, then each other tab's preview shows the same.
			pcall(ns.OpenOptions, "Nameplate Quick")
			r:Sleep(1)
			local from = OnPage()
			if from and from.PickFromList and from.ToggleState then
				local before = from.sample
				from.PickFromList(2)
				local states = ns.PlatePreviewStates(from)
				local turned = {}
				for _, key in ipairs({ "target", "debuffs" }) do
					if not states[key] then
						from.ToggleState(key)
						turned[#turned + 1] = key
					end
				end
				r:Sleep(0.3)
				for _, name in ipairs(TABS) do
					if name ~= "Nameplate Quick" and (name ~= "Nameplate Layout" or not ns.isRetail) then
						pcall(ns.OpenOptions, name)
						r:Sleep(1)
						local holder = OnPage()
						local on = holder and ns.PlatePreviewStates(holder) or {}
						local unitOk = holder and (holder.hideUnits or holder.sample == 2)
						r:Log(("  %s's preview: unit %s%s, target %s, debuffs %s"):format(name, tostring(holder and holder.sample),
							holder and holder.hideUnits and " (its own: one kind's layout)" or "", tostring(on.target), tostring(on.debuffs)))
						r:Verdict(holder ~= nil and unitOk and on.target and on.debuffs and true or false,
							name .. ": the Preview list's picks from the Quick tab kept (Neutral, Target, Debuffs)")
						if name == "Nameplate Style" then r:Shot("Nameplate Style: Quick's Preview picks kept", { behind = _G.SettingsPanel }) end
					end
				end
				-- (Back as it was, picked as the list does.)
				pcall(ns.OpenOptions, "Nameplate Quick")
				r:Sleep(1)
				from = OnPage() or from
				for _, key in ipairs(turned) do from.ToggleState(key) end
				from.PickFromList(before or 1)
			else
				r:Skip("no Preview list to pick from on the Quick tab")
			end
			pcall(ns.OpenOptions, "Nameplate Quick")
			r:Sleep(1)
		end },
		-- Quick's Themes tab (the user 2026-12-03): first of the sub-tabs; your own settings read Cinematic,
		-- not edited (the theme was made from them); The game's picked puts every switch to its default, not
		-- edited; Cinematic picked, every switch as it says (the measured ones on the game's plate) and not
		-- edited; one switch changed reads "Cinematic (edited)" with Reset theme shown, which puts it back.
		-- Everything it touches set aside first: the kit puts your settings back.
		{ key = "quickthemes", title = "Quick's Themes tab: The game's and Cinematic picked, edited, Reset theme", handsOff = true,
			run = function(r)
			if not (ns.OpenOptions and ns.CreatePlateQuickPage and ns.PlateQuickThemeNow) then return r:Skip(NoStyle()) end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() and "out" end })
			end
			local db = ns.GetDB()
			local SW = ns.PLATE_QUICK_SWITCHES
			local function Copy(t)
				if type(t) ~= "table" then return t end
				local out = {}
				for k, v in pairs(t) do out[k] = Copy(v) end
				return out
			end
			-- (Set aside as they are: every setting a switch or a theme writes.)
			r:Set("plateLayoutData", Copy(db.plateLayoutData))
			for _, key in ipairs({ "plateLayout", "plateQuickTheme", "plateCastHeight", "plateCastIconSize", "plateCastTextSize" }) do
				r:Set(key, db[key])
			end
			for _, sw in ipairs(SW) do
				local lines = {}
				for _, line in ipairs(sw.on or {}) do lines[#lines + 1] = line end
				for _, line in ipairs(sw.retailOn or {}) do lines[#lines + 1] = line end
				for _, choice in ipairs(sw.choices or {}) do for _, line in ipairs(choice[3]) do lines[#lines + 1] = line end end
				for _, line in ipairs(lines) do if type(line[1]) == "string" then r:Set(line[1], db[line[1]]) end end
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Sleep(0.5)
			pcall(ns.OpenOptions, "Nameplate Quick")
			local openedAt = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function()
				local made = ns.plateQuickPage
				if made and made.canvas:IsVisible() and made.holder and made.holder.gamePlate
					and made.holder.gamePlate.gameCopy then return "up" end
				if GetTime() - openedAt > 15 then return "timeout" end
			end })
			r:Sleep(1)
			local page = ns.plateQuickPage
			local panel = _G.SettingsPanel
			local copy = page and page.holder and page.holder.gamePlate and page.holder.gamePlate.gameCopy
			if ns.isRetail and not copy then return r:Skip("retail: no game plate on the preview") end
			r:Verdict(copy ~= nil, "the Quick tab's preview up with the game's plate")
			if not copy then return end
			local f = ns.Studio.frames.platequick
			local editor = page.editor
			r:Verdict(f.parts[1] and f.parts[1].id == "themes", "Themes first of the sub-tabs: " .. tostring(f.parts[1] and f.parts[1].label))
			local themesPart, themeProp, resetProp = f.parts[1], nil, nil
			for _, group in ipairs(themesPart.groups) do
				for _, prop in ipairs(group.props) do
					if prop.kind == "drop" then themeProp = prop elseif prop.kind == "button" then resetProp = prop end
				end
			end
			local function States()
				local out = {}
				for _, sw in ipairs(SW) do out[#out + 1] = sw.id .. "=" .. tostring(ns.PlateQuickState(sw.id)) end
				return table.concat(out, " ")
			end
			local function Theme()
				local key, edited = ns.PlateQuickThemeNow()
				return key, edited
			end
			-- 1. Your own settings: Cinematic, not edited (where they're the ones it was made from: cast bar height 1.63).
			local yourHeight = db.plateCastHeight
			local yourParts = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts or {}
			local yourCast = ("height %s, text %s, icon size %s, icon scale %s, cast y %s, health y %s"):format(S(db.plateCastHeight),
				S(db.plateCastTextSize), S(db.plateCastIconSize), S(yourParts.castIcon and yourParts.castIcon.scale),
				S(yourParts.cast and yourParts.cast.y), S(yourParts.health and yourParts.health.y))
			local key, edited = Theme()
			r:Log(("  your settings: theme %s, edited %s, saved pick %s, cast bar height %s"):format(tostring(key), tostring(edited),
				tostring(db.plateQuickTheme), S(db.plateCastHeight)))
			r:Log("  your switches: " .. States())
			if type(db.plateCastHeight) == "number" and math.abs(db.plateCastHeight - 1.63) < 0.001 then
				r:Verdict(key == "cinematic" and not edited, ("your own settings read Cinematic, not edited: %s, edited %s"):format(
					tostring(key), tostring(edited)))
			else
				r:Log("  (not the profile Cinematic was made from: your cast bar height isn't 1.63, nothing to compare)")
			end
			editor:Pick("themes")
			r:Sleep(0.4)
			local themeRow = editor.body.rows[themeProp]
			r:Verdict(themeRow ~= nil and themeRow:IsVisible() and themeRow.control:IsVisible(), "the Theme list shown on the Themes tab")
			if themeRow and themeRow.control then
				local okO, hits = pcall(r.Overlaps, r, themeRow.control, panel)
				r:Verdict(okO and #hits == 0, "the Theme list covers nothing: " .. (okO and table.concat(hits, ", ") or tostring(hits)))
			end
			local function Shown()
				return themeRow and themeRow.control and themeRow.control.text and themeRow.control.text:GetText() or "?"
			end
			local function Pick(value)
				ns.Studio.Set(f, themeProp, false, value, themesPart)
				r:Sleep(0.4)
				page.Redraw()
				r:Sleep(0.3)
			end
			-- 2. The game's.
			Pick("game")
			key, edited = Theme()
			r:Verdict(key == "game" and not edited and db.plateQuickTheme == "game", ("The game's picked: %s, edited %s"):format(tostring(key), tostring(edited)))
			for _, sw in ipairs(SW) do
				-- (Not the parked ones, Class icon's: hidden, in no theme, so they read your own settings.)
				if sw.choices and not sw.parked and not ((sw.layout or sw.forever) and ns.isRetail)
					and not (sw.client and not sw.client()) then
					local want = sw.default or sw.choices[1][1]
					r:Verdict(ns.PlateQuickState(sw.id) == want, ("The game's: %s reads %s"):format(sw.id, tostring(ns.PlateQuickState(sw.id))))
				end
			end
			r:Log("  The game's: " .. States())
			r:Shot("Quick > Themes: The game's picked", { behind = panel })
			-- 3. Cinematic: every switch as it says, the measured ones too.
			Pick("cinematic")
			key, edited = Theme()
			r:Log("  Cinematic: " .. States())
			r:Verdict(key == "cinematic" and not edited, ("Cinematic picked, not edited: %s, edited %s"):format(tostring(key), tostring(edited)))
			local cinematic
			for _, theme in ipairs(ns.PLATE_QUICK_THEMES) do if theme.key == "cinematic" then cinematic = theme end end
			for id, value in pairs(cinematic and cinematic.values or {}) do
				local sw
				for _, each in ipairs(SW) do if each.id == id then sw = each end end
				if sw and not ((sw.layout or sw.forever) and ns.isRetail) then
					local want = sw.choices and value or (value and "on" or "off")
					r:Verdict(ns.PlateQuickState(id) == want, ("Cinematic: %s reads %s (wants %s)"):format(id, tostring(ns.PlateQuickState(id)), want))
				end
			end
			-- (Cast bar height 3/4 since run qff67, not 1.63 as it is: on your own plate it gives the same numbers as
			-- your own settings; the cast bar's sizes and moves logged beside yours.)
			local function CastNumbers()
				local parts = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts or {}
				return ("height %s, text %s, icon size %s, icon scale %s, cast y %s, health y %s"):format(S(db.plateCastHeight),
					S(db.plateCastTextSize), S(db.plateCastIconSize), S(parts.castIcon and parts.castIcon.scale),
					S(parts.cast and parts.cast.y), S(parts.health and parts.health.y))
			end
			r:Log("  Cinematic's cast bar: " .. CastNumbers())
			r:Log("  yours:                " .. yourCast)
			if yourHeight and math.abs(yourHeight - 1.63) < 0.001 then
				r:Verdict(type(db.plateCastHeight) == "number" and math.abs(db.plateCastHeight - yourHeight) < 0.02,
					("Cinematic's 3/4 is your cast bar height on your plate: %s (yours %s)"):format(S(db.plateCastHeight), S(yourHeight)))
			end
			r:Verdict(Shown() == "Cinematic", "the list says Cinematic: " .. Shown())
			r:Shot("Quick > Themes: Cinematic picked, the preview in its look", { behind = panel })
			-- 4. Edited: Cast timer turned on.
			local timer = ns.PlateQuickWrites("castTimer", true)
			ns.Studio.Apply(f, "test: Cast timer on", { { timer[1][1], timer[1][2] } })
			r:Sleep(0.4)
			key, edited = Theme()
			r:Verdict(key == "cinematic" and edited, ("Cast timer on: Cinematic edited: %s, edited %s"):format(tostring(key), tostring(edited)))
			local resetRow = editor.body.rows[resetProp]
			r:Verdict(Shown() == ns.L["%s (edited)"]:format("Cinematic"), "the list says Cinematic (edited): " .. Shown())
			r:Verdict(resetRow ~= nil and resetRow:IsVisible(), "Reset theme shown while edited")
			r:Shot("Quick > Themes: Cinematic (edited), Reset theme shown", { behind = panel })
			if resetRow and resetRow.control then
				local onClick = resetRow.control:GetScript("OnClick")
				if onClick then onClick(resetRow.control, "LeftButton") end
				r:Sleep(0.4)
			end
			-- (Run qd4eb: edited read true 0.4 s after Reset theme, with the timer off and Reset theme's row hidden.
			-- Read every 0.1 s for 2 s, each with the first setting that differs, to see what flips and when.)
			local reads, from = {}, GetTime()
			for _ = 1, 20 do
				local k, e, off = ns.PlateQuickThemeNow()
				reads[#reads + 1] = ("%.1f %s%s"):format(GetTime() - from, tostring(k), e and (" edited by " .. tostring(off)) or "")
				r:Sleep(0.1)
			end
			r:Log("  after Reset theme: " .. table.concat(reads, "; "))
			r:Log("  after Reset theme, switches: " .. States())
			local off
			key, edited, off = ns.PlateQuickThemeNow()
			r:Verdict(key == "cinematic" and not edited and ns.PlateQuickState("castTimer") == "off",
				("Reset theme: Cinematic again, Cast timer off: %s, edited %s (by %s), timer %s"):format(tostring(key), tostring(edited),
				tostring(off), tostring(ns.PlateQuickState("castTimer"))))
			r:Verdict(not (resetRow and resetRow:IsVisible()), "Reset theme hidden again")
		end },
		-- The game's numbers in place of the preview (the user 2026-12-09: the welcome window's Cinematic layout
		-- picks the Cinematic theme with no Quick tab built; PlateQuickPage.lua's GameDebuffsHang and
		-- GameLettersHeight): in each nameplate style, what they work out against what the Quick tab's preview
		-- measures (the way it was done before). Your style put back after. Hands off.
		{ key = "quickgamenumbers", title = "Quick's Name in bar and spell name worked out from the game's numbers, each plate style",
			handsOff = true, run = function(r)
			if not (ns.OpenOptions and ns.CreatePlateQuickPage and ns.PlateQuickGameDebuffsHang) then return r:Skip(NoStyle()) end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() and "out" end })
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Sleep(0.5)
			pcall(ns.OpenOptions, "Nameplate Quick")
			local openedAt = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function()
				local made = ns.plateQuickPage
				if made and made.canvas:IsVisible() and made.holder and made.holder.gamePlate
					and made.holder.gamePlate.gameCopy then return "up" end
				if GetTime() - openedAt > 15 then return "timeout" end
			end })
			r:Sleep(1)
			local page = ns.plateQuickPage
			local copy = page and page.holder and page.holder.gamePlate and page.holder.gamePlate.gameCopy
			if not copy then return r:Skip("no game plate on the Quick tab's preview") end
			local function CVar(name) local ok, v = pcall(GetCVar, name) return ok and v or nil end
			local function SetStyle(value)
				if ns.SetYourCVar then ns.SetYourCVar("nameplateStyle", value) else pcall(SetCVar, "nameplateStyle", value) end
			end
			local yours = CVar("nameplateStyle")
			local styles = {}
			for name, value in pairs(Enum and Enum.NamePlateStyle or {}) do styles[#styles + 1] = { tonumber(value), name } end
			table.sort(styles, function(a, b) return a[1] < b[1] end)
			if #styles == 0 then styles = { { tonumber(yours) or 0, "yours" } } end
			r:Log(("  your style %s; name size %s, Height %s, Cast Bars' Size %s, debuff padding %s"):format(tostring(yours),
				S(ns.GetDB().othersMarkLookTextSize), S(ns.GetDB().plateStyleHeight), S(ns.GetDB().plateCastTextSize),
				tostring(CVar("nameplateDebuffPadding"))))
			-- (The copy takes the game's options once, as it's built (PlateCopy.lua's Build): run qf89e, its bar
			-- stayed 16.41 through every style. Given them again after each switch, as Build does.)
			local function Relayout()
				local ok, err = pcall(copy.ApplyFrameOptions, copy, _G.NamePlateSetupOptions, _G.NamePlateEnemyFrameOptions)
				if not ok then r:Log("  ApplyFrameOptions refused: " .. tostring(err)) end
				page.Redraw()
			end
			for _, style in ipairs(styles) do
				SetStyle(tostring(style[1]))
				r:Sleep(0.6)
				Relayout()
				r:Sleep(0.4)
				local so = _G.NamePlateSetupOptions or {}
				-- (Whether the preview's copy took the style: its bar as tall as the game's number says.)
				local okH, barH = pcall(function() return copy.HealthBarsContainer:GetHeight() end)
				local followed = okH and type(barH) == "number" and so.healthBarHeight
					and math.abs(barH - so.healthBarHeight) < 0.6
				local gTo, gOver = ns.PlateQuickGameDebuffsHang()
				local mTo, mOver = ns.PlateQuickMeasuredDebuffsHang()
				local gL, mL = ns.PlateQuickGameLettersHeight(), ns.PlateQuickMeasuredLettersHeight()
				local line = ("%s (%d): health %s font %s, cast font %s, classic %s; copy's bar %s; debuffs game %s %s, measured %s %s;"
					.. " letters game %s, measured %s"):format(style[2], style[1], S(so.healthBarHeight), S(so.healthBarFontHeight),
					S(so.castBarFontHeight), tostring(so.useClassicHealthBar), okH and S(barH) or "?", tostring(gTo), S(gOver),
					tostring(mTo), S(mOver), S(gL), S(mL))
				r:Log("  " .. line)
				if not followed then
					r:Log("  (the preview didn't take this style: not compared)")
				else
					r:Verdict(gTo ~= nil and gTo == mTo and math.abs((gOver or 0) - (mOver or 0)) <= 1,
						style[2] .. ": the debuffs hang where the preview measures them: " .. line)
					r:Verdict(gL ~= nil and mL ~= nil and math.abs(gL - mL) <= 1,
						style[2] .. ": the spell name's letters as the preview measures them: " .. line)
				end
			end
			SetStyle(yours)
			r:Sleep(0.6)
			Relayout()
			r:Sleep(0.4)
			r:Verdict(CVar("nameplateStyle") == yours, "your plate style back: " .. tostring(CVar("nameplateStyle")))
			local okB, backH = pcall(function() return copy.HealthBarsContainer:GetHeight() end)
			local soBack = _G.NamePlateSetupOptions or {}
			local backText = ("the preview back in your style: its bar %s, the game's %s"):format(okB and S(backH) or "?",
				S(soBack.healthBarHeight))
			-- (Offline every frame is 20 tall, whatever the game's numbers say.)
			if ns.noRealLayout then r:Skip("no real layout to measure (offline): " .. backText)
			else
				r:Verdict(okB and type(backH) == "number" and soBack.healthBarHeight
					and math.abs(backH - soBack.healthBarHeight) < 0.6, backText)
			end
			r:Shot("Quick tab after the style sweep, your style back", { behind = _G.SettingsPanel })
		end },
		-- Name alignment as the user does it (2026-12-01, twice: "name alignment not working", Left picked,
		-- the name centered; step 9 picked it on its own settings and saw it move). Your settings as they
		-- are, nothing forced on: the Quick tab opened fresh, Name in bar turned on if it's off, Left picked
		-- off the real dropdown list, two seconds, then where the name's text is drawn against the bar's
		-- left end, what Layout and the preview say, and the namealign log lines. Hands off.
		{ key = "quickalign", title = "Name alignment Left as you pick it, on your own settings", handsOff = true, run = function(r)
			if not (ns.OpenOptions and ns.CreatePlateQuickPage) then return r:Skip(NoStyle()) end
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { check = function() return not InCombatLockdown() and "out" end })
			end
			local db = ns.GetDB()
			local function Copy(t)
				if type(t) ~= "table" then return t end
				local out = {}
				for k, v in pairs(t) do out[k] = Copy(v) end
				return out
			end
			-- (Set aside as they are, so the kit puts them back: nothing changed here.)
			r:Set("plateLayoutData", Copy(db.plateLayoutData))
			r:Set("plateLayout", db.plateLayout)
			local function Say(key) return tostring(db[key]) end
			r:Log(("  your switches: Style %s, Nameplate Style %s, Layout %s; Layout on: %s; Name in bar %s, Name alignment %s"):format(
				Say("styleGeneral"), Say("handlePlateStyle"), Say("plateLayout"), tostring(ns.StyleOn("plateLayout")),
				tostring(ns.PlateQuickState("nameIn")), tostring(ns.PlateQuickState("nameAlign"))))
			local logFrom = #(db.log or {})
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
			r:Sleep(0.5)
			pcall(ns.OpenOptions, "Nameplate Quick")
			local openedAt = GetTime()
			r:WaitFor(nil, { handsOff = true, check = function()
				local made = ns.plateQuickPage
				if made and made.canvas:IsVisible() and made.holder and made.holder.gamePlate
					and made.holder.gamePlate.gameCopy then return "up" end
				if GetTime() - openedAt > 15 then return "timeout" end
			end })
			r:Sleep(1)
			local page = ns.plateQuickPage
			local panel = _G.SettingsPanel
			local plate = page and page.holder and page.holder.gamePlate
			local copy = plate and plate.gameCopy
			if ns.isRetail and not copy then return r:Skip("retail: no game plate on the preview") end
			r:Verdict(copy ~= nil, "the Quick tab's preview up with the game's plate")
			if not copy then return end
			-- (Probe, run qec60: the preview's bar 31 wide (892..923) where every run before had 122; your
			-- screenshot on this character had it whole. Its anchors and the widths up the chain, the game's
			-- size settings.)
			do
				local function W(region)
					local ok, w = pcall(region.GetWidth, region)
					return ok and w and ("%.1f"):format(w) or "?"
				end
				local function Pts(region)
					local out = {}
					local okN, n = pcall(region.GetNumPoints, region)
					for i = 1, (okN and n or 0) do
						local okP, pt, rel, rp, x, y = pcall(region.GetPoint, region, i)
						if okP then out[#out + 1] = ("%s on %s %s %s,%s"):format(tostring(pt), tostring(rel == copy and "plate"
							or rel == copy.CastBarsContainer and "cast holder" or rel and rel.GetName and rel:GetName() or rel),
							tostring(rp), tostring(x), tostring(y)) end
					end
					return table.concat(out, "; ")
				end
				local okS, sizeCVar = pcall(GetCVar, "nameplateSize")
				local okT, styleCVar = pcall(GetCVar, "nameplateStyle")
				local so = _G.NamePlateSetupOptions or {}
				r:Log(("  PROBE widths: plate %s, bar %s (%s), cast holder %s (%s); nameplateSize %s, nameplateStyle %s, setup healthBarWidth %s, horizontalScale %s"):format(
					W(copy), W(copy.HealthBarsContainer), Pts(copy.HealthBarsContainer), W(copy.CastBarsContainer),
					Pts(copy.CastBarsContainer), tostring(okS and sizeCVar), tostring(okT and styleCVar),
					tostring(so.healthBarWidth or so.castBarWidth), tostring(so.horizontalScale)))
			end
			local f = ns.Studio.frames.platequick
			local editor = page.editor
			local rows = {}
			for _, part in ipairs(f.parts) do
				if part.id == "name" then
					editor:Pick(part.id)
					r:Sleep(0.3)
					for _, group in ipairs(part.groups) do
						for _, prop in ipairs(group.props) do rows[prop.label] = editor.body.rows[prop] end
					end
				end
			end
			local inRow, alignRow = rows[ns.L["Name in bar"]], rows[ns.L["Name alignment"]]
			-- (The Debuffs list's row, on Parts: the user 2026-12-01, "debuffs in the center left or right".)
			local sideRow, sidePart
			for _, part in ipairs(f.parts) do
				for _, group in ipairs(part.groups) do
					for _, prop in ipairs(group.props) do
						if prop.label == ns.L["Debuffs"] and prop.kind == "drop" then sideRow, sidePart = prop, part end
					end
				end
			end
			r:Verdict(inRow and alignRow and alignRow.control, "the Name in bar and Name alignment rows found")
			if not (inRow and alignRow and alignRow.control) then return end
			-- The debuffs with the name in the bar (the user 2026-12-01: "debuffs should sit nicely above the
			-- bar"; they went down with the name twice). The preview's debuffs shown; Name in bar off, then
			-- Layout's own Name in the bar preset on the preview, then Name in bar on as a click turns it on:
			-- each time the debuffs' bottom on the health bar's top (within 1, and the game's padding).
			local function BoxOf(region)
				local ok, l, rt, b, t = pcall(function()
					local e = region:GetEffectiveScale()
					return region:GetLeft() * e, region:GetRight() * e, region:GetBottom() * e, region:GetTop() * e
				end)
				if ok then return l, rt, b, t end
			end
			-- The top of what's drawn of the bar: its frame, its border (the game's background) and the target
			-- outline, shown or not (the user 2026-12-01: the debuffs covered the border on a targeted plate).
			local function EdgeTop(c)
				local bar = c and c.HealthBarsContainer
				local _, _, _, top = BoxOf(bar)
				local health = bar and bar.healthBar
				for _, region in ipairs({ health and health.bgTexture, health and health.selectedBorder }) do
					if region then
						local _, _, _, t = BoxOf(region) -- (not "region and BoxOf": that keeps its first value only)
						if t and top and t > top then top = t end
					end
				end
				return top
			end
			local holder0 = page.holder
			if ns.PlatePreviewStates and not ns.PlatePreviewStates(holder0).debuffs then ns.TogglePlatePreviewState("debuffs", holder0) end
			local clickIn = inRow.control:GetScript("OnClick")
			-- (Clicked till it reads off: a custom one, your old Name in bar's debuffs y -20 left, turns on first.)
			for _ = 1, 2 do
				if ns.PlateQuickState("nameIn") ~= "off" and clickIn then
					clickIn(inRow.control, "LeftButton")
					r:Sleep(1)
				end
			end
			local laidOff = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts or {}
			local leftOver = {}
			for _, key in ipairs({ "name", "debuffs" }) do
				for field, v in pairs(laidOff[key] or {}) do leftOver[#leftOver + 1] = key .. "." .. field .. "=" .. tostring(v) end
			end
			r:Log("  Name in bar off first: " .. tostring(ns.PlateQuickState("nameIn")) .. "; the name's and debuffs' layout left: "
				.. (#leftOver > 0 and table.concat(leftOver, ", ") or "none"))
			r:Verdict(ns.PlateQuickState("nameIn") == "off", "Name in bar reads off before the preset is measured")
			local debuffs = copy.AurasFrame and copy.AurasFrame.DebuffListFrame
			local okPad, pad = pcall(function()
				return _G.CVarCallbackRegistry:GetCVarNumberOrDefault(_G.NamePlateConstants.DEBUFF_PADDING_CVAR)
			end)
			pad = okPad and tonumber(pad) or 0
			local function DebuffsOnBar(what)
				local _, _, db0 = BoxOf(debuffs)
				local _, _, _, bt0 = BoxOf(copy.HealthBarsContainer)
				local _, _, nb0, nt0 = BoxOf(copy.name)
				local k = copy:GetEffectiveScale()
				-- (Over the highest of the bar's border and the name's top: Classic's bar is thinner than the name.)
				local edge0 = EdgeTop(copy) or bt0
				local over = edge0 and math.max(edge0, nt0 or edge0)
				local gap = db0 and over and (db0 - over) / k
				r:Log(("  %s: debuffs' bottom %s, the bar's top %s, gap %s (the game's padding %s); the name %s..%s"):format(what,
					tostring(db0 and math.floor(db0)), tostring(bt0 and math.floor(bt0)), tostring(gap and math.floor(gap * 10) / 10),
					tostring(pad), tostring(nb0 and math.floor(nb0)), tostring(nt0 and math.floor(nt0))))
				local Placed = ns.noRealLayout and function(_, text) return r:Skip("no real layout offline: " .. text) end
					or function(ok, text) return r:Verdict(ok, text) end
				Placed(gap and gap >= pad - 0.5 and gap <= pad + 3, what .. ": the debuffs sit just over the bar and the name, not in them")
			end
			if debuffs and ns.PlateLayoutPreset and ns.PlateLayoutApply then
				local preset = { parts = {} }
				ns.PlateLayoutPreset(preset, "namein", plate)
				local py = preset.parts.debuffs and preset.parts.debuffs.y
				r:Log(("  Layout's Name in the bar preset: name y %s, debuffs y %s"):format(tostring(preset.parts.name and preset.parts.name.y),
					tostring(py)))
				ns.PlateLayoutApply(plate, preset)
				r:Sleep(0.5)
				DebuffsOnBar("Layout's Name in the bar preset")
				page.Redraw()
				r:Sleep(0.5)
			end
			if clickIn and ns.PlateQuickState("nameIn") ~= "on" then
				clickIn(inRow.control, "LeftButton")
				r:Sleep(1)
			end
			r:Log("  Name in bar now " .. tostring(ns.PlateQuickState("nameIn")))
			if debuffs then DebuffsOnBar("Name in bar") end
			r:Shot("Name in bar with the debuffs over the bar", { behind = panel })
			-- Left off the dropdown's own list.
			local drop = alignRow.control
			drop:GetScript("OnClick")(drop, "LeftButton")
			r:Sleep(0.4)
			local list = _G.CinematicStudioList
			local opened = list and list:IsShown() and list.onPick
			r:Verdict(opened and true or false, "the dropdown's list opened")
			if opened then
				list.onPick("left")
				list:Hide()
			end
			r:Sleep(2)
			-- (The bar you see: Classic draws it inside a wider container, run qde5d passed a name over its end.)
			local name, bar = copy.name, copy.HealthBarsContainer.healthBar or copy.HealthBarsContainer
			local function Box(region)
				local ok, l, rt, b, t, eff = pcall(function()
					return region:GetLeft(), region:GetRight(), region:GetBottom(), region:GetTop(), region:GetEffectiveScale()
				end)
				if not (ok and l and rt and b and t) then return nil end
				return l * eff, rt * eff, b * eff, t * eff
			end
			local nl, nr = Box(name)
			local bl, br = Box(bar)
			local justify = name:GetJustifyH()
			local okW, sw = pcall(name.GetStringWidth, name)
			sw = okW and sw and sw * name:GetEffectiveScale() or nil
			-- (Where the text is drawn: the box's left for LEFT, its middle less half the text for CENTER.)
			local drawn = nl and sw and (justify == "LEFT" and nl or justify == "RIGHT" and nr - sw or (nl + nr) / 2 - sw / 2)
			local anchors = {}
			for i = 1, (name:GetNumPoints() or 0) do
				local okP, p, rel, rp, x, y = pcall(name.GetPoint, name, i)
				if okP then anchors[#anchors + 1] = ("%s on %s %s %s,%s"):format(tostring(p), tostring(rel and rel.GetName and rel:GetName()
					or (rel == bar and "health bar") or rel), tostring(rp), tostring(x), tostring(y)) end
			end
			local now = plate.layoutNow
			local part = now and now.parts and now.parts.name
			local given = {}
			for k, v in pairs(part or {}) do given[#given + 1] = k .. "=" .. tostring(v) end
			r:Log(("  after the pick: Name alignment reads %s; saved align %s; Layout on %s; the preview's layout %s, its name part %s"):format(
				tostring(ns.PlateQuickState("nameAlign")), tostring(db.plateLayoutData and db.plateLayoutData.all
				and db.plateLayoutData.all.parts and db.plateLayoutData.all.parts.name and db.plateLayoutData.all.parts.name.align),
				tostring(ns.StyleOn("plateLayout")), now == nil and "nil" or now == false and "off" or "on",
				#given > 0 and table.concat(given, ",") or "none"))
			r:Log(("  the name: box %s..%s, text %s wide, aligned %s, drawn from %s; the bar %s..%s; anchors %s"):format(
				tostring(nl and math.floor(nl)), tostring(nr and math.floor(nr)), tostring(sw and math.floor(sw)), tostring(justify),
				tostring(drawn and math.floor(drawn)), tostring(bl and math.floor(bl)), tostring(br and math.floor(br)),
				table.concat(anchors, "; ")))
			for i = logFrom + 1, #(db.log or {}) do
				local line = db.log[i]
				if type(line) == "string" and line:find("namealign", 1, true) then r:Log("  log: " .. line) end
			end
			local Check = ns.noRealLayout and function(_, text) return r:Skip("no real layout offline: " .. text) end
				or function(ok, text) return r:Verdict(ok, text) end
			Check(drawn and bl and drawn - bl <= 8, ("the name drawn from the bar's left end: %s to the bar's %s"):format(
				tostring(drawn and math.floor(drawn)), tostring(bl and math.floor(bl))))
			r:Shot("Name alignment Left as you pick it", { behind = panel })
			-- Then what a player does next, each followed by where the name is drawn (the user's preview went
			-- back to centered; which of these does it isn't known): every other Nameplate Style tab and back,
			-- the preview's state changed and back, five seconds, the settings closed and opened again.
			local function Drawn()
				local p2 = page.holder and page.holder.gamePlate
				local c2 = p2 and p2.gameCopy
				if not c2 then return nil, "no copy" end
				local n2, b2 = c2.name, c2.HealthBarsContainer.healthBar or c2.HealthBarsContainer
				local l2, r2 = Box(n2)
				local bl2 = Box(b2)
				local j2 = n2:GetJustifyH()
				local okS, w2 = pcall(n2.GetStringWidth, n2)
				w2 = okS and w2 and w2 * n2:GetEffectiveScale() or nil
				local d2 = l2 and w2 and (j2 == "LEFT" and l2 or j2 == "RIGHT" and r2 - w2 or (l2 + r2) / 2 - w2 / 2)
				return d2 and bl2 and d2 - bl2, ("aligned %s, drawn %s from the bar's left, copy %s"):format(tostring(j2),
					tostring(d2 and bl2 and math.floor(d2 - bl2)), c2 == copy and "the same" or "a new one")
			end
			local function After(what)
				r:Sleep(1)
				local off, text = Drawn()
				r:Log(("  after %s: %s"):format(what, text))
				Check(off and off <= 8, "still drawn from the bar's left after " .. what)
			end
			local tabs = page.content.pageTabs and page.content.pageTabs.frames or {}
			local quickTab
			for _, tab in ipairs(tabs) do
				local okT, label = pcall(function() return tab.text and tab.text:GetText() or tab:GetText() end)
				if okT and label == ns.L["Quick"] then quickTab = tab end
			end
			-- (Not offline: the stand-in left on another tab made the next run's Nameplate Style page fail.)
			for _, tab in ipairs(ns.noRealLayout and {} or tabs) do
				local okT, label = pcall(function() return tab.text and tab.text:GetText() or tab:GetText() end)
				if tab ~= quickTab and tab:GetScript("OnClick") and quickTab and quickTab:GetScript("OnClick") then
					tab:GetScript("OnClick")(tab, "LeftButton")
					r:Sleep(1)
					quickTab:GetScript("OnClick")(quickTab, "LeftButton")
					After("the " .. (okT and tostring(label) or "?") .. " tab and back")
				end
			end
			local holder = page.holder
			if ns.TogglePlatePreviewState and holder then
				ns.TogglePlatePreviewState("debuffs", holder)
				After("the preview's Debuffs state on")
				ns.TogglePlatePreviewState("debuffs", holder)
				After("the preview's Debuffs state off")
			end
			r:Sleep(4)
			After("five seconds")
			-- (Not offline: the stand-in's settings window, closed here, stayed closed for the next run's page.)
			if panel and not ns.noRealLayout then
				pcall(HideUIPanel, panel)
				r:Sleep(1)
				pcall(ns.OpenOptions, "Nameplate Quick")
				r:Sleep(1.5)
				After("the settings closed and opened again")
			end
			r:Shot("Name alignment Left after the tabs, the states and a reopen", { behind = _G.SettingsPanel })
			-- Every one of the game's nameplate styles (the user 2026-12-01: still centered for them; Classic
			-- hangs the name by its bottom middle alone, a box as wide as its text, and the steps above only
			-- ever ran on the style they found). Each: the preview's copy laid out by it, Name in bar turned
			-- off and on (measured for it), the debuffs on the bar's top, and Left, Center and Right picked off
			-- the dropdown, where the text is drawn measured each time. Your style put back after.
			local okStyle, yours = pcall(GetCVar, "nameplateStyle")
			local STYLES = { [0] = "Modern", "Thin", "Block", "HealthFocus", "CastFocus", "Legacy", "Classic" }
			page = ns.plateQuickPage
			panel = _G.SettingsPanel
			-- (In game only: offline nothing's placed to measure, and its 40 seconds of waits ran past the
			-- offline run's time.)
			for value = 0, ns.noRealLayout and -1 or 6 do
				-- (Not in a fight: the game blocks the style's change there, run qb323's Classic never came.)
				if InCombatLockdown() then
					r:WaitFor("Leave the fight first: the next nameplate style can't be set in one.", {
						check = function() return not InCombatLockdown() and "out" end })
				end
				pcall(SetCVar, "nameplateStyle", tostring(value))
				r:Sleep(0.5)
				local p3 = page.holder and page.holder.gamePlate
				local c3 = p3 and p3.gameCopy
				if c3 and c3.ApplyFrameOptions then
					pcall(c3.ApplyFrameOptions, c3, _G.NamePlateSetupOptions, _G.NamePlateEnemyFrameOptions)
				end
				page.Redraw()
				r:Sleep(0.8)
				p3 = page.holder and page.holder.gamePlate
				c3 = p3 and p3.gameCopy
				local style = STYLES[value]
				if not c3 then
					r:Verdict(false, style .. ": the preview's copy up")
				else
					local anchorStyle = _G.NamePlateSetupOptions and _G.NamePlateSetupOptions.unitNameAnchorStyle
					if clickIn and ns.PlateQuickState("nameIn") == "on" then clickIn(inRow.control, "LeftButton") r:Sleep(0.8) end
					-- (Probe, run qc977: HealthFocus's debuffs 1.7 into the bar, the rest over it. Where each
					-- sits before Name in bar and after, and what it wrote.)
					local function Where(region)
						local _, _, b, t = BoxOf(region)
						return b and ("%.1f..%.1f"):format(b, t) or "?"
					end
					local dPre = c3.AurasFrame and c3.AurasFrame.DebuffListFrame
					r:Log(("    PROBE %s before: name %s, bar %s, debuffs %s"):format(STYLES[value], Where(c3.name),
						Where(c3.HealthBarsContainer), Where(dPre)))
					if clickIn then clickIn(inRow.control, "LeftButton") r:Sleep(1) end
					local laid = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts or {}
					r:Log(("    PROBE %s after: name %s, bar %s, debuffs %s; wrote name y %s, debuffs y %s"):format(STYLES[value],
						Where(c3.name), Where(c3.HealthBarsContainer), Where(dPre), tostring(laid.name and laid.name.y),
						tostring(laid.debuffs and laid.debuffs.y)))
					local n3, b3 = c3.name, c3.HealthBarsContainer.healthBar or c3.HealthBarsContainer
					local d3 = c3.AurasFrame and c3.AurasFrame.DebuffListFrame
					local _, _, db3 = BoxOf(d3)
					local bl3, br3, _, bt3 = BoxOf(b3)
					local _, _, _, nt3 = BoxOf(n3)
					local k3 = c3:GetEffectiveScale()
					local edge3 = EdgeTop(c3) or bt3
					local over3 = edge3 and math.max(edge3, nt3 or edge3)
					local gap3 = db3 and over3 and (db3 - over3) / k3
					r:Log(("  %s (name hung %s): Name in bar %s; debuffs' gap over the bar %s"):format(style, tostring(anchorStyle),
						tostring(ns.PlateQuickState("nameIn")), tostring(gap3 and math.floor(gap3 * 10) / 10)))
					Check(gap3 and gap3 >= pad - 0.5 and gap3 <= pad + 3, style .. ": the debuffs just over the bar and the name, not in them")
					for _, side in ipairs({ "left", "center", "right" }) do
						-- (Opened, again if a click closed it: run qb323's Center was never picked, the list left
						-- open by the pick before was closed by this click.)
						local l3 = _G.CinematicStudioList
						for _ = 1, 2 do
							if not (l3 and l3:IsShown()) then
								alignRow.control:GetScript("OnClick")(alignRow.control, "LeftButton")
								r:Sleep(0.3)
								l3 = _G.CinematicStudioList
							end
						end
						if l3 and l3:IsShown() and l3.onPick then
							l3.onPick(side)
							l3:Hide()
						end
						r:Sleep(0.8)
						local nl3, nr3 = BoxOf(n3)
						local j3 = n3:GetJustifyH()
						local okW3, w3 = pcall(n3.GetStringWidth, n3)
						w3 = okW3 and w3 and w3 * n3:GetEffectiveScale() or nil
						local from = nl3 and w3 and (j3 == "LEFT" and nl3 or j3 == "RIGHT" and nr3 - w3 or (nl3 + nr3) / 2 - w3 / 2)
						local to = from and w3 and from + w3
						local ok3
						if side == "left" then ok3 = from and bl3 and from - bl3 <= 8
						elseif side == "right" then ok3 = to and br3 and br3 - to <= 8
						else ok3 = from and to and bl3 and math.abs((from + to) / 2 - (bl3 + br3) / 2) <= 3 end
						r:Log(("    %s: reads %s, box %s..%s (the bar %s..%s), aligned %s, text drawn %s..%s"):format(side,
							tostring(ns.PlateQuickState("nameAlign")), tostring(nl3 and math.floor(nl3)), tostring(nr3 and math.floor(nr3)),
							tostring(bl3 and math.floor(bl3)), tostring(br3 and math.floor(br3)), tostring(j3),
							tostring(from and math.floor(from)), tostring(to and math.floor(to))))
						Check(ok3, ("%s: Name alignment %s, the text drawn there"):format(style, side))
						-- (And inside the bar's ends: run qec60 passed a 59-wide name over a 31-wide bar.)
						Check(from and to and bl3 and from >= bl3 - 1 and to <= br3 + 1, ("%s: the name inside the bar's ends (%s..%s, the bar %s..%s)"):format(
							style, tostring(from and math.floor(from)), tostring(to and math.floor(to)), tostring(bl3 and math.floor(bl3)),
							tostring(br3 and math.floor(br3))))
						if side == "left" then r:Shot(style .. ": the name aligned left", { behind = panel }) end
					end
					-- The Debuffs list: Left, Center, Right picked off its dropdown, the icons' ends measured against
					-- the bar; Name in bar on, and in Classic off too (the game's own anchor then).
					if sideRow and sidePart then
						local function Icons()
							local lo, hi
							local okK, kids = pcall(function() return { d3:GetChildren() } end)
							for _, kid in ipairs(okK and kids or {}) do
								if kid:IsShown() then
									local kl, kr = BoxOf(kid)
									if kl then lo = math.min(lo or kl, kl) hi = math.max(hi or kr, kr) end
								end
							end
							return lo, hi
						end
						local function Sides(when)
							editor:Pick(sidePart.id)
							r:Sleep(0.3)
							local row = editor.body.rows[sideRow]
							for _, side in ipairs({ "left", "center", "right" }) do
								local l4 = _G.CinematicStudioList
								for _ = 1, 2 do
									if not (l4 and l4:IsShown()) and row and row.control then
										row.control:GetScript("OnClick")(row.control, "LeftButton")
										r:Sleep(0.3)
										l4 = _G.CinematicStudioList
									end
								end
								if l4 and l4:IsShown() and l4.onPick then
									l4.onPick(side)
									l4:Hide()
								end
								r:Sleep(0.8)
								local lo, hi = Icons()
								local bl4, br4 = BoxOf(c3.HealthBarsContainer.healthBar or c3.HealthBarsContainer)
								local _, _, db4 = BoxOf(d3)
								local _, _, _, bt4 = BoxOf(c3.HealthBarsContainer)
								local ok4
								if side == "left" then ok4 = lo and bl4 and math.abs(lo - bl4) <= 3
								elseif side == "right" then ok4 = hi and br4 and math.abs(hi - br4) <= 3
								else ok4 = lo and hi and bl4 and math.abs((lo + hi) / 2 - (bl4 + br4) / 2) <= 3 end
								r:Log(("    debuffs %s, %s: reads %s, icons %s..%s (the bar %s..%s), their bottom %s, the bar's top %s"):format(
									side, when, tostring(ns.PlateQuickState("debuffSide")), tostring(lo and math.floor(lo)), tostring(hi and math.floor(hi)),
									tostring(bl4 and math.floor(bl4)), tostring(br4 and math.floor(br4)), tostring(db4 and math.floor(db4)),
									tostring(bt4 and math.floor(bt4))))
								Check(ok4, ("%s, %s: Debuffs %s, the icons there"):format(style, when, side))
								if side == "center" then r:Shot(("%s, %s: debuffs centered"):format(style, when), { behind = panel }) end
							end
							editor:Pick("name")
							r:Sleep(0.3)
						end
						Sides("Name in bar on")
						if style == "Classic" and clickIn then
							clickIn(inRow.control, "LeftButton")
							r:Sleep(1)
							r:Log("    Name in bar now " .. tostring(ns.PlateQuickState("nameIn")))
							Sides("Name in bar off")
							clickIn(inRow.control, "LeftButton")
							r:Sleep(1)
						end
					end
				end
			end
			if okStyle and yours then pcall(SetCVar, "nameplateStyle", yours) end
			r:Sleep(0.5)
			page.Redraw()
			-- Cast bar height with the spell name and icon following (the user 2026-12-01: "the icon and text
			-- should probably scale with it ... make sure it doesnt get too big and go beyond the bar"): each
			-- height picked off its dropdown, the name never taller than the bar and growing with it, the icon
			-- (the game's, its own row) by the same share.
			do
				local heightRow, heightPart
				for _, part in ipairs(f.parts) do
					for _, group in ipairs(part.groups) do
						for _, prop in ipairs(group.props) do
							if prop.label == ns.L["Cast bar height"] then heightRow, heightPart = prop, part end
						end
					end
				end
				local p5 = page.holder and page.holder.gamePlate
				local c5 = p5 and p5.gameCopy
				local cast5 = c5 and c5.CastBarsContainer and c5.CastBarsContainer.castBar
				if heightRow and heightPart and cast5 and cast5.Text and cast5.Icon then
					-- (Set aside so the kit puts them back: run q3fd5 left your spell name's Size at 0.9. The two
					-- Sizes from the game's, as they were before Cast bar height wrote them: that run's left.)
					r:Log(("    Cast Bars before: Height %s, name Size %s, icon Size %s"):format(tostring(db.plateCastHeight),
						tostring(db.plateCastTextSize), tostring(db.plateCastIconSize)))
					r:Set("plateCastHeight", 1)
					db.plateCastTextSize, db.plateCastIconSize = 1, 1
					r:Set("plateCastTextSize", 1)
					r:Set("plateCastIconSize", 1)
					if ns.RefreshPlateCastStyle then ns.RefreshPlateCastStyle() end
					page.Redraw()
					r:Sleep(0.5)
					editor:Pick(heightPart.id)
					r:Sleep(0.3)
					local row = editor.body.rows[heightRow]
					local before, gameBar
					for _, value in ipairs({ "game", "third", "half", "threeQuarters", "sevenEighths", "game" }) do
						local l5 = _G.CinematicStudioList
						for _ = 1, 2 do
							if not (l5 and l5:IsShown()) and row and row.control then
								row.control:GetScript("OnClick")(row.control, "LeftButton")
								r:Sleep(0.3)
								l5 = _G.CinematicStudioList
							end
						end
						if l5 and l5:IsShown() and l5.onPick then
							l5.onPick(value)
							l5:Hide()
						end
						r:Sleep(1)
						local _, _, cb5, ct5 = BoxOf(cast5)
						local _, _, ib5, it5 = BoxOf(cast5.Icon)
						-- (The letters' own height: the text's box is stretched over the bar, run q3fd5.)
						local okT5, textH = pcall(function() return cast5.Text:GetStringHeight() * cast5.Text:GetEffectiveScale() end)
						textH = okT5 and type(textH) == "number" and textH or nil
						local barH, iconH = ct5 and ct5 - cb5, it5 and it5 - ib5
						r:Log(("    cast bar height %s: Height %s, name Size %s, icon Size %s; the bar %s tall, the name %s, the icon %s"):format(
							value, tostring(db.plateCastHeight), tostring(db.plateCastTextSize), tostring(db.plateCastIconSize),
							tostring(barH and math.floor(barH * 10) / 10), tostring(textH and math.floor(textH * 10) / 10),
							tostring(iconH and math.floor(iconH * 10) / 10)))
						-- (Probe, run q2a6c: in Thin the bar stopped near 4.2 and the shares came out of order. Its anchors
						-- and the icon's, and the game's own heights.)
						local function Pts(region)
							local out = {}
							local okN, n = pcall(region.GetNumPoints, region)
							for i = 1, (okN and n or 0) do
								local okP, pt, rel, rp, x, y = pcall(region.GetPoint, region, i)
								if okP then out[#out + 1] = ("%s on %s %s %.1f,%.1f"):format(tostring(pt), rel == cast5.Icon and "icon"
									or rel == c5.CastBarsContainer and "holder" or tostring(rel and rel.GetName and rel:GetName() or rel), tostring(rp),
									tonumber(x) or 0, tonumber(y) or 0) end
							end
							return table.concat(out, "; ")
						end
						local so5 = _G.NamePlateSetupOptions or {}
						r:Log(("    PROBE %s: bar anchors %s; icon anchors %s; the game's health %s, cast %s, icon %s"):format(value, Pts(cast5),
							Pts(cast5.Icon), tostring(so5.healthBarHeight), tostring(so5.castBarHeight), tostring(so5.castIconHeight)))
						Check(barH and textH and textH <= barH + 0.5, ("Cast bar height %s: the spell name no taller than the bar"):format(value))
						if value == "game" then
							Check(db.plateCastTextSize == 1 and db.plateCastIconSize == 1, "Cast bar height game's: the spell name's and icon's sizes back to the game's")
						end
						-- (Compared only when the bar changed: two shares can come to the same height.)
						if before and value ~= "game" and barH and before.bar and math.abs(barH - before.bar) > 0.3 then
							Check(textH and before.text and (barH > before.bar) == (textH >= before.text - 0.1),
								("Cast bar height %s: the spell name grows and shrinks with the bar"):format(value))
						end
						if before and value ~= "game" and before.value ~= "game" then
							Check(barH and before.bar and barH > before.bar + 0.2, ("Cast bar height %s: the bar taller than at %s (%s, %s)"):format(
								value, before.value, tostring(barH and math.floor(barH * 10) / 10), tostring(before.bar and math.floor(before.bar * 10) / 10)))
						end
						-- (Its height what Height says, the game's times it: run qa29a's bar grew to 52.8 at 1.9, each pass
						-- taking the grown bar for the game's, and the checks before passed it.)
						if value == "game" and not gameBar then gameBar = barH end
						if value ~= "game" and gameBar and barH then
							local want = gameBar * (tonumber(db.plateCastHeight) or 1)
							Check(math.abs(barH - want) <= want * 0.15, ("Cast bar height %s: the bar %s tall, Height %s wants %s"):format(value,
								tostring(math.floor(barH * 10) / 10), tostring(db.plateCastHeight), tostring(math.floor(want * 10) / 10)))
						end
						Check(ns.PlateQuickState("castHeight") == value, ("Cast bar height %s picked, reads %s"):format(value,
							tostring(ns.PlateQuickState("castHeight"))))
						before = { bar = barH, text = textH, value = value }
						if value == "sevenEighths" then r:Shot("Cast bar height 7/8: the spell name and icon with it", { behind = panel }) end
					end
					editor:Pick("name")
					r:Sleep(0.3)
				end
			end
			-- Your target's real plate, if you have one (nothing waited for): Name in bar on, the debuffs
			-- over its border and name (the user's shot was a real, targeted plate).
			local live = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
			local liveFrame = live and live.UnitFrame
			if liveFrame and ns.PlateQuickState("nameIn") == "on" then
				-- (The settings hidden first: run qe0c6's shot had them over the plate.)
				if _G.SettingsPanel then pcall(HideUIPanel, _G.SettingsPanel) end
				r:Sleep(1)
				-- (Why a real plate's box can't be read, if it can't: run qe0c6 read nil for all four.)
				local okR, why = pcall(function() local x = liveFrame.HealthBarsContainer:GetTop() return x * liveFrame:GetEffectiveScale() end)
				r:Log("  your target's plate readable: " .. tostring(okR) .. ", " .. tostring(why))
				local liveDebuffs = liveFrame.AurasFrame and liveFrame.AurasFrame.DebuffListFrame
				local ldb
				if liveDebuffs then ldb = select(3, BoxOf(liveDebuffs)) end
				local _, _, _, lnt = BoxOf(liveFrame.name)
				local edgeL = EdgeTop(liveFrame)
				local overL = edgeL and math.max(edgeL, lnt or edgeL)
				local okK, kL = pcall(liveFrame.GetEffectiveScale, liveFrame)
				local gapL = ldb and overL and okK and (ldb - overL) / kL
				r:Log(("  your target's plate: debuffs' bottom %s, the border's and name's top %s, gap %s, debuffs shown %s"):format(
					tostring(ldb and math.floor(ldb)), tostring(overL and math.floor(overL)), tostring(gapL and math.floor(gapL * 10) / 10),
					tostring(liveDebuffs and liveDebuffs:IsVisible())))
				-- (A real plate can't be measured: "Can't measure restricted regions", run qb323. Its shot is
				-- the check, looked at; and whether it has debuffs on it to show.)
				local icons = 0
				if liveDebuffs then
					local okK2, kids = pcall(function() return { liveDebuffs:GetChildren() } end)
					for _, kid in ipairs(okK2 and kids or {}) do
						local okV, shown = pcall(kid.IsShown, kid)
						if okV and shown == true then icons = icons + 1 end
					end
				end
				r:Log(("  your target's plate: measurable %s, its debuff icons shown %d"):format(tostring(gapL ~= nil), icons))
				if gapL then Check(gapL >= pad - 0.5, "your target's plate: the debuffs over its border and name") end
				r:Shot("your target's plate with Name in bar (" .. icons .. " debuffs)", nil)
				pcall(ns.OpenOptions, "Nameplate Quick")
				r:Sleep(1)
			else
				r:Log("  no target with a plate: the real plate not checked (nothing waited for)")
			end
		end },
		-- 11. The Quick tab's preview casting again and again, on your own settings (the user 2026-12-02: "visual
		-- glitch at the end of the cast ... the cast bar flashes up for a second but fine most of the time"; shots:
		-- at the end of the cast the bar over the health bar, the spell name and icon under it where the game puts
		-- them). Every frame for 9 s (three casts): where the cast bar sits against the health bar, the spell icon
		-- and name, and what ran just before a frame where the cast bar reaches the health bar: our cast style
		-- (ns.StylePlateCast, run by the preview at each new cast) or none. Nothing changed, nothing to do.
		{ key = "castloop", title = "every Nameplate tab's preview cast, frame by frame, on the settings in your shots", handsOff = true, run = function(r)
			if not (ns.OpenOptions and ns.CreatePlateQuickPage) then return r:Skip(NoStyle()) end
			if ns.noRealLayout then return r:Skip("no frames to watch offline") end
			pcall(ns.OpenOptions, "Nameplate Quick")
			r:Sleep(1.5)
			local page = ns.plateQuickPage
			local quickHolder = page and page.holder
			local quickPlate = quickHolder and quickHolder.gamePlate
			if not (quickPlate and quickPlate.gameCopy) then return r:Skip("no game plate on the Quick tab's preview") end
			if not ns.PlatePreviewStates(quickHolder).casting then quickHolder.ToggleState("casting") end
			-- (The setup in the user's shots, picked as the lists pick it (Studio.Set): run q5b5a on the user's
			-- settings then (Cast bar height 1, the spell icon the game's) saw no glitch. Name in bar on, Spell icon
			-- In bar (the spell name in it too), Cast bar height 7/8; your own settings set aside, put back after.)
			local db0 = ns.GetDB()
			local function Deep(t)
				if type(t) ~= "table" then return t end
				local out = {}
				for k, v in pairs(t) do out[k] = Deep(v) end
				return out
			end
			for _, key in ipairs({ "plateLayout", "plateLayoutData", "plateCastHeight", "plateCastIconSize", "plateCastTextSize",
				"plateCastIcon", "plateCastText" }) do
				local now = db0[key]
				r:Set(key, Deep(now))
			end
			local f = ns.Studio.frames.platequick
			local rowOf = {}
			for _, part in ipairs(f.parts) do
				for _, group in ipairs(part.groups) do
					for _, prop in ipairs(group.props) do
						for _, sw in ipairs(ns.PLATE_QUICK_SWITCHES) do
							if sw.label == prop.label then rowOf[sw.id] = { prop = prop, part = part, sw = sw } end
						end
					end
				end
			end
			local function Pick(id, value)
				local each = rowOf[id]
				if not each then return end
				page.editor:Pick(each.part.id)
				r:Sleep(0.2)
				ns.Studio.Set(f, each.prop, false, value, each.part)
				r:Sleep(0.4)
				page.Redraw()
				r:Sleep(0.4)
				r:Log(("  picked %s %s: reads %s"):format(id, tostring(value), tostring(ns.PlateQuickState(id))))
			end
			-- (Name in bar a switch: its own OnClick, as a click runs it.)
			if ns.PlateQuickState("nameIn") ~= "on" and rowOf.nameIn then
				page.editor:Pick(rowOf.nameIn.part.id)
				r:Sleep(0.3)
				local row = page.editor.body.rows[rowOf.nameIn.prop]
				local onClick = row and row.control and row.control:GetScript("OnClick")
				if onClick then onClick(row.control, "LeftButton") end
				r:Sleep(0.4)
				page.Redraw()
				r:Log("  clicked Name in bar: reads " .. tostring(ns.PlateQuickState("nameIn")))
			end
			Pick("castHeight", "sevenEighths")
			Pick("spellIcon", "inbar")
			r:Sleep(1)
			-- (Each Nameplate tab's preview in turn, 9 s each: run qea80 saw none on Quick's; the user's shots may be
			-- another tab's, every one has the guides now.)
			local function WatchTab(tabName, copy)
			local container = copy.HealthBarsContainer
			local health = container and (container.healthBar or container)
			local castBar = copy.CastBarsContainer and copy.CastBarsContainer.castBar
			local function Box(region)
				local ok, l, rt, b, t = pcall(function()
					local e = region:GetEffectiveScale()
					return region:GetLeft() * e, region:GetRight() * e, region:GetBottom() * e, region:GetTop() * e
				end)
				if ok and l then return l, rt, b, t end
			end
			local function Anchors(region)
				local out = {}
				local okN, n = pcall(region.GetNumPoints, region)
				for i = 1, (okN and n or 0) do
					local okP, p, rel, rp, x, y = pcall(region.GetPoint, region, i)
					if okP then
						local relName = rel == copy and "plate" or rel == health and "health bar" or rel == castBar and "cast bar"
							or castBar and rel == castBar.Icon and "spell icon" or rel == copy.CastBarsContainer and "cast bars' holder"
							or rel == container and "health bars' holder" or tostring(rel)
						out[#out + 1] = ("%s on %s's %s %s,%s"):format(tostring(p), relName, tostring(rp), S(x), S(y))
					end
				end
				return #out > 0 and table.concat(out, "; ") or "none"
			end
			-- (When our cast style ran: wrapped for the run, put back after.)
			local styled, styledAt = ns.StylePlateCast, nil
			ns.StylePlateCast = function(...)
				styledAt = GetTime()
				return styled(...)
			end
			local db = ns.GetDB()
			r:Log(("  your settings: Cast bar height %s, icon size %s, text size %s; Quick: name in bar %s, spell icon %s, spell name %s"):format(
				S(db.plateCastHeight), S(db.plateCastIconSize), S(db.plateCastTextSize), tostring(ns.PlateQuickState("nameIn")),
				tostring(ns.PlateQuickState("spellIcon")), tostring(ns.PlateQuickState("spellName"))))
			-- (Your Layout parts as saved, and where the copy's holders hang as it starts: run q5b23 found the spell
			-- icon pushed 12 to 118 down after step 9, the casts measured from there.)
			local lay = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts or {}
			local given = {}
			for key, part in pairs(lay) do
				local fields = {}
				for f, v in pairs(type(part) == "table" and part or {}) do fields[#fields + 1] = f .. "=" .. tostring(v) end
				if #fields > 0 then given[#given + 1] = key .. "(" .. table.concat(fields, ",") .. ")" end
			end
			table.sort(given)
			r:Log(("  your Layout (switch %s): %s"):format(tostring(db.plateLayout), #given > 0 and table.concat(given, " ") or "none"))
			r:Log(("  at the start: the cast bars' holder %s; the health bars' holder %s; the cast bar %s; the icon %s"):format(
				Anchors(copy.CastBarsContainer), Anchors(container), Anchors(castBar), Anchors(castBar.Icon)))
			local frames, over, logged, began = 0, 0, 0, GetTime()
			local overAt, firstOver, lastOver = {}, nil, nil
			local watcher = CreateFrame("Frame")
			watcher:SetScript("OnUpdate", function()
				local now = GetTime() - began
				frames = frames + 1
				local _, _, hb, ht = Box(health)
				local cl, cr, cb, ct = Box(castBar)
				if not (hb and cb) then return end
				-- (Reaching up into the health bar, past half a pixel.)
				if ct > hb + 0.5 then
					over = over + 1
					firstOver = firstOver or now
					lastOver = now
					local since = styledAt and (GetTime() - styledAt) or nil
					overAt[#overAt + 1] = since
					if logged < 12 then
						logged = logged + 1
						local okA, alpha = pcall(castBar.GetAlpha, castBar)
						local _, _, ib, it = Box(castBar.Icon)
						local _, _, tb, tt = Box(castBar.Text)
						r:Log(("    %.2f s: the cast bar %s..%s x %s..%s over the health bar's bottom %s (top %s); casting %s, value %s/%s, alpha %s; our cast style %s s before; spell icon %s..%s, name %s..%s; the cast bar's anchors %s; the icon's %s; the name's %s"):format(
							now, S(cl), S(cr), S(cb), S(ct), S(hb), S(ht), tostring(castBar.casting), S(castBar.value), S(castBar.maxValue),
							S(okA and alpha), since and ("%.3f"):format(since) or "never", S(ib), S(it), S(tb), S(tt),
							Anchors(castBar), Anchors(castBar.Icon), Anchors(castBar.Text)))
					end
				end
			end)
			r:Sleep(9)
			watcher:SetScript("OnUpdate", nil)
			ns.StylePlateCast = styled
			local soon = 0
			for _, since in ipairs(overAt) do if since and since < 1.5 then soon = soon + 1 end end
			r:Log(("  %s: %d frames watched, %d with the cast bar up in the health bar (first %s s, last %s s), %d of them within 1.5 s after our cast style ran"):format(
				tabName, frames, over, firstOver and ("%.2f"):format(firstOver) or "-", lastOver and ("%.2f"):format(lastOver) or "-", soon))
			r:Verdict(over == 0, ("%s: the preview's cast bar never up in the health bar over three casts (%d of %d frames)"):format(tabName, over, frames))
			end
			for _, tabName in ipairs({ "Nameplate Quick", "Nameplate Style", "Nameplate Layout", "Cast Bar Style" }) do
				if tabName ~= "Nameplate Layout" or not ns.isRetail then
					pcall(ns.OpenOptions, tabName)
					r:Sleep(1.5)
					local seen
					for _, h in ipairs(ns.PlateGuideHolders and ns.PlateGuideHolders() or {}) do
						local okV, v = pcall(h.IsVisible, h)
						if okV and v and h.gamePlate and h.gamePlate.gameCopy then seen = h end
					end
					if seen then
						if not ns.PlatePreviewStates(seen).casting and seen.ToggleState then seen.ToggleState("casting") end
						r:Sleep(0.5)
						r:Log("  watching " .. tabName .. "'s preview")
						WatchTab(tabName, seen.gamePlate.gameCopy)
						r:Shot(tabName .. ": the preview after its casts", { behind = _G.SettingsPanel })
					else
						r:Log("  " .. tabName .. ": no preview with the game's plate shown")
					end
				end
			end
			pcall(ns.OpenOptions, "Nameplate Quick")
		end },
		-- 12. Name size alone (the user 2026-12-02: "a setting for name size? it can feel kind of big in the bar";
		-- then "after combat it got smaller and then after a reset it stayed small", and "90% feels way smaller than
		-- it should be"). Its own step so a fix to it runs in seconds ("why have we done this test 100 times").
		-- The Quick tab's Name size picked as its list picks it: each share's font that share of 100%'s on the
		-- preview (and on your target's plate if you have one; nothing waited for), 100% back at the game's size,
		-- and not smaller pass after pass with an 80% of ours left on the name. Your own Name size put back after.
		{ key = "namesize", title = "Nameplate Quick's Name size: each share, 100% back, no shrinking pass after pass", handsOff = true,
			run = function(r)
			if not (ns.OpenOptions and ns.CreatePlateQuickPage) then return r:Skip(NoStyle()) end
			if ns.noRealLayout then return r:Skip("no fonts to measure offline") end
			local db = ns.GetDB()
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			r:Set("othersMarkLookTextSize", db.othersMarkLookTextSize)
			r:Log("  your Name size: " .. S(db.othersMarkLookTextSize))
			pcall(ns.OpenOptions, "Nameplate Quick")
			r:Sleep(1.5)
			local page = ns.plateQuickPage
			local plate = page and page.holder and page.holder.gamePlate
			local copy = plate and plate.gameCopy
			if not (copy and copy.name) then return r:Skip("no game plate on the Quick tab's preview") end
			local f = ns.Studio.frames.platequick
			local row
			for _, part in ipairs(f.parts) do
				for _, group in ipairs(part.groups) do
					for _, prop in ipairs(group.props) do
						if prop.label == ns.L["Name size"] then row = { prop = prop, part = part } end
					end
				end
			end
			if not row then return r:Skip("no Name size row on the Quick tab") end
			local function Pick(value)
				page.editor:Pick(row.part.id)
				r:Sleep(0.2)
				ns.Studio.Set(f, row.prop, false, value, row.part)
				r:Sleep(0.3)
				page.Redraw()
				r:Sleep(0.4)
				local state = ns.PlateQuickState("nameSize")
				r:Verdict(state == value, ("nameSize: %s picked, reads %s"):format(value, tostring(state)))
			end
			local function FontSize(region)
				local ok, _, size = pcall(region.GetFont, region)
				return ok and tonumber(size) or nil
			end
			local target = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
			local realName = target and target.UnitFrame and target.UnitFrame.name
			-- (100% first: the game's size, what every share is of.)
			Pick("s100")
			local base, realBase = FontSize(copy.name), realName and FontSize(realName)
			r:Log(("  100%%: the preview's name %s, your target's %s"):format(S(base), S(realBase)))
			for _, value in ipairs({ "s90", "s80", "s70" }) do
				Pick(value)
				local size, real = FontSize(copy.name), realName and FontSize(realName)
				local share = ({ s90 = 0.9, s80 = 0.8, s70 = 0.7 })[value]
				r:Log(("  %s: the preview's name %s, your target's %s"):format(value, S(size), S(real)))
				r:Verdict(size and base and math.abs(size / base - share) <= 0.03, ("Name size %s: the preview's name %s of 100%%'s"):format(
					value, S(size and base and size / base)))
				if realBase then
					r:Verdict(real and math.abs(real / realBase - share) <= 0.03, ("Name size %s: your target's name %s of 100%%'s"):format(
						value, S(real and real / realBase)))
				end
				if value == "s80" then r:Shot("Name size 80%", { behind = _G.SettingsPanel }) end
			end
			-- (100% again: the game's size back, run q0036 had 9 where the game had 17.5.)
			Pick("s100")
			local back1 = FontSize(copy.name)
			r:Verdict(back1 and base and math.abs(back1 - base) < 0.1, ("100%% again: the preview's name the game's size %s (was %s)"):format(
				S(back1), S(base)))
			if realBase then
				local realBack = FontSize(realName)
				r:Verdict(realBack and math.abs(realBack - realBase) < 0.1, ("100%% again: your target's name %s (was %s)"):format(
					S(realBack), S(realBase)))
			end
			if not realName then r:Log("  no target's plate: the real name left out") end
			-- (80% after 100% put the name back, as after a Reset: run q6bb8 had it stay 17.5 there, the name's own
			-- size set on it winning over our font.)
			Pick("s80")
			local afterReset = FontSize(copy.name)
			local okO, nowObject = pcall(copy.name.GetFontObject, copy.name)
			r:Log(("  80%% after 100%%: %s, its font object %s"):format(S(afterReset),
				tostring(okO and nowObject and nowObject.GetName and nowObject:GetName())))
			r:Verdict(afterReset and base and math.abs(afterReset / base - 0.8) <= 0.03, ("80%% after 100%% put it back: %s of the game's"):format(
				S(afterReset and base and afterReset / base)))
			Pick("s100")
			-- (Not smaller pass after pass: an 80% of ours put on the name with nothing kept of the game's, as Name
			-- Style's pass could leave it; then 80%, 90%, 80% picked and 100%: 80% of the game's size, not 64%, and
			-- the game's size again.)
			if base and ns.SetPlateNameFont and ns.PlateNameOwnFont then
				local object, file, own = ns.PlateNameOwnFont(copy.name)
				r:Log(("  the name's own font: %s at %s"):format(tostring(file), S(own)))
				pcall(ns.SetPlateNameFont, copy.name, object or _G.SystemFont_NamePlate or _G.GameFontNormal, file, own or base, 0.8)
				local _, _, afterOurs = ns.PlateNameOwnFont(copy.name)
				r:Verdict(afterOurs and math.abs(afterOurs - base) < 0.1, ("with our 80%% on it, the name's own size read %s (the game's %s)"):format(
					S(afterOurs), S(base)))
				Pick("s80")
				Pick("s90")
				Pick("s80")
				local again = FontSize(copy.name)
				r:Verdict(again and math.abs(again / base - 0.8) <= 0.03, ("Name size 80%% after passes: %s of the game's (not 0.64)"):format(
					S(again and again / base)))
				Pick("s100")
				local back = FontSize(copy.name)
				r:Verdict(back and math.abs(back - base) < 0.1, ("100%% after the passes: the game's size %s (was %s)"):format(S(back), S(base)))
			end
		end },
		-- 13. The spell name in the cast bar on its bottom (the user 2026-12-02, two shots: on the bar's middle it
		-- reached up over the health bar). Its own short step (quickpage is 3 minutes; the user: only run what you
		-- need). Run q2dba (quickpage) had it on the bottom in every case; its one fail, a pick again moving it
		-- 0.15 px once (Spell icon In bar works the move out from the game's heights, a pick measures the preview).
		{ key = "spellbottom", title = "Nameplate Quick: the spell name on the cast bar's bottom, both In bar ways, each height",
			handsOff = true, run = function(r)
			if not (ns.OpenOptions and ns.CreatePlateQuickPage) then return r:Skip(NoStyle()) end
			if ns.noRealLayout then return r:Skip("no fonts to measure offline") end
			local db = ns.GetDB()
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			r:Set("plateCastStyle", true)
			r:Set("styleOverrides", true)
			r:Set("plateLayout", false)
			r:Set("plateLayoutData", {})
			for _, key in ipairs({ "plateCastHeight", "plateCastIconSize", "plateCastTextSize", "plateCastIcon", "plateCastText" }) do
				r:Set(key, ns.DEFAULTS[key])
			end
			if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
			if ns.RefreshPlateCastStyle then ns.RefreshPlateCastStyle() end
			pcall(ns.OpenOptions, "Nameplate Quick")
			r:Sleep(1.5)
			local page = ns.plateQuickPage
			local holder = page and page.holder
			local copy = holder and holder.gamePlate and holder.gamePlate.gameCopy
			local cast = copy and copy.CastBarsContainer and copy.CastBarsContainer.castBar
			if not (cast and cast.Text) then return r:Skip("no game plate with a cast bar on the Quick tab's preview") end
			if not ns.PlatePreviewStates(holder).casting then holder.ToggleState("casting") end
			local f = ns.Studio.frames.platequick
			local rowOf = {}
			for _, part in ipairs(f.parts) do
				for _, group in ipairs(part.groups) do
					for _, prop in ipairs(group.props) do
						for _, sw in ipairs(ns.PLATE_QUICK_SWITCHES) do
							if sw.label == prop.label then rowOf[sw.id] = { prop = prop, part = part } end
						end
					end
				end
			end
			if not (rowOf.spellName and rowOf.spellIcon and rowOf.castHeight) then return r:Skip("no Spell name, Spell icon or Cast bar height row") end
			local function Pick(id, value)
				page.editor:Pick(rowOf[id].part.id)
				r:Sleep(0.2)
				ns.Studio.Set(f, rowOf[id].prop, false, value, rowOf[id].part)
				r:Sleep(0.3)
				page.Redraw()
				r:Sleep(0.4)
				local state = ns.PlateQuickState(id)
				r:Verdict(state == value, ("%s: %s picked, reads %s"):format(id, value, tostring(state)))
			end
			local function Y()
				local parts = db.plateLayoutData and db.plateLayoutData.all and db.plateLayoutData.all.parts
				return parts and parts.castText and parts.castText.y
			end
			local function Box(region)
				local ok, b, t = pcall(function()
					local e = region:GetEffectiveScale()
					return region:GetBottom() * e, region:GetTop() * e
				end)
				if ok and b then return b, t end
			end
			-- The letters (not the text's box), bottom and top on screen, by its JustifyV.
			local function Letters()
				local tb, tt = Box(cast.Text)
				local okH, h = pcall(function() return cast.Text:GetStringHeight() * cast.Text:GetEffectiveScale() end)
				if not (tb and okH and type(h) == "number") then return nil end
				local v = cast.Text:GetJustifyV()
				local lb = v == "TOP" and tt - h or v == "BOTTOM" and tb or (tb + tt) / 2 - h / 2
				return lb, lb + h
			end
			-- Shorter than the bar: the letters' bottom on its bottom; taller: their top on its top. Never over its top.
			local function OnBottom(what)
				local lb, lt = Letters()
				local cb, ct = Box(cast)
				local ok = lb and cb and (lt - lb <= ct - cb and math.abs(lb - cb) < 1 and lt <= ct + 0.5
					or lt - lb > ct - cb and math.abs(lt - ct) < 1)
				r:Verdict(ok, ("%s: the spell name on the cast bar's bottom (letters %s to %s, bar %s to %s, y %s)"):format(
					what, S(lb), S(lt), S(cb), S(ct), S(Y())))
			end
			Pick("castHeight", "game")
			Pick("spellIcon", "default")
			Pick("spellName", "default")
			Pick("spellName", "inbar")
			OnBottom("Spell name In bar")
			r:Shot("Spell name In bar, on the bar's bottom", { behind = _G.SettingsPanel })
			Pick("spellIcon", "inbar")
			OnBottom("Spell icon In bar")
			-- Picked again, twice: no move (runs q2dba and q139a, measured again each time: -2.50, -2.80, -2.10;
			-- on the bottom already within half a unit, it's kept now).
			local y0 = Y()
			Pick("spellName", "inbar")
			local y1 = Y()
			Pick("spellName", "inbar")
			local y2 = Y()
			r:Verdict(y0 == y1 and y1 == y2, ("Spell name In bar picked again twice: no move (y %s, %s, %s)"):format(S(y0), S(y1), S(y2)))
			OnBottom("Spell name In bar picked again")
			for _, value in ipairs({ "half", "sevenEighths", "game" }) do
				Pick("castHeight", value)
				OnBottom("Cast bar height " .. value)
			end
			r:Shot("Spell icon In bar, the name on the bar's bottom", { behind = _G.SettingsPanel })
			-- The icon out of the bar: the name's move taken back, the game's spot.
			Pick("spellIcon", "default")
			r:Verdict(Y() == nil and ns.PlateQuickState("spellName") == "default",
				("Spell icon Default: the spell name the game's again (y %s, reads %s)"):format(S(Y()), tostring(ns.PlateQuickState("spellName"))))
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
		-- (The user 2026-12-03: "when i open it from the nav panel it takes me to default". Style >
		-- Interface > Nameplates > Nameplates in the left list, as a click opens it: Quick, its first tab,
		-- with no tab saved; Default once you've picked it. Your saved tab put back after.)
		-- (The Nameplates icon's looks its Style tab since 2026-12-11: its line opens Show with
		-- nothing saved, a look once picked. Saved under the Nameplates icon.)
		{ key = "navline", title = "Interface > Nameplates in the left list opens Show, Default once picked", handsOff = true,
			run = function(r)
			if not (ns.OpenOptions and ns.SettingsPageCanvas and ns.HubTileShowing) then return r:Skip(NoStyle()) end
			local db = ns.GetDB()
			r:Set("styleGeneral", true)
			db.hubLastTab = db.hubLastTab or {}
			local saved = db.hubLastTab["Nameplates"]
			r:Log("  your saved Nameplates tab: " .. S(saved))
			local LINE = "UI Manager/Nameplates/Nameplates"
			local function Showing()
				for _, name in ipairs({ "Nameplates", "Nameplate Quick", "Nameplate Style", "Nameplate Layout", "Cast Bar Style" }) do
					local canvas = ns.SettingsPageCanvas(name)
					local shown = canvas and ns.HubTileShowing(canvas)
					if shown and canvas:IsVisible() then return shown end
				end
			end
			local function FromLine(wanted, text)
				if _G.SettingsPanel and _G.SettingsPanel:IsShown() then pcall(HideUIPanel, _G.SettingsPanel) end
				r:Sleep(0.5)
				pcall(ns.OpenOptions, LINE)
				local openedAt = GetTime()
				r:WaitFor(nil, { handsOff = true, check = function()
					if Showing() == wanted then return "up" end
					if GetTime() - openedAt > 5 then return "timeout" end
				end })
				r:Verdict(Showing() == wanted, text .. " (" .. S(Showing()) .. ")")
				r:Shot(text, nil)
			end
			db.hubLastTab["Nameplates"] = nil
			FromLine("Nameplates", "no tab saved: the left list's Nameplates line opens Show")
			pcall(ns.OpenOptions, "Nameplate Style")
			r:Sleep(0.5)
			r:Verdict(db.hubLastTab["Nameplates"] == "Nameplate Style", "Default picked is saved (" .. S(db.hubLastTab["Nameplates"]) .. ")")
			FromLine("Nameplate Style", "Default picked: the line opens Default again")
			db.hubLastTab["Nameplates"] = saved
		end },
		-- (The user 2026-12-04: "i want class icon in quick settings ... i also need to be able to see it in
		-- previewer". Quick > Parts' Class icon (who: the Icons page's Always ticks) and Class icon side (Layout's
		-- Class icon part). From the Hostile sample, a pick turns the preview to a player with the icon; the
		-- preview's stand-in follows the rows (Hidden gone, Friends on a friendly player); Right past the level box.)
		{ key = "quickclassicon", title = "Nameplate Quick's Class icon and Class icon side on the preview", handsOff = true,
			run = function(r)
			if not (ns.OpenOptions and ns.CreatePlateQuickPage) then return r:Skip(NoStyle()) end
			-- (Parked, the user 2026-12-04: "hide the class icon option for now". Its rows hidden: nothing to pick.)
			for _, sw in ipairs(ns.PLATE_QUICK_SWITCHES) do
				if sw.id == "classIcon" and sw.parked then return r:Skip("Class icon's rows are parked (hidden)") end
			end
			local db = ns.GetDB()
			r:Set("styleGeneral", true)
			r:Set("handlePlateStyle", true)
			r:Set("handlePlateIcons", true)
			r:Set("plateIconAlwaysClassEnemy", true)
			r:Set("plateIconAlwaysClassFriendly", false)
			r:Set("plateLayout", false)
			r:Set("plateLayoutData", {})
			if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
			pcall(ns.OpenOptions, "Nameplate Quick")
			r:Sleep(1.5)
			local page = ns.plateQuickPage
			local holder = page and page.holder
			local plate = holder and holder.gamePlate
			local copy = plate and plate.gameCopy
			if not (copy and holder.PickSample) then return r:Skip("no game plate on the Quick tab's preview") end
			local panel = _G.SettingsPanel
			local f = ns.Studio.frames.platequick
			local rowOf = {}
			for _, part in ipairs(f.parts) do
				for _, group in ipairs(part.groups) do
					for _, prop in ipairs(group.props) do
						for _, sw in ipairs(ns.PLATE_QUICK_SWITCHES) do
							if sw.label == prop.label then rowOf[sw.id] = { prop = prop, part = part } end
						end
					end
				end
			end
			if not (rowOf.classIcon and rowOf.classIconSide) then return r:Verdict(false, "no Class icon or Class icon side row") end
			local function Pick(id, value)
				page.editor:Pick(rowOf[id].part.id)
				r:Sleep(0.2)
				ns.Studio.Set(f, rowOf[id].prop, false, value, rowOf[id].part)
				r:Sleep(0.3)
				page.Redraw()
				r:Sleep(0.4)
				local state = ns.PlateQuickState(id)
				r:Verdict(state == value, ("%s: %s picked, reads %s"):format(id, value, S(state)))
			end
			local function Icon() return copy.cinematicClassIcon end
			local function IconShown()
				local icon = Icon()
				return icon ~= nil and icon:IsVisible() and icon:GetAlpha() > 0.5
			end
			local function Unit() return S(plate.kind) .. " (sample " .. S(holder.sample) .. ")" end
			holder.PickSample(1)
			page.Redraw()
			r:Sleep(0.4)
			r:Verdict(ns.PlateQuickState("classIcon") == "enemies", "Class icon starts on Enemies: " .. S(ns.PlateQuickState("classIcon")))
			r:Verdict(not IconShown(), "the Hostile sample (an NPC): no class icon, " .. Unit())
			Pick("classIcon", "both")
			r:Verdict(plate.kind == "enemy player" and IconShown(), "Both picked on an NPC: the preview turns to an enemy player, its icon shown: " .. Unit())
			r:Shot("Quick: Class icon Both, the preview an enemy player", { behind = panel })
			Pick("classIcon", "hidden")
			r:Verdict(not IconShown(), "Hidden: the icon gone from the preview, " .. Unit())
			Pick("classIcon", "friends")
			r:Verdict(plate.kind == "friendly player" and IconShown(), "Friends: a friendly player, its icon shown: " .. Unit())
			r:Verdict(not ns.PlateIconWanted("ClassEnemy", true) and ns.PlateIconWanted("ClassFriendly", true),
				"Friends: the Icons page's rows, friendly on, enemy off")
			Pick("classIcon", "enemies")
			r:Verdict(plate.kind == "enemy player" and IconShown(), "Enemies: an enemy player, its icon shown: " .. Unit())
			-- Side: Right, past the level box (Layout's switch on with it); Top, over the name; Left back.
			Pick("classIconSide", "right")
			r:Verdict(db.plateLayout == true, "Class icon side Right: Layout's switch on")
			local icon, box = Icon(), copy.PlayerLevelDiffFrame
			-- (PROBE, run q5441: Right and Top left the icon at its own spot left of the bar. The layout the preview
			-- used, the copy's own, what All plates has, the switch, and the icon's anchors.)
			local function Part(layout) local p = type(layout) == "table" and type(layout.parts) == "table" and layout.parts.classIcon
				return type(p) == "table" and ("to=%s side=%s gap=%s"):format(S(p.to), S(p.side), S(p.gap)) or "none" end
			local function IconAnchors()
				local out = {}
				local okN, n = pcall(icon.GetNumPoints, icon)
				for i = 1, (okN and n or 0) do
					local p, rel, rp, x, y = icon:GetPoint(i)
					out[#out + 1] = ("%s on %s %s %s,%s"):format(S(p), rel == box and "level box" or rel == copy.name and "name"
						or rel == copy.HealthBarsContainer and "bar container" or S(rel and rel.GetName and rel:GetName() or rel), S(rp), S(x), S(y))
				end
				return table.concat(out, "; ")
			end
			if icon then
				r:Log(("  PROBE right: StyleOn(plateLayout) %s; sample kind %s; preview layout %s; copy's layoutNow %s; all %s; anchors %s; measuring %s"):format(
					S(ns.StyleOn and ns.StyleOn("plateLayout")), S(holder.SampleKind and holder.SampleKind()), Part(holder.previewLayout),
					Part(plate.layoutNow), Part(ns.PlateLayoutFor and ns.PlateLayoutFor("player")), IconAnchors(), S(plate.measuring)))
			end
			local il, bl = icon and icon:GetLeft(), box and box:GetRight()
			r:Verdict(il and bl and il >= bl - 0.5, ("Right: the icon's left %s past the level box's right %s"):format(S(il), S(bl)))
			-- (Run q29fd's shot: with the level box hidden (Level box off) the icon ran off the preview's right edge,
			-- cut by its clip: the fit didn't count it. Inside the preview, the box shown and hidden.)
			local stage = page.preview
			-- (On screen: each times its own effective scale. Run q5d0a compared the icon's own units (the plate drawn at
			-- 1.6) with the preview's and failed while its shot had the icon inside.)
			local function Screen(frame)
				local e = frame:GetEffectiveScale()
				local l, rt, b, t = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
				if not (l and e) then return nil end
				return l * e, rt * e, b * e, t * e
			end
			local function Inside(what)
				local l, rt, b, t = Screen(icon)
				local sl, sr, sb, st = Screen(stage)
				r:Verdict(l and sl and l >= sl - 0.5 and rt <= sr + 0.5 and b >= sb - 0.5 and t <= st + 0.5,
					("%s: the icon %s..%s x %s..%s inside the preview %s..%s x %s..%s"):format(what, S(l), S(rt), S(b), S(t),
					S(sl), S(sr), S(sb), S(st)))
			end
			if icon and stage then
				Inside("Right, the level box " .. (ns.PlateQuickState("levelBox") == "off" and "hidden" or "shown"))
				r:Set("styleOver_platePartLevel", ns.PlateQuickState("levelBox") == "off" and "row" or "hide")
				page.Redraw()
				r:Sleep(0.4)
				Inside("Right, the level box " .. (ns.PlateQuickState("levelBox") == "off" and "hidden" or "shown"))
				r:Shot("Quick: Class icon side Right, the level box switched", { behind = panel })
			end
			r:Shot("Quick: Class icon side Right", { behind = panel })
			Pick("classIconSide", "above")
			local ib, nt = icon and icon:GetBottom(), copy.name and copy.name:GetTop()
			r:Verdict(ib and nt and ib >= nt - 0.5, ("Top: the icon's bottom %s over the name's top %s"):format(S(ib), S(nt)))
			Pick("classIconSide", "left")
			local ir, barL = icon and icon:GetRight(), copy.HealthBarsContainer and copy.HealthBarsContainer:GetLeft()
			r:Verdict(ir and barL and ir <= barL + 0.5, ("Left: the icon's right %s left of the bar's left %s"):format(S(ir), S(barL)))
			holder.PickSample(1)
			page.Redraw()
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
