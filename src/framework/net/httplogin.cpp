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

#ifndef CPPHTTPLIB_OPENSSL_SUPPORT
#    define CPPHTTPLIB_OPENSSL_SUPPORT
#endif
#ifdef __APPLE__
#    undef CPPHTTPLIB_USE_NON_BLOCKING_GETADDRINFO
#    define CPPHTTPLIB_DISABLE_MACOSX_AUTOMATIC_ROOT_CERTIFICATES
#endif
#include <httplib.h>

#include "httplogin.h"
#include <framework/core/asyncdispatcher.h>
#include <framework/core/eventdispatcher.h>
#include <framework/core/logger.h>
#include <framework/core/resourcemanager.h>
#include <nlohmann/json.hpp>
#include <cctype>
#include <climits>
#include <cstdlib>
#include <filesystem>
#include <spdlog/spdlog.h>

#ifdef __EMSCRIPTEN__
#include <emscripten/fetch.h>
#endif

using json = nlohmann::json;

namespace {
    constexpr std::string_view s_redacted = "***";

#ifndef __EMSCRIPTEN__
    // Absolute path of the CA list used to verify the HTTPS login server. Looks next to the work dir and the binary
    // (the process may start in another directory); when the file only lives inside the packed data (Android APK),
    // copies it to the write dir. Returns an empty string, with a warning, when it is not found.
    std::string findCaCertPath()
    {
        static const std::string fileName = "cacert.pem";
        std::vector<std::filesystem::path> candidates;
        if (const auto workDir = g_resources.getWorkDir(); !workDir.empty())
            candidates.emplace_back(std::filesystem::path(workDir) / fileName);
        if (const auto binary = g_resources.getBinaryPath(); !binary.empty())
            candidates.emplace_back(std::filesystem::path(binary).parent_path() / fileName);
        candidates.emplace_back(std::filesystem::current_path() / fileName);

        std::error_code ec;
        for (const auto& candidate : candidates) {
            if (std::filesystem::is_regular_file(candidate, ec))
                return candidate.string();
        }

        try {
            if (g_resources.fileExists("/" + fileName)) {
                const auto contents = g_resources.readFileContents("/" + fileName);
                const auto writeDir = g_resources.getWriteDir();
                if (!contents.empty() && !writeDir.empty()) {
                    const auto target = std::filesystem::path(writeDir) / fileName;
                    if (std::filesystem::is_regular_file(target, ec) || g_resources.writeFileContents("/" + fileName, contents))
                        return target.string();
                }
            }
        } catch (const std::exception& e) {
            g_logger.warning("cacert.pem could not be extracted: {}", e.what());
        }

        g_logger.warning("cacert.pem not found, HTTPS login cannot verify the server");
        return {};
    }
#endif
    constexpr std::size_t s_maxSanitizedBodySize = 2048;

    std::string toLowerCopy(const std::string_view value)
    {
        std::string out;
        out.reserve(value.size());
        for (const auto c : value) {
            out.push_back(static_cast<char>(std::tolower(static_cast<unsigned char>(c))));
        }
        return out;
    }

    std::string redactTokenLikeValue(const std::string& value)
    {
        if (value.empty() || value.size() <= 8) {
            return std::string{ s_redacted };
        }
        return value.substr(0, 4) + "..." + value.substr(value.size() - 4);
    }

    bool isSensitiveRequestField(const std::string_view key)
    {
        const auto lowered = toLowerCopy(key);
        return lowered.find("password") != std::string::npos
            || lowered.find("token") != std::string::npos
            || lowered.find("code") != std::string::npos
            || lowered.find("session") != std::string::npos;
    }

    bool isSensitiveResponseField(const std::string_view key)
    {
        const auto lowered = toLowerCopy(key);
        return lowered.find("token") != std::string::npos
            || lowered.find("session") != std::string::npos
            || lowered.find("cookie") != std::string::npos;
    }

    bool isSensitiveHeaderKey(const std::string_view key)
    {
        const auto lowered = toLowerCopy(key);
        return lowered == "authorization"
            || lowered == "proxy-authorization"
            || lowered == "cookie"
            || lowered == "set-cookie"
            || lowered == "x-auth-token";
    }

