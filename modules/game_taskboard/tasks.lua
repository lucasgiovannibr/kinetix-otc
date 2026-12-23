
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

-- LuaFormatter on

-- Extended opcode (EXTENSION of our server): "<race ids of the Preferred List>|<race ids of the Soulpit>", so the two
-- windows do not list creatures the server would refuse. The official packets carry no such list.
local OPCODE_CREATURES = 230

local function readRaceSet(text)
    local set = {}
    for id in (text or ''):gmatch('%d+') do
        set[tonumber(id)] = true
    end
    return next(set) and set or nil
end

local function onCreatureLists(_, _, buffer)
    local preferred, soulpit = buffer:match('^([%d,]*)|([%d,]*)$')
    if not preferred then
        return
    end
    TaskBoardController:setAcceptedPreferredRaces(readRaceSet(preferred))
    TaskBoardController:setAcceptedSoulsealRaces(readRaceSet(soulpit))
end

function TaskBoardController:resetSessionState()
    self:setAcceptedSoulsealRaces(nil)
    self.activeTab = self.TAB_BOUNTY

    self.bountyTasks = {}
    self.talismans = {}
    self.bountyDifficulty = 1
    self.rerollPoints = 0
    self.claimDailyAvailable = false
    self.eliteData = nil
    self.eliteOfferIds = nil
    self.bountyRewardPending = false
    self.weeklyTaskFinished = false
    self.weeklyFinishedCount = nil
    self:updateButtonHighlight()

    self.weeklyMonsters = {}
    self.weeklyItems = {}
    self.weeklyHdr = {}
    self.weeklyDifficultyPending = false
    self.weeklyDifficulties = {}

    self.shopItems = {}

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
    ProtocolGame.registerExtendedOpcode(OPCODE_CREATURES, onCreatureLists)

    -- Configurable in Options, no default key
    Keybind.new("Dialogs", "Open Task Board", "", "")
    Keybind.bind("Dialogs", "Open Task Board", { {
        type = KEY_DOWN,
        callback = function()
            if g_game.isOnline() then
                self:toggle()
            end
        end
    } })
end

-- 15.40: the Elite data comes in the official Task Board packets (and the Elite Bounty Points as a resource),
-- so there is no extended opcode: the data of the bounty header, of its tasks and of the shop is gathered here
function TaskBoardController:officialEliteData()
    local data = self.eliteData
    if not data then
        local player = g_game.getLocalPlayer()
        data = {
            points = player and player:getResourceBalance(ResourceTypes.ELITE_BOUNTY_POINTS) or 0,
            enabled = false,
            rerollLimit = REROLL_TOKEN_CAP,
            offers = {
                promotion = { bought = 0, limit = 50, price = 0, soldOut = false },
                talisman = { price = 0, soldOut = false },
                rerollLimit = { price = 0, soldOut = false }
            },
            tasks = {}
        }
        self.eliteData = data
    end
    return data
end

function TaskBoardController:sendEliteRequest(request)
    -- the Elite option goes with the difficulty and the offers are bought like the others, by their index
    local command, argument = request:match('^(%a+)|(%w+)$')
    if command == 'toggle' then
        g_game.bountyTaskAction(BOUNTY_ACTION_SET_ELITE, argument == '1' and 1 or 0)
    elseif command == 'buy' and self.eliteOfferIds and self.eliteOfferIds[argument] then
        g_game.taskHuntingShopPurchase(self.eliteOfferIds[argument])
    end
end

function TaskBoardController:onGameStart()
    -- LuaFormatter off
    self:registerEvents(g_game, {
        onResourcesBalanceChange = function(...) self:onResourceBalance(...) end,
        onTaskHuntingShopData    = function(...) self:onShopData(...) end,
        onWeeklyTaskData         = function(...) self:onWeeklyServerData(...) end,
        onBountyTaskData         = function(...) self:onBountyServerData(...) end,
        onBountyPreferredData    = function(...) self:onPreferredServerData(...) end,
        onSoulsealsData          = function(...) self:onSoulsealsData(...) end,
        updateInventoryItems     = function() self:onInventoryItemsChange() end,
    })
-- LuaFormatter on
    if not TaskBoardButton then
        TaskBoardButton = modules.game_mainpanel.addToggleButton("taskHuntButton", tr("Open Task Board"),
            "/images/options/button_taskboard", function()
                self:toggle()
            end, false, 1006)
    end

    self:initTracker()
    self:restoreTracker()
    self:syncResourceBalances()
    self:updateButtonHighlight()
    -- the server only sends the boards on request or on a kill: ask once, so the button
    -- shows what was left pending before this login
    self:scheduleEvent(function()
        if g_game.isOnline() then
            g_game.bountyTaskAction(BOUNTY_ACTION_REQUEST, 0)
            g_game.weeklyTaskAction(WEEKLY_ACTION_REFRESH_DATA, 0)
        end
    end, 1000, 'requestTaskBoardState')
end

function TaskBoardController:onGameEnd()
    self:hide()
    self:hideSoulseal()
    self.pendingPurchase = nil
    self:resetSessionState()
    Tracker.reset()
end

function TaskBoardController:onTerminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE_CREATURES)
    Keybind.delete("Dialogs", "Open Task Board")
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

