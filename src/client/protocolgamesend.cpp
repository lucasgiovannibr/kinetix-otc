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

#include "game.h"
#include "item.h"
#include "protocolgame.h"
#include "framework/net/outputmessage.h"
#include "protocolcodes.h"
#include "thingtypemanager.h"
#include "thingtype.h"
#include "framework/util/crypt.h"

#ifndef USE_PRECOMPILED_HEADERS
#include <algorithm>
#endif

void ProtocolGame::onSend() {}
void ProtocolGame::send(const OutputMessagePtr& outputMessage, const bool raw)
{
    if (m_testCapture) {
        m_testSent.append(outputMessage->getBuffer());
        return;
    }
    Protocol::send(outputMessage, raw);
}

void ProtocolGame::sendExtendedOpcode(const uint8_t opcode, const std::string& buffer)
{
    if (m_enableSendExtendedOpcode) {
        const auto& msg = std::make_shared<OutputMessage>();
        msg->addU8(Proto::ClientExtendedOpcode);
        msg->addU8(opcode);
        msg->addString(buffer);
        send(msg);
    } else if (m_pendingExtendedOpcodes.size() < 32) {
        // The OTCR hello only goes after the 0x17, so the 0x0F (game start) arrives before the enable answer:
        // keep what the modules send in onGameStart and send it when the 0x32 opcode 0 arrives.
        m_pendingExtendedOpcodes.emplace_back(opcode, buffer);
    } else {
        g_logger.error("Unable to send extended opcode {}, extended opcodes are not enabled", opcode);
    }
}

// The client sends the official OS in the 0x0A; this tells the Canary it is the OTClient, so it turns on the OTCR
// extensions (answer 0x43 features and 0x32 opcode 0). ASSUMED(15.40): project extension, not an official packet;
// an official server ignores it. Written directly: the extended opcodes are only on after that answer.
void ProtocolGame::sendOtcrHello()
{
    if (m_otcrHelloSent)
        return;
    m_otcrHelloSent = true;

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientExtendedOpcode);
    msg->addU8(0);
    msg->addString("OTCR");
    send(msg);
}

void ProtocolGame::sendLoginPacket(const uint32_t challengeTimestamp, const uint8_t challengeRandom)
{
    const auto& msg = std::make_shared<OutputMessage>();

    msg->addU8(Proto::ClientPendingGame);
    msg->addU16(g_game.getOs());
    msg->addU16(g_game.getProtocolVersion());

    msg->addU32(g_game.getClientVersion());

    msg->addString(std::to_string(g_game.getClientVersion()));

    msg->addString(g_things.getAssetIdentifier());

    msg->addU8(0);

    const int offset = msg->getMessageSize();

    // first RSA byte must be 0
    msg->addU8(0);
    // xtea key
    generateXteaKey();
    msg->addU32(m_xteaKey[0]);
    msg->addU32(m_xteaKey[1]);
    msg->addU32(m_xteaKey[2]);
    msg->addU32(m_xteaKey[3]);

    msg->addU8(0); // is gm set?

    msg->addString(m_sessionKey);
    msg->addString(m_characterName);

    msg->addU32(challengeTimestamp);
    msg->addU8(challengeRandom);

    const auto& extended = callLuaField<std::string>("getLoginExtendedData");
    if (!extended.empty())
        msg->addString(extended);

    // complete the bytes for rsa encryption with zeros
    const int paddingBytes = g_crypt.rsaGetSize() - (msg->getMessageSize() - offset);
    assert(paddingBytes >= 0);
    msg->addPaddingBytes(paddingBytes);

    // encrypt with RSA
    msg->encryptRsa();

    enableChecksum();

    send(msg);

    enableXteaEncryption();

    enabledSequencedPackets();
}

void ProtocolGame::sendEnterGame()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientEnterGame);
    send(msg);
}

void ProtocolGame::sendLogout()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientLeaveGame);
    send(msg);
}

void ProtocolGame::sendPing()
{
    if (g_game.getFeature(Otc::GameExtendedClientPing))
        sendExtendedOpcode(2, "");
    else {
        const auto& msg = std::make_shared<OutputMessage>();
        msg->addU8(Proto::ClientPing);
        Protocol::send(msg);
    }
}

void ProtocolGame::sendPingBack()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientPingBack);
    send(msg);
}

void ProtocolGame::sendAutoWalk(const std::vector<Otc::Direction>& path)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientAutoWalk);
    msg->addU8(path.size());
    for (const Otc::Direction dir : path) {
        uint8_t byte;
        switch (dir) {
            case Otc::East:
                byte = 1;
                break;
            case Otc::NorthEast:
                byte = 2;
                break;
            case Otc::North:
                byte = 3;
                break;
            case Otc::NorthWest:
                byte = 4;
                break;
            case Otc::West:
                byte = 5;
                break;
            case Otc::SouthWest:
                byte = 6;
                break;
            case Otc::South:
                byte = 7;
                break;
            case Otc::SouthEast:
                byte = 8;
                break;
            default:
                byte = 0;
                break;
        }
        msg->addU8(byte);
    }
    send(msg);
}

void ProtocolGame::sendWalkNorth()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWalkNorth);
    send(msg);
}

void ProtocolGame::sendWalkEast()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWalkEast);
    send(msg);
}

void ProtocolGame::sendWalkSouth()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWalkSouth);
    send(msg);
}

void ProtocolGame::sendWalkWest()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWalkWest);
    send(msg);
}

void ProtocolGame::sendStop()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientStop);
    send(msg);
}

void ProtocolGame::sendWalkNorthEast()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWalkNorthEast);
    send(msg);
}

void ProtocolGame::sendWalkSouthEast()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWalkSouthEast);
    send(msg);
}

void ProtocolGame::sendWalkSouthWest()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWalkSouthWest);
    send(msg);
}

void ProtocolGame::sendWalkNorthWest()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWalkNorthWest);
    send(msg);
}

void ProtocolGame::sendTurnNorth()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientTurnNorth);
    send(msg);
}

void ProtocolGame::sendTurnEast()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientTurnEast);
    send(msg);
}

void ProtocolGame::sendTurnSouth()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientTurnSouth);
    send(msg);
}

void ProtocolGame::sendTurnWest()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientTurnWest);
    send(msg);
}

void ProtocolGame::sendGmTeleport(const Position& pos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientGmTeleport);
    addPosition(msg, pos);
    send(msg);
}

void ProtocolGame::sendStartOfflineTraining(const uint8_t skillType)
{
    // EOfflineTrainingSkillType of the official client: 1 sword, 2 axe, 3 club, 4 distance, 5 magic, 6 fist
    if (skillType < 1 || skillType > 6) {
        return;
    }

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientStartOfflineTraining);
    msg->addU8(skillType);
    send(msg);
}

void ProtocolGame::sendTutorialChangeVocation(uint8_t vocationClientId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientTutorialChangeVocation);
    msg->addU8(vocationClientId);
    send(msg);
}

void ProtocolGame::sendEquipItemWithTier(const uint16_t itemId, const uint8_t tier)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientEquipItem);
    msg->addU16(itemId);
    msg->addU8(tier);
    send(msg);
}

void ProtocolGame::sendEquipItemWithCountOrSubType(const uint16_t itemId, const uint16_t countOrSubType)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientEquipItem);
    msg->addU16(itemId);
    if (g_game.getFeature(Otc::GameCountU16)) {
        msg->addU16(countOrSubType);
    } else {
        msg->addU8(static_cast<uint8_t>(countOrSubType));
    }
    send(msg);
}

