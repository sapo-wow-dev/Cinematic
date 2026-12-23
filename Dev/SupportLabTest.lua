-- /cine debug supportlab (the kit test); the Addons part: Dev/AddonsPage.lua; the window is Options > Addons > Support Lab (Tools/addon-support-2-plan.md).
-- Hands off; reads the UI, writes to no other addon's frame (Try isn't pressed).
--   1 rebuild  every supported addon that is loaded: Learn it, compare with our
--              hand-written support, log the score and every gap
--   2 learn    up to three loaded addons we don't support: Learn, log the draft
--   3 page     the part on the Addons hub: the test screen, a compare, a result and an ask, a shot each
-- The log lines are in CinematicDB.supportLabLog, for Tools/supportlab/gaps.py.
-- Cost: a census a Learn (sliced); nothing else.
local _, ns = ...
local Steps = ns.TestSteps
local SL = ns.SupportLab

local function Wait(r, check, seconds)
	local waited = 0
	while waited < seconds and not check() do
		r:Sleep(0.25)
		waited = waited + 0.25
	end
	return check()
end

local lines
local function Note(r, text)
	lines[#lines + 1] = text
	r:Log(text)
end

ns.TestKit.Define({
	name = "supportlab",
	key = "supportLabTest",
	title = "Support Lab",
	about = "Learns each loaded supported addon again, scores it against our hand-written support, then the window",
	needs = "Out of a fight",
	-- a spread of supported addons that don't replace the whole UI (the kit turns on what's off,
	-- asks for one Reload and puts the list back): the first run, with one loaded, scored nothing
	addons = { "FishFry", "Questie", "QuestieDB", "Guidelime", "OneMoreQuest", "Polestar", "ProcDoc", "HealKit",
		"SpellActivationOverlay", "Glass", "FreeGridBars" },
	gamepad = false,
	cineMode = true,
	files = { "Dev/SupportLab.lua", "Dev/SupportLabPage.lua", "Dev/SupportLabCode.lua", "FrameCensus.lua", "FrameMaps.lua" },
	settings = {},
	steps = {
		{ key = "rebuild", title = "learn every supported addon again and compare", run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			lines = {}
			local list = SL.RebuildList()
			r:Log(("supported addons loaded: %d (%s)"):format(#list, table.concat(list, ", ")))
			r:Verdict(#list > 0, "at least one supported addon is loaded")
			local scored = 0
			for _, addon in ipairs(list) do
				local draft, cmp, err, done
				SL.Rebuild(addon, function(d, c, e) draft, cmp, err, done = d, c, e, true end)
				Wait(r, function() return done end, 60)
				if not draft then
					r:Verdict(false, addon .. " learned: " .. tostring(err))
				else
					scored = scored + 1
					Note(r, ("SL|%s|score=%s|same=%d|missed=%d|differs=%d|extra=%d|asked=%d|frames=%d|seen=%d|unseen=%d|sure=%d|ask=%d|leave=%d|later=%d|ms=%.0f"):format(
						addon, tostring(cmp.score), cmp.same, cmp.missed, cmp.differs, cmp.extra, cmp.asked, #draft.frames, draft.seen, cmp.unseen,
						draft.counts.sure, draft.counts.ask, draft.counts.leave, draft.counts.later or 0, draft.ms))
					-- the recorded frames, so Tools/supportlab/replay.py can rerun the clues offline
					local function B(v) if v == nil then return "" end return v and "1" or "0" end
					local function T(v) return v == nil and "" or tostring(v):gsub("[|\n]", "?") end
					for i, c in ipairs(draft.frames) do
						local rec = c.rec
						if i > 300 then break end
						if rec then
							Note(r, ("SLREC|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s"):format(addon, T(c.name), B(rec.shown), T(rec.w), T(rec.h),
								T(rec.rel), T(rec.row), T(rec.rowWhy), T(rec.chain), B(rec.refuses), T(rec.reveal), B(rec.followed), B(rec.left)))
						end
					end
					local shown = 0
					for _, l in ipairs(cmp.lines) do
						if l.kind ~= "same" and shown < 60 then
							shown = shown + 1
							Note(r, ("SLGAP|%s|%s|%s|hand=%s|auto=%s|row=%s|%s|votes: %s|seen: %s"):format(addon, l.kind, l.name, tostring(l.hand), l.auto,
								tostring(l.row), l.note or "", l.votes or "none", l.seen or "?"))
						end
					end
					for _, t in ipairs(draft.traps) do Note(r, ("SLTRAP|%s|%s|%s"):format(addon, t.key, t.why or "")) end
					r:Verdict(draft.ms < 15000, ("%s learned in %.0f ms"):format(addon, draft.ms))
				end
			end
			r:Verdict(scored == #list, ("%d of %d learned"):format(scored, #list))
			_G.CinematicDB.supportLabLog = lines
		end },
		{ key = "learn", title = "learn addons we don't support", run = function(r)
			local picks = {}
			for addon in pairs(ns.SUPPORTLAB_CODE or {}) do
				if ns.AddOnLoaded(addon) and not ns.IsSupportedAddon(addon) then picks[#picks + 1] = addon end
			end
			table.sort(picks)
			while #picks > 3 do table.remove(picks) end
			r:Log("new addons loaded, first three: " .. table.concat(picks, ", "))
			if #picks == 0 then r:Skip("every loaded addon with code data is supported") return end
			for _, addon in ipairs(picks) do
				local draft, err, done
				SL.Learn(addon, function(d, e) draft, err, done = d, e, true end)
				Wait(r, function() return done end, 60)
				r:Verdict(draft ~= nil, addon .. " learned: " .. tostring(err))
				if draft then
					Note(r, ("SLNEW|%s|seen=%d|frames=%d|sure=%d|ask=%d|leave=%d|family=%s|ms=%.0f"):format(addon, draft.seen, #draft.frames,
						draft.counts.sure, draft.counts.ask, draft.counts.leave, tostring(draft.family), draft.ms))
					SL.Save(draft)
				end
			end
			_G.CinematicDB.supportLabLog = lines
		end },
		{ key = "writer", title = "answer the asks, try, save a draft for write.py", run = function(r)
			local addon = "FreeGridBars"
			if not ns.AddOnLoaded(addon) or ns.IsSupportedAddon(addon) then r:Skip(addon .. " is not the new addon here") return end
			local draft, err, done
			SL.Learn(addon, function(d, e) draft, err, done = d, e, true end)
			Wait(r, function() return done end, 60)
			r:Verdict(draft ~= nil, addon .. " learned: " .. tostring(err))
			if not draft then return end
			local answered = 0
			for _, c in ipairs(draft.frames) do
				if c.verdict == "ask" then SL.Answer(draft, c.name, "handle", c.row) answered = answered + 1 end
			end
			Note(r, ("SLWRITE|%s|answered=%d|sure=%d|ask=%d|leave=%d"):format(addon, answered, draft.counts.sure, draft.counts.ask, draft.counts.leave))
			r:Verdict(answered > 0 and draft.counts.ask == 0, "every ask answered: " .. answered)
			for _, c in ipairs(draft.frames) do
				if c.verdict == "sure" then Note(r, ("SLWRITE|before %s: extra=%s map=%s"):format(c.name, tostring(ns.db.extraFrames[c.name] ~= nil), tostring(ns.FrameMapAccepted(addon, c.name)))) end
			end
			local n = SL.Try(draft)
			Note(r, "SLWRITE|tried=" .. n)
			for name in pairs(draft.tried or {}) do
				Note(r, ("SLWRITE|accepted %s=%s"):format(name, tostring(ns.FrameMapAccepted(addon, name))))
			end
			r:Verdict(n >= 0, "Try turned on " .. n .. " new frame(s); ones the player already has are left alone")
			SL.Undo(draft)
			r:Verdict(not ns.FrameMapAccepted(addon, "FGBEditBar"), "Undo took them off again")
			SL.Save(draft)
			r:Verdict(_G.CinematicDB.supportLab and _G.CinematicDB.supportLab[addon] ~= nil, "the draft is saved for write.py")
			_G.CinematicDB.supportLabLog = lines
		end },
		{ key = "page", title = "the part on the Addons page", run = function(r)
			local list = SL.RebuildList()
			SL.SetMode("test")
			SL.Open()
			Wait(r, function() local _, _, p = SL.State() return p and p:IsVisible() end, 10)
			local _, cur, window = SL.State()
			r:Verdict(window ~= nil and window:IsVisible(), "the part is on the Addons page")
			r:Verdict(cur == "pick", "it opens on Pick: " .. tostring(cur))
			r:Shot("support lab pick, test mode", { behind = window })
			-- the empty states (a stand-in addon list): none installed, and one installed but off
			SL.entriesOverride = {}
			SL.ShowView("pick")
			r:Sleep(0.3)
			r:Shot("support lab pick, nothing installed", { behind = window })
			SL.entriesOverride = { { name = "FreeGridBars", loaded = false }, { name = "Questie", loaded = false } }
			SL.SetMode("add")
			SL.SetFilter("loaded", "all", "")
			SL.ShowView("pick")
			r:Sleep(0.3)
			r:Shot("support lab pick, none loaded", { behind = window })
			SL.SetFilter("off", "all", "")
			SL.ShowView("pick")
			r:Sleep(0.3)
			r:Shot("support lab pick, the off ones", { behind = window })
			SL.entriesOverride = nil
			SL.SetFilter("loaded", "all", "")
			SL.SetMode("test")
			SL.ShowView("pick")
			if list[1] then
				SL.Open(list[1])
				Wait(r, function() local _, c = SL.State() return c == "compare" end, 30)
				_, cur = SL.State()
				r:Verdict(cur == "compare", "a Rebuild ends on Compare: " .. tostring(cur))
				r:Shot("support lab compare " .. list[1], { behind = window })
			end
			SL.SetMode("add")
			local new
			for addon in pairs(ns.SUPPORTLAB_CODE or {}) do
				if ns.AddOnLoaded(addon) and not ns.IsSupportedAddon(addon) and (not new or addon < new) then new = addon end
			end
			if new then
				SL.Open(new)
				Wait(r, function() local _, c = SL.State() return c == "result" end, 30)
				_, cur = SL.State()
				r:Verdict(cur == "result", "a Learn ends on Result: " .. tostring(cur))
				r:Shot("support lab result " .. new, { behind = window })
				local st = SL.State()
				if st.draft and st.draft.counts.ask > 0 then
					for i, c in ipairs(st.draft.frames) do
						if c.verdict == "ask" then st.askIndex = i break end
					end
					SL.ShowView("ask")
					r:Sleep(0.4)
					r:Shot("support lab ask", { behind = window })
				end
			else
				r:Log("no new addon loaded: result and ask screens not shown")
			end
			SL.Clear()
		end },
		-- The one Addons page (Dev/AddonsPage.lua): the list, then an addon of each kind that is here.
		{ key = "manager", title = "the one Addons page: list and details", run = function(r)
			local AP = ns.AddonsPage
			local function Up() local p = AP.Panel() return p and p:IsVisible() end
			AP.SetFilter("loaded", "all", "")
			AP.Show()
			Wait(r, Up, 10)
			r:Verdict(Up() == true, "the Addons part is on the page")
			r:Shot("addons page list", { behind = AP.Panel() })
			local entries = SL.Installed()
			local res = AP.List(entries, "loaded", "all", "")
			r:Log("addons page: " .. #res.rows .. " loaded of " .. #entries .. " installed")
			local pickOf = {}
			for _, it in ipairs(AP.List(entries, "all", "all", "").rows) do
				pickOf[it.state] = pickOf[it.state] or it.addon
			end
			-- (a working one's Conflicts and Links tabs, when it has them)
			local withConflicts, withLinks
			for _, it in ipairs(res.rows) do
				if not withConflicts and #AP.ConflictsOf(it.addon) > 0 then withConflicts = it.addon end
				if not withLinks and #AP.LinksOf(it.addon) > 0 then withLinks = it.addon end
			end
			local function Detail(addon, tab, label)
				AP.Open(addon, tab)
				r:Sleep(0.4)
				r:Verdict(AP.state.view == "detail" and AP.state.addon == addon, label .. ": its page opened")
				r:Shot("addons page " .. label .. " " .. addon .. " " .. tab, { behind = AP.Panel() })
			end
			for _, state in ipairs({ "ok", "look", "new", "suite", "nodata", "off" }) do
				if pickOf[state] then Detail(pickOf[state], "Frames", state) else r:Log("addons page: no " .. state .. " addon here") end
			end
			if withConflicts then Detail(withConflicts, "Conflicts", "conflicts") end
			if withLinks then Detail(withLinks, "Links", "links") end
			AP.state.lab = true
			if pickOf.ok then Detail(pickOf.ok, "Test", "lab") end
			AP.state.lab = false
			AP.Home()
			r:Sleep(0.3)
			r:Verdict(AP.state.view == "home", "Back goes home")
			AP.SetFilter("off", "all", "")
			AP.Redraw()
			r:Sleep(0.3)
			r:Shot("addons page list, the off ones", { behind = AP.Panel() })
			-- the kinds this machine has none of (a stand-in list): a suite, an unread addon, a new one
			SL.entriesOverride = { { name = "ElvUI", loaded = true }, { name = "SomeUnreadAddon", loaded = true },
				{ name = "FreeGridBars", loaded = true }, { name = "FishFry", loaded = true }, { name = "Glass", loaded = false } }
			AP.SetFilter("loaded", "all", "")
			AP.Redraw()
			r:Sleep(0.3)
			r:Shot("addons page list, a suite and an unread one", { behind = AP.Panel() })
			Detail("ElvUI", "Frames", "suite")
			Detail("SomeUnreadAddon", "Frames", "nodata")
			SL.entriesOverride = nil
			AP.Home()
			AP.SetFilter("loaded", "all", "")
			AP.Redraw()
		end },
	},
})
