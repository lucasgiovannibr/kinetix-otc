/*
 * Copyright (c) 2010-2026 OTClient <https://github.com/edubart/otclient>
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in
 * all copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
 * THE SOFTWARE.
 */

#pragma once

#include "declarations.h"
#include "protocolgame.h"
#include "staticdata.h"

#include "framework/core/declarations.h"

 //@bindsingleton g_game
class Game
{
public:
    void init();
    void terminate();

private:
    void resetGameStates();

protected:
    void processConnectionError(const std::error_code& ec);
    void processDisconnect();
    void processPing();
    void processPingBack();

    static void processLoginError(std::string_view error);
    static void processLoginAdvice(std::string_view message);
    static void processLoginWait(std::string_view message, uint8_t time);
    static void processSessionEnd(uint8_t reason);
    static void processLogin();
    void processPendingGame();
    void processEnterGame();

    void processGameStart();
    void processGameEnd();
    void processDeath(uint8_t deathType, uint8_t penality, bool canUseDeathRedemption);

    void processInventoryChange(uint8_t slot, const ItemPtr& item);
    void processUpdateTarget(uint32_t oldTargetId, uint32_t newTargetId);
    void processWalkCancel(Otc::Direction direction);

    void processPlayerModes(Otc::ChaseModes chaseMode, bool safeMode, Otc::PVPModes pvpMode);

    // message related
    static void processTextMessage(Otc::MessageMode mode, std::string_view text, uint16_t channelId);
    static void processTalk(std::string_view name, uint16_t level, Otc::MessageMode mode, std::string_view text, uint16_t channelId, const Position& pos, uint32_t statementId);

    // container related
    void processOpenContainer(uint8_t containerId, const ItemPtr& containerItem, std::string_view name, uint8_t capacity, bool hasParent, const std::vector<ItemPtr>& items, bool isUnlocked, bool hasPages, uint16_t containerSize, uint16_t firstIndex, bool hasDepotSearch,
                              uint8_t storeInboxCategory, const std::vector<std::tuple<int, std::string>>& storeInboxCategories, bool canSort, bool canMoveToObtain);
    void processCloseContainer(uint8_t containerId);
    void processContainerAddItem(uint8_t containerId, const ItemPtr& item, uint16_t slot);
    void processContainerUpdateItem(uint8_t containerId, uint16_t slot, const ItemPtr& item);
    void processContainerRemoveItem(uint8_t containerId, uint16_t slot, const ItemPtr& lastItem);

    // channel related
    static void processChannelList(const std::vector<std::tuple<uint16_t, std::string>>& channelList);
    static void processOpenChannel(uint16_t channelId, std::string_view name, const std::vector<std::string>& participants);
    static void processOpenPrivateChannel(std::string_view name);
    void processOpenOwnPrivateChannel(uint16_t channelId, std::string_view name, const std::vector<std::string>& participants);
    void processCloseChannel(uint16_t channelId);

    // rule violations

    // vip related
    void processVipAdd(uint32_t id, std::string_view name, uint32_t status, std::string_view description, uint32_t iconId, bool notifyLogin, const std::vector<uint8_t>& groupID);
    void processVipStateChange(uint32_t id, uint32_t status);
    void processVipGroupChange(const std::vector<std::tuple<uint8_t, std::string, bool>>& vipGroups, uint8_t groupsAmountLeft);

    // tutorial hint
    static void processTutorialHint(uint8_t id);
    static void processAddAutomapFlag(const Position& pos, uint8_t icon, std::string_view message);
    static void processRemoveAutomapFlag(const Position& pos, uint8_t icon, std::string_view message);

    // outfit
    void processOpenOutfitWindow(const Outfit& currentOutfit, const std::vector<std::tuple<uint16_t, std::string, uint8_t, uint8_t, uint32_t>>& outfitList,
                                const std::vector<std::tuple<uint16_t, std::string, uint8_t, uint32_t>>& mountList,
                                const std::vector<std::tuple<uint16_t, std::string, uint8_t, uint32_t>>& familiarList,
                                const std::vector<std::tuple<uint16_t, std::string>>& wingsList,
                                const std::vector<std::tuple<uint16_t, std::string>>& aurasList,
                                const std::vector<std::tuple<uint16_t, std::string>>& effectsList,
                                const std::vector<std::tuple<uint16_t, std::string>>& shaderList);

