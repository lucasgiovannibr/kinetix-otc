---
tipo: referencia
status: vivo
area: versao
versao: "15.40"
---

# Cliente de versão única

Decisão do usuário em **2026-12-05**: o cliente deixa de oferecer várias versões. Ele fala **só a versão em
desenvolvimento** (hoje **15.40**, número 1540). O foco é sempre a versão mais atual; não se mantém código para
versões antigas.

## A regra

- A versão fica num lugar só: `FIXED_CLIENT_VERSION` em `modules/gamelib/game.lua`, lida por
  `g_game.getFixedClientVersion()`.
- Não existe seletor de versão (login, "New Server", `Servers_init`).
- Código novo **não** leva:
  - `if g_game.getClientVersion() ...` (Lua) nem `g_game.getClientVersion()` / `getProtocolVersion()` (C++);
  - `GameFeature` ligada por versão;
  - `minClientVersion` no `.otmod`;
  - arquivo duplicado por versão (`xxx1410.lua`, `xxx_legacy.otui`).
- `GameFeature` continua valendo para opção que se liga e desliga: do usuário (`GameAllowPreWalk`, `GameMapCache`...)
  ou do servidor pelo opcode 67.
- `g_game.getClientVersion()` **continua existindo** e devolve a versão fixa: o código herdado e o que vier do
  upstream (`opentibiabr/otclient`) segue funcionando sem alteração.
- Na pesquisa nada mudou: anotar a versão da fonte de cada regra e usar `ASSUMED(<versão>)`
  (`docs/skills/otclient-verificacoes-obrigatorias.md`).

## Limpeza do código antigo (por fases)

Medição de 2026-12-05, antes da limpeza:

| Onde | Quanto |
|---|---|
| Checagens de versão no C++ | 224 em 20 arquivos (153 em `protocolgameparse.cpp`, 22 em `protocolgamesend.cpp`) |
| Checagens de `getFeature` no C++ | 241 em 19 arquivos (137 no parse, 34 no send) |
| Checagens de versão no Lua | 111 em 50 arquivos |
| Checagens de `g_game.getFeature` no Lua | 113 em 39 arquivos |
| Blocos `if version >=` em `game_features/features.lua` | 57 |
| `minClientVersion` em `.otmod` | 6 (`game_anniversary`, `game_bossdifficulty`, `game_inspect`, `game_proficiency`, `game_taskboard`, `game_tutorial`) |
| Arquivos duplicados por versão | `charms1410.otui`, `game_npctrade` (`npc_legacy_ui.lua`, `npctrade_legacy.otui`), `game_skills/offlinetraining1524.*` |

| Fase | O que é | Estado |
|---|---|---|
| 1 | Travar a versão: constante única, sem seletor no login e no "New Server", `protocol` do `Servers_init` ignorado, regras/guias/skills | **feita em 2026-12-05** (ver "O que foi testado") |
| 2 | Lua, módulo por módulo: apagar ramos menores que a versão fixa, arquivos duplicados e `minClientVersion`; ajustar `tests/lua/*` | **feita em 2026-12-05**, com as sobras listadas em "Fase 2" |
| 3 | `features.lua` vira lista fixa; feature sempre ligada ou sempre desligada perde a checagem no Lua | **feita em 2026-12-05** (ver "Fase 3"); as checagens do C++ ficam para a Fase 4 |
| 4 | Checagens de `getFeature` e de versão no C++ do protocolo e do cliente | **feita em 2026-12-05** (ver "Fase 4"); leitores antigos de `.spr`/`.dat` ficaram de fora |

As fases 2 a 4 não têm pressa: podem ser feitas só nos arquivos em que se for mexer. Ao concluir um arquivo ou
módulo, atualizar a tabela.

### Cuidados ao apagar um ramo

- **Feature desligada em versão nova**: `features.lua` desliga `GameEnvironmentEffect` e `GameItemAnimationPhase`
  (1281), `GameTournamentPackets` (1314), `GameLeechAmount` (1320), `GameAdditionalSkills` e `GameForgeSkillStats`
  (1410). Nesses casos o ramo morto é o do `if getFeature(...)`, não o do `else`.
