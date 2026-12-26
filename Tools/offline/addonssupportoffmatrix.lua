-- The Addons page's status for an addon whose support is switched off (fix card
-- Tools/audits/2026-12-26-addons-support-off-status.md):
--   python -I Tools/offline/run.py Tools/offline/addonssupportoffmatrix.lua [forever|retail] < /dev/null
-- The box counts from the login it was read at (ns.AddonSupportOffAtLoad), so an untick waits for the reload.
local client = arg and arg[1] or "forever"
local stage = dofile("Tools/offline/addonspagestage.lua")(client)
local ns, AP, db = stage.ns, stage.AP, stage.db
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "addons-support-off",
	fixed = { client = client },
	dims = {
		{ "who", { "single", "suite", "suitepart", "unread" } }, -- (suitepart: one module's box off, the rest on)
		{ "box", { "on", "off", "unticked", "reticked" } }, -- (unticked, reticked: changed since login)
		{ "loaded", { "yes", "no" } },
	},
	cell = function(c)
		local whose = c.who == "single" and { "Solo" } or c.who == "unread" and { "Unread" }
			or c.who == "suitepart" and { "SueA" } or { "Sue", "SueA" }
		local function Set(off)
			db.addonSupportOff = {}
			for _, name in ipairs(whose) do db.addonSupportOff[name] = off or nil end
		end
		Set(c.box == "off" or c.box == "reticked")
		ns.ForgetAddonSupportAtLoad()
		ns.AddonSupportOffAtLoad("Solo") -- (read now, as a login does)
		if c.box == "unticked" then Set(true) elseif c.box == "reticked" then Set(false) end
		local on = c.loaded == "yes"
		local list = c.who == "single" and { { name = "Solo", loaded = on } } or c.who == "unread" and { { name = "Unread", loaded = on } }
			or { { name = "Sue", loaded = on }, { name = "SueA", loaded = on, parent = "Sue" }, { name = "SueB", loaded = on, parent = "Sue" } }
		local row = AP.List(list, "all", "all", "").rows[1]
		return row.state .. ", " .. row.sub
	end,
	pins = {
		{ "who=single", "ok, 1 row" },
		{ "who=unread", "nodata, No frames yet" },
		{ "who=suite", "ok, Suite · 2 modules · 2 loaded" },
		{ "who=suitepart", "ok, Suite · 2 modules · 2 loaded" },
		{ "who=single box=off", "supportoff, 1 row" },
		{ "who=single box=reticked", "supportoff, 1 row" },
		{ "who=suite box=off", "supportoff, Suite · 2 modules · 2 loaded" },
		{ "who=suite box=reticked", "supportoff, Suite · 2 modules · 2 loaded" },
		{ "loaded=no", "off, Off" },
		{ "who=suite loaded=no", "off, Suite · 2 modules · off" },
		{ "who=suitepart loaded=no", "off, Suite · 2 modules · off" },
	},
})
