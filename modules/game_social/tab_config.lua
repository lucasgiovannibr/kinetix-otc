-- "Friends Config" (FriendsConfigurationPage.qml): what each friend group may see.
-- The server sends it in 0x74 type 8 (FRIENDSYSTEM_DATATYPE_SETTINGS) and stores each change from
-- 0x81 action 16 (CHANGESETTING: u8 group, bool character info, bool account info, bool inspect).

-- boxes of the page, top to bottom, and their FRIENDSYSTEM_GROUP_*
local Groups = {
    { group = FriendGroup.CloseFriend, title = 'Close Friends' },
    { group = FriendGroup.Friend, title = 'Friends' },
    { group = FriendGroup.Contact, title = 'Contacts' },
    { group = FriendGroup.NoFriend, title = 'Others' },
}
local Options = {
    { key = 'showCharacterInfo', text = 'Show Character Info',
      tooltip = 'Allows other players to see your complete character summary.' },
    { key = 'showAccountInfo', text = 'Show Account Info',
      tooltip = 'Allows other players to see information about your account, e.g. your Premium status or your displayed badges.' },
    { key = 'allowInspect', text = 'Allow Inspect', tooltip = 'Allows inspecting all of your characters.' },
}

local config = {}
local checks = {}

local function settingOf(group)
    config[group] = config[group] or { showCharacterInfo = false, showAccountInfo = false, allowInspect = false }
    return config[group]
end

-- what everybody (Others) may see cannot be hidden from a friend group
function isSettingForced(group, key)
    return group ~= FriendGroup.NoFriend and settingOf(FriendGroup.NoFriend)[key] == true
end

local function update()
    for index, list in ipairs(checks) do
        local group = Groups[index].group
        for option, check in ipairs(list) do
            local key = Options[option].key
            local forced = isSettingForced(group, key)
            check.updating = true
            check:setChecked(forced or settingOf(group)[key])
            check:setEnabled(not forced)
            check.updating = false
        end
    end
end

local function sendSetting(group)
    local setting = settingOf(group)
    sendFriendAction(FriendAction.ChangeSetting, group, setting.showCharacterInfo, setting.showAccountInfo,
        setting.allowInspect)
end

local function setSettings(list)
    for _, entry in ipairs(list or {}) do
        config[entry.group] = {
            showCharacterInfo = entry.showCharacterInfo,
            showAccountInfo = entry.showAccountInfo,
            allowInspect = entry.allowInspect,
        }
    end
    update()
end

Tabs.config = {
    create = function(panel)
        for index, entry in ipairs(Groups) do
            local box = create('SocialBox', panel, 15, (index - 1) * 88, 720, 78)
            box:setText(tr(entry.title))
            checks[index] = {}
            for option, data in ipairs(Options) do
                local check = create('SocialCheck', box, 9, 21 + (option - 1) * 18, 160)
                check:setText(tr(data.text))
                check:setTooltip(tr(data.tooltip))
                check.onCheckChange = function(widget, checked)
                    if not widget.updating then
                        settingOf(entry.group)[data.key] = checked
                        sendSetting(entry.group)
                        update()
                    end
                end
                checks[index][option] = check
            end
        end
        update()
    end,

    show = function()
        update()
        sendFriendAction(FriendAction.LoadSettings)
    end,

    reset = function()
        config = {}
        checks = {}
    end,

    setSettings = setSettings,

    getSetting = function(group)
        return settingOf(group)
    end,
}
