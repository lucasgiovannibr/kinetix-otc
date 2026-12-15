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

#include <framework/ui/uiwidget.h>

// Progress bars bent into a quarter of a circle (ArcProgressBar.qml): one or two bars side by side, the first one outside,
// with optional divisions and the serene circle. Drawn by code into a texture that is only redone when something changes.
// The size of the widget comes from the length and the thickness of the arc.
// @bindclass
class UIArcProgressBar final : public UIWidget
{
public:
    void drawSelf(DrawPoolType drawPane) override;

    // left, right, top or bottom: where the arc is around the character
    void setArcSide(const std::string& side);
    void setArcSize(int length, float thickness);
    void setBarCount(int count);
    // bars are counted from 1; rate goes from 0 to 1
    void setBar(int bar, float rate, const Color& color);
    // the bar with the 5 divisions; 0 for none
    void setDividedBar(int bar);
    void setSerene(bool visible, bool active);

protected:
    void onStyleApply(std::string_view styleName, const OTMLNodePtr& styleNode) override;

private:
    struct Bar
    {
        float rate{ 0.f };
        Color color{ Color::white };
        bool operator==(const Bar&) const = default;
    };

    template<typename T>
    void change(T& field, const T& value);

    float getOuterRadius() const;
    void updateArcSize();
    void rebuildTexture();

    Fw::AnchorEdge m_side{ Fw::AnchorLeft };
    int m_length{ 60 };
    float m_thickness{ 10.f };
    std::vector<Bar> m_bars{ 1 };
    int m_dividedBar{ 0 };
    bool m_sereneVisible{ false };
    bool m_sereneActive{ false };

    TexturePtr m_texture;
};
