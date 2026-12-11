local _, ns = ...

local panel
local refreshCallbacks = {}

local function CreateCheckbox(parent, anchor, yOffset, labelText, tooltipText, getter, setter)
  local cb = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
  cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, yOffset)
  if cb.Text then
    cb.Text:SetText(labelText)
  end
  cb:SetScript("OnClick", function(self)
    setter(self:GetChecked())
  end)
  if tooltipText then
    cb:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(labelText, 1, 1, 1)
      GameTooltip:AddLine(tooltipText, nil, nil, nil, true)
      GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  table.insert(refreshCallbacks, function()
    cb:SetChecked(getter() and true or false)
  end)
  return cb
end

local sliderIndex = 0
local function CreateSlider(parent, anchor, yOffset, labelText, minVal, maxVal, step, getter, setter, formatFn)
  sliderIndex = sliderIndex + 1
  local name = "LostInThoughtsAFKSlider" .. sliderIndex
  local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
  slider:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, yOffset)
  slider:SetWidth(220)
  slider:SetMinMaxValues(minVal, maxVal)
  slider:SetValueStep(step)
  slider:SetObeyStepOnDrag(true)

  local lowText = _G[name .. "Low"]
  local highText = _G[name .. "High"]
  local titleText = _G[name .. "Text"]
  if lowText then lowText:SetText(tostring(minVal)) end
  if highText then highText:SetText(tostring(maxVal)) end

  local function UpdateLabel(val)
    if titleText then
      local formatted = formatFn and formatFn(val) or tostring(val)
      titleText:SetText(labelText .. ": " .. formatted)
    end
  end

  slider:SetScript("OnValueChanged", function(_, value)
    local rounded = math.floor((value / step) + 0.5) * step
    setter(rounded)
    UpdateLabel(rounded)
  end)

  table.insert(refreshCallbacks, function()
    local val = getter()
    slider:SetValue(val)
    UpdateLabel(val)
  end)

  return slider
end

local function CreateSoundDropdown(parent, anchor, yOffset)
  local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, yOffset)
  label:SetText("Disconnect Alarm Sound (sorted by source):")

  local dropdown = CreateFrame("Frame", "LostInThoughtsAFKSoundDropdown", parent, "UIDropDownMenuTemplate")
  dropdown:SetPoint("TOPLEFT", label, "BOTTOMLEFT", -16, -4)
  UIDropDownMenu_SetWidth(dropdown, 250)

  local function InitMenu()
    ns.RebuildSoundCatalog()
    UIDropDownMenu_Initialize(dropdown, function(_, level, menuList)
      local db = ns.GetDB()
      local current = db and db.alarmSound or ns.DEFAULT_ALARM_SOUND
      local folders = ns.GetSoundFolders()

      if level == 1 then
        for _, folder in ipairs(folders) do
          if #folder.sounds > 0 then
            local info = UIDropDownMenu_CreateInfo()
            info.text = string.format("%s (%d)", folder.name, #folder.sounds)
            info.value = folder.name
            info.hasArrow = true
            info.notCheckable = true
            info.menuList = folder.name
            UIDropDownMenu_AddButton(info, level)
          end
        end
      elseif level == 2 then
        local targetFolder = menuList or UIDROPDOWNMENU_MENU_VALUE
        for _, folder in ipairs(folders) do
          if folder.name == targetFolder then
            for _, entry in ipairs(folder.sounds) do
              local info = UIDropDownMenu_CreateInfo()
              info.text = entry.label
              info.value = entry.key
              info.checked = (entry.key == current)
              info.func = function()
                if db then
                  db.alarmSound = entry.key
                end
                UIDropDownMenu_SetText(dropdown, ns.GetSoundDisplayText(entry.key))
                CloseDropDownMenus()
                ns.PlayAlarmSound(entry.key)
              end
              UIDropDownMenu_AddButton(info, level)
            end
            break
          end
        end
      end
    end)
    local db = ns.GetDB()
    UIDropDownMenu_SetText(dropdown, ns.GetSoundDisplayText(db and db.alarmSound))
  end

  local testBtn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  testBtn:SetSize(70, 22)
  testBtn:SetPoint("LEFT", dropdown, "RIGHT", -8, 2)
  testBtn:SetText("Test")
  testBtn:SetScript("OnClick", function()
    local db = ns.GetDB()
    ns.PlayAlarmSound(db and db.alarmSound)
  end)

  table.insert(refreshCallbacks, InitMenu)
  return dropdown
end

function ns.RefreshSettingsUI()
  for _, fn in ipairs(refreshCallbacks) do
    fn()
  end
end

function ns.OpenSettings()
  if Settings and Settings.OpenToCategory and ns.settingsCategory then
    Settings.OpenToCategory(ns.settingsCategory:GetID())
  elseif InterfaceOptionsFrame_OpenToCategory and panel then
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)
  end
end

