-- /cine debug supportlab (the kit test); the Addons part: UI/AddonsPage.lua; the window is Options > Addons > Support Lab (Tools/addon-support-2-plan.md).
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
		{ key = "page", title = "the Lab's screens on the Addons page", run = function(r)
			local AP = ns.AddonsPage
			local list = SL.RebuildList()
			local cur, window
			SL.SetMode("test")
			if list[1] then
				-- (what the Test tab's Rebuild button on an addon's page does)
				SL.Open(list[1])
				Wait(r, function() local _, c = SL.State() return c == "compare" end, 30)
				_, cur, window = SL.State()
				r:Verdict(cur == "compare", "a Rebuild ends on Compare: " .. tostring(cur))
				r:Verdict(window ~= nil and window:IsVisible() and AP.state.view == "lab", "its screens are on the Addons page")
				r:Shot("lab on the page, compare " .. list[1], { behind = window })
				SL.Back()
				r:Sleep(0.4)
				r:Verdict(AP.state.view == "detail" and AP.state.addon == list[1], "Back goes to the addon's page")
				r:Shot("lab on the page, back on " .. list[1], { behind = AP.Panel() })
			end
			SL.SetMode("add")
			local new
			for addon in pairs(ns.SUPPORTLAB_CODE or {}) do
				if ns.AddOnLoaded(addon) and not ns.IsSupportedAddon(addon) and (not new or addon < new) then new = addon end
			end
			if new then
				SL.Open(new)
				Wait(r, function() local _, c = SL.State() return c == "result" end, 30)
				_, cur, window = SL.State()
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
				SL.ShowView("proof")
				r:Sleep(0.3)
				r:Shot("support lab proof", { behind = window })
			else
				r:Log("no new addon loaded: result and ask screens not shown")
			end
			SL.Clear()
		end },
		-- The older parts of the Addons page (2026-12-23): each opens by its name, "< Addons" comes back.
		{ key = "parts", title = "the older parts open by name, back to the Addons page", run = function(r)
			local AP = ns.AddonsPage
			local function Up() local p = AP.Panel() return p and p:IsVisible() end
			AP.SetFilter("loaded", "all", "")
			AP.Show()
			Wait(r, Up, 10)
			r:Verdict(Up() == true, "the Addons page is up")
			r:Verdict(not (AP.backButton and AP.backButton:IsVisible()), "the Addons page itself shows no back button")
			r:Shot("addons page with its More row", { behind = AP.Panel() })
			-- (the ones on the same canvas: a part with the "< Addons" button; the others are pages of their own)
			for _, name in ipairs({ "Addon Find Frames", "Addon Scan Frames", "Addon Support Files", "Addon Loaded", "Addon Not Running" }) do
				ns.ShowHubPage(name)
				r:Sleep(0.6)
				local back = AP.backButton
				r:Verdict(back ~= nil and back:IsVisible(), name .. ": opens with < Addons")
				r:Shot(name .. " part", { behind = back and back:GetParent() })
				if back then back:Click() end
				r:Sleep(0.4)
				r:Verdict(Up() == true, name .. ": < Addons is back on the list")
			end
			for _, name in ipairs({ "Addon Support", "Addon Links", "Addon Conflicts" }) do
				ns.ShowHubPage(name)
				r:Sleep(0.6)
				local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
				r:Verdict(shown ~= nil and not Up(), name .. ": opens its own page (" .. tostring(shown) .. ")")
				r:Shot(name .. " page")
			end
			ns.ShowHubPage("Advanced Frames")
			r:Sleep(0.5)
			r:Verdict(Up() == true, "the Addons line brings the list back")
		end },
		-- The one Addons page (UI/AddonsPage.lua): the list, then an addon of each kind that is here.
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
			-- (the grouped list: the list card, an Off row to the rest, the Tools card under; the status chips
			-- only when two or more states hold addons)
			do
				local H = AP.homeView
				local states = 0
				for _, key in ipairs({ "ok", "look", "new" }) do
					if (res.counts.status[key] or 0) > 0 then states = states + 1 end
				end
				r:Verdict(H.chips[1]:IsShown() == (states >= 2),
					"the status chips show only with two states: " .. states .. " states, chips " .. tostring(H.chips[1]:IsShown()))
				local wantOff = #res.rows > 0 and res.counts.where.off > 0
				r:Verdict(H.offRow:IsShown() == wantOff, "the Off row shows when addons are off: " .. res.counts.where.off .. " off")
				local last = H.offRow:IsShown() and H.offRow or (H.listCard:IsShown() and H.listCard or nil)
				r:Verdict(last == nil or (H.moreCard:GetTop() or 0) < (last:GetBottom() or 1e9),
					"the Tools card sits under the list")
				r:Verdict(H.moreCard:IsShown() and #H.more == 6, "the Tools card has its six rows")
			end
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
			-- (a working addon's rows carry Always and every dropdown column, as the old Loaded page's)
			if pickOf.ok then
				Detail(pickOf.ok, "Frames", "columns")
				r:Verdict((AP.gridColumns or 0) == #ns.FRAME_COLUMNS and #ns.FRAME_COLUMNS > 1,
					"the grid rows have every column: " .. tostring(AP.gridColumns) .. " of " .. #ns.FRAME_COLUMNS)
				local D = AP.detailView
				r:Verdict(D.gridCard:IsShown() == (#AP.RowsOf(pickOf.ok) > 0), "the grid sits in its card")
				r:Sleep(0.2)
				local gr, cr = AP.firstGrid and AP.firstGrid:GetRight(), D.gridCard:GetRight()
				r:Verdict(gr ~= nil and cr ~= nil and cr >= gr,
					"the card is as wide as the grid: card " .. tostring(cr) .. ", grid " .. tostring(gr))
				r:Verdict(D.dot:IsShown() and D.pill:GetText() == "Working", "the state is a dot and a word under the name")
			end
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
			-- the empty states (a stand-in list): none installed, and installed but none loaded
			SL.entriesOverride = {}
			AP.SetFilter("loaded", "all", "")
			AP.Redraw()
			r:Sleep(0.3)
			r:Shot("addons page list, nothing installed", { behind = AP.Panel() })
			SL.entriesOverride = { { name = "FreeGridBars", loaded = false }, { name = "Questie", loaded = false } }
			AP.Redraw()
			r:Sleep(0.3)
			r:Shot("addons page list, none loaded", { behind = AP.Panel() })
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
