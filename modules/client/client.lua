-- The anthem is the title track of the sound bank (music template of type TITLE): it plays on the login screen and
-- gives way to the music the server asks for (0x85). Volume and the "Anthem" box are followed by the engine.
local titleTrack = 0
local started = false

function playTitleMusic()
    if not started or not g_sounds or g_game.isOnline() then
        return
    end

    if g_sounds.playTitleMusic() then
        titleTrack = g_sounds.getMusicTemplateId()
    end
end

local function onGameStart()
    -- no music asked for yet: the anthem fades out
    if titleTrack ~= 0 and g_sounds.getMusicTemplateId() == titleTrack then
        g_sounds.setMusicTemplate(0)
    end
end

local function onGameEnd()
    playTitleMusic()
end

function startup()
    started = true
    playTitleMusic()

    -- Check for startup errors
    local errtitle = nil
    local errmsg = nil

    if g_graphics.getRenderer():lower():match('gdi generic') then
        errtitle = tr('Graphics card driver not detected')
        errmsg = tr(
            'No graphics card detected, everything will be drawn using the CPU,\nthus the performance will be really bad.\nPlease update your graphics driver to have a better performance.')
    end

    -- init.lua found a config.otml it could not read (official caption and text, 15.40)
    if not errmsg and CONFIGURATION_INVALID then
        errtitle = tr('Loading configuration failed')
        errmsg = tr('Tibia could not load the configuration file.\n\nAll settings in the options menu such as your\nhotkeys have been reset.')
        CONFIGURATION_INVALID = nil
    end

    -- Show entergame
    if errmsg or errtitle then
        local msgbox = displayErrorBox(errtitle, errmsg)
        msgbox.onOk = function()
            EnterGame.firstShow()
        end
    else
        EnterGame.firstShow()
    end
    if g_app.hasUpdater() and g_sounds then
        g_sounds.setAudioEnabled(g_settings.getBoolean('enableAudio', true))
    end
end

function init()
    if g_app.hasUpdater() then
        connect(g_app, {
            onUpdateFinished = startup,
        })
    else
        connect(g_app, {
            onRun = startup,
        })
    end

    if g_sounds then
        connect(g_game, {
            onGameStart = onGameStart,
            onGameEnd = onGameEnd
        })
    end
end

function terminate()
    if g_app.hasUpdater() then
        disconnect(g_app, {
            onUpdateFinished = startup,
        })
    else
        disconnect(g_app, {
            onRun = startup,
        })
    end

    if g_sounds then
        disconnect(g_game, {
            onGameStart = onGameStart,
            onGameEnd = onGameEnd
        })
    end
end