    // npc trade
    static void processOpenNpcTrade(const std::vector<std::tuple<ItemPtr, std::string, uint32_t, uint32_t, uint32_t>>& items, uint16_t currency, const std::string& currencyName);
    static void processPlayerGoods(uint64_t money, const std::vector<std::tuple<ItemPtr, uint16_t>>& goods);
    static void processCloseNpcTrade();

    // player trade
    static void processOwnTrade(std::string_view name, const std::vector<ItemPtr>& items);
    static void processCounterTrade(std::string_view name, const std::vector<ItemPtr>& items);
    static void processCloseTrade();

    // edit text/list
    static void processEditText(uint32_t id, uint32_t itemId, uint16_t maxLength, std::string_view text, std::string_view writer, std::string_view date, bool recentlyTraded);
    static void processEditList(uint32_t id, uint8_t doorId, std::string_view text);

    // questlog
    static void processQuestLog(const std::vector<std::tuple<uint16_t, std::string, bool>>& questList);
    static void processQuestLine(uint16_t questId, const std::vector<std::tuple<std::string, std::string, uint16_t>>& questMissions);

    // modal dialogs >= 970
    static void processModalDialog(uint32_t id, std::string_view title, std::string_view message, const std::vector<std::tuple<uint8_t, std::string>>
                                   & buttonList, uint8_t enterButton, uint8_t escapeButton, const std::vector<std::tuple<uint8_t, std::string>>
                                   & choiceList, bool priority);

    // cyclopedia
    static void processItemDetail(const ItemInspectionData& data);
    static void processCyclopediaCharacterGeneralStats(const CyclopediaCharacterGeneralStats& stats, const std::vector<std::vector<uint16_t>>& skills,
                                                    const std::vector<std::tuple<uint8_t, int16_t>>& combats,
                                                    const std::vector<uint16_t>& closingValues);
    static void processCyclopediaCharacterCombatStats(const CyclopediaCharacterCombatStats& data, double mitigation,
                                                    const std::vector<std::vector<uint16_t>>& additionalSkillsArray,
                                                    const std::vector<std::vector<uint16_t>>& forgeSkillsArray, const std::vector<uint16_t>& perfectShotDamageRangesArray,
                                                    const std::vector<std::tuple<uint8_t, uint16_t>>& combatsArray,
                                                    const std::vector<std::tuple<uint16_t, uint16_t>>& concoctionsArray);
    static void processCyclopediaCharacterGeneralStatsBadge(uint8_t showAccountInformation, uint8_t playerOnline, uint8_t playerPremium,
                                                            std::string_view loyaltyTitle,
                                                            const std::vector<std::tuple<uint32_t, std::string>>& badgesVector);
    static void processCyclopediaCharacterInspection(const CyclopediaCharacterInspection& data);
    static void processInspectionState(uint32_t creatureId, uint8_t state);
    static void processCyclopediaCharacterItemSummary(const CyclopediaCharacterItemSummary& data);
    static void processCyclopediaCharacterAppearances(const OutfitColorStruct& currentOutfit, const std::vector<CharacterInfoOutfits>& outfits,
                                                    const std::vector<CharacterInfoMounts>& mounts, const std::vector<CharacterInfoFamiliar>& familiars);
    static void processCyclopediaCharacterRecentDeaths(const CyclopediaCharacterRecentDeaths& data);
    static void processCyclopediaCharacterRecentPvpKills(const CyclopediaCharacterRecentPvPKills& data);
    static void processParseBestiaryRaces(const std::vector<CyclopediaBestiaryRace>& bestiaryData);
    static void processParseBestiaryOverview(std::string_view raceName, const std::vector<BestiaryOverviewMonsters>& data, uint16_t animusMasteryPoints);
    static void processUpdateBestiaryMonsterData(const BestiaryMonsterData& data);
    static void processUpdateBestiaryCharmsData(const BestiaryCharmsData& charmData);
    static void processBosstiaryInfo(const std::vector<BosstiaryData>& boss);
    static void processBosstiarySlots(const BosstiarySlotsData& data);