- **Nome enganoso**: há variável chamada `oldProtocol` que vale `versão > 1100` (`game_cooldown`). Ler a condição, não
  o nome.
- **Versão de cliente × versão de protocolo**: são duas funções; na versão fixa as duas valem 1540.
- **Protocolo em C++**: apagar ramo só conferindo os bytes com `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`
  e com build e teste em jogo. Um erro aqui quebra a leitura do pacote sem aviso.
- **Upstream**: cada ramo apagado vira conflito ao puxar do `opentibiabr/otclient`. Em arquivo que ainda recebe
  novidade de lá, pesar se a limpeza compensa.
- **Fora do caminho principal**: `mods/` (inclusive `game_bot`), `src/tools/datdump.cpp`, `src/client/mapio.cpp`.
- **Client Assets Gate** (`AGENTS.md`): o caminho final continua `data/things/<versão>/` e `data/sounds/<versão>/`.

## O que mudou na Fase 1

- `modules/gamelib/game.lua`: `FIXED_CLIENT_VERSION = 1540`, `g_game.getFixedClientVersion()`; `supportedClients`
  só com essa entrada (o C++ continua recusando versão acima de `setLastSupportedVersion`, que agora é 1540).
- `modules/client_entergame/entergame.lua` e `.otui`: sem o rótulo "Client Version" e o combo; a porta ocupa a linha
  inteira (mesma altura de janela). A chave `client-version` do `config.otml` não é mais lida nem gravada.
  `setDefaultServer` / `setUniqueServer` ainda recebem `protocol`, mas ignoram (aviso no log se for outro número).
- `modules/client_serverlist`: "New Server" sem o combo de protocolo (janela 180×155); `ServerList.add` grava sempre a
  versão fixa. A coluna de protocolo da lista continua, só como informação.
- `init.lua`: entradas de `Servers_init` sem `protocol`.

### O que foi testado

**Offline (2026-12-05):** `tools\run_lua_tests.ps1 -Suite anniversary` abriu o `otclient.exe`, a tela de login
carregou sem erro no `otclient.log` ("Startup done") e a suíte passou (8/8). O único erro do log é do `game_forge` ao
fechar (`removeForgeEvents`, `removeEvent` com evento já cancelado), em arquivo que esta fase não tocou.

**Falta ver em jogo:** a aparência da tela de login (uma e várias entradas em `Servers_init`), o "New Server", a
lista de servidores com entrada antiga salva e o login no Canary local.

## Fase 2 (2026-12-05): o que foi limpo no Lua

Os ~100 ramos `if g_game.getClientVersion() ...` de `modules/` foram resolvidos para a 1540 (ramo morto apagado) em
45 arquivos: `corelib/keybind`, `gamelib` (`game`, `protocollogin`, `ui/uiminimap`), `game_battle`, `game_blessing`,
`game_bugreport`, `game_compendium`, `game_console`, `game_cooldown`, `game_cyclopedia` (todas as abas e
`cyclopedia_widgets.otui`), `game_forge`, `game_highscore`, `game_hotkeys`, `game_imbuementtracker`, `game_imbuing`,
`game_inspect`, `game_interface`, `game_inventory`, `game_mainpanel`, `game_minimap`, `game_modaldialog`,
`game_notifications`, `game_npctrade`, `game_outfit`, `game_questlog`, `game_rewardwall`, `game_skills`,
`game_social`, `game_spellaim`, `game_stash`, `game_store`, `game_taskboard`, `game_textmessage`, `game_tutorial`,
`game_wheel`.

Também:

- `minClientVersion` saiu dos 6 `.otmod` (a chave nem era lida pelo C++ deste fork).
- Apagados: `game_imbuing/old_design/` (desenho anterior à 15.10) e `game_cyclopedia/tab/charms/charms.otui`.
- Leitores de formato antigo removidos: Daily Reward (`0xE4` antigo, `isOfficialFormat`), mira por extended opcode
  228 (`game_spellaim`), lista de personagens e conta do login TCP anteriores à 10.77, Store anterior à 13.10.
