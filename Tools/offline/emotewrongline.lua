-- Emotes the game words wrong in a language (ns.EMOTE_WRONG_LINE, offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/emotewrongline.lua [forever|retail] < /dev/null
-- A French player, 2026-12-21: /welcome says "you're welcome". For every entry
-- in the table (a new one is checked with no change here): in that language the
-- emote is no button on a card, not offered by Add an emote and has no row in
-- the card's settings list, and the saved list stays; in English all of it is
-- there. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 213
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local locale = "enUS"
_G.GetLocale = function() return locale end
C_Timer.After = function(_, fn) pcall(fn) end -- luacheck: ignore 122

-- The buttons the Join card is laid out with.
local laid
local Lay = ns.EmoteVisionLay
ns.EmoteVisionLay = function(moment, emotes)
	if moment.kind == "Join" then laid = table.concat(emotes, ",") end
	return Lay(moment, emotes)
end
local db = ns.GetDB()
db.emoteVision = true
local function Card()
	laid = nil
	ns.TestEmoteVision("Join")
	return laid
end

Check("English is in no entry", ns.EMOTE_WRONG_LINE.enUS == nil and ns.EMOTE_WRONG_LINE.enGB == nil)
Check("French Welcome is listed", ns.EMOTE_WRONG_LINE.frFR and ns.EMOTE_WRONG_LINE.frFR.WELCOME == true)

local key = "emoteVisionJoinEmotes"
for language, tokens in pairs(ns.EMOTE_WRONG_LINE) do
	for token in pairs(tokens) do
		local saved = token .. ",WAVE,HELLO"
		if token == "WAVE" or token == "HELLO" then saved = token .. ",BOW,SMILE" end
		local rest = saved:sub(#token + 2)
		db[key] = saved
		local at = language .. " " .. token .. ": "

		locale = "enUS"
		Check(at .. "English keeps the button", Card() == saved, laid)
		Check(at .. "English can use it", not ns.EmoteLineWrong(token))

		locale = language
		Check(at .. "no button on the card", Card() == rest, laid)
		Check(at .. "not in the card's emotes", table.concat(ns.EmoteVisionEmotes("Join"), ",") == rest,
			table.concat(ns.EmoteVisionEmotes("Join"), ","))
		Check(at .. "the saved list stays", db[key] == saved, db[key])

		-- (Alone on the card: Test falls back to the moment's default emotes,
		-- as for any emptied card, still without it.)
		db[key] = token
		local alone = Card()
		Check(at .. "alone on a card: still no button", not ("," .. tostring(alone) .. ","):find("," .. token .. ",", 1, true),
			alone)
		Check(at .. "alone on a card: none of its own", #ns.EmoteVisionEmotes("Join") == 0)
		db[key] = saved
	end
end

-- The page's Join view in French: no Welcome chip, the others there.
local Create = _G.CreateFrame
_G.CreateFrame = function(kind, ...)
	local frame = Create(kind, ...)
	if kind == "EditBox" then frame.GetText = function() return "" end end -- (the search: empty)
	return frame
end
db[key] = "WELCOME,WAVE,HELLO"
for _, language in ipairs({ "enUS", "frFR" }) do
	locale = language
	local french = language == "frFR"
	ns.MakeLazyPages("emotewrongline")
	ns.OpenOptions("Emote Vision")
	local P = ns.cardPages and ns.cardPages["Emote Vision"]
	Check(language .. ": the page is there", P ~= nil)
	if P then
		P.Go("moment", "Join")
		local on, offered = {}, false
		for _, item in ipairs(P.chips.items) do
			if item.on then on[#on + 1] = item.token end
			offered = offered or item.token == "WELCOME"
		end
		table.sort(on)
		Check(language .. (french and ": no Welcome chip" or ": a Welcome chip"), offered ~= french)
		Check(language .. ": the card's own chips gold", table.concat(on, ",") == (french and "HELLO,WAVE" or "HELLO,WAVE,WELCOME"),
			table.concat(on, ","))
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
