-- Bounty tab logic — methods added to TaskBoardController
local CARD_X = { 20, 326, 632 }
local CARD_Y = 10
local TALISMAN_X = { 46, 277, 508, 739 }
local TALISMAN_Y = 32
local IMAGES = '/game_taskboard/assets/images/'

-- The bitmap fonts are Latin-1/cp1252: byte 149 is the bullet
local BULLET = string.char(149)

local HELP_SETUP = 'Select one of three Bounty tasks to complete and earn a reward.\n\nTasks are grouped by difficulty:\n\n   Beginner tasks include easy creatures.\n   Adept tasks include easy and medium creatures.\n   Expert tasks include medium and hard creatures.\n   Master tasks include hard and challenging creatures.\n\nYou can change the difficulty at any time, but it only takes effect\nwhen selecting your next task.\n\nUse the Preferred List to customise which tasks can appear when\nyou roll.\n\nTasks can be re-rolled using Reroll Tokens. One token can be\nclaimed for free each day. You can store up to 10 Reroll Tokens at\na time.\n\nThere is a chance for Silver and Gold tasks to appear, which grant\ngreater rewards.'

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

    -- The 15.25 protocol has no Elite option: only the server state can mark the box
    setup.elite.onCheckChange = function(widget, checked)
        if checked ~= self.eliteActive then
            widget:setChecked(self.eliteActive)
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

    self:setPreviewOutfit(card.preview, task.outfit)
    card.kills:setText(tr('%d / %d kills', task.current, task.total))

    card.bulletXp:setText(BULLET)
    card.bulletPoints:setText(BULLET)
    card.bulletReroll:setText(BULLET)
    card.xp:setText(task.xp .. ' XP')
    card.points:setText(task.points)
    card.reroll:setText(task.reroll)

    local elite = self.eliteActive
    card.eliteMark:setVisible(elite)
    if elite then
        card.elitePoints:setText(', ' .. task.elitePoints)
        card.dust:setText(tr('and %d', task.dust))
    end
    for _, id in ipairs({ 'elitePoints', 'elitePointsIcon', 'dust', 'dustIcon' }) do
        card[id]:setVisible(elite)
    end

    local button = card.action
    if task.isCompleted then
        button:setText(tr('Completed'))
        button:setEnabled(false)
    elseif task.canClaim then
        button:setText(tr('Claim Reward'))
        button.onClick = function()
            self:claimReward()
        end
    elseif task.isActive then
        button:setText(tr('In Progress'))
        button:setEnabled(false)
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
        if task.isCompleted or task.canClaim then
            hasFinishedTask = true
        end
    end

    setup.elite:setChecked(self.eliteActive)
    setup.eliteIcon:setOpacity(self.eliteActive and 1 or 0.4)
    if self.eliteActive then
        setup.elite:setTooltip('')
    end
    setup.rerollCount.value:setText(self.rerollPoints)
    -- A reroll abandons the active task, but a finished one must be claimed first
    setup.reroll:setEnabled(self.rerollPoints > 0 and not hasFinishedTask)
    setup.claim:setEnabled(self.claimDailyAvailable)
    setup.claimIcon:setOpacity(self.claimDailyAvailable and 1 or 0.4)
    setup.rerollCount:setTooltip(self.claimDailyWarning and
        tr('You have reached the maximum of 10 Reroll Tokens.\nComplete tasks or reroll to make room for more.\nDo not worry, unclaimed daily tokens are never lost!') or '')
    setup.difficulty:setCurrentOptionByData(self.bountyDifficulty, true)
end

function TaskBoardController:renderBounty()
    self:renderBountyTasks()
    self:renderRerollControls()
    self:renderTalismans()
end

--  Server data handler

function TaskBoardController:onBountyServerData(header, monsters, talisman)
    local rerollPoints = tonumber(header.rerollPoints) or 0
    local claimDaily = tonumber(header.claimDaily) or 0

    self.claimDailyServerAvailable = claimDaily == 1
    self.rerollPoints = rerollPoints
    self.claimDailyAvailable = self.claimDailyServerAvailable and rerollPoints < REROLL_TOKEN_CAP
    self.claimDailyWarning = rerollPoints >= REROLL_TOKEN_CAP
    self.bountyDifficulty = tonumber(header.difficulty) or 1
    -- Absent in the 15.25 protocol (see onBountyTaskData in protocolgameparse.cpp)
    self.eliteActive = (tonumber(header.elite) or 0) == 1

    local tasks = {}
    for _, m in ipairs(monsters) do
        local raceId = tonumber(m.raceId) or 0
        local currentKills = tonumber(m.currentKills) or 0
        local totalKills = tonumber(m.totalKills) or 0
        local isActive = tonumber(m.isActive) == 1
        local isCompleted = tonumber(m.isCompleted) == 1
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
            elitePoints = tonumber(m.rewardElitePoints) or 0,
            dust = tonumber(m.rewardDust) or 0,
            isActive = isActive,
            isCompleted = isCompleted,
            canClaim = not isCompleted and isActive and currentKills >= totalKills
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
                buttonText = isMaxed and tr('Maxed') or tr('Upgrade to %s %%', string.format('%g', nextValue)),
                cost = upgradeCost,
                statType = index - 1,
                isMaxed = isMaxed
            })
        end
    end
    self.talismans = talismans

    self:renderBounty()
    self:updateBountyTracker(monsters)
end

--  Actions

function TaskBoardController:rerollMonsters()
    if self.rerollPoints <= 0 then
        return
    end
    local message = tr('Do you want to reroll your bounty tasks? This will consume 1 reroll token.')
    for _, task in ipairs(self.bountyTasks) do
        if task.isActive then
            message = tr('Do you want to abandon your current task and get new ones? This will consume 1 reroll token.')
        end
    end
    self:confirm(tr('Reroll Tasks'), message, function()
        g_game.bountyTaskAction(BOUNTY_ACTION_REROLL, 0)
    end)
end

function TaskBoardController:selectTask(taskIndex)
    g_game.bountyTaskAction(BOUNTY_ACTION_SELECT, tonumber(taskIndex) or 0)
end

function TaskBoardController:claimReward()
    self:confirm(tr('Claim Reward'), tr('Claim reward for completing the bounty task?'), function()
        g_game.bountyTaskAction(BOUNTY_ACTION_CLAIM_REWARD, 0)
    end)
end

function TaskBoardController:changeDifficulty(difficultyId)
    local id = tonumber(difficultyId)
    if id then
        g_game.bountyTaskAction(BOUNTY_ACTION_CHANGE_DIFFICULTY, id)
    end
end

function TaskBoardController:claimDaily()
    if self.claimDailyAvailable then
        g_game.bountyTaskAction(BOUNTY_ACTION_CLAIM_DAILY, 0)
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
