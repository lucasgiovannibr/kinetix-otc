-- @docclass
UICalendar = extends(UIWidget, 'UICalendar')

function UICalendar.create(title, okCallback, cancelCallback)
    local calendar = UICalendar.internalCreate()
    return calendar
end

function UICalendar:onSetup()
    self:setOn(self:isEnabled())
    for _, children in ipairs(self:getChildren()) do
        if self.disableLeftBright ~= nil then
            children.disableLeftBright = self.disableLeftBright
        end
        if self.weekName ~= nil then
            children.weekName = self.weekName
        end
        if self.dayOfTheWeek ~= nil then
            children.dayOfTheWeek = self.dayOfTheWeek
        end
        if self:getParent() and self:getParent().dayOfTheWeek ~= nil then
            self.dayOfTheWeek = self:getParent().dayOfTheWeek
        end
        if self:getParent() and self:getParent().disableLeftBright ~= nil then
            self.disableLeftBright = self:getParent().disableLeftBright
        end
        if self:getParent() and self:getParent().weekName ~= nil then
            self.weekName = self:getParent().weekName
        end
        if children:getId() == "week" and children.weekName ~= nil then
            children:setText(children.weekName)
        elseif children:getId() == "brightColumn" then
            children:setOn(not(self.disableLeftBright))
        elseif children:getId() == "dayAndSeason" then
            for _, innerChildren in ipairs(children:getChildren()) do
                if innerChildren:getId() == "day" then
                    if self.dayOfTheWeek ~= nil then
                        innerChildren:setOn(true)
                        innerChildren:setWidth(string.len(innerChildren:getText()) * 10)
                    else
                        innerChildren:setOn(false)
                    end
                end
            end
        else
            children:setOn(self:isEnabled())
        end
    end
end

function UICalendar:addScheduleEvent(event, active, onClick)
    local content = self:getChildById('content')
    if not content then
        return
    end

    if #(content:getChildren()) == 4 then
        return
    end

    local widget = g_ui.createWidget('CalendarEvent', content)
    if onClick then
        connect(widget, {
            onClick = function()
                onClick()
            end
        })
    end
    if event.season then
        widget:getParent():getParent():recursiveGetChildById('dayAndSeason'):setOn(true)
        widget:getParent():getParent():recursiveGetChildById('season'):setOn(true)
    end
    -- in the login panel the first event sits right below the column header
    if onClick then
        widget:setMarginTop(#(content:getChildren()) == 1 and 0 or 1)
    end
    if active then
        widget:setBackgroundColor(event.active)
    else
        widget:setBackgroundColor(event.inactive)
    end
    if #(content:getChildren()) == 1 then
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
    else
        widget:addAnchor(AnchorTop, 'prev', AnchorBottom)
    end
    local special = {}
    table.insert(special, {header = (event.name .. ":"), info = event.description})
    widget:setSpecialToolTip(special)

    widget.text = widget:getChildById('text')
    local eventText = event.name
    -- only the clickable columns of the login panel leave out the first/last day mark
    if not onClick and (event.firstDay or event.lastDay) then
        eventText = "* " .. eventText
    end
    if onClick then
        widget.text:setFont('Verdana Bold-11px-13line')
        widget.text:setColor('#c0c0c0')
        widget.text:setTextOffset({ x = 2, y = 0 })
    end
    widget.text:setText(eventText)
    -- cut by the real width, not by the number of letters
    local limit = onClick and 105 or 101
    local length = #eventText
    while length > 1 and widget.text:getTextSize().width > limit do
        length = length - 1
        widget.text:setText(eventText:sub(1, length) .. "...")
    end
    if active then
        widget.text:setOpacity(1.0)
    else
        widget.text:setOpacity(onClick and 0.7 or 0.75)
    end
end

function UICalendar:clearEvents()
    local content = self:getChildById('content')
    if not content then
        return
    end

    content:destroyChildren()
    self:recursiveGetChildById('season'):setOn(false)
    self:recursiveGetChildById('dayAndSeason'):setOn(false)
end