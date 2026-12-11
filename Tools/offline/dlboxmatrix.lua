-- Chat bubbles with DaylightUI's chat on and its Addon Support box (fix card
-- Tools/audits/2026-12-10-daylight-chat-box-off.md): ticked, our look and
-- the Chat Bubble Style page stand aside for its bubbles (as
-- dlbubblesmatrix.lua); unticked, Cinematic acts as if it weren't there:
-- the page is made and our look follows its switch. The box is in the saved
-- settings as the game gives them: not there as our files load, in at our
-- ADDON_LOADED. The audit kit's matrix (Tools/offline/matrix.lua), one load per run:
--   python -I Tools/offline/run.py Tools/offline/dlboxmatrix.lua forever <ticked|unticked> < /dev/null
-- Each cell: our bubble look (ns.StyleOn) and whether the page is made.

local client = arg and arg[1] or "forever"
local ticked = not (arg and arg[2] == "unticked")
local ENABLED = { DaylightUI = true, DaylightUI_Chat = true }
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
	rawset(C_AddOns, "GetAddOnEnableState", function(name, character)
		if character ~= nil then return 0 end -- (with a character: wrong on Forever)
		return ENABLED[name] and 2 or 0
	end)
	rawset(C_AddOns, "IsAddOnLoadable", function(name) return ENABLED[name] == true end)
	-- (The saved settings come in just before our ADDON_LOADED, as the game's.)
	local saved = wow.CreateFrame("Frame")
	saved:RegisterEvent("ADDON_LOADED")
	saved:SetScript("OnEvent", function()
		if rawget(_G, "CinematicDB") == nil then
			rawset(_G, "CinematicDB", { addonSupportOff = { DaylightUI_Chat = not ticked or nil } })
		end
	end)
end)
local db = ns.db
db.styleGeneral = true

local chat = {}
local dui = {
	Get = function(_, scope, path)
		if scope == "Chat" then return chat[path] end
		return nil
	end,
	GetModule = function() return nil end,
}

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "dl-box",
	fixed = { client = client, box = ticked and "ticked" or "unticked" },
	dims = {
		{ "dui", { "notyet", "loaded" } },
		{ "theirs", { "unread", "on", "off" } },
		{ "page", { "on", "off" } },
	},
	cell = function(c)
		rawset(_G, "DaylightUI", c.dui == "loaded" and dui or nil)
		chat.bubbles = ({ unread = nil, on = true, off = false })[c.theirs]
		db.bubblesStyle = c.page == "on"
		local look = ns.StyleOn("bubblesStyle") and "on" or "off"
		local made = ns.PageGone("Bubble Style") and "gone" or "made"
		return ("look=%s page=%s"):format(look, made)
	end,
	pins = {
		-- (Ticked: as dlbubblesmatrix.lua.)
		{ "box=ticked", "look=off page=gone" },
		{ "box=ticked dui=loaded theirs=off page=on", "look=on page=gone" },
		-- (Unticked: as with no DaylightUI, the page made, the look its switch's.)
		{ "box=unticked page=on", "look=on page=made" },
		{ "box=unticked page=off", "look=off page=made" },
	},
})
rawset(_G, "DaylightUI", nil)
