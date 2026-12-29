-- The Cards page's Zone and Subzone: the game's zone name, as you come into
-- a new zone (or subzone), drawn as a card in its place (Cards.lua fires and
-- draws it: its look is the page's); off, the game's own shows as it always
-- does.
--
-- The game's lines stay where they are, only see-through (the time of day's
-- and Last time's lines go by them: Tint.lua): its zone text frames are plain,
-- not secure, and their alpha is the game's to fade, so their text's is ours.

local _, ns = ...
local _, hooksecurefunc, C_Timer = ns.TimedFile("Visions/ZoneCard.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local DEFAULTS = ns.DEFAULTS

-- The Zone row (off: the game's own). On to start with since 2026-12-09, so
-- Card Vision on stands in for the game's zone text; off for players from
-- before it, Migrations.lua's discoverOnNewV1.
DEFAULTS.storyZoneCard = true
DEFAULTS.storyZoneSubzones = true     -- the Subzone row: a card as you come into a subzone, too
DEFAULTS.storyZoneTerritory = false   -- "Contested Territory" and such under it, as the game says
DEFAULTS.storyZoneGap = 10            -- seconds after a Zone or Subzone card before the next can come
DEFAULTS.storyZoneNotFlying = true    -- none on a flight path (the Flight departure and arrival cards say where)

local SEPARATOR = ns.DOT
-- The game's lines: zone, PvP status, arena/sanctuary note, subzone.
local LINES = { "ZoneTextString", "PVPInfoTextString", "PVPArenaTextString", "SubZoneTextString" }
-- Seconds a card waits for the game's "Discovered:" line, which the server
-- sends after the place's name: a place known to you, and one new to this
-- character (once each, so the Discovered card can have it alone). The
-- line has come 3.3 sec late (Forever, 2026-11-12), so a new place waits 5.
local KNOWN_WAIT, NEW_WAIT = 0.5, 5

-- (Cinematic stopped for the session, /cine stop or a safety stop: its
-- message says it put your UI back, so the game's zone text shows. Audit
-- 2026-12-11 finding 4.)
local function On() return ns.CardOn("zone") and not ns.IsSuspended() end
-- (Discovered's card playing for the place: the game's lines go for that
-- showing too, Zone's card on or not. Asked again as the game next shows.)
local discovered = false
-- (standing: the game's own lines back, for a showing no card can ever
-- take (no name to put on one). Not for a card the player kept away (the
-- Subzone row off, Not again within, Not on flights): none at all then, as
-- before bdb2e1d. Its "the game's lines when no card" put the game's own
-- zone text on every flight ("it is set to default", a player, 2026-11-23;
-- the user's call, fix card 2026-11-23-zone-card-hide-again.md).)
local standing = false
-- (Discovered's card on screen for the place: the game's go, even for a
-- showing whose Zone card was kept away here (standing).)
local function Hiding() return discovered or (not standing and On()) end
-- The game's territory lines ("Contested Territory", "Sanctuary") go with
-- the rest while a card plays, its Territory tick on or off: shown under or
-- over the card's own words otherwise (release review 2026-11-22). The
-- game's lines show only for a showing no card can take (standing, above).
local function Covers() return true end

-- A line's text, or "" (none, or one the game keeps secret).
local function Text(line)
	if not line then return "" end
	local ok, text = pcall(line.GetText, line)
	if not ok or (issecretvalue and issecretvalue(text)) or type(text) ~= "string" then return "" end
	return text
end
local function Shown(frame)
	return frame and ns.Flag(frame:IsShown()) and true or false
end

-- The game's lines see-through while the card's on (back as they were when
-- it's turned off, as they next show). The game recolors them as they show:
-- on Forever a color can carry the alpha, so it's kept clear after each.
-- Put back once, as we stop hiding them: not set to 1 each time the game
-- shows them, which brought them back over an addon hiding them itself
-- (DaylightUI's zone title, with our card standing aside, 2026-11-19).
local hooked, fading, hidden = {}, false, {}
local function Keep(line)
	if fading or not Hiding() or not hidden[line] then return end
	fading = true
	line:SetAlpha(0)
	fading = false
end
local function HideGame()
	local on = Hiding()
	for _, name in ipairs(LINES) do
		local line = _G[name]
		if line then
			if on and not hooked[line] then
				hooked[line] = true
				hooksecurefunc(line, "SetTextColor", Keep)
				hooksecurefunc(line, "SetVertexColor", Keep)
			end
			if on and Covers(name) then
				line:SetAlpha(0)
				hidden[line] = true
			elseif hidden[line] then
				line:SetAlpha(1)
				hidden[line] = nil
			end
		end
	end
end

-- A card { name, sub, meta }: a new zone's name, its subzone and territory
-- under it; or a subzone's name, the zone and territory under it. meta: over
-- the name (the time of day, at login). territory: nil, the game's.
function ns.ZoneCardText(zone, subzone, territory, newArea, meta)
	territory = territory or Text(PVPInfoTextString)
	local under = {}
	local name = zone
	if newArea then
		if subzone ~= "" and subzone ~= zone then under[#under + 1] = subzone end
	else
		name = subzone ~= "" and subzone or zone
		if zone ~= "" and zone ~= name then under[#under + 1] = zone end
	end
	if ns.db and ns.db.storyZoneTerritory and territory ~= "" then under[#under + 1] = territory end
	if name == "" then return nil end
	return { name = name, sub = table.concat(under, SEPARATOR), meta = meta }
end

-- The card, as Cards.lua plays it (Zone's, or Subzone's).
local last
local timeUntil = 0 -- (until then, the next new zone's card carries the time of day: a login's)
local function Play(card)
	last = card
	card.played = GetTime()
	ns.Cards.Fire(card.newArea and "zone" or "subzone", card)
end

-- The card for what the game showed, unless one came too soon before it.
-- True when the game's lines stay hidden: a card played, or the player's own
-- settings kept one away (none at all then, not the game's look).
local function Card(zone, subzone, newArea)
	local meta
	if newArea and GetTime() < timeUntil and ns.LoginTimeTitle then
		meta, timeUntil = ns.LoginTimeTitle(), 0 -- (with a holiday's name: Holidays.lua)
	end
	-- (On a flight path: none, the places flown over coming one after another.
	-- The Flight cards say where you're going: no game line either.)
	if ns.db.storyZoneNotFlying and ns.Flag(ns.OnTaxi()) then return true end
	-- (Passing through places quickly: none until the gap since the last's up,
	-- and no game line in its place: shown under a card still up they doubled
	-- the name, at Darrowmere Lake's border, 2026-11-23.)
	if last and GetTime() - last.played < (tonumber(ns.db.storyZoneGap) or 0) then return true end
	local card = ns.ZoneCardText(zone, subzone, nil, newArea, meta)
	if not card then return false end
	-- (Kept away here by its Show in row, or its look's letterbox bar with
	-- none up: off here, like off, the game's own name shows (the user,
	-- 2026-12-11, audit finding 4, card 2026-12-11-zone-card-refused.md).)
	local id = newArea and "zone" or "subzone"
	local why = ns.Cards.Refusal(id, card)
	if why then
		ns.Log("card", ("%s: no %s card here (%s): the game's own name"):format(card.name, id, tostring(why)))
		return false
	end
	card.newArea = newArea
	Play(card)
	return true
end
-- No card for this showing: the game's lines back. (Not while the last card
-- is still on screen, whatever kept a new one away: it covers them, or a
-- subzone's line with the Subzone row off showed over it, 2026-11-23.)
local function Uncover()
	if last and ns.Cards.Queue(last) == last then return end -- (in its own spot)
	standing = true
	HideGame()
end

-- What the game just showed (a frame later, so both its frames are set).
-- Stepping out of a subzone back into the zone, the game shows the zone's
-- name again (as the subzone line, or as the zone line once more): no card
-- for a zone you're already in.
local zoneShown, subShown, waiting = false, false, false
local lastZone -- (the zone the last Zone card was for)
-- The card waiting to see if Discovered's has the place, as { place, and
-- what its card shows }.
local holding
local function Hold(place, seconds, zone, subzone, newArea)
	local hold = { place = place, zone = zone, subzone = subzone, newArea = newArea }
	holding = hold
	C_Timer.After(seconds, function()
		if holding ~= hold then return end -- (you've moved on, or its line came)
		holding = nil
		if ns.DiscoverHasIt() then return end
		ns.Log("card", ("no Discovered line for %s after %.1f sec: its Zone card plays"):format(place, seconds))
		if not Card(zone, subzone, newArea) then Uncover() end
	end)
end
-- CardMoments.lua: the game's "Discovered:" line came for a place had before
-- (skipped: no Discovered card for it now). A card waiting on that line plays
-- now, not at its wait's end (2026-12-11, Dun Morogh: the line at 0.4 s, its
-- Zone card 5 s on; audit card 2026-12-11-zone-card-line-came.md).
function ns.ZoneCardLineCame(place)
	local hold = holding
	if not (hold and hold.place == place) then return end
	holding = nil
	ns.Log("card", ("Discovered line for %s, had before: its Zone card plays now"):format(place))
	if not Card(hold.zone, hold.subzone, hold.newArea) then Uncover() end
end
local Decide
local function Shows()
	waiting = false
	local newArea, sub = zoneShown, subShown
	zoneShown, subShown = false, false
	-- (A place new to you, Discovered's card on screen for it: none of the
	-- game's. Its card only waiting: the game's stay, Decide.)
	discovered = ns.DiscoverHasIt and ns.CardOn("discover") and ns.DiscoverHasIt() and ns.DiscoverShowing() or false
	HideGame()
	if not On() then return end
	if not Decide(newArea, sub) then Uncover() end
end
-- Whether a card's coming for this showing (played, waiting on Discovered's,
-- or Discovered's own).
function Decide(newArea, sub)
	-- (On with another addon's zone title about: what its Addon Conflicts row
	-- said, for the log. DaylightUI's and ours both played once, 2026-11-19.)
	for _, row in ipairs(ns.CONFLICTS or {}) do
		if row.key == "card:zone" then
			local pick, picked = ns.ConflictPick(row)
			ns.Log("card", ("Zone card on with %s about: its own %s, pick %s%s"):format(tostring(row.addon),
				ns.ConflictTheirsOn(row) and "on" or "off", pick, picked and "" or " (not picked)"))
		end
	end
	local zone = Text(ZoneTextString)
	local subzone = Shown(SubZoneTextFrame) and Text(SubZoneTextString) or ""
	if subzone == zone then subzone = "" end
	local place = subzone ~= "" and subzone or zone
	-- (The same name shown again keeps its wait going; any other ends it.)
	if holding and holding.place == place then return true end
	holding = nil
	if newArea and zone ~= "" and zone == lastZone then
		-- (The same zone's line again: a subzone's card if it's a new one.)
		ns.Log("card", ("%s shown again: the same zone, a subzone's card (no time of day)"):format(zone))
		newArea = false
		sub = subzone ~= ""
	end
	-- (Nothing new, or a subzone with the Subzone row off: no card, and no game line.)
	if not newArea and not (sub and subzone ~= "" and ns.CardOn("subzone")) then return true end
	if newArea then lastZone = zone end
	-- (A place new to you: Discovered's card in place of this one, so this
	-- one waits, as the game's "Discovered:" line comes after its name.)
	-- (Its card only waiting, behind a bigger card or another addon's title:
	-- no Zone card, the game's lines back. Audit 2026-12-11 finding 2.)
	if ns.DiscoverHasIt and ns.CardOn("discover") then
		if ns.DiscoverHasIt() then return ns.DiscoverShowing() end
		-- (The game's own count first, its Exploration achievements: not yet
		-- discovered, Discovered's card now; discovered, this one now.)
		local explored = ns.PlaceExplored(place)
		ns.Log("card", ("%s shown: game's explore count says %s"):format(place,
			explored == nil and "nothing (not in it)" or explored and "discovered" or "not discovered"))
		if explored == false then
			ns.PlaceIsNew(zone, place)
			if ns.DiscoverPlace(place, zone) then
				discovered = ns.DiscoverShowing()
				HideGame()
				return discovered
			end
		elseif explored then
			ns.PlaceIsNew(zone, place)
			return Card(zone, subzone, newArea)
		end
		local new = ns.PlaceIsNew(zone, place)
		-- (No card of its own can show here: the game's name now, not after
		-- the wait. Discovered's card, if its line comes, still hides it.)
		local id = newArea and "zone" or "subzone"
		local why = ns.Cards.Refusal(id)
		if why then
			ns.Log("card", ("%s shown: no %s card here (%s): the game's own name"):format(place, id, tostring(why)))
			return false
		end
		ns.Log("card", ("%s shown (%s): Zone card waits for a Discovered line"):format(place, new and "new here" or "known"))
		Hold(place, new and NEW_WAIT or KNOWN_WAIT, zone, subzone, newArea)
		return true
	end
	return Card(zone, subzone, newArea)
end
-- The Test button's login (Recap.lua's ns.RecapDemo): the zone you're in as
-- if you'd just come into it, so its card is a new zone's, with the time of
-- day over the name. In Stormwind, carded earlier, its replay was a
-- subzone's card with none, run qd592.
function ns.ZoneCardForget()
	lastZone = nil
end
local function Showing(frame)
	if frame == ZoneTextFrame then
		zoneShown = true
	elseif frame == SubZoneTextFrame then
		subShown = true
	else
		return
	end
	if not waiting then standing = false end -- (a new showing: a card may come for it)
	HideGame()
	if not waiting then
		waiting = true
		C_Timer.After(0, Shows)
	end
end
if FadingFrame_Show then
	hooksecurefunc("FadingFrame_Show", Showing)
else
	for _, frame in ipairs({ ZoneTextFrame, SubZoneTextFrame }) do
		ns.TimedHookScript("Visions/ZoneCard.lua", frame, "OnShow", Showing)
	end
end

-- CardMoments.lua, as Discovered's card plays: the game's zone text for the
-- place goes. (Its yellow "Discovered:" line is CardMoments.lua's line hook's
-- (Carded, Take): cleared only with no other line showing. A Clear here a
-- frame later wiped those too, "Inventory is full." with it: audit
-- 2026-12-11, card 2026-12-11-discover-keeps-lines.md.)
function ns.HideGameDiscovered()
	discovered = true
	HideGame()
end

-- Core.lua at login (and the Last time Test): the time of day goes on the
-- login's zone card, over its name, rather than under the game's. True if
-- it does (the card's on): the one just played gets it, or the next.
function ns.ZoneCardTime()
	if not On() then return false end
	if last and last.newArea and not last.timed and GetTime() - last.played < 2 and ns.LoginTimeTitle then
		last.meta, last.timed = ns.LoginTimeTitle(), true
		Play(last)
	else
		timeUntil = GetTime() + 10
	end
	return true
end

-- The Tests and previews: the zone you're in, as you'd come into it (sub:
-- the subzone you're in, as you'd come into that).
local function Sample(sub)
	local zone = GetRealZoneText and GetRealZoneText() or ""
	local subzone = GetSubZoneText and GetSubZoneText() or ""
	if zone == "" then zone = "Darkshore" end
	if sub and subzone == "" then subzone = "Auberdine" end
	local card = ns.ZoneCardText(zone, subzone, nil, not sub)
	if card then card.newArea = not sub end
	return card
end
ns.CardSamples = ns.CardSamples or {}
ns.CardSamples.zone = function() return Sample(false) end
ns.CardSamples.subzone = function() return Sample(true) end
end) -- (ns.Module "visions")
