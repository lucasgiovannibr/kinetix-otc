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
    BlessingController:registerEvents(g_game, {
        onUpdateBlessDialog = onUpdateBlessDialog
    })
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

-- frame of rcc images/blessings/blessings-icons.png (576x64, 9 frames of 64) for each blessing bit of the 0x9B;
-- frame 0 is empty (order of client.exe 140134860)
local ICON_FRAME = {
    [Blessings.Adventurer] = 0,
    [Blessings.EmbraceOfTibia] = 1,
    [Blessings.FireOfSuns] = 2,
    [Blessings.WisdomOfSolitude] = 3,
    [Blessings.SpiritualShielding] = 4,
    [Blessings.SparkOfPhoenix] = 5,
    [Blessings.HeartOfMountain] = 6,
    [Blessings.BloodOfMountain] = 7,
    [Blessings.TwistOfFate] = 8,
}
local ICON_SIZE = 64

-- official texts (client.en.qm blessings_dialog_*); %1/%2 of the .qm are the %s below. The red is
-- <font color='#F75F5F'> of the .qm = TibiaStyle.red1 ($color-red1, TibiaTextWarning)
local TEXTS = {
    nopremiumPromoted = "If your account had Premium status, your XP loss would be %s lower.",
    nopremiumUnpromoted = "If your character were promoted your account had Premium status, your XP loss would be %s lower.",
    premiumPromoted = "Your character is promoted and your account has Premium status. As a result, your XP loss is reduced by %s.",
    premiumUnpromoted = "If your character were promoted, your XP loss would be %s lower.",
    pvpRange = "Depending on the fair fight rules, you will lose between %s and %s less XP and skill points upon your next PvP death.",
    pvpSingle = "You will lose %s less XP and skill points upon you next PvP death.",
    pve = "You will lose %s less XP and skill points upon your next PvE death.",
    backpackLoss = "There is a %s chance that you will lose your equipped container on your next death.",
    backpackLossPvpPve = "There is a %s chance that you will lose your equipped container on your next PvP death. The chance to lose an equipped container in your next PvE death amounts to %s.",
    itemsLossPvpPve = "There is a %s chance that you will lose items upon your next PvP death. The chance to lose an item in your next PvE death amounts to %s.",
    itemsLoss = "There is a %s chance that you will lose items upon your next death.",
    hasSkull = "As long as you have a red or black skull, you will lose all items upon your next death.",
    amuletOfLoss = "You are protected by an Amulet of Loss. You will not lose any items upon your next death.",
    amuletDisabledBySkull = "As long as you are marked with a red or black skull, you will lose all items whenever you die, even if you are wearing an Amulet of Loss.",
    adventurer = "You are protected by the Adventurer's Blessing. If you die in a PvP fight, you will not lose any items, experience and skill points. But beware! As soon as your character attacks another character first or reaches level 21 for the first time, the blessing will be lost for good.",
    chargesValue = "%d (%d)",
    chargesTooltip = "You own this blessing %d x. %d of them have been bought in the Store.",
}

-- unicode bullet of the QML ("\u2022") is char 149 of the font code page
local BULLET = string.char(149)

-- colour of a TibiaText* style, so no hex lives here
local function styleColor(style, fallback)
    local node = g_ui.getStyle(style)
    return node and node.color or fallback
end

local function red(value)
    return string.format("{%s, %s}", value, styleColor('TibiaTextWarning', '#F75F5F'))
end

-- the frames are laid out in a column (BlessingsDialog.qml ColumnLayout, spacing marginUnrelated): the penalty
-- frame follows its lines and the window follows the frames; the history takes the place of the three frames
local CAPTION_AND_MARGINS = 17 + 2 * 10
local function relayout()
    if not window then
        return
    end
    local penalty = window.penalty
    local height = window.penalty.lines:getHeight() + CAPTION_AND_MARGINS
    penalty:setHeight(height)
    window.history:setHeight(window.record:getHeight() + window.promotion:getHeight() + height + 2 * 10)
    -- top of the record + the three frames + separator and buttons + bottom border
    window:setHeight(window.record:getMarginTop() + window.history:getHeight() + 10 + 2 + 10 +
        window.closeButton:getHeight() + 16)