void ProtocolGame::sendMove(const Position& fromPos, const uint16_t thingId, const uint8_t stackpos, const Position& toPos, const uint16_t count, const bool manualSort)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientMove);
    addPosition(msg, fromPos);
    msg->addU16(thingId);
    msg->addU8(stackpos);
    addPosition(msg, toPos);
    if (g_game.getFeature(Otc::GameCountU16))
        msg->addU16(count);
    else
        msg->addU8(static_cast<uint8_t>(count));
    // true when the target is a container that can be sorted and "Use Manual Sort Mode" is on: the object stays in the
    // chosen slot instead of going to the first one (client.exe 14038ab30)
    msg->addU8(manualSort ? 1 : 0);
    send(msg);
}

void ProtocolGame::sendInspectNpcTrade(const uint16_t itemId, const uint16_t count)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientInspectNpcTrade);
    msg->addU16(itemId);
    if (g_game.getFeature(Otc::GameCountU16))
        msg->addU16(count);
    else
        msg->addU8(static_cast<uint8_t>(count));
    send(msg);
}

void ProtocolGame::sendBuyItem(const uint16_t itemId, const uint8_t subType, const uint16_t amount, const bool ignoreCapacity, const bool buyWithBackpack)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBuyItem);
    msg->addU16(itemId);
    msg->addU8(subType);
    msg->addU16(amount);
    msg->addU8(ignoreCapacity);
    msg->addU8(buyWithBackpack);
    send(msg);
}

void ProtocolGame::sendSellItem(const uint16_t itemId, const uint8_t subType, const uint16_t amount, const bool ignoreEquipped)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientSellItem);
    msg->addU16(itemId);
    msg->addU8(subType);
    msg->addU16(amount);
    msg->addU8(ignoreEquipped);
    send(msg);
}

void ProtocolGame::sendCloseNpcTrade()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCloseNpcTrade);
    send(msg);
}

void ProtocolGame::sendRequestTrade(const Position& pos, const uint16_t thingId, const uint8_t stackpos, const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestTrade);
    addPosition(msg, pos);
    msg->addU16(thingId);
    msg->addU8(stackpos);
    msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendInspectTrade(const bool counterOffer, const uint8_t index)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientInspectTrade);
    msg->addU8(counterOffer);
    msg->addU8(index);
    send(msg);
}

void ProtocolGame::sendAcceptTrade()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientAcceptTrade);
    send(msg);
}

void ProtocolGame::sendRejectTrade()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRejectTrade);
    send(msg);
}

void ProtocolGame::sendUseItem(const Position& position, const uint16_t itemId, const uint8_t stackpos, const uint8_t index)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientUseItem);
    addPosition(msg, position);
    msg->addU16(itemId);
    msg->addU8(stackpos);
    msg->addU8(index);
    send(msg);
}

void ProtocolGame::sendUseItemWith(const Position& fromPos, const uint16_t itemId, const uint8_t fromStackPos, const Position& toPos, const uint16_t toThingId, const uint8_t toStackPos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientUseItemWith);
    addPosition(msg, fromPos);
    msg->addU16(itemId);
    msg->addU8(fromStackPos);
    addPosition(msg, toPos);
    msg->addU16(toThingId);
    msg->addU8(toStackPos);
    send(msg);
}

void ProtocolGame::sendUseOnCreature(const Position& pos, const uint16_t thingId, const uint8_t stackpos, const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientUseOnCreature);
    addPosition(msg, pos);
    msg->addU16(thingId);
    msg->addU8(stackpos);
    msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendRotateItem(const Position& pos, const uint16_t thingId, const uint8_t stackpos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRotateItem);
    addPosition(msg, pos);
    msg->addU16(thingId);
    msg->addU8(stackpos);
    send(msg);
}

void ProtocolGame::sendOnWrapItem(const Position& pos, const uint16_t thingId, const uint8_t stackpos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOnWrapItem);
    addPosition(msg, pos);
    msg->addU16(thingId);
    msg->addU8(stackpos);
    send(msg);
}

void ProtocolGame::sendCloseContainer(const uint8_t containerId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCloseContainer);
    msg->addU8(containerId);
    send(msg);
}

void ProtocolGame::sendUpContainer(const uint8_t containerId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientUpContainer);
    msg->addU8(containerId);
    send(msg);
}

void ProtocolGame::sendEditText(const uint32_t id, const std::string_view text)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientEditText);
    msg->addU32(id);
    msg->addString(text);
    send(msg);
}

void ProtocolGame::sendEditList(const uint32_t id, const uint8_t doorId, const std::string_view text)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientEditList);
    msg->addU8(doorId);
    msg->addU32(id);
    msg->addString(text);
    send(msg);
}

void ProtocolGame::sendLook(const Position& position, const uint16_t itemId, const uint8_t stackpos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientLook);
    addPosition(msg, position);
    msg->addU16(itemId);
    msg->addU8(stackpos);
    send(msg);
}

// 0x9D GETTEXTFORREPORT: the address of the object, as in look (official client FUN_140684860)
void ProtocolGame::sendGetTextForReport(const Position& position, const uint16_t itemId, const uint8_t stackpos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientGetTextForReport);
    addPosition(msg, position);
    msg->addU16(itemId);
    msg->addU8(stackpos);
    send(msg);
}

void ProtocolGame::sendLookCreature(const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientLookCreature);
    msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendTalk(const Otc::MessageMode mode, const uint16_t channelId, const std::string_view receiver, const std::string_view message, const uint8_t aimOption, const Position& aimPosition)
{
    if (message.empty())
        return;

    if (message.length() > UINT8_MAX) {
        g_logger.traceError("message too large");
        return;
    }

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientTalk);
    msg->addU8(Proto::translateMessageModeToServer(mode));

    switch (mode) {
        case Otc::MessagePrivateTo:
        case Otc::MessageGamemasterPrivateTo:
            msg->addString(receiver);
            break;
        case Otc::MessageChannel:
        case Otc::MessageChannelHighlight:
        case Otc::MessageChannelManagement:
        case Otc::MessageGamemasterChannel:
            msg->addU16(channelId);
            break;
        default:
            break;
    }

    msg->addString(message);
    // client.exe 140684ff0: u8 aim option after the text and, for the crosshair (1) and cursor (2) options, the aimed
    // position (u16 x, u16 y, u8 z)
    const bool withPosition = (aimOption == 1 || aimOption == 2) && aimPosition.isValid();
    msg->addU8(withPosition || (aimOption != 1 && aimOption != 2) ? aimOption : 0);
    if (withPosition)
        addPosition(msg, aimPosition);
    send(msg);
}

void ProtocolGame::sendRequestChannels()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestChannels);
    send(msg);
}

void ProtocolGame::sendJoinChannel(const uint16_t channelId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientJoinChannel);
    msg->addU16(channelId);
    send(msg);
}

void ProtocolGame::sendLeaveChannel(const uint16_t channelId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientLeaveChannel);
    msg->addU16(channelId);
    send(msg);
}

void ProtocolGame::sendOpenPrivateChannel(const std::string_view receiver)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOpenPrivateChannel);
    msg->addString(receiver);
    send(msg);
}

void ProtocolGame::sendCloseNpcChannel()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCloseNpcChannel);
    send(msg);
}

void ProtocolGame::sendChangeFightModes(const Otc::ChaseModes chaseMode, const bool safeFight, const Otc::PVPModes pvpMode)
{
    // 15.40 0xA0 SETTACTICS: chase, secure, pvp mode; no fight mode (qml/CombatControls.qml has none)
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientChangeFightModes);
    msg->addU8(chaseMode);
    msg->addU8(safeFight);
    msg->addU8(pvpMode);
    send(msg);
}

