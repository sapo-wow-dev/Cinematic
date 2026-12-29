-- Better Blizz Plates' class, party pointer, target and friend icons on
-- nameplates (Support/BetterBlizzPlates.lua). Offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/bbpicons.lua <forever|retail>
-- The first two ignore their plate's alpha, so stayed up over a plate that's
-- gone; the other two stayed where the bar was with only the name up.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
-- (The stand-in's hooks never run: here they do, on BBP and its icons alone.)
local hookable = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	local plain = hooksecurefunc
	hooksecurefunc = function(object, method, fn)
		if not hookable[object] then return plain(object, method, fn) end
		local was = object[method]
		object[method] = function(...)
			was(...)
			fn(...)
		end
	end
end)
ns.Reachable = function(frame) return frame ~= nil and not frame.forbidden end

local function Icon(alpha)
	local icon = CreateFrame("Frame")
	hookable[icon] = true
	icon.alpha, icon.sets, icon.points = alpha or 1, 0, {}
	icon.SetAlpha = function(self, a) self.alpha, self.sets = a, self.sets + 1 end
	icon.GetAlpha = function(self) return self.alpha end
	icon.ClearAllPoints = function(self) self.points = {} end
	icon.SetPoint = function(self, ...) self.points = { ... } end
	return icon
end
-- As BBP does it: made the first time they're drawn, on the unit frame.
BBP = {
	ClassIndicator = function(uf)
		uf.classIndicator = uf.classIndicator or Icon()
		uf.classIndicator:SetAlpha(uf.wantAlpha or 1)
	end,
	PartyPointer = function(uf)
		uf.partyPointer = uf.partyPointer or Icon()
		uf.partyPointer:SetAlpha(1)
	end,
	PlaceTargetIndicator = function(uf)
		local onName = uf.toName and true or false
		if uf.targetIndicator.bbpOnName == onName then return end
		uf.targetIndicator.bbpOnName = onName
		for _, each in ipairs({ { uf.targetIndicator, uf.side or "TOP" }, { uf.targetIndicatorMirror, "RIGHT" } }) do
			if each[1] then
				each[1]:ClearAllPoints()
				each[1]:SetPoint("CENTER", onName and uf.box or uf.healthBar, each[2], 1, 2)
			end
		end
	end,
	PositionFriendIndicator = function(uf)
		uf.friendIndicator:ClearAllPoints()
		uf.friendIndicator:SetPoint("RIGHT", uf.name, "LEFT", 0, 0)
	end,
}
hookable[BBP] = true
local function Plate()
	local plate = CreateFrame("Frame")
	local uf = CreateFrame("Frame", nil, plate)
	uf.healthBar = CreateFrame("Frame", nil, uf)
	uf.HealthBarsContainer, uf.name, uf.box = uf.healthBar, uf:CreateFontString(), uf:CreateFontString()
	uf.GetParent = function() return plate end
	plate.UnitFrame = uf
	return plate, uf
end

Kit.Check("without it: nothing set up", ns.RefreshPlateExtras == nil)
wow.Fire("ADDON_LOADED", "BetterBlizzPlates")
Kit.Check("with it: on", type(ns.RefreshPlateExtras) == "function")

local plate, uf = Plate()
uf.wantAlpha = 0.8
BBP.ClassIndicator(uf)
BBP.PartyPointer(uf)
Kit.Near("plate up: the class icon at its own opacity", uf.classIndicator.alpha, 0.8, 0.001)
ns.SetPlateAlpha(plate, 0.5)
Kit.Near("plate at half: the class icon with it", uf.classIndicator.alpha, 0.4, 0.001)
Kit.Near("plate at half: the pointer with it", uf.partyPointer.alpha, 0.5, 0.001)
ns.SetPlateAlpha(plate, 0)
Kit.Near("plate gone: no class icon", uf.classIndicator.alpha, 0, 0.001)
BBP.ClassIndicator(uf)
BBP.PartyPointer(uf)
Kit.Near("BBP draws it again: still gone", uf.classIndicator.alpha, 0, 0.001)
Kit.Near("BBP draws the pointer again: still gone", uf.partyPointer.alpha, 0, 0.001)
ns.SetPlateAlpha(plate, 1)
Kit.Near("plate back: at its own opacity", uf.classIndicator.alpha, 0.8, 0.001)
ns.SetPlateBody(plate, 0, 1)
Kit.Near("only the name: no class icon over the missing bar", uf.classIndicator.alpha, 0, 0.001)
Kit.Near("only the name: no pointer", uf.partyPointer.alpha, 0, 0.001)
ns.SetPlateBody(plate, 1, 0)
Kit.Near("the bar back: the pointer too", uf.partyPointer.alpha, 1, 0.001)

