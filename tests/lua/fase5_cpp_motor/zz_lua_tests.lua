-- Phase 5 offline tests, audit 2026-12-17, group "cpp_motor" (items 16-18 and 16-21). No official source applies:
-- these are engine-only changes. The sources are read from the repository root (run_lua_tests.ps1 starts the client
-- with the working directory at the root), so the checks are on the code itself.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_cpp_motor
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function test(name, fn)
    report(name, pcall(fn))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function truthy(value, label)
    if not value then
        error((label or 'value') .. ' should be true', 2)
    end
end

local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" not in the text', 2)
    end
end

local function hasNot(text, part, label)
    if tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" should not be in the text', 2)
    end
end

local function count(text, part)
    local n, from = 0, 1
    while true do
        local s, e = text:find(part, from, true)
        if not s then return n end
        n, from = n + 1, e + 1
    end
end

local function exists(path)
    local file = io.open(path, 'rb')
    if file then file:close() return true end
    return false
end

local function read(path)
    local file = assert(io.open(path, 'rb'), 'cannot open ' .. path)
    local text = file:read('*a')
    file:close()
    return text
end

-- body of MapView::drawFloor, up to the next MapView:: method
local function drawFloorBody(cpp)
    local start = assert(cpp:find('void MapView::drawFloor(', 1, true), 'drawFloor not found')
    local stop = cpp:find('\nvoid MapView::', start + 1, true) or #cpp
    return cpp:sub(start, stop)
end

