-- What Interface > Nameplates & Names says of the game options that hold your
-- target's plate back (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/targetnote.lua [forever|retail] < /dev/null
-- Every mix of the game's options and the three Respect boxes: what the
-- sections' buttons under + More name is what follow.HoldsTarget holds, no
-- more and no less, and the Target line says Off in game only with every side
-- held. (2026-12-26: was the note over the Target tab's row, a994ca72; bda94b27
-- put it on the headings; since 2026-12-27 those say who shows, or that what
-- you set to show is off: Tools/offline/platesclearer.lua.)
-- Says PASS or FAIL.
local client = arg and arg[1] or "forever"
local cvars = setmetatable({}, { __index = function() return "1" end })
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = GetCVar
	-- luacheck: pop
end)
ns.SettingIds() -- (builds every page)
ns.db.savedCVars, ns.db.cvarsBefore = {}, {}
local follow, P = ns.follow, ns.showPages and ns.showPages.Nameplates
ns.db.handlePlates, ns.db.plateAlwaysYourTarget = true, true
local cells, fails = 0, 0
local function Check(name, ok, detail)
	cells = cells + 1
	if not ok then
		fails = fails + 1
		print("FAIL " .. name .. ": " .. tostring(detail))
	end
end
-- (Each section's button under + More, and the orange line over the list.)
local headings, note = {}, nil
local function Walk(frame)
	for _, child in ipairs({ frame:GetChildren() }) do
		if rawget(child, "boxes") and rawget(child, "buttons") then headings[child.boxes.plates.id] = child.buttons.plates end
		if rawget(child, "show") and rawget(child, "switch") and rawget(child, "fit") then note = child end
		Walk(child)
	end
end
if P then Walk(P.content) end
local function Drawn(frame) -- (up to the page)
	while frame and frame ~= P.content do
		if not frame:IsShown() then return false end
		frame = frame:GetParent()
	end
	return true
end
local target = P and P.lineOf.target and P.lineOf.target.cells.plates
Check("the page's headings, orange line and Target line are built", note and target and headings["plates|Enemy"] and headings["plates|Friendly"]
	and headings["plates|NPCs"], P and "not all of them" or "no page")
local SIDES = {
	{ box = "followEnemyPlates", cvars = { "nameplateShowEnemies" }, name = "Enemy nameplates", kind = "EnemyNPCs", under = "plates|Enemy" },
	{ box = "followFriendlyPlates", cvars = { "nameplateShowFriends", "nameplateShowFriendlyPlayers" },
		name = "Friendly players", kind = "Friends", under = "plates|Friendly" },
	{ box = "followFriendlyNPCs", cvars = { "nameplateShowFriendlyNPCs" }, name = "Friendly NPCs", kind = "FriendlyNPCs", under = "plates|NPCs" },
}
local function Bit(n, i) return math.floor(n / 2 ^ i) % 2 == 1 end
for n = 0, fails == 0 and 127 or -1 do
	local always = Bit(n, 6)
	cvars.nameplateShowAll = always and "1" or "0"
	local heldSides = 0
	for i, side in ipairs(SIDES) do
		local box, on = Bit(n, i - 1), Bit(n, i + 2)
		ns.db[side.box] = box
		for _, cvar in ipairs(side.cvars) do cvars[cvar] = on and "1" or "0" end
		side.held = box and not on
		if side.held then heldSides = heldSides + 1 end
	end
	follow.Changed()
	P.moreOpen = true
	P.Layout()
	P.Paint()
	for _, side in ipairs(SIDES) do
		local button = headings[side.under]
		local text = button:IsShown() and button.words:GetText() or ""
		Check(("mix %d, %s's heading"):format(n, side.under), (text == "|cffff6040Off in game:|r " .. side.name) == side.held, text)
	end
	-- (Up with the game's option off whatever is respected, as the old page's red line was.)
	Check(("mix %d, Always show nameplates"):format(n), (Drawn(note) and note.switch:IsShown()
		and (note.text:GetText() or ""):find("Always Show Nameplates is off", 1, true) ~= nil) == not always, note.text:GetText())
	Check(("mix %d, the Target line"):format(n), (target.full == "Off in game") == (heldSides == #SIDES), target.full)
	for i, side in ipairs(SIDES) do
		Check(("mix %d, %s as HoldsTarget"):format(n, side.name),
			(follow.HoldsTarget(side.kind, true) and true or false) == (Bit(n, i - 1) and not Bit(n, i + 2)))
	end
end
print(("targetnote %s: %d cells, %d FAIL"):format(client, cells, fails))
if fails == 0 then print("targetnote: all passed") end
os.exit(fails == 0 and 0 or 1)
