# Cliente C++ (`src/client/`)

## Hierarquia principal

```
LuaObject
└── AttachableObject          aceita efeitos e widgets anexados
    ├── Thing                 qualquer coisa em um tile
    │   ├── Item
    │   ├── Effect
    │   ├── Missile
    │   └── Creature
    │       ├── Npc
    │       ├── Monster
    │       └── Player
    │           └── LocalPlayer
    └── Tile
ThingType, Container, MapView (LuaObject)
UIMap, UIItem, UICreature, UIMinimap... (UIWidget)
```

## Arquivos por assunto

| Assunto | Arquivos |
|---|---|
| Inicialização e desenho | `client.*` |
| Estado e ações do jogo (`g_game`) | `game.*` |
| Protocolo | `protocolgame.h`, `protocolgame.cpp`, `protocolgameparse.cpp`, `protocolgamesend.cpp`, `protocolcodes.*` |
| Enums e `GameFeature` | `const.h` |
| Bindings Lua | `luafunctions.cpp`, `luavaluecasts_client.*` |
| Mapa (`g_map`) | `map.*`, `mapio.cpp` (OTBM/OTCM), `tile.*`, `position.*` |
| Desenho do mapa e luz | `mapview.*`, `uimap.*`, `lightview.*`, `uimapanchorlayout.*` |
| Minimapa | `minimap.*`, `uiminimap.*`, `satellitemap.*` |
| Criaturas | `creature.*`, `player.*`, `localplayer.*`, `outfit.*`, `creatures.*` |
| Itens e containers | `item.*`, `itemtype.*`, `container.*` |
| Tipos e sprites | `thingtype.*`, `thingtypemanager.*` (`g_things`), `spritemanager.*` (`.spr`), `spriteappearances.*` (sprites modernos), `animator.*` |
| Efeitos visuais | `effect.*`, `missile.*`, `animatedtext.*`, `statictext.*`, `attachableobject.*`, `attachedeffect*`, `paperdoll*`, `shadermanager.cpp` |
| Widgets Tibia | `uiitem`, `uicreature`, `uieffect`, `uimissile`, `uisprite`, `uiprogressrect`, `uigraph` |
| Mapas de editor | `houses`, `towns`, `creatures` (maior parte sob `FRAMEWORK_EDITOR`) |
| Valores configuráveis | `gameconfig.*`, lido de `data/setup.otml` |
| Metadados estáticos | `staticdata.h` |

## `g_game`

Concentra o estado da sessão (online, personagem, features, containers, VIPs, alvo) e as ações.

- Métodos `processXxx`: chamados pelo parser, disparam eventos Lua.
- Métodos públicos (`walk`, `look`, `use`, `move`, `attack`, `talk`, `buyItem`...): validam e chamam `m_protocolGame->sendXxx`.
- `setClientVersion` / `setProtocolVersion` disparam `onClientVersionChange`, que liga as features e carrega os assets.

## Movimento

- Teclado e mouse: `modules/game_walk/walk.lua`.
- `LocalPlayer::canWalk` / `preWalk`: o cliente antecipa o passo antes da resposta do servidor (`GameAllowPreWalk`).
- `LocalPlayer::walk` confirma; `cancelWalk` desfaz.
- `g_game.setWalkMaxSteps` limita os passos antecipados.

## Sprites: dois formatos

| Versão do cliente | Formato | Carregamento |
|---|---|---|
| < 1281 (ou `GameLoadSprInsteadProtobuf`) | `Tibia.dat` + `Tibia.spr` | `g_things.loadDat`, `g_sprites.loadSpr` |
| >= 1281 | protobuf `appearances` + folhas de sprite | `g_things.loadAppearances`, `loadStaticData` |

Decidido em `Game::isUsingProtobuf()` e `modules/game_things/things.lua`.
