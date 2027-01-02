-- Cinematic: the Scan frames part of the Addons page (Advanced Frames). A button
-- reads the UI for the frames other addons made, hidden ones too
-- (FrameCensus.lua), and lists them by addon with what is known of each: shown,
-- hidden or only brought up by the mouse, whose it is and how sure that is, and
-- the Standard Frames row it would fade with. A tick turns a named frame on
-- (FrameMaps.lua: it fades as any added frame does). The mouse on a row outlines
-- its frame on the screen (RowPeek.lua), a hidden one where it would be. The
-- Hover scan button records which frames only show when the mouse is over
-- something. Nothing is changed by looking; a tick is the only write.
--
-- Cost: nothing until a button is pressed. The list is a pool of ROWS frames,
-- bound again on each refresh (no frames made past the first fill). The
-- census is sliced (FrameCensus.lua); its result is kept while the page is
-- open and dropped when the settings close.
local _, ns = ...
local L = ns.L

local ROW_H, HEAD_H, TOP_H = 22, 26, 76
local MAX_ROWS = 40 -- frames listed under one addon, the rest counted
local ROWS_POOL = 90

function ns.BuildFrameScanPanel(parent, width)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetSize(width, 1)

	local intro = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	intro:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -2)
	intro:SetWidth(width - 12)
	intro:SetJustifyH("LEFT")
	intro:SetText(L["Reads the UI for the frames other addons made, hidden ones too, so CineMode can fade them with the rest. Looking changes nothing: a frame is only turned on when you tick it. Point at a row to see its frame on the screen."])

	local scan = ns.PanelButton(panel)
	scan:SetSize(120, 22)
	scan:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -34)
	scan:SetText(L["Scan frames"])
	local hoverButton = ns.PanelButton(panel)
	hoverButton:SetSize(140, 22)
	hoverButton:SetPoint("LEFT", scan, "RIGHT", 8, 0)
	hoverButton:SetText(L["Hover scan"])
	local status = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	status:SetPoint("LEFT", hoverButton, "RIGHT", 10, 0)
	status:SetJustifyH("LEFT")
	status:SetText(L["Not scanned yet."])

	local list = CreateFrame("Frame", nil, panel)
	list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -TOP_H)
	list:SetSize(width, 1)

	local expanded = {}
	local items = {}
	local pool = {}

	-- What an outline says of a frame: its look and a word.
	local function Look(rec)
		local accepted = (ns.db.extraFrames[rec.name] or rec.name and ns.JoinedRow(rec.name)) and true or false
		local shown = ns.Reachable(rec.frame) and ns.Flag(rec.frame:IsShown())
		if accepted then return "on", shown and L["Turned on"] or L["Turned on, hidden now"] end
		if shown then return "off", L["Found, not turned on yet"] end
		if rec.reveal == "hover" then
			return "off", rec.revealBy and L["Appears when the mouse is over %s"]:format(rec.revealBy)
				or L["Appears when the mouse is over something"]
		end
		return "off", L["Hidden now"]
	end

	local function Refs(item)
		local out = {}
		if item.head then
			for i, rec in ipairs(item.list) do
				if i > 6 then break end
				local look, word = Look(rec)
				out[#out + 1] = { frame = rec.frame, look = look, word = i == 1 and word or nil }
			end
			return out
		end
		local rec = item.rec
		local look, word = Look(rec)
		out[1] = { frame = rec.frame, look = look, word = word, keep = look == "on" }
		for _, dep in ipairs(ns.CensusDependents(rec.frame) or {}) do
			if #out >= 6 then break end
			out[#out + 1] = { frame = dep.frame, look = "dep" }
		end
		return out
	end

	local function StateOf(rec)
		if rec.refuses then return L["Refuses"], 0.9, 0.5, 0.4 end
		if rec.reveal == "hover" then return L["Hover"], 0.56, 0.82, 1 end
		if rec.shown == false then return L["Hidden"], 0.6, 0.6, 0.6 end
		return L["Shown"], 0.43, 0.83, 0.54
	end

	local function RowTip(self)
		local item = self.item
		-- (a count row, "12 unnamed frames" or "+N more frames", has no frame: no tip)
		if not item or item.head or item.more then return end
		local rec = item.rec
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(rec.name, 1, 1, 1)
		GameTooltip:AddLine(L["Made by %s (%s)."]:format(rec.owner or "?", rec.how == "parent" and L["by the frame it is inside"]
			or L["by its name"]), 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine(rec.sure and L["The game itself says so."] or L["A guess: the game doesn't confirm it."],
			rec.sure and 0.43 or 1, rec.sure and 0.83 or 0.8, rec.sure and 0.54 or 0.3, true)
		if rec.row and rec.rowWhy then
			GameTooltip:AddLine(L["Would fade with %s: %s."]:format(ns.RowLabel(rec.row) or rec.row, rec.rowWhy), 0.8, 0.8, 0.8, true)
		end
		if rec.chain and rec.chain ~= "" then GameTooltip:AddLine(L["Inside: %s"]:format(rec.chain), 0.6, 0.6, 0.6, true) end
		if rec.rel then GameTooltip:AddLine(L["Hangs on %s"]:format(rec.rel), 0.6, 0.6, 0.6, true) end
		if not rec.named then GameTooltip:AddLine(L["No name of its own: it can't be turned on from here."], 1, 0.6, 0.3, true) end
		if rec.refuses then GameTooltip:AddLine(L["It refuses addon code (protected)."], 1, 0.6, 0.3, true) end
		GameTooltip:Show()
	end

	local function MakeRow(i)
		local row = CreateFrame("Frame", nil, list)
		row:SetSize(width, ROW_H)
		row:EnableMouse(true)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.bg:SetColorTexture(1, 1, 1, 0.04)
		row.arrow = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		row.arrow:SetPoint("LEFT", row, "LEFT", 6, 0)
		row.check = ns.SkinCheck(CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"))
		row.check:SetSize(22, 22)
		row.check:SetPoint("LEFT", row, "LEFT", 22, 0)
		row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", row, "LEFT", 48, 0)
		row.name:SetWidth(width * 0.38)
		row.name:SetJustifyH("LEFT")
		row.state = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		row.state:SetPoint("LEFT", row, "LEFT", width * 0.38 + 56, 0)
		row.who = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		row.who:SetPoint("LEFT", row, "LEFT", width * 0.38 + 120, 0)
		row.fades = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.fades:SetPoint("LEFT", row, "LEFT", width * 0.38 + 190, 0)
		row.fades:SetJustifyH("LEFT")
		row:SetScript("OnMouseUp", function(self)
			local item = self.item
			if item and item.head then
				expanded[item.addon] = not expanded[item.addon] or nil
				panel.Refresh()
				if panel.onResize then panel.onResize() end
			end
		end)
		row:SetScript("OnEnter", RowTip)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row.check:SetScript("OnClick", function(self)
			local item = self:GetParent().item
			if not item or item.head then return end
			local rec = item.rec
			if self:GetChecked() then
				local ok, why = ns.FrameMapAccept(item.addon, rec.name, rec.row)
				if not ok then
					self:SetChecked(false)
					if why ~= "held by a row" then ns.Print(L["%s can't be turned on: %s."]:format(rec.name, why or "?")) end -- (that one the chat has said)
				end
			else
				ns.FrameMapRemove(item.addon, rec.name)
			end
			panel.Refresh()
		end)
		pool[i] = row
		return row
	end

	local function Build()
		wipe(items)
		local r = ns.CensusResult()
		if not r then return end
		local addons = {}
		for addon in pairs(r.byAddon) do addons[#addons + 1] = addon end
		table.sort(addons, function(a, b)
			if (a == "(no owner)") ~= (b == "(no owner)") then return b == "(no owner)" end
			return a:lower() < b:lower()
		end)
		for _, addon in ipairs(addons) do
			local frames = r.byAddon[addon]
			table.sort(frames, function(a, b)
				if a.named ~= b.named then return a.named end
				if (a.sure and 1 or 0) ~= (b.sure and 1 or 0) then return a.sure and true or false end
				return a.name < b.name
			end)
			items[#items + 1] = { head = true, addon = addon, list = frames }
			if expanded[addon] then
				-- (the named ones: an unnamed frame has only a made-up id to show, and can't be
				-- turned on; qe171/q11ef 2026-12-18 listed 58 of them. They're counted in one line.)
				local named = 0
				for _, rec in ipairs(frames) do
					if rec.named then named = named + 1 end
				end
				for i = 1, math.min(named, MAX_ROWS) do
					items[#items + 1] = { rec = frames[i], addon = addon }
				end
				if named > MAX_ROWS then items[#items + 1] = { more = named - MAX_ROWS, addon = addon } end
				if #frames > named then items[#items + 1] = { more = #frames - named, unnamed = true, addon = addon } end
			end
		end
	end

	-- Fills the list; gives the panel's height.
	function panel.Refresh()
		Build()
		local last = ns.CensusResult()
		if last and status:GetText() == L["Not scanned yet."] then
			status:SetText(L["%d frames of %d read in %.0f ms, from %d addons."]:format(#last.frames, last.scanned,
				last.ms, ns.CensusAddonCount(last)))
		end
		local y = 0
		local n = math.min(#items, ROWS_POOL)
		for i = 1, n do
			local item = items[i]
			local row = pool[i] or MakeRow(i)
			row.item = item
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
			row:SetHeight(item.head and HEAD_H or ROW_H)
			y = y + (item.head and HEAD_H or ROW_H)
			row.bg:SetShown(item.head)
			row.arrow:SetText(item.head and (expanded[item.addon] and "-" or "+") or "")
			row.check:SetShown(not item.head and not item.more)
			if item.head then
				local named, on, hover = 0, 0, 0
				for _, rec in ipairs(item.list) do
					if rec.named then named = named + 1 end
					if ns.db.extraFrames[rec.name] or rec.name and ns.JoinedRow(rec.name) then on = on + 1 end
					if rec.reveal == "hover" then hover = hover + 1 end
				end
				row.name:SetText(item.addon)
				row.state:SetText(("%d"):format(#item.list))
				row.state:SetTextColor(1, 0.82, 0)
				local stale = ns.FrameMapStatus(item.addon)
				row.who:SetText(on > 0 and L["%d on"]:format(on) or "")
				row.who:SetTextColor(0.43, 0.83, 0.54)
				row.fades:SetText((hover > 0 and L["%d hover-only"]:format(hover) or "")
					.. (stale and stale.stale and ("  " .. L["Map out of date: %d frames gone"]:format(#stale.missing)) or ""))
				row.fades:SetTextColor(0.8, 0.8, 0.8)
			elseif item.more then
				row.name:SetText((item.unnamed and L["%d unnamed frames"] or L["+%d more frames"]):format(item.more))
				row.state:SetText("") row.who:SetText("") row.fades:SetText("")
			else
				local rec = item.rec
				local text, r, g, b = StateOf(rec)
				row.name:SetText(rec.name)
				row.state:SetText(text) row.state:SetTextColor(r, g, b)
				row.who:SetText(rec.sure and L["Sure"] or L["Guess"])
				row.who:SetTextColor(rec.sure and 0.43 or 1, rec.sure and 0.83 or 0.8, rec.sure and 0.54 or 0.3)
				local joined, joinedLabel
				if rec.name then joined, joinedLabel = ns.JoinedRow(rec.name) end
				row.fades:SetText(joinedLabel or rec.row and ns.RowLabel(rec.row) or "")
				row.fades:SetTextColor(0.8, 0.8, 0.8)
				row.check:SetChecked((ns.db.extraFrames[rec.name] or joined) and true or false)
				row.check:SetEnabled(rec.named and not rec.refuses)
			end
			if item.more then
				ns.PeekForget(row)
			else
				ns.PeekRegisterRefs(row, function() return Refs(item) end, "scan")
			end
			row:Show()
		end
		for i = n + 1, #pool do
			ns.PeekForget(pool[i])
			pool[i].item = nil
			pool[i]:Hide()
		end
		list:SetHeight(math.max(1, y))
		return TOP_H + y + 8
	end

	local function Hovering() return ns.CensusHovering() end
	local function Texts()
		if Hovering() then
			local stats = ns.CensusHoverStats()
			hoverButton:SetText(L["Stop hover scan"])
			status:SetText(L["Move the mouse over your UI: %d spots seen, %d hover-only frames found."]
				:format(stats.spots or 0, stats.found or 0))
		else
			hoverButton:SetText(L["Hover scan"])
		end
	end
	ns.CensusHoverChanged = function(on)
		if on then
			local last = -1
			ns.SetOnUpdate(panel, function(_, elapsed)
				panel.since = (panel.since or 0) + elapsed
				if panel.since < 0.5 then return end
				panel.since = 0
				Texts()
				local found = ns.CensusHoverStats().found or 0
				if found ~= last then
					last = found
					panel.Refresh()
				end
			end)
		else
			ns.SetOnUpdate(panel, nil)
			status:SetText(L["Hover scan stopped."])
			panel.Refresh()
		end
		Texts()
	end

	scan:SetScript("OnClick", function()
		if ns.CensusRunning() then return end
		scan:Disable()
		status:SetText(L["Reading frames..."])
		ns.CensusRun({}, function(result, err)
			scan:Enable()
			if not result then
				status:SetText(L["The scan stopped: %s"]:format(tostring(err)))
				return
			end
			status:SetText(L["%d frames of %d read in %.0f ms, from %d addons."]:format(#result.frames, result.scanned,
				result.ms, ns.CensusAddonCount(result)))
			panel.Refresh()
			if panel.onResize then panel.onResize() end
		end)
	end)
	hoverButton:SetScript("OnClick", function()
		if not ns.CensusResult() then
			status:SetText(L["Scan frames first."])
			return
		end
		ns.CensusHover(not Hovering())
	end)
	hoverButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Hover scan"], 1, 1, 1)
		GameTooltip:AddLine(L["While on, point the mouse at the parts of your UI. A frame that only appears when the mouse is over something is marked Hover. It only reads what is under the mouse. Not with a gamepad."], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	hoverButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- (The settings closing: the result and the recorder are let go.)
	panel:SetScript("OnHide", function()
		if Hovering() then ns.CensusHover(false) end
	end)
	ns.frameScanPanel = panel -- (the dev test)
	return panel
end

