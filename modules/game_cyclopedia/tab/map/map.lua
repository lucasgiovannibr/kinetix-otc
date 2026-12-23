local UI = nil
local virtualFloor = 7
local viewRadioGroup = nil
local loadedAssetsDir = nil
local loadedFloorSet = {} -- floors already indexed for loadedAssetsDir

local mapData = nil
local markers = {}          -- widgets built from the asset data
local markersCenter = nil   -- camera position they were built around

-- Forward declarations — defined later in the file.
local refreshVirtualFloors
local refreshAssetWidgets
local refreshAreaNames
local refreshSubareaBox
local refreshCreatures
local refreshSpeedBonus

local selected = nil        -- subarea clicked on the map
local selectedPassage = nil -- key of the passage clicked on the map
local stopBlinkingSelection
local updateHighlightSize -- keeps the highlight on its tiles at any zoom
local highlight = nil       -- blinking shape drawn over it
local blinkEvent = nil

-- colour of a subarea name according to the exploration state of the character
local SUBAREA_COLORS = {
    unexplored = "#ffffff",  -- nothing discovered yet
    inProgress = "#ff55ff",  -- some points of interest found
    complete = "#44ff44",    -- the 7 points of interest found
    locked = "#a0a0a0"       -- cannot be discovered
}
local SELECTED_COLOR = "#ffcc00"
local HIGHLIGHT_MIN, HIGHLIGHT_MAX = 0.1, 0.6
local HIGHLIGHT_PERIOD = 1600 -- milliseconds, fade in and out
-- 0xDD CYCLOPEDIAMAPDATA and 0xDB CYLOPEDIAMAPACTION, 15.40 (client.exe 0x1406693f0 and 0x140687a10).
-- Subtype 0 (minimap marker) stays with the C++ reader; the others are read here. The sense of the fields is the one of
-- the official handler (client.exe 0x1402c3710).
local OPCODE_MAP_DATA = 0xDD
local OPCODE_MAP_ACTION = 0xDB
-- 0xC6 CYCLOPEDIASTATICHOUSEDATA, 15.40 (client.exe 0x140672900): ids of the houses for the icons of the map
local OPCODE_HOUSES_INFO = 0xC6
-- CYCLOPEDIA_MAP_ACTION_*
local MAP_ACTION_RESET_POINTS = 0 -- u16 subarea
local MAP_ACTION_DONATE = 1 -- u16 area, u32 gold
local MAP_ACTION_GET_PROGRESS = 2 -- u16 subarea: asks for its points of interest (answer: 0xDD subtype 5)

-- EXPLORE_GRADE_ONE: from this grade on the area shows its NPCs
local GRADE_NPCS = 1
-- RAID_CHANGE_*
local RAID_REMOVE = 1
-- VIEWPOINT_TYPE_*: only these are points already found (the other type is a point close to the character)
local VIEWPOINT_REACHED = 1
-- MONSTER_OCCURRENCES_IN_VICINITY_* (0, 1 and 2), in the order of the lists
local OCCURRENCE_TITLES = { "Common:", "Rare:", "Varying:" }

-- what the server told about the exploration of this character
local exploration

-- The three states of a house on the map, in the order of the icons of icon-map-house-status
local HOUSE_OWNED, HOUSE_AUCTIONED, HOUSE_UNAVAILABLE = 0, 1, 2
local HOUSE_TOOLTIPS = {
    [HOUSE_OWNED] = "You own this house.",
    [HOUSE_AUCTIONED] = "This house is currently auctioned.",
    [HOUSE_UNAVAILABLE] = "This house is currently rented or unrentable."
}
local houseStates = {} -- [house id] = HOUSE_OWNED or HOUSE_AUCTIONED

local function resetExploration()
    exploration = {
        hasDiscovery = false,  -- subtype 1 arrived: the server supports the exploration
        areas = {},            -- [area id] = { grade = 0..3, percent = 0..2.55 (above 1: not explorable) }
        complete = {},         -- [subarea id] = true, unlocked
        unlockable = {},       -- [subarea id] = true, can be discovered
        subareas = {},         -- [subarea id] = { total, found = { positions } }
        activeRaids = {},      -- [x:y:z] = position
        imminentAreas = {},    -- [area id] = raids
        imminentSubareas = {}, -- [subarea id] = raids
        passages = {},         -- [x:y:z] = { pos, subareas = { ids } }
        creatures = {},        -- [subarea id] = { { race, known, occurrence } }
        bestiary = {},         -- [race id] = known, the last told by the server
        donations = nil,       -- { threshold, areas = { [area id] = { won, donated } } }
        currentArea = 0,       -- subarea of the character
        exploring = 0,         -- subarea whose points of interest are shown
        speedBonus = 0
    }
end
resetExploration()

-- Surface View is only available for floors 0-7 (surface and above).
-- Underground floors (8-15) always use Map View.
local SEA_FLOOR = 7

local function ensureViewFloorsLoaded()
    -- assets of the single client version (15.40)
    local assetsDir = string.format("/data/things/%d", g_game.getFixedClientVersion())

    if assetsDir ~= loadedAssetsDir then
        g_satelliteMap.clear()
        loadedFloorSet = {}
        loadedAssetsDir = assetsDir
    end

    -- For surface floors: composite view needs [virtualFloor, SEA_FLOOR].
    -- For underground: only the current floor is needed (static minimap, map view only).
    local floorMax = (virtualFloor <= SEA_FLOOR) and SEA_FLOOR or virtualFloor

    local minNeeded, maxNeeded
    for f = virtualFloor, floorMax do
        if not loadedFloorSet[f] then
            if not minNeeded then
                minNeeded = f
            end
            maxNeeded = f
        end
    end

    if minNeeded then
        g_satelliteMap.loadFloors(assetsDir, minNeeded, maxNeeded)
        for f = minNeeded, maxNeeded do
            loadedFloorSet[f] = true
        end
    end
end

local function isSurfaceFloor(floor)
    return floor <= SEA_FLOOR
end

local function updateViewMode()
    if not UI or not viewRadioGroup then
        return
    end

    local minimapWidget = UI.MapBase.minimap
    local viewBase = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.ViewBase1
    local surfaceCheck = viewBase.SurfaceCheck
    local mapCheck = viewBase.MapCheck
    local separatorScroll = viewBase.SeparatorScroll
    local separatorLabel = viewBase.SeparatorLabel

    local surfaceFloor = isSurfaceFloor(virtualFloor)
    local canUseSurface = surfaceFloor and g_satelliteMap.hasChunksForView(virtualFloor)

    mapCheck:setEnabled(surfaceFloor)
    surfaceCheck:setEnabled(surfaceFloor)
    -- without satellite pictures only Map View works. selectWidget must come BEFORE setEnabled:
    -- UIRadioGroup calls setChecked(false) on the other widget, which fails if it is disabled
    if surfaceFloor and not canUseSurface then
        viewRadioGroup:selectWidget(mapCheck)
        surfaceCheck:setEnabled(false)
    end

    local inSurface = canUseSurface and surfaceCheck:isChecked()
    minimapWidget:setSatelliteMode(inSurface)

    -- at floor 7 there is no lower floor to blend with, so the separator is unused
    local canSeparate = inSurface and virtualFloor < SEA_FLOOR
    separatorScroll:setEnabled(canSeparate)
    separatorLabel:setEnabled(canSeparate)
