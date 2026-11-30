-- /cine debug dotname: can an addon learn WHICH ore or herb a minimap dot is,
-- now the game keeps its name secret (memory minimap-node-sweep, 2026-11-13:
-- GetMinimapMouseover lines and GameTooltipTextLeft1 both SECRET)? The idea:
-- the text is secret, but the tooltip still sizes itself to it. If a width is
-- plain, it can be matched to known names drawn in the same font (a name we
-- write ourselves is plain).
--   1 hover  you hover an ore or herb dot (Find Minerals / Find Herbs on).
--            In that moment, read from the game's own tooltip (Blizzard's
--            Minimap_OnUpdate fills GameTooltip) and from ours (filled by
--            SetMinimapMouseover): first line text, its string width, its
--            unbounded width, the tooltip's width and height, line count, and
--            every field of GetMinimapMouseover's lines, each plain or secret.
--            Then the plain widths matched against known ore/herb names drawn
--            in the same font (PASS: a width is plain; PASS: exactly one name
--            fits), shot
-- Into CinematicDB.dotNameTestLog. Dev copy only.
local _, ns = ...

-- Known names (enUS; the probe only: a feature would build these per locale).
local NAMES = {
	"Copper Vein", "Tin Vein", "Silver Vein", "Iron Deposit", "Gold Vein", "Mithril Deposit",
	"Truesilver Deposit", "Dark Iron Deposit", "Small Thorium Vein", "Rich Thorium Vein",
	"Incendicite Mineral Vein", "Lesser Bloodstone Deposit", "Indurium Mineral Vein", "Large chunks of Amber",
	"Peacebloom", "Silverleaf", "Earthroot", "Mageroyal", "Briarthorn", "Stranglekelp", "Bruiseweed",
	"Wild Steelbloom", "Grave Moss", "Kingsblood", "Liferoot", "Fadeleaf", "Goldthorn", "Khadgar's Whisker",
	"Wintersbite", "Firebloom", "Purple Lotus", "Arthas' Tears", "Sungrass", "Blindweed", "Ghost Mushroom",
	"Gromsblood", "Golden Sansam", "Dreamfoil", "Mountain Silversage", "Plaguebloom", "Icecap", "Black Lotus",
	"Swiftthistle",
}

local tip
local function Tip()
	if not tip then tip = CreateFrame("GameTooltip", "CinematicDotNameProbe", UIParent, "GameTooltipTemplate") end
	return tip
end

-- Run 2 (2026-11-30, Copper Vein): the tooltip's width is plain (107.15) but
-- every short name gives that same width: a smallest tooltip width. So the
-- name is drawn big in a hidden tooltip of our own, past that floor, and the
-- known names drawn the same way.
local BIG = 60
local big
local function Big()
	if not big then
		big = CreateFrame("GameTooltip", "CinematicDotNameBig", UIParent, "GameTooltipTemplate")
		big:SetAlpha(0)
	end
	return big
end
local function Enlarge(t)
	local line = _G.CinematicDotNameBigTextLeft1
	local font, _, flags = _G.GameTooltipHeaderText:GetFont()
	line:SetFont(font, BIG, flags)
	t:Show()
	-- (Run 3: SetAlpha(0) once at creation didn't hold, the big tooltip
	-- showed mid-screen: alpha set after each Show.)
	t:SetAlpha(0)
	local ok, w = pcall(t.GetWidth, t)
	local okH, h = pcall(t.GetHeight, t)
	t.lastHeight = okH and h or nil
	return ok and w or nil
end
-- The big width of what the dot's tooltip says (in the hover itself), and
-- its height (how many names: several nodes on one dot share one tooltip).
local function BigDot()
	local t = Big()
	t:SetOwner(UIParent, "ANCHOR_NONE")
	t:SetPoint("CENTER")
	if not pcall(t.SetMinimapMouseover, t) then return nil end
	local w = Enlarge(t)
	return w, t.lastHeight
end
-- The big width of a known name.
local function BigName(name)
	local t = Big()
	t:SetOwner(UIParent, "ANCHOR_NONE")
	t:SetPoint("CENTER")
	t:SetText(name)
	return Enlarge(t)