    std::string sanitizeHeaderValue(const std::string_view key, const std::string_view value)
    {
        if (isSensitiveHeaderKey(key)) {
            return std::string{ s_redacted };
        }
        return std::string{ value };
    }

    void sanitizeJson(json& value, const bool requestBody)
    {
        if (value.is_object()) {
            for (auto it = value.begin(); it != value.end(); ++it) {
                const bool sensitiveField = requestBody ? isSensitiveRequestField(it.key()) : isSensitiveResponseField(it.key());
                if (sensitiveField) {
                    if (!requestBody && it.value().is_string()) {
                        it.value() = redactTokenLikeValue(it.value().get<std::string>());
                    } else {
                        it.value() = std::string{ s_redacted };
                    }
                    continue;
                }
                sanitizeJson(it.value(), requestBody);
            }
            return;
        }

        if (value.is_array()) {
            for (auto& item : value) {
                sanitizeJson(item, requestBody);
            }
        }
    }

    std::string sanitizeHttpBody(const std::string& body, const bool requestBody)
    {
        const auto truncateBodyForLog = [](const std::string& rawBody) {
            if (rawBody.size() <= s_maxSanitizedBodySize) {
                return rawBody;
            }
            return rawBody.substr(0, s_maxSanitizedBodySize) + "...";
        };

        if (body.empty()) {
            return {};
        }

        try {
            auto parsed = json::parse(body);
            sanitizeJson(parsed, requestBody);
            return parsed.dump();
        } catch (...) {
            return fmt::format("[unparsed-body] {}", truncateBodyForLog(body));
        }
    }

    // "errorCode" of the login answer as an int; a text holding a number is accepted, anything else gives fallback.
    int readErrorCode(const json& body, const int fallback)
    {
        if (!body.is_object()) {
            return fallback;
        }
        const auto it = body.find("errorCode");
        if (it == body.end()) {
            return fallback;
        }
        if (it->is_number_integer()) {
            return it->get<int>();
        }
        if (it->is_number_float()) {
            const auto value = it->get<double>();
            return value >= INT_MIN && value <= INT_MAX ? static_cast<int>(value) : fallback;
        }
        if (it->is_string()) {
            const auto& text = it->get_ref<const std::string&>();
            char* end = nullptr;
            const long value = std::strtol(text.c_str(), &end, 10);
            return end != text.c_str() && value >= INT_MIN && value <= INT_MAX ? static_cast<int>(value) : fallback;
        }
        return fallback;
    }

    // Body of the web login: the keys built by Lua (EnterGame.buildLoginFields: stayloggedin, token, emailcode,
    // deviceverificationcode, trusteddevicetoken, clienttype, clientversion, operatingsystem, assetversion and the
    // login confirmation keys; 15.40, client.exe) plus email, password and type, which always win.
    json buildLoginBody(const std::string& email, const std::string& password, const std::string& fields)
    {
        json body = json::object();
        if (!fields.empty()) {
            try {
                auto parsed = json::parse(fields);
                if (parsed.is_object())
                    body = std::move(parsed);
            } catch (...) {
                g_logger.warning("Login request fields are not a JSON object; sending only email and password");
            }
        }
        body["email"] = email;
        body["password"] = password;
        body["type"] = "login";
        return body;
    }
}

LoginHttp::LoginHttp() {
    this->characters.clear();
    this->worlds.clear();
    this->session.clear();
    this->errorMessage.clear();
    this->errorBody.clear();
    this->cancelled.store(false);
}

void LoginHttp::cancel() {
    cancelled.store(true);
}