local words
local line2 = ns.PlateLine2Text
local other, of = Plate()
of.targetIndicator, of.targetIndicatorMirror, of.friendIndicator = Icon(), Icon(), Icon()
BBP.PlaceTargetIndicator(of)
BBP.PositionFriendIndicator(of)
Kit.Is("bar up: target where BBP has it", of.targetIndicator.points[2], of.healthBar)
words = CreateFrame("Frame")
ns.PlateLine2Text = function(p) return p == other and words or nil end
ns.SetPlateBody(other, 0, 1, 0, 0)
Kit.Is("only text: target on it", of.targetIndicator.points[2], words)
Kit.Is("only text: at BBP's side", of.targetIndicator.points[3], "TOP")
Kit.Is("only text: over its letters, not in them", of.targetIndicator.points[5], 8)
Kit.Is("only text: the second arrow, beside it, level", of.targetIndicatorMirror.points[5], 2)
Kit.Is("only text: the second arrow too", of.targetIndicatorMirror.points[2], words)
Kit.Is("only text: a gap beside it", of.targetIndicatorMirror.points[4], 5)
Kit.Is("only text: friend on it", of.friendIndicator.points[2], words)
Kit.Is("only text: a gap left of it", of.friendIndicator.points[4], -4)
Kit.Near("only text: at its strength", of.friendIndicator.alpha, 1, 0.001)
BBP.PositionFriendIndicator(of)
Kit.Is("BBP anchors it again: still on the text", of.friendIndicator.points[2], words)
of.toName = true
BBP.PlaceTargetIndicator(of)
Kit.Is("BBP's own by-the-name gap isn't doubled", of.targetIndicatorMirror.points[4], 1)
of.toName = nil
BBP.PlaceTargetIndicator(of)
ns.SetPlateBody(other, 0, 0.4, 0, 0)
Kit.Near("the text fading: with it", of.targetIndicator.alpha, 0.4, 0.001)
ns.SetPlateBody(other, 0.5, 1, 0, 0)
Kit.Near("the change of spot: at nothing", of.targetIndicator.alpha, 0, 0.001)
ns.SetPlateBody(other, 0, 1, 0, 0)
ns.db.bbpMoveIcons = false
ns.RefreshPlateLook(other)
Kit.Is("switch off: on BBP's spot", of.targetIndicator.points[2], of.healthBar)
Kit.Is("switch off: friend on BBP's", of.friendIndicator.points[2], of.name)
Kit.Near("switch off: at full", of.friendIndicator.alpha, 1, 0.001)
ns.db.bbpMoveIcons = true
ns.RefreshPlateLook(other)
Kit.Is("switch on: on the text again", of.friendIndicator.points[2], words)
ns.SetPlateBody(other, 1, 0)
Kit.Is("bar back: target on BBP's spot", of.targetIndicator.points[2], of.healthBar)
Kit.Is("bar back: as BBP anchors it", of.targetIndicatorMirror.points[4], 1)
ns.PlateLine2Text = line2

local sets = of.targetIndicator.sets
collectgarbage("collect")
collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 1000 do ns.RefreshPlateExtras(other) end
local kb = collectgarbage("count") - before
collectgarbage("restart")
Kit.Check("1000 looks with nothing changed: no garbage", kb < 2, ("%.2f KB"):format(kb))
Kit.Is("and no alpha set", of.targetIndicator.sets, sets)
of.forbidden = true
Kit.Check("a plate the game locks: left alone", pcall(ns.RefreshPlateExtras, other))
Kit.Done()
-- luacheck: pop
