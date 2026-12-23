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

#include <framework/global.h>

class Mouse
{
public:
    void init();
    void terminate();

    void loadCursors(const std::string& filename);
    void addCursor(const std::string& name, const std::string& file, const Point& hotSpot);
    bool pushCursor(const std::string& name);
    void popCursor(const std::string& name);
    bool isCursorChanged();
    bool isPressed(Fw::MouseButton mouseButton);
    int getCursorId(const std::string& name);
    
    // official "Show Big Mouse Cursor": the same images and hot spots, two times larger
    void setBigCursor(bool big);
    bool isBigCursor() const { return m_bigCursor; }

    void setUseNativeCursor(bool useNative) { m_useNativeCursor = useNative; }
    bool isUsingNativeCursor() const { return m_useNativeCursor; }

private:
    struct CursorSource
    {
        std::string file;
        Point hotSpot;
        int bigId{ -1 };
    };

    void checkStackSize();
    // the stack and m_cursors hold the ids of the normal size; this is the one to show now
    int visibleCursorId(int cursorId) const;
    void loadBigCursor(CursorSource& source);

    stdext::map<std::string, int> m_cursors;
    std::unordered_map<int, CursorSource> m_cursorSources;
    std::deque<int> m_cursorStack;
    bool m_bigCursor{ false };
    bool m_useNativeCursor{ false };
};

extern Mouse g_mouse;
