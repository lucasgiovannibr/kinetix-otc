-- Bounty tab logic — methods added to TaskBoardController
local CARD_X = { 20, 326, 632 }
local CARD_Y = 10
local TALISMAN_X = { 46, 277, 508, 739 }
local TALISMAN_Y = 32
local IMAGES = '/game_taskboard/assets/images/'

-- The bitmap fonts are Latin-1/cp1252: byte 149 is the bullet
local BULLET = string.char(149)

-- mode of the daily token in the bounty packet (0 = there is one to claim)
local REROLL_ALREADY_CLAIMED = 1
local REROLL_LIMIT_REACHED = 2

local HELP_SETUP = 'Select one of three Bounty tasks to complete and earn a reward.\n\nTasks are grouped by difficulty:\n\n   Beginner tasks include easy creatures.\n   Adept tasks include easy and medium creatures.\n   Expert tasks include medium and hard creatures.\n   Master tasks include hard and challenging creatures.\n\nWhen Elite is enabled, all new tasks roll as Elite tasks, where\nmonsters deal 75%% more damage and take 25%% less. In return,\nrewards include 100%% more XP and additional dust based on\ndifficulty. Dust is only awarded to Premium accounts.\n\nYou can change the difficulty and Elite setting at any time, but\nchanges only apply to your next task.\n\nUse the Preferred List to customise which tasks can appear when\nyou roll.\n\nTasks can be re-rolled using Reroll Tokens. One token can be\nclaimed for free each day. You can\nstore up to 10 Reroll Tokens at a time. After purchasing the limit\nincrease in the Hunting Task Shop, you can store up to 20 Reroll\nTokens.\n\nThere is a chance for Silver and Gold tasks to appear, which grant\ngreater rewards. Whenever you don\'t choose a monster, its chance\nfor these improved tasks increases and even a chance for Platinum\ntasks is added.'

local HELP_TALISMAN = 'Upgrades to your Bounty Talisman are permanent and bound to\nyour character.\n\nEquip your Bounty Talisman to activate its effects, but they only\napply when battling creatures from your active Bounty Task.\n\nYou can buy a Bounty Talisman from any Jeweller for 5,000 gold.'

local function titleCase(text)
    return (text:gsub("(%a)([%w']*)", function(first, rest)
        return first:upper() .. rest
    end))
end

--  Static parts of the panel

function TaskBoardController:setupBountyPanel()
    local panel = self:getPanel('bounty')
    local setup = panel.setup
    setup.title:setText(tr('Set Up & Reroll Tasks'))
    setup.help:setTooltip(tr(HELP_SETUP))
    setup.rerollCount.icon:setSize({ width = 12, height = 12 })
    setup.rerollCount.icon:setImageSource(IMAGES .. 'icon-currency-taskreroll')

    -- the box only changes when the server confirms it
    setup.elite.onCheckChange = function(widget, checked)
        local enabled = self.eliteData ~= nil and self.eliteData.enabled
        if checked ~= enabled then
            widget:setChecked(enabled)
            if self.eliteData then
                self:sendEliteRequest(checked and 'toggle|1' or 'toggle|0')
            end
        end
    end

    for index, name in ipairs({ 'Beginner', 'Adept', 'Expert', 'Master' }) do
        setup.difficulty:addOption(tr(name), index)
    end
    setup.difficulty.onOptionChange = function(_, _, data)
        self:changeDifficulty(data)
    end

    setup.preferred.onClick = function()
        self:showPreferred()
    end
    setup.reroll.onClick = function()
        self:rerollMonsters()
    end
    setup.claim.onClick = function()
        self:claimDaily()
    end
    -- the icon on the button names the token, so it passes its click on to the button
    setup.claimIcon.onClick = function()
        if setup.claim:isEnabled() then
            signalcall(setup.claim.onClick, setup.claim)
        end
    end

    -- The icon follows the word "Claim", whatever its length in the chosen language
    local claimWidth = setup.claim:getTextSize().width
    setup.claimIcon:setMarginLeft(math.floor((setup.claim:getWidth() + claimWidth) / 2) - 6)

    panel.talisman.title:setText(tr('Bounty Talisman'))
    panel.talisman.help:setTooltip(tr(HELP_TALISMAN))
end

--  Drawing

