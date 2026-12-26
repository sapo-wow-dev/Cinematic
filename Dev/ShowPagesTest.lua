-- /cine debug showpages: the Interface pages' lines (UI/ShowKit.lua and its pages; offline: showpagesmatrix.lua,
-- showrowmatrix.lua) in the real settings. Hands off:
--   1 pages    every page opened for the first time (timed), then each line opened: what's in it on
--              screen, nothing over anything; a shot of the first one opened
--   2 nothing  opening all that saved nothing
--   3 answers  the Player frame's line set to Never, Always and back with CineMode on: its frame goes and comes
--   4 names    the old pages' names (/cine find, favorites, links) open their line
--   5 bubbles  the game's own two chat bubble options are yours again: none kept by us
--   6 fixes    what run 1's shots showed: the minimap picture's ground, no bare spell numbers, Tooltips and
--              Cursor turned on, a found chip's glow over it
-- Into CinematicDB.showPagesTestLog. Dev copy only.
local _, ns = ...
local Steps, S = ns.TestSteps, ns.ShowRow

local PAGES = { "HUD:units", "HUD:prd", "HUD:party", "HUD:bars", "Gamepad", "HUD:buffs", "HUD:swingtimer", "HUD:chat", "HUD:minimap",
	"HUD:quests", "HUD:combat", "HUD:interface", "Nameplates", "Mouseover groups", "Tooltips", "Cursor Hide" }