void LoginHttp::Logger(const auto& req, const auto& res) {
    if (!spdlog::should_log(spdlog::level::debug)) {
        return;
    }

    const auto sanitizedRequestBody = sanitizeHttpBody(req.body, true);
    const auto sanitizedResponseBody = sanitizeHttpBody(res.body, false);

    g_logger.debug("======= HTTP LOG =======");
    g_logger.debug("-- REQUEST --");
    g_logger.debug("{}", req.method);
    g_logger.debug("{}", req.path);
    g_logger.debug("{}", sanitizedRequestBody);

    for (auto itr = req.headers.begin(); itr != req.headers.end(); ++itr) {
        g_logger.debug("{}\t{}", itr->first, sanitizeHeaderValue(itr->first, itr->second));
    }
    g_logger.debug("-- RESPONSE --");
    g_logger.debug("{}", res.version);
    g_logger.debug("{}", res.status);
    g_logger.debug("{}", res.reason);
    g_logger.debug("{}", sanitizedResponseBody);
    g_logger.debug("{}", res.location);

    for (auto itr = res.headers.begin(); itr != res.headers.end(); ++itr) {
        g_logger.debug("{}\t{}", itr->first, sanitizeHeaderValue(itr->first, itr->second));
    }

    g_logger.debug("=========");
}

void LoginHttp::startHttpLogin(const std::string& host, const std::string& path,
                               const uint16_t port, const std::string& email,
                               const std::string& password) {
    httplib::SSLClient cli(host, port);

    cli.set_logger(
        [this](const auto& req, const auto& res) { LoginHttp::Logger(req, res); });

    const auto body = json{ {"email", email}, {"password", password}, {"stayloggedin", true}, {"type", "login"} };
    const httplib::Headers headers = { {"User-Agent", "Mozilla/5.0"} };

    if (auto res = cli.Post(path, headers, body.dump(1), "application/json")) {
        if (res->status == 200) {
            g_logger.debug("{}", sanitizeHttpBody(res->body, false));
        }
    } else {
        const auto err = res.error();
        g_logger.warning("HTTP error: {}", to_string(err));
    }
}

std::string LoginHttp::getCharacterList() { return this->characters; }

std::string LoginHttp::getWorldList() { return this->worlds; }

std::string LoginHttp::getSession() { return this->session; }