- `tests/lua/*`: usam `g_game.getFixedClientVersion()`; saiu o teste "older protocol keeps the old meaning of the u16"
  do Reward Wall, que cobria o formato apagado.

O que **continua** chamando `g_game.getClientVersion()` de propósito (não é ramo de versão): caminhos `data/things/<versão>` e dados por versão da Cyclopedia (Map e Houses), nome do
arquivo de minimapa `.otcm` e `ServerList.add` no login.

### Sobras da Fase 2 (código morto que ficou)

As funções da tela antiga de `character.lua` e de `charms.lua` e o caminho do opcode 227 do Task Board saíram em
2026-12-05 (ver "Remoção das sobras"). Ficam só:

| Onde | O que sobra | Por que fica |
|---|---|---|
| `game_skills/offlinetraining1524.*` | nome com versão | é a única tela; renomear é cosmético, não é código morto |
| `mods/game_bot` | ~35 checagens em scripts de terceiros (vBot, cavebot) | não é código do projeto |

### O que foi testado na Fase 2

**Offline (2026-12-05):** as seis suítes de `tools\run_lua_tests.ps1` (`anniversary` 8, `bossdifficulty` 21,
`cyclopedia` 5, `proficiency` 22, `rewardwall` 11, `taskboard` 53) passaram, cada uma abrindo o `otclient.exe`; o
cliente carregou todos os módulos sem erro de Lua. Os dois erros que sobravam no log eram anteriores à limpeza e
foram corrigidos no mesmo dia (suítes `taskboard` e `cyclopedia` rodadas de novo, log sem erro nem aviso):

- `game_forge` ao fechar: o módulo guardava seus timers em `ForgeController.events`, campo que é do `Controller`
  (listas de eventos registrados); `removeForgeEvents` chamava `removeEvent` nessas listas. O campo passou a ser
  `ForgeController.timers`.
- "Invalid thing type client id 0 in category 4" a cada quadro no Task Board: raça que o cliente não conhece vem com
  outfit vazio (tipo 0) e o `UICreature` ficava com um thing inválido. `setPreviewOutfit` trata outfit vazio como
  sem outfit. (No motor, `Creature::setOutfit` sai cedo quando o outfit novo é igual ao padrão e deixa a categoria
  inválida; corrigir lá fica para quando o C++ for recompilado.)
- Aba Map da Cyclopedia reaberta: "Attempt to destroy widget ... two times" (visto em jogo); `showMap` zera a lista
  de marcadores da abertura anterior.

**Falta ver em jogo**, por ser onde houve mais corte: Cyclopedia (Character, Charms, Bosstiary), janela de Skills,
menus de contexto (Inspect, Cyclopedia, Weapon Proficiency, Stow), hotkeys de usar item, Reward Wall, Store, mira de
magias, Imbuing, modal dialog (ordem Enter/Esc) e o login TCP (porta 7171), que não tem teste automático.

## Fase 3 (2026-12-05): features fixas

`modules/game_features/features.lua` deixou de ter blocos `if version >=`: é uma lista fixa (`FIXED_FEATURES`, 100
features) ligada no `onClientVersionChange`, mais as três de sempre no topo (`GameFormatCreatureName`,
`GameAllowPreWalk`, `GameMapCache`). **Um nome que não exista em `gamelib/const.lua` vale `nil` e corta a lista ali
sem avisar**: ao acrescentar uma feature, conferir o nome.

Seis features que versões antigas ligavam ficam **desligadas** na 15.40 e não entram na lista:
`GameAdditionalSkills`, `GameEnvironmentEffect`, `GameForgeSkillStats`, `GameItemAnimationPhase`, `GameLeechAmount`,
`GameTournamentPackets`.

No Lua, toda checagem `g_game.getFeature(X)` de feature fixa foi resolvida (ligada: fica o corpo; desligada: sai o
ramo) em 37 arquivos de `modules/`. Sobraram só as de feature que liga e desliga de verdade, que **continuam com
checagem**:

