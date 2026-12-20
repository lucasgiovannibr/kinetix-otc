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

#include "animatedtext.h"
#include "attachedeffect.h"
#include "attachedeffectmanager.h"
#include "effect.h"
#include "game.h"
#include "gameconfig.h"
#include "item.h"
#include "localplayer.h"
#include "protocolgame.h"
#include "protocolcodes.h"
#include "luavaluecasts_client.h"
#include "map.h"
#include "mapview.h"
#include "missile.h"
#include "thingtype.h"
#include "thingtypemanager.h"
#include "tile.h"
#include "framework/core/eventdispatcher.h"
#include "framework/net/inputmessage.h"
#include "paperdollmanager.h"
#include "paperdoll.h"
#ifdef FRAMEWORK_SOUND
#include <framework/sound/soundmanager.h>
#endif
#include <fmt/format.h>
#include <framework/util/stats.h>

// 15.40 (client.exe 1406753f0 "item_e_tier"): the u8 tier follows the item id only when the item is classified
static uint8_t readTierIfClassified(const InputMessagePtr& msg, const uint16_t itemId)
{
    // ids out of the .dat range (made-up ids the official client accepts) carry no tier byte; tested first so
    // getThingType does not log "Invalid thing type client id" for each of them.
    if (!g_things.isValidDatId(itemId, ThingCategoryItem)) {
        return 0;
    }
    const auto& thing = g_things.getThingType(itemId, ThingCategoryItem);
    if (!thing || thing->getClassification() <= 0) {
        return 0;
    }
    return msg->getU8();
}

void ProtocolGame::parseTestBuffer(const std::string& buffer)
{
    // offline tests only (tests/lua): no connection, no game start. The readers that touch the local player get
    // the one of the game or, without a game, an empty one.
    const auto msg = std::make_shared<InputMessage>();
    msg->setBuffer(buffer);
    msg->setReadPos(msg->getReadPos() - buffer.size());
    if (!m_localPlayer) {
        m_localPlayer = g_game.getLocalPlayer();
        if (!m_localPlayer)
            m_localPlayer = std::make_shared<LocalPlayer>();
    }
    m_gameInitialized = true;
    parseMessage(msg);
}

void ProtocolGame::parseMessage(const InputMessagePtr& msg)
{
    int opcode = -1;
    int prevOpcode = -1;

    try {
        while (!msg->eof()) {
            opcode = msg->getU8();
            AutoStat s(STATS_PACKETS, [opcode] { return fmt::format("{} (0x{:02X})", opcode, opcode); });

            // the 0x32 opcode 0 (extended enable) may come after the 0x0F game start; sendExtendedOpcode queues until then.

            // try to parse in lua first
            const int readPos = msg->getReadPos();
            if (callLuaField<bool>("onOpcode", opcode, msg)) {
                continue;
            }
            msg->setReadPos(readPos);
            // restore read pos

            switch (opcode) {
                case Proto::GameServerLoginOrPendingState:
                    parsePendingGame(msg);
                    break;
                case Proto::GameServerSecondaryLogin:
                    parseSecondaryLogin(msg);
                    break;
                case Proto::GameServerTextForReport:
                    parseTextForReport(msg);
                    break;
                case Proto::GameServerEnterGame:
                    parseEnterGame(msg);
                    break;
                case Proto::GameServerLoginError:
                    parseLoginError(msg);
                    break;
                case Proto::GameServerLoginAdvice:
                    parseLoginAdvice(msg);
                    break;
                case Proto::GameServerLoginWait:
                    parseLoginWait(msg);
                    break;
                case Proto::GameServerLoginSuccess:
                    parseLogin(msg);
                    // until the 0x43 answer the client reads every packet in the official 15.40 format
                    sendOtcrHello();
                    break;
                case Proto::GameServerSessionEnd:
                    parseSessionEnd(msg);
                    break;
                case Proto::GameServerStoreButtonIndicators:
                    parseStoreButtonIndicators(msg);
                    break;
                case Proto::GameServerBugReport:
                    parseBugReport(msg);
                    break;
                case Proto::GameServerMultiOfflineTrainingDialog:
                    parseMultiOfflineTrainingDialog(msg);
                    break;
                case Proto::GameServerNpcChatWindow:
                    parseNpcChatWindow(msg);
                    break;
                case Proto::GameServerPingBack:
                case Proto::GameServerPing:
                    if (opcode == Proto::GameServerPing) {
                        parsePingBack(msg);
                    } else {
                        parsePing(msg);
                    }
                    break;
                case Proto::GameServerChallenge:
                    parseLoginChallenge(msg);
                    break;
                case Proto::GameServerDeath:
                    parseDeath(msg);
                    break;
                case Proto::GameServerSupplyStash:
                    parseSupplyStash(msg);
                    break;
                case Proto::GameServerSpecialContainer:
                    parseSpecialContainer(msg);
                    break;
                case Proto::GameServerPartyAnalyzer:
                    parsePartyAnalyzer(msg);
                    break;
                case Proto::GameServerExtendedOpcode: // otclient only
                    parseExtendedOpcode(msg);
                    break;
                case Proto::GameServerChangeMapAwareRange:
                    parseChangeMapAwareRange(msg);
                    break;
                case Proto::GameServerAttchedEffect:
                    parseAttachedEffect(msg);
                    break;
                case Proto::GameServerDetachEffect:
                    parseDetachEffect(msg);
                    break;
                case Proto::GameServerCreatureShader:
                    parseCreatureShader(msg);
                    break;
                case Proto::GameServerMapShader:
                    parseMapShader(msg);
                    break;
                case Proto::GameServerCreatureTyping:
                    parseCreatureTyping(msg);
                    break;
                case Proto::GameServerAttachedPaperdoll:
                    parseAttachedPaperdoll(msg);
                    break;
                case Proto::GameServerDetachPaperdoll:
                    parseDetachPaperdoll(msg);
                    break;
                case Proto::GameServerFeatures:
                    parseFeatures(msg);
                    break;
                case Proto::GameServerFloorDescription:
                    parseFloorDescription(msg);
                    break;
                case Proto::GameServerTaskBoard:
                    parseTaskBoardData(msg);
                    break;
                case Proto::GameServerWeaponProficiencyExperience:
                    parseWeaponProficiencyExperience(msg);
                    break;
                case Proto::GameServerImbuementDurations:
                    parseImbuementDurations(msg);
                    break;
                case Proto::GameServerPassiveCooldown:
                    parsePassiveCooldown(msg);
                    break;
                case Proto::GameServerBosstiaryData:
                    parseBosstiaryData(msg);
                    break;
                case Proto::GameServerBosstiarySlots:
                    parseBosstiarySlots(msg);
                    break;
                case Proto::GameServerSendClientCheck:
                    parseClientCheck(msg);
                    break;
                case Proto::GameServerFullMap:
                    parseMapDescription(msg);
                    break;
                case Proto::GameServerMapTopRow:
                    parseMapMoveNorth(msg);
                    break;
                case Proto::GameServerMapRightRow:
                    parseMapMoveEast(msg);
                    break;
                case Proto::GameServerMapBottomRow:
                    parseMapMoveSouth(msg);
                    break;
                case Proto::GameServerMapLeftRow:
                    parseMapMoveWest(msg);
                    break;
                case Proto::GameServerUpdateTile:
                    parseUpdateTile(msg);
                    break;
                case Proto::GameServerCreateOnMap:
                    parseTileAddThing(msg);
                    break;
                case Proto::GameServerChangeOnMap:
                    parseTileTransformThing(msg);
                    break;
                case Proto::GameServerDeleteOnMap:
                    parseTileRemoveThing(msg);
                    break;
                case Proto::GameServerMoveCreature:
                    parseCreatureMove(msg);
                    break;
                case Proto::GameServerOpenContainer:
                    parseOpenContainer(msg);
                    break;
                case Proto::GameServerCloseContainer:
                    parseCloseContainer(msg);
                    break;
                case Proto::GameServerCreateContainer:
                    parseContainerAddItem(msg);
                    break;
                case Proto::GameServerChangeInContainer:
                    parseContainerUpdateItem(msg);
                    break;
                case Proto::GameServerDeleteInContainer:
                    parseContainerRemoveItem(msg);
                    break;
                case Proto::GameServerBosstiaryInfo:
                    parseBosstiaryInfo(msg);
                    break;
                case Proto::GameServerTakeScreenshot:
                    parseClientEvent(msg);
                    break;
                case Proto::GameServerCyclopediaItemDetail:
                    parseCyclopediaItemDetail(msg);
                    break;
                case Proto::GameServerCharacterTradeConfiguration:
                    parseCharacterTradeConfiguration(msg);
                    break;
                case Proto::GameServerInspectionState:
                    parseInspectionState(msg);
                    break;
                case Proto::GameServerSetInventory:
                    parseAddInventoryItem(msg);
                    break;
                case Proto::GameServerDeleteInventory:
                    parseRemoveInventoryItem(msg);
                    break;
                case Proto::GameServerOpenNpcTrade:
                    parseOpenNpcTrade(msg);
                    break;
                case Proto::GameServerPlayerGoods:
                    parsePlayerGoods(msg);
                    break;
                case Proto::GameServerCloseNpcTrade:
                    parseCloseNpcTrade(msg);
                    break;
                case Proto::GameServerOwnTrade:
                    parseOwnTrade(msg);
                    break;
                case Proto::GameServerCounterTrade:
                    parseCounterTrade(msg);
                    break;
                case Proto::GameServerCloseTrade:
                    parseCloseTrade(msg);
                    break;
                case Proto::GameServerAmbient:
                    parseWorldLight(msg);
                    break;
                case Proto::GameServerGraphicalEffect:
                    parseMagicEffect(msg);
                    break;
                case Proto::GameServerRemoveGraphicalEffect:
                    parseRemoveMagicEffect(msg);
                    break;
                case Proto::GameServerMissleEffect:
                    parseAnthem(msg);
                    break;
                case Proto::GameServerItemClasses:
                    parseItemClasses(msg);
                    break;
                case Proto::GameServerForgeResult:
                    parseForgeResult(msg);
                    break;
                case Proto::GameServerTrappers:
                    parseOpenForge(msg);
                    break;
                case Proto::GameServerBrowseForgeHistory:
                    parseBrowseForgeHistory(msg);
                    break;
                case Proto::GameServerCloseForgeWindow:
                    parseCloseForgeWindow(msg);
                    break;
                case Proto::GameServerCreatureUpdate:
                    parseCreatureData(msg);
                    break;
                case Proto::GameServerCreatureHealth:
                    parseCreatureHealth(msg);
                    break;
                case Proto::GameServerCreatureLight:
                    parseCreatureLight(msg);
                    break;
                case Proto::GameServerCreatureOutfit:
                    parseCreatureOutfit(msg);
                    break;
                case Proto::GameServerCreatureSpeed:
                    parseCreatureSpeed(msg);
                    break;
                case Proto::GameServerCreatureSkull:
                    parseCreatureSkulls(msg);
                    break;
                case Proto::GameServerCreatureParty:
                    parseCreatureShields(msg);
                    break;
                case Proto::GameServerCreatureUnpass:
                    parseCreatureUnpass(msg);
                    break;
                case Proto::GameServerCreatureMarks:
                    parseCreaturesMark(msg);
                    break;
                case Proto::GameServerPlayerHelpers:
                    parseDepotSearchItems(msg);
                    break;
                case Proto::GameServerCreatureType:
                    parseCreatureType(msg);
                    break;
                case Proto::GameServerEditText:
                    parseEditText(msg);
                    break;
                case Proto::GameServerEditList:
                    parseEditList(msg);
                    break;
                case Proto::GameServerSendGameNews:
                    parseGameNews(msg);
                    break;
                case Proto::GameServerDepotSearchDetailList:
                    parseDepotSearchDetail(msg);
                    break;
                case Proto::GameServerCloseDepotSearch:
                    parseCloseDepotSearch(msg);
                    break;
                case Proto::GameServerSendBlessDialog:
                    parseBlessDialog(msg);
                    break;
                case Proto::GameServerBlessings:
                    parseBlessings(msg);
                    break;
                case Proto::GameServerPreset:
                    parsePreset(msg);
                    break;
                case Proto::GameServerPremiumTrigger:
                    parsePremiumTrigger(msg);
                    break;
                case Proto::GameServerPlayerDataBasic:
                    parsePlayerInfo(msg);
                    break;
                case Proto::GameServerPlayerData:
                    parsePlayerStats(msg);
                    break;
                case Proto::GameServerPlayerSkills:
                    parsePlayerSkills(msg);
                    break;
                case Proto::GameServerPlayerState:
                    parsePlayerState(msg);
                    break;
                case Proto::GameServerClearTarget:
                    parsePlayerCancelAttack(msg);
                    break;
                case Proto::GameServerSpellDelay:
                    parseSpellCooldown(msg);
                    break;
                case Proto::GameServerSpellGroupDelay:
                    parseSpellGroupCooldown(msg);
                    break;
                case Proto::GameServerUnlockedSpells:
                    parseUnlockedSpells(msg);
                    break;
                case Proto::GameServerSpellDataModification:
                    parseSpellDataModification(msg);
                    break;
                case Proto::GameServerMultiUseDelay:
                    parseMultiUseCooldown(msg);
                    break;
                case Proto::GameServerPlayerModes:
                    parsePlayerModes(msg);
                    break;
                case Proto::GameServerSetStoreDeepLink:
                    parseSetStoreDeepLink(msg);
                    break;
                case Proto::GameServerSendRestingAreaState:
                    parseRestingAreaState(msg);
                    break;
                case Proto::GameServerTalk:
                    parseTalk(msg);
                    break;
                case Proto::GameServerChannels:
                    parseChannelList(msg);
                    break;
                case Proto::GameServerOpenChannel:
                    parseOpenChannel(msg);
                    break;
                case Proto::GameServerOpenPrivateChannel:
                    parseOpenPrivateChannel(msg);
                    break;
                case Proto::GameServerExperienceTracker:
                    parseExperienceTracker(msg);
                    break;
                case Proto::GameServerOutfitMemorial:
                    parseOutfitMemorial(msg);
                    break;
                case Proto::GameServerHighscores:
                    parseHighscores(msg);
                    break;
                case Proto::GameServerOpenOwnChannel:
                    parseOpenOwnPrivateChannel(msg);
                    break;
                case Proto::GameServerCloseChannel:
                    parseCloseChannel(msg);
                    break;
                case Proto::GameServerTextMessage:
                    parseTextMessage(msg);
                    break;
                case Proto::GameServerCancelWalk:
                    parseCancelWalk(msg);
                    break;
                case Proto::GameServerWalkWait:
                    parseWalkWait(msg);
                    break;
                case Proto::GameServerUnjustifiedStats:
                    parseUnjustifiedStats(msg);
                    break;
                case Proto::GameServerPvpSituations:
                    parsePvpSituations(msg);
                    break;
                case Proto::GameServerBestiaryRefreshTracker:
                    parseBestiaryTracker(msg);
                    break;
                case Proto::GameServerTaskHuntingBasicData:
                    parseTaskHuntingBasicData(msg);
                    break;
                case Proto::GameServerTaskHuntingData:
                    parseShapedPerkReshapeOffers(msg);
                    break;
                case Proto::GameServerBosstiaryCooldownTimer:
                    parseBosstiaryCooldownTimer(msg);
                    break;
                case Proto::GameServerFloorChangeUp:
                    parseFloorChangeUp(msg);
                    break;
                case Proto::GameServerFloorChangeDown:
                    parseFloorChangeDown(msg);
                    break;
                case Proto::GameServerLootContainers:
                    parseLootContainers(msg);
                    break;
                case Proto::GameServerMonkData:
                    parseMonkData(msg);
                    break;
                case Proto::GameServerCyclopediaHouseAuctionMessage:
                    parseCyclopediaHouseAuctionMessage(msg);
                    break;
                case Proto::GameServerWeaponProficiencyInfo:
                    parseWeaponProficiencyInfo(msg);
                    break;
                case Proto::GameServerCyclopediaHousesInfo:
                    parseCyclopediaHousesInfo(msg);
                    break;
                case Proto::GameServerCyclopediaHouseList:
                    parseCyclopediaHouseList(msg);
                    break;
                case Proto::GameServerChooseOutfit:
                    parseOpenOutfitWindow(msg);
                    break;
                case Proto::GameServerExivaRestrictions:
                    parseExivaRestrictions(msg);
                    break;
                case Proto::GameServerSendUpdateImpactTracker:
                    parseUpdateImpactTracker(msg);
                    break;
                case Proto::GameServerSendItemsPrice:
                    parseItemsPrice(msg);
                    break;
                case Proto::GameServerSendUpdateSupplyTracker:
                    parseUpdateSupplyTracker(msg);
                    break;
                case Proto::GameServerSendUpdateLootTracker:
                    parseUpdateLootTracker(msg);
                    break;
                case Proto::GameServerQuestTracker:
                    parseQuestTracker(msg);
                    break;
                case Proto::GameServerKillTracker:
                    parseKillTracker(msg);
                    break;
                case Proto::GameServerVipAdd:
                    parseVipAdd(msg);
                    break;
                case Proto::GameServerVipState:
                    parseVipState(msg);
                    break;
                case Proto::GameServerVipLogout:
                    parseVipLogout(msg);
                    break;
                case Proto::GameServerBestiaryRaces:
                    parseBestiaryRaces(msg);
                    break;
                case Proto::GameServerBestiaryOverview:
                    parseBestiaryOverview(msg);
                    break;
                case Proto::GameServerBestiaryMonsterData:
                    parseBestiaryMonsterData(msg);
                    break;
                case Proto::GameServerBestiaryCharmsData:
                    parseBestiaryCharmsData(msg);
                    break;
                case Proto::GameServerBestiaryEntryChanged:
                    parseBestiaryEntryChanged(msg);
                    break;
                case Proto::GameServerCyclopediaCharacterInfoData:
                    parseCyclopediaCharacterInfo(msg);
                    break;
                case Proto::GameServerTutorialHint:
                    parseTutorialHint(msg);
                    break;
                case Proto::GameServerAutomapFlag:
                    parseAutomapFlag(msg);
                    break;
                case Proto::GameServerSendDailyRewardCollectionState:
                    parseDailyRewardCollectionState(msg);
                    break;
                case Proto::GameServerCoinBalance:
                    parseCoinBalance(msg);
                    break;
                case Proto::GameServerStoreError:
                    parseStoreError(msg);
                    break;
                case Proto::GameServerRequestPurchaseData:
                    parseRequestPurchaseData(msg);
                    break;
                case Proto::GameServerSendOpenRewardWall:
                    parseOpenRewardWall(msg);
                    break;
                case Proto::GameServerSendRewardHistory:
                    parseRewardHistory(msg);
                    break;
                case Proto::GameServerSendPreyFreeRerolls: // || Proto::GameServerSendBosstiaryEntryChanged
                    parseBosstiaryEntryChanged(msg);
                    break;
                case Proto::GameServerSendPreyTimeLeft:
                    parsePreyTimeLeft(msg);
                    break;
                case Proto::GameServerSendPreyData:
                    parsePreyData(msg);
                    break;
                case Proto::GameServerSendPreyRerollPrice:
                    parsePreyRerollPrice(msg);
                    break;
                case Proto::GameServerSendShowDescription:
                    parseShowDescription(msg);
                    break;
                case Proto::GameServerSendImbuementWindow:
                    parseImbuementWindow(msg);
                    break;
                case Proto::GameServerSendCloseImbuementWindow:
                    parseCloseImbuementWindow(msg);
                    break;
                case Proto::GameServerSendError:
                    parseError(msg);
                    break;
                case Proto::GameServerResourceBalance:
                    parseResourceBalance(msg);
                    break;
                case Proto::GameServerWorldTime:
                    parseWorldTime(msg);
                    break;
                case Proto::GameServerQuestLog:
                    parseQuestLog(msg);
                    break;
                case Proto::GameServerQuestLine:
                    parseQuestLine(msg);
                    break;
                case Proto::GameServerCoinBalanceUpdating:
                    parseCoinBalanceUpdating(msg);
                    break;
                case Proto::GameServerChannelEvent:
                    parseChannelEvent(msg);
                    break;
                case Proto::GameServerItemInfo:
                    parseItemInfo(msg);
                    break;
                case Proto::GameServerPlayerInventory:
                    parsePlayerInventory(msg);
                    break;
                case Proto::GameServerMarketEnter:
                    parseMarketEnter(msg);
                    break;
                case Proto::GameServerMarketDetail:
                    parseMarketDetail(msg);
                    break;
                case Proto::GameServerMarketBrowse:
                    parseMarketBrowse(msg);
                    break;
                case Proto::GameServerModalDialog:
                    parseModalDialog(msg);
                    break;
                case Proto::GameServerStore:
                    parseStore(msg);
                    break;
                case Proto::GameServerStoreOffers:
                    parseStoreOffers(msg);
                    break;
                case Proto::GameServerStoreTransactionHistory:
                    parseStoreTransactionHistory(msg);
                    break;
                case Proto::GameServerStoreCompletePurchase:
                    parseCompleteStorePurchase(msg);
                    break;
                case Proto::GameServerOpenWheelWindow: // 0x5F
                    parseOpenWheelWindow(msg);
                    break;
                case Proto::GameServerGemAtelierResponse: // 0xC5
                    parseGemAtelierResponse(msg);
                    break;
                case Proto::GameServerConfigureCreaturePodium: // 0xC2
                    parseConfigureCreaturePodium(msg);
                    break;
                // 15.40 (client.exe): official opcodes the server may send; read in full so the rest of the
                // message is not dropped.
                case Proto::GameServerKeyframeBegin: // 0x01, opcode only
                case Proto::GameServerKeyframeEnd: // 0x02, opcode only
                case Proto::GameServerStop: // 0xBC, opcode only; effect on the walk ASSUMED(15.40): nothing done
                    break;
                case Proto::GameServerExivaSuppressed: // 0xC9, opcode only: the button of the Exiva Options blinks
                    g_lua.callGlobalField("g_game", "onExivaSuppressed");
                    break;
                case Proto::GameServerSessionCreatureData: // 0x03: creature structure as 0x61, no u16 prefix
                    getCreature(msg, Proto::UnknownCreature);
                    break;
                case Proto::GameServerSessionDumpStart: { // 0x04: u32, u16, 3 x double (u8 precision + u32)
                    msg->getU32();
                    msg->getU16();
                    msg->getDouble();
                    msg->getDouble();
                    msg->getDouble();
                    break;
                }
                case Proto::GameServerSessionDumpMarker: { // 0x05: u8; when 0, a bool
                    if (msg->getU8() == 0)
                        msg->getU8();
                    break;
                }
                case Proto::GameServerEditGuildMessage: { // 0xAE, 15.40 (client.exe 140662060): string16 guild message
                    const auto& text = msg->getString();
                    g_lua.callGlobalField("g_game", "onEditGuildMessage", text);
                    break;
                }
                case Proto::GameServerSendCloseRewardWall: // 0xE3, opcode only
                    g_lua.callGlobalField("g_game", "onCloseRewardWall");
                    break;
                case Proto::GameServerMarketLeave: // 0xF7, opcode only
                    g_lua.callGlobalField("g_game", "onMarketLeave");
                    break;
                default: {
                    const auto unreadSize = msg->getUnreadSize();
                    const auto previewSize = std::min<size_t>(unreadSize, 32);
                    const auto remainingBytes = msg->peekBytes(previewSize);

                    std::stringstream hexDump;
                    for (const auto byte : remainingBytes) {
                        hexDump << fmt::format("{:02X} ", byte);
                    }

                    g_logger.warning(
                        "[{}] Unhandled opcode 0x{:02X} ({}) with {} unread bytes; previous opcode: 0x{:02X} ({}); next bytes: {}",
                        g_game.getClientVersion(), opcode, opcode, unreadSize, prevOpcode, prevOpcode, hexDump.str());
                    // getMessageSize() is the message body length, not an absolute read position.
                    // Passing it to setReadPos() leaves eof() permanently false (readPos - headerPos
                    // stays below messageSize because headerPos > 0), so the enclosing while (!eof())
                    // loop keeps parsing past the end of the message -> busy loop / OOM on any unknown
                    // opcode. Skip the remaining bytes instead so eof() is reached and parsing stops.
                    msg->skipBytes(static_cast<uint16_t>(unreadSize));
                    break;
                }
            }
            prevOpcode = opcode;
        }
    } catch (const stdext::exception& e) {
        const auto unread = msg->getUnreadSize();
        const auto readPos = msg->getReadPos();
        const auto remainingBytes = msg->peekBytes(unread);

        std::stringstream hexDump;
        for (const auto byte : remainingBytes) {
            hexDump << fmt::format("{:02X} ", byte);
        }

        g_logger.error(
            "ProtocolGame parse message exception ({} bytes, {} unread at pos {}, last opcode: 0x{:02X} ({:d}), prev opcode: 0x{:02X} ({:d}), protocol: {}): {}\n"
            "Next unread bytes: {}\n",
            msg->getMessageSize(),
            unread,
            readPos,
            opcode, opcode,
            prevOpcode, prevOpcode,
            g_game.getProtocolVersion(),
            e.what(),
            hexDump.str()
        );

        std::ofstream packet("packet.log", std::ios::app);
        if (!packet.is_open()) {
            return;
        }

        packet << fmt::format(
            "[EXCEPTION] {} unread bytes at pos: {}, protocol: {}, current: 0x{:02X} ({:d}), prev: 0x{:02X} ({:d}), error: {}\nBytes: {}\n",
            unread, readPos,
            g_game.getProtocolVersion(),
            opcode, opcode,
            prevOpcode, prevOpcode,
            e.what(),
            hexDump.str()
        );
    }
}

void ProtocolGame::parseLogin(const InputMessagePtr& msg) const
{
    const uint32_t playerId = msg->getU32();
    const uint16_t serverBeat = msg->getU16();

    Creature::speedA = msg->getDouble();
    Creature::speedB = msg->getDouble();
    Creature::speedC = msg->getDouble();

    bool canReportBugs = false;

    // Official 15.40 client (FUN_14065f3e0): two bools after the speed doubles; the Canary sends both only in Open PvP.
    const bool pvpFramesAllowed = msg->getU8() != 0; // can change pvp frame option
    g_game.setPvpFramesAllowed(pvpFramesAllowed);

    const bool expertModeEnabled = msg->getU8() != 0; // expert mode buttons
    g_game.setExpertPvpMode(expertModeEnabled);

    // URL to ingame store images
    std::string url = msg->getString();

    // premium coin package size
    // e.g you can only buy packs of 25, 50, 75, .. coins in the market
    const uint16_t coinsPacketSize = msg->getU16();
    g_lua.callGlobalField("g_game", "onStoreInit", url, coinsPacketSize);

    const bool exivaEnabled = static_cast<bool>(msg->getU8());// exiva button enabled (bool)
    g_game.setCanExivaOptions(exivaEnabled);

    m_localPlayer->setId(playerId);
    g_game.setServerBeat(serverBeat);
    g_game.setCanReportBugs(canReportBugs);

    g_game.processLogin();
}

void ProtocolGame::parseBugReport(const InputMessagePtr& msg)
{
    // 15.40 (official 0x1A, BugReportDialog.qml): 0x00 allows bug reports, 0x01 turns them off
    const bool canReportBugs = msg->getU8() == 0;
    g_game.setCanReportBugs(canReportBugs);
}

void ProtocolGame::parseMultiOfflineTrainingDialog(const InputMessagePtr& /*msg*/)
{
    m_localPlayer->openMultiOfflineTrainingDialog();
}

void ProtocolGame::parseNpcChatWindow(const InputMessagePtr& msg)
{
    const uint8_t status = msg->getU8();
    if (status != 0) {
        g_lua.callGlobalField("g_game", "onNpcChatWindowClose");
        return;
    }
    NpcChatWindowData data;

    const uint8_t npcCount = msg->getU8();
    data.npcIds.reserve(npcCount);
    for (auto i = 0; std::cmp_less(i, npcCount); ++i) {
        data.npcIds.push_back(msg->getU32());
    }

    const uint8_t buttonCount = msg->getU8();
    data.buttons.reserve(buttonCount);
    for (auto i = 0; std::cmp_less(i, buttonCount); ++i) {
        NpcButton button;
        button.id = msg->getU8();
        button.text = msg->getString();
        data.buttons.push_back(button);
    }

    g_lua.callGlobalField("g_game", "onNpcChatWindow", data);
}

void ProtocolGame::parsePendingGame(const InputMessagePtr&)
{
    //set player to pending game state
    g_game.processPendingGame();
}

void ProtocolGame::parseEnterGame(const InputMessagePtr&)
{
    //set player to entered game state
    g_game.processEnterGame();

    if (!m_gameInitialized) {
        g_game.processGameStart();
        m_gameInitialized = true;
    }
}

void ProtocolGame::parseStoreButtonIndicators(const InputMessagePtr& msg)
{
    // 15.40 (official 0x19: two bools): the "sale" and "new" flags over the Store button of the main panel
    const bool isSaleBannerVisible = msg->getU8() != 0;
    const bool isNewBannerVisible = msg->getU8() != 0;
    g_lua.callGlobalField("g_game", "onStoreButtonIndicators", isSaleBannerVisible, isNewBannerVisible);
}

void ProtocolGame::parseSetStoreDeepLink(const InputMessagePtr& msg)
{
    // 15.40 (official 0xA8, function 140661190): where the Store button of the main panel opens the Store. The body is
    // the same target the client sends in 0xFB (sendRequestStoreOffers and friends): an action type, its data, then two u8.
    // ASSUMED(15.40): the meaning of each type and of the two trailing u8 comes from that 0xFB layout (Store_Type_Actions_t,
    // sort order, service type); the official reader only gives the byte layout.
    const uint8_t actionType = msg->getU8();
    uint32_t value = 0;
    std::string text;
    std::string subText;
    switch (actionType) {
        case Otc::Store_Type_Actions_t::OPEN_PREMIUM_BOOST:
        case Otc::Store_Type_Actions_t::OPEN_USEFUL_THINGS:
            value = msg->getU8();
            break;
        case Otc::Store_Type_Actions_t::OPEN_CATEGORY:
            text = msg->getString(); // category
            subText = msg->getString(); // subcategory
            break;
        case Otc::Store_Type_Actions_t::OPEN_OFFER:
            value = msg->getU32(); // offer id
            break;
        case Otc::Store_Type_Actions_t::OPEN_SEARCH:
            text = msg->getString(); // search text
            break;
        default: // OPEN_HOME and unknown types carry nothing
            break;
    }
    const uint8_t sortOrder = msg->getU8();
    const uint8_t serviceType = msg->getU8();
    g_lua.callGlobalField("g_game", "onStoreDeepLink", actionType, value, text, subText, sortOrder, serviceType);
}

void ProtocolGame::parseBlessings(const InputMessagePtr& msg) const
{
    const uint16_t blessings = msg->getU16(); // glowing effect indicator
    uint8_t blessVisualState = 0;
    blessVisualState = msg->getU8(); // 1 = Disabled | 2 = normal | 3 = green
    m_localPlayer->setBlessings(blessings, blessVisualState);
}

void ProtocolGame::parsePreset(const InputMessagePtr& msg)
{
    msg->getU32(); // preset
}

namespace
{
    // 0xE1 data for Lua (g_game.onRequestPurchaseData). Field names follow CharacterWorldTransferDialog.qml and
    // MainCharacterChangeDialog.qml and the client.en.qm texts; the order of the fields is ASSUMED(15.40).
    struct PurchaseDataWorld
    {
        std::string name;
        bool premiumOnly{ false }; // ASSUMED(15.40): bool +0x20 ("characterworldtransfer_world_premium")
        bool locked{ false };      // ASSUMED(15.40): bool +0x21 (lockedForTransfer, "..._world_locked")
        uint8_t pvpType{ 0 };      // ASSUMED(15.40): u8 +0x24 (the %2 of "..._world_name_detail")
    };

    struct PurchaseDataCharacter
    {
        std::string name;     // ASSUMED(15.40): characterName column
        std::string world;    // ASSUMED(15.40): worldName column
        std::string vocation; // ASSUMED(15.40): vocation column
        uint16_t level{ 0 };  // ASSUMED(15.40): u16 +0x30, level column
    };

    struct RequestPurchaseData
    {
        uint8_t type{ 0 };
        bool express{ false }; // ASSUMED(15.40): bool +0x30 (isExpressWorldTransfer)
        std::vector<PurchaseDataWorld> worlds;
        // ASSUMED(15.40): bools +0x18..+0x1c, true = condition met; the order is unknown (texts: black skull,
        // red skull, guild leader, house owner, Tibia Coin auctions)
        std::vector<bool> conditions;
        std::vector<PurchaseDataCharacter> characters;
        std::string text;
    };

    int push_luavalue(const RequestPurchaseData& data)
    {
        g_lua.createTable(0, 4);
        if (data.type == 2) {
            g_lua.pushBoolean(data.express);
            g_lua.setField("express");

            g_lua.createTable(static_cast<int>(data.worlds.size()), 0);
            for (size_t i = 0; i < data.worlds.size(); ++i) {
                const auto& world = data.worlds[i];
                g_lua.createTable(0, 4);
                g_lua.pushString(world.name);
                g_lua.setField("name");
                g_lua.pushBoolean(world.premiumOnly);
                g_lua.setField("premiumOnly");
                g_lua.pushBoolean(world.locked);
                g_lua.setField("locked");
                g_lua.pushInteger(world.pvpType);
                g_lua.setField("pvpType");
                g_lua.rawSeti(static_cast<int>(i + 1));
            }
            g_lua.setField("worlds");

            g_lua.createTable(static_cast<int>(data.conditions.size()), 0);
            for (size_t i = 0; i < data.conditions.size(); ++i) {
                g_lua.pushBoolean(data.conditions[i]);
                g_lua.rawSeti(static_cast<int>(i + 1));
            }
            g_lua.setField("conditions");
        } else if (data.type == 4) {
            g_lua.createTable(static_cast<int>(data.characters.size()), 0);
            for (size_t i = 0; i < data.characters.size(); ++i) {
                const auto& character = data.characters[i];
                g_lua.createTable(0, 4);
                g_lua.pushString(character.name);
                g_lua.setField("name");
                g_lua.pushString(character.world);
                g_lua.setField("world");
                g_lua.pushString(character.vocation);
                g_lua.setField("vocation");
                g_lua.pushInteger(character.level);
                g_lua.setField("level");
                g_lua.rawSeti(static_cast<int>(i + 1));
            }
            g_lua.setField("characters");
        } else if (data.type == 6) {
            g_lua.pushString(data.text);
            g_lua.setField("text");
        }
        return 1;
    }
}

