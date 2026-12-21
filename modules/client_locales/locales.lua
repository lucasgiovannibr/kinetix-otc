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

-- Messages of the server: templates with parts that change, one table per language (see data/locales/pt-server.lua)
local serverTexts = {}
local PART_PATTERNS = { d = '([%d.,]*%d)', n = '(.-)', s = '(.-)', t = '(.-)', p = 's?' }

-- "{n} loses {d} mana." -> its pattern, the kind of each part and the longest fixed piece, searched first
local function compileTemplate(template, translation)
    local pattern, kinds, longest, from = '^', {}, '', 1
    while true do
        local first, last, kind = template:find('{(%l)}', from)
        local fixed = template:sub(from, first and first - 1 or -1)
        pattern = pattern .. fixed:gsub('%p', '%%%0')
        if #fixed > #longest then
            longest = fixed
        end
        if not first then
            break
        end
        pattern = pattern .. PART_PATTERNS[kind]
        if kind ~= 'p' then
            kinds[#kinds + 1] = kind
        end
        from = last + 1
    end
    return { pattern = pattern .. '$', kinds = kinds, fixed = longest, translation = translation }
end

local function compileTexts(entries)
    local compiled = { exact = {}, templates = {} }
    for _, entry in ipairs(entries or {}) do
        if entry[1]:find('{%l}') then
            table.insert(compiled.templates, compileTemplate(entry[1], entry[2]))
        else
            compiled.exact[entry[1]] = entry[2]
        end
    end
    return compiled
end

function installServerTexts(localeName, data)
    serverTexts[localeName] = {
        texts = compileTexts(data.texts),
        look = compileTexts(data.look),
        terms = data.terms or {},
        words = data.words or {}
    }
end

local function translatePart(locale, kind, part)
    if kind == 'n' then
        return (part:gsub('^[Aa]n? ', ''):gsub('^the ', ''))
    elseif kind == 't' then
        return locale.terms[part] or (part:gsub('%a+', locale.words))
    end
    return part
end

local function fitsTemplate(template, parts)
    for index, kind in ipairs(template.kinds) do
        -- a name never holds the end of a sentence: the text is another one
        if kind == 'n' and parts[index]:find('. ', 1, true) then
            return false
        end
    end
    return true
end

local function translateWith(locale, compiled, text)
    if compiled.exact[text] then
        return compiled.exact[text]
    end
    for _, template in ipairs(compiled.templates) do
        if text:find(template.fixed, 1, true) then
            local parts = { text:match(template.pattern) }
            if parts[1] and fitsTemplate(template, parts) then
                local result = template.translation:gsub('{(%d)}', function(index)
                    index = tonumber(index)
                    return translatePart(locale, template.kinds[index], parts[index])
                end)
                return (result:gsub('^%l', string.upper))
            end
        end
    end
end

-- the Look puts several sentences in one line; the other messages are one text each
local function translateLine(locale, line)
    if not line:find('^You see .-%. ') then
        return translateWith(locale, locale.texts, line) or line
    end
    local result = {}
    for sentence in (line:gsub('%. ', '.\n') .. '\n'):gmatch('(.-)\n') do
        result[#result + 1] = translateWith(locale, locale.texts, sentence) or
            translateWith(locale, locale.look, sentence) or sentence
    end
    return table.concat(result, ' ')
end

-- a message of the server in the language of the client; a text without a translation stays as it came
function _G.trServerMessage(text)
    local locale = currentLocale and serverTexts[currentLocale.name]
    if not locale or type(text) ~= 'string' or text == '' then
        return text
    end
    local result = {}
    for line in (text .. '\n'):gmatch('(.-)\n') do
        result[#result + 1] = translateLine(locale, line)
    end
    return table.concat(result, '\n')
end
