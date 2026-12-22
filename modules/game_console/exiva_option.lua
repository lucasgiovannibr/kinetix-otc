-- LuaFormatter off
local ExivaData = {
  allowAllExiva        = false,
  allowGuildMember     = false,
  allowPartyMember     = false,
  allowVipList         = false,
  allowCharacterWhiteList = false,
  allowGuildWhiteList  = false,
  characterWhiteList   = {}, -- last list received from the server
  addCharacter         = {}, -- diff sent by the last Apply
  removeCharacter      = {},
  guildWhiteList       = {},
  addGuild             = {},
  removeGuild          = {}
}
-- LuaFormatter on

local W = {}
local radioAllowType = nil

-- ExivaOptionsDialog.qml: the group under the radios is enabled only with "Allow only groups selected below" (l.106),
-- and each whitelist box only while its own option is checked (l.175, l.210)
local function updateEnabled()
    if not radioAllowType or not W.allowOnly then
        return
    end
    local enabled = radioAllowType:getSelectedWidget() == W.allowOnly
    local groupWidgets = {W.guild, W.party, W.vip, W.charBox, W.guildBox, W.charLabel, W.guildLabel, W.note}
    for _, w in ipairs(groupWidgets) do
        w:setEnabled(enabled)
    end
    W.charText:setEnabled(enabled and W.charBox:isChecked())
    W.guildText:setEnabled(enabled and W.guildBox:isChecked())
end

local function syncUI()
    if not consoleController.ui or not radioAllowType or not W.allowOnly then
        return
    end
    radioAllowType:selectWidget(ExivaData.allowAllExiva and W.allowAll or W.allowOnly)
    W.guild:setChecked(ExivaData.allowGuildMember)
    W.party:setChecked(ExivaData.allowPartyMember)
    W.vip:setChecked(ExivaData.allowVipList)
    W.charBox:setChecked(ExivaData.allowCharacterWhiteList)
    W.guildBox:setChecked(ExivaData.allowGuildWhiteList)
    W.charText:setText(table.concat(ExivaData.characterWhiteList, "\n"))
    W.guildText:setText(table.concat(ExivaData.guildWhiteList, "\n"))
    updateEnabled()
end

local function onAllowTypeChange()
    updateEnabled()
end

-- Names are case-insensitive in Tibia: compare them in lower case.
local function nameKey(name)
    return name:lower()
end

