-- Tutorial overlays, 15.40 QML: TutorialOverlayTemplate (blinking green frame around a widget plus a green hint box
-- in one of 12 places), TutorialOverlayMouseFilterTemplate (transparent area that swallows the mouse),
-- TutorialMouseCursor (tutorial-mouse-hint-icons + outlined text, hotspot -10,-9) and
-- TutorialOverlayMouseTrailAnimation ("draganddrop" and "multiuse" loops of TutorialMouseCursorAnimation).
-- In the official client these come from game actions of the offline tutorial session (TGameActionAddGUITutorialMarker,
-- TGameActionAddHintAtTutorialMarker, TGameActionAddMouseTrailHintAtTutorialMarker, TGameActionRemoveAllTutorialMarkers);
-- here they are an API that finds the target by widget id, without touching the module that owns the widget.

local ICONS = "/images/game/tutorial/tutorial-mouse-hint-icons"
local ICON_SIZE = 40
local HOTSPOT_X, HOTSPOT_Y = -10, -9
local FADE_MS = 500        -- mouseFadeDuration
local MOVE_MS = 1000       -- movementDuration
local CLICK_PAUSE_MS = 500 -- mouseClickPause
local TICK_MS = 16
local HINT_OFFSET = 15        -- tutorialTextHintStandardOffset
local HINT_OFFSET_MARKER = 25 -- tutorialTextHintWithMarkerVisibleOffset
local HINT_PADDING = 7        -- lenshelpContentMargin (corner radius 5 + border 2)

-- TutorialMouseCursor.CursorType: index of the picture in tutorial-mouse-hint-icons
TutorialCursorType = {
    NoButton = 2,
    LeftButton = 3,
    TargetNoButton = 0,
    TargetLeftButton = 1
}

-- TibiaEnums texts of the cursor (client.en.qm tutorial_mouse_cursor_*)
TutorialCursorText = {
    Click = "Click",
    Drag = "Drag",
    Drop = "Drop",
    FirstClick = "1st Click",
    SecondClick = "2nd Click"
}

local overlays = {}

-- --------------------------------------------------------------------- target lookup

function TutorialController.findTarget(target)
    if type(target) == "userdata" then
        return (not target:isDestroyed()) and target or nil
    end
    if type(target) == "string" then
        return g_ui.getRootWidget():recursiveGetChildById(target)
    end
    return nil
end

-- --------------------------------------------------------------------- mouse cursor

function TutorialController.createMouseCursor(parent)
    local cursor = g_ui.createWidget("TutorialMouseCursor", parent)
    cursor:setImageSource(ICONS)
    TutorialController.setCursorType(cursor, TutorialCursorType.NoButton)
    return cursor
end

function TutorialController.setCursorType(cursor, cursorType)
    cursor.cursorType = cursorType
    cursor:setImageClip({ x = cursorType * ICON_SIZE, y = 0, width = ICON_SIZE, height = ICON_SIZE })
end

-- the hotspot of the picture sits on the point
function TutorialController.placeCursor(cursor, point)
    cursor.point = { x = point.x, y = point.y }
    cursor:setMarginLeft(math.floor(point.x + HOTSPOT_X))
    cursor:setMarginTop(math.floor(point.y + HOTSPOT_Y))
end

function TutorialController.setCursorText(cursor, text)
    cursor.text = text or ""
    local label = cursor:getChildById("cursorText")
    if label then
        label:setText(text and tr(text) or "")
    end
end

-- Sequence of steps, like the SequentialAnimation built by TutorialMouseCursorAnimation:
--   { "init", point, opacity, cursorType, text } { "fadeIn" } { "fadeOut" } { "press", text } { "release" }
--   { "text", text } { "pause", ms } { "move", point } { "call", fn }
-- loops when loop is true; onFinished runs at the end of each round.
function TutorialController.runCursorAnimation(cursor, steps, loop, onFinished)
    local anim = { cursor = cursor, steps = steps, loop = loop, onFinished = onFinished, index = 0 }
    local current, started, from

    local function startStep()
        anim.index = anim.index + 1
        if anim.index > #steps then
            if onFinished then
                onFinished()
            end
            if not loop or anim.stopped then
                TutorialController.stopCursorAnimation(anim)
                return false
            end
            anim.index = 1
        end
        current = steps[anim.index]
        started = g_clock.millis()
        local op = current[1]
        if op == "init" then
            TutorialController.placeCursor(cursor, current[2])
            cursor:setOpacity(current[3] or 0)
            TutorialController.setCursorType(cursor, current[4] or TutorialCursorType.NoButton)
            TutorialController.setCursorText(cursor, current[5])
            cursor:show()
        elseif op == "press" then
            TutorialController.setCursorType(cursor, TutorialCursorType.LeftButton)
            TutorialController.setCursorText(cursor, current[2])
        elseif op == "release" then
            TutorialController.setCursorType(cursor, TutorialCursorType.NoButton)
        elseif op == "text" then
            TutorialController.setCursorText(cursor, current[2])
        elseif op == "call" then
            current[2]()
        elseif op == "move" then
            from = { x = cursor.point.x, y = cursor.point.y }
        end
        return true
    end

    local function tick()
        if cursor:isDestroyed() then
            TutorialController.stopCursorAnimation(anim)
            return
        end
        local guard = 0
        while guard < 32 do
            guard = guard + 1
            local op = current and current[1]
            local elapsed = g_clock.millis() - (started or 0)
            if op == "fadeIn" then
                cursor:setOpacity(math.min(1, elapsed / FADE_MS))
                if elapsed < FADE_MS then return end
            elseif op == "fadeOut" then
                cursor:setOpacity(math.max(0, 1 - elapsed / FADE_MS))
                if elapsed < FADE_MS then return end
            elseif op == "pause" then
                if elapsed < (current[2] or CLICK_PAUSE_MS) then return end
            elseif op == "move" then
                local t = math.min(1, elapsed / MOVE_MS)
                local to = current[2]
                TutorialController.placeCursor(cursor, { x = from.x + (to.x - from.x) * t, y = from.y + (to.y - from.y) * t })
                if t < 1 then return end
            end
            if not startStep() then
                return
            end
        end
    end

    startStep()
    anim.event = cycleEvent(tick, TICK_MS)
    return anim
