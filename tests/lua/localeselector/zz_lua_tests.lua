-- Language select of the options window: list, flags, click and reload, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite localeselector
-- The reload brings this module back too, so the second part runs in the next load (stage kept in _G).
_G.zzLocale = _G.zzLocale or { stage = 1, passed = 0, failed = 0 }
local state = _G.zzLocale

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then state.passed = state.passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else state.failed = state.failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(err)) end
end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function options() return modules.client_options end
local function select() return options().controller.ui.languageButton end
local function menu() return rootWidget:recursiveGetChildById('localePopupMenu') end
local function center(widget)
    return { x = widget:getX() + math.floor(widget:getWidth() / 2), y = widget:getY() + math.floor(widget:getHeight() / 2) }
end
local function press() select().onMousePress(select(), center(select()), MouseLeftButton) end
local function shot(name) g_app.doScreenshot('wtest_locale_' .. name .. '.png') end

local stages = {
    {
        function()
            if EnterGame and EnterGame.hide then EnterGame.hide() end
            -- the runner restores config.otml at the end
            if modules.client_locales.getCurrentLocale().name ~= 'pt' then
                state.stage = 1
                modules.client_locales.setLocale('pt')
                return g_modules.reloadModules()
            end
            options().show()
        end,
        function()
            test('closed: flag of the language in use, nothing over it', function()
                assert(select().flag:getImageSource():find('flags/pt'), select().flag:getImageSource())
                eq(select():getHeight(), 20, 'height')
                eq(rootWidget:recursiveGetChildByPos(center(select()), false):getId(), 'languageButton', 'widget on top')
            end)
            shot('closed')
        end,
        function() press() end,
        function()
            test('open: the four other languages, below the select', function()
                assert(menu(), 'list not open')
                eq(select():isOn(), true, 'select on')
                local names = {}
                for _, entry in ipairs(menu():getChildren()) do
                    names[#names + 1] = entry.flag:getImageSource():match('(%a+)%.?p?n?g?$')
                    assert(entry:getTextSize().width + entry:getTextOffset().x < entry:getWidth(), 'text cut')
                end
                eq(table.concat(names, ','), 'de,en,es,pl', 'languages')
                eq(menu():getY(), select():getY() + select():getHeight(), 'top')
            end)
            shot('open')
        end,
        function()
            menu():destroy()
            test('closing gives the select back its normal state', function() eq(select():isOn(), false) end)
            local window = options().controller.ui
            window:breakAnchors()
            window:setY(rootWidget:getHeight() - window:getHeight())
        end,
        function() press() end,
        function()
            test('no room below: opens above, not over the select', function()
                eq(menu():getY() + menu():getHeight(), select():getY(), 'bottom of the list')
            end)
            shot('above')
            state.stage = 2
            local entry = menu():getChildByIndex(2)
            entry.onClick(entry)
        end,
    },
    {
        function() end,
        function()
            test('click changes the language at once and the options come back open', function()
                eq(modules.client_locales.getCurrentLocale().name, 'en', 'language')
                eq(g_settings.get('locale'), 'en', 'saved')
                eq(options().controller.ui:isVisible(), true, 'options visible')
                assert(select().flag:getImageSource():find('flags/en'), select().flag:getImageSource())
                eq(select():isOn(), false, 'select on')
            end)
            shot('changed')
        end,
        function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', state.passed, state.failed))
            g_app.exit()
        end,
    },
}

function init()
    local steps, i, stage = stages[state.stage], 0, state.stage
    local function nextStep()
        i = i + 1
        if not steps[i] then return end
        local ok, err = pcall(steps[i])
        if not ok then test('step ' .. i, function() error(err) end) end
        if state.stage == stage then scheduleEvent(nextStep, 600) end
    end
    scheduleEvent(nextStep, 3000)
end
