local UI = nil
Cyclopedia.House = {}

-- packets and request types (see src/client/const.h)
local OPCODE_AUCTION_MESSAGE, OPCODE_HOUSE_LIST = 195, 199
local STATE_AVAILABLE, STATE_RENTED, STATE_TRANSFER, STATE_MOVEOUT = 0, 2, 3, 4
local ACTION_LIST, ACTION_BID, ACTION_MOVEOUT, ACTION_TRANSFER = 0, 1, 2, 3
local ACTION_CANCEL_MOVEOUT, ACTION_CANCEL_TRANSFER, ACTION_ACCEPT_TRANSFER, ACTION_REJECT_TRANSFER = 4, 5, 6, 7

local OWN_HOUSES = "Own Houses"
local STATES = { "All States", "Auctioned", "Rented" }
local SORTS = { "Sort by name", "Sort by size", "Sort by rent", "Sort by bid", "Sort by auction end" }

-- the list carries, for each auctioned house, why this character cannot bid on it (0 = it can)
local bidBlockers = {
    [3] = "Characters without a vocation cannot bid on a house.",
    [5] = "You need a Premium account to bid on a house.",
    [6] = "Only guild leaders can bid on a guildhall.",
    [7] = "Your account already holds the highest bid for another house.",
    [17] = "Your bank balance is too low: it must cover the rent plus the highest bid.",
    [21] = "The guild bank balance is too low.",
    [24] = "The server could not check this house."
}

local function bidBlocker(code)
    return bidBlockers[code] or string.format("The server does not allow bidding on this house (code %d).", code)
end

local data = nil          -- fixed data from the assets
local entries = {}        -- list received from the server, merged with the fixed data
local filters = { town = OWN_HOUSES, state = "All States", sort = "Sort by name", guildhalls = false }
local selectedId = nil
local preview = { widgets = {}, floor = 7 }
local footer = {}

local ICONS = "/game_cyclopedia/images/houses/"

local ROSE_STEPS = {
    n = { 0, -1 }, ne = { 1, -1 }, e = { 1, 0 }, se = { 1, 1 },
    s = { 0, 1 }, sw = { -1, 1 }, w = { -1, 0 }, nw = { -1, -1 }
}

local function formatThousands(value)
    if value >= 1000 then
        return comma_value(math.floor(value / 1000)) .. " k"
    end
    return comma_value(value)
end

-- European summer time: from the last Sunday of March to the last Sunday of October, 01:00 UTC
local function isSummerTime(timestamp)
    local year = os.date("!*t", timestamp).year
    local function lastSunday(month)
        -- day of the week of the 31st, computed at noon to stay clear of time zones
        local weekDay = os.date("*t", os.time({ year = year, month = month, day = 31, hour = 12 })).wday
        local day = 31 - (weekDay - 1)
        local days = 0
        for y = 1970, year - 1 do
            days = days + ((y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0)) and 366 or 365)
        end
        local lengths = { 31, (year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)) and 29 or 28, 31, 30, 31, 30, 31,
            31, 30, 31, 30, 31 }
        for m = 1, month - 1 do
            days = days + lengths[m]
        end
        return (days + day - 1) * 86400 + 3600
    end
    return timestamp >= lastSunday(3) and timestamp < lastSunday(10)
end

-- server times are shown like the official client, in Central European time
local function formatDate(timestamp)
    local summer = isSummerTime(timestamp)
    return os.date("!%b %d, %H:%M", timestamp + (summer and 7200 or 3600)) .. (summer and " CEST" or " CET")
end

local function formatRemaining(timestamp)
    local left = math.max(0, timestamp - os.time())
    return string.format("%dh %dmin", math.floor(left / 3600), math.floor(left % 3600 / 60))
end

local function request(action, houseId, timestamp, value, name)
    if g_game.isOnline() then
        g_game.sendCyclopediaHouseAuction(action, houseId or 0, timestamp or 0, value or 0, name or "")
    end
end

function Cyclopedia.houseRefresh()
    Cyclopedia.requestBalances()
    request(ACTION_LIST, 0, 0, 0, filters.town == OWN_HOUSES and "" or filters.town)
end

