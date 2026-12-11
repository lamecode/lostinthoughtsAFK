local addonName, ns = ...

local BUNDLED_PATH = "Interface\\AddOns\\LostInThoughtsAFK\\sounds\\"
local JUKEBOBBER_PATH = "Interface\\AddOns\\Jukebobber\\ExtraSounds\\"
local DUMBLISTINGS_PATH = "Interface\\AddOns\\DumbListings\\audio\\"

ns.DEFAULT_ALARM_SOUND = "LostInThoughtsAFK:warning_futuristic"

local BUNDLED_SOUNDS = {
  { key = "LostInThoughtsAFK:warning_futuristic", label = "Warning Futuristic", file = "warning_futuristic.ogg" },
  { key = "LostInThoughtsAFK:halt_futuristic",    label = "Halt Futuristic",    file = "halt_futuristic.ogg" },
  { key = "LostInThoughtsAFK:no_futuristic",      label = "No Futuristic",      file = "no_futuristic.ogg" },
  { key = "LostInThoughtsAFK:rising_futuristic",  label = "Rising Futuristic",  file = "rising_futuristic.ogg" },
}

local JUKEBOBBER_SOUNDS = {
  { label = "Alarm Futuristic",   file = "alarm_futuristic.ogg" },
  { label = "DL High Funk",       file = "DL_HighFunk.ogg" },
  { label = "Error Futuristic",   file = "error_futuristic.ogg" },
  { label = "FLS Alright 001",    file = "FLS_Alright001.ogg" },
  { label = "FLS Tomn 06",        file = "FLS_Tomn06.ogg" },
  { label = "Halt Futuristic",    file = "halt_futuristic.ogg" },
  { label = "JHO Breath",         file = "JHOBreath.ogg" },
  { label = "No Futuristic",      file = "no_futuristic.ogg" },
  { label = "Over Lower Tom 002", file = "OverLowerTom_002bogg.ogg" },
  { label = "RD Clap Long",       file = "RD_Clap_long.ogg" },
  { label = "RD Clap Short",      file = "RD_Clap_short.ogg" },
  { label = "RD Snare 10",        file = "RD_Snare_10.ogg" },
  { label = "RD Wood",            file = "RD_Wood.ogg" },
  { label = "Rising Futuristic",  file = "rising_futuristic.ogg" },
  { label = "VidF Ping 01",       file = "VidFPing_01.ogg" },
  { label = "VOC Activate",       file = "VOC_Activate.ogg" },
  { label = "VOC Go",             file = "VOC_Go.ogg" },
  { label = "Warning Futuristic", file = "warning_futuristic.ogg" },
}

local DUMBLISTINGS_SOUNDS = {
  { label = "FLS Alright 001",   file = "FLS_Alright001.ogg" },
  { label = "VOC Yeah So Easy",  file = "VOC_Yeah_So_Easy.ogg" },
}

local GAME_SOUNDKITS = {
  { key = "ALARM_CLOCK_WARNING_2", label = "Alarm Clock Warning 2" },
  { key = "AUCTION_WINDOW_CLOSE",  label = "Auction Window Close" },
  { key = "AUCTION_WINDOW_OPEN",   label = "Auction Window Open" },
  { key = "IG_MAINMENU_OPEN",      label = "Main Menu Open" },
  { key = "IG_PLAYER_INVITE",      label = "Player Invite" },
  { key = "IG_QUEST_FAILED",       label = "Quest Failed" },
  { key = "IG_QUEST_LIST_COMPLETE",label = "Quest Complete" },
  { key = "LEVELUP",               label = "Level Up" },
  { key = "LOOT_WINDOW_COIN_SOUND",label = "Coin Sound" },
  { key = "MAP_PING",              label = "Map Ping" },
  { key = "RAID_WARNING",          label = "Raid Warning" },
  { key = "READY_CHECK",           label = "Ready Check" },
  { key = "TELL_MESSAGE",          label = "Whisper / Tell" },
  { key = "TUTORIAL_POPUP",        label = "Tutorial Popup" },
  { key = "UI_BNET_TOAST",         label = "BNet Toast" },
  { key = "UI_EPICLOOT_TOAST",     label = "Epic Loot Toast" },
}

