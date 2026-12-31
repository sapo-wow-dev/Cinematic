-- Mouse button 4 goes back a settings page (UI/PageBack.lua, 2026-12-29) in the Menu Lab's window: from every page back
-- to the one before, several back in order, the Cinematic page's own places, and when a press must do nothing (a fight,
-- a modifier, a Keybinds slot waiting, the mouse off the window, another button, the first page, the window shut).
--   python -I Tools/offline/many.py --clients pageback
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/pageback-" .. client .. ".json"
local Kit = dofile("Tools/offline/checkkit.lua")
local Check, Is = Kit.Check, Kit.Is
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local warned = #wow.warnings
	local trail, ears = ns.pageTrail, ns.pageBackEars
	local over = CreateFrame("Frame", nil, SettingsPanel)
	local focus, fight, shift = over, false, false
	ns.MouseFocus = function() return focus end
	_G.InCombatLockdown = function() return fight end
	_G.IsShiftKeyDown = function() return shift end
	_G.IsControlKeyDown = function() return false end
	_G.IsAltKeyDown = function() return false end
	local function Settle() Flush(SettingsPanel, 0.6) end
	local function Open(name) ns.OpenOptions(name) Settle() end
	local function Press(button)
		ears:GetScript("OnEvent")(ears, "GLOBAL_MOUSE_DOWN", button or "Button4")
		Settle()
	end
	local function Fresh() Settle() wipe(trail) ns.NotePage() Settle() end

	-- In order, three back, and no further than the first.
	ns.OpenCineModeOverview()
	Fresh()
	Is("starts on the overview", ns.SettingsPageNow(), "overview")
	Open("Visions")
	local visions = ns.SettingsPageNow()
	Open("Heal Vision")
	Is("Heal Vision is the page", ns.SettingsPageNow(), "Heal Vision")
	Open("Camera")
	Press()
	Check("back: Heal Vision on screen", ns.PageOnScreen("Heal Vision"), ns.SettingsPageNow())
	Press()
	Is("back again: Visions", ns.SettingsPageNow(), visions)
	Check("not the same page twice", visions ~= "Heal Vision" and visions ~= "overview", visions)
	Press()
	Is("back again: the overview", ns.SettingsPageNow(), "overview")
	Press()
	Is("the first page: a press leaves it", ns.SettingsPageNow(), "overview")

	-- After going back, a new page counts from there.
	Open("Heal Vision") Open("Camera") Press() Open("Duel Vision") Press()
	Is("a page picked after going back returns there", ns.SettingsPageNow(), "Heal Vision")

	-- When it does nothing.
	local function Nothing(why)
		Open("Heal Vision")
		Open("Duel Vision")
		Press()
		Is(why, ns.SettingsPageNow(), "Duel Vision")
	end
	fight = true
	ns.SettingsPageBack()
	fight = false
	Open("Heal Vision") Open("Duel Vision")
	fight = true Press() fight = false
	Is("in a fight: stays", ns.SettingsPageNow(), "Duel Vision")
	shift = true Nothing("with Shift: stays") shift = false
	focus = CreateFrame("Frame", nil, UIParent) Nothing("the mouse on another window: stays")
	focus = nil Nothing("the mouse on nothing: stays")
	local asked = false
	focus = CreateFrame("Frame", nil, SettingsPanel)
	focus.IsForbidden = function() return true end
	focus.GetParent = function() asked = true return SettingsPanel end
	Nothing("the mouse on a frame that refuses our code: stays")
	Is("and its parent never asked", asked, false)
	focus = over
	local listening = ns.KeybindListening
	Is("no Keybinds slot waits", listening(), false)
	ns.KeybindListening = function() return true end
	Nothing("a Keybinds slot waiting: stays")
	ns.KeybindListening = listening
	Open("Heal Vision") Open("Duel Vision") Press("Button5")
	Is("button 5: stays", ns.SettingsPageNow(), "Duel Vision")
	Press()
	Is("and button 4 there: goes", ns.SettingsPageNow(), "Heal Vision")

	-- The real slot: button 4 on it is the key.
	Open("Keybinds")
	local slot
	local function Find(frame)
		if not slot and rawget(frame, "slot") and rawget(frame, "action") and frame:IsVisible() then slot = frame end
		for _, child in ipairs({ frame:GetChildren() }) do Find(child) end
	end
	Find(ns.settingsTab.views.keys)
	if Check("a Keybinds slot found", slot ~= nil) then
		Kit.Click(slot)
		Is("clicked: it waits for its key", ns.KeybindListening(), true)
		Press()
		Is("button 4 there: the page stays", ns.SettingsPageNow(), "settings:keys")
		slot:GetScript("OnKeyDown")(slot, "ESCAPE")
		Is("Escape: no longer waiting", ns.KeybindListening(), false)
	end

	-- Tooltips' Parts: a view back at a time, as its "<", then the page before (card 2026-12-31-tooltip-parts-back).
	Open("Tooltips")
	local tips, parts = ns.SettingsPageNow(), ns.showPages.Tooltips.page
	dofile("Tools/offline/matrix.lua").Run({
		name = "tooltip-parts-back",
		fixed = { client = client },
		dims = { { "view", { "lines", "parts", "level", "type" } }, { "press", { "once", "twice", "in-a-fight", "after-leaving" } } },
		cell = function(c)
			Open("Heal Vision")
			Open("Letterbox")
			Open("Tooltips")
			if c.view ~= "lines" then parts.Go(c.view) end
			Settle()
			if c.press == "after-leaving" then Open("Duel Vision") end
			fight = c.press == "in-a-fight"
			Press()
			fight = false
			if c.press == "twice" then Press() end
			local at = ns.SettingsPageNow()
			return at == tips and "Tooltips, " .. (parts.view or "lines") or tostring(at)
		end,
		expect = function(c)
			if c.press == "after-leaving" then return "Tooltips, lines" end
			if c.press == "in-a-fight" then return "Tooltips, " .. c.view end
			local steps = { type = "parts", level = "parts", parts = "lines", lines = "Letterbox", Letterbox = "Heal Vision" }
			local at = steps[c.view]
			if c.press == "twice" then at = steps[at] end
			return (at == "parts" or at == "lines") and "Tooltips, " .. at or at
		end,
	})
	Open("Heal Vision")

	-- The Style pages' own views: a view back at a time, as Esc and their "<", then the page before (card
	-- 2026-12-31-style-pages-back). inner: a view opened from the first; deeper: one opened from there.
	local function Opens(view) return function(P) P.Open(view, "all") end end
	local function Goes(view, id) return function(P) P.Go(view, id) end end
	local STYLE = {
		{ "action", ns.actionPage, inner = Goes("border") },
		{ "minimap", ns.minimapPage, inner = Goes("buttons") },
		{ "chat", ns.chatPage, inner = Goes("text") },
		{ "personal", ns.personalPage, inner = Goes("power") },
		{ "tooltip", ns.tooltipPage, inner = Goes("text"), deeper = Goes("textMore") },
		{ "unit", ns.unitPage, inner = Opens("name"), deeper = Opens("nameMore") },
		{ "cast", ns.castPage, inner = Opens("text"), deeper = Opens("textMore") },
		{ "raid", ns.raidPage, inner = Opens("bars"), deeper = Opens("byHealth") },
		{ "names", ns.namePage, inner = Opens("theme"), deeper = Opens("name") },
		{ "cooldown", ns.cooldownPage, inner = Goes("flash"), deeper = Goes("showin", "all") },
		{ "combattext", ns.combatTextPage, inner = function(P) P.Open("spells") end, deeper = function(P) P.Open("add") end },
		{ "selftext", ns.selfTextMenu, inner = function(P) P.Open("kinds") end, deeper = function(P) P.Open("shown") end },
		{ "plates", ns.platePage, inner = function(P) P.Go({ t = "parts" }) end, deeper = function(P) P.OpenPart("name", nil, "parts") end },
	}
	local byId, ats = {}, {}
	if client == "retail" then -- (Text on You is Forever's)
		Is("retail: no Text on You page", table.remove(STYLE, 12)[2], nil)
	end
	for _, page in ipairs(STYLE) do
		byId[page[1]] = page
		for _, view in ipairs({ "first", "inner", "deeper" }) do
			if view == "first" or page[view] then ats[#ats + 1] = page[1] .. "." .. view end
		end
	end
	local function ViewOf(P)
		local view = P.stack and P.stack[#P.stack] or P.view
		if type(view) ~= "table" then return tostring(view) end
		return table.concat({ view.t, tostring(view.r), tostring(view.part), tostring(P.stack and #P.stack) }, "|")
	end
	-- (Esc as the game gives it: to the frame on the page that hears keys.)
	local function Escape(frame)
		local heard = frame:IsVisible() and frame:GetScript("OnKeyDown")
		if heard then heard(frame, "ESCAPE") return true end
		for _, child in ipairs({ frame:GetChildren() }) do if Escape(child) then return true end end
	end
	dofile("Tools/offline/matrix.lua").Run({
		name = "style-pages-back",
		fixed = { client = client },
		dims = { { "at", ats }, { "press", { "once", "twice", "list-open", "esc", "in-a-fight", "after-leaving" } } },
		cell = function(c)
			local id, view = c.at:match("^(%w+)%.(%w+)$")
			local page = byId[id]
			local P = page[2]
			Open("Heal Vision")
			Open("Letterbox")
			Open(P.PAGE)
			local here, seen = ns.SettingsPageNow(), { [ViewOf(P)] = "first" }
			for _, step in ipairs({ "inner", "deeper" }) do
				if view == step or view == "deeper" then
					page[step](P)
					Settle()
					if seen[ViewOf(P)] then return "no view of its own: " .. step .. " " .. ViewOf(P) end
					seen[ViewOf(P)] = step
				end
			end
			if c.press == "after-leaving" then Open("Duel Vision") end
			if c.press == "list-open" then
				ns.Studio.C.OpenList(P.under, { { value = 1, text = "One" } }, 1, function() end)
				if not ns.Studio.C.ListShown() then return "no list" end
			end
			fight = c.press == "in-a-fight"
			if c.press == "esc" then Escape(SettingsPanel) Settle() else Press() end
			fight = false
			if c.press == "twice" then Press() end
			local at = ns.SettingsPageNow()
			local list = ns.Studio.C.ListShown() and ", its list open" or ""
			return (at == here and "its " .. (seen[ViewOf(P)] or ViewOf(P)) .. " view" or tostring(at)) .. list
		end,
		expect = function(c)
			local view = c.at:match("%.(%w+)$")
			if c.press == "after-leaving" then return "its first view" end
			if c.press == "in-a-fight" then return "its " .. view .. " view" end
			if c.press == "esc" and view == "first" then return "its first view" end
			local steps = { deeper = "its inner view", inner = "its first view", first = "Letterbox" }
			if c.press == "twice" then return ({ deeper = "its first view", inner = "Letterbox", first = "Heal Vision" })[view] end
			return steps[view]
		end,
	})
	Open("Heal Vision")

	-- Every page, the Cinematic page's own places too: left for another, then back.
	local places = { "Keybinds", "Profiles", "Favorites", "Keyboard Map", "Marker wheel" }
	for _, page in ipairs(ns.SettingsPages()) do
		if page.key ~= "CineMode" then places[#places + 1] = page.key end
	end
	local walked = 0
	for _, name in ipairs(places) do
		Open(name)
		local at = ns.SettingsPageNow()
		Check("known on screen: " .. name, at ~= nil)
		local away = at == "Heal Vision" and "Letterbox" or "Heal Vision" -- (another area's: "Camera" from a camera page stays)
		Open(away)
		Is("left " .. name, ns.SettingsPageNow(), away)
		Press()
		Is("back to " .. name, ns.SettingsPageNow(), at)
		walked = walked + 1
	end
	Check("pages walked", walked > 40, walked)
	Check("at most 20 kept", #trail <= 20, #trail)

	-- Shut: forgotten, and no ear on the mouse.
	SettingsPanel:Hide()
	for _ = 1, 3 do Flush(SettingsPanel, 0.6) end
	Is("shut: the pages forgotten", #trail, 0)
	Is("shut: the mouse not heard", ears:IsEventRegistered("GLOBAL_MOUSE_DOWN"), false)
	SettingsPanel:Show()
	Open("Heal Vision")
	Is("open again: the mouse heard", ears:IsEventRegistered("GLOBAL_MOUSE_DOWN"), true)
	for i = warned + 1, #wow.warnings do Check("a warning", false, wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=cinematic")
os.remove(out)
Kit.Done()
