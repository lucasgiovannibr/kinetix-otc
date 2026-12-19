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

#include "application.h"

#include <framework/core/inputevent.h>
#include <framework/graphics/declarations.h>

#include "adaptativeframecounter.h"

class ApplicationDrawEvents
{
protected:
    virtual void preLoad() = 0;
    virtual void draw(DrawPoolType type) = 0;

    virtual bool canDraw(DrawPoolType type) const = 0;
    virtual bool isLoadingAsyncTexture() = 0;
    virtual bool isUsingProtobuf() = 0;
    virtual void onLoadingAsyncTextureChanged(bool loadingAsync) = 0;
    virtual void doMapScreenshot(std::string fileName) = 0;

    friend class GraphicalApplication;
};

class GraphicalApplicationContext : public ApplicationContext
{
public:
    GraphicalApplicationContext(const uint8_t spriteSize, ApplicationDrawEventsPtr drawEvents) :
        ApplicationContext(),
        m_spriteSize(spriteSize),
        m_drawEvents(std::move(drawEvents))
    {
    }

    void setSpriteSize(const uint8_t size) { m_spriteSize = size; }
    uint8_t getSpriteSize() { return m_spriteSize; }

    void setDrawEvents(ApplicationDrawEventsPtr drawEvents) { m_drawEvents = drawEvents; }
    ApplicationDrawEventsPtr getDrawEvents() { return m_drawEvents; }

protected:
    uint8_t m_spriteSize;
    ApplicationDrawEventsPtr m_drawEvents;
};

class GraphicalApplication final : public Application
{
public:
    void init(std::vector<std::string>& args, ApplicationContext* context) override;
    void deinit() override;
    void terminate() override;
    void run() override;
    void poll() override;
    void mainPoll();
    void close() override;

    void setMaxFps(const uint16_t maxFps) { m_graphicFrameCounter.setMaxFps(maxFps); }
    void setTargetFps(const uint16_t targetFps) { m_graphicFrameCounter.setTargetFps(targetFps); }

    uint16_t getFps() { return m_graphicFrameCounter.getFps(); }
    uint16_t getGraphicsFps() { return m_graphicFrameCounter.getFps(); }
    uint16_t getProcessingFps() { return m_mapProcessFrameCounter.getFps(); }
    uint16_t getMaxFps() { return m_graphicFrameCounter.getMaxFps(); }
    uint16_t getTargetFps() { return m_graphicFrameCounter.getTargetFps(); }

    void resetTargetFps() { m_graphicFrameCounter.resetTargetFps(); }

    bool isOnInputEvent() { return m_onInputEvent; }
    bool mustOptimize() {
#ifdef NDEBUG
        // a limit below 60 chosen by the player is not a slow computer: 10% of slack for the counter
        const uint32_t maxFps = getMaxFps();
        return m_optimize && maxFps > 0 && getFps() < std::min<uint32_t>(58u, maxFps * 9 / 10);
#else
        return false;
#endif
    }
    bool isForcedEffectOptimization() { return m_forceEffectOptimization; }

    void optimize(const bool optimize) { m_optimize = optimize; }

    void forceEffectOptimization(const bool optimize) { m_forceEffectOptimization = optimize; }
    void setDrawEffectOnTop(const bool draw) { m_drawEffectOnTop = draw; }
    bool isDrawingEffectsOnTop() { return m_drawEffectOnTop || mustOptimize(); }

    void setDrawTexts(const bool v) { m_drawText = v; }
    bool isDrawingTexts() { return m_drawText; }

    float getHUDScale() const;
    void setHUDScale(float v);

    float getCreatureInformationScale() const { return m_creatureInformationScale; }
    void setCreatureInformationScale(const float v) { m_creatureInformationScale = v; }

    float getAnimatedTextScale() const { return m_animatedTextScale; }
    void setAnimatedTextScale(const float v) { m_animatedTextScale = v; }

    float getStaticTextScale() const { return m_staticTextScale; }
    void setStaticTextScale(const float v) { m_staticTextScale = v; }

    bool isLoadingAsyncTexture();
    void setLoadingAsyncTexture(bool v);

    bool isScaled();

    bool isEncrypted() {
#if ENABLE_ENCRYPTION == 1
        return true;
#else
        return false;
#endif
    }
    void setDrawEvents(const ApplicationDrawEventsPtr& drawEvents) { m_drawEvents = drawEvents; }
    void doScreenshot(std::string file);
    void doMapScreenshot(std::string file);

    // Capturas de tela (TScreenshotManager do client.exe 15.40). A area vem em coordenadas da UI (getRect de um
    // widget); area vazia = tela inteira. Os quadros sao lidos na thread principal e gravados em segundo plano.
    void doScreenshotArea(const std::string& file, const Rect& area);
    // Backlog da opcao "Keep Backlog of the Screenshots of the Last 5 Seconds": o Lua chama a cada segundo e o
    // motor guarda os ultimos SCREENSHOT_BACKLOG_SIZE quadros.
    void captureScreenshotBacklog(const Rect& area);
    void clearScreenshotBacklog();
    // Grava os quadros do backlog e a captura atual (por ultimo) como <baseFile>_1.png ... <baseFile>_N.png, como o
    // oficial ("_%1" no nome quando ha mais de uma imagem). Sem backlog, grava so <baseFile>.png.
    void saveScreenshotWithBacklog(const std::string& baseFile, const Rect& area);
#ifdef __EMSCRIPTEN__
    void mainLoop();
#endif

protected:
    void resize(const Size& size);
    void inputEvent(const InputEvent& event);

private:
    struct ScreenshotFrame
    {
        Size size;
        std::vector<uint8_t> pixels;
    };
    static constexpr size_t SCREENSHOT_BACKLOG_SIZE = 5;
    // so na thread principal (g_mainDispatcher)
    static std::shared_ptr<ScreenshotFrame> readScreenshotFrame(const Rect& area);
    static void saveScreenshotFrame(const std::shared_ptr<ScreenshotFrame>& frame, const std::string& file);
    std::deque<std::shared_ptr<ScreenshotFrame>> m_screenshotBacklog;

    bool canDrawMap() const;
    bool m_onInputEvent{ false };
    bool m_optimize{ true };
    bool m_forceEffectOptimization{ true };
    bool m_drawEffectOnTop{ false };
    bool m_drawText{ true };
    bool m_loadingAsyncTexture{ false };

    float m_creatureInformationScale{ DEFAULT_DISPLAY_DENSITY };
    float m_animatedTextScale{ DEFAULT_DISPLAY_DENSITY };
    float m_staticTextScale{ DEFAULT_DISPLAY_DENSITY };

    AdaptativeFrameCounter m_mapProcessFrameCounter;
    AdaptativeFrameCounter m_graphicFrameCounter;

    ApplicationDrawEventsPtr m_drawEvents;
};

extern GraphicalApplication g_app;