// 0xE1 REQUESTPURCHASEDATA, 15.40 (client.exe 14066f4e0): u32 offer id, bool, u8 type; type 2 (world transfer):
// bool, u8 n {string16 world, bool, bool, u8}, 5 bools; type 4 (main character change): u8 n {string16, string16,
// string16, u16}; type 6: string16. Other types end after the u8.
void ProtocolGame::parseRequestPurchaseData(const InputMessagePtr& msg)
{
    const uint32_t offerId = msg->getU32();
    const bool flag = msg->getU8() != 0; // ASSUMED(15.40): bool +0x40, meaning unknown
    RequestPurchaseData data;
    data.type = msg->getU8();

    if (data.type == 2) {
        data.express = msg->getU8() != 0;
        const uint8_t worldCount = msg->getU8();
        data.worlds.reserve(worldCount);
        for (auto i = 0; i < worldCount; ++i) {
            PurchaseDataWorld world;
            world.name = msg->getString();
            world.premiumOnly = msg->getU8() != 0;
            world.locked = msg->getU8() != 0;
            world.pvpType = msg->getU8();
            data.worlds.emplace_back(std::move(world));
        }
        for (auto i = 0; i < 5; ++i) {
            data.conditions.push_back(msg->getU8() != 0);
        }
    } else if (data.type == 4) {
        const uint8_t characterCount = msg->getU8();
        data.characters.reserve(characterCount);
        for (auto i = 0; i < characterCount; ++i) {
            PurchaseDataCharacter character;
            character.name = msg->getString();
            character.world = msg->getString();
            character.vocation = msg->getString();
            character.level = msg->getU16();
            data.characters.emplace_back(std::move(character));
        }
    } else if (data.type == 6) {
        data.text = msg->getString();
    }

    g_lua.callGlobalField("g_game", "onRequestPurchaseData", offerId, flag, data.type, data);
}

void ProtocolGame::parseResourceBalance(const InputMessagePtr& msg) const
{
    auto type = static_cast<Otc::ResourceTypes_t>(msg->getU8());
    uint64_t value;
    switch (type) {
        // 15.40 (client.exe): 0x59 is read as s32 and belongs to the reward wall storage, next to the Instant
        // Reward Access and the jokers. ASSUMED(15.40): that it is the Cosmetic Tokens balance. The Lua modules
        // keep reading it under the id the fork used before 15.40.
        case Otc::RESOURCE_COSMETIC_TOKENS_1540:
            value = msg->getU32();
            type = Otc::RESOURCE_COSMETIC_TOKENS;
            break;
        // 14.10+
        case Otc::RESOURCE_CHARM:
        case Otc::RESOURCE_MINOR_CHARM:
        case Otc::RESOURCE_MAX_CHARM:
        case Otc::RESOURCE_MAX_MINOR_CHARM:
        // 15.13+
        case Otc::RESOURCE_BOUNTY_POINTS:
        case Otc::RESOURCE_SOULSEALS:
        // 15.40 (client.exe 14066c630): 0x3C, 0x50 and 0x58 are s32 as well
        case Otc::RESOURCE_NPC_STORAGE_TRADE:
        case Otc::RESOURCE_WHEEL_POINTS:
        case Otc::RESOURCE_ELITE_BOUNTY_POINTS:
            value = msg->getU32();
            break;
        // 15.40 (client.exe 14066c630): 0x5A is an s32 resource of the server. ASSUMED(15.40): its meaning is not
        // known; the id 0x5A is used inside this client for the normal Tibia Coins of 0xDF, so it is not stored.
        case Otc::RESOURE_COIN_NORMAL:
            msg->getU32();
            return;
        default:
            value = msg->getU64();
            break;
    }
    m_localPlayer->setResourceBalance(type, value);
}

void ProtocolGame::parseWorldTime(const InputMessagePtr& msg)
{
    const uint8_t hour = msg->getU8();
    const uint8_t min = msg->getU8();
    g_lua.callGlobalField("g_game", "onChangeWorldTime", hour, min);
}

void ProtocolGame::parseStore(const InputMessagePtr& msg) const
{

    const uint16_t categoryCount = msg->getU16();
    std::vector<StoreCategory> categories;

    for (auto i = 0; i < categoryCount; ++i) {
        StoreCategory category;
        category.name = msg->getString();

        category.state = msg->getU8();

        const uint8_t iconCount = msg->getU8();
        for (auto j = 0; j < iconCount; ++j) {
            category.icons.push_back(msg->getString());
        }

        category.parent = msg->getString();
        categories.push_back(category);
    }
    // 15.40 (client.exe 14066e6a0): the message ends with the list, no bytes after it

    std::vector<StoreCategory> organizedCategories;

    for (const auto& category : categories) {
        if (category.parent.empty()) {
            StoreCategory mainCategory = category;
            mainCategory.subCategories.clear();

            for (const auto& subCategory : categories) {
                if (subCategory.parent == category.name) {
                    mainCategory.subCategories.push_back(subCategory);
                }
            }

            organizedCategories.push_back(mainCategory);

            for (const auto& subCategory : mainCategory.subCategories) {
                organizedCategories.push_back(subCategory);
            }
        }
    }

    g_lua.callGlobalField("g_game", "onParseStoreGetCategories", organizedCategories);
}

void ProtocolGame::parseCoinBalance(const InputMessagePtr& msg) const
{
    const bool update = static_cast<bool>(msg->getU8());
    if (update) {
        // amount of coins that can be used to buy prodcuts
        // in the ingame store
        const uint32_t coins = msg->getU32(); // coins
        m_localPlayer->setResourceBalance(Otc::RESOURE_COIN_NORMAL, coins);

        // amount of coins that can be sold in market
        // or be transfered to another player
        const uint32_t transferrableCoins = msg->getU32(); // transferableCoins
        m_localPlayer->setResourceBalance(Otc::RESOURE_COIN_TRANSFERRABLE, transferrableCoins);

        const uint32_t auctionCoins = msg->getU32();
        m_localPlayer->setResourceBalance(Otc::RESOURE_COIN_AUCTION, auctionCoins);

        // the Store recalculates what can be bought from these two balances
        g_lua.callGlobalField("g_game", "onParseStoreGetCoin", coins, transferrableCoins);
    }
}

void ProtocolGame::parseCoinBalanceUpdating(const InputMessagePtr& msg)
{
    // 15.40 (client.exe 14066fca0): 0xF2 is only a bool; the balance comes in the 0xDF that follows
    const bool updating = msg->getU8() != 0;
    g_lua.callGlobalField("g_game", "onStoreBalanceUpdating", updating);
}

void ProtocolGame::parseCompleteStorePurchase(const InputMessagePtr& msg) const
{
    msg->getU8();
    const auto& purchaseStatus = msg->getString();
    g_lua.callGlobalField("g_game", "onParseStoreGetPurchaseStatus", purchaseStatus);
}

void ProtocolGame::parseStoreTransactionHistory(const InputMessagePtr& msg) const
{
    uint32_t currentPage;
    uint32_t pageCount;
    currentPage = msg->getU32();
    pageCount = msg->getU32();

    const uint8_t entries = msg->getU8();
    // time, mode, amount, coin type, description, transaction id, has details
    std::vector<std::tuple<uint32_t, uint8_t, int32_t, uint8_t, std::string, uint32_t, uint8_t>> historyData;
    for (auto i = 0; i < entries; ++i) {
        const uint32_t transactionId = msg->getU32();
        const uint32_t time = msg->getU32();
        const uint8_t mode = msg->getU8(); //0 = normal, 1 = gift, 2 = refund
        const uint32_t rawAmount = msg->getU32();
        int32_t amount;
        if (rawAmount > INT32_MAX) {
            amount = -static_cast<int32_t>(UINT32_MAX - rawAmount + 1);
        } else {
            amount = static_cast<int32_t>(rawAmount);
        }
        const uint8_t coinType = msg->getU8(); // 0 = transferable tibia coin, 1 = normal tibia coin
        const auto& productName = msg->getString();
        const uint8_t details = msg->getU8();
        historyData.emplace_back(time, mode, amount, coinType, productName, transactionId, details);
    }

    g_lua.callGlobalField("g_game", "onParseStoreGetHistory", currentPage, pageCount, historyData);
}

namespace
{
    // 15.40 (client.exe 140657e70): look of a Store product, used by the offer and by each bundle entry
    StoreVisual readStoreVisual(const InputMessagePtr& msg)
    {
        StoreVisual visual;
        visual.type = msg->getU8();
        switch (visual.type) {
            case Otc::GameStoreInfoType_t::SHOW_NONE:
                visual.icon = msg->getString();
                break;
            case Otc::GameStoreInfoType_t::SHOW_MOUNT:
            case Otc::GameStoreInfoType_t::SHOW_ITEM:
                visual.id = msg->getU16();
                break;
            case Otc::GameStoreInfoType_t::SHOW_OUTFIT:
                visual.id = msg->getU16();
                visual.head = msg->getU8();
                visual.body = msg->getU8();
                visual.legs = msg->getU8();
                visual.feet = msg->getU8();
                break;
            case Otc::GameStoreInfoType_t::SHOW_HIRELING:
                visual.sex = msg->getU8();
                visual.maleOutfitId = msg->getU16();
                visual.femaleOutfitId = msg->getU16();
                visual.head = msg->getU8();
                visual.body = msg->getU8();
                visual.legs = msg->getU8();
                visual.feet = msg->getU8();
                break;
            default:
                break; // the official client reads nothing for other types
        }
        return visual;
    }

    // 15.40 (official 0xFC): u16 n x {string16 name, look}
    std::vector<StoreBundleEntry> readStoreBundle(const InputMessagePtr& msg, const uint16_t count)
    {
        std::vector<StoreBundleEntry> bundle;
        bundle.reserve(count);
        for (auto i = 0; i < count; ++i) {
            StoreBundleEntry entry;
            entry.name = msg->getString();
            entry.visual = readStoreVisual(msg);
            bundle.push_back(std::move(entry));
        }
        return bundle;
    }
}

void ProtocolGame::parseStoreOffers(const InputMessagePtr& msg)
{
    StoreData storeData;
    storeData.categoryName = msg->getString();
    storeData.redirectId = msg->getU32();

    msg->getU8(); //  -- sort by 0 - most popular, 1 - alphabetically, 2 - newest
    const uint8_t dropMenuShowAll = msg->getU8();
    for (auto i = 0; i < dropMenuShowAll; ++i) {
        const auto& menu = msg->getString();
        storeData.menuFilter.push_back(menu);
    }

    uint16_t stringLength = msg->getU16();
    msg->skipBytes(stringLength); // tfs send string , canary send u16

    const uint16_t disableReasonsSize = msg->getU16();

    for (auto i = 0; i < disableReasonsSize; ++i) {
        const auto& reason = msg->getString();
        storeData.disableReasons.push_back(reason);
    }

    const uint16_t offersCount = msg->getU16();
    if (storeData.categoryName == "Home") {
        for (auto i = 0; i < offersCount; ++i) {
            HomeOffer offer;
            offer.name = msg->getString();
            offer.unknownByte = msg->getU8();
            offer.id = msg->getU32();
            offer.unknownU16 = msg->getU16();
            offer.price = msg->getU32();
            offer.coinType = msg->getU8();

            const uint8_t hasDisabledReason = msg->getU8();
            if (hasDisabledReason == 1) {
                offer.disabled = true;
                msg->skipBytes(1);
                offer.disabledReasonIndex = msg->getU16();
            }

            offer.unknownByte2 = msg->getU8();
            if (offer.unknownByte2 == Otc::GameStoreInfoStatesType_t::STATE_SALE) {
                offer.validUntil = msg->getU32();
                offer.basePrice = msg->getU32();
            }
            offer.acceptsTokens = msg->getU8() != 0;
            offer.type = msg->getU8();

            if (offer.type == Otc::GameStoreInfoType_t::SHOW_NONE) {
                offer.icon = msg->getString();
            } else if (offer.type == Otc::GameStoreInfoType_t::SHOW_MOUNT) {
                offer.mountClientId = msg->getU16();
            } else if (offer.type == Otc::GameStoreInfoType_t::SHOW_ITEM) {
                offer.itemType = msg->getU16();
            } else if (offer.type == Otc::GameStoreInfoType_t::SHOW_OUTFIT) {
                offer.sexId = msg->getU16();
                offer.outfit.lookHead = msg->getU8();
                offer.outfit.lookBody = msg->getU8();
                offer.outfit.lookLegs = msg->getU8();
                offer.outfit.lookFeet = msg->getU8();
            }

            offer.tryOnType = msg->getU8();
            offer.collection = msg->getU16();
            offer.popularityScore = msg->getU16();
            offer.stateNewUntil = msg->getU32();
            offer.userConfiguration = msg->getU8();
            offer.productsCapacity = msg->getU16();
            offer.bundle = readStoreBundle(msg, offer.productsCapacity);

            storeData.homeOffers.push_back(offer);
        }

        const uint8_t bannerCount = msg->getU8();

        for (auto i = 0; i < bannerCount; ++i) {
            // 15.40 (client.exe 140657960)
            Banner banner;
            banner.image = msg->getString();
            banner.bannerType = msg->getU8();
            switch (banner.bannerType) {
                case 1:
                case 3:
                    banner.value = msg->getU8();
                    break;
                case 2:
                    banner.text1 = msg->getString();
                    banner.text2 = msg->getString();
                    break;
                case 4:
                    banner.offerId = msg->getU32();
                    break;
                case 5:
                    banner.text1 = msg->getString();
                    break;
                default:
                    break;
            }
            banner.unknownByte1 = msg->getU8();
            banner.unknownByte2 = msg->getU8();
            storeData.banners.push_back(banner);
        }

        storeData.bannerDelay = msg->getU8();

        g_lua.callGlobalField("g_game", "onParseStoreCreateHome", storeData);
        return;
    }

    for (auto i = 0; i < offersCount; ++i) {
        StoreOffer offer;
        offer.name = msg->getString();

        const uint8_t subOffersCount = msg->getU8();
        for (auto j = 0; j < subOffersCount; ++j) {
            SubOffer subOffer{};
            subOffer.id = msg->getU32();
            subOffer.count = msg->getU16();
            subOffer.price = msg->getU32();
            subOffer.coinType = msg->getU8();
            subOffer.disabled = msg->getU8() == 1;
            if (subOffer.disabled) {
                const uint8_t reason = msg->getU8();
                for (auto k = 0; k < reason; ++k) {
                    subOffer.reasonIdDisable = msg->getU16();
                }
            }
            subOffer.state = msg->getU8();

            if (subOffer.state == Otc::GameStoreInfoStatesType_t::STATE_SALE) {
                subOffer.validUntil = msg->getU32();
                subOffer.basePrice = msg->getU32();
            }
            subOffer.acceptsTokens = msg->getU8() != 0; // 15.40
            offer.subOffers.push_back(subOffer);
        }

        const auto& visual = readStoreVisual(msg);
        offer.type = visual.type;
        offer.icon = visual.icon;
        if (visual.type == Otc::GameStoreInfoType_t::SHOW_MOUNT) {
            offer.mountId = visual.id;
        } else if (visual.type == Otc::GameStoreInfoType_t::SHOW_ITEM) {
            offer.itemId = visual.id;
        } else if (visual.type == Otc::GameStoreInfoType_t::SHOW_OUTFIT) {
            offer.outfitId = visual.id;
        }
        offer.sex = visual.sex;
        offer.maleOutfitId = visual.maleOutfitId;
        offer.femaleOutfitId = visual.femaleOutfitId;
        offer.outfitHead = visual.head;
        offer.outfitBody = visual.body;
        offer.outfitLegs = visual.legs;
        offer.outfitFeet = visual.feet;

        offer.tryOnType = msg->getU8();

        // 15.40 (official 0xFC): a string16 here (ASSUMED(15.40): the group of the product, as listed in the
        // "Show All" menu of the page header); an empty string has the same two bytes the old u16 0 had
        offer.collectionName = msg->getString();

        offer.popularityScore = msg->getU16();
        offer.stateNewUntil = msg->getU32();
        offer.configurable = msg->getU8() == 1;
        // 15.40 (official 0xFC): u16 n x {string16 name, look} (not string16, u8, u16)
        offer.productsCapacity = msg->getU16();
        offer.bundle = readStoreBundle(msg, offer.productsCapacity);
        storeData.storeOffers.push_back(offer);
    }

    if (storeData.categoryName == "Search") {
        storeData.tooManyResults = msg->getU8() == 1;
    }

    g_lua.callGlobalField("g_game", "onParseStoreCreateProducts", storeData);
}

void ProtocolGame::parseStoreError(const InputMessagePtr& msg) const
{
    const uint8_t errorType = msg->getU8();
    const auto& message = msg->getString();

    g_lua.callGlobalField("g_game", "onParseStoreError", message, errorType);
}

void ProtocolGame::parseUnjustifiedStats(const InputMessagePtr& msg)
{
    const uint8_t killsDay = msg->getU8(); //dayProgress %
    const uint8_t killsDayRemaining = msg->getU8();
    const uint8_t killsWeek = msg->getU8(); //weekProgress %
    const uint8_t killsWeekRemaining = msg->getU8();
    const uint8_t killsMonth = msg->getU8(); //monthProgress %
    const uint8_t killsMonthRemaining = msg->getU8();
    const uint8_t skullTime = msg->getU8();

    g_game.setUnjustifiedPoints({ .killsDay = killsDay, .killsDayRemaining = killsDayRemaining, .killsWeek = killsWeek, .killsWeekRemaining =
        killsWeekRemaining,
        .killsMonth = killsMonth, .killsMonthRemaining = killsMonthRemaining, .skullTime = skullTime
    });
}

void ProtocolGame::parsePvpSituations(const InputMessagePtr& msg)
{
    const uint8_t openPvpSituations = msg->getU8();
    g_game.setOpenPvpSituations(openPvpSituations);
}

void ProtocolGame::parseSecondaryLogin(const InputMessagePtr& msg)
{
    // 0x0B: identifier of the secondary connection
    msg->getString();
}

void ProtocolGame::parseTextForReport(const InputMessagePtr& msg)
{
    // 0x81 TEXTFORREPORT, answer to 0x9D: the official client reads the id, the text and then the
    // name of who wrote it (FUN_140674fc0) and opens the "Report Text" dialog (FUN_140566af0)
    const uint32_t textId = msg->getU32();
    const auto text = msg->getString();
    const auto author = msg->getString();
    g_lua.callGlobalField("g_game", "onTextForReport", textId, text, author);
}

void ProtocolGame::parseLoginError(const InputMessagePtr& msg)
{
    const auto& error = msg->getString();
    if (msg->getUnreadSize() > 0) {
        msg->getU8(); // reason
    }
    g_game.processLoginError(error);
}

void ProtocolGame::parseLoginAdvice(const InputMessagePtr& msg)
{
    const auto& message = msg->getString();
    g_game.processLoginAdvice(message);
}

void ProtocolGame::parseLoginWait(const InputMessagePtr& msg)
{
    const auto& message = msg->getString();
    const uint8_t time = msg->getU8();

    g_game.processLoginWait(message, time);
}

void ProtocolGame::parseSessionEnd(const InputMessagePtr& msg)
{
    const uint8_t reason = msg->getU8();
    g_game.processSessionEnd(reason);
}

void ProtocolGame::parsePing(const InputMessagePtr&) { g_game.processPing(); }
void ProtocolGame::parsePingBack(const InputMessagePtr&) { g_game.processPingBack(); }

void ProtocolGame::parseLoginChallenge(const InputMessagePtr& msg)
{
    const uint32_t timestamp = msg->getU32();
    const uint8_t random = msg->getU8();

    msg->skipBytes(1);

    sendLoginPacket(timestamp, random);
}

void ProtocolGame::parseDeath(const InputMessagePtr& msg)
{
    uint8_t penality = 100;
    uint8_t deathType = Otc::DeathRegular;

    deathType = msg->getU8();

    if (deathType == Otc::DeathRegular) {
        penality = msg->getU8();
    }

    const bool canUseDeathRedemption = msg->getU8() != 0;

    g_game.processDeath(deathType, penality, canUseDeathRedemption);
}

void ProtocolGame::parseFloorDescription(const InputMessagePtr& msg)
{
    const auto& pos = getPosition(msg);
    const uint8_t floor = msg->getU8();

    if (pos.z == floor) {
        const auto& oldPos = m_localPlayer->getPosition();
        if (!m_mapKnown) {
            m_localPlayer->setPosition(pos);
        }

        g_map.setCentralPosition(pos);

        if (!m_mapKnown) {
            g_dispatcher.addEvent([] { g_lua.callGlobalField("g_game", "onMapKnown"); });
            m_mapKnown = true;
        }

        g_dispatcher.addEvent([] { g_lua.callGlobalField("g_game", "onMapDescription"); });
        g_lua.callGlobalField("g_game", "onTeleport", m_localPlayer, pos, oldPos);
    }

    const auto& range = g_map.getAwareRange();
    setFloorDescription(msg, pos.x - range.left, pos.y - range.top, floor, range.horizontal(), range.vertical(), pos.z - floor, 0);

    g_game.updateMapLatency();
}

void ProtocolGame::parseMapDescription(const InputMessagePtr& msg)
{
    const auto& pos = getPosition(msg);
    const auto& oldPos = m_localPlayer->getPosition();

    if (!m_mapKnown) {
        m_localPlayer->setPosition(pos);
    }

    g_map.setCentralPosition(pos);

    const auto& range = g_map.getAwareRange();
    setMapDescription(msg, pos.x - range.left, pos.y - range.top, pos.z, range.horizontal(), range.vertical());

    if (!m_mapKnown) {
        g_dispatcher.addEvent([] { g_lua.callGlobalField("g_game", "onMapKnown"); });
        m_mapKnown = true;
    }

    g_dispatcher.addEvent([] { g_lua.callGlobalField("g_game", "onMapDescription"); });
    g_lua.callGlobalField("g_game", "onTeleport", m_localPlayer, pos, oldPos);
}

void ProtocolGame::parseMapMoveNorth(const InputMessagePtr& msg)
{
    auto pos = g_map.getCentralPosition(); // 15.40 0x65-0x68: no position in the packet (0x65_TOPROW.txt)
    --pos.y;

    const auto& range = g_map.getAwareRange();
    setMapDescription(msg, pos.x - range.left, pos.y - range.top, pos.z, range.horizontal(), 1);
    g_map.setCentralPosition(pos);
}

void ProtocolGame::parseMapMoveEast(const InputMessagePtr& msg)
{
    auto pos = g_map.getCentralPosition(); // 15.40 0x65-0x68: no position in the packet (0x65_TOPROW.txt)
    ++pos.x;

    const auto& range = g_map.getAwareRange();
    setMapDescription(msg, pos.x + range.right, pos.y - range.top, pos.z, 1, range.vertical());
    g_map.setCentralPosition(pos);
}

void ProtocolGame::parseMapMoveSouth(const InputMessagePtr& msg)
{
    auto pos = g_map.getCentralPosition(); // 15.40 0x65-0x68: no position in the packet (0x65_TOPROW.txt)
    ++pos.y;

    const auto& range = g_map.getAwareRange();
    setMapDescription(msg, pos.x - range.left, pos.y + range.bottom, pos.z, range.horizontal(), 1);
    g_map.setCentralPosition(pos);
}

void ProtocolGame::parseMapMoveWest(const InputMessagePtr& msg)
{
    auto pos = g_map.getCentralPosition(); // 15.40 0x65-0x68: no position in the packet (0x65_TOPROW.txt)
    --pos.x;

    const auto& range = g_map.getAwareRange();
    setMapDescription(msg, pos.x - range.left, pos.y - range.top, pos.z, 1, range.vertical());
    g_map.setCentralPosition(pos);
}

void ProtocolGame::parseUpdateTile(const InputMessagePtr& msg)
{
    const auto& tilePos = getPosition(msg);
    setTileDescription(msg, tilePos);
}

void ProtocolGame::parseTileAddThing(const InputMessagePtr& msg)
{
    const auto& pos = getPosition(msg);
    const int stackPos = msg->getU8();
    const auto& thing = getThing(msg);

    g_map.addThing(thing, pos, stackPos);
}

void ProtocolGame::parseTileTransformThing(const InputMessagePtr& msg)
{
    const auto& thing = getMappedThing(msg);
    const auto& newThing = getThing(msg);

    if (!thing) {
        g_logger.traceError("ProtocolGame::parseTileTransformThing: no thing");
        return;
    }

    const auto& pos = thing->getServerPosition();
    const int stackPos = thing->getStackPos();

    if (!g_map.removeThing(thing)) {
        g_logger.traceError("ProtocolGame::parseTileTransformThing: unable to remove thing");
        return;
    }

    g_map.addThing(newThing, pos, stackPos);
}

void ProtocolGame::parseTileRemoveThing(const InputMessagePtr& msg) const
{
    const auto& thing = getMappedThing(msg);
    if (!thing) {
        g_logger.traceError("ProtocolGame::parseTileRemoveThing: no thing");
        return;
    }

    if (!g_map.removeThing(thing))
        g_logger.traceError("ProtocolGame::parseTileRemoveThing: unable to remove thing");
}

void ProtocolGame::parseCreatureMove(const InputMessagePtr& msg)
{
    const auto& thing = getMappedThing(msg);
    const auto& newPos = getPosition(msg);

    if (!thing || !thing->isCreature()) {
        g_logger.traceError("ProtocolGame::parseCreatureMove: no creature found to move");
        return;
    }

    if (!g_map.removeThing(thing)) {
        g_logger.traceError("ProtocolGame::parseCreatureMove: unable to remove creature");
        return;
    }

    const auto& creature = thing->static_self_cast<Creature>();
    creature->allowAppearWalk();

    g_map.addThing(thing, newPos, -1);
}

void ProtocolGame::parseOpenContainer(const InputMessagePtr& msg)
{
    const uint8_t containerId = msg->getU8();
    const auto& containerItem = getItem(msg);
    const auto& name = msg->getString();
    const uint8_t capacity = msg->getU8();
    const bool hasParent = static_cast<bool>(msg->getU8());

    bool isUnlocked = true;
    bool hasPages = false;
    uint16_t containerSize = 0;
    uint16_t firstIndex = 0;

    bool hasDepotSearch = false;
    hasDepotSearch = static_cast<bool>(msg->getU8()); // show search icon

    isUnlocked = static_cast<bool>(msg->getU8()); // drag and drop
    hasPages = static_cast<bool>(msg->getU8()); // pagination
    containerSize = msg->getU16(); // container size
    firstIndex = msg->getU16(); // first index

    const uint8_t itemCount = msg->getU8();
    std::vector<ItemPtr> items;
    items.reserve(itemCount);

    for (auto i = 0; i < itemCount; i++) {
        items.push_back(getItem(msg));
    }

    // store inbox filter: the chosen category, then the ones that can be chosen
    const uint8_t storeInboxCategory = msg->getU8();
    const uint8_t categoriesSize = msg->getU8();
    std::vector<std::tuple<int, std::string>> storeInboxCategories;
    storeInboxCategories.reserve(categoriesSize);
    for (auto i = 0; i < categoriesSize; ++i) {
        const uint8_t categoryId = msg->getU8();
        storeInboxCategories.emplace_back(categoryId, msg->getString());
    }

    // ASSUMED(15.40): names from Canary, the official client only reads both into the container
    const bool movable = static_cast<bool>(msg->getU8());
    const bool heldByPlayer = static_cast<bool>(msg->getU8());

    g_game.processOpenContainer(containerId, containerItem, name, capacity, hasParent, items, isUnlocked, hasPages, containerSize, firstIndex, hasDepotSearch,
                                storeInboxCategory, storeInboxCategories, movable, heldByPlayer);
}

void ProtocolGame::parseCloseContainer(const InputMessagePtr& msg)
{
    const uint8_t containerId = msg->getU8();
    g_game.processCloseContainer(containerId);
}

void ProtocolGame::parseContainerAddItem(const InputMessagePtr& msg)
{
    const uint8_t containerId = msg->getU8();
    const uint16_t slot = msg->getU16();
    const auto& item = getItem(msg);

    g_game.processContainerAddItem(containerId, item, slot);
}

void ProtocolGame::parseContainerUpdateItem(const InputMessagePtr& msg)
{
    const uint8_t containerId = msg->getU8();
    const uint16_t slot = msg->getU16();
    const auto& item = getItem(msg);

    g_game.processContainerUpdateItem(containerId, slot, item);
}

void ProtocolGame::parseContainerRemoveItem(const InputMessagePtr& msg)
{
    const uint8_t containerId = msg->getU8();
    uint16_t slot;

    ItemPtr lastItem;
    slot = msg->getU16();

    const uint16_t itemId = msg->getU16();
    if (itemId != 0) {
        lastItem = getItem(msg, itemId);
    }

    g_game.processContainerRemoveItem(containerId, slot, lastItem);
}

void ProtocolGame::parseBosstiaryInfo(const InputMessagePtr& msg)
{
    const uint16_t bosstiaryRaceLast = msg->getU16();
    std::vector<BosstiaryData> bossData;

    for (auto i = 0; i < bosstiaryRaceLast; ++i) {
        BosstiaryData boss;
        boss.raceId = msg->getU32();
        boss.category = msg->getU8();
        boss.kills = msg->getU32();
        msg->getU8();
        boss.isTrackerActived = msg->getU8();
        bossData.emplace_back(boss);
    }

    g_game.processBosstiaryInfo(bossData);
}

static void readInspectionDescriptions(const InputMessagePtr& msg, std::vector<std::pair<std::string, std::string>>& descriptions, const uint8_t count)
{
    descriptions.reserve(count);
    for (auto i = 0; std::cmp_less(i, count); ++i) {
        auto key = msg->getString();
        auto value = msg->getString();
        descriptions.emplace_back(std::move(key), std::move(value));
    }
}

static CyclopediaCharacterInspection readCyclopediaCharacterInspectionData(ProtocolGame& protocol, const InputMessagePtr& msg, const uint8_t inventoryCount, const uint32_t creatureId)
{
    CyclopediaCharacterInspection data;
    data.inspectionType = Otc::INSPECT_CYCLOPEDIA;
    data.creatureId = creatureId;
    data.inventoryItems.reserve(inventoryCount);

    for (auto i = 0; std::cmp_less(i, inventoryCount); ++i) {
        InspectionInventoryItem entry;
        entry.slot = msg->getU8();
        entry.name = msg->getString();
        entry.item = protocol.getItem(msg);

        const uint8_t imbuementCount = msg->getU8();
        entry.imbuements.reserve(imbuementCount);
        for (auto j = 0; std::cmp_less(j, imbuementCount); ++j) {
            entry.imbuements.push_back(msg->getU16());
        }

        const uint8_t descCount = msg->getU8();
        readInspectionDescriptions(msg, entry.descriptions, descCount);
        data.inventoryItems.emplace_back(std::move(entry));
    }

    data.playerName = msg->getString();
    data.outfit = protocol.getOutfit(msg, false);

    if (g_game.getFeature(Otc::GameWingsAurasEffectsShader)) {
        data.outfit.setWing(msg->getU16());
        data.outfit.setAura(msg->getU16());
        data.outfit.setEffect(msg->getU16());
        data.outfit.setShader(msg->getString());
    }

    const uint8_t playerDescCount = msg->getU8();
    readInspectionDescriptions(msg, data.playerDescriptions, playerDescCount);

    return data;
}

void ProtocolGame::parseCyclopediaItemDetail(const InputMessagePtr& msg)
{
    const uint8_t windowsType = msg->getU8(); // 1 = character, 0 = item
    const uint8_t inspectionType = msg->getU8();  // InspectObjectTypes
    const uint32_t creatureId = msg->getU32();

    if (std::cmp_equal(windowsType, 1)) {
        const uint8_t inventoryCount = msg->getU8();
        auto data = readCyclopediaCharacterInspectionData(*this, msg, inventoryCount, creatureId);
        g_lua.callGlobalField("g_game", "onParseCharacterInspection", data);
        return;
    }

    // 15.40 (client.exe 140660300): u8 count of entries, each {string16 name, item, u8 n x u16 imbuement,
    // u8 n x {string16, string16}}. The window shows the first one; the others are only read.
    const uint8_t entryCount = msg->getU8();
    for (auto entry = 0; std::cmp_less(entry, entryCount); ++entry) {
        ItemInspectionData data;
        data.inspectionType = inspectionType;
        data.creatureId = creatureId;
        data.name = msg->getString();
        data.item = getItem(msg);

        const uint8_t imbuementCount = msg->getU8();
        data.imbuements.reserve(imbuementCount);
        for (auto i = 0; std::cmp_less(i, imbuementCount); ++i) {
            data.imbuements.push_back(msg->getU16());
        }

        const uint8_t descCount = msg->getU8();
        readInspectionDescriptions(msg, data.descriptions, descCount);
        if (entry == 0)
            g_game.processItemDetail(data);
    }
}

void ProtocolGame::parseInspectionState(const InputMessagePtr& msg)
{
    const auto creatureId = msg->getU32();
    const auto state = msg->getU8();
    if (const auto& creature = g_map.getCreatureById(creatureId))
        creature->setInspectionState(state);
    g_game.processInspectionState(creatureId, state);
}

void ProtocolGame::parseAddInventoryItem(const InputMessagePtr& msg)
{
    const uint8_t slot = msg->getU8();
    const auto& item = getItem(msg);

    g_game.processInventoryChange(slot, item);
}

void ProtocolGame::parseRemoveInventoryItem(const InputMessagePtr& msg)
{
    const uint8_t slot = msg->getU8();
    g_game.processInventoryChange(slot, ItemPtr());
}

void ProtocolGame::parseOpenNpcTrade(const InputMessagePtr& msg)
{
    msg->getString(); // npcName

    // 15.40 (client.exe, 0x7A): u16 currency item (+0x38), string16 currency name
    const uint16_t currency = msg->getU16();
    const auto currencyName = msg->getString();

    const uint16_t listCount = msg->getU16();
    std::vector<std::tuple<ItemPtr, std::string, uint32_t, uint32_t, uint32_t>> items;

    const auto normalizeNpcTradePrice = [](const uint32_t price) {
        return price == UINT32_MAX ? 0 : price;
    };

    for (auto i = 0; i < listCount; ++i) {
        const uint16_t itemId = msg->getU16();
        const uint8_t itemCount = msg->getU8();

        const auto item = Item::create(itemId);
        item->setCountOrSubType(itemCount);

        const auto& itemName = msg->getString();
        const uint32_t itemWeight = msg->getU32();
        const uint32_t itemBuyPrice = normalizeNpcTradePrice(msg->getU32());
        const uint32_t itemSellPrice = normalizeNpcTradePrice(msg->getU32());

        items.emplace_back(item, itemName, itemWeight, itemBuyPrice, itemSellPrice);
    }

    g_game.processOpenNpcTrade(items, currency, currencyName);
}

