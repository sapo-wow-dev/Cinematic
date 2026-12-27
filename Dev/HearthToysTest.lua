-- /cine debug hearthtoys: the hearthstone toys and your house trips count as
-- a Hearthstone for the tele camera and Teleport Vision (a player
-- 2026-11-28: no portal with a hearthstone toy, nor going to a friend's
-- house). Steps:
--   1 toys    hands off: every toy in DepartCast.lua's HEARTH_ITEMS: its name,
--             its spell (asked from the game by item), owned or not, and
--             whether it counts now and whether it did by name alone before
--   2 toy     YOUR TURN: use one of your hearthstone toys and let it take you
--             (or Skip step): the cast counted as a Hearthstone, the portal
--             shown
--   page      hands off: Teleport Vision's page (2026-12-24): each row opened and shot, its picture's
--             whole cast played, and its Camera eye's pretend cast: does the camera turn and zoom
--   cast      YOUR TURN: your plain Hearthstone with the page's Camera off: the portal shows anyway (B63),
--             the camera stays, the cast bar and tooltip fade, all back after
--   secret    YOUR TURN: your plain Hearthstone with your player frame and a red square on the Hidden while
--             teleporting list, both with an alpha that reads secret (B251: it stopped Cinematic): both gone during
--             the cast, both back after, no error
--   3 house   YOUR TURN, retail: Teleport Home from the Housing Dashboard, or
--             visit a friend's house (or Skip step / "No cast bar"): which
--             C_Housing calls are watched, every cast that starts, and
--             whether it counted
-- Into CinematicDB.hearthToysTestLog. Dev copy only.
local _, ns = ...

local function SpellName(id)
	local ok, name = pcall(function()
		return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or (GetSpellInfo(id))
	end)
	return ok and name or nil
end
local function ItemName(id)
	local ok, name = pcall(function() return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
		or (GetItemInfo(id)) end)
	return ok and name or nil
end
local function Owned(id)
	local ok, has = pcall(_G.PlayerHasToy or error, id)
	if ok and has then return true end
	local okCount, count = pcall(C_Item and C_Item.GetItemCount or _G.GetItemCount or error, id)
	return okCount and type(count) == "number" and count > 0
end
-- Counted by name alone, as before the toy list: "Hearthstone" in it, or "Teleport:" first.
local function ByNameAlone(name)
	if not name then return false end
	local hearth, example = SpellName(8690), SpellName(3561)
	if hearth and name:find(hearth, 1, true) then return true end
	local colon = example and example:find(":", 1, true)
	return colon ~= nil and name:sub(1, colon) == example:sub(1, colon)
end

