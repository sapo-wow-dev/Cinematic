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
		-- /cine conflicts (2026-12-24): the Addons page on its Conflicts chip, Loaded, search empty.
		{ key = "conflicts", title = "/cine conflicts opens the Addons page on the Conflicts chip", run = function(r)
			local AP = ns.AddonsPage
			local function Up() local p = AP.Panel() return p and p:IsVisible() end
			local S = AP.state
			local H -- (the home view: built when the page first opens, so read after Show)
			local expect = AP.List(SL.Installed(), "loaded", "conflicts", "")
			r:Log(("loaded addons with a conflict row: %d"):format(#expect.rows))
			r:Verdict(#expect.rows > 0, "a loaded addon has a conflict row (the kit loads HealKit)")
			-- start somewhere else: Off, a search that matches nothing
			AP.SetFilter("off", "all", "zzqq")
			AP.Show()
			Wait(r, Up, 10)
			H = AP.homeView
			ns.HandleSlash("conflicts") -- (as typed)
			Wait(r, function() return S.status == "conflicts" and Up() end, 10)
			r:Sleep(0.5)
			r:Verdict(Up() == true, "the Addons page is up")
			r:Verdict(S.where == "loaded" and S.status == "conflicts" and S.q == "",
				("filter: %s / %s / '%s'"):format(tostring(S.where), tostring(S.status), tostring(S.q)))
			r:Verdict((H.search:GetText() or "") == "", "the search box is empty")
			local chip = H.chips[#H.chips]
			r:Verdict(chip:IsShown(), "the Conflicts chip is shown, last")
			-- the chip row spans the list: first chip on the search box's left edge, last on the list card's right edge
			local first = H.chips[1]
			local dl, dr = math.abs(first:GetLeft() - H.search:GetLeft()), math.abs(chip:GetRight() - H.listCard:GetRight())
			r:Verdict(dl < 1.5 and dr < 1.5, ("chip row edges: left off by %.1f, right off by %.1f"):format(dl, dr))
			local shown, names = 0, {}
			for _, row in ipairs(H.rows) do
				if row:IsShown() and row.addon then shown = shown + 1 names[#names + 1] = row.addon .. "=" .. (row.sub:GetText() or "") end
			end
			r:Log("rows: " .. table.concat(names, "; "))
			r:Verdict(shown == #expect.rows, ("rows shown %d, addons with conflicts %d"):format(shown, #expect.rows))
			r:Shot("addons page on the Conflicts chip", { behind = AP.Panel() })
			-- Any brings the whole list back
			H.chips[1]:Click()
			r:Sleep(0.3)
			r:Verdict(S.status == "all", "Any clears the Conflicts chip")
			AP.SetFilter("loaded", "all", "")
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
				for _, key in ipairs({ "ok", "look", "conflicts", "new" }) do
					if (res.counts.status[key] or 0) > 0 then states = states + 1 end
				end
				r:Verdict(H.chips[1]:IsShown() == (states >= 2),
					"the status chips show only with two states: " .. states .. " states, chips " .. tostring(H.chips[1]:IsShown()))
				r:Verdict(H.offRow == nil, "no Off row: the Loaded / Off / All switch does it")
				r:Verdict(H.moreCard == nil and H.moreHead == nil, "no dev tools card under the list: it is the Dev hub's page")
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
				-- (a suite has no Frames heading line over the sections: its sections carry their own headings)
				local isSuite = #AP.ModulesOf(withConflicts) > 0
				r:Verdict(D.tabBtns == nil and D.frameHead:IsShown() == not isSuite, "no tabs: the Frames heading shows over the sections (not a suite's)")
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
			-- Scan its frames (an addon with no support, a stand-in): the button at the top right, what a scan finds
			-- with Add and Add all, then the grid of what was added. Three test frames named after it, noted as a
			-- scan would note them (the real scan's finding is the Find frames steps').
			do
				local D = AP.detailView
				r:Verdict(D.scanBtn:IsShown() and D.scanBtn.text:GetText() == "Scan","an unread addon has one Scan button at the top")
					r:Verdict(D.scanBusy:IsShown() and (D.scanBusy.text:GetText() or ""):find("watches", 1, true) ~= nil,
						"before a scan a line says what it does: " .. tostring(D.scanBusy.text:GetText()))
				local db = ns.GetDB()
				local names = { "SomeUnreadAddonScanA", "SomeUnreadAddonScanB", "SomeUnreadAddonScanC" }
				for _, name in ipairs(names) do
					local f = _G[name] or CreateFrame("Frame", name, UIParent)
					f:SetSize(40, 40)
					if f:GetNumPoints() == 0 then f:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
					-- (a shown texture: a scan keeps a frame that is seen on screen and draws)
					if not f.mark then f.mark = f:CreateTexture(nil, "BACKGROUND") f.mark:SetAllPoints() f.mark:SetColorTexture(0, 0, 0, 0.01) end
					f:Show()
					db.foundFrames[name] = { addon = "SomeUnreadAddon" }
				end
				-- (one known by its name only, never seen: it goes to the closed fold, not the list)
				if not _G.SomeUnreadAddonNeverSeen then CreateFrame("Frame", "SomeUnreadAddonNeverSeen", UIParent):Hide() end
				db.foundFrames["SomeUnreadAddonNeverSeen"] = { addon = "SomeUnreadAddon", byName = true }
				AP.Redraw()
				r:Sleep(0.4)
				local sc = AP.ScanOf("SomeUnreadAddon")
				r:Verdict(#sc.rows == 3 and #sc.named == 1 and D.scanBtn.text:GetText() == "Scan again",
					"a scan's three seen frames are listed, one by name only is apart, the button reads Scan again: " .. #sc.rows .. "/" .. #sc.named)
				local foldLink
				for _, item in ipairs(D.pool) do
					if item.btn and item.btn:IsShown() and item.btn.text and (item.btn.text:GetText() or ""):find("Seen by name only", 1, true) then foldLink = item.btn end
				end
				r:Verdict(foldLink ~= nil and (foldLink.text:GetText() or ""):find("1", 1, true) ~= nil, "a closed fold: Seen by name only · 1")
				db.foundFrames["SomeUnreadAddonNeverSeen"] = nil
				AP.Redraw()
				r:Shot("addons page scan found", { behind = AP.Panel() })
				-- (Scan: Stop while it watches, then done)
				D.scanBtn:Click()
				r:Sleep(0.5)
				r:Verdict(ns.SmartFindLeft() ~= nil and (D.scanBtn.text:GetText() or ""):find("^%d+s · Stop$") ~= nil and D.scanBusy.running,
					"pressing Scan watches: the button counts the seconds with Stop, the line pulses: " .. tostring(D.scanBtn.text:GetText()))
				r:Verdict(D.scanBar:IsShown(), "a thin bar fills while it watches")
				r:Shot("addons page scan watching", { behind = AP.Panel() })
				r:Sleep(1.2)
				local before = ns.SmartFindLeft()
				r:Sleep(1.2)
				r:Verdict(ns.SmartFindLeft() ~= nil and ns.SmartFindLeft() < before, "the seconds count down: " .. tostring(before) .. " -> " .. tostring(ns.SmartFindLeft()))
				D.scanBtn:Click()
				r:Sleep(0.4)
				r:Verdict(ns.SmartFindLeft() == nil and not D.scanBusy.running and not D.scanBar:IsShown()
					and (D.scanBusy.text:GetText() or ""):find("Done", 1, true) ~= nil, "Stop ends the watch, the line says Done: " .. tostring(D.scanBusy.text:GetText()))
				-- leaving the addon's page ends a running scan (the user: it kept on)
				D.scanBtn:Click()
				r:Sleep(0.3)
				local running = ns.SmartFindLeft() ~= nil
				AP.Home()
				r:Sleep(1.6)
				r:Verdict(running and ns.SmartFindLeft() == nil, "going Home ends a running scan")
				AP.Open("SomeUnreadAddon")
				r:Sleep(0.4)
				local function Pooled(kind, has)
					for _, item in ipairs(D.pool) do
						if item.kind == kind then
							local shown = (item.frame or item.btn):IsShown()
							if shown and has(item) then return item end
						end
					end
				end
				-- an X puts one found row away, Clear the rest; Show cleared brings them back
				local first = Pooled("row", function(item) return item.dismiss:IsShown() end)
				r:Verdict(first ~= nil and D.clearAll:IsShown() and D.clearAll.text:GetText() == "Clear"
					and D.clearAll:GetLeft() < D.addAll:GetLeft(), "a found row has an X, and Clear sits left of Add all")
				r:Shot("addons page scan found with X and Clear", { behind = AP.Panel() })
				if first then first.dismiss:Click() end
				r:Sleep(0.4)
				r:Verdict(#AP.ScanOf("SomeUnreadAddon").rows == 2 and AP.ClearedOf("SomeUnreadAddon") == 1, "an X puts that row away: two wait, one is cleared")
				D.clearAll:Click()
				r:Sleep(0.4)
				r:Verdict(#AP.ScanOf("SomeUnreadAddon").rows == 0 and AP.ClearedOf("SomeUnreadAddon") == 3 and not D.clearAll:IsShown(),
					"Clear puts the rest away: none wait, three are cleared")
				ns.FindFoundFrames()
				r:Verdict(#AP.ScanOf("SomeUnreadAddon").rows == 0, "a scan does not list the cleared ones again")
				local back = Pooled("link", function(item) return (item.btn.text:GetText() or ""):find("^Show 3 cleared") ~= nil end)
				r:Shot("addons page scan cleared", { behind = AP.Panel() })
				if back then back.btn:Click() end
				r:Sleep(0.4)
				r:Verdict(back ~= nil and #AP.ScanOf("SomeUnreadAddon").rows == 3 and AP.ClearedOf("SomeUnreadAddon") == 0,
					"Show cleared brings the three back")
				local one = Pooled("row", function(item) return item.b[3]:IsShown() and item.b[3].text:GetText() == "Add" end)
				-- the mouse on a found row (set by hand: a test can't hover a settings row): the row lights, its frame is
				-- outlined, and nothing is kept up (it is not ours until added); the mouse leaving puts it back
				local fe = one and ns.PeekEntryOf and ns.PeekEntryOf(one.frame)
				if fe then
					ns.PeekSet(fe)
					r:Verdict(one.frame.hot == true and ns.PeekOutline(1) ~= nil and ns.peekFrames == nil, "a found row lights and outlines its frame, keeps none up")
					ns.PeekSet(nil)
					r:Verdict(one.frame.hot == false and ns.peekFrames == nil, "the mouse leaving puts the row back")
				else
					r:Verdict(false, "a found row is registered for the hover reveal")
				end
				local allBtn = D.addAll
				r:Verdict(allBtn:IsShown() and allBtn.text:GetText() == "Add all" and allBtn:GetTop() > one.frame:GetTop(),
					"Add all is a small button above the Add column")
				if one then one.b[3]:Click() end
				r:Sleep(0.4)
				r:Verdict(#AP.AddedOf("SomeUnreadAddon") == 1 and (AP.StateOf({ name = "SomeUnreadAddon", loaded = true })) == "ok",
					"Add adds one frame: the addon is Working, added by you")
				local all = D.addAll:IsShown() and D.addAll or nil
				r:Verdict(all ~= nil, "Add all shows while two or more wait")
				-- the mouse on an added row: its frame is kept up (ours now), the row lights
				local ar = AP.extraRows and AP.extraRows[names[1]]
				local ae = ar and ns.PeekEntryOf(ar.hit)
				if ae then
					ns.PeekSet(ae)
					r:Verdict(ar.hit.hot == true and ns.peekFrames ~= nil and ns.peekFrames[names[1]] == true, "an added row lights and keeps its frame up")
					ns.PeekSet(nil)
					r:Verdict(ar.hit.hot == false and ns.peekFrames == nil, "the mouse leaving lets it go")
				else
					r:Verdict(false, "an added row is registered for the hover reveal")
				end
				r:Shot("addons page scan one added", { behind = AP.Panel() })
				if all then all:Click() end
				r:Sleep(0.5)
				r:Verdict(#AP.AddedOf("SomeUnreadAddon") == 3 and #AP.ScanOf("SomeUnreadAddon").rows == 0, "Add all adds the rest")
				-- the added rows alternate light and dark, as the Frames pages' grids
				local added, shade = AP.AddedOf("SomeUnreadAddon"), {}
				for i, nm in ipairs(added) do
					shade[i] = AP.extraRows[nm] and AP.extraRows[nm].grid.bandAlpha or -1
				end
				r:Verdict(#shade == 3 and shade[1] > 0 and shade[1] ~= shade[2] and shade[1] == shade[3],
					"added rows alternate light and dark (" .. table.concat(shade, ", ") .. ")")
				r:Shot("addons page scan all added", { behind = AP.Panel() })
				-- Remove on one added row takes just that frame off
				local rr = AP.extraRows and AP.extraRows[names[1]]
				r:Verdict(rr ~= nil and rr.remove:IsShown(), "each added row has a Remove button")
				if rr then rr.remove:Click() end
				r:Sleep(0.4)
				r:Verdict(#AP.AddedOf("SomeUnreadAddon") == 2 and not ns.FrameMapAccepted("SomeUnreadAddon", names[1])
					and not (rr and rr.grid:IsShown()), "Remove takes that frame off: two rows are left")
				r:Shot("addons page scan one removed", { behind = AP.Panel() })
				for _, name in ipairs(names) do
					ns.FrameMapRemove("SomeUnreadAddon", name)
					db.foundFrames[name] = nil
					if _G[name] then _G[name]:Hide() end
				end
				AP.Redraw()
				r:Sleep(0.3)
				r:Verdict(#AP.AddedOf("SomeUnreadAddon") == 0 and D.scanBtn.text:GetText() == "Scan again", "taken off again (the test's own frames)")
			end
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
			r:Verdict(H.rows[1].addon == "ElvUI" and H.rows[1].suite == true and H.rows[2].addon == "FishFry" and not H.rows[3]:IsShown(),
				"a suite is one row: its modules are not listed under it")
			r:Shot("addons page list, a suite is one row", { behind = AP.Panel() })
			H.rows[1]:Click()
			r:Sleep(0.4)
			local D = AP.detailView
			r:Verdict(AP.state.view == "detail" and AP.state.addon == "ElvUI" and D.cards[1]:IsShown() and D.cards[1].addon == "ElvUIBags"
				and D.cards[3]:IsShown() and not (D.cards[4] and D.cards[4]:IsShown()) and not D.frameHead:IsShown(),
				"a click opens the suite's page, a card for each of its 3 modules at the bottom")
			r:Shot("addons page suite page modules", { behind = AP.Panel() })
			D.cards[1]:Click()
			r:Sleep(0.4)
			r:Verdict(AP.state.addon == "ElvUIBags" and D.back.text:GetText() == "< ElvUI", "a module's back button names its suite")
			r:Shot("addons page module page", { behind = AP.Panel() })
			D.back:Click()
			r:Sleep(0.3)
			r:Verdict(AP.state.addon == "ElvUI", "back goes to the suite's page")
			-- Conflicts folded to 3 (the ones still to pick first), the picker sized to its words, a frame row's hover
			do
				local realConflicts, realPick = ns.CONFLICTS, ns.ConflictPick
				local done = { C2 = true, C5 = true }
				ns.CONFLICTS = {}
				for i = 1, 6 do
					ns.CONFLICTS[i] = { addon = "ElvUI", key = "C" .. i, id = "ElvUI:C" .. i, label = "Conflict " .. i,
						theirs = function() return true end }
				end
				ns.ConflictPick = function(row) return "ours", done[row.key] or false end
				AP.state.open = {}
				AP.Redraw()
				r:Sleep(0.4)
				local function Rows() -- (the shown choice rows, in draw order)
					local out = {}
					for _, item in ipairs(D.pool) do
						if item.kind == "row" and item.frame:IsShown() and item.track:IsShown() then out[#out + 1] = item end
					end
					return out
				end
				local function Footer()
					for _, item in ipairs(D.pool) do
						if item.kind == "link" and item.btn:IsShown() then
							local t = item.btn.text:GetText() or ""
							if t:find("^Show ") then return item, t end
						end
					end
				end
				local rows = Rows()
				local foot, text = Footer()
				r:Verdict(#rows == 3 and text == "Show 3 more · 1 still to pick", "6 conflicts fold to 3 rows, footer: " .. tostring(text))
				r:Verdict(#rows == 3 and rows[1].name:GetText() == "Conflict 1" and rows[2].name:GetText() == "Conflict 3"
					and rows[3].name:GetText() == "Conflict 4", "the ones still to pick come first")
				local fits = true
				for _, item in ipairs(rows) do
					local sum = 0
					for i = 1, 3 do
						local b = item.b[i]
						if b:IsShown() then
							sum = sum + b:GetWidth()
							if not b.tip and b.text:GetStringWidth() > b:GetWidth() - 8 then fits = false end
						end
					end
					if item.track:GetWidth() < sum then fits = false end
					if item.name:GetWidth() + item.track:GetWidth() > 640 - 40 then fits = false end
				end
				r:Verdict(fits, "each choice fits its words, the track holds them, the name leaves room")
				r:Shot("addons page conflicts folded", { behind = AP.Panel() })
				if foot then foot.btn:Click() end
				r:Sleep(0.4)
				local foot2, text2 = Footer()
				r:Verdict(#Rows() == 6 and text2 == "Show fewer", "the footer unfolds all 6: " .. tostring(text2))
				r:Shot("addons page conflicts open", { behind = AP.Panel() })
				if foot2 then foot2.btn:Click() end
				r:Sleep(0.4)
				r:Verdict(#Rows() == 3, "Show fewer folds it back to 3")
				ns.CONFLICTS, ns.ConflictPick = realConflicts, realPick
				-- a frame row's hover: its frames are the ones Frames.lua found for it (a stand-in entry here), lit on enter
				local groups = AP.RowGroups("ElvUI")
				local known = groups[1] and groups[1].rows[1]
				local row = known and AP.gridRows[known.key]
				local peek = row and ns.PeekEntryOf and ns.PeekEntryOf(row.hit)
				if peek then
					local fake = CreateFrame("Frame", "SupportLabHoverFake", UIParent)
					ns.managed[#ns.managed + 1] = { frame = fake, group = "addon:" .. known.key, addonKey = known.key, alpha = 1 }
					local refs = peek.refs()
					ns.managed[#ns.managed] = nil
					r:Verdict(row.hit:IsShown() and #refs == 1 and refs[1].frame == fake and refs[1].keep == true,
						"a frame row's hover finds its frame (" .. known.key .. ")")
					peek.hover(true)
					r:Verdict(row.hit.hl:IsShown(), "the mouse on a frame row lights it")
					peek.hover(false)
					r:Verdict(not row.hit.hl:IsShown(), "and the light goes with the mouse")
				else
					r:Verdict(false, "a frame row has a hover (no row or no peek entry for ElvUI)")
				end
				AP.Redraw()
			end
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
				r:Shot("addons page list, " .. real .. " one row", { behind = AP.Panel() })
				Detail(real, "Frames", "real suite")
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
			r:Verdict(H.findBtn:IsShown() and H.findBtn.text:GetText() == "Find by name"
				and H.scanBtn:IsShown() and H.scanBtn.text:GetText() == "Scan", "the home's title line: Scan, and Find by name beside it")
			r:Verdict(H.lab == nil and H.all == nil and H.offRow == nil, "no Lab, Rebuild or Off row on the home")
			r:Shot("addons home, Find frames button", { behind = AP.Panel() })
			-- the view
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
		-- The dev tools were a card under the Addons list; now the Dev hub's Addon Support Tools page (2026-12-24): the
		-- older parts (each comes back to this page), the Lab's switch, Check all.
		{ key = "tools", title = "the Dev hub's Addon Support Tools page: parts, Lab, Check all", run = function(r)
			local AP = ns.AddonsPage
			ns.OpenOptions("Addon Support Tools")
			Wait(r, function() return AP.toolsView ~= nil and AP.toolsView:IsVisible() end, 10)
			local T = AP.toolsView
			r:Verdict(T ~= nil and T:IsVisible(), "the Addon Support Tools page is up")
			if not T then return end
			r:Sleep(0.3)
			T.Refresh()
			local want = SL and 8 or 0 -- the seven older parts and the Lab's row, dev copy only, then the hub's own pages
			for _, name in ipairs(SL and ns.DEV_PAGES or {}) do if ns.PageCanvas(name) then want = want + 1 end end
			r:Verdict(T.toolsShown == want, "it has " .. want .. " rows: " .. tostring(T.toolsShown))
			r:Shot("addon support tools page")
			local labRow, allRow, partRow
			for _, b in ipairs(T.more) do
				if b.tool.key == "lab" then labRow = b elseif b.tool.key == "all" then allRow = b
				elseif b.tool.key == "Addon Scan Frames" then partRow = b end
			end
			-- a part opened from here comes back here
			if partRow then
				partRow:Click()
				r:Sleep(0.6)
				local back = AP.backButton
				r:Verdict(back ~= nil and back:IsVisible() and back.text:GetText() == "< Dev tools", "a part opened from here has < Dev tools")
				r:Shot("scan frames part from the tools page", { behind = back and back:GetParent() })
				if back then back:Click() end
				r:Sleep(0.5)
				r:Verdict(T:IsVisible(), "< Dev tools is back on this page")
				r:Verdict(AP.partFrom == nil, "its way back is let go")
			end
			-- the Lab's two rows: Lab turns Check all on; Check all counts while it runs
			if labRow then
				labRow:Click()
				r:Sleep(0.3)
				r:Verdict(AP.state.lab == true and labRow.right:GetText() == "On", "Lab row: On")
				local many = #SL.RebuildList() > 0
				r:Verdict(allRow:IsShown() == many, "Check all shows with the Lab on and a supported addon loaded: " .. tostring(many))
				r:Shot("addon support tools, Lab on")
				if many then
					allRow:Click()
					Wait(r, function() return T.checking == true end, 5)
					r:Sleep(0.5)
					r:Verdict(T.checkBusy.running and (T.checkBusy.text:GetText() or ""):find(" of ") ~= nil,
						"Check all pulses and counts: " .. tostring(T.checkBusy.text:GetText()))
					r:Shot("addon support tools, Check all running")
					Wait(r, function() return not T.checking end, 180)
					r:Verdict(not T.checking and not T.checkBusy.running and T.checkBusy.text:GetText() == "Done",
						"Check all ends on Done: " .. tostring(T.checkBusy.text:GetText()))
					r:Shot("addon support tools, Check all done")
				end
				AP.state.lab = false
				T.Refresh()
			end
		end },
	},
})

-- /cine debug addonspage: two answers only the game gives about the Addons page (UI/AddonsPage.lua), in seconds
-- (fix cards Tools/audits/2026-12-26-addons-on-demand.md and -addons-scroll.md):
--   1 ondemand  the reason GetAddOnInfo gives for an addon that is ticked on and loads on demand, and the page's word
--   2 scroll    a page opens at its top and a back button returns to the place left, on the real scroll frame
-- Hands off but for one Reload click (TipTac and its options ticked on, off again at the end).
ns.TestKit.Define({
	name = "addonspage",
	key = "addonsPageTest",
	title = "Addons page: On demand and scrolling",
	about = "What the game says of an addon that loads on demand, and where the page is scrolled to",
	addons = { "TipTac" },
	addonsLater = { "TipTacOptions" },
	gamepad = false,
	files = { "UI/AddonsPage.lua" },
	settings = {},
	steps = {
		{ key = "ondemand", title = "an addon that loads when needed says On demand", handsOff = true,
			proven = "addonspage run 1 (q0e0a, Forever): DEMAND_LOADED, On demand under Loaded, an unticked one Off", run = function(r)
			local AP = ns.AddonsPage
			local function Up() local p = AP.Panel() return p and p:IsVisible() end
			AP.SetFilter("loaded", "all", "")
			AP.Show()
			Wait(r, Up, 10)
			r:Verdict(Up() == true, "the Addons page is up")
			if not Up() then return end
			-- every addon's reason, counted, and each load-on-demand one's own line
			local entry, off, reasons = nil, nil, {}
			for _, e in ipairs(AP.Installed()) do
				local _, _, _, loadable, reason = C_AddOns.GetAddOnInfo(e.name)
				local kind = (e.loaded and "loaded" or "not loaded") .. "/" .. tostring(reason)
				reasons[kind] = (reasons[kind] or 0) + 1
				local demand = C_AddOns.IsAddOnLoadOnDemand(e.name)
				local ticked = C_AddOns.GetAddOnEnableState(e.name) > 0
				if demand and ticked then
					r:Log(("on demand, ticked: %s loaded=%s loadable=%s reason=%s waits=%s"):format(e.name, tostring(e.loaded),
						tostring(loadable), tostring(reason), tostring(e.waits)))
				end
				if e.name == "TipTacOptions" then entry = e end
				if demand and not ticked and not e.loaded and not off then off = e end
			end
			for kind, n in pairs(reasons) do r:Log(("reason %s: %d"):format(kind, n)) end
			local reason = select(5, C_AddOns.GetAddOnInfo("TipTacOptions"))
			r:Verdict(entry ~= nil and not entry.loaded and reason == "DEMAND_LOADED",
				"the game says DEMAND_LOADED for TipTacOptions, not loaded: " .. tostring(reason))
			if not entry then return end
			r:Verdict((AP.StateOf(entry)) == "later", "the page's status for it: " .. tostring((AP.StateOf(entry))))
			if off then
				r:Verdict((AP.StateOf(off)) == "off", "one that is unticked is still Off: " .. off.name .. " " .. tostring((AP.StateOf(off))))
			else
				r:Skip("no unticked load-on-demand addon here to compare")
			end
			local H = AP.homeView
			local function RowOf(name)
				for _, row in ipairs(H.rows) do if row:IsShown() and row.addon == name then return row end end
			end
			H.whereBtns.loaded:Click()
			r:Sleep(0.3)
			local row = RowOf("TipTacOptions")
			r:Verdict(row ~= nil and row.pill:GetText() == ns.L["On demand"] and row.sub:GetText() == ns.L["Loads when needed"],
				"its row under Loaded: " .. (row and (tostring(row.pill:GetText()) .. " / " .. tostring(row.sub:GetText())) or "none"))
			r:Shot("addons page, an On demand row", { behind = AP.Panel() })
			AP.SetFilter("off", "all", "tiptac")
			AP.Redraw()
			r:Sleep(0.3)
			r:Verdict(RowOf("TipTacOptions") == nil, "it isn't listed under Off")
			AP.SetFilter("loaded", "all", "")
			AP.Redraw()
			row = RowOf("TipTacOptions")
			if row then
				row:Click()
				r:Sleep(0.3)
				r:Verdict(AP.state.addon == "TipTacOptions" and not AP.detailView.scanBtn:IsShown(), "its page has no Scan button")
				r:Shot("an On demand addon's page", { behind = AP.Panel() })
			end
			AP.Home()
			r:Sleep(0.2)
		end },
		{ key = "scroll", title = "pages open at their top, back returns to your place", handsOff = true,
			proven = "addonspage run 1 (q0e0a, Forever): each page at 0, back at 300 where it was left", run = function(r)
			local AP = ns.AddonsPage
			local function Up() local p = AP.Panel() return p and p:IsVisible() end
			AP.SetFilter("all", "all", "")
			AP.Show()
			Wait(r, Up, 10)
			r:Sleep(0.5)
			if not Up() then r:Fail("the Addons page isn't up") return end
			local scroll = AP.Panel():GetParent()
			while scroll and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
			if not scroll then r:Fail("no scroll frame over the page") return end
			local function At() return Steps.Num(scroll:GetVerticalScroll()) or -1 end
			local function Range() return Steps.Num(scroll:GetVerticalScrollRange()) or -1 end
			-- scrolled down as far as the page goes, 300 at most, and read back: the place to come back to
			local function Down(what)
				scroll:SetVerticalScroll(math.max(0, math.min(300, Range())))
				r:Sleep(0.3)
				r:Log(("%s: scrolled to %.1f of %.1f"):format(what, At(), Range()))
				return At()
			end
			-- a click, the offset right after it, a frame later and settled
			local function Go(what, button)
				button:Click()
				local first = At()
				r:Sleep(0.05)
				local soon = At()
				r:Sleep(0.5)
				r:Log(("%s: %.1f at once, %.1f a moment later, %.1f settled, range %.1f"):format(what, first, soon, At(), Range()))
				return At()
			end
			-- the listed suite with the most modules: its page is the longest
			local suite, most = nil, 0
			for _, row in ipairs(AP.homeView.rows) do
				local n = row:IsShown() and row.addon and #AP.ModulesOf(row.addon) or 0
				if n > most then suite, most = row, n end
			end
			if not suite then r:Skip("no suite in the list") return end
			local name = suite.addon
			local home = Down("the list")
			r:Verdict(home > 30, ("the list scrolls: %.1f"):format(home))
			r:Verdict(Go("open " .. name .. ", " .. most .. " modules", suite) < 1, "a suite's page opens at its top")
			local place = Down("the suite's page")
			r:Verdict(place > 30, ("the suite's page scrolls: %.1f"):format(place))
			local card
			for _, c in ipairs(AP.detailView.cards) do if c:IsShown() then card = c end end
			if not card then r:Fail("no module card on " .. name) return end
			r:Verdict(Go("open its last module, " .. tostring(card.addon), card) < 1 and AP.state.addon == card.addon,
				"a module opened from far down is at its top")
			r:Shot("a module's page at its top", { behind = AP.Panel() })
			local back = Go("back to the suite", AP.detailView.back)
			r:Verdict(AP.state.addon == name and math.abs(back - place) < 1.5, ("back on the suite where it was: %.1f, left at %.1f"):format(back, place))
			back = Go("back to the list", AP.detailView.back)
			r:Verdict(AP.state.view == "home" and math.abs(back - home) < 1.5, ("back on the list where it was: %.1f, left at %.1f"):format(back, home))
			r:Shot("the list where it was left", { behind = SettingsPanel }) -- (the page itself is taller than the window)
			AP.SetFilter("loaded", "all", "")
		end },
	},
})

-- /cine debug addonsmart: the Addons page's judgment (FrameGuess.lua, UI/AddonsPage.lua). Hands off. Frames of our own
-- named like two real addons' stand in for theirs, on copies of the saved finds (the player's come back at the end).
--   1 look    the look for updates over every real frame: its cost by slice, and that a first one is only a note
--   2 sort    BoatTimers' page (no support): Scan, Ready / Not sure / the fold, a row picked, Add all
--   3 rowlist the row button's list with a search (ns.OpenPickList): typed, the keys, a pick, its shots
--   4 update  HealKit (supported) after a pretended update: one frame new, one gone, the list's line, its X
-- Into CinematicDB.addonSmartTestLog.
local smart = {} -- the stand-ins
local function StandIn(name, x)
	local frame = smart[name]
	if not frame then
		-- (made on nothing, then put on the screen: one made there is known as ours by the call that made it)
		frame = CreateFrame("Frame", name)
		frame:SetParent(UIParent)
		frame:SetSize(120, 40)
		frame.tex = frame:CreateTexture(nil, "ARTWORK")
		frame.tex:SetAllPoints()
		frame.tex:SetColorTexture(0.2, 0.5, 0.7, 1)
		smart[name] = frame
	end
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, -60)
	frame:Show()
	return frame
end
local SMART_KEYS = { "foundFrames", "extraFrames", "joinedFrames", "frameMaps", "frameAddons", "addonLooks", "smartFindLooks",
	"frameRules", "ignoredFrames" }
local function Copies(r)
	for _, key in ipairs(SMART_KEYS) do
		if type(ns.db[key]) == "table" then r:Set(key, _G.CopyTable(ns.db[key])) end
	end
end
-- Starts the look and waits for its end; its stats, or nil.
local function LookNow(r)
	local started = Wait(r, function() return ns.CheckingAddonUpdates() or ns.CheckAddonUpdates() end, 30)
	if not started then return nil end
	local stats = ns.updateLookStats
	return Wait(r, function() return not ns.CheckingAddonUpdates() end, 60) and stats or nil
end
-- The page's cards that are up, by name, and its headings and folds in one line.
local function Cards()
	local cards, words = {}, {}
	for _, item in ipairs(ns.AddonsPage.detailView.pool) do
		if item.kind == "row" and item.frame:IsShown() then cards[item.name:GetText() or "?"] = item end
		if item.kind == "text" and item.fs:IsShown() then words[#words + 1] = item.fs:GetText() end
		if item.kind == "link" and item.btn:IsShown() then words[#words + 1] = item.btn.text:GetText() end
	end
	return cards, table.concat(words, " | ")
end
local function CardFits(r, item, what)
	local add, pick = item.b[3], item.b[2]
	local right, left = Steps.Num(item.name:GetLeft()), Steps.Num(pick:IsShown() and pick:GetLeft() or add:GetLeft())
	local wide = Steps.Num(item.sub:GetStringWidth())
	r:Verdict(right and left and wide and right + math.min(wide, 300) <= left + 0.5 or false,
		("%s: its words end before its buttons (%s from %s, buttons at %s)"):format(what, Steps.Show(wide), Steps.Show(right), Steps.Show(left)))
end
-- The page as players get it: Support Lab (dev only) calls an addon it knows "new" and draws a page of its own (run 1).
local kindWas
local function PlayersPage(on)
	if on and not kindWas then
		kindWas = SL.KindOf
		SL.KindOf = function(name) return ns.IsSupportedAddon(name) and "ok" or "nodata" end
	elseif not on and kindWas then
		SL.KindOf, kindWas = kindWas, nil
	end
end
local function PageUp(r)
	local AP = ns.AddonsPage
	AP.SetFilter("loaded", "all", "")
	AP.Show()
	Wait(r, function() local p = AP.Panel() return p and p:IsVisible() end, 10)
	r:Sleep(0.5)
	local up = AP.Panel() and AP.Panel():IsVisible() and (Steps.Num(AP.Panel():GetEffectiveAlpha()) or 0) > 0.9
	r:Verdict(up or false, "the Addons page is up, nothing over it")
	return up
end

ns.TestKit.Define({
	name = "addonsmart",
	key = "addonSmartTest",
	title = "Addons page: sure finds, better guesses, updates",
	about = "Sorts what a scan finds, guesses its rows, and notices what an addon's update changed; nothing to do",
	addons = { "HealKit", "BoatTimers" },
	gamepad = false,
	files = { "UI/AddonsPage.lua", "FrameGuess.lua" },
	settings = SMART_KEYS,
	putBack = function()
		PlayersPage(false)
		for _, frame in pairs(smart) do frame:Hide() end
		ns.BuildManagedList()
	end,
	steps = {
		{ key = "look", title = "the look for updates: what it costs, a first one says nothing", handsOff = true,
			proven = "addonsmart run 1 (q9b20, Forever): 142 ms over 76 slices, worst 8.9 ms, no find added",
			gameOnly = "the stand-in game has no character id and no real globals; Tools/offline/addonsmart.lua plays it", run = function(r)
			Copies(r)
			r:Set("addonLooks", {})
			local found = 0
			for _ in pairs(ns.db.foundFrames) do found = found + 1 end
			local stats = LookNow(r)
			r:Verdict(stats ~= nil, "a first look starts and ends")
			if not stats then return end
			r:Log(("look: %.1f ms in all, %d slices, the worst %.1f ms"):format(stats.ms, stats.slices, stats.worst))
			r:Verdict(stats.worst < 12, ("no slice over 12 ms: %.1f"):format(stats.worst))
			local addons, after = 0, 0
			for addon, look in pairs(ns.db.addonLooks) do
				local roots, rows, mine = 0, 0, look.chars[UnitGUID("player")]
				for _ in pairs(look.roots) do roots = roots + 1 end
				for _ in pairs(mine and mine.rows or {}) do rows = rows + 1 end
				addons = addons + 1
				r:Log(("  %s %s: %d kinds of its own, %d of its rows"):format(addon, mine and mine.v or "?", roots, rows))
				if mine and mine.gone then r:Fail(addon .. " says frames are gone on a first look") end
			end
			for _ in pairs(ns.db.foundFrames) do after = after + 1 end
			r:Verdict(addons > 0 and after == found, ("%d addons noted, no find added (%d, was %d)"):format(addons, after, found))
			r:Verdict(ns.db.addonLooks.HealKit ~= nil and ns.db.addonLooks.BoatTimers == nil, "HealKit (supported) noted, BoatTimers (not) isn't")
			r:Verdict(ns.CheckAddonUpdates() == false, "same versions: no second look")
		end },
		{ key = "sort", title = "a scan sorted, a row picked, Add all", handsOff = true,
			gameOnly = "real frames and the game's own word on who made them; Tools/offline/addonsmart.lua plays it", run = function(r)
			local AP = ns.AddonsPage
			Copies(r)
			local db = ns.db
			for name, known in pairs(db.foundFrames) do if known.addon == "BoatTimers" then db.foundFrames[name] = nil end end
			PlayersPage(true)
			StandIn("BoatTimersTargetBox", 40)
			StandIn("BoatTimersThing", 200)
			StandIn("BoatTimersSearchBox", 360)
			if not PageUp(r) then return end
			AP.Open("BoatTimers")
			r:Sleep(0.3)
			AP.detailView.scanBtn:Click()
			r:Sleep(2.5)
			AP.detailView.scanBtn:Click() -- (Stop)
			r:Sleep(0.3)
			local known = db.foundFrames
			for name, f in pairs(known) do
				if f.addon == "BoatTimers" then
					r:Log(("  %s: %s, row %s, clue %s %s, byName %s"):format(name, tostring((ns.FoundSort(name, f))), tostring(f.follow),
						tostring(f.clue), tostring(f.word), tostring(f.byName)))
				end
			end
			local function Is(name) return known[name] and (ns.FoundSort(name, known[name])) or "not found" end
			r:Verdict(Is("BoatTimersTargetBox") == "ready" and known.BoatTimersTargetBox.follow == "target", "a word in its name: Ready, Target: " .. Is("BoatTimersTargetBox"))
			r:Verdict(Is("BoatTimersThing") == "unsure", "no clue: Not sure: " .. Is("BoatTimersThing"))
			r:Verdict(Is("BoatTimersSearchBox") == "fold", "named like a window: folded: " .. Is("BoatTimersSearchBox"))
			local cards, words = Cards()
			r:Log("page: " .. words)
			local ready, thing = cards.BoatTimersTargetBox, cards.BoatTimersThing
			r:Verdict(ready ~= nil and thing ~= nil and cards.BoatTimersSearchBox == nil, "the two are cards, the folded one isn't")
			if not (ready and thing) then return end
			CardFits(r, ready, "a ready card")
			CardFits(r, thing, "a not sure card")
			r:Shot("addons page, Ready and Not sure", { behind = SettingsPanel })
			thing.b[2]:Click()
			r:Sleep(0.4)
			r:Verdict(ns.PickListShown() ~= nil, "the row's button opens its list")
			ns.ClosePickList()
			ns.SetFoundRow("BoatTimersThing", "minimap")
			AP.Redraw()
			r:Sleep(0.2)
			thing = Cards().BoatTimersThing
			r:Verdict(thing ~= nil and thing.b[2].text:GetText() == ns.RowLabel("minimap") and Is("BoatTimersThing") == "ready",
				"a picked row shows on its card, and it is Ready")
			if thing then CardFits(r, thing, "a picked card") end
			known.BoatTimersThing.rowPicked, known.BoatTimersThing.follow, known.BoatTimersThing.clue = nil, nil, "none"
			StandIn("BoatTimersFocusBox", 520)
			ns.FindFoundFrames()
			AP.Redraw()
			r:Sleep(0.2)
			r:Verdict(AP.detailView.addAll:IsShown(), "Add all is up for two ready ones")
			-- (a heading's box is as wide as the page, run 2's false FAIL: one whose words end before Clear is clear of it)
			local clear, heads = Steps.Num(AP.detailView.clearAll:GetLeft()), {}
			for _, item in ipairs(AP.detailView.pool) do
				if item.kind == "text" and item.fs:IsShown() and clear
					and (Steps.Num(item.fs:GetLeft()) or clear) + (Steps.Num(item.fs:GetStringWidth()) or 0) < clear then
					heads[#heads + 1] = item.fs
				end
			end
			local over = r:Overlaps(AP.detailView.addAll, AP.detailView, heads)
			r:Verdict(not over or #over == 0, "Add all covers nothing: " .. tostring(type(over) == "table" and table.concat(over, ", ") or over))
			AP.detailView.addAll:Click()
			r:Sleep(0.3)
			r:Verdict(db.extraFrames.BoatTimersTargetBox and db.extraFrames.BoatTimersFocusBox and not db.extraFrames.BoatTimersThing
				and not db.extraFrames.BoatTimersSearchBox or false, "Add all took the ready ones only")
			r:Shot("addons page, after Add all", { behind = SettingsPanel })
			for _, name in ipairs({ "BoatTimersTargetBox", "BoatTimersFocusBox" }) do ns.FrameMapRemove("BoatTimers", name) end
			-- what a redraw is made of (run 1: 27 ms for HealKit's page)
			local function Ms(times, fn)
				local from = debugprofilestop()
				for _ = 1, times do fn() end
				return (debugprofilestop() - from) / times
			end
			for _, addon in ipairs({ "BoatTimers", "HealKit" }) do
				AP.Open(addon)
				r:Sleep(0.3)
				local all = Ms(10, AP.Redraw)
				local newWas, goneWas, scanWas = AP.NewOf, ns.AddonGone, AP.ScanOf
				local scan, gone, new = Ms(10, function() scanWas(addon) end), Ms(10, function() goneWas(addon) end), Ms(10, function() newWas(addon) end)
				AP.NewOf, ns.AddonGone = function() return 0 end, function() end
				local without = Ms(10, AP.Redraw)
				AP.NewOf, ns.AddonGone = newWas, goneWas
				r:Log(("%s redraw %.2f ms, %.2f without the update parts; ScanOf %.2f, AddonGone %.2f, NewOf %.2f"):format(addon, all,
					without, scan, gone, new))
			end
		end },
		{ key = "rowlist", title = "the row button's list: search, keys, a pick", handsOff = true,
			gameOnly = "real frames and the game's own word on who made them; Tools/offline/addonsmart.lua plays it", run = function(r)
			local AP = ns.AddonsPage
			Copies(r)
			local known = ns.db.foundFrames
			for name, f in pairs(known) do if f.addon == "BoatTimers" then known[name] = nil end end
			PlayersPage(true)
			StandIn("BoatTimersThing", 200)
			if not PageUp(r) then return end
			AP.Open("BoatTimers")
			ns.FindFoundFrames()
			AP.Redraw()
			r:Sleep(0.3)
			local thing = Cards().BoatTimersThing
			r:Verdict(thing ~= nil, "the find is a card")
			if not thing then return end
			-- (Your mouse doesn't count while this runs: a click off the list closes it, as it should, and steering the
			-- camera lost runs qe683 and likely qcb59. The list keeps what closed it: anything else is a FAIL.)
			local function OpenList()
				thing.b[2]:Click()
				local up = ns.PickListShown()
				if up then up:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
				return up
			end
			local from = debugprofilestop()
			local win = OpenList()
			r:Log(("first open, the window made: %.2f ms"):format(debugprofilestop() - from))
			r:Verdict(win ~= nil, "the row's button opens its list")
			if not win then return end
			r:Sleep(0.3)
			local function StillUp(what)
				if ns.PickListShown() then return true end
				return r:Fail(("%s: the list closed: %s, its button visible %s"):format(what, tostring(win.closedBy),
					tostring(thing.b[2]:IsVisible()))) and false
			end
			if not StillUp("0.3 s after the open") then return end
			local _, shown, lit = ns.PickListShown()
			r:Verdict(win.box:HasFocus(), "the search has the keys at once")
			r:Verdict(#shown > 60 and lit == 1, ("%d rows, row %d lit"):format(#shown, lit))
			local function ListShot(label)
				if not StillUp(label) then return false end
				r:Shot(label, { behind = SettingsPanel })
				return StillUp(label .. ", after the shot")
			end
			local function Inside(what)
				local left, right, top, bottom = Steps.Num(win:GetLeft()), Steps.Num(win:GetRight()), Steps.Num(win:GetTop()), Steps.Num(win:GetBottom())
				r:Verdict(left and left >= 0 and bottom >= 0 and top * win:GetScale() <= UIParent:GetHeight() + 1 or false, what .. ": all on the screen")
				local out, cut = 0, {}
				for _, row in ipairs(win.rows) do
					if row:IsShown() then
						if row:GetBottom() < bottom or row:GetRight() > right then out = out + 1 end
						if row.words:IsTruncated() then cut[#cut + 1] = row.words:GetText() end
					end
				end
				r:Verdict(out == 0 and #cut == 0, ("%s: rows inside, no name cut (%d out, cut: %s)"):format(what, out, table.concat(cut, ", ")))
			end
			Inside("opened")
			if not ListShot("row list, opened") then return end
			r:Type(win.box, "raid", "the search")
			local _, raid = ns.PickListShown()
			r:Verdict(#raid > 5 and raid[1].label:lower():find("^raid") ~= nil, ("raid: %d rows, first %s"):format(#raid, raid[1] and raid[1].label or "none"))
			Inside("raid typed")
			if not ListShot("row list, raid typed") then return end
			r:Type(win.box, "zzqx", "the search")
			r:Verdict(win.none:IsShown(), "nothing fits: it says so")
			if not ListShot("row list, nothing found") then return end
			win.clear:Click()
			r:Sleep(0.2)
			r:Verdict(#select(2, ns.PickListShown()) > 60 and win.box:HasFocus(), "the X empties it and keeps the keys")
			win:GetScript("OnMouseWheel")(win, -100)
			r:Sleep(0.1)
			Inside("scrolled to its end")
			if not ListShot("row list, scrolled to its end") then return end
			-- a letter's cost, and what it leaves behind
			collectgarbage("collect")
			local kb = collectgarbage("count")
			from = debugprofilestop()
			for i = 1, 20 do
				win.box:SetText(i % 2 == 0 and "ra" or "min")
				win.box:GetScript("OnTextChanged")(win.box, true)
			end
			r:Log(("a letter typed: %.3f ms, %.2f KB"):format((debugprofilestop() - from) / 20, (collectgarbage("count") - kb) / 20))
			r:Type(win.box, "minimap", "the search")
			win.box:GetScript("OnEnterPressed")(win.box)
			r:Sleep(0.3)
			r:Verdict(ns.PickListShown() == nil and known.BoatTimersThing.follow == "minimap", "Enter picks Minimap and closes: " .. tostring(known.BoatTimersThing.follow))
			thing = Cards().BoatTimersThing
			r:Verdict(thing ~= nil and thing.b[2].text:GetText() == ns.RowLabel("minimap"), "the card shows it")
			if not thing then return end
			OpenList()
			r:Sleep(0.2)
			local _, list, on = ns.PickListShown()
			r:Verdict(list ~= nil and list[on].value == "minimap", "opened again: Minimap is lit")
			if not ListShot("row list, Minimap picked") then return end
			SettingsPanel:Hide()
			r:Sleep(0.2)
			r:Verdict(ns.PickListShown() == nil, "the settings closed: the list goes with them")
		end },
		{ key = "update", title = "an addon after an update: one new, one gone", handsOff = true,
			proven = "addonsmart run 1 (q9b20, Forever): Needs a look, 2 frames gone, 1 new, on the list and its page",
			gameOnly = "real frames and the game's own word on who made them; Tools/offline/addonsmart.lua plays it", run = function(r)
			local AP = ns.AddonsPage
			Copies(r)
			r:Set("addonLooks", {})
			if not LookNow(r) then r:Fail("the first look didn't end") return end
			local look = ns.db.addonLooks.HealKit
			local mine = look and look.chars[UnitGUID("player")]
			if not mine then r:Fail("HealKit wasn't noted") return end
			-- pretend: the note is of an older version, whose rows had two frames this one hasn't
			mine.v = "1.0"
			mine.rows = { HealKitOldTarget = "HealKitOldTarget", HealKitOldFocus = "HealKitOldFocus" }
			look.roots.HealKitTargetExtra = nil -- (left from a run before with no /reload between)
			StandIn("HealKitTargetExtra", 40)
			r:Verdict(LookNow(r) ~= nil, "a changed version starts a look")
			local gone, from = ns.AddonGone("HealKit")
			r:Verdict(gone and #gone == 2 and from == "1.0" or false, "gone: " .. (gone and table.concat(gone, ", ") or "none"))
			r:Verdict(AP.NewOf("HealKit") == 1, "new: " .. AP.NewOf("HealKit"))
			if not PageUp(r) then return end
			AP.SetFilter("loaded", "all", "healkit")
			AP.Home()
			r:Sleep(0.3)
			local row
			for _, each in ipairs(AP.homeView.rows) do if each:IsShown() and each.addon == "HealKit" then row = each end end
			r:Log("its line: " .. tostring(row and row.sub:GetText()) .. " / " .. tostring(row and row.pill:GetText()))
			r:Verdict(row ~= nil and row.pill:GetText() == ns.L["Needs a look"], "the list says Needs a look")
			if row then
				r:Verdict((Steps.Num(row.sub:GetStringWidth()) or 999) <= 300, "its line fits: " .. Steps.Show(row.sub:GetStringWidth()))
			end
			r:Shot("addons list, an updated addon", { behind = SettingsPanel })
			AP.Open("HealKit")
			r:Sleep(0.4)
			local cards, words = Cards()
			r:Log("page: " .. words)
			local said, new = cards[ns.L["%d frames gone"]:format(2)], cards.HealKitTargetExtra
			r:Verdict(said ~= nil and new ~= nil, "its page has both cards")
			if new then CardFits(r, new, "the new frame's card") end
			local scroll = AP.Panel():GetParent()
			while scroll and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
			if scroll and said then ScrollTo(said.frame) r:Sleep(0.3) end
			r:Shot("an updated addon's page", { behind = SettingsPanel })
			local from2 = debugprofilestop()
			for _ = 1, 20 do AP.Redraw() end
			r:Log(("a redraw of its page: %.2f ms"):format((debugprofilestop() - from2) / 20))
			if said then
				said = Cards()[ns.L["%d frames gone"]:format(2)]
				said.dismiss:Click()
				r:Sleep(0.2)
				r:Verdict(ns.AddonGone("HealKit") == nil, "its X puts the gone ones away")
			end
			AP.SetFilter("loaded", "all", "")
			AP.Home()
		end },
	},
})
