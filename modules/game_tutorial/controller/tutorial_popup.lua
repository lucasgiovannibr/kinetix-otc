-- Dawnport tutorial popup (DawnportTutorialPopup.qml, 15.40): pages Vocations, Combat and Loot and Gold. On the
-- Combat and Loot pages the three cards animate one after the other (runAnimationsInSequentially true): when the
-- third ends the three are reset and the first starts again. Texts: client.en.qm tutorial_text_*.
-- The official trigger of this popup was not found in client.exe: it is opened by showDawnportPopup().

local popup = nil
local page = 0
local running = nil -- the running card animation

-- client.en.qm (15.40)
local TEXTS = {
    vocation = {
        knight = "Resilient Melee Fighter\n\nSword, Axe and Club",
        sorcerer = "Destructive Magic User\n\nFire, Energy and\nDeath Magic",
        druid = "Supportive Magic User\n\nIce, Earth and\nHealing Magic",
        paladin = "Ranged All-Rounder\n\nBows, Crossbows and\nHoly Magic",
        monk = "Melee All-Rounder\n\nFist Fighting and\nHealing Magic"
    },
    attack = "- Click once to attack an enemy\n- Press a hotkey or an action button to cast your spells",
    heal = "- Use healing spells to keep your health up\n- Use potions when your health is low",
    xp = "- Gain experience points to level up\n- Level-ups replenish health and mana",
    looting = "- You can use quickloot (Alt + left-click) to quickly loot everything from a corpse\n" ..
        "- Your capacity and backpack slots limit the amount of loot your character can carry",
    selling = "- Each vendor has their own list of items they sell and buy",
    bank = "- Talk to a bank NPC to deposit your precious gold\n" ..
        "- Even if you have no gold in your inventory, you can still buy from NPCs",
    chatTrade = { "Player: Hi", "Amanda: Hello, I am Amanda the trader. How can I help you?", "Player: trade" },
    chatBank = { "Player: Hi", "Fritz: Hello, I am Fritz the banker. How can I help you?", "Player: deposit all",
        "Fritz: Would you really like to deposit 30 gold?", "Player: yes" }
}
TutorialController.DAWNPORT_TEXTS = TEXTS

-- caption strips: number, caption, backdrop, left border line, right border line (CaptionBackdrop instances)
local STRIPS = {
    stripVocations = { number = "I", caption = "Vocations", rightLine = true },
    stripCombat = { number = "II", caption = "Combat", leftLine = true, rightLine = true },
    stripLoot = { number = "III", caption = "Loot and Gold", leftLine = true }
}

-- CaptionBackdropImage states: bottom to top, and the strips that show the number on the left
local STRIP_STATES = {
    [0] = { order = { "stripLoot", "stripCombat", "stripVocations" }, numberLeft = { stripVocations = true } },
    [1] = { order = { "stripLoot", "stripVocations", "stripCombat" }, numberLeft = { stripVocations = true, stripCombat = true } },
    [2] = { order = { "stripVocations", "stripCombat", "stripLoot" },
        numberLeft = { stripLoot = true, stripCombat = true, stripVocations = true } }
}

local PAGE_IDS = { [0] = "pageVocations", [1] = "pageCombat", [2] = "pageLoot" }
local CARD_ORDER = { [1] = { "attackCard", "healCard", "xpCard" }, [2] = { "lootingCard", "sellingCard", "bankCard" } }

-- items and creature of the scenes (15.40 client ids)
local GOLD_COIN = 3031
local BACKPACK = 2854
local SMALL_HEALTH_POTION = 7876
local RAT_OUTFIT = 21

-- the markdown list of the official text: "- " becomes a bullet. The fonts are cp1252 (like data/locales): the
-- bullet is the byte 0x95; the UTF-8 bytes of U+2022 would be drawn as three separate characters
function TutorialController.markdownBullets(text)
    return (text:gsub("^%- ", "\149 "):gsub("\n%- ", "\n\149 "))
end

local function layoutStrip(strip, info, numberLeft)
    local gap = strip:getChildById("numberLeft"):getWidth()
    strip:getChildById("leftBorderLine"):setVisible(info.leftLine == true)
    strip:getChildById("rightBorderLine"):setVisible(info.rightLine == true)
    strip:getChildById("numberLeft"):setVisible(numberLeft)
    strip:getChildById("numberRight"):setVisible(not numberLeft)
    strip:getChildById("separatorLine"):setMarginLeft(numberLeft and gap or 0)
    strip:getChildById("caption"):setMarginRight(numberLeft and 0 or gap)
end

local function applyStrips(window, index)
    local frame = window:getChildById("captionFrame")
    local state = STRIP_STATES[index]
    for _, id in ipairs(state.order) do
        local strip = frame:getChildById(id)
        layoutStrip(strip, STRIPS[id], state.numberLeft[id] == true)
        strip:raise()
    end
end

