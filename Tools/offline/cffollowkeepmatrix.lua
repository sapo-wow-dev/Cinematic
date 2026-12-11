-- Controller Forever's skins setting a game frame's alpha the first time:
-- the frame followed from then on, let go at the alpha it just set (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-cf-follow-keeps-alpha.md):
--   python -I Tools/offline/run.py Tools/offline/cffollowkeepmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cffollowkeepmatrix.lua forever --base <ref>
-- Its skins call frame:SetAlpha(a), then Skins.windowAlphaSet(frame, a)
-- (Skins.lua:6066), which Support/ControllerForever.lua post-hooks. A frame
-- CineMode fades (following its own alpha or not), faded or shown, its first
-- such write or a later one, in a fight or not, at 50% or full. Each cell:
-- the frame right after its write (now), and once CineMode has it again and
-- lets go (back). Right: both are what it set (CineMode's fade on top while
-- faded); never the alpha it had before its write.

local client = arg and arg[1] or "forever"
local combat = false

-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	InCombatLockdown = function() return combat end
	-- (Real hooks only on the stand-in's tables and the test frames.)
	local plain = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_cfHook") then
			local old = target[method]
			target[method] = function(...)
				old(...)
				fn(...)
			end
			return
		end
		return plain(target, method, fn)
	end
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")

ns.Print = function() end
ns.db.handleFrames = true
ns.db.handleAddonFrames = true -- (the test frames are "extra:" ones)
ns.MarkChatHolders = function() end
pcall(ns.SyncSwitches)

-- The stand-in Controller Forever: its skins only.
local skins = { _cfHook = true }
function skins.windowAlphaSet() end
rawset(_G, "ControllerForever", { Skins = skins, Layout = { _cfHook = true } })
rawset(_G, "ControllerForeverDB", {})
local IsLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "ControllerForever" or IsLoaded(name) end -- luacheck: ignore 122
wow.Fire("ADDON_LOADED", "ControllerForever")

-- Its skin's write (Skins.lua: SetAlpha, then windowAlphaSet).
local function SkinSets(frame, alpha)
	frame:SetAlpha(alpha)
	skins.windowAlphaSet(frame, alpha)
end

local function Managed(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and not entry.removed then return entry end
	end
	return nil
end

local n = 0
local function Made(own)
	n = n + 1
	local name = "CFFollowFrame" .. n
	local frame = CreateFrame("Frame", name, UIParent)
	rawset(frame, "_cfHook", true)
	rawset(frame, "_a", 1)
	rawset(frame, "SetAlpha", function(self, alpha) rawset(self, "_a", alpha) end)
	rawset(frame, "GetAlpha", function(self) return rawget(self, "_a") end)
	rawset(frame, "GetEffectiveAlpha", function(self) return rawget(self, "_a") end)
	ns.AddFoundFrame(frame, "extra:" .. name, own, false)
	return frame, name
end

local function A(v) return type(v) == "number" and ("%.2f"):format(v) or tostring(v) end

Matrix.Run({
	name = "cf-follow-keeps-alpha",
	fixed = { client = client },
	dims = {
		{ "own", { "no", "yes" } },        -- CineMode followed its own alpha already (chat) or not (unit frames)
		{ "follow", { "first", "again" } }, -- its first write this session, or a later one
		{ "state", { "shown", "faded" } },  -- CineMode's fade on it as it writes
		{ "fight", { "no", "yes" } },
		{ "set", { "half", "full" } },
	},
	cell = function(c)
		combat = false
		local frame, name = Made(c.own == "yes")
		if not Managed(frame) then return "not faded at the start" end
		if c.follow == "again" then
			SkinSets(frame, 1) -- (its first write: followed from then on)
			if not Managed(frame) then ns.AddFoundFrame(frame, "extra:" .. name, c.own == "yes", false) end
		end
		local entry = Managed(frame)
		if not entry then return "not faded again" end
		ns.SetEntryAlpha(entry, c.state == "faded" and 0 or 1)
		combat = c.fight == "yes"
		SkinSets(frame, c.set == "half" and 0.5 or 1)
		local now = frame:GetAlpha()
		combat = false
		if not Managed(frame) then ns.AddFoundFrame(frame, "extra:" .. name, c.own == "yes", false) end
		entry = Managed(frame)
		if entry then ns.SetEntryAlpha(entry, 1) end
		return ("now=%s back=%s"):format(A(now), A(frame:GetAlpha()))
	end,
	pins = {
		-- (Shown: what it set, now and after.)
		{ "state=shown set=half", "now=0.50 back=0.50" },
		{ "state=shown set=full", "now=1.00 back=1.00" },
		-- (Faded, its first write: let go at what it set, which shows till
		-- CineMode fades it again from there.)
		{ "state=faded follow=first set=half", "now=0.50 back=0.50" },
		{ "state=faded follow=first set=full", "now=1.00 back=1.00" },
		-- (Faded, followed already: its write taken, the fade kept on top.)
		{ "state=faded follow=again set=half", "now=0.00 back=0.50" },
		{ "state=faded follow=again set=full", "now=0.00 back=1.00" },
	},
})
