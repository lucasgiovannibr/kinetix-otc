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

#include "soundchannel.h"
#include "soundsource.h"
#include "framework/core/clock.h"

// Ambience and music of the place (0x85 SOUNDTRIGGER), as the official TSoundControllerAmbienceStream and
// TSoundControllerMusic of the 15.40 client. Times come from the [SOUND] section embedded in the client.exe.
namespace
{
    constexpr uint32_t SECOND_MS = 1000;
    constexpr std::pair<uint32_t, uint32_t> MUSIC_FIRST_TRACK{ 10, 120 }; // musicRandomDelayFirstTrackSeconds
    constexpr std::pair<uint32_t, uint32_t> MUSIC_NEXT_TRACK{ 120, 600 }; // musicRandomDelayNextTrackSeconds
    constexpr std::pair<uint32_t, uint32_t> MUSIC_REPETITION{ 600, 1200 }; // ...EarliestRepetitionInSeconds
    constexpr std::pair<uint32_t, uint32_t> MUSIC_REPETITION_IMMEDIATE{ 60, 180 }; // ...ForImmediateInSeconds

    bool isImmediateMusic(const ClientMusicType type)
    {
        return type == MUSIC_TYPE_MUSIC_IMMEDIATE || type == MUSIC_TYPE_MUSIC_TITLE;
    }
}

void SoundManager::onSoundTrigger(const uint8_t type, const uint16_t id)
{
    switch (type) {
        case 0:
            setAmbienceStream(id);
            break;
        case 1:
            setMusicTemplate(id);
            break;
        case 2:
            playNumericSound(id, CHAT_SOUND_NONE);
            break;
        default:
            break;
    }
}

void SoundManager::resetSoundTriggers()
{
    stopAmbienceStream(0);
    m_ambienceStream.id = 0;
    stopMusic(0);
    m_music = {};
    m_pendingMapSounds.clear();
    m_pendingClientSounds.clear();
    m_delayedMapSounds.clear();
}

void SoundManager::updateSoundTriggers()
{
    updateAmbienceStream();
    updateMusic();
}

// ---------------------------------------------------------------- ambience

void SoundManager::setAmbienceStream(const uint16_t id)
{
    if (m_ambienceStream.id == id)
        return;

    stopAmbienceStream(AMBIENCE_STREAM_FADE);
    m_ambienceStream.id = m_clientAmbientEffects.contains(id) ? id : 0;
    startAmbienceStream();
}

void SoundManager::stopAmbienceStream(const float fadeTime)
{
    if (m_ambienceStream.source) {
        if (fadeTime > 0)
            m_ambienceStream.source->setFading(SoundSource::FadingOff, fadeTime);
        else
            m_ambienceStream.source->stop();
    }

    m_ambienceStream.source = nullptr;
    m_ambienceStream.effects.clear();
}

void SoundManager::startAmbienceStream()
{
    if (m_ambienceStream.id == 0 || !isAudioEnabled() || getChannel(CHANNEL_AMBIENT)->getGain() <= 0)
        return;

    const auto it = m_clientAmbientEffects.find(m_ambienceStream.id);
    if (it == m_clientAmbientEffects.end())
        return;

    const auto& ambience = it->second;
    const auto fileName = getAudioFileNameById(static_cast<int32_t>(ambience.loopedAudioFileId));
    if (fileName.empty())
        return;

    m_ambienceStream.source = playChannelSound(CHANNEL_AMBIENT, buildProtocolSoundPath(fileName), AMBIENCE_STREAM_FADE);
    if (!m_ambienceStream.source)
        return;
    m_ambienceStream.source->setLooping(true);

    // each effect comes back after its delay, 50% more or less; the first to come plays at once and the others follow
    auto& effects = m_ambienceStream.effects;
    effects.clear();
    for (const auto& [effectId, delaySeconds] : ambience.delayedSoundEffects) {
        const auto delay = delaySeconds * SECOND_MS;
        effects.push_back({ static_cast<uint16_t>(effectId), delay, static_cast<ticks_t>(randomBetween(delay / 2, delay + delay / 2)) });
    }
    if (effects.empty())
        return;

    const auto first = std::min_element(effects.begin(), effects.end(), [](const auto& a, const auto& b) { return a.playAt < b.playAt; })->playAt;
    const auto now = g_clock.millis();
    for (auto& effect : effects)
        effect.playAt += now - first;
}

void SoundManager::updateAmbienceStream()
{
    if (m_ambienceStream.id == 0)
        return;

    if (!isAudioEnabled() || getChannel(CHANNEL_AMBIENT)->getGain() <= 0) {
        stopAmbienceStream(0);
        return;
    }

    if (!m_ambienceStream.source || !m_ambienceStream.source->isPlaying()) {
        startAmbienceStream();
        return;
    }

    const auto now = g_clock.millis();
    for (auto& effect : m_ambienceStream.effects) {
        if (now < effect.playAt)
            continue;

        effect.playAt = now + std::max<uint32_t>(randomBetween(effect.delayMs / 2, effect.delayMs + effect.delayMs / 2), 100);

        // always at the ambience volume, whatever the type of the effect
        const auto* soundEffect = getClientSoundEffect(effect.effectId);
        const auto audioFileId = chooseProtocolAudioFileId(effect.effectId);
        if (!soundEffect || !audioFileId)
            continue;

        PendingNumericSound sound;
        sound.effectId = effect.effectId;
        sound.channelId = CHANNEL_AMBIENT;
        sound.audioFileId = *audioFileId;
        sound.gain = randomBetween(soundEffect->volumeMin, soundEffect->volumeMax);
        sound.pitch = randomBetween(soundEffect->pitchMin, soundEffect->pitchMax);
        if (sound.gain > 0)
            playPendingSound(sound);
    }
}

