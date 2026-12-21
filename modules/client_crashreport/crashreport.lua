-- Error Report (CrashReportDialog.qml, 15.40): after the client crashed in the last session, the dialog shows the
-- minimum data and the full report and asks for a comment.
--
-- The crash handler of the engine appends each crash to "crashreport.log" (Windows, current dir) or
-- "crash_report.log" (Linux/macOS) next to the client (src/framework/platform/*crashhandler.cpp). This module keeps
-- in g_settings how much of that file it has already shown; a longer file means a new crash.
--
-- As the official (crashReportUrl), the report goes by HTTP to the site of the server (Services.crashReport): everything
-- with "Send Full Report", only the minimum data with Cancel. The body is ours (JSON): the official one is a multipart
-- form with a minidump, which this engine does not write. A copy stays in the write directory
-- (crashreport-<date>.txt), also when the site does not answer or the service is not configured.

local SEEN_SETTING = 'crashReportSeenSize'
local CRASH_FILES = { '/crashreport.log', '/crash_report.log' }
local MINIMAL_KEYS = { 'app name', 'app version', 'build compiler', 'build date', 'build type', 'build revision',
    'crash date', 'exception', 'exception address' }

-- the site refuses longer reports
local MAX_REPORT_SIZE = 100000

local dialog
local pending -- { file, size, text }
local showEvent

-- the part of the crash log written after `seenSize` bytes (the whole file when it is shorter: a new file);
-- nil when nothing new
function findNewReport(content, seenSize)
    content = content or ''
    seenSize = tonumber(seenSize) or 0
    if #content == 0 or #content == seenSize then
        return nil
    end
    local part = #content > seenSize and content:sub(seenSize + 1) or content
    -- a file with many crashes: the dialog is about the last one
    local last
    local position = 1
    while true do
        local found = part:find('== application crashed', position, true)
        if not found then
            break
        end
        last = found
        position = found + 1
    end
    if last then
        part = part:sub(last)
    end
    part = part:gsub('^%s+', ''):gsub('%s+$', '')
    return part ~= '' and part or nil
end

-- the header lines of the engine report (crashhandler.cpp), plus this machine; the backtrace stays in the full report
function minimalInformation(report)
    local lines = {}
    for line in (report or ''):gmatch('[^\n]+') do
        local key = line:match('^%s*([%a ]+):')
        if key then
            key = key:lower():gsub('%s+$', '')
            for _, wanted in ipairs(MINIMAL_KEYS) do
                if key == wanted then
                    lines[#lines + 1] = line:gsub('^%s+', ''):gsub('%s+$', '')
                    break
                end
            end
        end
    end
    local os = g_platform and g_platform.getOSName and g_platform.getOSName() or ''
    if os ~= '' then
        lines[#lines + 1] = 'operating system: ' .. os
    end
    return table.concat(lines, '\n')
end

-- text kept on disk; the full report has the comment, the character and the backtrace
function buildReport(minimal, comment, character, full, fullReport)
    local parts = { '== Error Report (' .. (fullReport and 'full' or 'minimum') .. ')', minimal or '' }
    if fullReport then
        if comment and comment ~= '' then
            parts[#parts + 1] = 'comment: ' .. comment
        end
        if character and character ~= '' then
            parts[#parts + 1] = 'character: ' .. character
        end
        parts[#parts + 1] = full or ''
    end
    return table.concat(parts, '\n') .. '\n'
end

-- folders of the backtrace can hold the name of the Windows or Linux user: only the file names stay
function withoutFolders(report)
    report = (report or ''):gsub('%a:[\\/][^\n]*\\', '')
    return (report:gsub('(%s)/[^\n]*/', '%1'))
end

-- the client keeps texts in Latin-1 and JSON is UTF-8
local function latin1ToUtf8(text)
    return (text:gsub('[\128-\255]', function(char)
        local code = char:byte()
        return string.char(0xC0 + math.floor(code / 64), 0x80 + code % 64)
    end))
end

-- body of the request; the comment, the character and the backtrace only go with the full report
function buildRequest(minimal, comment, character, full, fullReport)
    local body = { Type = 'crashReport', FullReport = fullReport, MinimalInformation = minimal or '' }
    if fullReport then
        body.Comment = comment or ''
        body.Character = character or ''
        body.Report = (full or ''):sub(1, MAX_REPORT_SIZE)
    end
    for key, value in pairs(body) do
        if type(value) == 'string' then
            body[key] = latin1ToUtf8(value)
        end
    end
    return body
end

local function upload(body)
    local url = Services and Services.crashReport
    if not url or url == '' then
        return
    end
    HTTP.post(url, json.encode(body), function(_, err)
        if err then
            g_logger.warning('[CrashReport] uploading the report failed: ' .. tostring(err))
        else
            g_logger.info('[CrashReport] report sent')
        end
    end, false)
end

local function readCrashLog()
    for _, file in ipairs(CRASH_FILES) do
        if g_resources.fileExists(file) then
            local ok, content = pcall(g_resources.readFileContents, file)
            if ok and content then
                return file, content
            end
        end
    end
    return nil, ''
end

local function markSeen()
    if pending then
        g_settings.set(SEEN_SETTING, pending.size)
        g_configs.saveSettings()
    end
end

function showDialog(report)
    if dialog then
        dialog:destroy()
    end
    report = withoutFolders(report)
    dialog = g_ui.createWidget('CrashReportDialog', rootWidget)
    dialog:recursiveGetChildById('minimalInformation'):setText(minimalInformation(report))
    -- official crashreport_dialog_no_log_messages when the report has nothing more
    dialog:recursiveGetChildById('logMessages'):setText(report ~= '' and report or tr('There are no relevant log messages.'))
    local character = g_settings.getString('last-used-character')
    dialog:recursiveGetChildById('characterNameField'):setText(character)
    -- official: the character row only when there is a name
    dialog:recursiveGetChildById('characterRow'):setVisible(character ~= '')
    dialog:raise()
    dialog:focus()
    dialog:recursiveGetChildById('commentText'):focus()
    return dialog
end

function getDialog()
    return dialog
end

-- official controller.sendReport(comment, fullReport); Cancel sends the minimum
function sendReport(fullReport)
    if not dialog then
        return
    end
    local minimal = dialog:recursiveGetChildById('minimalInformation'):getText()
    local full = dialog:recursiveGetChildById('logMessages'):getText()
    local comment = dialog:recursiveGetChildById('commentText'):getText()
    local character = dialog:recursiveGetChildById('characterNameField'):getText()
    local text = buildReport(minimal, comment, character, full, fullReport == true)
    local fileName = '/crashreport-' .. os.date('%Y%m%d-%H%M%S') .. '.txt'
    local ok, err = pcall(g_resources.writeFileContents, fileName, text)
    if not ok or err == false then
        g_logger.warning('[CrashReport] could not save ' .. fileName .. ': ' .. tostring(err))
    else
        g_logger.info('[CrashReport] report saved to ' .. g_resources.getWriteDir() .. fileName:sub(2))
    end
    upload(buildRequest(minimal, comment, character, full, fullReport == true))
    markSeen()
    dialog:destroy()
    dialog = nil
end

function init()
    g_ui.importStyle('crashreport')
    local file, content = readCrashLog()
    local stored = g_settings.get(SEEN_SETTING)
    -- first start with this module: the crashes already in the file are old
    if stored == nil or stored == '' then
        g_settings.set(SEEN_SETTING, #content)
        -- saved now: a crash in this same session must not be taken for an old one at the next start
        g_configs.saveSettings()
        return
    end
    local report = findNewReport(content, tonumber(stored) or 0)
    if not report then
        if #content < (tonumber(stored) or 0) then
            g_settings.set(SEEN_SETTING, #content) -- the file was deleted or replaced
            g_configs.saveSettings()
        end
        return
    end
    pending = { file = file, size = #content, text = report }
    -- over the login screen, once the client is up
    showEvent = scheduleEvent(function()
        showEvent = nil
        if not g_game.isOnline() then
            showDialog(report)
        end
    end, 500)
end

function terminate()
    if showEvent then
        removeEvent(showEvent)
        showEvent = nil
    end
    if dialog then
        dialog:destroy()
        dialog = nil
    end
    pending = nil
end