-- server packets -----------------------------------------------------------------------------------
-- the engine reads the house list and drops it, so it is read here (same layout as
-- ProtocolGame::parseCyclopediaHouseList)
local function readHouseList(protocol, msg)
    local list = {}
    local count = msg:getU16()
    for _ = 1, count do
        local house = { id = msg:getU32() }
        msg:getU8() -- renovation / available
        house.state = msg:getU8()
        if house.state == STATE_AVAILABLE then
            house.bidder = msg:getString()
            house.isBidder = msg:getU8() == 1
            house.bidError = msg:getU8()
            if house.bidder ~= "" then
                house.bidEnd = msg:getU32()
                house.highestBid = msg:getU64()
                if house.isBidder then
                    house.bidLimit = msg:getU64()
                end
            end
        elseif house.state == STATE_RENTED then
            house.owner = msg:getString()
            house.paidUntil = msg:getU32()
            house.isOwner = msg:getU8() == 1
            if house.isOwner then
                msg:getU8()
                msg:getU8()
            end
        elseif house.state == STATE_TRANSFER then
            house.owner = msg:getString()
            house.paidUntil = msg:getU32()
            house.isOwner = msg:getU8() == 1
            if house.isOwner then
                msg:getU8()
                msg:getU8()
            end
            house.transferDate = msg:getU32()
            house.newOwner = msg:getString()
            msg:getU8()
            house.transferPrice = msg:getU64()
            house.isNewOwner = msg:getU8() == 1
            if house.isNewOwner then
                house.acceptError = msg:getU8()
                msg:getU8()
            end
            if house.isOwner then
                msg:getU8()
            end
        elseif house.state == STATE_MOVEOUT then
            house.owner = msg:getString()
            house.paidUntil = msg:getU32()
            house.isOwner = msg:getU8() == 1
            if house.isOwner then
                msg:getU8()
                msg:getU8()
                house.moveDate = msg:getU32()
                msg:getU8()
            else
                house.moveDate = msg:getU32()
            end
        end
        table.insert(list, house)
    end
    Cyclopedia.loadHouseList(list)
end

local actionMessages = {
    [ACTION_BID] = "Your bid was successful.",
    [ACTION_MOVEOUT] = "You have successfully initiated your move out.",
    [ACTION_TRANSFER] = "You have successfully initiated the transfer of your house.",
    [ACTION_CANCEL_MOVEOUT] = "You have successfully cancelled your move out.",
    [ACTION_CANCEL_TRANSFER] = "You have successfully cancelled the transfer. You will keep the house.",
    [ACTION_ACCEPT_TRANSFER] = "You have successfully accepted the transfer.",
    [ACTION_REJECT_TRANSFER] = "You have rejected the transfer."
}

local function readAuctionMessage(protocol, msg)
    msg:getU32() -- house id
    local action = msg:getU8()
    local result = msg:getU8()
    -- a successful bid comes as 0 followed by 0 (highest bid) or 1 (outbid by a higher limit);
    -- a refused one is just the error code, which is never 0
    if action == ACTION_BID and result == 0 then
        if msg:getU8() == 1 then
            displayInfoBox(tr("Summary"), "Your bid was placed, but another bidder has a higher limit.")
            Cyclopedia.houseRefresh()
            return
        end
    end

    local text
    if result == 0 then
        text = actionMessages[action] or "Done."
    elseif action == ACTION_BID then
        text = "Bid failed.\n" .. bidBlocker(result)
    elseif action == ACTION_TRANSFER and result == 4 then
        text = "Setting up the transfer failed.\nA character with this name does not exist."
    else
        text = string.format("The action failed (code %d).", result)
    end
    displayInfoBox(tr("Summary"), tr(text))
    Cyclopedia.houseRefresh()
end

local function registerPackets()
    for opcode, handler in pairs({ [OPCODE_HOUSE_LIST] = readHouseList,
        [OPCODE_AUCTION_MESSAGE] = readAuctionMessage }) do
        ProtocolGame.unregisterOpcode(opcode)
        ProtocolGame.registerOpcode(opcode, handler)
    end
end

-- preview --------------------------------------------------------------------------------------------
local function clearPreview()
    for _, widget in ipairs(preview.widgets) do
        widget:destroy()
    end
    preview.widgets = {}
end

local function previewMap()
    return UI.LateralBase.Preview.map
end

local function updateLayerMark()
    UI.LateralBase.LayerMark:setMarginTop(((preview.floor + 1) * 4) - 3)
    UI.LateralBase.LayerIndicator:setImageClip({ x = preview.floor * 14, y = 0, width = 14, height = 67 })
end