| Feature | Quem liga |
|---|---|
| `GameItemShader` (101), `GameCreatureAttachedEffect` (102), `GameCreatureShader` (103), `GameWingsAurasEffectsShader` (118) | o servidor, pelo opcode 0x43 (`OTCRFeatures` no `config.lua` do Canary) |
| `GameForceFirstAutoWalkStep`, `GameAllowPreWalk` | `game_walk` e opções do usuário |
| `GameSpritesU32`, `GameEnhancedAnimations`, `GameIdleAnimations`, `GameLoadSprInsteadProtobuf` | `game_things`, conforme os assets encontrados |
| `GameExtendedClientPing`, `GameBlueNpcNameColor`, `GameItemTooltipV8` | opção de servidor customizado (desligadas por padrão) |

O que mudou de comportamento visível: nada na 15.40. Exemplos do que saiu: lista de personagens antiga (sem
aparência), botões de fight mode, barra de Proficiência condicional, ícones de Virtue condicionais, aviso
"this server does not support ping", sliders globais de efeito em Opções.

### Sobras da Fase 3

Nenhuma. O modo legado do `game_npctrade`, os auxiliares que só devolviam `true` e os grupos sempre ocultos do
`game_skills` saíram em 2026-12-05 (ver "Remoção das sobras").

Os três botões de modo de luta (`attack`, `balanced`, `defense`) saíram do `game_inventory/inventory.otui` em
2026-12-06, nos dois painéis (aberto e encolhido), junto com `selectCombat` e a parte de modo de luta de `combatEvent`.
No painel encolhido o `standPosture` ancorava no `attack`; passou a ancorar no `changeSize` com a mesma posição que
`placeCombatControls` (antes `refreshFightModeButtons`) já aplicava. O modo de luta salvo em `LastCombatControls`
continua sendo gravado e reenviado ao entrar. **Testado:** `luajit -b` e carga do módulo pelo cliente (suíte
`rewardwall`, log sem erro). **Em jogo (2026-12-06, pelo usuário):** o painel de inventário está
funcionando.

### O que foi testado na Fase 3

**Offline (2026-12-05):** as seis suítes de `tools/run_lua_tests.ps1` passaram (`anniversary` 8, `bossdifficulty` 21,
`cyclopedia` 5, `proficiency` 22, `rewardwall` 11, `taskboard` 53) e o `otclient.log` ficou sem erro nem aviso; os
100 nomes da lista foram conferidos contra `gamelib/const.lua`.

**Não testado:** nada em jogo. Conferir ao logar: lista de personagens (scripts do `characterlist.otui` só rodam
quando a janela é criada), inventário (botões de postura, PvP, purse), barra de vida/mana e Proficiência, cooldowns,
menu de contexto com Quick Loot e Browse Field, janela de NPC, Skills, Party List, VIP, Outfit, Prey, Opções
(efeitos), ping no topo.

### Achado depois da Fase 3: `staticdata` lido no formato da 15.25

Com a versão travada em 1540 apareceu um defeito que o seletor escondia (a tela tinha sido feita e testada com os
assets da 15.25): o `staticdata-*.dat` oficial da 15.40 ganhou um campo novo e os seguintes andaram uma casa.

| Campo | 15.25 | 15.40 |
|---|---|---|
| 1 | monstros | monstros |
| 2 | conquistas | classes de criatura (novo, 21 entradas) |
| 3 | casas | conquistas |
| 4 | bosses | casas |
| 5 | quests | bosses |
| 6 | - | quests |

Corrigidos em 2026-12-05 os três leitores em Lua: `game_cyclopedia/tab/house/housedata.lua` (aba Houses sem cidades
nem casas), `game_cyclopedia/tab/map/mapdata.lua` (casas no mapa da Cyclopedia) e `game_social/data.lua` (lista de
bosses mostrava casas, e a de quests mostrava bosses). Conferido offline lendo o arquivo oficial: 995 casas em 19
cidades; a aba Houses foi conferida em jogo pelo usuário em 2026-12-05 (casas no mapa e listas do Social ainda não). O C++ (`src/protobuf/staticdata.proto`) já tem a variante com bosses no campo 5.
**Ao trocar de versão, conferir os números de campo do `staticdata` e do `map-*.dat` antes de tudo.**