local function drawTaskCard(self, card, task)
    card.name:setText(task.name)

    local shield = RARITY_SHIELDS[task.rarity]
    card.shield:setVisible(shield ~= nil)
    if shield then
        card.shield:setImageSource(shield)
    end
    card.escalated:setVisible(shield ~= nil and task.isEscalated)
    card.bestiaryCompleted:setVisible(task.isBestiaryCompleted)

    self:setPreviewOutfit(card.preview, task.outfit)
    card.kills:setText(tr('%d / %d kills', task.current, task.total))

    card.bulletXp:setText(BULLET)
    card.bulletPoints:setText(BULLET)
    card.bulletReroll:setText(BULLET)
    card.xp:setText(task.xp .. ' XP')
    card.points:setText(task.points)
    card.reroll:setText(task.reroll)

    local info = self.eliteData and self.eliteData.tasks[task.taskIndex + 1]
    local elite = info ~= nil and info.elite
    card.eliteMark:setVisible(elite)
    if elite then
        card.elitePoints:setText(', ' .. info.points)
        card.dust:setText(tr('and %d', info.dust))
    end
    card.elitePoints:setVisible(elite)
    card.elitePointsIcon:setVisible(elite)
    -- Dust is only for premium accounts
    card.dust:setVisible(elite and info.dust > 0)
    card.dustIcon:setVisible(elite and info.dust > 0)

    local button = card.action
    if task.canClaim then
        button:setText(tr('Claim Reward'))
        button.onClick = function()
            self:claimReward()
        end
    elseif task.isActive then
        button:setText(tr('Claim Reward'))
        button:setEnabled(false)
        button:setTooltip(tr('Finish the task to claim the reward.'))
    else
        button:setText(tr('Select Task'))
        button:setEnabled(task.raceId ~= 0)
        button.onClick = function()
            self:selectTask(task.taskIndex)
        end
    end
end