local function setupStrips(window)
    local frame = window:getChildById("captionFrame")
    for id, info in pairs(STRIPS) do
        local strip = frame:getChildById(id)
        strip:getChildById("numberLeft"):setText(info.number)
        strip:getChildById("numberRight"):setText(info.number)
        strip:getChildById("caption"):setText(tr(info.caption))
    end
end

local function setupVocationCards(window)
    local cards = { knight = "cardKnight", sorcerer = "cardSorcerer", druid = "cardDruid", paladin = "cardPaladin",
        monk = "cardMonk" }
    for vocation, id in pairs(cards) do
        local card = window:recursiveGetChildById(id)
        card:getChildById("backdrop"):setImageSource("/images/game/tutorial/backdrop_" .. vocation)
        card:getChildById("banner"):setImageSource("/images/game/tutorial/banner_vocation_" .. vocation)
        card:getChildById("vocationText"):setText(tr(TEXTS.vocation[vocation]))
    end
end

local function setupCard(window, id, banner, bannerSize, text)
    local card = window:recursiveGetChildById(id)
    local bannerWidget = card:getChildById("banner")
    bannerWidget:setImageSource("/images/game/tutorial/" .. banner)
    bannerWidget:setSize(bannerSize)
    local label = card:getChildById("cardText")
    label:setText(TutorialController.markdownBullets(tr(text)))
    -- TibiaText of the QML: Layout.minimumHeight 68, grows with the wrapped text (the animation above gets the rest).
    -- Re-measured only when the width changes, so the height change does not loop.
    local function fit()
        if label:isDestroyed() then
            return
        end
        local wanted = math.max(68, label:getTextSize().height)
        if label:getHeight() ~= wanted then
            label:setHeight(wanted)
        end
    end
    label.onGeometryChange = function(_, oldRect, newRect)
        if oldRect.width ~= newRect.width then
            addEvent(fit)
        end
    end
    addEvent(fit)
    return card
end

local function setupAnimationCards(window)
    local combat = { width = 214, height = 42 }
    local loot = { width = 210, height = 26 }
    setupCard(window, "attackCard", "banner_combat_01", combat, TEXTS.attack)
    setupCard(window, "healCard", "banner_combat_02", combat, TEXTS.heal)
    setupCard(window, "xpCard", "banner_combat_03", combat, TEXTS.xp)
    setupCard(window, "lootingCard", "banner_loot_01", loot, TEXTS.looting)
    setupCard(window, "sellingCard", "banner_loot_02", loot, TEXTS.selling)
    setupCard(window, "bankCard", "banner_loot_03", loot, TEXTS.bank)
end

-- --------------------------------------------------------------------- scenes

local function clearScene(card)
    local scene = card:getChildById("scene")
    scene:destroyChildren()
    return scene
end

local function centerWidget(scene, widget, dy)
    widget:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
    widget:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    widget:setMarginTop(dy or 0)
end

local function sceneCenter(scene, dy)
    return { x = scene:getWidth() / 2, y = scene:getHeight() / 2 + (dy or 0) }
end

