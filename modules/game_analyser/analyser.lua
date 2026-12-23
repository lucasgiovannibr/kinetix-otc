analyserMiniWindow = nil
analyserButton = nil
-- window that asks for a target or for the value of the Drop Tracker (openAnalyserValueWindow)
valueWindow = nil

openedWindows = {}
cancelNextRelease = nil

-- height of the Analytics Selector (analyser.otui): the content of AnalyticsSelectorWidget.qml never scrolls
SELECTOR_HEIGHT = 229

local analyserWindows = {
  huntingButton = 'styles/hunting',
  lootButton = 'styles/loot',
  supplyButton = 'styles/supply',
  impactButton = 'styles/impact',
  damageButton = 'styles/input',
  xpButton = 'styles/xp',
  dropButton = 'styles/droptracker',
  partyButton = 'styles/partyhunt',
  bossButton = 'styles/boss'
}

-- Utility function to get combat name from effect ID
function getCombatName(effectId)
  if not effectId then
    return "Unknown"
  end
  
  -- Use the clientCombat table from player.lua
  if clientCombat and clientCombat[effectId] then
    return clientCombat[effectId].id or "Unknown"
  end
  
  -- Fallback names if clientCombat is not available
  local combatNames = {
    [0] = "Physical",
    [1] = "Fire", 
    [2] = "Earth",
    [3] = "Energy",
    [4] = "Ice",
    [5] = "Holy",
    [6] = "Death",
    [7] = "Healing",
    [8] = "Drown",
    [9] = "Lifedrain",
    [10] = "Manadrain"
  }
  
  return combatNames[effectId] or "Unknown"
end

-- customButtonContainerData of the analysers: the button that opens the menu, with its tooltip
function setupAnalyserHeader(window, tooltip, onMenu)
  window:setHeaderButtons({ 'lockButton', 'contextMenuButton' })
  local button = window:getChildById('contextMenuButton')
  button:setTooltip(tooltip)
  button.onClick = function(widget, mousePos)
    return onMenu(mousePos or g_window.getMousePosition())
  end
end

function closeAnalyserValueWindow()
  if valueWindow and not valueWindow:isDestroyed() then
    valueWindow:destroy()
  end
  valueWindow = nil
end

-- GenericEnterTextDialog.qml with intOnly: up to 9 digits; an empty field counts as 0
function openAnalyserValueWindow(title, description, value, onAccept)
  closeAnalyserValueWindow()
  valueWindow = displayInputBox(title, description, function(text)
    valueWindow = nil
    onAccept(tonumber(text) or 0)
  end, function() valueWindow = nil end, string.format('%d', tonumber(value) or 0), 9)
  valueWindow.lineEdit:setValidCharacters('0123456789')
  return valueWindow
end