void ProtocolGame::sendAttack(const uint32_t creatureId, const uint32_t seq)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientAttack);
    msg->addU32(creatureId);
    msg->addU32(seq);
    send(msg);
}

void ProtocolGame::sendFollow(const uint32_t creatureId, const uint32_t seq)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientFollow);
    msg->addU32(creatureId);
    msg->addU32(seq);
    send(msg);
}

void ProtocolGame::sendJoinAggression(const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientJoinAggression);
    msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendInviteToParty(const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientInviteToParty);
    msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendJoinParty(const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientJoinParty);
    msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendRevokeInvitation(const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRevokeInvitation);
    msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendPassLeadership(const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientPassLeadership);
    msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendLeaveParty()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientLeaveParty);
    send(msg);
}

void ProtocolGame::sendShareExperience(const bool active)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientShareExperience);
    msg->addU8(active);
    send(msg);
}

void ProtocolGame::sendPartyAnalyzerAction(const uint8_t action, const std::vector<std::tuple<uint16_t, uint64_t>>& items, const uint8_t priceType)
{
    // 15.40 (client.exe): u8 action; 1: u8; 2: u16 count + count x {u16 item, u64 price}
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientPartyAnalyzerAction); // 43
    msg->addU8(action);

    if (action == Otc::PARTYANALYZERACTION_PRICETYPE) {
        msg->addU8(priceType); // 0 average Market price, 1 price of the party leader
    } else if (action == Otc::PARTYANALYZERACTION_PRICEVALUE) {
        const auto count = std::min(items.size(), static_cast<size_t>(std::numeric_limits<uint16_t>::max()));
        msg->addU16(static_cast<uint16_t>(count));
        for (size_t i = 0; i < count; ++i) {
            const auto& [itemId, price] = items[i];
            msg->addU16(itemId);
            msg->addU64(price);
        }
    }

    send(msg);
}

void ProtocolGame::sendOpenOwnChannel()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOpenOwnChannel);
    send(msg);
}

// 0xAB and 0xAC, 15.40 (client.exe 140269480): string16 name, u16 id of the private channel
void ProtocolGame::sendInviteToOwnChannel(const std::string_view name, const uint16_t channelId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientInviteToOwnChannel);
    msg->addString(name);
    msg->addU16(channelId);
    send(msg);
}

void ProtocolGame::sendExcludeFromOwnChannel(const std::string_view name, const uint16_t channelId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientExcludeFromOwnChannel);
    msg->addString(name);
    msg->addU16(channelId);
    send(msg);
}

void ProtocolGame::sendSoulSealsAction(const uint16_t raceId)
{
    if (std::cmp_equal(raceId, 0)) {
        return;
    }

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientSoulSealsAction);
    msg->addU16(raceId);
    send(msg);
}

void ProtocolGame::sendCancelAttackAndFollow()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCancelAttackAndFollow);
    send(msg);
}

void ProtocolGame::sendRequestBless()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestBless);
    send(msg);
}

void ProtocolGame::sendRequestTrackerQuestLog(const std::vector<uint16_t>& missionIds, const bool autoTrackNewQuests, const bool autoUntrackCompletedQuests)
{
    const auto msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestTrackerQuestLog);
    const auto missionCount = std::min(missionIds.size(), static_cast<size_t>(255));
    msg->addU8(static_cast<uint8_t>(missionCount));

    for (size_t i = 0; i < missionCount; ++i) {
        msg->addU16(missionIds[i]);
    }

    msg->addU8(autoTrackNewQuests ? 1 : 0);
    msg->addU8(autoUntrackCompletedQuests ? 1 : 0);
    // O oficial (140686c50) termina nos dois bools; o Canary recusa o pacote com byte sobrando.

    send(msg);
}

void ProtocolGame::sendRequestOutfit()
{
    // 15.40 (client.exe): u8 type; 1/3: u16; 2: u32
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestOutfit);
    msg->addU8(0); // GETOUTFIT: 0 own character, 1 try outfit or mount, 2 choose for hireling, 3 try hireling
    send(msg);
}

void ProtocolGame::sendTyping(const bool typing)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::GameServerCreatureTyping);
    msg->addU8(typing);
    send(msg);
}

void ProtocolGame::sendChangeOutfit(const Outfit& outfit, const bool randomMount, const bool onFoot)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientChangeOutfit);

    msg->addU8(0x00); // normal outfit window

    msg->addU16(outfit.getId());

    msg->addU8(outfit.getHead());
    msg->addU8(outfit.getBody());
    msg->addU8(outfit.getLegs());
    msg->addU8(outfit.getFeet());

    msg->addU8(outfit.getAddons());

    msg->addU16(outfit.getMount());
    msg->addU8(outfit.getMountHead());
    msg->addU8(outfit.getMountBody());
    msg->addU8(outfit.getMountLegs());
    msg->addU8(outfit.getMountFeet());

    msg->addU8(outfit.hasMount() && !onFoot); // a mount can be chosen without riding it

    msg->addU16(outfit.getFamiliar()); //familiars

    msg->addU8(randomMount);
    if (g_game.getFeature(Otc::GameWingsAurasEffectsShader)) {
        msg->addU16(outfit.getWing());  // wings
        msg->addU16(outfit.getAura());  // auras
        msg->addU16(outfit.getEffect()); // effects
        msg->addString(outfit.getShader()); // shader
    }

    send(msg);
}

// 0xD3 type 2 (podium), 15.40 (client.exe): u16 looktype (0 = outfit hidden), u8 head, body, legs, feet, u8 addons,
// position, u16 item, u8 stackpos, u16 mount (0 = mount hidden), u8 x4 mount colors, u8 direction, u8 podium visible
void ProtocolGame::sendChangePodiumOutfit(const Outfit& outfit, const Position& pos, const uint16_t itemId, const uint8_t stackpos,
                                          const uint8_t direction, const bool podiumVisible)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientChangeOutfit);
    msg->addU8(0x02); // podium

    msg->addU16(outfit.getId());
    msg->addU8(outfit.getHead());
    msg->addU8(outfit.getBody());
    msg->addU8(outfit.getLegs());
    msg->addU8(outfit.getFeet());
    msg->addU8(outfit.getAddons());

    // client.exe 140685340: position, u16 item, u8 stackpos, u16 mount, 4 x u8 colours, u8 direction, u8 visible
    addPosition(msg, pos);
    msg->addU16(itemId);
    msg->addU8(stackpos);

    msg->addU16(outfit.getMount());
    msg->addU8(outfit.getMountHead());
    msg->addU8(outfit.getMountBody());
    msg->addU8(outfit.getMountLegs());
    msg->addU8(outfit.getMountFeet());

    msg->addU8(direction);
    msg->addU8(podiumVisible ? 1 : 0);
    send(msg);
}

// 0x86 CONFIGURE_SHOW_OFF_SOCKET (Customise Podium), 15.40 (client.exe 140684860): position, u16 item, u8 stackpos
void ProtocolGame::sendConfigureShowOffSocket(const Position& pos, const uint16_t itemId, const uint8_t stackpos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientConfigureShowOffSocket);
    addPosition(msg, pos);
    msg->addU16(itemId);
    msg->addU8(stackpos);
    send(msg);
}

