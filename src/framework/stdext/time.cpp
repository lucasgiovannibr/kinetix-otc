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

#include "time.h"

#ifndef USE_PRECOMPILED_HEADERS
#include <chrono>
#include <ctime>
#include <thread>
#endif

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#ifndef CREATE_WAITABLE_TIMER_HIGH_RESOLUTION
#define CREATE_WAITABLE_TIMER_HIGH_RESOLUTION 0x00000002
#endif

namespace
{
    struct HighResolutionTimer
    {
        // null before Windows 10 1803, where the normal sleep is used
        HANDLE handle = CreateWaitableTimerExW(nullptr, nullptr, CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS);
        ~HighResolutionTimer() { if (handle) CloseHandle(handle); }
    };
}
#endif

namespace stdext
{
    const static auto startup_time = std::chrono::high_resolution_clock::now();

    ticks_t time() { return std::time(nullptr); }

    ticks_t millis()
    {
        return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::high_resolution_clock::now() - startup_time).count();
    }
    ticks_t micros()
    {
        return std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::high_resolution_clock::now() - startup_time).count();
    }

    void microsleep(const size_t us) { std::this_thread::sleep_for(std::chrono::microseconds(us)); }

    void precisesleep(const size_t us)
    {
#ifdef _WIN32
        thread_local const HighResolutionTimer timer;
        if (timer.handle) {
            LARGE_INTEGER dueTime;
            dueTime.QuadPart = -static_cast<LONGLONG>(us) * 10; // relative, in units of 100 ns
            if (SetWaitableTimer(timer.handle, &dueTime, 0, nullptr, nullptr, FALSE)
                && WaitForSingleObject(timer.handle, INFINITE) == WAIT_OBJECT_0)
                return;
        }
#endif
        microsleep(us);
    }

    void millisleep(const size_t ms) { std::this_thread::sleep_for(std::chrono::milliseconds(ms)); }
}