-- objects
function init()

  analyserButton = modules.game_mainpanel.addToggleButton('analyzerButton', 
                                                            tr('Open analytics selector window'),
                                                            '/images/options/analyzers',
                                                            toggle)

  analyserButton:setOn(false)
    
  analyserMiniWindow = g_ui.loadUI('analyser')
  analyserMiniWindow:disableResize()
  analyserMiniWindow:close(true)
  analyserMiniWindow:setup()

  -- Hide buttons we don't want in the main analyser selector window
  local toggleFilterButton = analyserMiniWindow:recursiveGetChildById('toggleFilterButton')
  if toggleFilterButton then
    toggleFilterButton:setVisible(false)
  end
  
  local newWindowButton = analyserMiniWindow:recursiveGetChildById('newWindowButton')
  if newWindowButton then
    newWindowButton:setVisible(false)
  end

  -- Position contextMenuButton where toggleFilterButton was (to the left of minimize button)
  local contextMenuButton = analyserMiniWindow:recursiveGetChildById('contextMenuButton')
  local minimizeButton = analyserMiniWindow:recursiveGetChildById('minimizeButton')
  
  if contextMenuButton and minimizeButton then
    contextMenuButton:setVisible(true)
    contextMenuButton:breakAnchors()
    contextMenuButton:addAnchor(AnchorTop, minimizeButton:getId(), AnchorTop)
    contextMenuButton:addAnchor(AnchorRight, minimizeButton:getId(), AnchorLeft)
    contextMenuButton:setMarginRight(7)  -- Same margin as toggleFilterButton had
    contextMenuButton:setMarginTop(0)
  end

  -- Position lockButton to the left of contextMenuButton
  local lockButton = analyserMiniWindow:recursiveGetChildById('lockButton')
  
  if lockButton and contextMenuButton then
    lockButton:setVisible(true)
    lockButton:breakAnchors()
    lockButton:addAnchor(AnchorTop, contextMenuButton:getId(), AnchorTop)
    lockButton:addAnchor(AnchorRight, contextMenuButton:getId(), AnchorLeft)
    lockButton:setMarginRight(2)  -- Same margin as in miniwindow style
    lockButton:setMarginTop(0)
  end

  huntingButton = analyserMiniWindow:recursiveGetChildById("huntingButton")
  lootButton = analyserMiniWindow:recursiveGetChildById("lootButton")
  supplyButton = analyserMiniWindow:recursiveGetChildById("supplyButton")
  impactButton = analyserMiniWindow:recursiveGetChildById("impactButton")
  damageButton = analyserMiniWindow:recursiveGetChildById("damageButton")
  xpButton = analyserMiniWindow:recursiveGetChildById("xpButton")
  dropButton = analyserMiniWindow:recursiveGetChildById("dropButton")
  partyButton = analyserMiniWindow:recursiveGetChildById("partyButton")
  bossButton = analyserMiniWindow:recursiveGetChildById("bossButton")

  for id, style in pairs(analyserWindows) do
    openedWindows[id] = g_ui.loadUI(style)
    if openedWindows[id] then
      openedWindows[id]:setup()
      openedWindows[id].closeButton.onClick = function() toggleAnalysers(id) end
      openedWindows[id]:close(true)
      local scrollbar = openedWindows[id]:getChildById('miniwindowScrollBar')
      scrollbar:mergeStyle({ ['$!on'] = { }})
    end
  end

  HuntingAnalyser:create()
  HuntingAnalyser:updateWindow()

  LootAnalyser:create()
  LootAnalyser:updateWindow()

  SupplyAnalyser:create()
  SupplyAnalyser:updateWindow()

  ImpactAnalyser:create()
  ImpactAnalyser:updateWindow()

  InputAnalyser:create()
  InputAnalyser:updateWindow()

  XPAnalyser:create()
  XPAnalyser:updateWindow()

  DropTrackerAnalyser:create()
  DropTrackerAnalyser:updateWindow()

  PartyHuntAnalyser:create()
  PartyHuntAnalyser:updateWindow()

  BossCooldown:create()
  BossCooldown:updateWindow()

  connect(g_game, {
    onGameStart = onlineAnalyser,
    onGameEnd = offlineAnalyser,
    onSupplyTracker = onSupplyTracker,
    onLootStats = onLootStats,
    onImpactTracker = onImpactTracker,
    onKillTracker = onKillTracker,
    onPartyAnalyzer = onPartyAnalyzer,
    onBossCooldown = onBossCooldown,
    onUpdateExperience = onUpdateExperience,
  })

  connect(LocalPlayer, {
    onExperienceChange = onExperienceChange,
    onLevelChange = onLevelChange,
    onPartyMembersChange = onPartyMembersChange,
    onPremiumChange = onPremiumChange
  })

  connect(Creature, {
      onShieldChange = onShieldChange,
  })
  updatePremiumState()

  -- client.exe 15.40: game action PartyHuntAnalyserWidget ("Windows: Show/hide party hunt analyser"), no key
  Keybind.new("Windows", "Show/hide party hunt analyser", "", "")
  Keybind.bind("Windows", "Show/hide party hunt analyser", {
    { type = KEY_DOWN, callback = function() togglePartyHuntAnalyser() end }
  })

  -- module loaded again in game (language change)
  if g_game.isOnline() then
    onlineAnalyser()
  end
