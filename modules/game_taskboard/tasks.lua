-- Elite option and Elite Bounty Points are not in the 15.25 protocol: the Canary fork
-- sends them in an extended opcode, before each board
local ELITE_OPCODE = 227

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
function TaskBoardController:resetSessionState()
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
    ProtocolGame.registerExtendedOpcode(ELITE_OPCODE, function(_, _, buffer)
        self:onEliteData(buffer)
    end)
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

local function parseEliteState(buffer)
    local fields = {}
    for field in (buffer .. '|'):gmatch('([^|]*)|') do
        fields[#fields + 1] = field
    end
    if fields[1] ~= 'state' or #fields < 13 then
        return nil
    end
    local function number(index)
        return tonumber(fields[index]) or 0
    end
    local data = {
        points = number(2),
        enabled = number(3) == 1,
        rerollLimit = number(4),
        offers = {
            promotion = { bought = number(5), limit = number(6), price = number(7), soldOut = number(8) == 1 },
            talisman = { price = number(9), soldOut = number(10) == 1 },
            rerollLimit = { price = number(11), soldOut = number(12) == 1 }
        },
        tasks = {}
    }
    for elite, points, dust in fields[13]:gmatch('(%d+):(%d+):(%d+)') do
        data.tasks[#data.tasks + 1] = { elite = elite == '1', points = tonumber(points), dust = tonumber(dust) }
    end
    -- Preferred List prices (Canary fork, 2026-12-01); an older server leaves them out
    data.preferredClearCost = tonumber(fields[14])
    data.preferredUnlockBaseCost = tonumber(fields[15])
    return data
end

function TaskBoardController:onEliteData(buffer)
    local data = parseEliteState(buffer)
    if not data then
        return
    end
    local old = self.eliteData
    local pricesChanged = not old or old.preferredClearCost ~= data.preferredClearCost or
                              old.preferredUnlockBaseCost ~= data.preferredUnlockBaseCost
    self.eliteData = data
    if not self.ui then
        return
    end
    -- prices from the server: the open Preferred List shows them (redrawn only when they change)
    if pricesChanged and self:isPreferredOpen() then
        self:rebuildPreferredSlots()
    end
    self:renderBalances()
    self:queueBountyRender()
    self:updateShopOffers()
end

-- 15.40: the Elite data comes in the official Task Board packets (and the Elite Bounty Points as a resource),
-- so there is no extended opcode: the data of the bounty header, of its tasks and of the shop is gathered here
function TaskBoardController:usesOfficialElite()
    return g_game.getClientVersion() >= 1540
end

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
    if self:usesOfficialElite() then
        -- the Elite option goes with the difficulty and the offers are bought like the others, by their index
        local command, argument = request:match('^(%a+)|(%w+)$')
        if command == 'toggle' then
            g_game.bountyTaskAction(BOUNTY_ACTION_SET_ELITE, argument == '1' and 1 or 0)
        elseif command == 'buy' and self.eliteOfferIds and self.eliteOfferIds[argument] then
            g_game.taskHuntingShopPurchase(self.eliteOfferIds[argument])
        end
        return
    end
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(ELITE_OPCODE, request)
    end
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
    ProtocolGame.unregisterExtendedOpcode(ELITE_OPCODE)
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
    window.tabBounty.icon:setImageSource('/game_taskboard/assets/images/icon-bountytasks')
    window.tabWeekly.icon:setImageSource('/game_taskboard/assets/images/icon-weeklytasks')
    window.tabShop.icon:setImageSource('/game_taskboard/assets/images/icon-huntingtaskshop')

    window.bountyPoints.icon:setSize({ width = 9, height = 9 })
    window.bountyPoints.icon:setImageSource('/game_taskboard/assets/images/icon-currency-bountypoints')
    window.soulseals.icon:setSize({ width = 9, height = 9 })
    window.soulseals.icon:setImageSource('/game_taskboard/assets/images/icon-currency-soulseals')
    window.elitePoints.icon:setSize({ width = 12, height = 12 })
    window.elitePoints.icon:setImageSource('/game_taskboard/assets/images/icon-currency-elite-bountypoints')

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
        -- the message box places the first button at the right
        { text = noText or tr('Cancel'), callback = no },
        { text = yesText or tr('Yes'), callback = yes }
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
    elseif resourceType == ResourceTypes.ELITE_BOUNTY_POINTS and self:usesOfficialElite() then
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
