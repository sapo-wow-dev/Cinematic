-- /cine debug namesoffwarn: Name Style's warning, as it shows (Options.lua
-- AskNamesOff, ns.NameStyleOffNote). 2026-12-10, the user: "thoughts on
-- adding a warning when turning off name style?", then "Yes, build it".
-- The logic is proven offline (Tools/offline/namesoffwarning.lua, every
-- switch and click path); this run is how it looks: the popup on a click of
-- Name Style's switch, Keep and Turn off by the popup's own buttons, the
-- page's note while names aren't styled and where it sits. Hands off.
-- Ledger: Tools/tests/name-style-off-warning.md.
local _, ns = ...
if not (ns.TestKit and ns.TestKit.Define) then return end

local WHICH = "CINEMATIC_NAMES_OFF"
-- The popup shown (ours on the gamepad UI, else the game's), or nil.
local function Popup() return ns.PopupVisible and ns.PopupVisible(WHICH) or nil end
-- Its button i (1 Turn off, 2 Keep): the game's as each client makes it.
local function Button(f, i)
	if not f then return nil end
	if f["button" .. i] then return f["button" .. i] end
	if f.GetButton then return f:GetButton(i) end
	local c = f.ButtonContainer
	return c and c.Buttons and c.Buttons[i] or nil
end
local function Page() return ns.SettingsPageCanvas and ns.SettingsPageCanvas("Name Style") end
local function Panel() return SettingsPanel and SettingsPanel:IsShown() and SettingsPanel or nil end
local function Open(r)
	-- (Opened again if it landed elsewhere: run q2497 step 3, opened just
	-- after the step before closed the window, showed the Cinematic page.)
	for try = 1, 3 do
		ns.OpenOptions("Name Style")
		-- (The settings set by r:Set, not a click: the page shown as a profile
		-- switch would leave it, its controls refreshed.)
		if ns.RefreshOptions then ns.RefreshOptions() end
		r:Sleep(1)
		local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
		if shown == "Name Style" then return true end
		r:Log(("open try %d: the window shows %q, not Name Style"):format(try, tostring(shown)))
	end
	r:Fail("the Name Style page never showed")
	return false
end
local function Note() return ns.nameStyleOffText end

ns.TestKit.Define({
	name = "namesoffwarn",
	key = "namesOffWarnTest",
	title = "Name Style's warning: the popup and the page's note",
	about = "turning names' look off asks first; the Name Style page says what's missing while it's off",
	needs = "Out of a fight, anywhere",
	gamepad = false,
	settings = { "plateNameStyle", "styleGeneral", "handleNames" },
	files = { "Options.lua", "Core.lua" },
	context = function()
		return ("Name Style %s, Enable Style %s, Names icon %s, styled %s"):format(tostring(ns.db.plateNameStyle),
			tostring(ns.db.styleGeneral), tostring(ns.db.handleNames), tostring(ns.NameStyleOn and ns.NameStyleOn()))
	end,
	steps = {
		{ key = "keep", title = "Name Style's switch clicked off: the popup asks, Keep leaves it on",
			handsOff = true, seconds = 12, proven = "qb8f7 2026-12-10 Forever: the popup on the click, its words, Keep keeps it on",
			run = function(r)
			r:Require(not InCombatLockdown(), "out of a fight")
			r:Set("styleGeneral", true)
			r:Set("handleNames", true)
			r:Set("plateNameStyle", true)
			ns.BumpSettings()
			Open(r)
			r:Verdict(ns.NameStyleOn() == true, "names styled before the click")
			r:Verdict(Note() and not Note():IsShown(), "the page's note hidden while names are styled")
			r:Shot("Name Style page, names styled: no note", { behind = Panel() })
			-- (As a click on its switch: the box's own click, the path every switch takes.)
			ns.FlipSettingKey("plateNameStyle")
			r:Sleep(0.6)
			local f = Popup()
			r:Verdict(f ~= nil, "the popup shows after the click")
			r:Verdict(ns.db.plateNameStyle == true, "still on while it asks")
			r:Fields("popup", {
				text = function() return f and f.text and f.text:GetText() end,
				turnOff = function() local b = Button(f, 1) return b and b:GetText() end,
				keep = function() local b = Button(f, 2) return b and b:GetText() end,
				width = function() return f and f:GetWidth() end,
			})
			r:Shot("the warning popup", { behind = f })
			local keep = Button(f, 2)
			if not keep then return r:Fail("no Keep button found on the popup") end
			keep:Click()
			r:Sleep(0.6)
			r:Verdict(not Popup(), "Keep: the popup gone")
			r:Verdict(ns.db.plateNameStyle == true and ns.NameStyleOn() == true, "Keep: names still styled")
			r:Verdict(Note() and not Note():IsShown(), "Keep: no note")
		end },
		{ key = "turnoff", title = "Turn off: names unstyled, the page's note shows, clear of the rest; on again, no ask",
			handsOff = true, seconds = 15, run = function(r)
			r:Require(not InCombatLockdown(), "out of a fight")
			-- (All three, not step 1's left over: step 1 is proven and left out.)
			r:Set("styleGeneral", true)
			r:Set("handleNames", true)
			r:Set("plateNameStyle", true)
			ns.BumpSettings()
			Open(r)
			ns.FlipSettingKey("plateNameStyle")
			r:Sleep(0.6)
			local f = Popup()
			r:Verdict(f ~= nil, "the popup shows after the click")
			local off = Button(f, 1)
			if not off then return r:Fail("no Turn off button found on the popup") end
			off:Click()
			r:Sleep(0.8)
			r:Verdict(not Popup(), "Turn off: the popup gone")
			r:Verdict(ns.db.plateNameStyle == false and ns.NameStyleOn() == false, "Turn off: names not styled")
			-- (Its own switch off: the page's off card stands in its place (run
			-- qb8f7's shot), so the card says what's missing, not the note.)
			local card = ns.offCardText
			r:Verdict(ns.PageOffCardWanted("Name Style") == true, "the page's off card wanted")
			r:Verdict(card and card:IsVisible() and (card:GetText() or ""):find("name colors", 1, true) ~= nil,
				("the off card visible, saying what's missing: %q"):format(tostring(card and card:GetText())))
			r:Shot("Name Style off: its off card says what's missing", { behind = Panel() })
			ns.FlipSettingKey("plateNameStyle")
			r:Sleep(0.6)
			r:Verdict(not Popup(), "clicked on again: no popup")
			r:Verdict(ns.db.plateNameStyle == true and ns.NameStyleOn() == true, "on again: names styled")
			r:Verdict(not ns.PageOffCardWanted("Name Style"), "on again: no off card")
			ns.TestKit.CloseSettings()
		end },
		{ key = "note", title = "the Names icon's switch off: the Name Style page shows, its note visible and clear of the rest",
			handsOff = true, seconds = 12, run = function(r)
			r:Require(not InCombatLockdown(), "out of a fight")
			r:Set("plateNameStyle", true)
			r:Set("styleGeneral", true)
			-- (Set, not clicked: the popup was step 1's and 2's. The Names icon's
			-- switch isn't over this page, so the page shows, unstyled.)
			r:Set("handleNames", false)
			ns.BumpSettings()
			Open(r)
			r:Verdict(ns.NameStyleOn() == false, "names not styled with the Names icon off")
			r:Verdict(not ns.PageOffCardWanted("Name Style"), "no off card: the page itself shows")
			local note = Note()
			r:Verdict(note and note:IsVisible(), "the page's note visible")
			r:Fields("note", {
				height = function() return note and note:GetStringHeight() end,
				width = function() return note and note:GetWidth() end,
				text = function() return note and note:GetText() end,
			})
			local hits = r:Overlaps(note, Page() or Panel())
			r:Verdict(#hits == 0, "the note overlaps nothing: " .. (#hits == 0 and "clear" or table.concat(hits, "; ")))
			r:Shot("Name Style page, the Names icon off: the note", { behind = Panel() })
			r:Set("handleNames", true)
			ns.BumpSettings()
			if ns.RefreshOptions then ns.RefreshOptions() end
			r:Sleep(0.6)
			r:Verdict(note and not note:IsVisible(), "the Names icon on again: the note gone")
			r:Shot("Name Style page, the Names icon on again", { behind = Panel() })
			ns.TestKit.CloseSettings()
		end },
	},
})
