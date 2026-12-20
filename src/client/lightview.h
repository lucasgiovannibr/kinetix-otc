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

#include "framework/graphics/coordsbuffer.h"
#include "framework/luaengine/luaobject.h"
#include "staticdata.h"
#include <atomic>
#include <framework/graphics/declarations.h>

class LightView final : public LuaObject
{
public:
    LightView(const Size& size);
    ~LightView() override { m_texture = nullptr; }

    void resize(const Size& size, uint16_t tileSize);
    void draw(const Rect& dest, const Rect& src);

    void addLightSource(const Point& pos, const Light& light, float brightness = 1.f);
    // ambient: share of the world light that reaches the tile (see cloudShade and MapView::drawLights)
    void resetShade(const Point& pos, float ambient = 1.f);

    void setGlobalLight(const Light& light)
    {
        m_isDark = light.intensity < 250 || hasAttenuation();
        m_globalLightColor = Color::from8bit(light.color, light.intensity / static_cast<float>(UINT8_MAX));
    }

    // Clouds & Indoor Effect: 1 is off. The world light goes down to this value under a cloud and to its square under a
    // roof. Call it before setGlobalLight: in daylight the light map is only drawn because of it
    void setAttenuation(const float attenuation) { m_attenuation = attenuation; }
    float getAttenuation() const { return m_attenuation; }
    bool hasAttenuation() const { return m_attenuation < 1.f; }

    // share of the world light in the open air at this map coordinate (projected on the sea floor) and time
    float cloudShade(int x, int y, ticks_t now) const;

    bool isDark() const { return m_isDark; }
    bool isEnabled() const;
    void setEnabled(const bool v);
    void clear() {
        m_lightData.lights.clear();
        m_lightData.tiles.assign(m_mapSize.area(), {});
        m_lightData.ambient.assign(m_mapSize.area(), 1.f);
        m_ambientHash = 0;
    }

private:
    struct TileLight : Light
    {
        Point pos;
        float brightness{ 1.f };

        TileLight(const Point& pos, const uint8_t intensity, const uint8_t color, const float brightness) : Light(intensity, color), pos(pos), brightness(brightness) {}
    };

    struct LightData
    {
        std::vector<size_t> tiles;
        std::vector<float> ambient;
        std::vector<TileLight> lights;
    };

    void updateCoords(const Rect& dest, const Rect& src);
    void updatePixels();

    bool m_isDark{ false };
    float m_attenuation{ 1.f };
    size_t m_ambientHash{ 0 };

    Size m_mapSize;
    uint16_t m_tileSize{ 32 };
    Color m_globalLightColor{ Color::white };

    DrawPool* m_pool{ nullptr };

    Rect m_dest, m_src;
    CoordsBuffer m_coords;
    TexturePtr m_texture;
    LightData m_lightData;
    std::array<std::vector<uint8_t>, 2> m_pixels;
    std::atomic_bool m_updatePixel{ false };
};
