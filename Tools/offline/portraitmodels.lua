-- 3D portraits an addon put inside the game's unit frames follow the frame's alpha
-- (PortraitModels.lua: the scan and ns.FollowModelAlpha). Offline, on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/portraitmodels.lua < /dev/null
-- Why: a model doesn't take its frame's alpha, so Forever 3D Portraits' faces stayed
-- up round a faded unit frame (a player, 2026-12-24; runs q14bc, q5c00, q980f: our
-- SetAlpha steps on PlayerFrame never reached the model). Checked: found two levels
-- down with no name, fade and back, its own writes kept, a secret alpha going on
-- as it is, a model made later, nothing hooked twice, other frames left alone.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local SECRET = setmetatable({}, {
	__tostring = function() return "secret" end,
	__mul = function() error("math on a secret") end,
	__lt = function() error("compare on a secret") end,
	__le = function() error("compare on a secret") end,
})
local mine, hooks = {}, 0
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return value == SECRET end
	local stand = hooksecurefunc
	hooksecurefunc = function(object, method, fn)
		if not mine[object] then return stand(object, method, fn) end
		hooks = hooks + 1
		local was = object[method]
		object[method] = function(...)
			was(...)
			fn(...)
		end
	end
end)

-- A frame of this check: alpha, kind, and the children it holds.
local function Region(kind, parent)
	local region = { kids = {} }
	local alpha = 1
	mine[region] = true
	region.SetAlpha = function(_, a) alpha = a end
	region.GetAlpha = function() return alpha end
	region.IsObjectType = function(_, what) return what == kind end
	region.GetChildren = function(self) return unpack(self.kids) end
	region.GetNumChildren = function(self) return #self.kids end
	if parent then parent.kids[#parent.kids + 1] = region end
	return region
end

-- (PortraitModels.lua registers this scan with the whole scan; here it runs alone, as the
-- stand-in has none of what the other scanners read.)
-- (On the code before PortraitModels.lua: no scan, so the faces just stay up.
-- Tools/addon-kit/misses/foreverfaces-3d-portraits.txt.)
local function Scan() if ns.ScanPortraitModels then ns.ScanPortraitModels() end end
ns.ModelFollowed = ns.ModelFollowed or function() return false end

local function Alpha(region) return region:GetAlpha() end

local player = Region("Frame")
_G.PlayerFrame = player
local container = Region("Frame", player)
local bars = Region("Frame", player)
Region("StatusBar", bars)
local model = Region("PlayerModel", container) -- (Forever 3D Portraits': unnamed, two down)
local target = Region("Frame")
_G.TargetFrame = target
local targetModel = Region("PlayerModel", Region("Frame", target))
local other = Region("Frame") -- (a frame of no unit's: never searched)
local otherModel = Region("PlayerModel", other)
_G.SomeAddonFrame = other

Scan()
Check("found two levels down, no name", ns.ModelFollowed(model))
Check("the target's too", ns.ModelFollowed(targetModel))
Check("a frame that is no unit frame is left alone", not ns.ModelFollowed(otherModel))

player:SetAlpha(0.5)
Check("fade step: the face with it", Alpha(model) == 0.5, Alpha(model))
player:SetAlpha(0)
Check("faded: the face too", Alpha(model) == 0, Alpha(model))
player:SetAlpha(1)
Check("back: the face with it", Alpha(model) == 1, Alpha(model))
Check("the target left as it was", Alpha(targetModel) == 1, Alpha(targetModel))

-- Its own writes are kept under ours.
model:SetAlpha(0) -- (the addon hides its model)
player:SetAlpha(1)
Check("hidden by its addon stays hidden", Alpha(model) == 0, Alpha(model))
model:SetAlpha(1)
player:SetAlpha(0)
model:SetAlpha(1) -- (the addon writes it up while we fade)
Check("written up while faded: held down", Alpha(model) == 0, Alpha(model))
player:SetAlpha(1)
Check("and back with the frame", Alpha(model) == 1, Alpha(model))
model:SetAlpha(0.5)
player:SetAlpha(0.5)
Check("its own dim is under ours, not squared", Alpha(model) == 0.5, Alpha(model))
player:SetAlpha(1)
model:SetAlpha(1)

-- A secret alpha (the low health curve) goes on as it is: no math on it.
player:SetAlpha(SECRET)
Check("a secret frame alpha goes on as it is", Alpha(model) == SECRET, Alpha(model))
player:SetAlpha(1)
Check("and comes back", Alpha(model) == 1, Alpha(model))
model:SetAlpha(SECRET) -- (its own secret)
player:SetAlpha(0)
Check("our fade over its secret", Alpha(model) == 0, Alpha(model))
player:SetAlpha(1)
Check("its secret again at full", Alpha(model) == SECRET, Alpha(model))
model:SetAlpha(1)

-- A model made later, while the frame is faded: found by the next scan.
player:SetAlpha(0)
local later = Region("PlayerModel", container)
Scan()
Check("a later model follows on the scan", ns.ModelFollowed(later) and Alpha(later) == 0, Alpha(later))
player:SetAlpha(1)
Check("and comes back", Alpha(later) == 1, Alpha(later))

local before = hooks
Scan()
Scan()
Check("a scan hooks nothing twice", hooks == before, hooks - before)

-- A second frame's model keeps its own frame's alpha.
target:SetAlpha(0)
Check("the target's face goes with the target alone", Alpha(targetModel) == 0 and Alpha(model) == 1, Alpha(model))

-- Party and boss frames: a named Classic party frame, retail's unnamed ones inside PartyFrame
-- (its raid-style frame left out), a boss frame.
local partyOne = Region("Frame")
_G.PartyMemberFrame1 = partyOne
local partyOneModel = Region("PlayerModel", Region("Frame", partyOne))
local holder = Region("Frame")
_G.PartyFrame = holder
local member = Region("Frame", holder)
local memberModel = Region("PlayerModel", Region("Frame", member))
local compact = Region("Frame", holder)
_G.CompactPartyFrame = compact
local compactModel = Region("PlayerModel", compact)
local boss = Region("Frame")
_G.Boss1TargetFrame = boss
local bossModel = Region("PlayerModel", Region("Frame", boss))
Scan()
Check("a named party frame's face", ns.ModelFollowed(partyOneModel))
Check("a retail party frame's face (unnamed, in PartyFrame)", ns.ModelFollowed(memberModel))
Check("the raid-style party frame is left alone", not ns.ModelFollowed(compactModel))
Check("a boss frame's face", ns.ModelFollowed(bossModel))
member:SetAlpha(0)
partyOne:SetAlpha(0.5)
Check("a party face goes with its own frame", Alpha(memberModel) == 0 and Alpha(partyOneModel) == 0.5 and Alpha(bossModel) == 1,
	Alpha(memberModel))
member:SetAlpha(1)
partyOne:SetAlpha(1)
Check("and comes back", Alpha(memberModel) == 1 and Alpha(partyOneModel) == 1, Alpha(memberModel))
local total, followed = ns.CountPortraitModels()
Check("the kit's count: every model in a unit frame followed", total == followed and total == 6, total .. " / " .. followed)

-- The search is made again only as something changed (the gate, fix card 2026-12-28-portrait-scan-gate.md):
-- in a stepped round (ns.scanRound), whether PlayerFrame's children were read says it was. Every frame
-- it reads can gain a model, so one is put in each depth in turn and must be followed the same round.
local nopins = os.getenv("MATRIX_NOPINS") == "1"
if ns.ReachEpoch and not nopins then
	local reads, plain = 0, player.GetChildren
	player.GetChildren = function(self) reads = reads + 1 return plain(self) end
	local function Round()
		reads = 0
		ns.scanRound = true
		Scan()
		ns.scanRound = nil
		return reads > 0
	end
	Round()
	Check("nothing changed: no search", not Round() and not Round())
	Scan()
	Check("the whole scan always searches", reads > 0)
	local deep = Region("Frame", container)
	Check("a frame came: searched", Round())
	for _, place in ipairs({ { "on the frame", player }, { "one down", container }, { "two down", deep },
		{ "on the target", target }, { "in a party member", member }, { "on a boss", boss } }) do
		Round()
		local came = Region("PlayerModel", place[2])
		Round()
		Check("a model put " .. place[1] .. ": followed the same round", ns.ModelFollowed(came))
	end
	local newMember = Region("Frame", holder)
	local newModel = Region("PlayerModel", newMember)
	Round()
	Check("a new party member's face: the same round", ns.ModelFollowed(newModel))
	local boss2 = Region("Frame")
	local boss2Model = Region("PlayerModel", boss2)
	_G.Boss2TargetFrame = boss2
	Round()
	Check("a unit frame made later: the same round", ns.ModelFollowed(boss2Model))
	Round()
	ns.ReachEpoch = ns.ReachEpoch + 1 -- (a fight starts or ends)
	Check("a fight starting or ending: searched once", Round() and not Round())
	-- One model out, another in between two rounds: no count moves, the twelfth round finds it.
	Round()
	deep.kids[#deep.kids] = nil
	local swapped = Region("PlayerModel", deep)
	local rounds = 0
	repeat rounds = rounds + 1 Round() until ns.ModelFollowed(swapped) or rounds > 20
	Check("a model swapped for another: within twelve rounds", rounds <= 12, rounds)
	-- A frame that won't answer, or answers a secret: searched, no error.
	Round()
	local count = deep.GetNumChildren
	deep.GetNumChildren = function() error("not now") end
	local ok = pcall(Round)
	Check("a frame that won't answer: searched, no error", ok and reads > 0)
	Check("and the next round too", pcall(Round) and reads > 0)
	deep.GetNumChildren = function() return SECRET end
	Check("a secret count: searched, no error", pcall(Round) and reads > 0)
	Check("and the next round as well", pcall(Round) and reads > 0)
	deep.GetNumChildren = count
	Round()
	ns.perfOld = { portraitWalk = true }
	Check("the old way: every round", Round() and Round())
	ns.perfOld = nil
end

-- The audit kit's matrix: how many stepped rounds till a model that came is followed.
do
	local places = { frame = player, container = container, target = target, member = member, boss = boss }
	local cells = dofile("Tools/offline/matrix.lua").Run({
		name = "portrait-scan-gate",
		dims = { { "came", { "frame", "container", "target", "member", "boss", "newMember", "newFrame", "swapped" } } },
		cell = function(c)
			local came
			local into = places[c.came] or container
			if c.came == "swapped" then Region("PlayerModel", into) end
			Scan() -- (a whole search first: the rounds counted from it)
			if c.came == "newMember" then
				came = Region("PlayerModel", Region("Frame", holder))
			elseif c.came == "newFrame" then
				local frame = Region("Frame")
				_G.Boss3TargetFrame = frame
				came = Region("PlayerModel", frame)
			else
				if c.came == "swapped" then into.kids[#into.kids] = nil end
				came = Region("PlayerModel", into)
			end
			local rounds = 0
			ns.scanRound = true
			repeat rounds = rounds + 1 Scan() until ns.ModelFollowed(came) or rounds > 20
			ns.scanRound = nil
			return "round " .. rounds
		end,
		pins = { { "", "round 1" }, { "came=swapped", "round 12" } },
	})
	if nopins then return end
	fails = fails + (cells and cells.fails or 0)
end

print(fails == 0 and "OK" or ("FAILED " .. fails))
if fails > 0 then os.exit(1) end
-- luacheck: pop
