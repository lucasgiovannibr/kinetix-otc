TaskBoardController = Controller:new()
-- LuaFormatter off
-- tabs
TaskBoardController.TAB_BOUNTY = 1
TaskBoardController.TAB_WEEKLY = 2
TaskBoardController.TAB_SHOP   = 3

-- widget button
TaskBoardButton = nil

-- Window state (drawn by the render functions of each tab)
-- Bounty tab
TaskBoardController.activeTab             = 1
TaskBoardController.bountyTasks           = {}
TaskBoardController.talismans             = {}
TaskBoardController.bountyDifficulty      = 1
TaskBoardController.rerollPoints          = 0
TaskBoardController.claimDailyAvailable   = false
TaskBoardController.claimDailyWarning     = false
TaskBoardController.claimDailyServerAvailable = false

-- Weekly tab
TaskBoardController.weeklyMonsters        = {}
TaskBoardController.weeklyItems           = {}
TaskBoardController.weeklyHdr             = {}
TaskBoardController.weeklyDifficultyPending = false
TaskBoardController.weeklyDifficulties    = {}

-- Shop tab
TaskBoardController.shopItems             = {}

-- Balances
TaskBoardController.bountyPoints          = 0
TaskBoardController.taskShopPoints        = 0
TaskBoardController.soulpitPoints         = 0

-- Preferred List state
TaskBoardController.allAvailableMonsters  = {}
TaskBoardController.searchText            = ""
TaskBoardController.selectedRaceId        = 0

-- Elite Bounty Tasks: not sent by the 15.25 protocol
TaskBoardController.eliteActive           = false

-- LuaFormatter on
function TaskBoardController:resetSessionState()
    self.activeTab = self.TAB_BOUNTY

    self.bountyTasks = {}
    self.talismans = {}
    self.bountyDifficulty = 1
    self.rerollPoints = 0
    self.claimDailyAvailable = false
    self.claimDailyWarning = false
    self.claimDailyServerAvailable = false

    self.weeklyMonsters = {}
    self.weeklyItems = {}
    self.weeklyHdr = {}
    self.weeklyDifficultyPending = false
    self.weeklyDifficulties = {}

    self.shopItems = {}

    self.eliteActive = false
    self:resetPreferredData()

    self:resetSoulsealState(true)

    self.bountyPoints = 0
    self.taskShopPoints = 0
    self.soulpitPoints = 0
end

--  Lifecycle

function TaskBoardController:onInit()
    g_ui.importStyle('template/taskboard')
    g_ui.importStyle('template/soulseals')
    Tracker.Prey.connect()

    -- Configurable in Options, no default key
    Keybind.new("Windows", "Show/hide Task Board", "", "")
    Keybind.bind("Windows", "Show/hide Task Board", { {
        type = KEY_DOWN,
        callback = function()
            if g_game.isOnline() then
                self:toggle()
            end
        end
    } })
end

function TaskBoardController:onGameStart()
    local version = g_game.getClientVersion()
    if version < 1512 then
        -- Delete this in the future if the PR #1475 (minClientVersion) is merged
        TaskBoardController:scheduleEvent(function()
            g_modules.getModule("game_taskboard"):unload()
        end, 100, "unloadModule")
        return
    end
    -- LuaFormatter off
    self:registerEvents(g_game, {
        onResourcesBalanceChange = function(...) self:onResourceBalance(...) end,
        onTaskHuntingShopData    = function(...) self:onShopData(...) end,
        onWeeklyTaskData         = function(...) self:onWeeklyServerData(...) end,
        onBountyTaskData         = function(...) self:onBountyServerData(...) end,
        onBountyPreferredData    = function(...) self:onPreferredServerData(...) end,
        onSoulsealsData          = function(...) self:onSoulsealsData(...) end,
    })
-- LuaFormatter on
    if not TaskBoardButton then
        TaskBoardButton = modules.game_mainpanel.addToggleButton("taskHuntButton", tr("Task Hunt"),
            "/images/options/button_taskboard", function()
                self:toggle()
            end, false, 1006)
    end

    self:initTracker()
    self:syncResourceBalances()
end

function TaskBoardController:onGameEnd()
    self:hide()
    self:hideSoulseal()
    self.pendingPurchase = nil
    self:resetSessionState()
    Tracker.reset()
end

function TaskBoardController:onTerminate()
    Keybind.delete("Windows", "Show/hide Task Board")
    if TaskBoardButton then
        TaskBoardButton:destroy()
        TaskBoardButton = nil
    end
    self:hideSoulseal()
    self:closeConfirmation()
    self:destroyWindow()
    self:terminateTracker()
end

--  Window management

function TaskBoardController:createWindow()
    local window = g_ui.createWidget('TaskBoardWindow', g_ui.getRootWidget())
    window.tabBounty.icon:setImageSource('/game_taskboard/assets/images/icon-bountytasks')
    window.tabWeekly.icon:setImageSource('/game_taskboard/assets/images/icon-weeklytasks')
    window.tabShop.icon:setImageSource('/game_taskboard/assets/images/icon-huntingtaskshop')

    window.bountyPoints.icon:setSize({ width = 9, height = 9 })
    window.bountyPoints.icon:setImageSource('/game_taskboard/assets/images/icon-currency-bountypoints')
    window.soulseals.icon:setSize({ width = 9, height = 9 })
    window.soulseals.icon:setImageSource('/game_taskboard/assets/images/icon-currency-soulseals')
    window.elitePoints.icon:setSize({ width = 12, height = 12 })
    window.elitePoints.icon:setImageSource('/game_taskboard/assets/images/icon-currency-elite-bountypoints')
    -- Elite Bounty Points are not part of the 15.25 protocol
    window.elitePoints.value:setText('0')

    -- The module is sandboxed: callbacks written in the .otui cannot see it
    window.tabBounty.onClick = function()
        self:selectTab(self.TAB_BOUNTY)
    end
    window.tabWeekly.onClick = function()
        self:selectTab(self.TAB_WEEKLY)
    end
    window.tabShop.onClick = function()
        self:selectTab(self.TAB_SHOP)
    end
    window.close.onClick = function()
        self:hide()
    end
    window.onEscape = function()
        self:onEscape()
    end

    self.ui = window
    self:setupBountyPanel()
    self:setupWeeklyPanel()
    self:setupPreferred()
    return window