end

-- buttonId: the button of the widget in the Analytics Selector
function toggleAnalyserWidget(buttonId)
  if not g_game.isOnline() or not openedWindows[buttonId] then
    return false
  end
  toggleAnalysers(buttonId)
  return true
end

function togglePartyHuntAnalyser()
  return toggleAnalyserWidget('partyButton')
end

function terminate()
  if g_game.isOnline() then
    offlineAnalyser()
  end
  Keybind.delete("Windows", "Show/hide party hunt analyser")
  if analyserButton then
    analyserButton:destroy()
    analyserButton = nil
  end

  if analyserMiniWindow then
    analyserMiniWindow:destroy()
    analyserMiniWindow = nil
  end

  for _, w in pairs(openedWindows) do
    w:destroy()
  end
  openedWindows = {}

  closeAnalyserValueWindow()

  disconnect(g_game, {
    onGameStart = onlineAnalyser,
    onGameEnd = offlineAnalyser,
    onSupplyTracker = onSupplyTracker,
    onLootStats = onLootStats,
    onImpactTracker = onImpactTracker,
    onKillTracker = onKillTracker,
    onPartyAnalyzer = onPartyAnalyzer,
    onBossCooldown = onBossCooldown,
    onUpdateExperience = onUpdateExperience,
  })
  disconnect(LocalPlayer, {
    onExperienceChange = onExperienceChange,
    onLevelChange = onLevelChange,
    onPartyMembersChange = onPartyMembersChange,
    onPremiumChange = onPremiumChange
  })

  disconnect(Creature, {
      onShieldChange = onShieldChange,
  })

  stopAnalyserEvents()
end

-- timers of the analysers run only while online (started again by startNewSession)
function stopAnalyserEvents()
  ControllerAnalyser:stopEvent()
  if PartyHuntAnalyser.event then
    PartyHuntAnalyser.event:cancel()
    PartyHuntAnalyser.event = nil
  end
end

function startNewSession(login)
  -- Hunting
  HuntingAnalyser:reset()
  if login then
    HuntingAnalyser:loadConfigJson()
  end
  HuntingAnalyser:updateWindow(true)

  -- Loot
  LootAnalyser:reset()
  LootAnalyser:updateWindow(true, true)

  -- Supply
  SupplyAnalyser:reset()
  SupplyAnalyser:updateWindow(true, true)

  ImpactAnalyser:reset()
  if login then
    ImpactAnalyser:loadConfigJson()
  end
  ImpactAnalyser:updateWindow(true)

  InputAnalyser:reset()
  if login then
    InputAnalyser:loadConfigJson()
  end
  InputAnalyser:updateWindow(true)

  XPAnalyser:reset()
  if login then
    XPAnalyser:loadConfigJson()
  end
  XPAnalyser:updateWindow(true)

  DropTrackerAnalyser:reset(login)
  if login then
    DropTrackerAnalyser:loadConfigJson()
  end
  DropTrackerAnalyser:updateWindow(true)

  PartyHuntAnalyser:reset()
  PartyHuntAnalyser:updateWindow(true, true)
  PartyHuntAnalyser:startEvent()

  ControllerAnalyser:startEvent()
end

-- AnalyticsSelectorWidget.qml: without Premium the Hunting Session Analyser button is blue, without text, with the
-- image cyclopedia-hunting-session-premium and the tooltip cyclopedia_hunting_analyser_premium_only
-- offline there is no account to check: the normal button stays
function hasHuntingAnalyserAccess()
  local player = g_game.getLocalPlayer()
  if not g_game.isOnline() or not player then
    return true
  end
  return player:isPremium()
end

-- the gauges and the graphs per hour (and DPS/HPS) are Premium features: without it the entry says so, stays unmarked
-- and opens the Store
function addPremiumCheckBox(menu, text, checked, callback)
  if hasHuntingAnalyserAccess() then
    return menu:addCheckBox(text, checked, callback)
  end
  return menu:addCheckBox(text, false, function()
    if modules.game_store then
      modules.game_store.openCategoryLink(StoreCategoryLink.PremiumTime)
    end
  end, tr('(Premium feature)'), 'TibiaContextMenuPremium')
