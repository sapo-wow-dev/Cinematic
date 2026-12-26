-- What takes an existing player out of CineMode, before and after its settings became one card (ns.CinePageForImport,
-- Tools/settings-one-page-plan.md): the audit kit's matrix (Tools/offline/matrix.lua):
--   python -I Tools/audit.py diff "Tools/offline/cinepagematrix.lua forever" "Tools/offline/cinepagematrix.lua retail" --base <ref>
-- The saves: the Show in row in use, left over or unused, x each switch alone, all or none, x the three tabs' switches,
-- x Opacity while hidden; as profiles, sparse shared codes and the live settings. Each cell: whether CineMode is on in
-- every place, group, fight, move and window, the opacity hidden frames are drawn at, and the minimap button's glow.
-- The rule: nothing an existing player sees changes.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local SWITCHES = { "stayInCombat", "stayWithWindows", "revealAtNPCs", "offInWorld", "offInCities", "offInDungeons",
	"offInRaids", "offInPvP", "offInBGs", "offInParty", "offInRaidGroup", "offWhileMoving" }
local FLIPPED = { stayInCombat = true, stayWithWindows = true }
local TABS = { on = {}, cine = { ["tabOn:CineMode/settings:1"] = false }, exit = { ["tabOn:CineMode/settings:2"] = false },
	general = { ["tabOn:CineMode/settings:3"] = false }, all = { ["tabOn:CineMode:settings"] = false } }
