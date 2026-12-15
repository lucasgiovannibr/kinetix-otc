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

#include "uiarcprogressbar.h"

#include <framework/graphics/drawpoolmanager.h>
#include <framework/graphics/image.h>
#include <framework/graphics/texture.h>
#include <framework/otml/otmlnode.h>

#include <numbers>

namespace
{
    // values of ArcProgressBar.qml and HitpointsManaArcHud.qml
    constexpr float BORDER = 1.25f;
    constexpr float MARGIN = 1.f;
    constexpr float FILL_ALPHA = .75f;
    constexpr float EMPTY_ALPHA = .25f;
    constexpr float SERENE_ALPHA = .65f;
    constexpr float SERENE_OUTER_HALF = .09f; // 0.41 to 0.59 of the arc
    constexpr float SERENE_INNER_HALF = .06f; // 0.44 to 0.56
    constexpr float SQRT2 = std::numbers::sqrt2_v<float>;
    constexpr float QUARTER = std::numbers::pi_v<float> / 4.f;
    constexpr int DIVISIONS = 5;

    // how much of a pixel is inside an edge that is `distance` away from its center
    float coverage(const float distance) { return std::clamp(distance + .5f, 0.f, 1.f); }

    struct Pixel
    {
        float r{ 0.f }, g{ 0.f }, b{ 0.f }, a{ 0.f };

        void paint(const Color& color, const float alpha)
        {
            const float total = alpha + a * (1.f - alpha);
            if (alpha <= 0.f || total <= 0.f)
                return;

            const auto mix = [&](float& channel, const float value) {
                channel = (value * alpha + channel * a * (1.f - alpha)) / total;
            };
            mix(r, color.rF());
            mix(g, color.gF());
            mix(b, color.bF());
            a = total;
        }
    };

    // the neck between the arc and the serene circle
    std::vector<PointF> buildSereneNeck(const float radius, const float outerAngle, const PointF& inner, const PointF& center, const float circleRadius)
    {
        const PointF start(radius * std::cos(outerAngle), radius * std::sin(outerAngle));
        const PointF control(inner.x, inner.y - 3.f);
        const PointF end(center.x, circleRadius);

        constexpr int STEPS = 12;
        std::vector<PointF> half;
        for (int i = 0; i <= STEPS; ++i) {
            const float angle = outerAngle * i / STEPS;
            half.emplace_back(radius * std::cos(angle), radius * std::sin(angle));
        }
        for (int i = 1; i <= STEPS; ++i) {
            const float t = static_cast<float>(i) / STEPS;
            const float s = 1.f - t;
            const float toEnd = 3.f * s * t * t + t * t * t;
            half.emplace_back(s * s * s * start.x + 3.f * s * s * t * control.x + toEnd * end.x,
                              s * s * s * start.y + 3.f * s * s * t * control.y + toEnd * end.y);
        }
        for (int i = 1; i <= STEPS; ++i) {
            const float angle = QUARTER * 2.f * i / STEPS;
            half.emplace_back(center.x - circleRadius * std::sin(angle), circleRadius * std::cos(angle));
        }

        auto polygon = half;
        for (auto it = half.rbegin(); it != half.rend(); ++it)
            polygon.emplace_back(it->x, -it->y);
        return polygon;
    }

    float polygonCoverage(const std::vector<PointF>& polygon, const float u, const float v)
    {
        constexpr int SAMPLES = 4;
        int hits = 0;
        for (int sample = 0; sample < SAMPLES * SAMPLES; ++sample) {
            const float x = u + (sample % SAMPLES + .5f) / SAMPLES - .5f;
            const float y = v + (sample / SAMPLES + .5f) / SAMPLES - .5f;
            bool inside = false;
            for (size_t i = 0, j = polygon.size() - 1; i < polygon.size(); j = i++) {
                const auto& a = polygon[i];
                const auto& b = polygon[j];
                if ((a.y > y) != (b.y > y) && x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x)
                    inside = !inside;
            }
            hits += inside;
        }
        return static_cast<float>(hits) / (SAMPLES * SAMPLES);
    }
}

