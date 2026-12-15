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

#include "soundmanager.h"

#include <algorithm>
#include <cctype>
#include <utility>

#include "soundchannel.h"
#include "soundsource.h"
#include "client/game.h"
#include "client/localplayer.h"
#include "framework/core/clock.h"
#include "framework/core/configmanager.h"

const ClientSoundEffect* SoundManager::getClientSoundEffect(const uint32_t id) const
{
    const auto it = m_clientSoundEffects.find(id);
    return it != m_clientSoundEffects.end() ? &it->second : nullptr;
}

ClientSoundType SoundManager::getSoundEffectType(uint32_t id)
{
    if (const auto* soundEffect = getClientSoundEffect(id))
        return soundEffect->type;
    return NUMERIC_SOUND_TYPE_UNKNOWN;
}

std::string SoundManager::getSettingValue(const std::string& key)
{
    const auto& settings = g_configs.getSettings();
    if (!settings)
        return {};

    return settings->getValue(key);
}

bool SoundManager::getBooleanSetting(const std::string& key, const bool defaultValue)
{
    auto value = getSettingValue(key);
    if (value.empty())
        return defaultValue;

    value.erase(value.begin(), std::find_if(value.begin(), value.end(), [](unsigned char c) { return !std::isspace(c); }));
    value.erase(std::find_if(value.rbegin(), value.rend(), [](unsigned char c) { return !std::isspace(c); }).base(), value.end());

    std::transform(value.begin(), value.end(), value.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    if (value == "true" || value == "1")
        return true;
    if (value == "false" || value == "0")
        return false;

    return defaultValue;
}

int SoundManager::getIntSetting(const std::string& key, const int defaultValue)
{
    auto value = getSettingValue(key);
    if (value.empty())
        return defaultValue;

    value.erase(value.begin(), std::find_if(value.begin(), value.end(), [](unsigned char c) { return !std::isspace(c); }));
    value.erase(std::find_if(value.rbegin(), value.rend(), [](unsigned char c) { return !std::isspace(c); }).base(), value.end());

    try {
        return std::stoi(value);
    } catch (...) {
        return defaultValue;
    }
}

// Which volume slider rules a numeric sound (client.exe 15.40, 0x140575780). The gain of each channel is the slider
// times the master volume, set by client_options.
int SoundManager::getNumericTypeChannel(const uint8_t soundSource, const ClientSoundType soundType)
{
    switch (soundType) {
        case NUMERIC_SOUND_TYPE_CREATURE_NOISE:
        case NUMERIC_SOUND_TYPE_CREATURE_DEATH:
        case NUMERIC_SOUND_TYPE_CREATURE_ATTACK:
            return CHANNEL_CREATURES;
        case NUMERIC_SOUND_TYPE_AMBIENCE_STREAM:
            return CHANNEL_AMBIENT;
        case NUMERIC_SOUND_TYPE_FOOD_AND_DRINK:
        case NUMERIC_SOUND_TYPE_ITEM_MOVEMENT:
            return CHANNEL_ITEM;
        case NUMERIC_SOUND_TYPE_EVENT:
            return CHANNEL_EVENT;
        case NUMERIC_SOUND_TYPE_UI:
        case NUMERIC_SOUND_TYPE_WHISPER_WITHOUT_OPEN_CHAT:
        case NUMERIC_SOUND_TYPE_CHAT_MESSAGE:
        case NUMERIC_SOUND_TYPE_PARTY:
        case NUMERIC_SOUND_TYPE_VIP_LIST:
        case NUMERIC_SOUND_TYPE_RAID_ANNOUNCEMENT:
        case NUMERIC_SOUND_TYPE_SERVER_MESSAGE:
            return CHANNEL_UI;
        case NUMERIC_SOUND_TYPE_SPELL_ATTACK:
        case NUMERIC_SOUND_TYPE_SPELL_HEALING:
        case NUMERIC_SOUND_TYPE_SPELL_SUPPORT:
        case NUMERIC_SOUND_TYPE_SPELL_GENERIC:
        case NUMERIC_SOUND_TYPE_WEAPON_ATTACK:
            if (soundSource == SOUND_SOURCE_OWN)
                return CHANNEL_OWN_BATTLE;
            if (soundSource == SOUND_SOURCE_OTHERS)
                return CHANNEL_OTHER_PLAYERS;
            if (soundSource == SOUND_SOURCE_CREATURES)
                return CHANNEL_CREATURES;
            return CHANNEL_EFFECT_MAIN;
        default:
            return CHANNEL_EFFECT_MAIN; // master volume only
    }
}

void SoundManager::refreshProtocolSoundSettings()
{
    m_protocolSoundSettings.anthem = getBooleanSetting("soundAnthem", true);

    m_protocolSoundSettings.ownSpells = getBooleanSetting("battleSoundOwnBattlesubChannelsSpells", true);
    m_protocolSoundSettings.ownAttack = getBooleanSetting("battleSoundOwnBattleSubChannelsAttack", true);
    m_protocolSoundSettings.ownHealing = getBooleanSetting("battleSoundOwnBattleSoundSubChannelsHealing", true);
    m_protocolSoundSettings.ownSupport = getBooleanSetting("battleSoundOwnBattleSoundSubChannelsSupport", true);
    m_protocolSoundSettings.ownWeapons = getBooleanSetting("battleSoundOwnBattleSoundSubChannelsWeapons", true);
    m_protocolSoundSettings.othersSpells = getBooleanSetting("battleSoundOtherPlayersSubChannelsSpells", true);
    m_protocolSoundSettings.othersAttack = getBooleanSetting("battleSoundOtherPlayersSubChannelsAttack", true);
    m_protocolSoundSettings.othersHealing = getBooleanSetting("battleSoundOtherPlayersSubChannelsHealing", true);
    m_protocolSoundSettings.othersSupport = getBooleanSetting("battleSoundOtherPlayersSubChannelsSupport", true);
    m_protocolSoundSettings.othersWeapons = getBooleanSetting("battleSoundOtherPlayersSubChannelsWeapons", true);
    m_protocolSoundSettings.creatureNoises = getBooleanSetting("battleSoundCreatureSubChannelsNoises", true);
    m_protocolSoundSettings.creatureNoisesDeath = getBooleanSetting("battleSoundCreatureSubChannelsNoisesDeath", true);
    m_protocolSoundSettings.creatureAttacksAndSpells = getBooleanSetting("battleSoundCreatureSubChannelsAttacksAndSpells", true);

    m_protocolSoundSettings.foodAndBeverages = getBooleanSetting("soundFoodAndBeverages", true);
    m_protocolSoundSettings.moveItem = getBooleanSetting("soundMoveItem", true);

    m_protocolSoundSettings.uiInteractions = getBooleanSetting("soundUIsubChannelsInteractions", true);
    m_protocolSoundSettings.uiJoinLeaveParty = getBooleanSetting("soundUIsubChannelsJoinLeaveParty", true);
    m_protocolSoundSettings.uiVipLoginLogout = getBooleanSetting("soundUIsubChannelsVipLoginLogout", true);

    m_protocolSoundSettings.notificationInteractions = getBooleanSetting("soundNotificationConsoleMessages", true);
    m_protocolSoundSettings.notificationParty = getBooleanSetting("soundNotificationsubChannelsParty", true);
    m_protocolSoundSettings.notificationGuild = getBooleanSetting("soundNotificationsubChannelsGuild", true);
    m_protocolSoundSettings.notificationLocalChat = getBooleanSetting("soundNotificationsubChannelsLocalChat", true);
    m_protocolSoundSettings.notificationPrivateMessages = getBooleanSetting("soundNotificationsubChannelsPrivateMessages", true);
    m_protocolSoundSettings.notificationNpc = getBooleanSetting("soundNotificationsubChannelsNPC", true);
    m_protocolSoundSettings.notificationGlobal = getBooleanSetting("soundNotificationsubChannelsGlobal", true);
    m_protocolSoundSettings.notificationTeamFinder = getBooleanSetting("soundNotificationsubChannelsTeamFinder", true);
    m_protocolSoundSettings.notificationRaidAnnouncements = getBooleanSetting("soundNotificationsubChannelsRaidAnnouncements", true);
    m_protocolSoundSettings.notificationSystemAnnouncements = getBooleanSetting("soundNotificationsubChannelsSystemAnnouncements", true);
}

// Which check boxes a numeric sound needs (client.exe 15.40, 0x140575780 and 0x140575fd0 for the chat)
bool SoundManager::isNumericTypeEnabled(const uint8_t soundSource, const ClientSoundType soundType, const uint8_t chatSource) const
{
    const auto& s = m_protocolSoundSettings;

    switch (soundType) {
        case NUMERIC_SOUND_TYPE_SPELL_ATTACK:
        case NUMERIC_SOUND_TYPE_SPELL_HEALING:
        case NUMERIC_SOUND_TYPE_SPELL_SUPPORT:
        case NUMERIC_SOUND_TYPE_SPELL_GENERIC:
        case NUMERIC_SOUND_TYPE_WEAPON_ATTACK: {
            if (soundSource == SOUND_SOURCE_CREATURES)
                return s.creatureAttacksAndSpells;
            if (soundSource != SOUND_SOURCE_OWN && soundSource != SOUND_SOURCE_OTHERS)
                return true;

            const bool own = soundSource == SOUND_SOURCE_OWN;
            if (soundType == NUMERIC_SOUND_TYPE_WEAPON_ATTACK)
                return own ? s.ownWeapons : s.othersWeapons;
            if (!(own ? s.ownSpells : s.othersSpells))
                return false;

            const bool attack = own ? s.ownAttack : s.othersAttack;
            const bool healing = own ? s.ownHealing : s.othersHealing;
            const bool support = own ? s.ownSupport : s.othersSupport;
            if (soundType == NUMERIC_SOUND_TYPE_SPELL_ATTACK)
                return attack;
            if (soundType == NUMERIC_SOUND_TYPE_SPELL_HEALING)
                return healing;
            if (soundType == NUMERIC_SOUND_TYPE_SPELL_SUPPORT)
                return support;
            return attack || healing || support;
        }
        case NUMERIC_SOUND_TYPE_CREATURE_NOISE:
            return s.creatureNoises;
        case NUMERIC_SOUND_TYPE_CREATURE_DEATH:
            return s.creatureNoisesDeath;
        case NUMERIC_SOUND_TYPE_CREATURE_ATTACK:
            return s.creatureAttacksAndSpells;
        case NUMERIC_SOUND_TYPE_FOOD_AND_DRINK:
            return s.foodAndBeverages;
        case NUMERIC_SOUND_TYPE_ITEM_MOVEMENT:
            return s.moveItem;
        case NUMERIC_SOUND_TYPE_UI:
            return s.uiInteractions;
        case NUMERIC_SOUND_TYPE_PARTY:
            return s.uiJoinLeaveParty;
        case NUMERIC_SOUND_TYPE_VIP_LIST:
            return s.uiVipLoginLogout;
        // the announcements have their own box: "Console Messages" does not gate them in the official filter
        case NUMERIC_SOUND_TYPE_RAID_ANNOUNCEMENT:
            return s.notificationRaidAnnouncements;
        case NUMERIC_SOUND_TYPE_SERVER_MESSAGE:
            return s.notificationSystemAnnouncements;
        case NUMERIC_SOUND_TYPE_WHISPER_WITHOUT_OPEN_CHAT:
            return s.notificationInteractions && s.notificationLocalChat;
        case NUMERIC_SOUND_TYPE_CHAT_MESSAGE:
            if (!s.notificationInteractions)
                return false;
            switch (chatSource) {
                case CHAT_SOUND_LOCAL: return s.notificationLocalChat;
                case CHAT_SOUND_NPC: return s.notificationNpc;
                case CHAT_SOUND_PRIVATE: return s.notificationPrivateMessages;
                case CHAT_SOUND_PARTY: return s.notificationParty;
                case CHAT_SOUND_GUILD: return s.notificationGuild;
                case CHAT_SOUND_GLOBAL: return s.notificationGlobal;
                case CHAT_SOUND_TEAM_FINDER: return s.notificationTeamFinder;
                default: return false;
            }
        default:
            return true; // unknown, ambience and event sounds: only the volume
    }
}

bool SoundManager::isNumericSoundEnabled(const uint16_t soundEffectId, const uint8_t soundSource, const uint8_t chatSource)
{
    const auto type = getSoundEffectType(soundEffectId);
    const auto channel = getChannel(getNumericTypeChannel(soundSource, type));
    return isAudioEnabled() && channel->isEnabled() && channel->getGain() > 0 && isNumericTypeEnabled(soundSource, type, chatSource);
}

int SoundManager::getNumericSoundChannel(const uint16_t soundEffectId, const uint8_t soundSource)
{
    return getNumericTypeChannel(soundSource, getSoundEffectType(soundEffectId));
}

std::optional<uint32_t> SoundManager::chooseProtocolAudioFileId(const uint16_t soundEffectId)
{
    const auto* soundEffect = getClientSoundEffect(soundEffectId);
    if (!soundEffect)
        return std::nullopt;

    if (soundEffect->soundId != 0 && soundEffect->randomSoundId.empty())
        return soundEffect->soundId;

    const auto& soundIds = soundEffect->randomSoundId;
    if (soundIds.empty())
        return std::nullopt;

    if (soundIds.size() == 1)
        return soundIds.front();

    std::uniform_int_distribution<size_t> randomIndex(0, soundIds.size() - 1);
    return soundIds[randomIndex(m_randomEngine)];
}

uint32_t SoundManager::randomBetween(const uint32_t min, const uint32_t max)
{
    return std::uniform_int_distribution<uint32_t>(std::min(min, max), std::max(min, max))(m_randomEngine);
}

float SoundManager::randomBetween(const float min, const float max)
{
    if (max <= min)
        return min;
    return std::uniform_real_distribution<float>(min, max)(m_randomEngine);
}

// picks the file, the pitch and the volume the sound bank allows for the effect
bool SoundManager::prepareNumericSound(const uint16_t effectId, const uint8_t soundSource, const uint8_t chatSource, PendingNumericSound& out)
{
    const auto* effect = getClientSoundEffect(effectId);
    if (!effect || !isNumericSoundEnabled(effectId, soundSource, chatSource))
        return false;

    const auto audioFileId = chooseProtocolAudioFileId(effectId);
    if (!audioFileId)
        return false;

    out.effectId = effectId;
    out.soundSource = soundSource;
    out.channelId = getNumericTypeChannel(soundSource, effect->type);
    out.audioFileId = *audioFileId;
    out.gain = randomBetween(effect->volumeMin, effect->volumeMax);
    out.pitch = randomBetween(effect->pitchMin, effect->pitchMax);
    if (out.pitch <= 0)
        out.pitch = 1.0f;
    return out.gain > 0;
}

void SoundManager::playNumericSound(const uint16_t soundEffectId, const uint8_t chatSource)
{
    PendingNumericSound sound;
    if (!prepareNumericSound(soundEffectId, SOUND_SOURCE_GLOBAL, chatSource, sound))
        return;

    // the same file asked for twice in a frame plays once, at the loudest
    auto& pending = m_pendingClientSounds[sound.audioFileId];
    if (sound.gain > pending.gain)
        pending = sound;
}

void SoundManager::queueMapSound(const uint16_t effectId, const uint8_t soundSource, const Position& pos, const bool secondary)
{
    const auto& localPlayer = g_game.getLocalPlayer();
    if (!localPlayer || !pos.isMapPosition())
        return;

    const Position playerPos = localPlayer->getPosition();
    if (!playerPos.isMapPosition())
        return;

    const int steps = std::max(std::abs(playerPos.x - pos.x), std::abs(playerPos.y - pos.y)) + DISTANCE_MODIFIER_FOR_Z * std::abs(playerPos.z - pos.z);
    const int volume = std::min(DISTANCE_FADE_BASE - DISTANCE_FADE_PER_STEP * steps, 100);
    if (volume <= 0)
        return;

    PendingNumericSound sound;
    if (!prepareNumericSound(effectId, soundSource, CHAT_SOUND_NONE, sound))
        return;

    sound.gain *= volume / 100.0f;
    sound.distance = static_cast<float>(steps);
    sound.position = pos;
    sound.secondary = secondary;

    // the same effect from many squares plays once, at the loudest
    auto& pending = m_pendingMapSounds[effectId];
    if (sound.gain > pending.gain)
        pending = sound;
}

void SoundManager::flushNumericSounds()
{
    if (!m_delayedMapSounds.empty()) {
        const auto now = g_clock.millis();
        for (auto it = m_delayedMapSounds.begin(); it != m_delayedMapSounds.end();) {
            if (now < it->playAt) {
                ++it;
                continue;
            }
            const auto sound = *it;
            it = m_delayedMapSounds.erase(it);
            queueMapSound(sound.effectId, sound.soundSource, sound.position, true);
        }
    }

    const auto mapSounds = std::exchange(m_pendingMapSounds, {});
    for (const auto& [effectId, sound] : mapSounds)
        playPendingSound(sound);

    const auto clientSounds = std::exchange(m_pendingClientSounds, {});
    for (const auto& [audioFileId, sound] : clientSounds)
        playPendingSound(sound);
}

void SoundManager::playPendingSound(const PendingNumericSound& sound)
{
    const auto fileName = getAudioFileNameById(static_cast<int32_t>(sound.audioFileId));
    if (fileName.empty() || m_sources.size() >= MAX_SOUND_STREAMS)
        return;

    if (!playChannelSound(sound.channelId, buildProtocolSoundPath(fileName), 0, sound.gain, sound.pitch))
        return;

    recordProtocolDebugEvent(sound.soundSource, sound.effectId, sound.audioFileId, sound.position, sound.channelId, sound.gain, sound.distance, sound.secondary);
    if (m_debugProtocolSounds)
        logProtocolDebug(sound);
}

void SoundManager::logProtocolDebug(const PendingNumericSound& sound) const
{
    g_logger.warning("[sound] source={}, effect={}, file={}, channel={}, pos=({}, {}, {}), distance={}, gain={}, pitch={}",
                     sound.soundSource, sound.effectId, sound.audioFileId, getDebugChannelName(sound.channelId),
                     sound.position.x, sound.position.y, sound.position.z, sound.distance, sound.gain, sound.pitch);
}

void SoundManager::playProtocolSoundMain(const uint8_t soundSource, const uint16_t soundEffectId, const Position& pos)
{
    if (isAudioEnabled())
        queueMapSound(soundEffectId, soundSource, pos, false);
}

void SoundManager::playProtocolSoundSecondary(const uint8_t soundEnum, const uint8_t soundSource, const uint16_t soundEffectId, const Position& pos)
{
    if (!isAudioEnabled())
        return;

    // ASSUMED(15.40): the byte says when to play and 1 is the impact of a distance attack, after
    // distanceAttackImpactDelay (250 ms, value read from the client.exe); the official enum was not found
    if (soundEnum == 1) {
        m_delayedMapSounds.push_back({ g_clock.millis() + DISTANCE_ATTACK_IMPACT_DELAY_MS, soundEffectId, soundSource, pos });
        return;
    }

    queueMapSound(soundEffectId, soundSource, pos, true);
}