end

-- what the player chose stays saved; it is only shown with Premium
local function refreshPremiumWidgets()
  if not (ImpactAnalyser and ImpactAnalyser.window and LootAnalyser.window and SupplyAnalyser.window and XPAnalyser.window) then
    return
  end
  ImpactAnalyser:setDPSGauge(ImpactAnalyser.gaugeDPSVisible)
  ImpactAnalyser:setDPSGraph(ImpactAnalyser.graphDPSVisible)
  ImpactAnalyser:setHPSGauge(ImpactAnalyser.gaugeHPSVisible)
  ImpactAnalyser:setHPSGraph(ImpactAnalyser.graphHPSVisible, true)
  LootAnalyser:setLootPerHourGauge(LootAnalyser.gaugeVisible)
  LootAnalyser:setLootPerHourGraph(LootAnalyser.graphVisible)
  SupplyAnalyser:setSupplyPerHourGauge(SupplyAnalyser.gaugeVisible)
  SupplyAnalyser:setSupplyPerHourGraph(SupplyAnalyser.graphVisible)
  XPAnalyser:setGaugeVisible(XPAnalyser.gaugeVisible)
  XPAnalyser:setGraphVisible(XPAnalyser.graphVisible)
end

-- premium: optional, for the offline tests; nil reads the local player
function updatePremiumState(premium)
  if not analyserMiniWindow then
    return
  end
  if premium == nil then
    premium = hasHuntingAnalyserAccess()
    refreshPremiumWidgets()
  end
  local premiumButton = analyserMiniWindow:recursiveGetChildById('huntingPremiumButton')
  local button = analyserMiniWindow:recursiveGetChildById('huntingButton')
  if button then
    button:setVisible(premium)
  end
  if premiumButton then
    premiumButton:setVisible(not premium)
  end
end

-- the Hunting Session Analyser left open waits for the Premium Time, which comes after the game start
local reopenHunting = false

function onPremiumChange(localPlayer, premium)
  updatePremiumState()
  if reopenHunting and hasHuntingAnalyserAccess() then
    reopenHunting = false
    openedWindows['huntingButton']:open(true)
    refreshOpenedAnalyser('huntingButton')
  end
end

-- buttons and layout of an analyser after its window was shown or hidden
function refreshOpenedAnalyser(buttonId)
  local widget = openedWindows[buttonId]
  local open = widget:isExplicitlyVisible()
  widget.isOpen = open
  analyserMiniWindow:recursiveGetChildById(buttonId):setOn(open)
  if not open then
    return
  end
  if buttonId == 'impactButton' then
    ImpactAnalyser:checkAnchos()
  elseif buttonId == 'damageButton' then
    InputAnalyser:checkAnchos()
  elseif buttonId == 'xpButton' then
    XPAnalyser:checkAnchos()
    XPAnalyser:forceUpdateUI()
  elseif buttonId == 'bossButton' then
    toggleBossCDFocus(false)
  end
end

-- place, size and state of the selector and of each analyser saved for the character
function restoreAnalysers()
  analyserMiniWindow:setupOnStart()
  analyserMiniWindow.isOpen = analyserMiniWindow:isExplicitlyVisible()
  analyserButton:setOn(analyserMiniWindow.isOpen)
  reopenHunting = false
  for id, widget in pairs(openedWindows) do
    widget:setupOnStart()
    if id == 'huntingButton' and widget:isExplicitlyVisible() and not hasHuntingAnalyserAccess() then
      reopenHunting = true
      widget:close(true)
    end
    refreshOpenedAnalyser(id)
  end
end

function onlineAnalyser()
  local benchmark = g_clock.millis()
  restoreAnalysers()
  startNewSession(true)
  updatePremiumState()

  loadGainAndWastConfigJson()
end