    friend class ProtocolGame;
    friend class Map;

public:
    // login related
    void loginWorld(std::string_view account, std::string_view password, std::string_view worldName, std::string_view worldHost, int worldPort, std::string_view characterName, std::string_view authenticatorToken, std::string_view sessionKey, const std::string_view& recordTo);
    void playRecord(const std::string_view& file);
    void cancelLogin();
    void forceLogout();
    void safeLogout();

    // walk related
    bool walk(Otc::Direction direction);
    void autoWalk(const std::vector<Otc::Direction>& dirs, const Position& startPos);
    void forceWalk(Otc::Direction direction);
    void turn(Otc::Direction direction);
    void stop();

    // item related
    void look(const ThingPtr& thing, bool isBattleList = false);
    void requestTextForReport(const ThingPtr& thing);
    void move(const ThingPtr& thing, const Position& toPos, int count);
    // "Use Manual Sort Mode" of the containers
    void setManualSortMode(const bool enabled) { m_manualSortMode = enabled; }
    void moveToParentContainer(const ThingPtr& thing, int count);
    void rotate(const ThingPtr& thing);
    void npcGreet(const CreaturePtr& creature);
    void rewardChestCollect(const ItemPtr& rewardChest);
    void wrap(const ThingPtr& thing);
    void use(const ThingPtr& thing);
    void useWith(const ItemPtr& item, const ThingPtr& toThing);
    void useInventoryItem(uint16_t itemId);
    void useInventoryItemWith(uint16_t itemId, const ThingPtr& toThing);
    ItemPtr findItemInContainers(uint32_t itemId, int subType, uint8_t tier);
    ItemPtr findPlayerItem(uint32_t itemId, int subType);

    // container related
    int open(const ItemPtr& item, const ContainerPtr& previousContainer);
    void openParent(const ContainerPtr& container);
    void close(const ContainerPtr& container);

    // attack/follow related
    void attack(CreaturePtr creature);
    void cancelAttack() { attack(nullptr); }
    void follow(CreaturePtr creature);
    void cancelFollow() { follow(nullptr); }
    void cancelAttackAndFollow();

    // talk related
    void talk(std::string_view message);
    // 15.40: say the words of a spell with an aim option (see ProtocolGame::sendTalk) and the aimed position
    void talkAimed(std::string_view message, uint8_t aimOption, const Position& position);
    void talkChannel(Otc::MessageMode mode, uint16_t channelId, std::string_view message);
    void talkPrivate(Otc::MessageMode mode, std::string_view receiver, std::string_view message);

    // channel related
    void openPrivateChannel(std::string_view receiver);
    void requestChannels();
    void joinChannel(uint16_t channelId);
    void leaveChannel(uint16_t channelId);
    void closeNpcChannel();
    void openOwnChannel();
    void inviteToOwnChannel(std::string_view name);
    void excludeFromOwnChannel(std::string_view name);

    // party related
    // Join Aggression (Open PvP, manual 5.3.11 g): enter the PvP situations of a party or guild member
    void joinAggression(uint32_t creatureId);
    void partyInvite(uint32_t creatureId);
    void partyJoin(uint32_t creatureId);
    void partyRevokeInvitation(uint32_t creatureId);
    void partyPassLeadership(uint32_t creatureId);
    void partyLeave();
    void partyShareExperience(bool active);
    void sendPartyAnalyzerReset();
    void sendPartyAnalyzerPriceType(uint8_t priceType);
    void sendPartyAnalyzerPriceValue(const std::map<uint16_t, uint64_t>& prices); // action 2 (PRICEVALUE): u16 count + {u16 item, u64 price}
    void sendPartyAnalyzerAction(uint8_t action, const std::vector<std::tuple<uint16_t, uint64_t>>& items = {}, uint8_t priceType = 0);

