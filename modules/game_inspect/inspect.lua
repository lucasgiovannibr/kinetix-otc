InspectController = Controller:new()

-- /*=============================================
-- =            Helpers            =
-- =============================================*/

local function asText(v)
    return v ~= nil and tostring(v) or ""
end

local function normalizeDescription(d)
    if type(d) ~= "table" then
        return {
            detail = "",
            description = asText(d)
        }
    end
    return {
        detail = asText(d.detail or d[1] or d.key),
        description = asText(d.description or d[2] or d.value)
    }
end

local function normalizeDescriptions(list)
    if type(list) ~= "table" then
        return {}
    end
    local out = {}
    for _, d in ipairs(list) do
        out[#out + 1] = normalizeDescription(d)
    end
    return out
end

local function normalizeItem(item)
    return type(item) == "number" and Item and Item.create and Item.create(item) or item
end

-- LuaFormatter off
-- slot > 0 → slotIndex = slot - 1  (1-based server → 0-based widget)
-- slot == 0 → slotIndex = 0
local function normalizeInventoryItems(items)
    if type(items) ~= "table" then
        return {}, {}
    end
    local list, bySlot = {}, {}
    for _, data in ipairs(items) do
        if type(data) == "table" then
            local slot = tonumber(data.slot)
            local idx = slot and (slot > 0 and slot - 1 or slot) or nil
            local entry = {
                item = normalizeItem(data.item or data.itemId),
                name = asText(data.name or data.itemName),
                slot = slot,
                slotIndex = idx,
                descriptions = normalizeDescriptions(data.descriptions),
                imbuements = type(data.imbuements) == "table" and data.imbuements or {}
            }
            list[#list + 1] = entry
            if idx ~= nil then
                bySlot[idx] = entry
            end
        end
    end
    return list, bySlot
end

-- /*=============================================
-- =            State Builder             =
-- =============================================*/
-- INSPECT_CYCLOPEDIA            → character view (player + equipment slots + outfit)
-- INSPECT_NORMALOBJECT / NPCTRADE → item view (single item, no slots)
local function buildState(data)
    if data.inspectionType == InspectObjectTypes.INSPECT_CYCLOPEDIA then
        local playerName = asText(data.playerName or data.name)
        local playerDesc = normalizeDescriptions(data.playerDescriptions)
        local items, bySlot = normalizeInventoryItems(data.inventoryItems)
        local title = playerName ~= "" and tr("Inspect Character") .. " " .. playerName or tr("Inspect Character")
        return {
            isCyclopedia = true,
            windowTitle = title,
            playerName = playerName,
            playerDesc = playerDesc,
            inventoryItems = items,
            bySlot = bySlot,
            selectedSlot = nil,
            viewState = InspectConst.CYCLOPEDIA_VIEW_INVENTORY,
            outfit = type(data.outfit) == "table" and data.outfit or nil,
            activeItem = nil,
            activeName = playerName,
            activeDesc = playerDesc,
            activeImbu = {},
            creatureId = data.creatureId
        }
    end
    return {
        isCyclopedia = false,
        windowTitle = tr("Inspect Object"),
        playerName = "",
        playerDesc = {},
        inventoryItems = {},
        bySlot = {},
        selectedSlot = nil,
        viewState = InspectConst.CYCLOPEDIA_VIEW_INVENTORY,
        outfit = nil,
        activeItem = normalizeItem(data.item or data.itemId),
        activeName = asText(data.itemName or data.name),
        activeDesc = normalizeDescriptions(data.descriptions),
        activeImbu = type(data.imbuements) == "table" and data.imbuements or {}
    }
end
-- LuaFormatter on

-- /*=============================================
-- =            Lifecycle            =
-- =============================================*/

function InspectController:onGameStart()
    self:registerEvents(g_game, {
        onParseItemDetail = function(...)
            local proficiency = modules.game_proficiency
            -- the Weapon Proficiency asks for the look text of a weapon for its tooltip: no window for that answer
            if proficiency and proficiency.isItemTooltipReply and proficiency.isItemTooltipReply(...) then
                return
            end
            if not (modules.game_cyclopedia and modules.game_cyclopedia.isVisible()) then
                self:onInspection(...)
            end
        end,
        onParseCharacterInspection = function(...)
            self:onInspection(...)
        end,
        -- own character: the answer to the Cyclopedia request, which the Cyclopedia also uses
        onParseCyclopediaCharacterInspection = function(data)
            if self.awaitingOwnInspection then
                self.awaitingOwnInspection = nil
                data.creatureId = g_game.getLocalPlayer():getId()
                self:onInspection(data)
            end
        end,
        onInspectionState = function(creatureId, state)
            g_logger.info(string.format("[InspectController] onInspectionState: creatureId=%s, state=%s TODO: forward state to UI when behavior is defined" ,
                tostring(creatureId), tostring(state)))
        end
    })
end

function InspectController:onGameEnd()
    self.state = nil
    self.layout = nil
    self.pendingCreatureId = nil
    self.awaitingOwnInspection = nil
    self:hide()
end

function InspectController:onTerminate()
    self.state = nil
    self.layout = nil
    self.pendingCreatureId = nil
    self:hide()
end

-- /*=============================================
-- =            Incoming Packet            =
-- =============================================*/

function InspectController:onInspection(data)
    if type(data) ~= "table" or not InspectObjectTypes then
        return
    end

    local t = data.inspectionType
    if t ~= InspectObjectTypes.INSPECT_CYCLOPEDIA and t ~= InspectObjectTypes.INSPECT_NORMALOBJECT and t ~=
        InspectObjectTypes.INSPECT_NPCTRADE then
        return
    end

    if not data.creatureId and self.pendingCreatureId then
        data.creatureId = self.pendingCreatureId
    end
    self.pendingCreatureId = nil

    self.state = buildState(data)
    self:show()
end

-- Canary answers the character inspection through the Cyclopedia, and only for yourself
function inspectOwnCharacter()
    InspectController.awaitingOwnInspection = true
    -- without an answer, a later request of the Cyclopedia must not open this window
    removeEvent(InspectController.awaitingTimeout)
    InspectController.awaitingTimeout = scheduleEvent(function()
        InspectController.awaitingOwnInspection = nil
    end, 5000)
    g_game.requestCharacterInfo(0, CyclopediaCharacterInfoTypes.Ispection)
end

-- /*=============================================
-- =            Capability Checks            =
-- =============================================*/

function InspectController:isCyclopediaInspection()
    return self.state ~= nil and self.state.isCyclopedia == true
end

function InspectController:isItemCyclopediaable()
    local item = self.state and self.state.activeItem
    return item ~= nil and modules.game_cyclopedia ~= nil and item:getCyclopediaType() > 0
end

-- your own character view also offers the Cyclopedia, on its Character tab
function InspectController:isOwnCharacterView()
    local s = self.state
    local player = g_game.getLocalPlayer()
    return s ~= nil and s.isCyclopedia and s.activeItem == nil and player ~= nil and s.creatureId == player:getId()
end

function InspectController:hasCyclopediaButton()
    return modules.game_cyclopedia ~= nil and (self:isOwnCharacterView() or self:isItemCyclopediaable())
end

function InspectController:isItemProficiencyable()
    local item = self.state and self.state.activeItem
    return item ~= nil and modules.game_proficiency ~= nil and item:getProficiencyId() > 0
end

-- /*=============================================
-- =            UI Management            =
-- =============================================*/

function InspectController:show()
    if not self.state then
        return
    end
    if not self.ui then
        self:createWindow()
    end
    self:render()
    self.ui:show()
    self.ui:raise()
    self.ui:focus()
end

function InspectController:createWindow()
    g_ui.importStyle('/game_inspect/inspect')
    self.ui = g_ui.createWidget('InspectWindow', g_ui.getRootWidget())

    for slotIndex, id in pairs(InspectConst.CYCLOPEDIA_SLOT_WIDGETS) do
        self:widget(id).onClick = function()
            self:onCyclopediaSlotClick(slotIndex)
        end
    end
    self:widget('previewButton').onClick = function() self:toggleCyclopediaPreview() end
    self:widget('wheelButton').onClick = function() self:showWheel() end
    self:widget('copyButton').onClick = function() self:copyInformation() end
    self:widget('closeButton').onClick = function() self:hide() end
    self:widget('cyclopediaButton').onClick = function() self:toggleCyclopedia() end
    self:widget('proficiencyButton').onClick = function() self:toggleProficiency() end
end

function InspectController:widget(id)
    return self.ui and self.ui:recursiveGetChildById(id)
end

function InspectController:hide()
    if self.ui then
        self.ui:destroy()
        self.ui = nil
    end
end

function InspectController:toggle()
    if self.ui and self.ui:isVisible() then
        self:hide()
    else
        self:show()
    end
end

-- /*=============================================
-- =            Render Engine            =
-- =============================================*/

-- client.en.qm inspect_inspecting: "You are inspecting: %1"
function InspectController.inspectingText(name)
    return tr("You are inspecting: %s", name or "")
end

local function place(widget, x, y)
    widget:setMarginLeft(x)
    widget:setMarginTop(y)
end

-- One entry per imbuement slot of the item, left to right: the icon id, or false when empty.
-- The server only sends the icons of the filled slots; the descriptions list every slot.
local function imbuementSlots(descriptions, icons)
    local slots = {}
    local nextIcon = 1
    for _, d in ipairs(descriptions) do
        if d.detail:match("^Imbuement Slot %d+$") then
            if d.description == "empty" then
                slots[#slots + 1] = false
            else
                slots[#slots + 1] = tonumber(icons[nextIcon]) or false
                nextIcon = nextIcon + 1
            end
        end
    end
    if #slots == 0 then
        for _, icon in ipairs(icons) do
            slots[#slots + 1] = tonumber(icon) or false
        end
    end
    return slots
end

-- window size and the fixed pieces that move between the character and the object view
function InspectController:renderLayout()
    local character = self.state.isCyclopedia
    local layout = character and InspectConst.LAYOUTS.CYCLOPEDIA or InspectConst.LAYOUTS.NPCTRADE
    self.layout = layout
    self.ui:setSize({ width = layout.width, height = layout.height })

    self:widget('equipment'):setVisible(character)
    self:widget('previewButton'):setVisible(character)
    self:widget('wheelButton'):setVisible(character)
    self:widget('outfit'):setVisible(false)
    self:widget('object'):setVisible(not character)

    place(self:widget('separator'), 16, layout.footer - 12)
    self:widget('separator'):setWidth(layout.width - 32)
    self:widget('copyButton'):setMarginTop(layout.footer)
end

function InspectController:renderHeader()
    local s = self.state
    local layout = self.layout
    local imbuements = imbuementSlots(s.activeDesc, s.activeImbu)
    local count = math.min(#imbuements, 3)
    local right = layout.boxLeft + InspectConst.BOX_WIDTH

    for i = 1, 3 do
        local widget = self:widget('imbuement' .. i)
        widget:setVisible(i <= count)
        if i <= count then
            local icon = imbuements[i]
            widget:setImageSource(icon and icon > 0 and InspectConst.SLOT_ACTIVE_SOURCE_PREFIX .. icon or
                                      InspectConst.SLOT_EMPTY_SOURCE)
            -- against the right edge of the box, in slot order
            widget:setMarginLeft(right - 66 - (count - i) * 72)
        end
    end

    -- the imbuements (or the object itself) push the box down
    local boxTop = (count > 0 or not s.isCyclopedia) and layout.tallBoxTop or layout.boxTop
    local box = self:widget('box')
    place(box, layout.boxLeft, boxTop)
    box:setHeight(layout.boxBottom - boxTop)

    local nameLeft = s.isCyclopedia and layout.boxLeft or layout.boxLeft + 74
    local name = self:widget('name')
    name:setWidth(right - nameLeft - count * 72)
    place(name, nameLeft, boxTop - 32)
    name:setText(InspectController.inspectingText(s.activeName))

    if not s.isCyclopedia then
        local object = self:widget('object')
        if s.activeItem then
            object:setItem(s.activeItem)
            ItemsDatabase.setTier(object, object:getItem(), false)
        else
            object:clearItem()
        end
    end
end

function InspectController:renderDescriptions()
    local list = self:widget('details')
    list:destroyChildren()
    for _, d in ipairs(self.state.activeDesc) do
        local row = g_ui.createWidget('InspectDetailRow', list)
        row.key:setText(d.detail ~= "" and d.detail .. ":" or "")
        row.value:setText(d.description)
        -- 20px for one line, as in the official client
        local height = math.max(15, row.value:getTextSize().height)
        row.value:setHeight(height)
        row:setHeight(height + 5)
    end
    self:widget('detailsScroll'):setValue(0)
end

function InspectController:renderFooter()
    local y = self.layout.footer
    local x = self.layout.width - 16
    for _, entry in ipairs({
        { 'closeButton', true },
        { 'cyclopediaButton', self:hasCyclopediaButton() },
        { 'proficiencyButton', self:isItemProficiencyable() },
    }) do
        local button = self:widget(entry[1])
        button:setVisible(entry[2])
        if entry[2] then
            x = x - button:getWidth()
            place(button, x, y)
            x = x - 5
        end
    end
end

function InspectController:renderActive()
    self:renderHeader()
    self:renderDescriptions()
    self:renderFooter()
end

function InspectController:renderInventorySlots()
    local s = self.state
    local equipment = s.viewState == InspectConst.CYCLOPEDIA_VIEW_INVENTORY
    self:widget('equipment'):setVisible(equipment)
    self:widget('outfit'):setVisible(not equipment)
    local preview = self:widget('previewButton')
    preview:setIcon(equipment and InspectConst.CYCLOPEDIA_PLAYER_ICON or InspectConst.CYCLOPEDIA_EQUIPMENT_ICON)
    -- InspectPlayerDialog.qml: inspect_player_details_toolitp / inspect_equipment_details_tooltip
    preview:setTooltip(equipment and tr("Show Character Details") or tr("Show Equipment Details"))

    for slotIndex, id in pairs(InspectConst.CYCLOPEDIA_SLOT_WIDGETS) do
        local widget = self:widget(id)
        local entry = s.bySlot[slotIndex]
        widget:setBorderWidth(s.selectedSlot == slotIndex and 1 or 0)
        if entry and entry.item then
            widget:setItem(entry.item)
            ItemsDatabase.setTier(widget, widget:getItem(), false)
            widget:setTooltip(entry.name)
            widget:setIcon("")
        else
            widget:clearItem()
            widget:removeTooltip()
            widget:setIcon(InspectConst.CYCLOPEDIA_SLOT_ICONS[slotIndex])
            -- the 32px silhouette fills the slot at 2x, like the items
            widget:setIconSize({ width = 64, height = 64 })
        end
    end
end

function InspectController:renderOutfit()
    local outfit = self.state.outfit
    if outfit then
        local creature = self:widget('outfit')
        creature:setOutfit(outfit)
        creature:setCenter(true)
        -- older executables do not have it
        if creature.setSharpScaling then
            creature:setSharpScaling(true)
        end
    end
end

function InspectController:render()
    if not self.ui or not self.state then
        return
    end
    self.ui:setText(self.state.windowTitle)
    self:renderLayout()
    if self.state.isCyclopedia then
        self:renderInventorySlots()
        self:renderOutfit()
    end
    self:renderActive()
end

-- /*=============================================
-- =            Cyclopedia Interactions            =
-- =============================================*/
function InspectController:onCyclopediaSlotClick(slotIndex)
    local s = self.state
    if not s or not s.isCyclopedia then
        return
    end
    local entry = s.bySlot[slotIndex]
    if not entry then
        return
    end
    s.selectedSlot = slotIndex
    s.viewState = InspectConst.CYCLOPEDIA_VIEW_INVENTORY
    s.activeItem = entry.item
    s.activeName = entry.name
    s.activeDesc = entry.descriptions
    s.activeImbu = entry.imbuements
    self:renderInventorySlots()
    self:renderActive()
end

function InspectController:toggleCyclopediaPreview()
    local s = self.state
    if not s or not s.isCyclopedia then
        return
    end
    s.viewState = s.viewState == InspectConst.CYCLOPEDIA_VIEW_INVENTORY and InspectConst.CYCLOPEDIA_VIEW_OUTFIT or
                      InspectConst.CYCLOPEDIA_VIEW_INVENTORY
    s.selectedSlot = nil
    s.activeItem = nil
    s.activeName = s.playerName
    s.activeDesc = s.playerDesc
    s.activeImbu = {}
    self:renderInventorySlots()
    self:renderOutfit()
    self:renderActive()
end
-- LuaFormatter on

-- /*=============================================
-- =            External Integrations            =
-- =============================================*/
function InspectController:toggleCyclopedia()
    if self:isOwnCharacterView() then
        self:hide()
        modules.game_cyclopedia.show('character')
        return
    end
    if not self:isItemCyclopediaable() then
        return
    end
    local item = self.state and self.state.activeItem
    local cyclopedia = modules.game_cyclopedia and modules.game_cyclopedia.Cyclopedia
    if item and cyclopedia and cyclopedia.openItem then
        cyclopedia.openItem(item:getId())
    end
end

function InspectController:toggleProficiency()
    if not self:isItemProficiencyable() then
        return
    end
    local item = self.state and self.state.activeItem
    local proficiency = modules.game_proficiency
    if item and proficiency and proficiency.requestOpenWindow then
        proficiency.requestOpenWindow(item)
    end
end

function InspectController:copyInformation()
    local s = self.state
    if not s then
        return
    end
    local lines = {InspectController.inspectingText(s.activeName)}
    for _, d in ipairs(s.activeDesc) do
        if d.detail ~= "" then
            lines[#lines + 1] = d.detail .. ": " .. d.description
        elseif d.description ~= "" then
            lines[#lines + 1] = d.description
        end
    end
    g_window.setClipboardText(table.concat(lines, "\n"))
end

function InspectController:showWheel()
    local s = self.state
    if not s or not s.creatureId then
        return
    end
    g_game.openWheel(s.creatureId)
end