// 0xD3 type 1 (hireling), 15.40 (client.exe 140685340): u8 1, u16 looktype, u8 head, body, legs, feet, u8 addons,
// u32 hireling id, the one the 0xC8 mode 3 gave
void ProtocolGame::sendChangeHirelingOutfit(const Outfit& outfit, const uint32_t hirelingId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientChangeOutfit);
    msg->addU8(0x01); // hireling
    msg->addU16(outfit.getId());
    msg->addU8(outfit.getHead());
    msg->addU8(outfit.getBody());
    msg->addU8(outfit.getLegs());
    msg->addU8(outfit.getFeet());
    msg->addU8(outfit.getAddons());
    msg->addU32(hirelingId);
    send(msg);
}

// 0x9F SETCREATUREPODIUMCONFIGURATION, 15.40 (client.exe 1406856c0): u32 race, position (as in 0x8F/0x90/0xE6),
// u16 item, u8 stackpos, u8 direction, bool podium visible, bool creature visible
void ProtocolGame::sendSetCreaturePodium(const uint32_t raceId, const Position& pos, const uint16_t itemId, const uint8_t stackpos,
                                         const uint8_t direction, const bool podiumVisible, const bool creatureVisible)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientSetCreaturePodium);
    msg->addU32(raceId);
    addPosition(msg, pos);
    msg->addU16(itemId);
    msg->addU8(stackpos);
    msg->addU8(direction);
    msg->addU8(podiumVisible ? 1 : 0);
    msg->addU8(creatureVisible ? 1 : 0);
    send(msg);
}

// 0x2E SETCLIENTOPTIONS, 15.40 (client.exe 140688e60): u8 option id, bool value
// The only option is 0, ClientOptionSetMovement: "Always turn towards the direction of movement" (client.exe 14045a3b0)
void ProtocolGame::sendClientOption(const uint8_t optionId, const bool value)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientSetClientOptions);
    msg->addU8(optionId);
    msg->addU8(value ? 1 : 0);
    send(msg);
}

// 0xEE GREET, 15.40 (client.exe): u32 creature id (+0x18)
void ProtocolGame::sendGreet(const uint32_t creatureId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientGreet);
    msg->addU32(creatureId);
    send(msg);
}

// 0xFF GATHER_ALL (reward chest "Collect all"), 15.40 (client.exe 140686f00): position, u16 item, u8 stackpos
void ProtocolGame::sendGatherAll(const Position& pos, const uint16_t itemId, const uint8_t stackpos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientGatherAll);
    addPosition(msg, pos);
    msg->addU16(itemId);
    msg->addU8(stackpos);
    send(msg);
}

void ProtocolGame::sendMountStatus(const bool mount)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientMount);
    msg->addU8(mount);
    send(msg);
}

void ProtocolGame::sendAddVip(const std::string_view name)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientAddVip);
    msg->addString(name);
    send(msg);
}

void ProtocolGame::sendRemoveVip(const uint32_t playerId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRemoveVip);
    msg->addU32(playerId);
    send(msg);
}

void ProtocolGame::sendEditVip(const uint32_t playerId, const std::string_view description, const uint32_t iconId, const bool notifyLogin, const std::vector<uint8_t>& groupIDs)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientEditVip);
    msg->addU32(playerId);
    msg->addString(description);
    msg->addU32(iconId);
    msg->addU8(notifyLogin);
    msg->addU8(static_cast<uint8_t>(groupIDs.size()));
    for (const uint8_t groupID : groupIDs) {
        msg->addU8(groupID);
    }
    send(msg);
}

void ProtocolGame::sendEditVipGroups(const Otc::GroupsEditInfoType_t action, const uint8_t groupId, const std::string_view groupName)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientEditVipGroups);
    msg->addU8(action);
    switch (action) {
        case Otc::VIP_GROUP_ADD: {
            msg->addString(groupName);
            break;
        }
        case Otc::VIP_GROUP_EDIT: {
            msg->addU8(groupId);
            msg->addString(groupName);
            break;
        }
        case Otc::VIP_GROUP_REMOVE: {
            msg->addU8(groupId);
            break;
        }
        default: {
            return;
        }
    }
    send(msg);
}

void ProtocolGame::sendWheelGemAction(uint8_t actionType, uint16_t param, uint8_t pos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWheelGemAction); // 0xE7
    msg->addU8(actionType);

    // 15.40: actions 2 and 5 take the gem and one byte; the others are unchanged
    if ((actionType == 2 || actionType == 5)) {
        msg->addU16(param);
        msg->addU8(pos);
        send(msg);
        return;
    }

    // Canary lê o índice da gema como U16 em Destroy(0)/SwitchDomain(2)/ToggleLock(3);
    // Reveal(1) e ImproveGrade(4) usam U8
    if (actionType == 0 || actionType == 2 || actionType == 3)
        msg->addU16(param);
    else
        msg->addU8(static_cast<uint8_t>(param));

    // Apenas "ImproveGrade" (actionType == 4) envia o byte extra
    if (actionType == 4)
        msg->addU8(pos);

    send(msg);

    // 🔍 Log de envio bem-sucedido
    g_logger.debug(fmt::format(
        "[Client Gem Action] sendWheelGemAction enviado com sucesso -> actionType={} param={} pos={}",
        static_cast<int>(actionType),
        static_cast<int>(param),
        static_cast<int>(pos)
    ));
}

void ProtocolGame::sendRequestQuestLog()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestQuestLog);
    send(msg);
}

void ProtocolGame::sendRequestQuestLine(const uint16_t questId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestQuestLine);
    msg->addU16(questId);
    send(msg);
}

void ProtocolGame::sendRequestItemInfo(const std::vector<std::pair<uint16_t, uint8_t>>& items)
{
    // 15.40 (client.exe 140686a10) 0xF3: u8 count + count x {u16 itemId, u8 data}; the count is always written,
    // so an empty list sends the opcode and u8 0
    const auto count = std::min(items.size(), static_cast<size_t>(std::numeric_limits<uint8_t>::max()));

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestItemInfo);
    msg->addU8(static_cast<uint8_t>(count));
    for (size_t i = 0; i < count; ++i) {
        msg->addU16(items[i].first);
        msg->addU8(items[i].second); // ASSUMED(15.40): data = item subtype
    }
    send(msg);
}

void ProtocolGame::sendAnswerModalDialog(const uint32_t dialog, const uint8_t button, const uint8_t choice)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientAnswerModalDialog);
    msg->addU32(dialog);
    msg->addU8(button);
    msg->addU8(choice);
    send(msg);
}

void ProtocolGame::sendBrowseField(const Position& position)
{

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBrowseField);
    addPosition(msg, position);
    send(msg);
}

void ProtocolGame::sendSeekInContainer(const uint8_t containerId, const uint16_t index, const uint8_t storeInboxCategory)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientSeekInContainer);
    msg->addU8(containerId);
    msg->addU16(index);
    // the store inbox filter: 0 shows everything, sending 0 while paging would drop the chosen one
    msg->addU8(storeInboxCategory);
    send(msg);
}

// 0x75 of the 15.40 client (ContainerActionSort): container, action 0, criterion
// (0/1 name, 2/3 weight, 4/5 expiry, 6/7 stack size, ascending/descending), containers first, nested
void ProtocolGame::sendSortContainer(const uint8_t containerId, const uint8_t criterion, const bool containersFirst, const bool nested)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientContainerAction);
    msg->addU8(containerId);
    msg->addU8(0);
    msg->addU8(criterion);
    msg->addU8(containersFirst ? 1 : 0);
    msg->addU8(nested ? 1 : 0);
    send(msg);
}

// 0x75 of the 15.40 client (ContainerActionMoveToManagedContainers): container, action 1, nested
void ProtocolGame::sendMoveContainerContentToManaged(const uint8_t containerId, const bool nested)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientContainerAction);
    msg->addU8(containerId);
    msg->addU8(1);
    msg->addU8(nested ? 1 : 0);
    send(msg);
}