    // outfit related
    void requestOutfit();
    void changeOutfit(const Outfit& outfit, bool randomMount = false, bool onFoot = false);
    // podium (0xD3 type 2): outfit id 0 hides the outfit, mount 0 hides the mount
    void changePodiumOutfit(const Outfit& outfit, const Position& pos, uint16_t itemId, uint8_t stackpos, uint8_t direction, bool podiumVisible);
    void configureShowOffSocket(const ItemPtr& podium);
    void changeHirelingOutfit(const Outfit& outfit, uint32_t hirelingId);
    void setCreaturePodium(uint32_t raceId, const Position& pos, uint16_t itemId, uint8_t stackpos, uint8_t direction, bool podiumVisible, bool creatureVisible);
    void sendClientOption(uint8_t optionId, bool value);

    void sendTyping(bool typing);

    // vip related
    void addVip(std::string_view name);
    void removeVip(uint32_t playerId);
    void editVip(uint32_t playerId, std::string_view description, uint32_t iconId, bool notifyLogin, const std::vector<uint8_t>& groupID = {});
    void editVipGroups(Otc::GroupsEditInfoType_t action, uint8_t groupId, std::string_view groupName);
    // fight modes related
    void setChaseMode(Otc::ChaseModes chaseMode);
    void setSafeFight(bool on);
    void setPVPMode(Otc::PVPModes pvpMode);
    Otc::ChaseModes getChaseMode() { return m_chaseMode; }
    bool isSafeFight() { return m_safeFight; }
    Otc::PVPModes getPVPMode() { return m_pvpMode; }

    // pvp related
    void setUnjustifiedPoints(UnjustifiedPoints unjustifiedPoints);
    UnjustifiedPoints getUnjustifiedPoints() { return m_unjustifiedPoints; };
    void setOpenPvpSituations(uint8_t openPvpSituations);
    int getOpenPvpSituations() { return m_openPvpSituations; }

    // npc trade related
    void inspectNpcTrade(const ItemPtr& item);
    void buyItem(const ItemPtr& item, uint16_t amount, bool ignoreCapacity, bool buyWithBackpack);
    void sellItem(const ItemPtr& item, uint16_t amount, bool ignoreEquipped);
    void closeNpcTrade();

    // player trade related
    void requestTrade(const ItemPtr& item, const CreaturePtr& creature);
    void inspectTrade(bool counterOffer, uint8_t index);
    void acceptTrade();
    void rejectTrade();

    // house window and editable items related
    void editText(uint32_t id, std::string_view text);
    void editList(uint32_t id, uint8_t doorId, std::string_view text);

    // rule violations (only gms)

    // reports

    // questlog related
    void requestQuestLog();
    void requestQuestLine(uint16_t questId);

    // 870 only
    void equipItem(const ItemPtr& item);
    void equipItemId(const uint16_t itemId, const uint8_t tier);
    void mount(bool mount);

    // 910 only
    void requestItemInfo(const ItemPtr& item);

    // >= 970 modal dialog
    void answerModalDialog(uint32_t dialog, uint8_t button, uint8_t choice);

    // >= 984 browse field
    void browseField(const Position& position);
    void seekInContainer(uint8_t containerId, uint16_t index);
    void seekInContainerCategory(uint8_t containerId, uint16_t index, uint8_t storeInboxCategory);
    void sortContainer(const ContainerPtr& container, uint8_t criterion, bool containersFirst, bool nested);
    void moveContainerContentToManaged(const ContainerPtr& container, bool nested);

    // >= 1080 ingame store
    void buyStoreOffer(const uint32_t offerId, const bool cosmeticTokens, const uint8_t type, const std::string_view& name, const uint8_t sex);
    void requestTransactionHistory(uint32_t page, uint32_t entriesPerPage);
    void requestStoreOffers(const std::string_view categoryName, const std::string_view subCategory, const uint8_t sortOrder, const uint8_t source);
    void sendRequestStoreHome(const uint8_t sortOrder, const uint8_t source);
    void requestStoreCategoryLink(const uint8_t category, const uint8_t sortOrder, const uint8_t source);
    void requestStoreOfferLink(const uint8_t offer, const uint8_t sortOrder, const uint8_t source);
    void sendRequestStoreOfferById(const uint32_t offerId, const uint8_t sortOrder, const uint8_t source);
    void sendRequestStoreSearch(const std::string_view searchText, const uint8_t sortOrder, const uint8_t source);
    void openStore(uint8_t serviceType = 0, std::string_view category = "");
    void transferCoins(std::string_view recipient, uint32_t amount);
    void openTransactionHistory(uint8_t entriesPerPage);

