function init()
    connect(g_game, {
        onGameStart = online,
        onGameEnd = offline
    })
    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_game, {
        onGameStart = online,
        onGameEnd = offline
    })
    offline()
end

function online()
    Keybind.new("Movement", "Mount/dismount", "Ctrl+R", "")
    Keybind.bind("Movement", "Mount/dismount", {
        {
          type = KEY_DOWN,
          callback = toggleMount,
        }
      })
end

function offline()
    Keybind.delete("Movement", "Mount/dismount")
end

function toggleMount()
    local player = g_game.getLocalPlayer()
    if player then
        player:toggleMount()
    end
end

function mount()
    local player = g_game.getLocalPlayer()
    if player then
        player:mount()
    end
end

function dismount()
    local player = g_game.getLocalPlayer()
    if player then
        player:dismount()
    end
end
