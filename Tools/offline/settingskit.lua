-- /cine debug keybindswitch and exitrow's layout step (Settings, one page) rehearsed in the Menu Lab's window before they
-- cost a game run: every step ends, every verdict passes. The kit itself is a stand-in here (its own check: testkit.lua).
--   python -I Tools/offline/many.py --clients settingskit
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/settingskit-" .. client .. ".json"
local fails, tried = 0, 0
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	local defs = {}
	local kit = { Define = function(def) defs[def.name] = def end, CloseSettings = function() SettingsPanel:Hide() end }
	local realKit, realSteps = ns.TestKit, ns.TestSteps
	ns.TestKit = kit
	for _, file in ipairs({ "Dev/TestSteps.lua", "Dev/KeybindSwitchTest.lua", "Dev/ExitRowTest.lua" }) do
		assert(loadfile(file))("Cinematic", ns)
	end
	_G.C_EditMode = _G.C_EditMode or {} -- (none of ours, as menu_dump.lua's welcome window has it)
	_G.C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	if not ns.ProfileChosen() then ns.SetProfile("Balanced") end
	local db, undo = ns.GetDB(), {}
	-- (As the game's: SettingsPanel's OnShow clears and shows its last page again, SelectFirstCategory(force).)
	local panel, canvas = SettingsPanel, ns.settingsCanvases.CineMode
	local show = panel.Show
	function panel.Show(self)
		local was = self:IsShown()
		show(self)
		if not was and canvas:IsVisible() then
			canvas:Hide()
			canvas:Show()
		end
	end
	local r = {}
	function r.Set(_, key, value)
		if undo[key] == nil then undo[key] = { db[key] } end
		db[key] = value
	end
	function r.Verdict(_, ok, text)
		tried = tried + 1
		if not ok then fails = fails + 1 print("FAIL " .. text) end
	end
	function r.Fail(_, text) r:Verdict(false, text) end
	function r.Log(_, text) print("  " .. text) end
	function r.Sleep() Flush(SettingsPanel, 0.6) end
	function r.Shot() end
	local function Run(name, key)
		for _, step in ipairs(defs[name].steps) do
			if step.key == key then
				local ok, err = pcall(step.run, r)
				if not ok then r:Verdict(false, name .. " " .. key .. " stopped: " .. tostring(err)) end
				for each, was in pairs(undo) do ns.GetDB()[each] = was[1] end
				undo = {}
			end
		end
	end
	local pick = Settings.OpenToCategory
	Settings.OpenToCategory = function(...)
		panel:Show() -- (the game's opens the window first; the lab's is always open)
		return pick(...)
	end
	Run("keybindswitch", "onepage")
	Run("keybindswitch", "profiles")
	Run("keybindswitch", "lines")
	Run("exitrow", "layout")
	ns.TestKit, ns.TestSteps = realKit, realSteps
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=cinematic")
os.remove(out)
print(fails == 0 and tried > 0 and ("PASS settingskit: %d verdicts"):format(tried)
	or ("FAIL settingskit: %d of %d"):format(fails, tried))
if fails > 0 or tried == 0 then os.exit(1) end