function offlineAnalyser()
  -- Only save if we have a valid player and can still write to filesystem
  local player = g_game.getLocalPlayer()
  if player then
    -- Ensure the characterdata directory exists before saving anything
    local characterDir = "/characterdata/" .. player:getId()
    pcall(function() g_resources.makeDir("/characterdata") end)
    pcall(function() g_resources.makeDir(characterDir) end)
    
    -- Use pcall to safely attempt saves, catching any filesystem errors
    pcall(function() HuntingAnalyser:saveConfigJson() end)
    pcall(function() ImpactAnalyser:saveConfigJson() end)
    pcall(function() InputAnalyser:saveConfigJson() end)
    pcall(function() XPAnalyser:saveConfigJson() end)
    pcall(function() DropTrackerAnalyser:saveConfigJson() end)
    pcall(function() saveGainAndWastConfigJson() end)
  end
  BossCooldown.cooldown = {}
  stopAnalyserEvents()
end

function toggle()
  if analyserMiniWindow:isVisible() then
    analyserMiniWindow:close()
    analyserButton:setOn(false)
    analyserMiniWindow.isOpen = false
  else
    if not analyserMiniWindow:getParent() then
      local panel = modules.game_interface.findContentPanelAvailable(analyserMiniWindow, analyserMiniWindow:getMinimumHeight())
      if not panel then
        return
      end
      panel:addChild(analyserMiniWindow)
    end
    analyserMiniWindow:open()
    analyserMiniWindow.isOpen = true
    analyserButton:setOn(true)
  end
end

function hide()
  analyserMiniWindow:close()
  analyserMiniWindow.isOpen = false
  analyserButton:setOn(false)
end

function onOpen()
  if not analyserMiniWindow:isOn() then
    analyserMiniWindow:setHeight(SELECTOR_HEIGHT)
  end
  analyserMiniWindow.isOpen = true
end

function show()
  analyserMiniWindow:open()
  analyserMiniWindow.isOpen = true
  analyserButton:setOn(true)
end