function ns.IsAddonLoadedCompat(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then
    return C_AddOns.IsAddOnLoaded(name)
  elseif IsAddOnLoaded then
    return IsAddOnLoaded(name)
  end
  return false
end

local function NormalizePath(path)
  if type(path) ~= "string" then return "" end
  return path:gsub("/", "\\"):lower()
end

local function ExtractFilename(path)
  local norm = NormalizePath(path)
  return norm:match("([^\\]+)$") or norm
end

local function InferAddonFolderFromPath(path)
  if type(path) ~= "string" then return nil end
  local norm = path:gsub("/", "\\")
  local addon = norm:match("[Ii]nterface\\[Aa]dd[Oo]ns\\([^\\]+)\\")
  return addon
end

local cachedFolders = nil
local cachedByKey = nil

function ns.RebuildSoundCatalog()
  local folders = {}
  local folderMap = {}
  local byKey = {}
  local seenPaths = {}
  local seenFiles = {}

  local function EnsureFolder(name)
    if not folderMap[name] then
      local f = { name = name, sounds = {} }
      folderMap[name] = f
      table.insert(folders, f)
    end
    return folderMap[name]
  end

  local function AddFileSound(folderName, key, label, path, dedupByFilename)
    local normPath = NormalizePath(path)
    local fileName = ExtractFilename(path)
    if normPath == "" or seenPaths[normPath] then
      return false
    end
    if dedupByFilename and fileName ~= "" and seenFiles[fileName] then
      return false
    end
    seenPaths[normPath] = true
    if fileName ~= "" then
      seenFiles[fileName] = true
    end
    local entry = {
      key = key,
      label = label,
      folder = folderName,
      path = path,
    }
    table.insert(EnsureFolder(folderName).sounds, entry)
    byKey[key] = entry
    return true
  end

  -- 1. Bundled sounds under LostInThoughtsAFK (always primary)
  for _, item in ipairs(BUNDLED_SOUNDS) do
    AddFileSound("LostInThoughtsAFK", item.key, item.label, BUNDLED_PATH .. item.file, true)
  end

  -- 2. Built-in Game Sounds (SOUNDKIT)
  if type(SOUNDKIT) == "table" then
    for _, item in ipairs(GAME_SOUNDKITS) do
      local kitId = SOUNDKIT[item.key]
      if kitId then
        local key = "GAME:" .. item.key
        local entry = {
          key = key,
          label = item.label,
          folder = "Game Sounds",
          soundKitID = kitId,
        }
        table.insert(EnsureFolder("Game Sounds").sounds, entry)
        byKey[key] = entry
      end
    end
  end

  -- 3. Jukebobber (only if loaded; deduplicate shared files like warning_futuristic.ogg)
  if ns.IsAddonLoadedCompat("Jukebobber") then
    for _, item in ipairs(JUKEBOBBER_SOUNDS) do
      local key = "Jukebobber:" .. item.file
      AddFileSound("Jukebobber", key, item.label, JUKEBOBBER_PATH .. item.file, true)
    end
  end

  -- 4. DumbListings (only if loaded; deduplicate shared files)
  if ns.IsAddonLoadedCompat("DumbListings") then
    for _, item in ipairs(DUMBLISTINGS_SOUNDS) do
      local key = "DumbListings:" .. item.file
      AddFileSound("DumbListings", key, item.label, DUMBLISTINGS_PATH .. item.file, true)
    end
  end

  -- 5. Other addons via LibSharedMedia-3.0
  local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
  if lsm and lsm.List and lsm.Fetch then
    local list = lsm:List("sound")
    if type(list) == "table" then
      for _, mediaName in ipairs(list) do
        local path = lsm:Fetch("sound", mediaName, true)
        if type(path) == "string" and path ~= "" then
          local sourceFolder = InferAddonFolderFromPath(path) or "SharedMedia"
          -- Avoid colliding with Jukebobber/LostInThoughtsAFK duplicates
          AddFileSound(sourceFolder, "LSM:" .. mediaName, mediaName, path, true)
        end
      end
    end
  end

  -- Sort folders: LostInThoughtsAFK first, Game Sounds second, then alphabetical
  table.sort(folders, function(a, b)
    if a.name == "LostInThoughtsAFK" then return true end
    if b.name == "LostInThoughtsAFK" then return false end
    if a.name == "Game Sounds" then return true end
    if b.name == "Game Sounds" then return false end
    return a.name:lower() < b.name:lower()
  end)

  for _, folder in ipairs(folders) do
    table.sort(folder.sounds, function(a, b)
      return a.label:lower() < b.label:lower()
    end)
  end

  cachedFolders = folders
  cachedByKey = byKey
end

function ns.GetSoundFolders()
  if not cachedFolders then
    ns.RebuildSoundCatalog()
  end
  return cachedFolders
end

function ns.GetSoundEntry(key)
  if not cachedByKey then
    ns.RebuildSoundCatalog()
  end
  if key and cachedByKey[key] then
    return cachedByKey[key]
  end
  return cachedByKey[ns.DEFAULT_ALARM_SOUND]
end

function ns.GetSoundDisplayText(key)
  local entry = ns.GetSoundEntry(key)
  if not entry then
    return "Warning Futuristic"
  end
  return string.format("%s (%s)", entry.label, entry.folder)
end

function ns.PlayAlarmSound(key)
  local entry = ns.GetSoundEntry(key)
  if not entry then
    PlaySoundFile(BUNDLED_PATH .. "warning_futuristic.ogg", "Master")
    return
  end
  if entry.soundKitID then
    PlaySound(entry.soundKitID, "Master")
  elseif entry.path then
    PlaySoundFile(entry.path, "Master")
  end
end
