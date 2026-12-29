-- /cine debug cyrillic: Russian text drawn as boxes (support case
-- 2026-12-06: "latest update messed up russian fonts, half the text are
-- squares"). On an English client, Cinematic set to Russian, it opens every
-- settings page and measures every line of Cyrillic text on it:
--   stale  the line drawn now differs in width from the same text set again:
--          its font was swapped after its text (the game keeps the old
--          alphabet: boxes; SetLabelFont in Options.lua is the cure)
--   boxed  "шшшш" and "гггг" come out the same width: the font has no
--          Cyrillic letters at all, every letter one box (a Latin file set
--          by path, a Style font). Or one of the line's own signs isn't in
--          its font (SignsLacking; the "·" was missed for 8 weeks: B310)
-- Steps:
--   1 russian  Cinematic's language to Russian, then Reload (put back after)
--   2 tabs     folder tabs with Russian names, the old way and the fix
--              (a button given its own fonts), and the picked tab white after a hover
--   3 fonts    ways to give Russian text our font and size (file, families,
--              a font copy, SetTextHeight, the helper), which draw its letters
--   4 pages    every settings page with Style's font left as it is
--   5 styled   Style on, its font Marcellus (a Latin-only font of ours): every
--              page again, and the screen outside the settings
--   6 keep       the nine languages' tables kept past the load (a Reload
--                when the test isn't queued; queued, they're kept already)
--   7 languages  every settings page in all nine languages, Cinematic's own
--                language left as it is: each line's text swapped for each
--                language's, measured (cut off where the original fits,
--                boxed for Russian, Korean and both Chinese), set back.
--                Lines in some languages but not this one are still English
--   8-27 toXX / builtXX  Cinematic set to each language (English first) and
--                reloaded, every page built in it: lines cut where the
--                English isn't (step 7's swap can't see controls that size
--                themselves to their text when built). A Reload each, so
--                queue only what changed: python -I Tools/cyrillicsteps.py
--                add picks the languages whose Locales file changed since
--                last measured, and English (then every language) only when
--                code did; the English baseline is kept between runs
--   28 signs     every sign Cinematic draws, measured in each alphabet's font
--                (Tools/offline/signlint.py), the check of a line's own signs
--                proved on a "·", every card's words, and the departure card
-- A shot of each page with a finding (at most 10 a pass), behind the
-- settings window. Into CinematicDB.cyrillicTestLog. Dev copy only.
local ADDON_NAME, ns = ...

-- Every language's table, as Locales/<lang>.lua filled them. Locales.lua lets
-- go of them at ADDON_LOADED; this file keeps them past it only for a run of
-- step 7 (the test queued, or step 6's flag): else let go then too.
local LANGUAGES = ns.LANGUAGES
local keeper = CreateFrame("Frame")
keeper:RegisterEvent("ADDON_LOADED")
keeper:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON_NAME then return end
	self:UnregisterEvent("ADDON_LOADED")
	local keep = CinematicDB and CinematicDB.cyrillicTestKeepLanguages
	local done = CinematicDB and CinematicDB.testQueueDone or {}
	for _, entry in ipairs(type(ns.TestQueueList) == "table" and ns.TestQueueList or {}) do
		if entry.test == "cyrillic" and not done[entry.id] then keep = true end
	end
	if not keep then LANGUAGES = nil end
end)