function TaskBoardController:renderBountyTasks()
    local panel = self:getPanel('bounty')
    if not panel then
        return
    end

    panel.cards:destroyChildren()
    local count = math.min(#self.bountyTasks, #CARD_X)
    for index = 1, count do
        local card = g_ui.createWidget('TaskBoardBountyCard', panel.cards)
        card:addAnchor(AnchorTop, 'parent', AnchorTop)
        card:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        card:setMarginTop(CARD_Y)
        -- The selected task is the only one left: show it in the middle
        card:setMarginLeft(count == 1 and CARD_X[2] or CARD_X[index])
        drawTaskCard(self, card, self.bountyTasks[index])
    end
end

function TaskBoardController:renderTalismans()
    local panel = self:getPanel('bounty')
    if not panel then
        return
    end

    local box = panel.talisman
    box.entries = box.entries or {}
    local balance = self:getBalance(ResourceTypes.BOUNTY_POINTS)

    for index = 1, #TALISMAN_X do
        local entry = box.entries[index]
        local data = self.talismans[index]
        if data and not entry then
            entry = g_ui.createWidget('TaskBoardTalisman', box)
            entry:addAnchor(AnchorTop, 'parent', AnchorTop)
            entry:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            entry:setMarginTop(TALISMAN_Y)
            entry:setMarginLeft(TALISMAN_X[index])
            entry.cost.icon:setSize({ width = 9, height = 9 })
            entry.cost.icon:setImageSource(IMAGES .. 'icon-currency-bountypoints')
            box.entries[index] = entry
        end

        if entry then
            entry:setVisible(data ~= nil)
        end

        if data then
            entry.icon:setImageSource(TALISMAN_ICONS[index])
            local lines = tr(TALISMAN_TITLES[index]):split('\n')
            entry.name:setText(lines[1])
            entry.name2:setText(lines[2] or '')
            entry.current:setMarginTop(lines[2] and 31 or 18)
            entry.current:setText(data.current)
            entry.upgrade:setText(data.buttonText)
            entry.upgrade:setEnabled(not data.isMaxed and balance >= data.cost)
            local reason = ''
            if data.isMaxed then
                reason = tr('This bonus from your talisman cannot be upgraded any further, as the maximum level has ' ..
                    'already been reached.')
            elseif balance < data.cost then
                reason = tr('You do not have enough Bounty Points.')
            end
            entry.upgrade:setTooltip(reason)
            entry.upgrade.onClick = function()
                self:upgradeTalisman(data.statType)
            end
            entry.cost:setVisible(not data.isMaxed)
            entry.cost.value:setText(comma_value(data.cost))
        end
    end
end

function TaskBoardController:renderRerollControls()
    local panel = self:getPanel('bounty')
    if not panel then
        return
    end

    local setup = panel.setup
    local hasFinishedTask = false
    for _, task in ipairs(self.bountyTasks) do
        if task.canClaim then
            hasFinishedTask = true
        end
    end

    local eliteEnabled = self.eliteData ~= nil and self.eliteData.enabled
    setup.elite:setChecked(eliteEnabled)
    setup.eliteIcon:setOpacity(eliteEnabled and 1 or 0.4)
    setup.elite:setEnabled(self.eliteData ~= nil)
    setup.elite:setTooltip(self.eliteData and '' or tr('Elite Bounty Tasks are not available on this server yet.'))
    setup.rerollCount.value:setText(self.rerollPoints)
    -- A reroll abandons the active task, but a finished one must be claimed first
    setup.reroll:setEnabled(self.rerollPoints > 0 and not hasFinishedTask)
    setup.reroll:setTooltip(self.rerollPoints <= 0 and tr('You have no rerolls left.') or '')
    setup.claim:setEnabled(self.claimDailyAvailable)
    setup.claimIcon:setOpacity(self.claimDailyAvailable and 1 or 0.4)
    local limit = self.eliteData and self.eliteData.rerollLimit or REROLL_TOKEN_CAP
    local full = self.rerollPoints >= limit
    setup.claim:setTooltip(self.claimDailyAvailable and '' or self:getClaimRefusal(full))
    local warning = full and tr('You have reached the maximum of %d Reroll Tokens.\nComplete tasks or reroll to make room for more.\nDo not worry, unclaimed daily tokens are never lost!', limit) or ''
    setup.rerollCount:setTooltip(warning)
    setup.rerollWarning:setVisible(full)
    -- the button moves aside so the warning has room, as in the official client
    setup.claim:setMarginLeft(full and 826 or 811)
    setup.rerollWarning:setTooltip(warning)
    setup.difficulty:setCurrentOptionByData(self.bountyDifficulty, true)
end

-- why the daily token cannot be claimed (BountyTaskSetupPanel of the official 15.40). An executable that does not
-- hand over the mode of the server leaves the count of tokens to tell
function TaskBoardController:getClaimRefusal(full)
    local mode = self.rerollMode or (full and REROLL_LIMIT_REACHED or REROLL_ALREADY_CLAIMED)
    if mode == REROLL_ALREADY_CLAIMED then
        return tr('Already claimed today.')
    elseif mode == REROLL_LIMIT_REACHED then
        return tr('Limit reached.')
    end
    return tr('No reroll tokens.')
end

function TaskBoardController:renderBounty()
    self:renderBountyTasks()
    self:renderRerollControls()
    self:renderTalismans()
    addCurrencyTooltips(self.ui)
end

-- The Elite state comes right before each board: both packets are drawn once, on the next frame
function TaskBoardController:queueBountyRender()
    if not self:getPanel('bounty') then
        return
    end
    self:scheduleEvent(function()
        self:renderBounty()
    end, 0, 'renderBounty')
end

--  Server data handler

function TaskBoardController:onBountyServerData(header, monsters, talisman)
    -- 15.40: the Elite option, its tasks and the Reroll Token limit come with the bounty packet
    local data = self:officialEliteData()
    data.enabled = tonumber(header.eliteEnabled) == 1
    data.rerollLimit = tonumber(header.rerollLimit) or data.rerollLimit
    local player = g_game.getLocalPlayer()
    data.points = player and player:getResourceBalance(ResourceTypes.ELITE_BOUNTY_POINTS) or data.points
    data.tasks = {}
    for _, m in ipairs(monsters) do
        data.tasks[(tonumber(m.taskIndex) or 0) + 1] = {
            elite = tonumber(m.isElite) == 1,
            points = tonumber(m.elitePoints) or 0,
            dust = tonumber(m.dust) or 0
        }
    end

    local rerollPoints = tonumber(header.rerollPoints) or 0

    self.rerollPoints = rerollPoints
    -- the engine already translates the server state: 1 only when there is a token to claim
    self.claimDailyAvailable = tonumber(header.claimDaily) == 1
    self.rerollMode = tonumber(header.rerollMode)
    self.bountyDifficulty = tonumber(header.difficulty) or 1

    local tasks = {}
    for _, m in ipairs(monsters) do
        local raceId = tonumber(m.raceId) or 0
        local currentKills = tonumber(m.currentKills) or 0
        local totalKills = tonumber(m.totalKills) or 0
        local isActive = tonumber(m.isActive) == 1
        local raceData = raceId > 0 and g_things.getRaceData(raceId) or nil
        local name = titleCase(raceData and raceData.name or 'Unknown')
        if #name > 28 then
            name = name:sub(1, 28) .. '...'
        end

        table.insert(tasks, {
            taskIndex = tonumber(m.taskIndex) or 0,
            raceId = raceId,
            name = name,
            outfit = raceData and raceData.outfit or nil,
            current = currentKills,
            total = totalKills,
            rarity = tonumber(m.rarity) or 0,
            xp = comma_value(tonumber(m.rewardXp) or 0),
            points = tostring(tonumber(m.rewardPoints) or 0),
            reroll = tostring(tonumber(m.rewardReroll) or 0),
            isActive = isActive,
            canClaim = tonumber(m.canClaim) == 1,
            isEscalated = tonumber(m.isEscalated) == 1,
            isBestiaryCompleted = tonumber(m.isBestiaryCompleted) == 1
        })
    end
    self.bountyTasks = tasks

    local talismans = {}
    for index = 1, 4 do
        local stat = type(talisman) == 'table' and talisman[index] or nil
        if stat then
            -- Values in hundredths of percent; no next value means the path is maxed
            local currentValue = (tonumber(stat.currentValue) or 0) / 100
            local nextValue = (tonumber(stat.nextValue) or 0) / 100
            local upgradeCost = tonumber(stat.upgradeCost) or 0
            local isMaxed = nextValue == 0
            table.insert(talismans, {
                current = tr('Current: %s %%', string.format('%g', currentValue)),
                buttonText = isMaxed and tr('Max') or tr('Upgrade to %s %%', string.format('%g', nextValue)),
                cost = upgradeCost,
                statType = index - 1,
                isMaxed = isMaxed
            })
        end
    end
    self.talismans = talismans

    self.bountyRewardPending = false
    for _, task in ipairs(self.bountyTasks) do
        if task.canClaim then
            self.bountyRewardPending = true
        end
    end
    self:updateButtonHighlight()

    self:queueBountyRender()
    self:updateBountyTracker(monsters)
end

--  Actions

function TaskBoardController:rerollMonsters()
    if self.rerollPoints <= 0 then
        return
    end
    -- only an active task loses progress; a reroll otherwise just draws three new creatures
    local active = false
    for _, task in ipairs(self.bountyTasks) do
        active = active or task.isActive
    end
    local message = active and tr('Rerolling tasks will reset your current progress. Continue?') or
                        tr('Do you want to use 1 Reroll Token to get new tasks?')
    self:confirm(tr('Reroll Tasks'), message, function()
        g_game.bountyTaskAction(BOUNTY_ACTION_REROLL, 0)
    end, tr('Yes'), tr('No'), true)
end

function TaskBoardController:selectTask(taskIndex)
    g_game.bountyTaskAction(BOUNTY_ACTION_SELECT, tonumber(taskIndex) or 0)
end

function TaskBoardController:claimDaily()
    if self.claimDailyAvailable then
        g_game.bountyTaskAction(BOUNTY_ACTION_CLAIM_DAILY, 0)
    end
end

function TaskBoardController:claimReward()
    g_game.bountyTaskAction(BOUNTY_ACTION_CLAIM_REWARD, 0)
end

function TaskBoardController:changeDifficulty(difficultyId)
    local id = tonumber(difficultyId)
    if id then
        g_game.bountyTaskAction(BOUNTY_ACTION_CHANGE_DIFFICULTY, id)
    end
end

function TaskBoardController:upgradeTalisman(statType)
    g_game.bountyTalismanUpgrade(statType)
end

--  Preview of a creature or item inside a TaskBoardPreview

-- Sets the outfit of a UICreature and keeps it walking in place
function TaskBoardController:animateCreature(widget, outfit)
    widget:setOutfit(outfit)
    local creature = widget:getCreature()
    if creature then
        creature:setStaticWalking(1000)
    end
end

function TaskBoardController:setPreviewOutfit(preview, outfit)
    -- a race the client does not know comes with an empty outfit (type 0): a UICreature given it keeps an invalid
    -- thing and logs "Invalid thing type client id 0" at every frame, so it is treated as no outfit
    if outfit and (outfit.type or 0) == 0 and (outfit.auxType or 0) == 0 then
        outfit = nil
    end
    preview.item:setVisible(false)
    preview.image:setVisible(false)
    preview.creature:setVisible(outfit ~= nil)
    if outfit then
        self:animateCreature(preview.creature, outfit)
    end
end

--  Tracker helpers

function TaskBoardController:updateBountyTracker(monsters)
    if not Tracker or not Tracker.Bounty then
        return
    end
    local activeMonster = nil
    for _, m in ipairs(monsters) do
        if tonumber(m.isActive) == 1 then
            activeMonster = m
            break
        end
    end
    if not activeMonster then
        Tracker.Bounty.setInactive()
        return
    end
    local raceId = tonumber(activeMonster.raceId) or 0
    local currentKills = tonumber(activeMonster.currentKills) or 0
    local totalKills = tonumber(activeMonster.totalKills) or 0
    local isCompleted = currentKills >= totalKills and 1 or 0
    self:onBountyTrackerKillUpdate(raceId, currentKills, totalKills, isCompleted)
end

function TaskBoardController:onBountyTrackerKillUpdate(raceId, currentKills, totalKills, isCompleted)
    if not Tracker or not Tracker.Bounty then
        return
    end
    Tracker.Bounty.onKillUpdate(raceId, currentKills, totalKills, isCompleted)
end