function toggleAnalysers(buttonId)
  local buttonWidget = analyserMiniWindow:recursiveGetChildById(buttonId)
  local widget = openedWindows[buttonId]
  if not widget then
    return
  end
  -- the Hunting Session Analyser only opens with Premium (cyclopedia_hunting_analyser_premium_only); closing is free
  if buttonId == 'huntingButton' and not widget:isVisible() and not analyserMiniWindow:recursiveGetChildById('huntingButton'):isExplicitlyVisible() then
    return
  end

  if widget:isVisible() then
    widget:close()
    widget.isOpen = false
    buttonWidget:setOn(false)
    if buttonId == 'bossButton' then
      toggleBossCDFocus(false)
    end
  else
    widget.isOpen = true
    widget:open()

    if buttonId == 'impactButton' then
      ImpactAnalyser:checkAnchos()
    elseif buttonId == 'damageButton' then
      InputAnalyser:checkAnchos()
    elseif buttonId == 'xpButton' then
      XPAnalyser:checkAnchos()
      XPAnalyser:forceUpdateUI()  -- Update UI with any accumulated XP data
    elseif buttonId == 'bossButton' then
      toggleBossCDFocus(false)
      widget:focus()
    elseif buttonId == 'xpAnalyser' then
      XPAnalyser:checkAnchos()
      XPAnalyser:forceUpdateUI()  -- Update UI with any accumulated XP data
    end

    -- Properly assign widget to a panel if it doesn't have a parent
    if not widget:getParent() then
      local panel = modules.game_interface.findContentPanelAvailable(widget, widget:getMinimumHeight())
      if not panel then
        return
      end
      panel:addChild(widget)
    end
    
    widget:getParent():moveChildToIndex(widget, #widget:getParent():getChildren())
    buttonWidget:setOn(true)
  end
end

-- the total experience only starts the session and keeps the last value; the gains come from 0xAF
-- (onUpdateExperience), so nothing is counted twice
function onExperienceChange(localPlayer, value)
  HuntingAnalyser:setupStartExp(value)
  XPAnalyser:setupStartExp(value)
  XPAnalyser.lastExp = value
  HuntingAnalyser.lastExp = value
end

-- 0xAF XPCHANGED, 15.40 (client.exe): s64 raw experience (before the bonuses, "Raw XP Gain") and s64 final
-- experience ("XP Gain") of each change; a loss comes as a negative final value
function onUpdateExperience(rawExp, exp)
  rawExp, exp = tonumber(rawExp) or 0, tonumber(exp) or 0
  if rawExp == 0 and exp == 0 then
    return
  end
  local player = g_game.getLocalPlayer()
  if player then
    HuntingAnalyser:setupStartExp(player:getExperience())
    XPAnalyser:setupStartExp(player:getExperience())
  end
  if rawExp ~= 0 then
    HuntingAnalyser:addRawXPGain(rawExp)
    XPAnalyser:addRawXPGain(rawExp)
  end
  if exp ~= 0 then
    HuntingAnalyser:addXpGain(exp)
    XPAnalyser:addXpGain(exp)
  end
end

function onLootStats(item, name)
  HuntingAnalyser:addLootedItems(item, name)
  LootAnalyser:addLootedItems(item, name)
end

function onSupplyTracker(itemId)
  HuntingAnalyser:addSuppliesItems(itemId)
  SupplyAnalyser:addSuppliesItems(itemId)
end

-- elemental (damage dealt only): the part of the hit that is not physical, with its element in "effect"
function onImpactTracker(analyzerType, amount, effect, target, elemental)
  if analyzerType == ANALYZER_HEAL then
    HuntingAnalyser:addHealing(amount)
    ImpactAnalyser:addHealing(amount)
  elseif analyzerType == ANALYZER_DAMAGE_DEALT then
    HuntingAnalyser:addDealDamage(amount + (elemental or 0))
    ImpactAnalyser:addDealDamage(amount, elemental or 0, effect)
  elseif analyzerType == ANALYZER_DAMAGE_RECEIVED then
    InputAnalyser:addInputDamage(amount, effect, target)
  end
end

function onKillTracker(monsterName, monsterOutfit, dropItems)
  HuntingAnalyser:addMonsterKilled(monsterName)
  DropTrackerAnalyser:checkMonsterKilled(monsterName, monsterOutfit, dropItems)
end


-- Loot and Wast file
function loadGainAndWastConfigJson()
  local config = {
    gainGaugeTarget = 0,
    gainGaugeVisible = true,
    gainGraphVisible = true,
    wasteGaugeTarget = 0,
    wasteGaugeVisible = true,
    wasteGraphVisible = true,
  }

  if not g_game.isOnline() then return end
  
  local player = g_game.getLocalPlayer()
  if not player then return end

  local file = "/characterdata/" .. player:getId() .. "/gainandwaste.json"
  if g_resources.fileExists(file) then
    local status, result = pcall(function()
      return json.decode(g_resources.readFileContents(file))
    end)

    if not status then
      return g_logger.error("Error while reading characterdata file. Details: " .. result)
    end

    config = result
  end

  LootAnalyser:setLootPerHourGauge(config.gainGaugeVisible)
  LootAnalyser:setLootPerHourGraph(config.gainGraphVisible)
  LootAnalyser:setTarget(config.gainGaugeTarget)

  SupplyAnalyser:setSupplyPerHourGauge(config.wasteGaugeVisible)
  SupplyAnalyser:setSupplyPerHourGraph(config.wasteGraphVisible)
  SupplyAnalyser:setTarget(config.wasteGaugeTarget)
end

function saveGainAndWastConfigJson()
  if not g_game.isOnline() then return end
  
  local player = g_game.getLocalPlayer()
  if not player then return end
  
  -- Ensure the characterdata directory exists
  local characterDir = "/characterdata/" .. player:getId()
  pcall(function() g_resources.makeDir("/characterdata") end)
  pcall(function() g_resources.makeDir(characterDir) end)
  
  local config = {
    gainGaugeTarget = LootAnalyser:getTarget(),
    gainGaugeVisible = LootAnalyser:gaugeIsVisible(),
    gainGraphVisible = LootAnalyser:graphIsVisible(),
    wasteGaugeTarget = SupplyAnalyser:getTarget(),
    wasteGaugeVisible = SupplyAnalyser:gaugeIsVisible(),
    wasteGraphVisible = SupplyAnalyser:graphIsVisible(),
  }

  local file = "/characterdata/" .. player:getId() .. "/gainandwaste.json"
  local status, result = pcall(function() return json.encode(config, 2) end)
  if not status then
    return g_logger.error("Error while saving profile Analyzer data. Data won't be saved. Details: " .. result)
  end

  if result:len() > 100 * 1024 * 1024 then
    return g_logger.error("Something went wrong, file is above 100MB, won't be saved")
  end
  
  -- Safely attempt to write the file, ignoring errors during logout
  local writeStatus, writeError = pcall(function()
    return g_resources.writeFileContents(file, result)
  end)
  
  if not writeStatus then
    -- Log the error but don't spam the console during normal logout
    g_logger.debug("Could not save GainAndWaste config during logout: " .. tostring(writeError))
  end
end

function onLevelChange(localPlayer, value, percent)
  -- See game_skills/skills.lua onLevelChange: the callback passes the level percent raw
  -- (centipercent with GameLevelPercentU16, protocol >= 1520). Normalize it with
  -- getLevelPercent() or the analyser bar renders full.
  if not localPlayer then
    return
  end
  XPAnalyser:setupLevel(value, localPlayer:getLevelPercent())
end

function managerDropTracker(itemId, checked)
  DropTrackerAnalyser:managerDropItem(itemId, checked)
end

function isInDropTracker(itemId)
  return DropTrackerAnalyser:isInDropTracker(itemId)
end

function onPartyAnalyzer(startTime, leaderID, lootType, membersData, membersName)
  PartyHuntAnalyser:onPartyAnalyzer(startTime, leaderID, lootType, membersData, membersName)
end

function onPartyMembersChange(self, members)
  PartyHuntAnalyser.onPartyMembersChange(self, members)
end

function onBossCooldown(cooldown)
  BossCooldown:setupCooldown(cooldown)
end

function onCloseMiniWindow(self)
  self.isOpen = false
end

function onPlayerLoad()

end

function onPlayerUnload()

end

function moveAnalyser(panel, height, minimzed)
  analyserMiniWindow:setParent(panel)
  analyserMiniWindow:open()

  if minimzed then
    analyserMiniWindow:setHeight(height)
    analyserMiniWindow:minimize()
  else
    if height < SELECTOR_HEIGHT then
      height = SELECTOR_HEIGHT
    end

    analyserMiniWindow:maximize()
    analyserMiniWindow:setHeight(height)
  end

  return analyserMiniWindow
end

function moveChildAnalyser(type, panel, height, minimzed)
  local window = {
    ['bossCooldowns'] = 'bossButton',
    ['damageInputAnalyser'] = 'damageButton',
    ['lootTracker'] = 'dropButton',
    ['huntingSessionAnalyser'] = 'huntingButton',
    ['impactAnalyser'] = 'impactButton',
    ['lootAnalyser'] = 'lootButton',
    ['partyHuntAnalyser'] = 'partyButton',
    ['wasteAnalyser'] = 'supplyButton',
    ['xpAnalyser'] = 'xpButton'
  }

  local widget = openedWindows[window[type]]
  if widget then
    widget:setParent(panel)
    widget:open()

    if minimzed then
      widget:setHeight(height)
      widget:minimize()
    else
      widget:maximize()
      widget:setHeight(height)
    end

    if type == 'xpAnalyser' then
      XPAnalyser:checkAnchos()
    end

    -- check
    local buttonWidget = analyserMiniWindow:recursiveGetChildById(window[type])
    if buttonWidget then
      buttonWidget:setOn(true)
    end
  end

  return widget
end