-- Every currency icon names its currency on hover (proper names, the same in all languages)
local CURRENCY_NAMES = {
    ['icon-currency-bountypoints'] = 'Bounty Points',
    ['task-tokens'] = 'Hunting Task Points',
    ['icon-currency-soulseals'] = 'Soulseals',
    ['icon-currency-elite-bountypoints'] = 'Elite Bounty Points',
    ['icon-currency-taskreroll'] = 'Bounty Reroll Token'
}

-- Looks through a window for currency icons; call it again after creating new widgets
function addCurrencyTooltips(widget)
    -- renders also run with the window closed
    if not widget then
        return
    end
    local source = widget:getImageSource() or ''
    local name = CURRENCY_NAMES[(source:match('([^/]+)$') or ''):gsub('%.png$', '')]
    if name then
        -- a phantom widget is never hovered
        widget:setPhantom(false)
        widget:setTooltip(name)
    end
    for _, child in ipairs(widget:getChildren()) do
        addCurrencyTooltips(child)
    end
end

function TaskBoardController:createWindow()
    local window = g_ui.createWidget('TaskBoardWindow', g_ui.getRootWidget())
    window.bountyPoints.icon:setSize({ width = 9, height = 9 })
    window.bountyPoints.icon:setImageSource('/game_taskboard/assets/images/icon-currency-bountypoints')
    window.soulseals.icon:setSize({ width = 9, height = 9 })
    window.soulseals.icon:setImageSource('/game_taskboard/assets/images/icon-currency-soulseals')
    window.elitePoints.icon:setSize({ width = 12, height = 12 })
    window.elitePoints.icon:setImageSource('/game_taskboard/assets/images/icon-currency-elite-bountypoints')

    -- The module is sandboxed: callbacks written in the .otui cannot see it
    local tabs = window.tabBar
    tabs:getTab('tabBounty').onSelect = function()
        self:selectTab(self.TAB_BOUNTY)
    end
    tabs:getTab('tabWeekly').onSelect = function()
        self:selectTab(self.TAB_WEEKLY)
    end
    tabs:getTab('tabShop').onSelect = function()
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
    addCurrencyTooltips(window)
    return window
end

function TaskBoardController:destroyWindow()
    self:cancelPreferredEvents()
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

-- Golden frame and passing light of the official client on the main panel button (both
-- come with MainToggleButton): a bounty reward is waiting, or a weekly task was finished
-- since the board was last opened
function TaskBoardController:updateButtonHighlight()
    if not TaskBoardButton then
        return
    end
    local pending = (self.bountyRewardPending or self.weeklyTaskFinished) == true
    for _, id in ipairs({ 'brightButton', 'highlight' }) do
        local effect = TaskBoardButton:getChildById(id)
        if effect then
            effect:setVisible(pending)
        end
    end
end

function TaskBoardController:show()
    if not modules.game_premium.hasReachedMain() then
        self:closeConfirmation()
        local function close()
            self:closeConfirmation()
        end
        self.confirmBox = displayGeneralBox(tr('Task Board not available'),
            tr('Characters who have not reached the main continent cannot use the Task Board.'),
            { { text = tr('Ok'), callback = close } }, close, close)
        return
    end
    self.weeklyTaskFinished = false
    self:updateButtonHighlight()
    self:closeConfirmation()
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
    if UIDialogStack.bringToFront(self.ui) then
        return
    end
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
    -- bring back the window a confirmation took off the screen
    if self.confirmHidWindow then
        self.confirmHidWindow = false
        if self.ui then
            self.ui:show()
            self.ui:raise()
            self.ui:focus()
        end
    end
end

-- The affirmative button sits on the left, as in the official client
-- hideWindow: the official client shows some questions alone, without the board behind them
function TaskBoardController:confirm(title, message, onYes, yesText, noText, hideWindow)
    self:closeConfirmation()
    local function yes()
        self:closeConfirmation()
        onYes()
    end
    local function no()
        self:closeConfirmation()
    end
    self.confirmBox = displayGeneralBox(title, message, {
        { text = yesText or tr('Yes'), callback = yes },
        { text = noText or tr('Cancel'), callback = no }
    }, yes, no)
    if hideWindow and self.ui then
        self.confirmHidWindow = true
        self.ui:hide()
        self.confirmBox:raise()
        self.confirmBox:focus()
    end
end

--  Tab switching

function TaskBoardController:selectTab(n)
    self.activeTab = n
    if not self.ui then
        return
    end
    self:hidePreferred()

    self.ui.tabBar:setActiveTab(n == self.TAB_BOUNTY and 'tabBounty' or n == self.TAB_WEEKLY and 'tabWeekly' or 'tabShop')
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
    modules.game_store.openOfferLink(StoreOfferLink.PermanentHuntingTaskSlot)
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
    self.ui.elitePoints.value:setText(comma_value(self.eliteData and self.eliteData.points or 0))
end

function TaskBoardController:syncResourceBalances()
    self:renderBalances()
    if self:isPreferredOpen() then
        self:refreshPreferredButtons()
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
    elseif resourceType == ResourceTypes.TASK_HUNTING then
        self:onPurchaseBalance()
    elseif resourceType == ResourceTypes.ELITE_BOUNTY_POINTS then
        self:officialEliteData().points = tonumber(balance) or 0
        if self.ui then
            self:renderBalances()
            self:updateShopOffers()
        end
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
            self:refreshPreferredButtons()
        end
    end
end