void ProtocolGame::sendInspectionNormalObject(const Position& position)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientInspectionObject);
    msg->addU8(Otc::INSPECT_NORMALOBJECT);
    addPosition(msg, position);
    send(msg);
}

void ProtocolGame::sendInspectionObject(const Otc::InspectObjectTypes inspectionType, const uint16_t itemId, const uint8_t itemCount)
{
    if (inspectionType != Otc::INSPECT_NPCTRADE &&
        inspectionType != Otc::INSPECT_CYCLOPEDIA &&
        inspectionType != Otc::INSPECT_PROFICIENCY) {
        return;
    }

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientInspectionObject);
    msg->addU8(inspectionType);
    msg->addU16(itemId);
    msg->addU8(itemCount);
    send(msg);
}

void ProtocolGame::sendRequestBestiary()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBestiaryRequest);
    send(msg);
}

// 0xCE INSPECTPLAYER, 15.40 (client.exe 140684d80): u8 type; types 1 to 5: u32 creature id
void ProtocolGame::sendInspectCharacter(const uint32_t creatureId, const uint8_t tab)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientInspectPlayer);
    msg->addU8(tab);
    if (tab >= 1 && tab <= 5)
        msg->addU32(creatureId);
    send(msg);
}

void ProtocolGame::sendRequestBestiaryOverview(const std::string_view catName, bool search, std::vector<uint16_t> raceIds)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBestiaryRequestOverview);
    msg->addU8(search ? 0x01 : 0x00);
    if (search) {
        msg->addU16(static_cast<uint16_t>(raceIds.size()));
        for (const uint16_t raceId : raceIds) {
            msg->addU16(raceId);
        }
    } else {
        msg->addString(catName);
    }
    send(msg);
}

void ProtocolGame::sendRequestBestiarySearch(const uint16_t raceId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBestiaryRequestSearch);
    msg->addU16(raceId);
    send(msg);
}

// 0xE4 MONSTERBONUSEFFECTACTION, 15.40 (client.exe 140685c20): u8 action; action != 3: u8 charm; action == 1: u16 race
void ProtocolGame::sendBuyCharmRune(const uint8_t action, const uint8_t charmId, const uint16_t raceId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCyclopediaSendBuyCharmRune);
    msg->addU8(action);
    if (action != 3)
        msg->addU8(charmId);
    if (action == 1)
        msg->addU16(raceId);
    send(msg);
}

void ProtocolGame::sendCyclopediaRequestCharacterInfo(const uint32_t playerId, const Otc::CyclopediaCharacterInfoType_t characterInfoType, const uint16_t entriesPerPage, const uint16_t page)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCyclopediaRequestCharacterInfo);
    msg->addU32(playerId);
    msg->addU8(characterInfoType);

    if (characterInfoType == Otc::CYCLOPEDIA_CHARACTERINFO_RECENTDEATHS || characterInfoType == Otc::CYCLOPEDIA_CHARACTERINFO_RECENTPVPKILLS) {
        msg->addU16(entriesPerPage);
        msg->addU16(page);
    }

    send(msg);
}

void ProtocolGame::sendCyclopediaHouseAuction(const Otc::CyclopediaHouseAuctionType_t type, const uint32_t houseId, const uint32_t timestamp, const uint64_t bidValue, const std::string_view name)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCyclopediaHouseAuction);
    msg->addU8(type);

    switch (type) {
        case Otc::CYCLOPEDIA_HOUSE_TYPE_NONE:
            msg->addString(name); // townName
            break;
        case Otc::CYCLOPEDIA_HOUSE_TYPE_BID:
            msg->addU32(houseId);
            msg->addU64(bidValue);
            break;
        case Otc::CYCLOPEDIA_HOUSE_TYPE_MOVEOUT:
            msg->addU32(houseId);
            msg->addU32(timestamp);
            break;
        case Otc::CYCLOPEDIA_HOUSE_TYPE_TRANSFER:
            msg->addU32(houseId);
            msg->addU32(timestamp);
            msg->addString(name); // newOwner
            msg->addU64(bidValue);
            break;
        case Otc::CYCLOPEDIA_HOUSE_TYPE_CANCEL_MOVEOUT:
            msg->addU32(houseId);
            break;
        case Otc::CYCLOPEDIA_HOUSE_TYPE_CANCEL_TRANSFER:
            msg->addU32(houseId);
            break;
        case Otc::CYCLOPEDIA_HOUSE_TYPE_ACCEPT_TRANSFER:
            msg->addU32(houseId);
            break;
        case Otc::CYCLOPEDIA_HOUSE_TYPE_REFECT_TRANSFER:
            msg->addU32(houseId);
            break;
    }

    send(msg);
}

void ProtocolGame::sendRequestBosstiaryInfo()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBosstiaryRequestInfo);
    send(msg);
}

void ProtocolGame::sendRequestBossSlootInfo()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBosstiaryRequestSlotInfo);
    send(msg);
}

void ProtocolGame::sendRequestBossSlotAction(const uint8_t action, const uint32_t raceId)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBosstiaryRequestSlotAction);
    msg->addU8(action);
    msg->addU32(raceId);
    send(msg);
}

void ProtocolGame::sendStatusTrackerBestiary(const uint16_t raceId, const bool status)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBestiaryTrackerStatus);
    msg->addU16(raceId);
    msg->addU8(status);
    send(msg);
}

// 0xFC, 15.40 (client.exe 1406863b0, 140588480 to 140588a80): u32 offer, bool buy with Cosmetic Tokens, u8 type;
// 1 (character name), 2 (target world), 4 (new main character): string16; 3 (hireling): string16 name, u8 sex;
// 0 (a plain purchase, or the question before a dialog of 0xE1) and 6 (confirmed after the text of 0xE1): nothing
void ProtocolGame::sendBuyStoreOffer(const uint32_t offerId, const bool cosmeticTokens, const uint8_t type, const std::string_view& name, const uint8_t sex)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientBuyStoreOffer);
    msg->addU32(offerId);
    msg->addU8(cosmeticTokens ? 1 : 0);
    msg->addU8(type);
    if (type >= 1 && type <= 4) {
        msg->addString(name);
        if (type == 3)
            msg->addU8(sex);
    }
    send(msg);
}

void ProtocolGame::sendRequestTransactionHistory(const uint32_t page, const uint32_t entriesPerPage)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestTransactionHistory);
    msg->addU32(page);
    msg->addU8(static_cast<uint8_t>(entriesPerPage));

    send(msg);
}

// 0xFB (client.exe 140686170, filled by 1406108a0): u8 target, its data, u8 sort order (0 no change, 1 popularity, 2 name,
// 3 newest) and u8 source, the place the Store was opened from (0 another window, 1 the Store, 2 a banner, 3 the Store button)
void ProtocolGame::sendRequestStoreOffers(const std::string_view categoryName, const std::string_view subCategory, const uint8_t sortOrder, const uint8_t source)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestStoreOffers);
    msg->addU8(Otc::Store_Type_Actions_t::OPEN_CATEGORY);
    msg->addString(categoryName);
    msg->addString(subCategory);
    msg->addU8(sortOrder);
    msg->addU8(source);
    send(msg);
}

void ProtocolGame::sendRequestStoreHome(const uint8_t sortOrder, const uint8_t source)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestStoreOffers);
    msg->addU8(Otc::Store_Type_Actions_t::OPEN_HOME);
    msg->addU8(sortOrder);
    msg->addU8(source);
    send(msg);
}

