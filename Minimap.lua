local _, ns = ...

local minimapBtn
local iconTex

local function UpdatePosition()
  if not minimapBtn or not Minimap then return end
  local db = ns.GetDB()
  local angle = math.rad((db and db.minimapAngle) or 215)
  local radius = (Minimap:GetWidth() / 2) + 6
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function ns.UpdateMinimapButton()
  if not minimapBtn then return end
  local db = ns.GetDB()
  if not db then return end

  if db.showMinimap then
    minimapBtn:Show()
  else
    minimapBtn:Hide()
  end

  local st = ns.GetTimerState()
  if iconTex then
    if not st.enabled then
      iconTex:SetDesaturated(true)
      iconTex:SetVertexColor(0.6, 0.6, 0.6, 1)
    elseif st.alarmActive then
      iconTex:SetDesaturated(false)
      iconTex:SetVertexColor(1.0, 0.25, 0.25, 1)
    elseif not st.alarmEnabled then
      iconTex:SetDesaturated(false)
      iconTex:SetVertexColor(1.0, 0.75, 0.3, 1)
    else
      iconTex:SetDesaturated(false)
      iconTex:SetVertexColor(1, 1, 1, 1)
    end
  end

  UpdatePosition()
end

function ns.BuildMinimapButton()
  if minimapBtn or not Minimap then return end

  minimapBtn = CreateFrame("Button", "LostInThoughtsAFKMinimapButton", Minimap)
  minimapBtn:SetSize(31, 31)
  minimapBtn:SetFrameStrata("MEDIUM")
  minimapBtn:SetFrameLevel(8)
  minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
  minimapBtn:RegisterForDrag("LeftButton")
  minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local bg = minimapBtn:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetSize(25, 25)
  bg:SetPoint("CENTER")

  iconTex = minimapBtn:CreateTexture(nil, "ARTWORK")
  iconTex:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
  iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  iconTex:SetSize(20, 20)
  iconTex:SetPoint("CENTER")

  local border = minimapBtn:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")

  minimapBtn:SetScript("OnClick", function(_, button)
    if button == "LeftButton" then
      ns.ToggleEnabled(true)
    elseif button == "RightButton" then
      ns.ToggleAlarm()
    elseif button == "MiddleButton" then
      ns.OpenSettings()
    end
  end)

  minimapBtn:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local db = ns.GetDB()
      if not db then return end
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      cx, cy = cx / scale, cy / scale
      db.minimapAngle = math.deg(math.atan2(cy - my, cx - mx))
      UpdatePosition()
    end)
  end)

  minimapBtn:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
  end)

  minimapBtn:SetScript("OnEnter", function(self)
    local st = ns.GetTimerState()
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("LostInThoughtsAFK")
    GameTooltip:AddDoubleLine("AFK Timer:", st.enabled and "|cff00ff00ON|r" or "|cffff4444OFF|r")
    GameTooltip:AddDoubleLine("Disconnect Alarm:", st.alarmEnabled and "|cff00ff00ON|r" or "|cffff4444OFF|r")
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-Click: Toggle AFK Timer", 1, 1, 1)
    GameTooltip:AddLine("Right-Click: Toggle Disconnect Alarm", 1, 1, 1)
    GameTooltip:AddLine("Middle-Click: Open Settings", 1, 1, 1)
    GameTooltip:AddLine("Drag: Move Icon", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)

  minimapBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  ns.UpdateMinimapButton()
end

function LostInThoughtsAFK_OnAddonCompartmentClick(_, buttonName)
  if buttonName == "LeftButton" and not IsShiftKeyDown() then
    ns.ToggleEnabled(true)
  elseif buttonName == "RightButton" and not IsShiftKeyDown() then
    ns.ToggleAlarm()
  else
    ns.OpenSettings()
  end
end

function LostInThoughtsAFK_OnAddonCompartmentEnter(_, menuButtonFrame)
  local st = ns.GetTimerState()
  GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
  GameTooltip:SetText("LostInThoughtsAFK")
  GameTooltip:AddDoubleLine("AFK Timer:", st.enabled and "|cff00ff00ON|r" or "|cffff4444OFF|r")
  GameTooltip:AddDoubleLine("Disconnect Alarm:", st.alarmEnabled and "|cff00ff00ON|r" or "|cffff4444OFF|r")
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Left-Click: Toggle AFK Timer", 1, 1, 1)
  GameTooltip:AddLine("Right-Click: Toggle Disconnect Alarm", 1, 1, 1)
  GameTooltip:AddLine("Middle/Shift-Click: Open Settings", 1, 1, 1)
  GameTooltip:Show()
end

function LostInThoughtsAFK_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end