## Fase 4 (2026-12-05): C++

As comparações de versão (`getClientVersion()`, `getProtocolVersion()`, `m_clientVersion`, `m_protocolVersion` contra
um número) e as checagens `getFeature(Otc::X)` de feature fixa foram resolvidas para o valor da 15.40 em 15 arquivos:
`protocolgameparse.cpp` (das 153 comparações de versão sobraram 6 usos, em mensagens de log e no Market), `protocolgamesend.cpp`, `protocolgame.cpp`, `game.cpp`,
`creature.cpp`, `item.cpp`, `thing.cpp`, `tile.cpp`, `localplayer.cpp`, `mapview.cpp`, `luavaluecasts_client.cpp`,
`framework/net/protocol.cpp`, `inputmessage.cpp`, `outputmessage.cpp` e `framework/sound/soundmanager.cpp`
(cerca de 2.000 linhas a menos). O parser agora lê **só** o formato 15.40: cabeçalho de 7 bytes com padding, pacotes
sequenciados, checksum e desafio no login sempre ligados.

Consequências que valem lembrar:

- O C++ não olha mais a versão para decidir formato. `g_game.setClientVersion(0)` (feito ao descarregar os assets)
  não muda mais a leitura de pacotes; a checagem "Must set a valid game protocol version" no login continua.
- Features que continuam checadas no C++: as dinâmicas da tabela da Fase 3 e as de servidor customizado
  (`GameNegativeOffset`, `GameCountU16`, `GameKeepUnawareTiles` etc.), que nenhuma versão liga. `GameMapMovePosition`
  saiu na Fase 5 da auditoria (seção abaixo).
- A lista `FIXED_FEATURES` do Lua continua ligando as 100: os leitores de assets e scripts de terceiros
  (`mods/game_bot`) ainda consultam algumas.
- Onde um bloco resolvido declarava variável com nome usado no resto da função, ficou um bloco `{ ... }` solto para
  não mudar o escopo (7 no parser). É só estética.

### Sobras da Fase 4

Os auxiliares do Market com `clientVersion`, os métodos sem chamada e os trechos inalcançáveis saíram em 2026-12-05
(ver "Remoção das sobras"). Ficam:

| Onde | O que sobra | Por que fica |
|---|---|---|
| `thingtype.cpp`, `thingtypemanager.cpp`, `spritemanager.cpp`, `itemtype.cpp`, `mapio.cpp`, `tools/datdump.cpp` | checagens de versão e de `GameSpritesU32`/`GameEnhancedAnimations`/`GameIdleAnimations`/`GameLoadSprInsteadProtobuf` | leitores antigos de `.spr`/`.dat`/`.otb`; a ferramenta `datdump` depende deles |
| `src/protobuf/staticdata.proto` | as duas variantes de mensagem (15.25 e 15.40) | usadas por `thingtypemanager.cpp` |

### O que foi testado na Fase 4

**Compilação:** `tools\build_local.cmd` sem erro nem aviso novo. **Offline:** as seis suítes passaram com o executável
novo (`anniversary` 8, `bossdifficulty` 21, `cyclopedia` 5, `proficiency` 22, `rewardwall` 11, `taskboard` 53), várias
delas passando bytes pelo parser C++; log sem erro. Os 85 arquivos Lua alterados nas fases 1 a 3 foram conferidos com
`luajit -b`.

**Em jogo (2026-12-05, pelo usuário):** o login funcionou com o `otclient.exe` e o `canary.exe` novos (conexão, cabeçalho e XTEA no formato 15.40).

**Ainda não conferido em jogo:** as telas uma a uma. Nenhuma suíte cobre a conexão (`protocol.cpp`, cabeçalho, XTEA, login
HTTP/TCP), mapa, criaturas, contêineres, Store, Market, Forge, Imbuing, Prey, Bosstiary nem os pacotes de envio.
O `otclient.exe` novo foi instalado; o anterior está em `backup-exe/2026-12-05-versao-unica-fase4/`. Se o login
falhar, restaurar esse arquivo devolve o comportamento da Fase 3 (o Lua das fases 1 a 3 funciona com os dois).

