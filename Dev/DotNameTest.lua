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

-- The wiggle watcher (dev copy only, always on): the user, 2026-11-30, "with
-- the minimap shown the pointer wiggles in place every few seconds" and a
-- /reload may clear it, so a test started after one can miss it. Instead,
-- while the minimap is up, each frame over HITCH ms and each pointer jump
-- straight back is logged as it happens ("wiggle" lines in /cine log), with
-- what was running: a /reload after it saves them. At most MAX lines a
-- session, one a quarter second.
do
	local HITCH, MAX, GAP = 0.05, 300, 0.25
	local lines, lastAt, lastX, lastY, lastDX, lastDY, lastLook = 0, 0, nil, nil, nil, nil, nil
	local watcher = CreateFrame("Frame")
	watcher:SetScript("OnUpdate", function(self, elapsed)
		if lines >= MAX then self:SetScript("OnUpdate", nil) return end
		local alpha = Minimap:GetEffectiveAlpha()
		local x, y = GetCursorPosition()
		local dx, dy = lastX and x - lastX or 0, lastY and y - lastY or 0
		local back = lastDX and math.abs(dx) + math.abs(dy) > 8 and math.abs(lastDX) + math.abs(lastDY) > 8
			and dx * lastDX + dy * lastDY < 0
		local prevDX, prevDY = lastDX, lastDY
		lastX, lastY, lastDX, lastDY = x, y, dx, dy
		local looking = IsMouselooking and IsMouselooking() or false
		local flip = lastLook ~= nil and looking ~= lastLook
		lastLook = looking
		if alpha < 0.5 then return end
		if not (elapsed > HITCH or back or flip) then return end
		local now = GetTime()
		if now - lastAt < GAP then return end
		lastAt, lines = now, lines + 1
		local cursorOn, job = false, false
		if ns.MinimapSweepBusy then cursorOn, job = ns.MinimapSweepBusy() end
		local focus = ns.MouseFocus and ns.MouseFocus()
		local okName, name = pcall(function()
			return focus and ((focus.GetDebugName and focus:GetDebugName()) or focus:GetName()) or "nothing"
		end)
		ns.Log("wiggle", ("%s: frame %.0f ms, minimap alpha %.2f, cursor sweep %s, sweep job %s, mouselook %s, "
			.. "pointer %.0f,%.0f%s on %s, CineMode %s, fight %s, fps %.0f"):format(
			flip and "mouselook " .. (looking and "ON" or "off") or back and "pointer back-jump" or "freeze",
			elapsed * 1000, alpha, tostring(cursorOn), tostring(job), tostring(looking), x, y,
			back and (" (%+.0f,%+.0f then %+.0f,%+.0f)"):format(prevDX, prevDY, dx, dy) or "",
			okName and tostring(name) or "?", tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
			tostring(InCombatLockdown()), GetFramerate()))
	end)
end

local tip
local function Tip()
	if not tip then tip = CreateFrame("GameTooltip", "CinematicDotNameProbe", UIParent, "GameTooltipTemplate") end
	return tip
end

-- Run 2 (2026-11-30, Copper Vein): the tooltip's width is plain (107.15) but
-- every short name gives that same width: a smallest tooltip width. So the
-- name is drawn big in a hidden tooltip of our own, past that floor, and the
-- known names drawn the same way.
-- (Run 4: at 60, one "▾ Iron Deposit" = 432.15 = Iron Deposit 372.15 + 60:
-- the up/down arrow is as wide as the font is tall. But widths come in steps:
-- Iron Deposit, Peacebloom and Stranglekelp all 372.15. So 120, the tallest
-- font the game draws, memory font-max-120.)
local BIG = 120
-- Which names a dot can be: Find Minerals (2580) = ores, Find Herbs (2383) =
-- herbs, both or neither = all.
local ORES = { ["Copper Vein"] = true, ["Tin Vein"] = true, ["Silver Vein"] = true, ["Iron Deposit"] = true,
	["Gold Vein"] = true, ["Mithril Deposit"] = true, ["Truesilver Deposit"] = true, ["Dark Iron Deposit"] = true,
	["Small Thorium Vein"] = true, ["Rich Thorium Vein"] = true, ["Incendicite Mineral Vein"] = true,
	["Lesser Bloodstone Deposit"] = true, ["Indurium Mineral Vein"] = true, ["Large chunks of Amber"] = true }
local function Tracking()
	local ores, herbs = false, false
	if C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo then
		for i = 1, C_Minimap.GetNumTrackingTypes() do
			local ok, info = pcall(C_Minimap.GetTrackingInfo, i)
			if ok and type(info) == "table" and info.active then
				if info.spellID == 2580 then ores = true end
				if info.spellID == 2383 then herbs = true end
			end
		end
	end
	return ores, herbs
end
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

-- Nearby Dots on or off as players switch it since 2026-12-01: its tick in
-- Reveal for (minimapNodesByCursor). On, its Works in row's rule "always" too,
-- so it shows here whatever its ticks: in a copy of the rules set through the
-- kit, so its undo puts them back.
local function DotsRow(r, on)
	r:Set("minimapNodesByCursor", on)
	if not on then return end
	local rules = {}
	for key, text in pairs(ns.db.frameRules or {}) do rules[key] = text end
	rules[ns.MINIMAP_DOTS_ROW] = "always"
	r:Set("frameRules", rules)
end

