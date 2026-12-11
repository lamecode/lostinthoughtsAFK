local addonName, ns = ...
LostInThoughtsAFK = ns
ns.addonName = addonName

local DEFAULTS = {
  enabled = true,
  alarmEnabled = true,
  autoEnableDumbListings = true,
  showTimerBar = true,
  lockTimerBar = false,
  showMinimap = true,
  minimapAngle = 215,
  afkMinutes = 5,
  logoutMinutes = 25,
  alarmLeadMinutes = 3,
  alarmRepeatSeconds = 10,
  alarmSound = ns.DEFAULT_ALARM_SOUND,
  barPoint = nil,
}

local db
local state = {
  lastActivityTime = GetTime(),
  isAfk = false,
  afkStartedAt = nil,
  afkRemaining = 300,
  afkTotal = 300,
  logoutRemaining = 1800,
  logoutTotal = 1500,
  alarmActive = false,
  lastAlarmPlayedAt = 0,
  isAuctionHouseOpen = false,
  wasEnabledBeforeAH = nil,
  ahHooked = false,
}

function ns.Print(...)
  print("|cff66ccff[LostInThoughtsAFK]|r", ...)
end

function ns.GetDB()
  return db
end

function ns.IsDumbListingsActive()
  return ns.IsAddonLoadedCompat("DumbListings")
end

local function NotifyUI()
  if ns.UpdateTimerBar then ns.UpdateTimerBar() end
  if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
  if ns.RefreshSettingsUI then ns.RefreshSettingsUI() end
end

function ns.ResetActivity()
  state.lastActivityTime = GetTime()
  state.isAfk = false
  state.afkStartedAt = nil
  state.alarmActive = false
  state.lastAlarmPlayedAt = 0
  if db then
    state.afkTotal = (db.afkMinutes or 5) * 60
    state.logoutTotal = (db.logoutMinutes or 25) * 60
    state.afkRemaining = state.afkTotal
    state.logoutRemaining = state.afkTotal + state.logoutTotal
  end
  if ns.UpdateTimerBar then ns.UpdateTimerBar() end
end

function ns.SetEnabled(val, isManual)
  if not db then return end
  local nextVal = not not val
  if isManual then
    -- Clear auto-restore state if user manually toggles while AH is open
    state.wasEnabledBeforeAH = nil
  end
  if db.enabled ~= nextVal then
    db.enabled = nextVal
    if db.enabled then
      ns.ResetActivity()
    else
      state.alarmActive = false
    end
  end
  NotifyUI()
end

function ns.ToggleEnabled(isManual)
  if not db then return end
  ns.SetEnabled(not db.enabled, isManual)
  ns.Print("AFK Timer:", db.enabled and "|cff00ff00ON|r" or "|cffff4444OFF|r")
end

function ns.SetAlarmEnabled(val)
  if not db then return end
  db.alarmEnabled = not not val
  if not db.alarmEnabled then
    state.alarmActive = false
  end
  NotifyUI()
end

function ns.ToggleAlarm()
  if not db then return end
  ns.SetAlarmEnabled(not db.alarmEnabled)
  ns.Print("Disconnect Alarm:", db.alarmEnabled and "|cff00ff00ON|r" or "|cffff4444OFF|r")
end

function ns.GetTimerState()
  return {
    enabled = db and db.enabled or false,
    alarmEnabled = db and db.alarmEnabled or false,
    isAfk = state.isAfk,
    afkRemaining = state.afkRemaining,
    afkTotal = state.afkTotal,
    logoutRemaining = state.logoutRemaining,
    logoutTotal = state.logoutTotal,
    alarmActive = state.alarmActive,
    isAuctionHouseOpen = state.isAuctionHouseOpen,
    dumbListingsLoaded = ns.IsDumbListingsActive(),
  }
end

local function HookAuctionHouseFrame()
  if state.ahHooked then return end
  if AuctionHouseFrame and AuctionHouseFrame.HookScript then
    state.ahHooked = true
    AuctionHouseFrame:HookScript("OnMouseDown", function()
      ns.ResetActivity()
    end)
  end
end

local function OnAuctionHouseShow()
  state.isAuctionHouseOpen = true
  ns.ResetActivity()
  HookAuctionHouseFrame()

  if db and db.autoEnableDumbListings and ns.IsDumbListingsActive() then
    state.wasEnabledBeforeAH = db.enabled
    if not db.enabled then
      ns.SetEnabled(true, false)
      ns.Print("Auto-enabled AFK Timer (DumbListings + Auction House open).")
    end
  end
end

local function OnAuctionHouseClosed()
  state.isAuctionHouseOpen = false
  if db and db.autoEnableDumbListings and ns.IsDumbListingsActive() then
    if state.wasEnabledBeforeAH == false then
      ns.SetEnabled(false, false)
      ns.Print("Auto-disabled AFK Timer (Auction House closed).")
    end
  end
  state.wasEnabledBeforeAH = nil