    void ping();
    void setPingDelay(const int delay) { m_pingDelay = delay; }

    // otclient only
    void changeMapAwareRange(uint8_t xrange, uint8_t yrange);

    // dynamic support for game features
    void enableFeature(const Otc::GameFeature feature) { m_features.set(feature, true); }
    void disableFeature(const Otc::GameFeature feature) { m_features.set(feature, false); }
    void setFeature(const Otc::GameFeature feature, const bool enabled) { m_features.set(feature, enabled); }
    bool getFeature(const Otc::GameFeature feature) { return m_features.test(feature); }
    // 0x43 (Canary answer to the OTCR hello): the change lasts only for this session; restoreServerFeatures puts back
    // the value each feature had before, so the next login starts in the official 15.40 format again.
    void setServerFeature(Otc::GameFeature feature, bool enabled);
    void restoreServerFeatures();

    void setProtocolVersion(uint16_t version);
    int getProtocolVersion() { return m_protocolVersion; }

    bool isUsingProtobuf() {
#ifdef FRAMEWORK_PROTOBUF
        // no protocol version yet (before the assets are found, or after a failed load) means no protobuf assets
        return m_protocolVersion != 0 && !getFeature(Otc::GameLoadSprInsteadProtobuf);
#else
        return false;
#endif
    }

    void setClientVersion(uint16_t version);
    int getClientVersion() { return m_clientVersion; }

    void setCustomOs(const Otc::OperatingSystem_t os) { m_clientCustomOs = os; }
    Otc::OperatingSystem_t getOs();

    bool canPerformGameAction() const;

    bool isOnline() { return m_online; }
    bool isLogging() { return !m_online && m_protocolGame; }
    bool isDead() { return m_dead; }
    bool isAttacking();
    bool isFollowing();
    bool isConnectionOk();
    auto mapUpdatedAt() const { return m_mapUpdatedAt; }
    void resetMapUpdatedAt() { m_mapUpdatedAt = 0; }

    int getPing() { return m_ping; }
    int getRecivedPacketsCount() { return m_protocolGame ? m_protocolGame->getRecivedPacketsCount() : 0; }
    int getRecivedPacketsSize() { return m_protocolGame ? m_protocolGame->getRecivedPacketsSize() : 0; }
    ContainerPtr getContainer(const int index) { return m_containers[index]; }
    stdext::map<int, ContainerPtr> getContainers() { return m_containers; }
    stdext::map<int, Vip> getVips() { return m_vips; }
    CreaturePtr getAttackingCreature() { return m_attackingCreature; }
    CreaturePtr getFollowingCreature() { return m_followingCreature; }
    // only change the state here, nothing is sent; attack() and follow() are the ones for the game
    void setAttackingCreature(const CreaturePtr& creature);
    void setFollowingCreature(const CreaturePtr& creature);
    void setServerBeat(const int beat) { m_serverBeat = beat; }
    int getServerBeat() { return m_serverBeat; }
    void setCanReportBugs(const bool enable) { m_canReportBugs = enable; }
    void setCanExivaOptions(const bool enable) { m_CanExivaOptions = enable; }
    bool canReportBugs() { return m_canReportBugs; }
    bool canExivaOptions() { return m_CanExivaOptions; }
    // 0x17 (login): 2nd bool, the server shows the Expert Mode buttons (Open PvP only).
    void setExpertPvpMode(const bool enable) { m_expertPvpMode = enable; }
    bool getExpertPvpMode() { return m_expertPvpMode; }
    // 0x17 (login): 1st bool, the player may change the "Show PvP Frames" option (Open PvP only).
    void setPvpFramesAllowed(const bool enable) { m_pvpFramesAllowed = enable; }
    bool isPvpFramesAllowed() { return m_pvpFramesAllowed; }
    // client option "Show PvP Frames" (official optionsmenu_show_frames_pvp)
    void setShowPvpFrames(const bool show) { m_showPvpFrames = show; }
    bool isShowPvpFrames() const { return m_showPvpFrames; }
    // "Show Combat Frames" (optionsmenu_show_frames)
    void setShowCombatFrames(const bool show) { m_showCombatFrames = show; }
    bool isShowCombatFrames() const { return m_showCombatFrames; }
    // "Mark Target Visually": frame and highlight are independent
    void setShowTargetFrame(const bool show) { m_showTargetFrame = show; }
    bool isShowTargetFrame() const { return m_showTargetFrame; }
    void setShowTargetHighlight(const bool show) { m_showTargetHighlight = show; }
    bool isShowTargetHighlight() const { return m_showTargetHighlight; }
    // "Show Loot Highlighting"
    void setShowLootHighlight(const bool show) { m_showLootHighlight = show; }
    bool isShowLootHighlight() const { return m_showLootHighlight; }
    LocalPlayerPtr getLocalPlayer() { return m_localPlayer; }
    ProtocolGamePtr getProtocolGame() { return m_protocolGame; }
    std::string getCharacterName() { return m_characterName; }
    std::string getWorldName() { return m_worldName; }