-- A new cast of a toy or house trip, waited for; logs every cast start meanwhile.
local function WaitForCast(r, text, buttons, wanted)
	local starts = {}
	local watcher = CreateFrame("Frame")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	watcher:SetScript("OnEvent", function(_, event, _, _, spellID)
		starts[#starts + 1] = ("%s at %.2f %s %s -> %s"):format(event:gsub("UNIT_SPELLCAST_", ""), GetTime(), tostring(spellID),
			tostring(SpellName(spellID)), tostring(ns.DepartEventOf(spellID)))
	end)
	local before, shownDuring = ns.departCast, false
	local woke, label = r:WaitFor(text, { buttons = buttons, check = function()
		local cast = ns.departCast
		if cast and cast ~= before and wanted and not wanted(cast) then before = cast return false end
		if cast and cast ~= before and not cast.done and ns.TeleportVisionShown() then shownDuring = true end
		return cast and cast ~= before and (cast.done or GetTime() > cast.endsAt + 3) and true
	end })
	r:Sleep(2)
	watcher:UnregisterAllEvents()
	r:Log("casts seen: " .. (#starts > 0 and table.concat(starts, " / ") or "none"))
	local cast = ns.departCast
	if woke == "button" then return nil, label end
	r:Log(("the cast: %s, done %s, portal shown during %s"):format(cast and cast.kind or "none",
		tostring(cast and cast.done), tostring(shownDuring)))
	return cast ~= before and cast or nil, nil, shownDuring
end

-- Whether a camera of ours turns the view: the game's own turning speed changed since from. (Not ns.orbit.spin: the
-- dev copy plays our cameras as scripts, which never set it: q800a failed a camera that worked, 2026-12-24.)
local function YawSpeed() return tonumber((C_CVar and C_CVar.GetCVar or GetCVar)("cameraYawMoveSpeed")) end

ns.TestKit.Define({
	name = "hearthtoys",
	key = "hearthToysTest",
	title = "Hearthstone toys and house trips",
	about = "every hearthstone toy and your house trip count as a Hearthstone (tele camera, Teleport Vision)",
	needs = "a hearthstone toy off cooldown; on retail a house (yours or a friend's)",
	settings = { "teleportVision", "teleportVisionPortal", "teleportVisionEdges", "teleportVisionCamera",
		"teleportVisionScene", "teleportVisionHideCast", "cameraModes", "outsideCineTeleport", "outsideCineCameras",
		"hiderSets" },
	files = { "Atmosphere/DepartCast.lua", "Atmosphere/TeleportVision.lua", "Visions/FrameHider.lua" },
	gamepad = false,
	context = function()
		return ("%d toys listed, house calls watched: %s"):format(#ns.HEARTH_ITEMS,
			#ns.houseCalls > 0 and table.concat(ns.houseCalls, ", ") or "none (no C_Housing)")
	end,
	steps = {
		{ key = "toys", title = "every toy's spell", handsOff = true, run = function(r)
			-- (Items the game hadn't loaded come in a moment later.)
			local giveUpAt = GetTime() + 5
			r:WaitFor(nil, { check = function()
				if GetTime() > giveUpAt then return "gave up after 5 s" end
				for _, id in ipairs(ns.HEARTH_ITEMS) do if not ns.HearthItemSpell(id) then return false end end
				return "all in"
			end })
			ns.LearnHearthItems() -- (asked again, as a cast's start does)
			r:Sleep(0.5)
			local GetSpell = C_Item and C_Item.GetItemSpell or _G.GetItemSpell
			r:Probe("GetItemSpell(64488) raw", GetSpell or error, 64488)
			r:Probe("GetItemSpell(172179) raw", GetSpell or error, 172179)
			local missing, notCounted, newOnes, owned = {}, {}, {}, {}
			for _, id in ipairs(ns.HEARTH_ITEMS) do
				local spell = ns.HearthItemSpell(id)
				local name = spell and SpellName(spell)
				local counts = spell and ns.DepartEventOf(spell)
				local before = ByNameAlone(name)
				local has = Owned(id)
				r:Log(("%d %s: spell %s %s, owned %s, counts %s, by name alone %s"):format(id, tostring(ItemName(id)),
					tostring(spell), tostring(name), tostring(has), tostring(counts), tostring(before)))
				if not spell and has then missing[#missing + 1] = id end
				if spell and counts ~= "Hearth" then notCounted[#notCounted + 1] = id end
				if spell and not before then newOnes[#newOnes + 1] = tostring(ItemName(id) or id) end
				if has then owned[#owned + 1] = tostring(ItemName(id) or id) end
			end
			r:Log("missed before (now counted): " .. table.concat(newOnes, ", "))
			r:Log("yours: " .. (#owned > 0 and table.concat(owned, ", ") or "none"))
			-- (Toys you don't have may not give theirs till the game loads them:
			-- logged above. Yours must.)
			r:Verdict(#missing == 0, "every toy of yours gave its spell, missing: " .. table.concat(missing, ", "))
			r:Verdict(#notCounted == 0, "every toy's spell counts as a Hearthstone, not: " .. table.concat(notCounted, ", "))
		end },
		{ key = "toy", title = "a real hearthstone toy", run = function(r)
			r:Set("teleportVision", true)
			local cast, label, shown = WaitForCast(r, "Use one of your hearthstone toys and let it take you",
				{ "Went, nothing counted" })
			if label then r:Log("you said: " .. label) end
			r:Verdict(cast ~= nil and cast.kind == "Hearth", "the toy's cast counted as a Hearthstone: "
				.. tostring(cast and cast.kind))
			r:Verdict(shown, "the portal showed during the cast")
		end },
		{ key = "page", title = "Teleport Vision's page", proven = "q800a: every row, the picture's cast, 8 shots", handsOff = true, seconds = 45, run = function(r)
			r:Set("teleportVision", true)
			r:Set("teleportVisionPortal", true)
			r:Set("teleportVisionEdges", true)
			r:Set("teleportVisionCamera", true)
			ns.OpenOptions("Teleport Vision")
			-- (The two new masks: made after the game started, they need a restart, not a /reload.)
			local probe = UIParent:CreateTexture()
			for _, name in ipairs({ "PortalCard", "PortalDisc" }) do
				r:Verdict(probe:SetTexture(ns.TEXTURES .. name) ~= false, name .. " loads (restart the game if not)")
			end
			probe:Hide()
			r:Sleep(1.2)
			local page = ns.TeleportVisionPageTest
			if not r:Verdict(page ~= nil, "the page is made") then return end
			r:Verdict(page.State().open == nil, "every row closed at first")
			r:Shot("the page, all rows closed", { behind = SettingsPanel })
			r:Sleep(1)
			for _, id in ipairs({ "portal", "edge", "camera", "hidden" }) do
				page.Open(id)
				r:Sleep(0.6)
				r:Verdict(page.State().open == id, id .. " opens")
				r:Shot("the row " .. id .. " open", { behind = SettingsPanel })
				r:Sleep(1)
			end
			page.Open(nil)
			page.OpenMore(true)
			r:Sleep(0.6)
			r:Shot("+ More open", { behind = SettingsPanel })
			page.OpenMore(false)
			page.Play()
			r:Sleep(4)
			r:Verdict(page.State().playing and page.State().loop, "the picture plays its cast")
			r:Shot("the picture, half way through its cast", { behind = SettingsPanel })
			r:Sleep(6.5)
			r:Verdict(not page.State().playing and not page.State().loop, "the picture is still again, its loop off")
			ns.db.teleportVisionPortal = false
			page.Open("portal")
			r:Sleep(0.5)
			r:Shot("Portal off: grey, its settings dimmed", { behind = SettingsPanel })
			ns.db.teleportVisionPortal = true
			page.Open(nil)
			ns.TestKit.CloseSettings()
		end },
		{ key = "camera", title = "the page's camera", handsOff = true, seconds = 14, run = function(r)
			r:Set("teleportVision", true)
			r:Set("teleportVisionCamera", true)
			r:Set("cameraModes", true)
			r:Set("outsideCineCameras", true)
			r:Sleep(1)
			r:Verdict(ns.TeleportPageCast("Hearth"), "the Hearthstone's camera is the page's")
			local yaw, zoom, turned = YawSpeed(), GetCameraZoom(), false
			local watch = C_Timer.NewTicker(0.1, function() turned = turned or YawSpeed() ~= yaw end)
			r:Verdict(ns.CameraTestStart("Tele Cam"), "the tele camera starts")
			ns.PretendDepartCast(8)
			r:Sleep(4)
			watch:Cancel()
			r:Log(("turning speed %s, now %s; zoom %.1f -> %.1f; row now %s"):format(tostring(yaw), tostring(YawSpeed()),
				zoom, GetCameraZoom(), tostring(ns.TriggerRowNow("Hearth"))))
			r:Verdict(turned, "the camera turns during the cast")
			r:Shot("the camera half way through a pretend cast")
			r:Sleep(6)
			ns.CameraTestStop()
			r:Log(("after: turning speed %s, zoom %.1f"):format(tostring(YawSpeed()), GetCameraZoom()))
		end },
		-- (B63: a player 2026-12-15 had no portal on real casts, only in the page's Test: it needed the scene's camera.)
		{ key = "cast", title = "your Hearthstone, Camera off", run = function(r)
			r:Set("teleportVision", true)
			r:Set("teleportVisionPortal", true)
			r:Set("teleportVisionCamera", false)
			r:Set("teleportVisionHideCast", true)
			r:Set("outsideCineTeleport", true) -- (the kit runs with CineMode off)
			r:Set("outsideCineCameras", true)
			if not r:Verdict(ns.Setting("teleportVision") and true or false, "Teleport Vision is armed") then return end
			local lowest, spun, yaw = 1, false, YawSpeed()
			local bar = _G.PlayerCastingBarFrame or _G.CastingBarFrame
			local watch = C_Timer.NewTicker(0.2, function()
				if ns.departCast and not ns.departCast.done and bar then
					lowest = math.min(lowest, bar:GetAlpha())
					spun = spun or YawSpeed() ~= yaw
				end
			end)
			local cast, label, shown = WaitForCast(r, "Cast your Hearthstone and let it take you", { "Can't cast it" })
			watch:Cancel()
			if label then return r:Skip("you said: " .. label) end
			r:Verdict(cast ~= nil and cast.kind == "Hearth", "the cast counted as a Hearthstone: " .. tostring(cast and cast.kind))
			r:Verdict(shown, "the portal shows with the camera off")
			r:Verdict(not spun, "the camera stayed still")
			r:Verdict(lowest < 0.3, ("the cast bar faded out (lowest %.2f)"):format(lowest))
			r:Sleep(3)
			r:Verdict(not ns.TeleportVisionShown() and not ns.FrameHider.Held("teleport"), "all back after it")
		end },
		-- (B251: a player 2026-12-27 had FrameHider.lua:216 stop Cinematic in a Hearthstone cast. The alpha is made
		-- secret as a Keep up slider makes it, by a power or health curve that answers the same all along.)
		{ key = "secret", title = "your Hearthstone, frames with a secret alpha", run = function(r)
			r:Set("teleportVision", true)
			r:Set("teleportVisionPortal", true)
			r:Set("teleportVisionCamera", false)
			r:Set("teleportVisionHideCast", true)
			r:Set("outsideCineTeleport", true) -- (the kit runs with CineMode off)
			local probe = _G.CinematicHiderProbe
			if not probe then
				probe = CreateFrame("Frame", "CinematicHiderProbe", UIParent)
				probe:SetSize(140, 140)
				probe:SetPoint("LEFT", 60, 0)
				local art = probe:CreateTexture(nil, "ARTWORK")
				art:SetAllPoints()
				art:SetColorTexture(1, 0.1, 0.1, 1)
				hooksecurefunc(probe, "SetAlpha", function(self, alpha)
					self.last = issecretvalue and issecretvalue(alpha) and "secret" or alpha
				end)
			end
			probe:Show()
			local function IsSecret(frame) return issecretvalue ~= nil and issecretvalue(frame:GetAlpha()) end
			local made, err = pcall(function()
				local curve = C_CurveUtil.CreateCurve()
				curve:AddPoint(0, 1)
				curve:AddPoint(1, 1)
				for _, frame in ipairs({ probe, _G.PlayerFrame }) do
					frame:SetAlpha(UnitPowerPercent("player", 0, false, curve))
					if not IsSecret(frame) then frame:SetAlpha(UnitHealthPercent("player", true, curve)) end
				end
			end)
			r:Log(("made secret: %s %s; square secret %s, player frame secret %s"):format(tostring(made), tostring(err),
				tostring(IsSecret(probe)), tostring(IsSecret(_G.PlayerFrame))))
			r:Set("hiderSets", { teleport = { "CinematicHiderProbe", "row:player" } })
			-- (Not set up as the player's: no cast asked for, it would prove nothing.)
			if not r:Verdict(IsSecret(probe) and IsSecret(_G.PlayerFrame), "setup: both alphas read secret")
				or not r:Verdict(#ns.FrameHider.ListOf("teleport") >= 3 and ns.Setting("teleportVision") and true or false,
					"setup: Teleport Vision armed, both on its list") then
				probe:Hide()
				return
			end
			-- (Read before the shot: a cast begun during it was never seen, q57cc's second run, 2026-12-27.)
			local before = ns.departCast
			local function Casting() return ns.departCast and ns.departCast ~= before and not ns.departCast.done end
			r:Shot("before: the red square and your player frame up")
			local woke, label
			if Casting() then
				r:Log("you were casting already: not asked")
			else
				woke, label = r:WaitFor("Cast your Hearthstone and let it take you", { buttons = { "Can't cast it" }, check = Casting })
			end
			if woke == "button" then
				probe:Hide()
				return r:Skip("you said: " .. tostring(label))
			end
			local cast = ns.departCast
			r:Sleep(3.2)
			local during, heldDuring = probe.last, ns.FrameHider.Held("teleport")
			r:Shot("during the cast: no red square, no player frame, no cast bar")
			r:WaitFor("Hands off: the cast ends by itself", { handsOff = true,
				check = function() return cast.done or GetTime() > cast.endsAt + 3 end })
			r:Sleep(4)
			r:Log(("the cast: %s, done %s; square's last alpha during %s, after %s"):format(tostring(cast.kind),
				tostring(cast.done), tostring(during), tostring(probe.last)))
			r:Verdict(heldDuring, "the frames were still held 3 s into the cast (the loop hadn't failed)")
			r:Verdict(during == 0, "the square was at 0 during the cast")
			r:Verdict(probe.last == "secret", "the square got its own alpha back")
			r:Verdict(cast.done == "gone", "the cast went through: " .. tostring(cast.done))
			r:Verdict(not ns.FrameHider.Held("teleport") and not ns.TeleportVisionShown(), "nothing held after it")
			r:Shot("after: the red square and your player frame back")
			probe:Hide()
		end },
		{ key = "house", title = "a real house trip", run = function(r)
			if #ns.houseCalls == 0 then return r:Skip("no C_Housing on this client") end
			r:Set("teleportVision", true)
			-- (Each watched call logged with its time, to set the window by: once per session.)
			if not ns.hearthToysHooked then
				ns.hearthToysHooked = true
				for _, name in ipairs(ns.houseCalls) do
					hooksecurefunc(C_Housing, name, function()
						if ns.hearthToysCallLog then ns.hearthToysCallLog(("%s called at %.2f"):format(name, GetTime())) end
					end)
				end
			end
			ns.hearthToysCallLog = function(text) r:Log(text) end
			-- (Wakes on a house trip's cast only, not a toy's: run 1 woke on the toy.)
			local cast, label, shown = WaitForCast(r,
				"Teleport Home from the Housing Dashboard (or visit a friend's house from your friends list). Not a toy.",
				{ "No cast bar", "Went, nothing counted" }, function(c)
					for id in pairs(ns.HouseSpells()) do
						if not ns.IsHearthToySpell(id) and c.kind == "Hearth" then return true end
					end
				end)
			ns.hearthToysCallLog = nil
			if label == "No cast bar" then
				return r:Skip("no cast bar for a house trip: nothing for the portal to follow")
			elseif label then
				r:Log("you said: " .. label)
			end
			r:Verdict(cast ~= nil and cast.kind == "Hearth", "the house trip's cast counted as a Hearthstone: "
				.. tostring(cast and cast.kind))
			local spells = {}
			for id in pairs(ns.HouseSpells()) do spells[#spells + 1] = id .. " " .. tostring(SpellName(id)) end
			r:Log("house spells learned: " .. (#spells > 0 and table.concat(spells, ", ") or "none"))
			if cast and cast.scene then r:Verdict(shown, "the portal showed during the cast") end
		end },
	},
})