void ProtocolGame::requestStoreCategoryLink(const uint8_t category, const uint8_t sortOrder, const uint8_t source)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestStoreOffers);
    msg->addU8(Otc::Store_Type_Actions_t::OPEN_CATEGORY_LINK);
    msg->addU8(category);
    msg->addU8(sortOrder);
    msg->addU8(source);
    send(msg);
}

void ProtocolGame::requestStoreOfferLink(const uint8_t offer, const uint8_t sortOrder, const uint8_t source)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestStoreOffers);
    msg->addU8(Otc::Store_Type_Actions_t::OPEN_OFFER_LINK);
    msg->addU8(offer);
    msg->addU8(sortOrder);
    msg->addU8(source);
    send(msg);
}

void ProtocolGame::sendRequestStoreOfferById(const uint32_t offerId, const uint8_t sortOrder, const uint8_t source)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestStoreOffers);
    msg->addU8(Otc::Store_Type_Actions_t::OPEN_OFFER);
    msg->addU32(offerId);
    msg->addU8(sortOrder);
    msg->addU8(source);
    send(msg);
}

void ProtocolGame::sendRequestStoreSearch(const std::string_view searchText, const uint8_t sortOrder, const uint8_t source)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestStoreOffers);
    msg->addU8(Otc::Store_Type_Actions_t::OPEN_SEARCH);
    msg->addString(searchText);
    msg->addU8(sortOrder);
    msg->addU8(source);
    send(msg);
}

void ProtocolGame::sendOpenStore(const uint8_t serviceType, const std::string_view category)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOpenStore);

    msg->addU8(serviceType);
    msg->addString(category);

    send(msg);
}

void ProtocolGame::sendTransferCoins(const std::string_view recipient, const uint32_t amount)
{
    // 15.40 (client.exe) 0xEF: string16 recipient, u32 amount
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientTransferCoins);
    msg->addString(recipient);
    msg->addU32(amount);
    send(msg);
}

void ProtocolGame::sendOpenTransactionHistory(const uint8_t entriesPerPage)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOpenTransactionHistory);
    msg->addU8(entriesPerPage);

    send(msg);
}

void ProtocolGame::sendChangeMapAwareRange(const uint8_t xrange, const uint8_t yrange)
{
    if (!g_game.getFeature(Otc::GameChangeMapAwareRange))
        return;

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientChangeMapAwareRange);
    msg->addU8(xrange);
    msg->addU8(yrange);
    send(msg);
}

void ProtocolGame::addPosition(const OutputMessagePtr& msg, const Position& position)
{
    msg->addU16(position.x);
    msg->addU16(position.y);
    msg->addU8(position.z);
}

void ProtocolGame::sendMarketLeave()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientMarketLeave);
    send(msg);
}

void ProtocolGame::sendMarketBrowse(const uint8_t browseId, const uint16_t browseType, const uint8_t tier)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientMarketBrowse);
    msg->addU8(browseId);
    // client.exe 15.40: only MARKETREQUEST_ITEM_BROWSE (3) carries the item
    if (browseId == 3) {
        msg->addU16(browseType);
        const auto& thing = g_things.getThingType(browseType, ThingCategoryItem);
        if (thing && thing->getClassification() > 0)
            msg->addU8(tier);
    }
    send(msg);
}

void ProtocolGame::sendMarketCreateOffer(const uint8_t type, const uint16_t itemId, const uint8_t itemTier, const uint16_t amount, const uint64_t price, const uint8_t anonymous)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientMarketCreate);
    msg->addU8(type);
    msg->addU16(itemId);
    if (const auto& thing = g_things.getThingType(itemId, ThingCategoryItem)) {
        if (thing->getClassification() > 0) {
            msg->addU8(itemTier);
        }
    }
    msg->addU16(amount);
    msg->addU64(price);
    msg->addU8(anonymous);
    send(msg);
}

void ProtocolGame::sendMarketCancelOffer(const uint32_t timestamp, const uint16_t counter)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientMarketCancel);
    msg->addU32(timestamp);
    msg->addU16(counter);
    send(msg);
}

void ProtocolGame::sendMarketAcceptOffer(const uint32_t timestamp, const uint16_t counter, const uint16_t amount)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientMarketAccept);
    msg->addU32(timestamp);
    msg->addU16(counter);
    msg->addU16(amount);
    send(msg);
}

void ProtocolGame::sendPreyAction(const uint8_t slot, const uint8_t actionType, const uint16_t index)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientPreyAction);
    msg->addU8(slot);
    msg->addU8(actionType);
    if (actionType == 2 || actionType == 5) {
        msg->addU8(static_cast<uint8_t>(index));
    } else if (actionType == 4) {
        msg->addU16(index); // raceid
    }
    send(msg);
}

void ProtocolGame::sendRequestResourceBalance(const uint8_t resourceType)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientPreyRequest);
    msg->addU8(resourceType);
    send(msg);
}

void ProtocolGame::sendPreyRequest()
{
    // one 0xED for each balance of the Prey dialog, in the order of the client.exe (14046cba0): gold in the bank, gold
    // carried, prey wildcards and hunting task points
    for (const uint8_t resourceType : { 0x00, 0x01, 0x0A, 0x32 })
        sendRequestResourceBalance(resourceType);
}

void ProtocolGame::sendOpenPortableForge()
{
    // one 0xED for each balance of the Exaltation Forge opened by the button, in the order of the client.exe
    // (1403cf2a0): gold in the bank, gold carried, dust, slivers and exalted cores
    for (const uint8_t resourceType : { 0x00, 0x01, 0x46, 0x47, 0x48 })
        sendRequestResourceBalance(resourceType);
}

void ProtocolGame::sendForgeRequest(Otc::ForgeAction_t actionType, bool convergence, uint16_t firstItemid, uint8_t firstItemTier, uint16_t secondItemId, bool improveChance, bool tierLoss) {
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientForgeEnter);
    msg->addU8(static_cast<uint8_t>(actionType));

    if (actionType == Otc::ForgeAction_t::FUSION || actionType == Otc::ForgeAction_t::TRANSFER) {
        msg->addU8(static_cast<uint8_t>(convergence));
        msg->addU16(firstItemid);
        msg->addU8(firstItemTier);
        msg->addU16(secondItemId);
        // 15.40 (client.exe): core bools only in a plain fusion (no Convergence)
        if (actionType == Otc::ForgeAction_t::FUSION && !convergence) {
            msg->addU8(static_cast<uint8_t>(improveChance));
            msg->addU8(static_cast<uint8_t>(tierLoss));
        }
    }

    send(msg);
}

void ProtocolGame::sendForgeBrowseHistoryRequest(uint16_t page) {
    // 15.40 (client.exe 1406f7840, 1402debc0, 1402dec10): u16 page counted from 0, u8 lines per page (always 9)
    static constexpr uint8_t LINES_PER_PAGE = 9;
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientForgeBrowseHistory);
    msg->addU16(page);
    msg->addU8(LINES_PER_PAGE);
    send(msg);
}