    std::string formatCreatureName(std::string_view name);
    int findEmptyContainerId();

    // market related
    void leaveMarket();
    void browseMarket(uint8_t browseId, uint16_t browseType, uint8_t tier = 0);
    void createMarketOffer(uint8_t type, uint16_t itemId, uint8_t itemTier, uint16_t amount, uint64_t price, uint8_t anonymous);
    void cancelMarketOffer(uint32_t timestamp, uint16_t counter);
    void acceptMarketOffer(uint32_t timestamp, uint16_t counter, uint16_t amount);

    // prey related
    void preyAction(uint8_t slot, uint8_t actionType, uint16_t index);
    void preyRequest();

    // Task Board / SoulSeals / Offline Training related
    void bountyTaskAction(uint8_t actionType, uint16_t value = 0);
    // 15.40: the difficulty and the Elite option of the last bounty packet (the next request repeats them)
    void setBountyState(const uint8_t serverDifficulty, const bool elite) { m_bountyServerDifficulty = serverDifficulty; m_bountyElite = elite; }
    void weeklyTaskAction(uint8_t actionType, uint16_t value = 0);
    void taskHuntingShopRequest();
    void taskHuntingShopPurchase(uint8_t offerIndex);
    void bountyTalismanUpgrade(uint8_t pathIndex);
    void bountyPreferredAction(uint8_t actionType, uint16_t slot, uint16_t raceId);
    void soulsealFightAction(uint16_t raceId);
    void sendStartOfflineTraining(const uint8_t skillType);
    void sendTutorialChangeVocation(uint8_t vocationClientId);

    // exiva related
    void sendExivaOptions(bool allowAll, bool allowOwnGuild, bool allowOwnParty, bool allowVipList,
                          bool allowPlayerWhitelist, bool allowGuildWhitelist,
                          const std::vector<std::string>& characterWhiteList,
                          const std::vector<std::string>& removeCharacter,
                          const std::vector<std::string>& guildWhiteList,
                          const std::vector<std::string>& removeGuild);

    // forge related
    void openPortableForgeRequest();
    void forgeRequest(Otc::ForgeAction_t actionType, bool convergence = false, uint16_t firstItemid = 0, uint8_t firstItemTier = 0, uint16_t secondItemId = 0, bool improveChance = false, bool tierLoss = false);
    void sendForgeBrowseHistoryRequest(uint16_t page);

    // imbuing related
    void applyImbuement(uint8_t slot, uint32_t imbuementId, bool protectionCharm);
    void clearImbuement(uint8_t slot);
    void closeImbuingWindow();
    void imbuementDurations(bool isOpen = false);
    void selectImbuementItem(uint16_t itemId, const Position& pos, uint8_t stackpos);
    void selectImbuementScroll();

    // weapon proficiency related
    void sendWeaponProficiencyAction(uint8_t actionType, uint16_t itemId = 0);
    void sendWeaponProficiencyApply(uint16_t itemId, const std::vector<uint8_t>& levels, const std::vector<uint8_t>& perkPositions);
    void sendWeaponProficiencyShaping(uint8_t actionType, uint16_t itemId, uint8_t level, uint8_t perkPosition, uint8_t option = 0);