## Remoção das sobras (2026-12-05)

Código morto listado nas três tabelas acima, removido de uma vez.

| Onde | O que saiu |
|---|---|
| `client_entergame/characterlist.lua` | `shouldShowAppearance` (chamadas dobradas; cores das linhas fixas) |
| `game_outfit/outfit.lua` | `hasMounts`, `hasFamiliars` |
| `game_viplist/viplist.lua` | `hasGroups`, `serverStoresInfo`, `loadLocalInfo`, `saveLocalInfo` (a lista vem sempre do servidor) |
| `game_npctrade` | `isLegacyMode()`/`legacyMode` e os arquivos `controllers/npc_legacy_ui.lua` e `templates/npctrade_legacy.otui` |
| `game_inventory/inventory.lua` | variável `hasFightModes`; os valores ficaram fixos (os widgets do OTUI ficam, ver Sobras da Fase 3) |
| `game_skills` | grupos `GameAdditionalSkills`/`GameForgeSkillStats*`, widgets `skillId7` a `skillId16`, `hideMenuOptionsForOldClients`, `isSkillInGroups`, `toggleSkill`; `onSkillChange` ignora ids acima de `Skill.Fishing` |
| `game_taskboard` | `usesOfficialElite()`, extended opcode 227 (`ELITE_OPCODE`, `parseEliteState`, `onEliteData`) |
| `game_cyclopedia/tab/character` | funções da tela antiga em `character.lua` (1816 → 483 linhas) e o arquivo `character.otui`; o resto de `character.lua` foi apagado em 2026-12-12 |
| `game_cyclopedia/tab/charms/charms.lua` | funções da tela antiga (`CreateCharmItem`, `selectCharm`, `selectCreatureCharm`, `searchCharmMonster`, `actionCharmButton`; 1155 → 829 linhas) e os estilos `CharmItem`/`CharmCreatureName` |
| `protocolgameparse.cpp` (Market) | parâmetro `clientVersion` de `readMarketItemTier`/`readMarketDescriptions`/`readMarketStatsList`; `getMarketLastAttribute`, `shouldSkipMarketAttribute` |
| `protocolgame*.cpp/.h` | 11 métodos sem chamada: `parseAnimatedText`, `parseCreatureMark`, `parseDistanceMissile`, `parseMarketEnterOld`, `parsePlayerHelpers`, `parsePreyFreeRerolls`, `parseRuleViolationLock`, `parseRuleViolationRemove`, `parseTaskHuntingData`, `parseTrappers`, `sendNewNewRuleViolation` |
| `game.cpp/.h` | `processPlayerHelpers`, `processRuleViolationRemove`, `processRuleViolationLock` (ficaram sem chamador) |
| `protocolgameparse.cpp` | trecho depois do `return` em `parsePlayerModes` e `parseGMActions`; blocos `{ }` soltos em `parsePlayerSkills`, `parseStoreTransactionHistory`, preços do Market e resistências da Cyclopedia |

Nenhum byte lido de pacote mudou: só saiu código que não era executado.

**Testado:** compilação com `tools\build_local.cmd` sem erro; as seis suítes offline com o executável novo
(`anniversary` 8, `bossdifficulty` 21, `cyclopedia` 5, `proficiency` 22, `rewardwall` 11, `taskboard` 53, nenhuma falha);
`luajit -b` em todos os Lua alterados. **Em jogo (2026-12-05, pelo usuário):** as telas alteradas funcionam (lista de personagens, Outfit, VIP, janela de NPC (conversa e compra/venda), painel de inventário, janela Skills, Task Board (Elite), Cyclopedia → Character e Charms, Market).
O `otclient.exe` anterior está em `backup-exe/2026-12-05-sobras-codigo-morto/`.

### Tela antiga de Rule Violation (2026-12-06)

A tela de Rule Violation era do protocolo antigo (canal de GM, até a 8.x). Na 15.40 os opcodes dela têm outro
significado, conferido em `pacotes 1540/INDICE.md`:

