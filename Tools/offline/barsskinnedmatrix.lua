-- Action Bars' look beside an addon that skins the same buttons (the audit kit's matrix; card
-- Tools/audits/2026-12-26-bars-skinned-by.md):
--   python -I Tools/audit.py diff "Tools/offline/barsskinnedmatrix.lua forever" "Tools/offline/barsskinnedmatrix.lua retail" --base <ref>
-- skin: nobody; Dominos; Masque loaded with none of the game's buttons (alone), with their group on (bars) or off
-- (barsOff); FlareUI with its action bars on (flare), off (flareOff) or on without its frames (flarePlain);
-- with bars of its own built, the button one it keeps, as the stance bar's (flareOwn).
-- pick: FlareUI's Addon Conflicts row (unset, theirs, ours). page: a look of ours, the page off, the game's look.
-- before: a look of ours was on the buttons first (yes), the other addon taking them over after.
-- Each cell: whose frame the button has: ours, the game's, FlareUI's, both, or none.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
InCombatLockdown = function() return false end
local loaded = {}
C_AddOns.IsAddOnLoaded = function(addon) return loaded[addon] or false end
local bars, own = { enabled = false, flareBorders = true }, false
_G.FlareUI = { db = { profile = { actionbars = bars } }, OwnBars = { Active = function() return own end } }
loaded.FlareUI = true
wow.Fire("ADDON_LOADED", "FlareUI")
-- One button, its game frame and FlareUI's frame keeping the alpha they're given.
local function Alpha(region)
	local alpha = 1
	rawset(region, "SetAlpha", function(_, v) alpha = v end)
	rawset(region, "GetAlpha", function() return alpha end)
	return region
end
-- (The stand-in makes up any global it's asked for: no other button here.)
for _, name in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
	"MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "BonusActionButton", "PetActionButton",
	"StanceButton", "ShapeshiftButton", "MultiCastActionButton" }) do
	for i = 1, 12 do rawset(_G, name .. i, false) end
end
rawset(_G, "MultiCastSummonSpellButton", false)
rawset(_G, "MultiCastRecallSpellButton", false)
local ID = "FlareUI:style:actionBars"
local function Refresh()
	ns.BumpSettings()
	ns.RefreshActionBarStyle()
	if ns.UpdateConflictHolds then ns.UpdateConflictHolds() end
end
dofile("Tools/offline/matrix.lua").Run({
	name = "bars-skinned-by",
	fixed = { client = client },
	dims = {
		{ "skin", { "none", "dominos", "alone", "bars", "barsOff", "flare", "flareOwn", "flareOff", "flarePlain" } },
		{ "pick", { "unset", "theirs", "ours" } },
		{ "page", { "on", "off", "game" } },
		{ "before", { "no", "yes" } },
	},
	cell = function(c)
		loaded.Dominos, loaded.Masque, bars.enabled, own = nil, nil, false, false
		db.conflictPicks = {}
		db.styleGeneral, db.abStyle, db.abEdge, db.abShape = true, false, "game", "game"
		Refresh()
		local button = ns.ActionBarParts.MakeButton(UIParent, 45, "x")
		rawset(_G, "ActionButton1", button)
		local normal = Alpha(button:GetNormalTexture())
		rawset(button, "GetNormalTexture", function() return normal end)
		if c.before == "yes" then
			db.abStyle, db.abEdge = true, "none"
			Refresh()
		end
		loaded.Dominos = c.skin == "dominos" or nil
		loaded.Masque = (c.skin == "alone" or c.skin == "bars" or c.skin == "barsOff") or nil
		-- (false: a stand-in answers every field it isn't given.)
		button._MSQ_CFG = c.skin == "bars" and { Enabled = true } or c.skin == "barsOff" and { Enabled = false } or false
		local framed = c.skin == "flare" or c.skin == "flareOwn"
		own = c.skin == "flareOwn"
		bars.enabled, bars.flareBorders = framed or c.skin == "flarePlain", c.skin ~= "flarePlain"
		local border
		if framed then
			-- (FlareUI puts the game's frame away once, as it puts its own on.)
			border = Alpha(wow.CreateFrame("Frame", nil, button))
			button.FlareUI_Border, button.FlareUI_Bordered = border, true
			normal:SetAlpha(0)
		end
		if c.pick ~= "unset" then db.conflictPicks[ID] = c.pick end
		db.abStyle, db.abEdge = c.page ~= "off", c.page == "game" and "game" or "none"
		Refresh()
		local part = ns.ActionBarParts.Of(button)
		local ours = part.ground ~= nil and part.ground:IsShown() and true or false
		local theirs = border ~= nil and border:GetAlpha() > 0
		return ours and theirs and "both" or ours and "ours" or theirs and (normal:GetAlpha() > 0 and "flare over the game's" or "flare")
			or normal:GetAlpha() > 0 and "game" or "none"
	end,
	pins = {
		{ "", "game" },
		{ "page=on", "ours" },
		{ "skin=dominos", "game" },
		{ "skin=bars", "game" },
		{ "skin=flare", "flare" },
		{ "skin=flareOwn", "flare" },
		{ "skin=flare pick=ours page=on", "ours" },
	},
})