void ProtocolGame::sendExivaRestrictions(
    const bool allowAll, const bool allowOwnGuild, const bool allowOwnParty,
    const bool allowVipList, const bool allowPlayerWhitelist, const bool allowGuildWhitelist,
    const std::vector<std::string>& characterWhiteList,
    const std::vector<std::string>& removeCharacter,
    const std::vector<std::string>& guildWhiteList,
    const std::vector<std::string>& removeGuild)
{
    if (!g_game.canExivaOptions())
        return;

    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientExivaRestrictions);

    msg->addU8(allowAll ? 1 : 0);
    msg->addU8(allowOwnGuild ? 1 : 0);
    msg->addU8(allowOwnParty ? 1 : 0);
    msg->addU8(allowVipList ? 1 : 0);
    msg->addU8(allowPlayerWhitelist ? 1 : 0);
    msg->addU8(allowGuildWhitelist ? 1 : 0);

    msg->addU16(static_cast<uint16_t>(characterWhiteList.size()));
    for (const auto& name : characterWhiteList)
        msg->addString(name);

    msg->addU16(static_cast<uint16_t>(removeCharacter.size()));
    for (const auto& name : removeCharacter)
        msg->addString(name);

    msg->addU16(static_cast<uint16_t>(guildWhiteList.size()));
    for (const auto& name : guildWhiteList)
        msg->addString(name);

    msg->addU16(static_cast<uint16_t>(removeGuild.size()));
    for (const auto& name : removeGuild)
        msg->addString(name);

    send(msg);
}

void ProtocolGame::sendApplyImbuement(const uint8_t slot, const uint32_t imbuementId, const bool protectionCharm)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientApplyImbuement);
    msg->addU8(slot);
    msg->addU32(imbuementId);
    send(msg);
}

void ProtocolGame::sendClearImbuement(const uint8_t slot)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientClearImbuement);
    msg->addU8(slot);
    send(msg);
}

void ProtocolGame::sendCloseImbuingWindow()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCloseImbuingWindow);
    send(msg);
}

void ProtocolGame::sendImbuementWindowAction(const uint8_t type, const uint16_t itemId, const Position& pos, const uint8_t stackpos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientImbuementWindowAction);
    msg->addU8(type); // 1 = SELECT_ITEM, 2 = SCROLL

    if (type == Otc::IMBUEMENT_WINDOW_SELECT_ITEM) {
        addPosition(msg, pos);
        msg->addU16(itemId);
        msg->addU8(stackpos);
    }

    send(msg);
}

void ProtocolGame::sendOpenRewardWall()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOpenRewardWall);
    send(msg);
}

void ProtocolGame::sendOpenRewardHistory()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOpenRewardHistory);
    send(msg);
}

void ProtocolGame::sendGetRewardDaily(const uint8_t bonusShrine, const std::map<uint16_t, uint8_t>& items)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientGetRewardDaily);
    msg->addU8(bonusShrine);
    msg->addU8(items.size());
    for (const auto& [itemId, count] : items) {
        msg->addU16(itemId);
        msg->addU8(count);
    }
    send(msg);
}

void ProtocolGame::sendStashWithdraw(const uint16_t itemId, const uint32_t count, const uint8_t stackpos)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientUseStash);
    msg->addU8(Otc::Supply_Stash_Actions_t::SUPPLY_STASH_ACTION_WITHDRAW);
    msg->addU16(itemId);
    msg->addU32(count);
    msg->addU8(stackpos);
    send(msg);
}

void ProtocolGame::sendOpenDepotSearch()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOpenDepotSearch);
    send(msg);
}

void ProtocolGame::sendCloseDepotSearch()
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCloseDepotSearch);
    send(msg);
}

// the tier byte only exists for items that have an upgrade classification
static void addDepotSearchItem(const OutputMessagePtr& msg, const uint16_t itemId, const uint8_t tier)
{
    msg->addU16(itemId);
    const auto& thingType = g_things.getThingType(itemId, ThingCategoryItem);
    if (thingType && thingType->getClassification() > 0) {
        msg->addU8(tier);
    }
}

void ProtocolGame::sendDepotSearchItem(const uint16_t itemId, const uint8_t tier)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientDepotSearchItem);
    addDepotSearchItem(msg, itemId, tier);
    send(msg);
}

void ProtocolGame::sendDepotSearchRetrieve(const uint16_t itemId, const uint8_t tier, const bool fromDepot)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientDepotSearchRetrieve);
    addDepotSearchItem(msg, itemId, tier);
    msg->addU8(fromDepot ? 1 : 0);
    send(msg);
}

void ProtocolGame::sendOpenDepotSearchParent(const Position& position)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientOpenDepotSearchParent);
    addPosition(msg, position);
    send(msg);
}

// Character Auction dialog (0x76). Layout read from the 15.40 client.
// action: 0 conditions, 1 items and highlights, 2 check the configuration, 3 confirm it.
// items and storeItems are lists of { itemId, tier }.
void ProtocolGame::sendCharacterTradeConfigurationAction(const uint8_t action, const uint32_t minimumBid, const uint32_t auctionEnd, const std::vector<std::vector<uint16_t>>& items, const std::vector<std::vector<uint16_t>>& storeItems, const std::vector<uint16_t>& highlights)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientCharacterTradeConfigurationAction);
    msg->addU8(action);

    if (action == 2 || action == 3) {
        msg->addU32(minimumBid);
        msg->addU32(auctionEnd);

        const auto addItems = [&msg](const std::vector<std::vector<uint16_t>>& list) {
            const auto count = static_cast<uint8_t>(std::min<size_t>(list.size(), UINT8_MAX));
            msg->addU8(count);
            for (uint8_t i = 0; i < count; ++i) {
                const auto& entry = list[i];
                const uint16_t itemId = entry.empty() ? 0 : entry[0];
                const uint8_t tier = entry.size() > 1 ? static_cast<uint8_t>(entry[1]) : 0;
                addDepotSearchItem(msg, itemId, tier);
            }
        };
        addItems(items);
        addItems(storeItems);

        const auto highlightCount = static_cast<uint8_t>(std::min<size_t>(highlights.size(), UINT8_MAX));
        msg->addU8(highlightCount);
        for (uint8_t i = 0; i < highlightCount; ++i) {
            msg->addU16(highlights[i]);
        }
    }

    send(msg);
}

void ProtocolGame::sendStashStow(const Position& position, const uint16_t itemId, const uint32_t count, const uint8_t stackpos, const uint8_t action)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientUseStash);
    msg->addU8(action);
    addPosition(msg, position);
    msg->addU16(itemId);
    msg->addU8(stackpos);

    // official 15.40 (function 140687890): the count of a stow is ONE byte, only for action 0
    if (action == Otc::Supply_Stash_Actions_t::SUPPLY_STASH_ACTION_STOW_ITEM) {
        msg->addU8(static_cast<uint8_t>(std::min<uint32_t>(count, 0xFF)));
    }

    send(msg);
}

// 0xB1, 15.40 (client.exe 140515330, 140687dc0): u8 type (0 list, 1 own rank), u8 category, u32 vocation, string16
// world, u8 n x {u8 world type}, s8 BattlEye (-1 any, 0 not protected, 1 protected, 2 initially protected),
// type 0: u16 page, u8 lines per page
void ProtocolGame::sendHighscoreInfo(const uint8_t action, const uint8_t category, const uint32_t vocation, const std::string_view world, const std::vector<uint8_t>& worldTypes, const int8_t battlEye, const uint16_t page, const uint8_t linesPerPage)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientRequestHighscore);
    msg->addU8(action);
    msg->addU8(category);
    msg->addU32(vocation);
    msg->addString(world);
    const auto worldTypeCount = std::min<size_t>(worldTypes.size(), std::numeric_limits<uint8_t>::max());
    msg->addU8(static_cast<uint8_t>(worldTypeCount));
    for (size_t i = 0; i < worldTypeCount; ++i) {
        msg->addU8(worldTypes[i]);
    }
    msg->addU8(static_cast<uint8_t>(battlEye));
    // only the list of entries (action 0) has a page; asking for the own rank (1) the server answers
    // with the page where the character is, and would read these bytes as the lines per page
    if (action == 0)
        msg->addU16(page);
    msg->addU8(linesPerPage);
    send(msg);
}