local ORDER, saves, profiles = {}, {}, { Live = {} }
local function Add(name, rule, always, switch, tab, alpha)
	local s = { fadeUI = true, exitByRow = rule, cineExitAlways = always, hiddenAlpha = alpha, minimapHelper = true }
	for i, key in ipairs(SWITCHES) do
		local on = switch == "all" or switch == i
		if FLIPPED[key] then s[key] = not on else s[key] = on end
	end
	for key, value in pairs(TABS[tab]) do s[key] = value end
	local saved = {} -- (its own copy: the update changes it)
	for key, value in pairs(s) do saved[key] = value end
	ORDER[#ORDER + 1], saves[name], profiles[name] = name, s, saved
end
for _, rule in ipairs({ "none", "left", "used", "always" }) do
	for i = 0, #SWITCHES + 1 do
		local switch = i > #SWITCHES and "all" or i
		Add(("%s-%s"):format(rule, tostring(switch)), rule == "used" or rule == "always", rule == "left" or rule == "always",
			switch, "on", 0)
	end
	for tab in pairs(TABS) do
		Add(("%s-tab-%s"):format(rule, tab), rule == "used", rule == "left", "all", tab, 0.3)
	end
end
table.sort(ORDER)
-- (As a shared code has them: what's at its default left out.)
local codes = {}
for i = 1, #ORDER, 2 do codes["code:" .. ORDER[i]] = saves[ORDER[i]] end
for name in pairs(codes) do ORDER[#ORDER + 1] = name end
table.sort(ORDER)
ORDER[#ORDER + 1] = "live"

CinematicDB = { profile = "Live", liveProfile = "Live", profileChosen = true, profiles = profiles }
local steps = assert(io.open("Migrations.lua", "rb"))
for key in steps:read("*a"):gmatch("db%.([%a]+V%d+) = true") do
	if key ~= "cinePageV1" then CinematicDB[key] = true end
end
steps:close()
for key, value in pairs(saves["used-tab-all"]) do CinematicDB[key] = value end

local now, state = 1000, {}
local Should
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return state.where == "fight" end
	UnitAffectingCombat = InCombatLockdown
	IsInGroup = function() return state.where == "party" or state.where == "raidgroup" end
	IsInRaid = function() return state.where == "raidgroup" end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	UnitCastingInfo = function() return nil end
	UnitChannelInfo = function() return nil end
	CursorHasItem = function() return false end
end)
assert(not ns.newInstall, "loaded as a new install")
-- (ShouldBeCinematic, a local of Core.lua's: found from what holds it.)
local function Find(fn, seen, depth)
	if type(fn) ~= "function" or seen[fn] or depth > 6 then return nil end
	seen[fn] = true
	for i = 1, 80 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == "ShouldBeCinematic" then return value end
		local found = Find(value, seen, depth + 1)
		if found then return found end
	end
end
for _, name in ipairs({ "UpdateCinematic", "RestartTimers", "UpdateNow", "Update" }) do Should = Should or Find(ns[name], {}, 0) end
if not Should then
	for _, value in pairs(ns) do
		Should = Find(value, {}, 0)
		if Should then break end
	end
end
assert(Should, "ShouldBeCinematic found")
local db, live = ns.db, {}
for key, value in pairs(db) do live[key] = value end
local TAB_KEYS = { "tabOn:CineMode:settings", "tabOn:CineMode/settings:1", "tabOn:CineMode/settings:2", "tabOn:CineMode/settings:3" }
local ASKED = { "fadeUI", "exitByRow", "cineExitAlways", "hiddenAlpha", "minimapHelper" }
for _, list in ipairs({ SWITCHES, TAB_KEYS }) do for _, key in ipairs(list) do ASKED[#ASKED + 1] = key end end
local shown
local function Put(save)
	if shown == save then return end
	shown = save
	local from = live
	if save:find("^code:") then
		local sparse = {}
		for key, value in pairs(codes[save]) do
			if ns.DEFAULTS[key] ~= value then sparse[key] = value end
		end
		local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
			defaultsSince = 20270111, settings = sparse })).settings
		from = setmetatable({}, { __index = function(_, key)
			if read[key] ~= nil then return read[key] end
			return ns.DEFAULTS[key]
		end })
	elseif save ~= "live" then
		from = ns.ProfileSettings(save)
	end
	for _, key in ipairs(ASKED) do db[key] = from[key] end
	db.enabled = true
	ns.BumpSettings()
end
ns.ProfileChosen = function() return true end
ns.OnTaxi = function() return false end
ns.TravelSceneCine = nil
ns.IsRPWalking = function() return false end
ns.InCalm = function() return state.where == "after" end
local PLACE = { city = "city", dungeon = "dungeon", raid = "raid", bg = "pvp", pvp = "pvp" }
ns.GetOptionPlace = function() return PLACE[state.where] end
ns.GetPlaceType = function() return state.where == "bg" and "pvp" or state.where ~= "pvp" and PLACE[state.where] or nil end
_G.MerchantFrame = CreateFrame("Frame", "MerchantFrame")
_G.SpellBookFrame = CreateFrame("Frame", "SpellBookFrame")
local WHERE = { "world", "city", "dungeon", "raid", "bg", "pvp", "party", "raidgroup", "fight", "after", "moving", "window", "npc" }
-- (One line a save: a cell each would be thousands.)
local function Outcome()
	local out = {}
	for _, where in ipairs(WHERE) do
		state.where = where
		ns.playerMoving = where == "moving"
		ns.movingSince = where == "moving" and now or nil
		MerchantFrame:SetShown(where == "npc")
		SpellBookFrame:SetShown(where == "window")
		now = now + 600 -- (past every wait)
		if ns.playerMoving then ns.movingSince = now end
		Should(now)
		now = now + 1
		if Should(now) == false then out[#out + 1] = where .. "(" .. tostring(ns.cineOffCode) .. ")" end
	end
	return ("off in: %s; hidden at %d%%; glow %s"):format(#out > 0 and table.concat(out, " ") or "nothing",
		ns.TabHiddenAlpha() * 100 + 0.5, tostring(ns.Setting("minimapHelper") and true or false))
end
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "cine-page",
	fixed = { client = client },
	dims = { { "save", ORDER } },
	cell = function(c)
		Put(c.save)
		return Outcome()
	end,
	-- (What each save means, worked out from it, not from the code.)
	expect = function(c)
		local s = c.save == "live" and saves["used-tab-all"] or saves[c.save] or codes[c.save]
		if not s then return nil end
		local off = {}
		local function On(where, code) off[#off + 1] = where .. "(" .. code .. ")" end
		if s.exitByRow and s.cineExitAlways then
			for _, where in ipairs(WHERE) do On(where, "row") end
		elseif not s.exitByRow then
			local world = s.offInWorld
			for _, where in ipairs(WHERE) do
				local place = ({ city = "offInCities", dungeon = "offInDungeons", raid = "offInRaids", bg = "offInBGs",
					pvp = "offInPvP" })[where]
				if place then
					if s[place] then On(where, "place") end
				elseif world then On(where, "place")
				elseif where == "party" and s.offInParty or where == "raidgroup" and s.offInRaidGroup then On(where, "group")
				elseif where == "moving" and s.offWhileMoving then On(where, "moving")
				elseif where == "window" and not s.stayWithWindows or where == "npc" and s.revealAtNPCs
					or (where == "fight" or where == "after") and not s.stayInCombat then On(where, "busy") end
			end
		end
		local gone = s["tabOn:CineMode:settings"] == false
		return ("off in: %s; hidden at %d%%; glow %s"):format(#off > 0 and table.concat(off, " ") or "nothing",
			(gone or s["tabOn:CineMode/settings:1"] == false) and 0 or s.hiddenAlpha * 100 + 0.5,
			tostring(not (gone or s["tabOn:CineMode/settings:3"] == false)))
	end,
})
-- The old tabs' switches gone from every save, so nothing later reads them.
local left = 0
for _, store in pairs({ db, profiles["left-tab-all"], profiles["used-tab-cine"] }) do
	for _, key in ipairs(TAB_KEYS) do if store[key] == false then left = left + 1 end end
end
if not os.getenv("MATRIX_NOPINS") then
	print(left == 0 and "PASS the old tabs' switches are gone" or ("FAIL %d old tab switches left"):format(left))
	if left > 0 then os.exit(1) end
end
