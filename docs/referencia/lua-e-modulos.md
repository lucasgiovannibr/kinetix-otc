---
tipo: referencia
status: vivo
area: lua
versao: "15.40"
---

# Lua e módulos

## Anatomia de um módulo

```
modules/game_exemplo/
├── exemplo.otmod
├── exemplo.lua
└── exemplo.otui   (ou .html + .css)
```

```
Module
  name: game_exemplo
  description: ...
  sandboxed: true
  scripts: [ exemplo ]
  dependencies: [ game_interface ]
  @onLoad: exemploController:init()
  @onUnload: exemploController:terminate()
```

Campos do `.otmod` (`core/module.cpp`): `name`, `description`, `author`, `website`, `version`, `enabled`, `autoload`, `autoload-priority` (padrão 9999), `reloadable`, `sandboxed`, `devices`, `dependencies`, `scripts` (aceita `pasta/*`), `load-later`, `@onLoad`, `@onUnload`.

**Um módulo novo só carrega se**: tiver `autoload: true`, ou estiver em `load-later` de outro (`game_interface/interface.otmod` para jogo, `client/client.otmod` para cliente, `mods/client_mods/mods.otmod` para mods), ou for dependência de um módulo carregado.

## Sandbox

Com `sandboxed: true`, os globais do módulo ficam em um ambiente próprio. De fora: `modules.game_exemplo.minhaFuncao()`.

## Controller (`modules/modulelib/controller.lua`)

Padrão recomendado: limpa eventos, teclas, timers, opcodes e UI automaticamente (em momentos diferentes, ver abaixo).

```lua
exemploController = Controller:new()

function exemploController:onInit()            -- ao carregar o módulo
    self:registerEvents(g_game, { onTextMessage = onTextMessage })
end

function exemploController:onGameStart()       -- ao entrar no jogo
    self:registerEvents(LocalPlayer, { onHealthChange = onHealthChange })
    self:cycleEvent(atualizar, 1000, 'tick')
end

function exemploController:onGameEnd() end
function exemploController:onTerminate() end
```

| Método | Uso |
|---|---|
| `setUI(nome, pai)` / `loadUI` | tela OTUI |
| `loadHtml(arquivo)` / `unloadHtml` | tela HTML |
| `findWidget('#id')`, `findWidgets` | seletor CSS |
| `registerEvents(ator, tabela)` | eventos do ator |
| `registerUIEvents` | eventos de widgets |
| `scheduleEvent`, `cycleEvent` | timers (retornar `false` encerra o ciclo) |
| `bindKeyDown/Up/Press` | teclas |
| `registerOpcode`, `registerExtendedOpcode`, `sendExtendedOpcode` | rede |
| `openModal` / `closeModal` | janelas avulsas |

Ao sair do jogo são desfeitos os eventos, timers e teclas registrados em `onGameStart` e a UI marcada para ele. **Opcodes (`registerOpcode`, `registerExtendedOpcode`) só são removidos quando o módulo é descarregado**, mesmo registrados em `onGameStart`: registre em `onInit`, senão o segundo login dá erro de opcode já registrado. O registrado em `onInit` vive até o descarregamento.

Os eventos de `registerEvents` são conectados uma vez, logo depois de `onInit` ou de `onGameStart` (este roda adiado por `addEvent`). Chamado depois disso, o evento não é conectado. Mais armadilhas em [12-padroes-e-armadilhas](../praticas/padroes-e-armadilhas.md).

Módulos antigos usam funções soltas `init()` / `terminate()` com `connect` / `disconnect`.

## Eventos

```lua
connect(g_game, { onGameStart = fn })
disconnect(g_game, { onGameStart = fn })
connect(LocalPlayer, { onManaChange = fn })   -- vale para a classe
```

Um handler que devolve um valor verdadeiro **interrompe o sinal**: os conectados depois não são chamados. Em handlers de eventos compartilhados (como `onResourcesBalanceChange`), saia com `return` puro.

Origem em C++:

- `g_lua.callGlobalField("g_game", "onXxx", ...)`: eventos globais
- `obj->callLuaField("onXxx", ...)`: eventos do objeto

Grupos úteis:

- **g_game**: `onGameStart`, `onGameEnd`, `onTalk`, `onTextMessage`, `onOpenNpcTrade`, `onQuestLog`, `onModalDialog`, `onUse`, `onUseWith`, `onAttackingCreatureChange`, `onClientVersionChange`
- **LocalPlayer**: `onHealthChange`, `onManaChange`, `onLevelChange`, `onSkillChange`, `onStatesChange`, `onInventoryChange`
- **Creature**: `onAppear`, `onDisappear`, `onWalk`, `onHealthPercentChange`
- **Widget**: `onClick`, `onTextChange`, `onKeyDown`, `onGeometryChange`, `onDestroy`

Para achar todos: buscar `callGlobalField` e `callLuaField` em `src/`.

Há cache de "evento inexistente" no C++. `connect` já o invalida; se atribuir um handler direto em uma tabela de classe, chame `invalidateEventCache()`.

## Bibliotecas

**corelib**: `globals.lua` (`scheduleEvent`, `addEvent`, `cycleEvent`, `removeEvent`), `util.lua` (`connect`, `signalcall`, `tr`), extensões `table`/`string`/`math`, `json`, `http`, `settings` (`g_settings`), `keybind`, `keyboard`, `mouse`, `struct`, `base64`, `objectpool`, `ui/` (classes de widgets: janelas, miniwindow, combobox, scroll, tabela, tooltip, menus...).

**gamelib**: `const`, `game`, `creature`, `player`, `thing`, `tile`, `position`, `items`, `spells`, `market`, `textmessages`, `protocol`, `protocollogin`, `protocolgame` (opcodes).

## Singletons expostos

- **Motor**: `g_app`, `g_platform`, `g_window`, `g_ui`, `g_html`, `g_resources`, `g_modules`, `g_dispatcher`, `g_configs`, `g_logger`, `g_clock`, `g_crypt`, `g_http`, `g_proxy`, `g_stats`, `g_mouse`, `g_graphics`, `g_textures`, `g_atlas`, `g_fonts`, `g_particles`, `g_shaders`, `g_sounds`
- **Jogo**: `g_game`, `g_map`, `g_minimap`, `g_satelliteMap`, `g_things`, `g_sprites`, `g_spriteAppearances`, `g_gameConfig`, `g_client`, `g_attachedEffects`, `g_paperdolls`

`g_keyboard` e `g_settings` são implementados em Lua (corelib).

`meta.lua` (raiz) contém anotações LuaLS de toda a API: é a melhor referência de assinaturas.

## Criar um binding

```cpp
// src/client/luafunctions.cpp (ou framework/luafunctions.cpp)
g_lua.bindSingletonFunction("g_game", "walk", &Game::walk, &g_game);
g_lua.bindClassMemberFunction<Creature>("getName", &Creature::getName);
g_lua.registerClass<MinhaClasse, Base>();
g_lua.bindClassStaticFunction<MinhaClasse>("create", [] { return std::make_shared<MinhaClasse>(); });
```

Structs próprias precisam de conversão em `luavaluecasts_client.*`.

## Depuração

- `otclient.log` na pasta do cliente
- Terminal Lua no jogo (`client_terminal`)
- `g_logger.info/warning/error`, `print`
- Recarga automática: descomentar `g_modules.enableAutoReload()` no `init.lua` (só em desenvolvimento; não commitar)
- Depurador VS Code: variável `LOCAL_LUA_DEBUGGER_VSCODE=1`