-- (Settings only: what has a default, and the rows' own lists. Not what was last open, traces or logs.)
local LISTS = { cineShow = true, frameRules = true, rowFollow = true, rowWas = true, rowHiddenAlpha = true, combatShow = true, calmShow = true,
	quietShow = true, camShow = true, enemyShow = true, friendlyShow = true, worldShow = true, cityShow = true, instanceShow = true,
	bgShow = true, groupShow = true, hoverGroups = true, savedCVars = true }
local function IsSetting(key) return LISTS[key] or ns.DEFAULTS[key] ~= nil end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end
local function Diff(a, b, path, out)
	for k, v in pairs(a) do
		if type(v) == "table" and type(b[k]) == "table" then Diff(v, b[k], path .. tostring(k) .. "|", out)
		elseif v ~= b[k] then out[#out + 1] = path .. tostring(k) end
	end
	for k in pairs(b) do if a[k] == nil then out[#out + 1] = path .. tostring(k) end end
	return out
end
-- (Only what the Interface pages could have written: their own settings.)
local function Settings()
	local out = {}
	for key, value in pairs(ns.db) do if IsSetting(key) and type(value) ~= "function" then out[key] = Copy(value) end end
	return out
end
local function Drawn(name)
	for _, entry in ipairs(ns.managed or {}) do if entry.name == name then return entry.alpha end end
	return nil
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.03 end
local state = {}

-- Each page opened (timed), then its lines one by one, a shot of the first, or of the line named. Returns how many, the slowest.
local function Walk(r, pages)
	local slowest, made = 0, 0
	for _, name in ipairs(pages) do
		local start = debugprofilestop()
		ns.OpenOptions(name)
		local call = debugprofilestop() - start
		r:Sleep(0.8)
		local P = ns.showPages and ns.showPages[name]
		if not P then
			r:Log(name .. ": not on this client")
		else
			made = made + 1
			slowest = math.max(slowest, call)
			r:Verdict(ns.PageOnScreen(name), ("%s: on screen, its first open %.0f ms"):format(name, call))
			local bad, opened, shot = {}, 0, false
			for id, line in pairs(P.lineOf) do
				if line:IsShown() and line.sub then
					P.Open(line, true)
					r:Sleep(0.1)
					opened = opened + 1
					local hits = line.sub.host:IsVisible() and r:Overlaps(line.sub.host, P.content) or { "its body isn't shown" }
					if #hits > 0 then bad[#bad + 1] = tostring(id) .. ": " .. table.concat(hits, "; ", 1, math.min(2, #hits)) end
					if not shot and (not pages[name] or pages[name] == id) then
						shot = true
						r:Sleep(0.4)
						r:Shot(("%s, %s open"):format(name, tostring(id)), { behind = SettingsPanel })
						r:Sleep(1)
					end
				end
			end
			r:Verdict(#bad == 0, ("%s: %d lines opened, nothing over them%s"):format(name, opened,
				#bad > 0 and (" (" .. table.concat(bad, " / ", 1, math.min(5, #bad)) .. ")") or ""))
		end
	end
	return made, slowest
end

ns.TestKit.Define({
	name = "showpages",
	key = "showPagesTest",
	title = "Interface pages",
	about = "Every Interface page and line opens clean and saves nothing; a line's answer moves its frame; old names still lead there",
	needs = "Out of a fight, not in an instance",
	gamepad = false,
	files = { "Options.lua", "Frames.lua", "UI/CardKit.lua", "UI/ShowRow.lua", "UI/ShowKit.lua", "UI/ShowPicture.lua", "UI/ShowScenes.lua",
		"UI/ShowPages.lua", "UI/ShowPagesMore.lua", "UI/ShowHeads.lua", "UI/ShowMouse.lua", "UI/Bubbles.lua", "UI/Chat.lua" },
	settings = { "cineShow", "frameRules", "rowFollow", "rowWas", "rowHiddenAlpha", "hiddenAlpha", "mouseover", "showInUnits", "portraitWhenNotFull",
		"handleFrames" },
	steps = {
		{ key = "pages", title = "every page, every line", handsOff = true, seconds = 110, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			-- (Off, a page shows only its way to turn it on.)
			for _, key in ipairs({ "handleTooltips", "cursorHide", "mouseover" }) do r:Set(key, true) end
			state.before = Settings()
			local made, slowest = Walk(r, PAGES)
			r:Verdict(made >= 13, "pages made: " .. made)
			r:Verdict(slowest < 300, ("the slowest first open: %.0f ms"):format(slowest))
			ns.TestKit.CloseSettings()
		end },
		{ key = "nothing", title = "opening saved nothing", handsOff = true, seconds = 3, run = function(r)
			if not state.before then return r:Skip("needs step 1") end
			local moved = Diff(state.before, Settings(), "", {})
			r:Verdict(#moved == 0, "settings written by opening every line: " .. (#moved == 0 and "none" or table.concat(moved, ", ", 1, math.min(12, #moved))))
		end },
		{ key = "answers", title = "the Player frame's line moves its frame", handsOff = true, seconds = 20, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, list in ipairs({ "cineShow", "frameRules", "rowFollow", "rowWas", "rowHiddenAlpha" }) do r:Set(list, Copy(ns.db[list] or {})) end
			r:Set("showInUnits", true) r:Set("handleFrames", true) r:Set("hiddenAlpha", 0) r:Set("mouseover", false) r:Set("portraitWhenNotFull", false)
			ns.db.rowHiddenAlpha.player = nil
			ns.OpenOptions("HUD:units")
			r:Sleep(0.8)
			local P = ns.showPages["HUD:units"]
			local row = P.rowOf.player
			local was = S.Says(row)
			P.Open(P.lineOf.player, true)
			S.SetNever(row)
			P.kit.Refresh()
			r:Sleep(0.5)
			r:Verdict(P.lineOf.player.value:GetText() == ns.L["Never"], "Never: the line says " .. tostring(P.lineOf.player.value:GetText()))
			r:Shot("the Player frame on Never: gone from the picture", { behind = SettingsPanel })
			r:Sleep(1)
			ns.TestKit.CloseSettings()
			Steps.Cine(r, true)
			r:Sleep(3)
			r:Verdict(Near(Drawn("PlayerFrame"), 0), "Never, CineMode on: the frame is hidden: " .. tostring(Drawn("PlayerFrame")))
			S.SetAlways(row)
			r:Sleep(3)
			r:Verdict(Near(Drawn("PlayerFrame"), 1), "Always: the frame is up: " .. tostring(Drawn("PlayerFrame")))
			Steps.Cine(r, false)
			r:Log("the line said before: " .. tostring(was))
		end },
		{ key = "names", title = "the old names", handsOff = true, seconds = 25, run = function(r)
			for _, name in ipairs({ "PRD Keep Up", "Group Reveal", "Minimap", "Quest tracker", "Chat", "Timers", "Buffs/debuffs", "Info bars",
				"Error Messages", "Plate Icons" }) do
				ns.OpenOptionsAt(name)
				r:Sleep(0.8)
				local page = ns.ShowPageOfOld(name)
				local P = ns.showPages[page]
				r:Verdict(ns.PageOnScreen(page) and P and P.OpenNow() ~= nil, ("%s: %s, a line open"):format(name, tostring(page)))
			end
			for _, id in ipairs({ "chatUntilWhisperRead", "row:minimapclock", "nameServiceInn", "row:plate:PartCastBar" }) do
				local entry = ns.FindEntryOf(id)
				if entry then
					ns.FindSetting(id)
					r:Sleep(1.5)
					local spot = ns.FindEntryOf(id).edges.top
					r:Verdict(spot and ns.Flag(spot:IsVisible()) or false, "/cine find " .. id .. " shows it")
					r:Shot("/cine find " .. id, { behind = SettingsPanel })
					r:Sleep(1)
				else
					r:Log(id .. ": not on this client")
				end
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "bubbles", title = "your own chat bubble options", handsOff = true, seconds = 2, run = function(r)
			for _, cvar in ipairs({ "chatBubbles", "chatBubblesParty" }) do
				r:Verdict(ns.db.savedCVars[cvar] == nil, ("%s: yours, %s, none kept by us"):format(cvar, tostring(GetCVar(cvar))))
			end
		end },
		{ key = "fixes", title = "what run 1's shots showed", handsOff = true, seconds = 25, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			for _, key in ipairs({ "handleTooltips", "cursorHide" }) do r:Set(key, true) end
			Walk(r, { "HUD:minimap", "HUD:buffs", "Tooltips", "Cursor Hide", ["HUD:minimap"] = "minimap", ["HUD:buffs"] = "newbuff" })
			for _, id in ipairs({ "nameServiceInn", "row:plate:PartCastBar" }) do
				-- (Once the find has settled, up to 3 s on a first open: 1.5 s looked before the glow was up, qeed4.)
				local before = ns.findSettledAt
				ns.FindSetting(id)
				for _ = 1, 50 do
					if ns.findSettledAt ~= before then break end
					r:Sleep(0.1)
				end
				local entry = ns.FindEntryOf(id)
				local glow, spot = entry.page.canvas.searchGlow, entry.edges.top
				r:Verdict(glow and glow:IsVisible() and glow:GetFrameLevel() > spot:GetFrameLevel(), id .. ": its glow is over it")
				r:Shot("/cine find " .. id .. ", glowing", { behind = SettingsPanel })
				r:Sleep(1)
			end
			ns.TestKit.CloseSettings()
		end },
	},
})
