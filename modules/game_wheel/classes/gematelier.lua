-- Gem Atelier: the eight vessels, the revealed gems and the gem revelation.
GemAtelier = {}

GemRevealPrice = {
    [0] = 125000,  -- Lesser
    [1] = 1000000, -- Regular
    [2] = 6000000  -- Greater
}

-- Reshape rerolls one mod of a gem. Cost per mod: gold and lesser or greater fragments.
-- One click, no confirmation: 0xE7 action 2 with the gem id and the mod (0..2). The server rolls
-- the new mod and sends the wheel window again.
local ACTION_RESHAPE = 2
GemReshapeCost = {
    [0] = { gold = 125000, fragments = 1, greater = false },
    [1] = { gold = 1000000, fragments = 2, greater = false },
    [2] = { gold = 5000000, fragments = 3, greater = true }
}

local GEMS_PER_PAGE = 8
local MAX_GEMS = 225
local VESSEL_X = { 5, 59, 166, 326, 380, 539, 646, 806 }
local VESSEL_WIDTH = { 52, 105, 158 }
local SOCKET_COLUMNS = 3
local SOCKET_EMPTY_GROUP = 5

local selectedGem = nil
local selectedVessel = nil
local page = 1
local destroyBox = nil

function GemAtelier.init()
    local quality = gemAtelierWindow:getChildById('qualityBox')
    quality:addOption(tr('All Qualities'))
    quality:addOption(tr('Lesser'))
    quality:addOption(tr('Regular'))
    quality:addOption(tr('Greater'))

    local function filterChanged()
        page = 1
        GemAtelier.refresh()
    end
    quality.onOptionChange = filterChanged
    gemAtelierWindow:getChildById('searchText').onTextChange = filterChanged
    gemAtelierWindow:getChildById('lockedOnly').onCheckChange = filterChanged
    gemAtelierWindow:getChildById('leftArrow').onClick = function()
        page = page - 1
        GemAtelier.refresh()
    end
    gemAtelierWindow:getChildById('rightArrow').onClick = function()
        page = page + 1
        GemAtelier.refresh()
    end
end

function GemAtelier.show()
    selectedGem = nil
    selectedVessel = nil
    page = 1
    gemAtelierWindow:getChildById('searchText'):clearText()
    gemAtelierWindow:getChildById('lockedOnly'):setChecked(false)
    gemAtelierWindow:getChildById('qualityBox'):setCurrentIndex(1, true)
    GemAtelier.refresh()
end

function GemAtelier.terminate()
    if destroyBox then
        destroyBox:destroy()
        destroyBox = nil
    end
end

function GemAtelier.getGemDataById(id)
    if type(id) ~= 'number' or id < 0 then
        return nil
    end
    for _, gem in pairs(WheelOfDestiny.atelierGems or {}) do
        if gem.gemID == id then
            return gem
        end
    end
    return nil
end

-- the highest unlocked grade of a mod applies, whatever the grades before it
function GemAtelier.getEffectiveLevel(gemData, modID, supreme)
    local upgrades = supreme and WheelOfDestiny.supremeModsUpgrade or WheelOfDestiny.basicModsUpgrade
    return upgrades[modID] or 0
end

-- each filled Gem Vessel perk grants one point of damage and healing
function GemAtelier:getDamageAndHealing()
    return GemVessels.unlockedVessels()
end

-- ---------------------------------------------------------------- helpers

local function gemName(quality)
    local info = GemVocations[WheelOfDestiny.vocationId]
    return info and info[quality].name:gsub(' %(x 0%)', '') or ''
end

local function gemItemId(quality)
    local info = GemVocations[WheelOfDestiny.vocationId]
    return info and info[quality].id or 0
end

local function gemMods(gem)
    local mods = { { id = gem.lesserBonus, supreme = false } }
    if gem.gemType >= 1 then
        table.insert(mods, { id = gem.regularBonus, supreme = false })
    end
    if gem.gemType >= 2 then
        table.insert(mods, { id = gem.supremeBonus, supreme = true })
    end
    return mods
end

local function modTier(mod)
    local upgrades = mod.supreme and WheelOfDestiny.supremeModsUpgrade or WheelOfDestiny.basicModsUpgrade
    return upgrades and upgrades[mod.id] or 0
end

local function modText(mod)
    local data = Workshop.getDataByBonus(mod.id, mod.supreme)
    if data then
        -- the highest unlocked grade of a mod always applies
        return Workshop.getBonusDescription(data, modTier(mod))
    end
    local list = mod.supreme and SupremeGemDescription or RegularGemDescription
    return list[mod.id] and list[mod.id].text or ''
end

