-- EllesmereUI's 3D portraits follow their frame's alpha (Support/EllesmereUI.lua,
-- FollowPortraits). Offline, on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/euiportraits.lua < /dev/null
-- Why: a model doesn't take its frame's alpha, so a faded frame left the face
-- up (a player, 2026-12-19; run q480f). Checked: the fade and back, EllesmereUI
-- writing its model up again while faded, its own dim not squared, its wrapper
-- on the player frame, secret alphas (no math), a portrait turned 3D later.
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
-- The stand-in's hooksecurefunc does nothing: a real one for the frames made
-- here (the rest left unhooked, as in every other check).
local mine, hooks = {}, 0
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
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

local function Region(kind, name, parent)
	local region = CreateFrame(kind, name, parent or UIParent)
	local alpha = 1
	mine[region] = true
	region.SetAlpha = function(_, a) alpha = a end
	region.GetAlpha = function() return alpha end
	return region
end

local function Unit(name, wrapped)
	local wrap = wrapped and Region("Frame", nil) or nil
	local frame = Region("Frame", "EllesmereUIUnitFrames_" .. name, wrap)
	_G["EllesmereUIUnitFrames_" .. name] = frame
	frame._visWrap = wrap
	frame.Portrait = { backdrop = {} }
	return frame, wrap
end

local player = Unit("Player", true)
local target = Unit("Target")
local focus = Unit("Focus") -- (2D: no model yet)
local playerModel, targetModel = Region("PlayerModel", nil, player), Region("PlayerModel", nil, target)
player.Portrait.backdrop._3d, target.Portrait.backdrop._3d = playerModel, targetModel

local scanners = {}
local AddScanner = ns.AddScanner
ns.AddScanner = function(fn) scanners[#scanners + 1] = fn return AddScanner(fn) end
local loaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "EllesmereUIUnitFrames" or loaded(name) end
IsAddOnLoaded = C_AddOns.IsAddOnLoaded
wow.Fire("ADDON_LOADED", "EllesmereUIUnitFrames")

local function Alpha(region) return region:GetAlpha() end

target:SetAlpha(0)
Check("target faded: its face too", Alpha(targetModel) == 0, Alpha(targetModel))
targetModel:SetAlpha(1) -- (EllesmereUI's pass on a target change)
Check("EllesmereUI writes it up while faded: held down", Alpha(targetModel) == 0, Alpha(targetModel))
target:SetAlpha(1)
Check("target back: the face with it", Alpha(targetModel) == 1, Alpha(targetModel))
-- EllesmereUI's own dim: frame, then model, the same value.
target:SetAlpha(0.5)
targetModel:SetAlpha(0.5)
Check("its own dim isn't squared", Alpha(targetModel) == 0.5, Alpha(targetModel))
target:SetAlpha(1)
targetModel:SetAlpha(0) -- (its hidden state, the frame's alpha ours)
Check("hidden by EllesmereUI stays hidden", Alpha(targetModel) == 0, Alpha(targetModel))
target:SetAlpha(1)
Check("and after our next write", Alpha(targetModel) == 0, Alpha(targetModel))
targetModel:SetAlpha(1)
Check("shown again by EllesmereUI", Alpha(targetModel) == 1, Alpha(targetModel))

-- The player frame, inside EllesmereUI's wrapper.
playerModel:SetAlpha(0.5) -- (the wrapper at 0.5, mirrored onto the model)
Check("player: the wrapper's dim stays", Alpha(playerModel) == 0.5, Alpha(playerModel))
player:SetAlpha(0.5)
Check("player: both dims", Alpha(playerModel) == 0.25, Alpha(playerModel))
player:SetAlpha(0)
Check("player faded: its face too", Alpha(playerModel) == 0, Alpha(playerModel))
player:SetAlpha(SECRET)
Check("a secret frame alpha goes on as it is", Alpha(playerModel) == SECRET, Alpha(playerModel))
playerModel:SetAlpha(0)
Check("hidden by the wrapper beats a secret", Alpha(playerModel) == 0, Alpha(playerModel))
playerModel:SetAlpha(SECRET) -- (EllesmereUI's own secret curve)
player:SetAlpha(1)
Check("its secret kept while our alpha is 1", Alpha(playerModel) == SECRET, Alpha(playerModel))
player:SetAlpha(0)
Check("our fade over its secret", Alpha(playerModel) == 0, Alpha(playerModel))

-- A portrait turned 3D while its frame is faded: found by the next scan.
focus:SetAlpha(0)
local focusModel = Region("PlayerModel", nil, focus)
focus.Portrait.backdrop._3d = focusModel
for _, scan in ipairs(scanners) do scan() end
Check("a later 3D portrait follows on the scan", Alpha(focusModel) == 0, Alpha(focusModel))
focus:SetAlpha(1)
Check("and comes back", Alpha(focusModel) == 1, Alpha(focusModel))

local before = hooks
for _, scan in ipairs(scanners) do scan() end
Check("a scan hooks nothing twice", hooks == before, hooks)

print(fails == 0 and "OK" or (fails .. " FAILED"))
-- luacheck: pop
