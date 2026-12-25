-- The cards for Tools/emote-vision-menu-mock-build.py: Emote Vision's looks drawn by the addon's own code, as
-- Tools/style-lab/emote_dump.lua does, with one to six emotes, and the Quest window look with every moment's own
-- words and starting emotes. Also each button's and the close button's place (the game's own art, put on by the page).
--   python -I Tools/offline/run.py Tools/emote-vision-menu-mock-dump.lua forever <out.json>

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
for i, token in ipairs({ "THANK", "BOW", "SALUTE", "CHEER", "WAVE", "SMILE", "CONGRATULATE", "APPLAUD", "WELCOME", "HELLO", "BYE",
	"ROAR", "VICTORY", "HUG", "WINK", "THREATEN", "RUDE", "LAUGH", "FLEX", "STAND" }) do
	_G["EMOTE" .. (3 + i) .. "_TOKEN"], _G["EMOTE" .. (3 + i) .. "_CMD1"] = token, "/" .. token:lower()
end
_G.EMOTE1_CMD1, _G.EMOTE2_CMD1, _G.EMOTE3_CMD1 = "/sit", "/kneel", "/laydown"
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
local LOOKS = { "classic2", "classiciron", "quest", "parchment", "bubble", "subtitle", "banner", "wheel",
	"lootgold", "lootsilver", "recipe", "scroll", "lootwin", "cosmetic" }
local NAMES = { classic2 = "Classic", classiciron = "Classic iron", quest = "Quest window", parchment = "Parchment letter", bubble = "Speech bubble", subtitle = "Subtitle",
	banner = "Banner", wheel = "Wheel", lootgold = "Loot toast", lootsilver = "Item received", recipe = "Recipe toast",
	scroll = "Achievement scroll", lootwin = "Loot window", cosmetic = "Cosmetic toast" }
local SOME = { "BOW", "WAVE", "CHEER", "SMILE", "SALUTE", "THANK" }
local CASES = { {}, {}, {}, {}, {}, {} }
for n = 1, 6 do
	local list = {}
	for i = 1, n do list[i] = SOME[i] end
	CASES[6 + n] = { id = "b" .. n, name = n .. " emotes, no face", size = 1, emotes = list, who = "Thornbrook", kind = "Res",
		line = "brought you back to life", bare = true }
	CASES[n] = { id = "n" .. n, name = n .. " emotes", size = 1, emotes = list, who = "Thornbrook", kind = "Res",
		line = "brought you back to life" }
end
-- (Every moment as it starts, from Visions/EmoteVision.lua's MOMENTS and their samples.)
for _, m in ipairs({
	{ "Buff", "Aelwyn", "gave you Power Word: Fortitude", "THANK BOW SALUTE" },
	{ "Res", "Thornbrook", "brought you back to life", "THANK KNEEL CHEER" },
	{ "Summon", "Velmora", "summoned you", "THANK WAVE" }, { "Trade", "Brakka", "traded with you", "THANK BOW" },
	{ "Emote", "Pip", "waves at you.", "SAME WAVE SMILE" }, { "Eyes", "Velmora", "is looking back at you", "WAVE WINK SMILE" },
	{ "Stalked", "Kargash", "is stalking you", "THREATEN RUDE LAUGH" }, { "Guild", "Brakka", "is in your guild", "WAVE HELLO HUG" },
	{ "Ally", "Thornbrook", "grouped with you before", "WAVE HELLO SALUTE" },
	{ "Achievement", "Aelwyn", "earned Explore Elwynn Forest", "CONGRATULATE CHEER APPLAUD" },
	{ "Duel", "Kargash", "lost a duel to you", "BOW SALUTE CONGRATULATE" },
	{ "Join", "Thornbrook", "joined your group", "WELCOME WAVE HELLO" }, { "Leave", "Velmora", "left your group", "BYE WAVE THANK" },
	{ "Joined", "Your group", "you joined a group", "HELLO WAVE" }, { "Level", "Brakka", "reached level 42", "CONGRATULATE CHEER APPLAUD" },
	{ "Boss", "Edwin VanCleef", "defeated with your group", "CHEER ROAR VICTORY" },
	{ "Dungeon", "The Deadmines", "cleared with your group", "THANK BOW CHEER" },
	{ "YouLevel", "You", "reached level 42", "CHEER VICTORY FLEX" },
	{ "Campfire", "Campfire", "rest a while by the fire", "SIT KNEEL LAYDOWN" },
	{ "CampBenefits", "Camp Benefits", "rested and ready", "STAND" },
}) do
	local list = {}
	for token in m[4]:gmatch("%S+") do list[#list + 1] = token end
	CASES[#CASES + 1] = { id = m[1], name = m[1], size = 1, emotes = list, who = m[2], line = m[3], kind = m[1], questOnly = true }
end

-- (The Quest window's art: the sizes and sheet spots the game gave, run qe7ae, and its frame's
-- corners as plain textures. Without them the card would fall back to Classic.)
-- luacheck: globals C_Texture NineSliceUtil
-- Each piece's file and its cell there (pixels, of a sheet w x h), at half size: they are the game's 2x sheets.
C_Texture = C_Texture or {}
local METAL = "Interface\\FrameGeneral\\UIFrameMetal"
local CAST = "Interface\\CastingBar\\UICastingBar"
local ATLAS = {
	["UI-Frame-PortraitMetal-CornerTopLeft"] = { METAL .. "2x", 512, 512, 0, 155, 152, 303 },
	["UI-Frame-Metal-CornerTopLeft"] = { METAL .. "2x", 512, 512, 0, 4, 152, 152 },
	["UI-Frame-Metal-CornerTopRight"] = { METAL .. "2x", 512, 512, 304, 4, 454, 152 },
	["UI-Frame-Metal-CornerBottomLeft"] = { METAL .. "2x", 512, 512, 152, 148, 227, 212 },
	["UI-Frame-Metal-CornerBottomRight"] = { METAL .. "2x", 512, 512, 227, 148, 283, 212 },
	["_UI-Frame-Metal-EdgeTop"] = { METAL .. "Horizontal2x", 64, 256, 0, 2, 64, 150 },
	["_UI-Frame-Metal-EdgeBottom"] = { METAL .. "Horizontal2x", 64, 256, 0, 149, 64, 213 },
	["!UI-Frame-Metal-EdgeLeft"] = { METAL .. "Vertical2x", 512, 32, 0, 0, 75, 32 },
	["!UI-Frame-Metal-EdgeRight"] = { METAL .. "Vertical2x", 512, 32, 228, 0, 303, 32 },
	["ui-castingbar-background"] = { CAST, 512, 256, 216, 3, 428, 17, 1 },
	["ui-castingbar-frame"] = { CAST, 512, 256, 2, 33, 214, 45, 1 },
	["ui-castingbar-filling-standard"] = { CAST, 512, 256, 58, 149, 266, 159, 1 },
	["ui-castingbar-pip"] = { CAST, 512, 256, 1, 154, 7, 176, 1 },
	["QuestBG-Parchment"] = { METAL, 1, 1, 0, 0, 1, 1 },
}
C_Texture.GetAtlasInfo = function(atlas)
	local a = ATLAS[atlas]
	if not a then return nil end
	local half = a[8] or 2
	return { width = (a[6] - a[4]) / half, height = (a[7] - a[5]) / half, file = a[1], leftTexCoord = a[4] / a[2],
		rightTexCoord = a[6] / a[2], topTexCoord = a[5] / a[3], bottomTexCoord = a[7] / a[3] }
end
local function Put(tex, atlas)
	local a = C_Texture.GetAtlasInfo(atlas)
	tex:SetTexture(a.file)
	tex:SetTexCoord(a.leftTexCoord, a.rightTexCoord, a.topTexCoord, a.bottomTexCoord)
	tex:SetSize(a.width, a.height)
end
-- (Blizzard's PortraitFrameTemplate and ButtonFrameTemplateNoPortrait, NineSliceLayouts.lua.)
NineSliceUtil = { ApplyLayoutByName = function(frame, name)
	local function Corner(key, atlas, point, x, y)
		local t = frame:CreateTexture(nil, "OVERLAY")
		Put(t, atlas)
		t:SetPoint(point, frame, point, x, y)
		frame[key] = t
	end
	local left = name == "PortraitFrameTemplate" and -13 or -8
	Corner("TopLeftCorner", name == "PortraitFrameTemplate" and "UI-Frame-PortraitMetal-CornerTopLeft" or "UI-Frame-Metal-CornerTopLeft", "TOPLEFT", left, 16)
	Corner("TopRightCorner", "UI-Frame-Metal-CornerTopRight", "TOPRIGHT", 4, 16)
	Corner("BottomLeftCorner", "UI-Frame-Metal-CornerBottomLeft", "BOTTOMLEFT", left, -3)
	Corner("BottomRightCorner", "UI-Frame-Metal-CornerBottomRight", "BOTTOMRIGHT", 4, -3)
	local function Side(atlas, p1, r1, q1, p2, r2, q2)
		local t = frame:CreateTexture(nil, "OVERLAY")
		Put(t, atlas)
		t:SetPoint(p1, frame[r1], q1)
		t:SetPoint(p2, frame[r2], q2)
	end
	Side("_UI-Frame-Metal-EdgeTop", "TOPLEFT", "TopLeftCorner", "TOPRIGHT", "TOPRIGHT", "TopRightCorner", "TOPLEFT")
	Side("_UI-Frame-Metal-EdgeBottom", "BOTTOMLEFT", "BottomLeftCorner", "BOTTOMRIGHT", "BOTTOMRIGHT", "BottomRightCorner", "BOTTOMLEFT")
	Side("!UI-Frame-Metal-EdgeLeft", "TOPLEFT", "TopLeftCorner", "BOTTOMLEFT", "BOTTOMLEFT", "BottomLeftCorner", "TOPLEFT")
	Side("!UI-Frame-Metal-EdgeRight", "TOPRIGHT", "TopRightCorner", "BOTTOMRIGHT", "BOTTOMRIGHT", "BottomRightCorner", "TOPRIGHT")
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
		for _, case in ipairs(CASES) do if look == "quest" or not case.questOnly then
			F.Utf8Calls()
			local ok, shown, card = ShowCase(look, case)
			local item = { id = case.id, name = case.name, findings = {}, items = {} }
			if not ok then
				item.findings[1] = "ERROR " .. tostring(shown)
			elseif not (shown and card) then
				item.findings[1] = "no card (no emotes this client has)"
			else
				card:SetAlpha(1)
				ns.EmoteDrain(card, 1)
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
				local cl, cb, _, ch = card:GetRect()
				local function Spot(frame)
					local l, b, fw, fh = frame:GetRect()
					local k = frame:GetEffectiveScale() / card:GetEffectiveScale()
					return { x = Round(l * k - cl), y = Round(cb + ch - (b + fh) * k), w = Round(fw * k), h = Round(fh * k) }
				end
				item.buttons = {}
				for i = 1, 6 do
					for kind, list in pairs({ panel = card.buttons, word = card.words }) do
						if list[i] and list[i]:IsShown() then
							local spot = Spot(list[i])
							spot.kind = kind
							item.buttons[i] = spot
						end
					end
				end
				if card.close:IsShown() then item.close = Spot(card.close) end
				item.look = look
			end
			for _, note in ipairs(F.Utf8Calls()) do item.findings[#item.findings + 1] = "BAD utf8: " .. note end
			total = total + #item.findings
			entry.cases[#entry.cases + 1] = item
			if ns.HideEmoteCard then ns.HideEmoteCard() end
			end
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
