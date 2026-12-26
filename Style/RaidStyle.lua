-- Interface > Party & Raid > Style's look (its page: RaidPage.lua): how the
-- game's compact frames look, the raid's, the party's when the game draws it
-- raid-style, and retail's arena frames: their health bar's texture, border
-- and color, their background, and their names' color, font, outline and size.
-- One look for all, and for each group what was changed on it alone (as the
-- Unit frames page's). Which parts show: the Standard
-- Frames page's party and raid rows (Frames.lua). The bars and names are
-- dressed by the Unit frames page's code (UnitStyle.lua), reading this
-- page's settings (rf...) as its own (uf...).

local _, ns = ...
local CreateFrame, hooksecurefunc = ns.TimedFile("Style/RaidStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.rfStyle = false -- (off to start, the game's look: StylePages.lua's STYLE_GAME_OFF)

local GROUPS = { { "RAID", "Raid" }, { "PARTY", "Party" }, { "ARENA", "Arena" } }

local KEYS = {
	rfTexture = "general",       -- the health bar's fill (ns.StyleTexturePath)
	rfBorder = "general",        -- each frame's border: "game", "none", "thin", "thick", "custom" (ns.StyleBorder)
	rfBorderSize = 1, rfBorderR = 0, rfBorderG = 0, rfBorderB = 0,
	rfBack = 0.5,                -- the dark behind the bar, with a border of ours
	rfGround = 1,                -- the game's background behind each frame, its opacity
	rfGroundColor = "game",      -- ...and its color: "game" or "custom" (a tint over it)
	rfGroundR = 0.3, rfGroundG = 0.3, rfGroundB = 0.45,
	rfHealthColor = "game",      -- the health bar: "game", "class" (class or reaction) or "custom"
	rfHealthR = 0.2, rfHealthG = 0.8, rfHealthB = 0.4,
	rfHealthMidR = 1, rfHealthMidG = 0.8, rfHealthMidB = 0.1,     -- By health ("health"): its color at half,
	rfHealthLowR = 0.9, rfHealthLowG = 0.15, rfHealthLowB = 0.15, -- ...and empty (full: rfHealthR/G/B)
	rfGradient = "off",          -- the health bar's gradient: "off", "shade" (to a darker one of its color) or "on" (to rfGrad's)
	rfGradR = 0.1, rfGradG = 0.1, rfGradB = 0.1,
	rfGradDir = "right",         -- ...which way: "right" (its color at the left), "left" or "down" (its color at the top)
	rfNameColor = "game",        -- the name: "game", "class", "white" or "theme" (its accent)
	rfFont = "general",          -- the name's font (ns.QUEST_ITEM_FONTS' names)
	rfOutline = -1,              -- ...outline: 0 none, 1 thin, 2 thick (-1: General's)
	rfNameSize = 1,              -- ...times its usual size
	rfShadow = "general",        -- ...shadow: "game", "on" or "none" (ns.SetTextShadow; general: General's)
}
local SHARED = { rfTexture = { "texture", "game" }, rfFont = { "font", "game" }, rfOutline = { "outline", 0 },
	rfShadow = { "shadow", "game" }, rfBorder = { "border", "game" } }

for key, value in pairs(KEYS) do DEFAULTS[key] = value end
for key, entry in pairs(SHARED) do
	local shared = ns.SHARED_STYLE
	shared[key] = { kind = entry[1], own = entry[2] }
	if entry[1] == "border" then
		for _, part in ipairs({ "Size", "R", "G", "B" }) do
			shared[key .. part] = { kind = part == "Size" and "borderSize" or "border" .. part, follows = key }
		end
	end
end
-- (A group's own: <key>_<ID>, its border's size and color rfBorder_<ID><part>; no default and nothing shared,
-- empty means all groups': ns.CastPlateDefault, PlateCastStyle.lua. Since 2026-12-26; a whole copy before.)
for _, group in ipairs(GROUPS) do DEFAULTS["rfOwn_" .. group[1]] = false end

-- A group's look, read as the Unit frames page's keys (ufTexture -> rfTexture...): each setting its own where
-- set, while rfOwn_<ID> is on (a theme picked turns it off), else all groups'.
-- (Each name's rf one kept: made anew on every read before.)
local views, rfNames = {}, {}
local function View(id)
	local view = views[id]
	if not view then
		local gate, ownKeys = "rfOwn_" .. id, {}
		for key in pairs(KEYS) do ownKeys[key] = ns.OwnLookKey(key, id) end
		view = setmetatable({}, { __index = function(_, asked)
			if asked == "isTile" then return true end -- (tall: no bar shapes, UnitStyle.lua)
			local key = rfNames[asked]
			if not key then
				key = asked:gsub("^uf", "rf")
				rfNames[asked] = key
			end
			local db = ns.db
			if db and db[gate] and ownKeys[key] and ns.StyleOn("rfStyle") then
				local mine = ns.OwnLookValue(db, ownKeys, key)
				if mine ~= nil then return mine end
			end
			return ns.StyleLook("rfStyle")[key]
		end })
		views[id] = view
	end
	return view
end
ns.RaidStyleView = View

-- Which group a compact frame is in, by its name (nil: not one of these,
-- like a nameplate's on the classic clients).
local function GroupOf(frame)
	local ok, name = pcall(ns.Name, frame)
	if not (ok and type(name) == "string") then return nil end
	if name:find("^CompactPartyFrame") then return "PARTY" end
	if name:find("^CompactArenaFrame") then return "ARENA" end
	if name:find("^CompactRaid") then return "RAID" end
end

-- Every compact frame up now.
local function Members()
	local list = {}
	local function Add(frame)
		if frame and ns.Reachable(frame) then list[#list + 1] = frame end
	end
	for i = 1, 5 do
		Add(_G["CompactPartyFrameMember" .. i])
		Add(_G["CompactPartyFramePet" .. i])
		Add(_G["CompactArenaFrameMember" .. i])
	end
	for i = 1, 40 do Add(_G["CompactRaidFrame" .. i]) end
	for group = 1, 8 do
		for member = 1, 5 do Add(_G["CompactRaidGroup" .. group .. "Member" .. member]) end
	end
	return list
end

local BORDERS = { "horizTopBorder", "horizBottomBorder", "vertLeftBorder", "vertRightBorder" }
local touched = setmetatable({}, { __mode = "k" }) -- texture -> true, while we've set its alpha
local function SetAlphaOf(texture, alpha)
	if not (texture and texture.SetAlpha) then return end
	if alpha ~= 1 then
		touched[texture] = true
		texture:SetAlpha(alpha)
	elseif touched[texture] then
		touched[texture] = nil
		texture:SetAlpha(1)
	end
end

-- The game's background tinted as the page says, or the theme's color where
-- it says the game's (Interface Recolor's Background row); untinted: back to
-- the game's own tint, kept from before ours. (The game's art is light, made
-- dark by its tint: the theme's pale ring color over it came out a bright patch
-- where health was missing, on Forever. The theme's is a dark shade of it.)
local THEME_SHADE = 0.22
local tinted = setmetatable({}, { __mode = "k" }) -- texture -> the game's tint, while we've tinted it
local function TintOf(texture, view, recolor)
	if not (texture and texture.SetVertexColor) then return end
	-- (recolor: Interface Recolor has a ring to give; else not asked, nothing made.)
	local theme = recolor and not (view and view.ufGroundColor == "custom") and ns.RecolorOf and ns.RecolorOf("irRaidGround")
	local r, g, b
	if view and view.ufGroundColor == "custom" then
		r, g, b = view.ufGroundR or 1, view.ufGroundG or 1, view.ufGroundB or 1
	elseif theme then
		r, g, b = theme[1] * THEME_SHADE, theme[2] * THEME_SHADE, theme[3] * THEME_SHADE
	end
	if r then
		if not tinted[texture] then
			local or_, og, ob = texture:GetVertexColor()
			local readable = type(or_) == "number" and type(og) == "number" and type(ob) == "number"
				and not (issecretvalue and (issecretvalue(or_) or issecretvalue(og) or issecretvalue(ob)))
			tinted[texture] = readable and { or_, og, ob } or { 1, 1, 1 }
		end
		texture:SetVertexColor(r, g, b, 1)
	elseif tinted[texture] then
		local own = tinted[texture]
		tinted[texture] = nil
		texture:SetVertexColor(own[1], own[2], own[3], 1)
	end
end

local dressing = false
local skinned = setmetatable({}, { __mode = "k" }) -- health bar -> true, once it has our border's pieces
local valueHooked = setmetatable({}, { __mode = "k" }) -- health bar -> true, once By health follows its value
-- (Frames dressed with Raid Style or Interface Recolor on: put back once as
-- both go off, then left be. Audit 2026-11-25: with both off every member's
-- update still ran all of Dress, from the game's hooks.)
local dressed = setmetatable({}, { __mode = "k" })
-- One compact frame as its group's look says.
-- [frame] = its group (GroupOf), false for none: a frame's name never changes. The game runs these hooks for
-- nameplates too (their unit frames are compact ones): ~7 a frame turning in a crowd, each asking both
-- switches and the frame's name before finding it isn't ours. Asked first now. (The turning bench, 2026-12-03.)
local memberOf = setmetatable({}, { __mode = "k" })

-- On but at the game's look costs what off does (the user, 2026-12-03: "if I
-- have styling on but everything defaulted to game, that should have no
-- effect on performance"; Tools/inert-plan.md). Live(): whether a group's look
-- isn't the game's (this page on), or Interface Recolor has a theme's ring to
-- lay on these frames; kept (Core.lua's ns.SettingsGate). While it's no and
-- nothing of ours is left on a frame, the page rests: the game's hooks are
-- out on their first line (set only once it's first live), its events not
-- listened to. Fix card Tools/audits/2026-12-03-inert-unit-styles.md.
local rfChanged, recolorOn, byHealthAny = false, false, false
local function ViewChanged(view)
	if view.ufTexture ~= "game" or view.ufBorder ~= "game" or view.ufHealthColor ~= "game" then return true end
	local grad = view.ufGradient
	if grad == "on" or grad == "shade" then return true end
	if view.ufNameColor ~= "game" or view.ufFont ~= "game" or (tonumber(view.ufOutline) or 0) > 0 then return true end
	if (tonumber(view.ufNameSize) or 1) ~= 1 then return true end
	if view.ufShadow ~= nil and view.ufShadow ~= "game" then return true end
	return (tonumber(view.ufGround) or 1) ~= 1 or view.ufGroundColor == "custom"
end
local function AnyChanged()
	rfChanged, byHealthAny = false, false
	recolorOn = (ns.StyleOn("irStyle") and ns.ThemeRing()) and true or false
	if ns.StyleOn("rfStyle") then
		-- (A theme's veil over the fill: DressThemeVeil, with the page's look on.)
		local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
		rfChanged = (theme and theme.panel) and true or false
		for _, group in ipairs(GROUPS) do
			local view = View(group[1])
			if view.ufHealthColor == "health" then byHealthAny = true end
			if ViewChanged(view) then rfChanged = true end
		end
	end
	return rfChanged or recolorOn
end
local Live = ns.SettingsGate and ns.SettingsGate(AnyChanged) or AnyChanged
local resting = true -- (nothing to do: not live, nothing of ours on a frame)
local function AnyOn()
	return (ns.StyleOn("rfStyle") or ns.StyleOn("irStyle")) and Live()
end
ns.RaidStyleLive = Live -- (for the offline matrix)
function ns.RaidStyleResting() return resting end
local recolored = setmetatable({}, { __mode = "k" }) -- frame -> true, while Recolor's tint may be on its borders

local function Dress(frame)
	if resting or dressing or not frame then return end
	local id = memberOf[frame]
	if id == false then return end
	local any = AnyOn()
	if not (any or dressed[frame]) then return end
	if not ns.Reachable(frame) then return end
	if id == nil then
		id = GroupOf(frame) or false
		memberOf[frame] = id
	end
	if not id then return end
	dressed[frame] = any or nil -- (Audit 2026-11-25)
	-- (The page's look only when it isn't the game's: at the game's, as off,
	-- nothing of its written, Recolor's alone. 2026-12-03.)
	local active = any and rfChanged and ns.StyleOn("rfStyle")
	local view = active and View(id) or nil
	-- (Recolor's colors asked only with a ring to give, or to put one back.)
	local recolor = any and recolorOn
	local reborder = recolor or recolored[frame]
	recolored[frame] = recolor or nil
	local unit = frame.displayedUnit or frame.unit
	dressing = true
	-- (Our border's pieces are made out of fights only: these frames are the
	-- game's secure buttons. Colors and textures can change any time.)
	local health = frame.healthBar
	if health and (not InCombatLockdown() or not view or view.ufBorder == "game" or skinned[health]) then
		local r, g, b
		if view and view.ufHealthColor == "class" then
			r, g, b = ns.UnitStyleColor(unit)
		elseif view and (view.ufHealthColor == "custom" or view.ufHealthColor == "health") then
			r, g, b = view.ufHealthR, view.ufHealthG, view.ufHealthB
		else
			-- (Interface Recolor's Health bars row: where this page says the game's.)
			local theme = recolor and ns.RecolorOf and ns.RecolorOf("irRaidHealth")
			if theme then r, g, b = theme[1], theme[2], theme[3] end
		end
		-- (By health draws its own fade, over the curve's color: ByHealth.)
		local byHealth = view and view.ufHealthColor == "health"
		ns.UnitStyleDressBar(health, view, r, g, b, nil, nil, not byHealth and ns.UnitStyleFade(view) or nil)
		ns.UnitStyleByHealth(health, view, unit, ns.UnitStyleFade(view))
		-- (By health: its color again as its health changes. The frame's
		-- unit read then: these frames change hands.)
		if not valueHooked[health] then
			valueHooked[health] = true
			-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
			local Timed = ns.Profiled("Raid health color", function(self)
				if not ns.StyleOn("rfStyle") then return end
				local id = memberOf[frame]
				local now = id and View(id)
				if not (now and now.ufHealthColor == "health") then return end
				dressing = true
				ns.UnitStyleByHealth(self, now, frame.displayedUnit or frame.unit, ns.UnitStyleFade(now))
				dressing = false
			end)
			-- (Out first unless a group's look is by health: kept by Live, above,
			-- not the frame's name and look read on every member's health change.)
			hooksecurefunc(health, "SetValue", function(self)
				if dressing or resting or not byHealthAny then return end
				Timed(self)
			end)
		end
		-- (A new fill comes back on the bar's usual layer, over the role icon: the
		-- game keeps it lower down.)
		local fill = view and health:GetStatusBarTexture()
		if fill and fill.SetDrawLayer then fill:SetDrawLayer("BORDER") end
		ns.DressThemeVeil(health, view and "raid")
		if view and view.ufBorder ~= "game" then skinned[health] = true end
	end
	ns.UnitStyleDressName(frame.name, view, unit)
	-- (The game's border round the frame faded out for ours; its background as
	-- the page says.)
	local ours = view and view.ufBorder ~= "game"
	for _, field in ipairs(BORDERS) do
		SetAlphaOf(frame[field], ours and 0 or 1)
		-- (The game's, in the theme's color: Interface Recolor's Frame color row.)
		if reborder and ns.RecolorTexture and frame[field] then ns.RecolorTexture(frame[field], "irRaidFrame") end
	end
	TintOf(frame.background, view, recolor)
	SetAlphaOf(frame.background, view and tonumber(view.ufGround) or 1)
	dressing = false
	ns.raidLeft.Keep(frame)
end

-- The health bar's color as a dress left it: the game's
-- CompactUnitFrame_UpdateHealthColor setting the same again (it runs on each
-- health change, CompactUnitFrame_UpdateHealth) has nothing for us to put
-- back, so no whole dress for it. ~10 dresses a second solo at rest, /perf
-- 2026-12-03. ns.perfOld.raidIdle: each call dressed, as before.
ns.raidLeft = { colors = setmetatable({}, { __mode = "k" }), labels = {} }
local function Plain(value) return not (issecretvalue and issecretvalue(value)) and type(value) == "number" end
function ns.raidLeft.Keep(frame)
	local health = frame.healthBar
	if not (health and health.GetStatusBarColor) then return end
	local r, g, b = health:GetStatusBarColor()
	local left = ns.raidLeft.colors[health]
	if not (Plain(r) and Plain(g) and Plain(b)) then
		if left then left[1] = nil end
		return
	end
	if not left then
		left = {}
		ns.raidLeft.colors[health] = left
	end
	left[1], left[2], left[3] = r, g, b
end
function ns.raidLeft.Same(frame)
	if ns.perfOld and ns.perfOld.raidIdle then return false end
	local health = frame.healthBar
	local left = health and ns.raidLeft.colors[health]
	if not (left and left[1]) or not dressed[frame] then return false end
	local r, g, b = health:GetStatusBarColor()
	return Plain(r) and Plain(g) and Plain(b) and r == left[1] and g == left[2] and b == left[3]
end
-- (Profiling: which of the game's calls dressed, and which group's frame.)
function ns.raidLeft.Count(hook, frame)
	local key = tostring(memberOf[frame])
	local labels = ns.raidLeft.labels[hook]
	if not labels then
		labels = {}
		ns.raidLeft.labels[hook] = labels
	end
	local label = labels[key]
	if not label then
		label = "raid frame dress by " .. hook .. ": " .. key
		labels[key] = label
	end
	ns.ProfileCount(label)
end

-- For /cine debug raidcolor: what Interface Recolor's Raid frames rows find on
-- this client, to the log: the rows, the theme, and the first member's parts
-- (each border, the background, the health bar) with their art and colors.
function ns.ReportRaidRecolor()
	local function Say(text) ns.Log("recolor", "raid: " .. text) end
	local function Safe(value)
		if issecretvalue and issecretvalue(value) then return "secret" end
		return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
	end
	local function Art(texture)
		if not texture then return "none" end
		local okAtlas, atlas = pcall(function() return texture.GetAtlas and texture:GetAtlas() end)
		local okFile, file = pcall(function() return texture:GetTexture() end)
		local r, g, b, a = texture:GetVertexColor()
		local okName, name = pcall(function() return texture:GetDebugName() end)
		return ("%s shown=%s alpha=%s atlas=%s file=%s color=%s,%s,%s,%s desat=%s layer=%s"):format(
			tostring(okName and name), tostring(texture:IsShown()), Safe(texture:GetAlpha()),
			tostring(okAtlas and atlas), tostring(okFile and file), Safe(r), Safe(g), Safe(b), Safe(a),
			tostring(texture.IsDesaturated and texture:IsDesaturated()), tostring((texture:GetDrawLayer())))
	end
	local look = ns.StyleLook("irStyle")
	Say(("client %s, combat %s, irStyle %s, theme ring %s, irRaidFrame %s irRaidHealth %s irRaidGround %s, " ..
		"rfStyle %s, RecolorOf %s"):format(tostring(select(4, GetBuildInfo())), tostring(InCombatLockdown()),
		tostring(ns.StyleOn("irStyle")), tostring(ns.ThemeRing() and table.concat(ns.ThemeRing(), ",")),
		tostring(look.irRaidFrame), tostring(look.irRaidHealth), tostring(look.irRaidGround), tostring(ns.StyleOn("rfStyle")),
		tostring(ns.RecolorOf and ns.RecolorOf("irRaidFrame") and table.concat(ns.RecolorOf("irRaidFrame"), ","))))
	for _, name in ipairs({ "CompactPartyFrame", "CompactRaidFrameContainer", "CompactRaidGroup1", "CompactRaidFrameManager" }) do
		local holder = _G[name]
		if type(holder) == "table" then
			local border = holder.borderFrame or _G[name .. "BorderFrame"]
			local title = holder.title or _G[name .. "Title"]
			Say(("%s: shown %s, borderFrame %s, title %s"):format(name, tostring(holder:IsVisible()),
				tostring(border and (border.GetDebugName and border:GetDebugName() or "yes")),
				tostring(title and title.GetObjectType and title:GetObjectType())))
			local okRegions, regions = pcall(function() return { holder:GetRegions() } end)
			for _, region in ipairs(okRegions and regions or {}) do
				if region.GetObjectType and region:GetObjectType() == "Texture" then Say("  region " .. Art(region)) end
			end
		else
			Say(name .. ": none")
		end
	end
	local members = Members()
	Say(("members: %d"):format(#members))
	local frame = members[1]
	if frame then
		local okName, name = pcall(frame.GetName, frame)
		Say(("first: %s, group %s"):format(tostring(okName and name), tostring(GroupOf(frame))))
		for _, field in ipairs(BORDERS) do Say(("  %s: %s"):format(field, Art(frame[field]))) end
		Say("  background: " .. Art(frame.background))
		local fill = frame.healthBar and frame.healthBar:GetStatusBarTexture()
		Say("  health fill: " .. Art(fill))
		local okRegions, regions = pcall(function() return { frame:GetRegions() } end)
		for _, region in ipairs(okRegions and regions or {}) do
			if region.GetObjectType and region:GetObjectType() == "Texture" then Say("  region " .. Art(region)) end
		end
	end
	ns.Print("Raid frame recolor written to the log.")
end

local Watch, HookGame -- (below)
function ns.RefreshRaidStyle()
	if not ns.db then return end
	-- (Resting and still nothing to do: no frame walked. 2026-12-03.)
	local any = AnyOn()
	if not any and resting then return end
	resting = false
	HookGame()
	Watch(true)
	for _, frame in ipairs(Members()) do Dress(frame) end
	-- (Put back: from now on the hooks are out first and the events unheard.)
	if not any and next(dressed) == nil then
		resting = true
		Watch(false)
	end
end

-- (Timed, every path: the game's hooks below and each refresh's members.
-- 2026-11-28 profiler audit.)
-- The game's CompactUnitFrame_UpdateName sets only the name (shown, text, color), on every mouseover and soft
-- target change: ~33 a second on the party frame walking past NPCs (the walking and turning minute, 2026-12-03),
-- each a whole Dress. Only the name again then, once the frame's been dressed whole; its first sight and the
-- put back as both switches go off still the whole Dress.
local function DressName(frame)
	if resting or dressing or not frame then return end
	local id = memberOf[frame]
	if id == false then return end
	if id == nil or not dressed[frame] or not AnyOn() then return Dress(frame) end
	if not ns.Reachable(frame) then return end
	local active = rfChanged and ns.StyleOn("rfStyle")
	dressing = true
	ns.UnitStyleDressName(frame.name, active and View(id) or nil, frame.displayedUnit or frame.unit)
	dressing = false
end
Dress = ns.Profiled("Raid frame dress", Dress)
DressName = ns.Profiled("Raid frame name", DressName)
-- The game sets a frame up, recolors its health and writes its name as
-- members come and go: ours again after it.
-- (Set the first time the page is live, not at load; out first while it
-- rests, before the profiler's wrap. The game runs these for nameplates too.)
local gameHooked = false
function HookGame()
	if gameHooked then return end
	gameHooked = true
	local function NameHook(frame) if not resting then DressName(frame) end end
	for _, name in ipairs({ "DefaultCompactUnitFrameSetup", "DefaultCompactMiniFrameSetup", "CompactUnitFrame_UpdateAll",
		"CompactUnitFrame_UpdateHealthColor" }) do
		local colorOnly = name == "CompactUnitFrame_UpdateHealthColor"
		local function DressHook(frame)
			if resting or not frame then return end
			if ns.profiling then ns.raidLeft.Count(name, frame) end
			-- (Not a group's frame (a nameplate's: the game runs these for them
			-- too), known already: out before the timed Dress.)
			if memberOf[frame] == false and not (ns.perfOld and ns.perfOld.raidIdle) then return end
			-- (Its color set as we left it: nothing to put back. See ns.raidLeft.)
			if colorOnly and ns.raidLeft.Same(frame) then return end
			Dress(frame)
		end
		if type(_G[name]) == "function" then hooksecurefunc(name, DressHook) end
	end
	if type(_G.CompactUnitFrame_UpdateName) == "function" then hooksecurefunc("CompactUnitFrame_UpdateName", NameHook) end
end
-- (Login always: the first look. The group's changes and a fight's end only
-- while live or something's ours to put back.)
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
local watching = false
function Watch(on)
	if on == watching then return end
	watching = on
	for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED" }) do
		if on then watcher:RegisterEvent(event) else watcher:UnregisterEvent(event) end
	end
end
-- (A settings bump (a profile, a theme, the settings window shut): dressed or
-- put back if that changed whether anything's ours.)
if ns.Listen then
	ns.Listen("SETTINGS_CHANGED", function()
		if ns.db and (AnyOn() and true or false) == resting then ns.RefreshRaidStyle() end
	end)
end
watcher:SetScript("OnEvent", function()
	ns.RefreshRaidStyle()
	-- (A group's box is made as it first fills: in the theme's color too.)
	if ns.RefreshRaidRecolor then ns.RefreshRaidRecolor() end
end)

-- The preview: a party column and a raid grid, each tile dressed as its
-- group's look says (a tile clicked opens its tab: onPick(id)).
local CLASSES = { "WARRIOR", "PALADIN", "MAGE", "ROGUE", "HUNTER", "WARLOCK", "DRUID", "SHAMAN", "DEATHKNIGHT",
	"MONK" }
-- (Lore names, one per CLASSES slot: the user's pick 2026-12-08.)
local NAMES = { "Varian", "Uther", "Jaina", "Valeera", "Sylvanas", "Gul'dan", "Malfurion", "Thrall", "Darion",
	"Chen" }
local HEALTH = { 0.9, 0.55, 1, 0.3, 0.8, 0.85, 1, 0.5, 0.75, 0.95 }
local GAME_FILL = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill"
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]

local function ClassColor(class)
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if color then return color.r, color.g, color.b end
	return 0, 0.8, 0
end

-- The game's art on these frames now, where an atlas of it is a whole file of its own; else what it was before.
local function ArtFile(atlas, before)
	local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
	local whole = info and info.file and info.leftTexCoord == 0 and info.rightTexCoord == 1 and info.topTexCoord == 0 and info.bottomTexCoord == 1
	return whole and info.file or before
end
local realFill

-- One made-up frame, and its look put on (the preview's, and the page's samples below). powerTall: its power bar's
-- share of its height (0: none). real: as the game's own frame is, not the preview's: our border and the dark behind
-- the bar are the health bar's, no line where the border's the game's.
local function NewTile(parent, w, h, powerTall, real)
	local tile = CreateFrame("Button", nil, parent)
	tile:SetSize(w, h)
	tile.real = real
	tile.ground = tile:CreateTexture(nil, "BACKGROUND", nil, -8)
	tile.ground:SetAllPoints()
	tile.ground:SetTexture("Interface\\Buttons\\WHITE8X8")
	tile.health = CreateFrame("StatusBar", nil, tile)
	tile.health:SetPoint("TOPLEFT", 1, -1)
	tile.health:SetPoint("BOTTOMRIGHT", -1, 1 + powerTall)
	tile.health:SetMinMaxValues(0, 1)
	-- (Behind the bar, rfBack: the dark our border's skin lays behind the
	-- bars in game (UnitStyle.lua's DressSkin), over the background.
	-- 2026-11-19: the preview had none, so its slider seemed to do nothing.)
	tile.back = tile:CreateTexture(nil, "BACKGROUND", nil, -7)
	tile.back:SetAllPoints(real and tile.health or tile)
	tile.back:SetColorTexture(0, 0, 0, 1)
	if powerTall > 0 then
		tile.power = CreateFrame("StatusBar", nil, tile)
		tile.power:SetPoint("TOPLEFT", tile.health, "BOTTOMLEFT", 0, -1)
		tile.power:SetPoint("BOTTOMRIGHT", -1, 1)
		tile.power:SetStatusBarTexture(GAME_FILL)
		tile.power:SetStatusBarColor(0, 0.45, 1)
		tile.power:SetMinMaxValues(0, 1)
	end
	tile.edge = ns.MakeStyleEdges(real and tile.health or tile)
	tile.name = tile.health:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	tile.name:SetPoint("TOPLEFT", 4, -3)
	return tile
end
-- (r, g, b: its health's color where the look says the game's. ground: the game's background, { r, g, b, a }.)
local function DressTile(tile, view, class, health, r, g, b, ground)
	if not ns.SetBarTexture(tile.health, view.ufTexture) then
		realFill = realFill or ArtFile("RaidFrame-Hp-Fill", GAME_FILL)
		tile.health:SetStatusBarTexture(tile.real and realFill or GAME_FILL)
		tile.health:GetStatusBarTexture():SetDesaturated(false)
	end
	if view.ufHealthColor == "class" then r, g, b = ClassColor(class) end
	if view.ufHealthColor == "custom" then r, g, b = view.ufHealthR, view.ufHealthG, view.ufHealthB end
	if view.ufHealthColor == "health" then r, g, b = ns.UnitStyleHealthMix(view, health) end
	tile.health:SetStatusBarColor(r, g, b)
	-- (Its gradient, else flat: the color on the fill itself clears one.)
	ns.UnitStyleSetFade(tile.health:GetStatusBarTexture(), r, g, b, ns.UnitStyleFade(view))
	ns.DressThemeVeil(tile.health, "raid")
	local kind, size, er, eg, eb = ns.StyleBorder(view, "ufBorder")
	tile.edge:SetShown(kind == "line" or kind == "game" and not tile.real)
	tile.back:SetShown(kind ~= "game")
	tile.back:SetAlpha(tonumber(view.ufBack) or 0.5)
	if kind == "line" then
		ns.DressStyleEdges(tile.edge, size, er, eg, eb, 1, tile.real or false)
	elseif kind == "game" then
		ns.DressStyleEdges(tile.edge, 1, 0.3, 0.3, 0.3, 1, false)
	end
	if view.ufGroundColor == "custom" then
		tile.ground:SetVertexColor(view.ufGroundR or 1, view.ufGroundG or 1, view.ufGroundB or 1, 1)
	else
		tile.ground:SetVertexColor(ground[1], ground[2], ground[3], 1)
	end
	-- (After its color: a texture's opacity and its color's are one. Before, 0 % showed solid, 2026-12-25.)
	tile.ground:SetAlpha(ground[4] * (tonumber(view.ufGround) or 1))
	local object = _G.GameFontHighlightSmall
	tile.name:SetFontObject(object)
	local file, height, flags = object:GetFont()
	local font, outline = view.ufFont, tonumber(view.ufOutline) or 0
	if ROMAN then file = ns.StyleFontFile(font) or file end
	if outline >= 0 and ns.OutlinedFlags then flags = ns.OutlinedFlags(flags, outline) end
	if file and height then ns.SetTextFont(tile.name, file, height * (tonumber(view.ufNameSize) or 1), flags, object) end
	ns.SetTextShadow(tile.name, view.ufShadow)
	local accent = view.ufNameColor == "theme" and ns.ThemeAccent()
	if accent then
		tile.name:SetTextColor(accent[1], accent[2], accent[3])
	elseif view.ufNameColor == "class" then
		tile.name:SetTextColor(ClassColor(class))
	else
		tile.name:SetTextColor(1, 1, 1)
	end
end

-- A group as the game draws it, for the page's stage: its columns of made-up members, each frame the game's own
-- 72 by 36, with the power bars and colors its Interface options say. id: RAID, PARTY, ARENA or "all" (raiders by
-- the look all groups share); columns: how many of them. Refresh(): dressed again. (Lore names, as above.)
-- (Each column down, as a raid group is: its name, class, health.)
local SAMPLES = { PARTY = { { { "Varian", "WARRIOR", 0.9 }, { "Uther", "PALADIN", 0.55 }, { "Jaina", "MAGE", 0.75 } } },
	RAID = { { { "Thrall", "SHAMAN", 0.5 }, { "Sylvanas", "HUNTER", 0.8 }, { "Valeera", "ROGUE", 0.3 } },
		{ { "Gul'dan", "WARLOCK", 0.85 }, { "Malfurion", "DRUID", 1 }, { "Tyrande", "PRIEST", 0.7 } },
		{ { "Liadrin", "PALADIN", 0.95 }, { "Khadgar", "MAGE", 0.6 }, { "Saurfang", "WARRIOR", 0.45 } },
		{ { "Rexxar", "HUNTER", 1 }, { "Anduin", "PRIEST", 0.75 }, { "Baine", "WARRIOR", 0.9 } } },
	ARENA = { { { "Garrosh", "WARRIOR", 0.7 }, { "Kael'thas", "MAGE", 0.45 } } } }
local TILE_W, TILE_H, ARENA_GAP = 72, 36, 27
local GAME_GROUND = { 0.08, 0.08, 0.08, 1 }
-- (The game's options for these frames, its global tables: a plain color or switch, or nil where it has none.)
local function GameOption(list, key)
	local from = _G[list]
	if type(from) == "table" then return from[key] end
end
local function GameColor(option, fallback)
	if type(option) == "table" and type(option.r) == "number" then return { option.r, option.g, option.b, 1 } end
	return fallback
end
function ns.MakeRaidFrameSample(parent, id, columns, across)
	local arena = id == "ARENA"
	local shown = GameOption("DefaultCompactUnitFrameSetupOptions", arena and "pvpDisplayPowerBar" or "displayPowerBar")
	local only = GameOption("DefaultCompactUnitFrameSetupOptions", arena and "pvpDisplayOnlyHealerPowerBars" or "displayOnlyHealerPowerBars")
	local power = shown and not only and 8 or 0
	local holder = CreateFrame("Frame", nil, parent)
	holder.tiles = {}
	local gap = arena and ARENA_GAP or 0
	local wide, tall = 0, 0
	for column, members in ipairs(SAMPLES[id] or SAMPLES.RAID) do
		if column > columns then break end
		for i, member in ipairs(members) do
			local x, y = column - 1, i - 1
			if across then x, y = i - 1, column - 1 end
			local tile = NewTile(holder, TILE_W, TILE_H, power, true)
			tile:EnableMouse(false)
			local left, top = x * (TILE_W + (across and gap or 0)), y * (TILE_H + (across and 0 or gap))
			tile:SetPoint("TOPLEFT", left, -top)
			tile.member = member
			tile.health:SetValue(member[3])
			if tile.power then tile.power:SetValue(0.35 + (column * 3 + i) % 5 * 0.15) end
			-- (Too long for its frame: cut with "...", as the game's.)
			tile.name:SetPoint("RIGHT", tile, "RIGHT", -3, 0)
			tile.name:SetJustifyH("LEFT")
			tile.name:SetWordWrap(false)
			tile.name:SetText(L[member[1]])
			holder.tiles[#holder.tiles + 1] = tile
			wide, tall = math.max(wide, left + TILE_W), math.max(tall, top + TILE_H)
		end
	end
	holder:SetSize(wide, tall)
	function holder:Refresh()
		local view = View(id)
		local options = "DefaultCompactUnitFrameOptions"
		local class = GameOption(options, arena and "pvpUseClassColors" or "useClassColors")
		local green = arena and { 1, 0, 0 } or GameColor(GameOption(options, "healthBarColor"), { 0, 1, 0 })
		local ground = GameColor(GameOption(options, "healthBarColorBG"), GAME_GROUND)
		for _, tile in ipairs(self.tiles) do
			local member = tile.member
			local r, g, b = green[1], green[2], green[3]
			if class ~= false then r, g, b = ClassColor(member[2]) end
			DressTile(tile, view, member[2], member[3], r, g, b, ground)
		end
	end
	return holder
end

local PREVIEW_GROUND = { 0.1, 0.1, 0.1, 0.9 }
function ns.MakeRaidStylePreview(parent, width, onPick)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 210)
	if holder.SetClipsChildren then holder:SetClipsChildren(true) end
	local caption = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetPoint("TOPLEFT", 6, -5)
	caption:SetText(L["Preview"])
	caption.searchSkip = true
	local tiles = {}
	local function Tile(id, i, x, y, w, h)
		local tile = NewTile(holder, w, h, 4)
		tile:SetPoint("TOPLEFT", holder, "TOPLEFT", x, y)
		tile.health:SetValue(HEALTH[i])
		tile.power:SetValue(0.4 + i * 0.05)
		tile.mark = tile:CreateTexture(nil, "OVERLAY")
		tile.mark:SetAllPoints()
		tile.mark:SetColorTexture(1, 0.82, 0, 0.12)
		tile.id, tile.i = id, i
		tile:SetScript("OnClick", function() if onPick then onPick(id) end end)
		tiles[#tiles + 1] = tile
	end
	for i = 1, 5 do Tile("PARTY", i, 14, -24 - (i - 1) * 37, 96, 34) end
	for i = 1, 10 do Tile("RAID", i, 150 + ((i - 1) % 5) * 64, -24 - math.floor((i - 1) / 5) * 54, 62, 52) end
	function holder:Refresh(editing)
		ns.StyleScene(self, 0.55, 0.85)
		for _, tile in ipairs(tiles) do
			local view, class = View(tile.id), CLASSES[tile.i]
			tile.mark:SetShown(editing == tile.id)
			-- (The game's raid frames: health in class colors.)
			local r, g, b = ClassColor(class)
			DressTile(tile, view, class, HEALTH[tile.i] or 1, r, g, b, PREVIEW_GROUND)
			tile.name:SetText(L[NAMES[tile.i]])
		end
	end
	return holder
end

-- (The page: RaidPage.lua.)
end) -- (ns.Module "style")