end

function showMap()
    UI = g_ui.loadUI("map", contentContainer)
    UI:show()
    -- the widgets of the previous opening died with its UI: forget them before anything refreshes the marks
    -- (loadMap builds the filter buttons, which refresh, before it reaches its own reset)
    markers = {}
    -- the map starts at the character. An event registered here was never connected (the controller
    -- connects only the ones registered at game start) and piled up at every opening: it is just called
    Cyclopedia.onUpdateCameraPosition()

    Cyclopedia.loadMap()
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.minimapRose.onRoseClick = function(_, offsetX, offsetY)
        Cyclopedia.onMapRoseClick(offsetX, offsetY)
    end
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.layersSlider.onLayerChange = function(_, layer)
        Cyclopedia.setMapLayer(layer)
    end

    refreshSpeedBonus()

    -- "Subarea" box: Reset Points of Interest and the donation (0xDB)
    local subareaBase = UI.InformationBase.ScrollFrame.InternalBase.SubareaBase.Content
    subareaBase.ResetPointsButton.onClick = Cyclopedia.onSubareaPointsClick
    subareaBase.DonateRow.DonateButton.onClick = Cyclopedia.onDonateClick
    -- CyclopediaMapDialog.qml: digits only, at most 9
    subareaBase.DonateRow.Amount:setMaxLength(9)
    subareaBase.DonateRow.Amount.onTextChange = function(self, text)
        local digits = text:gsub('%D', '')
        if digits ~= text then
            self:setText(digits)
            return
        end
        refreshSubareaBox()
    end

    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.GoldBase:setVisible(true)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(false)
end

-- "Filter Marks": one button per mark type, 5 per row (the sheet has 40: 0-19 classic, 20-39 new). NPCs,
-- houses and passages have their own buttons in the sixth column, with text ids so they never clash.
local MARK_COLUMNS, MARK_PITCH, MARK_FIRST = 5, 21, 5

-- "Show All" and the buttons follow each other: it checks (or unchecks) every button, and it is
-- unchecked as soon as one button is, and checked again when all of them are
local syncingMarks = false

local function markList()
    return UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.MarkList
end

function Cyclopedia.onShowAllChange(box)
    if syncingMarks then
        return
    end
    syncingMarks = true
    for _, child in ipairs(markList():getChildren()) do
        if child ~= box then
            child:setChecked(box:isChecked())
        end
    end
    syncingMarks = false
    Cyclopedia.refreshMapMarks()
end

function Cyclopedia.onMarkButtonChange()
    if syncingMarks then
        return
    end
    local list = markList()
    local all = true
    for _, child in ipairs(list:getChildren()) do
        if child:getId() ~= "ShowAllBox" and not child:isChecked() then
            all = false
            break
        end
    end
    syncingMarks = true
    list:getChildById("ShowAllBox"):setChecked(all)
    syncingMarks = false
    Cyclopedia.refreshMapMarks()
end

local function buildMarkButtons()
    local list = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.MarkList
    local _, count = UIMinimap.getMarkSheet()
    for i = 0, count - 1 do
        local button = g_ui.createWidget("TibiaMinimapMarkSelectionButton", list)
        button:setTooltip(tr('Show or hide this kind of mark'))
        button:setId(tostring(i))
        button:addAnchor(AnchorTop, "parent", AnchorTop)
        button:addAnchor(AnchorLeft, "parent", AnchorLeft)
        button:setMarginTop(MARK_FIRST + math.floor(i / MARK_COLUMNS) * MARK_PITCH)
        button:setMarginLeft(MARK_FIRST + (i % MARK_COLUMNS) * MARK_PITCH)
        button:setIconCell(i)
        button.onCheckChange = Cyclopedia.onMarkButtonChange
    end
    -- everything starts shown
    list:getChildById("ShowAllBox"):setChecked(true)
end

