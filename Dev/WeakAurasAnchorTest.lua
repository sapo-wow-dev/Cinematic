-- WeakAuras / ForeverAuras: do auras hide by the Find frames row "@<addon>"
-- (an addon's unnamed frames on UIParent, FrameGuess.lua ScanUnnamed), and by
-- which anchor? (/cine debug waanchor). Dev copy only.
--
-- The player report (a Wago import that "won't hide though it says hidden"):
-- the Inspect tooltip on an aura read "@ForeverAuras HIDDEN" with the auras
-- up. An aura is parented to the frame it is anchored to (WeakAuras.lua
-- Private.AnchorFrame; ForeverAuras.lua:7732 the same): UIPARENT puts it on
-- UIParent as an unnamed frame (the "@" row's), Select Frame puts it under
-- that frame, Screen under WeakAurasFrame.
--
-- It makes one small icon aura a anchor kind that really shows (a custom
-- trigger run every frame), ticks the "@<addon>" row as the Find
-- frames Add does (db.extraFrames), hides that row and reads each icon's
-- effective alpha over six seconds, then sets an icon's own alpha back to 1 as
-- an addon does, and counts how many of the player's own shown auras stay up,
-- by anchor type. Everything it makes is deleted and the row put back
-- (putBack covers a /reload mid-run).
local _, ns = ...

local PREFIX = "CineWATest "
local EVENT = "FRAME_UPDATE" -- (its custom trigger runs every frame, so it needs no event of ours)
-- id suffix, anchor settings, what it stands for
local KINDS = {
	{ "screen", { anchorFrameType = "SCREEN" }, "Screen (the default)" },
	{ "uiparent", { anchorFrameType = "UIPARENT" }, "UIParent" },
	{ "select", { anchorFrameType = "SELECTFRAME", anchorFrameFrame = "PlayerFrame" }, "Select Frame (PlayerFrame), parent to it" },
	{ "selectNoParent", { anchorFrameType = "SELECTFRAME", anchorFrameFrame = "PlayerFrame", anchorFrameParent = false },
		"Select Frame (PlayerFrame), not parented to it" },
	{ "mouse", { anchorFrameType = "MOUSE" }, "Mouse" },
}

local function WA() return _G.WeakAuras end
-- WeakAuras, or its Forever port (ForeverAuras: the same global WeakAuras and
-- WeakAurasFrame, its own addon folder and saved table).
local function Up() return ns.AddonUp("WeakAuras") or ns.AddonUp("ForeverAuras") end
local function AddonName() return ns.AddonUp("ForeverAuras") and "ForeverAuras" or "WeakAuras" end
local function RowName() return ns.UNNAMED_PREFIX .. AddonName() end
-- The addon's own row for WeakAurasFrame (Support/WeakAuras.lua).
local function NamedKey() return ns.AddonUp("ForeverAuras") and "foreverauras" or "weakauras" end
local function Saved()
	local saved = _G.WeakAurasSaved or _G.ForeverAurasSaved
	return saved and saved.displays
end

local function Effective(frame)
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(frame:IsVisible()) and alpha or 0
end

local function ForceRow(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function Ids()
	local ids = {}
	for _, kind in ipairs(KINDS) do ids[#ids + 1] = PREFIX .. kind[1] end
	return ids
end

local function DeleteAll()
	local wa, n = WA(), 0
	if not (wa and wa.GetData and wa.Delete) then return 0 end
	for _, id in ipairs(Ids()) do
		local data = wa.GetData(id)
		if data then
			pcall(wa.Delete, data)
			n = n + 1
		end
	end
	return n
end

-- An icon that shows by itself: its trigger runs every frame and stays on.
local function Make(id, extra)
	local data = {
		id = id, regionType = "icon", width = 40, height = 40,
		xOffset = 0, yOffset = 0, anchorPoint = "CENTER", selfPoint = "CENTER",
		triggers = { { trigger = { type = "custom", custom_type = "status", check = "event", events = EVENT,
			custom = "function() return true end", custom_hide = "custom" },
			untrigger = { custom = "function() return false end" } } },
	}
	for k, v in pairs(extra) do data[k] = v end
	return data
end

-- The parent chain of a region, by name up to UIParent.
local function Chain(frame)
	local parts, guard = {}, 0
	while frame and guard < 12 do
		guard = guard + 1
		parts[#parts + 1] = frame:GetName() or (frame.GetObjectType and frame:GetObjectType()) or "?"
		if frame == UIParent then break end
		frame = frame:GetParent()
	end
	return table.concat(parts, " < ")
end

-- Each icon's region, shown and with its chain.
local function Regions()
	local wa, list = WA(), {}
	for _, kind in ipairs(KINDS) do
		list[#list + 1] = { kind = kind, region = wa.GetRegion(PREFIX .. kind[1]) }
	end
	return list
end

-- The player's own shown auras by anchor type: how many, how many still up.
local function RealCounts()
	local wa, counts = WA(), {}
	for id, data in pairs(Saved() or {}) do
		if type(id) == "string" and id:sub(1, #PREFIX) ~= PREFIX and type(data) == "table" and wa.GetRegion then
			local region = wa.GetRegion(id)
			if region and ns.Flag(region:IsShown()) and data.regionType ~= "group" and data.regionType ~= "dynamicgroup" then
				local key = tostring(data.anchorFrameType) .. (data.anchorFrameParent == false and " (no parent)" or "")
				local entry = counts[key] or { shown = 0, up = 0, names = {} }
				counts[key] = entry
				entry.shown = entry.shown + 1
				local alpha = Effective(region)
				if alpha == nil or alpha > 0.05 then
					entry.up = entry.up + 1
					if #entry.names < 3 then entry.names[#entry.names + 1] = id .. " [" .. Chain(region) .. "]" end
				end
			end
		end
	end
	return counts
end

ns.TestKit.Define({
	name = "waanchor",
	key = "waAnchorTest",
	title = "WeakAuras anchors and the @addon row",
	about = "which auras (by anchor) the Find frames @ForeverAuras / @WeakAuras row hides, and whether they stay hidden",
	needs = "ForeverAuras (Forever) or WeakAuras on",
	gamepad = false,
	context = function()
		return ("WeakAuras up: %s, ForeverAuras up: %s, WeakAurasFrame: %s, Always default: %s"):format(
			tostring(ns.AddonUp("WeakAuras")), tostring(ns.AddonUp("ForeverAuras")),
			tostring(_G.WeakAurasFrame ~= nil), tostring(ns.db.addonDefaultAlways))
	end,
	putBack = function(extra)
		local said = {}
		local key = extra.waRowName
		if key and extra.waRow ~= nil then
			local was = extra.waRow
			ForceRow("extra:" .. key, nil)
			ns.db.extraFrames[key] = was.extra or nil
			ns.db.ignoredFrames[key] = was.ignored or nil
			ns.RemoveGroupFrames("extra:" .. key)
			ns.BuildManagedList()
			said[#said + 1] = "the " .. key .. " row put back"
		end
		local named = extra.waNamedKey
		if named and extra.waNamedForce ~= nil then
			local was = extra.waNamedForce
			ForceRow("addon:" .. named, was ~= "<nil>" and was or nil)
			local on = extra.waNamedOn
			ns.SetAddonFramesOn(named, on ~= "<nil>" and on or nil)
			said[#said + 1] = "the " .. named .. " row put back"
		end
		if extra.waMade then
			said[#said + 1] = DeleteAll() .. " test auras deleted"
		end
		return #said > 0 and table.concat(said, "; ") or nil
	end,
	steps = {
		{ key = "make", title = "icons that show, one a anchor kind", run = function(r)
			local wa = WA()
			if not (Up() and wa and wa.Add and wa.ScanEvents and _G.WeakAurasFrame) then
				r:Fail("WeakAuras / ForeverAuras isn't loaded")
				return
			end
			local key = RowName()
			r:Keep("waRowName", key)
			r:Keep("waRow", { extra = ns.db.extraFrames[key] or false, ignored = ns.db.ignoredFrames[key] or false })
			r:Log(("row %s before: added %s, ignored %s, known by Find frames %s"):format(key,
				tostring(ns.db.extraFrames[key] or false), tostring(ns.db.ignoredFrames[key] or false),
				tostring(ns.db.foundFrames[key] ~= nil)))
			r:Keep("waMade", true)
			DeleteAll()
			for _, kind in ipairs(KINDS) do
				local data = Make(PREFIX .. kind[1], kind[2])
				local ok, err = pcall(wa.Add, data)
				r:Log(("made %s (%s): %s"):format(data.id, kind[3], ok and "ok" or tostring(err)))
			end
			r:Sleep(1)
			wa.ScanEvents(EVENT)
			r:Sleep(2)
			r:Log(("loaded: %s"):format(wa.IsAuraLoaded and tostring(wa.IsAuraLoaded(PREFIX .. "screen")) or "no IsAuraLoaded"))
			local up = 0
			for _, item in ipairs(Regions()) do
				local region = item.region
				if region and ns.Flag(region:IsShown()) then
					up = up + 1
					r:Log(("  %s: shown, alpha %s, chain %s"):format(item.kind[3], tostring(region:GetAlpha()), Chain(region)))
				else
					r:Log(("  %s: NOT shown%s"):format(item.kind[3], region and "" or " (no region)"))
				end
			end
			r:Verdict(up == #KINDS, ("the %d test icons show (%d)"):format(#KINDS, up))
		end },
		{ key = "named", title = "the addon's own row (hands off)", seconds = 14, run = function(r)
			if not WA() or not WA().GetRegion then r:Skip("no WeakAuras API") return end
			local key = NamedKey()
			local known
			for _, item in ipairs(ns.ADDON_FRAMES) do
				if item.key == key then known = item end
			end
			r:Verdict(known ~= nil, ("the row %s exists (Support/WeakAuras.lua)"):format(key))
			if not known then return end
			r:Keep("waNamedKey", key)
			r:Keep("waNamedForce", ns.db.frameForce["addon:" .. key] or "<nil>")
			local on = ns.db.addonFrames[key]
			r:Keep("waNamedOn", on == nil and "<nil>" or on)
			-- (New addon rows start Always: on for the run.)
			ns.SetAddonFramesOn(key, true)
			ns.BuildManagedList()
			r:Sleep(1)
			ForceRow("addon:" .. key, "show")
			r:Sleep(2)
			local before = RealCounts()
			ForceRow("addon:" .. key, "hide")
			r:Sleep(3)
			r:Log(("row %s hidden: WeakAurasFrame alpha %s, effective %s"):format(key,
				tostring(_G.WeakAurasFrame:GetAlpha()), tostring(_G.WeakAurasFrame:GetEffectiveAlpha())))
			for _, item in ipairs(Regions()) do
				if item.region then
					r:Log(("  %s: effective %s"):format(item.kind[3], tostring(Effective(item.region))))
				end
			end
			local after = RealCounts()
			local total, up = 0, 0
			for anchor, entry in pairs(after) do
				total, up = total + entry.shown, up + entry.up
				r:Log(("  your auras anchored %s: %d shown, %d still up (row shown: %d up)"):format(anchor, entry.shown, entry.up,
					before[anchor] and before[anchor].up or 0))
				for _, name in ipairs(entry.names) do r:Log("    still up: " .. name) end
			end
			local screen = after.SCREEN
			r:Verdict(screen == nil or screen.up == 0, ("the row hides every Screen-anchored aura of yours (%s up of %s shown)"):format(
				screen and screen.up or 0, screen and screen.shown or 0))
			r:Verdict(_G.WeakAurasFrame:GetAlpha() < 0.05, "WeakAurasFrame is faded by the row")
			ForceRow("addon:" .. key, nil)
			r:Sleep(1)
		end },
		{ key = "row", title = "tick the row, hide it, six seconds (hands off)", seconds = 30, run = function(r)
			if not WA() or not WA().GetRegion then r:Skip("no WeakAuras API") return end
			local key = RowName()
			-- As the Find frames Add does: an added frame (its Default row's
			-- Always is left out, so the row can be forced).
			ns.db.extraFrames[key] = true
			ns.db.ignoredFrames[key] = nil
			ns.BuildManagedList()
			r:Sleep(2)
			r:Log(("row %s ticked: Find frames knows it %s"):format(key, tostring(ns.db.foundFrames[key] ~= nil)))
			ForceRow("extra:" .. key, "show")
			r:Sleep(2)
			for _, item in ipairs(Regions()) do
				if item.region then
					r:Log(("  row shown, %s: effective %s, in the fade list %s"):format(item.kind[3],
						tostring(Effective(item.region)), tostring(ns.IsFaded(item.region))))
				end
			end
			local counts = RealCounts()
			ForceRow("extra:" .. key, "hide")
			for _, at in ipairs({ 1, 2, 4, 6 }) do
				r:Sleep(at == 1 and 1 or (at == 2 and 1 or 2))
				for _, item in ipairs(Regions()) do
					if item.region then
						r:Log(("  row hidden %ds, %s: effective %s, own alpha %s, in the fade list %s"):format(at, item.kind[3],
							tostring(Effective(item.region)), tostring(item.region:GetAlpha()), tostring(ns.IsFaded(item.region))))
					end
				end
			end
			for _, item in ipairs(Regions()) do
				if item.region then
					local alpha = Effective(item.region)
					r:Verdict(alpha ~= nil and alpha < 0.05, ("%s is hidden by the row (%s) [chain %s]"):format(item.kind[3],
						tostring(alpha), Chain(item.region)))
				end
			end
			-- An addon setting its own alpha again: does it come back?
			local ui = WA().GetRegion(PREFIX .. "uiparent")
			if ui then
				ui:SetAlpha(1)
				r:Sleep(0.1)
				r:Log("  the UIParent icon's alpha set to 1 by hand, at once: effective " .. tostring(Effective(ui)))
				r:Sleep(2)
				local alpha = Effective(ui)
				r:Verdict(alpha ~= nil and alpha < 0.05, ("the UIParent icon is hidden again after its own SetAlpha(1) (%s)"):format(tostring(alpha)))
			end
			-- The player's own auras (shown) with the row hidden.
			local after = RealCounts()
			for anchor, entry in pairs(after) do
				local before = counts[anchor]
				r:Log(("  your auras anchored %s: %d shown, %d still up with the row hidden (row shown: %d up)"):format(anchor,
					entry.shown, entry.up, before and before.up or 0))
				for _, name in ipairs(entry.names) do r:Log("    still up: " .. name) end
			end
			if next(after) == nil then r:Log("  none of your own auras are shown") end
			ForceRow("extra:" .. key, nil)
			r:Sleep(1)
		end },
		{ key = "clean", title = "the test auras deleted", run = function(r)
			r:Log(DeleteAll() .. " test auras deleted")
			r:Sleep(1)
			local left = 0
			if WA() and WA().GetData then
				for _, id in ipairs(Ids()) do
					if WA().GetData(id) then left = left + 1 end
				end
			end
			r:Verdict(left == 0, "none of the test auras are left (" .. left .. ")")
		end },
	},
})
