-- Shared "Select a Game World to Play on" panel (official WorldSelection component, 15.40).
-- Worlds come in the format of the official account creation service (getaccountcreationstatus):
--   { Name, Region, PlayersOnline, PvPType (text), CreationDate (unix), PremiumOnly (0/1),
--     BattlEyeInitiallyActive (0/1), BattlEyeActivationTimestamp (unix), TransferType }

WorldSelection = {}

local PVP_HELP = {
    ['Optional PvP'] = 'Characters can only be attacked if both sides agree',
    ['Open PvP'] = 'Killing other characters is possible, but restricted',
    ['Hardcore PvP'] = 'Killing other characters is not restricted at all',
    ['Retro Open PvP'] = 'Killing other characters is possible, but restricted (old PvP rules)',
    ['Retro Hardcore PvP'] = 'Killing other characters is not restricted at all (old PvP rules)',
}

-- pvptype number of the login service -> text of the account creation service
local PVP_TYPE_NAMES = {
    [0] = 'Open PvP', [1] = 'Optional PvP', [2] = 'Hardcore PvP', [3] = 'Retro Open PvP', [4] = 'Retro Hardcore PvP'
}

local ALL = 'All'

local function toNumber(value)
    if type(value) == 'boolean' then
        return value and 1 or 0
    end
    return tonumber(value) or 0
end

local function formatMonthYear(timestamp)
    if timestamp <= 0 then
        return '-'
    end
    return os.date('!%b %Y', timestamp) -- dates of the service are UTC
end

function WorldSelection.getPvpTypeName(pvpType)
    if type(pvpType) == 'number' then
        return PVP_TYPE_NAMES[pvpType] or tostring(pvpType)
    end
    return tostring(pvpType or '')
end

function WorldSelection.getBattleEyeText(world)
    if toNumber(world.BattlEyeInitiallyActive) == 1 then
        return tr('Initially Protected')
    end
    local since = toNumber(world.BattlEyeActivationTimestamp)
    if since > 0 then
        return tr('Protected since %s.', formatMonthYear(since))
    end
    -- ASSUMED(15.40): the official text for a world without BattlEye was not found in client.en.qm; next to the
    -- world keys client.exe only holds initially_protected and create_account_dialog_protected_since_format
    return tr('Unprotected')
end

-- Worlds of the login service (playdata.worlds), used when the account creation service is not available.
function WorldSelection.fromLoginWorlds(characters)
    local worlds, seen = {}, {}
    for _, character in ipairs(characters or {}) do
        local name = character.worldName
        if name and name ~= '' and not seen[name] then
            seen[name] = true
            worlds[#worlds + 1] = {
                Name = name,
                Region = character.worldLocation or '',
                PvPType = WorldSelection.getPvpTypeName(tonumber(character.pvptype) or character.pvptype or 0),
            }
        end
    end
    return worlds
end

local function fillCombo(combo, values, current)
    combo:clearOptions()
    combo:addOption(tr(ALL), ALL)
    for _, value in ipairs(values) do
        combo:addOption(value, value)
    end
    if current then
        combo:setCurrentOptionByData(current, true)
    end
end