    void enableTileThingLuaCallback(const bool value) { m_tileThingsLuaCallback = value; }
    bool isTileThingLuaCallbackEnabled() { return m_tileThingsLuaCallback; }

    void stashWithdraw(uint16_t itemId, uint32_t count, uint8_t stackpos);

    // depot search ("Search Locker")
    void openDepotSearch();
    void closeDepotSearch();
    void requestDepotSearchItem(uint16_t itemId, uint8_t tier);
    void retrieveDepotSearchItem(uint16_t itemId, uint8_t tier, bool fromDepot);
    void openDepotSearchParent(const Position& position);

    // Character Auction dialog (0x76)
    void requestCharacterTradeConditions();
    void requestCharacterTradeItems();
    void checkCharacterTradeConfiguration(uint32_t minimumBid, uint32_t auctionEnd, const std::vector<std::vector<uint16_t>>& items, const std::vector<std::vector<uint16_t>>& storeItems, const std::vector<uint16_t>& highlights);
    void confirmCharacterTradeConfiguration(uint32_t minimumBid, uint32_t auctionEnd, const std::vector<std::vector<uint16_t>>& items, const std::vector<std::vector<uint16_t>>& storeItems, const std::vector<uint16_t>& highlights);

    void stashStowItem(const Position& position, const uint16_t itemId, const uint32_t count, const uint8_t stackpos, const uint8_t action);

    // highscore related
    void requestHighscore(uint8_t action, uint8_t category, uint32_t vocation, std::string_view world, const std::vector<uint8_t>& worldTypes, int8_t battlEye, uint16_t page, uint8_t linesPerPage);
    // 0xB1 of 15.40: see ProtocolGame::parseHighscores for the order handed to g_game.onProcessHighscores
    void processHighscore(const std::vector<std::string>& worlds, std::string_view selectedWorld,
                          const std::vector<uint8_t>& worldTypes, int8_t selectedBattlEye,
                          const std::vector<std::tuple<int32_t, std::string>>& vocations,
                          const std::vector<std::tuple<uint8_t, std::string>>& categories,
                          uint16_t page, uint16_t totalPages,
                          const std::vector<std::tuple<uint32_t, std::string, std::string, uint8_t, std::string, uint16_t, bool, uint64_t>>& highscores,
                          uint32_t entriesTs, int32_t selectedVocation, uint8_t selectedCategory, bool showTitleColumn,
                          int8_t selectedIndex, uint8_t valueType);
    void processHighscoreNoData();

    void requestBless();

    // quickLoot related
    void sendQuickLoot(const uint8_t variant, const ItemPtr& item);
    void requestQuickLootBlackWhiteList(uint8_t filter, uint16_t size, const std::vector<uint16_t>& listedItems);
    void openContainerQuickLoot(uint8_t action, uint8_t category, const Position& pos, uint16_t itemId, uint8_t stackpos, bool useMainAsFallback);

    void sendGmTeleport(const Position& pos);

    // cyclopedia related
    void inspectionNormalObject(const Position& position);
    void inspectionObject(Otc::InspectObjectTypes inspectionType, uint16_t itemId, uint8_t itemCount);
    void inspectCharacter(const uint32_t creatureId, const uint8_t tab);
    void requestBestiary();
    void requestBestiaryOverview(std::string_view catName, bool search = false, std::vector<uint16_t> raceIds = {});
    void requestBestiarySearch(uint16_t raceId);
    void requestSendBuyCharmRune(uint8_t action, uint8_t charmId, uint16_t raceId);
    void requestSendCharacterInfo(uint32_t playerId, Otc::CyclopediaCharacterInfoType_t characterInfoType, uint16_t entriesPerPage = 0, uint16_t page = 0);
    void requestSendCyclopediaHouseAuction(Otc::CyclopediaHouseAuctionType_t type, uint32_t houseId, uint32_t timestamp = 0, uint64_t bidValue = 0, std::string_view name = "");
    void requestBosstiaryInfo();
    void requestBossSlootInfo();
    void requestBossSlotAction(uint8_t action, uint32_t raceId);
    void sendStatusTrackerBestiary(uint16_t raceId, bool status);
    void sendOpenRewardWall();
    void requestOpenRewardHistory();
    void requestGetRewardDaily(const uint8_t bonusShrine, const std::map<uint16_t, uint8_t>& items);
    void sendRequestTrackerQuestLog(const std::vector<uint16_t>& missionIds, bool autoTrackNewQuests, bool autoUntrackCompletedQuests);
    void processCyclopediaCharacterOffenceStats(const CyclopediaCharacterOffenceStats& data);
    void processCyclopediaCharacterDefenceStats(const CyclopediaCharacterDefenceStats& data);
    void processCyclopediaCharacterMiscStats(const CyclopediaCharacterMiscStats& data);

