---
tipo: referencia
status: vivo
area: arquitetura
versao: "15.40"
---

# Arquitetura, boot e threads

## Pastas

| Caminho | Conteúdo |
|---|---|
| `src/main.cpp` | ponto de entrada |
| `src/framework/` | motor |
| `src/client/` | lógica Tibia |
| `src/protobuf/` | `appearances.proto`, `sounds.proto`, `staticdata.proto` |
| `src/tools/datdump.*` | dump de `.dat` para JSON (build com `FRAMEWORK_EDITOR`) |
| `modules/` | módulos oficiais |
| `mods/` | módulos extras (bot etc.); mesmo formato |
| `data/` | imagens, fontes, estilos, idiomas, partículas, sons, things |
| `tests/` | GoogleTest |
| `tools/` | scripts auxiliares, API PHP de updater/status |
| `android/`, `browser/` | ports Android e WebAssembly |
| `vc18/` | solução Visual Studio |
| `cmake/`, `overlay-ports/` | build e ports vcpkg |
| `records/` | gravações `.cam` |

## Boot

### C++ (`src/main.cpp`)

1. `g_platform.init`
2. `g_resources.init`; opção `--user-dir=<path>` muda a pasta de configurações
3. `g_resources.discoverWorkDir("init.lua")`
4. `g_app.init` (janela, UI, gráficos, som)
5. `g_client.init` → registra bindings Lua e inicia `g_gameConfig`, `g_map`, `g_minimap`, `g_game`, `g_shaders`, `g_sprites`, `g_spriteAppearances`, `g_things`
6. `g_http.init`
7. executa `init.lua`
8. `g_app.run()` (loop principal)
9. encerramento: `deinit` / `terminate`

### Lua (`init.lua`)

1. Define `Services` (updater, status, clientAssets...) e `Servers_init` (servidores pré-configurados)
2. Configura log (`otclient.log` na pasta de trabalho)
3. Adiciona caminhos de busca: `data/`, `modules/`, `mods/` (viram a raiz `/` do sistema de arquivos virtual) e pacotes `.otpkg`
4. `g_configs.loadSettings('/config.otml')`
5. `g_modules.discoverModules()` (lê todos os `.otmod`)
6. Carrega: `corelib`, `gamelib`, `modulelib`, `startup` → `game_shaders` → `client` → `game_interface` → `client_mods`
7. Executa `otclientrc.lua`, se existir (customizações do usuário)

Se `Services.updater` estiver definido, o módulo `updater` roda antes do passo 6 (a partir de `client`).

Carregamento por prioridade: `autoLoadModules(99)` (bibliotecas), `(499)` (cliente), `(999)` (jogo), `(9999)` (mods).

## Threads

Definidas em `GraphicalApplication::run()` (`src/framework/core/graphicalapplication.cpp`).

| Thread | O que faz |
|---|---|
| **Principal** | `mainPoll()` (relógio, `g_mainDispatcher`, janela/input, texturas), `g_drawPool.draw()`, `swapBuffers` |
| **Eventos/mapa** | `poll()` → `g_dispatcher` (**Lua**, eventos agendados), som, partículas, GC; monta o que será desenhado (mapa) |
| **Pool** | monta UI, luz e foreground do mapa em paralelo; tarefas assíncronas (`g_asyncDispatcher`) |

Consequências:

- Durante o jogo, o Lua roda na thread de eventos.
- Input e resize da janela são reenviados ao `g_dispatcher`.
- Código que precisa de OpenGL vai para `g_mainDispatcher.addEvent`.
- Trabalho pesado: `g_asyncDispatcher->detach_task`, voltando com `g_dispatcher.addEvent`. Nunca chamar Lua direto de uma tarefa do pool.

### Dispatchers (`core/eventdispatcher.*`)

- `g_dispatcher`: eventos do jogo e do Lua
- `g_mainDispatcher`: thread gráfica (se já estiver nela, `addEvent` executa na hora)
- `g_textDispatcher`: textos sobre o mapa

Métodos: `addEvent`, `deferEvent` (fim do ciclo), `scheduleEvent(delay)`, `cycleEvent(intervalo)`.

## Fluxo de um dado do servidor até a tela

```
socket (net/connection) → Protocol (decrypt, checksum, zlib)
  → ProtocolGame::parseMessage → parseXxx
  → atualiza objetos (g_map, g_game, LocalPlayer, Creature...)
  → callLuaField / callGlobalField("g_game", "onXxx")
  → módulo Lua atualiza widgets
```

Caminho inverso:

```
widget/hotkey → Lua g_game.xxx() → Game::xxx → ProtocolGame::sendXxx → socket
```
