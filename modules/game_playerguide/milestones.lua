-- Level milestones of the Player Guide (15.40 TPlayerGuideWidgetController and ShowImageDialog.qml).
-- Reaching exactly level 9, 10 or 20 puts the level in the pending list of the character. The widget then offers a
-- button with the name of the lowest pending level; a click opens the picture dialog and moves the level to the
-- confirmed list, so each milestone is offered once. Both lists are saved per character
-- (pendingLevelSpecialPopups and confirmedLevelSpecialPopups of the official options).

local SETTINGS_NODE = "PlayerGuideMilestones"
local TUTORIAL = "/images/game/tutorial/"
local DEPOT = "/images/game/depot/"

-- pages: official picture, its size and the icon of the page (31x24, 32x32 and 29x30)
Milestones = {
    [9] = {
        name = "Managing your riches",
        banner = TUTORIAL .. "banner_tutorialpopup_level9",
        bannerWidth = 282,
        pages = {
            { image = TUTORIAL .. "backdrop_popup_depot", width = 671, height = 303, icon = DEPOT .. "icon-depot",
                iconSize = { width = 31, height = 24 } },
            { image = TUTORIAL .. "backdrop_popup_supplystash", width = 671, height = 356,
                icon = DEPOT .. "icon-supplystash", iconSize = { width = 32, height = 32 } },
            { image = TUTORIAL .. "backdrop_popup_market", width = 671, height = 356,
                icon = DEPOT .. "icon-marketchest", iconSize = { width = 29, height = 30 } }
        }
    },
    [10] = {
        name = "Your journey has just begun!",
        banner = TUTORIAL .. "banner_tutorialpopup_level10",
        bannerWidth = 316,
        pages = { { image = TUTORIAL .. "backdrop_popup_level10", width = 852, height = 390 } }
    },
    [20] = {
        name = "Adventure awaits!",
        banner = TUTORIAL .. "banner_tutorialpopup_level20",
        bannerWidth = 262,
        pages = { { image = TUTORIAL .. "backdrop_popup_level20", width = 852, height = 390 } }
    }
}

local dialog = nil
local dialogLevel = nil
local dialogPage = 1

-- ------------------------------------------------------------------ saved lists

local function readLevels(text)
    local levels = {}
    for level in tostring(text or ""):gmatch("%d+") do
        levels[#levels + 1] = tonumber(level)
    end
    return levels
end

local function loadLists()
    local all = g_settings.getNode(SETTINGS_NODE) or {}
    local saved = all[g_game.getCharacterName()] or {}
    return readLevels(saved.pending), readLevels(saved.confirmed)
end

local function saveLists(pending, confirmed)
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        return
    end
    table.sort(pending)
    table.sort(confirmed)
    local all = g_settings.getNode(SETTINGS_NODE) or {}
    all[char] = { pending = table.concat(pending, " "), confirmed = table.concat(confirmed, " ") }
    g_settings.setNode(SETTINGS_NODE, all)
    g_settings.save()
end

-- returns true when the level was added to the pending list
function registerMilestone(level)
    if not Milestones[level] then
        return false
    end
    local pending, confirmed = loadLists()
    if table.contains(pending, level) or table.contains(confirmed, level) then
        return false
    end
    pending[#pending + 1] = level
    saveLists(pending, confirmed)
    return true
end

-- the lowest pending level, only while the character still has it
function getPendingMilestone(playerLevel)
    local pending = loadLists()
    table.sort(pending)
    local level = pending[1]
    if level and Milestones[level] and (tonumber(playerLevel) or 0) >= level then
        return level
    end
    return nil
end

function confirmMilestone(level)
    local pending, confirmed = loadLists()
    table.removevalue(pending, level)
    if not table.contains(confirmed, level) then
        confirmed[#confirmed + 1] = level
    end
    saveLists(pending, confirmed)
end

-- ------------------------------------------------------------------ dialog

-- ShowImageDialog.qml without caption: content 4 px from the top; an item of 7 px, then the banner (44), the row of
-- icons (36, 2 below) when there is more than one picture and the framed picture, marginRelated (5) apart;
-- separator, marginUnrelated (10), buttons (20) and dialogMarginBorder (16)
local BANNER_BOTTOM = 60
local ICONS_HEIGHT = 5 + 36 + 2

function setMilestonePage(index)
    if not dialog then
        return
    end
    local pages = Milestones[dialogLevel].pages
    dialogPage = math.max(1, math.min(#pages, index))
    local page = pages[dialogPage]
    local several = #pages > 1
    local top = BANNER_BOTTOM + (several and ICONS_HEIGHT or 0) + 5

    local frame = dialog:getChildById("pictureFrame")
    frame:setMarginTop(top)
    frame:setSize({ width = page.width + 2, height = page.height + 2 })
    frame:getChildById("picture"):setImageSource(page.image)
    dialog:setSize({ width = page.width + 2 + 2 * 16, height = top + page.height + 2 + 5 + 2 + 10 + 20 + 16 })

    for i, button in ipairs(dialog:getChildById("iconRow"):getChildren()) do
        button:setOn(i == dialogPage)
    end

    local last = dialogPage == #pages
    local nextButton = dialog:getChildById("nextButton")
    nextButton:setText(last and tr("Close") or tr("Next"))
    dialog:getChildById("backButton"):setVisible(several)
    dialog:getChildById("backButton"):setEnabled(dialogPage > 1)
end

function getMilestonePage()
    return dialog and dialogPage or nil
end

function milestoneNext()
    if not dialog then
        return
    end
    if dialogPage < #Milestones[dialogLevel].pages then
        setMilestonePage(dialogPage + 1)
    else
        closeMilestoneDialog()
    end
end

function milestoneBack()
    setMilestonePage(dialogPage - 1)
end

function closeMilestoneDialog()
    if dialog and not dialog:isDestroyed() then
        dialog:destroy()
    end
    dialog = nil
    dialogLevel = nil
end

function showMilestoneDialog(level)
    local info = Milestones[level]
    if not info then
        return nil
    end
    closeMilestoneDialog()
    dialog = g_ui.loadUI("/game_playerguide/milestones", g_ui.getRootWidget())
    if not dialog then
        return nil
    end
    dialogLevel = level
    local banner = dialog:getChildById("banner")
    banner:setImageSource(info.banner)
    banner:setWidth(info.bannerWidth)
    local row = dialog:getChildById("iconRow")
    row:setVisible(#info.pages > 1)
    if #info.pages > 1 then
        for _, page in ipairs(info.pages) do
            local button = g_ui.createWidget("PlayerGuidePageIcon", row)
            local icon = button:getChildById("icon")
            icon:setImageSource(page.icon)
            icon:setSize(page.iconSize)
        end
    end
    setMilestonePage(1)
    dialog:raise()
    dialog:focus()
    return dialog
end
