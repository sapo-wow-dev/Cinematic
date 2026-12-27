-- The game's nameplate (gameplate_parts.lua) with sizes and places, for the Menu Lab's pictures: called while the client's
-- being made (offline/load.lua's before). platepage.lua and stylewalk.lua.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
return function()
	local parts = dofile("Tools/offline/gameplate_parts.lua")(function() end)
	local old = parts.Parts
	-- the parts with the lab's true sizes, anchored as Blizzard_NamePlateUnitFrame.lua does (name above the bar)
	parts.Parts = function(copy)
		old(copy)
		local hb, cb = copy.HealthBarsContainer, copy.CastBarsContainer
		local bar, cast = hb.healthBar, cb.castBar
		for _, r2 in ipairs({ hb, bar, bar.bgTexture, bar.deselectedOverlay, bar.selectedBorder, cb }) do rawset(r2, "GetSize", nil) end
		for _, m in ipairs({"GetWidth","GetStatusBarTexture","SetStatusBarTexture","SetStatusBarColor","GetStatusBarColor"}) do rawset(bar, m, nil) end bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar") cast:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar") cast:SetStatusBarColor(1,.7,0) cast:SetMinMaxValues(0,1) cast:SetValue(.6) cast.Icon:SetColorTexture(.6,.3,.1,1) rawset(hb, "GetNumPoints", nil)
		rawset(cast, "GetHeight", nil) rawset(cast.Text, "GetTop", nil) rawset(cast.Text, "GetBottom", nil)
		copy.name:SetFontObject("GameFontHighlight") cast.Text:SetFontObject("GameFontHighlightSmall")
		copy.PlayerLevelDiffFrame.playerLevelDiffText:SetFontObject("GameFontHighlightSmall")
		copy.PlayerLevelDiffFrame.playerLevelDiffText:SetPoint("CENTER")
		copy.SoftTargetFrame:SetSize(24, 24) copy.SoftTargetFrame:SetPoint("BOTTOM", copy, "TOP", 0, -8)
		copy.RaidTargetFrame:SetSize(22, 22) copy.ClassificationFrame:SetSize(20, 20)
		copy.ClassificationFrame:SetPoint("RIGHT", copy.RaidTargetFrame, "LEFT")
		copy.AurasFrame:SetAllPoints(copy)
		local A = copy.AurasFrame
		A.DebuffListFrame:SetSize(1, 20) A.DebuffListFrame:SetPoint("LEFT", hb, "LEFT")
		A.BuffListFrame:SetSize(1, 20) A.BuffListFrame:SetPoint("RIGHT", copy.ClassificationFrame, "LEFT", -5, 0)
		A.CrowdControlListFrame:SetSize(1, 20)
		function copy:UpdateControlAnchors()
			local l = self.AurasFrame.CrowdControlListFrame l:ClearAllPoints()
			if self.PlayerLevelDiffFrame:IsShown() then l:SetPoint("LEFT", self.PlayerLevelDiffFrame, "RIGHT", 5, 0) else l:SetPoint("LEFT", hb, "RIGHT", 5, 0) end
		end
		function cast:ApplyStyleAndAnchoring()
			local s = NamePlateSetupOptions
			for _, x in ipairs({ self, self.Icon, self.Text, self.BorderShield }) do x:ClearAllPoints() end
			self.Icon:SetSize(s.castIconHeight, s.castIconHeight) self.BorderShield:SetSize(10, 12)
			self.Icon:SetPoint("BOTTOMLEFT", cb, "BOTTOMLEFT", 0, 0)
			self:SetPoint("BOTTOM", self.Icon, "TOP", 0, 0) self:SetPoint("LEFT", cb, "BOTTOMLEFT", 0, 0) self:SetPoint("RIGHT", cb, "BOTTOMRIGHT", 0, 0)
			self:SetHeight(s.castBarHeight) self.Text:SetPoint("LEFT", self.Icon, "RIGHT", 2, 0) self.BorderShield:SetPoint("RIGHT", self.Icon, "RIGHT", 0, 0)
		end
		function copy:UpdateAnchors()
			local s = NamePlateSetupOptions
			local lev = self.PlayerLevelDiffFrame
			lev:ClearAllPoints() lev:SetSize(s.playerLevelDiffWidth, s.playerLevelDiffHeight) lev:SetPoint("LEFT", bar, "RIGHT", 5, 0)
			cb:ClearAllPoints() cb:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", s.insetWidth, 0) cb:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -s.insetWidth, 0)
			cb:SetHeight(s.castBarHeight + s.castIconHeight) cast:ApplyStyleAndAnchoring()
			hb:ClearAllPoints() hb:SetPoint("BOTTOMLEFT", cb, "TOPLEFT", 0, s.castBarToHealthBarSpacing)
			hb:SetPoint("BOTTOMRIGHT", cb, "TOPRIGHT", -s.playerLevelDiffWidth - 5, s.castBarToHealthBarSpacing) hb:SetHeight(s.healthBarHeight)
			bar:ClearAllPoints() bar:SetAllPoints(hb)
			bar.bgTexture:ClearAllPoints() bar.bgTexture:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 3) bar.bgTexture:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 6, -6)
			bar.bgTexture:SetColorTexture(0, 0, 0, .6)
			self.name:ClearAllPoints() self.name:SetPoint("BOTTOMLEFT", hb, "TOPLEFT", 0, 2) self.name:SetPoint("BOTTOMRIGHT", hb, "TOPRIGHT", s.playerLevelDiffWidth + 5, 2)
			self.RaidTargetFrame:ClearAllPoints() self.RaidTargetFrame:SetPoint("RIGHT", hb, "LEFT", 0, 0)
			self.AurasFrame.DebuffListFrame:SetPoint("BOTTOM", self.name, "TOP", 0, 4)
			self:UpdateControlAnchors()
		end
		-- (Text has no GetEffectiveAlpha in the game, only frames do: a test calling it on the name stopped there, qe120.)
		rawset(copy.name, "GetEffectiveAlpha", false)
		-- (The icons in a row, as the lists' own layout does: with no size nothing could be told of them.)
		local refresh = A.RefreshList
		A.RefreshList = function(self, list, auras)
			refresh(self, list, auras)
			local at = 0
			for _, item in ipairs(rawget(list, "madeItems") or {}) do
				if item:IsShown() then
					item:SetSize(22, 20) item:ClearAllPoints() item:SetPoint("LEFT", list, "LEFT", at * 24, 0)
					at = at + 1
				end
			end
			list:SetSize(math.max(1, at * 24 - 2), 20)
		end
		local apply = copy.ApplyFrameOptions
		copy.ApplyFrameOptions = function(self, ...) apply(self, ...) self:UpdateAnchors() end
	end
	parts.Install()
end