end

local function setView(history)
    window.record:setVisible(not history)
    window.promotion:setVisible(not history)
    window.penalty:setVisible(not history)
    window.history:setVisible(history)
    window.historyButton:setText(history and tr("Back") or tr("History"))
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
        window.penalty.lines.onGeometryChange = relayout
        -- columns of BlessingsDialog.qml l.214-237 (date_column_header, blessings_dialog_history_event_header)
        window.history.table:setColumns({ { text = tr("Date"), width = 150 }, { text = tr("Event"), width = 395 } })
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
    if UIDialogStack.bringToFront(window) then
        return
    end
    if window and window:isVisible() then
        hide()
    else
        show()
    end
end

function getWindow()
    return window
end

local function blessingName(flag)
    for _, blessing in ipairs(BLESSINGS_LIST) do
        if blessing.flag == flag then
            return tr(blessing.name)
        end
    end
    return ""
end

-- requestOpenStoreWithBlessingOffer: each blessing has its fixed Store offer (STORE_OFFER_DEEPLINK)
local BLESSING_OFFERS = {
    [0x02] = StoreOfferLink.TwistOfFate,
    [0x04] = StoreOfferLink.WisdomOfSolitude,
    [0x08] = StoreOfferLink.SparkOfPhoenix,
    [0x10] = StoreOfferLink.FireOfSuns,
    [0x20] = StoreOfferLink.SpiritualShielding,
    [0x40] = StoreOfferLink.EmbraceOfTibia,
    [0x80] = StoreOfferLink.HeartOfMountain,
    [0x100] = StoreOfferLink.BloodOfMountain,
}

local function openStoreBlessings(flag)
    local offer = BLESSING_OFFERS[flag]
    if offer then
        modules.game_store.openOfferLink(offer)
    else
        modules.game_store.openCategoryLink(StoreCategoryLink.Blessings)
    end
end

local function fillEntries(blesses)
    local entries = window.record.entries
    entries:destroyChildren()
    for _, entry in ipairs(blesses) do
        if entry.blessBitwise ~= Blessings.Adventurer then
            local widget = g_ui.createWidget("BlessEntry", entries)
            local frame = ICON_FRAME[entry.blessBitwise] or 0
            widget.slot.icon:setImageClip({ x = frame * ICON_SIZE, y = 0, width = ICON_SIZE, height = ICON_SIZE })
            widget.slot:setTooltip(blessingName(entry.blessBitwise))
            -- blessingCharges = the u8 count, blessingChargesFromStore = the u8 store count
            local charges = entry.playerBlessCount
            local owned = charges > 0
            widget.slot.dither:setVisible(not owned)
            widget.count:setVisible(owned)
            widget.store:setVisible(not owned)
            if owned then
                widget.count:setText(string.format(TEXTS.chargesValue, charges, entry.store))
                widget.count:setTooltip(tr(TEXTS.chargesTooltip, charges, entry.store))
            end
            widget.store.onClick = function() openStoreBlessings(entry.blessBitwise) end
        end
    end
end

-- equipPvpLoss and equipPveLoss (client.exe 140660c70): 255 = everything is lost (skull); any other value is the chance
-- of the container and a tenth of it, rounded down, the one of the items
local function equipmentLoss(value)
    if value == 255 then
        return 100, 100
    end
    return value, math.floor(value / 10)
end

-- Adventurer's Blessing: its entry comes in the list of the 0x9B, but has no icon in the record
local function hasAdventurer(blesses)
    for _, entry in ipairs(blesses) do
        if entry.blessBitwise == Blessings.Adventurer and entry.playerBlessCount > 0 then
            return true
        end
    end
    return false
end

