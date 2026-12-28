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

print(fails == 0 and "OK" or ("FAILED " .. fails))
if fails > 0 then os.exit(1) end
-- luacheck: pop
