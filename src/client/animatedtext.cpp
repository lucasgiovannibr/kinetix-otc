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

#include "game.h"
#include "gameconfig.h"
#include "map.h"
#include "framework/core/eventdispatcher.h"
#include "framework/core/graphicalapplication.h"

AnimatedText::AnimatedText()
{
    m_cachedText.setFont(g_gameConfig.getAnimatedTextFont());
    m_cachedText.setAlign(Fw::AlignLeft);
}

void AnimatedText::drawText(const Point& dest, const Rect& visibleRect)
{
    // 15.40 (NumericalEffectsTemplate.qml): only the first texts of the tile, until 48 px, are shown
    if (!m_visible)
        return;

    const float scale = g_app.getAnimatedTextScale();
    const float tf = m_duration > 0 ? m_duration : g_gameConfig.getAnimatedTextDuration();
    const float t = m_animationTimer.ticksElapsed();
    const float progress = getProgress();

    const auto& textSize = m_cachedText.getTextSize();
    const float width = textSize.width() * scale;
    const float height = textSize.height() * scale;

    // a text of a tile that is not on the visible map is not drawn (the server sends texts for the whole known
    // area, 1 or 2 tiles past the visible one); confineInOuterParent only moves a text of a visible tile back in
    const Point anchor{ dest.x + static_cast<int>(24.f / scale), dest.y + static_cast<int>(8.f / scale) };
    if (!visibleRect.contains(anchor))
        return;

    // tile anchor (center of the numbers); the text offsets are in text pixels, so they follow the text scale
    Point p = dest;
    p.x += 24.f / scale + m_offset.x * scale;
    if (g_game.getFeature(Otc::GameDiagonalAnimatedText)) {
        const float tftf = tf * tf;
        p.x -= (4 * scale * t / tf) + (8 * scale * t * t / tftf);
    }

    // rises y = -round(progress * 20), as maxVerticalOffset
    p.y += 8.f / scale - static_cast<int>(progress * MAX_VERTICAL_OFFSET + 0.5f) * scale;

    // confineInOuterParent: kept inside the map rectangle
    if (width > visibleRect.width() || height > visibleRect.height())
        return;
    p.x = std::clamp<int>(p.x, visibleRect.left(), visibleRect.left() + visibleRect.width() - static_cast<int>(width));
    p.y = std::clamp<int>(p.y, visibleRect.top(), visibleRect.top() + visibleRect.height() - static_cast<int>(height));

    p.scale(scale);

    const Rect& rect{ p, textSize };
    const float t0 = tf / 1.2;

    Color color = m_color;
    if (t > t0) {
        color.setAlpha(std::max(0.f, 1 - (t - t0) / (tf - t0)));
    }

    m_cachedText.draw(rect, color);
}

float AnimatedText::getProgress() const
{
    const float tf = m_duration > 0 ? m_duration : g_gameConfig.getAnimatedTextDuration();
    if (tf <= 0)
        return 1.f;

    return std::clamp(m_animationTimer.ticksElapsed() / tf, 0.f, 1.f);
}

void AnimatedText::onAppear()
{
    m_animationTimer.restart();

    uint16_t textDuration = g_gameConfig.getAnimatedTextDuration();
    if (g_app.mustOptimize())
        textDuration /= 2;
    m_duration = textDuration;

    // schedule removal
    g_textDispatcher.scheduleEvent([self = asAnimatedText()] { g_map.removeAnimatedText(self); }, textDuration);
}
