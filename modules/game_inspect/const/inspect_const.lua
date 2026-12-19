InspectConst = {
    SLOT_EMPTY_SOURCE         = "/images/game/imbuing/slot",
    SLOT_ACTIVE_SOURCE_PREFIX = "/images/game/imbuing/icons/",

    CYCLOPEDIA_VIEW_INVENTORY = 1,
    CYCLOPEDIA_VIEW_OUTFIT    = 2,

    CYCLOPEDIA_PLAYER_ICON    = "/game_cyclopedia/images/icon-playerdetails",
    CYCLOPEDIA_EQUIPMENT_ICON = "/game_cyclopedia/images/icon-equipmentdetails",

    CYCLOPEDIA_SLOT_WIDGETS = {
        [0] = "headSlot",
        [1] = "amuletSlot",
        [2] = "bagSlot",
        [3] = "armorSlot",
        [4] = "rightSlot",
        [5] = "leftSlot",
        [6] = "legsSlot",
        [7] = "feetSlot",
        [8] = "ringSlot",
        [9] = "ammoSlot"
    },
    CYCLOPEDIA_SLOT_ICONS = {
        [0] = "/images/inventory/inventory-head",
        [1] = "/images/inventory/inventory-neck",
        [2] = "/images/inventory/inventory-back",
        [3] = "/images/inventory/inventory-torso",
        [4] = "/images/inventory/inventory-right-hand",
        [5] = "/images/inventory/inventory-left-hand",
        [6] = "/images/inventory/inventory-legs",
        [7] = "/images/inventory/inventory-feet",
        [8] = "/images/inventory/inventory-finger",
        [9] = "/images/inventory/inventory-hip"
    },

    -- InspectObjectDialog.qml l.10: width 450 + 2 * TibiaStyle.dialogMarginBorder (16)
    BOX_WIDTH = 450,
    DIALOG_MARGIN_BORDER = 16,

    -- pixels from the top left corner of the window; the box grows from its top down to boxBottom
    LAYOUTS = {
        CYCLOPEDIA = { width = 700, height = 404, boxLeft = 234, boxTop = 47, tallBoxTop = 100, boxBottom = 346,
                       footer = 368 },
        NPCTRADE = { width = nil, height = 328, boxLeft = 16, boxTop = 100, tallBoxTop = 100, boxBottom = 270,
                     footer = 292 }
    }
}

-- InspectObjectDialog.qml l.10: the NPC trade dialog is the box plus the dialog border on both sides
InspectConst.LAYOUTS.NPCTRADE.width = InspectConst.BOX_WIDTH + 2 * InspectConst.DIALOG_MARGIN_BORDER
