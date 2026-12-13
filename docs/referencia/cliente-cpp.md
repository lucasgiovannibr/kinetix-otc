---
tipo: referencia
status: vivo
area: cliente
versao: "15.40"
---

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

## Acrescentado neste fork

Parâmetros e funções novos têm padrão que mantém o comportamento antigo.

| Função (Lua) | O que faz |
|---|---|
| `UIItem:setCenterContent(true)` | desenha só os pixels visíveis, centralizados, sem esticar |
| `UIItem:setSouthPartnerId(id)` | desenha as duas metades de um móvel de dois tiles (camas da Store) |
| `UICreature:setSharpScaling(true)` | criatura ampliada por fator inteiro sem suavização |
| `LocalPlayer:getSkillLevelPercentExact` / `getMagicLevelPercentExact` | porcentagem com centésimos (1281+) |
| `Creature:setManaPercent` | mana dos membros da party (pacote 0x8B) |
| `g_game.changeOutfit(outfit, randomMount, onFoot)` e `g_game.onOutfitWindowMountState` | montaria aleatória; `onFoot`: montaria só escolhida. O outfit traz `mountHead/Body/Legs/Feet` e `familiar` |
| `g_app.onFps(fps, exactFps)` | FPS médio com casas decimais |

Também: envio e leitura do Search Locker (0x92-0x95; `g_game.onDepotSearchItems`, `onDepotSearchDetail`, `onDepotSearchClose`), preços de itens (0xCD, `g_game.onItemsPrice`) e o fim extra dos pedidos da Store (`addStoreRequestTail`).
