BlessingController = Controller:new()

local BLESSINGS_LIST = {
    { flag = Blessings.Adventurer,         name = "Adventurer's Blessing" },
    { flag = Blessings.TwistOfFate,        name = "Twist of Fate"         },
    { flag = Blessings.WisdomOfSolitude,   name = "Wisdom of Solitude"    },
    { flag = Blessings.SparkOfPhoenix,     name = "Spark of the Phoenix"  },
    { flag = Blessings.FireOfSuns,         name = "Fire of the Suns"      },
    { flag = Blessings.SpiritualShielding, name = "Spiritual Shielding"   },
    { flag = Blessings.EmbraceOfTibia,     name = "Embrace of Tibia"      },
    { flag = Blessings.HeartOfMountain,    name = "Heart of the Mountain" },
    { flag = Blessings.BloodOfMountain,    name = "Blood of the Mountain" },
}

local GLOWSTATE ={
    Disabled = 1,
    Normal = 2,
    Green = 3
}

local VISUAL_STATE_IMAGES = {
    [GLOWSTATE.Disabled] = '/images/inventory/button_blessings_grey',
    [GLOWSTATE.Normal] = '/images/inventory/button_blessings_gold',
    [GLOWSTATE.Green] = '/images/inventory/button_blessings_green',
}

function BlessingController:onInit()
    BlessingController:registerEvents(LocalPlayer, {
        onBlessingsChange = onBlessingsChange
    })
end

function BlessingController:onTerminate()
    hide()
end

function BlessingController:onGameStart()
    if g_game.getClientVersion() >= 1000 then
        BlessingController:registerEvents(g_game, {
            onUpdateBlessDialog = onUpdateBlessDialog
        })
    else
        BlessingController:scheduleEvent(function()
            g_modules.getModule("game_blessing"):unload()
        end, 100, "unloadModule")
    end
end

function BlessingController:onGameEnd()
    -- leaving the game: nothing to bring back
    forgetCovered()
    hide()
end

function BlessingController:close()
    hide()
end

-- the window of the 10.00+ clients (blessing.otui)
local window = nil
local RED = "#f75f5f"
-- bullet of the font code page
local BULLET = string.char(149)

local function setView(history)
    window.record:setVisible(not history)
    window.promotion:setVisible(not history)
    window.penalty:setVisible(not history)
    window.history:setVisible(history)
    window.historyButton:setText(history and "Back" or "History")
end

function BlessingController:showHistory()
    if window then
        setView(not window.history:isVisible())
    end
end

-- the Cyclopedia is put away while this window is open, so the two never overlap, and comes back on
-- the same view when it closes
local covered = nil

function forgetCovered()
    covered = nil
end

local function putAwayCyclopedia()
    local cyclopedia = modules.game_cyclopedia
    local ui = cyclopedia and cyclopedia.controllerCyclopedia and cyclopedia.controllerCyclopedia.ui
    if ui and ui:isVisible() then
        ui:hide()
        covered = ui
    end
end

local function bringBackCyclopedia()
    local ui = covered
    covered = nil
    if not ui or ui:isDestroyed() or ui:isVisible() then
        return
    end
    ui:show()
    ui:raise()
    ui:focus()
    modules.game_cyclopedia.Cyclopedia.watchBalances()
end

function show()
    putAwayCyclopedia()
    if not window then
        window = g_ui.loadUI("blessing", g_ui.getRootWidget())
        for _, id in ipairs({ "fightRules", "expLoss", "containerLoss", "equipmentLoss" }) do
            window.penalty[id .. "Bullet"]:setText(BULLET)
        end
        local header = window.history:recursiveGetChildById("header")
        header.date:setText("Date")
        header.event:setText("Event")
    end
    setView(false)
    window:show()
    window:raise()
    window:focus()
    g_game.requestBless()
end

function hide()
    if window then
        window:destroy()
        window = nil
        bringBackCyclopedia()
    end
end

function toggle()
    if window and window:isVisible() then
        hide()
    else
        show()
    end
end

local function red(value)
    return string.format("{%s, %s}", value, RED)
end