void ProtocolGame::sendTaskBoardAction(const uint8_t option, const uint16_t value, const uint16_t extraValue)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientTaskBoardAction);
    msg->addU8(option);
    switch (option) {
        case Otc::TASK_BOARD_OPTION_BOUNTY_CHANGE_DIFFICULTY:
            msg->addU8(static_cast<uint8_t>(std::clamp<uint16_t>(value, 0, std::numeric_limits<uint8_t>::max())));
            msg->addU8(extraValue != 0 ? 1 : 0); // the Elite option
            break;
        case Otc::TASK_BOARD_OPTION_BOUNTY_SELECT_TASK:
        case Otc::TASK_BOARD_OPTION_BOUNTY_TALISMAN_UPGRADE:
        case Otc::TASK_BOARD_OPTION_WEEKLY_DELIVER:
        case Otc::TASK_BOARD_OPTION_WEEKLY_SELECT_DIFFICULTY:
            msg->addU8(static_cast<uint8_t>(std::clamp<uint16_t>(value, 0, std::numeric_limits<uint8_t>::max())));
            break;
        case Otc::TASK_BOARD_OPTION_HUNTING_SHOP_BUY_OFFER:
            msg->addU16(value); // 15.40 (client.exe): offer as u16
            break;
        case Otc::TASK_BOARD_OPTION_PREFERRED_UNLOCK:
            break;
        case Otc::TASK_BOARD_OPTION_PREFERRED_CLEAR:
        case Otc::TASK_BOARD_OPTION_UNWANTED_CLEAR:
            msg->addU16(value);
            break;
        case Otc::TASK_BOARD_OPTION_PREFERRED_ASSIGN:
        case Otc::TASK_BOARD_OPTION_UNWANTED_ASSIGN:
            msg->addU16(value);
            msg->addU16(extraValue);
            break;
        case Otc::TASK_BOARD_OPTION_OPEN_BOUNTY:
        case Otc::TASK_BOARD_OPTION_OPEN_WEEKLY:
        case Otc::TASK_BOARD_OPTION_BOUNTY_REROLL:
        case Otc::TASK_BOARD_OPTION_BOUNTY_CLAIM_DAILY:
        case Otc::TASK_BOARD_OPTION_BOUNTY_CLAIM_REWARD:
        case Otc::TASK_BOARD_OPTION_OPEN_HUNTING_SHOP:
            break;
        default:
            g_logger.error("Unknown task board action option {}", static_cast<int>(option));
            return;
    }
    send(msg);
}

void ProtocolGame::sendImbuementDurations(const bool isOpen)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientImbuementDurations);
    msg->addU8(isOpen);
    send(msg);
}

void ProtocolGame::sendQuickLoot(const uint8_t variant, const Position& pos, const uint16_t itemId, const uint8_t stackpos)
{
    const auto msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientSendQuickLoot);
    msg->addU8(variant);
    // 15.40 (client.exe 140686d00): only variants 0 and 1 carry the target: position (TWorldMapCoordinate, written
    // before the u16 +0x18), u16 item id, u8 stack position; the others end here. The Canary reads the same.
    if (variant == 0 || variant == 1) {
        addPosition(msg, pos);
        msg->addU16(itemId);
        msg->addU8(stackpos);
    }
    send(msg);
}

void ProtocolGame::requestQuickLootBlackWhiteList(const uint8_t filter, const uint16_t size, const std::vector<uint16_t>& listedItems)
{
    const auto msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientQuickLootBlackWhitelist);
    msg->addU8(filter);
    msg->addU16(size);

    for (const uint16_t item : listedItems) {
        msg->addU16(item);
    }
    send(msg);
}

void ProtocolGame::openContainerQuickLoot(const uint8_t action, const uint8_t category, const Position& pos, const uint16_t itemId, const uint8_t stackpos, const bool useMainAsFallback)
{
    const auto msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientLootContainer);
    msg->addU8(action);

    if (action == 0 || action == 4) {
        msg->addU8(category);
        addPosition(msg, pos);
        msg->addU16(itemId);
        msg->addU8(stackpos);
    } else if (action == 3) {
        msg->addU8(useMainAsFallback);
    } else if (action == 1 || action == 2 || action == 5 || action == 6) {
        msg->addU8(category);
    }
    send(msg);
}

void ProtocolGame::sendWeaponProficiencyAction(const uint8_t actionType, const uint16_t itemId)
{
    const auto msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWeaponProficiency);
    msg->addU8(actionType);
    if (actionType == Otc::WEAPON_PROFICIENCY_ITEM_INFO || actionType == Otc::WEAPON_PROFICIENCY_RESET_PERKS) {
        msg->addU16(itemId);
    }
    send(msg);
}

void ProtocolGame::sendWeaponProficiencyApply(const uint16_t itemId, const std::vector<uint8_t>& levels, const std::vector<uint8_t>& perkPositions)
{
    const auto msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWeaponProficiency);
    msg->addU8(Otc::WEAPON_PROFICIENCY_APPLY_PERKS);
    msg->addU16(itemId);
    const size_t count = std::min(levels.size(), perkPositions.size());
    msg->addU8(static_cast<uint8_t>(count));
    for (size_t i = 0; i < count; ++i) {
        msg->addU8(levels[i]);
        msg->addU8(perkPositions[i]);
    }
    send(msg);
}

// 0xB3 actions 4-9 (15.40). The structure was read from the official client (FUN_140687ee0); not checked against
// real traffic. Action 8 (select reshape option) carries one extra byte with the chosen option.
void ProtocolGame::sendWeaponProficiencyShaping(const uint8_t actionType, const uint16_t itemId, const uint8_t level, const uint8_t perkPosition, const uint8_t option)
{
    const auto msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientWeaponProficiency);
    msg->addU8(actionType);
    msg->addU16(itemId);
    msg->addU8(level);
    msg->addU8(perkPosition);
    if (actionType == Otc::WEAPON_PROFICIENCY_SELECT_RESHAPE_OPTION)
        msg->addU8(option);
    send(msg);
}

void ProtocolGame::sendOpenWheel(uint32_t playerId) {  
    const auto& msg = std::make_shared<OutputMessage>();  
    msg->addU8(Proto::ClientOpenWheel); // 0x61  
    msg->addU32(playerId); // Adicionar o ID do jogador  
    send(msg);  
}

void ProtocolGame::sendApplyWheelVessels(const std::vector<uint16_t>& slotPoints, const std::vector<int32_t>& vessels)
{
    const auto& msg = std::make_shared<OutputMessage>();
    msg->addU8(Proto::ClientSaveWheel); // 0x62

    for (int i = 0; i < Otc::WHEEL_SLICES; ++i) {
        msg->addU16(i < static_cast<int>(slotPoints.size()) ? slotPoints[i] : 0);
    }

    // one bit per vessel, the first vessel in the highest bit, then the gems of the set bits
    uint8_t vesselMask = 0;
    const int count = std::min<int>(Otc::WHEEL_GEM_VESSELS, static_cast<int>(vessels.size()));
    for (int i = 0; i < count; ++i) {
        if (vessels[i] >= 0) {
            vesselMask |= 0x80 >> i;
        }
    }
    msg->addU8(vesselMask);
    for (int i = 0; i < count; ++i) {
        if (vessels[i] >= 0) {
            msg->addU16(static_cast<uint16_t>(vessels[i]));
        }
    }
    send(msg);
}
