-- Change of language with the client running, without loading the modules again: tr() keeps from which text each
-- translation came, and on a change every widget alive gets the text of the new language in its place. Nothing closes, no
-- state is lost.
--   A component that keeps its text in Lua fields has onLanguageChange(self, translate): translate(text) returns the
--   text in the new language, or nil when it did not come from tr().
--   A module that keeps texts in its own tables, or builds a list from them, listens to
--   connect(g_app, { onLanguageChange = function(localeName) ... end }), called before the widgets are translated
--   (onLanguageChanged, after them). Texts read once, when the module loads, go through trTable({ ... }).

-- results of each template with arguments kept for the change: twice this number, the oldest leave first
local KEPT_RESULTS = 400

local known = {}     -- English texts that have a translation in some language
local ambiguous = {} -- texts of the current language that come from more than one English text
local history = {}   -- language -> { plain = { result -> key }, made = { key -> { new, old, count } } }
local current        -- history of the language in use
local previous       -- name of the language being left, only during a change

local function historyOf(name)
    history[name] = history[name] or { plain = {}, made = {} }
    return history[name]
end

-- called by setLocale; locales: the installed ones
function useTranslationHistory(locale, locales)
    known = {}
    for _, entry in pairs(locales) do
        for key in pairs(entry.translation) do
            known[key] = true
        end
    end
    local first = {}
    ambiguous = {}
    for key, translation in pairs(locale.translation) do
        if translation then
            if first[translation] and first[translation] ~= key then
                ambiguous[translation] = true
            end
            first[translation] = key
        end
    end
    current = historyOf(locale.name)
end

-- English text of the translation just made, when it is not the only one with this translation: for a component that
-- keeps a text to use later
function _G.trKey(text)
    return ambiguous[text] and current.plain[text] or nil
end

-- called by tr() with what it returns
function rememberTranslation(result, key, ...)
    if select('#', ...) == 0 then
        if known[key] then
            current.plain[result] = key
        end
        return
    end
    local made = current.made[key]
    if not made then
        made = { new = {}, old = {}, count = 0 }
        current.made[key] = made
    end
    if made.new[result] then
        return
    end
    if made.count >= KEPT_RESULTS then
        made.old, made.new, made.count = made.new, {}, 0
    end
    made.new[result] = { n = select('#', ...), ... }
    made.count = made.count + 1
end

-- which of the English texts of an ambiguous translation the widget shows: tr() was called right before
local function rememberKey(widget, text)
    local keys = widget.translatedKeys or {}
    keys[text] = current.plain[text]
    widget.translatedKeys = keys
end

for _, name in ipairs({ 'setText', 'setTooltip' }) do
    local original = '__' .. name
    if not UIWidget[original] then
        UIWidget[original] = UIWidget[name]
    end
    local set = UIWidget[original]
    UIWidget[name] = function(self, text, ...)
        set(self, text, ...)
        if text and ambiguous[text] then
            rememberKey(self, text)
        end
    end
end

-- index of the texts with arguments, made only during a change
local function indexMade(entry)
    local index = {}
    for key, made in pairs(entry.made) do
        for _, results in ipairs({ made.old, made.new }) do
            for result, args in pairs(results) do
                index[result] = { key = key, args = args }
            end
        end
    end
    return index
end

local indexes = {} -- { plain, made } of the language being left first, then of the others

local function translateExact(text)
    for _, index in ipairs(indexes) do
        local key = index.plain[text]
        if key then
            return tr(key)
        end
        local made = index.made[text]
        if made then
            local args = {}
            for i = 1, made.args.n do
                local value = made.args[i]
                -- an argument can be a translated text too: tr('Status: %s', tr(...))
                args[i] = type(value) == 'string' and index.plain[value] and tr(index.plain[value]) or value
            end
            return tr(made.key, unpack(args, 1, made.args.n))
        end
    end
end

