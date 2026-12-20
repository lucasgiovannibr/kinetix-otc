dofile 'neededtranslations'

-- private variables
local defaultLocaleName = 'en'
local installedLocales
local currentLocale

function sendLocale(localeName)
    local protocolGame = g_game.getProtocolGame()
    if protocolGame then
        protocolGame:sendExtendedOpcode(ExtendedIds.Locale, localeName)
        return true
    end
    return false
end

-- installed languages in the order of their names
local function getSortedLocales()
    local locales = {}
    for _, locale in pairs(installedLocales) do
        locales[#locales + 1] = locale
    end
    table.sort(locales, function(a, b) return a.languageName < b.languageName end)
    return locales
end

function setupLocaleComboBox(comboBox)
    comboBox.flag:setImageSource('/images/flags/' .. currentLocale.name)
    comboBox.onMousePress = function(widget, mousePos, mouseButton)
        if mouseButton == MouseLeftButton then
            openLocaleMenu(widget)
        end
        return true
    end
end

function openLocaleMenu(comboBox)
    local menu = g_ui.createWidget('LocalePopupMenu')
    menu:setId('localePopupMenu')
    for _, locale in ipairs(getSortedLocales()) do
        if locale ~= currentLocale then
            menu:addOption(locale.languageName, function()
                -- the reload destroys the widget being clicked: let the click end first
                addEvent(function() changeLocale(locale.name) end)
            end)
            menu:getLastChild().flag:setImageSource('/images/flags/' .. locale.name)
        end
    end
    connect(menu, {
        onDestroy = function() comboBox:setOn(false) end
    })
    comboBox:setOn(true)

    -- the layout only gives the list its height later: add it up here. Without room below, the list opens above the
    -- select and never over it
    local height = menu:getPaddingTop() + menu:getPaddingBottom()
    for _, entry in ipairs(menu:getChildren()) do
        height = height + entry:getHeight()
    end
    menu:setHeight(height)
    local y = comboBox:getY() + comboBox:getHeight()
    if y + height > rootWidget:getHeight() then
        y = math.max(0, comboBox:getY() - height)
    end
    menu:display({ x = comboBox:getX(), y = y })
end

-- every text is translated when its window is created, so the modules are loaded again; the options window, where the
-- language is chosen, comes back open
function changeLocale(name)
    local options = modules.client_options
    local optionsWindow = options and options.controller and options.controller.ui
    local reopen = optionsWindow and optionsWindow:isVisible()
    if setLocale(name) then
        g_modules.reloadModules()
        if reopen then
            addEvent(function() modules.client_options.show() end)
        end
    end
end

-- hooked functions
function onGameStart()
    sendLocale(currentLocale.name)
end

function onExtendedLocales(protocol, opcode, buffer)
    local locale = installedLocales[buffer]
    if locale and setLocale(locale.name) then
        g_modules.reloadModules()
    end
end

-- public functions
function init()
    installedLocales = {}
    g_ui.importStyle('localeselector')

    installLocales('/locales')

    local userLocaleName = g_settings.get('locale', 'false')
    if userLocaleName ~= 'false' and setLocale(userLocaleName) then
        pdebug('Using configured locale: ' .. userLocaleName)
    else
        setLocale(defaultLocaleName)
    end

    ProtocolGame.registerExtendedOpcode(ExtendedIds.Locale, onExtendedLocales)
    connect(g_game, {
        onGameStart = onGameStart
    })
end

function terminate()
    installedLocales = nil
    currentLocale = nil

    ProtocolGame.unregisterExtendedOpcode(ExtendedIds.Locale)
    disconnect(g_game, {
        onGameStart = onGameStart
    })
end

function generateNewTranslationTable(localename)
    local locale = installedLocales[localename]
    for _i, k in pairs(neededTranslations) do
        local trans = locale.translation[k]
        k = k:gsub('\n', '\\n')
        k = k:gsub('\t', '\\t')
        k = k:gsub('\"', '\\\"')
        if trans then
            trans = trans:gsub('\n', '\\n')
            trans = trans:gsub('\t', '\\t')
            trans = trans:gsub('\"', '\\\"')
        end
        if not trans then
            print('    ["' .. k .. '"]' .. ' = false,')
        else
            print('    ["' .. k .. '"]' .. ' = "' .. trans .. '",')
        end
    end
end

function installLocale(locale)
    if not locale or not locale.name then
        error('Unable to install locale.')
    end

    if _G.allowedLocales and not _G.allowedLocales[locale.name] then
        return
    end

    if locale.name ~= defaultLocaleName then
        local updatesNamesMissing = {}
        for _, k in pairs(neededTranslations) do
            if locale.translation[k] == nil then
                updatesNamesMissing[#updatesNamesMissing + 1] = k
            end
        end

        if #updatesNamesMissing > 0 then
            pdebug('Locale \'' .. locale.name .. '\' is missing ' .. #updatesNamesMissing .. ' translations.')
            for _, name in pairs(updatesNamesMissing) do
                pdebug('["' .. name .. '"] = \"\",')
            end
        end
    end

    local installedLocale = installedLocales[locale.name]
    if installedLocale then
        for word, translation in pairs(locale.translation) do
            installedLocale.translation[word] = translation
        end
    else
        installedLocales[locale.name] = locale
    end
end

function installLocales(directory)
    dofiles(directory)
end

function setLocale(name)
    local locale = installedLocales[name]
    if locale == currentLocale then
        g_settings.set('locale', name)
        return
    end
    if not locale then
        pwarning('Locale ' .. name .. ' does not exist.')
        return false
    end
    if currentLocale then
        sendLocale(locale.name)
    end
    currentLocale = locale
    g_settings.set('locale', name)
    if onLocaleChanged then
        onLocaleChanged(name)
    end
    return true
end

function getInstalledLocales()
    return installedLocales
end

function getCurrentLocale()
    return currentLocale
end

-- global function used to translate texts
function _G.tr(text, ...)
    if currentLocale then
        if tonumber(text) and currentLocale.formatNumbers then
            local number = tostring(text):split('.')
            local out = ''
            local reverseNumber = number[1]:reverse()
            for i = 1, #reverseNumber do
                out = out .. reverseNumber:sub(i, i)
                if i % 3 == 0 and i ~= #number then
                    out = out .. currentLocale.thousandsSeperator
                end
            end

            if number[2] then
                out = number[2] .. currentLocale.decimalSeperator .. out
            end
            return out:reverse()
        elseif tostring(text) then
            local translation = currentLocale.translation[text]
            if not translation then
                if translation == nil then
                    if currentLocale.name ~= defaultLocaleName then
                        pdebug('Unable to translate: \"' .. text .. '\"')
                    end
                end
                translation = text
            end
            return string.format(translation, ...)
        end
    end
    return text
end

-- translates a text that came ready from the server: the numbers become the %s of the entry ("Converted %s dust to %s
-- slivers."), and a text without an entry stays as it came. Not for names written by players.
function _G.trServer(text)
    if type(text) ~= 'string' or text == '' or not currentLocale or currentLocale.name == defaultLocaleName then
        return text
    end
    local key = text:gsub('%%', '%%%%')
    local translation = currentLocale.translation[key]
    if translation then
        return (translation:gsub('%%%%', '%%'))
    end
    local numbers = {}
    key = key:gsub('%d[%d.,]*', function(number)
        local tail = number:match('[.,]+$') or ''
        numbers[#numbers + 1] = number:sub(1, #number - #tail)
        return '%s' .. tail
    end)
    translation = #numbers > 0 and currentLocale.translation[key]
    return translation and string.format(translation, unpack(numbers)) or text
end
