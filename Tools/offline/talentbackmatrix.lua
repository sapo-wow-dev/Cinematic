-- The talent calculator's way back to your talents (Your talents, Copy over changes): it opens the game's window only when that would
-- show the talents; with another tab the last one there, the Spellbook say, a line in chat. In a fight it only closes:
--   python -I Tools/offline/run.py Tools/offline/talentbackmatrix.lua forever
-- (WoW Forever only: Retail has no calculator.)
-- luacheck: ignore 111 112 113 121 122 143
local client = "forever"
local fighting, said, opened = false, 0, 0
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	InCombatLockdown = function() return fighting end
end)
local Kit = dofile("Tools/offline/checkkit.lua")
local Open = Kit.Upvalue(ns.ToggleTalentCalc, "OpenWindow")
local Back = Kit.Upvalue(Kit.Upvalue(Open, "MakeWindow"), "BackToTalents")
local window = { Hide = function(self) self.shown = false end }
for i = 1, 60 do
	local name = debug.getupvalue(Back, i)
	if name == "window" then debug.setupvalue(Back, i, window) end
end
ns.Print = function() said = said + 1 end
ShowUIPanel = function() opened = opened + 1 end
local TABS = { talents = 2, spellbook = 3, specs = 1 }
local cells = dofile("Tools/offline/matrix.lua").Run({
	name = "talent-way-back", fixed = { client = client },
	dims = { { "last", { "talents", "spellbook", "specs", "none-yet", "cant-tell" } }, { "fight", { "no", "yes" } } },
	cell = function(c)
		fighting, said, opened, window.shown = c.fight == "yes", 0, 0, true
		PlayerSpellsFrame = { talentTabID = 2, GetTab = function() return TABS[c.last] end }
		if c.last == "cant-tell" then PlayerSpellsFrame.GetTab = false end
		Back()
		return ("%s, %s"):format(window.shown and "stays" or "closes", opened > 0 and "opens it" or said > 0 and "a line in chat" or "nothing more")
	end,
	pins = { { "", "closes, opens it" }, { "last=spellbook", "closes, a line in chat" }, { "last=specs", "closes, a line in chat" },
		{ "fight=yes", "closes, nothing more" } },
})
if (cells.fails or 0) > 0 then os.exit(1) end
print("all passed")