    //whell of destiny 
    void openWheel(uint32_t playerId);
    void sendApplyWheelVessels(const std::vector<uint16_t>& slotPoints, const std::vector<int32_t>& vessels);
    void gemAction(uint8_t actionType, uint16_t param, uint8_t pos);

    void updateMapLatency() {
        if (!m_mapUpdateTimer.first) {
            m_mapUpdatedAt = m_mapUpdateTimer.second.ticksElapsed();
            m_mapUpdateTimer.first = true;
        }
    }

    auto getWalkMaxSteps() { return m_walkMaxSteps; }
    void setWalkMaxSteps(uint8_t v) { m_walkMaxSteps = v; }

private:

    LocalPlayerPtr m_localPlayer;
    CreaturePtr m_attackingCreature;
    CreaturePtr m_followingCreature;
    ProtocolGamePtr m_protocolGame;
    Timer m_dashTimer;
    Otc::ChaseModes m_chaseMode{ Otc::DontChase };
    Otc::PVPModes m_pvpMode{ Otc::WhiteDove };
    Otc::OperatingSystem_t m_clientCustomOs{ Otc::CLIENTOS_NONE };
    UnjustifiedPoints m_unjustifiedPoints;
    ScheduledEventPtr m_pingEvent;
    ScheduledEventPtr m_checkConnectionEvent;

    bool m_tileThingsLuaCallback{ false };
    bool m_online{ false };
    uint8_t m_bountyServerDifficulty{ 0 };
    bool m_bountyElite{ false };
    bool m_dead{ false };
    bool m_expertPvpMode{ false };
    bool m_pvpFramesAllowed{ false };
    bool m_showPvpFrames{ true };
    bool m_showCombatFrames{ true };
    bool m_showTargetFrame{ true };
    bool m_showTargetHighlight{ true };
    bool m_showLootHighlight{ true };
    bool m_connectionFailWarned{ false };
    bool m_scheduleLastWalk{ false };
    bool m_safeFight{ true };
    bool m_canReportBugs{ false };
    bool m_CanExivaOptions{ false };

    uint16_t m_mapUpdatedAt{ 0 };
    std::pair<uint16_t, Timer> m_mapUpdateTimer = { true, Timer{} };

    uint8_t m_walkMaxSteps{ 1 };
    uint8_t m_openPvpSituations{ 0 };
    uint16_t m_serverBeat{ 50 };
    uint16_t m_pingDelay{ 1000 };
    uint16_t m_protocolVersion{ 0 };
    uint16_t m_clientVersion{ 0 };
    uint32_t m_pingSent{ 0 };
    uint32_t m_pingReceived{ 0 };
    uint32_t m_seq{ 0 };
    bool m_manualSortMode{ false };
    uint16_t m_ownChannelId{ 0 }; // the private channel of the character, sent with an invite or an exclusion

    std::string m_characterName;
    std::string m_worldName;
    std::string m_clientSignature;
    std::bitset<Otc::LastGameFeature> m_features;
    std::bitset<Otc::LastGameFeature> m_serverFeatureMask;
    std::bitset<Otc::LastGameFeature> m_featuresBeforeServer;

    stdext::map<int, ContainerPtr> m_containers;
    stdext::map<int, Vip> m_vips;
    stdext::timer m_pingTimer;

    ticks_t m_ping{ -1 };
};

extern Game g_game;