local MAX_SHOTS = 10
local LATIN = "Fonts\\FRIZQT__.TTF" -- (the game's Friz, Latin letters only)

-- Every sign Cinematic draws, by the font a line can be drawn in, and what the game answered (B310: "·" is a box in
-- Russian). "new": not measured yet. Step 28 measures them all, Tools/offline/signlint.py takes the answers.
-- SIGNS: written by Tools/offline/signlint.py --write
local SIGNS = {
	latin = {
		ok = "\194\161\194\171\194\176\194\183\194\186\194\187\194\189\194\191\195\128\195\129\195\130\195\131\195\132\195\135\195\136\195\137\195\138\195\141\195\147\195\148\195\149\195\150\195\151\195\154\195\156\195\159\195\160\195\161\195\162\195\163\195\164\195\167\195\168\195\169\195\170\195\172\195\173\195\174\195\175\195\177\195\178\195\179\195\180\195\181\195\182\195\185\195\186\195\187\195\188\197\146\197\147\226\128\147\226\128\156\226\128\157\226\128\158\226\128\166\226\128\186",
	},
	russian = {
		ok = "\194\171\194\176\194\177\194\187\195\151\226\128\147\226\128\148\226\128\156\226\128\158\226\128\162\226\128\166\226\128\186\226\132\150",
		missing = "\194\183\226\134\146",
		wrong = "\194\189",
	},
	korean = {
		ok = "\194\176\194\183\194\187\195\151\226\128\147\226\128\166\226\128\186",
	},
	korean2002 = {
		ok = "\194\176\194\183\194\187\195\151\226\128\147\226\128\166\226\128\186",
	},
	chinese = {
		ok = "\194\176\194\183\195\151\226\128\147\226\128\148\226\128\156\226\128\157\226\128\166\227\128\129\227\128\130\239\188\129\239\188\136\239\188\137\239\188\140\239\188\154\239\188\155\239\188\159",
		missing = "\194\187\226\128\186",
	},
	taiwan = {
		new = "\194\176\194\183\195\151\226\128\147\226\128\166\227\128\129\227\128\130\227\128\140\227\128\141\239\188\129\239\188\136\239\188\137\239\188\140\239\188\143\239\188\154\239\188\155\239\188\159",
	},
	arial = {
		ok = "\194\171\194\176\194\177\194\187\195\151\226\128\147\226\128\148\226\128\156\226\128\158\226\128\162\226\128\166\226\128\186\226\132\150",
	},
}
-- SIGNS END
local SIGN = "[\194-\244][\128-\191]+"
local NO_SIGN = "\238\128\128" -- (U+E000: in no font)
local signAnswer = {} -- way -> sign -> its answer
for way, answers in pairs(SIGNS) do
	signAnswer[way] = {}
	for answer, signs in pairs(answers) do
		for sign in signs:gmatch(SIGN) do signAnswer[way][sign] = answer end
	end
end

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

-- The font a line is drawn in, whole: its alphabet's. And a letter of it.
local function WayOf(text)
	if HasCyrillic(text) then return "russian", "ш" end
	if text:find("[\234-\237][\128-\191]") then return "korean", "황" end
	if text:find("[\227-\233\239][\128-\191]") then return GetLocale() == "zhTW" and "taiwan" or "chinese", "地" end
	return "latin", "a"
end
local function OwnLetter(way, sign)
	local lead = sign:byte()
	if way == "russian" then return lead >= 208 and lead <= 211 end
	if way == "korean" then return lead >= 234 and lead <= 237 end
	return (way == "chinese" or way == "taiwan") and lead >= 228 and lead <= 233
end
-- The signs of a line its font lacks (nil: none): by the list, and one not on it by its width in this very line's font,
-- beside a sign no font has. The line's text is the caller's to put back (second answer: it was changed).
local function SignsLacking(fs, text)
	local way, letter = WayOf(text)
	local out, changed, none
	for sign in Plain(text):gmatch(SIGN) do
		local answer = signAnswer[way] and signAnswer[way][sign]
		if not OwnLetter(way, sign) and answer ~= "ok" then
			local lacks = answer == "missing" or answer == "wrong"
			if not lacks then
				changed = true
				if not none then
					fs:SetText(letter .. NO_SIGN .. letter)
					none = fs:GetUnboundedStringWidth()
				end
				fs:SetText(letter .. sign .. letter)
				lacks = math.abs(fs:GetUnboundedStringWidth() - none) < 0.05
			end
			if lacks then out = (out or "") .. sign end
		end
	end
	return out, changed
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
	local lacking = SignsLacking(fs, text)
	fs:SetText(text)
	local file = fs:GetFont()
	local object = fs.GetFontObject and fs:GetFontObject()
	local objectName = object and object.GetName and object:GetName()
	return {
		stale = math.abs(before - after) > 0.5, boxed = math.abs(wide - narrow) < 0.5 or lacking ~= nil,
		lacking = lacking,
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
			r:Log("     at " .. info.name .. (info.lacking and (", signs its font lacks: " .. info.lacking) or ""))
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

-- All nine languages (step 7).
local LANGS = { "deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
-- Alphabets the game's Latin-only fonts draw as boxes, with a sample each.
-- Russian: "шшшш" and "гггг" the same width = boxes (Measure). Korean and
-- Chinese letters are all one width, so their sample's width against its
-- font size tells, at a split found by the controls (Calibrate).
local SCRIPT = { ruRU = "cyrillic", koKR = "hangul", zhCN = "han", zhTW = "han" }
local SAMPLE = { hangul = "가나다라", han = "一二三四" }
local split = {} -- script -> sample width / font size below which it's boxes

local function Words(text)
	local plain = Plain(text):gsub("%%[-+#0]*%d*%.?%d*[sdifxXgcq%%]", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
	return plain:find("%a%a") ~= nil
end

-- Width of a sample against its font size: about 4 when drawn (each letter
-- 1 em), less as boxes.
local function SampleRatio(fs, sample)
	local _, size = fs:GetFont()
	fs:SetText(sample)
	local width = fs:GetUnboundedStringWidth()
	return size and size > 0 and width / size or 0, width, size
end

-- The split per alphabet, from two controls: the game's font object (draws
-- every alphabet) and the game's Latin Friz set by file (boxes: engine rule
-- all.font.setfont-file-latin-only). Logs both; no split when they don't part.
local function Calibrate(r)
	-- (Shown for one shot: run q422d's Hangul controls came out the same width,
	-- so the shot says whether the game's font draws Korean on this client.)
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:SetSize(420, 90)
	holder:SetPoint("CENTER", 0, 200)
	holder:SetFrameStrata("DIALOG")
	local row = 0
	for script, sample in pairs(SAMPLE) do
		local good = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		local bad = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		bad:SetFont(LATIN, select(2, good:GetFont()) or 12, "")
		local goodRatio, goodWidth = SampleRatio(good, sample)
		local badRatio, badWidth = SampleRatio(bad, sample)
		r:Log(("calibrate %s: the game's font %.2f (%.1f wide), Friz by file %.2f (%.1f wide)"):format(
			script, goodRatio, goodWidth, badRatio, badWidth))
		if goodRatio > badRatio + 0.5 then split[script] = (goodRatio + badRatio) / 2 end
		r:Verdict(split[script] ~= nil, ("the controls part for %s: drawn and boxed can be told apart"):format(script))
		local label = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		label:SetPoint("TOPLEFT", 10, -10 - row * 36)
		label:SetText(script .. ": game font, then Friz by file")
		good:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -4)
		bad:SetPoint("LEFT", good, "RIGHT", 40, 0)
		row = row + 1
	end
	r:Shot("Korean and Chinese samples: the game's font (left), Friz by file (right)", { behind = holder })
	holder:Hide()
end

-- Drawn as boxes, for a line showing a language's text now (put back after).
local function Boxed(fs, lang, text)
	local lacking, changed = SignsLacking(fs, text)
	if changed then fs:SetText(text) end
	if lacking then return true end
	local script = SCRIPT[lang]
	-- (A line left in Latin letters in that language, "RP", can't box: run
	-- qeaad flagged 4 page titles whose font has no Korean but shows none.)
	if not script or not text:find("[\128-\255]") then return false end
	local boxed
	if script == "cyrillic" then
		fs:SetText("шшшш")
		local wide = fs:GetUnboundedStringWidth()
		fs:SetText("гггг")
		boxed = math.abs(wide - fs:GetUnboundedStringWidth()) < 0.5
	elseif split[script] then
		boxed = SampleRatio(fs, SAMPLE[script]) < split[script]
	end
	fs:SetText(text)
	return boxed
end

-- The Style Look panels' small-words font (ns.LOOK_TEXT, Style/StylePages.lua):
-- a family since run q814d (its Arial Narrow by file boxed Korean and Chinese).
-- Each alphabet drawn, its Latin size, shadow and color kept, a shot.
local function LookFontCheck(r)
	if not ns.LOOK_TEXT then return r:Skip("no ns.LOOK_TEXT (Style left out)") end
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:SetSize(420, 70)
	holder:SetPoint("CENTER", 0, 200)
	holder:SetFrameStrata("DIALOG")
	local fs = holder:CreateFontString(nil, "OVERLAY")
	fs:SetFontObject(ns.LOOK_TEXT)
	fs:SetPoint("TOPLEFT", 10, -10)
	fs:SetText("Ab")
	local file, size = fs:GetFont()
	local sx, sy = fs:GetShadowOffset()
	local cr, cg, cb = fs:GetTextColor()
	sx, sy, cr, cg, cb = tonumber(sx), tonumber(sy), tonumber(cr), tonumber(cg), tonumber(cb)
	size = tonumber(size)
	r:Log(("look font: %s %s, shadow %.1f %.1f, color %.2f %.2f %.2f"):format(tostring(file), tostring(size),
		sx or 0, sy or 0, cr or 0, cg or 0, cb or 0))
	r:Verdict(size and math.abs(size - 12) < 0.5 and (sx or 0) > 0.5 and (sy or 0) < -0.5,
		"the look font keeps Arial Narrow's 12 and its shadow")
	local okRu = not Boxed(fs, "ruRU", "Бой")
	local okKo = split.hangul and not Boxed(fs, "koKR", "기본") or false
	local okZh = split.han and not Boxed(fs, "zhCN", "关闭") or false
	r:Verdict(okRu and okKo and okZh, ("the look font draws Russian %s, Korean %s, Chinese %s"):format(
		tostring(okRu), tostring(okKo), tostring(okZh)))
	-- (One line per language: a line takes one alphabet's font, so Chinese in
	-- a line with Korean showed boxes in run qeaad's shot.)
	fs:SetText("Ab")
	for i, sample in ipairs({ "Бой", "기본 테마", "关闭", "關閉" }) do
		local line = holder:CreateFontString(nil, "OVERLAY")
		line:SetFontObject(ns.LOOK_TEXT)
		line:SetPoint("TOPLEFT", 10 + i * 80, -10)
		line:SetText(sample)
	end
	r:Shot("the Style look font: Latin, Russian, Korean, Chinese", { behind = holder })
	holder:Hide()
end

-- Cut off: the game's flag, wider than its room with no wrap, or past the
-- right edge of the frame it's in (Dev/CdmGridTest.lua's Audit).
-- (Second answer: which check: "truncated", "wide" or "spills".)
local function Cut(fs)
	if fs.IsTruncated and fs:IsTruncated() then return true, "truncated" end
	local sw, w = fs:GetStringWidth(), fs:GetWidth()
	if type(sw) == "number" and type(w) == "number" and w > 0 and not fs:CanWordWrap() and sw > w + 1 then
		return true, "wide"
	end
	local parent = fs:GetParent()
	local left, right = fs:GetLeft(), parent and parent:GetRight()
	if left and right and parent:GetWidth() > 20 and type(sw) == "number"
		and left + math.min(sw, (w and w > 4 and fs:CanWordWrap()) and w or sw) > right + 1 then
		return true, "spills"
	end
	return false
end

-- Where a line sits under a page, the same in every language: each step up
-- its index among its parent's regions (r) or children (c). (Run q53b2 matched
-- lines to English by text: built text, "10 Sek.", never matched, so slider
-- values past their slider in English too read as cut in every language.)
local function Address(region, root)
	local parts, at = {}, region
	for _ = 1, 30 do
		if at == root then break end
		local parent = at.GetParent and at:GetParent()
		if not parent then break end
		local list, tag = { parent:GetChildren() }, "c"
		if at:GetObjectType() == "FontString" or at:GetObjectType() == "Texture" then list, tag = { parent:GetRegions() }, "r" end
		for i, each in ipairs(list) do
			if each == at then parts[#parts + 1] = tag .. i break end
		end
		at = parent
	end
	return table.concat(parts, ".")
end

-- Every shown line of text under a frame, with its text now. An edit box's
-- own line is left out (counted in skipped): its text set on the line may not
-- draw (run q422d: all 76 boxed lines were there), and set on the box it
-- would run the box's own scripts (a hover group renamed).
local function Lines(frame, out, seen, depth, skipped)
	if depth > 30 or seen[frame] then return end
	seen[frame] = true
	local okShown, shown = pcall(frame.IsVisible, frame)
	if not okShown or not shown or (frame.IsForbidden and frame:IsForbidden()) then return end
	if frame.GetObjectType and frame:GetObjectType() == "EditBox" then
		skipped.n = skipped.n + 1
		return
	end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "FontString" and region:IsVisible() then
			local ok, text = pcall(region.GetText, region)
			if ok and type(text) == "string" and text ~= "" and not (issecretvalue and issecretvalue(text)) then
				out[#out + 1] = { fs = region, text = text }
			end
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do Lines(child, out, seen, depth + 1, skipped) end
end

-- Every page in every language. Returns the counts.
local function AllLanguages(r)
	local own = LANGUAGES[ns.locale == "esMX" and "esES" or ns.locale]
	local english = {}
	for key, text in pairs(own or {}) do english[text] = key end
	ns.MakeLazyPages("the cyrillic test")
	local pages = ns.SettingsPages()
	local total = { lines = 0, cut = 0, boxed = 0, english = 0, nowhere = 0, shots = 0 }
	local per = {}
	for _, lang in ipairs(LANGS) do per[lang] = { cut = 0, boxed = 0, english = 0 } end
	local nowhereSeen = {}
	local skippedBoxes = { n = 0 }
	for _, page in ipairs(pages) do
		local pageName = Plain(page.name or "Cinematic")
		local ok, err = pcall(ns.OpenOptions, page.key)
		if not ok then
			r:Log(("  %s: couldn't open (%s)"):format(pageName, tostring(err)))
		else
			r:Sleep(0.35)
			if page.canvas and page.canvas:IsVisible() then
				local lines = {}
				Lines(page.canvas, lines, {}, 0, skippedBoxes)
				for _, line in ipairs(lines) do
					line.key = english[line.text] or line.text
					line.cutBefore = Cut(line.fs)
				end
				total.lines = total.lines + #lines
				for _, lang in ipairs(LANGS) do
					local strings = LANGUAGES[lang]
					local swapped = {}
					for _, line in ipairs(lines) do
						local text = strings[line.key]
						if text then
							pcall(line.fs.SetText, line.fs, text)
							swapped[#swapped + 1] = line
							line.now = text
						elseif Words(line.key) then
							-- (In other languages' tables but not this one: still English.
							-- In none: built text, or never translated; listed once.)
							local inAny = false
							for _, other in ipairs(LANGS) do if LANGUAGES[other][line.key] then inAny = true break end end
							if inAny then
								per[lang].english = per[lang].english + 1
								r:Log(("  ENGLISH %s | %s | %q"):format(lang, pageName, Plain(line.key):sub(1, 70)))
							elseif not nowhereSeen[line.key] then
								nowhereSeen[line.key] = true
								total.nowhere = total.nowhere + 1
								if total.nowhere <= 150 then
									r:Log(("  in no language | %s | %q"):format(pageName, Plain(line.key):sub(1, 70)))
								end
							end
						end
					end
					r:Sleep(0.05)
					local found = 0
					for _, line in ipairs(swapped) do
						local cut = not line.cutBefore and Cut(line.fs)
						local okBox, boxed = pcall(Boxed, line.fs, lang, line.now)
						boxed = okBox and boxed
						if cut or boxed then
							found = found + 1
							if cut then per[lang].cut = per[lang].cut + 1 end
							if boxed then per[lang].boxed = per[lang].boxed + 1 end
							r:Log(("  %s%s%s | %s | %q (%q) | text %.0f wide, room %.0f | at %s"):format(
								cut and "CUT " or "", boxed and "BOXED " or "", lang, pageName, Plain(line.now):sub(1, 50),
								Plain(line.key):sub(1, 40), line.fs:GetStringWidth() or -1, line.fs:GetWidth() or -1,
								NameOf(line.fs)))
						end
					end
					if found > 0 and total.shots < MAX_SHOTS then
						total.shots = total.shots + 1
						r:Shot(lang .. ": " .. pageName, { behind = _G.SettingsPanel })
					end
					for _, line in ipairs(swapped) do pcall(line.fs.SetText, line.fs, line.text) end
				end
			end
		end
	end
	if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
	for _, lang in ipairs(LANGS) do
		local p = per[lang]
		r:Log(("%s: %d cut off, %d boxed, %d still English"):format(lang, p.cut, p.boxed, p.english))
		total.cut, total.boxed, total.english = total.cut + p.cut, total.boxed + p.boxed, total.english + p.english
	end
	r:Log(("%d edit boxes left out (their text isn't swapped)"):format(skippedBoxes.n))
	r:Log(("%d pages, %d lines; %d lines' text is in no language's table (built text or never translated; %s)"):format(
		#pages, total.lines, total.nowhere, "Tools/offline/locale_english.py names the ones never translated"))
	return total
end

-- Built in each language (steps 8 on): step 7 swaps text into pages built in
-- English, so a control that sizes itself to its text when built (folder
-- tabs, Options.lua's ns.FolderTabs) reads as cut though built in that
-- language it fits. Here Cinematic is set to each language and reloaded,
-- every page built in it and measured as it stands. English first: the
-- lines cut there too (a label past its tick's edge on purpose) are left out.
local BUILT_SHOTS = 3 -- (a language's first pages with a cut line)
-- The pages whose layout was fixed for long words (run q8a69): a shot of each
-- in the longest languages, cut or not, to see them as drawn.
local FIX_PAGES = { ["Personal Resources"] = true, Profiles = true, Gamepad = true, ["Game settings"] = true,
	["Addon Frames"] = true }
local FIX_LANGS = { deDE = true, frFR = true, ruRU = true, zhTW = true }
-- Would the English words be cut in this same box? (Run qa945: lists sorted by
-- their translated names, Game Settings and Profiles, put another row at the
-- same address, so the address baseline alone counted English-too cuts:
-- "Modern", the long Used for lines.) The box's text is put back at once.
-- English for a line: its key, or a colored line's key in the same color.
local function EnglishOf(english, text)
	local key = english[text]
	if key then return key end
	local bare = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	key = english[bare]
	return key and ((text:match("^|c%x%x%x%x%x%x%x%x") or "") .. key)
end
local function EnglishCutToo(fs, text, key)
	fs:SetText(key)
	local cutToo = Cut(fs)
	fs:SetText(text)
	return cutToo
end

-- Pages only the dev copy has (.pkgmeta leaves them out of releases).
local DEV_PAGES = { ["Module Editor"] = true, ["Demo Commands"] = true, ["Wind Guide"] = true,
	["Held Game Settings"] = true, ["Minimap Copy"] = true, ["Plate Switches"] = true, ["Addon Support Tools"] = true,
	["Themes 2.0"] = true }

local function Built(r, lang)
	if (ns.locale == "esMX" and "esES" or ns.locale) ~= lang then
		return r:Fail(("Cinematic is in %s, not %s: run the step before it (its Reload)"):format(tostring(ns.locale), lang))
	end
	local english = {}
	if lang ~= "enUS" then
		if not LANGUAGES then return r:Fail("the languages weren't kept: run step 6 first") end
		for key, text in pairs(LANGUAGES[lang] or {}) do english[text] = key end
	end
	-- (The English baseline stays in CinematicDB from run to run: a run of
	-- only the languages that changed needs no English Reload. Tools/
	-- cyrillicsteps.py queues steps 8-9 again when code outside Locales/
	-- changed since it was measured.)
	local baseline = CinematicDB.cyrillicTestBaseline
	if lang == "enUS" then
		baseline = {}
		CinematicDB.cyrillicTestBaseline = baseline
		CinematicDB.cyrillicTestBaselineAt = date("%Y-%m-%d %H:%M")
	elseif not baseline then
		return r:Fail("no English baseline: queue steps 8 9 with it (python -I Tools/cyrillicsteps.py add --english)")
	else
		r:Log("English baseline from " .. tostring(CinematicDB.cyrillicTestBaselineAt or "an earlier run"))
	end
	ns.MakeLazyPages("the cyrillic test")
	local pages = ns.SettingsPages()
	local cut, distinct, lines, shots, lacks, seen = 0, 0, 0, 0, 0, {}
	local skipped, englishToo, devPages, unmapped = { n = 0 }, 0, 0, { n = 0 }
	for _, page in ipairs(pages) do
		local pageName = Plain(page.name or "Cinematic")
		local ok = not DEV_PAGES[page.key]
		if not ok then devPages = devPages + 1 end
		ok = ok and pcall(ns.OpenOptions, page.key)
		if ok then
			r:Sleep(0.35)
			if page.canvas and page.canvas:IsVisible() then
				local found = {}
				Lines(page.canvas, found, {}, 0, skipped)
				lines = lines + #found
				local onPage = 0
				for _, line in ipairs(found) do
					local key = english[line.text] or line.text
					local isCut, why = Cut(line.fs)
					local lacking, changed = SignsLacking(line.fs, line.text)
					if changed then line.fs:SetText(line.text) end
					if lacking then
						lacks, onPage = lacks + 1, onPage + 1
						r:Log(("  SIGN %s | %s | %q: its font lacks %s | at %s"):format(lang, pageName,
							Plain(line.text), lacking, NameOf(line.fs)))
					end
					if isCut then
						local id = tostring(page.key) .. "\1" .. Address(line.fs, page.canvas)
						if lang == "enUS" then
							baseline[id] = true
						elseif not baseline[id] and not EnglishOf(english, line.text) then
							-- (no translation: the game's words, built text ("10 Sek."), names)
							if not unmapped[line.text] then
								unmapped[line.text], unmapped.n = true, unmapped.n + 1
								if unmapped.n <= 40 then
									r:Log(("  NOKEY %s | %s | %q | text %.0f wide, room %.0f | %s"):format(lang, pageName,
										Plain(line.text):sub(1, 50), line.fs:GetStringWidth() or -1, line.fs:GetWidth() or -1, why))
								end
							end
						elseif not baseline[id] and EnglishCutToo(line.fs, line.text, EnglishOf(english, line.text)) then
							englishToo = englishToo + 1
						elseif not baseline[id] then
							cut, onPage = cut + 1, onPage + 1
							if not seen[key] then
								seen[key] = true
								distinct = distinct + 1
							end
							r:Log(("  CUT %s | %s | %q (%q) | text %.0f wide, room %.0f | at %s | %s"):format(lang, pageName,
								Plain(line.text):sub(1, 50), Plain(key):sub(1, 40), line.fs:GetStringWidth() or -1,
								line.fs:GetWidth() or -1, NameOf(line.fs), why))
						end
					end
				end
				-- (Addon Frames' key is its translated "Advanced Frames", Options.lua)
				if FIX_LANGS[lang] and (FIX_PAGES[page.key] or page.key == ns.L["Advanced Frames"]) then
					r:Shot(lang .. " fixed layout: " .. pageName, { behind = _G.SettingsPanel })
				elseif onPage > 0 and shots < BUILT_SHOTS then
					shots = shots + 1
					r:Shot(lang .. " built: " .. pageName, { behind = _G.SettingsPanel })
				end
			end
		end
	end
	if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
	r:Verdict(lacks == 0, ("%s: %d lines with a sign their font lacks"):format(lang, lacks))
	if lang == "enUS" then
		local count = 0
		for _ in pairs(baseline) do count = count + 1 end
		r:Log(("English: %d pages, %d lines, %d cut or past their frame (left out of the other languages)"):format(
			#pages, lines, count))
		return r:Verdict(lines > 500, ("%d lines measured in English"):format(lines))
	end
	r:Log(("%s built: %d pages, %d lines, %d cut where English isn't (%d different texts), %d edit boxes left out, "
		.. "%d cut where the English words are cut too in the same box, %d cut texts with no translation (NOKEY), "
		.. "%d dev-only pages left out"):format(lang, #pages, lines, cut, distinct, skipped.n, englishToo, unmapped.n, devPages))
	r:Verdict(lines > 500, ("%s: %d lines measured"):format(lang, lines))
	r:Verdict(cut == 0, ("%s: %d lines cut where the English fits (%d different texts)"):format(lang, cut, distinct))
end

local function GoTo(r, lang)
	if (ns.locale == "esMX" and "esES" or ns.locale) == lang then
		return r:Pass("Cinematic is in " .. lang)
	end
	r:Set("language", lang)
	r:WaitFor(("Reload, to build Cinematic's pages in %s (put back at the end)"):format(lang),
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end

-- Every sign, in each font a line can be drawn in, as wide as a sign no font has at three sizes ("same": likely a box;
-- two signs can be as wide by chance, and a font can draw a sign as another: the shots decide, signlint.py --set).
local SIGN_WAYS = {
	{ "latin", "a" }, { "russian", "ш" }, { "arial", "ш", "Fonts\\ARIALN.TTF" }, { "korean", "황" },
	{ "korean2002", "황", "Fonts\\2002.TTF" }, { "chinese", "地" }, { "taiwan", "體", "Fonts\\blei00d.TTF" },
}
local SIGN_SIZES, SIGN_COLS = { 14, 26, 47 }, 12
local function CodePoint(sign)
	local lead = sign:byte()
	local code = lead < 224 and lead - 192 or lead < 240 and lead - 224 or lead - 240
	for i = 2, #sign do code = code * 64 + sign:byte(i) - 128 end
	return ("U+%04X"):format(code)
end
local function SignsStep(r)
	local ways = {}
	for _, each in ipairs(SIGN_WAYS) do
		local way = { name = each[1], letter = each[2], file = each[3], list = {}, sized = {}, ok = true }
		for sign in pairs(signAnswer[way.name] or {}) do way.list[#way.list + 1] = sign end
		table.sort(way.list)
		way.holder = CreateFrame("Frame", nil, UIParent)
		way.holder:SetPoint("CENTER", 0, 60)
		way.holder:SetSize(SIGN_COLS * 96 + 20, math.ceil((#way.list + 1) / SIGN_COLS) * 46 + 50)
		function way.Text(size)
			local fs = way.holder:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
			fs:SetText(way.letter)
			if way.file then way.ok = fs:SetFont(way.file, size, "") ~= false and way.ok
			else ns.SetPlateNameFont(fs, _G.GameFontNormalHuge, LATIN, size, 1, "") end
			return fs
		end
		for i, size in ipairs(SIGN_SIZES) do
			way.sized[i] = way.Text(size)
			way.sized[i]:SetPoint("TOPLEFT")
			way.sized[i]:SetAlpha(0)
		end
		ways[#ways + 1] = way
	end
	-- (A font's first use can be measured before it's loaded: Korean's letters read 35 then 45.8, runs qec48, qd932.)
	r:Sleep(1.5)
	local measured = 0
	for _, way in ipairs(ways) do
		if not way.ok then
			r:Log(("%s: this client has no %s"):format(way.name, way.file))
		else
			local none, bare = {}, {}
			local function Width(i, words)
				way.sized[i]:SetText("")
				way.sized[i]:SetText(words)
				return way.sized[i]:GetUnboundedStringWidth()
			end
			for i in ipairs(SIGN_SIZES) do
				bare[i] = Width(i, way.letter .. way.letter)
				none[i] = Width(i, way.letter .. NO_SIGN .. way.letter)
			end
			r:Log(("%s: font %s, two letters %.2f, a sign no font has %.2f"):format(way.name,
				tostring(way.sized[2]:GetFont()), bare[2], none[2]))
			local row = {}
			for n, sign in ipairs(way.list) do
				local same = true
				for i in ipairs(SIGN_SIZES) do
					if math.abs(Width(i, way.letter .. sign .. way.letter) - none[i]) >= 0.05 then same = false end
				end
				row[#row + 1] = " " .. CodePoint(sign) .. "=" .. (same and "same" or "apart")
				measured = measured + 1
				if #row == 12 or n == #way.list then
					r:Log("SIGNS " .. way.name .. ":" .. table.concat(row))
					row = {}
				end
			end
			local hyphen = Width(2, way.letter .. "-" .. way.letter)
			r:Verdict(none[2] > bare[2] and math.abs(hyphen - none[2]) >= 0.05, way.name .. ": a hyphen measures apart from a box")
		end
		for _, fs in ipairs(way.sized) do fs:Hide() end -- (two came out over the title in run q153c's shots)
		way.holder:Hide()
	end
	r:Log(("%d signs measured"):format(measured))
	for _, way in ipairs(ways) do
		if way.ok then
			local title = way.holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			title:SetPoint("TOPLEFT", 10, -8)
			title:SetText(way.name .. " (the last: a sign no font has)")
			for n = 1, #way.list + 1 do
				local fs = way.Text(30)
				fs:SetPoint("TOPLEFT", 10 + (n - 1) % SIGN_COLS * 96, -34 - math.floor((n - 1) / SIGN_COLS) * 46)
				fs:SetText("")
				fs:SetText(way.letter .. (way.list[n] or NO_SIGN) .. way.letter)
			end
			way.holder:Show()
			r:Sleep(0.3)
			local order = {}
			for _, sign in ipairs(way.list) do order[#order + 1] = CodePoint(sign) end
			r:Log(way.name .. ", " .. SIGN_COLS .. " a row: " .. table.concat(order, " "))
			r:Shot("signs in " .. way.name, { behind = way.holder })
			way.holder:Hide()
		end
	end
	-- The check of a line's own signs, on the line that got past it for 8 weeks (B310), and on the fixed one.
	local probe = CreateFrame("Frame", nil, UIParent):CreateFontString(nil, "OVERLAY", "GameFontNormal")
	probe:SetText("Степи \194\183 около 2 мин")
	local old = Measure(probe)
	probe:SetText("Степи \226\128\162 около 2 мин")
	local fixed = Measure(probe)
	r:Verdict(old and old.boxed and old.lacking == "\194\183", "a Russian line with a middle dot is called boxed, though its letters draw")
	r:Verdict(fixed and not fixed.lacking, "the same line with a bullet isn't")
	-- Every card's words (the pages' walk never sees a card).
	local cards, words, wrong = 0, 0, 0
	for id in pairs(ns.CardSamples) do
		local ok, card = pcall(ns.CardSample, id)
		if ok and type(card) == "table" then
			cards = cards + 1
			for _, field in ipairs({ "meta", "name", "sub" }) do
				local text = card[field]
				if type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text ~= "" then
					words = words + 1
					local lacking = SignsLacking(probe, text)
					if lacking then
						wrong = wrong + 1
						r:Log(("  SIGN card %s, %s: %q lacks %s"):format(id, field, text, lacking))
					end
				end
			end
		end
	end
	probe:Hide()
	r:Verdict(cards > 10 and wrong == 0, ("Cinematic in %s: %d cards, %d lines, %d with a sign their font lacks"):format(
		tostring(ns.locale), cards, words, wrong))
	-- The real card (its own Test's words), with the dot Locales.lua picked for the language.
	local card = ns.CardSample("departure")
	r:Log(("the dot is %q, the departure card's small line %q"):format(ns.DOT, tostring(card.sub)))
	if ns.locale == "ruRU" and not r:Proven("run qd932: the card with a bullet, no box") then
		r:Verdict(ns.Cards.Fire("departure", card, true), "the Flight departure card was taken")
		r:Shot("the Flight departure card in Russian")
	end
end

ns.TestKit.Define({
	name = "cyrillic",
	key = "cyrillicTest",
	title = "Russian text as boxes, and every language's text",
	about = "Cinematic in Russian: every settings page's Russian lines measured for boxes, Style's font off and on; "
		.. "then every page in all nine languages: cut off, boxed, still English",
	settings = { "language", "styleGeneral", "styleFont", "cyrillicTestKeepLanguages" },
	gamepad = false,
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
		{ key = "keep", title = "keep all nine languages (a Reload unless queued)", run = function(r)
			if LANGUAGES then
				local count = 0
				for _, lang in ipairs(LANGS) do if LANGUAGES[lang] then count = count + 1 end end
				return r:Verdict(count == #LANGS, ("%d of %d languages' tables kept"):format(count, #LANGS))
			end
			r:Set("cyrillicTestKeepLanguages", true)
			r:WaitFor("Reload, to keep every language's text for the next step (let go at the end)",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "languages", title = "every page in all nine languages: cut off, boxed, English", run = function(r)
			if not LANGUAGES then return r:Fail("the languages weren't kept: run step 6 first") end
			r:Log(("Cinematic in %s, Style %s, font %s"):format(tostring(ns.locale), tostring(ns.db.styleGeneral),
				tostring(ns.db.styleFont)))
			Calibrate(r)
			LookFontCheck(r)
			local total = AllLanguages(r)
			r:Verdict(total.lines > 500, ("%d lines measured (the walk reached the pages)"):format(total.lines))
			r:Verdict(total.cut == 0, ("%d lines cut off in a language where the original fits"):format(total.cut))
			r:Verdict(total.boxed == 0, ("%d lines drawn as boxes"):format(total.boxed))
			r:Verdict(total.english == 0, ("%d lines still English in a language that lacks them"):format(total.english))
		end },
		{ key = "toenUS", title = "Cinematic in enUS (a Reload)", run = function(r) GoTo(r, "enUS") end },
		{ key = "builtenUS", title = "every page built in enUS: cut lines", run = function(r) Built(r, "enUS") end },
		{ key = "todeDE", title = "Cinematic in deDE (a Reload)", run = function(r) GoTo(r, "deDE") end },
		{ key = "builtdeDE", title = "every page built in deDE: cut lines", run = function(r) Built(r, "deDE") end },
		{ key = "toesES", title = "Cinematic in esES (a Reload)", run = function(r) GoTo(r, "esES") end },
		{ key = "builtesES", title = "every page built in esES: cut lines", run = function(r) Built(r, "esES") end },
		{ key = "tofrFR", title = "Cinematic in frFR (a Reload)", run = function(r) GoTo(r, "frFR") end },
		{ key = "builtfrFR", title = "every page built in frFR: cut lines", run = function(r) Built(r, "frFR") end },
		{ key = "toitIT", title = "Cinematic in itIT (a Reload)", run = function(r) GoTo(r, "itIT") end },
		{ key = "builtitIT", title = "every page built in itIT: cut lines", run = function(r) Built(r, "itIT") end },
		{ key = "tokoKR", title = "Cinematic in koKR (a Reload)", run = function(r) GoTo(r, "koKR") end },
		{ key = "builtkoKR", title = "every page built in koKR: cut lines", run = function(r) Built(r, "koKR") end },
		{ key = "toptBR", title = "Cinematic in ptBR (a Reload)", run = function(r) GoTo(r, "ptBR") end },
		{ key = "builtptBR", title = "every page built in ptBR: cut lines", run = function(r) Built(r, "ptBR") end },
		{ key = "toruRU", title = "Cinematic in ruRU (a Reload)", run = function(r) GoTo(r, "ruRU") end },
		{ key = "builtruRU", title = "every page built in ruRU: cut lines", run = function(r) Built(r, "ruRU") end },
		{ key = "tozhCN", title = "Cinematic in zhCN (a Reload)", run = function(r) GoTo(r, "zhCN") end },
		{ key = "builtzhCN", title = "every page built in zhCN: cut lines", run = function(r) Built(r, "zhCN") end },
		{ key = "tozhTW", title = "Cinematic in zhTW (a Reload)", run = function(r) GoTo(r, "zhTW") end },
		{ key = "builtzhTW", title = "every page built in zhTW: cut lines", run = function(r) Built(r, "zhTW") end },
		{ key = "signs", title = "every sign Cinematic draws, in each alphabet's font", run = SignsStep },
	},
	putBack = function()
		-- (The English baseline is kept for the next run: see Built.)
		return "English baseline kept (" .. tostring(CinematicDB.cyrillicTestBaselineAt or "none") .. ")"
	end,
})
