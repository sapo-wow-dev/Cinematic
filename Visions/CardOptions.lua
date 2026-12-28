-- Each card's own settings on Card Vision's page (CardsPage.lua), as a table: when it comes, its lines, its words. What a
-- card has beside its look, Show in, In a fight and Sound, which every card's page has. Only data: nothing runs.
local _, ns = ...
ns.Module("visions", function()
-- { card (or { cards }), kind, setting, name, tip, ... }, in the order they're shown. English: the page puts them in your
-- language. kind: "switch"; "words" (an edit box); "slider" (min, max, step, format, off = "Off" at 0); "picks" (choices
-- side by side: { value, name, tip }); "list" (the same in a dropdown). when(db): the row is there only then.
local rows = {
	{ "combatIn", "words", "combatTextIn", "Words", "The words as you go into a fight; leave empty for none." },
	{ "combatPvp", "words", "combatTextPvp", "Words", "The words as you go into a fight against players; leave empty for none." },
	{ "combatOut", "words", "combatTextOut", "Words", "The words as you leave a fight; leave empty for none." },
	{ "combatOut", "slider", "combatMinFight", "Not after fights under", "No card after fights shorter than this. Set to 0 for every fight.",
		min = 0, max = 10, step = 1, fmt = "%d s" },

	{ "boss", "switch", "combatBossPull", "Boss pulled", "Shows the boss's name as its fight starts." },
	{ "boss", "switch", "combatBossTarget", "Boss targeted", "Shows the boss's name when you first target it." },
	{ "boss", "switch", "combatBossNear", "Boss nearby", "Shows the boss's name when you first get near it." },
	{ "boss", "switch", "combatBossSub", "Dungeon line", "Shows the dungeon or raid and its difficulty under the boss's name." },

	{ "zone", "switch", "storyZoneTerritory", "Territory", "Shows the zone's type under its name, such as Sanctuary." },
	{ "zone", "switch", "timeOfDayMessage", "Time of day at login", "Shows the time of day when you log in." },
	{ { "zone", "subzone" }, "slider", "storyZoneGap", "Not again within",
		"No new Zone or Subzone card for this long after one. Set to 0 to show one every time.", min = 0, max = 30, step = 1, fmt = "%d s" },
	{ "zone", "switch", "storyZoneNotFlying", "Not on flights", "No Zone or Subzone cards while on a flight path." },

	{ "login", "list", "storyRecapHeading", "Heading", "The opening words (on a card, over the zone name).", choices = {
		{ "lasttime", "Last time" }, { "previously", "Previously" }, { "previouslyon", "Previously, on %s", you = true },
		{ "sofar", "Your story so far" }, { "none", "None" } } },
	{ "login", "slider", "storyRecapDelay", "After", "How long after you log in it comes.", min = 0, max = 8, step = 0.5, fmt = "%.1f s" },
	{ "login", "switch", "storyRecapUnder", "Under the zone name", "Shows one line under the game's zone name instead of a card." },
	{ "login", "switch", "storyRecapZone", "Zone", "The zone you spent the most time in (on a card, its big name)." },
	{ "login", "switch", "storyRecapPlayed", "Time played", "How long the session was." },
	{ "login", "switch", "storyRecapQuests", "Quests done", "How many quests you turned in." },
	{ "login", "switch", "storyRecapLevel", "Level reached", "The level you reached, if you went up." },
	{ "login", "switch", "storyRecapBosses", "Bosses down", "How many dungeon or raid bosses you killed." },
	{ "login", "switch", "storyRecapDeaths", "Deaths", "How many times you died." },
	{ "login", "switch", "storyRecapGold", "Gold earned", "How much richer you came out, if you did." },
	{ "login", "switch", "storyRecapIcons", "Icons", "A little icon before each detail: a map, a watch, a quest mark, a " ..
		"skull, coins..." },

	{ "duel", "switch", "cardDuelAsk", "You challenge", "The other player's name as you challenge them to a duel." },
	{ "duel", "switch", "cardDuelAsked", "You're challenged", "The other player's name as they challenge you to a duel." },
	{ "duel", "switch", "cardDuelStart", "Duel starts", "Both names as the duel is accepted and its countdown starts." },
	{ "duel", "words", "duelTextStart", "Words as it starts", "The words under both names as the duel starts.",
		when = function(db) return db.cardDuelStart end },
	{ "duel", "switch", "cardDuelResult", "Result", "Whether you won or lost (or someone fled) as the duel ends." },
	{ "duel", "words", "duelTextWon", "Words if you win", "The big words as you win a duel.",
		when = function(db) return db.cardDuelResult and db.cardSouls_duel ~= "souls" end },
	{ "duel", "words", "duelTextLost", "Words if you lose", "The big words as you lose a duel.",
		when = function(db) return db.cardDuelResult and db.cardSouls_duel ~= "souls" end },

	{ "death", "list", "deathBannerStyle", "Words", "YOU DIED, \"wasted\" (a picture) or words of your own.", choices = {
		{ "youdied", "YOU DIED" }, { "wasted", "wasted", "A picture in its own colors: red with a dark outline on a flat black band." },
		{ "custom", "Custom", "Your own words." } } },
	{ "death", "words", "deathBannerText", "Your words", "Your own words for the banner; blank shows YOU DIED.",
		when = function(db) return db.deathBannerStyle == "custom" end },

	{ "departure", "switch", "cardDepartureLine", "Show a line as you fly",
		"Shows a line that fills up as you fly, when the flight's time is known." },
	{ "departure", "picks", "cardDepartureLinePlace", "Line in",
		"The letterbox bar the line and its time go in, or that edge of the screen when no letterbox is up.",
		choices = { { "top", "Top bar" }, { "bottom", "Bottom bar" } }, when = function(db) return db.cardDepartureLine end },
	{ "departure", "slider", "cardDepartureLineEdges", "Only at the start and end",
		"Shows the line only this long at the start and end. All the way left (Off) shows it the whole way.",
		min = 0, max = 30, step = 1, fmt = "%d s", off = true, when = function(db) return db.cardDepartureLine end },
	{ "departure", "list", "cardDepartureClock", "Time left", "The time left at the line's end.", choices = {
		{ "minutes", "Minutes only", "\"2 min\", rounded, then \"<1 min\"." },
		{ "clock", "Minutes and seconds", "\"1:12\", counting down." }, { "none", "Don't show", "Just the line." } },
		when = function(db) return db.cardDepartureLine end },
	{ "boatDeparture", "switch", "cardBoatLine", "Show a line as you sail",
		"Shows a line that fills up on the way, once you've made the crossing before." },
	{ "boatDeparture", "switch", "cardBoatCountdown", "Count down at the dock",
		"Shows at a dock when its boat or zeppelin arrives or leaves, once you've ridden that line." },

	{ "petAbility", "switch", "cardPetAbilityYou", "You learn one", "As a hunter learns an ability from a beast they tamed." },
	{ "petAbility", "switch", "cardPetAbilityPet", "Your pet learns one",
		"As your pet is taught an ability, by Beast Training or a demon's grimoire." },
}
-- (The boss's number: only where the game's own list of bosses is there to count them.)
if EJ_GetInstanceForMap and EJ_GetEncounterInfoByIndex then
	table.insert(rows, 9, { "boss", "switch", "combatBossCount", "Boss number", "Shows \"Boss 2 of 3\" over the name." })
end
-- Boss defeated's, Rare felled's and Revived's words.
for _, id in ipairs({ "bossDown", "felled", "revived" }) do
	rows[#rows + 1] = { id, "list", id .. "Words", "Words", "The big words across the screen.", words = id }
	rows[#rows + 1] = { id, "words", id .. "Text", "Your words", "Your own words for the banner.",
		when = function(db) return db[id .. "Words"] == "custom" end }
end
-- The wins that can show as a souls banner instead.
local USUAL = { { "usual", "Its card", "Its usual card, in its own look." },
	{ "souls", "Souls banner", "Big words across the middle of the screen, like YOU DIED." } }
for _, each in ipairs({
	{ "cleared", "Shows the dungeon's end as its card or as a souls banner across the screen (in place of the last " ..
		"boss's own card)." },
	{ "battleground", "Shows the result as its card in the top bar or as a souls banner: VICTORY ACHIEVED or DEFEATED " ..
		"across the middle of the screen (the game's scoreboard may cover it)." },
	{ "streak", "Shows it as its card or as a souls banner: PREY SLAUGHTERED across the middle of the screen, " ..
		"with the count and who you killed under it." },
	{ "duel", "Shows the result as its card or as a big banner.", when = function(db) return db.cardDuelResult end } }) do
	rows[#rows + 1] = { each[1], "picks", "cardSouls_" .. each[1], "Shows as", each[2], choices = USUAL, when = each.when }
end
-- Dungeon cleared's words and lines, under its Shows as.
local function Banner(db) return db.cardSouls_cleared == "souls" end
for _, row in ipairs({
	{ "cleared", "list", "clearedWords", "Words", "The big words across the screen.", when = Banner, choices = {
		{ "name", "Dungeon's name" }, { "victory", "VICTORY ACHIEVED" }, { "custom", "Custom", "Your own words." } } },
	{ "cleared", "words", "clearedText", "Your words", "Your own words for the banner.",
		when = function(db) return Banner(db) and db.clearedWords == "custom" end },
	{ "cleared", "switch", "cardClearedTime", "Time", "How long since you came in." },
	{ "cleared", "switch", "cardClearedBosses", "Bosses", "How many bosses you killed." },
	{ "cleared", "switch", "cardClearedDeaths", "Deaths", "How many times you died." },
}) do rows[#rows + 1] = row end
ns.CARD_OPTIONS = rows
end) -- (ns.Module "visions")