end

local function Tick()
  if not db then return end

  state.afkTotal = (db.afkMinutes or 5) * 60
  state.logoutTotal = (db.logoutMinutes or 25) * 60

  if not db.enabled then
    state.alarmActive = false
    if ns.UpdateTimerBar then ns.UpdateTimerBar() end
    return
  end

  local speed = GetUnitSpeed and GetUnitSpeed("player") or 0
  if speed > 0 then
    ns.ResetActivity()
    return
  end

  local now = GetTime()

  if not state.isAfk then
    local elapsed = now - state.lastActivityTime
    state.afkRemaining = math.max(0, state.afkTotal - elapsed)
    state.logoutRemaining = state.afkRemaining + state.logoutTotal

    if state.afkRemaining <= 0 then
      state.isAfk = true
      state.afkStartedAt = now
    end
  end

  if state.isAfk then
    state.afkRemaining = 0
    local afkElapsed = now - (state.afkStartedAt or now)
    state.logoutRemaining = math.max(0, state.logoutTotal - afkElapsed)
  end

  local leadSeconds = (db.alarmLeadMinutes or 3) * 60
  local repeatSeconds = db.alarmRepeatSeconds or 10

  if db.alarmEnabled and state.logoutRemaining <= leadSeconds and state.logoutRemaining > 0 then
    if not state.alarmActive or (now - state.lastAlarmPlayedAt) >= repeatSeconds then
      state.alarmActive = true
      state.lastAlarmPlayedAt = now
      ns.PlayAlarmSound(db.alarmSound)
      if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
    end
  else
    if state.alarmActive then
      state.alarmActive = false
      if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
    end
  end

  if ns.UpdateTimerBar then ns.UpdateTimerBar() end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_STARTED_MOVING")
eventFrame:RegisterEvent("PLAYER_STOPPED_MOVING")
eventFrame:RegisterEvent("PLAYER_FLAGS_CHANGED")
eventFrame:RegisterEvent("UNIT_SPELLCAST_START")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("LOOT_OPENED")
eventFrame:RegisterEvent("MERCHANT_SHOW")
eventFrame:RegisterEvent("MAIL_SHOW")
eventFrame:RegisterEvent("BANKFRAME_OPENED")
eventFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
eventFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
eventFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
eventFrame:RegisterEvent("OWNED_AUCTIONS_UPDATED")
eventFrame:RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED")

local hooksInstalled = false
local function InstallSafeHooks()
  if hooksInstalled then return end
  hooksInstalled = true

  if WorldFrame and WorldFrame.HookScript then
    WorldFrame:HookScript("OnMouseDown", function()
      ns.ResetActivity()
    end)
  end

  if type(ChatEdit_SendText) == "function" then
    hooksecurefunc("ChatEdit_SendText", function()
      ns.ResetActivity()
    end)
  end
end

local tickAccum = 0
eventFrame:SetScript("OnUpdate", function(_, elapsed)
  tickAccum = tickAccum + elapsed
  if tickAccum >= 0.25 then
    tickAccum = 0
    Tick()
  end
end)

eventFrame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == addonName then
      if type(LostInThoughtsAFKDB) ~= "table" then
        LostInThoughtsAFKDB = {}
      end
      db = LostInThoughtsAFKDB
      for k, v in pairs(DEFAULTS) do
        if db[k] == nil then
          db[k] = v
        end
      end
      ns.RebuildSoundCatalog()
      ns.ResetActivity()
      if ns.BuildTimerBar then ns.BuildTimerBar() end
      if ns.BuildSettingsPanel then ns.BuildSettingsPanel() end
      if ns.BuildMinimapButton then ns.BuildMinimapButton() end
      NotifyUI()
    elseif arg1 == "Jukebobber" or arg1 == "DumbListings" then
      ns.RebuildSoundCatalog()
      if ns.RefreshSettingsUI then ns.RefreshSettingsUI() end
    end
  elseif event == "PLAYER_LOGIN" then
    ns.RebuildSoundCatalog()
    InstallSafeHooks()
    if UnitIsAFK and UnitIsAFK("player") then
      state.isAfk = true
      state.afkStartedAt = GetTime()
    else
      ns.ResetActivity()
    end
    NotifyUI()
  elseif event == "PLAYER_FLAGS_CHANGED" then
    if arg1 == "player" then
      if UnitIsAFK and UnitIsAFK("player") then
        if not state.isAfk then
          state.isAfk = true
          state.afkStartedAt = GetTime()
        end
      else
        if state.isAfk then
          ns.ResetActivity()
        end
      end
    end
  elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_SUCCEEDED" then
    if arg1 == "player" then
      ns.ResetActivity()
    end
  elseif event == "AUCTION_HOUSE_SHOW" then
    OnAuctionHouseShow()
  elseif event == "AUCTION_HOUSE_CLOSED" then
    OnAuctionHouseClosed()
  else
    ns.ResetActivity()
  end
end)
