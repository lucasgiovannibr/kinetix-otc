Cyclopedia = {}

trackerButton = nil
trackerMiniWindow = nil
trackerButtonBosstiary = nil
trackerMiniWindowBosstiary = nil
contentContainer = nil

local buttonSelection = nil
local items = nil
local bestiary = nil
local charms = nil
local map = nil
local houses = nil
local character = nil
local CyclopediaButton = nil
local bosstiary = nil
local bossSlot = nil
local ButtonBossSlot = nil
local ButtonBestiary = nil
local tabStack = {}
local previousType = nil
local windowTypes = {}
local magicalArchives = nil
function toggle(defaultWindow)
    if not controllerCyclopedia.ui then
        return
    end
    if UIDialogStack.bringToFront(controllerCyclopedia.ui) then
        return
    end
    if controllerCyclopedia.ui:isVisible() then
        return hide()
    end
    show(defaultWindow)
end

controllerCyclopedia = Controller:new()
controllerCyclopedia:setUI('game_cyclopedia')

function controllerCyclopedia:onInit()
    -- pre m_gameInitialized
    self:registerEvents(g_game, {
        onParseCyclopediaTracker = function(trackerType, data)
            if Cyclopedia.onParseCyclopediaTracker then
                Cyclopedia.onParseCyclopediaTracker(trackerType, data)
            end
        end
    })
end

