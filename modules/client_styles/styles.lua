-- Design system (docs/referencia/design-system.md): tokens, variaveis antigas e componentes carregam antes dos
-- outros estilos, porque os estilos herdam deles.
local PRELOADED_STYLES = { '/styles/0-tokens.otui', '/styles/0-vars.otui' }
local COMPONENTS_DIR = 'styles/components'
local loadedFiles = {}

local function normalizePath(file)
    return ('/' .. file):gsub('/+', '/')
end

local resourceLoaders = {
    ["otui"] = g_ui.importStyle,
    ["otfont"] = g_fonts.importFont,
    ["ttf"] = g_fonts.importFont,
    ["otf"] = g_fonts.importFont,
    ["otps"] = g_particles.importParticle,
}

function init()
    local device = g_platform.getDevice()
    loadedFiles = {}
    for _, file in ipairs(PRELOADED_STYLES) do
        if not g_ui.importStyle(file, false) then
            error('Failed to import global OTUI variables: ' .. file)
        end
        loadedFiles[normalizePath(file)] = true
    end
    importResources(COMPONENTS_DIR, "otui")
    importResources("styles", "otui", device)
    importResources("fonts/otfont", "otfont", device)
    importResources("fonts//ttf", "ttf", device)
    importResources("fonts/ttf", "otf", device)
    importResources("particles", "otps", device)

    g_mouse.loadCursors('/cursors/cursors')
    g_gameConfig.loadFonts()
end

function terminate()
end

function importResources(dir, type, device)
    local path = '/' .. dir .. '/'
    local files = g_resources.listDirectoryFiles(path, true, false, true)
    for _, file in pairs(files) do
        local key = normalizePath(file)
        if g_resources.isFileType(file, type) and not loadedFiles[key] then
            loadedFiles[key] = true
            resourceLoaders[type](file)
        end
    end

    -- try load device specific resources
    if device then
        local devicePath = g_platform.getDeviceShortName(device.type)
        if devicePath ~= "" then
            table.insertall(files, importResources(dir .. '/' .. devicePath, type))
        end
        local osPath = g_platform.getOsShortName(device.os)
        if osPath ~= "" then
            table.insertall(files, importResources(dir .. '/' .. osPath, type))
        end
        return
    end
    return files
end

function reloadParticles()
    g_particles.terminate()
    local device = g_platform.getDevice()
    importResources("particles", "otps", device)
end