end

function TaskBoardController:destroyWindow()
    if self.ui then
        self.ui:destroy()
        self.ui = nil
    end
end

function TaskBoardController:isShown()
    return self.ui ~= nil and self.ui:isVisible()
end

function TaskBoardController:getPanel(name)
    return self.ui and self.ui.content[name]
end

function TaskBoardController:show()
    if not self.ui then
        self:createWindow()
    end
    self.ui:show()
    self.ui:raise()
    self.ui:focus()
    if TaskBoardButton then
        TaskBoardButton:setOn(true)
    end
    self:syncResourceBalances()
    self:selectTab(self.activeTab)
end

function TaskBoardController:onEscape()
    if self:isPreferredOpen() then
        self:hidePreferred()
    else
        self:hide()
    end
end

function TaskBoardController:hide()
    self:closeConfirmation()
    self.shopItems = {}
    self:destroyWindow()
    if TaskBoardButton then
        TaskBoardButton:setOn(false)
    end
end

function TaskBoardController:toggle()
    if self:isShown() then
        self:hide()
    else
        self:show()
    end
end

--  Confirmation boxes (one at a time)

function TaskBoardController:closeConfirmation()
    if self.confirmBox then
        self.confirmBox:destroy()
        self.confirmBox = nil
    end
end

function TaskBoardController:confirm(title, message, onYes, noText)
    self:closeConfirmation()
    local function yes()
        self:closeConfirmation()
        onYes()
    end
    local function no()
        self:closeConfirmation()
    end
    self.confirmBox = displayGeneralBox(title, message, {
        { text = tr('Yes'), callback = yes },
        { text = noText or tr('Cancel'), callback = no }
    }, yes, no)
end

--  Tab switching

function TaskBoardController:selectTab(n)
    self.activeTab = n
    if not self.ui then
        return
    end
    self:hidePreferred()

    self.ui.tabBounty:setOn(n == self.TAB_BOUNTY)
    self.ui.tabWeekly:setOn(n == self.TAB_WEEKLY)
    self.ui.tabShop:setOn(n == self.TAB_SHOP)
    self.ui.content.bounty:setVisible(n == self.TAB_BOUNTY)
    self.ui.content.weekly:setVisible(n == self.TAB_WEEKLY)
    self.ui.content.shop:setVisible(n == self.TAB_SHOP)

    if n == self.TAB_BOUNTY then
        self:renderBounty()
        if g_game.bountyTaskAction then
            g_game.bountyTaskAction(BOUNTY_ACTION_REQUEST, 0)
        end
    elseif n == self.TAB_WEEKLY then
        self:renderWeekly()
        if g_game.weeklyTaskAction then
            g_game.weeklyTaskAction(WEEKLY_ACTION_REFRESH_DATA, 0)
        end
    elseif n == self.TAB_SHOP then
        self:renderShop()
        if g_game.taskHuntingShopRequest then
            g_game.taskHuntingShopRequest()
        end
    end
end

function TaskBoardController:openTaskStore()
    modules.game_store.openShortcut(function()
        g_game.sendRequestUsefulThings(StoreConst.WEEKLY_TASK_EXPANSION)
    end)
end

--  Balances

function TaskBoardController:getBalance(resourceType)
    local player = g_game.getLocalPlayer()
    return player and tonumber(player:getResourceBalance(resourceType)) or 0
end

function TaskBoardController:renderBalances()
    self.taskShopPoints = comma_value(self:getBalance(ResourceTypes.TASK_HUNTING))
    self.soulpitPoints = comma_value(self:getBalance(ResourceTypes.SOULSEALS))
    self.bountyPoints = comma_value(self:getBalance(ResourceTypes.BOUNTY_POINTS))

    if not self.ui then
        return
    end
    self.ui.taskPoints.value:setText(self.taskShopPoints)
    self.ui.soulseals.value:setText(self.soulpitPoints)
    self.ui.bountyPoints.value:setText(self.bountyPoints)
end

function TaskBoardController:syncResourceBalances()
    self:renderBalances()
    if self:isPreferredOpen() then
        self:rebuildPreferredSlots()
    end
    if self.ui then
        self:renderTalismans()
        self:updateShopBalance()
    end
end

function TaskBoardController:onResourceBalance(balance, oldBalance, resourceType)
    -- The Soulseals window opens on its own, without the Task Board
    if resourceType == ResourceTypes.SOULSEALS then
        self:refreshSoulsealAffordability()
    end
    if not self:isShown() or resourceType == nil then
        return
    end

    if resourceType == ResourceTypes.TASK_HUNTING then
        self:renderBalances()
        self:updateShopBalance()
    elseif resourceType == ResourceTypes.SOULSEALS then
        self:renderBalances()
    elseif resourceType == ResourceTypes.BOUNTY_POINTS then
        self:renderBalances()
        self:renderTalismans()
        if self:isPreferredOpen() then
            self:rebuildPreferredSlots()
        end
    end
end