local function run()
    truthy(exists('src/client/mapview.cpp'), 'working directory is the repository root')

    -- 16-18 drawFloor -------------------------------------------------------------------------------------------
    test('16-18: mapview.h declares the reused walking-tile list', function()
        has(read('src/client/mapview.h'), 'std::vector<std::pair<TilePtr, uint32_t>> m_walkingTiles;', 'member')
    end)

    test('16-18: drawFloor has no per-floor local vector', function()
        local body = drawFloorBody(read('src/client/mapview.cpp'))
        hasNot(body, 'std::vector<std::pair<TilePtr, uint32_t>> walking_tiles', 'local vector')
        has(body, 'auto& walking_tiles = m_walkingTiles;', 'alias to the member')
    end)

    test('16-18: the list is emptied at the start of each floor, before the tile loop', function()
        local body = drawFloorBody(read('src/client/mapview.cpp'))
        local floorLoop = assert(body:find('for (int_fast8_t z = m_floorMax; z >= m_floorMin; --z)', 1, true), 'floor loop')
        local alias = assert(body:find('auto& walking_tiles = m_walkingTiles;', 1, true), 'alias')
        local firstClear = assert(body:find('walking_tiles.clear();', alias, true), 'clear after alias')
        local tileLoop = assert(body:find('for (const auto& tile : map.tiles)', 1, true), 'tile loop')
        truthy(floorLoop < alias and alias < firstClear and firstClear < tileLoop, 'order floor > alias > clear > tiles')
    end)

    test('16-18: drawing order kept (queue, flush on upper-right tile, flush at the end, both in reverse)', function()
        local body = drawFloorBody(read('src/client/mapview.cpp'))
        has(body, 'walking_tiles.emplace_back(tile, tileFlags);', 'queue')
        has(body, 'g_map.getTile(tile->getPosition().translated(1, -1, 0))', 'upper-right tile lookup')
        has(body, '!upper_right_tile->hasWalkingCreature()', 'flush condition')
        eq(count(body, 'for (int i = walking_tiles.size() - 1; i >= 0; i--)'), 2, 'reverse flush loops')
        eq(count(body, 'walking_tiles.clear();'), 3, 'clear: start of floor, after each flush, after the tail flush')
        has(body, 'if (!walking_tiles.empty())', 'tail flush')
    end)

    -- 16-21 orphan shader manager and stale project entry ----------------------------------------------------
    test('16-21: orphan src/client/shadermanager.cpp is gone, the engine one stays', function()
        truthy(not exists('src/client/shadermanager.cpp'), 'orphan file removed')
        truthy(not exists('src/client/shadermanager.h'), 'no client header either')
        truthy(exists('src/framework/graphics/shadermanager.cpp'), 'engine shader manager')
        truthy(exists('src/framework/graphics/shadermanager.h'), 'engine shader manager header')
    end)

    test('16-21: CMakeLists and vcxproj build only the engine shader manager', function()
        local cmake = read('src/CMakeLists.txt')
        has(cmake, 'framework/graphics/shadermanager.cpp', 'cmake engine file')
        hasNot(cmake, 'client/shadermanager', 'cmake orphan')
        local proj = read('vc18/otclient.vcxproj')
        has(proj, '..\\src\\framework\\graphics\\shadermanager.cpp', 'vcxproj engine file')
        hasNot(proj, 'src\\client\\shadermanager', 'vcxproj orphan')
    end)

    test('16-21: vcxproj no longer lists the missing stdext/format.h', function()
        truthy(not exists('src/framework/stdext/format.h'), 'format.h really does not exist')
        hasNot(read('vc18/otclient.vcxproj'), 'stdext\\format.h', 'stale entry')
    end)

    test('16-21: every ClCompile/ClInclude of the vcxproj exists on disk', function()
        local proj = read('vc18/otclient.vcxproj')
        local missing, total = {}, 0
        for path in proj:gmatch('<Cl%a+ Include="%.%.\\([^"]+)"') do
            total = total + 1
            local rel = path:gsub('\\', '/')
            if not exists(rel) then missing[#missing + 1] = rel end
        end
        truthy(total > 300, 'entries parsed (' .. total .. ')')
        eq(#missing, 0, 'missing files (' .. table.concat(missing, ', ') .. ')')
    end)

    test('16-21: every .cpp listed in src/CMakeLists.txt exists on disk', function()
        local cmake = read('src/CMakeLists.txt')
        local missing, total = {}, 0
        for line in cmake:gmatch('[^\n]+') do
            local path = line:match('^%s*([%w_/%.%-]+%.cpp)%s*$')
            if path then
                total = total + 1
                if not exists('src/' .. path) then missing[#missing + 1] = path end
            end
        end
        truthy(total > 150, 'entries parsed (' .. total .. ')')
        eq(#missing, 0, 'missing files (' .. table.concat(missing, ', ') .. ')')
    end)

    -- the error was raised inside the catch block and freed the message twice: the client closed on the first one
    test('a C++ call that fails raises a Lua error and the client goes on', function()
        for _ = 1, 500 do
            local ok, message = pcall(g_game.setClientVersion, {})
            eq(ok, false, 'call with a wrong argument')
            truthy(tostring(message):find('C++ call failed', 1, true), 'message: ' .. tostring(message))
        end
        local ok, message = pcall(dofile, '/no_such_file.lua')
        eq(ok, false, 'dofile of a missing file')
        truthy(tostring(message):find('no_such_file', 1, true), 'message: ' .. tostring(message))
        pcall(dofiles, '/no_such_folder')
    end)

    -- getStyleName read the style without checking it: a widget created without one closed the client
    test('getStyleName of every widget, the ones without a style included', function()
        local total, noStyle = 0, 0
        local function visit(widget)
            total = total + 1
            local name = widget:getStyleName()
            if not widget:getStyle() then
                noStyle = noStyle + 1
                eq(name, '', 'name of a widget without style')
            end
        end
        visit(rootWidget)
        for _, widget in ipairs(rootWidget:recursiveGetChildren()) do visit(widget) end
        truthy(total > 1000, 'widgets visited (' .. total .. ')')
        truthy(noStyle > 0, 'at least one widget without style')
    end)

    test('16-21: the shader manager still works at runtime', function()
        truthy(g_shaders ~= nil, 'g_shaders binding')
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 2500)
end