function Cyclopedia.loadMap()
    local minimapWidget = UI.MapBase.minimap
    buildMarkButtons()

    -- Prime virtualFloor from current player position before any floor-dependent logic
    local player = g_game.getLocalPlayer()
    if player then
        local pos = player:getPosition()
        if pos then
            virtualFloor = pos.z
        end
    end

    -- the global g_minimap already holds the map game_minimap loaded and keeps up to date: the Cyclopedia
    -- only sets up its own widget (floor, zoom, satellite) and never cleans or reloads it
    -- Preserve the zoom declared in the OTUI style — load() overwrites it with the
    -- HUD minimap's saved settings zoom, which we don't want for Cyclopedia.
    local initialZoom = minimapWidget:getZoom()
    minimapWidget:load()
    minimapWidget:setZoom(initialZoom)
    minimapWidget:setUseStaticMinimap(true)

    -- Load satellite chunks for the floors needed by the current view only.
    -- Additional floors are indexed on demand when the user navigates deeper.
    ensureViewFloorsLoaded()
    -- opened underground, the surface pictures still have to be indexed to choose the view
    if not loadedFloorSet[SEA_FLOOR] then
        g_satelliteMap.loadFloors(loadedAssetsDir, SEA_FLOOR, SEA_FLOOR)
        loadedFloorSet[SEA_FLOOR] = true
    end

    -- Views panel is always visible; satellite chunks determine whether Surface View is enabled.
    local viewBase = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.ViewBase1
    local surfaceCheck = viewBase.SurfaceCheck
    local mapCheck = viewBase.MapCheck

    -- Clean up previous radio group if the map tab was reopened
    if viewRadioGroup then
        viewRadioGroup:destroy()
        viewRadioGroup = nil
    end

    viewRadioGroup = UIRadioGroup.create()
    viewRadioGroup:addWidget(surfaceCheck)
    viewRadioGroup:addWidget(mapCheck)

    viewRadioGroup.onSelectionChange = function(self, selected)
        local inSurface = selected == surfaceCheck and isSurfaceFloor(virtualFloor) and
                              g_satelliteMap.hasChunksForView(virtualFloor)
        minimapWidget:setSatelliteMode(inSurface)

        -- Sync separator scroll enabled state (only for floors above z7)
        local separatorScroll = viewBase.SeparatorScroll
        local separatorLabel = viewBase.SeparatorLabel
        local canUseSeparator = inSurface and virtualFloor < SEA_FLOOR
        separatorScroll:setEnabled(canUseSeparator)
        separatorLabel:setEnabled(canUseSeparator)
    end

    -- Default: Surface View when satellite data exists and on a surface floor, else Map View
    viewRadioGroup:selectWidget(g_satelliteMap.hasChunksForView(SEA_FLOOR) and surfaceCheck or mapCheck)

    -- Hook separator scroll: adjusts floor compositing opacity (1.0 = all visible, 0.0 = target only)
    local separatorScroll = viewBase.SeparatorScroll
    separatorScroll.onValueChange = function(self, value)
        minimapWidget:setFloorSeparatorOpacity(1 - value / 100.0)
    end
    -- Reset opacity on (re-)open
    minimapWidget:setFloorSeparatorOpacity(1 - separatorScroll:getValue() / 100.0)

    updateViewMode()

    if player then
        minimapWidget:setCameraPosition(player:getPosition())
        minimapWidget:setCrossPosition(player:getPosition(), true)
    end

    -- Sync flags from main minimap's live table (avoids stale g_settings on first open).
    local mainMinimap = modules.game_minimap and modules.game_minimap.getMiniMapUi and
                            modules.game_minimap.getMiniMapUi()
    if mainMinimap then
        for _, flag in pairs(mainMinimap.flags) do
            if not minimapWidget:getFlag(flag.pos) then
                minimapWidget:addFlag(flag.pos, flag.icon, flag.description)
            end
        end
    end

    mapData = CyclopediaMapData.get(g_game.getFixedClientVersion())
    markers = {}
    -- keep markers and area names following the camera
    minimapWidget.onCameraPositionChange = function(self, cameraPos, oldPos)
        UIMinimap.onCameraPositionChange(self, cameraPos, oldPos)
        if cameraPos.z ~= virtualFloor then
            virtualFloor = cameraPos.z
            ensureViewFloorsLoaded()
            refreshVirtualFloors()
            updateViewMode()
        end
        if not markersCenter or markersCenter.z ~= cameraPos.z or math.abs(markersCenter.x - cameraPos.x) > 100 or
            math.abs(markersCenter.y - cameraPos.y) > 100 then
            refreshAssetWidgets()
        end
    end
    -- the Cyclopedia map never walks: a left click (not a drag) only selects the subarea
    minimapWidget.autowalk = false
    local pressedAt = nil
    minimapWidget.onMousePress = function(self, mousePos, button)
        pressedAt = button == MouseLeftButton and { x = mousePos.x, y = mousePos.y } or nil
        return UIMinimap.onMousePress(self, mousePos, button)
    end
    minimapWidget.onMouseRelease = function(self, mousePos, button)
        -- right button (create mark) and the GM teleport keep the default behaviour
        if button ~= MouseLeftButton or (g_keyboard.isCtrlPressed() and g_keyboard.isShiftPressed()) then
            return UIMinimap.onMouseRelease(self, mousePos, button)
        end
        if pressedAt and math.abs(mousePos.x - pressedAt.x) <= 4 and math.abs(mousePos.y - pressedAt.y) <= 4 then
            local tile = self:getTilePosition(mousePos)
            if tile then
                Cyclopedia.selectSubarea(tile)
            end
        end
        pressedAt = nil
        self.allowNextRelease = false
        return true
    end
    -- nor do the marks, which walk on a left click by default
    local function keepStill(flag)
        local release = flag.onMouseRelease
        flag.onMouseRelease = function(widget, mousePos, button)
            if button == MouseLeftButton then
                return true
            end
            return release(widget, mousePos, button)
        end
    end
    for _, flag in pairs(minimapWidget.flags) do
        flag.keptStill = true
        keepStill(flag)
    end
    minimapWidget.addFlag = function(self, pos, icon, description, temporary)
        UIMinimap.addFlag(self, pos, icon, description, temporary)
        -- adding on a marked tile replaces the mark, so the count may not change: look the mark up
        local flag = pos and self:getFlag(pos)
        if flag and not flag.keptStill then
            flag.keptStill = true
            keepStill(flag)
        end
    end
    minimapWidget.onZoomChange = function(self, zoom, oldZoom)
        UIMinimap.onZoomChange(self, zoom, oldZoom)
        updateHighlightSize()
        refreshAssetWidgets()
    end
    -- marks created, edited or deleted on this map are kept by the main minimap, which saves them
    minimapWidget.onFlagsChanged = function(self)
        local main = modules.game_minimap and modules.game_minimap.getMiniMapUi()
        if main then
            main:syncFlags(self)
            signalcall(main.onFlagsChanged, main)
        end
    end
    stopBlinkingSelection()

    markersCenter = nil
    Cyclopedia.refreshMapMarks()
    refreshAreaNames()

    refreshVirtualFloors()
end

local function markEnabled(id)
    local display = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase
    if display.MarkList.ShowAllBox and display.MarkList.ShowAllBox:isChecked() then
        return true
    end
    local button = display.MarkList:getChildById(tostring(id))
    return button ~= nil and button:isChecked()
end

local function addAssetWidget(minimapWidget, style, pos)
    local widget = g_ui.createWidget(style)
    minimapWidget:insertChild(1, widget)
    widget.pos = pos
    minimapWidget:centerInPosition(widget, pos)
    table.insert(markers, widget)
    return widget
end

-- what the 493x415 view can show at this zoom, plus the margin walked before the next rebuild
local function isNear(pos, center)
    local scale = UI.MapBase.minimap:getScale()
    return pos.z == center.z and math.abs(pos.x - center.x) <= 250 / scale + 150 and
               math.abs(pos.y - center.y) <= 210 / scale + 150
end

local function imminentRaidTooltip(name, count)
    return tr(count == 1 and '%s has %s imminent raid' or '%s has %s imminent raids', name, count)
end

-- NPCs show "only for discovered areas": from the first grade of their area on (30%). Without the data of the server,
-- or outside the areas that can be explored, they always show
local function isNpcKnown(npc)
    local subarea = mapData.areas[npc.area]
    local info = subarea and subarea.parent and exploration.areas[subarea.parent.id]
    return not info or info.percent > 1 or info.grade >= GRADE_NPCS
end

local function addIconMarker(minimapWidget, pos, size, source, tooltip)
    local widget = addAssetWidget(minimapWidget, "MinimapFlag", pos)
    widget:setSize({ width = size, height = size })
    widget:setImageSource(source)
    widget:setTooltip(tooltip)
    return widget
end

