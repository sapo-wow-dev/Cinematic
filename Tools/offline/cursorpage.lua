-- The Cursor page (UI/ShowMouse.lua, 2026-12-26: no warning over it any more), in the Menu Lab's window.
-- 1. Turning it on is the yes: on in a profile and never said yes to, every way of asking reads off and nothing runs; the
--    header's switch, the icon's right-click both turn it on and remember it; /cine reset cursor turns it off again.
-- 2. Off, the page itself shows, paler, no card over it; with Mouseover's switch off, the card.
-- 3. Hides in: the default's cameras lit; each chip on and off writes just those; none is Never; back to the same cameras
--    is the default's own words; Always and back; a rule of more (and ticks from before) shows as a rule, kept till the x.
-- 4. Icon: the game's own is Replace off with the last pick kept; a pick turns it on. Opening writes nothing.
-- 5. The picture: there while it moves, there at rest, gone after your seconds, never gone while the page is off.
--   python -I Tools/offline/run.py Tools/offline/cursorpage.lua [client]
-- luacheck: ignore 111 112 113
local client = arg and arg[1] or ...
client = client and client ~= "" and client or "forever"
local fails, checks = 0, 0
local function Check(ok, what, got)
	checks = checks + 1
	if not ok then
		fails = fails + 1
		print("FAIL " .. what .. (got ~= nil and ": " .. tostring(got) or ""))
	end
