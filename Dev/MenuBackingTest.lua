-- /cine debug menubacking: the Solid settings background (General page, menuBacking) in game.
-- Hands off, one step:
--   1 fit  the settings open on the setting's own page (OpenSettingByKey), its checkbox on screen, unticked, nothing on the page colliding; backing off: no texture shown, one shot; backing on: its
--          texture is on the settings window, shown, and its four edges are the window fill's (Bg, within half
--          a pixel), one shot of the window; the window's own art edges are logged to judge the fit
--          against the border; then the setting is put back off.
-- Into CinematicDB.menuBackingTestLog. Dev copy only.
local _, ns = ...

local function Rect(f)
	return f:GetLeft() or 0, f:GetRight() or 0, f:GetTop() or 0, f:GetBottom() or 0
end

ns.TestKit.Define({
	name = "menubacking",
	key = "menuBackingTest",
	title = "Solid settings background",
	about = "the General page's Solid settings background: off shows nothing, on fills the whole settings window edge to edge",
	settings = { "menuBacking" },
	files = { "Skin.lua", "Options.lua" },
	gamepad = false, -- (the mouse's settings window)
	context = function() return "Solid settings background; settings window" end,
	steps = {
		{ key = "fit", title = "off shows nothing, on fills the window edge to edge", handsOff = true, seconds = 6, run = function(r)
			local panel = _G.SettingsPanel
			if not panel then return r:Skip("no SettingsPanel on this client") end
			-- (By the setting's own key: the page and tab holding it, scrolled to it. "General" alone
			-- landed on the Settings > Unloaded tab, run q246a.)
			local opened = ns.OpenSettingByKey("menuBacking")
			r:Sleep(2.5)
			r:Verdict(panel:IsShown(), "the settings window is open")
			local check = ns.menuBackingCheck
			r:Verdict(opened and check ~= nil and check:IsVisible(), "the checkbox is on screen: " .. tostring(opened))
			if check and check:IsVisible() then
				r:Verdict(check:GetChecked() == false, "the checkbox starts unticked (off by default)")
				local lines, n = ns.TestSteps.Collisions(check:GetParent())
				for i = 1, math.min(#lines, 6) do r:Log("  page: " .. lines[i]) end
				r:Verdict(n > 0 and #lines == 0, ("the page: %d things looked at, %d collide"):format(n, #lines))
			end
			r:Set("menuBacking", false)
			ns.ApplyMenuBacking()
			local tex = ns.menuBackingTexture
			r:Verdict(tex == nil or not tex:IsShown(), "off: no backing shown")
			r:Shot("backing off", { noBacking = true })
			r:Set("menuBacking", true)
			ns.ApplyMenuBacking()
			if check then check:SetChecked(true) end
			tex = ns.menuBackingTexture
			r:Verdict(tex ~= nil and tex:IsShown(), "on: the backing is shown")
			if tex then
				r:Verdict(tex:GetParent() == panel, "on: it is a texture of the settings window itself")
				local fill = panel.Bg or panel
				local pl, pr, pt, pb = Rect(fill)
				local tl, tr, tt, tb = tex:GetLeft() or 0, tex:GetRight() or 0, tex:GetTop() or 0, tex:GetBottom() or 0
				r:Log(("window frame L%.1f R%.1f T%.1f B%.1f"):format(Rect(panel)))
				r:Log(("window fill  L%.1f R%.1f T%.1f B%.1f"):format(pl, pr, pt, pb))
				r:Log(("backing      L%.1f R%.1f T%.1f B%.1f"):format(tl, tr, tt, tb))
				r:Verdict(math.abs(pl - tl) < 0.5 and math.abs(pr - tr) < 0.5 and math.abs(pt - tt) < 0.5
					and math.abs(pb - tb) < 0.5, "on: the backing's four edges are the window fill's")
				local nine = panel.NineSlice
				if nine then
					local nl, nr, nt, nb = Rect(nine)
					r:Log(("window border art L%.1f R%.1f T%.1f B%.1f"):format(nl, nr, nt, nb))
				end
			end
			r:Sleep(0.5)
			r:Shot("backing on")
			r:Set("menuBacking", false)
			ns.ApplyMenuBacking()
			r:Verdict(not (ns.menuBackingTexture and ns.menuBackingTexture:IsShown()), "put back: off, hidden")
		end },
	},
})
