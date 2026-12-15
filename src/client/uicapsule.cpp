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

#include "uicapsule.h"

#include <framework/graphics/drawpoolmanager.h>
#include <framework/graphics/image.h>
#include <framework/graphics/texture.h>

namespace
{
    TexturePtr createCircle(const int diameter)
    {
        const auto& image = std::make_shared<Image>(Size(diameter, diameter));
        const float radius = diameter / 2.f;
        for (int y = 0; y < diameter; ++y) {
            for (int x = 0; x < diameter; ++x) {
                const float distance = std::hypot(x + .5f - radius, y + .5f - radius);
                image->setPixel(x, y, Color(1.f, 1.f, 1.f, std::clamp(radius - distance + .5f, 0.f, 1.f)));
            }
        }
        image->setTransparentPixel(true);
        return std::make_shared<Texture>(image);
    }
}

void UICapsule::drawSelf(const DrawPoolType drawPane)
{
    const int width = m_rect.width();
    const int height = m_rect.height();
    if (drawPane != DrawPoolType::FOREGROUND || width < 2 || height < width)
        return;

    if (!m_circle || m_circle->getWidth() != width)
        m_circle = createCircle(width);

    const int cap = width / 2;
    g_drawPool.addTexturedRect(Rect(m_rect.topLeft(), Size(width, cap)), m_circle, Rect(0, 0, width, cap), m_backgroundColor);
    if (height > cap * 2)
        g_drawPool.addFilledRect(Rect(m_rect.x(), m_rect.y() + cap, width, height - cap * 2), m_backgroundColor);
    g_drawPool.addTexturedRect(Rect(m_rect.x(), m_rect.y() + height - cap, width, cap), m_circle, Rect(0, width - cap, width, cap), m_backgroundColor);
}