-- icon and name shown by each top tab
function controllerCyclopedia:onGameStart()
    CyclopediaButton = modules.game_mainpanel.addToggleButton('CyclopediaButton', tr('Cyclopedia'),
        '/images/options/cooldowns', function() toggle("items") end, false, 7)
    ButtonBossSlot = modules.game_mainpanel.addToggleButton("bossSlot", tr("Open Boss Slots dialog"),
        "/images/options/ButtonBossSlot", function() toggle("bossSlot") end, false, 20)
    CyclopediaButton:setOn(false)
    ButtonBestiary = modules.game_mainpanel.addToggleButton("bosstiary", tr("Open Bosstiary dialog"),
        "/images/options/ButtonBosstiary", function() toggle("bosstiary") end, false, 17)

    contentContainer = controllerCyclopedia.ui:recursiveGetChildById('contentContainer')
    buttonSelection = controllerCyclopedia.ui:recursiveGetChildById('buttonSelection')
    items = buttonSelection:recursiveGetChildById('items')
    bestiary = buttonSelection:recursiveGetChildById('bestiary')
    charms = buttonSelection:recursiveGetChildById('charms')
    map = buttonSelection:recursiveGetChildById('map')
    houses = buttonSelection:recursiveGetChildById('houses')
    character = buttonSelection:recursiveGetChildById('character')
    bosstiary = buttonSelection:recursiveGetChildById('bosstiary')
    bossSlot = buttonSelection:recursiveGetChildById('bossSlot')
    magicalArchives = buttonSelection:recursiveGetChildById('magicalArchives')

    windowTypes = {
        items = { obj = items, func = showItems },
        bestiary = { obj = bestiary, func = showBestiary },
        charms = { obj = charms, func = showCharms },
        map = { obj = map, func = showMap },
        houses = { obj = houses, func = showHouse },
        character = { obj = character, func = showCharacter },
        bosstiary = { obj = bosstiary, func = showBosstiary },
        bossSlot = { obj = bossSlot, func = showBossSlot },
        magicalArchives = { obj = magicalArchives, func = showMagicalArchives },
    }

    g_ui.importStyle("cyclopedia_widgets")
    g_ui.importStyle("cyclopedia_pages")

    controllerCyclopedia:registerEvents(g_game, {
        onResourcesBalanceChange = Cyclopedia.onResourcesBalanceChange,
        -- bestiary
        onParseBestiaryRaces = Cyclopedia.loadBestiaryCategories,
        onParseBestiaryOverview = Cyclopedia.loadBestiaryOverview,
        onUpdateBestiaryMonsterData = Cyclopedia.loadBestiarySelectedCreature,
        -- bosstiary
        onParseSendBosstiary = Cyclopedia.LoadBosstiaryCreatures,
        -- boss_slot
        onParseBosstiarySlots = Cyclopedia.loadBossSlots,
        -- character
        onParseCyclopediaCharacterGeneralStats = Cyclopedia.loadCharacterGeneralStats,
        onParseCyclopediaCharacterCombatStats = Cyclopedia.loadCharacterCombatStats,
        onParseCyclopediaCharacterBadges = Cyclopedia.loadCharacterBadges,
        onParseCyclopediaCharacterInspection = Cyclopedia.loadCharacterInspection,
        onCyclopediaCharacterRecentDeaths = Cyclopedia.loadCharacterRecentDeaths,
        onCyclopediaCharacterRecentKills = Cyclopedia.loadCharacterRecentKills,
        onUpdateCyclopediaCharacterItemSummary = Cyclopedia.loadCharacterItems,
        onParseCyclopediaCharacterAppearances = Cyclopedia.loadCharacterAppearances,
        onParseCyclopediaStoreSummary = Cyclopedia.onParseCyclopediaStoreSummary,
        -- character 14.10
        onCyclopediaCharacterOffenceStats = Cyclopedia.onCyclopediaCharacterOffenceStats,
        onCyclopediaCharacterDefenceStats = Cyclopedia.onCyclopediaCharacterDefenceStats,
        onCyclopediaCharacterMiscStats = Cyclopedia.onCyclopediaCharacterMiscStats,


        -- charms
        onUpdateBestiaryCharmsData = Cyclopedia.loadCharms,
        -- items
        onParseItemDetail = Cyclopedia.loadItemDetail
    })

    --[[===================================================
    =               Tracker Bestiary                      =
    =================================================== ]] --

    -- Only create if it doesn't exist
    if not trackerButton then
        trackerButton = modules.game_mainpanel.addToggleButton("trackerButton", tr("Bestiary Tracker"),
            "/images/options/bestiaryTracker", Cyclopedia.toggleBestiaryTracker, false, 17)
    end
    
    trackerButton:setOn(false)
    
    -- Only create if it doesn't exist
    if not trackerMiniWindow then
        trackerMiniWindow = g_ui.createWidget('BestiaryTracker', modules.game_interface.getRightPanel())

        trackerMiniWindow:setTranslatedCaption('Bestiary Tracker', 'Bestiary')

        -- header (CreatureTrackerWidget.qml): "+" opens the Bestiary, menu sorts; the frame shows and places
        -- them (header-buttons in cyclopedia_widgets.otui)
        local additionalButton = trackerMiniWindow:getChildById('additionalButton')
        additionalButton:setTooltip(tr('Open the entry of a creature in the Bestiary to add it to this list'))
        additionalButton.onClick = function()
            toggle("bestiary")
            return true
        end
        local contextMenuButton = trackerMiniWindow:getChildById('contextMenuButton')
        contextMenuButton:setTooltip(tr('Show sort options'))
        contextMenuButton.onClick = function(widget, mousePos, mouseButton)
            return Cyclopedia.createTrackerContextMenu("bestiary", mousePos)
        end

        trackerMiniWindow.onOpen = function()
            trackerButton:setOn(true)
            Cyclopedia.refreshBestiaryTracker()
        end

        trackerMiniWindow.onClose = function()
            trackerButton:setOn(false)
        end

        trackerMiniWindow:setup()
        trackerMiniWindow:hide()
    end

    --[[===================================================
    =               Tracker Bosstiary                     =
    =================================================== ]] --

    -- Only create if it doesn't exist
    if not trackerButtonBosstiary then
        trackerButtonBosstiary = modules.game_mainpanel.addToggleButton("bosstiarytrackerButton",
            tr("Bosstiary Tracker"), "/images/options/bosstiaryTracker", Cyclopedia.toggleBosstiaryTracker, false, 17)
    end
    
    trackerButtonBosstiary:setOn(false)
    
    -- Only create if it doesn't exist
    if not trackerMiniWindowBosstiary then
        trackerMiniWindowBosstiary = g_ui.createWidget('BestiaryTracker', modules.game_interface.getRightPanel())
        -- its own id: the place and size are saved by it
        trackerMiniWindowBosstiary:setId('BosstiaryTracker')
        
        trackerMiniWindowBosstiary:setTranslatedCaption('Bosstiary Tracker', 'Bosstiary')

        -- Set the icon for Bosstiary Tracker
        local iconWidgetBosstiary = trackerMiniWindowBosstiary:getChildById('miniwindowIcon')
        if iconWidgetBosstiary then
            iconWidgetBosstiary:setImageSource('/images/icons/icon-bosstiarytracker-widget')
        end

        -- header (CreatureTrackerWidget.qml): "+" opens the Bosstiary, menu sorts; the frame shows and places
        -- them (header-buttons in cyclopedia_widgets.otui)
        local additionalButtonBosstiary = trackerMiniWindowBosstiary:getChildById('additionalButton')
        additionalButtonBosstiary:setTooltip(tr('Open the entry of a boss in the Bosstiary to add it to this list'))
        additionalButtonBosstiary.onClick = function()
            toggle("bosstiary")
            return true
        end
        local contextMenuButtonBosstiary = trackerMiniWindowBosstiary:getChildById('contextMenuButton')
        contextMenuButtonBosstiary:setTooltip(tr('Show sort options'))
        contextMenuButtonBosstiary.onClick = function(widget, mousePos, mouseButton)
            return Cyclopedia.createTrackerContextMenu("bosstiary", mousePos)
        end

        trackerMiniWindowBosstiary.onOpen = function()
            trackerButtonBosstiary:setOn(true)
            if not Cyclopedia.BosstiaryTrackerPending then
                if trackerMiniWindowBosstiary.contentsPanel then
                    trackerMiniWindowBosstiary.contentsPanel:destroyChildren()
                end
                Cyclopedia.refreshBosstiaryTracker()
            end
            Cyclopedia.scheduleBosstiaryTrackerRetry(1000)
        end

        trackerMiniWindowBosstiary.onClose = function()
            trackerButtonBosstiary:setOn(false)
        end

        trackerMiniWindowBosstiary:setup()
        trackerMiniWindowBosstiary:hide()
    end
    trackerMiniWindow:setupOnStart()
    trackerMiniWindowBosstiary:setupOnStart()
    Cyclopedia.loadTrackerFilters("bestiary")
    Cyclopedia.loadTrackerFilters("bosstiary")

    trackerButton:setOn(trackerMiniWindow:isExplicitlyVisible())
    trackerButtonBosstiary:setOn(trackerMiniWindowBosstiary:isExplicitlyVisible())
    
    Cyclopedia.BossSlots.UnlockBosses = {}
    -- own item prices of this character, before the Items tab is opened
    Cyclopedia.Items.loadJson()
    Cyclopedia.registerBestiaryPackets()
    Keybind.new("Windows", "Show/hide Bosstiary Tracker", "", "")

    Keybind.bind("Windows", "Show/hide Bosstiary Tracker", {{
        type = KEY_DOWN,
        callback = Cyclopedia.toggleBosstiaryTracker
    }})

    Keybind.new("Windows", "Show/hide Bestiary Tracker", "", "")
    Keybind.bind("Windows", "Show/hide Bestiary Tracker", {{
        type = KEY_DOWN,
        callback = Cyclopedia.toggleBestiaryTracker
    }})