-- sizes follow the zoom: an item widget shows a square of max(32, exact size) pixels, anchored by
-- the bottom right corner of its tile like the map does
local function sizePreviewItems()
    local scale = previewMap():getScale()
    local factor = scale / 32
    -- from the centre of the tile to its bottom right corner. The engine draws the satellite
    -- pictures half a tile further than it places widgets, so they need a whole tile
    local corner = previewMap():isSatelliteMode() and scale or scale / 2
    for _, widget in ipairs(preview.widgets) do
        local side = math.floor(widget.exactSize * factor + 0.5)
        widget:setSize({ width = side, height = side })
        widget:setMarginRight(math.floor(widget.displacement.x * factor - corner))
        widget:setMarginBottom(math.floor(widget.displacement.y * factor - corner))
    end
end

local exactSizes = {}
local function exactSizeOf(itemId)
    if exactSizes[itemId] then
        return exactSizes[itemId]
    end
    -- the picture may still be loading: the size is unknown until then
    local item = Item.create(itemId)
    local size = item and item:getExactSize() or 0
    if size > 0 then
        exactSizes[itemId] = math.max(32, size)
        return exactSizes[itemId]
    end
    return nil
end

local function drawPlan(plan, tries)
    clearPreview()
    local map = previewMap()
    local pending = false
    for _, tile in ipairs(plan.tiles) do
        if tile.z == preview.floor then
            for _, itemId in ipairs(tile.items) do
                local size = exactSizeOf(itemId)
                if not size then
                    pending = true
                    size = 32
                end
                local thing = g_things.getThingType(itemId, ThingCategoryItem)
                local widget = g_ui.createWidget("UIItem")
                map:insertChild(map:getChildCount() + 1, widget)
                widget:setVirtual(true)
                widget:setPhantom(true)
                widget:setItemId(itemId)
                widget.exactSize = size
                widget.displacement = thing and thing:getDisplacement() or { x = 0, y = 0 }
                local pos = { x = tile.x, y = tile.y, z = tile.z }
                -- only the centre of the engine's tile rectangle is reliable
                map:anchorPosition(widget, AnchorRight, pos, AnchorHorizontalCenter)
                map:anchorPosition(widget, AnchorBottom, pos, AnchorVerticalCenter)
                table.insert(preview.widgets, widget)
            end
        end
    end
    sizePreviewItems()

    if pending and (tries or 0) < 15 then
        preview.event = scheduleEvent(function()
            if UI and not UI:isDestroyed() and preview.plan == plan then
                drawPlan(plan, (tries or 0) + 1)
            end
        end, 200)
    end
end

local function showFloor()
    removeEvent(preview.event)
    local map = previewMap()
    local camera = map:getCameraPosition()
    map:setCameraPosition({ x = camera.x, y = camera.y, z = preview.floor })
    local assets = string.format("/data/things/%d", g_game.getClientVersion())
    if preview.floor <= 7 then
        g_satelliteMap.loadFloors(assets, preview.floor, 7)
    end
    map:setSatelliteMode(preview.floor <= 7 and g_satelliteMap.hasChunksForView(preview.floor))
    updateLayerMark()
    if preview.plan then
        drawPlan(preview.plan)
    end
end

local function showPreview(house)
    removeEvent(preview.event)
    clearPreview()
    preview.plan = nil
    UI.LateralBase.Preview.noHouse:setVisible(house == nil)
    for direction in pairs(ROSE_STEPS) do
        UI.LateralBase["rose_" .. direction]:setEnabled(house ~= nil)
    end
    for _, id in ipairs({ "ZoomOut", "ZoomIn", "MapButton", "LayerUp", "LayerDown" }) do
        UI.LateralBase[id]:setEnabled(house ~= nil)
        UI.LateralBase[id]:setOpacity(house and 1 or 0.4)
    end
    UI.LateralBase.LayerIndicator:setOpacity(house and 1 or 0.4)
    if not house or not house.pos then
        return
    end

    preview.plan = CyclopediaHouseData.plan(data, house.id)
    local center = { x = house.pos.x, y = house.pos.y, z = house.pos.z }
    preview.floor = house.pos.z
    previewMap():setCameraPosition(center)
    showFloor()
end

function Cyclopedia.houseZoom(direction)
    local map = previewMap()
    if direction > 0 then
        map:zoomIn()
    else
        map:zoomOut()
    end
end

local ROSE_DISTANCE = 2 -- tiles moved by each click on the rose

