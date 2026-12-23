-- Files of an imported backup, waiting for the start of the client: they replace the ones of the user before anything
-- reads them (corelib loads the hotkeys, the other modules their own files). Filled by the Help page of the Options.
PendingImport = {
    DIR = '/backup/pending-import',
    applied = false -- this start put an imported backup in place
}

local function eachFile(path, callback)
    for _, name in ipairs(g_resources.listDirectoryFiles(path)) do
        local child = path .. '/' .. name
        if g_resources.directoryExists(child) then
            eachFile(child, callback)
        else
            callback(child)
        end
    end
end

function PendingImport.discard()
    if g_resources.directoryExists(PendingImport.DIR) then
        eachFile(PendingImport.DIR, function(file) g_resources.deleteFile(file) end)
    end
end

function PendingImport.apply()
    if not g_resources.directoryExists(PendingImport.DIR) then
        return
    end

    eachFile(PendingImport.DIR, function(file)
        local target = file:sub(#PendingImport.DIR + 1)
        local folder = target:match('^(.+)/[^/]+$')
        if folder then
            g_resources.makeDir(folder)
        end
        local ok, data = pcall(g_resources.readFileContents, file)
        if ok and data and g_resources.writeFileContents(target, data) then
            g_resources.deleteFile(file)
            PendingImport.applied = true
            if target == '/config.otml' then
                g_configs.loadSettings(target)
            end
        end
    end)
end