| Opcode | Sentido | Era lido/enviado como | É na 15.40 |
|---|---|---|---|
| `0x0B` | servidor | `GMActions` | `READYFORSECONDARYCONNECTION` (um texto; `parseSecondaryLogin` só o consome) |
| `0xAE` | servidor | `RuleViolationChannel` (`u16`) | `EDITGUILDMESSAGE` |
| `0xB0` | servidor | `RuleViolationCancel` (texto) | `OUTFITMEMORIAL` |
| `0x9B`, `0x9C`, `0x9D` | cliente | abrir, fechar e cancelar Rule Violation | `GUILDMESSAGE`, `EDITGUILDMESSAGE`, `GETTEXTFORREPORT` |
| `0xE7` | cliente | `sendRuleViolation` | ação de gema da Roda (`sendWheelGemAction`) |

Ou seja, fechar uma aba de violação mandaria um "editar mensagem da guild", e `reportRuleViolation` mandaria uma ação
de gema com bytes errados. Saiu tudo:

- **Lua:** módulo `game_ruleviolation` (3 arquivos), `game_console/violationwindow.otui`; no `console.lua`, os tipos
  `rvr*`, a aba "Rule Violations", `openPlayerReportRuleViolationWindow`, `processViolation`, `getRuleViolationsTab`,
  `removeTabLabelByName` e os quatro `onRuleViolation*`; a opção "Rule Violation" do menu de criatura; os modos `RVR*`
  do `game_textmessage`. "Report Statement" no menu do console continua mostrando "Statement reports are not available
  on this server" (era o que já acontecia: nunca chegava ação de GM).
- **C++:** `parseRuleViolationChannel`/`Cancel`, `processGMActions`, `processRuleViolationChannel`/`Cancel`,
  `openRuleViolation`, `closeRuleViolation`, `cancelRuleViolation`, `reportRuleViolation` e os quatro `send*`
  correspondentes; `getGMActions`, `isGM` e `m_gmActions` (sempre vazio; o limite de zoom do mapa usava `isGM()`, que
  dava sempre `false`); os casos `MessageRVR*` de `parseTalk` e `sendTalk`. Bindings e `meta.lua` atualizados.
- **Nomes de opcode** (`protocolcodes.h` e `gamelib/protocol.lua`) trocados pelos da 15.40.

**Ficou:** `0xAE` e `0xB0` do servidor não têm leitor (caem em "Unhandled opcode", com aviso no log; o Canary local não
os envia). O "Report Statement" foi feito em 2026-12-06 no `game_bugreport` (só `0xF2`), e o "Report Text" (`0x9D` + `0x81` +
`0xF2` tipo 4) no mesmo dia; ver `docs/funcionalidades/denuncias-e-menus/implementacao.md`, seções Report Statement e Report Text. As constantes `MessageRVR*` continuam em `const.h` e em `const.lua` (`MessageModes.RVR*`); o mapa de modos de `protocolcodes.cpp` deixou de citá-las na Fase 5
da auditoria (tabela única, abaixo). As traduções dos textos removidos continuam em `data/locales`.

**Testado:** compilação com `tools\build_local.cmd` sem erro; as seis suítes offline com o executável novo
(120 testes, nenhuma falha); `luajit -b` nos Lua alterados. **Em jogo (2026-12-06, pelo usuário):** console, menu de botão
direito em jogador e zoom do mapa testados, sem erros. O `otclient.exe` anterior está em `backup-exe/2026-12-06-rule-violation/`.

## Fase 5 da auditoria (2026-12-18)

