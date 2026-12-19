---
tipo: referencia
status: vivo
area: motor
versao: "15.40"
---

# Framework C++ (`src/framework/`)

Motor independente do Tibia. Singletons globais com prefixo `g_`, a maioria exposta ao Lua em `framework/luafunctions.cpp`.

## Mapa de pastas

| Pasta | Responsabilidade | Principais arquivos |
|---|---|---|
| `core/` | aplicação, loop, eventos, módulos, arquivos, config, log, tempo | `graphicalapplication`, `eventdispatcher`, `modulemanager`, `module`, `resourcemanager`, `filestream`, `binarytree`, `logger`, `garbagecollection` |
| `luaengine/` | VM Lua/LuaJIT e ponte com C++ | `luainterface`, `luabinder.h`, `luavaluecasts`, `luaobject` |
| `ui/` | widgets, layouts, estilos | `uiwidget*`, `uimanager`, `uitextedit`, `uilayout*`, `uitranslator` |
| `html/` | parser HTML/CSS que gera widgets | `htmlmanager`, `htmlparser`, `cssparser`, `queryselector` |
| `otml/` | formato OTML (`.otui`, `.otmod`, `.otfont`) | `otmlparser`, `otmlnode`, `otmldocument` |
| `graphics/` | OpenGL, texturas, fontes, shaders, partículas | `drawpool`, `drawpoolmanager`, `painter`, `textureatlas`, `texturemanager`, `bitmapfont`, `ttfloader`, `framebuffer` |
| `net/` | TCP, protocolo base, HTTP, WebSocket | `protocol`, `connection`, `inputmessage`, `outputmessage`, `protocolhttp`, `httplogin`, `webconnection`, `packet_recorder`, `packet_player`, `server` |
| `proxy/` | proxy multi-rota | `proxy`, `proxy_client` |
| `sound/` | OpenAL, OGG, efeitos, sons do protocolo e de ambiente | `soundmanager*`, `soundchannel`, `soundeffect` |
| `platform/` | janela, input, SO, crash handler | `win32window`, `x11window`, `cocoawindow`, `androidwindow`, `browserwindow` |
| `input/` | cursor do mouse | `mouse` |
| `discord/` | Rich Presence | `discord` |
| `stdext/`, `util/` | utilitários, `Point`, `Rect`, `Size`, `Color`, `Matrix`, criptografia, thread pool, estatísticas | |

## Renderização

O desenho não é imediato. Cada camada acumula operações em um `DrawPool`, e a thread principal executa tudo.

`DrawPoolType` (`graphics/declarations.h`): `MAP`, `CREATURE_INFORMATION`, `LIGHT`, `FOREGROUND_MAP`, `FOREGROUND` (UI).

- Um pool só é repintado quando o hash do conteúdo muda ou há animação (`DrawHashController`, `canRepaint`).
- `TextureAtlas` agrupa texturas para reduzir draw calls; tamanhos em `config.ini`.
- Buffers temporários (`bindFrameBuffer`/`releaseFrameBuffer`): o primeiro nível do `FOREGROUND` usa filtro suave. `UIItem` pede filtro sem suavização (`nearest`) quando o item é ampliado por um fator inteiro (2x, 3x), para o pixel art ficar nítido. A cor de `bindFrameBuffer(size, cor)` tinge só o desenho de volta daquele buffer (guardada por nível em `m_framebufferColors`); não muda o estado de quem desenha depois.
- `g_stats` / `AutoStat` medem o custo de cada etapa (tela em `client_debug_info`, que não carrega para o jogador: carregar pelo terminal com `g_modules.ensureModuleLoaded('client_debug_info')`). Descrição que precisa ser montada (`fmt::format`, soma de textos) vai numa função que devolve `std::string` (`AutoStat s(STATS_X, [&] { return ...; })`): ela só roda com as estatísticas ligadas (Fase 5 da auditoria, 16-10).

Ao desenhar algo novo em C++, use `g_drawPool` (não chame OpenGL direto).

Capturas de tela (`GraphicalApplication`): `doScreenshotArea(arquivo, area)` lê a tela já desenhada com `glReadPixels`
na thread principal, recortando a `area` em coordenadas da UI (multiplicada pela densidade da tela; área vazia = tela
inteira), e grava o PNG em segundo plano. `doScreenshot` é a tela inteira e `doMapScreenshot` recorta o retângulo do
`UIMap`. O backlog (`captureScreenshotBacklog`, `saveScreenshotWithBacklog`, `clearScreenshotBacklog`) guarda até 5
quadros em memória. Uso no Lua: `modules/game_notifications/controllers/screenshot.lua`.

## Som (`framework/sound`)

Regras do oficial e motivos: [som/analise.md](../funcionalidades/som/analise.md).

- Ganho de uma fonte = ganho próprio (`setGain`, muda com distância e fade) × ganho do canal (`setChannelGain`, opção ×
  volume geral). `SoundChannel::setGain` alcança tudo o que já toca naquele canal, sem perder o ganho próprio.
- Sons numéricos (efeitos do banco) passam por um filtro só: `isNumericTypeEnabled` (caixas) e `getNumericTypeChannel`
  (volume), pelo tipo do som e pela origem. Vale para o `0x83`, o `0x85` e os sons do próprio cliente
  (`playNumericSound`).
- Os sons pedidos num quadro são juntados e tocam no começo do `poll()`: o mesmo efeito toca uma vez, no volume mais
  alto.
- `soundmanager_triggers.cpp`: ambiente e música do lugar (`0x85`) e o hino. `soundmanager_itemambience.cpp`: ambiente
  dos objetos do mapa.
- Botões: `setClickSound(2774)` toca ao apertar e já liga o 2775 ao soltar. `display-sound` toca quando a janela aparece.
- Para ver o que está tocando: módulo `game_soundDebug` (`g_sounds.getDebugSnapshot()`), que não carrega para o jogador: carregar pelo terminal com `g_modules.ensureModuleLoaded('game_soundDebug')`.

## Recursos e arquivos (`g_resources`)

Sistema virtual sobre PhysFS. `/data`, `/modules` e `/mods` são montados na raiz, então `/game_console/console` e `/images/...` funcionam. A escrita vai para a pasta do usuário (`setupUserWriteDir`). Também faz checksum, SHA-256, extração de zip/rar e criptografia de assets.

## Compilação condicional

- Macros: `FRAMEWORK_GRAPHICS`, `FRAMEWORK_SOUND`, `FRAMEWORK_NET`, `FRAMEWORK_XML`, `FRAMEWORK_PROTOBUF`, `FRAMEWORK_EDITOR` (desligada por padrão), `FRAMEWORK_HAVE_LIBARCHIVE`.
- `framework/config.h`: criptografia (`ENABLE_ENCRYPTION`, desligada), Discord RPC (desligado).

## Dependências (`vcpkg.json`)

asio, physfs, luajit, openal-soft, libogg, libvorbis, libpng (apng), freetype, protobuf, nlohmann-json, openssl, zlib, liblzma, libarchive, cpp-httplib, ixwebsocket, parallel-hashmap, fmt, spdlog, pugixml, bshoshany-thread-pool, glew, angle.
