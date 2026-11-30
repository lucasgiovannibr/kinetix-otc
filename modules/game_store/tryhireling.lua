-- The "Try On" window of the Store: hireling dresses, outfits and mounts, with any colours. It is only
-- a preview, nothing is sent to the server.

-- male outfits of HIRELING_OUTFITS_TABLE (server, libs/systems/hireling.lua); the female one of each is
-- the id just before it. Only the dresses with "colors" can be dyed (as in their store descriptions).
HIRELING_DRESSES = {
    { name = "Banker", male = 1110, colors = true },
    { name = "Trader", male = 1112, colors = true },
    { name = "Cook", male = 1114, colors = true },
    { name = "Steward", male = 1116, colors = true },
    { name = "Servant", male = 1118, colors = true },
    { name = "Bonelord", male = 1124 },
    { name = "Dragon", male = 1126 },
    { name = "Hydra", male = 1130 },
    { name = "Ferumbras", male = 1132 },
}

local SEX_MALE, SEX_FEMALE = 1, 2
local PARTS = { "head", "body", "legs", "feet" }
local COLUMNS, LINES = 19, 7
local DITHERS = 7 -- checkered covers of the colour controls (tryhireling.otui)

-- colours (and outfit) kept by the "Copy" buttons while the client is open
local clipboard = nil

-- config:
--   items        list of the figures: {name, colors = true when it can be dyed, ...}
--   selected     name of the one chosen when the window opens
--   outfitOf     function(item, state) that returns the outfit to draw; state has sex, addons and colours
--   colors       {head, body, legs, feet} at the start
--   sex          1 male, 2 female; nil hides the two buttons
--   addons       true shows the two addon boxes of "Configure"
--   title, listTitle, label, ownedTip   texts of the window
local function createTryWindow(config)
    local window = g_ui.displayUI('style/tryhireling')
    window:setText(config.title)
    window:getChildById('filterPanel'):setText(config.listTitle)
    window:getChildById('outfitLabel'):setText(config.label)
    local view = window:getChildById('view')
    local creature = view:getChildById('creature')
    local list = window:getChildById('list')
    local search = window:getChildById('search')

    local current = { dress = config.items[1], sex = config.sex or SEX_MALE, addons = { true, true },
                      direction = 2, mode = "head" }
    for _, item in ipairs(config.items) do
        if item.name == config.selected then
            current.dress = item
        end
    end
    for _, part in ipairs(PARTS) do
        current[part] = config.colors and config.colors[part] or 0
    end

    local function outfitOf(item)
        local outfit = config.outfitOf(item, current)
        for _, part in ipairs(PARTS) do
            outfit[part] = current[part]
        end
        return outfit
    end

    local colorBoxes = {}
    local updating = false

    local function update()
        creature:setOutfit(outfitOf(current.dress))
        creature:getCreature():setDirection(current.direction)
        local outfitName = window:getChildById('outfitName')
        outfitName:setText(current.dress.name)
        -- the store icon stays right before the name, whatever its length
        outfitName:setIconOffset({ x = -math.floor(outfitName:getTextSize().width / 2) - 1, y = 0 })
        for _, widget in ipairs(list:getChildren()) do
            widget.outfit:setOutfit(outfitOf(widget.dress))
        end
        for _, id in ipairs({ 'male', 'female' }) do
            local button = window:getChildById(id)
            local selected = (id == 'female') == (current.sex == SEX_FEMALE)
            button:setOn(selected)
            button.sign:setSize(id == 'male' and { width = 7, height = 7 } or { width = 5, height = 8 })
            button.sign:setImageSource("/game_store/images/icon-gender-" .. id)
        end
        local dyeable = current.dress.colors == true
        for _, part in ipairs(PARTS) do
            local tab = window:getChildById(part)
            tab:setEnabled(dyeable)
            tab:setOn(dyeable and part == current.mode)
        end
        window:getChildById('copyColors'):setEnabled(dyeable)
        for i = 1, DITHERS do
            window:getChildById('dither' .. i):setVisible(not dyeable)
        end
        window:getChildById('paste'):setEnabled(dyeable and clipboard ~= nil)
        updating = true
        for colorId, box in pairs(colorBoxes) do
            local selected = colorId == current[current.mode]
            box:setChecked(selected)
            box:setBorderWidth(selected and 1 or 0) -- white square around the colour in use
        end
        updating = false
    end

    -- the 133 colours of the outfit window
    local palette = window:getChildById('colors')
    for i = 0, COLUMNS * LINES - 1 do
        local box = g_ui.createWidget("ColorBox", palette)
        box:setBackgroundColor(getOutfitColor(i))
        box:setBorderColor("white")
        box.onClick = function()
            if not updating and current.dress.colors then
                current[current.mode] = i
                update()
            end
        end
        colorBoxes[i] = box
    end

    local function selectMode(mode)
        current.mode = mode
        update()
    end
    for _, part in ipairs(PARTS) do
        window:getChildById(part).onClick = function()
            selectMode(part)
        end
    end

    for id, value in pairs({ male = SEX_MALE, female = SEX_FEMALE }) do
        local button = window:getChildById(id)
        button:setVisible(config.sex ~= nil)
        button.onClick = function()
            current.sex = value
            update()
        end
    end

    -- "Configure": the addons of an outfit
    window:getChildById('nothingToConfigure'):setVisible(not config.addons)
    if config.addons then
        for i = 1, 2 do
            local box = g_ui.createWidget('TryHirelingCheck', window)
            box:setId('addon' .. i)
            box:setText("Addon " .. i)
            box:setWidth(100)
            box:addAnchor(AnchorTop, 'parent', AnchorTop)
            box:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            box:setMarginTop(277 + (i - 1) * 18)
            box:setMarginLeft(24)
            box:setChecked(current.addons[i])
            box.onClick = function()
                current.addons[i] = not current.addons[i]
                box:setChecked(current.addons[i])
                update()
            end
        end
    end

    for _, dress in ipairs(config.items) do
        local widget = g_ui.createWidget('TryHirelingOutfit', list)
        widget.dress = dress
        widget.name:setText(dress.name)
        widget.outfit:setCenter(true)
        if config.lower then
            widget.outfit:setMarginTop(config.lower) -- a rider is taller than a creature on foot
        end
        widget.onClick = function()
            current.dress = dress
            widget:focus()
            update()
        end
        if dress == current.dress then
            widget:focus()
        end
    end

    local function filter()
        local text = search:getText():lower()
        for _, widget in ipairs(list:getChildren()) do
            widget:setVisible(widget.dress.name:lower():find(text, 1, true) ~= nil)
        end
    end
    search.onTextChange = filter
    window:getChildById('clearSearch').onClick = function()
        search:setText("")
    end
    window:getChildById('onlyMine'):setTooltip(config.ownedTip)

    local floor = view:getChildById('floor')
    -- 6x4 tiles; the picture holds four different ones, mixed so that the floor does not look repeated
    local pattern = { 1, 0, 2, 1, 3, 0, 2, 1, 0, 3, 1, 2, 0, 3, 1, 2, 0, 1, 3, 2, 0, 1, 2, 3 }
    for _, variant in ipairs(pattern) do
        local tile = g_ui.createWidget('TryHirelingFloorTile', floor)
        tile:setImageClip({ x = variant * 64, y = 0, width = 64, height = 64 })
    end
    local showFloor = window:getChildById('showFloor')
    showFloor.onClick = function()
        showFloor:setChecked(not showFloor:isChecked())
    end
    showFloor.onCheckChange = function(_, checked)
        floor:setVisible(checked)
    end

    for id, step in pairs({ rotateLeft = 1, rotateRight = -1 }) do
        view:getChildById(id).onClick = function()
            current.direction = (current.direction + step) % 4
            creature:getCreature():setDirection(current.direction)
        end
    end

    local paste = window:getChildById('paste')
    local function copy(all)
        clipboard = { dress = all and current.dress or nil, sex = all and current.sex or nil }
        for _, part in ipairs(PARTS) do
            clipboard[part] = current[part]
        end
        update()
    end
    window:getChildById('copyAll').onClick = function()
        copy(true)
    end
    window:getChildById('copyColors').onClick = function()
        copy(false)
    end
    paste.onClick = function()
        current.dress = clipboard.dress or current.dress
        current.sex = clipboard.sex or current.sex
        for _, part in ipairs(PARTS) do
            current[part] = clipboard[part]
        end
        update()
    end

    local function close()
        window:destroy()
    end
    window:getChildById('closeButton').onClick = close
    window.onEscape = close
    window.onEnter = close

    creature:setCenter(true)
    selectMode("head")
    return window
