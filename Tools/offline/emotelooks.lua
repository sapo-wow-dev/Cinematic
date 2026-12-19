-- Emote Vision's card looks (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/emotelooks.lua [forever|retail] < /dev/null
-- Every look laid out through the real Test card: no errors, each look's own
-- parts shown (the six game-art looks, 2026-12-18: their piece of art, the
-- frame over the face where it has one, the emotes on tabs or in a column),
-- the card the size its art says, and the old six unchanged by them: no art
-- shown. A client without a look's sheet shows Classic instead. PASS or FAIL.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
db.enabled, db.visions, db.emoteVision = true, true, true
-- (The page's own switches are not the question here: its Style tab on.)
ns.PageOn = function() return true end
ns.BumpSettings()

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local OLD = { "classic2", "classiciron", "classic", "parchment", "bubble", "subtitle", "banner", "wheel" }
-- (Each art look: the card's width it must have, and whether it has a frame over the face.)
local ART = {
	lootgold = { w = 303, framed = true }, lootsilver = { w = 307, framed = true }, recipe = { w = 309 },
	scroll = { w = 310, framed = true }, lootwin = { w = 189, column = true }, cosmetic = { w = 300 },
}

local function Shown(list)
	local n = 0
	for _, each in ipairs(list) do if each:IsShown() then n = n + 1 end end
	return n
end
-- (The stand-in has no geometry: the size the card was last given is written down.)
local function LayOut(look)
	db.emoteVisionLook = look
	ns.BumpSettings()
	local ok, err = pcall(ns.TestEmoteVision)
	local card = ns.EmoteVisionCard()
	if card and not card.sized then
		card.sized = true
		local set = card.SetSize
		card.SetSize = function(self, w, h) self.given = { w, h } return set(self, w, h) end
		ok, err = pcall(ns.TestEmoteVision)
	end
	return ok, err, card
end

for _, look in ipairs(OLD) do
	local ok, err, card = LayOut(look)
	Check(look .. ": lays out", ok and card ~= nil, err)
	if card then
		Check(look .. ": no game art shown", not card.art:IsShown() and not card.artFrame:IsShown())
	end
end
-- Classic (classic2): rounded, a tray, rounded emotes; the first Classic as it was (no tray, no pills).
do
	Check("the default look is the Quest window", ns.DEFAULTS.emoteVisionLook == "quest", ns.DEFAULTS.emoteVisionLook)
	local _, _, card = LayOut("classic2")
	-- (The stand-in keeps no backdrop: what the card hands to SetBackdrop is written down.)
	local info
	card.panel.SetBackdrop = function(_, given) info = given end
	LayOut("classic2")
	Check("classic2: the panel is the round art (or the gold dialog edge where that is out)", card.panel.emoteRound == true
		or (info and tostring(info.edgeFile):find("DialogBox-Gold-Border", 1, true) ~= nil))
	Check("classic2: the tray is shown", card and card.tray:IsShown())
	-- (2026-12-19, the user picked mock C: the chamfered metal box on the minimap border sheet, tinted
	-- bronze, one copy; off in every other look.)
	local function Worn()
		local n = 0
		for _, piece in ipairs(card.panel.wornEdge or {}) do if piece:IsShown() then n = n + 1 end end
		return n
	end
	Check("classic2: the rim's 8 pieces shown", Worn() == 8, Worn())
	do
		local worn = ns.EMOTE_WORN
		Check("classic2: the rim is the minimap sheet's box", worn.art.file:find("UI%-Minimap%-Border") ~= nil)
		Check("classic2: the rim is bronze", worn.color[1] > worn.color[2] and worn.color[2] > worn.color[3])
	end
	for _, other in ipairs({ "banner", "classic", "parchment" }) do
		LayOut(other)
		Check(other .. " after classic2: no worn border", Worn() == 0, Worn())
	end
	LayOut("classic2")
	Check("classic2 again: the worn border is back", Worn() == 8, Worn())
	-- (The weathered background: parchment on Classic, iron on Classic iron, none elsewhere.)
	local function Back()
		local n = 0
		for _, t in ipairs(card.panel.backPieces or {}) do if t:IsShown() then n = n + 1 end end
		return card.panel.backKind, n
	end
	-- (The stand-in lays nothing out: the card's panel given a size.)
	card.panel.GetWidth, card.panel.GetHeight = function() return 300 end, function() return 180 end
	for _, case in ipairs({ { "classic2", "parchment" }, { "classiciron", "iron" }, { "classic2", "parchment" } }) do
		LayOut(case[1])
		local kind, n = Back()
		Check(case[1] .. ": its background is " .. case[2] .. ", drawn", kind == case[2] and n >= 13, tostring(kind) .. " " .. n)
		Check(case[1] .. ": the worn border too", Worn() == 8, Worn())
	end
	for _, other in ipairs({ "classic", "parchment", "banner" }) do
		LayOut(other)
		local kind, n = Back()
		Check(other .. " after Classic: no background", kind == nil and n == 0, tostring(kind) .. " " .. n)
	end
	LayOut("classic2")
	-- (2026-12-18, the user: "use old game buttons": Classic's emotes are the game's own buttons again,
	-- in the tray; no word buttons.)
	local gameButtons = 0
	for _, button in ipairs(card and card.buttons or {}) do
		if button:IsShown() then gameButtons = gameButtons + 1 end
	end
	Check("classic2: every emote is the game's own button, no pills", gameButtons > 0 and Shown(card.words) == 0, gameButtons)
	-- The update that keeps existing players on the first Classic: where none is saved.
	local fake = { profiles = { Mine = { settings = {} }, Flat = {}, Picked = { settings = { emoteVisionLook = "banner" } } },
		profileBackups = { Mine = { { settings = {} } } }, deletedProfiles = { Gone = { backups = { { settings = {} } } } } }
	ns.EmoteLookOldForOld(fake)
	Check("update: live settings keep the first Classic", fake.emoteVisionLook == "classic", fake.emoteVisionLook)
	Check("update: a saved profile keeps it (settings, or the copy itself)",
		fake.profiles.Mine.settings.emoteVisionLook == "classic" and fake.profiles.Flat.emoteVisionLook == "classic")
	Check("update: a look they picked stays", fake.profiles.Picked.settings.emoteVisionLook == "banner")
	Check("update: backups and a deleted profile's keep it", fake.profileBackups.Mine[1].settings.emoteVisionLook == "classic"
		and fake.deletedProfiles.Gone.backups[1].settings.emoteVisionLook == "classic")
	local picked = { emoteVisionLook = "classic2" }
	ns.EmoteLookOldForOld(picked)
	Check("update: the new Classic, picked, stays", picked.emoteVisionLook == "classic2")
	local _, _, old = LayOut("classic")
	Check("classic (old): no tray", old and not old.tray:IsShown())
	Check("classic (old): the game's buttons, no pills", old and Shown(old.buttons) > 0 and Shown(old.words) == 0)
end
for look, want in pairs(ART) do
	local ok, err, card = LayOut(look)
	Check(look .. ": lays out", ok and card ~= nil, err)
	if card then
		local w, h = card.given and card.given[1], card.given and card.given[2]
		Check(look .. ": its art shown", card.art:IsShown())
		Check(look .. ": frame over the face " .. (want.framed and "shown" or "not shown"),
			card.artFrame:IsShown() == (want.framed or false))
		Check(look .. ": card as wide as its art (" .. want.w .. ")", w == want.w, w)
		Check(look .. ": card has a height", h and h > 40, h)
		Check(look .. ": its emotes shown", Shown(card.words) > 0 and Shown(card.buttons) == 0,
			Shown(card.words) .. " words, " .. Shown(card.buttons) .. " panel buttons")
		Check(look .. ": no ring round the face", not card.ring:IsShown())
		if want.column then
			local x1, x2 = nil, nil
			for _, word in ipairs(card.words) do
				if word:IsShown() then
					local _, _, _, x = word:GetPoint(1)
					x1, x2 = x1 or x, x
				end
			end
			Check(look .. ": emotes in one column", x1 == x2, tostring(x1) .. " " .. tostring(x2))
		end
	end
	-- (A look after an old one, and an old one after it: nothing left over.)
	local _, _, again = LayOut("classic")
	Check(look .. ": then Classic shows no art", again and not again.art:IsShown() and not again.artFrame:IsShown())
end

-- The trays' worn rim and grain, and the toast looks' parchment emotes (2026-12-19, the user:
-- "too clean"; mock B's tray with E's buttons).
do
	local function Sized(frame, w, h)
		frame.GetWidth, frame.GetHeight = function() return w end, function() return h end
	end
	local function Kind(frame)
		local n = 0
		for _, t in ipairs(frame.backPieces or {}) do if t:IsShown() then n = n + 1 end end
		return frame.backKind, n
	end
	local function Rim(frame)
		local n = 0
		for _, piece in ipairs(frame.wornEdge or {}) do if piece:IsShown() then n = n + 1 end end
		return n
	end
	local _, _, card = LayOut("scroll")
	Sized(card.tray, 290, 48)
	for _, word in ipairs(card.words) do Sized(word.pill, 100, 22) end
	for _, case in ipairs({ { "classic2", "tray" }, { "classiciron", "trayIron" }, { "lootgold", "trayLoot", "buttonLoot" },
		{ "lootsilver", "traySilver", "buttonSilver" }, { "recipe", "trayRecipe", "buttonRecipe" },
		{ "scroll", "trayScroll", "buttonScroll" }, { "cosmetic", "trayPurple", "buttonPurple" }, { "banner" },
		{ "lootwin" }, { "parchment" }, { "scroll", "trayScroll", "buttonScroll" } }) do
		local look, tray, button = case[1], case[2], case[3]
		LayOut(look)
		local kind, n = Kind(card.tray)
		if tray then
			Check(look .. ": tray grain " .. tray .. ", worn rim", kind == tray and n >= 9 and Rim(card.tray) == 8,
				tostring(kind) .. " " .. n .. ", rim " .. Rim(card.tray))
		else
			Check(look .. ": no tray shown", not card.tray:IsShown())
		end
		local pills, good = 0, 0
		for _, word in ipairs(card.words) do
			if word:IsShown() and word.pill:IsShown() then
				pills = pills + 1
				local k, pieces = Kind(word.pill)
				if k == button and (button and pieces >= 9 or not button and pieces == 0) then good = good + 1 end
			end
		end
		Check(look .. ": its rounded emotes " .. (button or "plain"), good == pills and (not button or pills > 0),
			good .. " of " .. pills)
	end
	-- (Each toast's tray in its card's color, and Item received's rim silver: one brown under
	-- all four "still dont match color wise", the user, 2026-12-19.)
	local function Watch(pieces)
		for _, t in ipairs(pieces) do
			t.SetVertexColor = function(self, r, g, b) self.rgb = ("%.2f %.2f %.2f"):format(r, g, b) end
		end
	end
	Watch(card.tray.wornEdge)
	Watch(card.tray.backPieces)
	for _, case in ipairs({ { "lootgold", "0.26 0.27 0.30" }, { "lootsilver", "0.25 0.28 0.39", "0.82 0.84 0.89" },
		{ "recipe", "0.85 0.55 0.33" }, { "scroll", "0.98 0.79 0.33" } }) do
		LayOut(case[1])
		local grain, rim = card.tray.backPieces[1].rgb, card.tray.wornEdge[1].rgb
		Check(case[1] .. ": tray grain in its card's color", grain == case[2], tostring(grain))
		if case[3] then
			Check(case[1] .. ": a silver rim", rim == case[3], tostring(rim))
		else
			Check(case[1] .. ": the rim stays off silver", rim ~= nil and rim ~= "0.82 0.84 0.89", tostring(rim))
		end
	end
end

-- The Quest window (2026-12-19): the game's quest window at a card's size.
do
	-- (The stand-in has neither the atlases nor the frame layouts: without them, Classic.)
	local slices = _G.NineSliceUtil
	local _, _, card = LayOut("quest")
	Check("quest: a client without the art shows Classic", card and card.quest == nil and card.tray:IsShown())
	C_Texture = C_Texture or {} -- luacheck: ignore 111 112 121 122 142 143
	local was = C_Texture.GetAtlasInfo -- luacheck: ignore 113 143
	C_Texture.GetAtlasInfo = function() -- luacheck: ignore 112 122 142
		return { width = 299, height = 407, file = 1, leftTexCoord = 0.001, rightTexCoord = 0.293,
			topTexCoord = 0.001, bottomTexCoord = 0.398 }
	end
	local layouts = {}
	_G.NineSliceUtil = { ApplyLayoutByName = function(frame, name)
		layouts[#layouts + 1] = name
		for _, part in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner" }) do
			frame[part] = frame:CreateTexture()
		end
	end }
	local ok, err
	ok, err, card = LayOut("quest")
	Check("quest: lays out", ok and card and card.quest ~= nil, err)
	if card and card.quest then
		Check("quest: its frame shown, the tray in it, no card rim", card.quest:IsShown() and card.tray:IsShown()
			and not card.panel:IsShown())
		Check("quest: the tray's warm stone", card.tray.backKind == "trayQuest" or not ns.EmoteArtOk(ns.EMOTE_WORN),
			card.tray.backKind)
		Check("quest: 9 pieces of parchment", #card.quest.paper == 9, #card.quest.paper)
		Check("quest: the portrait frame", layouts[1] == "PortraitFrameTemplate", layouts[1])
		Check("quest: the line capitalized", (card.line:GetText() or ""):match("^%l") == nil, card.line:GetText())
		Check("quest: no class ring over the frame's own", not card.ring:IsShown())
		Check("quest: the game's buttons", Shown(card.buttons) > 0 and Shown(card.words) == 0)
		Check("quest: 300 wide", card.given and card.given[1] == 300, card.given and card.given[1])
		db.emoteVisionPortrait = false
		LayOut("quest")
		Check("quest, no portrait: the other frame", layouts[2] == "ButtonFrameTemplateNoPortrait"
			and card.quest.edges[false]:IsShown() and not card.quest.edges[true]:IsShown(), layouts[2])
		db.emoteVisionPortrait = true
		LayOut("quest")
		Check("quest: each frame made once", #layouts == 2, #layouts)
		LayOut("classic2")
		Check("quest then Classic: the quest frame put away", not card.quest:IsShown() and card.tray:IsShown())
	end
	C_Texture.GetAtlasInfo, _G.NineSliceUtil = was, slices -- luacheck: ignore 112 122 142
end

-- The timer as a slim cast bar (2026-12-19): the looks with a tray, in the card's color.
do
	C_Texture = C_Texture or {} -- luacheck: ignore 111 112 121 122 142 143
	local was = C_Texture.GetAtlasInfo -- luacheck: ignore 113 143
	-- (The stand-in keeps no size: what the bar is last given is written down.)
	local given = {}
	local function Timer(look)
		local _, _, card = LayOut(look)
		local bar = card.bar
		if not bar.written then
			bar.written = true
			bar.SetHeight = function(_, h) given.h = h end
			bar.SetWidth = function(_, w) given.w = w end
			bar.SetTexCoord = function(_, _, right) given.right = right end
		end
		local ok, err
		ok, err, card = LayOut(look)
		return ok and card, err
	end
	-- (A client without the atlases: the thin line, as before.)
	ns.EMOTE_CAST.info = nil
	C_Texture.GetAtlasInfo = function() end -- luacheck: ignore 112 122 142
	local card = Timer("lootgold")
	Check("no cast bar art: the thin line", card and given.h == 2 and not (card.castBack and card.castBack:IsShown()), given.h)
	ns.EMOTE_CAST.info = nil
	C_Texture.GetAtlasInfo = function() -- luacheck: ignore 112 122 142
		return { width = 6, height = 22, file = 1, leftTexCoord = 0.2, rightTexCoord = 0.6, topTexCoord = 0.1, bottomTexCoord = 0.2 }
	end
	for _, look in ipairs({ "classic2", "classiciron", "quest", "lootgold", "lootsilver", "recipe", "scroll", "cosmetic" }) do
		card = Timer(look)
		Check(look .. ": a slim cast bar", card and given.h == 8 and card.castBack and card.castBack:IsShown()
			and card.castFrame:IsShown() and card.castPip:IsShown(), given.h)
		if card and card.castBack then
			ns.EmoteDrain(card, 1)
			local whole = given.w
			Check(look .. ": whole, the whole fill", math.abs(whole - card.barWidth) < 0.5 and math.abs(given.right - 0.6) < 0.001,
				tostring(whole) .. " " .. tostring(given.right))
			ns.EmoteDrain(card, 0.5)
			Check(look .. ": half gone, the fill cut at half", math.abs(given.w - whole / 2) < 0.5
				and math.abs(given.right - 0.4) < 0.001, tostring(given.w) .. " " .. tostring(given.right))
		end
	end
	for _, look in ipairs({ "classic", "parchment", "bubble", "subtitle", "banner", "lootwin" }) do
		card = Timer(look)
		Check(look .. ": keeps the thin line", card and given.h == 2
			and not (card.castBack and card.castBack:IsShown()), given.h)
	end
	ns.EMOTE_CAST.info = nil
	C_Texture.GetAtlasInfo = was -- luacheck: ignore 112 122 142
end

-- A client without the sheet: Classic.
-- luacheck: push ignore 111 112 121 122 142
local style = ns.EmoteArtOk and true
Check("a check for a look's sheet exists", style == true)
C_Texture = C_Texture or {}
local was = C_Texture.GetFileIDFromPath
C_Texture.GetFileIDFromPath = function() return nil end
-- (Asked once and kept: a fresh answer for the one under test.)
local bare = { art = { file = "Interface\\Nothing\\Here" } }
Check("no sheet on the client: not ok", ns.EmoteArtOk(bare) == false)
C_Texture.GetFileIDFromPath = function() return 12345 end
local there = { art = { file = "Interface\\LootFrame\\LootToast" } }
Check("sheet on the client: ok", ns.EmoteArtOk(there) == true)
C_Texture.GetFileIDFromPath = was
-- luacheck: pop

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