-- Every name of `list` that is not in `other` (by key), keeping the order of `list`.
local function missingFrom(list, other)
    local lookup = {}
    for _, v in ipairs(other) do
        lookup[nameKey(v)] = true
    end
    local result = {}
    for _, v in ipairs(list) do
        if not lookup[nameKey(v)] then
            result[#result + 1] = v
        end
    end
    return result
end

-- (current U added) - removed: 0xCA brings the whole list at login and only the changes after each Apply.
-- The official client keeps both lists and applies the added/removed blocks to them (client.exe, TExivaOptionsStorage).
local function mergeWhiteList(current, added, removed)
    local removedLookup = {}
    for _, v in ipairs(removed or {}) do
        removedLookup[nameKey(v)] = true
    end
    local result, seen = {}, {}
    local function push(v)
        local key = nameKey(v)
        if not seen[key] and not removedLookup[key] then
            seen[key] = true
            result[#result + 1] = v
        end
    end
    for _, v in ipairs(current or {}) do
        push(v)
    end
    for _, v in ipairs(added or {}) do
        push(v)
    end
    return result
end

-- ExivaOptionsDialog.qml l.178/l.213: each box holds at most 2200 characters (the whole 0xCA must fit in one message)
EXIVA_WHITELIST_MAX_LENGTH = 2200

-- Lines of the text box and the diff against the last list received from the server.
local function parseWhiteList(text, oldList)
    if #text > EXIVA_WHITELIST_MAX_LENGTH then
        return nil, nil, true
    end
    local newList = {}
    for line in text:gmatch("[^\r\n]+") do
        newList[#newList + 1] = line
    end
    -- the two boxes are sets of lines and the packet carries what each one gained and lost (client.exe 1403d3c00, 1402e0830)
    return missingFrom(newList, oldList), missingFrom(oldList, newList), false
end

local function collectData()
    local addedChars, removedChars, errChars = parseWhiteList(W.charText:getText(), ExivaData.characterWhiteList)
    if errChars then
        return false, "Character whitelist exceeds the maximum allowed 2200 characters."
    end

    local addedGuilds, removedGuilds, errGuilds = parseWhiteList(W.guildText:getText(), ExivaData.guildWhiteList)
    if errGuilds then
        return false, "Guild whitelist exceeds the maximum allowed 2200 characters."
    end

    -- the lists themselves change only when the server answers with 0xCA (it drops unknown names)
    ExivaData.addCharacter = addedChars
    ExivaData.removeCharacter = removedChars
    ExivaData.addGuild = addedGuilds
    ExivaData.removeGuild = removedGuilds
    ExivaData.allowGuildMember = W.guild:isChecked()
    ExivaData.allowPartyMember = W.party:isChecked()
    ExivaData.allowVipList = W.vip:isChecked()
    ExivaData.allowCharacterWhiteList = W.charBox:isChecked()
    ExivaData.allowGuildWhiteList = W.guildBox:isChecked()
    local sel = radioAllowType:getSelectedWidget()
    ExivaData.allowAllExiva = sel == W.allowAll
    return true
end

local function sendExiva()
    g_game.sendExivaOptions(ExivaData.allowAllExiva, ExivaData.allowGuildMember, ExivaData.allowPartyMember,
        ExivaData.allowVipList, ExivaData.allowCharacterWhiteList, ExivaData.allowGuildWhiteList,
        ExivaData.addCharacter, ExivaData.removeCharacter, ExivaData.addGuild, ExivaData.removeGuild)
end

-- Exiva Options exist only on Optional PvP worlds: elsewhere the button and the shortcuts show
-- exivaoptions_only_optional_pvp_caption / _text (client.en.qm 15.40)
function showExivaOptionsNotAvailable()
    displayInfoBox(tr('Exiva Options Not Available'), tr('Exiva Options are only available on Optional PvP game worlds.'))
end

-- the chat button and "Dialogs: Open Exiva Options" (ShowExivaOptions)
function requestExivaOptions()
    if not g_game.isOnline() then
        return
    end
    if not g_game.canExivaOptions() then
        showExivaOptionsNotAvailable()
        return
    end
    consoleController:openWindow()
end

function isOnExivaWhitelist(name)
    if not name or name == "" then
        return false
    end
    local key = nameKey(name)
    for _, v in ipairs(ExivaData.characterWhiteList) do
        if nameKey(v) == key then
            return true
        end
    end
    return false
end

-- one-name changes from the VIP menu (context_add/remove_vip_to/from_exiva_whitelist): the same 0xCA the
-- dialog sends, with the current flags and only this name in the added or removed block
local function sendWhiteListChange(added, removed)
    ExivaData.addCharacter, ExivaData.removeCharacter = added, removed
    ExivaData.addGuild, ExivaData.removeGuild = {}, {}
    sendExiva()
    ExivaData.addCharacter, ExivaData.removeCharacter = {}, {}
end

function addToExivaWhitelist(name)
    if not g_game.canExivaOptions() or not name or name == "" or isOnExivaWhitelist(name) then
        return false
    end
    sendWhiteListChange({ name }, {})
    return true
end

function removeFromExivaWhitelist(name)
    if not g_game.canExivaOptions() or not isOnExivaWhitelist(name) then
        return false
    end
    sendWhiteListChange({}, { name })
    return true
end

-- "Misc.: Allow/disallow all characters to Exiva me" (ToggleExiaAllowAll)
function toggleExivaAllowAll()
    if not g_game.isOnline() then
        return false
    end
    if not g_game.canExivaOptions() then
        showExivaOptionsNotAvailable()
        return false
    end
    ExivaData.allowAllExiva = not ExivaData.allowAllExiva
    sendWhiteListChange({}, {})
    if consoleController.ui then
        syncUI()
    end
    local text = ExivaData.allowAllExiva and
        tr('You are now allowing all characters to use the spell Exiva on your character.') or
        tr('You no longer allow all characters to use the spell Exiva on your character.')
    -- ASSUMED(15.40): shown as a game message (screen and Server Log)
    if modules.game_textmessage then
        modules.game_textmessage.displayGameMessage(text)
    end
    return true
end

function isExivaAllowAll()
    return ExivaData.allowAllExiva
end

-- exivaoptions_* (client.en.qm 15.40): the HTML holds the English texts, written here in the chosen language
local function translateWindow(controller)
    local texts = {
        allowAllCheckBox = tr('Allow all characters to use Exiva on me'),
        allowOnlyCheckBox = tr('Allow only groups selected below to use Exiva on me'),
        membersOfGuildCheckBox = tr('Members of my guild'),
        membersOfPartyCheckBox = tr('Members of my party'),
        allVipCheckBox = tr('All characters on my VIP list'),
        charWhiteListCheckBox = tr('All characters on the Exiva Character Whitelist below'),
        charWhiteListLabel = tr('Exiva Character Whitelist: Enter one name per line.'),
        guildWhiteListCheckBox = tr('All members of guilds on the Exiva Guild Whitelist below'),
        guildWhiteListLabel = tr('Exiva Guild Whitelist: Enter one name per line.'),
        noteLabel = tr('Note! During a guild war, all members of the participating\nguilds can use Exiva on each other.'),
        btnOk = tr('Ok'),
        btnApply = tr('Apply'),
        btnClose = tr('Close'),
    }
    for id, text in pairs(texts) do
        local widget = controller:findWidget('#' .. id)
        -- a text written between the tags is a child of the element; the one of the attribute is its own
        local node = widget:getText() == '' and widget:getFirstChild() or widget
        node:setText(text)
    end
    controller.ui:setText(tr('Exiva Options'))
end

function consoleController:openWindow()
    if self.ui then
        self.ui:raise()
        self.ui:focus()
        return
    end
    self:loadHtml("exiva_option.html")
    translateWindow(self)
    -- LuaFormatter off
    W = {
        allowAll          = self:findWidget('#allowAllCheckBox'),
        allowOnly         = self:findWidget('#allowOnlyCheckBox'),
        guild             = self:findWidget('#membersOfGuildCheckBox'),
        party             = self:findWidget('#membersOfPartyCheckBox'),
        vip               = self:findWidget('#allVipCheckBox'),
        charBox           = self:findWidget('#charWhiteListCheckBox'),
        charText          = self:findWidget('#charWhiteListTextEdit'),
        charLabel         = self:findWidget('#charWhiteListLabel'),
        guildBox          = self:findWidget('#guildWhiteListCheckBox'),
        guildText         = self:findWidget('#guildWhiteListTextEdit'),
        guildLabel        = self:findWidget('#guildWhiteListLabel'),
        note              = self:findWidget('#noteLabel'),
    }
-- LuaFormatter on
    local group = UIRadioGroup.create()
    group:addWidget(W.allowAll)
    group:addWidget(W.allowOnly)
    group.onSelectionChange = onAllowTypeChange
    radioAllowType = group
    W.charText:setMaxLength(EXIVA_WHITELIST_MAX_LENGTH)
    W.guildText:setMaxLength(EXIVA_WHITELIST_MAX_LENGTH)
    connect(W.charBox, { onCheckChange = updateEnabled })
    connect(W.guildBox, { onCheckChange = updateEnabled })
    syncUI()
    self.ui:raise()
    self.ui:focus()
end

function consoleController:closeWindowExiva()
    if self.ui then
        self:unloadHtml()
    end
    W = {}
    radioAllowType = nil
    if not g_game.isOnline() then
        -- game over (onGameEnd): the next login sends the whole list again, nothing may be merged into it
        ExivaData.characterWhiteList, ExivaData.guildWhiteList = {}, {}
        ExivaData.addCharacter, ExivaData.removeCharacter = {}, {}
        ExivaData.addGuild, ExivaData.removeGuild = {}, {}
    end
end

function consoleController:toggle()
    if UIDialogStack.bringToFront(self.ui) then
        return
    end
    if self.ui then
        self:closeWindowExiva()
    else
        self:openWindow()
    end
end

function consoleController:onApply()
    local success, err = collectData()
    if not success then
        displayErrorBox(tr("Error"), tr(err))
        return
    end
    sendExiva()
end

function consoleController:onOkay()
    local success, err = collectData()
    if not success then
        displayErrorBox(tr("Error"), tr(err))
        return
    end
    sendExiva()
    self:closeWindowExiva()
end

function onReceiveExivaOptions(allowAllExiva, allowGuildMember, allowPartyMember, allowVipList, allowCharacterWhiteList,
    allowGuildWhiteList, characterWhiteList, removeCharacter, guildWhiteList, removeGuild)
    ExivaData.allowAllExiva = allowAllExiva
    ExivaData.allowGuildMember = allowGuildMember
    ExivaData.allowPartyMember = allowPartyMember
    ExivaData.allowVipList = allowVipList
    ExivaData.allowCharacterWhiteList = allowCharacterWhiteList
    ExivaData.allowGuildWhiteList = allowGuildWhiteList
    -- 15.40 (client.exe): the 0xCA lists are "added" and "removed" blocks, merged into the current list
    ExivaData.characterWhiteList = mergeWhiteList(ExivaData.characterWhiteList, characterWhiteList, removeCharacter)
    ExivaData.guildWhiteList = mergeWhiteList(ExivaData.guildWhiteList, guildWhiteList, removeGuild)
    ExivaData.addCharacter, ExivaData.removeCharacter = {}, {}
    ExivaData.addGuild, ExivaData.removeGuild = {}, {}
    if consoleController.ui then
        syncUI()
    end
end

function onRequestExivaOptions()
    consoleController:openWindow()
end