-- a line joined from translated pieces: "- <text>", "<text>: 5", "<text> (Ctrl+B)", "<text>. <text>", "<month> 2026"
local function translateLine(line)
    local whole = translateExact(line)
    if whole then
        return whole
    end
    local start, core = line:match('^([%s%-\149]+)(.+)$')
    if core then
        local translated = translateLine(core)
        return translated and start .. translated
    end
    local tail
    core, tail = line:match('^(.-%S)(%s*%([^()]*%))$')
    local translated = core and translateExact(core)
    if translated then
        return translated .. (translateExact(tail) or tail)
    end
    -- "Min Level:" and "..." after a text; the text can end in "." itself
    core = line
    while core:find('[:%.%*%+%?!%s]$') do
        core = core:sub(1, -2)
        translated = translateExact(core)
        if translated then
            return translated .. line:sub(#core + 1)
        end
    end
    core, tail = line:match('^(.-%a) (%d+)$')
    translated = core and translateExact(core)
    if translated then
        return translated .. ' ' .. tail
    end
    -- the first piece ends at ":", "." or "!" and the rest is another piece, or a value after ":"
    local from = 1
    while true do
        local position, last, mark = line:find('([:%.!]) +', from)
        if not position then
            return
        end
        local rest = line:sub(last + 1)
        local head = translateExact(line:sub(1, position))
        if not head then
            head = translateExact(line:sub(1, position - 1))
            head = head and head .. mark
        end
        if head then
            local other = translateLine(rest)
            if other or mark == ':' then
                return head .. line:sub(position + 1, last) .. (other or rest)
            end
        end
        from = last + 1
    end
end

-- breaks the text in lines of at most this number of letters
local function wrapText(text, columns)
    local lines = {}
    for paragraph in (text .. '\n'):gmatch('(.-)\n') do
        local line = ''
        for word in paragraph:gmatch('%S+') do
            if line ~= '' and #line + 1 + #word > columns then
                lines[#lines + 1] = line
                line = word
            else
                line = line == '' and word or line .. ' ' .. word
            end
        end
        lines[#lines + 1] = line
    end
    return table.concat(lines, '\n')
end

local MAX_LINES = 14 -- of one text inside a longer one

-- the longest text that begins in this line: with its own line breaks, or broken by a module to fit a tooltip
local function translateLines(lines, first)
    for last = math.min(#lines, first + MAX_LINES - 1), first + 1, -1 do
        local translated = translateExact(table.concat(lines, '\n', first, last))
        if translated then
            return translated, last
        end
        translated = lines[last] ~= '' and translateExact(table.concat(lines, ' ', first, last))
        if translated then
            local columns = 0
            for i = first, last do
                columns = math.max(columns, #lines[i])
            end
            return wrapText(translated, columns), last
        end
    end
    return translateLine(lines[first]), first
end

local function translateText(text)
    if type(text) ~= 'string' or text == '' or not text:find('%a') then
        return
    end
    local whole = translateExact(text)
    if whole then
        return whole
    end
    if not text:find('\n', 1, true) then
        return translateLine(text)
    end
    local lines, result, changed = {}, {}, false
    for line in (text .. '\n'):gmatch('(.-)\n') do
        lines[#lines + 1] = line
    end
    local i = 1
    while i <= #lines do
        local translated, last = translateLines(lines, i)
        changed = changed or translated ~= nil
        result[#result + 1] = translated or lines[i]
        i = last + 1
    end
    return changed and table.concat(result, '\n') or nil
end

-- a piece keeps the spaces around it
local function translatePiece(piece)
    local before, core, after = piece:match('^(%s*)(.-)(%s*)$')
    local translated = translateText(core)
    return translated and before .. translated .. after
end

-- "{text, #color}{text, #color}" of setColoredText
local function translateColored(source)
    local changed = false
    local result = source:gsub('{([^}]+)(,[ ]*[^},]+)}', function(piece, color)
        local translated = translatePiece(piece)
        if translated and translated ~= piece then
            changed = true
            return '{' .. translated .. color .. '}'
        end
    end)
    return changed and result or nil
end

-- "[color=#c0c0c0]text[/color]" of the tooltips
local function translateMarked(source)
    local changed = false
    local result = ('>' .. source:gsub('%[/?color[^%]]*%]', function(mark) return '<' .. mark .. '>' end) .. '<')
        :gsub('>([^<>]+)<', function(piece)
            local translated = translatePiece(piece)
            if translated and translated ~= piece then
                changed = true
                return '>' .. translated .. '<'
            end
        end)
    if changed then
        return (result:sub(2, -2):gsub('<(%[/?color[^%]]*%])>', '%1'))
    end
end

-- texts of a table (and of the tables in it) that came from tr()
function translateFields(fields, seen)
    seen = seen or {}
    if seen[fields] then
        return
    end
    seen[fields] = true
    for key, value in pairs(fields) do
        if type(value) == 'string' then
            fields[key] = translateText(value) or value
        elseif type(value) == 'table' then
            translateFields(value, seen)
        end
    end
end

local translatedTables = setmetatable({}, { __mode = 'k' })

-- a table with texts of tr() made only once: they follow the language too. With field names, only these are changed
function _G.trTable(fields, ...)
    translatedTables[fields] = { ... }
    return fields
end

local function retranslateTables()
    for fields, names in pairs(translatedTables) do
        if #names == 0 then
            translateFields(fields)
        end
        for _, name in ipairs(names) do
            fields[name] = translateText(fields[name]) or fields[name]
        end
    end
end

-- the messages of the chat stay as they were written
local function isKept(widget)
    for _ = 1, 4 do
        if not widget then
            return false
        end
        if widget.keepLanguage then
            return true
        end
        widget = widget:getParent()
    end
    return false
end

local function retranslateWidget(widget)
    local styled
    for _, change in ipairs(widget:retranslateStyle()) do
        styled = styled or {}
        styled[change[2]] = change[3]
        if change[1] == 'placeholder' and change[2] ~= change[3] then
            widget:mergeStyle({ placeholder = change[3] })
        end
    end

    local keys = widget.translatedKeys
    local function translate(text)
        local new = text and (keys and keys[text] and tr(keys[text]) or styled and styled[text]) or translateText(text)
        if new and ambiguous[new] and current.plain[new] then
            rememberKey(widget, new)
        end
        return new
    end

    -- the text of a field belongs to the player
    local isField = widget.isEditable and widget:isEditable()
    local text = not isField and widget:getText() or ''
    if text ~= '' then
        local elided, colored = widget.elidedText, widget:getColoredSource()
        if elided and elided.shown == text then
            local new = translate(elided.text)
            if new and new ~= elided.text and not isKept(widget) then
                if elided.fit then
                    elided.fit(widget, new)
                else
                    widget:setElidedText(new, elided.width)
                end
            end
        elseif colored ~= '' then
            local new = translateColored(colored)
            if new and not isKept(widget) then
                widget:setColoredText(new)
            end
        else
            local new = translate(text)
            if new and new ~= text and not isKept(widget) then
                widget:setText(new)
            end
        end
    end

    if widget.widthBeforeGrow then
        widget:setWidth(widget.widthBeforeGrow)
        widget:growToText()
    end

    local tooltip = widget.tooltip
    if type(tooltip) == 'string' then
        widget.tooltip = translate(tooltip) or tooltip
    end
    local marked = widget.parseColoreDisplay
    if type(marked) == 'string' then
        widget.parseColoreDisplay = translateMarked(marked) or marked
    end
    local special = widget.specialtooltip
    if type(special) == 'table' then
        translateFields(special)
        widget.specialtooltip = special
    end

    if widget.onLanguageChange then
        widget:onLanguageChange(translate)
    end
end

-- called by changeLocale, already with the new language in use; from: name of the language before
function retranslateClient(from, to)
    indexes = {}
    local names = { from }
    for name in pairs(history) do
        if name ~= from and name ~= to then
            names[#names + 1] = name
        end
    end
    for _, name in ipairs(names) do
        local entry = historyOf(name)
        indexes[#indexes + 1] = { plain = entry.plain, made = indexMade(entry) }
    end

    retranslateTables()
    signalcall(g_app.onLanguageChange, to)
    for _, widget in ipairs(g_ui.getAllWidgets()) do
        if not widget:isDestroyed() then
            local ok, err = pcall(retranslateWidget, widget)
            if not ok then
                g_logger.error('language of the widget ' .. tostring(widget:getId()) .. ': ' .. tostring(err))
            end
        end
    end
    signalcall(g_app.onLanguageChanged, to)
    indexes = {}
end
