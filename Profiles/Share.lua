-- Sharing profiles: Export turns a profile into a line of text to paste
-- anywhere (Discord, a forum, a whisper), and Import turns that text back
-- into a new profile of your own.
--
-- The text is "CINE2:" and then the profile written out by Write below, with
-- a checksum on the end, packed (Deflate) and in base64 (letters, digits, +
-- and /), so chat and Discord can't mangle it and a bit missing from a copy
-- is caught. "CINE1:" is the same unpacked: older versions wrote it, and
-- still read only it. It's read back by Read, never run as code, and only
-- settings this version has, of the right kind, are kept (Profiles.lua's
-- ns.KnownProfileSetting): one from a newer version loads all but its new
-- settings. The number is the format; a later one asks for an update instead.
--
-- What's in it: the profile's name, its description, who shared it, the
-- version, and its settings that differ from the defaults (ns.ProfileForSharing),
-- and the theme of yours it's on, if it is (StyleThemes.lua's share text: your
-- themes are the account's, not a profile's). Like a profile, not the frames
-- you added or the zone and time tints.

local _, ns = ...
local L = ns.L

local FORMAT = 2 -- (the newest read: 1 is base64, 2 the same packed, ns.ExportProfile below)
local PACKED_FORMAT = 2
local MAX_NAME = 32 -- (as the New profile box)
local MAX_NOTE = 200

local GetMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local floor = math.floor

-- Base64 (sums rather than bit operations: the same in every client).
local CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local CHAR_VALUE = {}
for i = 1, #CHARS do CHAR_VALUE[CHARS:sub(i, i)] = i - 1 end

local function Char(n)
	return CHARS:sub(n + 1, n + 1)
end