void ProtocolGame::parsePlayerGoods(const InputMessagePtr& msg) const
{
    // 12.x NOTE: this u64 is parsed only, because TFS stil sends it, we use resource balance in this protocol
    uint64_t money = 0;
    money = m_localPlayer->getTotalMoney();

    // 15.40 (official 0x7B): u16 n x {u16 item, u16 amount}
    const uint16_t itemsListSize = msg->getU16();
    std::vector<std::tuple<ItemPtr, uint16_t>> goods;
    goods.reserve(itemsListSize);

    for (uint16_t i = 0; i < itemsListSize; ++i) {
        const uint16_t itemId = msg->getU16();
        const uint16_t itemAmount = msg->getU16();

        goods.emplace_back(Item::create(itemId), itemAmount);
    }

    g_game.processPlayerGoods(money, goods);
}

void ProtocolGame::parseCloseNpcTrade(const InputMessagePtr&) { g_game.processCloseNpcTrade(); }

void ProtocolGame::parseOwnTrade(const InputMessagePtr& msg)
{
    const auto& name = g_game.formatCreatureName(msg->getString());

    const uint8_t count = msg->getU8();
    std::vector<ItemPtr> items;
    items.reserve(count);

    for (auto i = 0; i < count; i++) {
        items.push_back(getItem(msg));
    }

    g_game.processOwnTrade(name, items);
}

void ProtocolGame::parseCounterTrade(const InputMessagePtr& msg)
{
    const auto& name = g_game.formatCreatureName(msg->getString());

    const uint8_t count = msg->getU8();
    std::vector<ItemPtr> items;
    items.reserve(count);

    for (auto i = 0; i < count; i++) {
        items.push_back(getItem(msg));
    }

    g_game.processCounterTrade(name, items);
}

void ProtocolGame::parseCloseTrade(const InputMessagePtr&) { g_game.processCloseTrade(); }

void ProtocolGame::parseWorldLight(const InputMessagePtr& msg)
{
    const auto& oldLight = g_map.getLight();

    const auto intensity = msg->getU8();
    const auto color = msg->getU8();

    g_map.setLight({ intensity , color });

    if (oldLight.color != color || oldLight.intensity != intensity) {
        g_lua.callGlobalField("g_game", "onWorldLightChange", g_map.getLight(), oldLight);
    }
}

void ProtocolGame::parseMagicEffect(const InputMessagePtr& msg)
{
    const auto& pos = getPosition(msg);
    uint8_t effectType = msg->getU8();
    while (effectType != Otc::MAGIC_EFFECTS_END_LOOP) {
        switch (effectType) {
            // 15.40 (client.exe 14065d3b0): type 1 reads a u8, type 2 a u16
            case Otc::MAGIC_EFFECTS_DELTA: {
                msg->getU8();
                break;
            }
            case Otc::MAGIC_EFFECTS_DELAY: {
                msg->getU16();
                break;
            }

            case Otc::MAGIC_EFFECTS_CREATE_DISTANCEEFFECT:
            case Otc::MAGIC_EFFECTS_CREATE_DISTANCEEFFECT_REVERSED: {
                const uint16_t shotId = msg->getU16();
                const auto offsetX = static_cast<int8_t>(msg->getU8());
                const auto offsetY = static_cast<int8_t>(msg->getU8());
                const uint16_t effectSource = msg->getU8();
                if (!g_things.isValidDatId(shotId, ThingCategoryMissile)) {
                    // the bytes are already read: go on with the next entry so the message stays in step
                    g_logger.traceError("invalid missile id {}", shotId);
                    break;
                }

                const auto& missile = std::make_shared<Missile>();
                missile->setId(shotId);
                missile->setSource(static_cast<Otc::MagicEffectSources>(effectSource));

                if (effectType == Otc::MAGIC_EFFECTS_CREATE_DISTANCEEFFECT) {
                    missile->setPath(pos, Position(pos.x + offsetX, pos.y + offsetY, pos.z));
                } else {
                    missile->setPath(Position(pos.x + offsetX, pos.y + offsetY, pos.z), pos);
                }

                g_map.addThing(missile, pos);
                break;
            }

            case Otc::MAGIC_EFFECTS_CREATE_EFFECT: {
                const uint16_t effectId = msg->getU16();
                const uint16_t effectSource = msg->getU8();
                if (!g_things.isValidDatId(effectId, ThingCategoryEffect)) {
                    // break (not continue): the next type byte must still be read below
                    g_logger.traceError("invalid effect id {}", effectId);
                    break;
                }

                const auto& effect = std::make_shared<Effect>();
                effect->setId(effectId);
                effect->setSource(static_cast<Otc::MagicEffectSources>(effectSource));
                g_map.addThing(effect, pos);
                break;
            }

            case Otc::MAGIC_EFFECTS_CREATE_SOUND_MAIN_EFFECT: {
                const uint8_t soundSource = msg->getU8(); // Source
                const uint16_t soundId = msg->getU16(); // Sound ID
                #ifdef FRAMEWORK_SOUND
                g_sounds.playProtocolSoundMain(soundSource, soundId, pos);
                #endif
                break;
            }

            case Otc::MAGIC_EFFECTS_CREATE_SOUND_SECONDARY_EFFECT: {
                const uint8_t soundEnum = msg->getU8(); // ENUM
                const uint8_t soundSource = msg->getU8(); // Source
                const uint16_t soundId = msg->getU16(); // Sound ID
                #ifdef FRAMEWORK_SOUND
                g_sounds.playProtocolSoundSecondary(soundEnum, soundSource, soundId, pos);
                #endif
                break;
            }
            default:
                break;
        }

        effectType = msg->getU8();
    }
}

void ProtocolGame::parseRemoveMagicEffect(const InputMessagePtr& msg)
{
    const auto& pos = getPosition(msg);
    const uint16_t effectId = msg->getU16();

    if (!g_things.isValidDatId(effectId, ThingCategoryEffect)) {
        g_logger.warning("[ProtocolGame::parseRemoveMagicEffect] - Invalid effectId type {}", effectId);
        return;
    }

    const auto& tile = g_map.getTile(pos);
    if (!tile)
        return;

    const auto& effect = tile->getEffect(effectId);
    if (!effect)
        return;

    g_map.removeThing(effect);
}

void ProtocolGame::parseAnthem(const InputMessagePtr& msg)
{
    // SOUNDTRIGGER: 0 ambience stream, 1 music template, 2 numeric sound; id 0 stops the first two
    const uint8_t type = msg->getU8();
    if (type > 2)
        return;

    const uint16_t id = msg->getU16();
#ifdef FRAMEWORK_SOUND
    g_sounds.onSoundTrigger(type, id);
#else
    (void)id;
#endif
}

void ProtocolGame::parseForgeResult(const InputMessagePtr& msg)
{
    ForgeResultData forgeResult;
    forgeResult.actionType = msg->getU8();
    forgeResult.convergence = msg->getU8() == 1;
    forgeResult.success = msg->getU8() == 1;
    // 15.40 (client.exe 140675c50): each item is "item_e_tier", the tier only for a classified item
    forgeResult.leftItemId = msg->getU16();
    forgeResult.leftTier = readTierIfClassified(msg, forgeResult.leftItemId);
    forgeResult.rightItemId = msg->getU16();
    forgeResult.rightTier = readTierIfClassified(msg, forgeResult.rightItemId);
    forgeResult.bonus = 0;
    forgeResult.coreCount = 0;

    if (forgeResult.actionType == 1) {
        msg->getU8(); // Bonus type always none for transfer
    } else {
        forgeResult.bonus = msg->getU8();// Roll fusion bonus
        // Core kept
        if (forgeResult.bonus == 2) {
            forgeResult.coreCount = msg->getU8();
        } else if (forgeResult.bonus >= 4 && forgeResult.bonus <= 8) {
            forgeResult.leftItemId = msg->getU16();
            forgeResult.leftTier = readTierIfClassified(msg, forgeResult.leftItemId);
        }
    }

    g_lua.callGlobalField("g_game", "forgeResultData", forgeResult);
}

void ProtocolGame::parseItemClasses(const InputMessagePtr& msg)
{
    ForgeConfigData forgeConfig;

    const uint8_t classSize = msg->getU8();
    forgeConfig.classPrices.reserve(classSize);
    for (auto i = 0; i < classSize; ++i) {
        ForgeClassTierPrices classEntry;
        classEntry.classId = msg->getU8();

        // tiers
        const uint8_t tiersSize = msg->getU8();
        classEntry.tiers.reserve(tiersSize);
        for (auto j = 0; j < tiersSize; ++j) {
            ForgeTierPrice tierEntry;
            tierEntry.tier = msg->getU8();
            tierEntry.price = msg->getU64();
            classEntry.tiers.emplace_back(tierEntry);
        }

        forgeConfig.classPrices.emplace_back(classEntry);
    }

    forgeConfig.hasConvergence = true;

    const uint8_t grades = msg->getU8();
    forgeConfig.fusionGrades.reserve(grades);
    for (auto i = 0; i < grades; ++i) {
        ForgeGradeData gradeEntry;
        gradeEntry.tier = msg->getU8();
        gradeEntry.exaltedCores = msg->getU8();
        forgeConfig.fusionGrades.emplace_back(gradeEntry);
    }

    if (forgeConfig.hasConvergence) {
        // Convergence fusion prices per tier
        const uint8_t totalConvergenceFusion = msg->getU8();
        forgeConfig.convergenceFusionPrices.reserve(totalConvergenceFusion);
        for (auto i = 0; i < totalConvergenceFusion; ++i) {
            ForgeTierPrice priceEntry;
            priceEntry.tier = msg->getU8();
            priceEntry.price = msg->getU64();
            forgeConfig.convergenceFusionPrices.emplace_back(priceEntry);
        }

        // Convergence transfer prices per tier
        const uint8_t totalConvergenceTransfer = msg->getU8();
        forgeConfig.convergenceTransferPrices.reserve(totalConvergenceTransfer);
        for (auto i = 0; i < totalConvergenceTransfer; ++i) {
            ForgeTierPrice priceEntry;
            priceEntry.tier = msg->getU8();
            priceEntry.price = msg->getU64();
            forgeConfig.convergenceTransferPrices.emplace_back(priceEntry);
        }
    }

    forgeConfig.dustPercent = msg->getU8();
    forgeConfig.dustToSliver = msg->getU8();
    forgeConfig.sliverToCore = msg->getU8();
    forgeConfig.dustPercentUpgrade = msg->getU8();
    forgeConfig.maxDustLevel = msg->getU16();
    forgeConfig.maxDustCap = msg->getU16();
    forgeConfig.normalDustFusion = msg->getU8();
    if (forgeConfig.hasConvergence) {
        forgeConfig.convergenceDustFusion = msg->getU8();
    }
    forgeConfig.normalDustTransfer = msg->getU8();
    if (forgeConfig.hasConvergence) {
        forgeConfig.convergenceDustTransfer = msg->getU8();
    }
    forgeConfig.fusionChanceBase = msg->getU8();
    forgeConfig.fusionChanceImproved = msg->getU8();
    forgeConfig.fusionReduceTierLoss = msg->getU8();

    g_lua.callGlobalField("g_game", "forgeData", forgeConfig);
}

void ProtocolGame::parseOpenForge(const InputMessagePtr& msg)
{
    ForgeOpenData data;

    const uint16_t fusionCount = msg->getU16();
    data.fusionItems.reserve(fusionCount);
    for (auto i = 0; i < fusionCount; ++i) {
        // 15.40 (client.exe 140675450): u8 n x {item and tier, u16 count}; the window keeps the first one
        const uint8_t entryCount = msg->getU8();
        for (auto j = 0; j < entryCount; ++j) {
            ForgeItemInfo item;
            item.id = msg->getU16();
            item.tier = readTierIfClassified(msg, item.id);
            item.count = msg->getU16();
            if (j == 0)
                data.fusionItems.emplace_back(item);
        }
    }

    const uint16_t convergenceFusionCount = msg->getU16();
    data.convergenceFusion.reserve(convergenceFusionCount);
    for (auto i = 0; i < convergenceFusionCount; ++i) {
        const uint8_t items = msg->getU8();
        std::vector<ForgeItemInfo> slotItems;
        slotItems.reserve(items);
        for (auto j = 0; j < items; ++j) {
            ForgeItemInfo item;
            item.id = msg->getU16();
            item.tier = msg->getU8();
            item.count = msg->getU16();
            slotItems.emplace_back(item);
        }
        data.convergenceFusion.emplace_back(slotItems);
    }

    const uint8_t transferTotalCount = msg->getU8();
    data.transfers.reserve(transferTotalCount);
    for (auto i = 0; i < transferTotalCount; ++i) {
        ForgeTransferData transfer;
        const uint16_t donorCount = msg->getU16();
        transfer.donors.reserve(donorCount);
        for (auto j = 0; j < donorCount; ++j) {
            ForgeItemInfo donor;
            donor.id = msg->getU16();
            donor.tier = msg->getU8();
            donor.count = msg->getU16();
            transfer.donors.emplace_back(donor);
        }
        const uint16_t receiverCount = msg->getU16();
        transfer.receivers.reserve(receiverCount);
        for (auto j = 0; j < receiverCount; ++j) {
            ForgeItemInfo receiver;
            receiver.id = msg->getU16();
            receiver.count = msg->getU16();
            receiver.tier = 0;
            transfer.receivers.emplace_back(receiver);
        }
        data.transfers.emplace_back(transfer);
    }

    const uint8_t convergenceTransferCount = msg->getU8();
    data.convergenceTransfers.reserve(convergenceTransferCount);
    for (auto i = 0; i < convergenceTransferCount; ++i) {
        ForgeTransferData transfer;
        const uint16_t donorCount = msg->getU16();
        transfer.donors.reserve(donorCount);
        for (auto j = 0; j < donorCount; ++j) {
            ForgeItemInfo donor;
            donor.id = msg->getU16();
            donor.tier = msg->getU8();
            donor.count = msg->getU16();
            transfer.donors.emplace_back(donor);
        }
        const uint16_t receiverCount = msg->getU16();
        transfer.receivers.reserve(receiverCount);
        for (auto j = 0; j < receiverCount; ++j) {
            ForgeItemInfo receiver;
            receiver.id = msg->getU16();
            receiver.count = msg->getU16();
            receiver.tier = 0;
            transfer.receivers.emplace_back(receiver);
        }
        data.convergenceTransfers.emplace_back(transfer);
    }
    data.dustLevel = msg->getU16();

    return g_lua.callGlobalField("g_game", "onOpenForge", data);
}

void ProtocolGame::setCreatureVocation(const InputMessagePtr& msg, const uint32_t creatureId) const
{
    const uint8_t vocationId = msg->getU8();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature || creature->getVocation() == vocationId) {
        return;
    }

    creature->setVocation(vocationId);
    creature->callLuaField("onCreatureVocationChange", vocationId);
}

// 15.40 (client.exe 1406571a0 and 14065f5c0 type 0xe): u8 n x {u8 icon, u8 category, u16 value, bool flag};
// in the creature structure (withExtraList) a second list follows: u8 m x {u8}
void ProtocolGame::addCreatureIcon(const InputMessagePtr& msg, const uint32_t creatureId, const bool withExtraList) const
{
    const uint8_t sizeIcons = msg->getU8();
    std::vector<std::tuple<uint8_t, uint8_t, uint16_t>> icons; // icon, category, count
    for (auto i = 0; i < sizeIcons; ++i) {
        const uint8_t icon = msg->getU8(); // icon.serialize()
        const uint8_t category = msg->getU8(); // icon.category -- 0x00 = monster // 0x01 = player?
        const uint16_t count = msg->getU16(); // icon.count
        msg->getU8(); // bool flag, ASSUMED(15.40): meaning unknown, not kept
        icons.emplace_back(icon, category, count);
    }
    if (withExtraList)
        readCreatureIconExtras(msg);

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::addCreatureIcon: could not get creature with id {}", creatureId);
        return;
    }

    creature->setIcons(icons);
}

// the extra list after the icons (creature structure, 0x8B type 0xf): u8 m x {u8}
// ASSUMED(15.40): meaning unknown, read and not kept
void ProtocolGame::readCreatureIconExtras(const InputMessagePtr& msg) const
{
    const uint8_t count = msg->getU8();
    for (auto i = 0; i < count; ++i)
        msg->getU8();
}

void ProtocolGame::parseBrowseForgeHistory(const InputMessagePtr& msg)
{
    const uint16_t pageNumber = msg->getU16();
    const uint16_t lastPage = msg->getU16();
    const uint8_t historyCount = msg->getU8();
    std::vector<ForgeHistory> historyList;
    historyList.reserve(historyCount);
    for (auto i = 0; i < historyCount; ++i) {
        ForgeHistory history;
        history.createdAt = msg->getU32();
        history.actionType = msg->getU8();
        history.description = msg->getString();
        history.bonus = msg->getU8();
        historyList.emplace_back(history);
    }

    g_lua.callGlobalField("g_game", "onBrowseForgeHistory", pageNumber, lastPage, historyCount, historyList);
}

void ProtocolGame::parseCloseForgeWindow(const InputMessagePtr& /*msg*/)
{
    g_lua.callGlobalField("g_game", "onCloseForgeCloseWindows");
}

void ProtocolGame::parseCreatureData(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const uint8_t type = msg->getU8();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureData: could not get creature with id {}", creatureId);
    }

    switch (type) {
        case 0: // creature update
            getCreature(msg);
            break;
        case 11: { // creature mana percent
            const uint8_t manaPercent = msg->getU8();
            if (creature) {
                creature->setManaPercent(manaPercent);
            }
            break;
        }
        case 12: { // creature show status (party list)
            const bool showStatus = msg->getU8() != 0;
            if (creature) {
                creature->callLuaField("onPartyShowStatusChange", showStatus);
            }
            break;
        }
        case 13: // player vocation
            setCreatureVocation(msg, creatureId);
            break;
        case 14: // creature icons
            addCreatureIcon(msg, creatureId, false);
            break;
        case 15: // 15.40 (client.exe 14065f5c0): the extra list of the creature structure alone
            readCreatureIconExtras(msg);
            break;
    }
}

void ProtocolGame::parseCreatureHealth(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const uint8_t healthPercent = msg->getU8();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureHealth: could not get creature with id {}", creatureId);
        return;
    }

    creature->setHealthPercent(healthPercent);
}

void ProtocolGame::parseCreatureLight(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();

    Light light;
    light.intensity = msg->getU8();
    light.color = msg->getU8();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureLight: could not get creature with id {}", creatureId);
        return;
    }

    creature->setLight(light);
}

void ProtocolGame::parseCreatureOutfit(const InputMessagePtr& msg) const
{
    const uint32_t creatureId = msg->getU32();
    const Outfit outfit = getOutfit(msg);

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureOutfit: could not get creature with id {}", creatureId);
        return;
    }

    creature->setOutfit(outfit);
}

void ProtocolGame::parseCreatureSpeed(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const uint16_t baseSpeed = msg->getU16();
    const uint16_t speed = msg->getU16();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureSpeed: could not get creature with id {}", creatureId);
        return;
    }

    creature->setSpeed(speed);
    if (baseSpeed != 0) {
        creature->setBaseSpeed(baseSpeed);
    }
}

void ProtocolGame::parseCreatureSkulls(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const uint8_t skull = msg->getU8();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureSkulls: could not get creature with id {}", creatureId);
        return;
    }

    creature->setSkull(skull);
}

void ProtocolGame::parseCreatureShields(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const uint8_t shield = msg->getU8();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureShields: could not get creature with id {}", creatureId);
        return;
    }

    creature->setShield(shield);
}

void ProtocolGame::parseCreatureUnpass(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const bool unpass = static_cast<bool>(msg->getU8());

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureUnpass: could not get creature with id {}", creatureId);
        return;
    }

    creature->setPassable(!unpass);
}

void ProtocolGame::parseEditText(const InputMessagePtr& msg)
{
    const uint32_t id = msg->getU32();

    uint32_t itemId;
    // TODO: processEditText with ItemPtr as parameter
    const auto& item = getItem(msg);
    itemId = item->getId();

    const uint16_t maxLength = msg->getU16();

    const auto& text = msg->getString();
    const auto& writer = msg->getString();

    // "RecentlyTraded" in the official client (TEditTextController::showEditTextDialog): the writer is a
    // character transferred from another account in the last 30 days; the window warns about it.
    // Canary sends 0
    const bool recentlyTraded = msg->getU8() != 0;

    std::string date;
    date = msg->getString();

    g_game.processEditText(id, itemId, maxLength, text, writer, date, recentlyTraded);
}

void ProtocolGame::parseEditList(const InputMessagePtr& msg)
{
    const uint8_t doorId = msg->getU8();
    const uint32_t id = msg->getU32();
    const auto& text = msg->getString();

    g_game.processEditList(id, doorId, text);
}

void ProtocolGame::parsePremiumTrigger(const InputMessagePtr& msg)
{
    const uint8_t triggerCount = msg->getU8();
    std::vector<uint8_t> triggers;

    for (auto i = 0; i < triggerCount; ++i) {
        triggers.push_back(msg->getU8());
    }

}

void ProtocolGame::parsePlayerInfo(const InputMessagePtr& msg) const
{
    const bool premium = static_cast<bool>(msg->getU8()); // premium

    msg->getU32(); // premium expiration used for premium advertisement

    const uint8_t vocation = msg->getU8(); // vocation

    msg->getU8(); // (bool) prey enabled

    const uint16_t spellCount = msg->getU16();
    std::vector<uint16_t> spells;

    for (auto i = 0; i < spellCount; ++i) {
        spells.push_back(msg->getU16()); // spell id
    }

    msg->getU8(); // is magic shield active (bool)

    m_localPlayer->setPremium(premium);
    m_localPlayer->setVocation(vocation);
    m_localPlayer->setSpells(spells);
}

void ProtocolGame::parsePlayerStats(const InputMessagePtr& msg) const
{
    const uint32_t health = msg->getU32();
    const uint32_t maxHealth = msg->getU32();
    uint32_t freeCapacity = msg->getU32();
    // todo: We only know scaling started some time after 7.72; the 772 cutoff is a placeholder until we find the exact version.
    freeCapacity /= 100;
    // 15.40 (client.exe 14065fdc0): 0xA0 has no total capacity; it comes in 0xA1 and is not reset here

    const uint64_t experience = msg->getU64();
    const uint16_t level = msg->getU16();
    const uint16_t levelPercent = msg->getU16();

    const uint16_t baseXpGain = msg->getU16();
    m_localPlayer->setExperienceRate(Otc::EXP_BASE, baseXpGain);
    const uint16_t grindingAddend = msg->getU16();
    m_localPlayer->setExperienceRate(Otc::EXP_LOWLEVEL, grindingAddend);
    const uint16_t storeBoostAddend = msg->getU16();
    m_localPlayer->setExperienceRate(Otc::EXP_XPBOOST, storeBoostAddend);
    const uint16_t huntingBoostFactor = msg->getU16();
    m_localPlayer->setExperienceRate(Otc::EXP_STANINAMULTIPLIER, huntingBoostFactor);

    const uint32_t mana = msg->getU32();
    const uint32_t maxMana = msg->getU32();
    uint32_t manaShield = 0;
    uint32_t maxManaShield = 0;

    const uint8_t soul = msg->getU8();
    const uint16_t stamina = msg->getU16();
    const uint16_t baseSpeed = msg->getU16();
    const uint16_t regeneration = msg->getU16();
    const uint16_t training = msg->getU16();

    m_localPlayer->setStoreExpBoostTime(msg->getU16()); // xp boost time (seconds)
    msg->getU8(); // enables exp boost in the store

    manaShield = msg->getU32(); // remaining mana shield
    maxManaShield = msg->getU32(); // total mana shield

    // 15.40 (client.exe 14065fdc0): three u16 close the 0xA0 (+0x70, +0x74 and one more); ASSUMED(15.40): meaning
    // unknown, not used yet
    msg->getU16();
    msg->getU16();
    msg->getU16();

    m_localPlayer->setHealth(health, maxHealth);
    m_localPlayer->setFreeCapacity(freeCapacity);
    m_localPlayer->setExperience(experience);
    m_localPlayer->setLevel(level, levelPercent);
    m_localPlayer->setMana(mana, maxMana);
    m_localPlayer->setManaShield(manaShield, maxManaShield);
    m_localPlayer->setStamina(stamina);
    m_localPlayer->setSoul(soul);
    m_localPlayer->setBaseSpeed(baseSpeed);
    m_localPlayer->setRegenerationTime(regeneration);
    m_localPlayer->setOfflineTrainingTime(training);
}

void ProtocolGame::parsePlayerSkills(const InputMessagePtr& msg) const
{
    // magic level
    const uint16_t magicLevel = msg->getU16();
    const uint16_t baseMagicLevel = msg->getU16();
    msg->getU16(); // base + loyalty bonus(?)
    const uint16_t percentExact = msg->getU16();

    m_localPlayer->setMagicLevel(magicLevel, percentExact / 100);
    m_localPlayer->setMagicLevelPercentExact(percentExact);
    m_localPlayer->setBaseMagicLevel(baseMagicLevel);

    for (int_fast32_t skill = Otc::Fist; skill <= Otc::Fishing; ++skill) {
        const uint16_t level = msg->getU16();

        uint16_t baseLevel;
        baseLevel = msg->getU16();

        uint16_t levelPercent = 0;
        uint16_t percentExact = 0;

        msg->getU16(); // base + loyalty bonus(?)
        percentExact = msg->getU16();
        levelPercent = percentExact / 100;

        m_localPlayer->setSkill(static_cast<Otc::Skill>(skill), level, levelPercent);
        m_localPlayer->setSkillPercentExact(static_cast<Otc::Skill>(skill), percentExact);
        m_localPlayer->setBaseSkill(static_cast<Otc::Skill>(skill), baseLevel);
    }

    // specialized magic level per element (official CharacterInfoMagicSkillBoost, 1406616a0): u8 n x {u8 element
    // (0 physical, 1 fire, 2 earth, 3 energy, 4 ice, 5 holy, 6 death, 7 healing...), s16 bonus}; the Skills widget
    // lists it in the Magic Level tooltip (special_magic_skillboost_*)
    const uint8_t boostCount = msg->getU8();
    std::vector<std::tuple<uint8_t, int16_t>> magicBoosts;
    for (uint8_t i = 0; i < boostCount; ++i) {
        const uint8_t element = msg->getU8();
        const auto bonus = static_cast<int16_t>(msg->getU16());
        magicBoosts.emplace_back(element, bonus);
    }
    g_lua.callGlobalField("g_game", "onSpecializedMagicLevels", magicBoosts);

    //msg->getU8(); //  GameConcotions ??
    const uint32_t capacity = msg->getU32() / 100; // base + bonus capacity
    const uint32_t baseCapacity = msg->getU32() / 100; // base capacity
    m_localPlayer->setBaseCapacity(baseCapacity);
    m_localPlayer->setTotalCapacity(capacity);
    // Flat Damage and Healing Total
    const uint16_t flatBonus = msg->getU16();
    m_localPlayer->setFlatDamageHealing(flatBonus);

    // Weapon attack and element info
    const uint16_t attackValue = msg->getU16();
    const uint8_t attackElement = msg->getU8();
    m_localPlayer->setAttackInfo(attackValue, attackElement);

    // Converted Damage
    const double convertedDamage = msg->getDouble();
    const uint8_t convertedElement = msg->getU8();
    m_localPlayer->setConvertedDamage(convertedDamage, convertedElement);

    // Imbuements
    const double lifeLeech = msg->getDouble();
    const double manaLeech = msg->getDouble();
    const double critChance = msg->getDouble();
    const double critDamage = msg->getDouble();
    const double onslaught = msg->getDouble();
    m_localPlayer->setImbuements(lifeLeech, manaLeech, critChance, critDamage, onslaught);

    // Defense info
    const uint16_t defense = msg->getU16();
    const uint16_t armor = msg->getU16();
    uint16_t mantra = 0;
    mantra = msg->getU16(); // monk voc
    const double mitigation = msg->getDouble();
    const double dodge = msg->getDouble();
    const uint16_t damageReflection = msg->getU16();
    m_localPlayer->setDefenseInfo(defense, armor, mantra, mitigation, dodge, damageReflection);

    // Combat absorb values
    const uint8_t combatsCount = msg->getU8();
    std::map<uint8_t, double> absorbValues;
    for (int i = 0; i < combatsCount; i++) {
        const uint8_t combatType = msg->getU8();
        const double value = msg->getDouble();
        absorbValues[combatType] = value;
    }
    m_localPlayer->setCombatAbsorbValues(absorbValues);

    // Forge bonuses
    const double momentum = msg->getDouble();
    const double transcendence = msg->getDouble();
    const double amplification = msg->getDouble();
    m_localPlayer->setForgeBonuses(momentum, transcendence, amplification);
}

void ProtocolGame::parsePlayerState(const InputMessagePtr& msg) const
{
    const uint64_t states = msg->getU64();
    // frame of player-state-flags-rotten-blood plus one; 0 = no taint (FUN_1405b6520, FUN_1405b4e40)
    const uint8_t bakragoreTaint = msg->getU8();

    m_localPlayer->setStates(states);
    m_localPlayer->setBakragoreTaint(bakragoreTaint);
}

void ProtocolGame::parsePlayerCancelAttack(const InputMessagePtr& msg)
{
    // 15.40 (client.exe): 0xA3 UPDATETARGET = u32 (+0x18), u32 (+0x1c)
    const uint32_t seq = msg->getU32();
    msg->getU32(); // ASSUMED(15.40): meaning unknown, not used
    g_game.processAttackCancel(seq);
}

void ProtocolGame::parsePlayerModes(const InputMessagePtr& msg)
{
    const auto chaseMode = static_cast<Otc::ChaseModes>(msg->getU8());
    const bool safeMode = static_cast<bool>(msg->getU8());
    const auto pvpMode = static_cast<Otc::PVPModes>(msg->getU8());

    g_game.processPlayerModes(chaseMode, safeMode, pvpMode);
}

void ProtocolGame::parseSpellCooldown(const InputMessagePtr& msg)
{
    const uint16_t spellId = msg->getU16();
    const uint32_t delay = msg->getU32();

    g_lua.callGlobalField("g_game", "onSpellCooldown", spellId, delay);
}

void ProtocolGame::parseSpellGroupCooldown(const InputMessagePtr& msg)
{
    const uint8_t groupId = msg->getU8();
    const uint32_t delay = msg->getU32();

    g_lua.callGlobalField("g_game", "onSpellGroupCooldown", groupId, delay);
}

// 0x2E UNLOCKEDSPELLS (client.exe 15.40, FUN_14065e1d0): u16 n, n x u16 spell id. The spells the character has learnt
// (the "Learnt Spells" filter of the Spell List).
void ProtocolGame::parseUnlockedSpells(const InputMessagePtr& msg)
{
    const uint16_t count = msg->getU16();
    std::vector<uint16_t> spellIds;
    spellIds.reserve(count);
    for (uint16_t i = 0; i < count; ++i)
        spellIds.push_back(msg->getU16());

    g_lua.callGlobalField("g_game", "onUnlockedSpells", spellIds);
}

// 0x60 SPELLDATAMODIFICATION (client.exe 15.40, FUN_14066cea0): u16 n, n x {u16 spell id, u8 type, s32 value}.
// The type is the enum SPELL_MODIFICATION_COOLDOWN_MILLISECONDS / _MANA / _PRIMARY_GROUP_COOLDOWN_MILLISECONDS /
// _SECONDARY_GROUP_COOLDOWN_MILLISECONDS. ASSUMED(15.40): the values 0..3 in that order.
void ProtocolGame::parseSpellDataModification(const InputMessagePtr& msg)
{
    const uint16_t count = msg->getU16();
    std::vector<std::tuple<uint16_t, uint8_t, int32_t>> modifications;
    modifications.reserve(count);
    for (uint16_t i = 0; i < count; ++i) {
        const uint16_t spellId = msg->getU16();
        const uint8_t type = msg->getU8();
        const auto value = static_cast<int32_t>(msg->getU32());
        modifications.emplace_back(spellId, type, value);
    }

    g_lua.callGlobalField("g_game", "onSpellDataModification", modifications);
}

void ProtocolGame::parseMultiUseCooldown(const InputMessagePtr& msg)
{
    const uint32_t delay = msg->getU32();
    g_lua.callGlobalField("g_game", "onMultiUseCooldown", delay);
}

void ProtocolGame::parseTalk(const InputMessagePtr& msg)
{
    const uint32_t statement = msg->getU32(); // statement id, sent back by Report Statement (0xF2)

    const auto& name = g_game.formatCreatureName(msg->getString());

    if (statement > 0) {
        msg->getU8(); // suffix
    }

    const uint16_t level = msg->getU16();

    auto messageByte = msg->getU8();
    const Otc::MessageMode mode = Proto::translateMessageModeFromServer(messageByte);
    uint16_t channelId = 0;
    Position pos;

    // 15.40 (client.exe 14065ed30): the official switch looks at the raw byte: a position for 1, 2, 3, 9, 10,
    // 0x24, 0x25, 0x34 and 0x35; a u16 channel for 7, 8 and 0x0E; nothing for any other value
    switch (messageByte) {
        case 0x01:
        case 0x02:
        case 0x03:
        case 0x09:
        case 0x0A:
        case 0x24:
        case 0x25:
        case 0x34:
        case 0x35:
            pos = getPosition(msg);
            break;
        case 0x07:
        case 0x08:
        case 0x0E:
            channelId = msg->getU16();
            break;
        default:
            if (mode == Otc::MessageInvalid)
                g_logger.warning("ProtocolGame::parseTalk: unknown message mode {}", messageByte);
            break;
    }

    const auto& text = msg->getString();

    g_game.processTalk(name, level, mode, text, channelId, pos, statement);
}

void ProtocolGame::parseChannelList(const InputMessagePtr& msg)
{
    const uint8_t channelListSize = msg->getU8();
    std::vector<std::tuple<uint16_t, std::string>> channelList;

    for (auto i = 0; i < channelListSize; ++i) {
        const uint16_t channelId = msg->getU16();
        const auto& channelName = msg->getString();
        channelList.emplace_back(channelId, channelName);
    }

    g_game.processChannelList(channelList);
}

