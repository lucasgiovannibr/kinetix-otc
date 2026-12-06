controller = Controller:new()
-- Single-version client (15.40): the list below is fixed, there is no "if version >=" here.
-- Features that are only toggles (user or server option) keep their own enable/disable elsewhere.
-- Not enabled at 15.40 (kept off on purpose): GameAdditionalSkills, GameEnvironmentEffect, GameForgeSkillStats, GameItemAnimationPhase, GameLeechAmount, GameTournamentPackets.
local FIXED_FEATURES = {
    GameSoul,
    GameLevelU16,
    GameLooktypeU16,
    GameMessageStatements,
    GameLoginPacketEncryption,
    GamePlayerAddons,
    GamePlayerStamina,
    GameNewFluids,
    GameMessageLevel,
    GamePlayerStateU16,
    GameNewOutfitProtocol,
    GameWritableDate,
    GameProtocolChecksum,
    GameAccountNames,
    GameDoubleFreeCapacity,
    GameChallengeOnLogin,
    GameMessageSizeCheck,
    GameTileAddThingWithStackpos,
    GameCreatureEmblems,
    GameAttackSeq,
    GamePenalityOnDeath,
    GameDoubleExperience,
    GamePlayerMounts,
    GameSpellList,
    GameNameOnNpcTrade,
    GameTotalCapacity,
    GameSkillsBase,
    GamePlayerRegenerationTime,
    GameChannelPlayerList,
    GamePlayerMarket,
    GamePurseSlot,
    GameClientPing,
    GameSpritesU32,
    GameOfflineTrainingTime,
    GameAdditionalVipInfo,
    GameDoublePlayerGoodsMoney,
    GamePreviewState,
    GameClientVersion,
    GameLoginPending,
    GameNewSpeedLaw,
    GameContainerPagination,
    GameBrowseField,
    GameThingMarks,
    GamePVPMode,
    GameDoubleSkills,
    GameBaseSkillU16,
    GameCreatureIcons,
    GameHideNpcNames,
    GamePremiumExpiration,
    GameEnhancedAnimations,
    GameUnjustifiedPoints,
    GameExperienceBonus,
    GameDeathType,
    GameIdleAnimations,
    GameOGLInformation,
    GameContentRevision,
    GameAuthenticator,
    GameSessionKey,
    GameIngameStore,
    GameIngameStoreServiceType,
    GameIngameStoreHighlights,
    GamePrey,
    GameColorizedLootValue,
    GameThingQuickLoot,
    GameVipGroups,
    GameEnterGameShowAppearance,
    GameThingQuiver,
    GameThingPodium,
    GameThingUpgradeClassification,
    GamePlayerFamiliars,
    GameManaShield,
    GameSequencedPackets,
    GameBosstiary,
    GameThingClock,
    GameThingCounter,
    GameThingPodiumItemType,
    GameDoubleShopSellAmount,
    GameDoubleHealth,
    GameUshortSpell,
    GameConcotions,
    GameAnthem,
    GameDynamicForgeVariables,
    GameEffectU16,
    GameContainerTypes,
    GameBosstiaryTracker,
    GamePlayerStateCounter,
    GameItemAugment,
    GameDynamicBugReporter,
    GameWrapKit,
    GameContainerFilter,
    GameForgeConvergence,
    GameCharacterSkillStats,
    GameVocationMonk,
    GameProficiency,
    GameNpcWindowRedesign,
    GameEffectSource,
    GameLevelPercentU16,
    GameTaskboard,
    GameTacticsWithoutFightMode,
    GameWeaponProficiencyShaping,
}

controller:registerEvents(g_game, {
    onClientVersionChange = function(version)
        -- g_game.enableFeature(GameKeepUnawareTiles)
        -- g_game.enableFeature(GameNegativeOffset)
        -- g_game.enableFeature(GameWingsAurasEffectsShader)
        -- g_game.enableFeature(GameCreaturePaperdoll)
        -- g_game.enableFeature(GameAllowCustomBotScripts)

        g_game.enableFeature(GameFormatCreatureName)

        -- For Walk
        g_game.enableFeature(GameAllowPreWalk)
        g_game.enableFeature(GameMapCache)
        -- g_game.enableFeature(GameSmoothWalkElevation)

        for _, feature in ipairs(FIXED_FEATURES) do
            g_game.enableFeature(feature)
        end
    end
})