end

function TutorialController.stopCursorAnimation(anim)
    if anim and anim.event then
        removeEvent(anim.event)
        anim.event = nil
    end
end

-- the two loops of TutorialOverlayMouseTrailAnimation
function TutorialController.mouseTrailSteps(animationType, source, destination)
    if animationType == "draganddrop" then
        return {
            { "init", source, 0, TutorialCursorType.NoButton, "" },
            { "fadeIn" },
            { "press", TutorialCursorText.Drag },
            { "pause", CLICK_PAUSE_MS },
            { "move", destination },
            { "pause", CLICK_PAUSE_MS },
            { "text", TutorialCursorText.Drop },
            { "pause", CLICK_PAUSE_MS },
            { "release" },
            { "pause", CLICK_PAUSE_MS },
            { "fadeOut" },
            { "pause", 1000 }
        }
    elseif animationType == "multiuse" then
        return {
            { "init", source, 0, TutorialCursorType.NoButton, "" },
            { "fadeIn" },
            { "press", TutorialCursorText.FirstClick },
            { "pause", CLICK_PAUSE_MS },
            { "release" },
            { "pause", CLICK_PAUSE_MS },
            { "fadeOut" },
            { "move", destination },
            { "fadeIn" },
            { "press", TutorialCursorText.SecondClick },
            { "pause", CLICK_PAUSE_MS },
            { "release" },
            { "pause", CLICK_PAUSE_MS },
            { "fadeOut" },
            { "release" },
            { "pause", 1000 }
        }
    end
    return nil
end

-- --------------------------------------------------------------------- hint box at a marker

-- where the box goes, relative to the marked rect (the 12 states of TutorialOverlayTemplate)
function TutorialController.hintBoxPosition(rect, boxSize, anchor, offset)
    local x, y
    local cx = rect.x + (rect.width - boxSize.width) / 2
    local cy = rect.y + (rect.height - boxSize.height) / 2
    if anchor == "topLeft" then x, y = rect.x, rect.y - offset - boxSize.height
    elseif anchor == "topRight" then x, y = rect.x + rect.width - boxSize.width, rect.y - offset - boxSize.height
    elseif anchor == "bottomLeft" then x, y = rect.x, rect.y + rect.height + offset
    elseif anchor == "bottomCenter" then x, y = cx, rect.y + rect.height + offset
    elseif anchor == "bottomRight" then x, y = rect.x + rect.width - boxSize.width, rect.y + rect.height + offset
    elseif anchor == "leftBottom" then x, y = rect.x - offset - boxSize.width, rect.y + rect.height - boxSize.height
    elseif anchor == "leftCenter" then x, y = rect.x - offset - boxSize.width, cy
    elseif anchor == "leftTop" then x, y = rect.x - offset - boxSize.width, rect.y
    elseif anchor == "rightBottom" then x, y = rect.x + rect.width + offset, rect.y + rect.height - boxSize.height
    elseif anchor == "rightCenter" then x, y = rect.x + rect.width + offset, cy
    elseif anchor == "rightTop" then x, y = rect.x + rect.width + offset, rect.y
    elseif anchor == "center" then x, y = cx, cy
    else -- topCenter (default state)
        x, y = cx, rect.y - offset - boxSize.height
    end
    return { x = math.floor(x), y = math.floor(y) }
end

local function sizeHintBox(box)
    local caption = box:getChildById("caption")
    local text = box:getChildById("text")
    local width = math.max(caption:getTextSize().width, 1)
    text:setWidth(math.max(width, 200))
    text:resizeToText()
    local contentWidth = math.max(width, text:getWidth())
    local height = caption:getTextSize().height
    if text:getText() ~= "" then
        height = height + 5 + text:getHeight()
    end
    box:setSize({ width = contentWidth + 2 * HINT_PADDING, height = height + 2 * HINT_PADDING })