function ns.BuildSettingsPanel()
  if panel then return end

  panel = CreateFrame("Frame", "LostInThoughtsAFKSettingsPanel", UIParent)
  panel.name = "LostInThoughtsAFK"

  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("LostInThoughtsAFK")

  local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
  subtitle:SetText("AFK & Logout countdown timers with repeating disconnect alarm and optional DumbListings integration.")

  local cbEnable = CreateCheckbox(
    panel, subtitle, -14,
    "Enable AFK & Logout Timer",
    "Tracks inactivity until AFK and until server disconnect.",
    function() local db = ns.GetDB(); return db and db.enabled end,
    function(v) ns.SetEnabled(v, true) end
  )

  local cbAlarm = CreateCheckbox(
    panel, cbEnable, -4,
    "Enable Disconnect Alarm (plays on Master channel)",
    "Plays a repeating warning sound before disconnect.",
    function() local db = ns.GetDB(); return db and db.alarmEnabled end,
    function(v) ns.SetAlarmEnabled(v) end
  )

  local cbDumb = CreateCheckbox(
    panel, cbAlarm, -4,
    "Automatically turn ON when DumbListings addon is installed and being actively used",
    "Turns the AFK timer ON when DumbListings is loaded and the Auction House is open, and turns it back OFF when closed if it was OFF beforehand.",
    function() local db = ns.GetDB(); return db and db.autoEnableDumbListings end,
    function(v) local db = ns.GetDB(); if db then db.autoEnableDumbListings = v end end
  )

  local dumbStatus = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  dumbStatus:SetPoint("TOPLEFT", cbDumb, "BOTTOMLEFT", 26, -2)
  table.insert(refreshCallbacks, function()
    if ns.IsDumbListingsActive() then
      dumbStatus:SetText("|cff00ff00DumbListings detected|r")
    else
      dumbStatus:SetText("|cff999999DumbListings not loaded (optional)|r")
    end
  end)

  local cbBar = CreateCheckbox(
    panel, dumbStatus, -10,
    "Show Timer Bar",
    "Displays the Blizzard-style AFK & Logout timer bar on screen.",
    function() local db = ns.GetDB(); return db and db.showTimerBar end,
    function(v) local db = ns.GetDB(); if db then db.showTimerBar = v; ns.UpdateTimerBar() end end
  )
  cbBar:ClearAllPoints()
  cbBar:SetPoint("TOPLEFT", cbDumb, "BOTTOMLEFT", 0, -20)

  local cbLock = CreateCheckbox(
    panel, cbBar, -4,
    "Lock Timer Bar Position",
    "Prevents dragging the timer bar.",
    function() local db = ns.GetDB(); return db and db.lockTimerBar end,
    function(v) local db = ns.GetDB(); if db then db.lockTimerBar = v end end
  )

  local resetPosBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  resetPosBtn:SetSize(110, 22)
  resetPosBtn:SetPoint("LEFT", cbLock.Text, "RIGHT", 16, 0)
  resetPosBtn:SetText("Reset Position")
  resetPosBtn:SetScript("OnClick", function()
    ns.ResetTimerBarPosition()
  end)

  local cbMinimap = CreateCheckbox(
    panel, cbLock, -4,
    "Show Minimap Icon",
    "Left-Click: Toggle Timer | Right-Click: Toggle Alarm | Middle-Click: Settings",
    function() local db = ns.GetDB(); return db and db.showMinimap end,
    function(v) local db = ns.GetDB(); if db then db.showMinimap = v; if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end end end
  )

  local slAfk = CreateSlider(
    panel, cbMinimap, -24,
    "Minutes until AFK", 1, 15, 1,
    function() local db = ns.GetDB(); return db and db.afkMinutes or 5 end,
    function(v) local db = ns.GetDB(); if db then db.afkMinutes = v end end,
    function(v) return v .. " min" end
  )

  local slLogout = CreateSlider(
    panel, slAfk, -28,
    "Minutes after AFK until Logout", 5, 45, 1,
    function() local db = ns.GetDB(); return db and db.logoutMinutes or 25 end,
    function(v) local db = ns.GetDB(); if db then db.logoutMinutes = v end end,
    function(v) return v .. " min" end
  )

  local slLead = CreateSlider(
    panel, slLogout, -28,
    "Alarm Warning Before Disconnect", 1, 10, 1,
    function() local db = ns.GetDB(); return db and db.alarmLeadMinutes or 3 end,
    function(v) local db = ns.GetDB(); if db then db.alarmLeadMinutes = v end end,
    function(v) return v .. " min" end
  )

  local slRepeat = CreateSlider(
    panel, slLead, -28,
    "Alarm Repeat Interval", 3, 60, 1,
    function() local db = ns.GetDB(); return db and db.alarmRepeatSeconds or 10 end,
    function(v) local db = ns.GetDB(); if db then db.alarmRepeatSeconds = v end end,
    function(v) return v .. " sec" end
  )

  CreateSoundDropdown(panel, slRepeat, -22)

  panel:SetScript("OnShow", function()
    ns.RefreshSettingsUI()
  end)

  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
    ns.settingsCategory = category
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  end

  SLASH_LOSTINTHOUGHTSAFK1 = "/litafk"
  SLASH_LOSTINTHOUGHTSAFK2 = "/lostinthoughtsafk"
  SlashCmdList["LOSTINTHOUGHTSAFK"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "toggle" then
      ns.ToggleEnabled(true)
    elseif cmd == "alarm" then
      ns.ToggleAlarm()
    elseif cmd == "reset" then
      ns.ResetActivity()
      ns.Print("AFK timer reset.")
    else
      ns.OpenSettings()
    end
  end
end