template<typename T>
void UIArcProgressBar::change(T& field, const T& value)
{
    if (field == value)
        return;

    field = value;
    m_texture = nullptr;
    repaint();
}

void UIArcProgressBar::setArcSide(const std::string& side)
{
    static const std::unordered_map<std::string, Fw::AnchorEdge> SIDES{
        { "left", Fw::AnchorLeft }, { "right", Fw::AnchorRight }, { "top", Fw::AnchorTop }, { "bottom", Fw::AnchorBottom }
    };

    const auto it = SIDES.find(side);
    if (it == SIDES.end()) {
        g_logger.error("UIArcProgressBar: invalid side '{}'", side);
        return;
    }

    change(m_side, it->second);
    updateArcSize();
}

void UIArcProgressBar::setArcSize(const int length, const float thickness)
{
    change(m_length, std::max<int>(length, 1));
    change(m_thickness, std::max<float>(thickness, 1.f));
    updateArcSize();
}

void UIArcProgressBar::setBarCount(const int count)
{
    auto bars = m_bars;
    bars.resize(std::clamp<int>(count, 1, 2));
    change(m_bars, bars);
    updateArcSize();
}

void UIArcProgressBar::setBar(const int bar, const float rate, const Color& color)
{
    if (bar < 1 || bar > static_cast<int>(m_bars.size()))
        return;

    change(m_bars[bar - 1], Bar{ std::clamp<float>(rate, 0.f, 1.f), color });
}

void UIArcProgressBar::setDividedBar(const int bar) { change(m_dividedBar, bar); }

void UIArcProgressBar::setSerene(const bool visible, const bool active)
{
    change(m_sereneVisible, visible);
    change(m_sereneActive, active);
}

void UIArcProgressBar::onStyleApply(const std::string_view styleName, const OTMLNodePtr& styleNode)
{
    UIWidget::onStyleApply(styleName, styleNode);

    for (const auto& node : styleNode->children()) {
        if (node->tag() == "arc-side")
            setArcSide(node->value());
    }
}

float UIArcProgressBar::getOuterRadius() const
{
    return std::max<float>(m_length / SQRT2 - BORDER - MARGIN * 2.f / SQRT2, 1.f);
}

void UIArcProgressBar::updateArcSize()
{
    const float radius = getOuterRadius();
    const int depth = std::ceil(BORDER + BORDER / 2.f / SQRT2 + 2.f * MARGIN + radius - radius / SQRT2 +
                                m_bars.size() * m_thickness / SQRT2);

    const bool vertical = m_side == Fw::AnchorLeft || m_side == Fw::AnchorRight;
    setSize(vertical ? Size(depth, m_length) : Size(m_length, depth));
}

