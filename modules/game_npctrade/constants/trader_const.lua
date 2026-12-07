-- LuaFormatter off

-- ==============================================================================================
-- TRADE MODE CONSTANTS
-- ==============================================================================================
controllerNpcTrader.BUY = 1
controllerNpcTrader.SELL = 2

-- ==============================================================================================
-- UI LAYOUT CONSTANTS
-- ==============================================================================================
-- Official NpcDialog.qml + TibiaStyle (frame coordinates, in pixels):
--   dialogMarginBorder 16, header line 17, content top 29, marginRelated 5, marginUnrelated 10.
--   Width 600 with the trade addon; without it rightPadding = addonDialogExtraWidth (202) -> 398.
--   Content height 350 -> frame 29 + 350 + 16 = 395. The outfit sticks out 17px above the frame.
controllerNpcTrader.DIALOG_MARGIN = 16
controllerNpcTrader.CONTENT_TOP = 29
controllerNpcTrader.OUTFIT_OVERFLOW = 17
controllerNpcTrader.TRADE_EXTRA_WIDTH = 202 -- separator 2 + spacing 10 + trade 180 + spacing 10
controllerNpcTrader.DEFAULT_CONSOLE_WIDTH = 398 -- dialog without the trade addon
controllerNpcTrader.TRADE_CONSOLE_WIDTH = 600
controllerNpcTrader.DEFAULT_CONTENT_HEIGHT = 350
-- minWidth = 16 + chatMinWidth ((35 + 5) * 6 + 35 = 275) + 16; minHeight 350 is the whole dialog.
controllerNpcTrader.MIN_CONSOLE_WIDTH = 307
controllerNpcTrader.MIN_DIALOG_HEIGHT = 350

-- ==============================================================================================
-- VIRTUAL SCROLLING CONSTANTS
-- ==============================================================================================
controllerNpcTrader.ITEM_BATCH_SIZE = 30
controllerNpcTrader.ITEM_ROW_HEIGHT = 35 -- NpcTrade.qml delegate height
controllerNpcTrader.SCROLL_THRESHOLD = 50

-- ==============================================================================================
-- DEFAULT CURRENCY
-- ==============================================================================================
controllerNpcTrader.DEFAULT_CURRENCY_ID = 3031
controllerNpcTrader.DEFAULT_CURRENCY_NAME = "Gold Coin"

-- ==============================================================================================
-- DEFAULT SETTINGS
-- ==============================================================================================
-- Defaults of the official npcTradeOptions (client.exe 15.40, reader FUN_14020f2c0): sortFieldWhenBuying
-- name, sortFieldWhenSelling amount, ignoreCapacityWhenBuying, purchaseShoppingBagWhenBuying and
-- allowSellingEquippedItems off, showNameFilter on, allowLargeTradesWithoutWarning off.
controllerNpcTrader.DEFAULT_SORT_BY_BUY = 'name'
controllerNpcTrader.DEFAULT_SORT_BY_SELL = 'amount'
controllerNpcTrader.DEFAULT_IGNORE_CAPACITY = false
controllerNpcTrader.DEFAULT_BUY_WITH_BACKPACK = false
controllerNpcTrader.DEFAULT_IGNORE_EQUIPPED = true
controllerNpcTrader.DEFAULT_SHOW_SEARCH_FIELD = true
controllerNpcTrader.DEFAULT_NO_LARGE_TRADE_WARNING = false

-- ==============================================================================================
-- ITEM DISPLAY LIMITS
-- ==============================================================================================
controllerNpcTrader.MAX_ITEM_NAME_LENGTH = 18
controllerNpcTrader.MAX_ITEM_INFO_LENGTH = 22

-- ==============================================================================================
-- AMOUNT LIMITS
-- ==============================================================================================
-- Summer Update 2022: up to 10000 stackable items per trade; other items stay at 100. More than 100
-- at once asks for confirmation (can be turned off in the trade menu).
controllerNpcTrader.MIN_AMOUNT = 1
controllerNpcTrader.MAX_AMOUNT_NORMAL = 100
controllerNpcTrader.MAX_AMOUNT_STACKABLE = 10000
controllerNpcTrader.LARGE_TRADE_AMOUNT = 100
-- TibiaSliderNonLinear of NpcTrade.qml
controllerNpcTrader.SLIDER_LINEAR_UNTIL = 50
controllerNpcTrader.SLIDER_STEPS = { { 2000, 1000 }, { 500, 100 }, { 200, 25 }, { 100, 10 }, { 50, 5 } }
controllerNpcTrader.OK_BUTTON_DELAY = 100 -- ms the Buy/Sell button stays disabled after a click

-- ==============================================================================================
-- KEYWORD BUTTON ICONS
-- ==============================================================================================

-- values of the protobuf enum KeywordButtonIcon in client.exe 15.40 (EnumEntry table, conferred)
KeywordButtonIcon = {
  KEYWORDBUTTONICON_GENERALTRADE   = 0,
  KEYWORDBUTTONICON_POTIONTRADE    = 1,
  KEYWORDBUTTONICON_EQUIPMENTTRADE = 2,
  KEYWORDBUTTONICON_SAIL           = 3,
  KEYWORDBUTTONICON_DEPOSITALL     = 4,
  KEYWORDBUTTONICON_WITHDRAW       = 5,
  KEYWORDBUTTONICON_BALANCE        = 6,
  KEYWORDBUTTONICON_YES            = 7,
  KEYWORDBUTTONICON_NO             = 8,
  KEYWORDBUTTONICON_BYE            = 9,
}

IconSpriteIndex = {
  [KeywordButtonIcon.KEYWORDBUTTONICON_GENERALTRADE]   = 1,
  [KeywordButtonIcon.KEYWORDBUTTONICON_POTIONTRADE]    = 2,
  [KeywordButtonIcon.KEYWORDBUTTONICON_EQUIPMENTTRADE] = 3,
  [KeywordButtonIcon.KEYWORDBUTTONICON_SAIL]           = 0,
  [KeywordButtonIcon.KEYWORDBUTTONICON_DEPOSITALL]     = 5,
  [KeywordButtonIcon.KEYWORDBUTTONICON_WITHDRAW]       = 6,
  [KeywordButtonIcon.KEYWORDBUTTONICON_BALANCE]        = 4,
  [KeywordButtonIcon.KEYWORDBUTTONICON_YES]            = 7,
  [KeywordButtonIcon.KEYWORDBUTTONICON_NO]             = 8,
  [KeywordButtonIcon.KEYWORDBUTTONICON_BYE]            = 9,
}

controllerNpcTrader.buttonsDefault = {
    [1] = { id = KeywordButtonIcon.KEYWORDBUTTONICON_YES, text = "yes" },
    [2] = { id = KeywordButtonIcon.KEYWORDBUTTONICON_NO, text = "no" },
    [3] = { id = KeywordButtonIcon.KEYWORDBUTTONICON_BYE, text = "bye" },
    [4] = { id = KeywordButtonIcon.KEYWORDBUTTONICON_GENERALTRADE, text = "trade" }
}
-- LuaFormatter on

function controllerNpcTrader:getIconClip(id)
    local index = IconSpriteIndex[id] or 0
    local x = index * 32
    return x .. " 0 32 32"
end
