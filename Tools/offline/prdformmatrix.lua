-- A druid's second mana bar on WoW Forever (the game's AlternatePowerBar, up in a form), dressed by Personal Resources'
-- Style since 2026-12-26 (Style/PersonalStyle.lua's DressForm; fix card Tools/audits/2026-12-25-personal-form-mana.md):
-- the audit kit's matrix (Tools/offline/matrix.lua):
--   python -I Tools/audit.py diff "Tools/offline/prdformmatrix.lua forever" "Tools/offline/prdformmatrix.lua retail" --base <ref>
-- The class; the page on or off; whose save (new: never had the page on; had: the page on before this version; changed:
-- had it, and changed something on the page since); a look of ours or the game's all over; a form change after (the
-- game colors and hangs the bar anew); then left, or the page switched off. Each cell: the bar's fill, its color, its
-- size, how far it hangs under the power bar.
-- The rule: the game's own unless a druid on WoW Forever has the page on, and never for who had the page on before.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ART, BLUE, OUR = "UI-HUD-CoolDownManager-Bar", { 0, 0, 1 }, { 0.2, 0.4, 0.9 }
local class, root, alt, wowRef = "DRUID", nil, nil, nil
local hooks = {} -- (the addon hooks a bar once a load: kept, for each cell's fresh one)
local function Install(wow)
	wowRef = wow
	issecretvalue = function() return false end
	Enum = Enum or {}
	Enum.PowerType = Enum.PowerType or {}
	Enum.PowerType.Mana = 0
	UnitClass = function() return class, class, 1 end
	UnitPowerType = function() return 3, "ENERGY" end
	InCombatLockdown = function() return false end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		if tbl == alt or tbl == root and name == "UpdateAdditionalBarAnchors" then
			hooks[#hooks + 1] = { tbl == alt, name, fn }
		end
		local orig = tbl[name]
		rawset(tbl, name, function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end)
	end
	root = wow.CreateFrame("Frame", "PersonalResourceDisplayFrame")
end
-- A status bar keeping its fill, color, size and points.
local function Bar(art, color)
	local bar = wowRef.CreateFrame("StatusBar")
	local fill, w, h, points = { value = art }, 200, 15, {}
	fill.GetTexture = function() return fill.value end
	fill.GetAtlas = function() return fill.value end
	fill.SetDesaturated, fill.SetVertexColor = function() end, function() end
	local set = { SetStatusBarTexture = function(_, value) fill.value = value end, GetStatusBarTexture = function() return fill end,
		SetStatusBarColor = function(_, r, g, b) color = { r, g, b } end, GetStatusBarColor = function() return color[1], color[2], color[3] end,
		GetWidth = function() return w end, SetWidth = function(_, v) w = v end, GetHeight = function() return h end, SetHeight = function(_, v) h = v end,
		ClearAllPoints = function() points = {} end, SetPoint = function(_, ...) points[#points + 1] = { ... } end,
		GetNumPoints = function() return #points end, GetPoint = function(_, i) return unpack(points[i or 1] or {}, 1, 5) end,
		IsProtected = function() return false end }
	for name, fn in pairs(set) do rawset(bar, name, fn) end
	bar.fill = fill
	function bar.Say()
		local ours = math.abs(color[1] - OUR[1]) + math.abs(color[3] - OUR[3]) < 0.02
		return ("fill=%s color=%s size=%gx%g gap=%g"):format(fill.value == art and "game" or "ours", ours and "ours" or color[3] == 1 and "blue" or "?",
			math.floor(w + 0.5), math.floor(h + 0.5), -(points[1] and points[1][5] or 0))
	end
	return bar
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local holder = wowRef.CreateFrame("Frame")
holder.healthBar = Bar("health", { 0, 1, 0 })
root.HealthBarsContainer, root.PowerBar = holder, Bar(ART, { 1, 1, 0 })
rawset(root, "GetBarPadding", function() return 4 end)
-- The game's part in a form change: its bar hung anew, colored again.
local function Hang() alt:ClearAllPoints() alt:SetPoint("TOP", root.PowerBar, "BOTTOM", 0, -4) end
rawset(root, "UpdateAdditionalBarAnchors", Hang)

local KEYS = { "prdStyle", "prdFormMana", "prdTexture", "prdBorder", "prdManaColor", "prdManaR", "prdManaG", "prdManaB", "prdFormHeight", "prdFormWidth" }
local GAME, OURS = "fill=game color=blue size=200x15 gap=4", "fill=ours color=ours size=100x30 gap=3"
dofile("Tools/offline/matrix.lua").Run({
	name = "prd-form-mana",
	fixed = { client = client },
	dims = {
		{ "class", { "DRUID", "ROGUE" } },
		{ "page", { "on", "off", "styleOff" } },
		{ "save", { "new", "had", "changed" } },
		{ "look", { "ours", "game" } },
		{ "shift", { "yes", "no" } },
		{ "after", { "keep", "pageOff" } },
	},
	cell = function(c)
		class = c.class
		db.styleGeneral, db.prdStyle = true, false
		alt = Bar(ART, BLUE)
		-- (Only a druid's: any other class never gets as far as the hooks, and a class stays for a session.)
		for _, hook in ipairs(class == "DRUID" and hooks or {}) do
			if hook[1] then
				local orig, fn = alt[hook[2]], hook[3]
				rawset(alt, hook[2], function(...) orig(...) fn(...) end)
			end
		end
		root.AlternatePowerBar = alt
		Hang()
		db.styleGeneral, db.prdStyle, db.prdFormMana = c.page ~= "styleOff", c.page ~= "off", nil
		if c.save ~= "new" then
			-- (An update's own step, on the save as it is; not there before it.)
			if ns.PersonalFormForImport then ns.PersonalFormForImport(db) end
			if c.save == "changed" then db.prdFormMana = true end
		end
		local ours = c.look == "ours"
		db.prdTexture, db.prdBorder, db.prdManaColor = ours and "smooth" or "game", ours and "thin" or "game", ours and "custom" or "game"
		db.prdManaR, db.prdManaG, db.prdManaB = OUR[1], OUR[2], OUR[3]
		db.prdFormHeight, db.prdFormWidth = ours and 2 or 1, ours and 0.5 or 1
		ns.RefreshPersonalStyle()
		if c.shift == "yes" then
			root:UpdateAdditionalBarAnchors()
			alt:SetStatusBarColor(BLUE[1], BLUE[2], BLUE[3])
		end
		if c.after == "pageOff" then
			db.prdStyle = false
			ns.RefreshPersonalStyle()
		end
		local out = alt.Say()
		db.prdStyle = false
		ns.RefreshPersonalStyle()
		for _, key in ipairs(KEYS) do db[key] = nil end
		return out
	end,
	pins = client == "forever" and {
		{ "", GAME },
		{ "class=DRUID page=on save=new look=ours after=keep", OURS },
		{ "class=DRUID page=on save=changed look=ours after=keep", OURS },
	} or { { "", GAME } },
})
-- luacheck: pop