void LoginHttp::httpLogin(const std::string& host, const std::string& path,
                          uint16_t port, const std::string& email,
                          const std::string& password, int request_id, bool httpLogin, const std::string& fields) {
    // The tasks hold a shared_ptr: Lua may drop its reference before the answer arrives.
    const auto self = static_self_cast<LoginHttp>();
#ifndef __EMSCRIPTEN__
    self->errorMessage.clear();
    self->errorBody.clear();
    g_asyncDispatcher->detach_task(
        [self, host, path, port, email, password, fields, request_id, httpLogin] {
        if (self->cancelled.load()) return;
        // An exception that leaves a pool task terminates the client (the worker runs it without try).
        try {
            // 15.40 (client.exe) logs in over HTTPS only; plain HTTP only when asked, never as a fallback
            // that would resend the password in the clear.
            const HttpResponse result = httpLogin
                ? self->loginHttpJson(host, path, port, email, password, fields)
                : self->loginHttpsJson(host, path, port, email, password, fields);

            if (result && result.status == Success && self->parseJsonResponse(result.body)) {
                g_dispatcher.addEvent([self, request_id] {
                    if (self->cancelled.load()) return;
                    g_lua.callGlobalField("EnterGame", "loginSuccess", request_id,
                    self->getSession(), self->getWorldList(),
                    self->getCharacterList());
                });
                return;
            }

            int status = 0;
            std::string msg;
            if (result) {
                status = result.status;
                if (!self->errorMessage.empty()) {
                    msg = self->errorMessage;
                }
                try {
                    const auto body = json::parse(result.body);
                    if (msg.empty()) {
                        const auto it = body.find("errorMessage");
                        if (it != body.end() && it->is_string()) {
                            msg = it->get<std::string>();
                        }
                    }
                    status = readErrorCode(body, status);
                } catch (...) {
                }
                if (msg.empty()) {
                    if (status != Success) {
                        msg = "HTTP " + std::to_string(status);
                        if (!result.reason.empty()) {
                            msg += " - " + result.reason;
                        } else {
                            msg += " - Unknown status";
                        }
                    } else {
                        msg = "Invalid response received from server (expected JSON).";
                    }
                }
            } else {
                status = -1;
                msg = self->errorMessage.empty() ? "Failed to connect to login server." : self->errorMessage;
            }

            // the whole error answer (haspendingcode, showresendbutton, emailcoderequestsuccessful...) for the dialogs
            const std::string errorBody = self->errorBody;
            g_dispatcher.addEvent([self, request_id, status, msg, errorBody] {
                if (self->cancelled.load()) return;
                g_lua.callGlobalField("EnterGame", "loginFailed", request_id, msg,
                status, errorBody);
            });
        } catch (const std::exception& e) {
            g_logger.warning("Login request failed: {}", e.what());
            self->postInvalidResponse(request_id);
        } catch (...) {
            g_logger.warning("Login request failed with an unknown exception");
            self->postInvalidResponse(request_id);
        }
    });
#else
    self->errorMessage.clear();
    self->errorBody.clear();
    g_asyncDispatcher->detach_task(
        [self, host, path, port, email, password, fields, request_id, httpLogin] {
        if (self->cancelled.load()) return;
        try {
            const auto doRequest = [&](bool useHttp) -> LoginHttp::HttpResponse {
                emscripten_fetch_attr_t attr;
                emscripten_fetch_attr_init(&attr);
                strcpy(attr.requestMethod, "POST");
                static const char* const headers[] = {
                    "Content-Type", "application/json; charset=utf-8",
                    0,
                };
                attr.requestHeaders = headers;
                attr.attributes = EMSCRIPTEN_FETCH_LOAD_TO_MEMORY | EMSCRIPTEN_FETCH_SYNCHRONOUS;

                const json body = buildLoginBody(email, password, fields);

                std::string bodyStr = body.dump(1);
                attr.requestData = bodyStr.data();
                attr.requestDataSize = bodyStr.length();

                const auto scheme = useHttp ? "http://" : "https://";
                std::string url = scheme + (host.length() > 0 ? host : "127.0.0.1") + ":" + std::to_string(port) + path;
                emscripten_fetch_t* fetch = emscripten_fetch(&attr, url.c_str());

                HttpResponse response;
                if (fetch) {
                    response.connected = true;
                    response.status = static_cast<int>(fetch->status);
                    response.body.assign(fetch->data, fetch->numBytes);
                    emscripten_fetch_close(fetch);
                } else {
                    response.status = -1;
                    if (self->errorMessage.empty()) {
                        self->errorMessage = "Failed to connect to login server.";
                    }
                }
                return response;
            };

            // 15.40 (client.exe) logs in over HTTPS only; no plain HTTP fallback.
            HttpResponse result = doRequest(httpLogin);

            if (self->cancelled.load()) return;
            if (result && result.status == Success && !self->parseJsonResponse(result.body)) {
                result.status = -1;
            }
            if (result && result.status == Success) {
                g_dispatcher.addEvent([self, request_id] {
                    if (self->cancelled.load()) return;
                    g_lua.callGlobalField("EnterGame", "loginSuccess", request_id,
                    self->getSession(), self->getWorldList(),
                    self->getCharacterList());
                });
            } else {
                const int status = result ? result.status : -1;
                const std::string msg = self->errorMessage.empty() ? "Unknown error" : self->errorMessage;
                const std::string errorBody = self->errorBody;

                g_dispatcher.addEvent([self, request_id, status, msg, errorBody] {
                    if (self->cancelled.load()) return;
                    g_lua.callGlobalField("EnterGame", "loginFailed", request_id, msg,
                    status, errorBody);
                });
            }
        } catch (const std::exception& e) {
            g_logger.warning("Login request failed: {}", e.what());
            self->postInvalidResponse(request_id);
        } catch (...) {
            g_logger.warning("Login request failed with an unknown exception");
            self->postInvalidResponse(request_id);
        }
    });
#endif
}

void LoginHttp::postInvalidResponse(const int request_id) {
    const auto self = static_self_cast<LoginHttp>();
    g_dispatcher.addEvent([self, request_id] {
        if (self->cancelled.load()) return;
        g_lua.callGlobalField("EnterGame", "loginFailed", request_id,
        std::string{ "Invalid response received from server (expected JSON)." }, -1, std::string{});
    });
}

