-- Your target's outline and the ready check mark on a raid-style party frame,
-- CineMode's frames pass run over them (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-raid-outline-follows.md):
--   python -I Tools/offline/run.py Tools/offline/raidoutlinematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/raidoutlinematrix.lua forever --base <ref>
-- Both ignore their frame's alpha (the game's XML: ignoreParentAlpha) and
-- have rows of their own (Target highlight, Ready check: Always ticked to
-- start with), so the Players row's fade never reached them: a hidden member
-- left its outline up alone, an empty gold box (a player, 2026-12-11, with
-- Heal Vision off). They now follow their frame's row (Frames.lua followsRow).
-- Dims: CineMode on/off; the Players row that decides (the raid frames' with
-- Same as raid frames, else the party's own; the other one set the opposite
-- way, so following the wrong row shows) hidden or Always; Target highlight
-- Always or unticked; Same as raid frames or the party's own rows.
-- Outcome: the alphas on screen, "frame=a outline=b mark=c".
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	-- (Not grouped: the Players rows' Grouped tick (on to start with) would
	-- keep the frames up, as the player's own setup didn't.)
	IsInGroup = function() return false end
	IsInRaid = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
-- (The stand-in keeps no alpha, and its IsIgnoringParentAlpha answers a stub.)
wow.Methods.SetAlpha = function(self, alpha) self._alpha = alpha end
wow.Methods.GetAlpha = function(self) return self._alpha or 1 end
wow.Methods.IsIgnoringParentAlpha = function(self) return self._ignoring or false end

-- The raid-style party: one member, its outline and its ready check mark
-- (the game's: a frame holding its Icon texture, both ignoring the alpha;
-- ns.RaidReadyCheckIcon gives the Icon).
local holder = CreateFrame("Frame", "CompactPartyFrame", UIParent)
holder:Show()
local member = CreateFrame("Button", "CompactPartyFrameMember1", holder)
member.unit, member.displayedUnit = "party1", "party1"
member:Show()
member.healthBar = CreateFrame("StatusBar", nil, member)
local outline = member:CreateTexture()
outline._ignoring = true
outline:Show()
member.selectionHighlight = outline
local markFrame = CreateFrame("Frame", "CompactPartyFrameMember1ReadyCheckIcon", member)
markFrame._ignoring = true
local mark = markFrame:CreateTexture()
mark._ignoring = true
mark:Show()
markFrame.Icon = mark
member.readyCheckIcon = markFrame

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.cineShow = db.cineShow or {}
local function A(frame)
	local alpha = frame:GetAlpha()
	return type(alpha) == "number" and ("%g"):format(math.floor(alpha * 100 + 0.5) / 100) or tostring(alpha)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "raid-outline-follows",
	fixed = { client = client },
	dims = {
		{ "cine", { "on", "off" } },
		{ "players", { "hidden", "always" } },
		{ "target", { "always", "off" } },
		{ "party", { "same", "own" } },
	},
	cell = function(c)
		local up = c.players == "always"
		db.raidStylePartySame = nil -- (as a new install: the raid frames' rows decide)
		if c.party == "own" then db.raidStylePartySame = false end
		if c.party == "own" then
			db.cineShow.rspartyplayers, db.cineShow.raidplayers = up, not up
		else
			db.cineShow.raidplayers, db.cineShow.rspartyplayers = up, nil
		end
		db.cineShow.raidtarget = c.target == "always" and true or false
		ns.BumpSettings()
		ns.BuildManagedList()
		for _ = 1, 24 do
			now = now + 0.25
			if not ns.FramesPassWanted or ns.FramesPassWanted(false) ~= false then
				ns.UpdateFrames(c.cine == "on", 0.25)
			end
		end
		return ("frame=%s outline=%s mark=%s"):format(A(member), A(outline), A(mark))
	end,
	pins = {
		-- (Out of CineMode nothing fades.)
		{ "cine=off", "frame=1 outline=1 mark=1" },
		{ "cine=on players=always target=always", "frame=1 outline=1 mark=1" },
		-- (Target highlight unticked: the outline hidden by its own row.)
		{ "cine=on players=always target=off", "frame=1 outline=0 mark=1" },
		-- (Players hidden: the outline and the mark go with the frame. Was
		-- outline=1 mark=1 (target=always) and outline=0 mark=1 (off).)
		{ "cine=on players=hidden", "frame=0 outline=0 mark=0" },
	},
})
-- luacheck: pop