local function sortedKeys(set)
    local list = {}
    for key in pairs(set) do
        list[#list + 1] = key
    end
    table.sort(list)
    return list
end

-- panel: WorldSelectionPanel widget. options: { worlds, recommended, onSelect(world) }
function WorldSelection.setup(panel, options)
    local state = {
        panel = panel,
        worlds = options.worlds or {},
        recommended = options.recommended,
        onSelect = options.onSelect,
        region = ALL,
        pvpType = ALL,
        selectedName = options.selected or options.recommended,
    }
    panel.worldSelection = state

    local regions, pvpTypes = {}, {}
    for _, world in ipairs(state.worlds) do
        if world.Region and world.Region ~= '' then
            regions[world.Region] = true
        end
        if world.PvPType and world.PvPType ~= '' then
            pvpTypes[world.PvPType] = true
        end
    end

    local regionFilter = panel:getChildById('regionFilter')
    local pvpTypeFilter = panel:getChildById('pvpTypeFilter')
    fillCombo(regionFilter, sortedKeys(regions), ALL)
    fillCombo(pvpTypeFilter, sortedKeys(pvpTypes), ALL)
    regionFilter.onOptionChange = function(_, _, data)
        state.region = data or ALL
        WorldSelection.refresh(panel)
    end
    pvpTypeFilter.onOptionChange = function(_, _, data)
        state.pvpType = data or ALL
        WorldSelection.refresh(panel)
    end

    local list = panel:getChildById('worldList')
    list:setColumns({ { text = '' } })
    list.onSelectionChange = function(_, row)
        if row and row.world then
            WorldSelection.select(panel, row.world)
        end
    end
    WorldSelection.alignValues(panel:getChildById('worldInfo'))

    WorldSelection.refresh(panel)
    return state
end

-- the values start after the longest label, as the second column of the official GridLayout
function WorldSelection.alignValues(info)
    local left = 0
    for _, child in ipairs(info:getChildren()) do
        if child:getStyleName() == 'WorldInfoLabel' then
            left = math.max(left, child:getWidth())
        end
    end
    for _, child in ipairs(info:getChildren()) do
        if child:getStyleName() == 'WorldInfoValue' then
            child:setMarginLeft(left + 5)
        end
    end
end

-- Recommended world first, then by name (official list order).
local function compareWorlds(recommended)
    return function(a, b)
        if a.Name == recommended then return b.Name ~= recommended end
        if b.Name == recommended then return false end
        return a.Name < b.Name
    end
end

function WorldSelection.refresh(panel)
    local state = panel.worldSelection
    local list = panel:getChildById('worldList')
    list:clearData()

    local visible = {}
    for _, world in ipairs(state.worlds) do
        if (state.region == ALL or world.Region == state.region) and
            (state.pvpType == ALL or world.PvPType == state.pvpType) then
            visible[#visible + 1] = world
        end
    end
    table.sort(visible, compareWorlds(state.recommended))

    local chosen
    for _, world in ipairs(visible) do
        local row = list:addRow({ world.Name })
        row.world = world
        if world.Name == state.selectedName then
            chosen = row
        end
    end

    if chosen then
        list:selectRow(chosen)
        list:getChildById('data'):ensureChildVisible(chosen)
    else
        WorldSelection.select(panel, nil)
    end
end

function WorldSelection.select(panel, world)
    local state = panel.worldSelection
    local info = panel:getChildById('worldInfo')
    local hasWorld = world ~= nil

    for _, child in ipairs(info:getChildren()) do
        if child:getId() ~= 'title' then
            child:setVisible(hasWorld)
        end
    end
    info:getChildById('selectWorldHint'):setVisible(not hasWorld)

    if not hasWorld then
        info:setText(tr('No world selected.'))
        state.selectedName = nil
        signalcall(state.onSelect, nil)
        return
    end

    state.selectedName = world.Name
    local caption = world.Name
    if world.Name == state.recommended then
        caption = caption .. ' ' .. tr('(Recommended)')
    end
    info:setText(caption)

    info:getChildById('playersOnline'):setText(world.PlayersOnline ~= nil and tostring(world.PlayersOnline) or '-')
    info:getChildById('pvpType'):setText(world.PvPType ~= '' and tr(world.PvPType) or '-')
    info:getChildById('pvpTypeHelp'):setTooltip(tr(PVP_HELP[world.PvPType] or ''))
    info:getChildById('pvpTypeHelp'):setVisible(PVP_HELP[world.PvPType] ~= nil)
    info:getChildById('region'):setText(world.Region ~= '' and world.Region or '-')
    info:getChildById('creationDate'):setText(formatMonthYear(toNumber(world.CreationDate)))
    info:getChildById('battleEye'):setText(WorldSelection.getBattleEyeText(world))
    info:getChildById('premiumOnlyHelp'):setVisible(toNumber(world.PremiumOnly) == 1) -- visible: selectedWorldPremiumOnly
    info:getChildById('premiumOnly'):setText(toNumber(world.PremiumOnly) == 1 and 'true' or 'false')
    info:getChildById('transferType'):setText(world.TransferType and tr(world.TransferType) or '-')

    signalcall(state.onSelect, world)
end

function WorldSelection.getSelected(panel)
    local state = panel.worldSelection
    if not state or not state.selectedName then
        return nil
    end
    for _, world in ipairs(state.worlds) do
        if world.Name == state.selectedName then
            return world
        end
    end
end

-- Back to the recommended world with no filter (official "Reset").
function WorldSelection.reset(panel)
    local state = panel.worldSelection
    state.region, state.pvpType, state.selectedName = ALL, ALL, state.recommended
    panel:getChildById('regionFilter'):setCurrentOptionByData(ALL, true)
    panel:getChildById('pvpTypeFilter'):setCurrentOptionByData(ALL, true)
    WorldSelection.refresh(panel)
end
