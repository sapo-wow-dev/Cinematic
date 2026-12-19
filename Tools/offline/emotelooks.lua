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

local OLD = { "classic2", "classic", "parchment", "bubble", "subtitle", "banner", "wheel" }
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
	Check("the default look is the new Classic", ns.DEFAULTS.emoteVisionLook == "classic2", ns.DEFAULTS.emoteVisionLook)
	local _, _, card = LayOut("classic2")
	-- (The stand-in keeps no backdrop: what the card hands to SetBackdrop is written down.)
	local info
	card.panel.SetBackdrop = function(_, given) info = given end
	LayOut("classic2")
	Check("classic2: the panel is the round art (or the gold dialog edge where that is out)", card.panel.emoteRound == true
		or (info and tostring(info.edgeFile):find("DialogBox-Gold-Border", 1, true) ~= nil))
	Check("classic2: the tray is shown", card and card.tray:IsShown())
	-- (A rim like the minimap's from the game's chipped gold box, 2026-12-19: outer band, white
	-- strip, inner band; off in every other look.)
	local function Worn()
		local n = 0
		for _, each in ipairs(card.panel.wornEdge or {}) do if each[1]:IsShown() then n = n + 1 end end
		return n
	end
	Check("classic2: the rim's 80 pieces shown", Worn() == 80, Worn())
	do
		-- (Lit from the top left: the outer band's top brighter than its bottom, the inner's the other way.)
		local function Tone(layerStart, side) return card.panel.wornEdge[layerStart + side][3][1] end
		Check("classic2: outer band light on top, dark at the bottom", Tone(0, 2) > Tone(0, 7))
		Check("classic2: inner band dark on top, light at the bottom", Tone(24, 2) < Tone(24, 7))
	end
	for _, other in ipairs({ "banner", "classic", "parchment" }) do
		LayOut(other)
		Check(other .. " after classic2: no worn border", Worn() == 0, Worn())
	end
	LayOut("classic2")
	Check("classic2 again: the worn border is back", Worn() == 80, Worn())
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