-- names, NPCs, houses, passages, raids and points of interest around the camera, on the visible floor
refreshAssetWidgets = function()
    if not UI or UI:isDestroyed() or not mapData then
        return
    end
    local minimapWidget = UI.MapBase.minimap
    local center = minimapWidget:getCameraPosition()
    if not center then
        return
    end
    markersCenter = { x = center.x, y = center.y, z = center.z }

    for _, widget in ipairs(markers) do
        widget:destroy()
    end
    markers = {}

    -- each insert goes below the previous ones: the names come first to stay on top
    -- subarea names; zoomed out, the names of the areas instead
    local wantedType = minimapWidget:getZoom() < 0 and 1 or 2
    for _, area in pairs(mapData.areas) do
        if area.pos and area.type == wantedType and isNear(area.pos, center) then
            local widget = addAssetWidget(minimapWidget, "MapAreaLabel", area.pos)
            widget:setText(area.name)
            if area == selected then
                widget:setColor(SELECTED_COLOR)
            else
                widget:setColor(SUBAREA_COLORS[Cyclopedia.subareaState(area)])
            end
            -- icon in front of the name of an area with the Improved Respawn Rate
            local donation = exploration.donations and exploration.donations.areas[area.id]
            if donation and donation.won then
                widget:setIcon('/game_cyclopedia/images/map/icon-map-improvedrespawn')
                widget:setIconSize({ width = 24, height = 24 })
                widget:setIconOffset({ x = math.floor((widget:getWidth() - widget:getTextSize().width) / 2) - 26, y = -5 })
            end
            local raids = (wantedType == 1 and exploration.imminentAreas or exploration.imminentSubareas)[area.id] or 0
            if raids > 0 then
                local icon = addIconMarker(minimapWidget, area.pos, 18, "/game_cyclopedia/images/map/icon-imminentraid",
                    imminentRaidTooltip(area.name, raids))
                icon:setHeight(19)
                icon:setMarginLeft(math.floor(widget:getTextSize().width / 2) + 13)
            end
        end
    end

    -- like the reference, "Show All" does not bring the NPCs: only their own button does
    local npcButton = UI.InformationBase.ScrollFrame.InternalBase.DisplayBase.MarkList:getChildById("npc")
    local showNpcs, showHouses = npcButton:isChecked(), markEnabled("house")
    if showNpcs then
        for _, npc in ipairs(mapData.npcs) do
            if isNear(npc.pos, center) and isNpcKnown(npc) then
                local widget = addAssetWidget(minimapWidget, "MinimapFlag", npc.pos)
                widget:setSize({ width = 24, height = 24 })
                widget:setImageSource("/game_cyclopedia/images/icon-map-npc")
                widget:setTooltip(npc.name)
            end
        end
    end
    if showHouses then
        for _, house in ipairs(mapData.houses) do
            if isNear(house.pos, center) then
                local widget = addAssetWidget(minimapWidget, "MinimapFlag", house.pos)
                widget:setSize({ width = 16, height = 16 })
                widget:setImageSource("/game_cyclopedia/images/map/icon-map-house-status")
                local state = houseStates[house.id] or HOUSE_UNAVAILABLE
                widget:setImageClip({ x = state * 16, y = 0, width = 16, height = 16 })
                widget:setTooltip(house.name .. "\n" .. tr(HOUSE_TOOLTIPS[state]))
            end
        end
    end

    -- passages sent by the server (0xDD subtype 6), with their own filter button
    if markEnabled("passage") then
        for key, passage in pairs(exploration.passages) do
            if isNear(passage.pos, center) then
                local source = "/game_cyclopedia/images/icon-map-passage-" .. (key == selectedPassage and "selected" or "idle")
                local widget = addIconMarker(minimapWidget, passage.pos, 16, source, Cyclopedia.passageTooltip(passage))
                widget.onMouseRelease = function(_, _, button)
                    if button == MouseLeftButton then
                        -- the marks are built again: not inside the callback of one of them
                        addEvent(function() Cyclopedia.selectPassage(key) end)
                    end
                    return true
                end
            end
        end
    end

    for _, pos in pairs(exploration.activeRaids) do
        if isNear(pos, center) then
            addIconMarker(minimapWidget, pos, 16, "/game_cyclopedia/images/map/icon-raid", tr('Active raid'))
        end
    end

    local exploring = exploration.subareas[exploration.exploring]
    for _, pos in ipairs(exploring and exploring.found or {}) do
        if isNear(pos, center) then
            addIconMarker(minimapWidget, pos, 16, "/game_cyclopedia/images/icon-map-pointofinterest", tr('Discovered point of interest'))
        end
    end

    if highlight and not highlight:isDestroyed() then
        highlight:setVisible(highlight.floor == center.z)
        minimapWidget:lowerChild(highlight)
    end
end

refreshAreaNames = function()
    local player = g_game.getLocalPlayer()
    if not player or not mapData then
        return
    end
    local subarea, area
    -- the server tells the area of the character (0xDD subtype 10); without it the assets give an estimate
    local current = exploration.currentArea ~= 0 and mapData.areas[exploration.currentArea]
    if current then
        subarea, area = current, current.parent
    else
        subarea, area = CyclopediaMapData.locate(mapData, player:getPosition())
    end
    local areaName = area and area.name or subarea and subarea.name or "-"
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.CurrentArea:setText(areaName)
end

local function stopBlinking()
    removeEvent(blinkEvent)
    blinkEvent = nil
    if highlight and not highlight:isDestroyed() then
        highlight:destroy()
    end
    highlight = nil
end

refreshSpeedBonus = function()
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.InfoIcon:setTooltip(tr(
        'Gain a speed bonus while travelling through fully discovered areas,\nincreasing with each one.\n\nYour current speed bonus from fully discovered areas amounts to\n%s.',
        exploration.speedBonus))
end

stopBlinkingSelection = function()
    selected = nil
    selectedPassage = nil
    stopBlinking()
end

-- half a tile from the centres of the corner tiles to the edges of the shape
updateHighlightSize = function()
    if highlight and not highlight:isDestroyed() then
        local half = math.floor(UI.MapBase.minimap:getScale() / 2)
        highlight:setMarginLeft(-half)
        highlight:setMarginTop(-half)
        highlight:setMarginRight(-half)
        highlight:setMarginBottom(-half)
    end
end