end

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end
local function Show(value)
	if Secret(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end

-- One read, its value or "error".
local function Read(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return nil, "error" end
	return value, Show(value)
end

-- Everything a tooltip's first line gives; the plain widths found.
local function Measure(name, t, lineName)
	local line = _G[lineName]
	local out, widths = {}, {}
	local function Add(label, fn, ...)
		local value, shown = Read(fn, ...)
		out[#out + 1] = label .. " " .. shown
		if type(value) == "number" and not Secret(value) then widths[label] = value end
	end
	Add("lines", t.NumLines, t)
	if line then
		local _, text = Read(line.GetText, line)
		out[#out + 1] = "text " .. text
		Add("stringWidth", line.GetStringWidth, line)
		if line.GetUnboundedStringWidth then Add("unbounded", line.GetUnboundedStringWidth, line) end
		Add("lineWidth", line.GetWidth, line)
		Add("lineHeight", line.GetStringHeight, line)
		if line.IsTruncated then Add("truncated", line.IsTruncated, line) end
	end
	Add("tipWidth", t.GetWidth, t)
	Add("tipHeight", t.GetHeight, t)
	return ("%s: %s"):format(name, table.concat(out, ", ")), widths
end

-- Known names drawn in the line's own font: which fit a width.
local ruler
local function Fits(lineName, width, tolerance)
	local line = _G[lineName]
	if not line then return {} end
	ruler = ruler or UIParent:CreateFontString(nil, "OVERLAY")
	local font, size, flags = line:GetFont()
	if Secret(font) or not font then ruler:SetFontObject(_G.GameTooltipHeaderText) else ruler:SetFont(font, size, flags) end
	local fits, near = {}, {}
	for _, name in ipairs(NAMES) do
		ruler:SetText(name)
		local w = ruler.GetUnboundedStringWidth and ruler:GetUnboundedStringWidth() or ruler:GetStringWidth()
		local gap = math.abs(w - width)
		near[#near + 1] = { name = name, w = w, gap = gap }
		if gap <= tolerance then fits[#fits + 1] = ("%s (%.2f)"):format(name, w) end
	end
	table.sort(near, function(a, b) return a.gap < b.gap end)
	local closest = {}
	for i = 1, math.min(4, #near) do closest[i] = ("%s %.2f"):format(near[i].name, near[i].w) end
	return fits, table.concat(closest, "; ")
end

ns.TestKit.Define({
	name = "dotname",
	key = "dotNameTest",
	title = "Minimap dot names",
	about = "can a minimap ore/herb dot's secret name be told by its tooltip's width",
	needs = "Outdoors, Find Minerals or Find Herbs on, an ore or herb dot on your minimap",
	gamepad = false,
	files = { "Dev/DotNameTest.lua", "UI/NodeSweep.lua" },
	steps = {
		{ key = "hover", title = "hover a dot: every width, plain or secret", run = function(r)
			r:Require(not InCombatLockdown(), "out of a fight")
			local got
			r:WaitFor("Hover the minimap so it shows, then hold the mouse still on an ORE or HERB dot till this step moves on", {
				check = function()
					if not Minimap:IsMouseOver() or not GameTooltip:IsShown() then return false end
					local t = Tip()
					t:SetOwner(UIParent, "ANCHOR_NONE")
					t:ClearAllPoints()
					t:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMLEFT", -10, 0)
					if not pcall(t.SetMinimapMouseover, t) then return false end
					local okLines, lines = pcall(t.NumLines, t)
					if not (okLines and type(lines) == "number" and lines > 0) then t:Hide() return false end
					t:Show()
					got = {}
					got.game, got.gameWidths = Measure("the game's GameTooltip", GameTooltip, "GameTooltipTextLeft1")
					got.ours, got.ourWidths = Measure("our tooltip", t, "CinematicDotNameProbeTextLeft1")
					got.big, got.bigHeight = BigDot()
					local okData, data = pcall(C_TooltipInfo.GetMinimapMouseover)
					local parts = {}
					if okData and type(data) == "table" and not Secret(data) then
						for key, value in pairs(data) do
							if key ~= "lines" then parts[#parts + 1] = key .. "=" .. Show(value) end
						end
						local first = type(data.lines) == "table" and not Secret(data.lines) and data.lines[1]
						if type(first) == "table" then
							for key, value in pairs(first) do parts[#parts + 1] = "line1." .. key .. "=" .. Show(value) end
						end
					else
						parts[1] = okData and Show(data) or "error"
					end
					got.data = table.concat(parts, ", ")
					return true
				end })
			r:Log(got.game)
			r:Log(got.ours)
			r:Log("GetMinimapMouseover: " .. got.data)
			r:Shot("the dot's tooltips (ours left of the minimap)", { behind = { Tip(), GameTooltip } })
			local width, from
			for _, key in ipairs({ "unbounded", "stringWidth" }) do
				if not width and got.ourWidths[key] then width, from = got.ourWidths[key], "ours " .. key end
				if not width and got.gameWidths[key] then width, from = got.gameWidths[key], "game " .. key end
			end
			-- The second way: the whole tooltip's width, against our tooltip
			-- filled with each known name (same padding, same font).
			local tipW = got.ourWidths.tipWidth
			if tipW then
				local t, fitsTip, near = Tip(), {}, {}
				for _, name in ipairs(NAMES) do
					t:SetOwner(UIParent, "ANCHOR_NONE")
					t:SetText(name)
					t:Show()
					local w = t:GetWidth()
					if math.abs(w - tipW) <= 0.5 then fitsTip[#fitsTip + 1] = name end
					near[#near + 1] = { name = name, gap = math.abs(w - tipW), w = w }
				end
				table.sort(near, function(a, b) return a.gap < b.gap end)
				r:Log(("tooltip width %.2f: same width as %s; closest %s %.2f, %s %.2f"):format(tipW,
					#fitsTip > 0 and table.concat(fitsTip, ", ") or "none", near[1].name, near[1].w, near[2].name, near[2].w))
				r:Verdict(#fitsTip == 1, "by the whole tooltip's width, exactly one known name fits")
			end
			-- The third way (run 2's floor): drawn big, past the smallest width.
			local bigW = got.big
			r:Log("big (" .. BIG .. "): the dot's tooltip width " .. Show(bigW) .. ", height " .. Show(got.bigHeight)
				.. " (one known name drawn big: height " .. Show(BigName("Copper Vein") and Big().lastHeight) .. ")")
			if type(bigW) == "number" and not Secret(bigW) then
				local fitsBig, near = {}, {}
				for _, name in ipairs(NAMES) do
					local w = BigName(name) or 0
					if math.abs(w - bigW) <= 0.5 then fitsBig[#fitsBig + 1] = name end
					near[#near + 1] = { name = name, gap = math.abs(w - bigW), w = w }
				end
				table.sort(near, function(a, b) return a.gap < b.gap end)
				r:Log(("big width %.2f: same as %s; closest %s %.2f, %s %.2f, %s %.2f"):format(bigW,
					#fitsBig > 0 and table.concat(fitsBig, ", ") or "none", near[1].name, near[1].w,
					near[2].name, near[2].w, near[3].name, near[3].w))
				r:Verdict(#fitsBig == 1, "drawn big, exactly one known name fits: " .. table.concat(fitsBig, ", "))
				-- (How far apart the known names' big widths are: the margin a
				-- feature has.)
				local widths = {}
				for _, n in ipairs(near) do widths[#widths + 1] = n.w end
				table.sort(widths)
				local tightest = math.huge
				for i = 2, #widths do
					if widths[i] - widths[i - 1] < tightest then tightest = widths[i] - widths[i - 1] end
				end
				r:Log(("big widths of the %d known names: the two closest are %.2f apart"):format(#widths, tightest))
				-- (Every known name's big width, and the run-3 sample's leftover:
				-- that dot was "Silver Vein" + "Iron Deposit", each behind an
				-- up/down arrow, big width 467.98. Leftover = the arrow's width.)
				local all = {}
				for _, n in ipairs(near) do all[#all + 1] = ("%s=%.2f"):format(n.name, n.w) end
				r:Log("big widths: " .. table.concat(all, ", "))
				r:Log(("run-3 sample: 467.98 - Iron Deposit %.2f = %.2f; 467.98 - Silver Vein %.2f = %.2f"):format(
					BigName("Iron Deposit"), 467.98 - BigName("Iron Deposit"), BigName("Silver Vein"), 467.98 - BigName("Silver Vein")))
			end
			Big():Hide()
			r:Verdict(width ~= nil, "a plain width of the name line: " .. tostring(from))
			if not width then Tip():Hide() return end
			local line = from:find("^ours") and "CinematicDotNameProbeTextLeft1" or "GameTooltipTextLeft1"
			local fits, closest = Fits(line, width, 0.5)
			r:Log(("width %.2f (%s): fits %s; closest %s"):format(width, from,
				#fits > 0 and table.concat(fits, ", ") or "none", closest))
			r:Verdict(#fits == 1, "exactly one known name fits the width")
			Tip():Hide()
		end },
	},
})