void UIArcProgressBar::rebuildTexture()
{
    const Size size = getSize();
    const int barCount = m_bars.size();
    const float outer = getOuterRadius();
    const float inner = std::max<float>(outer - barCount * m_thickness, 0.f);
    const float center = BORDER / 2.f + outer + MARGIN; // from the outer edge of the widget

    // the fill leaves room for the border at both ends
    const auto limitOf = [](const float radius) { return QUARTER - BORDER / 4.f / radius * 2.f * QUARTER; };

    const float sereneLimit = limitOf(std::max<float>(inner, 1.f));
    const float sereneAngle = sereneLimit * 2.f * SERENE_INNER_HALF;
    const PointF sereneInner((inner - 1.f) * std::cos(sereneAngle), (inner - 1.f) * std::sin(sereneAngle));
    const float sereneRadius = sereneInner.y;
    const PointF sereneCenter(sereneInner.x - (sereneRadius - 1.f), 0.f);
    const bool drawSerene = m_sereneVisible && sereneRadius > 3.f;
    const auto& neck = drawSerene ?
        buildSereneNeck(inner, sereneLimit * 2.f * SERENE_OUTER_HALF, sereneInner, sereneCenter, sereneRadius) :
        std::vector<PointF>{};

    const auto& image = std::make_shared<Image>(size);
    for (int y = 0; y < size.height(); ++y) {
        for (int x = 0; x < size.width(); ++x) {
            // u goes from the center of the circle to the arc, v along the bar from its empty to its full end
            float u, v;
            switch (m_side) {
                case Fw::AnchorRight: u = x + .5f - (size.width() - center); v = size.height() / 2.f - (y + .5f); break;
                case Fw::AnchorTop: u = center - (y + .5f); v = x + .5f - size.width() / 2.f; break;
                case Fw::AnchorBottom: u = y + .5f - (size.height() - center); v = x + .5f - size.width() / 2.f; break;
                default: u = center - (x + .5f); v = size.height() / 2.f - (y + .5f); break;
            }

            const float radius = std::hypot(u, v);
            const float angle = std::atan2(v, u);
            Pixel pixel;

            for (int i = 0; i < barCount; ++i) {
                const float barOuter = outer - i * m_thickness;
                const float inBar = std::min<float>(coverage(barOuter - radius), coverage(radius - barOuter + m_thickness));
                if (inBar <= 0.f)
                    continue;

                const float limit = limitOf(barOuter);
                const float fill = -limit + 2.f * limit * m_bars[i].rate;
                const float total = inBar * std::min<float>(coverage((angle + limit) * radius), coverage((limit - angle) * radius));
                const float filled = m_bars[i].rate > 0.f ? coverage((fill - angle) * radius) : 0.f;
                pixel.paint(Color::black, total * (1.f - filled) * EMPTY_ALPHA);
                pixel.paint(m_bars[i].color, total * filled * FILL_ALPHA);

                if (i + 1 == m_dividedBar) {
                    for (int division = 1; division < DIVISIONS; ++division) {
                        const float line = -limit + 2.f * limit * division / DIVISIONS;
                        pixel.paint(Color::black, inBar * coverage(BORDER / 2.f - std::abs(angle - line) * radius));
                    }
                }
            }

            if (drawSerene && std::abs(v) < inner * .3f && u < inner + 1.f && u > sereneCenter.x - sereneRadius - 1.f) {
                pixel.paint(Color::black, polygonCoverage(neck, u, v) * EMPTY_ALPHA);

                const float distance = std::hypot(u - sereneCenter.x, v);
                const float circle = sereneRadius - 3.f;
                static const Color ACTIVE(0xD4, 0x38, 0xFF);
                pixel.paint(m_sereneActive ? ACTIVE : Color::black,
                            coverage(circle - distance) * (m_sereneActive ? SERENE_ALPHA : EMPTY_ALPHA));
                pixel.paint(Color::black, coverage(BORDER / 2.f - std::abs(distance - circle)));
            }

            // borders: around everything and between the bars
            float edge = std::numeric_limits<float>::max();
            if (std::abs(angle) <= QUARTER) {
                for (int i = 0; i <= barCount; ++i)
                    edge = std::min<float>(edge, std::abs(radius - (outer - i * m_thickness)));
            }
            const float along = std::clamp<float>((u + std::abs(v)) / SQRT2, inner, outer);
            edge = std::min<float>(edge, std::hypot(u - along / SQRT2, std::abs(v) - along / SQRT2));
            pixel.paint(Color::black, coverage(BORDER / 2.f - edge));

            image->setPixel(x, y, Color(pixel.r, pixel.g, pixel.b, pixel.a));
        }
    }

    image->setTransparentPixel(true);
    m_texture = std::make_shared<Texture>(image);
}

void UIArcProgressBar::drawSelf(const DrawPoolType drawPane)
{
    if (drawPane != DrawPoolType::FOREGROUND)
        return;

    if (!m_texture)
        rebuildTexture();

    g_drawPool.addTexturedRect(m_rect, m_texture);
}
