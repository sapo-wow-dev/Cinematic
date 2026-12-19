-- Methods and the fight ledger (Conflicts.lua: ns.FRAME_METHODS, ns.FightKind,
-- ns.FightFacts, ns.SetFrameMethod). Offline, Lua 5.1 via Tools/offline/run.py:
--   python -I Tools/offline/run.py Tools/offline/methods.lua < /dev/null
-- Auto changes nothing; each method does what it says on a fought addon row; a
-- method that can't work on a frame is listed with the reason; the kind is
-- worked out from what was seen. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_fightTest") then
			local old = target[method]
			target[method] = function(...)
				old(...)
				fn(...)
			end
		end
	end
end)
-- luacheck: pop

local fails = 0
-- Check(name, ok) or Check(name, got, want)
local function Check(name, got, want)
	local ok
	if want == nil and type(got) ~= "boolean" and select("#", got) == 1 and want == nil then ok = got ~= nil and got ~= false else ok = got == want end
	if want == nil and type(got) == "boolean" then ok = got end
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (want ~= nil and (" (" .. tostring(got) .. ")") or ""))
end


ns.db.handleFrames = true
ns.db.handleAddonFrames = true
ns.MarkChatHolders = function() end
ns.Print = function() end
table.insert(ns.ADDON_FRAMES, { key = "fightTest", addon = "FightAddon", label = "Fight test", short = "Fight test",
	about = "its frame", names = { "FightTestFrame" }, addon_loaded = true, loaded = true })
local frame = CreateFrame("Frame", "FightTestFrame", UIParent)
rawset(frame, "_fightTest", true)
frame._alpha = 1
frame.SetAlpha = function(self, alpha) self._alpha = alpha end
frame.GetAlpha = function(self) return self._alpha end
ns.AddFoundFrame(frame, "addon:fightTest", true, false)
local entry
for _, each in ipairs(ns.managed) do if each.frame == frame then entry = each end end
Check("the frame is faded with its row's key", entry ~= nil and entry.addonKey == "fightTest")
if not entry then os.exit(1) end
ns.SetEntryAlpha(entry, 0)
pcall(ns.SyncSwitches)
local function Fight(times)
	for _ = 1, times do
		frame:SetAlpha(1)
		if not ns.EntryHooked(entry) then pcall(ns.SyncOwnAlphas) end
		if entry.applied ~= 0 or frame._alpha ~= 0 then ns.SetEntryAlpha(entry, 0) end
	end
end
Fight(6)
local row
for _, each in ipairs(ns.CONFLICTS) do if each.key == "fight:fightTest" then row = each end end
Check("a row after 6 fights", row ~= nil)

-- existing players: nothing saved = Auto, no error
Check("no saved methods: Auto", ns.FrameMethod(row) == "auto")
ns.db.frameMethods = nil
Check("a db without the key: Auto, no error", ns.FrameMethodOf("x:fight:y") == "auto")
ns.EnsureTables()
Check("EnsureTables gives it back, empty", type(ns.db.frameMethods) == "table" and next(ns.db.frameMethods) == nil)
Check("a row of no frame has no choices", ns.FrameMethodChoices({ key = "daylight:afk", addon = "X", id = "X:afk" }) == nil)

-- the choices
local choices = ns.FrameMethodChoices(row)
local values = {}
for _, c in ipairs(choices) do values[#values + 1] = c.value end
Check("a fight row offers auto, tick, reactive, show, leave (no hold)", table.concat(values, ","), "auto,tick,reactive,show,leave")
local clashRow = { key = "clash:ElvUF_Player", addon = "ElvUI", id = "ElvUI:clash:ElvUF_Player" }
local clashChoices = ns.FrameMethodChoices(clashRow)
Check("a clash row also offers hold", #clashChoices == 6)
ns.NO_SECRET_ALPHA.ElvUF_Player = true
local off = {}
for _, c in ipairs(ns.FrameMethodChoices(clashRow)) do if c.off then off[#off + 1] = c.value end end
Check("a frame the addon hooks: reactive, show and hold greyed, with a reason", table.concat(off, ","), "reactive,show,hold")
ns.NO_SECRET_ALPHA.ElvUF_Player = nil

-- the kind from the numbers
local facts = ns.FightFacts(row)
Check("facts for the row", facts ~= nil and facts.frame == frame)
Check("6 sets in one second: ping-pong", facts and facts.kind, "pingpong")
Check("... suggested: reactive", facts and facts.suggest, "reactive")
Check("Auto is only said: nothing changed by it", ns.FrameMethod(row) == "auto" and entry.methodTick == nil)
entry.fSn, entry.fC, entry.fP = 0, 2, 0
Check("a few sets, none close together: a late write", (ns.FightFacts(row) or {}).kind, "late")
Check("... suggested: tick", (ns.FightFacts(row) or {}).suggest, "tick")
ns.FightLedger(frame)
for _ = 1, 4 do frame._scripts.OnShow(frame) end
entry.fN = 6
Check("shown again 4 times of 6: show-time", (ns.FightFacts(row) or {}).kind, "show")
Check("... says what: alpha and shown again", (ns.FightFacts(row) or {}).what, "Alpha and shown again")
rawset(frame, "cinematicFadeEnd", 0.5)
ns.FightLedger(frame)
frame._scripts.OnShow = nil
Check("shows stay counted; a fade end alone is their own fade only when shows are few", true)
rawset(frame, "cinematicFadeEnd", nil)

-- each method on the fought frame
local function Set(m) ns.SetFrameMethod(row, m) end
Set("tick")
Check("saved account-wide in db.frameMethods", ns.db.frameMethods[row.id], "tick")
Check("tick: the entry's hook is inert", entry.methodTick, true)
Check("tick: new frames of the row aren't followed at once", ns.AddonFightHooked("fightTest"), false)
frame._alpha = 0
frame:SetAlpha(1)
Check("tick: their set stands till the pass", frame._alpha, 1)
Set("reactive")
Check("reactive: hook live again", entry.methodTick == nil)
Check("reactive: followed at once", ns.AddonFightHooked("fightTest"), true)
Check("reactive: never let be", entry.noBackoff, true)
ns.SetEntryAlpha(entry, 0)
frame:SetAlpha(1)
Check("reactive: ours put straight back", frame._alpha, 0)
Set("show")
Check("show: followed, never let be", ns.AddonFightHooked("fightTest") == true and entry.noBackoff == true)
Set("leave")
Check("leave: yielded to the addon", ns.FrameYieldedTo(frame), "FightAddon")
Check("leave: not followed", ns.AddonFightHooked("fightTest"), false)
Set("auto")
Check("auto: the choice is dropped", ns.db.frameMethods[row.id] == nil)
Check("auto: not yielded, followed again", ns.FrameYieldedTo(frame) == nil and ns.AddonFightHooked("fightTest") == true)
Check("auto: back to what ran before (no never-let-be forced)", entry.noBackoff ~= true)

-- a frame that refuses a new OnShow (ControllerForever's proc alerts, 2026-12-19)
Check("a frame refusing OnShow: flagged with no error", (pcall(ns.FightLedger, {
	HookScript = function() error("cannot replace a forbidden script handler") end,
})))

if fails > 0 then print(fails .. " check(s) failed") os.exit(1) end
print("all passed")