void ProtocolGame::parseOpenChannel(const InputMessagePtr& msg)
{
    const uint16_t channelId = msg->getU16();
    const auto& channelName = msg->getString();

    const uint16_t joinedPlayers = msg->getU16();
    std::vector<std::string> participants;
    participants.reserve(joinedPlayers);
    for (auto i = 0; i < joinedPlayers; ++i) {
        participants.emplace_back(g_game.formatCreatureName(msg->getString()));
    }

    const uint16_t invitedPlayers = msg->getU16();
    for (auto i = 0; i < invitedPlayers; ++i) {
        g_game.formatCreatureName(msg->getString()); // player name
    }

    g_game.processOpenChannel(channelId, channelName, participants);
}

void ProtocolGame::parseOpenPrivateChannel(const InputMessagePtr& msg)
{
    const auto& name = g_game.formatCreatureName(msg->getString());
    g_game.processOpenPrivateChannel(name);
}

void ProtocolGame::parseOpenOwnPrivateChannel(const InputMessagePtr& msg)
{
    const uint16_t channelId = msg->getU16();
    const auto& channelName = msg->getString();
    const uint16_t joinedPlayers = msg->getU16();
    std::vector<std::string> participants;
    participants.reserve(joinedPlayers);
    for (auto i = 0; i < joinedPlayers; ++i) {
        participants.emplace_back(g_game.formatCreatureName(msg->getString()));
    }

    const uint16_t invitedPlayers = msg->getU16();
    for (auto i = 0; i < invitedPlayers; ++i) {
        g_game.formatCreatureName(msg->getString()); // player name
    }

    g_game.processOpenOwnPrivateChannel(channelId, channelName, participants);
}

void ProtocolGame::parseCloseChannel(const InputMessagePtr& msg)
{
    const uint16_t channelId = msg->getU16();
    g_game.processCloseChannel(channelId);
}

void ProtocolGame::parseTextMessage(const InputMessagePtr& msg)
{
    const uint8_t code = msg->getU8();
    const Otc::MessageMode mode = Proto::translateMessageModeFromServer(code);
    std::string text;
    uint16_t channelId = 0;

    g_logger.debug("[ProtocolGame::parseTextMessage] code: {}, mode: {}", code, std::to_string(mode));

    switch (mode) {
        case Otc::MessageChannelManagement:
        case Otc::MessageGuild:
        case Otc::MessagePartyManagement:
        case Otc::MessageParty:
            channelId = msg->getU16();
            text = msg->getString();
            break;
        case Otc::MessageDamageDealed:
        case Otc::MessageDamageReceived:
        case Otc::MessageDamageOthers:
        {
            const auto& pos = getPosition(msg);
            std::array<uint32_t, 2> value{};
            std::array<uint8_t, 2> color{};

            // physical damage
            value[0] = msg->getU32();
            color[0] = msg->getU8();

            // magic damage
            value[1] = msg->getU32();
            color[1] = msg->getU8();
            text = msg->getString();

            for (auto j = 0; j < 2; j++) {
                if (value[j] == 0) {
                    continue;
                }

                g_map.addAnimatedText(std::make_shared<AnimatedText>(std::to_string(value[j]), color[j]), pos);
            }
            break;
        }
        case Otc::MessageHeal:
        case Otc::MessageMana:
        case Otc::MessageHealOthers:
        {
            const auto& pos = getPosition(msg);
            const uint32_t value = msg->getU32();
            const uint8_t color = msg->getU8();
            text = msg->getString();

            g_map.addAnimatedText(std::make_shared<AnimatedText>(std::to_string(value), color), pos);
            break;
        }
        case Otc::MessageExp:
        case Otc::MessageExpOthers:
        {
            const auto& pos = getPosition(msg);
            const uint64_t value = msg->getU64();
            const uint8_t color = msg->getU8();
            text = msg->getString();

            g_map.addAnimatedText(std::make_shared<AnimatedText>(std::to_string(value), color), pos);
            break;
        }
        case Otc::MessageInvalid:
            // 15.40 (official 0xB4): the text is read in any mode; a mode this client does not know is dropped
            // without throwing, so the rest of the message is kept
            msg->getString();
            g_logger.warning("ProtocolGame::parseTextMessage: unknown message mode {}", code);
            return;
        default:
            text = msg->getString();
            break;
    }

    g_game.processTextMessage(mode, text, channelId);
}

void ProtocolGame::parseCancelWalk(const InputMessagePtr& msg)
{
    const auto direction = static_cast<Otc::Direction>(msg->getU8());
    g_game.processWalkCancel(direction);
}

void ProtocolGame::parseWalkWait(const InputMessagePtr& msg) const
{
    const uint16_t millis = msg->getU16();
    m_localPlayer->lockWalk(millis);
}

void ProtocolGame::parseFloorChangeUp(const InputMessagePtr& msg)
{
    const AwareRange& range = g_map.getAwareRange();

    auto pos = g_map.getCentralPosition(); // 15.40 0xBE: no position in the packet (0xBE_TOPFLOOR.txt)
    --pos.z;

    int skip = 0;
    if (pos.z == g_gameConfig.getMapSeaFloor()) {
        for (auto i = g_gameConfig.getMapSeaFloor() - g_gameConfig.getMapAwareUndergroundFloorRange(); i >= 0; --i) {
            skip = setFloorDescription(msg, pos.x - range.left, pos.y - range.top, i, range.horizontal(), range.vertical(), 8 - i, skip);
        }
    } else if (pos.z > g_gameConfig.getMapSeaFloor()) {
        setFloorDescription(msg, pos.x - range.left, pos.y - range.top, pos.z - g_gameConfig.getMapAwareUndergroundFloorRange(), range.horizontal(), range.vertical(), 3, skip);
    }

    auto newPos = pos;
    ++newPos.x;
    ++newPos.y;
    g_map.setCentralPosition(newPos);

    g_lua.callGlobalField("g_game", "onTeleport", m_localPlayer, newPos, pos);
}

void ProtocolGame::parseFloorChangeDown(const InputMessagePtr& msg)
{
    const AwareRange& range = g_map.getAwareRange();

    auto pos = g_map.getCentralPosition(); // 15.40 0xBF: no position in the packet (0xBF_BOTTOMFLOOR.txt)
    ++pos.z;

    int skip = 0;
    if (pos.z == g_gameConfig.getMapUndergroundFloorRange()) {
        int j;
        int i;
        for (i = pos.z, j = -1; i <= pos.z + g_gameConfig.getMapAwareUndergroundFloorRange(); ++i, --j) {
            skip = setFloorDescription(msg, pos.x - range.left, pos.y - range.top, i, range.horizontal(), range.vertical(), j, skip);
        }
    } else if (pos.z > g_gameConfig.getMapUndergroundFloorRange() && pos.z < g_gameConfig.getMapMaxZ() - 1) {
        setFloorDescription(msg, pos.x - range.left, pos.y - range.top, pos.z + g_gameConfig.getMapAwareUndergroundFloorRange(), range.horizontal(), range.vertical(), -3, skip);
    }

    auto newPos = pos;
    --newPos.x;
    --newPos.y;
    g_map.setCentralPosition(newPos);

    g_lua.callGlobalField("g_game", "onTeleport", m_localPlayer, newPos, pos);
}

namespace
{
    struct OutfitWindowData
    {
        Outfit currentOutfit;
        uint16_t lookType = 0;
        std::vector<std::tuple<uint16_t, std::string, uint8_t, uint8_t, uint32_t>> outfitList;
        std::vector<std::tuple<uint16_t, std::string, uint8_t, uint32_t>> mountList;
        std::vector<std::tuple<uint16_t, std::string, uint8_t, uint32_t>> familiarList;
        uint8_t mode = 0;
        bool mounted = false;
        bool randomMount = false;
        uint32_t modeValue = 0;
        std::vector<std::tuple<uint16_t, uint16_t>> modeList;
        Position podiumPos;
        uint16_t podiumItemId = 0;
        uint8_t podiumStackpos = 0;
        bool podiumVisible = false;
        bool podiumShowOutfit = false;
        uint8_t podiumDirection = 0;
        std::vector<std::tuple<uint16_t, std::string>> wingList;
        std::vector<std::tuple<uint16_t, std::string>> auraList;
        std::vector<std::tuple<uint16_t, std::string>> effectList;
        std::vector<std::tuple<uint16_t, std::string>> shaderList;
    };

    void readOutfitWindowOtcrLook(const InputMessagePtr& msg, Outfit& outfit)
    {
        outfit.setWing(msg->getU16());
        outfit.setAura(msg->getU16());
        outfit.setEffect(msg->getU16());
        outfit.setShader(msg->getString());
    }

    void readOutfitWindowOtcrList(const InputMessagePtr& msg, std::vector<std::tuple<uint16_t, std::string>>& list)
    {
        const uint8_t count = msg->getU8();
        for (auto i = 0; i < count; ++i) {
            const uint16_t id = msg->getU16();
            const auto& name = msg->getString();
            list.emplace_back(id, name);
        }
    }

    // Reads the whole 0xC8 body, 15.40 (client.exe 1406577c0 called as visual(1, 1, 0) and 140663560):
    // u16 looktype (when not 0: four colours and addons; when 0: nothing), u16 mount and its four colours always,
    // u16 familiar, the three lists, u8 mode, bool mounted and the mode data. With the OTClient feature 118
    // (GameWingsAurasEffectsShader) the Canary adds, after the official end and in every mode, the current wing, aura,
    // effect and shader and the four lists of wings, auras, effects and shaders.
    void readOutfitWindow(const InputMessagePtr& msg, const bool otcrTail, OutfitWindowData& data)
    {
        Outfit& outfit = data.currentOutfit;
        data.lookType = msg->getU16();
        if (data.lookType != 0) {
            outfit.setHead(msg->getU8());
            outfit.setBody(msg->getU8());
            outfit.setLegs(msg->getU8());
            outfit.setFeet(msg->getU8());
            outfit.setAddons(msg->getU8());
        }

        outfit.setMount(msg->getU16());
        outfit.setMountHead(msg->getU8());
        outfit.setMountBody(msg->getU8());
        outfit.setMountLegs(msg->getU8());
        outfit.setMountFeet(msg->getU8());

        outfit.setFamiliar(msg->getU16());

        // the lists keep the mode and, for something sold in the Store, the offer id (official controller.onClickedOpenStoreOffer)
        const uint16_t outfitCount = msg->getU16();
        for (auto i = 0; i < outfitCount; ++i) {
            const uint16_t outfitId = msg->getU16();
            const auto& outfitName = msg->getString();
            const uint8_t outfitAddons = msg->getU8();
            const uint8_t outfitMode = msg->getU8(); // mode: 0x00 - available, 0x01 store (requires U32 store offerId), 0x02 golden outfit tooltip (hardcoded)
            const uint32_t outfitOfferId = outfitMode == 1 ? msg->getU32() : 0;
            data.outfitList.emplace_back(outfitId, outfitName, outfitAddons, outfitMode, outfitOfferId);
        }

        const uint16_t mountCount = msg->getU16();
        for (auto i = 0; i < mountCount; ++i) {
            const uint16_t mountId = msg->getU16(); // mount type
            const auto& mountName = msg->getString(); // mount name
            const uint8_t mountMode = msg->getU8(); // mode: 0x00 - available, 0x01 store (requires U32 store offerId)
            const uint32_t mountOfferId = mountMode == 1 ? msg->getU32() : 0;
            data.mountList.emplace_back(mountId, mountName, mountMode, mountOfferId);
        }

        const uint16_t familiarCount = msg->getU16();
        for (auto i = 0; i < familiarCount; ++i) {
            const uint16_t familiarLookType = msg->getU16(); // familiar lookType
            const auto& familiarName = msg->getString(); // familiar name
            const uint8_t familiarMode = msg->getU8(); // mode: 0x00 - available, 0x01 store (requires U32 store offerId)
            const uint32_t familiarOfferId = familiarMode == 1 ? msg->getU32() : 0;
            data.familiarList.emplace_back(familiarLookType, familiarName, familiarMode, familiarOfferId);
        }

        // 15.40 (client.exe 140663560): u8 mode, bool mounted, then by mode: 0 bool random mount; 3 u32;
        // 4 and 5 u16 n x {u16, u16}; 5 also the podium (position ASSUMED(15.40): the .txt does not transcribe it,
        // the Canary sends it), u16 item, u8 stackpos, bool, bool, u8 direction
        data.mode = msg->getU8();
        data.mounted = msg->getU8() != 0;
        if (data.mode == 0) {
            data.randomMount = msg->getU8() != 0;
        } else if (data.mode == 3) {
            data.modeValue = msg->getU32();
        } else if (data.mode == 4 || data.mode == 5) {
            const uint16_t count = msg->getU16();
            for (auto i = 0; i < count; ++i) {
                const uint16_t first = msg->getU16();
                const uint16_t second = msg->getU16();
                data.modeList.emplace_back(first, second);
            }
            if (data.mode == 5) {
                const uint16_t x = msg->getU16();
                const uint16_t y = msg->getU16();
                const uint8_t z = msg->getU8();
                data.podiumPos = Position(x, y, z);
                data.podiumItemId = msg->getU16();
                data.podiumStackpos = msg->getU8();
                data.podiumVisible = msg->getU8() != 0;
                data.podiumShowOutfit = msg->getU8() != 0;
                data.podiumDirection = msg->getU8();
            }
        }

        if (otcrTail) {
            readOutfitWindowOtcrLook(msg, outfit);
            readOutfitWindowOtcrList(msg, data.wingList);
            readOutfitWindowOtcrList(msg, data.auraList);
            readOutfitWindowOtcrList(msg, data.effectList);
            readOutfitWindowOtcrList(msg, data.shaderList);
        }
    }

    // fills the category and validates the looktype only after the layout is chosen (no false error log)
    void finishOutfitWindowLook(OutfitWindowData& data)
    {
        Outfit& outfit = data.currentOutfit;
        if (data.lookType != 0) {
            uint16_t lookType = data.lookType;
            if (!g_things.isValidDatId(lookType, ThingCategoryCreature)) {
                g_logger.traceError("invalid outfit looktype {}", lookType);
                lookType = 0;
            }
            outfit.setCategory(ThingCategoryCreature);
            outfit.setId(lookType);
            return;
        }

        // looktype 0: the official visual(1, 1, 0) carries no item id
        outfit.setCategory(ThingCategoryEffect);
        outfit.setAuxId(13); // invisible effect id, as getOutfit
    }
}

void ProtocolGame::parseOpenOutfitWindow(const InputMessagePtr& msg) const
{
    OutfitWindowData data;
    readOutfitWindow(msg, g_game.getFeature(Otc::GameWingsAurasEffectsShader), data);
    finishOutfitWindowLook(data);

    // sent before the window itself, which is opened by processOpenOutfitWindow
    g_lua.callGlobalField("g_game", "onOutfitWindowMountState", data.mounted, data.randomMount);
    g_lua.callGlobalField("g_game", "onOutfitWindowMode", data.mode, data.modeValue, data.modeList, data.podiumPos, data.podiumItemId,
                          data.podiumStackpos, data.podiumVisible, data.podiumShowOutfit, data.podiumDirection);

    g_game.processOpenOutfitWindow(data.currentOutfit, data.outfitList, data.mountList, data.familiarList, data.wingList,
                                   data.auraList, data.effectList, data.shaderList);
}

// 0xC2 CONFIGURECREATUREPODIUM, 15.40 (client.exe 140663a60): visual of the creature on the podium, u16 (+0x38),
// bool (entries carry name and visual), u16 n x {u16 race; with the bool: string16 name, visual}, position,
// u16 podium item, u8 stackpos, bool podium visible, bool creature visible, u8 direction.
// The visual is read at vtable +0xb0; ASSUMED(15.40): as visual(1, 1, 1) (u16 item id when looktype is 0), what the
// Canary sends (sendMonsterPodiumWindow / sendPodiumDetails).
void ProtocolGame::parseConfigureCreaturePodium(const InputMessagePtr& msg)
{
    const Outfit currentOutfit = getOutfit(msg, false);
    const uint16_t chosenRace = msg->getU16(); // +0x38; ASSUMED(15.40): the chosen race (currentRaceID of the QML; the Canary sends 0)
    const bool isBoss = msg->getU8() != 0;

    std::vector<std::tuple<uint16_t, std::string, Outfit>> entries;
    const uint16_t count = msg->getU16();
    entries.reserve(count);
    for (auto i = 0; i < count; ++i) {
        const uint16_t raceId = msg->getU16();
        std::string name;
        Outfit outfit;
        if (isBoss) {
            name = msg->getString();
            outfit = getOutfit(msg, false);
        }
        entries.emplace_back(raceId, name, outfit);
    }

    const Position pos = getPosition(msg);
    const uint16_t itemId = msg->getU16();
    const uint8_t stackpos = msg->getU8();
    const bool podiumVisible = msg->getU8() != 0;
    const bool creatureVisible = msg->getU8() != 0;
    const uint8_t direction = msg->getU8();

    g_lua.callGlobalField("g_game", "onConfigureCreaturePodium", currentOutfit, chosenRace, isBoss, entries, pos, itemId, stackpos,
                          podiumVisible, creatureVisible, direction);
}

void ProtocolGame::parseExivaRestrictions(const InputMessagePtr& msg)
{
    const bool allowAll = static_cast<bool>(msg->getU8());
    const bool allowOwnGuild = static_cast<bool>(msg->getU8());
    const bool allowOwnParty = static_cast<bool>(msg->getU8());
    const bool allowVipList = static_cast<bool>(msg->getU8());
    const bool allowPlayerWhitelist = static_cast<bool>(msg->getU8());
    const bool allowGuildWhitelist = static_cast<bool>(msg->getU8());

    std::vector<std::string> characterWhiteList;
    const uint16_t addedPlayersSize = msg->getU16();
    characterWhiteList.reserve(addedPlayersSize);
    for (auto i = 0; std::cmp_less(i, addedPlayersSize); ++i) {
        characterWhiteList.emplace_back(msg->getString());
    }

    std::vector<std::string> removeCharacter;
    const uint16_t removedPlayersSize = msg->getU16();
    removeCharacter.reserve(removedPlayersSize);
    for (auto i = 0; std::cmp_less(i, removedPlayersSize); ++i) {
        removeCharacter.emplace_back(msg->getString());
    }

    std::vector<std::string> guildWhiteList;
    const uint16_t addedGuildsSize = msg->getU16();
    guildWhiteList.reserve(addedGuildsSize);
    for (auto i = 0; std::cmp_less(i, addedGuildsSize); ++i) {
        guildWhiteList.emplace_back(msg->getString());
    }

    std::vector<std::string> removeGuild;
    const uint16_t removedGuildsSize = msg->getU16();
    removeGuild.reserve(removedGuildsSize);
    for (auto i = 0; std::cmp_less(i, removedGuildsSize); ++i) {
        removeGuild.emplace_back(msg->getString());
    }

    g_lua.callGlobalField("g_game", "onReceiveExivaOptions",
        allowAll, allowOwnGuild, allowOwnParty, allowVipList,
        allowPlayerWhitelist, allowGuildWhitelist,
        characterWhiteList, removeCharacter, guildWhiteList, removeGuild);
}

void ProtocolGame::parseQuestTracker(const InputMessagePtr& msg)
{
    // 15.40 (official 0xD0): a bool; any value other than 0 is the full list, 0 is one entry
    const bool fullList = msg->getU8() != 0;
    if (fullList) {
        const uint8_t remainingQuests = msg->getU8();
        const uint8_t missionCount = msg->getU8();
        std::vector<std::tuple<uint16_t, uint16_t, std::string, std::string, std::string>> missions;
        for (uint8_t i = 0; i < missionCount; ++i) {
            const uint16_t missionId = msg->getU16(); // quest flag (map key in 1406af5a0)
            const uint16_t questId = msg->getU16(); // quest line
            const std::string& questName = msg->getString();
            const std::string& missionName = msg->getString();
            const std::string& missionDesc = msg->getString();
            missions.emplace_back(questId, missionId, questName, missionName, missionDesc);
        }
        g_lua.callGlobalField("g_game", "onQuestTracker", remainingQuests, missions);
        return;
    }

    // same field order as the full list: the official handler (1406af5a0) keys the tracked map by the first u16
    // (the quest flag = mission id, the one sent back in 0xD0) and keeps the second as the quest line id
    const uint16_t missionId = msg->getU16();
    const uint16_t questId = msg->getU16();
    const std::string& questName = msg->getString();
    const std::string& missionName = msg->getString();
    const std::string& missionDesc = msg->getString();
    g_lua.callGlobalField("g_game", "onUpdateQuestTracker", questId, missionId, questName, missionName, missionDesc);
}

void ProtocolGame::parseKillTracker(const InputMessagePtr& msg)
{
    const std::string& monsterName = msg->getString();
    const Outfit& monsterOutfit = getOutfit(msg, false);
    const uint8_t corpseItemsSize = msg->getU8();

    std::vector<ItemPtr> dropItems;

    dropItems.reserve(corpseItemsSize);
    for (auto i = 0; i < corpseItemsSize; ++i) {
        dropItems.push_back(getItem(msg));
    }

    // Fire the Lua callback with monster kill data
    g_lua.callGlobalField("g_game", "onKillTracker", monsterName, monsterOutfit, dropItems);
}

void ProtocolGame::parseVipAdd(const InputMessagePtr& msg)
{
    uint32_t iconId = 0;
    std::string desc;
    bool notifyLogin = false;
    std::vector<uint8_t> groupIDs;

    const uint32_t id = msg->getU32();
    const auto& name = g_game.formatCreatureName(msg->getString());
    desc = msg->getString();
    iconId = msg->getU32();
    notifyLogin = static_cast<bool>(msg->getU8());

    const uint32_t status = msg->getU8();
    const uint8_t vipGroupSize = msg->getU8();
    groupIDs.reserve(vipGroupSize);
    for (auto i = 0; i < vipGroupSize; ++i) {
        const uint8_t groupID = msg->getU8();
        groupIDs.push_back(groupID);
    }

    g_game.processVipAdd(id, name, status, desc, iconId, notifyLogin, groupIDs);
}

void ProtocolGame::parseVipState(const InputMessagePtr& msg)
{
    const uint32_t id = msg->getU32();
    const uint32_t status = msg->getU8();

    g_game.processVipStateChange(id, status);
}

void ProtocolGame::parseVipLogout(const InputMessagePtr& msg)
{
    // On QT client this operation is being processed on the 'parseVipState', now this opcode if for groups
    const uint8_t vipGroupSize = msg->getU8();
    std::vector<std::tuple<uint8_t, std::string, bool>> vipGroups;
    for (auto i = 0; i < vipGroupSize; ++i) {
        const uint8_t groupId = msg->getU8();
        const auto& groupName = msg->getString();
        const bool canEditGroup = static_cast<bool>(msg->getU8());
        vipGroups.emplace_back(groupId, groupName, canEditGroup);
    }
    const uint8_t groupsAmountLeft = msg->getU8();
    g_game.processVipGroupChange(vipGroups, groupsAmountLeft);
}

void ProtocolGame::parseBestiaryRaces(const InputMessagePtr& msg)
{
    std::vector<CyclopediaBestiaryRace> bestiaryData;

    const uint16_t bestiaryRaceLast = msg->getU16();
    for (auto i = 0; i < bestiaryRaceLast; ++i) {
        CyclopediaBestiaryRace race;
        race.race = i;
        race.bestClass = msg->getString();
        race.count = msg->getU16();
        race.unlockedCount = msg->getU16();
        bestiaryData.emplace_back(race);
    }

    g_game.processParseBestiaryRaces(bestiaryData);
}

void ProtocolGame::parseBestiaryOverview(const InputMessagePtr& msg)
{
    const auto& raceName = msg->getString();

    const uint16_t raceSize = msg->getU16();
    std::vector<BestiaryOverviewMonsters> data;

    // 15.40 (client.exe 1406650d0): u16 race, bool (+0x2c), u8 progress; progress != 0: u8 (+0x30), u8 (+0x28); u16
    for (auto i = 0; i < raceSize; ++i) {
        BestiaryOverviewMonsters monster;
        monster.id = msg->getU16();
        monster.flag = msg->getU8() != 0; // ASSUMED(15.40): meaning unknown
        monster.currentLevel = msg->getU8();
        monster.occurrence = 0;
        if (monster.currentLevel > 0) {
            monster.occurrence = msg->getU8(); // ASSUMED(15.40): the first u8 is the occurrence
            monster.extra = msg->getU8(); // ASSUMED(15.40): meaning unknown
        }
        monster.creatureAnimusMasteryBonus = msg->getU16(); // Creature Animous Bonus
        data.emplace_back(monster);
    }

    uint16_t animusMasteryPoints = 0;
    animusMasteryPoints = msg->getU16(); // Animus Mastery Points

    g_game.processParseBestiaryOverview(raceName, data, animusMasteryPoints);
}

void ProtocolGame::parseBestiaryMonsterData(const InputMessagePtr& msg)
{
    BestiaryMonsterData data;
    data.id = msg->getU16();
    data.bestClass = msg->getString();
    data.currentLevel = msg->getU8();

    data.AnimusMasteryBonus = msg->getU16(); // Animus Mastery Bonus
    data.AnimusMasteryPoints = msg->getU16(); // Animus Mastery Points

    data.killCounter = msg->getU32();
    data.thirdDifficulty = msg->getU16();
    data.secondUnlock = msg->getU16();
    data.lastProgressKillCount = msg->getU16();
    data.flag = msg->getU8() != 0; // 15.40 (client.exe 1406652e0) bool (+0x7c), ASSUMED(15.40): meaning unknown

    // 15.40: difficulty, occurrence and loot only from level 1, the charm block from level 2, elements and
    // locations from level 3
    if (data.currentLevel > 0) {
        data.difficulty = msg->getU8();
        data.ocorrence = msg->getU8();

        const uint8_t lootCount = msg->getU8();
        for (auto i = 0; i < lootCount; ++i) {
            LootItem lootItem;
            lootItem.itemId = msg->getU16();
            lootItem.diffculty = msg->getU8();
            lootItem.specialEvent = msg->getU8();

            const bool shouldAddItem = lootItem.itemId != 0;
            if (shouldAddItem) {
                lootItem.name = msg->getString();
                lootItem.amount = msg->getU8();
            }
            data.loot.emplace_back(lootItem);
        }
    }

    if (data.currentLevel > 1) {
        data.charmValue = msg->getU16();
        data.attackMode = msg->getU8();
        msg->getU8();
        data.maxHealth = msg->getU32();
        data.experience = msg->getU32();
        data.speed = msg->getU16();
        data.armor = msg->getU16();
        data.mitigation = msg->getDouble();
    }

    if (data.currentLevel > 2) {
        const uint8_t elementsCount = msg->getU8();
        for (auto i = 0; i < elementsCount; ++i) {
            const uint8_t elementId = msg->getU8();
            const int16_t elementValue = static_cast<int16_t>(msg->getU16()); // 15.40: s16
            data.combat[elementId] = elementValue;
        }

        const uint16_t locationCount = msg->getU16();
        for (auto i = 0; i < locationCount; ++i) {
            data.locations.emplace_back(msg->getString());
        }
        data.location = stdext::join(data.locations, ", ");
    }

    g_game.processUpdateBestiaryMonsterData(data);
}

void ProtocolGame::parseBestiaryCharmsData(const InputMessagePtr& msg)
{
    BestiaryCharmsData charmData;

    charmData.resetAllCharmsCost = msg->getU64();

    const uint8_t charmsAmount = msg->getU8();
    charmData.charms.reserve(charmsAmount);

    for (auto i = 0; i < charmsAmount; ++i) {
        CharmData charm;
        charm.id = msg->getU8();
        charm.asignedStatus = false;
        charm.raceId = 0;
        charm.removeRuneCost = 0;
        charm.tier = msg->getU8();
        charm.unlocked = msg->getU8() == 1;
        if (charm.unlocked) {
            bool asigned = true;

            if (asigned) {
                charm.asignedStatus = true;
                charm.raceId = msg->getU16();
                charm.removeRuneCost = msg->getU32();
            }
        }

        charmData.charms.emplace_back(charm);
    }

    charmData.availableCharmSlots = msg->getU8();

    // 15.40 (client.exe 140665870): u16 n x {u16 race, bool, bool; second bool: u8}
    const uint16_t finishedMonstersSize = msg->getU16();
    charmData.finishedMonsters.reserve(finishedMonstersSize);
    charmData.finishedMonsterEntries.reserve(finishedMonstersSize);

    for (auto i = 0; i < finishedMonstersSize; ++i) {
        BestiaryFinishedMonster entry;
        entry.raceId = msg->getU16();
        entry.flag = msg->getU8() != 0;
        entry.hasValue = msg->getU8() != 0;
        if (entry.hasValue)
            entry.value = msg->getU8();
        charmData.finishedMonsters.emplace_back(entry.raceId);
        charmData.finishedMonsterEntries.emplace_back(entry);
    }

    g_game.processUpdateBestiaryCharmsData(charmData);
}

void ProtocolGame::parseTutorialHint(const InputMessagePtr& msg)
{
    const uint8_t id = msg->getU8();
    g_game.processTutorialHint(id);
}

void ProtocolGame::parseAutomapFlag(const InputMessagePtr& msg)
{
    // Tibia 12+: 0xDD is the "Cyclopedia Map Data" packet family and carries a
    // subtype byte before the payload (Canary: CyclopediaMapData_t). The classic
    // minimap marker is subtype 0 (MinimapMarker) — the only one Canary sends.
    const uint8_t subtype = msg->getU8();
    if (subtype != 0) {
        throw Exception("ProtocolGame::parseAutomapFlag: unhandled cyclopedia map data subtype {}", subtype);
    }

    const auto& pos = getPosition(msg);
    const uint8_t icon = msg->getU8();
    const auto& description = msg->getString();

    const bool remove = g_game.getFeature(Otc::GameMinimapRemove) ? static_cast<bool>(msg->getU8()) : false;
    if (!remove) {
        g_game.processAddAutomapFlag(pos, icon, description);
    } else {
        g_game.processRemoveAutomapFlag(pos, icon, description);
    }
}

void ProtocolGame::parseQuestLog(const InputMessagePtr& msg)
{
    const uint16_t questsCount = msg->getU16();
    std::vector<std::tuple<uint16_t, std::string, bool>> questList;

    for (auto i = 0; i < questsCount; ++i) {
        const uint16_t id = msg->getU16();
        const auto& questName = msg->getString();
        const bool questCompleted = static_cast<bool>(msg->getU8());
        questList.emplace_back(id, questName, questCompleted);
    }

    g_game.processQuestLog(questList);
}

void ProtocolGame::parseQuestLine(const InputMessagePtr& msg)
{
    const uint16_t questId = msg->getU16();

    const uint8_t missionCount = msg->getU8();
    std::vector<std::tuple<std::string, std::string, uint16_t>> questMissions;

    for (auto i = 0; i < missionCount; ++i) {
        auto missionId = 0;
        missionId = msg->getU16();
        const auto& missionName = msg->getString();
        const auto& missionDescrition = msg->getString();
        questMissions.emplace_back(missionName, missionDescrition, missionId);
    }

    g_game.processQuestLine(questId, questMissions);
}

void ProtocolGame::parseChannelEvent(const InputMessagePtr& msg)
{
    const uint16_t channelId = msg->getU16();
    const auto& channelName = msg->getString();
    const uint8_t channelType = msg->getU8();

    g_lua.callGlobalField("g_game", "onChannelEvent", channelId, channelName, channelType);
}

void ProtocolGame::parseItemInfo(const InputMessagePtr& msg) const
{
    const uint8_t listCount = msg->getU8();
    std::vector<std::tuple<ItemPtr, std::string>> itemList;

    for (auto i = 0; i < listCount; ++i) {
        const auto& item = std::make_shared<Item>();
        item->setId(msg->getU16());
        item->setCountOrSubType(g_game.getFeature(Otc::GameCountU16) ? msg->getU16() : msg->getU8());
        const auto& desc = msg->getString();
        itemList.emplace_back(item, desc);
    }

    g_lua.callGlobalField("g_game", "onItemInfo", itemList);
}

static inline uint32_t readPackedCount1500(const InputMessagePtr& msg) {
    const uint8_t b1 = msg->getU8();
    if (b1 < 0x40) {
        return b1;
    } else if (b1 < 0x80) {
        const uint8_t b2 = msg->getU8();
        return (static_cast<uint32_t>(b1 - 0x40) << 8) | static_cast<uint32_t>(b2);
    } else {
        const uint8_t b2 = msg->getU8();
        const uint8_t b3 = msg->getU8();
        const uint8_t b4 = msg->getU8();
        // 15.40 (official 0xF5): the low 6 bits of the first byte are the top byte of the count
        return (static_cast<uint32_t>(b1 & 0x3F) << 24) | (static_cast<uint32_t>(b2) << 16) |
            (static_cast<uint32_t>(b3) << 8) | static_cast<uint32_t>(b4);
    }
}

void ProtocolGame::parsePlayerInventory(const InputMessagePtr& msg)
{
    const uint16_t size = msg->getU16();

    constexpr uint16_t MAX_INVENTORY_TYPES = 10000;
    if (size > MAX_INVENTORY_TYPES) {
        g_logger.warning("[game_actionBar][parsePlayerInventory]: inventory size {} exceeds maximum allowed {}", size, MAX_INVENTORY_TYPES);
        return;
    }

    std::map<std::pair<uint16_t, uint8_t>, uint32_t> inventoryCounts;

    for (uint16_t i = 0; std::cmp_less(i, size); ++i) {
        const uint16_t itemId = msg->getU16();
        const uint8_t attribute = msg->getU8();

        const uint32_t amount = readPackedCount1500(msg);

        uint8_t tier = 0;
        if (const auto thingType = g_things.getThingType(itemId, ThingCategoryItem)) {
            if (std::cmp_greater(thingType->getClassification(), 0)) {
                tier = attribute;
            }
        }

        const auto key = std::make_pair(itemId, tier);
        auto& entry = inventoryCounts[key];
        const uint64_t sum = static_cast<uint64_t>(entry) + amount;
        entry = static_cast<uint32_t>(std::min<uint64_t>(sum, (std::numeric_limits<uint32_t>::max)()));
    }

    if (const auto& localPlayer = g_game.getLocalPlayer()) {
        localPlayer->setInventoryCountCache(std::move(inventoryCounts));
        g_lua.callGlobalField("g_game", "updateInventoryItems");
    }
}

