-- "Memorial": who bought the Golden Outfit and the Royal Costume, as OutfitMemorialDialog.qml of the official client
-- 15.40. The server opens it with 0xB0 OUTFITMEMORIAL (15.40 (client.exe)):
--   u32 x3 gold costs, 3 lists (u16 count + strings) of Golden Outfit owners,
--   u16 x6 tokens (silver, gold) of each step, 3 lists of Royal Costume owners.
-- The engine gives the values to g_game.onOutfitMemorial, positional in that order or as one table with the names of
-- the official controller (baseGoldenOutfitCost, fullTokenOutfitOwners...).

local GOLDEN, TOKEN = 'golden', 'token'
-- official text indentation (outfitmemorial_*_baseoutfit and outfitmemorial_list_entry)
local STEP_INDENT = string.rep(' ', 10)
local ENTRY_INDENT = string.rep(' ', 14)

local window = nil
local data = nil
local activeTab = GOLDEN

-- %L1 of the official texts: the number with the thousands separator of the English client
local function formatNumber(value)
    local text = tostring(math.floor(tonumber(value) or 0))
    local sign, digits = text:match('^(-?)(%d+)$')
    if not digits then
        return text
    end
    local separator = ','
    local grouped = digits:reverse():gsub('(%d%d%d)', '%1' .. separator:reverse()):reverse()
    if grouped:sub(1, #separator) == separator then
        grouped = grouped:sub(#separator + 1)
    end
    return sign .. grouped
end

local function list(value)
    return type(value) == 'table' and value or {}
end

-- the positional values of the event, in the order of 0xB0, become the fields of the official controller
local function toData(first, ...)
    if type(first) == 'table' and #first == 0 and next(first) ~= nil then
        local d = first
        for _, name in ipairs({ 'baseGoldenOutfitOwners', 'oneAddonGoldenOutfitOwners', 'fullGoldenOutfitOwners',
            'baseTokenOutfitOwners', 'oneAddonTokenOutfitOwners', 'fullTokenOutfitOwners' }) do
            d[name] = list(d[name])
        end
        return d
    end
    local v = { first, ... }
    -- form of the engine (ProtocolGame::parseOutfitMemorial): goldenPrices {3}, goldenOwners {3 lists},
    -- tokenPrices {6}, tokenOwners {3 lists}; flattened into the positional order of 0xB0
    if type(first) == 'table' and type(first[1]) == 'number' and type(v[2]) == 'table' and type(v[3]) == 'table' then
        local prices, owners, tokens, tokenOwners = first, list(v[2]), list(v[3]), list(v[4])
        v = { prices[1], prices[2], prices[3], owners[1], owners[2], owners[3],
            tokens[1], tokens[2], tokens[3], tokens[4], tokens[5], tokens[6],
            tokenOwners[1], tokenOwners[2], tokenOwners[3] }
    end
    -- ASSUMED(15.40): each group is base, one addon, full, in the order of the fields (+0x78.. and +0x84..)
    return {
        baseGoldenOutfitCost = v[1] or 0,
        oneAddonGoldenOutfitCost = v[2] or 0,
        fullGoldenOutfitCost = v[3] or 0,
        baseGoldenOutfitOwners = list(v[4]),
        oneAddonGoldenOutfitOwners = list(v[5]),
        fullGoldenOutfitOwners = list(v[6]),
        baseTokenOutfitSilverToken = v[7] or 0,
        baseTokenOutfitGoldToken = v[8] or 0,
        oneAddonTokenOutfitSilverToken = v[9] or 0,
        oneAddonTokenOutfitGoldToken = v[10] or 0,
        fullTokenOutfitSilverToken = v[11] or 0,
        fullTokenOutfitGoldToken = v[12] or 0,
        baseTokenOutfitOwners = list(v[13]),
        oneAddonTokenOutfitOwners = list(v[14]),
        fullTokenOutfitOwners = list(v[15])
    }
end

local function listText(names)
    local text = ''
    for _, name in ipairs(names) do
        text = text .. ENTRY_INDENT .. '- ' .. name .. '\n'
    end
    return text .. '\n'
end

-- the text of a tab, built as the TibiaTextArea of the QML
function buildText(d, tab)
    if not d then
        return tr('Unknown')
    end
    local steps = { 'full', 'oneAddon', 'base' }
    if tab == GOLDEN then
        local captions = {
            full = 'Full Outfit for %s gold:',
            oneAddon = 'With One Addon for %s gold:',
            base = 'Basic Outfit for %s gold:'
        }
        if #d.baseGoldenOutfitOwners == 0 and #d.oneAddonGoldenOutfitOwners == 0 and #d.fullGoldenOutfitOwners == 0 then
            return tr('The Golden Outfit has not been acquired by anyone yet.')
        end
        local text = tr('The following characters have spent a fortune on a Golden Outfit:') .. '\n\n'
        for _, step in ipairs(steps) do
            local owners = d[step .. 'GoldenOutfitOwners']
            if #owners > 0 then
                text = text .. STEP_INDENT .. tr(captions[step], formatNumber(d[step .. 'GoldenOutfitCost'])) .. '\n'
                text = text .. listText(owners)
            end
        end
        return text
    end

    local captions = {
        full = 'Full Outfit for %s Silver Tokens and %s Gold Tokens:',
        oneAddon = 'With One Addon for %s Silver Tokens and %s Gold Tokens:',
        base = 'Basic Outfit for %s Silver Tokens and %s Gold Tokens:'
    }
    if #d.baseTokenOutfitOwners == 0 and #d.oneAddonTokenOutfitOwners == 0 and #d.fullTokenOutfitOwners == 0 then
        return tr('The Royal Costume has not been acquired by anyone yet.')
    end
    local text = tr('The following characters have spent a fortune on a Royal Costume:') .. '\n\n'
    for _, step in ipairs(steps) do
        local owners = d[step .. 'TokenOutfitOwners']
        if #owners > 0 then
            text = text .. STEP_INDENT .. tr(captions[step], formatNumber(d[step .. 'TokenOutfitSilverToken']),
                formatNumber(d[step .. 'TokenOutfitGoldToken'])) .. '\n'
            text = text .. listText(owners)
        end
    end
    return text
end

local function draw()
    if not window then
        return
    end
    local area = window:getChildById('text')
    area:setText(buildText(data, activeTab))
    area:setCursorPos(0)
end

local function selectTab(tab)
    activeTab = tab
    draw()
end

function close()
    if window then
        window:destroy()
        window = nil
    end
    data = nil
end

function open(...)
    data = toData(...)
    if not window then
        window = g_ui.displayUI('outfitmemorial')
        local bar = window:getChildById('tabBar')
        bar:addTab(GOLDEN, tr('Golden Outfit'), '/images/game/outfitmemorial/icon-goldenoutfit',
            { tooltip = tr('Golden Outfit') })
        bar:addTab(TOKEN, tr('Royal Costume'), '/images/game/outfitmemorial/icon-crownsetoutfit',
            { tooltip = tr('Royal Costume') })
        bar.onTabChange = function(_, tabId)
            selectTab(tabId)
        end
        -- the dialog opens on the Golden Outfit tab
        activeTab = GOLDEN
        bar:setActiveTab(GOLDEN)
    end
    window:show()
    window:raise()
    window:focus()
    draw()
end

-- for the offline tests
function getWindow()
    return window
end

function init()
    connect(g_game, {
        onOutfitMemorial = open,
        onGameEnd = close
    })
end

function terminate()
    disconnect(g_game, {
        onOutfitMemorial = open,
        onGameEnd = close
    })
    close()
end