-- Supreme mods 0..3 are drawn 30x30 in the bottom-left of their 35x35 cell, so they need their own
-- crop to sit centered like the others. Returns widget size and image-clip string.
function SupremeIconClip(id)
    if id <= 3 then
        return 30, (id * 35) .. ' 5 30 30'
    end
    return 35, (id * 35) .. ' 0 35 35'
end

-- Applies size, crop and the centering margins of a supreme icon widget. Icons 4+ carry the grade badge
-- in the art, so their circle is bottom-left of the cell and needs the nudge; 0..3 are already cropped.
function SetSupremeIcon(widget, id)
    local size, clip = SupremeIconClip(id)
    widget:setSize({ width = size, height = size })
    widget:setImageClip(clip)
    widget:setMarginLeft(size == 35 and 3 or 0)
    widget:setMarginBottom(size == 35 and 2 or 0)
end

local function drawMod(parent, mod, grey)
    local widget = g_ui.createWidget('AtelierMod', parent)
    widget:setImageClip((modTier(mod) * 50) .. ' 0 50 50')
    local icon = widget:getChildById('icon')
    icon:setImageSource('/images/game/wheel/icons-skillwheel-' .. (mod.supreme and 'suprememods' or 'basicmods'))
    if mod.supreme then
        SetSupremeIcon(icon, mod.id)
    else
        icon:setSize({ width = 30, height = 30 })
        icon:setImageClip((mod.id * 30) .. ' 0 30 30')
    end
    widget:setTooltip(modText(mod))
    if grey then
        widget:setImageShader('image_black_white')
        icon:setImageShader('image_black_white')
    end
    return widget
end

local function matchesSearch(gem, text)
    if text == '' then
        return true
    end
    text = text:lower()
    if gemName(gem.gemType):lower():find(text, 1, true) then
        return true
    end
    for _, mod in ipairs(gemMods(gem)) do
        if modText(mod):lower():find(text, 1, true) then
            return true
        end
    end
    return false
end

local function filteredGems()
    local widget = gemAtelierWindow
    local quality = widget:getChildById('qualityBox').currentIndex - 2
    local lockedOnly = widget:getChildById('lockedOnly'):isChecked()
    local text = widget:getChildById('searchText'):getText()
    local gems = {}
    for _, gem in ipairs(WheelOfDestiny.atelierGems or {}) do
        local matches = (quality < 0 or gem.gemType == quality) and (not lockedOnly or gem.locked == 1)
        if matches and matchesSearch(gem, text) then
            table.insert(gems, gem)
        end
    end
    return gems
end

-- the vessel a gem goes to: the selected one if it fits, else the first free one of its quality
local function targetVessel(gem)
    local unlocked = GemVessels.unlockedVessels()
    if selectedVessel and selectedVessel <= unlocked and GemVessels.QUALITY[selectedVessel] == gem.gemType then
        return selectedVessel
    end
    for index = 1, unlocked do
        if GemVessels.QUALITY[index] == gem.gemType and (WheelOfDestiny.equipedGems[index] or -1) < 0 then
            return index
        end
    end
    return nil
end

local function vesselsChanged()
    WheelOfDestiny.configureVessels()
    WheelOfDestiny.configurePassives()
    if WheelOfDestiny.changeState == 1 or WheelOfDestiny.changeState == 2 then
        wheelWindow.apply:setEnabled(true)
        wheelWindow.ok:setEnabled(true)
    end
    GemAtelier.refresh()
end

-- ---------------------------------------------------------------- vessels

local function drawVessels()
    local panel = gemAtelierWindow:getChildById('vessels')
    panel:destroyChildren()
    local unlocked = GemVessels.unlockedVessels()
    for index, quality in ipairs(GemVessels.QUALITY) do
        local box = g_ui.createWidget('AtelierVessel', panel)
        box:setMarginLeft(VESSEL_X[index])
        box:setWidth(VESSEL_WIDTH[quality + 1])

        local id = WheelOfDestiny.equipedGems and WheelOfDestiny.equipedGems[index] or -1
        local gem = id >= 0 and GemAtelier.getGemDataById(id) or nil
        local group = gem and 0 or SOCKET_EMPTY_GROUP
        local socket = box:getChildById('socket')
        socket:setImageSource('/images/game/wheel/icons-skillwheel-sockets')
        socket:setImageClip(((group * SOCKET_COLUMNS + quality) * 34) .. ' 0 34 39')

        local item = box:getChildById('gem')
        item:setVisible(gem ~= nil)
        local mods = box:getChildById('mods')
        if gem then
            item:setItemId(gemItemId(quality))
            for _, mod in ipairs(gemMods(gem)) do
                drawMod(mods, mod, index > unlocked)
            end
        else
            for _ = 1, quality + 1 do
                g_ui.createWidget('AtelierModSlot', mods)
            end
        end

        box:getChildById('locked'):setVisible(index > unlocked)
        box:getChildById('socketBack'):setVisible(index <= unlocked)
        box:getChildById('selection'):setVisible(index == selectedVessel)
        if index > unlocked then
            box:setTooltip(tr('Fill another Gem Vessel perk in the Wheel of Destiny to unlock this vessel.'))
        else
            box:setTooltip(gem and gemName(quality) or '')
            box.onClick = function()
                selectedVessel = index
                if gem then
                    selectedGem = gem.gemID
                end
                gemAtelierWindow:getChildById('qualityBox'):setCurrentIndex(quality + 2, true)
                page = 1
                GemAtelier.refresh()
            end
        end
    end