void ProtocolGame::parseModalDialog(const InputMessagePtr& msg)
{
    const uint32_t windowId = msg->getU32();
    const auto& title = msg->getString();
    const auto& message = msg->getString();

    const uint8_t buttonsCount = msg->getU8();
    std::vector<std::tuple<uint8_t, std::string>> buttonList;

    for (auto i = 0; i < buttonsCount; ++i) {
        const auto& value = msg->getString();
        const uint8_t buttonId = msg->getU8();
        buttonList.emplace_back(buttonId, value);
    }

    const uint8_t choicesCount = msg->getU8();
    std::vector<std::tuple<uint8_t, std::string>> choiceList;

    for (auto i = 0; i < choicesCount; ++i) {
        const auto& value = msg->getString();
        const uint8_t choideId = msg->getU8();
        choiceList.emplace_back(choideId, value);
    }

    uint8_t enterButton;
    uint8_t escapeButton;
    escapeButton = msg->getU8();
    enterButton = msg->getU8();

    const bool priority = static_cast<bool>(msg->getU8());

    g_game.processModalDialog(windowId, title, message, buttonList, enterButton, escapeButton, choiceList, priority);
}

void ProtocolGame::parseExtendedOpcode(const InputMessagePtr& msg)
{
    const uint8_t opcode = msg->getU8();
    const auto& buffer = msg->getString();

    if (opcode == 0) {
        m_enableSendExtendedOpcode = true;
        // send what was asked before the enable (for example the locale sent in onGameStart)
        auto pending = std::move(m_pendingExtendedOpcodes);
        m_pendingExtendedOpcodes.clear();
        for (const auto& [pendingOpcode, pendingBuffer] : pending)
            sendExtendedOpcode(pendingOpcode, pendingBuffer);
    } else if (opcode == 2) {
        parsePingBack(msg);
    } else {
        callLuaField("onExtendedOpcode", opcode, buffer);
    }
}

void ProtocolGame::parseChangeMapAwareRange(const InputMessagePtr& msg)
{
    const uint8_t xRange = msg->getU8();
    const uint8_t yRange = msg->getU8();

    g_map.setAwareRange({
        .left = static_cast<uint8_t>(xRange / 2 - (xRange + 1) % 2),
        .top = static_cast<uint8_t>(yRange / 2 - (yRange + 1) % 2),
        .right = static_cast<uint8_t>(xRange / 2),
        .bottom = static_cast<uint8_t>(yRange / 2)
                        });

    g_lua.callGlobalField("g_game", "onMapChangeAwareRange", xRange, yRange);
}

void ProtocolGame::parseCreaturesMark(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const auto& creature = g_map.getCreatureById(creatureId);
    const uint8_t squareType = msg->getU8();

    // Official 15.40 client (FUN_14065fc40): the colour byte only follows types 1, 2 and 3; any other type ends the
    // packet. Type 1 is the combat frame, 2 the PvP frame and 3 the melee swing of the player on that creature.
    uint8_t squareColor = 0;
    if (squareType >= 1 && squareType <= 3) {
        squareColor = msg->getU8();
    }

    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreaturesMark: could not get creature with id {}", creatureId);
        return;
    }

    if (squareType == 0) {
        creature->clearPvpFrame();
        creature->removeTimedSquare();
        return;
    }

    if (squareType == 2) {
        // Canary sends 255 (TEXTCOLOR_NONE) when the creature has no PvP frame
        if (squareColor == 0xff)
            creature->clearPvpFrame();
        else
            creature->setPvpFrame(Color::from8bit(squareColor != 0 ? squareColor : 1));
    } else if (squareType == 3) {
        // the byte is the kind of weapon, not a colour (FUN_1406e3940)
        g_lua.callGlobalField("g_game", "onMeleeSwing", creature, squareColor);
    } else if (squareType == 1) {
        creature->addTimedSquare(squareColor);
    }
}

void ProtocolGame::parseCreatureType(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    uint8_t type = msg->getU8();

    // summons also carry the master id; read it even if the creature is unknown
    uint32_t masterId = 0;
    if (type == Proto::CreatureTypeSummonOwn) {
        masterId = msg->getU32();
        if (m_localPlayer->getId() != masterId) {
            type = Proto::CreatureTypeSummonOther;
        }
    }

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureType: could not get creature with id {}", creatureId);
        return;
    }

    creature->setMasterId(masterId); // before setType, which notifies Lua
    creature->setType(type);
}

void ProtocolGame::setMapDescription(const InputMessagePtr& msg, const int x, const int y, const int z, const int width, const int height)
{
    int startz;
    int endz;
    int zstep;

    if (z > g_gameConfig.getMapSeaFloor()) {
        startz = z - g_gameConfig.getMapAwareUndergroundFloorRange();
        endz = std::min<int>(z + g_gameConfig.getMapAwareUndergroundFloorRange(), g_gameConfig.getMapMaxZ());
        zstep = 1;
    } else {
        startz = g_gameConfig.getMapSeaFloor();
        endz = 0;
        zstep = -1;
    }

    int skip = 0;
    for (auto nz = startz; nz != endz + zstep; nz += zstep) {
        skip = setFloorDescription(msg, x, y, nz, width, height, z - nz, skip);
    }

    g_game.updateMapLatency();
}

int ProtocolGame::setFloorDescription(const InputMessagePtr& msg, const int x, const int y, const int z, const int width, const int height, const int offset, int skip)
{
    for (auto nx = 0; nx < width; ++nx) {
        for (auto ny = 0; ny < height; ++ny) {
            const Position tilePos(x + nx + offset, y + ny + offset, z);
            if (skip == 0) {
                skip = setTileDescription(msg, tilePos);
            } else {
                g_map.cleanTile(tilePos);
                --skip;
            }
        }
    }
    return skip;
}

int ProtocolGame::setTileDescription(const InputMessagePtr& msg, const Position position)
{
    g_map.cleanTile(position);

    bool gotEffect = false;
    for (auto stackPos = 0; stackPos < 256; ++stackPos) {
        if (msg->peekU16() >= 0xff00) {
            return msg->getU16() & 0xff;
        }

        if (stackPos > g_gameConfig.getTileMaxThings()) {
            g_logger.traceError("ProtocolGame::setTileDescription: too many things, pos={}, stackpos={}", position, stackPos);
        }

        const auto& thing = getThing(msg);
        if (thing->isLocalPlayer()) {
            thing->static_self_cast<LocalPlayer>()->resetPreWalk();
        }

        g_map.addThing(thing, position, stackPos);
    }

    return 0;
}

Outfit ProtocolGame::getOutfit(const InputMessagePtr& msg, const bool parseMount/* = true*/) const
{
    Outfit outfit;

    uint16_t lookType = msg->getU16();

    if (lookType != 0) {
        outfit.setCategory(ThingCategoryCreature);
        const uint8_t head = msg->getU8();
        const uint8_t body = msg->getU8();
        const uint8_t legs = msg->getU8();
        const uint8_t feet = msg->getU8();
        const uint8_t addons = msg->getU8();

        if (!g_things.isValidDatId(lookType, ThingCategoryCreature)) {
            g_logger.traceError("invalid outfit looktype {}", lookType);
            lookType = 0;
        }

        outfit.setId(lookType);
        outfit.setHead(head);
        outfit.setBody(body);
        outfit.setLegs(legs);
        outfit.setFeet(feet);
        outfit.setAddons(addons);
    } else {
        uint16_t lookTypeEx = msg->getU16();
        if (lookTypeEx == 0) {
            outfit.setCategory(ThingCategoryEffect);
            outfit.setAuxId(13); // invisible effect id
        } else {
            if (!g_things.isValidDatId(lookTypeEx, ThingCategoryItem)) {
                g_logger.traceError("invalid outfit looktypeex {}", lookTypeEx);
                lookTypeEx = 0;
            }
            outfit.setCategory(ThingCategoryItem);
            outfit.setAuxId(lookTypeEx);
        }
    }

    if (parseMount) {
        const uint16_t mount = msg->getU16();
        if (mount != 0) {
            outfit.setMountHead(msg->getU8());
            outfit.setMountBody(msg->getU8());
            outfit.setMountLegs(msg->getU8());
            outfit.setMountFeet(msg->getU8());
        }
        outfit.setMount(mount);
    }

    if (g_game.getFeature(Otc::GameWingsAurasEffectsShader) && parseMount) {
        const uint16_t wings = msg->getU16();
        outfit.setWing(wings);

        const uint16_t auras = msg->getU16();
        outfit.setAura(auras);

        const uint16_t effects = msg->getU16();
        outfit.setEffect(effects);

        outfit.setShader(msg->getString());
    }

    return outfit;
}

ThingPtr ProtocolGame::getThing(const InputMessagePtr& msg)
{
    const uint16_t id = msg->getU16();
    if (id == 0) {
        throw Exception("ProtocolGame::getThing: invalid thing id");
    }

    if (id == Proto::UnknownCreature || id == Proto::OutdatedCreature || id == Proto::Creature) {
        return getCreature(msg, id);
    }

    return getItem(msg, id); // item
}

ThingPtr ProtocolGame::getMappedThing(const InputMessagePtr& msg) const
{
    const uint16_t x = msg->getU16();
    if (x != 0xffff) {
        const uint16_t y = msg->getU16();
        const uint8_t z = msg->getU8();

        const uint8_t stackpos = msg->getU8();
        assert(stackpos != UINT8_MAX);

        const Position& pos{ x, y, z };
        if (const auto& thing = g_map.getThing(pos, stackpos)) {
            return thing;
        }

        g_logger.traceError("no thing at pos:{}, stackpos:{}", pos, stackpos);
    } else {
        const uint32_t creatureId = msg->getU32();
        if (const auto& thing = g_map.getCreatureById(creatureId)) {
            return thing;
        }

        g_logger.traceError("ProtocolGame::getMappedThing: no creature with id {}", creatureId);
    }

    return nullptr;
}

CreaturePtr ProtocolGame::getCreature(const InputMessagePtr& msg, int type) const
{
    if (type == 0) {
        type = msg->getU16();
    }

    CreaturePtr creature;
    const bool known = type != Proto::UnknownCreature;
    if (type == Proto::OutdatedCreature || type == Proto::UnknownCreature) {
        // 15.40 (client.exe 1406571a0): the reading never depends on the creature existing here
        uint32_t creatureId = 0;
        if (known) {
            creatureId = msg->getU32();
            creature = g_map.getCreatureById(creatureId);
            if (!creature) {
                g_logger.traceError("ProtocolGame::getCreature: server said that a creature is known, but it's not");
            }
        } else {
            const uint32_t removeId = msg->getU32();
            const uint32_t id = msg->getU32();
            creatureId = id;

            if (id == removeId) {
                creature = g_map.getCreatureById(id);
            } else {
                g_map.removeCreatureById(removeId);
            }

            uint8_t creatureType;
            creatureType = msg->getU8();

            uint32_t masterId = 0;
            if (creatureType == Proto::CreatureTypeSummonOwn) {
                masterId = msg->getU32();
                if (m_localPlayer->getId() != masterId) {
                    creatureType = Proto::CreatureTypeSummonOther;
                }
            }

            const auto& name = g_game.formatCreatureName(msg->getString());

            if (!creature) {
                if ((id == m_localPlayer->getId()) ||
                    // fixes a bug server side bug where GameInit is not sent and local player id is unknown
                    (creatureType == Proto::CreatureTypePlayer && !m_localPlayer->getId() && name == m_localPlayer->getName())) {
                    creature = m_localPlayer;
                } else {
                    switch (creatureType) {
                        case Proto::CreatureTypePlayer:
                            creature = std::make_shared<Player>();
                            break;

                        case Proto::CreatureTypeNpc:
                            creature = std::make_shared<Npc>();
                            break;

                        case Proto::CreatureTypeHidden:
                        case Proto::CreatureTypeMonster:
                        case Proto::CreatureTypeSummonOwn:
                        case Proto::CreatureTypeSummonOther:
                            creature = std::make_shared<Monster>();
                            break;

                        default:
                            g_logger.traceError("ProtocolGame::getCreature: creature type is invalid");
                    }

                    if (creature) {
                        creature->onCreate();
                    }
                }
            }

            if (creature) {
                creature->setId(id);
                creature->setName(name);
                creature->setMasterId(masterId);

                g_map.addCreature(creature);
            }
        }

        const uint8_t healthPercent = msg->getU8();
        const auto direction = static_cast<Otc::Direction>(msg->getU8());
        const auto& outfit = getOutfit(msg);

        Light light;
        light.intensity = msg->getU8();
        light.color = msg->getU8();

        const uint16_t speed = msg->getU16();

        addCreatureIcon(msg, creatureId, true);

        const uint8_t skull = msg->getU8();
        const uint8_t shield = msg->getU8();

        // emblem is sent only when the creature is not known
        uint8_t emblem = 0;
        uint8_t creatureType = 0;
        uint8_t icon = 0;
        bool unpass = true;

        if (!known) {
            emblem = msg->getU8();
        }

        creatureType = msg->getU8();

        uint32_t masterId = 0;
        if (creatureType == Proto::CreatureTypeSummonOwn) {
            masterId = msg->getU32();
            if (m_localPlayer->getId() != masterId) {
                creatureType = Proto::CreatureTypeSummonOther;
            }
        } else if (creatureType == Proto::CreatureTypePlayer) {
            const uint8_t vocationId = msg->getU8();
            if (creature)
                creature->setVocation(vocationId);
        }

        icon = msg->getU8();
        // the official client 15.40 only knows chat, trade, traveler and hireling; any other value
        // (as the 3 "quest" and 4 "quest and trade" of older servers) shows no icon (FUN_1406e3160)
        if (icon != Otc::NpcIconChat && icon != Otc::NpcIconTrade && icon != Otc::NpcIconTraveler && icon != Otc::NpcIconHireling)
            icon = Otc::NpcIconNone;

        const uint8_t mark = msg->getU8(); // mark

        if (creature) {
            if (mark == 0xff) {
                creature->clearPvpFrame();
            } else {
                creature->setPvpFrame(Color::from8bit(mark));
            }
        }

        const uint8_t inspectionState = msg->getU8();
        if (creature)
            creature->setInspectionState(inspectionState);

        unpass = static_cast<bool>(msg->getU8());

        if (g_game.getFeature(Otc::GameCreaturePaperdoll)) {
            uint8_t size = msg->getU8();
            for (uint8_t i = 0; i < size; ++i) {
                const auto& paperdoll = getPaperdoll(msg);
                if (creature)
                    creature->attachPaperdoll(paperdoll);
            }
        }

        std::string shader;
        if (g_game.getFeature(Otc::GameCreatureShader)) {
            shader = msg->getString();
        }

        std::vector<uint16_t> attachedEffectList;
        if (g_game.getFeature(Otc::GameCreatureAttachedEffect)) {
            const uint8_t listSize = msg->getU8();
            for (auto i = -1; ++i < listSize;) {
                attachedEffectList.push_back(msg->getU16());
            }
        }

        if (creature) {
            creature->setHealthPercent(healthPercent);
            creature->turn(direction);
            creature->setOutfit(outfit);
            creature->setSpeed(speed);
            creature->setSkull(skull);
            creature->setShield(shield);
            creature->setPassable(!unpass);
            creature->setLight(light);
            creature->setMasterId(masterId);
            creature->setShader(shader);
            creature->clearTemporaryAttachedEffects();
            std::unordered_set<uint16_t> currentAttachedEffectIds;
            for (const auto& attachedEffect : creature->getAttachedEffects()) {
                currentAttachedEffectIds.insert(attachedEffect->getId());
            }

            for (const auto effectId : attachedEffectList) {
                const auto& effect = g_attachedEffects.getById(effectId);
                if (effect && currentAttachedEffectIds.find(effectId) == currentAttachedEffectIds.end()) {
                    const auto& clonedEffect = effect->clone();
                    clonedEffect->setPermanent(false);
                    creature->attachEffect(clonedEffect);
                }
            }

            if (emblem > 0) {
                creature->setEmblem(emblem);
            }

            if (creatureType > 0) {
                creature->setType(creatureType);
            }

            if (icon > 0) {
                creature->setIcon(icon);
            }

            if (creature == m_localPlayer && !m_localPlayer->isKnown()) {
                m_localPlayer->setKnown(true);
            }
        }
    } else if (type == Proto::Creature) {
        // this is send creature turn
        const uint32_t creatureId = msg->getU32();
        creature = g_map.getCreatureById(creatureId);
        if (!creature) {
            g_logger.traceError("ProtocolGame::getCreature: invalid creature");
        }

        const auto direction = static_cast<Otc::Direction>(msg->getU8());
        if (creature) {
            creature->turn(direction);
        }

        {
            const bool unpass = static_cast<bool>(msg->getU8());

            if (creature) {
                creature->setPassable(!unpass);
            }
        }
    } else {
        throw Exception("ProtocolGame::getCreature: invalid creature opcode");
    }

    return creature;
}

ItemPtr ProtocolGame::getItem(const InputMessagePtr& msg, int id)
{
    if (id == 0) {
        id = msg->getU16();
    }

    const auto& item = Item::create(id);

    if (!item) {
        throw Exception("ProtocolGame::getItem: unable to create item with invalid id {}", id);
    }

    if (item->getId() == 0) {
        throw Exception("ProtocolGame::getItem: unable to create item with invalid id {}", id);
    }

    if (item->isStackable() || item->isFluidContainer() || item->isSplash() || item->isChargeable()) {
        item->setCountOrSubType(g_game.getFeature(Otc::GameCountU16) ? msg->getU16() : msg->getU8());
    }

    if (item->isContainer()) {
        // a bit mask in the official client (item structure, 15.40): 1 loot flags, 2 content counter,
        // 8 obtain flags, each followed by its u32 in this order; 4 is only the loot highlight
        const uint8_t containerBits = msg->getU8();
        if (containerBits & 1)
            item->setLootContainerFlags(msg->getU32());
        if (containerBits & 2)
            item->setContainerContentCount(msg->getU32());
        if (containerBits & 8)
            item->setObtainContainerFlags(msg->getU32());
        if (containerBits & 4) {
            const auto& attachedEffect = AttachedEffect::create(252, ThingCategoryEffect);
            if (attachedEffect) {
                attachedEffect->setPermanent(true);
                attachedEffect->setOnTop(true);
                attachedEffect->setDrawOrder(DrawOrder::FIFTH);
                attachedEffect->setLootHighlight(true);
                item->attachEffect(attachedEffect);
            }
        }
    }

    if (item->isPodium()) {
        // 15.40 (client.exe, item_podio): u16 looktype, then 4 colors + addons, or u16 item shown when looktype is 0;
        // u16 mount (+4 colors when not 0); u8 direction; bool podium visible
        Outfit outfit;
        const uint16_t looktype = msg->getU16();
        if (looktype != 0) {
            outfit.setCategory(ThingCategoryCreature);
            outfit.setId(looktype);
            outfit.setHead(msg->getU8());
            outfit.setBody(msg->getU8());
            outfit.setLegs(msg->getU8());
            outfit.setFeet(msg->getU8());
            outfit.setAddons(msg->getU8());
        } else {
            const uint16_t lookTypeEx = msg->getU16();
            if (lookTypeEx != 0) {
                outfit.setCategory(ThingCategoryItem);
                outfit.setAuxId(lookTypeEx);
            }
        }

        const uint16_t lookMount = msg->getU16();
        if (lookMount != 0) {
            outfit.setMountHead(msg->getU8());
            outfit.setMountBody(msg->getU8());
            outfit.setMountLegs(msg->getU8());
            outfit.setMountFeet(msg->getU8());
        }
        outfit.setMount(lookMount);

        const uint8_t direction = msg->getU8();
        const bool podiumVisible = msg->getU8() != 0;
        item->setPodiumVisual(outfit, direction, podiumVisible);
    }

    if (item->getClassification()) {
        item->setTier(msg->getU8());
    }

    if (item->hasClockExpire() || item->hasExpire() || item->hasExpireStop()) {
        item->setDurationTime(msg->getU32());
        msg->getU8(); // Is brand-new
    }

    if (item->hasWearOut()) {
        item->setCharges(msg->getU32());
        msg->getU8(); // Is brand-new
    }

    if (item->isDecoKit()) {
        item->setDecoKitItemId(msg->getU16()); // the wrapped item: shown with the "Wrapped Item" marker
    }

    if (g_game.getFeature(Otc::GameItemShader)) {
        item->setShader(msg->getString());
    }

    if (g_game.getFeature(Otc::GameItemTooltipV8)) {
        item->setTooltip(msg->getString());
    }

    return item;
}

Position ProtocolGame::getPosition(const InputMessagePtr& msg)
{
    const uint16_t x = msg->getU16();
    const uint16_t y = msg->getU16();
    const uint8_t z = msg->getU8();

    return { x, y, z };
}

void ProtocolGame::parseShowDescription(const InputMessagePtr& msg)
{
    const uint32_t offerId = msg->getU32();
    const auto& offerdescription = msg->getString();

    g_lua.callGlobalField("g_game", "onParseStoreOfferDescriptions", offerId, offerdescription);
}

void ProtocolGame::parseBestiaryTracker(const InputMessagePtr& msg)
{
    uint8_t trackerType = 0;
    trackerType = msg->getU8(); // 0x00 for bestiary, 0x01 for boss
    const uint8_t size = msg->getU8();
    std::vector<std::tuple<uint16_t, uint32_t, uint16_t, uint16_t, uint16_t, uint8_t>> trackerData;

    for (auto i = 0; i < size; ++i) {
        const uint16_t raceID = msg->getU16();
        const uint32_t killCount = msg->getU32();
        const uint16_t firstUnlock = msg->getU16();
        const uint16_t secondUnlock = msg->getU16();
        const uint16_t lastUnlock = msg->getU16();
        const uint8_t status = msg->getU8();
        trackerData.emplace_back(raceID, killCount, firstUnlock, secondUnlock, lastUnlock, status);
    }

    g_lua.callGlobalField("g_game", "onParseCyclopediaTracker", trackerType, trackerData);
}

namespace
{
    constexpr uint8_t TASK_BOARD_TALISMAN_PATHS = 4;
    constexpr uint8_t TASK_BOARD_WEEKLY_BASE_SLOTS = 6;
    constexpr uint8_t TASK_BOARD_WEEKLY_EXPANDED_SLOTS = 9;
    constexpr uint32_t TASK_BOARD_SECONDS_PER_DAY = 24 * 60 * 60;

    using TaskBoardRaceIdSet = std::unordered_set<uint16_t>;

    constexpr uint16_t TASK_BOARD_TALISMAN_MAX_LEVEL = 355;

    // Bonus applied at a talisman level, in hundredths of percent. Same steps as the server
    // (taskboard/rules.lua): fast up to level 15, slower up to 55, then slowest.
    // Level 0 is the starting value shown by the official client (2.5% / 5%).
    uint16_t getTaskBoardTalismanBonusHundredths(const uint16_t level, const uint8_t pathIndex)
    {
        // The fourth path (extra bestiary progress) has its own steps
        const bool bestiary = pathIndex == 3;
        const uint32_t clamped = std::min<uint32_t>(level, TASK_BOARD_TALISMAN_MAX_LEVEL);
        const uint32_t first = std::min<uint32_t>(clamped, 15U);
        const uint32_t second = clamped > 15U ? std::min<uint32_t>(clamped - 15U, 40U) : 0U;
        const uint32_t third = clamped > 55U ? clamped - 55U : 0U;

        const uint32_t base = bestiary ? 500U : 250U;
        const uint32_t firstStep = bestiary ? 100U : 50U;
        const uint32_t secondStep = bestiary ? 50U : 25U;
        const uint32_t thirdStep = bestiary ? 20U : 10U;

        return static_cast<uint16_t>(base + first * firstStep + second * secondStep + third * thirdStep);
    }

    uint8_t getRemainingDaysUntil(const uint32_t unixTimestamp)
    {
        if (unixTimestamp == 0) {
            return 0;
        }

        const auto now = static_cast<uint32_t>(std::time(nullptr));
        if (unixTimestamp <= now) {
            return 0;
        }

        const auto remainingSeconds = unixTimestamp - now;
        const auto rawDays = (remainingSeconds + TASK_BOARD_SECONDS_PER_DAY - 1) / TASK_BOARD_SECONDS_PER_DAY;
        return static_cast<uint8_t>(std::min<uint32_t>(rawDays, 255));
    }

    std::vector<uint16_t> getAllMonsterRaceIds()
    {
        const auto& races = g_things.getAllRaces();
        std::vector<uint16_t> raceIds;
        raceIds.reserve(races.size());

        for (const auto& race : races) {
            // race.raceId is uint32_t; bound to uint16_t for the preferred-slot packet.
            if (race.boss || race.raceId == 0 || race.raceId > std::numeric_limits<uint16_t>::max()) {
                continue;
            }
            raceIds.emplace_back(static_cast<uint16_t>(race.raceId));
        }

        std::sort(raceIds.begin(), raceIds.end());
        raceIds.erase(std::unique(raceIds.begin(), raceIds.end()), raceIds.end());
        return raceIds;
    }

    constexpr uint16_t getSoulsealPointsForCategory(const uint32_t category) noexcept
    {
        // (category + 1) * 10 — max category that fits uint16_t is 6552; beyond that, clamp.
        const uint32_t points = (category + 1U) * 10U;
        return static_cast<uint16_t>(std::min<uint32_t>(points, std::numeric_limits<uint16_t>::max()));
    }

    constexpr uint8_t toSoulsealCategoryIndex(const RaceType& raceData) noexcept
    {
        return raceData.hasCategory
            ? static_cast<uint8_t>(std::min<uint32_t>(raceData.category, std::numeric_limits<uint8_t>::max()))
            : 0;
    }

    constexpr bool isTaskBoardSoulsealRace(const RaceType& raceData) noexcept
    {
        return raceData.hasCategory && !raceData.boss
            && raceData.raceId != 0
            && raceData.raceId <= std::numeric_limits<uint16_t>::max();
    }

    TaskBoardSoulsealEntryData makeTaskBoardSoulsealEntry(const uint16_t raceId, const RaceType& raceData, const bool done)
    {
        TaskBoardSoulsealEntryData entry;
        entry.raceId = raceId;
        entry.category = toSoulsealCategoryIndex(raceData);
        entry.soulsealPoints = raceData.hasCategory ? getSoulsealPointsForCategory(raceData.category) : 0;
        entry.done = done ? 1 : 0;
        entry.outfit = raceData.outfit;
        if (raceData.name.empty()) {
            entry.name = std::to_string(raceId);
        } else {
            entry.name = raceData.name;
        }
        return entry;
    }

    TaskBoardRaceIdSet readTaskBoardMasteredRaceIds(const InputMessagePtr& msg)
    {
        const uint16_t masteredCount = msg->getU16();
        TaskBoardRaceIdSet masteredRaceIds;
        masteredRaceIds.reserve(masteredCount);

        for (auto i = 0; std::cmp_less(i, masteredCount); ++i) {
            const uint16_t raceId = msg->getU16();
            if (raceId != 0) {
                masteredRaceIds.insert(raceId);
            }
        }

        return masteredRaceIds;
    }

    std::vector<TaskBoardSoulsealEntryData> buildTaskBoardSoulsealEntries(TaskBoardRaceIdSet&& masteredRaceIds)
    {
        const auto& races = g_things.getAllRaces();
        std::vector<TaskBoardSoulsealEntryData> entries;
        entries.reserve(races.size());

        for (const auto& raceData : races) {
            if (!isTaskBoardSoulsealRace(raceData)) {
                continue;
            }

            const auto raceId = static_cast<uint16_t>(raceData.raceId);
            const bool done = masteredRaceIds.erase(raceId) > 0;
            entries.emplace_back(makeTaskBoardSoulsealEntry(raceId, raceData, done));
        }

        for (const auto raceId : masteredRaceIds) {
            entries.emplace_back(makeTaskBoardSoulsealEntry(raceId, g_things.getRaceData(raceId), true));
        }

        return entries;
    }

    std::map<std::string, uint32_t> toBountyHeaderMap(const TaskBoardBountyHeaderData& header)
    {
        return {
            { "rerollPoints", header.rerollPoints },
            { "claimDaily", header.claimDaily },
            { "difficulty", header.difficulty },
            { "eliteEnabled", header.eliteEnabled },
            { "rerollLimit", header.rerollLimit }
        };
    }

    std::map<std::string, uint32_t> toBountyMonsterMap(const TaskBoardBountyMonsterData& monster)
    {
        return {
            { "taskIndex", monster.taskIndex },
            { "raceId", monster.raceId },
            { "currentKills", monster.currentKills },
            { "totalKills", monster.totalKills },
            { "rewardXp", monster.rewardXp },
            { "rewardPoints", monster.rewardPoints },
            { "rewardReroll", monster.rewardReroll },
            { "rarity", monster.rarity },
            { "isActive", monster.isActive },
            { "isCompleted", monster.isCompleted },
            { "isElite", monster.isElite },
            { "elitePoints", monster.elitePoints },
            { "dust", monster.dust }
        };
    }

    std::map<std::string, uint32_t> toTalismanMap(const TaskBoardTalismanData& talisman)
    {
        return {
            { "currentValue", talisman.currentValue },
            { "nextValue", talisman.nextValue },
            { "upgradeCost", talisman.upgradeCost },
            { "isActiveUpgrade", talisman.isActiveUpgrade }
        };
    }

    std::map<std::string, uint32_t> toPreferredSlotMap(const TaskBoardPreferredSlotData& slot)
    {
        return {
            { "slot", slot.slot },
            { "locked", slot.locked },
            { "preferred", slot.preferred },
            { "unwanted", slot.unwanted },
            { "price", slot.price }
        };
    }

    std::map<std::string, uint32_t> toWeeklyHeaderMap(const TaskBoardWeeklyHeaderData& header)
    {
        return {
            { "difficulty", header.difficulty },
            { "currentPlayerLevel", header.currentPlayerLevel },
            { "remainingDays", header.remainingDays },
            { "totalTaskSlots", header.totalTaskSlots },
            { "maxExperience", header.maxExperience },
            { "maxDeliveryExperience", header.maxDeliveryExperience },
            { "completedKillTasks", header.completedKillTasks },
            { "completedDeliveryTasks", header.completedDeliveryTasks },
            { "pointsEarned", header.pointsEarned },
            { "soulsealsEarned", header.soulsealsEarned },
            { "extraSlot", header.extraSlot }
        };
    }

    std::map<std::string, uint32_t> toWeeklyMonsterMap(const TaskBoardWeeklyMonsterData& monster)
    {
        return {
            { "raceId", monster.raceId },
            { "current", monster.current },
            { "total", monster.total },
            { "state", monster.state }
        };
    }

    std::map<std::string, uint32_t> toWeeklyItemMap(const TaskBoardWeeklyItemData& item)
    {
        return {
            { "slotIndex", item.slotIndex },
            { "itemId", item.itemId },
            { "current", item.current },
            { "total", item.total },
            { "claimed", item.claimed },
            { "state", item.state }
        };
    }

    std::map<std::string, std::string> toShopItemMap(const TaskBoardShopItemData& item)
    {
        return {
            { "id", std::to_string(item.id) },
            { "offerType", std::to_string(item.offerType) },
            { "title", item.title },
            { "description", item.description },
            { "price", std::to_string(item.price) },
            { "bought", std::to_string(item.bought) },
            { "lookType", std::to_string(item.lookType) },
            { "lookAddons", std::to_string(item.lookAddons) },
            { "itemId", std::to_string(item.itemId) },
            { "maxPurchases", std::to_string(item.maxPurchases) },
            { "currentPurchases", std::to_string(item.currentPurchases) },
            { "nextCost", std::to_string(item.nextCost) },
            { "status", std::to_string(item.status) }
        };
    }

}

void ProtocolGame::parseTaskBoardData(const InputMessagePtr& msg)
{
    const auto subtype = static_cast<Otc::TaskBoardType_t>(msg->getU8());
    switch (subtype) {
        case Otc::TASK_BOARD_BOUNTY:
            parseTaskBoardBountyData(msg);
            break;
        case Otc::TASK_BOARD_WEEKLY:
            parseTaskBoardWeeklyData(msg);
            break;
        case Otc::TASK_BOARD_HUNT_SHOP:
            parseTaskBoardShopData(msg);
            break;
        default:
            // 15.40 (client.exe 140676cb0) only knows 0, 1 and 2; the size of anything else is unknown, so the rest
            // of the message is dropped without throwing
            g_logger.warning("[ProtocolGame::parseTaskBoardData] Unknown subtype {}", static_cast<uint8_t>(subtype));
            msg->skipBytes(static_cast<uint16_t>(msg->getUnreadSize()));
            break;
    }
}

