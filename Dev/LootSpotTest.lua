-- /cine debug lootspot: why the loot window opens low, under the middle of the
-- screen (2026-12-09, Forever, gamepad UI on). The game's LootFrameMixin:Open
-- (Blizzard_UIPanels_Game/Mainline/LootFrame.lua) puts it at the cursor when
-- lootUnderMouse is on OR the gamepad UI is on: TOPLEFT at cursor x - 30,
-- cursor y + 50 (never under 350), in its own units; else ShowUIPanel + its
-- Edit Mode spot. Cinematic (QoL/CenterPanels.lua PlaceOther) moves it only to
-- a spot saved by a drag (panelSpots.LootFrame), and not with lootUnderMouse on.
-- A kit test (Dev/TestKit.lua), one loot:
--   1 loot   you loot a corpse; every SetPoint on the loot window is logged
--            with who called it, then where it ended up against the game's
--            cursor spot and Cinematic's saved spot: who placed it (PASS when
--            it's told apart, FAIL when neither explains the spot)
-- Into CinematicDB.lootSpotTestLog. Dev copy only.
local _, ns = ...

local watching = false
local calls = {} -- { who, cursor x, cursor y, point text }
local hooked = false

-- The first AddOns file in the stack that isn't this one: who moved it.
local function Caller()
	local stack = debugstack and debugstack(3, 12, 0) or ""
	for line in stack:gmatch("[^\n]+") do
		local file, at = line:match("AddOns[/\\]([^:%]\"]+%.lua)\"?%]?:(%d+)")
		if file and not file:find("LootSpotTest", 1, true) then
			return file .. ":" .. at
		end
	end
	return "(no addon file in the stack)"
end

local function Hook()
	if hooked or not (LootFrame and LootFrame.SetPoint) then
		return
	end
	hooked = true
	hooksecurefunc(LootFrame, "SetPoint", function(_, point, relativeTo, relativePoint, x, y)
		if not watching then
			return
		end
		local cx, cy = GetCursorPosition()
		local rel = relativeTo == nil and "nil" or relativeTo == UIParent and "UIParent"
			or (type(relativeTo) == "table" and relativeTo.GetName and relativeTo:GetName()) or tostring(relativeTo)
		calls[#calls + 1] = { who = Caller(), cx = cx, cy = cy,
			text = ("%s %s %s %s %s"):format(tostring(point), rel, tostring(relativePoint), tostring(x), tostring(y)) }
	end)
end

local function Round(v)
	return type(v) == "number" and math.floor(v * 10 + 0.5) / 10 or v
end

ns.TestKit.Define({
	name = "lootspot",
	key = "lootSpotTest",
	title = "Loot window spot",
	about = "where the loot window opens and who put it there (the game's cursor spot, its Edit Mode spot or Cinematic's saved one)",
	files = { "QoL/CenterPanels.lua" },
	-- (Run 1, qf26a, had it on: the game's cursor spot, proven. The report's
	-- screenshot had keyboard labels on the bars: the gamepad UI off.)
	gamepad = false,
	needs = "A corpse with loot nearby (kill a mob first), on the character from the screenshot if you can",
	steps = {
		{ key = "loot", title = "loot a corpse", run = function(r)
			Hook()
			wipe(calls)
			local padUI = _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled() == true or false
			local underMouse = GetCVarBool("lootUnderMouse")
			local db = ns.db or {}
			r:Fields("before", {
				lootUnderMouse = function() return GetCVar("lootUnderMouse") end,
				padUI = function() return padUI end,
				dragPanels = function() return ns.Setting("dragPanels") end,
				centerPanels = function() return ns.Setting("centerPanels") end,
				savedSpot = function()
					local spot = db.panelSpots and db.panelSpots.LootFrame
					if type(spot) ~= "table" then return tostring(spot) end
					local parts = {}
					for k, v in pairs(spot) do parts[#parts + 1] = k .. "=" .. tostring(Round(v)) end
					table.sort(parts)
					return table.concat(parts, " ")
				end,
				screen = function() return ("%s x %s, UI scale %s"):format(Round(UIParent:GetWidth()), Round(UIParent:GetHeight()), Round(UIParent:GetEffectiveScale())) end,
			})
			watching = true
			local how = r:WaitFor("Loot a corpse (open its loot window), the way you usually do", {
				events = { "LOOT_OPENED" },
				buttons = { "No corpse here" },
			})
			if how == "button" then
				watching = false
				return r:Skip("no corpse to loot")
			end
			r:Sleep(0.5) -- (Cinematic places again a frame later)
			watching = false
			for i, c in ipairs(calls) do
				r:Log(("SetPoint %d: %s by %s, cursor %s, %s"):format(i, c.text, c.who, tostring(Round(c.cx)), tostring(Round(c.cy))))
			end
			if #calls == 0 then
				r:Log("no SetPoint on the loot window while it opened")
			end
			local scale = LootFrame:GetEffectiveScale()
			local left, top = LootFrame:GetLeft(), LootFrame:GetTop()
			r:Fields("after", {
				points = function()
					local parts = {}
					for i = 1, ns.NumPoints(LootFrame) do
						local p, rel, rp, x, y = LootFrame:GetPoint(i)
						parts[#parts + 1] = ("%s %s %s %s %s"):format(tostring(p),
							rel == UIParent and "UIParent" or rel and rel.GetName and rel:GetName() or tostring(rel), tostring(rp), tostring(Round(x)), tostring(Round(y)))
					end
					return table.concat(parts, " | ")
				end,
				leftTop = function() return ("%s, %s (its units), scale %s"):format(tostring(Round(left)), tostring(Round(top)), tostring(Round(scale))) end,
				shown = function() return ns.Flag(LootFrame:IsShown()) end,
			})
			-- The game's cursor spot, from the cursor its own SetPoint saw.
			local gameCall
			for _, c in ipairs(calls) do
				if c.who:find("^Blizzard_") and c.text:find("^TOPLEFT nil BOTTOMLEFT") then gameCall = c end
			end
			local last = calls[#calls]
			local lastOurs = last and last.who:find("^Cinematic") ~= nil
			r:Shot("loot window", { behind = LootFrame })
			if lastOurs then
				r:Verdict(true, ("Cinematic placed it last (%s): its saved spot, not the game's"):format(last.who))
			elseif gameCall and (underMouse or padUI) then
				local wantX = gameCall.cx / scale - 30
				local wantY = math.max(gameCall.cy / scale + 50, 350)
				local near = left and top and math.abs(left - wantX) < 2 and math.abs(top - wantY) < 2
				r:Verdict(near, ("the game put it at the cursor (lootUnderMouse %s, gamepad UI %s): want %s, %s, is %s, %s"):format(
					tostring(underMouse), tostring(padUI), tostring(Round(wantX)), tostring(Round(wantY)), tostring(Round(left)), tostring(Round(top))))
			elseif not (underMouse or padUI) then
				r:Verdict(last == nil or last.who:find("^Blizzard_") ~= nil,
					("lootUnderMouse and the gamepad UI off: the game's Edit Mode spot, last moved by %s"):format(last and last.who or "nobody"))
			else
				r:Fail("neither the game's cursor spot nor Cinematic explains where it is: see the SetPoint lines")
			end
		end },
	},
})
