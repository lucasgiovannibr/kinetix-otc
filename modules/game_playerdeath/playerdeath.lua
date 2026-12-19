-- Texts of the death window, copied from the official 15.40 client.exe strings (death_dialog_*).
-- [w]...[/w] marks the words the official dialog shows in white; the rest uses the dialog color.
-- colour of a TibiaText* style of the design system (data/styles/components/text.otui), so no hex lives here
local function styleColor(style, fallback)
    local node = g_ui.getStyle(style)
    return node and node.color or fallback
end
local LINE_HEIGHT = 14

local OK_CANCEL = 'Simply click on [w]Ok[/w] to resume your journeys in Tibia\nor on [w]Cancel[/w] to get to your character list!'

local deathTexts = {
    -- death_dialog_regular_death
    regular = 'Alas! Brave adventurer, you have met a sad fate.\nBut do not despair, for the gods will bring you back\ninto the world in exchange for a small sacrifice.\n\n' ..
        OK_CANCEL .. '\n\n%s',
    -- death_dialog_unfair_death
    unfair = 'Alas! Brave adventurer, you have met a sad fate.\nBut do not despair, for the gods will bring you back\ninto the world in exchange for a small sacrifice.\n\nThis death penalty has been reduced by %d%%\nbecause it was an unfair fight.\n\n' ..
        OK_CANCEL .. '\n\n%s',
    -- death_dialog_adventurers_blessing
    blessed = 'Alas! Brave adventurer, you have met a sad fate.\nBut do not despair, for the gods will bring you back\ninto the world.\n\nThe death penalty has been reduced by 100%%\nbecause you are blessed with the Adventurer\'s Blessing.\n\n' ..
        OK_CANCEL .. '\n\n%s',
    -- death_dialog_store_button
    store = 'Click on [w]Store[/w] to resume your journeys and to shop\nblessings to ease the pain if you are unfortunate\nenough to lose another fight!',
    -- death_dialog_store_button_subsequent_blessing (0x28 says Death Redemption is available)
    redemption = 'You were not protected by all blessings at the time\nof your death. Save some of your lost skill and\nexperience points by purchasing the blessing\n[w]Death Redemption[/w] in the [w]Store[/w].'
}
-- Not used yet: death_dialog_no_penalty and death_dialog_store_button_no_loss. The death type that selects them is not
-- known (ASSUMED(15.40)): Canary only sends the types 0 (regular) and 1 (Adventurer's Blessing).

local function toColoredText(text)
    -- <font color="white"> of the official text = TibiaStyle textColors "White" (TibiaTextWhite)
    text = text:gsub('%[w%]', '[color=' .. styleColor('TibiaTextWhite', '#FFFFFF') .. ']'):gsub('%[/w%]', '[/color]')
    return text
end

deathController = Controller:new()
local openStoreAfterLogin = false

function deathController:onInit()
    deathController:registerEvents(g_game, {
        onDeath = display,
    })
end

-- the Store button of the death window logs in again and then opens the Store on the Blessings page,
-- where the Death Redemption offer is
function deathController:onGameStart()
    if not openStoreAfterLogin then
        return
    end
    openStoreAfterLogin = false
    deathController:scheduleEvent(function()
        if modules.game_store and modules.game_store.openShortcut then
            modules.game_store.openShortcut(function()
                g_game.requestStoreOffers("Blessings", "", 0, 1)
            end)
        end
    end, 500, 'deathRedemptionStore')
end

function deathController:onTerminate()
   deathController.ui = destroyWindows()
end

function deathController:onGameEnd()
    deathController.ui = destroyWindows()
end

function destroyWindows()
    if deathController.ui and not deathController.ui:isDestroyed() then
        deathController.ui:destroy()
    end
    return nil
end

function display(deathType, penalty, canUseDeathRedemption)
    displayDeadMessage()
    openWindow(deathType, penalty, canUseDeathRedemption)
    if not canUseDeathRedemption then
        scheduleReconnect()
    end
end

function displayDeadMessage()
    local advanceLabel = modules.game_interface.getRootPanel():recursiveGetChildById('middleCenterLabel')
    if advanceLabel:isVisible() then
        return
    end

    modules.game_textmessage.displayGameMessage(tr('You are dead.'))
end

function getDeathText(deathType, penalty, canUseDeathRedemption)
    -- ASSUMED(15.40): which store paragraph fills %1 is not in the strings; Death Redemption when the server offers it,
    -- the general Store paragraph otherwise
    local storeText = canUseDeathRedemption and deathTexts.redemption or deathTexts.store
    if deathType == DeathType.Blessed then
        return string.format(deathTexts.blessed, storeText)
    end
    if penalty ~= nil and penalty < 100 then
        return string.format(deathTexts.unfair, 100 - penalty, storeText)
    end
    return string.format(deathTexts.regular, storeText)
end

function openWindow(deathType, penalty, canUseDeathRedemption)
    deathController.ui = destroyWindows()
    deathController.ui = g_ui.displayUI('deathwindow', rootWidget)

    local text = getDeathText(deathType, penalty, canUseDeathRedemption)
    local _, lines = text:gsub('\n', '')
    local textLabel = deathController.ui:getChildById('labelText')
    -- TibiaStyle.qml textColors "Dialog"
    textLabel:parseColoredText(toColoredText(text), styleColor('TibiaText', '#C0C0C0'))
    -- the height follows the font of TibiaText (its line is taller than the 14 px of the old Label font)
    textLabel:setHeight(math.max((lines + 1) * LINE_HEIGHT, textLabel:getTextSize().height))
    deathController.ui:setHeight(deathController.ui.baseHeight + textLabel:getHeight())

    local okButton = deathController.ui:getChildById('buttonOk')
    local cancelButton = deathController.ui:getChildById('buttonCancel')
    local storeButton = deathController.ui:getChildById('buttonStore')

    local okFunc = function()
        CharacterList.doLogin()
        deathController.ui = destroyWindows()
    end
    local cancelFunc = function()
        g_game.safeLogout()
        deathController.ui = destroyWindows()
    end
    local storeFunc = function()
        openStoreAfterLogin = true
        CharacterList.doLogin()
        deathController.ui = destroyWindows()
    end

    deathController.ui.onEnter = okFunc
    deathController.ui.onEscape = cancelFunc

    okButton.onClick = okFunc
    cancelButton.onClick = cancelFunc
    storeButton.onClick = storeFunc
end

function scheduleReconnect()
    if not g_settings.getBoolean('autoReconnect') then
        return
    end
    deathController:scheduleEvent(function()
        deathController.ui = destroyWindows()
        g_game.cancelLogin()
        CharacterList.doLogin()
    end, 2000, 'scheduleAutoReconnect')
end