function onUpdateBlessDialog(data)
    if not window then
        return
    end

    local entries = window.record.entries
    entries:destroyChildren()
    for i, entry in ipairs(data.blesses) do
        local widget = g_ui.createWidget("BlessEntry", entries)
        local owned = entry.playerBlessCount + entry.store
        widget.icon:setImageSource("/game_blessing/images/" .. (owned >= 1 and (i .. "_on") or i))
        widget.count:setText(entry.playerBlessCount .. " (" .. entry.store .. ")")
        for _, blessing in ipairs(BLESSINGS_LIST) do
            if blessing.flag == entry.blessBitwise then
                widget:setTooltip(blessing.name)
                break
            end
        end
    end

    -- the packet carries "is promoted" first and the reduction of the promotion after it
    local promoted = data.premium ~= 0
    local reduction = data.promotion
    local player = g_game.getLocalPlayer()
    local premium = player and player:isPremium() == true
    local status
    if not premium then
        status = "If your account had Premium status, your XP loss would be " .. red(reduction .. "%") .. "\nlower."
    elseif promoted then
        status = "Your character is promoted and your account has Premium\nstatus. As a result, your XP loss is reduced by " ..
            red(reduction .. "%") .. "."
    else
        status = "Your account has Premium status. Promote your character to\nreduce your XP loss by " ..
            red(reduction .. "%") .. "."
    end
    window.promotion.status:setColoredText(status)

    local button = window.promotion.premium
    if premium then
        button:setImageSource("/images/ui/getpremium")
        button:setImageClip({ x = 0, y = 74, width = 128, height = 37 })
    else
        button:setImageSource("/game_blessing/images/premium-only")
        button:setImageClip({ x = 0, y = 0, width = 128, height = 37 })
    end

    local penalty = window.penalty
    penalty.fightRules:setColoredText("Depending on the fair fight rules, you will lose between " ..
        red(data.pvpMinXpLoss) .. " and " .. red(data.pvpMaxXpLoss .. "%") ..
        " less XP and skill\npoints upon your next PvP death.")
    penalty.expLoss:setColoredText("You will lose " .. red(data.pveExpLoss .. "%") ..
        " less XP and skill points upon your next PvE death.")
    penalty.containerLoss:setColoredText("There is a " .. red(data.equipPvpLoss .. "%") ..
        " chance that you will lose your equipped container on your next\ndeath.")
    penalty.equipmentLoss:setColoredText("There is a " .. red(data.equipPveLoss .. "%") ..
        " chance that you will lose items upon your next death.")

    local rows = window.history:recursiveGetChildById("rows")
    rows:destroyChildren()
    for index, entry in ipairs(data.logs) do
        local row = g_ui.createWidget("BlessHistoryRow", rows)
        row:setBackgroundColor(index % 2 == 1 and "#484848" or "#414141")
        row.date:setText(os.date("%Y-%m-%d, %H:%M:%S", entry.timestamp))
        row.event:setText(entry.historyMessage)
        row:setTooltip(entry.historyMessage)
    end
end

function BlessingController:onClickSendStore()
    modules.game_store.openShortcut(function()
        g_game.requestStoreOffers("Premium Time", "", 0, 1)
    end)
end

function onBlessingsChange(player, blessings, oldBlessings, blessVisualState)
    local hasAdventurerBlessing = Bit.hasBit(blessings, Blessings.Adventurer)
    if hasAdventurerBlessing ~= Bit.hasBit(oldBlessings, Blessings.Adventurer) then
        modules.game_inventory.toggleAdventurerStyle(hasAdventurerBlessing)
    end
    local blessedButton = modules.game_inventory.getButtonBlessings()
    if not blessedButton then
        return
    end
    if blessings == Blessings.None then
        blessedButton:setTooltip('You are currently not protected by any blessing.')
    else
        local lines = {'You are protected by the following blessings:'}
        for _, blessing in ipairs(BLESSINGS_LIST) do
            if Bit.hasBit(blessings, blessing.flag) then
                lines[#lines + 1] = '- ' .. blessing.name
            end
        end
        blessedButton:setTooltip(table.concat(lines, '\n'))
    end
    local image = VISUAL_STATE_IMAGES[blessVisualState]
    if image then
        blessedButton:setImageSource(image)
    end
end