-- the lines of deathPenaltyText (client.exe 1402e4d10): XP in PvP and in PvE, container, items, Adventurer's Blessing,
-- Amulet of Loss and skull. The chances show in every case
function BlessingController.penaltyLines(data)
    local lines = {}
    local function add(...)
        lines[#lines + 1] = tr(...)
    end
    local function percent(value)
        return red(value .. "%")
    end
    if data.pvpMinXpLoss == data.pvpMaxXpLoss then
        add(TEXTS.pvpSingle, percent(data.pvpMinXpLoss))
    else
        add(TEXTS.pvpRange, red(data.pvpMinXpLoss), percent(data.pvpMaxXpLoss))
    end
    add(TEXTS.pve, percent(data.pveExpLoss))

    local containerPvp, itemsPvp = equipmentLoss(data.equipPvpLoss)
    local containerPve, itemsPve = equipmentLoss(data.equipPveLoss)
    if containerPvp == containerPve then
        add(TEXTS.backpackLoss, percent(containerPvp))
    else
        add(TEXTS.backpackLossPvpPve, percent(containerPvp), percent(containerPve))
    end
    if itemsPvp == itemsPve then
        add(TEXTS.itemsLoss, percent(itemsPvp))
    else
        add(TEXTS.itemsLossPvpPve, percent(itemsPvp), percent(itemsPve))
    end

    if hasAdventurer(data.blesses) then
        add(TEXTS.adventurer)
    end
    local skull = (data.skull or 0) ~= 0
    if (data.aol or 0) ~= 0 then
        add(skull and TEXTS.amuletDisabledBySkull or TEXTS.amuletOfLoss)
    end
    if skull then
        add(TEXTS.hasSkull)
    end
    return lines
end

-- promotionLossReductionText (blessings_dialog_[no]premium_[un]promoted)
function BlessingController.promotionText(premium, promoted, reduction)
    local value = red(reduction .. "%")
    if premium then
        return tr(promoted and TEXTS.premiumPromoted or TEXTS.premiumUnpromoted, value)
    end
    return tr(promoted and TEXTS.nopremiumPromoted or TEXTS.nopremiumUnpromoted, value)
end

function onUpdateBlessDialog(data)
    if not window then
        return
    end

    fillEntries(data.blesses)

    -- the packet carries "is promoted" first and the reduction of the promotion after it
    local promoted = data.premium ~= 0
    local player = g_game.getLocalPlayer()
    local premium = player ~= nil and player:isPremium() == true
    window.promotion.status:setColoredText(BlessingController.promotionText(premium, promoted, data.promotion))

    local button = window.promotion.premium
    button:setOn(premium)
    button:setEnabled(not premium)

    local lines = window.penalty.lines
    lines:destroyChildren()
    for _, text in ipairs(BlessingController.penaltyLines(data)) do
        local line = g_ui.createWidget("BlessPenaltyLine", lines)
        line.bullet:setText(BULLET)
        line:setColoredText(text)
    end
    relayout()

    local historyTable = window.history.table
    historyTable:clearData()
    -- the u8 says how the blessing changed: 0 lost by death and 5 used by the Death Redemption are losses, drawn in
    -- TibiaStyle.red1; 1 NPC, 2 charm, 3 Store, 4 compensation and 6 refund are gains (blessingWasGained, 140134cc0)
    -- (BlessingsDialog.qml: red also on the chosen row, so the colour comes from the cell style)
    for _, entry in ipairs(data.logs) do
        local lost = entry.colorMessage == 0 or entry.colorMessage == 5
        local row = historyTable:addRow({ os.date("%Y-%m-%d, %H:%M:%S", entry.timestamp),
            { text = entry.historyMessage, style = lost and 'TibiaTableCellWarning' or nil } })
        -- the cells are phantom: the full message (cut with "...") is the tooltip of the row
        if row then
            row:setTooltip(entry.historyMessage)
        end
    end
end

function BlessingController:onClickSendStore()
    modules.game_store.openCategoryLink(StoreCategoryLink.PremiumTime)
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
        blessedButton:setTooltip(tr('You are currently not protected by any blessing.'))
    else
        local lines = {tr('You are protected by the following blessings:')}
        for _, blessing in ipairs(BLESSINGS_LIST) do
            if Bit.hasBit(blessings, blessing.flag) then
                lines[#lines + 1] = '- ' .. tr(blessing.name)
            end
        end
        blessedButton:setTooltip(table.concat(lines, '\n'))
    end
    local image = VISUAL_STATE_IMAGES[blessVisualState]
    if image then
        blessedButton:setImageSource(image)
    end
end
