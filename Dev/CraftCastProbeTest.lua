-- /cine debug craftcast (dev copy only): how a profession craft (or cooking)
-- shows itself to an addon, for a crafting animation (Tools/features/requests.md,
-- 2026-12-22 "animations like hearthstone"). Open: which event says "a craft
-- began" and "it ended" on each client, whether the spell id is readable, whether
-- C_TradeSkillUI knows the recipe by that id, and how long the cast bar runs.
-- Then Craft Vision (Dev/CraftVision.lua, built on its answers, 2026-12-22):
--   looks  plays each of the eight looks on screen (a shot each, hands off), checks
--          what each draws
--   craft  (with Craft Vision on) records TRADE_SKILL_CRAFT_BEGIN, the UNIT_SPELLCAST_* events (own
--          casts), CRAFT_RESULT / ITEM_PUSH timing; verdicts per fact
local _, ns = ...

local EVENTS = { "TRADE_SKILL_CRAFT_BEGIN", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "TRADE_SKILL_CRAFT_RESULT",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_FAILED" }

-- Craft Vision's looks this client has (Inscription and Jewelcrafting: not on Forever or Classic Era; First Aid: not on retail).
local function ThisClientsLooks()
	local list = {}
	for _, look in ipairs(ns.CRAFT_VISION_LOOKS or {}) do
		if ns.CraftVisionHas(look) then list[#list + 1] = look end
	end
	return list
end

local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
local function Show(v) if not Plain(v) then return "<secret>" end return tostring(v) end

ns.TestKit.Define({
	name = "craftcast",
	key = "craftCastTest",
	title = "Craft cast probe",
	about = "which events and ids a profession craft gives an addon (for a crafting animation)",
	needs = "A profession recipe you can craft in a few seconds (or cooking)",
	gamepad = false,
		settings = { "craftVision" },
	steps = {
		{ key = "looks", title = "Craft Vision's looks (this client's)", handsOff = true, run = function(r)
				r:Verdict(ns.CraftVisionDemo ~= nil, "Craft Vision is loaded (dev copy)")
				if not ns.CraftVisionDemo then return end
				for _, look in ipairs(ThisClientsLooks()) do
					ns.CraftVisionDemo(look, 3.5, true)
					r:Shot("Craft Vision: " .. look, { before = 1.6 })
					-- (A second shot for the looks that come in beats: a strike or a flash the first may miss.)
					if look == "blacksmithing" or look == "engineering" then
						r:Shot("Craft Vision: " .. look .. " again", { before = 0.2 })
					end
					local st = ns.CraftVisionState()
					r:Verdict(st.running and st.drawn > 0 and st.drawn <= 64,
						("%s draws %d pieces (pool %d)"):format(look, st.drawn, st.pool))
					r:Sleep(3)
					ns.CraftVisionStop()
				end
				r:Verdict(not ns.CraftVisionState().running, "every look ends")
			end },
			-- (Its page: opens, and each profession this client has has a tick that starts on.)
				{ key = "page", title = "the Craft Vision page", handsOff = true, run = function(r)
					r:Set("craftVision", true) -- (off, the page shows only "Turn on Craft Vision": its controls are what's judged)
					local ok, err = pcall(ns.OpenOptions, "Craft Vision")
					r:Sleep(1)
					r:Verdict(ok, "the page opened" .. (ok and "" or (": " .. tostring(err))))
					r:Shot("Craft Vision page", { behind = _G.SettingsPanel or UIParent })
					local want, ticks = 0, 0
					for _, look in ipairs(ThisClientsLooks()) do
						want = want + 1
						if ns.DEFAULTS[ns.CraftVisionShowKey(look)] == true then ticks = ticks + 1 end
					end
					r:Verdict(want >= 8 and ticks == want, ("a tick for each of this client's %d professions (%d on)"):format(want, ticks))
					local eyes = 0
					for _, look in ipairs(ThisClientsLooks()) do
						if ns.ShowMeAvailable("craft_" .. look) then eyes = eyes + 1 end
					end
					r:Verdict(eyes == want, ("an eye (a demo) for each of them (%d of %d)"):format(eyes, want))
					r:Verdict(ns.DEFAULTS.craftVisionFinish == true, "the finish ring is on by default")
					-- (An eye's click, as a player's: the look plays in the page's picture, the settings not faded.)
					local first = ThisClientsLooks()[1]
					local started = ns.ShowMe("craft_" .. first, nil, true, nil, true)
					r:Sleep(1.8)
					local st = ns.CraftVisionState()
					r:Verdict(started and ns.ShowMeRunning("craft_" .. first) and st.running and st.drawn > 0,
						("an eye plays " .. first .. " in the picture (drawn %d)"):format(st.drawn or 0))
					r:Shot("Craft Vision page, playing " .. first, { behind = _G.SettingsPanel or UIParent })
					ns.StopShowMe()
					r:Sleep(0.3)
					r:Verdict(not ns.CraftVisionState().running, "stopping the demo ends the look")
				end },
				{ key = "craft", title = "craft one item", run = function(r)
				r:Set("craftVision", true)
				-- (Craft Vision's own look while the craft runs: what it chose and drew.)
				local shown
				local watch = CreateFrame("Frame")
				watch:SetScript("OnUpdate", function()
					local st = ns.CraftVisionState and ns.CraftVisionState()
					if st and st.running and (not shown or st.drawn > shown.drawn) then
						shown = { look = st.look, drawn = st.drawn }
					end
				end)
			local seen, t0 = {}, nil
			local f = CreateFrame("Frame")
			for _, e in ipairs(EVENTS) do pcall(f.RegisterEvent, f, e) end
			f:SetScript("OnEvent", function(_, event, unit, _, spellID)
				if event:find("^UNIT_") and unit ~= "player" then return end
				t0 = t0 or GetTime()
				local id = event:find("^UNIT_") and spellID or unit
				local trade = _G.C_TradeSkillUI
				local info = Plain(id) and tonumber(id) and trade and trade.GetRecipeInfo and trade.GetRecipeInfo(tonumber(id))
				local name, _, _, startMs, endMs = UnitCastingInfo("player")
				seen[#seen + 1] = { event = event, id = id, recipe = info and true or false }
				r:Log(("%+.2fs %s id=%s recipe=%s cast=%s %s s"):format(GetTime() - t0, event, Show(id),
					tostring(info and info.name or nil), Show(name),
					(Plain(startMs) and Plain(endMs) and startMs and endMs) and ("%.1f"):format((endMs - startMs) / 1000) or "-"))
			end)
			r:WaitFor("Craft one item (a profession window, or cook something), then wait for it to finish",
				{ events = { "TRADE_SKILL_CRAFT_BEGIN", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" } })
			-- (q6394: waiting on the first SUCCEEDED ended on an instant First Aid cast, id 3273,
			-- before any craft; so wait for a START and then out the cast.)
			r:Sleep(15)
			f:UnregisterAllEvents()
				watch:SetScript("OnUpdate", nil)
				local info, look
				for _, e in ipairs(seen) do
					if e.event == "TRADE_SKILL_CRAFT_BEGIN" and ns.CraftVisionLookOfSpell then
						look, info = ns.CraftVisionLookOfSpell(tonumber(e.id))
						break
					end
				end
				r:Log(("Craft Vision looked for %s, showed %s, drew up to %s; profession info: %s"):format(tostring(look),
					tostring(shown and shown.look), tostring(shown and shown.drawn),
					info and ("%s / %s"):format(tostring(info.parentProfessionID), tostring(info.professionID)) or "none"))
				r:Verdict(shown ~= nil and shown.drawn > 0, "Craft Vision showed during the craft")
				r:Verdict(info ~= nil, "the profession is read from the recipe (GetProfessionInfoByRecipeID)")
			local has = {}
			for _, s in ipairs(seen) do has[s.event] = s end
			r:Verdict(has.TRADE_SKILL_CRAFT_BEGIN ~= nil, "TRADE_SKILL_CRAFT_BEGIN fires for the craft")
			r:Verdict(has.UNIT_SPELLCAST_START ~= nil or has.UNIT_SPELLCAST_CHANNEL_START ~= nil, "a cast start event fires")
			local start = has.UNIT_SPELLCAST_START or has.UNIT_SPELLCAST_CHANNEL_START
			r:Verdict(start and Plain(start.id) and true or false, "the cast's spell id is readable")
			r:Verdict(start and start.recipe or false, "C_TradeSkillUI.GetRecipeInfo knows that id (a craft can be told from other casts)")
			r:Verdict(has.UNIT_SPELLCAST_SUCCEEDED ~= nil or has.UNIT_SPELLCAST_STOP ~= nil, "an end event fires")
		end },
	},
})
