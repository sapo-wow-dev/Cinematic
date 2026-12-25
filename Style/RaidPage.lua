-- Cinematic: Interface > Party & Raid > Style, one page (Tools/raid-frames-one-page-plan.md; the mock the user OK'd
-- 2026-12-25, Tools/raid-frames-one-page-mock.src.html), the same as Unit Frames' (Style/UnitPage.lua's MakePage): your
-- party, a raid and arena opponents on top; under them the look they share and each group, or what you opened, with Back.
-- What's drawn: Style/RaidStyle.lua. A group's own settings: only what was changed on it, under rfOwn_<ID>.
-- Cost: every view made the first time it's opened and kept; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
local Page = ns.LookPage
if not (Page and ns.MakeRaidFrameSample) then return end
local L = ns.L
local With, Sel, Seg, Nav, Percent, DotOf, NameIn = Page.With, Page.Sel, Page.Seg, Page.Nav, Page.Percent, Page.DotOf, Page.NameIn

local BARS = { "rfTexture", "rfHealthColor", "rfHealthR", "rfHealthMidR", "rfHealthLowR", "rfGradient", "rfGradR", "rfGradDir" }
local NAME = { "rfNameSize", "rfNameColor", "rfFont", "rfOutline", "rfShadow" }
local GROUND = { "rfGroundColor", "rfGroundR", "rfGround", "rfBack" }
local LABEL_H = 17 -- (a group's name over it on the first page)

-- (The party on the game's own frames, not as raid frames: Unit Frames' look.)
local function Elsewhere(id) return id == "PARTY" and not (ns.RaidStyleParty and ns.RaidStyleParty()) end
-- A border of ours is up: the game's has no dark of ours behind the bar.
local function OurBorder(P, id)
	local kind = P.Value(id, "rfBorder")
	if ns.IsGeneralStyle(kind) then kind = ns.GeneralStyleValue("rfBorder") end
	return kind ~= "game" and kind ~= nil
end
local function HealthLead(lead)
	if lead == "game" then return { 0, 0.64, 0 } end
	if lead == "health" then return { 1, 0.8, 0.1 } end
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS.SHAMAN
	return color and { color.r, color.g, color.b } or { 0, 0.44, 0.87 }
end
local function Is(P, key, want) return function(row) return P.Value(row.r, key) == want end end

local GROUPS, ROW = { { "PARTY", "Party" }, { "RAID", "Raid" } }, { "PARTY", "RAID" }
-- (Arena frames: only retail has them. WoW Forever's saved settings for them stay, and Reset page counts them.)
local records = {}
if ns.isRetail or ns.isClassicEra then
	GROUPS[3], ROW[3] = { "ARENA", "Arena" }, "ARENA"
else
	records[1] = "rfOwn_ARENA"
	ns.EachOwnLookKey("rf", function(key) records[#records + 1] = ns.OwnLookKey(key, "ARENA") end)
end

ns.raidPage = Page.Make({
	page = "Raid Style", title = "Raid Frame Style", intro = "How the raid, party and arena frames look.", tabs = "party",
	switch = "rfStyle", switchTip = "When on, the raid frames look the way this page sets them. When off, they use the game's own look.",
	frame = "raid", kind = "rf", gate = "rfOwn_", who = "all", theme = true, noteLow = true, records = records,
	ids = GROUPS, crowd = { ROW }, crowdScale = 1, crowdGap = 26, oneScale = 2,
	elsewhere = Elsewhere, elsewhereName = "Unit Frames",
	openElsewhere = function(id)
		local P = ns.unitPage
		if P then P.next = { t = "one", r = id } end
		ns.OpenOptions("Unit Style")
	end,
	titles = { bars = "Bars", byHealth = "By health", name = "Name", background = "Background", border = "Border" },
	more = {},
	partOf = { byHealth = "bars" },
	views = { "bars", "byHealth", "name", "background", "border" },
	parts = {
		{ t = "bars", keys = BARS, sum = function(P, id)
			local by, words = P.Value(id, "rfHealthColor"), P.Named(id, "rfTexture", Page.Textures)
			if by == "custom" then return words .. " " .. DotOf(P.Color(id, "rfHealth")) end
			return words .. (by == "class" and ", " .. L["Class"]:lower() or by == "health" and ", " .. L["By health"]:lower() or "")
		end },
		{ t = "name", keys = NAME, sum = function(P, id) return P.Named(id, "rfFont", Page.Fonts) .. Page.Sized(P.Value(id, "rfNameSize")) end },
		{ t = "background", keys = GROUND, sum = function(P, id)
			local own, solid = P.Value(id, "rfGroundColor") == "custom", tonumber(P.Value(id, "rfGround")) or 1
			local words = own and DotOf(P.Color(id, "rfGround")) or solid == 1 and L["Default"] or nil
			if solid == 1 then return words end
			return (words and words .. " " or "") .. math.floor(solid * 100 + 0.5) .. " %"
		end },
		{ t = "border", keys = { "rfBorder" }, sum = function(P, id)
			local kind = P.Value(id, "rfBorder")
			return NameIn(Page.BORDERS, kind) .. (kind == "custom" and " " .. DotOf(P.Color(id, "rfBorder")) or "")
		end },
	},
	clearAll = function(P, id) return P.Clear(id) end,
	-- (With the others: the group's name over its columns. Alone: its first column, across. The raid gives up a
	-- column where the arena's there too.)
	variant = function(_, crowd) return crowd and "+" or "" end,
	sample = function(unit, id, _, variant)
		local P, crowd = ns.raidPage, variant == "+"
		local holder = ns.MakeRaidFrameSample(unit, id, crowd and (GROUPS[3] and 3 or 4) or 1, not crowd)
		unit.holder = holder
		holder:SetPoint("TOPLEFT", 0, crowd and -LABEL_H or 0)
		if crowd then
			unit.label = ns.RowKit.Text(unit, "GameFontHighlightSmall", P.LABEL[id], "TOP", 0, ns.LOOK_C.SOFT)
			-- (A word wider than its frames, as in some languages: no wider than them.)
			if unit.label:GetStringWidth() > holder:GetWidth() + 20 then unit.label:SetWidth(holder:GetWidth() + 20) end
		else
			for i, tile in ipairs(holder.tiles) do
				P.Spot(unit, "background", tile, 0, i)
				P.Spot(unit, "bars", tile.health:GetStatusBarTexture(), 0, i, 1)
				P.Spot(unit, "name", tile.name, 1, i, 2)
			end
		end
		function unit:Dress()
			holder:Refresh()
			-- (A new texture is another fill: its place kept on it. The name's box: its letters, not all its room.)
			for i, tile in ipairs(crowd and {} or holder.tiles) do
				local bar, fill, name = self.spots["bars" .. i], tile.health:GetStatusBarTexture(), self.spots["name" .. i]
				bar:ClearAllPoints()
				bar:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
				bar:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
				name:ClearAllPoints()
				name:SetPoint("TOPLEFT", tile.name, "TOPLEFT", -1, 1)
				name:SetSize(math.max(8, math.min(tile.name:GetStringWidth(), 65)) + 2, math.max(8, tile.name:GetStringHeight()) + 2)
			end
			return holder:GetWidth(), holder:GetHeight() + (crowd and LABEL_H or 0)
		end
	end,
	rows = {
		bars = function(P)
			return { Sel("rfTexture", "Texture", Page.Textures("rfTexture")),
				P.Col("rfHealth", "Health color", "rfHealthColor", ns.CanColorByHealth and { "game", "class", "health" } or { "game", "class" },
					{ leadColor = HealthLead, leadTip = Page.HealthTip }),
				Nav("byHealth", "By health", { "rfHealthR", "rfHealthMidR", "rfHealthLowR" }, function(p, r)
					return DotOf(p.Color(r, "rfHealth")) .. " " .. DotOf(p.Color(r, "rfHealthMid")) .. " " .. DotOf(p.Color(r, "rfHealthLow"))
				end, { has = Is(P, "rfHealthColor", "health") }),
				With(Sel("rfGradient", "Gradient", Page.FADES), { t = "seg" }), P.Col("rfGrad", "Fades to", nil, nil, { has = Is(P, "rfGradient", "on") }),
				Seg("rfGradDir", "Direction", { { "right", "Left to right" }, { "left", "Right to left" }, { "down", "Top to bottom" } },
					{ has = function(row) return P.Value(row.r, "rfGradient") ~= "off" end }) }
		end,
		byHealth = function(P)
			return { P.Col("rfHealth", "At full"), P.Col("rfHealthMid", "At half"), P.Col("rfHealthLow", "Empty") }
		end,
		name = function()
			return { Percent("rfNameSize", "Size", 50, 150, 5),
				Seg("rfNameColor", "Color", { { "game", "Default" }, { "class", "Class" }, { "white", "White" }, { "theme", "The theme's" } }),
				Sel("rfFont", "Font", Page.Fonts("rfFont")), Sel("rfOutline", "Outline", Page.OUTLINES), Sel("rfShadow", "Shadow", Page.SHADOWS) }
		end,
		background = function(P)
			return { P.Col("rfGround", "Color", "rfGroundColor", { "game" }, { leadColor = function() return { 0.08, 0.08, 0.08 } end }),
				Percent("rfGround", "Opacity", 0, 100, 5),
				Percent("rfBack", "Behind the bar", 0, 100, 5, { has = function(row) return OurBorder(P, row.r) end }) }
		end,
		border = function(P) return P.BorderRows("rfBorder") end,
	},
})
ns.CreateRaidStylePanel = ns.raidPage.Create
end) -- (ns.Module "style")
