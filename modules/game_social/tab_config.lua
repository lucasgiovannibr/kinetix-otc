-- "Friends Config": what each group may see.
-- The server cannot store it yet, so it lasts while the character is logged in.

local Groups = { 'Close Friends', 'Friends', 'Contacts', 'Others' }
local Options = { 'Show Character Info', 'Show Account Info', 'Allow Inspect' }
local Others = 4

local function defaults()
    return {
        { true, true, true },
        { true, true, true },
        { true, false, true },
        { false, false, false },
    }
end

local config = defaults()
local checks = {}

-- what everybody may see cannot be hidden from a friend group
local function update()
    for group, list in ipairs(checks) do
        for option, check in ipairs(list) do
            local forced = group ~= Others and config[Others][option]
            check.updating = true
            check:setChecked(forced or config[group][option])
            check:setEnabled(not forced)
            check.updating = false
        end
    end
end

Tabs.config = {
    create = function(panel)
        for group, title in ipairs(Groups) do
            local box = create('SocialBox', panel, 15, (group - 1) * 88, 720, 78)
            box:setText(tr(title))
            checks[group] = {}
            for option, name in ipairs(Options) do
                local check = create('SocialCheck', box, 9, 21 + (option - 1) * 18, 160)
                check:setText(tr(name))
                check.onCheckChange = function(widget, checked)
                    if not widget.updating then
                        config[group][option] = checked
                        update()
                    end
                end
                checks[group][option] = check
            end
        end
        update()
    end,

    reset = function()
        config = defaults()
        checks = {}
    end,
}
