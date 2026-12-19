-- "Badges" (FriendsBadgesPage.qml): the server sends every account badge with its state in 0x74 type 6
-- (FRIENDSYSTEM_DATATYPE_BADGELIST) and stores "Display Badge" from 0x81 action 13 (CHANGEBADGEVISIBILITY).

local ui = {}
local badges = nil -- list from the server; nil until it answers
local filter = 1

-- filters of the QML: All, Locked, Unlocked, Displayed, Hidden
function acceptsBadge(badge, which)
    if which == 2 then
        return not badge.unlocked
    elseif which == 3 then
        return badge.unlocked
    elseif which == 4 then
        return badge.unlocked and badge.visible
    elseif which == 5 then
        return badge.unlocked and not badge.visible
    end
    return true
end

-- before the server answers, the static list (data.lua) shows every badge locked
local function currentBadges()
    if badges then
        return badges
    end
    local list = {}
    for _, badge in ipairs(AccountBadges) do
        table.insert(list, { id = badge.id, name = badge.name, description = badge.description, unlocked = false,
            visible = false })
    end
    return list
end

local function update(keepPosition)
    if not ui.list then
        return
    end
    local list = {}
    for _, badge in ipairs(currentBadges()) do
        if acceptsBadge(badge, filter) then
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
        row.locked = label(row, 560, 27, tr('Not Yet Unlocked'), 140)
    end

    if badge.unlocked then
        row.icon:setImageSource('/game_social/images/friend-badge-icons')
        row.icon:setImageClip({ x = (badge.id - 1) * 64, y = 0, width = 64, height = 64 })
    else
        row.icon:setImageSource('/game_social/images/friend-badge-locked')
        row.icon:setImageClip({ x = 0, y = 0, width = 64, height = 64 })
    end
    row.name:setText(badge.name)
    row.description:setText(badge.description)
    -- FriendsBadgesPage.qml: name and description in textFieldTextColor, locked or not (the lock is the image)

    -- the QML shows the check only for unlocked badges and "Not Yet Unlocked" for the others
    row.check.onCheckChange = nil
    row.check:setVisible(badge.unlocked)
    row.locked:setVisible(not badge.unlocked)
    row.check:setChecked(badge.unlocked and badge.visible)
    row.check.onCheckChange = function(_, checked)
        badge.visible = checked
        sendFriendAction(FriendAction.ChangeBadgeVisibility, badge.id, checked)
        if filter >= 4 then
            update(true)
        end
    end
end

local function setBadges(list)
    badges = list or {}
    update(true)
end

Tabs.badges = {
    create = function(panel)
        local box = create('SocialRaised', panel, 15, 0, 720, 36)
        radioRow(box, 11, { tr('All'), tr('Locked'), tr('Unlocked'), tr('Displayed'), tr('Hidden') }, function(index)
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
        update(true)
        sendFriendAction(FriendAction.LoadBadges)
    end,

    reset = function()
        ui = {}
        badges = nil
    end,

    setBadges = setBadges,

    getBadges = function()
        return badges
    end,
}