end


function controllerCyclopedia:onGameEnd()
    hide()
    
    if Cyclopedia.saveTrackerFilters then
        Cyclopedia.saveTrackerFilters("bestiary")
        Cyclopedia.saveTrackerFilters("bosstiary")
    end

    if Cyclopedia.Items and Cyclopedia.Items.onGameEnd then
        Cyclopedia.Items.onGameEnd()
    end

    if Cyclopedia.clearTrackerDataForCharacterChange then
        Cyclopedia.clearTrackerDataForCharacterChange()
    end

    Cyclopedia.unregisterBestiaryPackets()
    -- handlers of the Character and Houses tabs are installed when the tab opens; drop them here as well
    if Cyclopedia.unregisterCharacterPackets then
        Cyclopedia.unregisterCharacterPackets()
    end
    if Cyclopedia.unregisterHousePackets then
        Cyclopedia.unregisterHousePackets()
    end
    Keybind.delete("Windows", "Show/hide Bosstiary Tracker")
    Keybind.delete("Windows", "Show/hide Bestiary Tracker")
end

function controllerCyclopedia:onTerminate()
    if trackerButton then
        trackerButton:destroy()
        trackerButton = nil
    end

    if trackerMiniWindow then
        trackerMiniWindow:destroy()
        trackerMiniWindow = nil
    end

    if trackerButtonBosstiary then
        trackerButtonBosstiary:destroy()
        trackerButtonBosstiary = nil
    end

    if trackerMiniWindowBosstiary then
        trackerMiniWindowBosstiary:destroy()
        trackerMiniWindowBosstiary = nil
    end

    if CyclopediaButton then
        CyclopediaButton:destroy()
        CyclopediaButton = nil
    end
    if ButtonBossSlot then
        ButtonBossSlot:destroy()
        ButtonBossSlot = nil
    end
    if ButtonBestiary then
        ButtonBestiary:destroy()
        ButtonBestiary = nil
    end
    
    -- Save items data if available
    if Cyclopedia and Cyclopedia.Items and Cyclopedia.Items.terminate then
        Cyclopedia.Items.terminate()
    end
    
    Cyclopedia.stopWatchingBalances()
    if Cyclopedia.cancelBossSlotsRefresh then
        Cyclopedia.cancelBossSlotsRefresh()
    end
    onTerminateCharm()
    Cyclopedia.unregisterBestiaryPackets()
    -- handlers of the Character and Houses tabs are installed when the tab opens; drop them here as well
    if Cyclopedia.unregisterCharacterPackets then
        Cyclopedia.unregisterCharacterPackets()
    end
    if Cyclopedia.unregisterHousePackets then
        Cyclopedia.unregisterHousePackets()
    end
    if Cyclopedia.terminateMap then
        Cyclopedia.terminateMap()
    end