Restos de versão que a [auditoria de 2026-12-17](../projeto/auditoria-2026-12-17/README.md) achou fora das listas
acima (achados 02-15, 16-N1, 01-16, 16-13, 11-10, 11-35, 06-16 e 05-17, mais o código morto 09-13 e 10-4). Arquivo
inteiro que saiu foi movido para `D:\OT SERVER\backup\fase5-2026-12-18\` (lista e prova de que não tinha uso nos
`LISTA-*.md` de lá); o resto foi apagado dentro do arquivo.

| Onde | O que saiu |
|---|---|
| `src/client/const.h` e `modules/gamelib/const.lua` | `GameFeature` `GameMapMovePosition` (31), `GamePVPMode` (50) e `GameTacticsWithoutFightMode` (136), sem renumerar as outras; o enum `FightModes` (`FightOffensive`, `FightBalanced`, `FightDefensive`); `OLD_MARKETREQUEST_MY_OFFERS`/`_MY_HISTORY` (0xFFFE/0xFFFF) |
| `protocolgameparse.cpp` (mapa) | os seis ramos de `GameMapMovePosition` dos pacotes de movimento do mapa (o `0x65` oficial não traz posição) |
| fight mode (`protocolgamesend.cpp`, `game.cpp/.h`, `luafunctions.cpp`, `meta.lua`) | o modo de luta do `0xA0` (`sendChangeFightModes` grava só chase, secure e pvp, como o `CombatControls.qml`, que não tem fight mode), `g_game.setFightMode`/`getFightMode` e o `setFightMode` do login |
| `0x11` UpdateNeeded | `parseUpdateNeeded` (C++) e `onGameUpdateNeeded` em `client_entergame/characterlist.lua`: a 15.40 não tem esse opcode (`pacotes 1540/INDICE.md`) |
| porta 7171 | `modules/gamelib/protocollogin.lua` (`ProtocolLogin`, login binário) foi para o backup, com o `dofile` de `gamelib.otmod` e o enum `Proto::LoginServerOpts`: o login 15.40 é só pela web |
| Market | `MarketRequest.OldMyOffers`/`OldMyHistory` (`gamelib/market.lua`) e as constantes e funções mortas de `market_helpers.lua` e `market_constants.lua`; o `0xF9` lê os tipos 1, 2 e 3 do oficial |
| `protocolcodes.cpp` | `buildMessageModesMap(version)` virou uma tabela só, sem ramos por versão |
| `Game::isUsingProtobuf` | a comparação `getProtocolVersion() >= 1281`; a função **fica**: devolve verdadeiro com a versão de protocolo ajustada (diferente de 0) e a feature `GameLoadSprInsteadProtobuf` desligada, que depende dos assets encontrados (16-13) |
| `game_social/data.lua` | cache das atividades do Team Finder com chave por versão (virou cache único, 11-35) |
| Roda e Daily Reward | o leitor antigo do `0x5F`, `sendApplyWheelPoints` e o enum 197 duplicado (09-13); o leitor C++ do `0xE4` no formato antigo (10-4: o `0xE4` é lido no Lua por `game_rewardwall`) |

Também mudou sem ser resto de versão: os nomes de `0x84` (`REMOVEGRAPHICALEFFECT`) e `0x8B` (`CREATUREUPDATE`) seguem a
lista oficial (02-15). Nenhum byte de pacote 15.40 mudou por causa da limpeza. Testes: suítes offline `fase5_cpp_protocolo`
(protocolo), `fase5_assumed_entrada_interface` (0x11), `fase5_mercado` e `fase5_documentacao` (o que este guia diz
continua valendo no código). Compilação, execução das suítes e teste em jogo ficam registrados no README da auditoria
(seção 5), não aqui.

## Como trocar de versão (quando sair a próxima)

1. Canary primeiro (ou junto): o cliente não fala duas versões; sem servidor na versão nova não há login.
2. Assets oficiais em `data/things/<nova>/` e `data/sounds/<nova>/`; `staticdata` no C++ se o formato mudou.
3. `FIXED_CLIENT_VERSION` em `modules/gamelib/game.lua`; feature nova da versão entra em `FIXED_FEATURES`
   (`modules/game_features/features.lua`), sem bloco de versão.
4. Pacotes: conferir o que mudou com a pasta de pacotes oficiais da versão nova e **alterar o parser no lugar**
   (sem `if` de versão). O comportamento anterior fica no git.
5. Atualizar `CLAUDE.md`, `AGENTS.md`, skills e guias que citam o número da versão; em `tests/lua/*`, o
   `setProtocolVersion(1540)`.
6. Antes de trocar `otclient.exe`/`canary.exe`: fechado, backup em `backup-exe/`, conferência da versão.
