-- The Emote Vision lab: every card look, drawn by the addon's own code
-- (Visions/EmoteVision.lua's Show, through ns.EmoteFitShow) in a set of cases
-- (text 100% and 150%, short and long emotes, a long line, no portrait), each
-- card read back with the in-game test's own measuring (Dev/EmoteCardChecks.lua)
-- and dumped as items for the page. Writes JSON for build.py --emote. From the
-- repo root:
--
--   python -I Tools/offline/run.py Tools/style-lab/emote_dump.lua <client> <out.json> [only]
--
-- only: a look's id or a part of one (loot, scroll...): just those.

local F = dofile("Tools/style-lab/frames.lua")
local ToJson = dofile("Tools/style-lab/json.lua")
-- Word widths against run q6936's in-game `texts:` lines (the names and lines
-- in Friz Quadrata, 2026-12-18): the stand-in is within -14% to +9% of the
-- game's (e.g. the name at 16 pt 172 against 178, at 24 pt 244 against 267),
-- no factor. The buttons' font (Arial Narrow) runs wide, 99 against 72 for
-- "You're welcome" (run q6d4d): x0.75.
F.fontFit = { arialn = 0.75 }
-- (Heights, same run: a line is as high as its font, 10 -> 10.0, 18 -> 18.3, 24 -> 24.2.)
F.fontHeight = true
F.atlasText = true
local client, outPath, only = ...
client, outPath = client or "forever", outPath or "Tools/style-lab/out/emote.json"

F.Utf8Watch()
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	_G.GetBindingKey = function() return nil end
	rawset(_G, "CreateFontFamily", false)