local function chatSteps(scene, lines)
    local steps = {}
    local list = g_ui.createWidget("UIWidget", scene)
    list:fill("parent")
    list:setMargin(8)
    list:setLayout(UIVerticalLayout.create(list))
    list:getLayout():setSpacing(4)
    for _, line in ipairs(lines) do
        steps[#steps + 1] = { "call", function()
            local label = g_ui.createWidget("UILabel", list)
            label:setFont("Verdana Bold-11px-13line")
            label:setColor(line:find("^Player") and "#f0f000" or "#5ff7f7")
            label:setTextWrap(true)
            label:setTextAutoResize(true)
            label:setText(tr(line))
        end }
        steps[#steps + 1] = { "pause", 700 }
    end
    steps[#steps + 1] = { "pause", 1500 }
    return steps
end

-- steps of the simplified scene of each card (TutorialAnimationCombat / TutorialAnimationLoot)
function TutorialController.buildCardScene(card, kind)
    local scene = clearScene(card)
    local cursor = TutorialController.createMouseCursor(scene)
    local start = { x = 30, y = scene:getHeight() - 30 }
    if kind == "attack" then
        local creature = g_ui.createWidget("Creature", scene)
        creature:setSize({ width = 64, height = 64 })
        creature:setOutfit({ type = RAT_OUTFIT })
        centerWidget(scene, creature)
        cursor:raise()
        return cursor, {
            { "init", start, 0, TutorialCursorType.NoButton, "" },
            { "fadeIn" },
            { "move", sceneCenter(scene) },
            { "press", TutorialCursorText.Click },
            { "call", function() creature:setBorderWidth(1); creature:setBorderColor("#ff0000") end },
            { "pause", 500 },
            { "release" },
            { "pause", 500 },
            { "fadeOut" },
            { "call", function() creature:setBorderWidth(0) end },
            { "pause", 500 }
        }
    elseif kind == "heal" then
        local potion = g_ui.createWidget("Item", scene)
        potion:setItemId(SMALL_HEALTH_POTION)
        potion:setVirtual(true)
        centerWidget(scene, potion)
        cursor:raise()
        return cursor, {
            { "init", start, 0, TutorialCursorType.NoButton, "" },
            { "fadeIn" },
            { "move", sceneCenter(scene) },
            { "press", TutorialCursorText.Click },
            { "pause", 500 },
            { "release" },
            { "pause", 500 },
            { "fadeOut" },
            { "pause", 500 }
        }
    elseif kind == "xp" then
        local label = g_ui.createWidget("UILabel", scene)
        label:setFont("Verdana Bold-11px-outline")
        label:setColor("#ffffff")
        label:setTextAutoResize(true)
        label:setText("")
        centerWidget(scene, label)
        local steps = { { "init", start, 0, TutorialCursorType.NoButton, "" } }
        for i = 0, 10 do
            steps[#steps + 1] = { "call", function()
                label:setText(i < 10 and "30" or "")
                label:setMarginTop(-i * 4)
            end }
            steps[#steps + 1] = { "pause", 100 }
        end
        steps[#steps + 1] = { "pause", 800 }
        return cursor, steps
    elseif kind == "looting" then
        local coins = g_ui.createWidget("Item", scene)
        coins:setItemId(GOLD_COIN)
        coins:setItemCount(30)
        coins:setVirtual(true)
        centerWidget(scene, coins, -40)
        local backpack = g_ui.createWidget("Item", scene)
        backpack:setItemId(BACKPACK)
        backpack:setVirtual(true)
        centerWidget(scene, backpack, 40)
        cursor:raise()
        return cursor, TutorialController.mouseTrailSteps("draganddrop", sceneCenter(scene, -40), sceneCenter(scene, 40))
    elseif kind == "selling" then
        cursor:hide()
        return cursor, chatSteps(scene, TEXTS.chatTrade)
    elseif kind == "bank" then
        cursor:hide()
        return cursor, chatSteps(scene, TEXTS.chatBank)
    end
    return cursor, {}
end

local CARD_KIND = {
    attackCard = "attack", healCard = "heal", xpCard = "xp",
    lootingCard = "looting", sellingCard = "selling", bankCard = "bank"
}

local function stopAnimations()
    if running then
        TutorialController.stopCursorAnimation(running)
        running = nil
    end
end

-- one card after the other; after the third the three start over
local function runCard(window, index)
    stopAnimations()
    local order = CARD_ORDER[page]
    if not order or not window or window:isDestroyed() then
        return
    end
    if index > #order then
        for _, id in ipairs(order) do
            clearScene(window:recursiveGetChildById(id))
        end
        index = 1
    end
    local id = order[index]
    local cursor, steps = TutorialController.buildCardScene(window:recursiveGetChildById(id), CARD_KIND[id])
    local currentPage = page
    running = TutorialController.runCursorAnimation(cursor, steps, false, function()
        scheduleEvent(function()
            if popup == window and page == currentPage then
                runCard(window, index + 1)
            end
        end, 1)
    end)
end

-- --------------------------------------------------------------------- pages

function TutorialController:setDawnportPage(index)
    if not popup then
        return
    end
    page = math.max(0, math.min(2, index))
    for i, id in pairs(PAGE_IDS) do
        popup:getChildById(id):setVisible(i == page)
    end
    applyStrips(popup, page)
    popup:getChildById("backButton"):setEnabled(page > 0)
    popup:getChildById("nextButton"):setText(page < 2 and tr("Next") or tr("Ok"))
    stopAnimations()
    for _, order in pairs(CARD_ORDER) do
        for _, id in ipairs(order) do
            clearScene(popup:recursiveGetChildById(id))
        end
    end
    if CARD_ORDER[page] then
        -- after the layout gives the scenes their size
        local window, currentPage = popup, page
        scheduleEvent(function()
            if popup == window and page == currentPage then
                runCard(window, 1)
            end
        end, 50)
    end
end

function TutorialController:getDawnportPage()
    return popup and page or nil
end

function TutorialController:getDawnportPopup()
    return popup
end

function TutorialController:dawnportNext()
    if page < 2 then
        self:setDawnportPage(page + 1)
    else
        self:closeDawnportPopup()
    end
end

function TutorialController:dawnportBack()
    if page > 0 then
        self:setDawnportPage(page - 1)
    end
end

function TutorialController:showDawnportPopup()
    self:closeDawnportPopup()
    popup = g_ui.loadUI("/game_tutorial/template/dawnport_popup", g_ui.getRootWidget())
    if not popup then
        g_logger.error("[game_tutorial] failed to load dawnport_popup")
        return nil
    end
    setupStrips(popup)
    setupVocationCards(popup)
    setupAnimationCards(popup)
    self:setDawnportPage(0)
    popup:raise()
    popup:focus()
    return popup
end

function TutorialController:closeDawnportPopup()
    stopAnimations()
    if popup and not popup:isDestroyed() then
        popup:destroy()
    end
    popup = nil
    page = 0
end
