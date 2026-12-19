function g_game.getRsa()
    return G.currentRsa
end

function g_game.findPlayerItem(itemId, subType, tier)
    local localPlayer = g_game.getLocalPlayer()
    if localPlayer then
        for slot = InventorySlotFirst, InventorySlotLast do
            local item = localPlayer:getInventoryItem(slot)
            if item and item:getId() == itemId and (subType == -1 or item:getSubType() == subType) then
                return item
            end
        end
    end

    return g_game.findItemInContainers(itemId, subType, tier or 0)
end

function g_game.chooseRsa(host)
    if G.currentRsa ~= CIPSOFT_RSA and G.currentRsa ~= OTSERV_RSA then
        return
    end
    if host:ends('.tibia.com') or host:ends('.cipsoft.com') then
        g_game.setRsa(CIPSOFT_RSA)

        -- always the Windows value: with Linux (4) the official RSA block has a layout this client does not write
        g_game.setCustomOs(OsTypes.Windows)
    else
        if G.currentRsa == CIPSOFT_RSA then
            -- 0 = no custom value (the old -1 became 65535 in the u16 and was sent as the OS)
            g_game.setCustomOs(OsTypes.None)
        end
        g_game.setRsa(OTSERV_RSA)
    end
end

function g_game.setRsa(rsa, e)
    e = e or '65537'
    g_crypt.rsaSetPublicKey(rsa, e)
    G.currentRsa = rsa
end

function g_game.isOfficialTibia()
    return G.currentRsa == CIPSOFT_RSA
end

-- Single-version client: this build only speaks the version below.
-- There is no version selector; do not add version branches in new code.
-- To move to a newer version, change this number and review the packets that changed in it.
local FIXED_CLIENT_VERSION = 1540

local supportedClients = { FIXED_CLIENT_VERSION }

function g_game.getFixedClientVersion()
    return FIXED_CLIENT_VERSION
end

function g_game.getSupportedClients()
    return supportedClients
end

g_gameConfig.setLastSupportedVersion(supportedClients[#supportedClients])

-- The client version and protocol version where
-- unsynchronized for some releases, not sure if this
-- will be the normal standard.

-- Client Version: Publicly given version when
-- downloading Cipsoft client.

-- Protocol Version: Previously was the same as
-- the client version, but was unsychronized in some
-- releases, now it needs to be verified and added here
-- if it does not match the client version.

-- Reason for defining both: The server now requires a
-- Client version and Protocol version from the client.

-- Important: Use getClientVersion for specific protocol
-- features to ensure we are using the proper version.

function g_game.getClientProtocolVersion(client)
    local clients = {
        [980] = 971,
        [981] = 973,
        [982] = 974,
        [983] = 975,
        [984] = 976,
        [985] = 977,
        [986] = 978,
        [1001] = 979,
        [1002] = 980
    }
    return clients[client] or client
end

if not G.currentRsa then
    g_game.setRsa(OTSERV_RSA)
end

function g_game.closeContainerByItemId(itemId, tier)
    if not itemId then
        return false
    end
    local containersToClose = {}
    for _, container in pairs(g_game.getContainers()) do
        local containerItem = container:getContainerItem()
        if containerItem and containerItem:getId() == itemId then
            local containerTier = containerItem.getTier and containerItem:getTier() or nil
            if not tier or containerTier == tier then
                table.insert(containersToClose, container)
            end
        end
    end
    for _, container in ipairs(containersToClose) do
        g_game.close(container)
    end
    return #containersToClose > 0
end