end)
-- (A Russian client's slash commands for the campfire's three: the card's names come from them, B134.)
_G.EMOTE1_TOKEN, _G.EMOTE1_CMD1 = "SIT", "/сесть"
_G.EMOTE2_TOKEN, _G.EMOTE2_CMD1 = "KNEEL", "/опуститься"
_G.EMOTE3_TOKEN, _G.EMOTE3_CMD1 = "LAYDOWN", "/лечь"
-- (A list makes every other emote not in it invalid: the cases' own, with the commands the card
-- showed before there was a list.)
for i, token in ipairs({ "YW", "BOW", "SMILE", "CONGRATULATE", "HIGHFIVE", "APPLAUD", "CURTSEY", "WELCOME",
	"CHEER", "WAVE" }) do
	_G["EMOTE" .. (3 + i) .. "_TOKEN"], _G["EMOTE" .. (3 + i) .. "_CMD1"] = token, "/" .. token:lower()
end
-- (EMOTE_OLD_UPPER=1: the byte-wise capital B134 had, to see the lab's UTF-8 check catch it.)
if os.getenv("EMOTE_OLD_UPPER") then
	ns.UpperFirst = function(text) return text:sub(1, 1):upper() .. text:sub(2) end
end
local db = ns.db
db.enabled, db.visions, db.emoteVision = true, true, true
-- (The page's own switches are not the question: its Style tab on.)
ns.PageOn = function() return true end
ns.BumpSettings()
-- (Style's round art is textures of the game's files, none in the lab: the box is written down
-- on the frame, and the page draws it as a rounded box, fill and a thin line.)
ns.RoundBox = function(frame, fill, edge, corner)
	rawset(frame, "_round", { fill = fill, edge = edge, corner = corner })
	return true
end
ns.HideThemeSlice = function(frame) rawset(frame, "_round", nil) end

-- The looks, in the menu's order (the game-art looks' sheets are in the
-- build's art, so none falls back to Classic here).
local LOOKS = { "classic2", "quest", "classic", "parchment", "bubble", "subtitle", "banner", "wheel",
	"lootgold", "lootsilver", "recipe", "scroll", "lootwin", "cosmetic" }
local NAMES = { classic2 = "Classic", quest = "Quest window", classic = "Classic (old)", parchment = "Parchment letter", bubble = "Speech bubble", subtitle = "Subtitle",
	banner = "Banner", wheel = "Wheel", lootgold = "Loot toast", lootsilver = "Item received", recipe = "Recipe toast",
	scroll = "Achievement scroll", lootwin = "Loot window", cosmetic = "Cosmetic toast" }
-- (The in-game test's two sets: the thank card's own three, six of the longest names.)
local SHORT = { "YW", "BOW", "SMILE" }
local LONG = { "YW", "CONGRATULATE", "HIGHFIVE", "APPLAUD", "CURTSEY", "WELCOME" }
local CASES = {
	{ id = "s100", name = "100%, 3 short emotes", size = 1, emotes = SHORT },
	{ id = "l100", name = "100%, 6 long emotes", size = 1, emotes = LONG },
	{ id = "s150", name = "150%, 3 short emotes", size = 1.5, emotes = SHORT },
	{ id = "l150", name = "150%, 6 long emotes", size = 1.5, emotes = LONG },
	{ id = "line", name = "150%, the longest real line", size = 1.5, emotes = SHORT,
		line = "gave you Power Word: Fortitude" },
	{ id = "name", name = "100%, a name with its realm", size = 1, emotes = SHORT,
		who = "Someone Longername-Tarren Mill" },
	{ id = "bare", name = "100%, no portrait", size = 1, emotes = SHORT, bare = true },
	-- (A Russian client: names from its commands, the first letter whole.)
	{ id = "ru", name = "100%, Russian names", size = 1, emotes = { "SIT", "KNEEL", "LAYDOWN" }, line = "жжёт костёр." },
	-- (The Well done card: a heading's moment, three emotes, a longer line.)
	{ id = "ach", name = "100%, the Well done card", size = 1, emotes = { "CONGRATULATE", "CHEER", "APPLAUD" },
		who = "Aelwyn", kind = "Achievement", line = "earned Explore Elwynn Forest" },
	{ id = "one", name = "100%, one emote", size = 1, emotes = { "WAVE" }, line = "waves at you.", who = "Pip" },
	-- (Gamepad mode: the first three buttons wear the pad's face button icons.)
	{ id = "pad70", name = "70%, gamepad icons", size = 0.7, emotes = LONG, pad = true },
	{ id = "pad100", name = "100%, gamepad icons", size = 1, emotes = LONG, pad = true },
	{ id = "pad150", name = "150%, gamepad icons", size = 1.5, emotes = LONG, pad = true },
}

-- (The Quest window's art: the sizes and sheet spots the game gave, run qe7ae, and its frame's
-- corners as plain textures. Without them the card would fall back to Classic.)
-- luacheck: globals C_Texture NineSliceUtil
C_Texture = C_Texture or {}
local atlasWas = C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo = function(atlas)
	-- (Only the quest window's: any other atlas answered turned the timer's cast bar on here too.)
	if not (atlas == "QuestBG-Parchment" or atlas:find("Metal", 1, true)) then return atlasWas and atlasWas(atlas) end
	local portrait = atlas:find("Portrait", 1, true) ~= nil
	return { width = atlas == "QuestBG-Parchment" and 299 or 95, height = atlas == "QuestBG-Parchment" and 407 or 95,
		file = portrait and 2 or 1, leftTexCoord = 0.001, rightTexCoord = 0.293, topTexCoord = 0.001, bottomTexCoord = 0.398 }
end
NineSliceUtil = { ApplyLayoutByName = function(frame)
	for _, part in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner" }) do
		frame[part] = frame:CreateTexture()
	end
end }

if ns.EmoteCardChecks == nil then error("Dev/EmoteCardChecks.lua is not loaded (CinematicDev.toc)") end
local realOpt, realLook = ns.EmoteOpt, ns.StyleLook

-- One case shown: the style and size pretended, as the in-game test does.
local function ShowCase(look, case)
	-- (A width a look set stays on the stand-in's texts; in the game two anchors
	-- win over it, run q6936's cosmetic card after the loot window's.)
	local old = ns.EmoteVisionCard()
	if old then old.name:SetWidth(0) old.line:SetWidth(0) end
	ns.IsGamePadOn = function() return case.pad == true end
	ns.PadButtonText = function(key)
		local letter = ({ PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y" })[key]
		return letter and ("|A:Gamepad_Ltr_" .. letter .. "_64:24:24|a") or ""
	end
	ns.EmoteOpt = function(key)
		if key == "emoteVisionLook" then return look end
		if key == "emoteVisionPortrait" then return not case.bare end
		if key == "emoteVisionScale" then return 1 end
		return realOpt(key)
	end
	ns.StyleLook = function(prefix, ...)
		local style = realLook(prefix, ...)
		if prefix ~= "emoteVision" or type(style) ~= "table" then return style end
		local copy = {}
		for k, v in pairs(style) do copy[k] = v end
		copy.emoteTextSize = case.size
		return copy
	end
	return pcall(ns.EmoteFitShow, { kind = case.kind or "Emote", name = case.who or "Someone Longername", class = "PALADIN",
		icon = "Interface\\Icons\\INV_Misc_QuestionMark", line = case.line or "thanks you.", emotes = case.emotes,
		test = true })
end

local function Round(v) return math.floor(v * 100 + 0.5) / 100 end
local function Slim(item)
	local out = {}
	for k, v in pairs(item) do
		if k ~= "clip" and k ~= "z" then
			if type(v) == "number" and k ~= "id" then v = Round(v) end
			out[k] = v
		end
	end
	return out
end

local result = { client = client, looks = {}, warnings = nil }
local total = 0
for _, look in ipairs(LOOKS) do
	if not only or look:find(only, 1, true) then
		local entry = { id = look, name = NAMES[look], cases = {} }
		for _, case in ipairs(CASES) do
			F.Utf8Calls()
			local ok, shown, card = ShowCase(look, case)
			local item = { id = case.id, name = case.name, findings = {}, items = {} }
			if not ok then
				item.findings[1] = "ERROR " .. tostring(shown)
			elseif not (shown and card) then
				item.findings[1] = "no card (no emotes this client has)"
			else
				card:SetAlpha(1)
				local lines = {}
				ns.EmoteCardChecks.Measure({ look = look, size = case.size, emotes = case.emotes }, card,
					function(text) lines[#lines + 1] = text end)
				-- (A BAD line, or a note: what the player would see wrong.)
				for _, line in ipairs(lines) do
					local text = line:match("^%s*(BAD.*)$") or line:match("^%s*(note:.*)$") or line:match("^%s*(ERROR.*)$")
						or line:match("^%s*(%d+ buttons shown.*)$")
					if text then item.findings[#item.findings + 1] = text end
				end
				local items, w, h = F.Dump(card)
				for _, each in ipairs(items) do item.items[#item.items + 1] = Slim(each) end
				item.w, item.h = w, h
				item.look = look
			end
			for _, note in ipairs(F.Utf8Calls()) do item.findings[#item.findings + 1] = "BAD utf8: " .. note end
			total = total + #item.findings
			entry.cases[#entry.cases + 1] = item
			if ns.HideEmoteCard then ns.HideEmoteCard() end
		end
		result.looks[#result.looks + 1] = entry
	end
end
ns.EmoteOpt, ns.StyleLook = realOpt, realLook
result.warnings = wow.warnings
result.total = total

local file = assert(io.open(outPath, "w"))
file:write(ToJson(result))
file:close()
print(("%d looks, %d findings, %d warnings"):format(#result.looks, total, #wow.warnings))
for i = 1, math.min(#wow.warnings, 15) do print(wow.warnings[i]) end