end

function hide()
    if not controllerCyclopedia.ui then
        return
    end
    resetCyclopediaTabs()
    controllerCyclopedia.ui:hide()
    Cyclopedia.stopWatchingBalances()
    if Cyclopedia.cancelBossSlotsRefresh then
        Cyclopedia.cancelBossSlotsRefresh()
    end
    if CyclopediaButton then
        CyclopediaButton:setOn(false)
    end
    if ButtonBossSlot then
        ButtonBossSlot:setOn(false)
    end
    if ButtonBestiary then
        ButtonBestiary:setOn(false)
    end
end

function resetCyclopediaTabs()
    tabStack = {}
    controllerCyclopedia.ui.BackButton:setEnabled(false)
    if previousType then
        -- no page chosen: the tab bar shows none
        buttonSelection:setActiveTab(nil)
        previousType = nil;
    end
end

function show(defaultWindow)
    if not controllerCyclopedia.ui then
        return
    end

    controllerCyclopedia.ui:show()
    controllerCyclopedia.ui:raise()
    controllerCyclopedia.ui:focus()
    SelectWindow(defaultWindow, false)
    Cyclopedia.watchBalances()
end

function Cyclopedia.openTab(tabName)
    if not controllerCyclopedia.ui then
        return false
    end

    if not controllerCyclopedia.ui:isVisible() then
        show(tabName)
        return true
    end

    if previousType ~= tabName then
        SelectWindow(tabName, false)
    end

    return true
end

-- game actions "Open Cyclopedia - ...": the window comes to the front with this page
function openPage(tabName)
    if not controllerCyclopedia.ui or UIDialogStack.bringToFront(controllerCyclopedia.ui) then
        return false
    end
    return Cyclopedia.openTab(tabName)
end