local function moveView(direction)
    local step = ROSE_STEPS[direction]
    local camera = previewMap():getCameraPosition()
    previewMap():setCameraPosition({
        x = camera.x + step[1] * ROSE_DISTANCE,
        y = camera.y + step[2] * ROSE_DISTANCE,
        z = camera.z
    })
end

local function setupRose()
    local base = UI.LateralBase
    for direction in pairs(ROSE_STEPS) do
        local button = base["rose_" .. direction]
        button.onClick = function()
            moveView(direction)
        end
        -- the arrow lights up while held
        button.onMousePress = function(self, mousePos, mouseButton)
            base.Rose:setImageSource(ICONS .. "automap-rose-" .. direction)
        end
        button.onMouseRelease = function()
            base.Rose:setImageSource(ICONS .. "automap-rose-idle")
        end
    end
end

-- the items follow the zoom however it is changed (buttons or mouse wheel)
local function setupPreviewMap()
    local map = previewMap()
    -- drag to look around the house; clicking must never walk there
    map.autowalk = false
    map.onMouseRelease = function()
        return true
    end
    map.onZoomChange = function(self, zoom, oldZoom)
        UIMinimap.onZoomChange(self, zoom, oldZoom)
        sizePreviewItems()
    end
    -- the wheel only zooms: floors are changed by the level selector, which redraws the plan
    map.onMouseWheel = function(self, mousePos, direction)
        if direction == MouseWheelUp then
            self:zoomIn()
        else
            self:zoomOut()
        end
        return true
    end
end

function Cyclopedia.houseFloor(direction)
    preview.floor = math.max(0, math.min(15, preview.floor + direction))
    showFloor()
end

function Cyclopedia.houseShowOnMap()
    local house = selectedId and data.houses[selectedId]
    if not house or not house.pos then
        return
    end
    modules.game_cyclopedia.SelectWindow("map")
    Cyclopedia.focusMap(house.pos)
end

-- list and details -----------------------------------------------------------------------------------
local function addIcons(parent, entry)
    parent:destroyChildren()
    local function add(name, tooltip)
        local icon = g_ui.createWidget("HouseIcon", parent)
        icon:setImageSource(ICONS .. name)
        icon:setTooltip(tooltip)
    end
    if entry.static.shop then
        add("icon-house-shop", tr("This house is a shop"))
    end
    if entry.isOwner then
        add("icon-house-owned", tr("This is your house"))
    end
    if entry.state == STATE_TRANSFER then
        add(entry.isNewOwner and "icon-house-pending" or "icon-house-transfer", tr("A transfer is pending"))
    elseif entry.state == STATE_MOVEOUT then
        add("icon-house-moveout", tr("A move out is pending"))
    end
    if entry.static.description ~= "" then
        parent:setTooltip(entry.static.description)
    end
end

local function statusPiece(parent, text, color)
    local label = g_ui.createWidget("HouseCardLabel", parent)
    label:setText(text)
    if color then
        label:setColor(color)
    end
end

local function fillStatus(parent, entry)
    if entry.state == STATE_AVAILABLE then
        statusPiece(parent, "auctioned", "#00f000")
        if entry.bidder == "" then
            statusPiece(parent, " (no bid yet)")
        else
            statusPiece(parent, " (Bid: " .. formatThousands(entry.highestBid) .. " ")
            local coin = g_ui.createWidget("UIWidget", parent)
            coin:setSize({ width = 9, height = 9 })
            coin:setImageSource("/game_cyclopedia/images/icon_gold")
            coin:setMarginTop(3)
            statusPiece(parent, " Ends in: " .. formatRemaining(entry.bidEnd) .. ")")
        end
    else
        statusPiece(parent, "rented by " .. entry.owner)
    end
end

local function addRow(parent, title, value, color)
    local row = g_ui.createWidget("HouseRow", parent)
    row.Title:setText(title)
    row.Value:setText(value)
    if color then
        row.Value:setColor(color)
    end
    return row
end

local function addGoldRow(parent, title, amount)
    local row = g_ui.createWidget("HouseGoldRow", parent)
    row.Title:setText(title)
    row.Value:setText("")
    row.Amount:setText(comma_value(amount))
end

local function addText(parent, text, height)
    local label = g_ui.createWidget("UILabel", parent)
    label:setFont("Verdana Bold-11px")
    label:setColor("#c0c0c0")
    label:setTextWrap(true)
    label:setHeight(height)
    label:setMarginLeft(7)
    label:setMarginRight(7)
    label:setTextAlign(AlignTopLeft)
    label:setText(text)
    return label
