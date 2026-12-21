-- /cine debug secondmap: what's left of the minimap at alpha 0 in its place
-- (the user, 2026-12-21, catching nodes while it's faded). Ledger:
-- Tools/tests/second-map.md.
-- A second minimap was tried both ways and the game refuses both, CreateFrame
-- (run q1f2c) and a <Minimap> in addon XML (rule
-- forever.minimap.no-second-minimap), so neither is asked again.
-- Into CinematicDB.secondMapTestLog. Dev copy only.
local _, ns = ...

local alphas -- the minimap's and its cluster's alpha, while faded

local function Unfade()
	if not alphas then return end
	Minimap:SetAlpha(alphas[1])
	if _G.MinimapCluster then _G.MinimapCluster:SetAlpha(alphas[2]) end
	alphas = nil
end

ns.TestKit.Define({
	name = "secondmap",
	key = "secondMapTest",
	title = "Faded minimap's dots",
	about = "what stays on screen with the minimap invisible in its place",
	needs = "Outdoors, standing where your minimap shows a dot",
	files = { "Dev/SecondMapTest.lua" },
	putBack = function()
		Unfade()
		return "the minimap shown"
	end,
	steps = {
		{ key = "dots", title = "the minimap invisible: what's left",
			proven = "secondmap run q1f2c (2026-12-21): a gold dot, the arrow and the quest areas stayed",
			run = function(r)
				r:Shot("the minimap as normal", { behind = Minimap })
				local cluster = _G.MinimapCluster
				alphas = { Minimap:GetAlpha(), cluster and cluster:GetAlpha() or 1 }
				Minimap:SetAlpha(0)
				if cluster then cluster:SetAlpha(0) end
				r:Sleep(2)
				r:Fields("faded", {
					alpha = function() return Minimap:GetEffectiveAlpha() end,
					scale = function() return Minimap:GetEffectiveScale() end,
					shown = function() return Minimap:IsVisible() end,
				})
				r:Shot("the minimap at alpha 0, in its place", { behind = Minimap })
				Unfade()
			end },
	},
})
