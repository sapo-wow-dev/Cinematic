-- Where each search lands, /cine find's ranking (UI/Find.lua's ns.SearchRank)
-- over the fresh install's index (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-11-23-find-hide-minimap.md):
--   python -I Tools/offline/run.py Tools/offline/findrankmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/findrankmatrix.lua forever --base <ref>
-- One cell a search: every one Tools/offline/findrank.lua pins (where it lands,
-- not What's new, each synonym) and Dev/FindResultsTest.lua's. Outcome: the
-- best match's text [its page's key], "(page)" when it's the page itself.
-- (Words in a cell's key are joined by "_": a key's pairs split on spaces.)
-- 70613ac (Style > Minimap) put the Minimap Style page's "Hide" header first
-- for "hide minimap" and "how do i hide the minimap": the Minimap page is
-- what hides the minimap.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- (A fresh install with Load Quality of Life ticked: a new install starts
	-- without it since 2026-12-09, Modules.lua's OFF_FOR_NEW, as check.lua.)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
local index = ns.BuildSearchIndex()

local QUERIES = {
	-- findrank.lua 1, where searches land
	"heal vision", "vision heal visions", "heal visions", "visions heal", "healvision", "heal vison",
	"hael vision", "healing vision", "nameplates", "nameplate", "name plates", "nameplats",
	"nameplate style", "minimap", "mini map", "hide minimap", "letterbox", "letter box", "letterbox size",
	"cinematic bars", "shoulder", "shoulder cam", "camera", "chat",
	"action bars", "actionbar", "tooltip", "cursor", "hide cursor", "mouse", "cinemode", "cine mode",
	"quest tracker", "quest talk", "dialogue", "music", "keybinds", "keybind", "hotkey",
	"profiles", "import", "export", "cooldown manager", "cdm", "cooldown", "combat text", "buffs",
	"gamepad", "tint", "vignette", "effects", "graphics", "fps", "emote", "emotes", "death", "teleport",
	"duel", "roll", "low health", "quest vision", "raid frames", "unit frames", "language", "translation",
	"how do i hide the minimap",
	-- findrank.lua 2, never What's new
	"hide nameplates", "minimap fade", "chat font", "hide tooltip", "nameplate size", "zone card", "mana",
	"nameplate color", "tooltips in combat",
	-- findrank.lua 4 and 5b
	"heal", "visions", "card",
}
-- findrank.lua 3: every synonym (but taxi: other uncommitted work changed
-- where it lands on Forever while this was made, Not on flights [Card
-- Settings] vs HEAD's Flight masters [Name Style]; findrank.lua still checks it)
local have = { taxi = true }
for _, query in ipairs(QUERIES) do have[query] = true end
local synonyms = {}
for typed in pairs(ns.SEARCH_SYNONYMS or {}) do
	if not have[typed] then synonyms[#synonyms + 1] = typed end
end
table.sort(synonyms)
for _, typed in ipairs(synonyms) do QUERIES[#QUERIES + 1] = typed end
local keys = {}
for i, query in ipairs(QUERIES) do keys[i] = (query:gsub(" ", "_")) end

-- What each search must give. findrank.lua's own lands as it says; the rest
-- (not What's new, the synonyms) as they land today, which findrank.lua
-- accepts (some weak: mana and mp the Cooldown Manager, exp Experimental, rep
-- Repeats, hide tooltip Keybinds' Show hidden tooltips: the user's call).
local PINS = {
	{ "query=heal_vision", "Heal Vision [Heal Vision] (page)" },
	{ "query=vision_heal_visions", "Heal Vision [Heal Vision] (page)" },
	{ "query=heal_visions", "Heal Vision [Heal Vision] (page)" },
	{ "query=visions_heal", "Heal Vision [Heal Vision] (page)" },
	{ "query=healvision", "Heal Vision [Heal Vision] (page)" },
	{ "query=heal_vison", "Heal Vision [Heal Vision] (page)" },
	{ "query=hael_vision", "Heal Vision [Heal Vision] (page)" },
	{ "query=healing_vision", "Heal Vision [Heal Vision] (page)" },
	{ "query=nameplates", "Nameplates & Names [Nameplates] (page)" },
	{ "query=nameplate", "Nameplate Style [Nameplate Style] (page)" },
	{ "query=name_plates", "Nameplates & Names [Nameplates] (page)" },
	{ "query=nameplats", "Nameplates & Names [Nameplates] (page)" },
	{ "query=nameplate_style", "Nameplate Style [Nameplate Style] (page)" },
	{ "query=minimap", "Minimap [HUD:minimap] (page)" },
	{ "query=mini_map", "Minimap [HUD:minimap] (page)" },
	{ "query=hide_minimap", "Minimap [HUD:minimap] (page)" },
	{ "query=letterbox", "Letterbox [Letterbox] (page)" },
	{ "query=letter_box", "Letterbox [Letterbox] (page)" },
	{ "query=letterbox_size", "Letterbox [Letterbox] (page)" }, -- (one page since 2026-12-26, its size named Height)
	{ "query=cinematic_bars", "Letterbox [Letterbox] (page)" },
	{ "query=shoulder", "Shoulder Cam [Shoulder Cam] (page)" },
	{ "query=shoulder_cam", "Shoulder Cam [Shoulder Cam] (page)" },
	{ "query=camera", "Cameras [Cameras] (page)" },
	{ "query=chat", "Chat [HUD:chat] (page)" },
	{ "query=action_bars", "Action Bars [HUD:bars] (page)" },
	{ "query=actionbar", "Action Bars [HUD:bars] (page)" },
	{ "query=tooltip", "Tooltips [Tooltips] (page)" },
	{ "query=cursor", "Cursor [Cursor Hide] (page)" },
	{ "query=hide_cursor", "Cursor [Cursor Hide] (page)" },
	{ "query=mouse", "Mouseover [Mouseover groups] (page)" },
	{ "query=cinemode", "CineMode [CineMode] (page)" },
	{ "query=cine_mode", "CineMode [CineMode] (page)" },
	{ "query=quest_tracker", "Objective Tracker [HUD:quests] (page)" },
	-- (Its page was called Quest Talk till 2026-12-25;)
	{ "query=quest_talk", "Quest talk [Camera/Cameras]" },
	{ "query=dialogue", "Quest Vision [Quest Vision] (page)" }, -- (its row went with the page's redesign: a synonym, 2026-12-26)
	{ "query=dialog", "Quest Vision [Quest Vision] (page)" },
	{ "query=music", "Music [Audio]" },
	{ "query=keybinds", "Keybinds [CineMode]" },
	{ "query=keybind", "Keybinds [CineMode]" },
	{ "query=hotkey", "Keybinds [CineMode]" },
	-- (Profiles and Keybinds tabs of the Cinematic page's Settings since 497c657f: Profiles,
	-- Import, Export and the Keybinds queries land there, Tools/audits/2026-12-09-find-export-cinemode.md.)
	{ "query=profiles", "Profiles [CineMode]" },
	{ "query=import", "Import [CineMode]" },
	{ "query=export", "Export [CineMode]" },
	{ "query=cooldown_manager", "Cooldown Manager [Cooldown Manager] (page)" },
	{ "query=cdm", "Cooldown Manager [Cooldown Manager] (page)" },
	{ "query=cooldown", "Cooldown Manager [Cooldown Manager] (page)" },
	{ "query=combat_text", "Combat Text Style [Combat Text Style] (page)" },
	{ "query=buffs", "Buffs & Debuffs [HUD:buffs] (page)" },
	{ "query=gamepad", "Gamepad Frames [Gamepad] (page)" },
	{ "query=tint", "Tint [Tint] (page)" },
	{ "query=vignette", "Vignette [Screen Effects]" },
	{ "query=effects", "Visual Effects [Effects] (page)" },
	{ "query=graphics", "Graphics Boost [Graphics+] (page)" },
	{ "query=fps", "Graphics Boost [Graphics+] (page)" },
	{ "query=emote", "Emote Vision [Emote Vision] (page)" },
	{ "query=emotes", "Emote Vision [Emote Vision] (page)" },
	{ "query=death", "Death Vision [Death Vision] (page)" },
	{ "query=teleport", "Teleport Vision [Teleport Vision] (page)" },
	{ "query=duel", "Duel Vision [Duel Vision] (page)" },
	{ "query=roll", "Roll Vision [Roll Vision] (page)" },
	{ "query=low_health", "Vitals Vision [Vitals Vision] (page)" },
	{ "query=quest_vision", "Quest Vision [Quest Vision] (page)" },
	{ "query=raid_frames", "Raid Frame Style [Raid Style] (page)" },
	{ "query=unit_frames", "Unit Frames [HUD:units] (page)" },
	{ "query=language", "Language [CineMode]" },
	{ "query=translation", "Language [CineMode]" },
	{ "query=how_do_i_hide_the_minimap", "Minimap [HUD:minimap] (page)" },
	-- (was Name Style's Hide delay, till the switch of f59f6622; OK'd by the user 2026-12-28)
	{ "query=hide_nameplates", "Size and distance, more > Hide delay [Name Style]" },
	{ "query=minimap_fade", "Minimap [HUD:minimap] (page)" },
	{ "query=chat_font", "Text > Font [Chat Style]" }, -- (was the Chat page, till Chat Style; OK'd by the user 2026-12-28)
	-- (was Show hidden tooltips [Keybinds]: the stand-in reads a button's text through GetFontString now, so
	-- Cursor Hide's Tooltips button ranks first; OK'd by the user 2026-12-03)
	{ "query=hide_tooltip", "Show or hide tooltips [CineMode]" }, -- (was Cursor Hide's; OK'd by the user 2026-12-25)
	-- (was Size [Plate Icons]: the game's own Nameplate size row on Nameplate Style since c5331d43; OK'd by
	-- the user 2026-12-11, Tools/audits/2026-12-11-find-plate-game-rows.md)
	{ "query=nameplate_size", "Nameplate size [Game settings]" },
	-- (Card Vision until 6f72f48d's Events tab re-layout, 2026-12-11: Card Settings
	-- again, meant: OK'd by the user 2026-12-11. Before that, Card Settings ->
	-- Card Vision, OK'd 2026-11-26.)
	{ "query=zone_card", "Zone [Card Vision]" }, -- (was Card Settings'; OK'd by the user 2026-12-25)
	{ "query=mana", "Cooldown Manager [Cooldown Manager] (page)" },
	{ "query=nameplate_color", "Color [Nameplate Style]" }, -- (was the Nameplates page; OK'd by the user 2026-11-26)
	{ "query=tooltips_in_combat", "In combat [Tooltips]" },
	{ "query=heal", "Heal Vision [Heal Vision] (page)" },
	{ "query=visions", "General [Visions General] (page)" },
	{ "query=card", "Card Vision [Card Vision] (page)" },
	-- (Nameplate Style's Auras tab from c5331d43 till the one page, 2026-12-24.)
	{ "query=aura", "Buffs & Debuffs [HUD:buffs] (page)" },
	{ "query=auras", "Buffs & Debuffs [HUD:buffs] (page)" },
	{ "query=binding", "Keybinds [CineMode]" },
	{ "query=bindings", "Keybinds [CineMode]" },
	{ "query=black_bars", "Letterbox [Letterbox] (page)" },
	{ "query=blur", "Depth of field: three strengths [Demo Commands]" },
	{ "query=controller", "Gamepad Frames [Gamepad] (page)" },
	{ "query=damage_numbers", "Combat Text Style [Combat Text Style] (page)" },
	{ "query=dof", "Depth of field: three strengths [Demo Commands]" },
	{ "query=exp", "Export [CineMode]" }, -- (was Combat Text's Experimental, a skull now; OK'd by the user 2026-12-28)
	-- (Its own row, found since B287; EllesmereUI's meters and Unit Frames before. OK'd by the user 2026-12-28.)
	{ "query=meters", "Distance unit [CineMode]" },
	{ "query=metres", "Distance unit [CineMode]" },
	{ "query=yards", "Distance unit [CineMode]" },
	{ "query=floating_text", "Combat Text Style [Combat Text Style] (page)" },
	{ "query=hotkeys", "Keybinds [CineMode]" },
	{ "query=hp", "Health [Vitals Vision]" },
	{ "query=key_bind", "Keybinds [CineMode]" },
	{ "query=key_binds", "Keybinds [CineMode]" },
	{ "query=locale", "Language [CineMode]" },
	{ "query=mp", "Cooldown Manager [Cooldown Manager] (page)" },
	{ "query=performance", "Graphics Boost [Graphics+] (page)" },
	{ "query=plate", "Nameplate Style [Nameplate Style] (page)" },
	{ "query=plates", "Nameplates & Names [Nameplates] (page)" },
	{ "query=red_screen", "Vitals Vision [Vitals Style] (page)" },
	{ "query=rep", "+ Repeat [Camera Scripts]" }, -- (was Emote Vision's Repeats; OK'd by the user 2026-12-25)
	{ "query=scrolling_text", "Combat Text Style [Combat Text Style] (page)" },
	{ "query=tracker", "Objective Tracker [HUD:quests] (page)" },
	{ "query=xp", "Experience [HUD:chat]" },
	-- (Retail: no Gamepad Frames page, its own rows.)
	{ "client=retail query=gamepad", "Gamepad action bars [Mouseover groups]" }, -- (the XIV prompt till Advanced Frames became one page; OK'd by the user 2026-12-26)
	{ "client=retail query=controller", "Gamepad action bars [Mouseover groups]" },
	{ "client=retail query=xp", "XP bars [Mouseover groups]" },
}

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "findrank-top",
	fixed = { client = client },
	dims = { { "query", keys } },
	cell = function(c)
		local top = ns.SearchRank(index, (c.query:gsub("_", " ")))[1]
		if not top then return "nothing" end
		return ("%s [%s]%s"):format(top.text, tostring(top.page.key), top.rank == 0 and " (page)" or "")
	end,
	pins = PINS,
})