end

local function addButton(text, width, onClick, enabled, tooltip)
    local button = g_ui.createWidget("QtButton", UI.LateralBase.Buttons)
    button:setSize({ width = width, height = 20 })
    button:setPadding(0)
    button:setText(text)
    button:setEnabled(enabled ~= false)
    if tooltip then
        button:setTooltip(tooltip)
    end
    button.onClick = onClick
    return button
end

local function confirm(title, message, action)
    local window
    local function close()
        if window then
            window:destroy()
            window = nil
        end
    end
    local function yes()
        close()
        action()
    end
    window = displayGeneralBox(title, message, {
        { text = tr("Yes"), callback = yes },
        { text = tr("No"), callback = close },
        anchor = AnchorHorizontalCenter
    }, yes, close)
end

local openBid, openMoveOut, openTransfer

local function showDetails(entry)
    local base = UI.LateralBase
    base.Details:destroyChildren()
    base.Buttons:destroyChildren()
    if base.bidCover then
        base.bidCover:destroy()
        base.bidCover = nil
    end
    base.DetailIcons:destroyChildren()
    base.DetailTitle:setVisible(entry ~= nil)
    if not entry then
        showPreview(nil)
        return
    end

    addIcons(base.DetailIcons, entry)
    local details = base.Details
    local name = entry.static.name

    if entry.state == STATE_AVAILABLE then
        base.DetailTitle:setText(tr("Auction"))
        if entry.bidder == "" then
            addText(details, tr("There is no bid so far.\nBe the first to bid on this house."), 28)
        else
            addRow(details, "Highest Bidder:", entry.bidder)
            addRow(details, "End Time:", formatDate(entry.bidEnd))
            addGoldRow(details, "Highest Bid:", entry.highestBid)
            if entry.isBidder then
                addGoldRow(details, "Your Limit:", entry.bidLimit)
            end
        end
        addButton("Bid", 64, function() openBid(entry) end, entry.bidError == 0)
        if entry.bidError ~= 0 then
            local cover = g_ui.createWidget("UIWidget", base)
            cover:addAnchor(AnchorBottom, "parent", AnchorBottom)
            cover:addAnchor(AnchorRight, "parent", AnchorRight)
            cover:setMarginBottom(7)
            cover:setMarginRight(7)
            cover:setSize({ width = 64, height = 20 })
            cover:setTooltip(bidBlocker(entry.bidError))
            base.bidCover = cover
        end
    else
        base.DetailTitle:setText(tr("Rental Details"))
        addRow(details, "Tenant:", entry.owner)
        addRow(details, "Paid until:", formatDate(entry.paidUntil))
        if entry.state == STATE_TRANSFER then
            addRow(details, "New Owner:", entry.newOwner)
            addRow(details, "Transfer Date:", formatDate(entry.transferDate))
            addGoldRow(details, "Price:", entry.transferPrice)
            if entry.isNewOwner then
                addButton("Reject Transfer", 92, function()
                    confirm(tr("Confirm House Action"),
                        string.format("Do you really want to reject the transfer for the house '%s' offered by %s?", name,
                            entry.owner), function() request(ACTION_REJECT_TRANSFER, entry.id) end)
                end)
                addButton("Accept Transfer", 92, function()
                    confirm(tr("Confirm House Action"), string.format(
                        "Do you want to accept the house transfer offered by %s for the property '%s'?\nThe transfer price was set to %s.",
                        entry.owner, name, comma_value(entry.transferPrice)),
                        function() request(ACTION_ACCEPT_TRANSFER, entry.id) end)
                end, entry.acceptError == 0)
            elseif entry.isOwner then
                addButton("Cancel Transfer", 92, function()
                    confirm(tr("Confirm House Action"),
                        string.format("Do you really want to keep your house '%s'?", name),
                        function() request(ACTION_CANCEL_TRANSFER, entry.id) end)
                end)
            end
        elseif entry.state == STATE_MOVEOUT then
            addRow(details, "Move Date:", formatDate(entry.moveDate))
            if entry.isOwner then
                addButton("Cancel Move Out", 96, function()
                    confirm(tr("Confirm House Action"),
                        string.format("Do you really want to stay in your house '%s'?", name),
                        function() request(ACTION_CANCEL_MOVEOUT, entry.id) end)
                end)
            end
        elseif entry.isOwner then
            addButton("Move Out", 64, function() openMoveOut(entry) end)
            addButton("Transfer", 64, function() openTransfer(entry) end)
        end
    end
    showPreview(entry.static)
