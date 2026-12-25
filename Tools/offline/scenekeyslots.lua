-- The scene keys' slots on a trigger's Starts tab (since the Keybinds page has no rows for them, 2026-12-25):
--   python -I Tools/offline/run.py Tools/offline/scenekeyslots.lua [forever|retail] < /dev/null
-- A trigger of the Key binding kind shows two slots for the scene key it's set to, following the key picked;
-- any other kind shows none.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { resetKept = true })
end)
local failed = 0
local function Check(name, ok, got)
	if not ok then failed = failed + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (ok and "" or " (" .. tostring(got) .. ")"))
end

-- (Every slot made, by what it reads its action from.)
local slots, make = {}, ns.lowHealthKit.CreateKeybindButton
ns.lowHealthKit.CreateKeybindButton = function(parent, action, slot)
	local button = make(parent, action, slot)
	if action == nil then slots[#slots + 1] = button end
	return button
end
local id = ns.AddCustomTrigger("key:2", nil, nil, "Test scene")
local lib = ns.TriggerLibList()[1]
Check("a trigger to edit", id and lib, tostring(id))
ns.OpenTriggerPage(lib)
if ns.MakeLazyPages then ns.MakeLazyPages("test") end
ns.OpenTriggerPage(lib)
Check("two slots made", #slots == 2, #slots)
local first, second = slots[1], slots[2]
if first and second then
	ns.SetTriggerField(lib, "src", "key:2")
	ns.lowHealthKit.Refresh()
	Check("both on the key picked", first.getAction() == "CINEMATIC_CUSTOMTRIGGER2" and second.getAction() == "CINEMATIC_CUSTOMTRIGGER2",
		first.getAction())
	Check("their row shown", first:GetParent():IsShown())
	ns.SetTriggerField(lib, "src", "key:4")
	ns.lowHealthKit.Refresh()
	Check("another key picked: the slots follow", first.getAction() == "CINEMATIC_CUSTOMTRIGGER4", first.getAction())
	ns.SetTriggerField(lib, "src", "emote:cheer")
	ns.lowHealthKit.Refresh()
	Check("an emote's trigger: no slots, no key", first.getAction() == nil and not first:GetParent():IsShown(), first.getAction())
end
print(failed == 0 and "ALL PASS" or failed .. " FAILED")