local function showHighlight(subarea)
    stopBlinking()
    local image = subarea.image
    local picture = image and CyclopediaSubareaMask.picture(mapData.version, image)
    if not picture then
        return
    end

    local minimapWidget = UI.MapBase.minimap
    highlight = g_ui.createWidget("MapSubareaHighlight")
    minimapWidget:insertChild(1, highlight)
    highlight:setImageSource(picture)
    highlight.floor = image.pos.z

    local first = { x = image.pos.x, y = image.pos.y, z = image.pos.z }
    local last = { x = image.pos.x + image.width - 1, y = image.pos.y + image.height - 1, z = image.pos.z }
    -- the engine's tile rectangle is much larger than a tile: only its centre is reliable
    minimapWidget:anchorPosition(highlight, AnchorLeft, first, AnchorHorizontalCenter)
    minimapWidget:anchorPosition(highlight, AnchorTop, first, AnchorVerticalCenter)
    minimapWidget:anchorPosition(highlight, AnchorRight, last, AnchorHorizontalCenter)
    minimapWidget:anchorPosition(highlight, AnchorBottom, last, AnchorVerticalCenter)
    updateHighlightSize()
    highlight:setVisible(minimapWidget:getCameraPosition().z == image.pos.z)

    -- the yellow fades in and out at a constant rate
    local start = g_clock.millis()
    highlight:setOpacity(HIGHLIGHT_MIN)
    blinkEvent = cycleEvent(function()
        if not highlight or highlight:isDestroyed() then
            removeEvent(blinkEvent)
            return
        end
        local phase = ((g_clock.millis() - start) % HIGHLIGHT_PERIOD) / HIGHLIGHT_PERIOD
        local rise = phase < 0.5 and phase * 2 or 2 - phase * 2
        highlight:setOpacity(HIGHLIGHT_MIN + rise * (HIGHLIGHT_MAX - HIGHLIGHT_MIN))
    end, 30)
end

-- click on the map: highlights the subarea and opens its box; outside any subarea, closes it
function Cyclopedia.selectSubarea(pos)
    if not UI or UI:isDestroyed() or not mapData then
        return
    end
    local subarea = CyclopediaMapData.subareaAt(mapData, pos)
    local base = UI.InformationBase.ScrollFrame.InternalBase.SubareaBase
    selected = subarea
    selectedPassage = nil
    base:setVisible(subarea ~= nil)
    if not subarea then
        stopBlinking()
        refreshAssetWidgets()
        return
    end

    local areaName = subarea.parent and subarea.parent.name or subarea.name
    base:setText(tr('Subarea'))
    base.Content.AreaName:setText(areaName)
    base.Content.SubareaName:setText(subarea.name)
    refreshCreatures()
    refreshSubareaBox()
    showHighlight(subarea)
    refreshAssetWidgets()

    -- as the official client: the points of a subarea come when it is selected for the first time
    if exploration.unlockable[subarea.id] and not exploration.subareas[subarea.id] then
        Cyclopedia.sendMapAction(MAP_ACTION_GET_PROGRESS, subarea.id)
    end
end

-- click on a passage: the box lists the creatures of the subareas it leads to
function Cyclopedia.selectPassage(key)
    if not UI or UI:isDestroyed() or not exploration.passages[key] then
        return
    end
    selected = nil
    selectedPassage = key
    stopBlinking()
    local base = UI.InformationBase.ScrollFrame.InternalBase.SubareaBase
    base:setVisible(true)
    base:setText(tr('Passage'))
    refreshCreatures()
    refreshSubareaBox()
    refreshAssetWidgets()
end

-- the main minimap changed its marks while this tab is open
function Cyclopedia.syncMapMarks()
    if not UI or UI:isDestroyed() or not UI.MapBase then
        return
    end
    local main = modules.game_minimap and modules.game_minimap.getMiniMapUi()
    if main then
        UI.MapBase.minimap:syncFlags(main)
        Cyclopedia.refreshMapMarks()
    end
end

function Cyclopedia.refreshMapMarks()
    if not UI or UI:isDestroyed() or not UI.MapBase then
        return
    end
    local minimap = UI.MapBase.minimap
    for _, flag in pairs(minimap.flags or {}) do
        flag.filterHidden = not markEnabled(flag.icon)
        minimap:updateFlagVisibility(flag)
    end
    refreshAssetWidgets()
end

function Cyclopedia.focusMap(pos)
    if UI and not UI:isDestroyed() and UI.MapBase then
        UI.MapBase.minimap:setCameraPosition({ x = pos.x, y = pos.y, z = pos.z })
    end
end

refreshVirtualFloors = function()
    UI.InformationBase.ScrollFrame.InternalBase.NavigationBase.layersSlider:setLayer(virtualFloor)

    -- Update player marker (cross) visibility on the minimap
    local cross = UI.MapBase.minimap.cross
    if cross then
        cross:setSize({ width = 31, height = 31 })
        cross:setIcon('/game_cyclopedia/images/map/icon-map-player')
        cross:setPhantom(false)
        cross:setTooltip(tr('Character position'))
        if virtualFloor > SEA_FLOOR then
            cross:setVisible(false)
        elseif virtualFloor < SEA_FLOOR then
            cross:setVisible(true)
            cross:setIconColor("#ffffff80")
        else
            cross:setVisible(true)
            cross:setIconColor("#ffffffff")
        end
    end
end

function Cyclopedia.onUpdateCameraPosition()
    -- the map is destroyed when another tab is chosen
    if not UI or UI:isDestroyed() or not UI.MapBase then
        return
    end
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    local pos = player:getPosition()
    if not pos then
        return
    end

    local minimapWidget = UI.MapBase.minimap
    if not minimapWidget:isDragging() then
        minimapWidget:setCameraPosition(player:getPosition())

        minimapWidget:setCrossPosition(player:getPosition(), true)
        refreshAreaNames()
    end

    local prevFloor = virtualFloor
    virtualFloor = pos.z

    -- When the player changes floor, sync the visual floor indicator and
    -- satellite/map view toggle (e.g. walking underground disables Surface View).
    if virtualFloor ~= prevFloor then
        ensureViewFloorsLoaded()
        refreshVirtualFloors()
        updateViewMode()
    end
end

-- the centre of the rose brings the map back to the character, as in the official client
function Cyclopedia.onMapRoseClick(offsetX, offsetY)
    if offsetX == 0 and offsetY == 0 then
        Cyclopedia.onUpdateCameraPosition()
    else
        UI.MapBase.minimap:scrollPixels(offsetX, offsetY, Cyclopedia.ROSE_PIXELS)
    end
end

function Cyclopedia.setZoom(zoom)
    if zoom then
        UI.MapBase.minimap:zoomIn()
    else
        UI.MapBase.minimap:zoomOut()
    end
end

-- floor chosen in the floor selector; the camera callback updates everything else
function Cyclopedia.setMapLayer(layer)
    local map = UI.MapBase.minimap
    local camera = map:getCameraPosition()
    map:setCameraPosition({ x = camera.x, y = camera.y, z = layer })
