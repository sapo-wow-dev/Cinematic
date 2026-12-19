-- EllesmereUI's 3D portraits, every state of the three alphas (the audit
-- kit's matrix; fix card Tools/audits/2026-12-19-eui-portrait-secret-back.md):
--   python -I Tools/offline/run.py Tools/offline/euiportraitmatrix.lua [forever|retail] < /dev/null
-- "theirs" is what EllesmereUI last wrote on the model, "prior" our frame's
-- alpha before this one, "ours" the frame's now, "wrapped" the player frame.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, {
	__tostring = function() return "secret" end,
	__mul = function() error("math on a secret") end,
	__lt = function() error("compare on a secret") end,
	__le = function() error("compare on a secret") end,
})
local mine = {}
local _, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	issecretvalue = function(value) return value == SECRET end
	local stand = hooksecurefunc
	hooksecurefunc = function(object, method, fn)
		if not mine[object] then return stand(object, method, fn) end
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
local units = {}
for _, u in ipairs({ { "yes", "Player", true }, { "no", "Target" } }) do
	local wrap = u[3] and Region("Frame", nil) or nil
	local frame = Region("Frame", "EllesmereUIUnitFrames_" .. u[2], wrap)
	_G["EllesmereUIUnitFrames_" .. u[2]] = frame
	frame._visWrap = wrap
	local model = Region("PlayerModel", nil, frame)
	frame.Portrait = { backdrop = { _3d = model } }
	units[u[1]] = { frame = frame, model = model }
end
local loaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "EllesmereUIUnitFrames" or loaded(name) end
IsAddOnLoaded = C_AddOns.IsAddOnLoaded
wow.Fire("ADDON_LOADED", "EllesmereUIUnitFrames")

local VALUES = { ["0"] = 0, half = 0.5, ["1"] = 1, secret = SECRET }
local function Say(a) return a == SECRET and "secret" or tostring(a) end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "eui-portrait",
	fixed = { client = client },
	dims = {
		{ "wrapped", { "yes", "no" } },
		{ "theirs", { "0", "half", "1", "secret" } },
		{ "prior", { "0", "half", "1" } },
		{ "ours", { "0", "half", "1", "secret" } },
	},
	cell = function(c)
		local unit = units[c.wrapped]
		unit.model:SetAlpha(VALUES[c.theirs])
		unit.frame:SetAlpha(VALUES[c.prior])
		unit.frame:SetAlpha(VALUES[c.ours])
		return Say(unit.model:GetAlpha())
	end,
	expect = function(c)
		local theirs, ours = VALUES[c.theirs], VALUES[c.ours]
		if theirs == 0 then return "0" end
		if ours == SECRET then return "secret" end
		if theirs == SECRET then return ours >= 1 and "secret" or Say(ours) end
		if c.wrapped == "yes" then return Say(theirs * ours) end
		return Say(math.min(theirs, ours))
	end,
})
-- luacheck: pop
