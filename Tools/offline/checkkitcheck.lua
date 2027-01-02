-- The offline checks' kit (checkkit.lua) does what it says: its lines and its
-- end told apart from a failure, time and timers as the game's, clicks,
-- finding a control, and the real addon loaded with its clock.
--   python -I Tools/offline/run.py Tools/offline/checkkitcheck.lua [forever|retail] < /dev/null
-- Its lines are its own (own: the kit can't vouch for itself). Exit 1 on a FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail) -- (own: the kit can't vouch for itself)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail ~= nil) and (" (" .. tostring(detail) .. ")") or ""))
end

local PATH = "Tools/offline/checkkit.lua"
-- fn(kit) on a kit of its own, its lines and exit code caught.
local function Caught(fn)
	local kit = dofile(PATH)
	local lines, code, print_, exit_ = {}, nil, print, os.exit
	print = function(text) lines[#lines + 1] = tostring(text) end
	os.exit = function(n) code = n error("exited", 0) end
	local ok, err = pcall(fn, kit)
	print, os.exit = print_, exit_
	return lines, code, (not ok and err ~= "exited") and err or nil
end

local ns, wow
local Kit = dofile(PATH)
local clock = Kit.Clock(100)
do -- (The addon first: the rest is on its stand-in.)
	local load = dofile("Tools/offline/load.lua")
	ns, wow = load(client, "Cinematic.toc", clock.Install)
end

-- Lines and the end.
local lines, code = Caught(function(kit) kit.Check("a", true) kit.Is("b", 2, 2) kit.Near("c", 1.0004, 1) kit.Done() end)
Check("all good: PASS lines, ALL PASS, exit 0", table.concat(lines, "|") == "PASS a|PASS b|PASS c|ALL PASS" and code == 0,
	table.concat(lines, "|"))
lines, code = Caught(function(kit) kit.Check("a", true) kit.Is("b", nil, "x") kit.Done() end)
Check("one bad: its FAIL says both values, exit 1",
	lines[2] == 'FAIL b (got nil, want "x")' and lines[3] == "1 of 2 FAILED" and code == 1, table.concat(lines, "|"))
lines = Caught(function(kit) kit.Near("n", nil, 1) kit.Near("n", 1.2, 1, 0.1) kit.Near("n", 1.2, 1, 0.3) end)
Check("Near: no number and too far fail, within passes", lines[1]:find("^FAIL") and lines[2]:find("^FAIL") and lines[3] == "PASS n")
lines, code = Caught(function(kit) kit.Done() end)
Check("nothing checked: a FAIL, exit 1", lines[1]:find("^FAIL ") and code == 1)
local stub = NoSuchGameThing.Whatever
Check("(the stand-in's stub is true in an if)", stub and true)
lines = Caught(function(kit) kit.Check("s", stub) end)
Check("the stub for an answer fails", lines[1]:find("^FAIL s %(the stand%-in's stub"), lines[1])
local _, _, err = Caught(function(kit) kit.Check(true, "text") end)
Check("the arguments the wrong way round are an error", tostring(err):find("the name comes first"), err)

-- Time.
Check("GetTime is the clock's", GetTime() == clock.now)
local c = Kit.Clock(0)
c.Install()
local log = {}
local function Say(word) return function() log[#log + 1] = word .. "@" .. ("%.2f"):format(GetTime()) end end
local function Took(want, name)
	local got = table.concat(log, " ")
	log = {}
	Check(name, got == want, got .. " / want " .. want)
end
C_Timer.After(0.3, Say("late"))
C_Timer.After(0.1, Say("soon"))
C_Timer.After(0.1, Say("next"))
c.Advance(0.2)
Took("soon@0.10 next@0.10", "due timers run soonest first, then as asked; one not due waits")
c.Advance(0.1)
Took("late@0.30", "it runs at its time")
Check("time ends exactly there", math.abs(c.now - 0.3) < 1e-9, c.now)
c.Advance(0.07)
Check("also between two steps", math.abs(c.now - 0.37) < 1e-9, c.now)
C_Timer.After(0, function() Say("a")() C_Timer.After(0, Say("b")) end)
c.Advance(0.05)
Took("a@0.42", "a timer asked for by a timer waits a frame")
c.Advance(0.05)
Took("b@0.47", "and runs on the next")
c.now = 1
local ticker = C_Timer.NewTicker(0.1, Say("t"))
c.Advance(0.3)
Took("t@1.10 t@1.20 t@1.30", "a ticker keeps its pace")
ticker:Cancel()
c.Advance(0.3)
Took("", "cancelled, it stops")
Check("and says so", ticker:IsCancelled() == true)
C_Timer.NewTicker(0.1, Say("n"), 2)
c.Advance(1)
Took("n@1.70 n@1.80", "a ticker with a count ends")
local other
C_Timer.After(0.1, function() other:Cancel() end)
other = C_Timer.NewTimer(0.1, Say("no"))
c.Advance(0.2)
Took("", "a timer cancelled by one the same frame doesn't run")
C_Timer.After(60, function() Say("w")() C_Timer.After(60, Say("again")) end)
local before = c.now
Check("RunWaiting: one round", c.RunWaiting() == 1 and #log == 1 and c.now == before)
Check("a second round runs what the first asked for, then stops", c.RunWaiting(5) == 1 and #log == 2)
log = {}
c.now = 0
for _ = 1, 3 do C_Timer.After(1000, Say("x")) end
c.Advance(1000, { step = 0.1 })
Check("10000 steps: no drift, due on time", #log == 3 and c.now == 1000, #log .. " " .. c.now)
log = {}
lines = Caught(function(kit)
	local own = kit.Clock(0)
	own.Install()
	C_Timer.After(0, function() error("boom") end)
	C_Timer.After(0, Say("after"))
	own.Advance(0.1)
end)
Check("an error in a timer is a FAIL, the next one still runs",
	#lines == 1 and lines[1]:find("^FAIL a timer runs without an error .*boom") and #log == 1, table.concat(lines, "|"))
lines = Caught(function(kit)
	local own = kit.Clock(0)
	own.Install()
	own.keepErrors = true
	C_Timer.After(0, function() error("boom") end)
	own.Advance(0.1)
	kit.Is("kept", #own.errors, 1)
end)
Check("keepErrors: kept, no FAIL", lines[1] == "PASS kept" and #lines == 1, table.concat(lines, "|"))

-- Frames.
local page = CreateFrame("Frame", nil, UIParent)
local inner = CreateFrame("Frame", nil, page)
local box = CreateFrame("CheckButton", nil, inner)
box.settingKey = "kitSetting"
local clicked = {}
box:SetScript("OnClick", function(self, which) clicked[#clicked + 1] = which .. tostring(self:GetChecked()) end)
local updates = 0
inner:SetScript("OnUpdate", function(_, elapsed) updates = updates + elapsed end)
c.Install()
c.Advance(0.5, { frames = { inner } })
Check("OnUpdate: the time that passed, in all", math.abs(updates - 0.5) < 1e-9, updates)
page:Hide()
c.Advance(0.5, { frames = { inner } })
Check("none under a hidden parent", math.abs(updates - 0.5) < 1e-9 and not Kit.Visible(inner) and Kit.Update(inner) == false)
page:Show()
Check("Update: one, once shown", Kit.Update(inner, 0.25) and math.abs(updates - 0.75) < 1e-9)
local steps = 0
c.Advance(0.2, { step = 0.1, each = function() steps = steps + 1 end })
Check("each: once a step", steps == 2, steps)
Check("FindSetting: under a frame, and in the list of all", Kit.FindSetting(page, "kitSetting") == box
	and Kit.FindSetting(wow.frames, "kitSetting") == box)
Check("FindSetting: nil when there's none", Kit.FindSetting(page, "noSuchSetting") == nil)
local label = inner:CreateFontString()
label:SetText("Some words")
Check("FindText: exactly those words", Kit.FindText(page, "Some words") == label and Kit.FindText(page, "Some") == nil)
Kit.Click(box)
Kit.Click(box, "RightButton")
Check("Click: the box turns first, the button is passed on", table.concat(clicked, " ") == "LeftButtontrue RightButtonfalse",
	table.concat(clicked, " "))
rawset(box, "IsEnabled", function() return false end)
Check("Click: nothing on a disabled one", Kit.Click(box) == false and #clicked == 2)
Check("Click: no button, or nothing on its click, is an error",
	not pcall(Kit.Click, nil) and not pcall(Kit.Click, stub) and not pcall(Kit.Click, inner))

-- Looking.
local text = { "one (1)", "two", "one (2)" }
Check("Has and Count: the text as written", Kit.Has(text, "(1)") == "one (1)" and Kit.Has(text, "o.e") == nil
	and Kit.Count(text, "one") == 2 and Kit.Has(nil, "x") == nil)
local deep, gone = 7, nil
local function Inner() return deep, gone end
local function Outer() return Inner end
local value, found = Kit.Upvalue(Inner, "deep")
Check("Upvalue: its own", value == 7 and found)
value, found = Kit.Upvalue(Inner, "gone")
Check("Upvalue: nil but there", value == nil and found == true)
value, found = Kit.Upvalue(Outer, "deep")
Check("Upvalue: not another function's", value == nil and found == false)
local fn = Inner
Check("Upvalue: through a wrapper", Kit.Upvalue(function() return fn() end, "deep") == 7)

-- A frame that can't be measured: shown, its size told, each read of its place an error.
do
	local refuses = Kit.Refuse({ GetWidth = function() return 50 end })
	local told = 0
	for _, method in ipairs(Kit.PLACE_READS) do if pcall(refuses[method], refuses) then told = told + 1 end end
	local _, err = pcall(refuses.GetRect, refuses)
	Check("Refuse: every read of its place errors, as the game's", told == 0 and #Kit.PLACE_READS == 10
		and tostring(err):find("Can't measure restricted regions", 1, true) ~= nil, err)
	Check("Refuse: shown, its size told", refuses:IsShown() and refuses:IsVisible() and refuses:GetWidth() == 50)
end

-- The real addon, loaded with the kit's clock.
clock.Install()
Check("the addon loaded, its own timers kept", ns.db ~= nil and #clock.waiting > 0, #clock.waiting)
clock.keepErrors = true -- (what the addon does on the stand-in is its own checks' matter)
clock.Advance(3)
Check("they run", math.abs(GetTime() - 103) < 1e-9, GetTime())
-- luacheck: pop

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