local function Encode(data)
	local out = {}
	for i = 1, #data, 3 do
		local a, b, c = data:byte(i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		out[#out + 1] = Char(floor(n / 262144)) .. Char(floor(n / 4096) % 64)
			.. (b and Char(floor(n / 64) % 64) or "=") .. (c and Char(n % 64) or "=")
	end
	return table.concat(out)
end

-- Anything that isn't base64 (spaces, line breaks from a paste) is ignored.
local function Decode(text)
	text = text:gsub("[^%w%+/]", "")
	local out = {}
	for i = 1, #text, 4 do
		local group = text:sub(i, i + 3)
		local n, count = 0, #group
		for j = 1, 4 do
			n = n * 64 + (CHAR_VALUE[group:sub(j, j)] or 0)
		end
		local a, b, c = floor(n / 65536), floor(n / 256) % 256, n % 256
		if count == 4 then
			out[#out + 1] = string.char(a, b, c)
		elseif count == 3 then
			out[#out + 1] = string.char(a, b)
		elseif count == 2 then
			out[#out + 1] = string.char(a)
		end
	end
	return table.concat(out)
end

-- Adler-32, as 8 hex digits: catches a copy that's lost or changed a bit.
local function Checksum(data)
	local a, b = 1, 0
	for i = 1, #data do
		a = (a + data:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return ("%04x%04x"):format(b, a) -- (in halves: %x can't take 32 bits everywhere)
end

-- Writing a value out: T / F, n<number>; , s<length>:<text>, or { key value ... }.
local function Writable(value)
	local kind = type(value)
	if kind == "number" then
		return value == value and value ~= math.huge and value ~= -math.huge
	end
	return kind == "boolean" or kind == "string" or kind == "table"
end

local function Write(value, out)
	local kind = type(value)
	if kind == "boolean" then
		out[#out + 1] = value and "T" or "F"
	elseif kind == "number" then
		local text = ("%.14g"):format(value)
		if tonumber(text) ~= value then text = ("%.17g"):format(value) end
		out[#out + 1] = "n" .. text .. ";"
	elseif kind == "string" then
		out[#out + 1] = "s" .. #value .. ":" .. value
	else
		-- (Keys in order, so the same profile always gives the same text.)
		local keys = {}
		for k, v in pairs(value) do
			local keyKind = type(k)
			if (keyKind == "string" or keyKind == "number") and Writable(k) and Writable(v) then
				keys[#keys + 1] = k
			end
		end
		table.sort(keys, function(x, y)
			if type(x) ~= type(y) then return type(x) == "number" end
			return x < y
		end)
		out[#out + 1] = "{"
		for _, k in ipairs(keys) do
			Write(k, out)
			Write(value[k], out)
		end
		out[#out + 1] = "}"
	end
end

-- Reading one back from pos: the value and where the next one starts.
-- Errors on anything else (Read catches it).
local MAX_DEPTH = 24 -- (tables inside tables: a camera script's groups take two each)
local function ReadValue(text, pos, depth)
	local tag = text:sub(pos, pos)
	if tag == "T" then
		return true, pos + 1
	elseif tag == "F" then
		return false, pos + 1
	elseif tag == "n" then
		local digits, after = text:match("^([%d%.eE%+%-]+);()", pos + 1)
		local number = tonumber(digits)
		-- (Never written out, as Writable has it: an infinite one is a broken string.)
		if not number or not Writable(number) then error("number") end
		return number, after
	elseif tag == "s" then
		local length, start = text:match("^(%d+):()", pos + 1)
		length = tonumber(length)
		if not length or start + length - 1 > #text then error("string") end
		return text:sub(start, start + length - 1), start + length
	elseif tag == "{" and depth < MAX_DEPTH then
		local result = {}
		pos = pos + 1
		while text:sub(pos, pos) ~= "}" do
			local key, value
			key, pos = ReadValue(text, pos, depth + 1)
			if type(key) ~= "string" and type(key) ~= "number" then error("key") end
			value, pos = ReadValue(text, pos, depth + 1)
			result[key] = value
		end
		return result, pos + 1
	end
	error("value")
end

local function Read(text)
	local ok, value, after = pcall(ReadValue, text, 1, 0)
	if ok and after == #text + 1 then return value end
end

local function Version()
	return GetMetadata and GetMetadata("Cinematic", "Version") or "?"
end

-- No | in names or descriptions from a string: it would turn into colours or icons.
local function Clean(text, max)
	if type(text) ~= "string" then return nil end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|", ""):gsub("%c", " "):match("^%s*(.-)%s*$")
	if #text > max then
		-- (Cut at a whole letter: a UTF-8 one is several bytes.)
		text = ns.Utf8Cut(text, max)
	end
	return text ~= "" and text or nil
end

-- The short form (format 2): the same text and checksum, packed with the
-- game's own Deflate and base64 (C_EncodingUtil, as the Cooldown Manager's
-- share strings are), about a third as long: a Cinema profile 18638 letters
-- as format 1, about 5700 packed. Without C_EncodingUtil, format 1 as before.
-- (A player's code through Steam chat came out cut at 5000 letters, 2026-12-08.)
local DEFLATE = Enum and Enum.CompressionMethod and Enum.CompressionMethod.Deflate or 0
local SMALLEST = Enum and Enum.CompressionLevel and Enum.CompressionLevel.OptimizeForSize or 2
local MAX_PACKED = 65536 -- (letters of a pasted short code read at most: a bigger one isn't ours, and unpacking it could stall)

local function CanPack()
	local Codec = C_EncodingUtil -- (read here, not at load: one global read per export or paste)
	return Codec and Codec.CompressString and Codec.DecompressString and Codec.EncodeBase64 and Codec.DecodeBase64
		and true or false
end
ns.CanPackShared = CanPack

local function Pack(payload)
	local Codec = C_EncodingUtil
	local ok, packed = pcall(Codec.CompressString, payload, DEFLATE, SMALLEST)
	if not ok or type(packed) ~= "string" then return nil end
	local okEncode, text = pcall(Codec.EncodeBase64, packed)
	return okEncode and type(text) == "string" and text or nil
end

-- The payload of a short code, or nil if it doesn't unpack.
local function Unpack(text)
	if #text > MAX_PACKED then return nil end
	local Codec = C_EncodingUtil
	local ok, packed = pcall(Codec.DecodeBase64, text)
	if not ok or type(packed) ~= "string" then return nil end
	local okInflate, payload = pcall(Codec.DecompressString, packed, DEFLATE)
	return okInflate and type(payload) == "string" and payload or nil
end

function ns.ExportProfile(name, longForm)
	local data = {
		format = 1, -- (the written text's: the same in both forms; nothing reads it)
		version = Version(),
		name = ns.IsBuiltinProfile(name) and ns.ProfileLabel(name) or name,
		note = not ns.IsBuiltinProfile(name) and ns.ProfileNote(name) or nil,
		icon = ns.ProfileIcon(name),
		from = UnitName("player"),
		settings = ns.ProfileForSharing(name),
		-- (Its rules' npc means a targeted NPC: one without this is from
		-- before, its npc meaning interacting. ReadSharedProfile, below.)
		npcWord = "target",
		-- (Left out against the defaults of 2026-12-09 on: Smart Style's rows,
		-- the Icons tab's, the Discovered and Zone cards. One without this is
		-- from before: ReadSharedProfile, below, gives it the old ones.)
		-- (20261210: the Style hub's Interface pages Off to start. One from
		-- before left them out as on: ns.StyleGameOffForImport. And Vertical
		-- offset 25%: one from before left it out at 0, ns.ShoulderHeightOldForImport.
		-- And every Cards page row on: one from before left them out as off,
		-- ns.CardsOnForImport. 20261211: New zone on too, the same way.
		-- 20261212: Roll Vision's Popup location Right: one from before left it
		-- out as Under, ns.RollPlaceOld. 20261213: the chat camera's two scenes
		-- on: one from before left them out as off, ns.ChatScenesOffForImport.
		-- 20261214: names show with the Nameplates page off: one from before
		-- with Nameplates off had none, ns.NamesAloneOffForImport.
		-- 20261215: the Shoulder Cam's Frames follow you off: one from before
		-- left it out as on, ns.FollowHudKeepForImport. 20261216: on again: one
		-- from v2.1.56 left it out as off, ns.FollowHudOffForImport.
		-- 20261217: Respect Blizzard setting on for everyone: a code from before
		-- has none, so it reads on; nothing to change on import.
		-- 20261218: your target's name up always in every profile: one from
		-- before left it out as off, ns.TargetNameOffForImport.
		-- 20261219: friendly plates in dungeons and raids Hidden to start with:
		-- one from before left them out as Target, ns.PlateInstanceTargetForImport.
		-- 20261220: the Letterbox Off to start with: one from before left it
		-- out as on, ns.LetterboxOnForImport.
		-- 20261221: the Cameras and Visions headings on CineMode to start with: one from
		-- before left their ticks out as on, ns.HeadersOnForImport.
		-- 20261222: the boat cards on: one from before had none, so off,
		-- ns.CardsOnForImport. 20261224: Wheel Zoom's Medium and Far stops 10 and
		-- 15 yd: one from before left them out as 12 and 22, ns.WheelStopsOldForImport.)
		-- (20261225: overlapping Smart rules combine: one from before left First one wins out.
		-- And Teleport Vision has the tele camera, ns.TeleportPageFromScene.)
		-- (20261226: names start on the Game theme: one from before left following the main theme out,
		-- ns.NameThemeMainForImport. And the flight's progress line is up the whole way, ns.FlightLineEdgesOldForImport.
		-- And four more service NPC kinds are ticked, ns.ServiceKindsOldForImport.
		-- 20261227: a unit frame's or cast bar's own look is only what was changed on it, ns.OwnLooksForImport.
		-- 20261228: Letterbox and Weather are one page each: ns.EffectPagesForImport.
		-- 20261229: Personal Resources' Style dresses a druid's second mana bar: ns.PersonalFormForImport.
		-- 20261230: Combat Text and Text on You are one page each: ns.CombatTextPagesForImport.
		-- 20261231: Range Vision is one page, one spell for all of it: ns.RangePageForImport.
		-- 20270101: Damage Vision has new types, and its look on its own page: ns.DamageTypesForImport.)
		-- (20270102: Death Vision's page holds its camera, ns.DeathPageFromScene.)
		-- (20270103: a raid frame group's own look is only what was changed on it, ns.RaidLooksForImport.)
		-- (20270104: Emote Vision is one page, its tabs' switches gone, ns.EmotePageForImport.)
		-- (20270105: Combat Text has no "Your damage" of its own, ns.CombatTextDamageForImport.)
		-- (20270106: Quest Vision is one page and starts with its marks on, ns.QuestPageForImport.)
		-- (20270107: Personal Resources' mana bar has its own gradient, ns.PersonalGradForImport.)
		-- (20270108: Roll Vision is one page, its tabs' switches gone, ns.RollGroupSwitchesToOff.)
		-- (20270109: Range and Craft Vision can be held to CineMode, ns.RangeCraftCineForImport.)
		-- (20270110: the Shoulder Cam is one page, its tabs' switches gone, ns.ShoulderPageForImport.)
		-- (20270111: Enable Style is over the game's own frames only, ns.StyleOwnLooksForImport.)
		-- (20270112: CineMode's settings are one card, your own rule beside the switches, ns.CinePageForImport.)
		-- (20270113: a theme reaches each part by a setting of its own, ns.StylePartsForImport.)
		-- (20270114: Turning and Mouse Look start off, Turning's two lines on, ns.ControlsStartForImport.)
		-- (20270115: the tint's three parts each have a switch and tick of their own, ns.TintPartsForImport.)
		-- (20270116: the Pet ability card, on for a new install, ns.PET_CARD_ON_NEW.)
		-- (20270117: Card Vision one page, no switch over a card's settings or its look.)
		-- (20270118: your mana counts beside another resource, on for a new install, ns.POWER_LINES_ON_NEW.)
		-- (20270119: a row per weather, ns.WeatherRowsForImport.)
		-- (20270120: Weather off, Audio on CineMode, the Glow's rule just "inn", ns.AtmosphereStartForImport.)
		-- (20270121: a finished objective top left and Vitality restored in the middle again, ns.CardSpotsKeepForImport.)
		-- (20270122: enemy nameplates at any distance, ns.EnemyDistanceForImport.)
		-- (20270123: Mouse Look's clicks are one pick, ns.MouseLookClicksForImport.)
		-- (20270124: enemy players' names on Always, ns.EnemyNamesForImport.)
		-- (20270125: Quality of Life's helpers each on their own, no switch over them, ns.QolPageForImport.)
		-- (20270126: Dungeon cleared's banner says the dungeon's name, ns.ClearedWordsForImport.)
		-- (20270127: Range Vision's icons under you centered as a row, ns.RangeRowKeepForImport.)
		-- (20270128: enemies at any distance are Enemy players and Hostile NPCs on Always, ns.NearbyForImport.)
		-- (20270129: Buff running out's least length and own lists, ns.BuffEndingKeepForImport.)
		-- (20270130: rules' enemy, friendly and target count in fights too, ns.TargetWordsForImport.)
		-- (20270131: rules' words each one condition, ns.OneConditionForImport.)
		-- (20270201: Emote Vision's Someone nearby levels up, on for a new install, ns.NEAR_LEVEL_ON_NEW.)
		-- (20270202: the Shoulder Cam's Show in starts as "not indoors", ns.ShoulderRuleOldForImport.)
		defaultsSince = 20270202,
	}
	-- (A theme of yours is the account's, not the profile's: it goes along as
	-- a theme's own share text, added to theirs on import. Older versions skip it.)
	local theme = data.settings.styleTheme
	if type(theme) == "string" and theme:find("^u:") and ns.ExportMyStyleTheme then
		data.theme = ns.ExportMyStyleTheme(theme)
	end
	local out = {}
	Write(data, out)
	local body = table.concat(out)
	local payload = body .. Checksum(body)
	-- (longForm: format 1 on purpose, for the dev tests reading both.)
	local packed = not longForm and CanPack() and Pack(payload)
	if packed then return "CINE" .. PACKED_FORMAT .. ":" .. packed end
	return "CINE1:" .. Encode(payload)
end

-- What a pasted string holds: { name, note, icon, from, version, settings, count,
-- skipped }, or nil and why not ("empty", "newer", "unpack" or "broken").
-- Both forms read: format 1 (older versions, a client without C_EncodingUtil)
-- and the short format 2.
function ns.ReadSharedProfile(text)
	text = (text or ""):gsub("%s", "")
	if text == "" then return nil, "empty" end
	local format, encoded = text:match("CINE(%d+):(.*)")
	format = tonumber(format)
	if not format then return nil, "broken" end
	if format > FORMAT then return nil, "newer" end
	local payload
	if format == PACKED_FORMAT then
		if not CanPack() then return nil, "unpack" end
		payload = Unpack(encoded)
		if not payload then return nil, "broken" end
	else
		payload = Decode(encoded)
	end
	local body, sum = payload:sub(1, -9), payload:sub(-8)
	if #payload < 9 or Checksum(body) ~= sum then return nil, "broken" end
	local data = Read(body)
	if type(data) ~= "table" or type(data.settings) ~= "table" then return nil, "broken" end
	-- (Its icon: any of the game's, as a file path or ID: ns.CleanSharedIcon, below.)
	local icon = ns.CleanSharedIcon(data.icon)
	local settings, count, skipped = {}, 0, 0
	-- (One from before Heal Vision's Nameplates tab had its own switch: its old
	-- switch onto the tab, not skipped as unknown. Migrations.lua.)
	if ns.MoveHealVisionPlates then ns.MoveHealVisionPlates(data.settings) end
	-- (One from before the Cooldown Manager's grid: its numbered lines made
	-- scenes, not skipped as from a newer version. Release review, 2026-11-22.)
	if ns.MigrateCooldownLines then ns.MigrateCooldownLines(data.settings) end
	-- (One from before npc meant a targeted NPC: its npc is interacting.
	-- Migrations.lua. Release review, 2026-11-24.)
	if data.npcWord == nil and ns.NpcRuleToInteracting then ns.NpcRuleToInteracting(data.settings) end
	-- (One from before the XP and rep bars had a row each: the Reputation bar
	-- row as its Experience and reputation bars row was. Migrations.lua.)
	if ns.XpRepSplit then ns.XpRepSplit(data.settings) end
	-- (One from before the damaged gear figure had a row: its two switches as
	-- the row's rule. Migrations.lua's ns.DurabilityRowRule.)
	if ns.DurabilityRowRule then ns.DurabilityRowRule(data.settings) end
	-- (One from before Card Vision's Events tab lost its situation tabs: a tab
	-- off as its cards unticked, the tab's key gone, not skipped as unknown.
	-- Migrations.lua's ns.CardTabsToTicks. Release review, 2026-12-11.)
	if ns.CardTabsToTicks then ns.CardTabsToTicks(data.settings) end
	-- (One from before the error text had a row: Quality of Life's two boxes as
	-- the row and its page. Migrations.lua's ns.ErrorBoxesToRow.)
	if ns.ErrorBoxesToRow then ns.ErrorBoxesToRow(data.settings) end
	-- (One from v2.1.75 to v2.1.77: a resource's slider at 100% was saved as Always. Migrations.lua, B247.)
	if ns.LimitFullForImport then ns.LimitFullForImport(data.settings) end
	-- (One from before 2026-12-09's defaults: what it left out as equal to the
	-- old ones, those old ones, as saved profiles got them. Migrations.lua.
	-- The checkup 2026-12-09.)
	if data.defaultsSince == nil and ns.OldDefaultsForImport then ns.OldDefaultsForImport(data.settings) end
	-- (One from before 2026-12-10: the Interface Style pages it left out were on.)
	if (tonumber(data.defaultsSince) or 0) < 20261210 and ns.StyleGameOffForImport then
		ns.StyleGameOffForImport(data.settings)
	end
	-- (And its Vertical offset left out at 0, the default before 25%. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20261210 and ns.ShoulderHeightOldForImport then
		ns.ShoulderHeightOldForImport(data.settings)
	end
	-- (And the Cards page's rows it left out were off, before every row's on. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20261210 and ns.CardsOnForImport then
		ns.CardsOnForImport(data.settings)
	end
	-- (And New zone, on since 20261211: one from before left it out as off.)
	if (tonumber(data.defaultsSince) or 0) < 20261211 and ns.CardsOnForImport and ns.NEW_ZONE_ON_NEW then
		ns.CardsOnForImport(data.settings, ns.NEW_ZONE_ON_NEW)
	end
	-- (And the boat cards, on since 20261222: one from before had none.)
	if (tonumber(data.defaultsSince) or 0) < 20261222 and ns.CardsOnForImport and ns.BOAT_CARDS_ON_NEW then
		ns.CardsOnForImport(data.settings, ns.BOAT_CARDS_ON_NEW)
	end
	-- (And the Pet ability card, on since 20270116: one from before had none.)
	if (tonumber(data.defaultsSince) or 0) < 20270116 and ns.CardsOnForImport and ns.PET_CARD_ON_NEW then
		ns.CardsOnForImport(data.settings, ns.PET_CARD_ON_NEW)
	end
	-- (And your mana beside another resource, on since 20270118: one from before had none.)
	if (tonumber(data.defaultsSince) or 0) < 20270118 and ns.CardsOnForImport and ns.POWER_LINES_ON_NEW then
		ns.CardsOnForImport(data.settings, ns.POWER_LINES_ON_NEW)
	end
	-- (And the Gains card, on for a new install since 20261223: one from before had none, so off.
	-- Migrations.lua's GAINS_CARD_ON_NEW. No export of a released version has 20261223 or more.)
	if (tonumber(data.defaultsSince) or 0) < 20261223 and ns.CardsOnForImport and ns.GAINS_CARD_ON_NEW then
		ns.CardsOnForImport(data.settings, ns.GAINS_CARD_ON_NEW)
	end
	-- (And Roll Vision's Classic card, the default since 20261223: one from before had the plain one.)
	if (tonumber(data.defaultsSince) or 0) < 20261223 and data.settings.rollLook == nil then
		data.settings.rollLook = "plain"
	end
	-- (And Roll Vision's Popup location, Right since 20261212: one from before left it out as Under.)
	if (tonumber(data.defaultsSince) or 0) < 20261212 and ns.RollPlaceOld then ns.RollPlaceOld(data.settings) end
	-- (Under again since 20261223: one from between left Right out.)
	if (tonumber(data.defaultsSince) or 0) < 20261223 and data.settings.rollPlace == nil then
		data.settings.rollPlace = "right"
	end
	-- (And the chat camera's scenes, on since 20261213: one from before left them out as off.)
	if (tonumber(data.defaultsSince) or 0) < 20261213 and ns.ChatScenesOffForImport then
		ns.ChatScenesOffForImport(data.settings)
	end
	-- (And names with the Nameplates page off, since 20261214: one from before had none. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20261214 and ns.NamesAloneOffForImport then
		ns.NamesAloneOffForImport(data.settings)
	end
	-- (And Frames follow you, off in v2.1.56's, 20261215, only: one from before left it out as on.)
	if (tonumber(data.defaultsSince) or 0) < 20261215 and ns.FollowHudKeepForImport then
		ns.FollowHudKeepForImport(data.settings)
		-- (And its Text on You row, new since and ticked: theirs had none.)
		if ns.FollowTextKeepForImport then ns.FollowTextKeepForImport(data.settings) end
	elseif tonumber(data.defaultsSince) == 20261215 and ns.FollowHudOffForImport then
		ns.FollowHudOffForImport(data.settings)
	end
	if (tonumber(data.defaultsSince) or 0) < 20261218 and ns.TargetNameOffForImport then
		ns.TargetNameOffForImport(data.settings)
	end
	if (tonumber(data.defaultsSince) or 0) < 20261219 and ns.PlateInstanceTargetForImport then
		ns.PlateInstanceTargetForImport(data.settings)
	end
	if (tonumber(data.defaultsSince) or 0) < 20261220 and ns.LetterboxOnForImport then
		ns.LetterboxOnForImport(data.settings)
	end
	if (tonumber(data.defaultsSince) or 0) < 20261221 and ns.HeadersOnForImport then
		ns.HeadersOnForImport(data.settings)
	end
	-- (And Wheel Zoom's Medium and Far stops, 10 and 15 yd since 20261224: one from before left them out as 12 and 22.)
	if (tonumber(data.defaultsSince) or 0) < 20261224 and ns.WheelStopsOldForImport then
		ns.WheelStopsOldForImport(data.settings)
	end
	-- (And VITALITY RESTORED's Move up, a start of its own since 20261224: one from before followed its card type.)
	if (tonumber(data.defaultsSince) or 0) < 20261224 and data.settings.cardOffsetY_revived == nil then
		data.settings.cardOffsetY_revived = "default"
	end
	-- (And Smart's rules combining where they overlap, the start since 20261225: one from before had the
	-- first one take the plate.)
	if (tonumber(data.defaultsSince) or 0) < 20261225 and data.settings.plateSmartCombine == nil
		and ns.DEFAULTS.plateSmartCombine ~= nil then
		data.settings.plateSmartCombine = false
	end
	-- (And Teleport Vision's own camera, in place of the Departing scene.)
	if (tonumber(data.defaultsSince) or 0) < 20261225 and ns.TeleportPageFromScene then
		ns.TeleportPageFromScene(data.settings, ns.DEFAULTS, ns.ModuleWanted("visions"))
		ns.TeleportKeepColors(data.settings, ns.DEFAULTS)
	end
	-- (And names' theme, Game to start with since 20261226: one from before left out following the main theme's.)
	if (tonumber(data.defaultsSince) or 0) < 20261226 and ns.NameThemeMainForImport then
		ns.NameThemeMainForImport(data.settings)
	end
	-- (And the flight's progress line, up the whole way since 20261226: one from before left it out at 8 seconds.)
	if (tonumber(data.defaultsSince) or 0) < 20261226 and ns.FlightLineEdgesOldForImport then
		ns.FlightLineEdgesOldForImport(data.settings)
	end
	-- (And Names' Flight masters, Innkeepers, Bankers and Stable masters, ticked since 20261226: one from before left them out as off.)
	if (tonumber(data.defaultsSince) or 0) < 20261226 and ns.ServiceKindsOldForImport then
		ns.ServiceKindsOldForImport(data.settings)
	end
	-- (And a unit frame's or cast bar's own look, a whole copy before 20261227: what's the same as All's goes.)
	if (tonumber(data.defaultsSince) or 0) < 20261227 and ns.OwnLooksForImport and ns.ModuleLoaded("style") then
		ns.OwnLooksForImport(data.settings)
	end
	-- (And the Letterbox and Weather pages' looks and switches, as they showed before 20261228. After the older ones.)
	if (tonumber(data.defaultsSince) or 0) < 20261228 and ns.EffectPagesForImport then
		ns.EffectPagesForImport(data.settings)
	end
	-- (And a druid's second mana bar, the game's before 20261229.)
	if (tonumber(data.defaultsSince) or 0) < 20261229 and ns.PersonalFormForImport then
		ns.PersonalFormForImport(data.settings)
	end
	-- (And Combat Text's and Text on You's tabs' switches, gone since 20261230.)
	if (tonumber(data.defaultsSince) or 0) < 20261230 and ns.CombatTextPagesForImport and ns.ModuleLoaded("style") then
		ns.CombatTextPagesForImport(data.settings)
	end
	-- (And Range Vision's spells and its Look page's switches, one page since 20261231.)
	if (tonumber(data.defaultsSince) or 0) < 20261231 and ns.RangePageForImport and ns.ModuleLoaded("visions") then
		ns.RangePageForImport(data.settings)
	end
	-- (And one from before Damage Vision's new types: the type it had, as that looked. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270101 and ns.DamageTypesForImport then
		ns.DamageTypesForImport(data.settings)
	end
	-- (And one from before Death Vision's page had the death camera: the page on for it. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270102 and ns.DeathPageFromScene then
		ns.DeathPageFromScene(data.settings)
	end
	-- (And a raid frame group's own look, a whole copy before 20270103, as the unit frames' above.)
	if (tonumber(data.defaultsSince) or 0) < 20270103 and ns.RaidLooksForImport and ns.ModuleLoaded("style") then
		ns.RaidLooksForImport(data.settings)
	end
	-- (And Emote Vision's tabs turned off, one page since 20270104. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270104 and ns.EmotePageForImport then
		ns.EmotePageForImport(data.settings)
	end
	-- (And what was set on Combat Text's "Your damage", gone since 20270105. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270105 and ns.CombatTextDamageForImport then
		ns.CombatTextDamageForImport(data.settings)
	end
	-- (And one from before Quest Vision's one page: its marks and rows as they were. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270106 and ns.QuestPageForImport then
		ns.QuestPageForImport(data.settings)
	end
	-- (And the personal mana bar's gradient, the power bar's before 20270107. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270107 and ns.PersonalGradForImport then
		ns.PersonalGradForImport(data.settings)
	end
	-- (And Roll Vision's Party or Raid tab turned off, one page since 20270108. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270108 and ns.RollGroupSwitchesToOff then
		ns.RollGroupSwitchesToOff(data.settings)
	end
	-- (And Range and Craft Vision, on outside CineMode whatever the rest did before 20270109. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270109 and ns.RangeCraftCineForImport then
		ns.RangeCraftCineForImport(data.settings)
	end
	-- (And the Shoulder Cam's Cameras tab turned off, one page since 20270110. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270110 and ns.ShoulderPageForImport then
		ns.ShoulderPageForImport(data.settings)
	end
	-- (And Enable Style off, over names, Zones and the Visions too before 20270111. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270111 and ns.StyleOwnLooksForImport then
		ns.StyleOwnLooksForImport(data.settings)
	end
	-- (And CineMode's exit rule in the switches' place, and its tabs' switches, before 20270112. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270112 and ns.CinePageForImport then
		ns.CinePageForImport(data.settings)
	end
	-- (And the theme kept off several parts by one setting, before 20270113. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270113 and ns.StylePartsForImport then
		ns.StylePartsForImport(data.settings)
	end
	-- (And Turning and Mouse Look on, Turning's two lines off, left out as the start before 20270114. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270114 and ns.ControlsStartForImport then
		ns.ControlsStartForImport(data.settings)
	end
	-- (And the tint's parts all under Time of day's switch and tick, before 20270115. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270115 and ns.TintPartsForImport then
		ns.TintPartsForImport(data.settings)
	end
	-- (And a finished objective in the middle and Vitality restored higher, left out as the start before 20270121.
	-- Before Card Vision's below, which reads that start. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270121 and ns.CardSpotsKeepForImport then
		ns.CardSpotsKeepForImport(data.settings)
	end
	-- (And a card's Settings or Style tab off, one page since 20270117. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270117 and ns.CardPageForImport then
		ns.CardPageForImport(data.settings)
	end
	-- (And one color, Heavier weather and Shorter view for every weather, before 20270119. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270119 and ns.WeatherRowsForImport then
		ns.WeatherRowsForImport(data.settings)
	end
	-- (And Weather on, Audio outside CineMode and the Glow's "inn and indoors", before 20270120. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270120 and ns.AtmosphereStartForImport then
		ns.AtmosphereStartForImport(data.settings)
	end
	-- (And enemy nameplates within 30 yards, left out as the start before 20270122. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270122 and ns.EnemyDistanceForImport then
		ns.EnemyDistanceForImport(data.settings)
	end
	-- (And Mouse Look's Left-click what you point at, a switch before 20270123. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270123 and ns.MouseLookClicksForImport then
		ns.MouseLookClicksForImport(data.settings)
	end
	-- (And enemy players' names only while PvP flagged and in battlegrounds, left out as the start before 20270124. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270124 and ns.EnemyNamesForImport then
		ns.EnemyNamesForImport(data.settings)
	end
	-- (And Quality of Life's helpers under one switch, and the wheels each under its own, before 20270125. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270125 and ns.QolPageForImport then
		ns.QolPageForImport(data.settings)
	end
	-- (And Dungeon cleared's banner, VICTORY ACHIEVED before 20270126.)
	if (tonumber(data.defaultsSince) or 0) < 20270126 and ns.ClearedWordsForImport then
		ns.ClearedWordsForImport(data.settings)
	end
	-- (And Range Vision's icons under you, to the right of their spot before 20270127. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270127 and ns.RangeRowKeepForImport and ns.RANGE_ROW_CHOICE then
		ns.RangeRowKeepForImport(data.settings)
	end
	-- (And the nearby enemies' line on Always at any distance, before 20270128. After the distance's own, above. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270128 and ns.NearbyForImport then
		ns.NearbyForImport(data.settings)
	end
	-- (And Buff running out over any buff longer than a minute, before 20270129. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270129 and ns.BuffEndingKeepForImport then
		ns.BuffEndingKeepForImport(data.settings)
	end
	-- (And rules' enemy, friendly and target out of fights only, before 20270130. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270130 and ns.TargetWordsForImport then
		ns.TargetWordsForImport(data.settings)
	end
	-- (And rules' combat, boss, hostile, moving, city and autorun with more in them, before 20270131. Migrations.lua.)
	if (tonumber(data.defaultsSince) or 0) < 20270131 and ns.OneConditionForImport then
		ns.OneConditionForImport(data.settings)
	end
	-- (And Emote Vision's Someone nearby levels up, on since 20270201: one from before had none.)
	if (tonumber(data.defaultsSince) or 0) < 20270201 and ns.CardsOnForImport and ns.NEAR_LEVEL_ON_NEW then
		ns.CardsOnForImport(data.settings, ns.NEAR_LEVEL_ON_NEW)
	end
	-- (And the Shoulder Cam's start rule, "not indoors" since 20270202: one from before with none had the old one.)
	if (tonumber(data.defaultsSince) or 0) < 20270202 and ns.ShoulderRuleOldForImport then
		ns.ShoulderRuleOldForImport(data.settings)
	end
	-- (The Reload button and Hide combat text out of combat, gone since 2026-12-28: not a newer version's either. Migrations.lua.)
	if ns.HelpersGoneForImport then ns.HelpersGoneForImport(data.settings) end
	if ns.TalentLinkGoneForImport then ns.TalentLinkGoneForImport(data.settings) end -- (gone since 2026-12-31)
	data.settings.whySorted = nil -- (the /cine why window's Sort by status, gone since v2.1.75: not a newer version's, B220)
	for key, value in pairs(data.settings) do
		if ns.KnownProfileSetting(key, value) then
			settings[key] = value
			count = count + 1
		else
			skipped = skipped + 1
		end
	end
	-- (One from before the Cards page lost its Default style: that onto its cards.)
	if ns.SpreadCardBase then ns.SpreadCardBase(settings) end
	-- Their own theme, if it came along (added to yours on Import). Without it
	-- (an older version's export), a theme of theirs is one you haven't, or
	-- worse a different one of yours by the same number: the game's look instead.
	local theme
	if type(settings.styleTheme) == "string" and settings.styleTheme:find("^u:") then
		theme = type(data.theme) == "string" and ns.ReadSharedStyleTheme and ns.ReadSharedStyleTheme(data.theme) or nil
		if not theme then settings.styleTheme = nil end
	end
	-- (The theme Basic keeps for later never comes along: by its number it would be another one, yours.)
	if type(settings.styleBasicTheme) == "string" and settings.styleBasicTheme:find("^u:") then settings.styleBasicTheme = nil end
	return {
		theme = theme,
		name = Clean(data.name, MAX_NAME) or L["Shared profile"],
		note = Clean(data.note, MAX_NOTE),
		icon = icon,
		from = Clean(data.from, 48),
		version = Clean(data.version, 32),
		settings = settings, count = count, skipped = skipped,
	}
end

-- A name not taken yet: the shared one, or it with 2, 3... after.
local function FreeName(name)
	if not ns.FindProfile(name) then return name end
	for i = 2, 99 do
		local suffix = " " .. i
		local try = ns.Utf8Cut(name, MAX_NAME - #suffix) .. suffix
		if not ns.FindProfile(try) then return try end
	end
	return name
end

-- The window: Export shows the text to copy; Import takes it, says what's in
-- it and asks for a name.
local window

local function Trimmed(box)
	return (box:GetText() or ""):match("^%s*(.-)%s*$")
end

-- Import mode: what the pasted text holds, and whether Import can go ahead.
local function UpdateImport()
	local info, why = ns.ReadSharedProfile(window.box:GetText())
	window.info = info
	local name = Trimmed(window.nameBox)
	if not info then
		window.nameRow:Hide()
		window.status:SetText(why == "newer"
			and "|cffff8000" .. L["This profile needs a newer version of Cinematic. Update it, then try again."] .. "|r"
			or why == "broken"
			and "|cffff4040" .. L["That isn't a whole Cinematic profile. Copy all of it and paste it again."] .. "|r"
			or why == "unpack"
			and "|cffff4040" .. L["This version of the game can't unpack that profile code."] .. "|r"
			or L["Paste a profile someone shared with you (Ctrl+V)."])
		window.accept:Disable()
		return
	end
	if not window.nameRow:IsShown() or window.lastName ~= info.name then
		-- (A new paste: its own name, or one that's free.)
		window.lastName = info.name
		window.nameBox:SetText(FreeName(info.name))
		name = Trimmed(window.nameBox)
		window.nameRow:Show()
	end
	local lines = {}
	lines[1] = (info.from and L["%s, shared by %s: %d settings changed from the defaults."]:format(
		"|cffffd100" .. info.name .. "|r", info.from, info.count)
		or L["%s: %d settings changed from the defaults."]:format("|cffffd100" .. info.name .. "|r", info.count))
	if info.note then lines[#lines + 1] = "|cffbbbbbb" .. info.note .. "|r" end
	if info.theme then
		lines[#lines + 1] = L["Their theme %s comes with it, added to your themes."]:format("|cffffd100" .. info.theme.name .. "|r")
	end
	if info.skipped > 0 then
		lines[#lines + 1] = "|cffff8000" .. L["%d settings from a newer Cinematic (%s) will be skipped. " ..
			"Update Cinematic to get them all."]:format(info.skipped, info.version or "?") .. "|r"
	end
	local taken = name ~= "" and ns.FindProfile(name)
	if name == "" then
		lines[#lines + 1] = "|cffff4040" .. L["A profile needs a name."] .. "|r"
	elseif taken then
		lines[#lines + 1] = "|cffff4040" .. L["There's already a profile called %s."]:format(taken) .. "|r"
	end
	window.status:SetText(table.concat(lines, "\n"))
	window.accept:SetEnabled(name ~= "" and not taken)
end

local function Accept()
	local info, name = window.info, Trimmed(window.nameBox)
	if not info or name == "" or ns.FindProfile(name) then return end
	local note = info.note or (info.from and L["Shared by %s."]:format(info.from))
	if ns.ProfileSwitchBlocked() then return end -- (not a theme added for a profile a fight then refuses)
	if info.theme then
		-- (Yours already, or added; none free: the one it started from.)
		local key, why = ns.AddProfileStyleTheme(info.theme)
		if not key and why then ns.Print(why) end
		info.settings.styleTheme = key or info.theme.base
	end
	if ns.AddSharedProfile(name, info.settings, note, info.icon) then
		ns.Print(L["profile imported: %s"]:format(name))
		window:Hide()
	end
end

local function CreateWindow()
	window = CreateFrame("Frame", "CinematicShareWindow", UIParent, BackdropTemplateMixin and "BackdropTemplate")
	window:SetSize(560, 330)
	window:SetPoint("CENTER", 0, 40)
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	ns.SkinWindow(window) -- (the menu look: Skin.lua)
	tinsert(UISpecialFrames, "CinematicShareWindow") -- Escape closes it

	local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	window.title = title

	local close = ns.SkinClose(CreateFrame("Button", nil, window, "UIPanelCloseButton"))
	close:SetPoint("TOPRIGHT", -2, -2)
	ns.DockBeside(window, "profileShare")

	local hint = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	hint:SetPoint("RIGHT", window, "RIGHT", -16, 0)
	hint:SetJustifyH("LEFT")
	window.hint = hint

	-- The text: a box with a scroll bar, for a long line.
	local holder = CreateFrame("Frame", nil, window, BackdropTemplateMixin and "BackdropTemplate")
	holder:SetPoint("TOPLEFT", 14, -70)
	holder:SetPoint("RIGHT", window, "RIGHT", -14, 0)
	holder:SetHeight(120)
	holder:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	holder:SetBackdropColor(0, 0, 0, 0.6)
	ns.SkinWindow(holder, true)
	local scroll = ns.SkinScroll(CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate"))
	scroll:SetPoint("TOPLEFT", 8, -6)
	scroll:SetPoint("BOTTOMRIGHT", -28, 6)
	local box = CreateFrame("EditBox", nil, scroll)
	box:SetMultiLine(true)
	box:SetMaxLetters(0)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontNormal)
	box:SetWidth(490)
	box:SetScript("OnEscapePressed", function() window:Hide() end)
	box:SetScript("OnTextChanged", function(self, user)
		if window.mode == "export" then
			-- Read-only: any typing puts the text back.
			if user then
				self:SetText(window.text)
				self:HighlightText()
			end
		else
			UpdateImport()
		end
	end)
	-- Export: a click in it selects the lot again, so Ctrl+C never copies part of it.
	box:SetScript("OnMouseUp", function(self)
		if window.mode == "export" then self:HighlightText() end
	end)
	scroll:SetScrollChild(box)
	scroll:SetScript("OnSizeChanged", function(_, width) box:SetWidth(width) end)
	-- (Clicking anywhere in the box puts the cursor in it, not just on the text.)
	holder:EnableMouse(true)
	holder:SetScript("OnMouseDown", function() box:SetFocus() end)
	window.box = box

	local status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	status:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 2, -10)
	status:SetPoint("RIGHT", window, "RIGHT", -16, 0)
	status:SetJustifyH("LEFT")
	status:SetJustifyV("TOP")
	window.status = status

	-- Import's name for the new profile, and its button.
	local nameRow = CreateFrame("Frame", nil, window)
	nameRow:SetPoint("BOTTOMLEFT", 16, 14)
	nameRow:SetSize(400, 24)
	local nameLabel = nameRow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	nameLabel:SetPoint("LEFT", 0, 0)
	nameLabel:SetText(L["Save as:"])
	local nameBox = ns.SkinEditBox(CreateFrame("EditBox", nil, nameRow, "InputBoxTemplate"))
	nameBox:SetSize(220, 20)
	nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 12, 0)
	nameBox:SetAutoFocus(false)
	nameBox:SetMaxLetters(MAX_NAME)
	nameBox:SetScript("OnTextChanged", function(_, user)
		if user then UpdateImport() end
	end)
	nameBox:SetScript("OnEnterPressed", Accept)
	nameBox:SetScript("OnEscapePressed", function() window:Hide() end)
	window.nameRow, window.nameBox = nameRow, nameBox

	local accept = ns.PanelButton(window)
	accept:SetSize(110, 22)
	accept:SetPoint("BOTTOMRIGHT", -16, 14)
	accept:SetText(L["Import"])
	accept:SetScript("OnClick", Accept)
	window.accept = accept

	-- Export's: addons can't put text on the clipboard (the game keeps that
	-- for its own UI), so this selects it all, ready for Ctrl+C.
	local selectAll = ns.PanelButton(window)
	selectAll:SetSize(110, 22)
	selectAll:SetPoint("BOTTOMRIGHT", -16, 14)
	selectAll:SetText(L["Select all"])
	selectAll:SetScript("OnClick", function()
		box:SetFocus()
		box:HighlightText()
	end)
	window.selectAll = selectAll
end

-- Export: the profile as text, selected and ready to copy.
function ns.ShowExport(name)
	name = name or ns.ActiveProfile()
	-- (A built-in one too, with your changes: its settings go out against the
	-- defaults, so it imports as a profile of their own, named by its label.)
	if not window then CreateWindow() end
	window.mode = "export"
	window.text = ns.ExportProfile(name)
	window.title:SetText(L["Export profile: %s"]:format(ns.ProfileLabel(name)))
	window.hint:SetText(L["Press Ctrl+C to copy this, then paste it wherever your friends will see it. " ..
		"They add it with Import on their Cinematic Profiles page (or /cine import)."])
	window.status:SetText(L["It only has Cinematic settings: nothing about you or your character except its name. Like any " ..
		"profile, it leaves out frames you added and your zone and time tint colors."])
	window.nameRow:Hide()
	window.accept:Hide()
	window.selectAll:Show()
	window:Show()
	window.box:SetText(window.text)
	window.box:SetFocus()
	window.box:HighlightText()
end

-- Any read-only text to copy, export's way (/cine plates' report).
function ns.ShowReportText(title, hint, text)
	if not window then CreateWindow() end
	window.mode = "export"
	window.text = text
	window.title:SetText(title)
	window.hint:SetText(hint)
	window.status:SetText("")
	window.nameRow:Hide()
	window.accept:Hide()
	window.selectAll:Show()
	window:Show()
	window.box:SetText(text)
	window.box:SetFocus()
	window.box:HighlightText()
end

-- Import: an empty box to paste into.
function ns.ShowImport()
	if not window then CreateWindow() end
	window.mode = "import"
	window.info, window.lastName = nil, nil
	window.title:SetText(L["Import a profile"])
	window.hint:SetText(L["Paste in a profile someone shared, give it a name, and Import. " ..
		"It's added as a new profile and switched to; your own profiles stay as they are."])
	window.nameRow:Hide()
	window.accept:Show()
	window.selectAll:Hide()
	window:Show()
	window.box:SetText("")
	window.box:SetFocus()
	UpdateImport()
end

-- Sharing a wheel of your own (Wheels > Your wheels): the same kind of
-- text as a profile's, but "CINEW1:" (W for wheel) and holding the wheel's
-- name, icon and icons, each a label, icon and command. Read back as data,
-- like a profile; the Your wheels page shows every command before it's added.
local WHEEL_FORMAT = 1
local WHEEL_PREFIX = "CINEW" .. WHEEL_FORMAT .. ":"
local MAX_WHEEL_NAME = 40
local MAX_COMMAND = 1023 -- (a macro's text can't be longer)

function ns.ExportWheel(wheel)
	local slots = {}
	for _, slot in ipairs(wheel.slots or {}) do
		slots[#slots + 1] = { label = slot.label, icon = slot.icon, command = slot.command }
	end
	local data = { format = WHEEL_FORMAT, version = Version(), from = UnitName("player"), name = wheel.name,
		icon = wheel.icon, slots = slots }
	local out = {}
	Write(data, out)
	local body = table.concat(out)
	return WHEEL_PREFIX .. Encode(body .. Checksum(body))
end

-- An icon from a shared string (a profile's or a wheel's): a file path or
-- ID (no | in it, which would turn into an escape), else nil.
local function CleanIcon(icon)
	if type(icon) == "number" and icon > 0 and icon == floor(icon) then return icon end
	if type(icon) == "string" and #icon <= 200 and icon:match("^[%w_%-%.\\/ ]+$") then return icon end
end

ns.CleanSharedIcon = CleanIcon

-- What a pasted wheel holds: { name, icon, from, version, slots }, or nil
-- and why not ("empty", "newer", "profile" or "broken").
function ns.ReadSharedWheel(text)
	text = (text or ""):gsub("%s", "")
	if text == "" then return nil, "empty" end
	if text:match("^CINE%d+:") then return nil, "profile" end
	local format, encoded = text:match("^CINEW(%d+):(.*)")
	format = tonumber(format)
	if not format then return nil, "broken" end
	if format > WHEEL_FORMAT then return nil, "newer" end
	local payload = Decode(encoded)
	local body, sum = payload:sub(1, -9), payload:sub(-8)
	if #payload < 9 or Checksum(body) ~= sum then return nil, "broken" end
	local data = Read(body)
	if type(data) ~= "table" or type(data.slots) ~= "table" then return nil, "broken" end
	local slots = {}
	for i = 1, ns.CUSTOM_WHEEL_SLOTS or 12 do
		local slot = data.slots[i]
		if type(slot) == "table" then
			-- (Commands keep their lines; other control characters go.)
			local command = type(slot.command) == "string" and ns.Utf8Cut((slot.command:gsub("[%c]", function(c)
				return c == "\n" and c or ""
			end)), MAX_COMMAND) or ""
			slots[#slots + 1] = { label = Clean(slot.label, MAX_WHEEL_NAME) or "", icon = CleanIcon(slot.icon),
				command = command }
		end
	end
	return {
		name = Clean(data.name, MAX_WHEEL_NAME) or L["Shared wheel"],
		icon = CleanIcon(data.icon),
		from = Clean(data.from, 48),
		version = Clean(data.version, 32),
		slots = slots,
	}
end

-- Any other shared thing (a camera script, CameraScripts.lua): its table as
-- prefix + format + ":" and the same base64 with a checksum. Unpack gives
-- the table, or nil and why ("empty", "newer", "other" or "broken").
function ns.PackShared(prefix, format, data)
	local out = {}
	Write(data, out)
	local body = table.concat(out)
	return prefix .. format .. ":" .. Encode(body .. Checksum(body))
end
function ns.UnpackShared(prefix, format, text)
	text = (text or ""):gsub("%s", "")
	if text == "" then return nil, "empty" end
	local given, encoded = text:match("^" .. prefix .. "(%d+):(.*)")
	given = tonumber(given)
	if not given then return nil, "other" end
	if given > format then return nil, "newer" end
	local payload = Decode(encoded)
	local body, sum = payload:sub(1, -9), payload:sub(-8)
	if #payload < 9 or Checksum(body) ~= sum then return nil, "broken" end
	local data = Read(body)
	if type(data) ~= "table" then return nil, "broken" end
	return data
end
ns.CleanSharedText = Clean
