-- /cine debug cyrillic: Russian text drawn as boxes (support case
-- 2026-12-06: "latest update messed up russian fonts, half the text are
-- squares"). On an English client, Cinematic set to Russian, it opens every
-- settings page and measures every line of Cyrillic text on it:
--   stale  the line drawn now differs in width from the same text set again:
--          its font was swapped after its text (the game keeps the old
--          alphabet: boxes; SetLabelFont in Options.lua is the cure)
--   boxed  "шшшш" and "гггг" come out the same width: the font has no
--          Cyrillic letters at all, every letter one box (a Latin file set
--          by path, a Style font)
-- Steps:
--   1 russian  Cinematic's language to Russian, then Reload (put back after)
--   2 tabs     folder tabs with Russian names, the old way and the fix
--              (a button given its own fonts), and the picked tab white after a hover
--   3 fonts    ways to give Russian text our font and size (file, families,
--              a font copy, SetTextHeight, the helper), which draw its letters
--   4 pages    every settings page with Style's font left as it is
--   5 styled   Style on, its font Marcellus (a Latin-only font of ours): every
--              page again, and the screen outside the settings
-- A shot of each page with a finding (at most 10 a pass), behind the
-- settings window. Into CinematicDB.cyrillicTestLog. Dev copy only.
local _, ns = ...

local MAX_SHOTS = 10
local LATIN = "Fonts\\FRIZQT__.TTF" -- (the game's Friz, Latin letters only)

local function HasCyrillic(text)
	return type(text) == "string" and text:find("[\208\209][\128-\191]") ~= nil
end

local function Plain(text)
	return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " "))
end

