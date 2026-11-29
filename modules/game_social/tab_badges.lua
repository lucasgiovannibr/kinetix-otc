-- "Badges": every account badge; the server says which ones are unlocked

local ui = {}
local unlocked = {}
local displayed = {} -- kept only while logged in: the server cannot store it
local filter = 1

local function accepts(badge)
    local isUnlocked = unlocked[badge.id] == true
    local isShown = isUnlocked and displayed[badge.id] ~= false
    if filter == 2 then
        return not isUnlocked
    elseif filter == 3 then
        return isUnlocked
    elseif filter == 4 then
        return isShown
    elseif filter == 5 then
        return isUnlocked and not isShown
    end
    return true
end

local function update(keepPosition)
    if not ui.list then
        return
    end
    local list = {}
    for _, badge in ipairs(AccountBadges) do
        if accepts(badge) then
            table.insert(list, badge)
        end
    end
    ui.list:setItems(list, keepPosition)
    ui.empty:setText(#list == 0 and tr('No badges to show.') or '')
end

local function renderBadge(row, badge)
    if not row.icon then
        row.icon = create('SocialIcon', row, 3, 2, 64, 64)
        row.name = label(row, 72, 27, '', 195)
        row.description = label(row, 272, 27, '', 272)
        row.check = create('SocialCheck', row, 560, 28, 120)
        row.check:setText(tr('Display Badge'))
    end

    local isUnlocked = unlocked[badge.id] == true
    if isUnlocked then
        row.icon:setImageSource('/game_social/images/friend-badge-icons')
        row.icon:setImageClip({ x = (badge.id - 1) * 64, y = 0, width = 64, height = 64 })
    else
        row.icon:setImageSource('/game_social/images/friend-badge-locked')
        row.icon:setImageClip({ x = 0, y = 0, width = 64, height = 64 })
    end
    row.name:setText(badge.name)
    row.description:setText(badge.description)
    row.name:setColor(isUnlocked and '#c0c0c0' or '#808080')
    row.description:setColor(isUnlocked and '#c0c0c0' or '#808080')

    row.check.onCheckChange = nil
    row.check:setEnabled(isUnlocked)
    row.check:setChecked(isUnlocked and displayed[badge.id] ~= false)
    row.check.onCheckChange = function(_, checked)
        displayed[badge.id] = checked
        if filter >= 4 then
            update(true)
        end
    end
end

local function setUnlocked(badges)
    unlocked = {}
    for _, badge in ipairs(badges or {}) do
        unlocked[badge[1]] = true
    end
    update(true)
end

Tabs.badges = {
    create = function(panel)
        local box = create('SocialRaised', panel, 15, 0, 720, 36)
        radioRow(box, 11, { 'All', 'Locked', 'Unlocked', 'Displayed', 'Hidden' }, function(index)
            filter = index
            update()
        end)
        local columns = {
            { x = 0, width = 269, title = 'Badge' },
            { x = 269, width = 280, title = 'Description' },
            { x = 549, width = 158, title = 'Displayed' },
        }
        local _
        _, ui.list, ui.empty = createTable(panel, 15, 41, 720, 379, columns,
            { rowStyle = 'SocialRow', rowHeight = 67, render = renderBadge, fullColumns = true })
        filter = 1
    end,

    show = function()
        g_game.requestCharacterInfo(0, CyclopediaCharacterInfoTypes.Badges)
        update(true)
    end,

    reset = function()
        ui = {}
        unlocked = {}
        displayed = {}
    end,

    setUnlocked = setUnlocked,
}
