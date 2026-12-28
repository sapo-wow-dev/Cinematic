-- Spoken's speaker's head goes with its narrator window (Support/Spoken.lua), offline:
--   python -I Tools/offline/run.py Tools/offline/spokenhead.lua < /dev/null
-- Why: the head is a 3D model, which doesn't take its window's alpha, and stayed
-- up alone round the faded window (a player, 2026-11-17; the addon kit's miss
-- spoken-3d-head). Checked: down with the window, held down as Spoken writes it
-- up, back with it, one made later; not written by FadeDetached.lua as well.
-- luacheck: push ignore 111 112 113 121 122
local mine = {}
local _, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	local stand = hooksecurefunc
	hooksecurefunc = function(object, method, fn)
		if not mine[object] then return stand(object, method, fn) end
		local was = object[method]
		rawset(object, method, function(...)
			was(...)
			fn(...)
		end)
	end
end)
local failed = 0
local function Check(name, ok, detail)
	if not ok then failed = failed + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local function Region(kind, name, parent)
	local f = CreateFrame(kind, name, parent or UIParent)
	local alpha = 1
	mine[f] = true
	rawset(f, "GetName", function() return name end)
	rawset(f, "SetAlpha", function(_, a) alpha = a end)
	rawset(f, "GetAlpha", function() return alpha end)
	rawset(f, "GetEffectiveAlpha", function() return alpha * (parent and parent:GetEffectiveAlpha() or 1) end)
	return f
end
local window, minimal = Region("Frame", "SpokenPlayerFrame"), Region("Frame", "SpokenMinimalPlayerFrame")
_G.SpokenPlayerFrame, _G.SpokenMinimalPlayerFrame = window, minimal
local head = Region("PlayerModel", nil)
window.portrait, minimal.portrait = { model = head }, {}
local Portrait = { Configure = function() end }
mine[Portrait] = true
rawset(_G, "SpokenEnv", { Portrait = Portrait })
-- luacheck: pop
wow.Fire("ADDON_LOADED", "Spoken")
window:SetAlpha(0.5)
Check("half way: the head too", head:GetAlpha() == 0.5, head:GetAlpha())
window:SetAlpha(0)
Check("hidden: the head too", head:GetAlpha() == 0, head:GetAlpha())
head:SetAlpha(1)
Check("Spoken writes it up while hidden: held down", head:GetAlpha() == 0, head:GetAlpha())
window:SetAlpha(1)
Check("back: the head too", head:GetAlpha() == 1, head:GetAlpha())
local late = Region("PlayerModel", nil)
minimal.portrait.viewport = { model = late }
minimal:SetAlpha(0)
Portrait.Configure()
Check("one made with a later line: down with its window", late:GetAlpha() == 0, late:GetAlpha())
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
