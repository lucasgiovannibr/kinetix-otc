-- @docclass
-- TibiaSpellListRow (data/styles/components/spelllistrow.otui): one spell of a spell list, as the delegate of the
-- official SpellList.qml (Spell List, Magical Archive, Assign Spell).
UISpellListRow = extends(UIWidget, 'UISpellListRow')

-- TextFieldTextSelected / TextFieldText of the official style
UISpellListRow.SELECTED = '#F4F4F4'
UISpellListRow.NORMAL = '#C0C0C0'

function UISpellListRow.create()
    local row = UISpellListRow.internalCreate()
    row.spellName = ''
    row.formula = ''
    return row
end

function UISpellListRow:setSpell(name, formula, iconFile, iconClip)
    self.spellName = tostring(name or '')
    self.formula = tostring(formula or '')
    if iconFile then
        self.icon:setImageSource(iconFile)
    end
    if iconClip then
        self.icon:setImageClip(iconClip)
    end
    self:elideTexts()
end

function UISpellListRow:getSpellName()
    return self.spellName
end

function UISpellListRow:elideTexts()
    elideLabelText(self.name, self.spellName)
    elideLabelText(self.words, self.formula)
end

-- official castPossible: the dither pattern over the icon when the spell cannot be cast
function UISpellListRow:setCastPossible(possible)
    self.icon.gray:setVisible(not possible)
end

function UISpellListRow:onFocusChange(focused)
    local color = focused and UISpellListRow.SELECTED or UISpellListRow.NORMAL
    self.name:setColor(color)
    self.words:setColor(color)
    if focused then
        signalcall(self.onSelect, self)
    end
end

-- the next or previous visible row of the list
function UISpellListRow:sibling(step)
    local parent = self:getParent()
    if not parent then
        return nil
    end
    local index = parent:getChildIndex(self) + step
    local count = parent:getChildCount()
    while index >= 1 and index <= count do
        local child = parent:getChildByIndex(index)
        if child:isExplicitlyVisible() then
            return child
        end
        index = index + step
    end
    return nil
end

-- up and down change the row (left and right are ignored, as in the official)
function UISpellListRow:onKeyPress(keyCode, keyboardModifiers)
    if keyboardModifiers ~= KeyboardNoModifier then
        return false
    end
    local step = keyCode == KeyUp and -1 or keyCode == KeyDown and 1 or 0
    if step == 0 then
        return false
    end
    local row = self:sibling(step)
    if row then
        row:focus()
        local parent = self:getParent()
        if parent and parent.ensureChildVisible then
            parent:ensureChildVisible(row)
        end
    end
    return true
end

function UISpellListRow:onGeometryChange()
    if self.spellName ~= '' then
        self:elideTexts()
    end
end