local function NameOf(frame)
	local parts, at = {}, frame
	for _ = 1, 4 do
		if not at then break end
		local ok, name = pcall(at.GetName, at)
		parts[#parts + 1] = ok and name or (at.GetObjectType and at:GetObjectType()) or "?"
		if ok and name then break end
		at = at.GetParent and at:GetParent()
	end
	return table.concat(parts, "<")
end

-- One line: stale (drawn with the wrong alphabet till set again) and boxed
-- (no Cyrillic in its font). Its text is set again, as it was, after.
local function Measure(fs)
	local okText, text = pcall(fs.GetText, fs)
	if not okText or (issecretvalue and issecretvalue(text)) or not HasCyrillic(text) then return end
	local before = fs:GetUnboundedStringWidth()
	fs:SetText("")
	fs:SetText(text)
	local after = fs:GetUnboundedStringWidth()
	fs:SetText("шшшш")
	local wide = fs:GetUnboundedStringWidth()
	fs:SetText("гггг")
	local narrow = fs:GetUnboundedStringWidth()
	fs:SetText(text)
	local file = fs:GetFont()
	local object = fs.GetFontObject and fs:GetFontObject()
	local objectName = object and object.GetName and object:GetName()
	return {
		stale = math.abs(before - after) > 0.5, boxed = math.abs(wide - narrow) < 0.5,
		before = before, after = after, file = file, object = objectName, text = Plain(text):sub(1, 50),
		name = NameOf(fs),
	}
end

-- Every shown line of Cyrillic under a frame.
local function Walk(frame, found, seen, depth)
	if depth > 30 or seen[frame] then return end
	seen[frame] = true
	local okShown, shown = pcall(frame.IsVisible, frame)
	if not okShown or not shown then return end
	if frame.IsForbidden and frame:IsForbidden() then return end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "FontString" and region:IsVisible() then
			local ok, info = pcall(Measure, region)
			if ok and info then found[#found + 1] = info end
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do Walk(child, found, seen, depth + 1) end
end

local function Report(r, where, found)
	local stale, boxed = 0, 0
	for _, info in ipairs(found) do
		if info.stale then stale = stale + 1 end
		if info.boxed then boxed = boxed + 1 end
		if info.stale or info.boxed then
			r:Log(("  %s%s %s | %q | font %s, object %s | width %.1f -> %.1f set again"):format(
				info.stale and "STALE " or "", info.boxed and "BOXED " or "", where, info.text,
				tostring(info.file), tostring(info.object), info.before, info.after))
			r:Log("     at " .. info.name)
		end
	end
	return stale, boxed
end

-- Every settings page: opened, its Cyrillic lines measured, a shot when any is off.
local function Pages(r, pass)
	ns.MakeLazyPages("the cyrillic test")
	local pages = ns.SettingsPages()
	local lines, staleAll, boxedAll, badPages, shots = 0, 0, 0, 0, 0
	for _, page in ipairs(pages) do
		local name = Plain(page.name or "Cinematic")
		local ok, err = pcall(ns.OpenOptions, page.key)
		if not ok then
			r:Log(("  %s: couldn't open (%s)"):format(name, tostring(err)))
		else
			r:Sleep(0.35)
			if page.canvas and page.canvas:IsVisible() then
				local found = {}
				Walk(page.canvas, found, {}, 0)
				lines = lines + #found
				local wrong = 0
				for _, info in ipairs(found) do
					if info.stale or info.boxed then wrong = wrong + 1 end
				end
				if wrong > 0 then
					badPages = badPages + 1
					r:Log(("%s | %s: %d of %d Cyrillic lines wrong"):format(pass, name, wrong, #found))
					local s, b = Report(r, name, found)
					staleAll, boxedAll = staleAll + s, boxedAll + b
					if shots < MAX_SHOTS then
						shots = shots + 1
						-- (Stale ones were set again by the measure: shown fixed now;
						-- the shot shows boxed ones, the log the stale ones.)
						r:Shot(pass .. ": " .. name, { behind = _G.SettingsPanel })
					end
				end
			end
		end
	end
	r:Log(("%s: %d pages, %d Cyrillic lines, %d stale, %d boxed, on %d pages"):format(
		pass, #pages, lines, staleAll, boxedAll, badPages))
	if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
	return lines, staleAll, boxedAll
end

ns.TestKit.Define({
	name = "cyrillic",
	key = "cyrillicTest",
	title = "Russian text as boxes",
	about = "Cinematic in Russian: every settings page's Russian lines measured for boxes, Style's font off and on",
	settings = { "language", "styleGeneral", "styleFont" },
	files = { "Options.lua", "Style/StyleFonts.lua", "Style/GeneralStyle.lua" },
	context = function()
		return ("game locale %s, Cinematic locale %s, Style %s, font %s"):format(tostring(GetLocale()),
			tostring(ns.locale), tostring(ns.db and ns.db.styleGeneral), tostring(ns.db and ns.db.styleFont))
	end,
	steps = {
		{ key = "russian", title = "Cinematic in Russian", run = function(r)
			if ns.locale == "ruRU" then return r:Pass("Cinematic is in Russian") end
			r:Set("language", "ruRU")
			r:WaitFor("Reload, to put Cinematic in Russian (put back at the end)",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		-- Folder tabs (ns.FolderTabs) with Russian names: the old way (a button
		-- with no fonts of its own) and the fix (its normal, highlight and
		-- disabled fonts given), measured; and the picked tab's white kept
		-- through a highlight (the button puts its font object's gold back).
		{ key = "tabs", title = "folder tabs, old way and fixed",
			proven = "cyrillic run q16c5: old way boxed, fixed way and 3 real tabs FRIZQT___CYR, picked tab white through a hover",
			run = function(r)
			if ns.locale ~= "ruRU" then return r:Fail("Cinematic isn't in Russian: " .. tostring(ns.locale) .. " (queue step 1 with it: run q23da)") end
			local holder = CreateFrame("Frame", nil, UIParent)
			holder:SetSize(460, 120)
			holder:SetPoint("CENTER", 0, 120)
			local function Raw(fixed, x)
				local b = CreateFrame("Button", nil, holder)
				b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				b.label:SetPoint("CENTER")
				if fixed then
					b:SetNormalFontObject("GameFontNormalSmall")
					b:SetHighlightFontObject("GameFontNormalSmall")
					b:SetDisabledFontObject("GameFontNormalSmall")
				end
				b:SetFontString(b.label)
				b:SetText("Миникарта")
				b:SetSize(120, 20)
				b:SetPoint("BOTTOMLEFT", x, 10)
				return b
			end
			local old, fixed = Raw(false, 10), Raw(true, 200)
			local _, buttons, Show = ns.FolderTabs(holder, { { "Миникарта" }, { "Наведение" }, { "Чат" } }, function() end)
			if Show then Show(1) end
			r:Sleep(0.3)
			r:Shot("tabs: two plain buttons (old, fixed) under three real folder tabs", { behind = holder })
			local function Line(label, b)
				local object = b.label:GetFontObject()
				local info = Measure(b.label)
				r:Log(("%s: object %s, font %s, boxed %s, stale %s"):format(label,
					tostring(object and object:GetName()), tostring(b.label:GetFont()),
					tostring(info and info.boxed), tostring(info and info.stale)))
				return info
			end
			local oldInfo, fixedInfo = Line("old way", old), Line("fixed way", fixed)
			r:Log("(the old way boxed is what the pages showed in run q6f1a)")
			r:Verdict(fixedInfo and not fixedInfo.boxed and not fixedInfo.stale, "a button given its fonts draws Russian")
			r:Log("old way boxed here: " .. tostring(oldInfo and oldInfo.boxed))
			local allOk = buttons and #buttons == 3
			for i, tab in ipairs(buttons or {}) do
				local info = Line("folder tab " .. i, tab)
				if not info or info.boxed or info.stale then allOk = false end
			end
			r:Verdict(allOk, "the three real folder tabs draw Russian")
			local picked = buttons and buttons[1]
			if picked then
				local function White() local cr, cg, cb = picked.label:GetTextColor() return cr > 0.95 and cg > 0.95 and cb > 0.95, ("%.2f %.2f %.2f"):format(cr, cg, cb) end
				local before, beforeText = White()
				picked:LockHighlight()
				local during, duringText = White()
				local enter = picked:GetScript("OnEnter")
				if enter then pcall(enter, picked) end
				picked:UnlockHighlight()
				local leave = picked:GetScript("OnLeave")
				if leave then pcall(leave, picked) end
				GameTooltip:Hide()
				local after, afterText = White()
				r:Log(("picked tab color: before %s, highlight locked %s (no repaint yet), after enter/leave %s"):format(
					beforeText, duringText, afterText))
				r:Log("highlight alone kept white: " .. tostring(during))
				r:Verdict(before and after, "the picked tab is white before and after a hover")
			end
			holder:Hide()
		end },
		-- Which ways of giving Russian text our own font and size draw its
		-- letters: run q6557 found our CreateFontFamily families boxed (16 of 16)
		-- while a file set after the text wasn't. Each way on fresh text (made
		-- with GameFontNormal), two files (Marcellus, the game's Latin Friz), two
		-- sizes, its final file, object and boxed logged. A control (the game's
		-- font object untouched) must draw it.
		{ key = "fonts", title = "ways to set a font on Russian text",
			proven = "cyrillic run qc8d5: 8 of 8 helper cases draw Russian at 14 and 34, SetFont(file) boxes 8 of 8",
			run = function(r)
			if ns.locale ~= "ruRU" then return r:Fail("Cinematic isn't in Russian: " .. tostring(ns.locale) .. " (queue step 1 with it: run q23da)") end
			local holder = CreateFrame("Frame", nil, UIParent)
			holder:SetSize(10, 10)
			holder:SetPoint("CENTER")
			holder:SetAlpha(0)
			local count = 0
			local function Family(file, size, flags)
				count = count + 1
				local members = {}
				for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
					local memberFile = file
					if alphabet ~= "roman" then
						local member = _G.GameFontNormal:GetFontObjectForAlphabet(alphabet)
						memberFile = member and member:GetFont() or "Fonts\\FRIZQT___CYR.TTF"
					end
					members[#members + 1] = { alphabet = alphabet, file = memberFile, height = size, flags = flags }
				end
				local ok, made = pcall(CreateFontFamily, "CinematicCyrProbe" .. count, members)
				if ok and made then
					local russian = made.GetFontObjectForAlphabet and made:GetFontObjectForAlphabet("russian")
					r:Log(("  family %d (%s): russian member %s"):format(count, flags == "" and "no flags" or flags,
						tostring(russian and russian:GetFont())))
				end
				return ok and made or nil
			end
			local WAYS = {
				{ "control: GameFontNormal untouched", function(fs) fs:SetText("Бой") end },
				{ "SetFont(file), then text", function(fs, file, size) fs:SetFont(file, size, "") fs:SetText("Бой") end },
				{ "text, then SetFont(file)", function(fs, file, size) fs:SetText("Бой") fs:SetFont(file, size, "") end },
				{ "our family, no flags", function(fs, file, size) local f = Family(file, size, "") if f then fs:SetFontObject(f) end fs:SetText("Бой") end },
				{ "our family, OUTLINE", function(fs, file, size) local f = Family(file, size, "OUTLINE") if f then fs:SetFontObject(f) end fs:SetText("Бой") end },
				{ "CreateFont copy of GameFontNormal, SetFont(file) on it", function(fs, file, size)
					count = count + 1
					local font = _G.CreateFont("CinematicCyrCopy" .. count)
					font:CopyFontObject(_G.GameFontNormal)
					font:SetFont(file, size, "")
					fs:SetFontObject(font)
					fs:SetText("Бой")
				end },
				{ "GameFontNormal, SetTextHeight(size)", function(fs, _, size) fs:SetTextHeight(size) fs:SetText("Бой") end },
				{ "ns.SetTextFont (the helper now)", function(fs, file, size) fs:SetText("Бой") ns.SetTextFont(fs, file, size, "") end },
				{ "ns.SetTextFont after SetFont(file)", function(fs, file, size)
					fs:SetText("Бой") fs:SetFont(LATIN, 10, "") ns.SetTextFont(fs, file, size, "") end },
				{ "ns.SetPlateNameFont", function(fs, file, size)
					fs:SetText("Бой") ns.SetPlateNameFont(fs, _G.GameFontNormalHuge, file, size, 1, "") end },
				{ "ns.SetPlateNameFont after SetFont(file)", function(fs, file, size)
					fs:SetText("Бой") fs:SetFont(LATIN, 10, "")
					ns.SetPlateNameFont(fs, _G.GameFontNormalHuge, file, size, 1, "") end },
			}
			local controlOk
			local helpers, helpersOk, poisoned, poisonedBoxed = 0, 0, 0, 0
			for _, file in ipairs({ ns.StyleFontFile("marcellus") or "?", LATIN }) do
				for _, size in ipairs({ 14, 34 }) do
					r:Log(("file %s, size %d:"):format(file, size))
					for _, way in ipairs(WAYS) do
						local fs = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
						local ok, err = pcall(way[2], fs, file, size)
						local nowFile, nowSize = fs:GetFont()
						local object = fs:GetFontObject()
						local tall = fs:GetStringHeight()
						local info = ok and Measure(fs)
						local afterFile = fs:GetFont()
						r:Log(("  %s: %s | font %s (after the measure %s), size %s, drawn %.1f high, object %s%s"):format(way[1],
							info and (info.boxed and "BOXED" or "draws") or "?", tostring(nowFile), tostring(afterFile),
							tostring(nowSize), tall or -1, tostring(object and object:GetName()), ok and "" or (", error " .. tostring(err))))
						if way[1]:find("^control") then controlOk = (controlOk ~= false) and info and not info.boxed end
						-- (After SetFont(file) a family can't bring the letters back:
						-- engine rule all.font.setfont-file-latin-only. Counted apart.)
						if way[1]:find("after SetFont", 1, true) then
							poisoned = poisoned + 1
							if info and info.boxed then poisonedBoxed = poisonedBoxed + 1 end
						elseif way[1]:find("^ns%.") then
							helpers = helpers + 1
							if ok and info and not info.boxed and tall and tall > size * 0.8 then helpersOk = helpersOk + 1 end
						end
						fs:Hide()
					end
				end
			end
			holder:Hide()
			r:Verdict(controlOk, "the control (the game's font untouched) draws Russian: the measure can tell")
			r:Verdict(helpers > 0 and helpersOk == helpers,
				("%d of %d helper cases draw Russian at about their size (drawn at least 80%% of it)"):format(helpersOk, helpers))
		r:Log(("after SetFont(file), %d of %d still boxed (rule all.font.setfont-file-latin-only: %s)"):format(
			poisonedBoxed, poisoned, poisonedBoxed == poisoned and "holds" or "CHANGED, update the rule"))
		end },
		{ key = "pages", title = "every page, Style's font as it is", run = function(r)
			if ns.locale ~= "ruRU" then return r:Fail("Cinematic isn't in Russian: " .. tostring(ns.locale) .. " (queue step 1 with it: run q23da)") end
			r:Log(("Style %s, font %s"):format(tostring(ns.db.styleGeneral), tostring(ns.db.styleFont)))
			local lines, stale, boxed = Pages(r, "as is")
			r:Verdict(lines > 100, ("%d Cyrillic lines measured (the walk reached the pages)"):format(lines))
			r:Verdict(stale == 0, ("%d lines drawn with the wrong alphabet till set again"):format(stale))
			r:Verdict(boxed == 0, ("%d lines in a font with no Cyrillic"):format(boxed))
		end },
		{ key = "styled", title = "Style on, font Marcellus: every page and the screen", run = function(r)
			if ns.locale ~= "ruRU" then return r:Fail("Cinematic isn't in Russian: " .. tostring(ns.locale) .. " (queue step 1 with it: run q23da)") end
			r:Set("styleGeneral", true)
			r:Set("styleFont", "marcellus")
			r:Probe("RefreshAllStyles", ns.RefreshAllStyles)
			r:Sleep(1)
			local lines, stale, boxed = Pages(r, "styled")
			r:Verdict(lines > 100, ("%d Cyrillic lines measured"):format(lines))
			r:Verdict(stale == 0, ("%d lines drawn with the wrong alphabet till set again"):format(stale))
			r:Verdict(boxed == 0, ("%d lines in a font with no Cyrillic"):format(boxed))
			r:Sleep(0.5)
			local found = {}
			Walk(UIParent, found, {}, 0)
			local s, b = Report(r, "screen", found)
			r:Log(("screen (settings shut): %d Cyrillic lines, %d stale, %d boxed"):format(#found, s, b))
			r:Shot("the screen, Style on, Marcellus")
			r:Verdict(s + b == 0, ("on screen: %d stale, %d boxed"):format(s, b))
		end },
	},
})
