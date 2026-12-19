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

#include "adaptativeframecounter.h"

bool AdaptativeFrameCounter::update()
{
    const auto maxFps = m_targetFps == 0 ? m_maxFps : std::clamp<uint16_t>(m_targetFps, 1, std::max<uint16_t>(m_maxFps, m_targetFps));
    if (maxFps > 0) {
        // Each frame has a fixed deadline, one period after the previous one, so waking up a little late
        // is made up for in the next frame and the average stays on the limit.
        const ticks_t period = getMaxPeriod(maxFps);
        const ticks_t now = stdext::micros();
        if (m_nextFrame > now + period || now > m_nextFrame + period)
            m_nextFrame = now; // limit changed, or the frame took too long to be made up for

        if (m_nextFrame > now)
            stdext::precisesleep(m_nextFrame - now);

        m_nextFrame += period;
    }

    ++m_fpsCount;

    if (m_fps == m_fpsCount)
        return false;

    const uint32_t tickCount = stdext::millis();
    if (tickCount - m_interval <= 1000)
        return false;

    m_fps = m_fpsCount;
    m_exactFps = m_fpsCount * 1000.f / (tickCount - m_interval);
    m_fpsCount = 0;
    m_interval = tickCount;

    return true;
}
