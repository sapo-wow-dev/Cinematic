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

-- Scrolls the page's scroll frame so control shows (the Tools card sits below the fold).
local function ScrollTo(control)
	local scroll = control:GetParent()
	while scroll and scroll.GetObjectType and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
	if not (scroll and scroll.SetVerticalScroll and control:GetTop() and scroll:GetTop()) then return end
	local want = scroll:GetVerticalScroll() + (scroll:GetTop() - control:GetTop()) - 200
	scroll:SetVerticalScroll(math.max(0, math.min(want, scroll:GetVerticalScrollRange() or want)))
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
			-- (Find frames is a view of the page now: the "find" step)
			for _, name in ipairs({ "Addon Scan Frames", "Addon Support Files", "Addon Loaded", "Addon Not Running" }) do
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
			-- (EllesmereUI's own "Incompatible Addon Detected" popup, shown at login when Glass and its Chat are
			-- both on, sits over the page in every shot: press its Okay, as a player would)
			for _ = 1, 4 do
				local f, found = EnumerateFrames(), false
				while f do
					if f._confirmBtn and f.IsShown and f:IsShown() then f._confirmBtn:Click() found = true break end
					f = EnumerateFrames(f)
				end
				if not found then break end
				r:Sleep(0.3)
			end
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
				r:Verdict(H.offRow == nil, "no Off row: the Loaded / Off / All switch does it")
				local last = H.listCard:IsShown() and H.listCard or nil
				r:Verdict(last == nil or not H.moreCard:IsShown() or (H.moreCard:GetTop() or 0) < (last:GetBottom() or 1e9),
					"the dev tools card sits under the list")
				r:Verdict(H.toolsShown == (SL and 7 or 0), "the dev tools card has its rows: " .. tostring(H.toolsShown))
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
			-- (Conflicts and Links are sections of the page now: no tab buttons, a heading each)
			if withConflicts then
				Detail(withConflicts, "Frames", "conflicts")
				local D = AP.detailView
				r:Verdict(D.tabBtns == nil and D.frameHead:IsShown(), "no tabs: the Frames heading shows over the sections")
				local have = false
				for _, name in ipairs(AP.Tabs(withConflicts, (AP.StateOf({ name = withConflicts, loaded = true })), AP.state.lab)) do
					if name == "Conflicts" then have = true end
				end
				r:Verdict(have, withConflicts .. ": its Conflicts section is on its page")
			end
			if withLinks then Detail(withLinks, "Frames", "links") end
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
			-- a suite with modules (a stand-in list): one row folded, its modules under it unfolded, its page
			-- of module cards, a module's page with the suite on its back button
			SL.entriesOverride = { { name = "ElvUI", loaded = true }, { name = "ElvUIBags", loaded = true, parent = "ElvUI" },
				{ name = "ElvUIChat", loaded = true, parent = "ElvUI" }, { name = "ElvUIOld", loaded = false, parent = "ElvUI" },
				{ name = "FishFry", loaded = true } }
			AP.state.open = {}
			AP.SetFilter("loaded", "all", "")
			AP.Home()
			AP.Redraw()
			r:Sleep(0.3)
			local H = AP.homeView
			r:Verdict(H.rows[1].addon == "ElvUI" and H.rows[1].suite == true and H.rows[1].openBtn:IsShown() and H.rows[2].addon == "FishFry",
				"a suite is one folded row with an Open button")
			r:Shot("addons page list, a suite folded", { behind = AP.Panel() })
			H.rows[1]:Click()
			r:Sleep(0.3)
			r:Verdict(H.rows[2].addon == "ElvUIBags" and H.rows[2]:IsShown() and H.rows[2].rail:IsShown() and H.rows[3].addon == "ElvUIChat"
				and H.rows[4].addon == "FishFry", "a click unfolds its loaded modules under it")
			r:Shot("addons page list, a suite unfolded", { behind = AP.Panel() })
			H.rows[1].openBtn:Click()
			r:Sleep(0.4)
			local D = AP.detailView
			r:Verdict(AP.state.view == "detail" and AP.state.addon == "ElvUI" and D.cards[1]:IsShown() and D.cards[1].addon == "ElvUIBags"
				and D.cards[3]:IsShown() and not (D.cards[4] and D.cards[4]:IsShown()) and D.frameHead:GetText() == "Modules",
				"Open: the suite's page has a card for each of its 3 modules")
			r:Shot("addons page suite page modules", { behind = AP.Panel() })
			D.cards[1]:Click()
			r:Sleep(0.4)
			r:Verdict(AP.state.addon == "ElvUIBags" and D.back.text:GetText() == "< ElvUI", "a module's back button names its suite")
			r:Shot("addons page module page", { behind = AP.Panel() })
			D.back:Click()
			r:Sleep(0.3)
			r:Verdict(AP.state.addon == "ElvUI", "back goes to the suite's page")
			SL.entriesOverride = nil
			AP.Home()
			AP.SetFilter("loaded", "all", "")
			AP.Redraw()
			-- the real one on this machine, if it has a suite loaded
			local real
			for _, it in ipairs(AP.List(SL.Installed(), "loaded", "all", "", {}).rows) do
				if it.suite then real = it.addon break end
			end
			if real then
				r:Sleep(0.3)
				r:Shot("addons page list, " .. real .. " folded", { behind = AP.Panel() })
				AP.state.open[real] = true
				AP.Redraw()
				r:Sleep(0.3)
				r:Shot("addons page list, " .. real .. " unfolded", { behind = AP.Panel() })
				Detail(real, "Frames", "real suite")
				AP.state.open = {}
			else
				r:Log("addons page: no suite loaded here")
			end
			AP.Home()
			AP.SetFilter("loaded", "all", "")
			AP.Redraw()
		end },
		-- Find frames as a view of the Addons page (2026-12-23): the home has no button for it, its
		-- row is the Tools card's first; Smart Find and Hover Find show what runs; the name search
		-- offers a throwaway frame, it eases in on the list, Load turns it green (then it is put back).
		{ key = "find", title = "Find frames: its row, Smart Find, Hover Find, the search, Load", run = function(r)
			local AP = ns.AddonsPage
			local function Up() local p = AP.Panel() return p and p:IsVisible() end
			AP.SetFilter("loaded", "all", "")
			AP.Show()
			Wait(r, Up, 10)
			r:Verdict(Up() == true, "the Addons part is on the page")
			AP.Home()
			r:Sleep(0.3)
			local H = AP.homeView
			r:Verdict(H.findBtn:IsShown() and H.findBtn.text:GetText() == "Find frames", "one Find frames button on the title line")
			r:Verdict(H.lab == nil and H.all == nil and H.offRow == nil, "no Lab, Rebuild or Off row on the home")
			local want = SL and 7 or 0 -- the six older parts and the Lab's row, dev copy only
			r:Verdict(H.toolsShown == want and H.moreCard:IsShown() == (want > 0),
				"the dev tools card has " .. want .. " rows: " .. tostring(H.toolsShown))
			r:Shot("addons home, Find frames button", { behind = AP.Panel() })
			-- the Lab's two rows (dev copy): Lab turns Check all on; Check all counts while it runs
			local labRow, allRow
			for _, b in ipairs(H.more) do
				if b.tool.key == "lab" then labRow = b elseif b.tool.key == "all" then allRow = b end
			end
			if labRow then
				labRow:Click()
				r:Sleep(0.3)
				r:Verdict(AP.state.lab == true and labRow.right:GetText() == "On", "Lab row: On")
				local many = #SL.RebuildList() > 0
				r:Verdict(allRow:IsShown() == many, "Check all shows with the Lab on and a supported addon loaded: " .. tostring(many))
				r:Shot("addons home, Lab on", { behind = AP.Panel() })
				if many then
					allRow:Click()
					Wait(r, function() return H.checking == true end, 5)
					r:Sleep(0.5)
					r:Verdict(H.checkBusy.running and (H.checkBusy.text:GetText() or ""):find(" of ") ~= nil,
						"Check all pulses and counts: " .. tostring(H.checkBusy.text:GetText()))
					ScrollTo(allRow)
					r:Sleep(0.2)
					r:Shot("addons home, Check all running", { behind = AP.Panel() })
					Wait(r, function() return not H.checking end, 180)
					r:Verdict(not H.checking and not H.checkBusy.running and H.checkBusy.text:GetText() == "Done",
						"Check all ends on Done: " .. tostring(H.checkBusy.text:GetText()))
					ScrollTo(allRow)
					r:Sleep(0.2)
					r:Shot("addons home, Check all done", { behind = AP.Panel() })
				end
				AP.state.lab = false
				AP.Home()
				r:Sleep(0.2)
			end
			-- the view; the home is scrolled down to the Tools card, as a player's is when they click it
			if allRow then ScrollTo(allRow) r:Sleep(0.2) end
			ScrollTo(H.findBtn)
			H.findBtn:Click()
			r:Sleep(0.6)
			local F = AP.findView
			r:Verdict(AP.state.view == "find" and F:IsShown(), "Find frames opens as a view of the page")
			r:Verdict(F.back:IsShown(), "it has < Addons")
			local sc = F:GetParent()
			while sc and sc.GetObjectType and sc:GetObjectType() ~= "ScrollFrame" do sc = sc:GetParent() end
			r:Verdict(sc ~= nil and sc:GetVerticalScroll() == 0, "it opens at the top, not at the home's scroll: " .. tostring(sc and sc:GetVerticalScroll()))
			r:Verdict(not F.busy.running and not ns.SmartFindLeft() and not ns.IsAddModeOn(), "nothing runs to begin with")
			r:Shot("find frames, idle", { behind = AP.Panel() })
			-- Smart Find: the button says Stop and counts down, the line pulses and counts what it found
			F.smart:Click()
			r:Sleep(1.8)
			r:Verdict(ns.SmartFindLeft() ~= nil, "Smart Find runs")
			r:Verdict(F.busy.running and (F.busy.text:GetText() or ""):find("Smart Find") ~= nil,
				"the line says Smart Find and pulses: " .. tostring(F.busy.text:GetText()))
			r:Verdict((F.smart.text:GetText() or ""):find("^Stop") ~= nil, "the button says Stop: " .. tostring(F.smart.text:GetText()))
			r:Shot("find frames, Smart Find running", { behind = AP.Panel() })
			Wait(r, function() return ns.SmartFindLeft() == nil end, 40)
			r:Sleep(0.4)
			r:Verdict(not F.busy.running, "Smart Find ends: the line stops pulsing")
			r:Sleep(1.2)
			local washed = 0
			for _, row in ipairs(F.rows) do
				if row:IsShown() and row.flash and row.flash:IsShown() then washed = washed + 1 end
			end
			r:Verdict(washed == 0, "a redraw washes no row that was already there: " .. washed)
			local list = AP.FoundList()
			local shown, loadOk = 0, true
			for i, row in ipairs(F.rows) do
				if row:IsShown() then
					shown = shown + 1
					local it = list.rows[i]
					if not it or row.load:IsShown() == (it.added or it.picked or false) or row.loaded:IsShown() ~= (it.added or false) then loadOk = false end
				end
			end
			r:Log(("find frames: %d found, %d to load"):format(#list.rows, list.toAdd))
			r:Verdict(shown == math.min(#list.rows, 60), "every found frame has a row: " .. shown .. " of " .. #list.rows)
			r:Verdict(loadOk, "a row has Load until it is loaded, then the word Loaded")
			r:Verdict(F.loadAll:IsShown() == (list.toAdd > 0), "Load all shows while some wait: " .. list.toAdd)
			r:Shot("find frames, after Smart Find", { behind = AP.Panel() })
			-- Hover Find on, then off
			F.hover:Click()
			r:Sleep(1.4)
			r:Verdict(ns.IsAddModeOn() and F.busy.running and (F.busy.text:GetText() or ""):find("Hover Find") ~= nil,
				"Hover Find runs, the line says so: " .. tostring(F.busy.text:GetText()))
			r:Verdict(F.hover.text:GetText() == "Stop", "its button says Stop")
			r:Shot("find frames, Hover Find running", { behind = AP.Panel() })
			F.hover:Click()
			r:Sleep(0.5)
			r:Verdict(not ns.IsAddModeOn() and not F.busy.running, "Hover Find off: the line is still")
			-- the name search: a real frame another addon made that is not on the list yet (the game's offer);
			-- it is offered, eases in on the list; Load runs with Cinematic's own Adopt stubbed, so no other
			-- addon's frame is touched; then the list is put back as it was
			local name
			for _, e in ipairs(ns.FindAddableFrames()) do
				if not ns.db.foundFrames[e.name] and not ns.db.extraFrames[e.name] then name = e.name break end
			end
			r:Verdict(name ~= nil, "there is a frame the search can offer: " .. tostring(name))
			F.search:SetText(name or "NoFrameAtAll")
			r:Sleep(0.5)
			r:Verdict(F.matchCard:IsShown(), "typing shows the matches card")
			local offered = name ~= nil and F.matchRows[1]:IsShown() and F.matchRows[1].entry and F.matchRows[1].entry.name == name
			r:Verdict(offered == true, "the search offers it")
			r:Shot("find frames, the search", { behind = AP.Panel() })
			if offered then
				F.matchRows[1]:Click()
				r:Sleep(0.15)
				local row
				for _, candidate in ipairs(F.rows) do
					if candidate:IsShown() and candidate.frameName == name then row = candidate end
				end
				r:Verdict(row ~= nil and row.load:IsShown(), "a picked frame is on the list with Load")
				r:Verdict(row ~= nil and row.flash ~= nil and row.flash:IsShown(), "it arrives with a gold wash")
				r:Shot("find frames, a frame arrives", { behind = AP.Panel() })
				if row then
					local realAdopt = ns.AdoptFoundFrame
					ns.AdoptFoundFrame = function(n) ns.db.extraFrames[n] = true end
					row.load:Click()
					ns.AdoptFoundFrame = realAdopt
					r:Sleep(0.15)
					r:Verdict(ns.db.extraFrames[name] == true and row.loaded:IsShown() and not row.load:IsShown(),
						"Load adds it and the row says Loaded")
					r:Verdict(not F.matchCard:IsShown(), "a typed frame already on the list shows no Nothing found")
					r:Shot("find frames, loaded", { behind = AP.Panel() })
				end
				-- put back
				ns.db.extraFrames[name] = nil
				ns.db.foundFrames[name] = nil
			end
			F.search:SetText("")
			r:Sleep(0.3)
			r:Verdict(not F.matchCard:IsShown(), "clearing the search puts the matches away")
			-- the old name still lands here
			AP.Home()
			ns.ShowHubPage("Addon Find Frames")
			r:Sleep(0.6)
			r:Verdict(AP.state.view == "find" and F:IsShown(), "the old Find frames name opens this view")
			AP.Home()
			r:Sleep(0.3)
			r:Verdict(AP.state.view == "home", "< Addons goes home")
		end },
	},
})