void ProtocolGame::parseTaskBoardBountyData(const InputMessagePtr& msg)
{
    TaskBoardBountyHeaderData headerData;
    std::vector<TaskBoardBountyMonsterData> monsters;
    std::vector<TaskBoardTalismanData> talismans;
    std::vector<TaskBoardPreferredSlotData> preferredSlots;

    const uint8_t offerCount = msg->getU8();
    monsters.reserve(offerCount);

    for (auto i = 0; std::cmp_less(i, offerCount); ++i) {
        TaskBoardBountyMonsterData monster;
        monster.taskIndex = msg->getU8();
        monster.raceId = msg->getU16();
        monster.totalKills = msg->getU16();
        monster.rewardXp = msg->getU32();
        uint8_t bountyState = 0;
        // 15.40 (read from the official client's bounty model): u32 Elite experience, u16 bounty points, u16 kills,
        // u8 state, u8 marker, bool Elite, u16 Elite Bounty Points, bool escalated, bool Bestiary completed, u16 dust.
        // The order follows the packet dump and the model offsets; the model names come from the QML roles (ASSUMED(15.40): field-to-offset link).
        // Types and order match 0x5B_TASKBOARD.txt type 0 (r3..r16); the header after the list matches r17..r37.
        const uint32_t eliteXp = msg->getU32();
        monster.rewardPoints = msg->getU16();
        monster.currentKills = msg->getU16();
        bountyState = msg->getU8();
        monster.rarity = std::min<uint8_t>(msg->getU8(), 3);
        monster.isElite = msg->getU8() != 0 ? 1 : 0;
        monster.elitePoints = msg->getU16();
        msg->getU8(); // isEscalated
        msg->getU8(); // isBestiaryCompleted
        monster.dust = msg->getU16();
        if (monster.isElite && eliteXp > 0) {
            monster.rewardXp = eliteXp;
        }
        // Server does not expose per-monster reroll reward; assume 1 for UI display.
        monster.rewardReroll = 1;
        monster.isActive = (bountyState == 1 || bountyState == 2) ? 1 : 0;
        monster.isCompleted = bountyState == 3 ? 1 : 0;
        monsters.emplace_back(monster);
    }

    headerData.rerollPoints = msg->getU8();
    const auto rerollMode = static_cast<Otc::TaskBoardBountyRerollMode_t>(msg->getU8());
    headerData.claimDaily = rerollMode == Otc::TASK_BOARD_BOUNTY_REROLL_DAILY_CLAIMABLE ? 1 : 0;
    const uint8_t serverDifficulty = msg->getU8();
    headerData.difficulty = std::clamp<uint8_t>(serverDifficulty + 1, 1, 4);
    headerData.eliteEnabled = msg->getU8() != 0 ? 1 : 0; // Elite option (controller setElite/isElite)
    g_game.setBountyState(serverDifficulty, headerData.eliteEnabled != 0);

    talismans.reserve(TASK_BOARD_TALISMAN_PATHS);
    for (uint8_t i = 0; std::cmp_less(i, TASK_BOARD_TALISMAN_PATHS); ++i) {
        TaskBoardTalismanData talisman;
        const uint16_t currentLevel = msg->getU16();
        talisman.isActiveUpgrade = msg->getU8();
        talisman.upgradeCost = msg->getU16();
        talisman.currentValue = getTaskBoardTalismanBonusHundredths(currentLevel, i);

        if (currentLevel >= TASK_BOARD_TALISMAN_MAX_LEVEL || talisman.upgradeCost == 0) {
            talisman.nextValue = 0;
        } else {
            talisman.nextValue = getTaskBoardTalismanBonusHundredths(static_cast<uint16_t>(currentLevel + 1), i);
        }
        talismans.emplace_back(talisman);
    }

    const uint8_t preferredSlotCount = msg->getU8();
    preferredSlots.reserve(preferredSlotCount);
    for (auto i = 0; std::cmp_less(i, preferredSlotCount); ++i) {
        TaskBoardPreferredSlotData slot;
        slot.slot = i + 1;
        slot.locked = msg->getU8() == 0 ? 1 : 0;
        slot.preferred = msg->getU16();
        slot.unwanted = msg->getU16();
        slot.price = 0;
        preferredSlots.emplace_back(slot);
    }

    // Reroll Token limit (10, 20 after the Elite shop upgrade); confirmed by the official texts and controller (isAtRerollTokenLimit)
    headerData.rerollLimit = msg->getU8();

    std::vector<std::map<std::string, uint32_t>> monsterData;
    monsterData.reserve(monsters.size());
    for (const auto& monster : monsters) {
        monsterData.emplace_back(toBountyMonsterMap(monster));
    }

    std::vector<std::map<std::string, uint32_t>> talismanData;
    talismanData.reserve(talismans.size());
    for (const auto& talisman : talismans) {
        talismanData.emplace_back(toTalismanMap(talisman));
    }

    g_lua.callGlobalField("g_game", "onBountyTaskData", toBountyHeaderMap(headerData), monsterData, talismanData);

    std::vector<std::map<std::string, uint32_t>> preferredSlotData;
    preferredSlotData.reserve(preferredSlots.size());
    for (const auto& slot : preferredSlots) {
        preferredSlotData.emplace_back(toPreferredSlotMap(slot));
    }

    g_lua.callGlobalField("g_game", "onBountyPreferredData", preferredSlotData, 0, getAllMonsterRaceIds());
}

void ProtocolGame::parseTaskBoardWeeklyData(const InputMessagePtr& msg)
{
    TaskBoardWeeklyHeaderData headerData;
    std::vector<TaskBoardWeeklyMonsterData> monsters;
    std::vector<TaskBoardWeeklyItemData> items;

    const uint16_t anyCreatureTotalKills = msg->getU16();
    const uint16_t anyCreatureCurrentKills = msg->getU16();

    const uint8_t killTasksCount = msg->getU8();
    monsters.reserve(killTasksCount + ((anyCreatureTotalKills > 0 || anyCreatureCurrentKills > 0) ? 1 : 0));

    if (anyCreatureTotalKills > 0 || anyCreatureCurrentKills > 0) {
        TaskBoardWeeklyMonsterData anyCreatureTask;
        anyCreatureTask.raceId = 0;
        anyCreatureTask.total = anyCreatureTotalKills;
        anyCreatureTask.current = anyCreatureCurrentKills;
        anyCreatureTask.state = (anyCreatureTotalKills > 0 && anyCreatureCurrentKills >= anyCreatureTotalKills) ? 1 : 0;
        monsters.emplace_back(anyCreatureTask);
    }

    for (auto i = 0; std::cmp_less(i, killTasksCount); ++i) {
        TaskBoardWeeklyMonsterData task;
        task.raceId = msg->getU16();
        task.total = msg->getU16();
        task.current = msg->getU16();
        // 15.40 (0x5B_TASKBOARD.txt type 1, r41..r44: u16, u16, u16, bool +0x24); the bool is not named by any role
        // of the official model (ASSUMED(15.40): completed)
        msg->getU8();
        task.state = (task.total > 0 && task.current >= task.total) ? 1 : 0;
        monsters.emplace_back(task);
    }

    const uint8_t deliveryTasksCount = msg->getU8();
    items.reserve(deliveryTasksCount);
    for (auto i = 0; std::cmp_less(i, deliveryTasksCount); ++i) {
        TaskBoardWeeklyItemData task;
        task.slotIndex = msg->getU8();
        task.itemId = msg->getU16();
        msg->getU8(); // unknown1
        msg->getU8(); // unknown2
        task.total = msg->getU32();
        task.current = msg->getU32();
        task.claimed = msg->getU8();
        task.state = (task.claimed != 0 || (task.total > 0 && task.current >= task.total)) ? 1 : 0;
        items.emplace_back(task);
    }

    const uint8_t difficultyMultiplier = msg->getU8();
    headerData.maxExperience = msg->getU32();
    headerData.maxDeliveryExperience = msg->getU32();
    headerData.completedKillTasks = msg->getU8();
    headerData.completedDeliveryTasks = msg->getU8();
    const uint8_t weeklyProgressFinished = msg->getU8();
    const uint8_t unlockedDifficulty = msg->getU8();
    const uint32_t resetTimestamp = msg->getU32();
    const uint8_t weeklyTaskExpansion = msg->getU8();
    headerData.pointsEarned = msg->getU32();
    // The server adds the Soulseals of the week only for clients from 15.21 on (Canary
    // usesWeeklySoulsealsTail); older clients would read into the next packet
    headerData.soulsealsEarned = msg->getU32();

    const bool hasGeneratedTasks = anyCreatureTotalKills > 0 || anyCreatureCurrentKills > 0 || killTasksCount > 0 || deliveryTasksCount > 0 || weeklyProgressFinished != 0;
    headerData.difficulty = hasGeneratedTasks ? std::clamp<uint8_t>(difficultyMultiplier + 1, 1, 4) : 0;
    headerData.currentPlayerLevel = m_localPlayer ? m_localPlayer->getLevel() : 0;
    headerData.remainingDays = getRemainingDaysUntil(resetTimestamp);
    headerData.totalTaskSlots = weeklyTaskExpansion != 0 ? TASK_BOARD_WEEKLY_EXPANDED_SLOTS : TASK_BOARD_WEEKLY_BASE_SLOTS;
    headerData.extraSlot = weeklyTaskExpansion != 0 ? 1 : 0;

    auto headerMap = toWeeklyHeaderMap(headerData);
    headerMap["unlockedDifficulty"] = std::clamp<uint8_t>(unlockedDifficulty + 1, 1, 4);
    headerMap["weeklyProgressFinished"] = weeklyProgressFinished;
    // unix time of the weekly reset: the board counts hours on the last day
    headerMap["resetTimestamp"] = resetTimestamp;

    std::vector<std::map<std::string, uint32_t>> monsterData;
    monsterData.reserve(monsters.size());
    for (const auto& monster : monsters) {
        monsterData.emplace_back(toWeeklyMonsterMap(monster));
    }

    std::vector<std::map<std::string, uint32_t>> itemData;
    itemData.reserve(items.size());
    for (const auto& item : items) {
        itemData.emplace_back(toWeeklyItemMap(item));
    }

    g_lua.callGlobalField("g_game", "onWeeklyTaskData", headerMap, monsterData, itemData);
}

void ProtocolGame::parseTaskBoardShopData(const InputMessagePtr& msg)
{
    std::vector<TaskBoardShopItemData> shopItems;
    const uint8_t offersCount = msg->getU8();
    shopItems.reserve(offersCount);

    for (auto i = 0; std::cmp_less(i, offersCount); ++i) {
        TaskBoardShopItemData item;
        item.id = i;

        const auto offerType = static_cast<Otc::TaskBoardShopOfferType_t>(msg->getU8());
        item.offerType = static_cast<uint8_t>(offerType);

        if (item.offerType >= Otc::TASK_BOARD_SHOP_ELITE_PROMOTION && item.offerType <= Otc::TASK_BOARD_SHOP_ELITE_REROLL_LIMIT) {
            // 15.40: offers of Elite Bounty Points, no title or description; the promotion carries a u16 like the Wheel one
            if (item.offerType == Otc::TASK_BOARD_SHOP_ELITE_PROMOTION) {
                const uint16_t purchasedDisplayValue = msg->getU16();
                item.currentPurchases = purchasedDisplayValue > 0 ? purchasedDisplayValue - 1 : 0;
            }
            item.price = msg->getU32();
            item.nextCost = item.price;
            item.status = msg->getU8();
            item.bought = item.status == Otc::TASK_BOARD_SHOP_STATUS_BOUGHT ? 1 : 0;
        } else if (offerType == Otc::TASK_BOARD_SHOP_OFFER_BONUS_PROMOTION) {
            const uint16_t purchasedDisplayValue = msg->getU16();
            item.nextCost = msg->getU32();
            const uint8_t status = msg->getU8();

            item.status = status;
            item.price = item.nextCost;
            item.currentPurchases = purchasedDisplayValue > 0 ? purchasedDisplayValue - 1 : 0;
            item.bought = (status == Otc::TASK_BOARD_SHOP_STATUS_BOUGHT || item.nextCost == 0) ? 1 : 0;
        } else {
            item.title = msg->getString();
            item.description = msg->getString();
            const uint32_t looktypeOrItemId = msg->getU32();

            uint8_t addons = 0;
            if (offerType == Otc::TASK_BOARD_SHOP_OFFER_OUTFIT) {
                addons = msg->getU8();
            }

            if (offerType == Otc::TASK_BOARD_SHOP_OFFER_ITEM_DOUBLE) {
                // TODO(winter-2025 follow-up): second item id (double bundle) is not yet used by UI.
                msg->getU32();
            }

            item.price = msg->getU32();
            const uint8_t status = msg->getU8();

            if (offerType == Otc::TASK_BOARD_SHOP_OFFER_OUTFIT) {
                item.lookType = looktypeOrItemId;
                item.lookAddons = addons;
            } else if (offerType == Otc::TASK_BOARD_SHOP_OFFER_MOUNT) {
                item.lookType = looktypeOrItemId;
            } else {
                item.itemId = looktypeOrItemId;
            }

            item.status = status;
            item.bought = status == Otc::TASK_BOARD_SHOP_STATUS_BOUGHT ? 1 : 0;
        }

        shopItems.emplace_back(item);
    }

    std::vector<std::map<std::string, std::string>> shopData;
    shopData.reserve(shopItems.size());
    for (const auto& item : shopItems) {
        shopData.emplace_back(toShopItemMap(item));
    }

    g_lua.callGlobalField("g_game", "onTaskHuntingShopData", shopData);
}

void ProtocolGame::parseTaskHuntingBasicData(const InputMessagePtr& msg)
{
    auto soulsealEntries = buildTaskBoardSoulsealEntries(readTaskBoardMasteredRaceIds(msg));
    g_lua.callGlobalField("g_game", "onSoulsealsData", soulsealEntries);
}

// 0xAF XPCHANGED, 15.40 (client.exe): s64 raw experience, s64 final experience (after the bonuses)
void ProtocolGame::parseExperienceTracker(const InputMessagePtr& msg)
{
    const int64_t rawExp = msg->get64();
    const int64_t finalExp = msg->get64();
    g_lua.callGlobalField("g_game", "onUpdateExperience", rawExp, finalExp);
}

// 0xB0 OUTFITMEMORIAL, 15.40 (client.exe, FUN_1406732a0): u32 x3 Golden Outfit prices (basic, one addon, full);
// three lists {u16 n, n x string16} with the owners of each Golden Outfit level; u16 x6 Royal Costume prices
// (silver and gold token of each level); three lists with the owners of each Royal Costume level
void ProtocolGame::parseOutfitMemorial(const InputMessagePtr& msg)
{
    const auto readOwners = [&msg]() {
        std::vector<std::vector<std::string>> owners(3);
        for (auto& level : owners) {
            const uint16_t count = msg->getU16();
            level.reserve(count);
            for (uint16_t i = 0; i < count; ++i) {
                level.emplace_back(msg->getString());
            }
        }
        return owners;
    };

    std::vector<uint32_t> goldenPrices;
    goldenPrices.reserve(3);
    for (int i = 0; i < 3; ++i) {
        goldenPrices.push_back(msg->getU32());
    }
    const auto goldenOwners = readOwners();

    std::vector<uint16_t> tokenPrices;
    tokenPrices.reserve(6);
    for (int i = 0; i < 6; ++i) {
        tokenPrices.push_back(msg->getU16());
    }
    const auto tokenOwners = readOwners();

    g_lua.callGlobalField("g_game", "onOutfitMemorial", goldenPrices, goldenOwners, tokenPrices, tokenOwners);
}

void ProtocolGame::parseLootContainers(const InputMessagePtr& msg)
{
    const bool quickLootFallbackToMainContainer = static_cast<bool>(msg->getU8());

    const uint8_t containersCount = msg->getU8();
    std::vector<std::tuple<uint8_t, uint16_t, uint16_t>> lootList;

    for (auto i = 0; i < containersCount; ++i) {
        const uint8_t categoryType = msg->getU8();
        const uint16_t lootContainerId = msg->getU16();
        uint16_t obtainerContainerId = 0;
        obtainerContainerId = msg->getU16();

        lootList.emplace_back(categoryType, lootContainerId, obtainerContainerId);
    }

    g_lua.callGlobalField("g_game", "onQuickLootContainers", quickLootFallbackToMainContainer, lootList);
}

void ProtocolGame::parseMonkData(const InputMessagePtr& msg) {
    const auto subtype = static_cast<Otc::VocationMonkTypes_t>(msg->getU8());
    switch (subtype) {
        case Otc::TYPES_MONK_HARMONY: {
            const uint8_t harmonyValue = msg->getU8();
            m_localPlayer->setHarmony(harmonyValue);
            break;
        }
        case Otc::TYPES_MONK_SERENE: {
            const auto hasSerene = static_cast<bool>(msg->getU8());
            m_localPlayer->setSerene(hasSerene);
            break;
        }
        case Otc::TYPES_MONK_VIRTUE: {
            // official format: count (u8) followed by one u16 virtue id per entry.
            // Reading only the count desynced the stream and dropped the rest of
            // the login bundle (VIP groups/list) for monk characters.
            const uint8_t virtueCount = msg->getU8();
            for (uint8_t i = 0; i < virtueCount; ++i) {
                const uint16_t virtueId = msg->getU16();
                g_logger.debug("Unused virtue {} TO-DO L4381", virtueId);
            }
            break;
        }
        default:
            break;
    }
}

void ProtocolGame::parseCyclopediaHouseAuctionMessage(const InputMessagePtr& msg)
{
    // 15.40 (client.exe 140672f70): u32 house, u8 action, u8 result; a bool only for an accepted bid
    // (action 1, result 0). The window reads it in Lua (house.lua); this is the reader without the module.
    msg->getU32(); // houseId
    const uint8_t action = msg->getU8();
    const uint8_t result = msg->getU8();
    if (action == 1 && result == 0) {
        msg->getU8(); // bool
    }
}

void ProtocolGame::parseCyclopediaHousesInfo(const InputMessagePtr& msg)
{
    msg->getU32(); // houseClientId
    msg->getU8(); // 0x00

    msg->getU8(); // accountHouseCount

    msg->getU8(); // 0x00

    msg->getU8(); // 3
    msg->getU8(); // 3

    msg->getU8(); // 0x01

    msg->getU8(); // 0x01
    msg->getU32(); // houseClientId

    const uint16_t housesList = msg->getU16(); // g_game().map.houses.getHouses()
    for (auto i = 0; i < housesList; ++i) {
        msg->getU32(); // getClientId
    }
    // TO-DO Lua // Otui
}

void ProtocolGame::parseCyclopediaHouseList(const InputMessagePtr& msg)
{
    const uint16_t housesCount = msg->getU16(); // housesCount
    for (auto i = 0; i < housesCount; ++i) {
        msg->getU32(); // clientId
        msg->getU8(); // 0x00 = Renovation, 0x01 = Available

        const auto type = static_cast<Otc::CyclopediaHouseState_t>(msg->getU8());
        switch (type) {
            case Otc::CYCLOPEDIA_HOUSE_STATE_AVAILABLE: {
                std::string bidderName = msg->getString();
                const auto isBidder = static_cast<bool>(msg->getU8());
                msg->getU8(); // disableIndex

                if (!bidderName.empty()) {
                    msg->getU32(); // bidEndDate
                    msg->getU64(); // highestBid
                    if (isBidder) {
                        msg->getU64(); // bidHolderLimit
                    }
                }
                break;
            }
            case Otc::CYCLOPEDIA_HOUSE_STATE_RENTED: {
                msg->getString(); // ownerName
                msg->getU32(); // paidUntil

                const auto isRented = static_cast<bool>(msg->getU8());
                if (isRented) {
                    msg->getU8(); // unknown
                    msg->getU8(); // unknown
                }
                break;
            }
            case Otc::CYCLOPEDIA_HOUSE_STATE_TRANSFER: {
                msg->getString(); // ownerName
                msg->getU32(); // paidUntil
                const auto isOwner = static_cast<bool>(msg->getU8());
                if (isOwner) {
                    msg->getU8(); // unknown
                    msg->getU8(); // unknown
                }
                msg->getU32(); // bidEndDate
                msg->getString(); // bidderName
                msg->getU8(); // unknown
                msg->getU64(); // internalBid

                const auto isNewOwner = static_cast<bool>(msg->getU8());
                if (isNewOwner) {
                    msg->getU8(); // acceptTransferError
                    msg->getU8(); // rejectTransferError
                }

                if (isOwner) {
                    msg->getU8(); // cancelTransferError
                }
                break;
            }
            case Otc::CYCLOPEDIA_HOUSE_STATE_MOVEOUT: {
                msg->getString(); // ownerName
                msg->getU32(); // paidUntil

                const auto isOwner = static_cast<bool>(msg->getU8());
                if (isOwner) {
                    msg->getU8(); // unknown
                    msg->getU8(); // unknown
                    msg->getU32(); // bidEndDate
                    msg->getU8(); // unknown
                } else {
                    msg->getU32(); // bidEndDate
                }

                break;
            }
        }
    }
    // TO-DO Lua - Otui
}

void ProtocolGame::parseSupplyStash(const InputMessagePtr& msg)
{
    const uint16_t itemsCount = msg->getU16();
    std::vector<std::vector<uint32_t>> stashItems;

    for (auto i = 0; i < itemsCount; ++i) {
        uint16_t itemId = msg->getU16();
        uint32_t amount = msg->getU32();
        stashItems.push_back({ itemId, amount });
    }

    g_lua.callGlobalField("g_game", "onSupplyStashEnter", stashItems);
}

void ProtocolGame::parseSpecialContainer(const InputMessagePtr& msg)
{
    const bool stashAvailable = msg->getU8() != 0;
    const bool marketAvailable = msg->getU8() != 0;
    if (const auto& player = g_game.getLocalPlayer()) {
        player->setSupplyStashAvailable(stashAvailable);
        player->setMarketAvailable(marketAvailable);
    }
}

void ProtocolGame::parsePartyAnalyzer(const InputMessagePtr& msg)
{
    // 15.40 (official 0x2B): no time limit; every message reaches the window (the names come only in some of them)
    const uint32_t startTime = msg->getU32(); // session minutes
    const uint32_t leaderID = msg->getU32(); // leader ID
    const uint8_t lootType = msg->getU8(); // price type

    const uint8_t partyMembersSize = msg->getU8();
    std::vector<PartyMemberData> membersData;
    for (auto i = 0; i < partyMembersSize; ++i) {
        const uint32_t memberID = msg->getU32(); // party member id
        const uint8_t highlight = msg->getU8(); // highlight
        const uint64_t loot = msg->getU64(); // loot
        const uint64_t supply = msg->getU64(); // supply
        const uint64_t damage = msg->getU64(); // damage
        const uint64_t healing = msg->getU64(); // healing

        membersData.emplace_back(memberID, highlight, loot, supply, damage, healing);
    }

    std::vector<PartyMemberName> membersName;
    const bool hasNamesBool = static_cast<bool>(msg->getU8());
    if (hasNamesBool) {
        const uint8_t membersNameSize = msg->getU8();
        for (auto i = 0; i < membersNameSize; ++i) {
            const uint32_t memberID = msg->getU32(); // party member id
            const std::string memberName = msg->getString(); // party member name
            membersName.emplace_back(memberID, memberName);
        }
    }

    g_lua.callGlobalField("g_game", "onPartyAnalyzer", startTime, leaderID, lootType, membersData, membersName);
}

void ProtocolGame::parseImbuementDurations(const InputMessagePtr& msg)
{
    const uint8_t itemListCount = msg->getU8(); // amount of items to display
    std::vector<ImbuementTrackerItem> itemList;

    for (auto i = 0; i < itemListCount; ++i) {
        ImbuementTrackerItem item(msg->getU8()); // slot
        item.item = getItem(msg);

        std::map<uint8_t, ImbuementSlot> slots;

        const uint8_t slotsCount = msg->getU8(); // total amount of imbuing slots on item
        item.totalSlots = slotsCount; // Store the total number of slots
        if (slotsCount == 0) {
            itemList.emplace_back(item); // Still add the item even if it has no slots for completeness
            continue;
        }

        for (auto slotIndex = 0; slotIndex < slotsCount; ++slotIndex) {
            const bool slotImbued = static_cast<bool>(msg->getU8()); // 0 - empty, 1 - imbued
            if (!slotImbued) {
                continue;
            }

            ImbuementSlot slot(slotIndex);
            slot.name = msg->getString();
            slot.iconId = msg->getU16();
            slot.duration = msg->getU32();
            slot.state = msg->getU8(); // 0 - paused, 1 - decaying
            slots.emplace(slotIndex, slot);
        }

        item.slots = slots;
        itemList.emplace_back(item);
    }

    g_lua.callGlobalField("g_game", "onUpdateImbuementTracker", itemList);
}

void ProtocolGame::parsePassiveCooldown(const InputMessagePtr& msg)
{
    // 15.40 (client.exe 140676330): u8 ability id, u8 type; 0: u32, u32, bool; 1: u8, u8
    const uint8_t abilityId = msg->getU8();
    const uint8_t dataType = msg->getU8();
    if (dataType == 0) {
        const uint32_t currentCooldown = msg->getU32(); // timestamp (partial) - current cooldown
        const uint32_t maxCooldown = msg->getU32();     // timestamp (total) - max cooldown
        const bool canDecay = msg->getU8() != 0;        // (bool) timer is running? => used as canDecay
        g_lua.callGlobalField("g_game", "onPassiveData", currentCooldown, maxCooldown, canDecay, abilityId);
    } else if (dataType == 1) {
        // ASSUMED(15.40): meaning of the two bytes
        const uint8_t first = msg->getU8();
        const uint8_t second = msg->getU8();
        g_lua.callGlobalField("g_game", "onPassiveDataExtra", abilityId, first, second);
    }
}

void ProtocolGame::parseClientCheck(const InputMessagePtr& msg)
{
    const uint32_t size = msg->getU32();
    for (uint32_t i = 0; i < size; ++i) {
        msg->getU8(); // unknown
    }
}

void ProtocolGame::parseGameNews(const InputMessagePtr& msg)
{
    msg->getU32(); // category id
    msg->getU8(); // page number

    // TODO: implement game news usage
}

void ProtocolGame::parseCloseDepotSearch(const InputMessagePtr& /*msg*/)
{
    g_lua.callGlobalField("g_game", "onDepotSearchClose");
}

// the tier byte only exists for items that have an upgrade classification
static uint8_t getDepotSearchTier(const InputMessagePtr& msg, const uint16_t itemId)
{
    const auto& thingType = g_things.getThingType(itemId, ThingCategoryItem);
    return thingType && thingType->getClassification() > 0 ? msg->getU8() : 0;
}

void ProtocolGame::parseDepotSearchItems(const InputMessagePtr& msg)
{
    const uint16_t itemsCount = msg->getU16();
    std::vector<std::vector<uint16_t>> items;
    items.reserve(itemsCount);

    for (auto i = 0; i < itemsCount; ++i) {
        const uint16_t itemId = msg->getU16();
        const uint8_t tier = getDepotSearchTier(msg, itemId);
        const uint16_t count = msg->getU16();
        items.push_back({ itemId, tier, count });
    }

    g_lua.callGlobalField("g_game", "onDepotSearchItems", items);
}

// Character Auction dialog (0x80). Layout read from the 15.40 client.
void ProtocolGame::parseCharacterTradeConfiguration(const InputMessagePtr& msg)
{
    enum DataType : uint8_t { BaseData = 0, Items = 1, StoreItems = 2, Highlights = 3, Summary = 4 };

    const uint8_t dataType = msg->getU8();
    switch (dataType) {
        case BaseData: {
            const auto name = msg->getString();
            const uint16_t level = msg->getU16();
            const uint8_t vocation = msg->getU8(); // value % 10 is the base vocation, 10 and above is promoted
            // 0x80_CHARACTER_TRADE_CONFIGURATION.txt: visual(1, ?, ?), colors confirmed; ASSUMED(15.40): addons byte and
            // the item id of looktype 0 are read (the .txt leaves those two arguments unidentified)
            const Outfit outfit = getOutfit(msg, false);
            const uint8_t worldType = msg->getU8();
            const uint32_t minimumEnd = msg->getU32();
            const uint32_t maximumEnd = msg->getU32();
            const uint16_t minimumBid = msg->getU16();

            const uint8_t conditionCount = msg->getU8();
            std::vector<std::tuple<std::string, bool>> conditions;
            conditions.reserve(conditionCount);
            for (auto i = 0; i < conditionCount; ++i) {
                const auto text = msg->getString();
                const bool fulfilled = msg->getU8() != 0;
                conditions.emplace_back(text, fulfilled);
            }

            g_lua.callGlobalField("g_game", "onCharacterTradeBaseData", name, level, vocation, outfit, worldType, minimumEnd, maximumEnd, minimumBid, conditions);
            break;
        }

        case Items:
        case StoreItems: {
            const uint16_t itemCount = msg->getU16();
            std::vector<std::vector<uint32_t>> items;
            items.reserve(itemCount);
            for (auto i = 0; i < itemCount; ++i) {
                const uint16_t itemId = msg->getU16();
                const uint8_t tier = getDepotSearchTier(msg, itemId);
                const uint32_t amount = msg->getU32();
                items.push_back({ itemId, tier, amount });
            }

            g_lua.callGlobalField("g_game", dataType == Items ? "onCharacterTradeItems" : "onCharacterTradeStoreItems", items);
            break;
        }

        case Highlights: {
            const uint8_t groupCount = msg->getU8();
            std::vector<std::tuple<uint8_t, std::string, std::vector<std::tuple<uint16_t, std::string>>>> groups;
            groups.reserve(groupCount);
            for (auto i = 0; i < groupCount; ++i) {
                const uint8_t category = msg->getU8();
                const auto categoryName = msg->getString();

                const uint16_t entryCount = msg->getU16();
                std::vector<std::tuple<uint16_t, std::string>> entries;
                entries.reserve(entryCount);
                for (auto j = 0; j < entryCount; ++j) {
                    const uint16_t highlightId = msg->getU16();
                    entries.emplace_back(highlightId, msg->getString());
                }
                groups.emplace_back(category, categoryName, entries);
            }

            g_lua.callGlobalField("g_game", "onCharacterTradeHighlights", groups);
            break;
        }

        case Summary: {
            const uint16_t fee = msg->getU16();
            const uint8_t errorCount = msg->getU8();
            std::vector<std::string> errors;
            errors.reserve(errorCount);
            for (auto i = 0; i < errorCount; ++i) {
                errors.emplace_back(msg->getString());
            }

            g_lua.callGlobalField("g_game", "onCharacterTradeSummary", fee, errors);
            break;
        }

        default:
            throw Exception("ProtocolGame::parseCharacterTradeConfiguration: unknown data type {}", dataType);
    }
}

void ProtocolGame::parseDepotSearchDetail(const InputMessagePtr& msg)
{
    const uint16_t itemId = msg->getU16();
    const uint8_t tier = getDepotSearchTier(msg, itemId);

    const auto readItems = [this, &msg] {
        const uint8_t size = msg->getU8();
        std::vector<ItemPtr> items;
        items.reserve(size);
        for (auto i = 0; i < size; ++i) {
            items.emplace_back(getItem(msg));
        }
        return items;
    };

    const uint32_t depotCount = msg->getU32();
    const auto depotItems = readItems();
    const uint32_t inboxCount = msg->getU32();
    const auto inboxItems = readItems();

    // a list in the protocol: read every entry, so the next packet starts where it should
    const uint8_t stashSize = msg->getU8();
    std::vector<std::vector<uint32_t>> stashItems;
    stashItems.reserve(stashSize);
    for (auto i = 0; i < stashSize; ++i) {
        const uint32_t stashItemId = msg->getU16();
        const uint32_t stashItemCount = msg->getU32();
        stashItems.push_back({ stashItemId, stashItemCount });
    }

    g_lua.callGlobalField("g_game", "onDepotSearchDetail", itemId, tier, depotCount, depotItems, inboxCount, inboxItems, stashItems);
}

void ProtocolGame::parseBlessDialog(const InputMessagePtr& msg)
{
    BlessDialogData data;

    data.totalBless = msg->getU8();
    for (auto i = 0; i < data.totalBless; ++i) {
        BlessData bless{};
        bless.blessBitwise = msg->getU16();
        bless.playerBlessCount = msg->getU8();
        bless.store = msg->getU8();
        data.blesses.emplace_back(bless);
    }

    data.premium = msg->getU8();
    data.promotion = msg->getU8();
    data.pvpMinXpLoss = msg->getU8();
    data.pvpMaxXpLoss = msg->getU8();
    data.pveExpLoss = msg->getU8();
    data.equipPvpLoss = msg->getU8();
    data.equipPveLoss = msg->getU8();
    data.skull = msg->getU8();
    data.aol = msg->getU8();

    const uint8_t logCount = msg->getU8();
    for (auto i = 0; i < logCount; ++i) {
        LogData log;
        log.timestamp = msg->getU32();
        log.colorMessage = msg->getU8();
        log.historyMessage = msg->getString();
        data.logs.emplace_back(log);
    }

    g_lua.callGlobalField("g_game", "onUpdateBlessDialog", data);
}

void ProtocolGame::parseRestingAreaState(const InputMessagePtr& msg)
{
    const uint8_t zone = msg->getU8();
    // 15.40 (official): only the bool; the bonus text is built by the Lua module
    uint8_t state = 0;
    std::string message;

    g_lua.callGlobalField("g_game", "onRestingAreaState", zone, state, message);
}

void ProtocolGame::parseUpdateImpactTracker(const InputMessagePtr& msg)
{
    const uint8_t analyzerType = msg->getU8();
    const uint32_t amount = msg->getU32();

    // 15.40 (client.exe 1406646a0): u8 type, u32 value; type 1: u32 (+0x2c), u8 element; type 2: u8 element, string16
    uint8_t effect = 0;  // Default effect for healing
    std::string target = "";  // Default empty target
    uint32_t extra = 0; // type 1 only, ASSUMED(15.40): meaning unknown

    if (analyzerType == 1) {  // ANALYZER_DAMAGE_DEALT
        extra = msg->getU32();
        effect = msg->getU8();  // Element/combat type
    } else if (analyzerType == 2) {  // ANALYZER_DAMAGE_RECEIVED
        effect = msg->getU8();  // Element/combat type
        target = msg->getString();  // Target name
    }

    // Call the onImpactTracker callback to expose the data to Lua
    g_lua.callGlobalField("g_game", "onImpactTracker", analyzerType, amount, effect, target, extra);
}

void ProtocolGame::parseItemsPrice(const InputMessagePtr& msg)
{
    const uint16_t priceCount = msg->getU16(); // count

    std::map<uint16_t, uint64_t> prices; // market average value per item (tier 0)
    for (auto i = 0; i < priceCount; ++i) {
        const uint16_t itemId = msg->getU16(); // item client id
        // made-up client ids (id 0 or no thing type) count as not classified: no tier byte.
        // Reads the thing type directly instead of creating an Item per entry.
        const uint8_t tier = readTierIfClassified(msg, itemId);
        const uint64_t price = msg->getU64();

        if (tier == 0) {
            prices[itemId] = price;
        }
    }

    g_lua.callGlobalField("g_game", "onItemsPrice", prices);
}

void ProtocolGame::parseUpdateSupplyTracker(const InputMessagePtr& msg)
{
    const auto itemId = msg->getU16(); // item client ID

    // Call the onSupplyTracker callback to expose the data to Lua
    g_lua.callGlobalField("g_game", "onSupplyTracker", itemId);
}

void ProtocolGame::parseUpdateLootTracker(const InputMessagePtr& msg)
{
    const auto& item = getItem(msg);
    const auto& itemName = msg->getString();

    // Call the onLootStats callback to expose the data to Lua
    g_lua.callGlobalField("g_game", "onLootStats", item, itemName);
}

void ProtocolGame::parseBestiaryEntryChanged(const InputMessagePtr& msg)
{
    msg->getU16(); // monster ID

    // TODO: implement bestiary entry changed usage
}