end

function TutorialController.fillHintBox(box, caption, text)
    box:getChildById("caption"):setText(caption and tr(caption) or "")
    box:getChildById("text"):setText(text and TutorialController.plainText(tr(text)) or "")
    sizeHintBox(box)
end

-- Adds the blinking frame (and, with caption or text, the green box) around a widget.
--   target: widget or widget id; options: { caption, text, anchor = "topCenter", showBorder = true, blockInput }
function TutorialController:addTutorialMarker(target, options)
    options = options or {}
    local widget = TutorialController.findTarget(target)
    if not widget then
        g_logger.warning("[game_tutorial] tutorial marker target not found: " .. tostring(target))
        return nil
    end
    local root = g_ui.getRootWidget()
    local overlay = { target = widget }
    if options.showBorder ~= false then
        overlay.marker = g_ui.createWidget("TibiaTutorialMarker", root)
        overlay.marker:setTarget(widget)
    end
    if (options.caption and options.caption ~= "") or (options.text and options.text ~= "") then
        local box = g_ui.createWidget("TutorialHintBox", root)
        TutorialController.fillHintBox(box, options.caption, options.text)
        local offset = options.showBorder ~= false and HINT_OFFSET_MARKER or HINT_OFFSET
        box:setPosition(TutorialController.hintBoxPosition(widget:getRect(), box:getSize(), options.anchor, offset))
        box:raise()
        overlay.box = box
    end
    if options.blockInput then
        overlay.filters = TutorialController.addMouseFilter(widget)
    end
    overlays[#overlays + 1] = overlay
    return overlay
end

-- TutorialOverlayMouseFilterTemplate: four transparent areas around the target swallow every mouse event, so only the
-- marked widget can be used
function TutorialController.addMouseFilter(target)
    local root = g_ui.getRootWidget()
    local rect = target:getRect()
    local rootRect = root:getRect()
    local parts = {
        { x = 0, y = 0, width = rootRect.width, height = rect.y },
        { x = 0, y = rect.y + rect.height, width = rootRect.width, height = rootRect.height - rect.y - rect.height },
        { x = 0, y = rect.y, width = rect.x, height = rect.height },
        { x = rect.x + rect.width, y = rect.y, width = rootRect.width - rect.x - rect.width, height = rect.height }
    }
    local filters = {}
    for _, part in ipairs(parts) do
        if part.width > 0 and part.height > 0 then
            local filter = g_ui.createWidget("TutorialMouseFilter", root)
            filter:setRect(part)
            filter.onMousePress = function() return true end
            filter.onMouseRelease = function() return true end
            filter.onMouseWheel = function() return true end
            filter:raise()
            filters[#filters + 1] = filter
        end
    end
    return filters
end

-- mouse trail from one widget (or point) to another, looping until the markers are removed
function TutorialController:addMouseTrailHint(source, destination, animationType)
    local function center(value)
        local widget = TutorialController.findTarget(value)
        if widget then
            local rect = widget:getRect()
            return { x = rect.x + rect.width / 2, y = rect.y + rect.height / 2 }
        end
        return value
    end
    local from, to = center(source), center(destination)
    if type(from) ~= "table" or type(to) ~= "table" then
        return nil
    end
    local steps = TutorialController.mouseTrailSteps(animationType, from, to)
    if not steps then
        return nil
    end
    local cursor = TutorialController.createMouseCursor(g_ui.getRootWidget())
    cursor:raise()
    local overlay = { cursor = cursor }
    overlay.animation = TutorialController.runCursorAnimation(cursor, steps, true)
    overlays[#overlays + 1] = overlay
    return overlay
end

function TutorialController:removeTutorialMarker(overlay)
    if not overlay then
        return
    end
    TutorialController.stopCursorAnimation(overlay.animation)
    for _, key in ipairs({ "marker", "box", "cursor" }) do
        local widget = overlay[key]
        if widget and not widget:isDestroyed() then
            widget:destroy()
        end
        overlay[key] = nil
    end
    for _, filter in ipairs(overlay.filters or {}) do
        if not filter:isDestroyed() then
            filter:destroy()
        end
    end
    overlay.filters = nil
    for i, value in ipairs(overlays) do
        if value == overlay then
            table.remove(overlays, i)
            break
        end
    end
end

function TutorialController:removeAllTutorialMarkers()
    while #overlays > 0 do
        self:removeTutorialMarker(overlays[1])
    end
end

function TutorialController:getTutorialMarkers()
    return overlays
end

-- the official texts are rich text: line breaks and paragraphs become new lines, the other tags go away
function TutorialController.plainText(text)
    text = text:gsub("<br%s*/?>", "\n"):gsub("</p>%s*<p>", "\n\n"):gsub("<[^>]+>", ""):gsub("&nbsp;", " ")
    return text
end