end

local function selectEntry(entry)
    selectedId = entry and entry.id or nil
    for _, card in ipairs(UI.ListBase.AuctionList:getChildren()) do
        card.Selection:setVisible(card.entry == entry)
    end
    showDetails(entry)
end

local function matches(entry)
    -- "Own Houses" is everything of the character, houses and guildhalls alike
    if filters.town ~= OWN_HOUSES and (entry.static.guildhall == true) ~= filters.guildhalls then
        return false
    end
    if filters.state == "Auctioned" then
        return entry.state == STATE_AVAILABLE
    elseif filters.state == "Rented" then
        return entry.state ~= STATE_AVAILABLE
    end
    return true
end

local comparators = {
    ["Sort by size"] = function(a, b) return a.static.sqm, b.static.sqm end,
    ["Sort by rent"] = function(a, b) return a.static.rent, b.static.rent end,
    -- highest bid and soonest end first; houses without bids go last
    ["Sort by bid"] = function(a, b) return -(a.highestBid or -1), -(b.highestBid or -1) end,
    ["Sort by auction end"] = function(a, b) return a.bidEnd or math.huge, b.bidEnd or math.huge end
}

local function renderList()
    if not UI or UI:isDestroyed() then
        return
    end
    local visible = {}
    for _, entry in ipairs(entries) do
        if matches(entry) then
            table.insert(visible, entry)
        end
    end
    local compare = comparators[filters.sort]
    table.sort(visible, function(a, b)
        if compare then
            local va, vb = compare(a, b)
            if va ~= vb then
                return va < vb
            end
        end
        return a.static.name:lower() < b.static.name:lower()
    end)

    local list = UI.ListBase.AuctionList
    list:destroyChildren()
    local selected = nil
    for _, entry in ipairs(visible) do
        local card = g_ui.createWidget("HouseCard", list)
        local frame = card.Frame
        card.entry = entry
        card:setId(tostring(entry.id))
        frame:setText(entry.static.name)
        frame.Size:setText(entry.static.sqm .. " sqm")
        frame.Beds:setText(tostring(entry.static.beds))
        frame.Rent:setText(formatThousands(entry.static.rent))
        fillStatus(frame.Status, entry)
        addIcons(card.Icons, entry)
        card.onClick = function()
            selectEntry(entry)
        end
        if entry.id == selectedId then
            selected = entry
        end
    end
    UI.ListBase.Empty:setText(#visible == 0 and "No result." or "")
    UI.ListBase.AuctionListScrollbar:setVisible(#visible > 0)
    selectEntry(selected)
end

-- list sent by the server for the chosen town
function Cyclopedia.loadHouseList(list)
    data = data or CyclopediaHouseData.get(g_game.getClientVersion())
    entries = {}
    for _, entry in ipairs(list) do
        entry.static = data.houses[entry.id]
        if entry.static then
            table.insert(entries, entry)
        end
    end
    renderList()
end

-- action screens --------------------------------------------------------------------------------------
function Cyclopedia.houseCloseAction()
    UI.ActionBase:setVisible(false)
    UI.ListBase:setVisible(true)
end

local function openAction(title, entry, confirmText, onConfirm)
    local action = UI.ActionBase
    action:setText(title)
    action.Rows:destroyChildren()
    action.Confirm:setText(confirmText)
    action.Cancel:setText("Cancel")
    action.Confirm:setEnabled(true)
    action.Confirm.onClick = onConfirm
    UI.ListBase:setVisible(false)
    action:setVisible(true)

    addRow(action.Rows, "Name:", entry.static.name)
    addRow(action.Rows, "Size:", entry.static.sqm .. " sqm")
    addRow(action.Rows, "Max. Beds:", tostring(entry.static.beds))
    addGoldRow(action.Rows, "Rent:", entry.static.rent)
    return action
end

local function addInput(action, title, text, numeric)
    local row = addRow(action.Rows, title, "")
    row:setHeight(18)
    row:setPhantom(false)
    local edit = g_ui.createWidget("TextEdit", row)
    edit:addAnchor(AnchorTop, "parent", AnchorTop)
    edit:addAnchor(AnchorLeft, "parent", AnchorLeft)
    edit:setMarginLeft(112)
    edit:setSize({ width = 160, height = 18 })
    edit:setText(text)
    if numeric then
        edit.onTextChange = function(self, value, old)
            if value ~= "" and not value:match("^%d+$") then
                self:setText(old)
            end
        end
    end
    return edit
end

-- the date can be 1 to 30 days ahead; the server executes it at the server save
local function addDateChoice(action, title)
    local row = addRow(action.Rows, title, "")
    row:setHeight(20)
    row:setPhantom(false)
    local combo = g_ui.createWidget("HouseCombo", row)
    combo:addAnchor(AnchorTop, "parent", AnchorTop)
    combo:addAnchor(AnchorLeft, "parent", AnchorLeft)
    combo:setMarginLeft(112)
    combo:setWidth(160)
    combo.menuScroll = true
    combo.menuHeight = 200
    combo.menuScrollStep = 17
    for day = 1, 30 do
        local timestamp = os.time() + day * 86400
        combo:addOption(os.date("%Y-%m-%d", timestamp), timestamp)
    end
    return combo
end

openBid = function(entry)
    local limit
    local action = openAction(tr("Place Your Bid"), entry, "Bid", function()
        local value = tonumber(limit:getText())
        if not value then
            return
        end
        confirm(tr("Confirm House Action"), string.format(
            "Do you really want to bid on the house '%s'?\nYour bid limit is %s.\nBids cannot be withdrawn.",
            entry.static.name, comma_value(value)), function()
            request(ACTION_BID, entry.id, 0, value)
            Cyclopedia.houseCloseAction()
        end)
    end)
    if entry.bidder ~= "" then
        addRow(action.Rows, "Highest Bidder:", entry.bidder)
        addRow(action.Rows, "End Time:", formatDate(entry.bidEnd))
        addGoldRow(action.Rows, "Highest Bid:", entry.highestBid)
    end
    limit = addInput(action, "Your Limit:", tostring(entry.bidLimit or 0), true)
    addText(action.Rows,
        "When the auction ends, the winning bid plus the rent for the first month will be debited from your bank account.",
        45)
end

openMoveOut = function(entry)
    local date
    local action = openAction(tr("Select Move Date"), entry, "Move Out", function()
        local timestamp = date:getCurrentOption().data
        confirm(tr("Confirm House Action"),
            string.format("Do you really want to move out of the house '%s' on %s?", entry.static.name,
                os.date("%Y-%m-%d", timestamp)), function()
                request(ACTION_MOVEOUT, entry.id, timestamp)
                Cyclopedia.houseCloseAction()
            end)
    end)
    addRow(action.Rows, "Paid until:", formatDate(entry.paidUntil))
    date = addDateChoice(action, "Move Date:")
    addText(action.Rows, "All items you have left in the house will be sent to your inbox.", 30)
end

openTransfer = function(entry)
    local date, owner, price
    local action = openAction(tr("Configure House Transfer"), entry, "Transfer", function()
        local name, value, timestamp = owner:getText(), tonumber(price:getText()), date:getCurrentOption().data
        if name == "" or not value then
            return
        end
        confirm(tr("Confirm House Action"), string.format(
            "Do you really want to transfer your house '%s' to %s on %s for %s gold?\nThe transfer only takes place if %s accepts it.",
            entry.static.name, name, os.date("%Y-%m-%d", timestamp), comma_value(value), name), function()
            request(ACTION_TRANSFER, entry.id, timestamp, value, name)
            Cyclopedia.houseCloseAction()
        end)
    end)
    addRow(action.Rows, "Paid until:", formatDate(entry.paidUntil))
    date = addDateChoice(action, "Transfer Date:")
    owner = addInput(action, "New Owner:", "")
    price = addInput(action, "Transfer Price:", "0", true)
    addText(action.Rows,
        "Take your belongings out of the house before you move out. Items left in the house become the property of the new owner, except Store items, which are sent to your inbox.",
        60)
end

-- window ----------------------------------------------------------------------------------------------
local function removeFooter()
    for _, widget in pairs(footer) do
        if not widget:isDestroyed() then
            widget:destroy()
        end
    end
    footer = {}
    if controllerCyclopedia.ui and not controllerCyclopedia.ui:isDestroyed() then
        controllerCyclopedia.ui.GoldBase:setVisible(true)
    end
end

function Cyclopedia.updateHouseBalance()
    local balance = footer[1]
    if balance and not balance:isDestroyed() then
        local player = g_game.getLocalPlayer()
        balance.Value:setText(comma_value(player and player:getResourceBalance(ResourceTypes.BANK_BALANCE) or 0))
    end
end

-- the Houses tab shows the bank balance and a Refresh button in the window footer
local function createFooter()
    removeFooter()
    local window = controllerCyclopedia.ui
    window.GoldBase:setVisible(false)

    local balance = g_ui.createWidget("CharmPriceBox", window)
    balance:addAnchor(AnchorBottom, "parent", AnchorBottom)
    balance:addAnchor(AnchorLeft, "parent", AnchorLeft)
    balance:setSize({ width = 130, height = 20 })
    -- both are released before being anchored the other way round
    balance.Value:breakAnchors()
    balance.Icon:breakAnchors()
    balance.Icon:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    balance.Icon:addAnchor(AnchorRight, "parent", AnchorRight)
    balance.Value:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    balance.Value:addAnchor(AnchorRight, "next", AnchorLeft)
    balance.Value:setMarginRight(2)
    balance.Icon:setMarginRight(4)
    balance.Icon:setSize({ width = 12, height = 12 })
    balance.Icon:setImageSource(ICONS .. "icon-bankaccount")

    local refresh = g_ui.createWidget("Button", window)
    refresh:addAnchor(AnchorBottom, "BackButton", AnchorBottom)
    refresh:addAnchor(AnchorRight, "BackButton", AnchorLeft)
    refresh:setMarginRight(5)
    refresh:setSize({ width = 44, height = 20 })
    refresh:setText("Refresh")
    refresh:setColor("#c0c0c0")
    refresh:setTextOffset({ x = 0, y = -1 })
    refresh.onClick = Cyclopedia.houseRefresh

    footer = { balance, refresh }
    Cyclopedia.updateHouseBalance()
end

local function setupFilters()
    local top = UI.TopBase
    local function fill(combo, options, current, onChange)
        for _, option in ipairs(options) do
            combo:addOption(option)
        end
        combo:setCurrentOption(current, true)
        combo.onOptionChange = function(_, text)
            onChange(text)
        end
    end

    local towns = { OWN_HOUSES }
    for _, town in ipairs(data.towns) do
        table.insert(towns, town)
    end
    -- the house/guildhall choice only applies to the list of a town
    local function updateTypeChecks()
        local ofTown = filters.town ~= OWN_HOUSES
        top.HousesCheck:setEnabled(ofTown)
        top.GuildhallsCheck:setEnabled(ofTown)
    end
    fill(top.CityOption, towns, filters.town, function(town)
        filters.town = town
        updateTypeChecks()
        selectedId = nil
        entries = {}
        renderList()
        Cyclopedia.houseRefresh()
    end)
    fill(top.StatesOption, STATES, filters.state, function(state)
        filters.state = state
        renderList()
    end)
    fill(top.SortOption, SORTS, filters.sort, function(sort)
        filters.sort = sort
        renderList()
    end)

    local function setType(guildhalls)
        filters.guildhalls = guildhalls
        top.HousesCheck:setChecked(not guildhalls)
        top.GuildhallsCheck:setChecked(guildhalls)
        renderList()
    end
    top.HousesCheck.onClick = function() setType(false) end
    top.GuildhallsCheck.onClick = function() setType(true) end
    top.HousesCheck:setChecked(not filters.guildhalls)
    top.GuildhallsCheck:setChecked(filters.guildhalls)
    updateTypeChecks()
end

function showHouse()
    data = CyclopediaHouseData.get(g_game.getClientVersion())
    registerPackets()
    UI = g_ui.loadUI("house", contentContainer)
    UI:show()

    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    if g_game.getClientVersion() >= 1410 then
        controllerCyclopedia.ui.CharmsBase1410:setVisible(false)
    end
    createFooter()
    setupPreviewMap()
    setupRose()
    Cyclopedia.followWorldTime(UI.LateralBase.Sky)
    UI.onDestroy = function()
        removeEvent(preview.event)
        preview.widgets = {}
        preview.plan = nil
        removeFooter()
    end

    -- opens on the houses of the character
    filters = { town = OWN_HOUSES, state = "All States", sort = "Sort by name", guildhalls = false }
    selectedId = nil
    entries = {}
    setupFilters()
    renderList()
    Cyclopedia.houseRefresh()
end