function toggleBack()
    local previousTab = table.remove(tabStack, #tabStack)
    if #tabStack < 1 then
        controllerCyclopedia.ui.BackButton:setEnabled(false)
    end
    SelectWindow(previousTab, true)
end

-- Canary answers the 0xED request (sent by preyRequest) with every resource balance
local lastBalanceRequest = nil
function Cyclopedia.requestBalances()
    if g_game.isOnline() then
        lastBalanceRequest = g_clock.millis()
        g_game.preyRequest()
    end
end

-- The balance is asked once when the window opens (TibiaCurrentBalanceView.qml has no polling).
-- Bank and NPC trades already push 0xEE; picking up gold only sends stats and a finished Bestiary entry only
-- sends 0xD9 (Canary IOBestiary::addCharmPoints sends no balance), so a change of free capacity or a changed
-- Bestiary entry asks again while the window is visible: one request pending, at least 500 ms after the change
-- and at least 1000 ms after the previous request (never more than the old 1 s polling).
local BALANCE_REFRESH_DELAY = 500
local BALANCE_MIN_INTERVAL = 1000
local balanceEvent = nil
local watchingCapacity = false
local onBalanceCapacityChange

local function isCyclopediaVisible()
    local ui = controllerCyclopedia.ui
    return ui and not ui:isDestroyed() and ui:isVisible() and g_game.isOnline()
end

local function stopWatchingBalances()
    removeEvent(balanceEvent)
    balanceEvent = nil
    if watchingCapacity then
        disconnect(LocalPlayer, { onFreeCapacityChange = onBalanceCapacityChange })
        watchingCapacity = false
    end
end

onBalanceCapacityChange = function()
    if balanceEvent then
        return
    end
    if not isCyclopediaVisible() then
        return stopWatchingBalances()
    end
    local delay = BALANCE_REFRESH_DELAY
    if lastBalanceRequest then
        delay = math.max(delay, BALANCE_MIN_INTERVAL - (g_clock.millis() - lastBalanceRequest))
    end
    balanceEvent = scheduleEvent(function()
        balanceEvent = nil
        if not isCyclopediaVisible() then
            return stopWatchingBalances()
        end
        Cyclopedia.requestBalances()
    end, delay)
end

local function watchBalances()
    stopWatchingBalances()
    Cyclopedia.requestBalances()
    connect(LocalPlayer, { onFreeCapacityChange = onBalanceCapacityChange })
    watchingCapacity = true
end

-- also used by the Bestiary when an entry changes (charm points earned)
Cyclopedia.scheduleBalanceRefresh = onBalanceCapacityChange
-- tests only: the pending balance request
Cyclopedia._balanceEvent = function()
    return balanceEvent
end
Cyclopedia.watchBalances = watchBalances
Cyclopedia.stopWatchingBalances = stopWatchingBalances

-- each click on a compass rose of the Cyclopedia moves the map this many pixels (CyclopediaMapDialog.qml)
Cyclopedia.ROSE_PIXELS = 10

function SelectWindow(type, isBackButtonPress)
    if previousType then
        if not isBackButtonPress then
            table.insert(tabStack, previousType)
            controllerCyclopedia.ui.BackButton:setEnabled(true)
        end
    end
    contentContainer:destroyChildren()

    local window = windowTypes[type]
    if window then
        -- the tab bar (TibiaDialogTabBar) shows the chosen page; a click on the chosen tab does nothing
        buttonSelection:setActiveTab(type)
        previousType = type
        if window.func then
            window.func(contentContainer)
        end
    end
    if CyclopediaButton then
        CyclopediaButton:setOn(type == "items" or type == "charms" or type == "map" or type == "houses" or type == "character" or type == "magicalArchives")
    end
    if ButtonBossSlot then
        ButtonBossSlot:setOn(type == "bossSlot")
    end
    if ButtonBestiary then
        ButtonBestiary:setOn(type == "bosstiary" or type == "bestiary")
    end
end

function Cyclopedia.onResourcesBalanceChange()
    if not controllerCyclopedia.ui or not controllerCyclopedia.ui:isVisible() then
        return
    end

    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    -- GoldBase and the charm boxes are TibiaCurrentBalanceView: they read the balances by themselves
    if Cyclopedia.updateBossSlotPrices then
        Cyclopedia.updateBossSlotPrices()
    end
end

function isVisible()
    return controllerCyclopedia and controllerCyclopedia.ui and controllerCyclopedia.ui:isVisible()
end
