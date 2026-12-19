-- LuaFormatter off
-- Shop offer types
SHOP_OFFER_TYPE_ITEM             = 0
SHOP_OFFER_TYPE_MOUNT            = 1
SHOP_OFFER_TYPE_OUTFIT           = 2
SHOP_OFFER_TYPE_ITEM_DOUBLE      = 3
SHOP_OFFER_TYPE_BONUS_PROMOTION  = 4
SHOP_OFFER_TYPE_WEEKLY_EXPANSION = 5

SHOP_BACKDROP_IMAGES = {
    [SHOP_OFFER_TYPE_OUTFIT]          = '/game_taskboard/assets/images/backdrop_huntingtaskpoint_shop_outfit',
    [SHOP_OFFER_TYPE_MOUNT]           = '/game_taskboard/assets/images/backdrop_huntingtaskpoint_shop_Mount',
    [SHOP_OFFER_TYPE_ITEM]            = '/game_taskboard/assets/images/backdrop_huntingtaskpoint_shop_decoration',
    [SHOP_OFFER_TYPE_ITEM_DOUBLE]     = '/game_taskboard/assets/images/backdrop_huntingtaskpoint_shop_decoration',
    [SHOP_OFFER_TYPE_BONUS_PROMOTION] = '/game_taskboard/assets/images/backdrop_huntingtaskpoint_shop_boost',
}

-- Display texts for offer types that are not provided by the server (bonus promotion).
PROMOTION_POINT_LIMIT = 50

SHOP_BONUS_DEFAULTS = {
    [SHOP_OFFER_TYPE_BONUS_PROMOTION] = {
        title       = "Bonus Promotion Point",
        description = "Earn up to 50 Promotion Points to spend in your Wheel of Destiny.\nAlready purchased %d / 50.",
        image       = '/game_taskboard/assets/images/icon_tasksystem_promotionpoint',
        -- TaskboardShopOffer.qml promotionPointComponent: mapWindowPixelPerField (32x32)
        size        = 32
    }
}

-- Offers paid with Elite Bounty Points, listed after the ones of the server
SHOP_ELITE_OFFERS = {
    {
        name = 'promotion',
        title = 'Bonus Promotion Point (Elite Tasks)',
        description = 'Earn up to 50 Promotion Points to spend in your Wheel of Destiny.\nAlready purchased %d / 50.',
        -- TaskboardShopOffer.qml elitePromotionPointComponent: the promotion point (32x32) with
        -- rcc images/taskboard/icon-difficulty.png over its top right corner (drawn by tab_shop.lua)
        image = '/game_taskboard/assets/images/icon_tasksystem_promotionpoint',
        size = 32,
        eliteMark = true
    },
    {
        name = 'talisman',
        title = 'Bounty Talisman Weekly Upgrade',
        description = 'Your Bounty Talisman bonuses\nalso apply to creatures of your\nWeekly Tasks. This does not\napply to "Any Creature" tasks.',
        image = '/game_taskboard/assets/images/icon-bountytalisman-weekly-tasks',
        size = 32
    },
    {
        name = 'rerollLimit',
        title = 'Increased Reroll Token Limit',
        description = 'Increases the number of\nReroll Tokens you can store\nfrom 10 to 20.',
        image = '/game_taskboard/assets/images/icon-bounty-rerolletoken-limit-increase',
        size = 32
    }
}

-- Offer states sent with the shop list
SHOP_STATUS_AVAILABLE         = 0
SHOP_STATUS_NOT_AVAILABLE     = 1
SHOP_STATUS_NOT_ENOUGH_POINTS = 2
SHOP_STATUS_REQUIRES_OUTFIT   = 3
SHOP_STATUS_BOUGHT            = 4

-- LuaFormatter on