end

-- ---------------------------------------------------------------- selected gem

local function playerGold()
    local player = g_game.getLocalPlayer()
    return player:getResourceBalance(ResourceTypes.BANK_BALANCE) + player:getResourceBalance(ResourceTypes.GOLD_EQUIPPED)
end

local function shortGold(value)
    if value >= 1000000 then
        return (value / 1000000) .. ' kk'
    end
    return (value / 1000) .. 'k'
end

local function drawModEntry(list, gem, slot, mod)
    local entry = g_ui.createWidget('AtelierModEntry', list)
    local text = modText(mod)
    local label = entry:getChildById('text')
    label:setText(text)
    label:setTooltip(text)
    drawMod(entry:getChildById('holder'), mod, false)

    local cost = GemReshapeCost[slot]
    local gold = playerGold()
    local fragments = g_game.getLocalPlayer():getResourceBalance(cost.greater and ResourceTypes.GREATER_FRAGMENT or
        ResourceTypes.LESSER_FRAGMENT)
    local goldValue = entry:getChildById('gold'):getChildById('value')
    goldValue:setText(shortGold(cost.gold))
    goldValue:setColor(gold >= cost.gold and '#c0c0c0' or '#d33c3c')
    entry:getChildById('gold'):setTooltip(comma_value(cost.gold))

    local fragment = entry:getChildById('fragment')
    fragment:getChildById('icon'):setImageSource('/images/game/wheel/icon-fragments-' ..
        (cost.greater and 'greater' or 'lesser'))
    local fragmentValue = fragment:getChildById('value')
    fragmentValue:setText(cost.fragments)
    fragmentValue:setColor(fragments >= cost.fragments and '#c0c0c0' or '#d33c3c')

    local reasons = {}
    if gold < cost.gold then
        table.insert(reasons, tr('You do not have enough gold.'))
    end
    if fragments < cost.fragments then
        table.insert(reasons, tr('You do not have enough fragments.'))
    end
    if WheelOfDestiny.changeState ~= 1 then
        table.insert(reasons, GemStaticTooltips[4])
    end
    if gem.locked == 1 then
        table.insert(reasons, tr('Unlock the gem before reshaping it.'))
    end

    local button = entry:getChildById('reshape')
    button:setEnabled(#reasons == 0)
    button:setTooltip(table.concat(reasons, '\n'))
    button.onClick = function()
        g_game.gemAction(ACTION_RESHAPE, gem.gemID, slot)
    end
end

local function drawModify()
    local panel = gemAtelierWindow:getChildById('modify')
    local gem = selectedGem and GemAtelier.getGemDataById(selectedGem) or nil
    local place = panel:getChildById('place')
    local dismantle = panel:getChildById('dismantle')
    local list = panel:getChildById('modList')
    list:destroyChildren()

    local vessel = gem and GemVessels.vesselOfGem(gem.gemID) or nil
    local target = gem and not vessel and targetVessel(gem) or nil
    local canChange = WheelOfDestiny.changeState == 1
    place:setText(vessel and tr('Remove from Vessel') or tr('Place in Vessel'))
    place:setEnabled(canChange and (vessel ~= nil or target ~= nil))
    dismantle:setVisible(true)
    dismantle:setEnabled(canChange and gem ~= nil and gem.locked ~= 1 and vessel == nil)
    if gem and not vessel and not target then
        place:setTooltip(tr('There is no free unlocked vessel for this gem.'))
    else
        place:setTooltip('')
    end

    place.onClick = function()
        if vessel then
            WheelOfDestiny.equipedGems[vessel] = -1
        elseif target then
            WheelOfDestiny.equipedGems[target] = gem.gemID
            selectedVessel = target
        end
        vesselsChanged()
    end

    dismantle.onClick = function()
        if destroyBox then
            return
        end
        local close = function()
            destroyBox:destroy()
            destroyBox = nil
        end
        local yes = function()
            g_game.gemAction(0, gem.gemID, 0)
            selectedGem = nil
            close()
        end
        destroyBox = displayGeneralBox(tr('Destroy Gem'), tr('Are you sure you want to destroy this gem?'),
            { { text = tr('Yes'), callback = yes }, { text = tr('No'), callback = close } }, yes, close)
    end

    if gem then
        for index, mod in ipairs(gemMods(gem)) do
            drawModEntry(list, gem, index - 1, mod)
        end
    end
end

-- ---------------------------------------------------------------- revealed gems

local function drawGems()
    local gems = filteredGems()
    local pages = math.max(1, math.ceil(#gems / GEMS_PER_PAGE))
    page = math.max(1, math.min(page, pages))

    gemAtelierWindow:getChildById('pagesLabel'):setText(tr('Page %s / %s (%s Gems)', page, pages, #gems))
    gemAtelierWindow:getChildById('leftArrow'):setEnabled(page > 1)
    gemAtelierWindow:getChildById('rightArrow'):setEnabled(page < pages)

    local list = gemAtelierWindow:getChildById('gems'):getChildById('list')
    list:destroyChildren()
    for i = (page - 1) * GEMS_PER_PAGE + 1, math.min(page * GEMS_PER_PAGE, #gems) do
        local gem = gems[i]
        local card = g_ui.createWidget('AtelierCard', list)
        local locker = card:getChildById('locker')
        locker:setChecked(gem.locked == 1)
        locker.onClick = function()
            g_game.gemAction(3, gem.gemID, 0)
        end
        card:getChildById('gem'):setItemId(gemItemId(gem.gemType))
        card:getChildById('gem'):setTooltip(gemName(gem.gemType))
        card:getChildById('socketed'):setVisible(GemVessels.vesselOfGem(gem.gemID) ~= nil)
        for _, mod in ipairs(gemMods(gem)) do
            drawMod(card:getChildById('mods'), mod, false).onClick = card.onClick
        end
        card:getChildById('selection'):setVisible(gem.gemID == selectedGem)
        card.onClick = function()
            selectedGem = gem.gemID
            GemAtelier.refresh()
        end
        for _, child in ipairs(card:getChildById('mods'):getChildren()) do
            child.onClick = card.onClick
        end
    end
end

-- ---------------------------------------------------------------- gem revelation

local function drawRevelation()
    local panel = gemAtelierWindow:getChildById('revelation')
    local player = g_game.getLocalPlayer()
    local gold = player:getResourceBalance(ResourceTypes.BANK_BALANCE) + player:getResourceBalance(ResourceTypes.GOLD_EQUIPPED)
    local owned = {
        [0] = player:getResourceBalance(ResourceTypes.LESSER_GEMS),
        [1] = player:getResourceBalance(ResourceTypes.REGULAR_GEMS),
        [2] = player:getResourceBalance(ResourceTypes.GREATER_GEMS)
    }

    for quality = 0, 2 do
        local row = panel:getChildById('reveal' .. quality)
        row:getChildById('item'):setItemId(gemItemId(quality))
        row:getChildById('name'):setText(string.format('%s (x %d)', gemName(quality), owned[quality]))

        local price = GemRevealPrice[quality]
        local cost = row:getChildById('cost'):getChildById('value')
        cost:setText(comma_value(price / 1000) .. ' k')
        cost:setColor(gold >= price and '#c0c0c0' or '#d33c3c')
        row:getChildById('cost'):setTooltip(comma_value(price))

        local reasons = {}
        if gold < price then
            table.insert(reasons, tr(GemStaticTooltips[0], comma_value(price)))
        end
        if owned[quality] < 1 then
            table.insert(reasons, tr(GemStaticTooltips[1]))
        end
        if WheelOfDestiny.changeState ~= 1 then
            table.insert(reasons, GemStaticTooltips[2])
        end
        if #(WheelOfDestiny.atelierGems or {}) >= MAX_GEMS then
            table.insert(reasons, GemStaticTooltips[3])
        end

        local button = row:getChildById('button')
        button:setEnabled(#reasons == 0)
        button:setTooltip(table.concat(reasons, '\n'))
        button.onClick = function()
            g_game.gemAction(1, quality, 0)
        end
    end
end

function GemAtelier.refresh()
    if not gemAtelierWindow or not GemVocations[WheelOfDestiny.vocationId] then
        return
    end
    if selectedGem and not GemAtelier.getGemDataById(selectedGem) then
        selectedGem = nil
    end
    drawVessels()
    drawGems()
    drawModify()
    drawRevelation()
end