void ProtocolGame::parseCyclopediaCharacterInfo(const InputMessagePtr& msg)
{
    const auto type = static_cast<Otc::CyclopediaCharacterInfoType_t>(msg->getU8());

    // 0: Send no error
    // 1: No data available at the moment.
    // 2: You are not allowed to see this character's data.
    // 3: You are not allowed to inspect this character.
    const uint8_t errorCode = msg->getU8();
    if (errorCode > 0) {
        return;
    }

    switch (type) {
        case Otc::CYCLOPEDIA_CHARACTERINFO_BASEINFORMATION:
        {
            msg->getString(); // player name
            msg->getString(); // player vocation name
            msg->getU16(); // player level
            getOutfit(msg, false);
            msg->getU8(); // ???
            msg->getString(); // current title name
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_GENERALSTATS:
        {
            CyclopediaCharacterGeneralStats stats;
            stats.experience = msg->getU64();
            stats.level = msg->getU16();
            stats.levelPercent = msg->getU16() / 100;
            stats.baseExpGain = msg->getU16();
            stats.lowLevelExpBonus = msg->getU16();
            stats.XpBoostPercent = msg->getU16();
            stats.staminaExpBonus = msg->getU16();
            stats.XpBoostBonusRemainingTime = msg->getU16();
            stats.canBuyXpBoost = msg->getU8();
            stats.health = msg->getU32();
            stats.maxHealth = msg->getU32();
            stats.mana = msg->getU32();
            stats.maxMana = msg->getU32();
            stats.soul = msg->getU8();
            stats.staminaMinutes = msg->getU16();
            stats.regenerationCondition = msg->getU16();
            stats.offlineTrainingTime = msg->getU16();
            stats.speed = msg->getU16();
            stats.baseSpeed = msg->getU16();
            stats.capacity = msg->getU32();
            stats.baseCapacity = msg->getU32();
            stats.freeCapacity = msg->getU32();

            // 15.40 (client.exe 140665ab0): u8 n x {u8 skill id, u16 level, u16 base, u16 loyalty, u16 percent};
            // id 1 is the magic level, the others go to the list in the order they come (the Canary: fist to fishing)
            std::vector<std::vector<uint16_t>> skills;
            stats.magicLevel = stats.baseMagicLevel = stats.loyaltyMagicLevel = stats.magicLevelPercent = 0;
            const uint8_t skillCount = msg->getU8();
            for (auto i = 0; i < skillCount; ++i) {
                const uint8_t skillId = msg->getU8();
                const uint16_t skillLevel = msg->getU16();
                const uint16_t baseSkill = msg->getU16();
                const uint16_t loyaltySkill = msg->getU16();
                const uint16_t skillPercent = msg->getU16();
                if (skillId == 1) {
                    stats.magicLevel = skillLevel;
                    stats.baseMagicLevel = baseSkill;
                    stats.loyaltyMagicLevel = loyaltySkill;
                    stats.magicLevelPercent = skillPercent;
                } else {
                    skills.push_back({ skillLevel, baseSkill, static_cast<uint16_t>(skillPercent / 100) });
                }
            }

            // u8 n x {u8 element, s16 specialized magic level}
            const uint8_t combatCount = msg->getU8();
            std::vector<std::tuple<uint8_t, int16_t>> combats;
            for (auto i = 0; i < combatCount; ++i) {
                const uint8_t element = msg->getU8();
                const auto specializedMagicLevel = static_cast<int16_t>(msg->getU16());
                combats.emplace_back(element, specializedMagicLevel);
            }

            // three u16 close the type 1 (+0x94, +0x98 and one more); ASSUMED(15.40): meaning unknown
            std::vector<uint16_t> closingValues;
            for (auto i = 0; i < 3; ++i) {
                closingValues.emplace_back(msg->getU16());
            }

            g_game.processCyclopediaCharacterGeneralStats(stats, skills, combats, closingValues);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_COMBATSTATS:
        {
            std::vector<std::vector<uint16_t>> additionalSkillsArray;

            std::vector<std::vector<uint16_t>> forgeSkillsArray;

            msg->getU16(); // Cleave Percent
            msg->getU16(); // Magic Shield Capacity Flat
            msg->getU16(); // Magic Shield Capacity Percent

            std::vector<uint16_t> perfectShotDamageRangesArray;

            for (auto i = 1; i <= 5; i++) {
                const uint16_t perfectShotDamageRange = msg->getU16();
                perfectShotDamageRangesArray.emplace_back(perfectShotDamageRange);
            }

            msg->getU16(); // Damage reflection

            CyclopediaCharacterCombatStats data;
            data.haveBlessings = msg->getU8();
            msg->getU8(); // total blessings

            data.weaponMaxHitChance = msg->getU16();
            data.weaponElement = msg->getU8();
            data.weaponElementDamage = msg->getU8();
            data.weaponElementType = msg->getU8();
            data.armor = msg->getU16();
            data.defense = msg->getU16();
            const double mitigation = msg->getDouble();

            const uint8_t combatCount = msg->getU8();
            std::vector<std::tuple<uint8_t, uint16_t>> combatsArray;

            for (auto i = 0; i < combatCount; ++i) {
                const uint8_t element = msg->getU8();
                const uint16_t clientModifier = msg->getU16();
                combatsArray.emplace_back(element, clientModifier);
            }

            const uint8_t concoctionsCount = msg->getU8();
            std::vector<std::tuple<uint16_t, uint16_t>> concoctionsArray;

            for (auto i = 0; i < concoctionsCount; ++i) {
                const uint16_t concoctionFirst = msg->getU16();
                const uint16_t concoctionSecond = msg->getU16();
                concoctionsArray.emplace_back(concoctionFirst, concoctionSecond);
            }

            g_game.processCyclopediaCharacterCombatStats(data, mitigation, additionalSkillsArray, forgeSkillsArray, perfectShotDamageRangesArray, combatsArray, concoctionsArray);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_RECENTDEATHS:
        {
            CyclopediaCharacterRecentDeaths data;
            msg->getU16();
            msg->getU16();

            const uint16_t entriesCount = msg->getU16();
            for (auto i = 0; i < entriesCount; ++i) {
                RecentDeathEntry entry;
                entry.timestamp = msg->getU32();
                entry.cause = msg->getString();
                data.entries.emplace_back(entry);
            }

            g_game.processCyclopediaCharacterRecentDeaths(data);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_RECENTPVPKILLS:
        {
            CyclopediaCharacterRecentPvPKills data;
            msg->getU16();
            msg->getU16();

            const uint16_t entriesCount = msg->getU16();
            for (auto i = 0; i < entriesCount; ++i) {
                RecentPvPKillEntry entry;
                entry.timestamp = msg->getU32();
                entry.description = msg->getString();
                entry.status = msg->getU8();
                data.entries.emplace_back(entry);
            }

            g_game.processCyclopediaCharacterRecentPvpKills(data);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_ACHIEVEMENTS:
        {
            // 15.40 (official 0xDA type 5): u16 points, u16 secrets, u16 n x {u16 id, u32 time, bool secret;
            // when secret: string16 name, string16 description, u8 grade}. Read only (the tab is done in Lua).
            msg->getU16();
            msg->getU16();
            const uint16_t achievementCount = msg->getU16();
            for (auto i = 0; i < achievementCount; ++i) {
                msg->getU16();
                msg->getU32();
                if (msg->getU8() != 0) {
                    msg->getString();
                    msg->getString();
                    msg->getU8();
                }
            }
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_ITEMSUMMARY:
        {
            CyclopediaCharacterItemSummary data;

            const uint16_t inventoryItemsCount = msg->getU16();
            for (auto i = 0; i < inventoryItemsCount; ++i) {
                ItemSummary item;
                const uint16_t itemId = msg->getU16();
                const auto& itemCreated = Item::create(itemId);
                const uint16_t classification = itemCreated->getClassification();

                uint8_t itemTier = 0;
                if (classification > 0) {
                    itemTier = msg->getU8();
                }

                item.itemId = itemId;
                item.tier = itemTier;
                item.amount = msg->getU32();
                data.inventory.emplace_back(item);
            }

            const uint16_t storeItemsCount = msg->getU16();
            for (auto i = 0; i < storeItemsCount; ++i) {
                ItemSummary item;
                const uint16_t itemId = msg->getU16();
                const auto& itemCreated = Item::create(itemId);
                const uint16_t classification = itemCreated->getClassification();

                uint8_t itemTier = 0;
                if (classification > 0) {
                    itemTier = msg->getU8();
                }

                item.itemId = itemId;
                item.tier = itemTier;
                item.amount = msg->getU32();
                data.store.emplace_back(item);
            }

            const uint16_t stashItemsCount = msg->getU16();
            for (auto i = 0; i < stashItemsCount; ++i) {
                ItemSummary item;
                const uint16_t itemId = msg->getU16();
                const auto& thing = g_things.getThingType(itemId, ThingCategoryItem);
                if (!thing) {
                    // the amount is still in the message: read it so the rest stays in step
                    // (tier taken as absent: ASSUMED(15.40))
                    msg->getU32();
                    continue;
                }
                const uint16_t classification = thing->getClassification();

                uint8_t itemTier = 0;
                if (classification > 0) {
                    itemTier = msg->getU8();
                }

                item.itemId = itemId;
                item.tier = itemTier;
                item.amount = msg->getU32();
                data.stash.emplace_back(item);
            }

            const uint16_t depotItemsCount = msg->getU16();
            for (auto i = 0; i < depotItemsCount; ++i) {
                ItemSummary item;
                const uint16_t itemId = msg->getU16();
                const auto& itemCreated = Item::create(itemId);
                const uint16_t classification = itemCreated->getClassification();

                uint8_t itemTier = 0;
                if (classification > 0) {
                    itemTier = msg->getU8();
                }

                item.itemId = itemId;
                item.tier = itemTier;
                item.amount = msg->getU32();
                data.depot.emplace_back(item);
            }

            const uint16_t inboxItemsCount = msg->getU16();
            for (auto i = 0; i < inboxItemsCount; ++i) {
                ItemSummary item;
                const uint16_t itemId = msg->getU16();
                const auto& itemCreated = Item::create(itemId);
                const uint16_t classification = itemCreated->getClassification();

                uint8_t itemTier = 0;
                if (classification > 0) {
                    itemTier = msg->getU8();
                }

                item.itemId = itemId;
                item.tier = itemTier;
                item.amount = msg->getU32();
                data.inbox.emplace_back(item);
            }

            g_game.processCyclopediaCharacterItemSummary(data);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_OUTFITSMOUNTS:
        {
            const uint16_t outfitsSize = msg->getU16();
            std::vector<CharacterInfoOutfits> outfits;

            for (auto i = 0; i < outfitsSize; ++i) {
                CharacterInfoOutfits outfit;
                outfit.lookType = msg->getU16();
                outfit.name = msg->getString();
                outfit.addons = msg->getU8();
                outfit.type = msg->getU8(); // store / quest / none
                outfit.isCurrent = msg->getU32(); // 1000 = true / 0 = false
                outfits.emplace_back(outfit);
            }

            OutfitColorStruct currentOutfit;
            if (outfitsSize > 0) {
                currentOutfit.lookHead = msg->getU8();
                currentOutfit.lookBody = msg->getU8();
                currentOutfit.lookLegs = msg->getU8();
                currentOutfit.lookFeet = msg->getU8();
            }

            const uint16_t mountsSize = msg->getU16();
            std::vector<CharacterInfoMounts> mounts;

            for (auto i = 0; i < mountsSize; ++i) {
                CharacterInfoMounts mount;
                mount.mountId = msg->getU16();
                mount.name = msg->getString();
                mount.type = msg->getU8(); // store / quest / none
                mount.isCurrent = msg->getU32(); // 1000 = true / 0 = false
                mounts.emplace_back(mount);
            }

            if (mountsSize > 0) {
                currentOutfit.lookMountHead = msg->getU8();
                currentOutfit.lookMountBody = msg->getU8();
                currentOutfit.lookMountLegs = msg->getU8();
                currentOutfit.lookMountFeet = msg->getU8();
            }

            const uint16_t familiarsSize = msg->getU16();
            std::vector<CharacterInfoFamiliar> familiars;

            for (auto i = 0; i < familiarsSize; ++i) {
                CharacterInfoFamiliar familiar;
                familiar.lookType = msg->getU16();
                familiar.name = msg->getString();
                familiar.type = msg->getU8(); // quest / none
                familiar.isCurrent = msg->getU32(); // 1000 = true / 0 = false
                familiars.emplace_back(familiar);
            }

            g_game.processCyclopediaCharacterAppearances(currentOutfit, outfits, mounts, familiars);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_STORESUMMARY:
        {
            const uint32_t xpBoostTime = msg->getU32();
            const uint32_t dailyRewardXpBoostTime = msg->getU32();

            std::vector<std::tuple<std::string, uint8_t>> blessings;
            const uint8_t blessingCount = msg->getU8();

            for (auto i = 0; i < blessingCount; ++i) {
                const auto& blessingName = msg->getString();
                const uint8_t blessingObtained = msg->getU8();
                blessings.emplace_back(blessingName, blessingObtained);
            }

            const uint8_t preySlotsUnlocked = msg->getU8();
            const uint8_t preyWildcards = msg->getU8();
            bool hasPermanentWeeklyTaskExpansion = false;
            hasPermanentWeeklyTaskExpansion = static_cast<bool>(msg->getU8());
            const uint8_t instantRewards = msg->getU8();
            const bool hasCharmExpansion = static_cast<bool>(msg->getU8());
            const uint8_t hirelingsObtained = msg->getU8();

            std::vector<uint16_t> hirelingSkills;
            const uint8_t hirelingSkillsCount = msg->getU8();

            for (auto i = 0; i < hirelingSkillsCount; ++i) {
                const uint8_t skill = msg->getU8();
                hirelingSkills.emplace_back(static_cast<uint16_t>(skill + 1000));
            }

            // 15.40 (official 0xDA type 8, r263-r265): u8 n x {string16, u8}
            const uint8_t hirelingOutfitsCount = msg->getU8();
            for (auto i = 0; std::cmp_less(i, hirelingOutfitsCount); ++i) {
                msg->getString(); // outfit name
                msg->getU8();
            }

            std::vector<std::tuple<uint16_t, std::string, uint8_t>> houseItems;
            const uint16_t houseItemsCount = msg->getU16();

            for (auto i = 0; i < houseItemsCount; ++i) {
                const uint16_t itemId = msg->getU16();
                const auto& itemName = msg->getString();
                const uint8_t count = msg->getU8();
                houseItems.emplace_back(itemId, itemName, count);
            }

            g_lua.callGlobalField("g_game", "onParseCyclopediaStoreSummary", xpBoostTime, dailyRewardXpBoostTime, blessings, preySlotsUnlocked, preyWildcards, hasPermanentWeeklyTaskExpansion, instantRewards,hasCharmExpansion, hirelingsObtained, hirelingSkills, houseItems);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_INSPECTION:
        {
            const uint8_t inventoryCount = msg->getU8();
            auto data = readCyclopediaCharacterInspectionData(*this, msg, inventoryCount, 0);
            g_game.processCyclopediaCharacterInspection(data);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_BADGES:
        {
            // 15.40 (official 0xDA type 10, r282-r288): bool; only when it is set: bool online, bool premium,
            // string16 title, u8 n x {u32, string16}
            const uint8_t showAccountInformation = msg->getU8();
            uint8_t playerOnline = 0;
            uint8_t playerPremium = 0;
            std::string loyaltyTitle;
            std::vector<std::tuple<uint32_t, std::string>> badgesVector;
            if (showAccountInformation != 0) {
                playerOnline = msg->getU8();
                playerPremium = msg->getU8();
                loyaltyTitle = msg->getString();

                const uint8_t badgesSize = msg->getU8();
                for (auto i = 0; i < badgesSize; ++i) {
                    const uint32_t badgeId = msg->getU32();
                    const auto& badgeName = msg->getString();
                    badgesVector.emplace_back(badgeId, badgeName);
                }
            }

            g_game.processCyclopediaCharacterGeneralStatsBadge(showAccountInformation, playerOnline, playerPremium, loyaltyTitle, badgesVector);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_TITLES:
        {
            // 15.40 (official 0xDA type 11, r289-r295): u8 current; u8 n x {u8 id, string16, string16, bool, bool}
            msg->getU8(); // current title
            const uint8_t titlesSize = msg->getU8();
            for (auto i = 0; i < titlesSize; ++i) {
                msg->getU8(); // title id
                msg->getString(); // title name
                msg->getString(); // title description
                msg->getU8(); // bool title permanent
                msg->getU8(); // bool title unlocked
            }
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_WHEEL:
        {
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_OFFENCESTATS:
        {
            CyclopediaCharacterOffenceStats data;

            data.critChanceTotal = msg->getDouble();
            data.critChanceEquipament = msg->getDouble();
            data.critChanceFlat = msg->getDouble();
            data.critChanceImbuement = msg->getDouble();
            data.critChanceWheel = msg->getDouble();
            data.critChanceConcoction = msg->getDouble();
            // Official 15.40 reader (client.exe 140665ab0): one more double in the groups below. In the forge
            // groups (onslaught, dodge, momentum, transcendence, amplification) it is the Reward of the Month
            // bonus (charinfo_source_reward_month). ASSUMED(15.40): its place inside each group (read last) and
            // the meaning of the seventh critical chance value.
            msg->getDouble();

            // Critical hit damage
            data.critDamageTotal = msg->getDouble();
            data.critDamageEquipament = msg->getDouble();
            data.critDamageFlat = msg->getDouble();
            data.critDamageImbuement = msg->getDouble();
            data.critDamageWheel = msg->getDouble();
            data.critDamageConcoction = msg->getDouble();

            // Life leech amount
            data.lifeLeechTotal = msg->getDouble();
            data.lifeLeechEquipament = msg->getDouble();
            data.lifeLeechImbuement = msg->getDouble();
            data.lifeLeechWheel = msg->getDouble();
            data.lifeLeechEventBonus = msg->getDouble();

            // Mana leech amount
            data.manaLeechTotal = msg->getDouble();
            data.manaLeechEquipament = msg->getDouble();
            data.manaLeechImbuement = msg->getDouble();
            data.manaLeechWheel = msg->getDouble();
            data.manaLeechEventBonus = msg->getDouble();

            // Onslaught
            data.onslaught = msg->getDouble();
            data.onslaughtBase = msg->getDouble();
            data.onslaughtBonus = msg->getDouble();
            data.onslaughtEventBonus = msg->getDouble();
            data.onslaughtReward = msg->getDouble(); // Reward of the Month

            data.cleavePercent = msg->getDouble();

            // Perfect shot range
            auto limitRange = 7;
            for (int i = 0; i < limitRange; i++) {
                data.perfectShotDamage.push_back(msg->getU16());
            }

            data.flatDamage = msg->getU16();
            data.flatDamageBase = msg->getU16();
            data.flatDamageWheel = msg->getU16();

            data.weaponAttack = msg->getU16();
            data.weaponFlatModifier = msg->getU16();
            data.weaponDamage = msg->getU16();
            data.weaponSkillType = msg->getU8();
            data.weaponSkillLevel = msg->getU16();
            data.weaponSkillModifier = msg->getU16();
            data.weaponElement = msg->getU8();
            // damage conversion
            data.weaponElementDamage = msg->getDouble(); // % amount
            data.weaponElementType = msg->getU8(); // new element

            const uint8_t accuracyCount = msg->getU8(); // distance fighting accuracy
            for (auto i = 0; std::cmp_less(i, accuracyCount); ++i) {
                CyclopediaCharacterOffenceStats::AccuracyData acc;
                acc.range = msg->getU8(); // range
                acc.chance = msg->getDouble(); // change to hit (placeholder)
                data.weaponAccuracy.push_back(acc);
            }

            data.damagePowerfulFoes = msg->getDouble(); // damage against powerful foes
            const uint16_t targetCount = msg->getU16(); // damage against specific targets FOR
            for (auto i = 0; std::cmp_less(i, targetCount); ++i) {
                CyclopediaCharacterOffenceStats::TargetBonus bonus;
                bonus.name = msg->getString(); // placeholder
                bonus.value = msg->getDouble(); // 1.25
                data.damageSpecificTargets.push_back(bonus);
            }
            const uint8_t elementCount = msg->getU8(); // critical chance by type
            for (auto i = 0; std::cmp_less(i, elementCount); ++i) {
                CyclopediaCharacterOffenceStats::ElementModifier mod;
                mod.element = msg->getU8(); // element id
                mod.value = msg->getDouble(); // modifier
                data.damageElements.push_back(mod);
            }
            data.offensiveRuneDamage = msg->getDouble(); // +x% for offensive runes
            data.autoAttackDamage = msg->getDouble(); // +x% for auto-attack
            const uint8_t critDmgElemCount = msg->getU8(); // critical damage by type
            for (auto i = 0; std::cmp_less(i, critDmgElemCount); ++i) {
                CyclopediaCharacterOffenceStats::ElementModifier mod;
                mod.element = msg->getU8(); // element id
                mod.value = msg->getDouble(); // modifier
                data.critDamageElements.push_back(mod);
            }
            data.critDamageOffensiveRunes = msg->getDouble(); // crit dmg: +x% for offensive runes
            data.critDamageAutoAttack = msg->getDouble(); // crit dmg: +x% for auto-attack

            data.lifeGainHit = msg->getU16(); // life gain on hit
            data.manaGainHit = msg->getU16(); // mana gain on hit
            data.lifeGainKill = msg->getU16(); // life gain on kill
            data.manaGainKill = msg->getU16(); // mana gain on kill

            const uint8_t adExtraDmgCount = msg->getU8();
            for (auto i = 0; std::cmp_less(i, adExtraDmgCount); ++i) {
                CyclopediaCharacterOffenceStats::SkillBonus bonus;
                bonus.skillId = msg->getU8(); // skill id, uses same enums as in HardcodedSkillIds
                bonus.valueA = msg->getDouble(); // value a
                bonus.valueB = msg->getDouble(); // value b
                data.extraDamageSkills.push_back(bonus);
            }
            const uint8_t spellExtraCount = msg->getU8();
            for (auto i = 0; std::cmp_less(i, spellExtraCount); ++i) {
                CyclopediaCharacterOffenceStats::SkillBonus bonus;
                bonus.skillId = msg->getU8(); // skill id, uses same enums as in HardcodedSkillIds
                bonus.valueA = msg->getDouble(); // value a
                bonus.valueB = msg->getDouble(); // value b
                data.extraDamageSpells.push_back(bonus);
            }
            const uint8_t spellExtraHealingCount = msg->getU8();
            for (auto i = 0; std::cmp_less(i, spellExtraHealingCount); ++i) {
                CyclopediaCharacterOffenceStats::SkillBonus bonus;
                bonus.skillId = msg->getU8(); // skill id, uses same enums as in HardcodedSkillIds
                bonus.valueA = msg->getDouble(); // value a
                bonus.valueB = msg->getDouble(); // value b
                data.extraHealingSpells.push_back(bonus);
            }
            data.damageHighHp = msg->getDouble(); // damage to targets above 95% hp
            data.damageLowHp = msg->getDouble(); // damage to targets below 30% hp
            data.armorPenetration = msg->getDouble(); // armor penetration multiplier
            const uint8_t elemPierceBonuses = msg->getU8(); // elemental pierce
            for (auto i = 0; std::cmp_less(i, elemPierceBonuses); ++i) {
                CyclopediaCharacterOffenceStats::ElementModifier mod;
                mod.element = msg->getU8(); // element id
                mod.value = msg->getDouble(); // modifier
                data.elementalPierce.push_back(mod);
            }

            g_game.processCyclopediaCharacterOffenceStats(data);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_DEFENCESTATS:
        {
            CyclopediaCharacterDefenceStats data;

            data.dodgeTotal = msg->getDouble();
            data.dodgeBase = msg->getDouble();
            data.dodgeBonus = msg->getDouble();
            msg->getDouble(); // unused
            data.dodgeWheel = msg->getDouble();
            // Official 15.40 reader (client.exe 140665ab0): 6 doubles here (the sixth is the Reward of the Month
            // bonus, ASSUMED(15.40) to be the last), no u16 after the wheel defence, 5 mitigation doubles and
            // every resistance entry with the same 7 bytes.
            data.dodgeReward = msg->getDouble();

            data.magicShieldCapacity = msg->getU32();
            data.magicShieldCapacityFlat = msg->getU16();
            data.magicShieldCapacityPercent = msg->getDouble();

            data.reflectPhysical = msg->getU16();
            data.armor = msg->getU16();
            msg->getU16(); // MANTRA

            data.defense = msg->getU16();
            data.defenseEquipment = msg->getU16();
            data.defenseSkillType = msg->getU8();
            data.shieldingSkill = msg->getU16();
            data.defenseWheel = msg->getU16();

            data.mitigation = msg->getDouble();
            data.mitigationBase = msg->getDouble();
            data.mitigationEquipment = msg->getDouble();
            data.mitigationShield = msg->getDouble();
            data.mitigationWheel = msg->getDouble();
            data.mitigationCombatTactics = 0.0;
            const uint8_t combatsCount = msg->getU8();
            for (int i = 0; i < combatsCount; ++i) {
                uint8_t elementType = msg->getU8();
                CyclopediaCharacterDefenceStats::ElementalResistance resistance;
                resistance.element = msg->getU8();
                resistance.value = msg->getDouble();
                if (elementType == 0x04) {
                    data.resistances.push_back(resistance);
                }
            }

            g_game.processCyclopediaCharacterDefenceStats(data);
            break;
        }
        case Otc::CYCLOPEDIA_CHARACTERINFO_MISCSTATS:
        {
            CyclopediaCharacterMiscStats data;

            data.momentumTotal = msg->getDouble();
            data.momentumBase = msg->getDouble();
            data.momentumBonus = msg->getDouble();
            data.momentumWheel = msg->getDouble();
            msg->getDouble(); // unused
            // Official 15.40 reader (client.exe 140665ab0): 6, 5 and 4 doubles in these three groups; the new one
            // is the Reward of the Month bonus, ASSUMED(15.40) to be the last of each group.
            data.momentumReward = msg->getDouble();

            data.dodgeTotal = msg->getDouble();
            data.dodgeBase = msg->getDouble();
            data.dodgeBonus = msg->getDouble();
            data.dodgeWheel = msg->getDouble();
            data.dodgeReward = msg->getDouble();

            data.damageReflectionTotal = msg->getDouble();
            data.damageReflectionBase = msg->getDouble();
            data.damageReflectionBonus = msg->getDouble();
            data.damageReflectionReward = msg->getDouble();

            data.haveBlesses = msg->getU8();
            data.totalBlesses = msg->getU8();

            const uint8_t concoctionsCount = msg->getU8();
            for (int i = 0; i < concoctionsCount; ++i) {
                CyclopediaCharacterMiscStats::Concoction concoction;
                concoction.id = msg->getU16();
                msg->getU8(); // unused
                msg->getU8(); // unused
                concoction.duration = msg->getU32();
                data.concoctions.push_back(concoction);
            }

            const uint8_t activeFoodsCount = msg->getU8();
            for (auto j = 0; std::cmp_less(j, activeFoodsCount); ++j) {
                CyclopediaCharacterMiscStats::Food food;
                food.id = msg->getU16();
                msg->getU8(); // unused
                msg->getU8(); // unused
                food.duration = msg->getU32();
                data.activeFoods.push_back(food);
            }

            const uint8_t weaponProficiencyAugmentsCount = msg->getU8();
            for (auto j = 0; std::cmp_less(j, weaponProficiencyAugmentsCount); ++j) {
                CyclopediaCharacterMiscStats::Augment augment;
                augment.spellId = msg->getU16();
                augment.type = msg->getU8();
                augment.value = msg->getDouble();
                data.weaponProficiencyAugments.push_back(augment);
            }

            const uint8_t wheelAugmentsCount = msg->getU8();
            for (auto j = 0; std::cmp_less(j, wheelAugmentsCount); ++j) {
                CyclopediaCharacterMiscStats::Augment augment;
                augment.spellId = msg->getU16();
                augment.type = msg->getU8();
                augment.value = msg->getDouble();
                data.wheelAugments.push_back(augment);
            }

            const uint8_t equippedAugmentsCount = msg->getU8();
            for (auto j = 0; std::cmp_less(j, equippedAugmentsCount); ++j) {
                CyclopediaCharacterMiscStats::Augment augment;
                augment.spellId = msg->getU16();
                augment.type = msg->getU8();
                augment.value = msg->getDouble();
                data.equippedAugments.push_back(augment);
            }
            g_game.processCyclopediaCharacterMiscStats(data);
            break;
        }
    }
}

void ProtocolGame::parseDailyRewardCollectionState(const InputMessagePtr& msg)
{
    const uint8_t state = msg->getU8();
    g_lua.callGlobalField("g_game", "onDailyRewardCollectionState", state);
}

void ProtocolGame::parseOpenRewardWall(const InputMessagePtr& msg)
{
    const uint8_t bonusShrine = msg->getU8(); // bonus shrine (1) or instant bonus (0)
    const uint32_t nextRewardTime = msg->getU32(); // next reward time
    const uint8_t dayStreakDay = msg->getU8(); // day streak day

    const uint8_t wasDailyRewardTaken = msg->getU8();
    uint16_t tokens = 0;
    std::string errorMessage = "";
    uint32_t timeLeft = 0;
    uint8_t canGetReward = 0;

    // official 15.40 reader (client.exe FUN_14066c730): the message comes with any state other than 0 and
    // the streak state decides the rest: 1 = u16, 2 = u32 and u16, any other = nothing. The u16 is the
    // number of jokers needed to keep the streak (FUN_140486930); the joker balance is the resource 0x15.
    if (wasDailyRewardTaken != 0) {
        errorMessage = msg->getString();
    }
    canGetReward = msg->getU8(); // streak state
    if (canGetReward == 2) {
        timeLeft = msg->getU32();
    }
    if (canGetReward == 1 || canGetReward == 2) {
        tokens = msg->getU16();
    }

    const uint16_t dayStreakLevel = msg->getU16(); // day streak level

    g_lua.callGlobalField("g_game", "onOpenRewardWall", bonusShrine, nextRewardTime, dayStreakDay,
                          wasDailyRewardTaken, errorMessage, tokens, timeLeft, dayStreakLevel, canGetReward);
}

void ProtocolGame::parseRewardHistory(const InputMessagePtr& msg)
{
    const uint8_t historyCount = msg->getU8();
    std::vector<std::tuple<uint32_t, bool, std::string, uint16_t>> rewardHistory;
    for (auto i = 0; i < historyCount; ++i) {
        const uint32_t timestamp = msg->getU32();
        const bool isPremium = static_cast<bool>(msg->getU8());
        const auto& description = msg->getString();
        const uint32_t daystreak = msg->getU16();
        rewardHistory.emplace_back(timestamp, isPremium, description, daystreak);
    }

    g_lua.callGlobalField("g_game", "onRewardHistory", rewardHistory);
}

void ProtocolGame::parsePreyTimeLeft(const InputMessagePtr& msg)
{
    const uint8_t slot = msg->getU8();
    const uint16_t timeLeft = msg->getU16();

    g_lua.callGlobalField("g_game", "onPreyTimeLeft", slot, timeLeft);
}

PreyMonster ProtocolGame::getPreyMonster(const InputMessagePtr& msg) const
{
    const auto& name = msg->getString();
    const auto& outfit = getOutfit(msg, false);
    return { .name = name, .outfit = outfit };
}

std::vector<PreyMonster> ProtocolGame::getPreyMonsters(const InputMessagePtr& msg)
{
    const uint8_t monsterListCount = msg->getU8();
    std::vector<PreyMonster> monsterList;

    for (auto i = 0; i < monsterListCount; ++i) {
        const auto& monster = getPreyMonster(msg);
        monsterList.emplace_back(monster);
    }

    return monsterList;
}

void ProtocolGame::parsePreyData(const InputMessagePtr& msg)
{
    const uint8_t slot = msg->getU8(); // slot
    const auto state = static_cast<Otc::PreyState_t>(msg->getU8()); // slot state

    uint32_t nextFreeReroll = 0; // next free roll
    uint8_t wildcards = 0; // wildcards
    uint8_t option = 0; // prey option toggle state

    switch (state) {
        case Otc::PREY_STATE_LOCKED:
        {
            const auto unlockState = static_cast<Otc::PreyUnlockState_t>(msg->getU8()); // prey slot unlocked
            // correct unconfirmed version
            nextFreeReroll = msg->getU32();
            wildcards = msg->getU8();
            return g_lua.callGlobalField("g_game", "onPreyLocked", slot, unlockState, nextFreeReroll, wildcards);
        }
        case Otc::PREY_STATE_INACTIVE:
        {
            // correct unconfirmed version
            nextFreeReroll = msg->getU32();
            wildcards = msg->getU8();
            return g_lua.callGlobalField("g_game", "onPreyInactive", slot, nextFreeReroll, wildcards);
        }
        case Otc::PREY_STATE_ACTIVE:
        {
            const auto& monster = getPreyMonster(msg);
            const uint8_t bonusType = msg->getU8(); // bonus type
            const uint16_t bonusValue = msg->getU16(); // bonus value
            const uint8_t bonusGrade = msg->getU8(); // bonus grade
            const uint16_t timeLeft = msg->getU16(); // time left
            // correct unconfirmed version
            nextFreeReroll = msg->getU32();
            wildcards = 0; // wildcards
            option = msg->getU8();

            return g_lua.callGlobalField("g_game", "onPreyActive", slot, monster.name, monster.outfit, bonusType, bonusValue, bonusGrade, timeLeft, nextFreeReroll, wildcards, option);
        }
        case Otc::PREY_STATE_SELECTION:
        {
            const auto& monsters = getPreyMonsters(msg);
            std::vector<std::string> monsterNames;
            std::vector<Outfit> monsterLooktypes;

            for (const auto& monster : monsters) {
                monsterNames.push_back(monster.name);
                monsterLooktypes.push_back(monster.outfit);
            }

            // correct unconfirmed version
            nextFreeReroll = msg->getU32();
            wildcards = msg->getU8();
            return g_lua.callGlobalField("g_game", "onPreySelection", slot, monsterNames, monsterLooktypes, nextFreeReroll, wildcards);
        }
        case Otc::PREY_STATE_SELECTION_CHANGE_MONSTER:
        {
            const uint8_t bonusType = msg->getU8(); // bonus type
            const uint16_t bonusValue = msg->getU16(); // bonus value
            const uint8_t bonusGrade = msg->getU8(); // bonus grade

            const auto& monsters = getPreyMonsters(msg);
            std::vector<std::string> names;
            std::vector<Outfit> outfits;

            for (const auto& monster : monsters) {
                names.push_back(monster.name);
                outfits.push_back(monster.outfit);
            }

            // correct unconfirmed version
            nextFreeReroll = msg->getU32();
            wildcards = msg->getU8();
            return g_lua.callGlobalField("g_game", "onPreySelectionChangeMonster", slot, names, outfits, bonusType, bonusValue, bonusGrade, nextFreeReroll, wildcards);
        }
        case Otc::PREY_STATE_LIST_SELECTION:
        {
            const uint16_t raceListCount = msg->getU16();
            std::vector<uint16_t> raceList;

            for (auto i = 0; i < raceListCount; ++i) {
                raceList.push_back(msg->getU16()); // RaceID
            }

            // correct unconfirmed version
            nextFreeReroll = msg->getU32();
            wildcards = msg->getU8();
            return g_lua.callGlobalField("g_game", "onPreyListSelection", slot, raceList, nextFreeReroll, wildcards);
        }
        case Otc::PREY_STATE_WILDCARD_SELECTION:
        {
            msg->getU8(); // bonus type
            msg->getU16(); // bonus value
            msg->getU8(); // bonus grade

            const uint16_t raceListCount = msg->getU16();
            std::vector<uint16_t> raceList;

            for (auto i = 0; i < raceListCount; ++i) {
                raceList.push_back(msg->getU16()); // RaceID
            }

            // correct unconfirmed version
            nextFreeReroll = msg->getU32();
            wildcards = msg->getU8();
            return g_lua.callGlobalField("g_game", "onPreyWildcardSelection", slot, raceList, nextFreeReroll, wildcards);
        }
    }
}

void ProtocolGame::parsePreyRerollPrice(const InputMessagePtr& msg)
{
    const uint32_t price = msg->getU32(); // prey reroll price
    uint8_t wildcard = 0; // prey bonus reroll price
    uint8_t directly = 0; // prey selection list price

    wildcard = msg->getU8();
    directly = msg->getU8();

    g_lua.callGlobalField("g_game", "onPreyRerollPrice", price, wildcard, directly);
}

Imbuement ProtocolGame::getImbuementInfo(const InputMessagePtr& msg)
{
    Imbuement imbuement;
    imbuement.id = msg->getU32();
    imbuement.name = msg->getString();
    imbuement.description = msg->getString();

    imbuement.tier = msg->getU8(); // tier: 0 = Basic / 1 = Intricate / 2 = Powerful

    static const std::array<std::string, 3> tierNames = { "Basic", "Intricate", "Powerful" };
    if (imbuement.tier < tierNames.size()) {
        imbuement.group = tierNames[imbuement.tier];
    } else {
        imbuement.group = "Unknown";
    }

    imbuement.imageId = msg->getU16(); // iconId
    imbuement.duration = msg->getU32();

    imbuement.premiumOnly = false;

    const uint8_t itemsSize = msg->getU8();
    for (auto i = 0; std::cmp_less(i, itemsSize); ++i) {
        const uint16_t itemId = msg->getU16();
        const auto& itemName = msg->getString();
        const uint16_t itemCount = msg->getU16();
        const auto& item = Item::create(itemId);
        item->setCount(itemCount);
        imbuement.sources.emplace_back(item, itemName);
    }

    imbuement.cost = msg->getU32();

    imbuement.successRate = 100;
    imbuement.protectionCost = 0;

    return imbuement;
}

void ProtocolGame::parseImbuementWindow(const InputMessagePtr& msg)
{
    // 15.40 (client.exe 14066bf10): u8 window type, bool (empty scrolls); type 1: u16 item, [u8 tier when
    // classified], u8 slots; type 2: bool, bool; then, for every type, u16 n x imbuement and u32 n x {u16, u16}
    const uint8_t windowType = msg->getU8();
    const bool emptyScrolls = msg->getU8() != 0;

    uint16_t itemId = 0;
    uint8_t tier = 0;
    uint8_t slots = 0;
    std::unordered_map<int, std::tuple<Imbuement, uint32_t, uint32_t>> activeSlots;
    if (windowType == Otc::IMBUEMENT_WINDOW_SELECT_ITEM) {
        itemId = msg->getU16(); // item client ID
        tier = readTierIfClassified(msg, itemId);
        slots = msg->getU8();
        for (uint8_t i = 0; std::cmp_less(i, slots); ++i) {
            const uint8_t firstByte = msg->getU8();
            if (firstByte != 0) {
                Imbuement imbuement = getImbuementInfo(msg);
                const uint32_t duration = msg->getU32();
                const uint32_t removalCost = msg->getU32();
                activeSlots[i] = std::make_tuple(imbuement, duration, removalCost);
            }
        }
    } else if (windowType == Otc::IMBUEMENT_WINDOW_SCROLL) {
        msg->getU8(); // bool
        msg->getU8(); // bool
    } else if (windowType != Otc::IMBUEMENT_WINDOW_CHOICE) {
        g_logger.warning("ProtocolGame::parseImbuementWindow: unexpected windowType {}", windowType);
    }

    const uint16_t imbuementsSize = msg->getU16();
    std::vector<Imbuement> imbuements;
    imbuements.reserve(imbuementsSize);
    for (uint16_t i = 0; std::cmp_less(i, imbuementsSize); ++i) {
        imbuements.push_back(getImbuementInfo(msg));
    }
    const uint32_t neededItemsListCount = msg->getU32();
    std::vector<ItemPtr> neededItemsList;
    neededItemsList.reserve(std::min<uint32_t>(neededItemsListCount, 1024));
    for (uint32_t i = 0; std::cmp_less(i, neededItemsListCount); ++i) {
        const uint16_t needItemId = msg->getU16();
        const uint16_t count = msg->getU16();
        const auto& needItem = Item::create(needItemId);
        needItem->setCount(count);
        neededItemsList.push_back(needItem);
    }

    switch (windowType) {
        case Otc::IMBUEMENT_WINDOW_CHOICE:
            g_lua.callGlobalField("g_game", "onOpenImbuementWindow", emptyScrolls, imbuements, neededItemsList);
            break;
        case Otc::IMBUEMENT_WINDOW_SELECT_ITEM:
            g_lua.callGlobalField("g_game", "onImbuementItem", itemId, tier, slots, activeSlots, imbuements, neededItemsList);
            break;
        case Otc::IMBUEMENT_WINDOW_SCROLL:
            g_lua.callGlobalField("g_game", "onImbuementScroll", imbuements, neededItemsList);
            break;
        default:
            break;
    }
}

void ProtocolGame::parseCloseImbuementWindow(const InputMessagePtr& /*msg*/)
{
    g_lua.callGlobalField("g_game", "onCloseImbuementWindow");
}

void ProtocolGame::parseError(const InputMessagePtr& msg)
{
    // 15.40 (client.exe 14066c4f0): u8 code, string16; code 0x5A adds a u8 and code 0x50 a u32
    // (ASSUMED(15.40): meaning of the extra value)
    const uint8_t code = msg->getU8();
    const auto& error = msg->getString();
    uint32_t extra = 0;
    if (code == 0x5A) {
        extra = msg->getU8();
    } else if (code == 0x50) {
        extra = msg->getU32();
    }
    g_lua.callGlobalField("g_game", "onServerError", code, error, extra);
}

static uint8_t readMarketItemTier(const InputMessagePtr& msg, uint16_t itemId)
{
    return readTierIfClassified(msg, itemId);
}

void ProtocolGame::parseMarketEnter(const InputMessagePtr& msg)
{
    const uint8_t offers = msg->getU8();

    const uint16_t itemsSentCount = msg->getU16();
    std::vector<std::vector<uint16_t>> depotItems;

    for (auto i = 0; i < itemsSentCount; ++i) {
        const uint16_t itemId = msg->getU16();
        const uint8_t itemTier = readMarketItemTier(msg, itemId);
        const uint16_t count = msg->getU16();
        depotItems.push_back({ itemId, itemTier, count });
    }

    g_lua.callGlobalField("g_game", "onMarketEnter", depotItems, offers, -1, -1);
}

static std::unordered_map<int, std::string> readMarketDescriptions(const InputMessagePtr& msg)
{
    std::unordered_map<int, std::string> descriptions;

    for (int_fast32_t attr = Otc::ITEM_DESC_FIRST; attr <= Otc::ITEM_DESC_LAST; ++attr) {
        if (msg->peekU16() != 0x00) {
            descriptions.try_emplace(attr, msg->getString());
        } else {
            msg->getU16();
        }
    }

    return descriptions;
}

static std::vector<std::vector<uint64_t>> readMarketStatsList(
    const InputMessagePtr& msg,
    uint8_t action,
    uint32_t timeThing)
{
    constexpr uint32_t kDaySeconds = 86400;

    const uint8_t count = msg->getU8();
    std::vector<std::vector<uint64_t>> out;
    out.reserve(count);

    for (uint8_t i = 0; i < count; ++i) {
        const uint32_t transactions = msg->getU32();

        const uint64_t totalPrice = msg->getU64();
        const uint64_t highestPrice = msg->getU64();
        const uint64_t lowestPrice = msg->getU64();

        const uint32_t day = timeThing - kDaySeconds;
        out.push_back({
            static_cast<uint64_t>(day),
            static_cast<uint64_t>(action),
            static_cast<uint64_t>(transactions),
            totalPrice,
            highestPrice,
            lowestPrice
        });
    }

    return out;
}

void ProtocolGame::parseMarketDetail(const InputMessagePtr& msg)
{
    const uint16_t itemId = msg->getU16();

    const uint8_t itemTier = readMarketItemTier(msg, itemId);
    auto descriptions = readMarketDescriptions(msg);

    const uint32_t timeThing = (time(nullptr) / 1000) * 86400;

    auto purchaseStatsList = readMarketStatsList(msg, Otc::MARKETACTION_BUY, timeThing);
    auto saleStatsList = readMarketStatsList(msg, Otc::MARKETACTION_SELL, timeThing);

    g_lua.callGlobalField("g_game", "onMarketDetail", itemId, descriptions, purchaseStatsList, saleStatsList, itemTier);
}

MarketOffer ProtocolGame::readMarketOffer(const InputMessagePtr& msg, const uint8_t action, const uint16_t var)
{
    const uint32_t timestamp = msg->getU32();
    const uint16_t counter = msg->getU16();
    uint16_t itemId = 0;
    uint8_t itemTier = 0;

    if (var == Otc::MARKETREQUEST_OWN_OFFERS || var == Otc::MARKETREQUEST_OWN_HISTORY) {
        itemId = msg->getU16();
        itemTier = readMarketItemTier(msg, itemId);
    } else {
        itemId = var;
    }

    const uint16_t amount = msg->getU16();
    const uint64_t price = msg->getU64();

    std::string playerName;
    uint8_t state = Otc::OFFER_STATE_ACTIVE;
    if (var == Otc::MARKETREQUEST_OWN_HISTORY) {
        state = msg->getU8();
    } else if (var != Otc::MARKETREQUEST_OWN_OFFERS) {
        playerName = msg->getString();
    }

    g_lua.callGlobalField("g_game", "onMarketReadOffer", action, amount, counter, itemId, playerName, price, state, timestamp, var, itemTier);
    return { .timestamp = timestamp, .counter = counter, .action = action, .itemId = itemId, .amount = amount, .price = price,
        .playerName = playerName, .state = state, .var = var, .itemTier = itemTier
    };
}

void ProtocolGame::parseMarketBrowse(const InputMessagePtr& msg)
{
    // 15.40 (official 0xF9): u8 request type; type 3 adds the item and its tier (when classified); then
    // u32 n buy offers and u32 n sell offers
    const uint8_t requestType = msg->getU8();
    uint16_t var = requestType;
    uint16_t itemId = 0;
    uint8_t itemTier = 0;
    if (requestType == Otc::MARKETREQUEST_ITEM_BROWSE) {
        itemId = msg->getU16();
        itemTier = readMarketItemTier(msg, itemId);
        var = itemId;
    }

    const uint32_t buyOfferCount = msg->getU32();

    std::vector<MarketOffer> offers;

    for (uint32_t i = 0; i < buyOfferCount; ++i) {
        offers.push_back(readMarketOffer(msg, Otc::MARKETACTION_BUY, var));
    }
    const uint32_t sellOfferCount = msg->getU32();
    for (uint32_t i = 0; i < sellOfferCount; ++i) {
        offers.push_back(readMarketOffer(msg, Otc::MARKETACTION_SELL, var));
    }

    std::vector<std::vector<uint64_t>> intOffers;
    std::vector<std::string> nameOffers;

    for (auto& offer : offers) {
        // the offers of an item browse belong to the tier of the request
        if (requestType == Otc::MARKETREQUEST_ITEM_BROWSE)
            offer.itemTier = itemTier;
        std::vector<uint64_t> intOffer = { offer.action, offer.amount, offer.counter, offer.itemId, offer.price, offer.state, offer.timestamp, offer.var, offer.itemTier };
        const auto& playerName = offer.playerName;
        intOffers.push_back(intOffer);
        nameOffers.push_back(playerName);
    }

    g_lua.callGlobalField("g_game", "onMarketBrowse", intOffers, nameOffers, requestType, itemId, itemTier);
}

void ProtocolGame::parseBosstiaryData(const InputMessagePtr& msg)
{
    msg->getU16(); // Number of kills to achieve 'Bane Prowess'
    msg->getU16(); // Number of kills to achieve 'Bane expertise'
    msg->getU16(); // Number of kills to achieve 'Base Mastery'

    msg->getU16(); // Number of kills to achieve 'Archfoe Prowess'
    msg->getU16(); // Number of kills to achieve 'Archfoe Expertise'
    msg->getU16(); // Number of kills to achieve 'Archfoe Mastery'

    msg->getU16(); // Number of kills to achieve 'Nemesis Prowess'
    msg->getU16(); // Number of kills to achieve 'Nemesis Expertise'
    msg->getU16(); // Number of kills to achieve 'Nemesis Mastery'

    msg->getU16(); // Points will receive when reach 'Bane Prowess'
    msg->getU16(); // Points will receive when reach 'Bane Expertise'
    msg->getU16(); // Points will receive when reach 'Base Mastery'

    msg->getU16(); // Points will receive when reach 'Archfoe Prowess'
    msg->getU16(); // Points will receive when reach 'Archfoe Expertise'
    msg->getU16(); // Points will receive when reach 'Archfoe Mastery'

    msg->getU16(); // Points will receive when reach 'Nemesis Prowess'
    msg->getU16(); // Points will receive when reach 'Nemesis Expertise'
    msg->getU16(); // Points will receive when reach 'Nemesis Mastery'
}

void ProtocolGame::parseBosstiarySlots(const InputMessagePtr& msg)
{
    BosstiarySlotsData data;

    auto getBosstiarySlot = [&msg]() -> BosstiarySlot {
        BosstiarySlot slot;
        slot.bossRace = msg->getU8();
        slot.killCount = msg->getU32();
        slot.lootBonus = msg->getU16();
        slot.killBonus = msg->getU8();
        slot.bossRaceRepeat = msg->getU8();
        slot.removePrice = msg->getU32();
        slot.inactive = msg->getU8();
        return slot;
    };

    data.playerPoints = msg->getU32();
    data.totalPointsNextBonus = msg->getU32();
    data.currentBonus = msg->getU16();
    data.nextBonus = msg->getU16();

    data.isSlotOneUnlocked = msg->getU8();
    data.bossIdSlotOne = msg->getU32();
    if (data.isSlotOneUnlocked && data.bossIdSlotOne != 0) {
        data.slotOneData = getBosstiarySlot();
    }

    data.isSlotTwoUnlocked = msg->getU8();
    data.bossIdSlotTwo = msg->getU32();
    if (data.isSlotTwoUnlocked && data.bossIdSlotTwo != 0) {
        data.slotTwoData = getBosstiarySlot();
    }

    data.isTodaySlotUnlocked = msg->getU8();
    data.boostedBossId = msg->getU32();
    if (data.isTodaySlotUnlocked && data.boostedBossId != 0) {
        data.todaySlotData = getBosstiarySlot();
    }

    data.bossesUnlocked = msg->getU8();
    if (data.bossesUnlocked) {
        const uint16_t bossesUnlockedSize = msg->getU16();
        for (auto i = 0; i < bossesUnlockedSize; ++i) {
            BossUnlocked boss;
            boss.bossId = msg->getU32();
            boss.bossRace = msg->getU8();
            data.bossesUnlockedData.emplace_back(boss);
        }
    }

    g_game.processBosstiarySlots(data);
}

void ProtocolGame::parseBosstiaryCooldownTimer(const InputMessagePtr& msg)
{
    const uint16_t bossesOnTrackerSize = msg->getU16();
    std::vector<BossCooldownData> cooldownData;

    for (auto i = 0; i < bossesOnTrackerSize; ++i) {
        const uint32_t bossRaceId = msg->getU32(); // bossRaceId
        const uint64_t cooldownTime = msg->getU64(); // Boss cooldown in seconds

        cooldownData.emplace_back(bossRaceId, cooldownTime);
    }

    // Call the Lua callback with the cooldown data
    g_lua.callGlobalField("g_game", "onBossCooldown", cooldownData);
}

void ProtocolGame::parseBosstiaryEntryChanged(const InputMessagePtr& msg)
{
    msg->getU32(); // bossId
}

void ProtocolGame::parseClientEvent(const InputMessagePtr& msg)
{
    // 0x75 GAMEEVENT, 15.40 (client.exe 1406717b0, checked case by case in the decompiled code): u8 type; 1 u8;
    // 2 and 3 string16; 4 u16; 5 u8 skill + u16; 6 and 7 u16 + u8; 8 string16 + u8 (0 started, 1 completed);
    // 9 u16 + string16 + u8 (0..3); 10 u16 + string16; 11 and 12 u16; 13 s32; 14 u16 + s32; 15 and 16 u16.
    // The Canary writes the same (ProtocolGame::sendTakeScreenshot and ProtocolGame::sendGameEvent).

    const auto type = static_cast<Otc::ClientEventType_t>(msg->getU8());
    switch (type) {
        case Otc::CLIENT_EVENT_TYPE_SIMPLE: {
            const auto eventType = static_cast<Otc::ClientEvent_t>(msg->getU8());
            if (eventType < Otc::CLIENT_EVENT_ATTACKSTOPPED) {
                m_localPlayer->takeScreenshot(eventType);
            } else {
                g_lua.callGlobalField("g_game", "onClientEvent", type, eventType);
            }
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_ACHIEVEMENT:
        case Otc::CLIENT_EVENT_TYPE_TITLE: {
            const auto name = msg->getString();
            g_lua.callGlobalField("g_game", "onClientEvent", type, name);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_LEVEL: {
            const auto level = msg->getU16();
            g_lua.callGlobalField("g_game", "onClientEvent", type, level);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_SKILL: {
            const auto skillId = msg->getU8();
            const auto level = msg->getU16();
            g_lua.callGlobalField("g_game", "onClientEvent", type, skillId, level);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_BESTIARY:
        case Otc::CLIENT_EVENT_TYPE_BOSSTIARY: {
            const auto raceId = msg->getU16();
            const auto progressLevel = msg->getU8();
            g_lua.callGlobalField("g_game", "onClientEvent", type, raceId, progressLevel);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_QUEST: {
            const auto questName = msg->getString();
            const auto isCompleted = msg->getU8();
            g_lua.callGlobalField("g_game", "onClientEvent", type, questName, isCompleted);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_COSMETIC: {
            const auto lookType = msg->getU16();
            const auto skinName = msg->getString();
            const auto skinType = msg->getU8();
            g_lua.callGlobalField("g_game", "onClientEvent", type, lookType, skinName, skinType);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_PROFICIENCY: {
            const auto itemId = msg->getU16();
            const auto message = msg->getString();
            g_lua.callGlobalField("g_game", "onClientEvent", type, itemId, message);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_BOUNTY_TASK: {
            const auto taskId = msg->getU16();
            g_lua.callGlobalField("g_game", "onClientEvent", type, taskId);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_WEEKLY_TASK: {
            const auto raceId = msg->getU16();
            g_lua.callGlobalField("g_game", "onClientEvent", type, raceId);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_SPELL_UNLOCKED: {
            const auto spellId = static_cast<int32_t>(msg->getU32()); // s32
            g_lua.callGlobalField("g_game", "onClientEvent", type, spellId);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_LEADER_MONSTER_KILLED: {
            const auto raceId = msg->getU16();
            const auto charmPoints = static_cast<int32_t>(msg->getU32()); // s32
            g_lua.callGlobalField("g_game", "onClientEvent", type, raceId, charmPoints);
            break;
        }
        case Otc::CLIENT_EVENT_TYPE_SUBAREA_UNLOCKED:
        case Otc::CLIENT_EVENT_TYPE_AREA_UNLOCKED: {
            const auto areaId = msg->getU16();
            g_lua.callGlobalField("g_game", "onClientEvent", type, areaId);
            break;
        }
        default:
            g_logger.warning(std::format("[ProtocolGame::parseClientEvent] Unknown event type {}", static_cast<uint8_t>(type)));
            break;
    }
}

void ProtocolGame::parseAttachedEffect(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const uint16_t attachedEffectId = msg->getU16();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseAttachedEffect: could not get creature with id {}", creatureId);
        return;
    }

    const auto& effect = g_attachedEffects.getById(attachedEffectId);
    if (!effect) {
        return;
    }

    creature->attachEffect(effect->clone());
}

void ProtocolGame::parseDetachEffect(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const uint16_t attachedEffectId = msg->getU16();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseDetachEffect: could not get creature with id {}", creatureId);
        return;
    }

    creature->detachEffectById(attachedEffectId);
}

void ProtocolGame::parseCreatureShader(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const auto& shaderName = msg->getString();

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureShader: could not get creature with id {}", creatureId);
        return;
    }

    creature->setShader(shaderName);
}

void ProtocolGame::parseMapShader(const InputMessagePtr& msg)
{
    const auto& shaderName = msg->getString();

    const auto& mapView = g_map.getMapView(0);
    if (mapView) {
        mapView->setShader(shaderName, 0.f, 0.f);
    }
}

void ProtocolGame::parseCreatureTyping(const InputMessagePtr& msg)
{
    const uint32_t creatureId = msg->getU32();
    const bool typing = static_cast<bool>(msg->getU8());

    const auto& creature = g_map.getCreatureById(creatureId);
    if (!creature) {
        g_logger.traceDebug("ProtocolGame::parseCreatureTyping: could not get creature with id {}", creatureId);
        return;
    }

    creature->setTyping(typing);
}

void ProtocolGame::parseFeatures(const InputMessagePtr& msg)
{
    const uint16_t features = msg->getU16();
    for (auto i = 0; i < features; ++i) {
        const auto feature = static_cast<Otc::GameFeature>(msg->getU8());
        const auto enabled = static_cast<bool>(msg->getU8());
        // only for this session: the next login reads the map before the hello is answered (official format)
        g_game.setServerFeature(feature, enabled);
    }
}

// 0xB1 HIGHSCORES, 15.40 (client.exe 1406738b0): u8 status; status 0: u8 n {string16} worlds, string16 selected
// world, u8 n {u8} world types, s8 selected type, u8 n {s32, string16} vocations, s32 selected vocation,
// u8 n {u8, string16} categories, u8 selected category, u16 page, u16 total pages, u8 n entries {u32 rank,
// string16 name, string16 title, u8 vocation, string16 world, u16 level, bool own character, u64 points}, s8,
// bool title column, u8, u32 last update
void ProtocolGame::parseHighscores(const InputMessagePtr& msg)
{
    if (msg->getU8() != 0) {
        g_game.processHighscoreNoData();
        return;
    }

    std::vector<std::string> worlds;
    const uint8_t worldCount = msg->getU8();
    for (auto i = 0; i < worldCount; ++i) {
        worlds.emplace_back(msg->getString());
    }
    const auto& selectedWorld = msg->getString();

    std::vector<uint8_t> worldTypes;
    const uint8_t worldTypeCount = msg->getU8();
    for (auto i = 0; i < worldTypeCount; ++i) {
        worldTypes.emplace_back(msg->getU8());
    }
    const auto selectedBattlEye = static_cast<int8_t>(msg->getU8()); // ASSUMED(15.40): selected BattlEye type (indexOfSelectedBattlEyeType)

    std::vector<std::tuple<int32_t, std::string>> vocations;
    const uint8_t vocationCount = msg->getU8();
    for (auto i = 0; i < vocationCount; ++i) {
        const auto vocationId = static_cast<int32_t>(msg->getU32());
        const auto& vocationName = msg->getString();
        vocations.emplace_back(vocationId, vocationName);
    }
    const auto selectedVocation = static_cast<int32_t>(msg->getU32());

    std::vector<std::tuple<uint8_t, std::string>> categories;
    const uint8_t categoryCount = msg->getU8();
    for (auto i = 0; i < categoryCount; ++i) {
        const uint8_t id = msg->getU8();
        const auto& categoryName = msg->getString();
        categories.emplace_back(id, categoryName);
    }
    const uint8_t selectedCategory = msg->getU8();

    const uint16_t page = msg->getU16();
    const uint16_t totalPages = msg->getU16();

    const uint8_t sizeEntries = msg->getU8();
    std::vector<std::tuple<uint32_t, std::string, std::string, uint8_t, std::string, uint16_t, bool, uint64_t>> highscores;
    for (auto i = 0; i < sizeEntries; ++i) {
        const uint32_t rank = msg->getU32();
        const auto& name = msg->getString();
        const auto& title = msg->getString();
        const uint8_t vocation = msg->getU8();
        const auto& world = msg->getString();
        const uint16_t level = msg->getU16();
        const bool isPlayer = msg->getU8() != 0;
        const uint64_t points = msg->getU64();
        highscores.emplace_back(rank, name, title, vocation, world, level, isPlayer, points);
    }

    const auto unknownS8 = static_cast<int8_t>(msg->getU8()); // ASSUMED(15.40): meaning unknown (the Canary sends 0xFF)
    const bool showTitleColumn = msg->getU8() != 0; // the Loyalty Title column
    const uint8_t unknownU8 = msg->getU8(); // ASSUMED(15.40): meaning unknown
    const uint32_t entriesTs = msg->getU32(); // last update

    g_game.processHighscore(worlds, selectedWorld, worldTypes, selectedBattlEye, vocations, categories, page, totalPages, highscores,
                            entriesTs, selectedVocation, selectedCategory, showTitleColumn, unknownS8, unknownU8);
}

void ProtocolGame::parseWeaponProficiencyExperience(const InputMessagePtr& msg)
{
    const uint16_t itemId = msg->getU16();
    const uint32_t experience = msg->getU32();
    const uint8_t hasUnusedPerk = msg->getU8();
    g_lua.callGlobalField("g_game", "onWeaponProficiencyExperience", itemId, experience, hasUnusedPerk != 0);
}

void ProtocolGame::parseWeaponProficiencyInfo(const InputMessagePtr& msg)
{
    const uint16_t itemId = msg->getU16();
    const uint32_t experience = msg->getU32();
    const uint8_t perksCount = msg->getU8();
    std::vector<std::vector<uint8_t>> perks;
    for (int i = 0; i < perksCount; ++i) {
        const uint8_t level = msg->getU8();
        const uint8_t perkPosition = msg->getU8();
        perks.push_back({ level, perkPosition });
    }
    constexpr uint16_t MarketCategoryWeaponsAll = 32;
    uint16_t marketCategory = MarketCategoryWeaponsAll;
    if (g_things.isValidDatId(itemId, ThingCategoryItem)) {
        const auto& itemType = g_things.getThingType(itemId, ThingCategoryItem);
        if (itemType) {
            const auto& marketData = itemType->getMarketData();
            if (!marketData.name.empty()) {
                marketCategory = marketData.category;
            }
        }
    }
    // 15.40: second list with the shaped perks of the weapon {level, position, X, rank}. Only read when the server
    // sends it (GameWeaponProficiencyShaping); the official client always reads it.
    std::vector<std::vector<uint16_t>> shapedPerks;
    // (a server that does not send it leaves no byte here, so the list is read only when there is data)
    if (msg->getUnreadSize() > 0) {
        const uint8_t shapedCount = msg->getU8();
        for (int i = 0; i < shapedCount; ++i) {
            const uint8_t level = msg->getU8();
            const uint8_t perkPosition = msg->getU8();
            const uint16_t effectId = msg->getU16();
            const uint8_t rank = msg->getU8();
            shapedPerks.push_back({ level, perkPosition, effectId, rank });
        }
    }
    g_lua.callGlobalField("g_game", "onWeaponProficiency", itemId, experience, perks, marketCategory, shapedPerks);
}

// 0xBB (15.40) - offers of the Reshape dialog: item, level, position and the options {X, rank}
void ProtocolGame::parseShapedPerkReshapeOffers(const InputMessagePtr& msg)
{
    const uint16_t itemId = msg->getU16();
    const uint8_t level = msg->getU8();
    const uint8_t perkPosition = msg->getU8();
    const uint8_t count = msg->getU8();
    std::vector<std::vector<uint16_t>> offers;
    for (int i = 0; i < count; ++i) {
        const uint16_t effectId = msg->getU16();
        const uint8_t rank = msg->getU8();
        offers.push_back({ effectId, rank });
    }
    g_lua.callGlobalField("g_game", "onShapedPerkReshapeOffers", itemId, level, perkPosition, offers);
}

// 0x5F - parse destiny wheel window
// 15.40: no gem domain, and eight vessels instead of four domain slots. The structure was read from the
// official 1540 client; it was not checked against real traffic.
void ProtocolGame::parseOpenWheelWindow(const InputMessagePtr& msg)
{
    const uint32_t playerId = msg->getU32();
    const uint8_t canView = msg->getU8();

    uint8_t changeState = 0;
    uint8_t vocationId = 0;
    uint16_t points = 0;
    uint16_t extraPoints = 0;
    std::vector<uint16_t> pointInvested;
    std::vector<uint16_t> usedPromotionScrolls;
    std::vector<int32_t> vessels(Otc::WHEEL_GEM_VESSELS, -1);
    std::vector<GemData> atelierGems;
    std::map<uint8_t, uint8_t> basicUpgraded;
    std::map<uint8_t, uint8_t> supremeUpgraded;
    std::vector<std::tuple<uint16_t, uint8_t>> scrollPoints;
    bool monkQuest = false;
    uint16_t huntingTaskPoints = 0;

    if (canView) {
        changeState = msg->getU8();
        vocationId = msg->getU8();
        points = msg->getU16();
        extraPoints = msg->getU16();

        pointInvested.reserve(Otc::WHEEL_SLICES);
        for (int i = 0; i < Otc::WHEEL_SLICES; ++i) {
            pointInvested.push_back(msg->getU16());
        }

        // 15.40 (client.exe, 0x5F): u16 n x {u16 scroll, u8 points}; bool monk quest (+0x8c); u16 hunting task
        // shop points (+0x90)
        const uint16_t scrollCount = msg->getU16();
        scrollPoints.reserve(scrollCount);
        for (uint16_t i = 0; i < scrollCount; ++i) {
            const uint16_t scrollId = msg->getU16();
            const uint8_t scrollPointsValue = msg->getU8();
            usedPromotionScrolls.push_back(scrollId);
            scrollPoints.emplace_back(scrollId, scrollPointsValue);
        }

        monkQuest = msg->getU8() != 0;
        huntingTaskPoints = msg->getU16();

        // one bit per vessel, the first vessel in the highest bit
        const uint8_t vesselMask = msg->getU8();
        for (int i = 0; i < Otc::WHEEL_GEM_VESSELS; ++i) {
            if (vesselMask & (0x80 >> i)) {
                vessels[i] = msg->getU16();
            }
        }

        const uint16_t revealedCount = msg->getU16();
        atelierGems.reserve(revealedCount);
        for (uint16_t i = 0; i < revealedCount; ++i) {
            GemData gem;
            gem.gemID = msg->getU16();
            gem.locked = msg->getU8();
            gem.gemType = msg->getU8();
            gem.lesserBonus = msg->getU8();
            if (gem.gemType == Otc::WheelGemQuality_Regular || gem.gemType == Otc::WheelGemQuality_Greater) {
                gem.regularBonus = msg->getU8();
            }
            if (gem.gemType == Otc::WheelGemQuality_Greater) {
                gem.supremeBonus = msg->getU8();
            }
            atelierGems.push_back(gem);
        }

        const uint8_t basicCount = msg->getU8();
        for (uint8_t i = 0; i < basicCount; ++i) {
            const uint8_t pos = msg->getU8();
            basicUpgraded[pos] = msg->getU8();
        }

        const uint8_t supremeCount = msg->getU8();
        for (uint8_t i = 0; i < supremeCount; ++i) {
            const uint8_t pos = msg->getU8();
            supremeUpgraded[pos] = msg->getU8();
        }
    }

    g_lua.callGlobalField("g_game", "onDestinyWheelVessels",
        playerId, canView, changeState, vocationId,
        points, extraPoints, pointInvested,
        usedPromotionScrolls, vessels, atelierGems,
        basicUpgraded, supremeUpgraded,
        scrollPoints, monkQuest, huntingTaskPoints); // appended last: older handlers keep their arguments
}

void ProtocolGame::parseGemAtelierResponse(const InputMessagePtr& msg)
{
    const uint8_t type = msg->getU8();
    if (type == 0) {
        const uint16_t gemId = msg->getU16();
        g_lua.callGlobalField("g_game", "onGemAtelierGem", gemId);
    } else if (type == 1) {
        // same layout as the mods of a revealed gem
        const uint8_t quality = msg->getU8();
        std::vector<uint8_t> mods{ msg->getU8() };
        if (quality == Otc::WheelGemQuality_Regular || quality == Otc::WheelGemQuality_Greater) {
            mods.push_back(msg->getU8());
        }
        if (quality == Otc::WheelGemQuality_Greater) {
            mods.push_back(msg->getU8());
        }
        g_lua.callGlobalField("g_game", "onGemAtelierMods", quality, mods);
    }
}

void ProtocolGame::parseAttachedPaperdoll(const InputMessagePtr& msg) {
    const uint32_t id = msg->getU32();
    const auto& paperdoll = getPaperdoll(msg);

    const auto& creature = g_map.getCreatureById(id);
    if (!creature) {
        g_logger.traceError(std::format("could not get creature with id %d", id));
        return;
    }

    if (creature->hasPaperdoll(paperdoll->getId()))
        return;

    creature->attachPaperdoll(paperdoll);
}
void ProtocolGame::parseDetachPaperdoll(const InputMessagePtr& msg) {
    const uint32_t id = msg->getU32();
    const bool bySlot = msg->getU8();
    const uint16_t idOrSlot = msg->getU16();

    const auto& creature = g_map.getCreatureById(id);
    if (!creature) {
        g_logger.traceError(std::format("could not get creature with id %d", id));
        return;
    }

    if (bySlot)
        creature->detachPaperdollByPriority(idOrSlot);
    else
        creature->detachPaperdollById(idOrSlot);
}

PaperdollPtr ProtocolGame::getPaperdoll(const InputMessagePtr& msg) const {
    uint16_t id = msg->getU16();
    uint8_t slot = msg->getU8();
    uint8_t color = msg->getU8();
    uint8_t head = msg->getU8();
    uint8_t body = msg->getU8();
    uint8_t legs = msg->getU8();
    uint8_t feet = msg->getU8();
    const auto& shader = msg->getString();

    auto paperdoll = g_paperdolls.getById(id);
    if (!paperdoll) return nullptr;

    paperdoll = paperdoll->clone();
    if (slot != UINT8_MAX)
        paperdoll->setPriority(slot);

    if (color != 0)
        paperdoll->setColor(color);

    if (head != 0)
        paperdoll->setHeadColor(head);

    if (body != 0)
        paperdoll->setBodyColor(body);

    if (legs != 0)
        paperdoll->setLegsColor(legs);

    if (feet != 0)
        paperdoll->setFeetColor(feet);

    if (!shader.empty())
        paperdoll->setShader(shader);

    return paperdoll;
}