// ---------------------------------------------------------------- music

ClientMusicType SoundManager::getMusicType(const uint32_t id) const
{
    const auto it = m_clientMusic.find(id);
    return it != m_clientMusic.end() ? it->second.musicType : MUSIC_TYPE_UNKNOWN;
}

bool SoundManager::playTitleMusic()
{
    for (const auto& [id, music] : m_clientMusic) {
        if (music.musicType == MUSIC_TYPE_MUSIC_TITLE) {
            setMusicTemplate(static_cast<uint16_t>(id));
            return true;
        }
    }
    return false;
}

void SoundManager::setMusicPause(const MusicPause pause)
{
    uint32_t seconds = 0;
    if (pause == MusicPause::FirstTrack)
        seconds = randomBetween(MUSIC_FIRST_TRACK.first, MUSIC_FIRST_TRACK.second);
    else if (pause == MusicPause::BetweenTracks)
        seconds = randomBetween(MUSIC_NEXT_TRACK.first, MUSIC_NEXT_TRACK.second);

    m_music.nextAt = g_clock.millis() + seconds * SECOND_MS;
}

int SoundManager::getMusicPause() const
{
    return static_cast<int>(std::max<ticks_t>(0, m_music.nextAt - g_clock.millis()) / SECOND_MS);
}

void SoundManager::setMusicTemplate(const uint16_t id)
{
    m_music.templateId = m_clientMusic.contains(id) ? id : 0;

    const auto currentType = getMusicType(m_music.currentId);
    const bool otherTrack = m_music.currentId != 0 && m_music.currentId != m_music.templateId;
    const bool immediate = isImmediateMusic(getMusicType(m_music.templateId));

    if (immediate)
        setMusicPause(MusicPause::Immediate);
    else if (otherTrack && currentType == MUSIC_TYPE_MUSIC_TITLE)
        setMusicPause(MusicPause::FirstTrack);

    // a common track is left to end; an immediate or title one gives way, and takes the place of any other
    if (otherTrack && (immediate || isImmediateMusic(currentType)))
        stopMusic(MUSIC_FADE);
}

void SoundManager::stopMusic(const float fadeTime)
{
    if (!m_music.source)
        return;

    if (fadeTime > 0) {
        m_music.source->setFading(SoundSource::FadingOff, fadeTime); // updateMusic() sees the end
        return;
    }

    m_music.source->stop();
    m_music.source = nullptr;
    m_music.currentId = 0;
}

void SoundManager::startMusic(const uint32_t id)
{
    const auto it = m_clientMusic.find(id);
    if (it == m_clientMusic.end())
        return;

    const auto fileName = getAudioFileNameById(static_cast<int32_t>(it->second.audioFileId));
    if (fileName.empty())
        return;

    m_music.source = playChannelSound(CHANNEL_MUSIC, buildProtocolSoundPath(fileName));
    m_music.currentId = m_music.source ? id : 0;
}

void SoundManager::onMusicFinished()
{
    const auto finishedId = m_music.currentId;
    const auto finishedType = getMusicType(finishedId);
    const auto now = g_clock.millis();

    if (finishedType == MUSIC_TYPE_MUSIC)
        m_music.earliestRepetition[finishedId] = now + randomBetween(MUSIC_REPETITION.first, MUSIC_REPETITION.second) * SECOND_MS;
    else if (finishedType == MUSIC_TYPE_MUSIC_IMMEDIATE)
        m_music.earliestRepetition[finishedId] = now + randomBetween(MUSIC_REPETITION_IMMEDIATE.first, MUSIC_REPETITION_IMMEDIATE.second) * SECOND_MS;

    const auto templateType = getMusicType(m_music.templateId);
    if (isImmediateMusic(templateType))
        setMusicPause(MusicPause::Immediate);
    else if (finishedType == MUSIC_TYPE_MUSIC_TITLE)
        setMusicPause(MusicPause::FirstTrack);
    else
        setMusicPause(MusicPause::BetweenTracks);

    m_music.source = nullptr;
    m_music.currentId = 0;
}

void SoundManager::updateMusic()
{
    const auto& channel = getChannel(CHANNEL_MUSIC);
    if (!isAudioEnabled() || !channel->isEnabled() || channel->getGain() <= 0) {
        stopMusic(0);
        return;
    }

    if (m_music.source) {
        if (m_music.source->isPlaying()) {
            if (getMusicType(m_music.currentId) == MUSIC_TYPE_MUSIC_TITLE && !m_protocolSoundSettings.anthem)
                stopMusic(0);
            return;
        }
        onMusicFinished();
    }

    const auto type = getMusicType(m_music.templateId);
    if (type == MUSIC_TYPE_UNKNOWN || g_clock.millis() < m_music.nextAt)
        return;

    if (type == MUSIC_TYPE_MUSIC_TITLE) {
        if (!m_protocolSoundSettings.anthem)
            return;
    } else if (const auto it = m_music.earliestRepetition.find(m_music.templateId); it != m_music.earliestRepetition.end() && g_clock.millis() < it->second) {
        return;
    }

    startMusic(m_music.templateId);
}
