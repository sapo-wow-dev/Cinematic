-- /cine debug census: the frame census, the Scan frames page, the hover scan and the
-- facts the game has to settle (Tools/addon-autosupport-plan.md, section 12). Hands
-- off; reads the UI and writes to no other addon's frame. Dev copy only.
--   1 census   a census of every addon loaded: the counts, how often the order the
--              frames were made in agrees with the game's word on a named frame's
--              maker (unknown 1), hidden frames, ones that refuse, what hangs on what
--   2 mouse    what GetMouseFoci gives on this client (unknown 3), the hover scan
--              turned on and off
--   3 page     the Scan frames page opened, scanned and one addon opened, a shot;
--              the mouse on a row outlines its frame (the outline asked for, as the
--              poll asks), a shot
--   4 conflicts  the Conflicts page's Method column made for a row that holds a frame
-- Cost of the census itself is logged (ms, frames read).
local _, ns = ...
local Steps = ns.TestSteps

local function Wait(r, check, seconds)
	local waited = 0
	while waited < seconds and not check() do
		r:Sleep(0.25)
		waited = waited + 0.25
	end
	return check()
end

ns.TestKit.Define({
	name = "census",
	key = "censusTest",
	title = "Frame census and Scan frames",
	about = "Reads every addon's frames, hidden ones too; checks what the plan left unknown; the Scan frames page",
	needs = "Out of a fight",
	gamepad = false,
	cineMode = true,
	files = { "FrameCensus.lua", "FrameMaps.lua", "UI/FrameScan.lua", "UI/RowPeek.lua", "Conflicts.lua" },
	settings = {},
	steps = {
		{ key = "census", title = "a census of every addon loaded", run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			r:Log(("EnumerateFrames: %s, markers made at load: %d"):format(type(EnumerateFrames), ns.CensusMarkerCount()))
			r:Verdict(type(EnumerateFrames) == "function", "EnumerateFrames is there")
			local result, err
			local started = debugprofilestop()
			local done = false
			ns.CensusRun({}, function(res, e) result, err, done = res, e, true end)
			Wait(r, function() return done end, 60)
			local took = debugprofilestop() - started
			r:Verdict(result ~= nil, "the census finished: " .. tostring(err))
			if not result then return end
			r:Log(("read %d frames of %d scanned from %d addons, %.1f ms of work in %.0f ms wall"):format(#result.frames,
				result.scanned, ns.CensusAddonCount(result), result.ms, took))
			r:Log(("order check (unknown 1): %d of %d named frames agree with the game's word, rate %s, trusted %s"):format(
				result.orderAgree, result.orderTotal, tostring(result.orderRate), tostring(result.orderTrusted)))
			r:Verdict(not result.cut, "not cut at the limit")
			local hidden, refuses, unnamed, sure, rows, deps = 0, 0, 0, 0, 0, 0
			for _, rec in ipairs(result.frames) do
				if rec.shown == false then hidden = hidden + 1 end
				if rec.refuses then refuses = refuses + 1 end
				if not rec.named then unnamed = unnamed + 1 end
				if rec.sure then sure = sure + 1 end
				if rec.row and ns.RowLabel(rec.row) then rows = rows + 1 end
			end
			for _ in pairs(result.dependents or {}) do deps = deps + 1 end
			r:Log(("hidden %d, refusing addon code %d, unnamed %d, sure %d, with a row guess %d, frames something hangs on %d"):format(
				hidden, refuses, unnamed, sure, rows, deps))
			r:Log("hidden frames found: " .. hidden .. " (none is possible: a character with a small UI)")
			-- (for Tools/census/census.py: the frames as lines, in the saved variables)
			_G.CinematicDB.censusLog = ns.CensusDump()
			r:Log("saved CinematicDB.censusLog: " .. tostring(_G.CinematicDB.censusLog and #_G.CinematicDB.censusLog) .. " lines")
			local addons = {}
			for addon, list in pairs(result.byAddon) do addons[#addons + 1] = ("%s %d"):format(addon, #list) end
			table.sort(addons)
			r:Log("by addon: " .. table.concat(addons, ", "))
			-- the cost, as the plan promised: the slice budget held
			r:Verdict(result.ms < 3000, ("the census's own work stayed small: %.0f ms"):format(result.ms))
		end },
		{ key = "mouse", title = "what is under the mouse, and the hover scan", run = function(r)
			r:Log(("GetMouseFoci: %s, GetMouseFocus: %s"):format(type(GetMouseFoci), type(GetMouseFocus)))
			local list = ns.CensusUnderMouse()
			r:Log(("under the mouse now: %s, %d entries, first: %s"):format(type(list), list and #list or -1,
				list and list[1] and tostring(list[1].GetName and list[1]:GetName() or list[1]) or "none"))
			r:Verdict(list ~= nil, "the client answers what is under the mouse")
			ns.CensusHover(true)
			r:Sleep(1.2)
			local on = ns.CensusHovering()
			ns.CensusHover(false)
			r:Verdict(on and not ns.CensusHovering(), "the hover scan turns on and off")
			local stats = ns.CensusHoverStats()
			r:Log(("hover scan: %s spots seen, %s hover-only frames found"):format(tostring(stats.spots), tostring(stats.found)))
		end },
		{ key = "page", title = "the Scan frames page", run = function(r)
			if not (_G.SettingsPanel and _G.SettingsPanel:IsShown()) then ns.OpenOptions("Profiles") r:Sleep(1) end
			local ok, hub = pcall(ns.ShowHubPage, "Addon Scan Frames")
			r:Verdict(ok and hub ~= nil, "the part is picked: " .. tostring(hub))
			r:Sleep(1)
			local panel = ns.frameScanPanel
			r:Verdict(panel ~= nil and panel:IsVisible(), "the panel is on screen")
			if not (panel and ns.CensusResult()) then return end
			panel.Refresh()
			if panel.onResize then panel.onResize() end
			r:Sleep(0.5)
			-- the first addon opened: its header's click
			local first
			for _, child in ipairs({ panel:GetChildren() }) do
				for _, row in ipairs({ child:GetChildren() }) do
					if row.item and row.item.head and not first then first = row end
				end
			end
			r:Verdict(first ~= nil, "a header row is there")
			if first then
				first:GetScript("OnMouseUp")(first)
				r:Sleep(0.5)
			end
			r:Shot("the Scan frames page, an addon opened")
			-- the mouse on EVERY row, count rows ("12 unnamed frames", "+N more") too: qe171's
			-- error was the tip reading a frame that a count row doesn't have (UI/FrameScan.lua RowTip)
			local entered, bad, counts = 0, nil, 0
			for _, child in ipairs({ panel:GetChildren() }) do
				for _, row in ipairs({ child:GetChildren() }) do
					local enter = row.item and row:IsShown() and row:GetScript("OnEnter")
					if enter then
						entered = entered + 1
						if row.item.more then counts = counts + 1 end
						local okTip, errTip = pcall(enter, row)
						if not okTip and not bad then bad = errTip end
						if row:GetScript("OnLeave") then row:GetScript("OnLeave")(row) end
					end
				end
			end
			r:Log(("tips tried on %d rows, %d of them count rows"):format(entered, counts))
			r:Verdict(entered > 0 and not bad, "the mouse on every row raises no error: " .. tostring(bad))
			-- the mouse on a frame row: its frame outlined, as the poll asks
			local target
			for _, child in ipairs({ panel:GetChildren() }) do
				for _, row in ipairs({ child:GetChildren() }) do
					local rec = row.item and row.item.rec
					-- (one with a place on screen: a hidden frame with no place gets no outline, by RowPeek's design: qe171 hit ActionStatus)
					if rec and rec.named and rec.frame and ns.PeekHasPlace(rec.frame) and row:IsShown() and not target then target = row end
				end
			end
			if not target then r:Log("no listed frame has a place on screen: the outline isn't tried") end
			if target then
				r:Log("a frame row: " .. tostring(target.item.rec.name))
				ns.PeekPoll() -- (a poll with the mouse elsewhere: nothing)
				target.IsMouseOver = function() return true end
				ns.PeekPoll()
				local out, word = ns.PeekOutline(1)
				r:Log(("outline: shown %s, word %q"):format(tostring(out and out:IsShown()), tostring(word)))
				r:Verdict(out ~= nil and out:IsShown() and true or false, "an outline on the row's frame")
				r:Shot("a frame row hovered, its frame outlined")
				target.IsMouseOver = nil
				ns.PeekPoll()
			end
			r:Verdict(not (ns.PeekOutline(1) and ns.PeekOutline(1):IsShown()), "the outline gone with the mouse")
			r:Verdict(ns.peekFrames == nil, "nothing kept up by name")
		end },
		{ key = "conflicts", title = "the Conflicts page's Method column", run = function(r)
			local row
			for _, each in ipairs(ns.CONFLICTS) do
				if ns.FrameMethodKind(each) then row = each break end
			end
			if not row then
				r:Log("no fight or clash row on this account: the Method column isn't made (offline methods.lua covers it)")
				return
			end
			local ok = pcall(ns.ShowHubPage, "Addon Conflicts")
			r:Verdict(ok, "the Conflicts page is picked")
			r:Sleep(1)
			local made
			for _, each in ipairs(ns.conflictPageRows or {}) do
				if each.method and each:IsShown() then made = each end
			end
			r:Verdict(made ~= nil, "a row with a Method dropdown is on the page")
			r:Log("facts: " .. tostring(made and made.facts:GetText()))
			r:Shot("the Conflicts page with a Method column")
		end },
	},
})
