local _, ns = ...

local barFrame
local statusBar
local spark
local leftText
local rightText
local subText

local function FormatTimeMMSS(seconds)
  local s = math.max(0, math.floor(tonumber(seconds) or 0))
  local mins = math.floor(s / 60)
  local secs = s % 60
  return string.format("%02d:%02d", mins, secs)
end

local function ApplySavedPosition()
  if not barFrame then return end
  local db = ns.GetDB()
  barFrame:ClearAllPoints()
  if db and db.barPoint and db.barPoint.point then
    local p = db.barPoint
    barFrame:SetPoint(p.point, UIParent, p.relativePoint or p.point, p.x or 0, p.y or 0)
  else
    barFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
  end
end

function ns.ResetTimerBarPosition()
  local db = ns.GetDB()
  if db then
    db.barPoint = nil
  end
  ApplySavedPosition()
end

function ns.BuildTimerBar()
  if barFrame then return end

  local template = BackdropTemplateMixin and "BackdropTemplate" or nil
  barFrame = CreateFrame("Frame", "LostInThoughtsAFKTimerFrame", UIParent, template)
  barFrame:SetSize(220, 20)
  barFrame:SetFrameStrata("MEDIUM")
  barFrame:SetClampedToScreen(true)
  barFrame:SetMovable(true)
  barFrame:EnableMouse(true)
  barFrame:RegisterForDrag("LeftButton")

  if barFrame.SetBackdrop then
    barFrame:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true,
      tileSize = 16,
      edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    barFrame:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
    barFrame:SetBackdropBorderColor(0.65, 0.65, 0.65, 0.9)
  end

  statusBar = CreateFrame("StatusBar", nil, barFrame)
  statusBar:SetPoint("TOPLEFT", barFrame, "TOPLEFT", 3, -3)
  statusBar:SetPoint("BOTTOMRIGHT", barFrame, "BOTTOMRIGHT", -3, 3)
  statusBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  statusBar:SetMinMaxValues(0, 1)
  statusBar:SetValue(1)

  local bg = statusBar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(statusBar)
  bg:SetColorTexture(0.08, 0.08, 0.08, 0.7)

  spark = statusBar:CreateTexture(nil, "OVERLAY")
  spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
  spark:SetBlendMode("ADD")
  spark:SetSize(16, 26)
  spark:SetPoint("CENTER", statusBar, "LEFT", 0, 0)

  leftText = statusBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  leftText:SetPoint("LEFT", statusBar, "LEFT", 6, 0)
  leftText:SetJustifyH("LEFT")

  rightText = statusBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  rightText:SetPoint("RIGHT", statusBar, "RIGHT", -6, 0)
  rightText:SetJustifyH("RIGHT")

  subText = barFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  subText:SetPoint("TOP", barFrame, "BOTTOM", 0, -2)
  subText:SetTextColor(0.85, 0.85, 0.85, 0.9)

  barFrame:SetScript("OnDragStart", function(self)
    local db = ns.GetDB()
    if db and not db.lockTimerBar then
      self:StartMoving()
    end
  end)

  barFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local db = ns.GetDB()
    if db then
      local point, _, relativePoint, x, y = self:GetPoint()
      db.barPoint = {
        point = point,
        relativePoint = relativePoint,
        x = math.floor(x + 0.5),
        y = math.floor(y + 0.5),
      }
    end
  end)

  barFrame:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then
      ns.ResetActivity()
    end
  end)

  barFrame:SetScript("OnEnter", function(self)
    local st = ns.GetTimerState()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("LostInThoughtsAFK")
    GameTooltip:AddDoubleLine("Timer:", st.enabled and "|cff00ff00ON|r" or "|cffff4444OFF|r")
    GameTooltip:AddDoubleLine("Disconnect Alarm:", st.alarmEnabled and "|cff00ff00ON|r" or "|cffff4444OFF|r")
    if st.enabled then
      GameTooltip:AddDoubleLine("Until AFK:", FormatTimeMMSS(st.afkRemaining), 1, 1, 1, 1, 0.82, 0)
      GameTooltip:AddDoubleLine("Until Logout:", FormatTimeMMSS(st.logoutRemaining), 1, 1, 1, 1, 0.55, 0.2)
    end
    local db = ns.GetDB()
    if db and not db.lockTimerBar then
      GameTooltip:AddLine("Left-Drag: Move bar", 0.7, 0.7, 0.7)
    end
    GameTooltip:AddLine("Right-Click: Reset AFK timer", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)

  barFrame:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  ApplySavedPosition()
  ns.UpdateTimerBar()
end

function ns.UpdateTimerBar()
  if not barFrame then return end
  local db = ns.GetDB()
  if not db or not db.showTimerBar or not db.enabled then
    barFrame:Hide()
    return
  end

  barFrame:Show()
  local st = ns.GetTimerState()
  local frac = 1

  if st.alarmActive then
    -- Pulsing red during disconnect warning
    local pulse = 0.65 + 0.35 * math.abs(math.sin(GetTime() * 4))
    statusBar:SetStatusBarColor(1.0 * pulse, 0.15, 0.15, 1)
    frac = st.logoutTotal > 0 and (st.logoutRemaining / st.logoutTotal) or 0
    leftText:SetText("DISCONNECT SOON")
    rightText:SetText(FormatTimeMMSS(st.logoutRemaining))
    subText:SetText("Move or interact to cancel alarm")
  elseif st.isAfk then
    -- Amber/orange during AFK -> Logout countdown
    statusBar:SetStatusBarColor(0.95, 0.52, 0.08, 1)
    frac = st.logoutTotal > 0 and (st.logoutRemaining / st.logoutTotal) or 0
    leftText:SetText("AFK • Logout")
    rightText:SetText(FormatTimeMMSS(st.logoutRemaining))
    subText:SetText("")
  else
    -- Blizzard gold/amber swing-timer style during Until AFK countdown
    statusBar:SetStatusBarColor(0.25, 0.68, 0.98, 1)
    frac = st.afkTotal > 0 and (st.afkRemaining / st.afkTotal) or 0
    leftText:SetText("Until AFK")
    rightText:SetText(FormatTimeMMSS(st.afkRemaining))
    subText:SetText("Logout in " .. FormatTimeMMSS(st.logoutRemaining))
  end

  frac = math.max(0, math.min(1, frac))
  statusBar:SetValue(frac)

  local width = statusBar:GetWidth()
  if width and width > 0 then
    if frac > 0.01 and frac < 0.99 then
      spark:Show()
      spark:ClearAllPoints()
      spark:SetPoint("CENTER", statusBar, "LEFT", width * frac, 0)
    else
      spark:Hide()
    end
  end
end
