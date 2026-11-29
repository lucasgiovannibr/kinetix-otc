UIDragIcon = {}
local uiIcon = nil
-- measured on the original: the dragged item is drawn below and right of the cursor
local OFFSET = 12

local function follow(mousePos)
    uiIcon:setPosition({ x = mousePos.x + OFFSET, y = mousePos.y + OFFSET })
end

function UIDragIcon:display(item)
    if modules.client_options.getOption('showDragIcon') then
        if uiIcon == nil then
            uiIcon = g_ui.createWidget('UIDragIcon', rootWidget)
            uiIcon:setVirtual(true)
            uiIcon:setShowCount(false)
        end
        
        uiIcon:setItem(item)
        follow(g_window.getMousePosition())
        uiIcon:show()
        
        connect(rootWidget, { onMouseMove = onMouseMove })
    end
end

function UIDragIcon:hide()
    if uiIcon ~= nil then
        uiIcon:hide()
        disconnect(rootWidget, { onMouseMove = onMouseMove })
    end
end

function UIDragIcon:destroy()
    if uiIcon ~= nil then
        disconnect(rootWidget, { onMouseMove = onMouseMove })
        uiIcon:destroy()
        uiIcon = nil
    end
end

function onMouseMove(self, mousePos, mouseMoved)
    if uiIcon ~= nil then
        follow(mousePos)
    end
end