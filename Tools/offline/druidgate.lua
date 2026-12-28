-- Offline: QoL/Druid.lua is gated fully (the user, 2026-12-02). Another class
-- makes nothing, a druid makes the secure button only once the page is on and
-- there's a key for it. Loads Druid.lua alone with stand-ins, case by case.
--   python -I Tools/offline/run.py Tools/offline/druidgate.lua
local fails = 0
local function Check(ok, what)
	print((ok and "PASS" or "FAIL") .. " druid-gate | " .. what)
	if not ok then fails = fails + 1 end
end

local function Run(c)
	local made = { plain = 0, secure = 0 }
	local frames, overrides = {}, {}
	local classNow = c.atLoad
	local function Frame(template)
		local f = { scripts = {}, events = {}, attributes = {} }
		function f:RegisterEvent(e) self.events[e] = true end
		function f:UnregisterAllEvents() self.events = {} end
		function f:SetScript(name, fn) self.scripts[name] = fn end
		function f:RegisterForClicks() end
		function f:SetAttribute(k, v) self.attributes[k] = v end
		function f:WrapScript() end
		f.template = template
		return f
	end
	local env = setmetatable({
		UnitClass = function() return classNow and classNow:lower(), classNow end,
		CreateFrame = function(_, _, _, template)
			if template then made.secure = made.secure + 1 else made.plain = made.plain + 1 end
			local f = Frame(template)
			frames[#frames + 1] = f
			return f
		end,
		InCombatLockdown = function() return false end,
		GetBindingKey = function(action) return c.keys and c.keys[action] end,
		ClearOverrideBindings = function() overrides = {} end,
		SetOverrideBindingClick = function(_, _, key) overrides[#overrides + 1] = key end,
		GetNumShapeshiftForms = function() return 1 end,
		GetShapeshiftFormInfo = function() return nil, nil, nil, 768 end,
		SecureCmdOptionParse = function() return "a" end,
		C_Spell = { GetSpellName = function(id) return id == 768 and "Cat Form" or "Prowl" end },
		UIParent = {},
	}, { __index = _G })
	local ns = {
		L = setmetatable({}, { __index = function(_, k) return k end }),
		db = { druidProwlBar = c.bar or "", druidProwlButton = 5, druidProwlWhen = c.when or "up" },
		Setting = function() return c.on end,
		-- (QoL/Druid.lua runs inside ns.Module("qol", ...) since ab87adab: the
		-- module part kept, so its body runs here.)
		Module = function(_, body) body() end,
		AtLogin = function(frame, event) frame:RegisterEvent(event) end, -- (Modules.lua's)
	}
	assert(loadfile("Tools/offline/timedstubs.lua"))(ns, env)
	local chunk = assert(loadfile("QoL/Druid.lua"))
	setfenv(chunk, env)
	chunk("Cinematic", ns)
	classNow = c.atLogin or c.atLoad
	for _, f in ipairs(frames) do
		if f.events.PLAYER_LOGIN and f.scripts.OnEvent then f.scripts.OnEvent(f, "PLAYER_LOGIN") end
	end
	return made, ns, overrides
end

-- Another class known at load: nothing at all.
local made, ns = Run({ atLoad = "WARRIOR", on = true, bar = "ACTIONBUTTON", keys = { ACTIONBUTTON5 = "5" } })
Check(made.plain == 0 and made.secure == 0, ("warrior at load: no frames (plain %d, secure %d)"):format(made.plain, made.secure))
Check(ns.RefreshDruidProwl == nil and ns.DRUID_PROWL_ACTION == nil, "warrior at load: nothing on ns")

-- The class not known at load, a warrior at login: one plain watcher, then let go.
made, ns = Run({ atLoad = nil, atLogin = "WARRIOR", on = true, bar = "ACTIONBUTTON", keys = { ACTIONBUTTON5 = "5" } })
Check(made.secure == 0, "warrior at login: no secure frame (" .. made.secure .. ")")
Check(ns.RefreshDruidProwl == nil and ns.IsDruidPlayer == nil, "warrior at login: refresh and the tab's check gone")

-- A druid, on, no slot and no key: no button yet.
made, ns = Run({ atLoad = "DRUID", on = true })
Check(made.secure == 0, "druid, no key: no secure frame (" .. made.secure .. ")")
Check(ns.IsDruidPlayer and ns.IsDruidPlayer(), "druid: the tab's check says druid")

-- A druid, page off, a slot picked: no button.
made = Run({ atLoad = "DRUID", on = false, bar = "ACTIONBUTTON", keys = { ACTIONBUTTON5 = "5" } })
Check(made.secure == 0, "druid, page off: no secure frame (" .. made.secure .. ")")

-- A druid, on, a slot picked with a key: the button and its wrap, the key borrowed.
local overrides, _
made, _, overrides = Run({ atLoad = "DRUID", on = true, bar = "ACTIONBUTTON", keys = { ACTIONBUTTON5 = "5" } })
Check(made.secure == 2, "druid, slot picked: button + secure wrap made (" .. made.secure .. ")")
Check(#overrides == 1 and overrides[1] == "5", "druid, slot picked: key 5 borrowed")

-- A druid, on, its own key bound, no slot: the button, nothing borrowed.
made, _, overrides = Run({ atLoad = "DRUID", on = true,
	keys = { ["CLICK CinematicDruidProwlButton:LeftButton"] = "F" } })
Check(made.secure == 2, "druid, own key: button made (" .. made.secure .. ")")
Check(#overrides == 0, "druid, own key: nothing borrowed")

-- The two ways Prowl goes (druidProwlWhen).
_, ns = Run({ atLoad = "DRUID", on = true, bar = "ACTIONBUTTON", keys = { ACTIONBUTTON5 = "5" } })
local down, up = ns.DruidProwlMacros()
Check(down == "/cast [noform:1] !Cat Form; [form:1,nostealth] Prowl" and up == "/cast [form:1,nostealth] Prowl",
	"when you let go: down " .. down .. " | up " .. up)
_, ns = Run({ atLoad = "DRUID", on = true, when = "next", bar = "ACTIONBUTTON", keys = { ACTIONBUTTON5 = "5" } })
down, up = ns.DruidProwlMacros()
Check(down == "/cast [noform:1] !Cat Form; [form:1,nostealth] Prowl" and up == "",
	"on your next press: down " .. down .. " | up " .. up)

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