end
local ROW = "cursor:hide"
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	local db = ns.db
	local S, L = ns.ShowRow, ns.L
	local function Open()
		ns.OpenOptions("Cursor Hide")
		Flush(SettingsPanel, 0.05)
	end
	Open()
	local P = ns.showPages["Cursor Hide"]
	local content = P.content
	local function Rule() return db.frameRules and db.frameRules[ROW] end
	local function Click(frame) frame:GetScript("OnClick")(frame, "LeftButton") end
	db.mouseover = true

	-- 1.
	db.cursorHide, CinematicDB.cursorHideAccepted = true, nil
	db.cursorReplaceIcon = true
	ns.ApplyCursorHide()
	Open()
	Check(ns.PageSwitchOff("Cursor Hide") and not P.On(), "on in a profile, never said yes to: reads off")
	Check(not ns.CursorHideDriverOn(), "and nothing runs")
	Check(db.cursorHide == true, "and the profile's own setting is left alone")
	ns.PaintHeaderSwitches()
	Check(content.pageSwitch and content.pageSwitch.on == false, "the header's switch is drawn off")
	Click(content.pageSwitch)
	Check(CinematicDB.cursorHideAccepted == true and db.cursorHide == true and P.On(), "one click: on, and said yes to")
	Check(content.pageSwitch.on == true and ns.CursorHideDriverOn(), "drawn on, running")
	Click(content.pageSwitch)
	Check(db.cursorHide == false and not P.On() and not ns.CursorHideDriverOn() and CinematicDB.cursorHideAccepted, "off again")
	ns.CursorHideReset()
	Check(not CinematicDB.cursorHideAccepted and ns.PageSwitchOff("Cursor Hide"), "/cine reset cursor: off till it's turned on")
	ns.FlipPageSwitch("Cursor Hide")
	Check(CinematicDB.cursorHideAccepted and P.On(), "its icon's right-click turns it on too")
	db.cursorReplaceIcon = false
	Check(P.tag and P.tag:IsShown() and P.tag.words:GetText() == L["Experimental"], "the tag by the switch")
	for _, kid in ipairs({ P.canvas:GetChildren() }) do Check(not kid.layoutCover, "nothing over the page") end

	-- 2.
	ns.FlipPageSwitch("Cursor Hide")
	Check(ns.PageOffCardWanted("Cursor Hide") == false, "off: no card over it")
	P.pic.Paint()
	Check(P.pictureFrame:GetAlpha() == 1, "off: its picture bright", P.pictureFrame:GetAlpha())
	Check(P.cards[1].frame:GetAlpha() < 0.6, "off: its card paler", P.cards[1].frame:GetAlpha())
	local was = Rule()
	ns.showPages["Cursor Hide"].OpenLine(ROW)
	Flush(SettingsPanel, 0.05)
	Click(P.lineOf[ROW].cameras.chips[2])
	Check(Rule() == was, "off: a chip writes nothing")
	db.mouseover = false
	Check(ns.PageOffCardWanted("Cursor Hide") == true, "Mouseover's switch off: the card that says so")
	db.mouseover = true
	ns.FlipPageSwitch("Cursor Hide")

	-- 3.
	local START = ns.RULE_DEFAULTS[ROW]
	db.frameRules[ROW], db.cursorHideAlways = START, false
	local row = P.rowOf[ROW]
	local where = P.lineOf[ROW]
	local chips = where.cameras.chips
	local function Lit()
		local names = {}
		for _, chip in ipairs(chips) do
			if chip.how.on and chip.how.on() then names[#names + 1] = chip.how.text end
		end
		return table.concat(names, " ")
	end
	local function Value() P.Layout() return where.value:GetText() end
	local function Chip(text)
		for _, chip in ipairs(chips) do if chip.how.text == text then return chip end end
	end
	Check(#chips == 10, "Always, eight cameras, Rule...", #chips)
	Check(Lit() == "Flight AFK Vista" and Value() == "Flight, AFK, Vista", "to start with", Lit() .. " / " .. tostring(Value()))
	Click(Chip("Fish"))
	Check(Rule() == "cam_flight or cam_idle or cam_vista or cam_fish" and Lit() == "Flight AFK Vista Fish", "one more", Rule())
	Click(Chip("Fish"))
	Check(Rule() == START, "off again: the default's own words", Rule())
	for _, name in ipairs({ "Flight", "AFK", "Vista" }) do Click(Chip(name)) end
	Check(S.Read(row) == "never" and Lit() == "" and Value() == L["Never"], "none: never", Value())
	Click(Chip("Tele"))
	Check(Rule() == "cam_tele" and Lit() == "Tele", "one from none", Rule())
	Click(Chip("Always"))
	Check(db.cursorHideAlways == true and Lit() == "Always" and Value() == L["Always"], "Always", Lit())
	Click(Chip("Always"))
	Check(db.cursorHideAlways == false and Rule() == "cam_tele", "Always off: as it was", Rule())
	Click(Chip("Always"))
	Click(Chip("Cozy"))
	Check(db.cursorHideAlways == false and Rule() == "cam_cozy" and Lit() == "Cozy", "a camera from Always: that one", Rule())
	-- (Saved from before: Always over a rule that's still there.)
	db.frameRules[ROW], db.cursorHideAlways = START, true
	Check(Lit() == "Always", "Always over the default's rule reads Always, as the game code has it", Lit())
	Click(Chip("Always"))
	Check(Lit() == "Flight AFK Vista", "and off: the rule under it", Lit())
	local said = where.said
	for _, rule in ipairs({ "cam_flight and not combat", "cam_death", "camera", "not cam_flight", "cam_flight or combat", "cam_script" }) do
		db.frameRules[ROW] = rule
		P.Layout()
		Check(said:IsShown() and not where.cameras:IsShown(), "shown as a rule: " .. rule)
		Check(Rule() == rule, "and left as it is: " .. rule)
	end
	Click(said.off)
	Check(Rule() == START and not said:IsShown() and Lit() == "Flight AFK Vista", "the x: the cameras to start with", Rule())
	-- (Ticks from before with no rule.)
	db.frameRules[ROW] = ""
	db.cityShow[ROW], db.combatShow[ROW] = true, true
	P.Layout()
	Check(said:IsShown() and ns.cursorPage.HidesIn(row) == "rule", "ticks from before: said as a rule")
	Click(said.off)
	for _, name in ipairs({ "Flight", "AFK", "Vista" }) do Click(Chip(name)) end
	Check(S.Read(row) == "never", "no camera left: never, not the old ticks", (S.Read(row)))
	-- (Rule... opens the editor on what's there; only looked at, nothing changes.)
	db.frameRules[ROW] = START
	local got
	local OpenRuleEditor = ns.OpenRuleEditor
	ns.OpenRuleEditor = function(how) got = how end
	Click(Chip("Rule..."))
	ns.OpenRuleEditor = OpenRuleEditor
	Check(got and got.Text() == START, "Rule... starts from the cameras", got and got.Text())
	got.Close(START)
	Check(Rule() == START and Lit() == "Flight AFK Vista", "only looked at: the same", Rule())
	got.SetText("cam_flight and not combat")
	got.Close("cam_flight and not combat")
	Check(Rule() == "cam_flight and not combat" and said:IsShown(), "a rule typed: kept, shown", Rule())
	Click(said.off)

	-- 4.
	db.cursorReplaceIcon, db.cursorHideIcon = false, ns.DEFAULTS.cursorHideIcon
	P.OpenLine("swap")
	Flush(SettingsPanel, 0.05)
	Check(db.cursorReplaceIcon == false and db.cursorHideIcon == ns.DEFAULTS.cursorHideIcon, "opening Icon writes nothing")
	local buttons = P.controls.cursorHideIcon.buttons
	Check(#buttons >= 3 and buttons[1].path:lower():find("point$") ~= nil, "the game's own first, then the picks", #buttons)
	Click(buttons[3])
	Check(db.cursorReplaceIcon == true and db.cursorHideIcon == buttons[3].path, "a pick: in place of the game's", db.cursorHideIcon)
	local pick = db.cursorHideIcon
	Click(buttons[1])
	Check(db.cursorReplaceIcon == false and db.cursorHideIcon == pick, "the game's own: off, the pick kept")

	-- 5.
	local story = P.cursorStory
	db.cursorHideDelay = 4
	for _, each in ipairs({ { 1, 1 }, { 3, 1 }, { 6.3, 1 }, { 7, 0 } }) do
		story.Set(each[1])
		Check(math.abs(story.art:GetAlpha() - each[2]) < 0.01, "the picture at " .. each[1], story.art:GetAlpha())
	end
	Check(story.pill.text:GetText() == L["Hidden"], "and says so", story.pill.text:GetText())
	ns.FlipPageSwitch("Cursor Hide")
	story.Set(7)
	Check(story.art:GetAlpha() == 1 and story.pill.text:GetText() == L["Mouse still"], "off: never gone")
	ns.FlipPageSwitch("Cursor Hide")
	Check(not P.pic.bar:IsShown(), "no moments under it")
	print(("%s %s: %d checks, %d fail"):format(fails == 0 and "PASS" or "FAIL", client, checks, fails))
end
local out = "Tools/style-lab/out/cursorpage-" .. client .. ".json"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out)
os.remove(out)
if fails > 0 or checks == 0 then os.exit(1) end