end

-- exploration (0xDD subtypes 1 to 11, 0xDB) ------------------------------------------------------------------------

-- colour state of a subarea name
function Cyclopedia.subareaState(area)
    if exploration.complete[area.id] then
        return "complete"
    end
    if area.locked or exploration.hasDiscovery and area.image and not exploration.unlockable[area.id] then
        return "locked"
    end
    local info = exploration.subareas[area.id]
    if info and #info.found > 0 then
        return "inProgress"
    end
    return "unexplored"
end

function Cyclopedia.passageTooltip(passage)
    local names = {}
    for _, id in ipairs(passage.subareas) do
        local area = mapData and mapData.areas[id]
        names[#names + 1] = area and area.name or tostring(id)
    end
    -- the .qm uses %1/%2; tr() runs string.format, so the placeholders are %s here
    return tr('Passage to: %s', table.concat(names, ', '))
end

local function setBar(bar, percent, text)
    bar:setPercent(math.max(0, math.min(100, percent)))
    bar.label:setText(text)
end

local function totalGold()
    local player = g_game.getLocalPlayer()
    if not player then
        return 0
    end
    return player:getResourceBalance(ResourceTypes.BANK_BALANCE) + player:getResourceBalance(ResourceTypes.GOLD_EQUIPPED)
end

local function confirm(message, action)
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
    window = displayGeneralBox(tr('Information'), message, {
        { text = tr('Yes'), callback = yes },
        { text = tr('No'), callback = close },
        anchor = AnchorHorizontalCenter
    }, yes, close)
end

-- 0xDB: u8 action, u16 id, and the u32 gold of a donation (15.40 client.exe 0x140687a10)
function Cyclopedia.sendMapAction(action, id, amount)
    local protocol = g_game.getProtocolGame()
    if not protocol then
        return
    end
    local msg = OutputMessage.create()
    msg:addU8(OPCODE_MAP_ACTION)
    msg:addU8(action)
    msg:addU16(id)
    if action == MAP_ACTION_DONATE then
        msg:addU32(amount)
    end
    protocol:send(msg)
end

-- height of what is visible in a vertical box, and the box and the panel with it
local function fitSubareaBox(base)
    local content = base.Content
    local height = 0
    for _, child in ipairs(content:getChildren()) do
        if child:isExplicitlyVisible() then
            height = height + (height > 0 and 5 or 0) + child:getMarginTop() + child:getHeight()
        end
    end
    content:setHeight(height)
    if base:isExpanded() then
        base:setHeight(content:getMarginTop() + height + 7)
    else
        base.expandedHeight = content:getMarginTop() + height + 7
    end
end

-- official autofit: the box of the art fits in the button. The engine draws a creature inside a square of 64 pixels,
-- whose size here puts a small box at its own size and shrinks a larger one
local function fitCreature(sprite, outfit)
    local thing = outfit.type ~= 0 and g_things.getThingType(outfit.type, ThingCategoryCreature)
    local box = thing and thing.getIdleBoundingBox and thing:getIdleBoundingBox(South)
    local art = box and math.max(box.width, box.height) or 0
    local side = 30
    if art > 0 then
        side = math.min(64, math.floor(64 * 30 / art))
        sprite:setCenterBoundingBox(true)
    elseif not thing or thing:getWidth() <= 1 and thing:getHeight() <= 1 then
        -- no box in the assets, or drawn as an item
        side = 64
    end
    sprite:setSize({ width = side, height = side })
    sprite:setCreatureSize(side)
end

local function addCreatureCell(parent, creature, x, y)
    local known = exploration.bestiary[creature.race]
    if known == nil then
        known = creature.known
    end
    local race = g_things.getRaceData(creature.race)
    local cell = g_ui.createWidget("MapCreatureCell", parent)
    cell:addAnchor(AnchorTop, "parent", AnchorTop)
    cell:addAnchor(AnchorLeft, "parent", AnchorLeft)
    cell:setMarginTop(y)
    cell:setMarginLeft(x)
    cell.race = creature.race
    local sprite = cell.Button.Sprite
    if race and race.raceId ~= 0 then
        local name = race.name:capitalizeWords()
        cell:setTooltip(name)
        cell.Button:setTooltip(name)
        fitCreature(sprite, race.outfit)
        sprite:setOutfit(race.outfit)
        sprite:getCreature():setShader(known and "" or "Outfit - cyclopedia-black")
    end
    cell.Button:setEnabled(known)
    -- a disabled widget shows no tooltip: the mouse goes to the cell
    cell.Button:setPhantom(not known)
    cell.Button.onClick = function()
        -- closes this tab, where the button lives
        addEvent(function()
            SelectWindow('bestiary', false)
            Cyclopedia.openBestiaryCreatureDetail(creature.race)
        end)
    end
end

-- "Common:", "Rare:" and "Varying:" of the selected subarea, or of each subarea that the selected passage leads to
refreshCreatures = function()
    if not UI or UI:isDestroyed() then
        return
    end
    local parent = UI.InformationBase.ScrollFrame.InternalBase.SubareaBase.Content.Creatures
    parent:destroyChildren()
    local y = 0
    local function addText(text, align)
        local label = g_ui.createWidget("MapCreatureText", parent)
        label:addAnchor(AnchorTop, "parent", AnchorTop)
        label:addAnchor(AnchorLeft, "parent", AnchorLeft)
        label:addAnchor(AnchorRight, "parent", AnchorRight)
        label:setMarginTop(y)
        label:setTextAlign(align)
        label:setText(text)
        y = y + 19
    end
    local function addSubarea(id)
        local groups = {}
        for _, creature in ipairs(exploration.creatures[id] or {}) do
            groups[creature.occurrence] = groups[creature.occurrence] or {}
            table.insert(groups[creature.occurrence], creature)
        end
        for occurrence, title in ipairs(OCCURRENCE_TITLES) do
            local group = groups[occurrence - 1]
            if group then
                addText(tr(title), AlignTopLeft)
                for index, creature in ipairs(group) do
                    addCreatureCell(parent, creature, (index - 1) % 4 * 34, y + math.floor((index - 1) / 4) * 34)
                end
                y = y + math.ceil(#group / 4) * 34 + 5
            end
        end
    end

    local passage = selectedPassage and exploration.passages[selectedPassage]
    if passage then
        for _, id in ipairs(passage.subareas) do
            local area = mapData and mapData.areas[id]
            addText(area and area.name or tostring(id), AlignTopCenter)
            addSubarea(id)
        end
    elseif selected then
        addSubarea(selected.id)
    end
    parent:setHeight(math.max(1, y - 5))
    parent:setVisible(y > 0)
end

-- the "Subarea" box of the selected subarea (CyclopediaMapDialog.qml areaAndSubAreaInfo) or passage (passageInfo)
-- "Donation Overview" of the official "Improved Respawn Rate" label: the areas with donations, the largest first
local function getDonationOverview(donations)
    local list = {}
    for id, donation in pairs(donations.areas) do
        local area = mapData and mapData.areas[id]
        if area and donation.donated > 0 then
            list[#list + 1] = { name = area.name, donated = donation.donated }
        end
    end
    if #list == 0 then
        return tr('No donations yet.')
    end
    table.sort(list, function(a, b)
        if a.donated ~= b.donated then
            return a.donated > b.donated
        end
        return a.name < b.name
    end)
    local lines = { tr('Donation Overview:') }
    for _, entry in ipairs(list) do
        lines[#lines + 1] = entry.name .. ': ' .. comma_value(entry.donated)
    end
    return table.concat(lines, '\n')
end

refreshSubareaBox = function()
    if not UI or UI:isDestroyed() or not (selected or selectedPassage) then
        return
    end
    local panel = UI.InformationBase.ScrollFrame.InternalBase.SubareaBase
    local base = panel.Content
    local subarea = selected
    if not subarea then
        for _, child in ipairs(base:getChildren()) do
            if child ~= base.Creatures then
                child:setVisible(false)
            end
        end
        fitSubareaBox(panel)
        return
    end
    local parent = subarea.parent
    base.AreaName:setVisible(true)
    base.SubareaName:setVisible(true)

    -- area progress: percent of the area, above 1 the area is not explorable
    local areaInfo = parent and exploration.areas[parent.id]
    local explorable = areaInfo ~= nil and areaInfo.percent <= 1
    base.AreaProgress:setVisible(explorable)
    if explorable then
        local percent = math.floor(areaInfo.percent * 100 + 0.5)
        setBar(base.AreaProgress, percent, percent .. '%')
    end

    -- donations: only with the data of the server (subtype 9)
    local donations = exploration.donations
    local donation = donations and parent and donations.areas[parent.id]
    local row = base.DonateRow
    base.RespawnLabel:setVisible(donation ~= nil)
    base.RespawnBar:setVisible(donation ~= nil)
    row:setVisible(donation ~= nil)
    base.RespawnLabel:setTooltip(donation and getDonationOverview(donations) or '')
    if donation then
        -- an area that is already improved takes no donation
        row.Amount:setEnabled(not donation.won)
        local amount = tonumber(row.Amount:getText()) or 0
        row.DonateButton:setEnabled(not donation.won and amount > 0 and totalGold() >= amount)
        if donation.won then
            setBar(base.RespawnBar, 100, comma_value(donation.donated))
            base.RespawnBar:setTooltip(tr('Improved respawn rate.'))
        else
            local threshold = donations.threshold
            setBar(base.RespawnBar, threshold > 0 and donation.donated * 100 / threshold or 0, comma_value(donation.donated))
            base.RespawnBar:setTooltip(tr('%s of %s gold donated -', comma_value(donation.donated), comma_value(threshold)) .. '\n' ..
                tr('Your game world needs to donate at least %s gold', comma_value(threshold)) .. '\n' ..
                tr('to be able to win the Improved Respawn Rate for this area.'))
        end
    end

    -- points of interest: nothing while the answer of the server is on its way
    local info = exploration.subareas[subarea.id]
    local complete, unlockable = exploration.complete[subarea.id], exploration.unlockable[subarea.id]
    base.PointsOfInterest:setVisible(complete or unlockable and info ~= nil)
    base.NotDiscoverable:setVisible(not complete and not unlockable)
    base.ResetPointsButton:setVisible(unlockable and not complete and exploration.exploring == subarea.id)
    if complete then
        setBar(base.PointsOfInterest, 100, tr('Complete'))
    elseif info then
        setBar(base.PointsOfInterest, info.total > 0 and #info.found * 100 / info.total or 0, #info.found .. ' / ' .. info.total)
    end
    fitSubareaBox(panel)
end

function Cyclopedia.onSubareaPointsClick()
    local subarea = selected
    if not subarea then
        return
    end
    confirm(tr('Do you really want to reset the points of interest for %s? All points of interest you have already discovered for this subarea will be deleted.',
        subarea.name), function()
        Cyclopedia.sendMapAction(MAP_ACTION_RESET_POINTS, subarea.id)
    end)
end

function Cyclopedia.onDonateClick()
    local subarea = selected
    local parent = subarea and subarea.parent
    if not parent then
        return
    end
    local row = UI.InformationBase.ScrollFrame.InternalBase.SubareaBase.Content.DonateRow
    local amount = tonumber(row.Amount:getText()) or 0
    if amount <= 0 then
        return
    end
    -- official order: %2 = amount, %1 = area
    confirm(tr('Do you really want to donate %s gold for %s?', comma_value(amount), parent.name),
        function()
            Cyclopedia.sendMapAction(MAP_ACTION_DONATE, parent.id, amount)
            row.Amount:setText('')
        end)
end

local function readPosition(msg)
    local x = msg:getU16()
    local y = msg:getU16()
    return { x = x, y = y, z = msg:getU8() }
end

local function readIds(msg, count)
    local list = {}
    for _ = 1, count do
        list[#list + 1] = msg:getU16()
    end
    return list
end

-- Reads one 0xDD after its subtype byte, in the order of 15.40 (client.exe 0x1406693f0). The decompiled reader
-- reads a position (u16 x, u16 y, u8 z) through a second reader in subtypes 2, 5 (per entry) and 6, which the
-- .txt does not list. Returns nil for a subtype it does not know (nothing is read).
function Cyclopedia.readMapData(subtype, msg)
    local data = { subtype = subtype }
    if subtype == 1 then
        data.areas = {}
        for _ = 1, msg:getU16() do
            -- the percent is divided by 100; above 1 the area cannot be explored
            local id = msg:getU16()
            local grade = msg:getU8()
            data.areas[#data.areas + 1] = { id = id, grade = grade, percent = msg:getU8() / 100 }
        end
        data.complete = readIds(msg, msg:getU16())   -- unlocked subareas
        data.unlockable = readIds(msg, msg:getU16()) -- subareas that can be discovered
    elseif subtype == 2 then
        data.pos = readPosition(msg)
        data.change = msg:getU8() -- RAID_CHANGE_ADD or RAID_CHANGE_REMOVE
    elseif subtype == 3 or subtype == 4 then
        data.id = msg:getU16()
        data.raids = msg:getU8() -- imminent raids of the area (3) or subarea (4)
    elseif subtype == 5 then
        data.id = msg:getU16()
        data.current = msg:getU8() ~= 0 -- it becomes the subarea being discovered
        data.total = msg:getU8()        -- points of interest of the subarea
        data.found = {}
        for _ = 1, msg:getU8() do
            local pos = readPosition(msg)
            if msg:getU8() == VIEWPOINT_REACHED then
                data.found[#data.found + 1] = pos
            end
        end
    elseif subtype == 6 then
        data.pos = readPosition(msg)
        data.subareas = readIds(msg, msg:getU8())
    elseif subtype == 7 then
        data.entries = {}
        for _ = 1, msg:getU8() do
            local entry = { id = msg:getU16(), creatures = {} }
            for _ = 1, msg:getU8() do
                -- occurrence: 0 common, 1 rare, 2 varying
                local race = msg:getU16()
                local known = msg:getU8() ~= 0
                entry.creatures[#entry.creatures + 1] = { race = race, known = known, occurrence = msg:getU8() }
            end
            data.entries[#data.entries + 1] = entry
        end
    elseif subtype == 8 then
        data.race = msg:getU16()
        data.known = msg:getU8() ~= 0
    elseif subtype == 9 then
        data.threshold = msg:getU64() -- gold for the Improved Respawn Rate
        data.areas = {}
        for _ = 1, msg:getU8() do
            local id = msg:getU16()
            local won = msg:getU8() ~= 0
            data.areas[#data.areas + 1] = { id = id, won = won, donated = msg:getU64() }
        end
    elseif subtype == 10 then
        data.id = msg:getU16() -- area of the character
    elseif subtype == 11 then
        data.speed = msg:getU16() -- speed bonus of the discovered areas
    else
        return nil
    end
    return data
end

local function positionKey(pos)
    return pos.x .. ':' .. pos.y .. ':' .. pos.z
end

function Cyclopedia.applyMapData(data)
    local s = data.subtype
    if s == 1 then
        exploration.hasDiscovery = true
        exploration.areas, exploration.complete, exploration.unlockable = {}, {}, {}
        for _, area in ipairs(data.areas) do
            exploration.areas[area.id] = { grade = area.grade, percent = area.percent }
        end
        for _, id in ipairs(data.complete) do
            exploration.complete[id] = true
        end
        for _, id in ipairs(data.unlockable) do
            exploration.unlockable[id] = true
        end
    elseif s == 2 then
        exploration.activeRaids[positionKey(data.pos)] = data.change ~= RAID_REMOVE and data.pos or nil
    elseif s == 3 then
        exploration.imminentAreas[data.id] = data.raids
    elseif s == 4 then
        exploration.imminentSubareas[data.id] = data.raids
    elseif s == 5 then
        exploration.subareas[data.id] = { total = data.total, found = data.found }
        if data.current then
            exploration.exploring = data.id
        end
    elseif s == 6 then
        exploration.passages[positionKey(data.pos)] = { pos = data.pos, subareas = data.subareas }
    elseif s == 7 then
        for _, entry in ipairs(data.entries) do
            exploration.creatures[entry.id] = entry.creatures
            for _, creature in ipairs(entry.creatures) do
                exploration.bestiary[creature.race] = creature.known
            end
        end
    elseif s == 8 then
        exploration.bestiary[data.race] = data.known
    elseif s == 9 then
        local donations = { threshold = data.threshold, areas = {} }
        for _, area in ipairs(data.areas) do
            donations.areas[area.id] = { won = area.won, donated = area.donated }
        end
        exploration.donations = donations
    elseif s == 10 then
        exploration.currentArea = data.id
    elseif s == 11 then
        exploration.speedBonus = data.speed
    end

    if UI and not UI:isDestroyed() and UI.MapBase then
        if s == 10 then
            refreshAreaNames()
        elseif s == 11 then
            refreshSpeedBonus()
        else
            if s >= 6 and s <= 8 then
                refreshCreatures()
            end
            refreshSubareaBox()
            refreshAssetWidgets()
        end
    end
end

function Cyclopedia.getMapExploration()
    return exploration
end

-- 0xDD: subtype 0 goes back to the C++ reader (minimap marker); an unknown subtype too (it raises the error there)
function Cyclopedia.onMapDataPacket(protocol, msg)
    local subtype = msg:getU8()
    if subtype == 0 then
        return false
    end
    local data = Cyclopedia.readMapData(subtype, msg)
    if not data then
        return false
    end
    Cyclopedia.applyMapData(data)
    return true
end

-- ASSUMED(15.40): the first list has the houses of the character and the second the auctioned ones; the client only
-- gives the layout and the three states
function Cyclopedia.onHousesInfoPacket(protocol, msg)
    -- numbers of the refusals of a bid (client.exe 1403eedf0). ASSUMED(15.40): the bytes come in the order of that
    -- structure: date, then houses of the account on this world, houses and guildhalls, then the three limits
    Cyclopedia.houseLimits = {
        excludedUntil = msg:getU32(),
        ownedWorld = msg:getU8(), ownedHouses = msg:getU8(), ownedGuildhalls = msg:getU8(),
        maxWorld = msg:getU8(), maxHouses = msg:getU8(), maxGuildhalls = msg:getU8()
    }
    local own = {}
    for _ = 1, msg:getU8() do
        own[#own + 1] = msg:getU32()
    end
    houseStates = {}
    for _ = 1, msg:getU16() do
        houseStates[msg:getU32()] = HOUSE_AUCTIONED
    end
    for _, id in ipairs(own) do
        houseStates[id] = HOUSE_OWNED
    end
    refreshAssetWidgets()
    return true
end

function Cyclopedia.registerMapPackets()
    ProtocolGame.unregisterOpcode(OPCODE_HOUSES_INFO)
    ProtocolGame.registerOpcode(OPCODE_HOUSES_INFO, Cyclopedia.onHousesInfoPacket)
    ProtocolGame.unregisterOpcode(OPCODE_MAP_DATA)
    ProtocolGame.registerOpcode(OPCODE_MAP_DATA, Cyclopedia.onMapDataPacket)
end

function Cyclopedia.unregisterMapPackets()
    ProtocolGame.unregisterOpcode(OPCODE_MAP_DATA)
    ProtocolGame.unregisterOpcode(OPCODE_HOUSES_INFO)
end

Cyclopedia.resetMapExploration = resetExploration

-- the data arrives at any time (login, walking), with the tab closed too
Cyclopedia.registerMapPackets()
local gameEvents = {
    onGameStart = resetExploration,
    onGameEnd = function()
        resetExploration()
        houseStates = {} -- only here: the list of the houses comes with the login
    end
}
connect(g_game, gameEvents)

function Cyclopedia.terminateMap()
    disconnect(g_game, gameEvents)
    Cyclopedia.unregisterMapPackets()
end
