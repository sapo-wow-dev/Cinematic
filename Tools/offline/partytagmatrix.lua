-- The Party tab's "In use" tags with another addon's party frames on the Party
-- frames row (ns.PartyStandIn; a player's HealKit, 2026-12-20: with raid-style
-- party frames on, the row HealKit follows read "Not in use"), on the real
-- settings page.
--   python -I Tools/offline/run.py Tools/offline/partytagmatrix.lua forever < /dev/null
-- Each cell: "<Party frames tag> | <raid-style tag>".

local client = arg and arg[1] or "forever"
local W
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w) W = w.Methods end)

-- Every "In use" tag the page makes, in the order made: party, raid-style.
local tags, found = {}, {}
-- (The stand-in's one SetText, watched: Tools/offline/wow.lua's Methods.)
do
	local set = W.SetText
	W.SetText = function(self, text)
		if type(text) == "string" and (text:find("^In use") or text == "Not in use") and not found[self] then
			found[self] = true
			tags[#tags + 1] = self
		end
		return set(self, text)
	end
end
ns.MakeLazyPages("partytag")
assert(#tags == 2, "expected the two party tags, found " .. #tags)

local function Section(id)
	local object = ns.FindableIds()[id].edges.top
	while object do
		if object.openSection then return object end
		object = object:GetParent()
	end
	error("no section holds " .. id)
end
local party = Section("row:party")

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "party-tags",
	fixed = { client = client },
	dims = {
		{ "standIn", { "none", "HealKit", "HealKit+game", "HealKit-off" } },
		{ "raidStyle", { "off", "on" } },
	},
	cell = function(c)
		ns.RaidStyleParty = function() return c.raidStyle == "on" end
		ns.partyStandIns = {}
		if c.standIn ~= "none" then
			ns.AddPartyStandIn("HealKit", function()
				if c.standIn == "HealKit-off" then return false end
				return true, c.standIn == "HealKit+game"
			end)
		end
		party.openSection()
		return tostring(tags[1]:GetText()) .. " | " .. tostring(tags[2]:GetText())
	end,
	pins = {
		{ "standIn=none raidStyle=off", "In use | Not in use" },
		{ "standIn=none raidStyle=on", "Not in use | In use" },
		{ "standIn=HealKit-off raidStyle=off", "In use | Not in use" },
		{ "standIn=HealKit-off raidStyle=on", "Not in use | In use" },
		{ "standIn=HealKit raidStyle=off", "In use by HealKit | Not in use" },
		{ "standIn=HealKit raidStyle=on", "In use by HealKit | Not in use" },
		{ "standIn=HealKit+game raidStyle=off", "In use by HealKit | Not in use" },
		{ "standIn=HealKit+game raidStyle=on", "In use by HealKit | In use" },
	},
})