// the browser sends the request with emscripten_fetch (httpLogin) and verifies the certificate by itself
#ifndef __EMSCRIPTEN__
LoginHttp::HttpResponse LoginHttp::loginHttpsJson(const std::string& host,
                                                  const std::string& path,
                                                  const uint16_t port,
                                                  const std::string& email,
                                                  const std::string& password,
                                                  const std::string& fields) {
    httplib::SSLClient client(host, port);

    client.set_logger(
        [this](const auto& req, const auto& res) { LoginHttp::Logger(req, res); });

    // Verify the server certificate and host name against the bundled CA list (absolute path: the process may
    // not run from the client folder).
    const auto caCertPath = findCaCertPath();
    if (caCertPath.empty()) {
        this->errorMessage = "Failed to connect to server (HTTPS): cacert.pem not found, the server cannot be verified.";
        return {};
    }
    client.set_ca_cert_path(caCertPath);
    client.enable_server_certificate_verification(true);
    client.enable_server_hostname_verification(true);

    const json body = buildLoginBody(email, password, fields);

    const httplib::Headers headers = { {"User-Agent", "Mozilla/5.0"} };

    httplib::Result response =
        client.Post(path, headers, body.dump(), "application/json");
    if (!response) {
        this->errorMessage = "Failed to connect to server (HTTPS). Check the address and port.";
        g_logger.warning("HTTPS error: {}", to_string(response.error()));
    } else if (response->status != Success) {
        this->errorMessage = "HTTP " + std::to_string(response->status);
        if (!response->reason.empty()) {
            this->errorMessage += " - " + response->reason;
        }
        g_logger.warning("HTTPS request returned HTTP {} {}", response->status, response->reason);
    } else {
        g_logger.debug("HTTPS status: HTTP {}", response->status);
    }

    if (!response)
        return {};

    return { true, response->status, response->reason, response->body };
}

LoginHttp::HttpResponse LoginHttp::loginHttpJson(const std::string& host,
                                                 const std::string& path,
                                                 const uint16_t port,
                                                 const std::string& email,
                                                 const std::string& password,
                                                 const std::string& fields) {
    httplib::Client client(host, port);
    client.set_logger(
        [this](const auto& req, const auto& res) { LoginHttp::Logger(req, res); });

    const httplib::Headers headers = { {"User-Agent", "Mozilla/5.0"} };
    const json body = buildLoginBody(email, password, fields);

    httplib::Result response =
        client.Post(path, headers, body.dump(), "application/json");
    if (!response) {
        this->errorMessage = "Failed to connect to server (HTTP). Check the address and port.";
        g_logger.warning("HTTP error: {}", to_string(response.error()));
    } else if (response->status != Success) {
        this->errorMessage = "HTTP " + std::to_string(response->status);
        if (!response->reason.empty()) {
            this->errorMessage += " - " + response->reason;
        }
        g_logger.warning("HTTP request returned HTTP {} {}", response->status, response->reason);
    } else {
        g_logger.debug("HTTP status: HTTP {}", response->status);
    }
    if (!response)
        return {};

    return { true, response->status, response->reason, response->body };
}

#endif

bool LoginHttp::parseJsonResponse(const std::string& body) {
    if (cancelled.load()) return false;
    json responseJson;
    try {
        if (cancelled.load()) return false;
        responseJson = json::parse(body);
    } catch (...) {
        g_logger.warning("Failed to parse json response");
        this->errorMessage = "Invalid response received from server (expected JSON).";
        return false;
    }

    // errorCode may come as a number, a text or null: reading it must never throw.
    const int errorCode = readErrorCode(responseJson, 0);
    if (errorCode != 0) {
        const auto it = responseJson.find("errorMessage");
        this->errorMessage = it != responseJson.end() && it->is_string()
            ? it->get<std::string>() : std::string{ "Authenticator token required." };
        this->errorBody = responseJson.dump();
        g_logger.debug("Error code: {}, message: {}", errorCode, this->errorMessage);
        return false;
    }

    if (!responseJson.contains("session") || !responseJson.contains("playdata")) {
        this->errorMessage = "Missing session or playdata.";
        return false;
    }

    json playdata = responseJson["playdata"];
    if (!playdata.contains("characters") || !playdata.contains("worlds")) {
        this->errorMessage = "Missing characters or worlds.";
        return false;
    }

    this->session = to_string(responseJson["session"]);
    this->characters = to_string(playdata["characters"]);
    this->worlds = to_string(playdata["worlds"]);

    return true;
}