-- Each way of writing your quests (title, title + an objective line...)
-- measured, the six nearest to a width heard: which one the game draws.
-- (Run qb175: the area measured 1184.6 wide, two rows, and no text tried
-- fit.) questarea and questarrow steps.
local function NearestQuestTexts(r, w)
	local tries = {}
	local function Try(form, text)
		local tw = ns.DotNameSize(text)
		if tw then tries[#tries + 1] = { gap = math.abs(tw - w), arrowGap = math.abs(tw + 120 - w), form = form, text = text, w = tw } end
	end
	for i = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(i)
		if info and not info.isHeader and info.title then
			Try("title", info.title)
			for _, o in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
				local raw = tostring(o.text)
				local bare = raw:gsub(":%s*%d+%s*/%s*%d+%s*$", "")
				local count = ("%s/%s"):format(tostring(o.numFulfilled), tostring(o.numRequired))
				for form, line in pairs({ ["- raw"] = "- " .. raw, raw = raw, ["- n/m name"] = "- " .. count .. " " .. bare,
					["n/m name"] = count .. " " .. bare, ["  - raw"] = "  - " .. raw, ["- name: n/m"] = "- " .. bare .. ": " .. count,
					[" - n/m name"] = " - " .. count .. " " .. bare }) do
					Try("title + " .. form, info.title .. "\n" .. line)
					Try(form .. " alone", line)
				end
			end
		end
	end
	table.sort(tries, function(a, b) return math.min(a.gap, a.arrowGap) < math.min(b.gap, b.arrowGap) end)
	for i = 1, math.min(6, #tries) do
		local t = tries[i]
		r:Log(("  near %.1f: %s %.1f (gap %.2f, with arrow %.2f): %q"):format(w, t.form, t.w, t.gap, t.arrowGap, t.text))
	end
	local _, one = ns.DotNameSize("Ag")
	local _, two = ns.DotNameSize("Ag\nAg")
	r:Log(("  heights: one row %s, two rows %s"):format(tostring(one), tostring(two)))
end

ns.TestKit.Define({
	name = "dotname",
	key = "dotNameTest",
	title = "Minimap dot names",
	about = "can a minimap ore/herb dot's secret name be told by its tooltip's width",
	needs = "Outdoors, Find Minerals or Find Herbs on, an ore or herb dot on your minimap",
	gamepad = false,
	files = { "Dev/DotNameTest.lua", "UI/NodeSweep.lua" },
	settings = { "minimapNodesByCursor", "minimapDotNames", "minimapDotPing" },
	finish = function()
		-- (The corpse step's sweep, cut off: its hand-back and the paused reveals.)
		ns.MapPinSweepDone, ns.dotQuestProbe = nil, nil
		if ns.CursorTestingOff then ns.CursorTestingOff() end
	end,
	steps = {
		{ key = "lines", title = "two names on one tooltip: where the extra width comes from", run = function(r)
			-- (Runs 3 and 6: the Silver Vein + Iron Deposit dot, both behind an
			-- arrow, was wider than its widest name + arrow by 0.6 x the font
			-- size: 35.83 at 60, 71.66 at 120 (467.98 and 908.81). Hands off:
			-- two names drawn as one text with a line break, and as two lines,
			-- with stand-in arrows the font's own size, at 60 and 120.)
			local t = Big()
			local font, _, flags = _G.GameTooltipHeaderText:GetFont()
			local function Width(size, fill)
				t:SetOwner(UIParent, "ANCHOR_NONE")
				t:SetPoint("CENTER")
				fill(t)
				for i = 1, t:NumLines() do
					local left = _G["CinematicDotNameBigTextLeft" .. i]
					if left then left:SetFont(font, size, flags) end
				end
				t:Show()
				t:SetAlpha(0)
				return t:GetWidth(), t:GetHeight()
			end
			local ARROW = "|TInterface\\Buttons\\WHITE8X8:0|t"
			for _, size in ipairs({ 60, 120 }) do
				local sample = size == 60 and 467.98 or 908.81
				local function Log(label, fill)
					local w, h = Width(size, fill)
					r:Log(("%d %s: width %.2f, height %.2f; the dot was %.2f (%+.2f)"):format(size, label, w, h, sample,
						sample - w))
				end
				Log("one name: Iron Deposit", function(x) x:SetText("Iron Deposit") end)
				Log("arrow + Iron Deposit", function(x) x:SetText(ARROW .. " Iron Deposit") end)
				Log("arrow+name, line break", function(x) x:SetText(ARROW .. " Silver Vein\n" .. ARROW .. " Iron Deposit") end)
				Log("name, line break, no arrows", function(x) x:SetText("Silver Vein\nIron Deposit") end)
				Log("arrow+name, two lines", function(x)
					x:SetText(ARROW .. " Silver Vein")
					x:AddLine(ARROW .. " Iron Deposit")
				end)
			end
			Big():Hide()
			r:Pass("measured (the numbers are the result)")
		end, seconds = 3 },
		{ key = "hover", title = "hover a dot: every width, plain or secret", run = function(r)
			r:Require(not InCombatLockdown(), "out of a fight")
			local got
			-- (Run 5 read a quest area the mouse crossed on its way, 1 s in: now
			-- the same tooltip width for a whole second first.)
			local stillW, stillSince
			r:WaitFor("Hover the minimap so it shows, then hold the mouse still on an ORE or HERB dot till this step moves on", {
				check = function()
					if not Minimap:IsMouseOver() or not GameTooltip:IsShown() then stillW = nil return false end
					local okW, w = pcall(GameTooltip.GetWidth, GameTooltip)
					if not okW or Secret(w) then return false end
					if stillW ~= w then stillW, stillSince = w, GetTime() return false end
					if GetTime() - stillSince < 1 then return false end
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
				local ores, herbs = Tracking()
				local any = ores == herbs
				r:Log(("tracking: Find Minerals %s, Find Herbs %s: names looked at = %s"):format(tostring(ores),
					tostring(herbs), any and "all" or (ores and "ores" or "herbs")))
				-- Each name, bare and behind the arrow (as wide as the font is tall).
				local fits, near, list = {}, {}, {}
				for _, name in ipairs(NAMES) do
					if any or (ores and ORES[name]) or (herbs and not ORES[name]) then
						local w = BigName(name) or 0
						list[#list + 1] = { name = name, w = w }
						for _, form in ipairs({ { name, w }, { "arrow + " .. name, w + BIG } }) do
							local gap = math.abs(form[2] - bigW)
							if gap <= 0.5 then fits[#fits + 1] = form[1] end
							near[#near + 1] = { name = form[1], gap = gap, w = form[2] }
						end
					end
				end
				table.sort(near, function(a, b) return a.gap < b.gap end)
				r:Log(("big width %.2f: fits %s; closest %s %.2f, %s %.2f, %s %.2f"):format(bigW,
					#fits > 0 and table.concat(fits, ", ") or "none", near[1].name, near[1].w,
					near[2].name, near[2].w, near[3].name, near[3].w))
				r:Verdict(#fits == 1, "drawn at " .. BIG .. ", exactly one name fits: " .. table.concat(fits, ", "))
				-- Names of the looked-at kind that share a width at this size
				-- (the margin a feature has), bare or with the arrow.
				table.sort(list, function(a, b) return a.w < b.w end)
				local same, all = {}, {}
				for i, n in ipairs(list) do
					all[#all + 1] = ("%s=%.2f"):format(n.name, n.w)
					for j = i + 1, #list do
						local o = list[j]
						for _, d in ipairs({ 0, BIG, -BIG }) do
							if math.abs(n.w + d - o.w) <= 0.5 then
								same[#same + 1] = ("%s%s ~ %s"):format(d == BIG and "arrow+" or "", n.name,
									(d == -BIG and "arrow+" or "") .. o.name)
							end
						end
					end
				end
				r:Log("widths at " .. BIG .. ": " .. table.concat(all, ", "))
				r:Log(("same width at %d (of %d names looked at): %s"):format(BIG, #list,
					#same > 0 and table.concat(same, "; ") or "none"))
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
		{ key = "menu", title = "Show ore and herb names by the minimap on the Minimap page, under Nearby Dots", run = function(r)
			local function Row()
				local entry = ns.FindEntryOf("minimapDotNames")
				return entry and entry.edges and entry.edges.top
			end
			for _, on in ipairs({ true, false }) do
				DotsRow(r, on) -- (its Works in row "always" or "never": its only switch now)
				if _G.SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(0.5) end
				ns.FindSetting("minimapDotNames")
				r:Sleep(3.2) -- (the search looks till the row stays put)
				local row = Row()
				local shown = row and ns.Flag(row:IsVisible())
				r:Verdict(shown, ("/cine find minimapDotNames shows its row (Nearby Dots %s)"):format(on and "on" or "off"))
				if shown then
					local hits = r:Overlaps(row, SettingsPanel)
					r:Verdict(#hits == 0, "the row covers nothing: " .. (#hits > 0 and table.concat(hits, "; ") or "none"))
					local enabled = row.IsEnabled and row:IsEnabled()
					r:Verdict(enabled == on, ("greyed with Nearby Dots off: enabled %s"):format(tostring(enabled)))
				end
				r:Shot(("Minimap page, Nearby Dots %s"):format(on and "on" or "off"), { behind = SettingsPanel })
			end
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		{ key = "tabs", title = "Show Advanced's Reveal / Dot names tabs: the gap under the page's tab row", run = function(r)
			-- (The user's screenshots, 2026-11-30: the two rows touched, before
			-- and after a 12 px move. Where each really is, then a shot of the top.)
			if _G.SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(0.5) end
			ns.FindSetting("handleMinimap")
			r:Sleep(3.2)
			local rows = ns.minimapTabRows
			if not rows then return r:Fail("no ns.minimapTabRows (the Minimap page wasn't built)") end
			local function Box(f)
				if not (f and f.GetTop) then return "none" end
				local ok, t, b, l = pcall(function() return f:GetTop(), f:GetBottom(), f:GetLeft() end)
				return ok and ("top %s bottom %s left %s shown %s"):format(tostring(t), tostring(b), tostring(l),
					tostring(f:IsVisible())) or "error"
			end
			r:Log("page tab row (outer): " .. Box(rows.outer))
			r:Log("page switch: " .. Box(rows.switch))
			r:Log("sub-tab base: " .. Box(rows.subBase))
			r:Log("Reveal tab: " .. Box(rows.subButtons and rows.subButtons[1]))
			local outerBottom = rows.outer and rows.outer:GetBottom()
			local subTop = rows.subButtons and rows.subButtons[1] and rows.subButtons[1]:GetTop()
			if outerBottom and subTop then
				r:Log(("gap between the rows: %.1f"):format(outerBottom - subTop))
				r:Verdict(outerBottom - subTop >= 8, ("a gap of at least 8 under the page's tabs: %.1f"):format(outerBottom - subTop))
			end
			if SettingsPanel.Container and SettingsPanel.Container.SettingsCanvas then
				local scroll = rows.outer:GetParent() and rows.outer:GetParent():GetParent()
				if scroll and scroll.SetVerticalScroll then pcall(scroll.SetVerticalScroll, scroll, 0) end
			end
			r:Sleep(0.5)
			r:Shot("the Minimap page's top: both tab rows", { behind = SettingsPanel })
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		{ key = "feature", title = "Show ore and herb names by the minimap: the sweep names the dot it finds", run = function(r)
			-- (The real feature, NodeSweep.lua cursor.NameDot: Nearby Dots and
			-- Show ore and herb names by the minimap ticked, CineMode on so the minimap fades and the
			-- sweep runs, then off again at the end of the step.)
			r.cineAllowed = true
			DotsRow(r, true) -- (Nearby Dots on: its row, its only switch; an earlier step may have left it "never")
			r:Set("minimapDotNames", true)
			-- (Everything else that holds the minimap up, off for the step: the
			-- sweep only runs while it's faded. Put back by the kit.)
			for _, key in ipairs({ "minimapRevealTurnIns", "minimapRevealAreas", "minimapRevealIcons",
				"minimapRevealMapPin", "minimapQuestGivers", "minimapQuestie", "minimapRevealOnPing", "minimapIndoors",
				"minimapKeepQuest", "minimapKeepOre", "minimapKeepHerbs", "minimapKeepTreasure", "minimapKeepHumanoids",
				"minimapKeepFish", "minimapKeepBeasts", "minimapKeepDemons", "minimapKeepUndead", "minimapKeepDragonkin",
				"minimapKeepElementals", "minimapKeepGiants", "minimapKeepHidden" }) do
				if ns.db[key] then r:Set(key, false) end
			end
			if (ns.db.minimapKeepZones or "") ~= "" then r:Set("minimapKeepZones", "") end
			if ns.IsGatheringTrackingOn and not ns.IsGatheringTrackingOn() then
				r.cineAllowed = nil
				return r:Skip("no ore or herb tracking on (Nearby Dots doesn't sweep without it)")
			end
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned ON by the test")
			end
			ns.dotNameLast = nil
			-- (Run 1, 2026-11-30: stuck, the minimap was up from the start and
			-- never faded, so no sweep ran ("waits: the minimap is up"), and the
			-- wait had no end. Now 60 s at most, and every 5 s why it's up.)
			local started, logged = GetTime(), -math.huge
			local name = r:WaitFor("Stand where an ore or herb dot is on your minimap, mouse over the open world. Hands off", {
				handsOff = true, seconds = 60, check = function()
					local now = GetTime()
					if now - logged >= 5 then
						logged = now
						local okWhy, up, by, _, kind = pcall(ns.MinimapRevealWhy, now)
						r:Log(("%.0f s: minimap alpha %.2f, mouse on it %s, sweep: %s, reveal: %s by %s (%s)"):format(
							now - started, Minimap:GetEffectiveAlpha(), tostring(ns.Flag(Minimap:IsMouseOver())),
							tostring(ns.CursorSweepNoted and ns.CursorSweepNoted()), okWhy and tostring(up) or "error",
							tostring(by), tostring(kind)))
					end
					if ns.DotNameShown() then return ns.DotNameShown() end
					if ns.dotNameLast and not ns.dotNameLast.label then return "none" end
					if now - started >= 60 then return "timeout" end
				end })
			local last = ns.dotNameLast
			r:Log(("found: label %s (%s); shown beside the minimap: %s"):format(tostring(last and last.label),
				tostring(last and last.how), tostring(ns.DotNameShown())))
			r:Shot("the dot's name beside the minimap", { behind = { _G.CinematicDotNameTip or Minimap } })
			r:Verdict(name ~= nil and name ~= "none" and name ~= "timeout",
				"the sweep named the dot and showed it: " .. tostring(name))
			-- (The name for Stays after mouseover from the find, not the whole
			-- hold: the user 2026-12-02, "make it default like 3 seconds".)
			local hold = tonumber(ns.HoldTime("mouseoverHold")) or 3
			local seen = GetTime()
			r:WaitFor("Hands off: the name should go", { handsOff = true, seconds = hold + 3,
				check = function() return ns.DotNameShown() == nil end })
			local after = GetTime() - seen
			local held = tostring(ns.CursorSweepNoted and ns.CursorSweepNoted())
			r:Verdict(ns.DotNameShown() == nil and after <= hold + 1,
				("the name went %.1f s after it showed (Stays after mouseover %d s)"):format(after, hold))
			r:Verdict(held:find("holding") ~= nil and Minimap:GetEffectiveAlpha() > 0.5,
				("the minimap still up for the dot after the name went: %s, alpha %.2f"):format(held, Minimap:GetEffectiveAlpha()))
			r:Set("minimapDotNames", false)
			r:Sleep(1.5)
			r:Verdict(ns.DotNameShown() == nil, "Show ore and herb names by the minimap unticked: the name goes")
			if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		{ key = "list", title = "the Dot names tab and Show ore and herb names by the minimap's options", run = function(r)
			DotsRow(r, true) -- (Nearby Dots on: its row, its only switch; an earlier step may have left it "never")
			r:Set("minimapDotNames", true)
			-- (minimapIndoors: Keep Open, a tab inside Show Advanced since 2026-11-30.)
			for _, key in ipairs({ "minimapDotGatherOnly", "minimapDotUnknown", "minimapDotSwitch", "minimapDotPing",
				"minimapDotAdded", "minimapIndoors" }) do
				if _G.SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(0.5) end
				ns.FindSetting(key)
				r:Sleep(3.2)
				local entry = ns.FindEntryOf(key)
				local row = entry and entry.edges and entry.edges.top
				local shown = row and ns.Flag(row:IsVisible())
				r:Verdict(shown, "/cine find " .. key .. " shows it")
				if shown then
					local hits = r:Overlaps(row, SettingsPanel)
					r:Verdict(#hits == 0, key .. " covers nothing: " .. (#hits > 0 and table.concat(hits, "; ") or "none"))
				end
			end
			r:Shot("the Dot names tab (names on)", { behind = SettingsPanel })
			local all = ns.DotNamesAll()
			r:Log(("names known: %d (%s)"):format(#all, (function()
				local by = {}
				for _, e in ipairs(all) do by[e.kind .. "/" .. e.from] = (by[e.kind .. "/" .. e.from] or 0) + 1 end
				local parts = {}
				for k, v in pairs(by) do parts[#parts + 1] = k .. " " .. v end
				table.sort(parts)
				return table.concat(parts, ", ")
			end)()))
			r:Verdict(#all >= 14, "the list has the built-in names")
			-- (Show ore and herb names by the minimap off: its options grey. The page opened again, so
			-- it's refreshed: run 1 read it before it was.)
			r:Set("minimapDotNames", false)
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(0.5) end
			ns.FindSetting("minimapDotGatherOnly")
			r:Sleep(3.2)
			local entry = ns.FindEntryOf("minimapDotGatherOnly")
			local gather = entry and entry.edges and entry.edges.top
			r:Verdict(gather and gather.IsEnabled and not gather:IsEnabled(), "Show ore and herb names by the minimap off: its options grey")
			-- (The settings audit, 2026-11-30: the tracking switch is under
			-- Nearby Dots now, usable with names off; the Dot names tab's switch
			-- is Show ore and herb names by the minimap.)
			local switchEntry = ns.FindEntryOf("minimapDotSwitch")
			local switchBox = switchEntry and switchEntry.edges and switchEntry.edges.top
			r:Verdict(switchBox and switchBox.IsEnabled and switchBox:IsEnabled(),
				"Switch Find Herbs and Find Minerals still usable with names off")
			local names = ns.FindEntryOf("minimapDotNames")
			r:Log("minimapDotNames found as: " .. tostring(names and names.text))
			r:Shot("Show ore and herb names by the minimap off", { behind = SettingsPanel })
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		{ key = "skill", title = "your gathering skills as Only nodes you can gather reads them", run = function(r)
			for _, each in ipairs({ { "Mining", 186 }, { "Herbalism", 182 } }) do
				r:Probe(("C_SkillInfo.GetSkillLineInfoByID(%d) %s"):format(each[2], each[1]), function()
					local info = C_SkillInfo.GetSkillLineInfoByID(each[2])
					return type(info) == "table" and ("rank %s of %s, name %s"):format(tostring(info.rank),
						tostring(info.maxRank), tostring(info.name)) or tostring(info)
				end)
			end
			r:Log(("read as: ore %s, herb %s (nil = not known: nothing left out)"):format(tostring(ns.DotSkill("ore")),
				tostring(ns.DotSkill("herb"))))
			r:Verdict(ns.DotSkill("ore") ~= nil or ns.DotSkill("herb") ~= nil, "at least one skill reads")
		end },
		{ key = "widths", title = "every known name at size 120: which share a width", run = function(r)
			local by = {}
			for _, entry in ipairs(ns.DotNamesAll()) do
				local w = entry.from == "learned" and entry.width or ns.DotNameSize(entry.name)
				local key = entry.kind .. " " .. (w and ("%.1f"):format(w) or "?")
				by[key] = by[key] or {}
				table.insert(by[key], entry.name)
			end
			local same = {}
			for key, names in pairs(by) do
				if #names > 1 then same[#same + 1] = key .. ": " .. table.concat(names, ", ") end
			end
			table.sort(same)
			r:Log(("names sharing a width (same kind): %s"):format(#same > 0 and table.concat(same, "; ") or "none"))
			r:Pass(("%d width(s) shared"):format(#same))
		end, seconds = 3 },
		{ key = "filter", title = "every name's Reveal unticked: the minimap stays hidden", run = function(r)
			-- (The other half of the feature step: a named dot left out by your
			-- ticks doesn't bring the minimap up, and the sweep says it left one out.)
			r.cineAllowed = true
			DotsRow(r, true) -- (Nearby Dots on: its row, its only switch; an earlier step may have left it "never")
			r:Set("minimapDotNames", true)
			for _, key in ipairs({ "minimapRevealTurnIns", "minimapRevealAreas", "minimapRevealIcons",
				"minimapRevealMapPin", "minimapQuestGivers", "minimapQuestie", "minimapRevealOnPing", "minimapIndoors",
				"minimapKeepQuest", "minimapKeepOre", "minimapKeepHerbs", "minimapKeepTreasure" }) do
				if ns.db[key] then r:Set(key, false) end
			end
			local names = {}
			for _, entry in ipairs(ns.DotNamesAll()) do names[#names + 1] = entry.name end
			r:Set("minimapDotRevealOff", table.concat(names, ","))
			r:Set("minimapDotUnknown", "skip")
			if ns.IsGatheringTrackingOn and not ns.IsGatheringTrackingOn() then
				r.cineAllowed = nil
				return r:Skip("no ore or herb tracking on")
			end
			if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			ns.dotNameLast = nil
			-- (What brought it up, not just its alpha: run q5c28 2026-12-02 let
			-- the dot go, then the mouse on the minimap showed it, alpha 1.00.)
			local started, peak, byDot = GetTime(), 0, nil
			r:WaitFor("Stay where the ore or herb dot is on your minimap, mouse over the open world. Hands off", {
				handsOff = true, seconds = 25, check = function()
					local now = GetTime()
					local into = now - started
					if into > 3 then
						peak = math.max(peak, Minimap:GetEffectiveAlpha())
						local ok, up, by = pcall(ns.MinimapRevealWhy, now)
						if ok and up and tostring(by):find("dot") then byDot = byDot or tostring(by) end
					end
					return into >= 25
				end })
			local last = ns.dotNameLast
			r:Log(("sweep: %s; left out: %s (%s)"):format(tostring(ns.CursorSweepNoted()), tostring(last and last.skipped),
				tostring(last and last.how)))
			r:Verdict(last ~= nil and (last.skipped or 0) > 0, "the sweep heard a dot and left it out")
			r:Verdict(byDot == nil, ("no dot brought the minimap up (by a dot: %s; peak alpha %.2f, any cause)"):format(
				tostring(byDot), peak))
			if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		{ key = "switch", title = "Switch Find Herbs and Find Minerals as you walk", run = function(r)
			local herb, ore
			for i = 1, C_Minimap.GetNumTrackingTypes() do
				local info = C_Minimap.GetTrackingInfo(i)
				if type(info) == "table" and info.spellID == 2383 then herb = i end
				if type(info) == "table" and info.spellID == 2580 then ore = i end
			end
			if not (herb and ore) then return r:Skip("this character doesn't have both Find Herbs and Find Minerals") end
			DotsRow(r, true) -- (Nearby Dots on: its row, its only switch; an earlier step may have left it "never")
			r:Set("minimapDotNames", true)
			r:Set("minimapDotSwitch", true)
			if ns.SyncFeatureLoops then ns.SyncFeatureLoops() end
			ns.switchedAt = nil
			r:WaitFor("Walk 20 yards in any direction, out of a fight", { check = function() return ns.switchedAt ~= nil end })
			r:Verdict(ns.switchedAt ~= nil, "tracking switched after walking")
			r:Set("minimapDotSwitch", false)
		end },
		{ key = "loot", title = "what Learn names from gathering reads from loot", run = function(r)
			local got
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("LOOT_OPENED")
			watch:SetScript("OnEvent", function()
				got = {}
				for slot = 1, GetNumLootItems() do
					local okLink, link = pcall(GetLootSlotLink, slot)
					local secret = okLink and issecretvalue and issecretvalue(link)
					local classID, subclassID
					if okLink and type(link) == "string" and not secret then
						local _
						_, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
					end
					got[#got + 1] = ("slot %d: link %s, class %s/%s"):format(slot, secret and "secret"
						or tostring(okLink and link), tostring(classID), tostring(subclassID))
				end
			end)
			r:WaitFor("Gather any ore or herb node (mine it or pick it)", { check = function() return got ~= nil end })
			watch:UnregisterEvent("LOOT_OPENED")
			for _, line in ipairs(got) do r:Log(line) end
			local ok = false
			for _, line in ipairs(got) do
				if line:find("class 7/7", 1, true) or line:find("class 7/9", 1, true) then ok = true end
			end
			r:Verdict(ok, "the loot reads plain as ore or herb (item class 7, subclass 7 or 9)")
		end },
		{ key = "wiggle", title = "the mouse with the minimap shown: each freeze and what ran", run = function(r)
			-- (The user, 2026-11-30: with the minimap shown the pointer "wiggles
			-- in place every few seconds" and won't move much meanwhile. Nothing
			-- of ours moves the real pointer, so: is the game freezing then, is a
			-- sweep running with the minimap up, does mouselook flick on? Every
			-- frame for 20 s once the minimap is up, settings as they are, the
			-- CPU profiler (deep) on to name what took the time.)
			local RECORD, HITCH = 20, 0.05
			local frames, hitches, sweepUp, look, reversals, ms = 0, {}, 0, 0, 0, {}
			local lastX, lastY, lastDX, lastDY, lastLook
			local started
			local watch = CreateFrame("Frame")
			watch:SetScript("OnUpdate", function(_, elapsed)
				if not started then return end
				frames = frames + 1
				local now = GetTime() - started
				local x, y = GetCursorPosition()
				local cursorOn, job = ns.MinimapSweepBusy()
				local alpha = Minimap:GetEffectiveAlpha()
				local looking = IsMouselooking and IsMouselooking() or false
				if looking ~= lastLook then
					if lastLook ~= nil then
						look = look + 1
						r:Log(("%.2f s: mouselook %s"):format(now, looking and "ON" or "off"))
					end
					lastLook = looking
				end
				if cursorOn and alpha > 0.01 then sweepUp = sweepUp + 1 end
				-- (A wiggle: the pointer jumping one way, then straight back.)
				local dx, dy = lastX and x - lastX or 0, lastY and y - lastY or 0
				if lastDX and math.abs(dx) + math.abs(dy) > 8 and math.abs(lastDX) + math.abs(lastDY) > 8
					and dx * lastDX + dy * lastDY < 0 then
					reversals = reversals + 1
					if reversals <= 30 then
						r:Log(("%.2f s: pointer back-jump %+.0f,%+.0f then %+.0f,%+.0f (frame %.0f ms, sweep %s, job %s)"):format(
							now, lastDX, lastDY, dx, dy, elapsed * 1000, tostring(cursorOn), tostring(job)))
					end
				end
				lastX, lastY, lastDX, lastDY = x, y, dx, dy
				ms[#ms + 1] = elapsed * 1000
				if elapsed > HITCH and #hitches < 40 then
					local focus = ns.MouseFocus and ns.MouseFocus()
					local okName, name = pcall(function()
						return focus and ((focus.GetDebugName and focus:GetDebugName()) or focus:GetName()) or "nothing"
					end)
					hitches[#hitches + 1] = ("%.2f s: frame took %.0f ms; minimap alpha %.2f, cursor sweep %s, sweep job %s, "
						.. "mouselook %s, pointer %.0f,%.0f on %s, fight %s"):format(now, elapsed * 1000, alpha, tostring(cursorOn),
						tostring(job), tostring(looking), x, y, okName and tostring(name) or "?", tostring(InCombatLockdown()))
				end
			end)
			r:WaitFor("With the minimap showing, move the mouse around over the open world till this step moves on (20 s)", {
				check = function()
					if not started then
						if Minimap:GetEffectiveAlpha() > 0.9 then
							started = GetTime()
							r:Log(("recording: CineMode %s, Nearby Dots %s, Show ore and herb names by the minimap %s, switch %s, tracking on %s; %s"):format(
								tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.db.minimapNodesByCursor),
								tostring(ns.db.minimapDotNames), tostring(ns.db.minimapDotSwitch),
								tostring(ns.IsGatheringTrackingOn and ns.IsGatheringTrackingOn()),
								tostring(ns.MinimapSweepState and select(2, pcall(ns.MinimapSweepState)))))
							if ns.StartProfile then r.profiling = ns.StartProfile(RECORD + 1, true, true) end
						end
						return false
					end
					return GetTime() - started >= RECORD
				end })
			watch:SetScript("OnUpdate", nil)
			if r.profiling and ns.StopProfile then
				local print, peek = ns.Print, ns.PeekChat
				ns.Print, ns.PeekChat = function() end, nil
				pcall(ns.StopProfile)
				ns.Print, ns.PeekChat = print, peek
				r.profiling = nil
				local inSlow = false
				for _, line in ipairs(ns.lastProfile and ns.lastProfile.lines or {}) do
					if line:find("^slow calls") then inSlow = true end
					if inSlow or line:find("^game's profiler") or line:find("spike") then r:Log("cpu: " .. line) end
				end
			end
			table.sort(ms)
			r:Log(("%d frames in %d s; frame ms median %.1f, 95th %.1f, worst %.1f; %d frames over %d ms"):format(frames, RECORD,
				ms[math.max(1, math.floor(#ms / 2))] or 0, ms[math.max(1, math.floor(#ms * 0.95))] or 0, ms[#ms] or 0,
				#hitches, HITCH * 1000))
			for _, line in ipairs(hitches) do r:Log("freeze " .. line) end
			r:Log(("pointer back-jumps %d, mouselook flips %d, frames the cursor sweep ran with the minimap up %d"):format(
				reversals, look, sweepUp))
			r:Verdict(sweepUp == 0, ("the cursor sweep never ran with the minimap shown (%d frames)"):format(sweepUp))
			r:Verdict(look == 0, ("mouselook never flicked on (%d flips)"):format(look))
			r:Verdict(#hitches == 0, ("no frame over %d ms (%d)"):format(HITCH * 1000, #hitches))
		end },
		{ key = "corpse", title = "a ghost: does the sweep hear your corpse's arrow as a dot", run = function(r)
			-- (The user 2026-12-02: the minimap up on a corpse run, the game's
			-- "Corpse" tooltip on its arrow. Forever's minimap names are secret,
			-- so a secret line counts as a dot unless a known spot explains it
			-- (cursor.Known: Questie, the map pin, group members; no corpse).
			-- One whole sweep, as mappin's, then the points near your corpse.)
			-- (Where you died: UnitPosition while dead, before releasing, as
			-- DeathVision.lua saves it. Run qee14: the map's corpse marker gave
			-- nothing right after the release.)
			local function Plain(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) end
			local died
			local function SaveDeath()
				if ns.Flag(UnitIsDead("player")) and not ns.Flag(UnitIsGhost("player")) then
					local n, w, _, instance = UnitPosition("player")
					if Plain(n) and Plain(w) then died = { n = n, w = w, instance = instance } end
				end
			end
			if not ns.Flag(UnitIsGhost("player")) then
				r:WaitFor("Die and release your spirit, then stand with your corpse's arrow inside the minimap (not on its rim)",
					{ check = function() SaveDeath() return ns.Flag(UnitIsGhost("player")) end })
			end
			local why = "?"
			local function Corpse()
				local n, w, _, instance = UnitPosition("player")
				if died and Plain(n) and Plain(w) and instance == died.instance then
					return { north = died.n - n, west = died.w - w, from = "saved at death" }
				end
				-- (Else the game's corpse marker, each part logged when it fails.)
				local mapID = C_Map.GetBestMapForUnit("player")
				local okBody, body = pcall(C_DeathInfo.GetCorpseMapPosition, mapID)
				local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
				-- (Not "body and Get...": and keeps only the first of its returns.)
				local there, here
				if okBody and body then there = select(2, C_Map.GetWorldPosFromMapPos(mapID, body)) end
				if pos then here = select(2, C_Map.GetWorldPosFromMapPos(mapID, pos)) end
				why = ("died %s, map %s, corpse marker %s, you on the map %s, world corpse %s, world you %s"):format(
					died and ("saved, instance " .. tostring(died.instance) .. " vs now " .. tostring(instance)) or "not seen",
					tostring(mapID), okBody and tostring(body ~= nil) or ("error " .. tostring(body)), tostring(pos ~= nil),
					tostring(there ~= nil), tostring(here ~= nil))
				if not (there and here and Plain(there.x) and Plain(here.x)) then return nil end
				-- (C_Map's world x is north, y west: MapPinSpot's sums.)
				return { north = there.x - here.x, west = there.y - here.y, from = "the map's corpse marker" }
			end
			local spot
			r:WaitFor("Hands off: reading where your corpse is", { handsOff = true, seconds = 10,
				check = function() spot = Corpse() return spot end })
			if not spot then return r:Fail("your corpse's place can't be read: " .. why) end
			r:Log("corpse place from " .. spot.from)
			local away = math.sqrt(spot.north ^ 2 + spot.west ^ 2)
			local okRadius, radius = pcall(C_Minimap.GetViewRadius)
			r:Log(("corpse %.1f yd north, %.1f yd west (%.0f yd away); the minimap shows %s yd"):format(spot.north,
				spot.west, away, okRadius and tostring(radius) or "?"))
			if okRadius and type(radius) == "number" and away > radius * 0.8 then
				r:WaitFor("Walk toward your corpse till its arrow is inside the minimap, then stop", { check = function()
					local now = Corpse()
					return now and math.sqrt(now.north ^ 2 + now.west ^ 2) <= radius * 0.8
				end })
				spot = Corpse() or spot
			end
			-- (CineMode on and kept on: run qeb3b, the kit turned it back off
			-- mid-step and the minimap was never faded.)
			r.cineAllowed = true
			if not (ns.IsCineModeOn and ns.IsCineModeOn()) and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned ON by the test")
			end
			-- What keeps the minimap up as a ghost, as it is (reveals not
			-- paused): 10 s watched, then each reason the game and our pass give.
			-- (Run qeb3b: as a ghost no tracking was on, so Nearby Dots didn't sweep.)
			r:Log(("tracking on (ore/herb/treasure): %s; Nearby Dots: %s"):format(
				tostring(ns.IsGatheringTrackingOn and ns.IsGatheringTrackingOn()), tostring(ns.CursorSweepNoted())))
			local started, peak, byDot, reasons = GetTime(), 0, nil, {}
			r:WaitFor("Hands off: watching the minimap 10 s, mouse over the open world", { handsOff = true, seconds = 12,
				check = function()
					local now = GetTime()
					if now - started > 2 then
						peak = math.max(peak, Minimap:GetEffectiveAlpha())
						local ok, up, by, _, kind = pcall(ns.MinimapRevealWhy, now)
						if ok and up then
							local key = ("%s (%s)"):format(tostring(by), tostring(kind))
							reasons[key] = true
							if tostring(by):find("dot") then byDot = key end
						end
					end
					return now - started >= 10
				end })
			local list = {}
			for key in pairs(reasons) do list[#list + 1] = key end
			table.sort(list)
			r:Log(("watched 10 s: peak alpha %.2f; reveals that held it up: %s"):format(peak,
				#list > 0 and table.concat(list, ", ") or "none"))
			local entry
			for _, each in ipairs(ns.managed or {}) do
				if each.frame == Minimap then entry = each end
			end
			if entry and ns.WhyLater then
				local said
				ns.WhyLater(entry, function(ok, status, out)
					local parts = {}
					for _, reason in ipairs(ok and out or {}) do
						parts[#parts + 1] = ("[%s] %s"):format(tostring(reason.state), tostring(reason.text))
					end
					said = ("why Minimap: %s | %s"):format(ok and tostring(status) or ("error " .. tostring(status)),
						#parts > 0 and table.concat(parts, "; ") or "no reasons")
				end)
				r:WaitFor("Hands off: reading why the minimap is up", { handsOff = true, seconds = 5,
					check = function() return said end })
				r:Log(tostring(said or "why Minimap: no answer in 5 s"))
			end
			r:Shot("the minimap as a ghost, your corpse on it", { behind = Minimap })
			r:Verdict(byDot == nil, ("Nearby Dots didn't hold the minimap up as a ghost (by a dot: %s)"):format(tostring(byDot)))
			local got
			function ns.MapPinSweepDone(verdict, dots) ns.MapPinSweepDone = nil got = { verdict, dots } end
			local ok, err = pcall(ns.CursorSweepTest, "mappin")
			if not ok then
				ns.MapPinSweepDone = nil
				return r:Fail("sweep error: " .. tostring(err))
			end
			r:WaitFor("Hands off: rest the mouse over the open world, don't move", { handsOff = true, seconds = 60,
				check = function() return got end })
			local dots = got and got[2]
			if not (dots and dots.reach) then
				r.cineAllowed = nil
				return r:Skip("the test's own sweep didn't run (so whether it would hear the corpse isn't known): "
					.. tostring(got and got[1]))
			end
			spot = Corpse() or spot
			local byName, near, nearest = {}, 0, nil
			for _, point in ipairs(dots) do
				local yards = math.sqrt((point.north - spot.north) ^ 2 + (point.west - spot.west) ^ 2)
				if yards <= dots.reach then
					byName[point.name] = (byName[point.name] or 0) + 1
					near, nearest = near + 1, math.min(nearest or yards, yards)
				end
			end
			local parts = {}
			for name, count in pairs(byName) do parts[#parts + 1] = ("%s x%d"):format(name, count) end
			table.sort(parts)
			r:Log(("%s; %d points within %.0f yd of the corpse (nearest %s yd): %s"):format(tostring(got[1]), near,
				dots.reach, nearest and ("%.1f"):format(nearest) or "-", #parts > 0 and table.concat(parts, ", ") or "none"))
			r:Shot("the minimap with your corpse on it", { behind = Minimap })
			local asDot = byName[ns.CURSOR_DOT_NAMES.dot] or 0
			local asKnown = byName[ns.CURSOR_DOT_NAMES.known] or 0
			r:Verdict(asDot == 0, ("your corpse isn't heard as a dot that brings the minimap up (%d points heard it as %q)"):format(
				asDot, ns.CURSOR_DOT_NAMES.dot))
			-- (The fix, 2026-12-02: ns.CorpseSpot among the known spots.)
			r:Verdict(asKnown > 0, ("your corpse is heard as a known spot, left out (%d points; the corpse spot now %s)"):format(
				asKnown, ns.CorpseSpot() and "read" or "NOT read"))
			r.cineAllowed = nil
		end },
		{ key = "questarea", title = "a quest of yours on the minimap: heard as your quest, not a node, no ping", run = function(r)
			-- (The user 2026-12-03: Ping the dot it finds pinged a quest
			-- objective as ore. A dot no ore name fits counted as the kind you
			-- track; now NodeSweep.lua cursor.QuestDot matches its width to your
			-- quests' titles, with and without their objectives.)
			-- A quest of yours on the minimap: the nearest, by the game's own
			-- quest spots (the middle of its area, or where it's handed in).
			local function Near()
				local mapID = C_Map.GetBestMapForUnit("player")
				local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
				if not pos then return nil, "no place on the map" end
				local _, here = C_Map.GetWorldPosFromMapPos(mapID, pos)
				local okR, radius = pcall(C_Minimap.GetViewRadius)
				local quests = C_QuestLog.GetQuestsOnMap and C_QuestLog.GetQuestsOnMap(mapID)
				if not (here and okR and type(radius) == "number" and type(quests) == "table") then return nil, "no quests here" end
				local best, bestYards
				for _, quest in ipairs(quests) do
					local spot = CreateVector2D(quest.x, quest.y)
					local _, there = C_Map.GetWorldPosFromMapPos(mapID, spot)
					if there then
						local yards = math.sqrt((here.x - there.x) ^ 2 + (here.y - there.y) ^ 2)
						if not bestYards or yards < bestYards then best, bestYards = quest.questID, yards end
					end
				end
				if best and bestYards <= radius + 25 then -- (an area reaches past its middle: NodeSweep.lua QUEST_AREA_REACH)
					return ("%s (%.0f yd, view %.0f yd)"):format(tostring(C_QuestLog.GetTitleForQuestID(best)), bestYards, radius)
				end
				return nil, best and ("nearest quest %.0f yd away, view %.0f yd"):format(bestYards, radius) or "no quests on this map"
			end
			local quest = Near()
			if not quest then
				quest = r:WaitFor("Walk into one of your quest areas (the blue shape on the minimap), then stop", {
					check = function() return (Near()) end })
			end
			r:Log("quest on the minimap: " .. tostring(quest))
			r:Log(("tracking on (ore/herb/treasure): %s"):format(tostring(ns.IsGatheringTrackingOn and ns.IsGatheringTrackingOn())))
			-- Your quests as the sweep sizes them.
			local widths = ns.DotQuestWidths()
			local parts = {}
			for i, each in ipairs(widths) do
				if i <= 12 then parts[#parts + 1] = ("%s %.1f"):format(each.title, each.w) end
			end
			r:Log(("quest widths (%d): %s"):format(#widths, table.concat(parts, "; ")))
			r:Verdict(#widths > 0, "your quests are sized for the sweep: " .. #widths)
			r.cineAllowed = true
			DotsRow(r, true)
			r:Set("minimapDotPing", "ore,herb,treasure,unknown")
			if not (ns.IsCineModeOn and ns.IsCineModeOn()) and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned ON by the test")
			end
			-- Each way: names on (as you play) and off. A whole sweep, every
			-- point's names; each width heard once drawn line by line.
			if not ns.dotPingHooked then
				ns.dotPingHooked, ns.dotPingCalls = true, 0
				hooksecurefunc(Minimap, "PingLocation", function() ns.dotPingCalls = ns.dotPingCalls + 1 end)
			end
			local QUEST, DOT = ns.CURSOR_DOT_NAMES.quest, ns.CURSOR_DOT_NAMES.dot
			for _, names in ipairs({ true, false }) do
				r:Set("minimapDotNames", names)
				ns.dotQuestProbe = {}
				-- (Run q02c2: 0.6 s after Run all a mouse button was still down,
				-- "can't now: you're turning the camera", and the step skipped.
				-- A "can't now" is tried again after a second, 5 tries.)
				local got
				for try = 1, 5 do
					got = nil
					function ns.MapPinSweepDone(verdict, dots) ns.MapPinSweepDone = nil got = { verdict, dots } end
					local ok, err = pcall(ns.CursorSweepTest, "mappin")
					if not ok then
						ns.MapPinSweepDone, ns.dotQuestProbe = nil, nil
						return r:Fail("sweep error: " .. tostring(err))
					end
					r:WaitFor("Hands off: rest the mouse over the open world, don't move", { handsOff = true, seconds = 60,
						check = function() return got end })
					if got and got[2] and got[2].reach then break end
					r:Log(("try %d: %s"):format(try, tostring(got and got[1])))
					if not tostring(got and got[1]):find("can't now") then break end
					r:Sleep(1)
				end
				local dots = got and got[2]
				for _, line in ipairs(ns.dotQuestProbe) do r:Log("  drawn: " .. line) end
				-- (Run qb175: the area measured 1184.6 wide, two rows, and no
				-- text tried fit. Each way of writing your quests, the nearest
				-- to each width heard: which one the game draws.)
				for _, w in ipairs(names and ns.dotQuestProbe.widths or {}) do NearestQuestTexts(r, w) end
				ns.dotQuestProbe = nil
				if not (dots and dots.reach) then
					r.cineAllowed = nil
					return r:Skip("the test's own sweep didn't run: " .. tostring(got and got[1]))
				end
				local byName = {}
				for _, point in ipairs(dots) do byName[point.name] = (byName[point.name] or 0) + 1 end
				parts = {}
				for name, count in pairs(byName) do parts[#parts + 1] = ("%s x%d"):format(name, count) end
				table.sort(parts)
				r:Log(("names %s: %s; blobs hidden %s"):format(names and "on" or "off",
					#parts > 0 and table.concat(parts, ", ") or "nothing heard", tostring(ns.minimapBlobsHidden)))
				local AREA = ns.CURSOR_DOT_NAMES.area
				local left = (byName[QUEST] or 0) + (byName[AREA] or 0)
				r:Verdict(left > 0 and (byName[DOT] or 0) < left, ("names %s: your quest's area left out (%d by its width, %d as an area; %d still %q)"):format(
					names and "on" or "off", byName[QUEST] or 0, byName[AREA] or 0, byName[DOT] or 0, DOT))
				-- (Run qb4f6 found the area's text: title + "- " + its own objective.)
				r:Verdict((byName[QUEST] or 0) > 0, ("names %s: your quest's area matched by its width (%d points)"):format(
					names and "on" or "off", byName[QUEST] or 0))
			end
			-- As you play: names on, the minimap faded, 15 s watched. No ping
			-- and no reveal by a dot, unless a real node is named near.
			r:Set("minimapDotNames", true)
			-- (Run qb175: the minimap stayed up the whole 15 s, "waits: the
			-- minimap is up", so no sweep ran and the no-ping verdict proved
			-- nothing. Faded first, 30 s at most; a sweep has to have run.)
			-- (Run qb4f6: it never faded, stuck 3.5 min till Skip step:
			-- seconds is only the countdown shown. Now the check ends it at 30 s,
			-- and every other reveal is off for this part, as the feature step
			-- has it: in a quest's area Quest areas would hold it up.)
			for _, key in ipairs({ "minimapRevealTurnIns", "minimapRevealAreas", "minimapRevealIcons",
				"minimapRevealMapPin", "minimapQuestGivers", "minimapQuestie", "minimapRevealOnPing", "minimapIndoors",
				"minimapKeepQuest", "minimapKeepOre", "minimapKeepHerbs", "minimapKeepTreasure", "minimapKeepHumanoids",
				"minimapKeepFish", "minimapKeepBeasts", "minimapKeepDemons", "minimapKeepUndead", "minimapKeepDragonkin",
				"minimapKeepElementals", "minimapKeepGiants", "minimapKeepHidden" }) do
				if ns.db[key] then r:Set(key, false) end
			end
			if (ns.db.minimapKeepZones or "") ~= "" then r:Set("minimapKeepZones", "") end
			local waitStart, waitLogged = GetTime(), -math.huge
			local faded = r:WaitFor("Hands off: waiting for the minimap to fade (30 s at most)", { handsOff = true, seconds = 30,
				check = function()
					local now = GetTime()
					if Minimap:GetEffectiveAlpha() < 0.05 then return "faded" end
					if now - waitLogged >= 5 then
						waitLogged = now
						local okWhy, up, by, _, kind = pcall(ns.MinimapRevealWhy, now)
						r:Log(("%.0f s: alpha %.2f, up %s by %s (%s), sweep: %s"):format(now - waitStart, Minimap:GetEffectiveAlpha(),
							okWhy and tostring(up) or "error", tostring(by), tostring(kind),
							tostring(ns.CursorSweepNoted and ns.CursorSweepNoted())))
					end
					if now - waitStart >= 30 then return "timeout" end
				end })
			faded = faded == "faded"
			r:Log(("minimap faded %s; sweep: %s"):format(tostring(faded), tostring(ns.CursorSweepNoted and ns.CursorSweepNoted())))
			ns.dotNameLast = nil
			local calls, started, byDot, swept = ns.dotPingCalls, GetTime(), nil, false
			r:WaitFor("Hands off: watching the minimap 15 s, mouse over the open world", { handsOff = true, seconds = 17,
				check = function()
					local now = GetTime()
					local okWhy, up, by, _, kind = pcall(ns.MinimapRevealWhy, now)
					if okWhy and up and tostring(by):find("dot") then byDot = ("%s (%s)"):format(tostring(by), tostring(kind)) end
					local noted = tostring(ns.CursorSweepNoted and ns.CursorSweepNoted())
					if noted:find("^swept") then swept = noted end
					return now - started >= 15
				end })
			local pings = ns.dotPingCalls - calls
			local named = ns.dotNameLast and ns.dotNameLast.label
			r:Log(("15 s: pings %d, held up by a dot %s, named %s; sweep: %s"):format(pings, tostring(byDot), tostring(named),
				tostring(ns.CursorSweepNoted and ns.CursorSweepNoted())))
			r:Shot("the minimap in your quest's area", { behind = Minimap })
			r:Log("a live sweep ran: " .. tostring(swept))
			if named then
				r:Log("a real node was named near (" .. tostring(named) .. "): the no-ping verdict is left out")
			elseif not swept then
				r:Skip("no live sweep ran in the 15 s (minimap faded " .. tostring(faded) .. "): no-ping not proven")
			else
				r:Verdict(pings == 0 and byDot == nil, ("no ping and no reveal by a dot in your quest's area (pings %d, by %s)"):format(
					pings, tostring(byDot)))
			end
			if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		{ key = "questarrow", title = "a quest's arrow on the minimap's rim: left out, not a dot that brings the minimap up", run = function(r)
			-- (The user 2026-12-11: the Why window said the minimap was up for
			-- "a dot on the minimap" with only Gnoll Infestation's arrow on its
			-- rim. cursor.QuestDot matches a secret dot's width to your quests'
			-- titles; this one wasn't matched, cause not known. The old sweep
			-- told an arrow by where it is, OnlyAtRim; the cursor sweep doesn't.)
			-- Your quests on this map, by the game's own quest spots, past the
			-- minimap's view: their areas are off it, so their arrows are on its rim.
			local function Arrows()
				local mapID = C_Map.GetBestMapForUnit("player")
				local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
				if not pos then return nil, "no place on the map" end
				local _, here = C_Map.GetWorldPosFromMapPos(mapID, pos)
				local okR, radius = pcall(C_Minimap.GetViewRadius)
				local quests = C_QuestLog.GetQuestsOnMap and C_QuestLog.GetQuestsOnMap(mapID)
				if not (here and okR and type(radius) == "number" and type(quests) == "table") then return nil, "no quests here" end
				local far, near = {}, {}
				for _, quest in ipairs(quests) do
					local _, there = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(quest.x, quest.y))
					if there then
						local yards = math.sqrt((here.x - there.x) ^ 2 + (here.y - there.y) ^ 2)
						local text = ("%s %.0f yd"):format(tostring(C_QuestLog.GetTitleForQuestID(quest.questID)), yards)
						if yards > radius + 25 then far[#far + 1] = text else near[#near + 1] = text end
					end
				end
				if #far == 0 then return nil, ("no quest of yours past the minimap's view (%.0f yd)"):format(radius) end
				return ("off the minimap (arrows): %s; on it: %s; view %.0f yd"):format(table.concat(far, ", "),
					#near > 0 and table.concat(near, ", ") or "none", radius)
			end
			-- (Run q48af: "quest widths in use 0" at the start, right after the
			-- queue's reload; built only once a dot asked. Since 2026-12-11 built at
			-- login with the sweep's settings on. Read without asking, first thing.)
			-- (Run q462a: "a dot asked true" at the start proved nothing, the build
			-- ahead's own call counted as an ask. Now the times: first whole before
			-- a dot's first ask is the login build working.)
			local n0, current0, asked0, times = ns.DotQuestWidthsState()
			local function Since(t) return t and ("%.1f s"):format(t - times.loaded) or "never" end
			r:Log(("at the start: quest widths in use %d, up to date %s, a dot asked %s; after load: first whole %s, a dot's first ask %s"):format(
				n0, tostring(current0), tostring(asked0), Since(times.whole), Since(times.asked)))
			local waitAt = GetTime()
			r:WaitFor("Hands off: the quest widths built after login (15 s at most)", { handsOff = true, seconds = 15,
				check = function()
					local _, current = ns.DotQuestWidthsState()
					return current or GetTime() - waitAt >= 15
				end })
			local n1, current1, asked1 = ns.DotQuestWidthsState()
			r:Log(("after %.1f s: quest widths in use %d, up to date %s, a dot asked %s"):format(GetTime() - waitAt, n1,
				tostring(current1), tostring(asked1)))
			r:Log(("after load: first whole %s, a dot's first ask %s"):format(Since(times.whole), Since(times.asked)))
			r:Verdict(current1 and n1 > 0 and times.whole ~= nil and (times.asked == nil or times.whole <= times.asked),
				("after login the quest widths are whole (%d) before a dot first asks (whole %s, asked %s after load)"):format(
				n1, Since(times.whole), Since(times.asked)))
			local arrows = Arrows()
			if not arrows then
				arrows = r:WaitFor("Stand where one of your quests' arrows is on the minimap's rim (its area off the minimap), then stop", {
					check = function() return (Arrows()) end })
			end
			r:Log("quests: " .. tostring(arrows))
			r:Log(("minimapDotNames %s (yours, kept for the first part), tracking on (ore/herb/treasure): %s"):format(
				tostring(ns.db.minimapDotNames), tostring(ns.IsGatheringTrackingOn and ns.IsGatheringTrackingOn())))
			-- The widths a dot is matched against now (as a live sweep gets them),
			-- before anything here builds the whole list.
			local function WidthsNow(label)
				local list, current = ns.DotQuestWidthsNow()
				local parts = {}
				for i, each in ipairs(list or {}) do
					if i <= 16 then parts[#parts + 1] = ("%s %.1f"):format(each.title, each.w) end
				end
				r:Log(("%s: quest widths in use %d, up to date %s: %s"):format(label, #(list or {}), tostring(current),
					table.concat(parts, "; ")))
			end
			WidthsNow("before")
			local titles = {}
			for i = 1, C_QuestLog.GetNumQuestLogEntries() do
				local info = C_QuestLog.GetInfo(i)
				if info and not info.isHeader and info.title then
					local w = ns.DotNameSize(info.title)
					titles[#titles + 1] = ("%s %s"):format(info.title, w and ("%.1f"):format(w) or "?")
				end
			end
			r:Log(("your quest log (%d), each title's width: %s"):format(#titles, table.concat(titles, "; ")))
			-- 1. As you play: CineMode on, every reveal but Nearby Dots off, your
			-- own names setting. Does the minimap fade, or does a dot hold it up?
			r.cineAllowed = true
			DotsRow(r, true)
			for _, key in ipairs({ "minimapRevealTurnIns", "minimapRevealAreas", "minimapRevealIcons",
				"minimapRevealMapPin", "minimapQuestGivers", "minimapQuestie", "minimapRevealOnPing", "minimapIndoors",
				"minimapKeepQuest", "minimapKeepOre", "minimapKeepHerbs", "minimapKeepTreasure", "minimapKeepHumanoids",
				"minimapKeepFish", "minimapKeepBeasts", "minimapKeepDemons", "minimapKeepUndead", "minimapKeepDragonkin",
				"minimapKeepElementals", "minimapKeepGiants", "minimapKeepHidden" }) do
				if ns.db[key] then r:Set(key, false) end
			end
			if (ns.db.minimapKeepZones or "") ~= "" then r:Set("minimapKeepZones", "") end
			if not (ns.IsCineModeOn and ns.IsCineModeOn()) and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				r:Log("CineMode turned ON by the test")
			end
			local started, logged, byDot = GetTime(), -math.huge, nil
			r:WaitFor("Hands off: watching the minimap 25 s, mouse over the open world", { handsOff = true, seconds = 25,
				check = function()
					local now = GetTime()
					local okWhy, up, by, _, kind = pcall(ns.MinimapRevealWhy, now)
					if okWhy and up and tostring(by):find("dot") then byDot = byDot or ("%s (%s)"):format(tostring(by), tostring(kind)) end
					if now - logged >= 5 then
						logged = now
						r:Log(("%.0f s: alpha %.2f, up %s by %s (%s), sweep: %s"):format(now - started, Minimap:GetEffectiveAlpha(),
							okWhy and tostring(up) or "error", tostring(by), tostring(kind),
							tostring(ns.CursorSweepNoted and ns.CursorSweepNoted())))
					end
					return now - started >= 25
				end })
			WidthsNow("after 25 s")
			r:Shot("the minimap with your quest's arrow on its rim", { behind = Minimap })
			r:Verdict(byDot == nil, ("as you play: the minimap isn't held up by a dot with only quest arrows on it (by %s)"):format(
				tostring(byDot)))
			-- 2. One whole sweep each way (names on and off): every point's name
			-- and how far from the middle, each width heard drawn line by line.
			local DOT = ns.CURSOR_DOT_NAMES.dot
			local RIM = 24 -- (NodeSweep.lua RIM_BAND: the old sweep's rim)
			-- (Run q462a: a Redridge Mystic pulled you and the sweeps couldn't run.)
			if InCombatLockdown() or UnitAffectingCombat("player") then
				r:WaitFor("Out of the fight first: kill it or run off, then stand still", {
					check = function() return not (InCombatLockdown() or UnitAffectingCombat("player")) end })
			end
			for _, names in ipairs({ true, false }) do
				r:Set("minimapDotNames", names)
				ns.dotQuestProbe = {}
				local got
				for try = 1, 8 do
					got = nil
					function ns.MapPinSweepDone(verdict, dots) ns.MapPinSweepDone = nil got = { verdict, dots } end
					local ok, err = pcall(ns.CursorSweepTest, "mappin")
					if not ok then
						ns.MapPinSweepDone, ns.dotQuestProbe = nil, nil
						return r:Fail("sweep error: " .. tostring(err))
					end
					r:WaitFor("Hands off: rest the mouse over the open world, don't move", { handsOff = true, seconds = 60,
						check = function() return got end })
					if got and got[2] and got[2].reach then break end
					r:Log(("try %d: %s"):format(try, tostring(got and got[1])))
					-- (Run q462a: "a sweep is running" ended it: the live sweep's turn.)
					local said = tostring(got and got[1])
					if not (said:find("can't now") or said:find("a sweep is running")) then break end
					r:Sleep(1)
				end
				for _, line in ipairs(ns.dotQuestProbe) do r:Log("  drawn: " .. line) end
				for _, w in ipairs(names and ns.dotQuestProbe.widths or {}) do
					NearestQuestTexts(r, w)
					-- (Run q462a: a dot 942.1 wide fit no quest (nearest 0.83 off,
					-- NAME_FIT 0.5). A creature tracked (a druid's Track Humanoids)?
					-- Every name near you measured: your target, mouseover, soft
					-- targets, each plate.)
					local seen, near = {}, {}
					local function TryUnit(unit)
						local name = UnitExists(unit) and UnitName(unit)
						if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) or seen[name] then return end
						seen[name] = true
						local okW, tw = pcall(ns.DotNameSize, name)
						tw = okW and tw or nil
						if tw then near[#near + 1] = { name = name, gap = math.min(math.abs(tw - w), math.abs(tw + 120 - w)), w = tw } end
					end
					for _, unit in ipairs({ "target", "mouseover", "softenemy", "softfriend", "focus" }) do TryUnit(unit) end
					for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
						local each = ns.TestSteps.UnitOf(plate)
						if each then TryUnit(each) end
					end
					table.sort(near, function(a, b) return a.gap < b.gap end)
					local parts = {}
					for i = 1, math.min(5, #near) do parts[i] = ("%s %.1f (gap %.2f)"):format(near[i].name, near[i].w, near[i].gap) end
					r:Log(("  near %.1f, names around you (%d): %s"):format(w, #near, #parts > 0 and table.concat(parts, "; ") or "none"))
				end
				-- (What the minimap tracks: a creature kind's dots carry the creature's name.)
				local tracking = {}
				if C_Minimap and C_Minimap.GetNumTrackingTypes then
					for i = 1, C_Minimap.GetNumTrackingTypes() do
						local info = C_Minimap.GetTrackingInfo(i)
						if type(info) == "table" and info.active then tracking[#tracking + 1] = tostring(info.name) end
					end
				end
				r:Log("  tracking on: " .. (#tracking > 0 and table.concat(tracking, ", ") or "none read"))
				ns.dotQuestProbe = nil
				local dots = got and got[2]
				if not (dots and dots.reach) then
					r.cineAllowed = nil
					return r:Skip("the test's own sweep didn't run: " .. tostring(got and got[1]))
				end
				local half = (Minimap:GetWidth() or 0) / 2
				local by = {}
				for _, point in ipairs(dots) do
					local each = by[point.name] or { n = 0, rim = 0, lo = math.huge, hi = 0, at = {} }
					by[point.name] = each
					local d = point.x and math.sqrt(point.x ^ 2 + point.y ^ 2)
					each.n = each.n + 1
					if d then
						if d >= half - RIM then each.rim = each.rim + 1 end
						each.lo, each.hi = math.min(each.lo, d), math.max(each.hi, d)
						if #each.at < 12 then each.at[#each.at + 1] = ("%.0f,%.0f"):format(point.x, point.y) end
					end
				end
				local parts = {}
				for name, each in pairs(by) do
					parts[#parts + 1] = ("%s x%d (%d at the rim, %.0f to %.0f from the middle of %.0f; at %s)"):format(name,
						each.n, each.rim, each.lo, each.hi, half, table.concat(each.at, " "))
				end
				table.sort(parts)
				r:Log(("names %s: %s"):format(names and "on" or "off", #parts > 0 and table.concat(parts, "; ") or "nothing heard"))
				local dot = by[DOT]
				r:Verdict(not (dot and dot.rim > 0), ("names %s: nothing at the rim heard as %q (%d points there)"):format(
					names and "on" or "off", DOT, dot and dot.rim or 0))
			end
			if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
			r.cineAllowed = nil
		end },
		{ key = "pingkinds", title = "Ping the dot it finds: which kinds of dot get the ping", run = function(r)
			-- (2026-12-01: the box became ticks per kind. Made-up finds, no
			-- hover: DotKinds reads each, PingWanted against the ticks, then
			-- Mark itself, the game's ping counted by MINIMAP_PING.)
			local DOT = ns.CURSOR_DOT_NAMES.dot
			local function Kinds(set)
				local list = {}
				for kind in pairs(set) do list[#list + 1] = kind end
				table.sort(list)
				return table.concat(list, ",")
			end
			local function Fit(...)
				local fit = {}
				for _, kind in ipairs({ ... }) do fit[#fit + 1] = { name = "made-up " .. kind, kind = kind } end
				return { fits = { fit }, w = 1, h = 1 }
			end
			local tracked = {}
			for i = 1, C_Minimap.GetNumTrackingTypes() do
				local info = C_Minimap.GetTrackingInfo(i)
				if type(info) == "table" and info.active then
					local kind = ({ [2580] = "ore", [2383] = "herb", [2481] = "treasure" })[info.spellID]
					if kind then tracked[#tracked + 1] = kind end
				end
			end
			table.sort(tracked)
			r:Log("tracking on now (Find Minerals/Herbs/Treasure): " .. (#tracked > 0 and table.concat(tracked, ",") or "none"))
			local unnamed = #tracked == 1 and tracked[1] or "unknown"
			local cases = {
				{ "a named ore dot", DOT, Fit("ore"), "ore" },
				{ "a named herb dot", DOT, Fit("herb"), "herb" },
				{ "a chest", DOT, Fit("treasure"), "treasure" },
				{ "two nodes: ore + herb", DOT, Fit("ore", "herb"), "herb,ore" },
				{ "no name (names off)", DOT, nil, unnamed },
				-- (Read but no name fits: "unknown" whatever you track, 2026-12-07:
				-- a quest giver's "!" was pinged as the herb tracked.)
				{ "no name fits", DOT, { fits = {}, w = 1, h = 1 }, "unknown" },
				{ "three lines (not known to be nodes)", DOT, { fits = {}, many = 3 }, "unknown" },
			}
			for _, case in ipairs(cases) do
				local got = Kinds(ns.DotKinds(case[2], case[3]))
				r:Verdict(got == case[4], ("%s: kinds %s (want %s)"):format(case[1], got, case[4]))
			end
			for _, ticks in ipairs({ "herb", "ore,treasure", "unknown", "" }) do
				r:Set("minimapDotPing", ticks)
				local want = { ore = ticks:find("ore") ~= nil, herb = ticks:find("herb") ~= nil }
				r:Verdict(ns.DotPingWanted({ ore = true }) == want.ore and ns.DotPingWanted({ herb = true }) == want.herb
					and ns.DotPingWanted({ ore = true, herb = true }) == (want.ore or want.herb),
					("ticked %q: ore %s, herb %s, ore+herb %s"):format(ticks, tostring(ns.DotPingWanted({ ore = true })),
						tostring(ns.DotPingWanted({ herb = true })), tostring(ns.DotPingWanted({ ore = true, herb = true }))))
			end
			-- Mark itself: herbs only ticked, an ore find doesn't ping, a herb one
			-- does. (Counted by a hook on Minimap:PingLocation: Forever has no
			-- MINIMAP_PING for addons, rule forever.minimap.ping-event-closed;
			-- q51cc 2026-12-01 errored on it.)
			if not ns.dotPingHooked then
				ns.dotPingHooked, ns.dotPingCalls = true, 0
				hooksecurefunc(Minimap, "PingLocation", function() ns.dotPingCalls = ns.dotPingCalls + 1 end)
			end
			local calls = ns.dotPingCalls
			local function Pings() return ns.dotPingCalls - calls end
			r:Set("minimapDotPing", "herb")
			local before = ns.nodePingAt
			local last = ns.DotMarkTry(DOT, Fit("ore"))
			r:Sleep(1)
			r:Verdict(last and last.pinged == false and Pings() == 0 and ns.nodePingAt == before,
				("an ore find with herbs ticked: no ping (decided %s, PingLocation calls %d)"):format(
					tostring(last and last.pinged), Pings()))
			last = ns.DotMarkTry(DOT, Fit("herb"))
			r:Sleep(1)
			r:Verdict(last and last.pinged == true and Pings() == 1 and ns.nodePingAt ~= before,
				("a herb find: pinged (decided %s, kinds %s, PingLocation calls %d)"):format(tostring(last and last.pinged),
					tostring(last and last.kinds), Pings()))
			r:Shot("the herb find's ping on the minimap", { behind = Minimap })
		end, seconds = 4 }, -- (proven q04f2 2026-12-01; three lines changed to unknown 2026-12-02: again)
		{ key = "revealmenu", title = "the Reveal tab: Nearby Dots row tick, ping dropdown, Reveal for", run = function(r)
			-- (2026-12-01: the Nearby Dots box joined its Show in row; the ping
			-- box and the reveal boxes became dropdowns of ticks. Each state of
			-- the tab, every control's place, each tick found and saved.)
			local function Open(key)
				if _G.SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(0.5) end
				ns.FindSetting(key)
				r:Sleep(3.2) -- (the search looks till the row stays put)
				local entry = ns.FindEntryOf(key)
				return entry and entry.edges and entry.edges.top
			end
			local function Clear(label, frame)
				if not (frame and ns.Flag(frame:IsVisible())) then
					r:Verdict(false, label .. " is on the page")
					return
				end
				local hits = r:Overlaps(frame, SettingsPanel)
				r:Verdict(#hits == 0, label .. " covers nothing: " .. (#hits > 0 and table.concat(hits, "; ") or "none"))
			end
			DotsRow(r, true)
			r:Set("minimapDotPing", "ore,herb,treasure,unknown")
			-- (Nearby Dots' box went 2026-12-01: a section, its own Works in row
			-- its only switch.)
			local dotsRow = Open("row:" .. ns.MINIMAP_DOTS_ROW)
			r:Verdict(dotsRow ~= nil and ns.Flag(dotsRow:IsVisible()), "/cine find row:minimap:dots shows Nearby Dots' row")
			local dotsTick = ns.FindEntryOf("minimapNodesByCursor")
			r:Verdict(dotsTick and dotsTick.edges and dotsTick.edges.bottom == ns.revealAlsoMenu,
				"/cine find minimapNodesByCursor lands on Reveal for (Nearby Dots' tick)")
			local ping, also, warn = ns.dotPingMenu, ns.revealAlsoMenu, ns.dotsRowWarn
			Clear("the red !", warn)
			Clear("Ping the dot it finds", ping)
			-- (2026-12-01 layout: each dropdown's name at its left, the dropdowns
			-- in one column with the Show in rows'; the Reveal row on top, in
			-- place of Not on flight paths and the ping time slider.)
			local controls = {}
			for _, key in ipairs({ "minimapRevealParts", "minimapDotSwitch", "minimapDotNames", "minimapDotUnknown",
				"row:" .. ns.MINIMAP_REVEAL_ROW, "row:" .. ns.MINIMAP_DOTS_ROW }) do
				local entry = ns.FindEntryOf(key)
				controls[key] = entry and entry.edges and (entry.edges.bottom or entry.edges.top)
				Clear(key, entry and entry.edges and entry.edges.top)
			end
			if also then Clear("Reveal for", also) else r:Log("no Reveal for (one tick or none here: boxes)") end
			r:Verdict(ns.FindEntryOf("minimapHideOnTaxi") == nil and ns.FindEntryOf("minimapPingTime") == nil,
				"Not on flight paths and the ping time slider are gone")
			r:Verdict(ns.db.frameRules[ns.MINIMAP_REVEAL_ROW] ~= nil,
				"the Reveal row's rule: " .. tostring(ns.db.frameRules[ns.MINIMAP_REVEAL_ROW]))
			r:Log("Tracking row's rule: " .. tostring(ns.db.frameRules[ns.MINIMAP_TRACKING_ROW]))
			local revealRow = controls["row:" .. ns.MINIMAP_REVEAL_ROW]
			-- The user's order (2026-12-01): Works in, Reveal for, Minimap parts
			-- to reveal, then Nearby Dots' section (its row, its settings).
			local order = { { "Works in", revealRow }, { "Reveal for", also },
				{ "Minimap parts to reveal", controls.minimapRevealParts },
				{ "Nearby Dots' Works in", controls["row:" .. ns.MINIMAP_DOTS_ROW] }, { "Ping the dot it finds", ping } }
			local tops = {}
			for i, each in ipairs(order) do
				local top = each[2] and each[2].GetTop and each[2]:GetTop()
				tops[i] = ("%s %s"):format(each[1], top and ("%.0f"):format(top) or "?")
				local before = order[i - 1] and order[i - 1][2]
				if before and before.GetTop and top and before:GetTop() then
					r:Verdict(top < before:GetTop(), ("%s is under %s"):format(each[1], order[i - 1][1]))
				end
			end
			r:Log("tops: " .. table.concat(tops, ", "))
			-- The dropdowns' left edges, one column (2 px either way).
			local column = revealRow and revealRow:GetLeft()
			local lefts = {}
			for _, each in ipairs({ { "Minimap parts to reveal", controls.minimapRevealParts }, { "Ping the dot it finds", ping },
				{ "Dots it can't name", controls.minimapDotUnknown }, { "Reveal for", also },
				{ "Nearby Dots row", controls["row:" .. ns.MINIMAP_DOTS_ROW] } }) do
				local left = each[2] and each[2].GetLeft and each[2]:GetLeft()
				lefts[#lefts + 1] = ("%s %s"):format(each[1], left and ("%.0f"):format(left) or "?")
				if column and left then
					r:Verdict(math.abs(left - column) <= 2, ("%s lines up with the Reveal row's dropdowns (%.0f vs %.0f)")
						:format(each[1], left, column))
				end
			end
			-- (Every name whole, none cut short by the column.)
			for _, each in ipairs({ controls.minimapRevealParts, ping, controls.minimapDotUnknown, also }) do
				local name = each and each.rowName
				if name and name.IsTruncated then
					r:Verdict(not name:IsTruncated(), ("\"%s\" shows whole"):format(tostring(name:GetText())))
				end
			end
			r:Log("left edges: Reveal row " .. tostring(column and ("%.0f"):format(column)) .. "; " .. table.concat(lefts, ", "))
			r:Verdict(also and also.TickLabels()[1] == ns.L["Pings"],
				"Pings is Reveal for's first tick: " .. tostring(also and also.TickLabels()[1]))
			-- The Reveal row's rule, here and on a flight path (the facts copied, taxi set).
			local facts = {}
			for k, v in pairs(ns.RuleFacts(InCombatLockdown())) do facts[k] = v end
			facts.taxi = false
			local here = ns.RuleShows(ns.MINIMAP_REVEAL_ROW, facts)
			facts.taxi = true
			local flying = ns.RuleShows(ns.MINIMAP_REVEAL_ROW, facts)
			r:Verdict(here == true and flying == false,
				("Reveal row: shows off a flight path (%s), not on one (%s)"):format(tostring(here), tostring(flying)))
			r:Verdict(ns.IsMinimapRevealHere() == true, "ns.IsMinimapRevealHere() now, off a flight path: true")
			r:Log("ping shows: " .. tostring(ping and ping.TickShown and ping.TickShown()))
			r:Shot("Reveal tab, Nearby Dots on", { behind = SettingsPanel })
			-- The ping's ticks: herbs off, saved, shown.
			if ping and ping.TickSet then
				local labels = ping.TickLabels()
				r:Log("ping ticks: " .. table.concat(labels, " / "))
				ping.TickSet(2, false)
				r:Verdict(ns.db.minimapDotPing == "ore,treasure,unknown",
					"Herbs unticked: saved as " .. tostring(ns.db.minimapDotPing))
				r:Verdict(not ping.TickShown():find(labels[2], 1, true), "the dropdown shows: " .. ping.TickShown())
				for i = 1, #labels do ping.TickSet(i, false) end
				r:Verdict(ns.db.minimapDotPing == "", "all unticked: saved empty, no ping")
				r:Log("all unticked shows: " .. ping.TickShown())
			end
			-- Reveal for: each tick found by /cine find, and saved as its own setting.
			if also and also.searchKeys then
				for _, each in ipairs(also.searchKeys) do
					local entry = ns.FindEntryOf(each.key)
					r:Verdict(entry and entry.edges and entry.edges.bottom == also,
						("/cine find %s (%s) lands on Reveal for"):format(each.key, each.label))
				end
				local first = also.searchKeys[1].key
				local was = ns.db[first] and true or false
				also.TickSet(1, not was)
				r:Verdict((ns.db[first] and true or false) == not was, ("ticking %s saves it: %s"):format(first, tostring(ns.db[first])))
				also.TickSet(1, was)
				r:Log("Reveal for shows: " .. also.TickShown())
				r:Log("Questie loaded: " .. tostring(ns.QuestieLoaded and ns.QuestieLoaded()) .. "; Shortest Path loaded: "
					.. tostring(ns.SPFLoaded and ns.SPFLoaded()))
			end
			local found = Open("minimapRevealTurnIns")
			r:Verdict(found ~= nil and ns.Flag(found:IsVisible()), "/cine find minimapRevealTurnIns opens the tab at it")
			-- Nearby Dots unticked in Reveal for: its whole section greys (its
			-- heading, its row, what's under it); Reveal for doesn't.
			DotsRow(r, false)
			local offRow = Open("row:" .. ns.MINIMAP_DOTS_ROW)
			r:Verdict(offRow and offRow:GetAlpha() < 1, ("Nearby Dots off: its Works in row fades (alpha %s)")
				:format(tostring(offRow and offRow:GetAlpha())))
			local headFont = ns.dotsHeading and ns.dotsHeading:GetFontObject()
			r:Verdict(headFont == _G.GameFontDisableLarge, "Nearby Dots off: its heading greys")
			r:Verdict(ping and ping.IsEnabled and not ping:IsEnabled(), "Nearby Dots off: Ping the dot it finds greys")
			local names = ns.FindEntryOf("minimapDotNames")
			names = names and names.edges and names.edges.top
			r:Verdict(names and names.IsEnabled and not names:IsEnabled(), "Nearby Dots off: Show ore and herb names by the minimap greys")
			if also then r:Verdict(also:IsEnabled() ~= false, "Reveal for stays usable") end
			r:Shot("Reveal tab, Nearby Dots off", { behind = SettingsPanel })
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end, seconds = 30 },
		{ key = "layout", title = "the Minimap page's three tabs: their tops, one edge for the names, the section", run = function(r)
			-- (The user 2026-12-01, "fix all six" and "a lot of empty space at
			-- the top of each of the 3 tabs": measured, then a shot of each.)
			DotsRow(r, true)
			if _G.SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(0.5) end
			ns.FindSetting("minimapRevealParts")
			r:Sleep(3.2)
			local rows = ns.minimapTabRows
			if not (rows and rows.subButtons and rows.pick) then return r:Fail("the Minimap page's tabs weren't made") end
			local line = rows.subButtons[1]:GetBottom()
			r:Log(("tab row's line at %.1f"):format(line or -1))
			local function Gap(label, frame, most)
				local top = frame and frame:IsVisible() and frame:GetTop()
				if not (top and line) then return r:Verdict(false, label .. ": not on the page") end
				r:Verdict(line - top <= most, ("%s starts %.1f under the tab row (at most %d)"):format(label, line - top, most))
			end
			-- Reveal: Works in's headings 12 under, its row 22 under them.
			local parts = ns.FindEntryOf("minimapRevealParts")
			parts = parts and parts.edges and parts.edges.bottom
			Gap("Reveal: its heading", rows.revealHeading, 12 + 4)
			r:Verdict(rows.revealHeading and rows.revealHeading:GetText() == ns.L["Reveal"],
				"the Reveal section's heading: " .. tostring(rows.revealHeading and rows.revealHeading:GetText()))
			-- One edge for the names (1 px either way).
			local edge = parts and parts.rowName and parts.rowName:GetLeft()
			local names = { { "Works in", rows.worksIn }, { "Reveal for", ns.revealAlsoMenu and ns.revealAlsoMenu.rowName },
				{ "Minimap parts to reveal", parts and parts.rowName } }
			for _, each in ipairs(names) do
				local left = each[2] and each[2]:GetLeft()
				if edge and left then
					r:Verdict(math.abs(left - edge) <= 1, ("%s's name on the names' edge (%.1f vs %.1f)"):format(each[1], left, edge))
				end
			end
			-- Under Nearby Dots: its names in line with its boxes' squares.
			local ping = ns.dotPingMenu and ns.dotPingMenu.rowName
			local switch = ns.FindEntryOf("minimapDotSwitch")
			switch = switch and switch.edges and switch.edges.top
			local square = switch and (switch.GetNormalTexture and switch:GetNormalTexture() or switch)
			r:Log(("Ping the dot it finds' name at %s; Switch's box at %s, its square at %s"):format(
				tostring(ping and ping:GetLeft()), tostring(switch and switch:GetLeft()),
				tostring(square and square.GetLeft and square:GetLeft())))
			-- The section: its heading, the "!" right after it.
			local heading, warn = ns.dotsHeading, ns.dotsRowWarn
			if heading and warn and heading:GetRight() and warn:GetLeft() then
				r:Verdict(warn:GetLeft() - heading:GetRight() <= 10,
					("the \"!\" right after Nearby Dots (%.1f apart)"):format(warn:GetLeft() - heading:GetRight()))
			end
			-- (Its tip says the hidden minimap is scanned for dots and names, the user 2026-12-01.)
			local warnTip = warn and warn.searchTip or ""
			r:Verdict(warnTip:find("scans the hidden minimap", 1, true) ~= nil and warnTip:find("names", 1, true) ~= nil,
				"the \"!\" tip: " .. warnTip)
			local hits = heading and r:Overlaps(heading, SettingsPanel) or {}
			r:Verdict(#hits == 0, "the Nearby Dots heading covers nothing: " .. (#hits > 0 and table.concat(hits, "; ") or "none"))
			r:Shot("Reveal tab", { behind = SettingsPanel })
			-- The other two tabs' tops.
			rows.pick(2)
			r:Sleep(0.5)
			Gap("Keep Open: In these zones", rows.keepFirst, 12 + 4)
			r:Shot("Keep Open tab", { behind = SettingsPanel })
			if rows.dotNamesFirst then
				rows.pick(3)
				r:Sleep(0.5)
				local first = rows.dotNamesFirst
				local top = first:GetTop()
				r:Verdict(line and top and line - top <= 12 + 4,
					("Dot names' first row starts %.1f under the tab row"):format(line and top and line - top or -1))
				r:Shot("Dot names tab", { behind = SettingsPanel })
			end
			rows.pick(1)
			if SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end, seconds = 20 },
		-- The Minimap page's first open with the gamepad UI OFF (this test's
		-- gamepad = false). With it on, that open took 19399 and 13959 ms in
		-- the call (stylelinks cost, runs q2778 and q529a), later ones 0.3-0.8 s;
		-- the Dot names list's name measures 10 ms of it. Same order here
		-- (Tooltips, then Minimap twice), and the page's own split (look,
		-- refresh, fit: /cine debug pagetimes' CinematicDB.pageTimes) logged.
		-- Tools/tests/script-limit-minimap.md, known.lua script-limit-minimap-page.
		{ key = "firstopen", title = "the Minimap page's first open, timed, gamepad UI off", handsOff = true,
			seconds = 15, run = function(r)
			local timesWere = CinematicDB.pageTimesOn
			CinematicDB.pageTimesOn = true
			local before = CinematicDB.pageTimes and CinematicDB.pageTimes[1]
			r:Log(("gamepad UI %s, Minimap visits counted before %s"):format(tostring(ns.GamepadUIOn and ns.GamepadUIOn()),
				tostring(ns.pageVisits and ns.pageVisits["Minimap (from the list)"])))
			local slowest, calls = 0, {}
			for _, page in ipairs({ "Tooltips", "Minimap", "Minimap" }) do
				local s = debugprofilestop()
				ns.OpenOptions(page)
				local call = debugprofilestop() - s
				r:Sleep(0)
				local frame = debugprofilestop() - s
				calls[#calls + 1] = ("%s %.0f/%.0f"):format(page, call, frame)
				r:Log(("%s: open call %.0f ms, to the next frame %.0f ms"):format(page, call, frame))
				if page == "Minimap" and frame > slowest then slowest = frame end
				r:Sleep(0.5)
			end
			-- (The page's own splits, newest first, made since this step began.)
			for _, line in ipairs(CinematicDB.pageTimes or {}) do
				if line == before then break end
				r:Log("  page split: " .. line)
			end
			CinematicDB.pageTimesOn = timesWere
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Verdict(slowest < 1000, ("the Minimap page's slowest open to its next frame %.0f ms, gamepad UI off (%s)"):format(
				slowest, table.concat(calls, ", ")))
		end },
	},
})