end

-- name: dress selected when it opens; sex: 1 male, 2 female; colors: {head, body, legs, feet}
function createTryHirelingWindow(name, sex, colors)
    return createTryWindow({
        title = tr('Try Hireling Dress'), listTitle = "Filter Outfits", label = "Outfit:",
        ownedTip = "The server does not tell which dresses you own.",
        items = HIRELING_DRESSES, selected = name, sex = sex or SEX_MALE, colors = colors,
        outfitOf = function(dress, state)
            return { type = state.sex == SEX_FEMALE and dress.male - 1 or dress.male }
        end
    })
end

-- kind: "outfit" or "mount"; items: {name, id} of the same kind, as sold in the category on screen;
-- player: outfit of the character, which rides the mounts and gives the colours
function createTryOnWindow(kind, items, selected, player)
    for _, item in ipairs(items) do
        item.colors = true
    end
    local mount = kind == "mount"
    return createTryWindow({
        title = mount and "Try Mount" or "Try Outfit",
        listTitle = mount and "Filter Mounts" or "Filter Outfits",
        label = mount and "Mount:" or "Outfit:",
        ownedTip = "Only the products of this category are listed.",
        lower = mount and 6 or nil,
        items = items, selected = selected, addons = not mount,
        colors = { head = player.head, body = player.body, legs = player.legs, feet = player.feet },
        outfitOf = function(item, state)
            if mount then
                return { type = player.type, addons = player.addons, mount = item.id }
            end
            return { type = item.id, addons = (state.addons[1] and 1 or 0) + (state.addons[2] and 2 or 0) }
        end
    })
end
