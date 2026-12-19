---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---
# Auditoria 2026-12-17: Motor C++, código Lua geral, restos de versão, suposições e otimizações

Este documento é só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient, os pacotes oficiais (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`) e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 16-6 | corrigido em 2026-12-17 (offline) | Mesmo item do 02-6. |
| 16-3 | corrigido em 2026-12-17 (offline) | Mesmo item do 10-2. |
| 16-4 | corrigido em 2026-12-17 (offline) | Apagados `refreshContainer`, `debugReport`, os senders, os bindings e as entradas do `meta.lua`. O nome `Proto::ClientRefreshContainer` (0xCA) continua em `protocolcodes.h`, usado por `sendExivaRestrictions`. |
| 16-5 | corrigido em 2026-12-17 (offline) | Feito junto com o 02-6: 0xF7 do servidor chama `onMarketLeave`. |
| 16-15 | corrigido em 2026-12-17 (offline) | Código morto do 0x83 apagado (com o 02-3). |
| 16-1 | adiado: depende do Canary | 0xC2 fora da Fase 1 (ver 02-4). |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 16-1 | adiado (Fase 3) | Decisão do usuário: o 0xC2 (pódio de monstro) passou para a Fase 3, junto com o 02-4 e o 02-N1. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 16-1 | feito em 2026-12-18 (offline; Canary compilado) | Leitor do 0xC2 e envio do 0x9F (ver 02-4). |
| 16-2 | feito em 2026-12-18 (offline; Canary compilado) | 0xA3 com 2 u32 (ver 11-2). |
| NOVO (Fase 1) | feito em 2026-12-18 (offline; Canary compilado) | Achados da Fase 1: `m_lastPartyAnalyzerCall` saiu de `protocolgame.h`; o código 202 (0xCA) passou a se chamar `ClientExivaRestrictions` e o `sendExivaRestrictions` o usa; entrou `GameServerConfigureCreaturePodium` = 194. Falta: `modules/gamelib/protocol.lua` ainda usa os nomes antigos `ClientRefreshContainer` e `ClientInspectionCharacter` (valores 202 e 206 iguais). |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 16-10 | feito em 2026-12-18 (offline) | `AutoStat` recebe uma função e só monta o texto com as estatísticas ligadas (`parseMessage`, `luaCallLuaField`, `luaCallGlobalField`). |
| 16-11 | feito em 2026-12-18 (offline) | `onOpcode` acessa `opcodeCallbacks[opcode]` direto. |
| 16-12 | parcial: revisado em 2026-12-18 | 7 suposições confirmadas viraram comentário com a fonte; as outras ficam sem prova. Lista em "Resultado da Fase 5" no [README](README.md). |
| 16-13 | feito em 2026-12-18 (offline) | `isUsingProtobuf` sem a comparação com 1281 (fica falsa com a versão 0, isto é, sem assets) e `buildMessageModesMap` sem parâmetro. `thingtype.cpp` e `thingtypemanager.cpp` ficam de propósito ([versao-unica.md](../../referencia/versao-unica.md)). |
| 16-15 | refutado na Fase 5: já feito na Fase 1 | O código morto do `parseMagicEffect` saiu com o 02-3. |
| 16-16 | feito em 2026-12-18 (offline) | Mesmo item do 04-20. |
| 16-17 | feito em 2026-12-18 (offline) | Mesmo item do 04-21. |
| 16-18 | parcial: feito em 2026-12-18 (offline) | `drawFloor` reaproveita um vetor (`m_walkingTiles`). Capturas iguais com o exe antigo e o novo; o FPS também (cerca de 217 nos dois, perto do limite), então o ganho não foi medido. Adiado: o laço de `drawCreatureInformation`, que já filtra por `isInRange`; mudá-lo alteraria a ordem de desenho. |
| 16-19 | feito em 2026-12-18 (offline) | `meta.lua` sem as entradas velhas e com 411 declarações novas; os 2069 bindings estão declarados (4 com `...`). |
| 16-20 | parcial: feito em 2026-12-18 (offline) | `client_debug_info`, `game_soundDebug` e `dev_otui` só carregam pelo terminal; `game_shop` no backup. `client_mods` continua carregando `game_bot` e os outros mods (fora da fase por decisão do usuário). |
| 16-21 | feito em 2026-12-18 (offline) | `src/client/shadermanager.cpp` no backup; `format.h` fora do `vcxproj`. |
| 16-N1 | feito em 2026-12-18 (offline) | Os seis ramos e a feature 31 saíram; `0x65` a `0x68`, `0xBE` e `0xBF` não leem posição, como o oficial. |

## 1. Resumo

A limpeza de versão única está quase completa. No Lua não sobrou nenhum `if getClientVersion()`. No C++ ainda há restos que `docs/referencia/versao-unica.md` não lista:
- o mapa de modos de mensagem com 8 ramos de versão em `src/client/protocolcodes.cpp`;
- o `>= 1281` em `src/client/game.h:332`;
- três checagens de `GameProficiency`, que está sempre ligada;
- seis checagens de `GameMapMovePosition` (achado novo).

Desvios de bytes confirmados contra o oficial:
- `0xA3` lê um u32 a menos (o Canary manda um só).
- `0xED` sai sem o u8 obrigatório.
- `0xCA` e `0xE8` estão ligados ao Lua com o significado antigo.

Também está confirmado que o Canary local manda o `0xC2` (pódio de monstro) e o OTClient não sabe ler. Todo opcode sem leitor faz o cliente descartar o resto da mensagem.

Na parte de desempenho, as três otimizações conferidas procedem: AutoStat, `onOpcode` com `pairs` e o timer de 30 ms dos containers.

Números da verificação, sobre 30 achados do auditor:
- 25 confirmados;
- 0 refutados;
- 5 incertos;
- 1 achado novo.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0xA3 UPDATETARGET (S→C) | com erro | `src/client/protocolgameparse.cpp:2508` (`parsePlayerCancelAttack`, 1 u32) | O oficial lê 2 u32. O Canary manda 1 (`protocolgame.cpp:8416`). |
| 0xED REQUESTRESOURCEBALANCE (C→S) | com erro | `src/client/protocolgamesend.cpp:1449-1460` | Sai sem o u8 de recurso. |
| 0xCA SETEXIVAOPTIONS (C→S) | parcial | `sendExivaRestrictions` está certo; `sendRefreshContainer` (`protocolgamesend.cpp:769`) também usa 0xCA | Função antiga, sem chamador. |
| 0xE8 GETOFFERDESCRIPTION (C→S) | com erro | `sendDebugReport` (`protocolgamesend.cpp:964`) manda 0xE8 + 4 strings | Sem chamador; nome errado. |
| 0xF7 MARKETLEAVE (S→C) | falta | `protocolcodes.h:248` "Unused", sem case | `docs/funcionalidades/market/analise.md:73` diz que é tratado, o que é falso. |
| 0xC2 CONFIGURECREATUREPODIUM (S→C) e 0x9F (C→S) | falta | Sem enum, leitor ou módulo | O Canary envia (`protocolgame.cpp:11763`, `game.cpp:5312/5327`). |
| 0xB0 OUTFITMEMORIAL | falta | `protocolcodes.h:178` | O Canary local não envia. |
| 0x74/0x81 amigos | falta | `modules/game_social/tab_friends.lua` sem dados | Só a interface existe. |
| 0xCB/0xC9 detalhes de transação | falta | `protocolcodes.h:204`; `ClientUpdateTile = 201` | |
| 0xDB/0xEC nome de hireling | falta | `protocolcodes.h:220` | |
| 0xAE/0x9B/0x9C mensagem da guild | falta | `protocolcodes.h:176` | |
| 0x98 SHOWGAMENEWS | parcial | `parseGameNews` lê e descarta | Bytes certos, função ausente. |
| 0xC9 EXIVASUPPRESSED, 0xE3 CLOSEREWARDWALL, 0xBC STOP | falta | Sem case | Só opcode, sem payload. |
| 0x01-0x05 keyframe e session dump | falta | Enums "Unused" | Só em replay; baixa prioridade. |
| 0x2C/0x2D Team Finder | completo | `modules/game_social/protocol.lua` | Tratado em Lua. |
| 0x2F / 0xC2 dificuldade de boss | completo | `modules/game_bossdifficulty/bossdifficulty.lua` | Lua. |
| 0x5A / 0x5E calendário | completo | `modules/game_anniversary/anniversary.lua` | Lua. |
| 0xF2 / 0xE6 denúncia e bug | completo | `modules/game_bugreport/` | Lua. |
| 0x63 CLIENTCHECK | parcial | `parseClientCheck` (`protocolgameparse.cpp:4843`) lê e descarta | O cliente nunca responde. |
| 0x0B conexão secundária | parcial | `parseSecondaryLogin` só consome a string | Falta a segunda conexão. |
| 0x2E, 0xC1, 0x1C, 0x86, 0xD1, 0xDB, 0xE9, 0xEE, 0xFF, 0xA9 (C→S) | verificar | Nenhum envio | Falta saber qual tela oficial manda cada um. |
| 0x1D/0x1E PING/PINGBACK | completo | `protocolgameparse.cpp:129-135` | Comportamento certo; nomes trocados no enum. |
| 0xFA SHOWMODALDIALOG | completo | `parseModalDialog` (`protocolgameparse.cpp:3350`) | Conferido: u32, 2 string16, botões, opções, u8, u8, bool. |
| 0xB6 WAIT, 0xEF TIBIATIME | completo | `parseWalkWait` (u16), `parseWorldTime` (u8, u8) | Conferido por amostragem. |
| 0x96, 0x97, 0x18, 0x1A, 0xB7, 0xB8 | completo | Leitores próprios | Conferido pelo auditor; não reconferi todos. |
| 0x9D SWITCHPRESET, 0xAF XPCHANGED | existe sem uso | `parsePreset` (`:851`), `parseExperienceTracker` | Lidos e descartados. |
| 0x1F LOGINCHALLENGE | verificar | `protocolgameparse.cpp:1268-1276` | `skipBytes(1)` para o 0x71 que o Canary grava no corpo. |
| Restos de versão no C++ | parcial | `protocolcodes.cpp:33-199`, `game.h:332`, GameProficiency, GameMapMovePosition | Os leitores de .dat/.spr já estão documentados. |
| Restos de versão no Lua | completo | Só usos legítimos | `mods/game_bot` tem checagens (código de terceiros). |
| GameFeatures `const.h` × `const.lua` | parcial | Números iguais; `GameChargeableItems = 19` só no Lua | Amostra: GamePrey, GameTaskboard, GameSoul, GameIngameStore e GameItemAugment sem nenhuma leitura. |
| Marcadores `ASSUMED(15.40)` | verificar | 81 marcadores (contagem conferida) | |
| Bindings × `meta.lua` | parcial | `meta.lua:741,1172` declaram funções já sem binding | Conferido por amostragem. |
| `.cpp` × CMake × vcxproj | parcial | `src/client/shadermanager.cpp` órfão; o vcxproj cita `stdext/format.h`, que não existe | Conferido. |
| Módulos de debug e custom | parcial | `game_soundDebug` e `game_shop` (`interface.otmod`), `dev_otui` com autoload, `game_bot` | O oficial não tem nada disso. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 16-1 | falta | O 0xC2 (pódio de monstro) não tem leitor; o Canary envia e o cliente descarta o resto da mensagem **[Fase 1: adiado, depende do Canary]** **[Fase 2: adiado para a Fase 3]** **[Fase 3: feito]** | `...\pacotes 1540\servidor_para_cliente\mapa_criaturas\0xC2_CONFIGURECREATUREPODIUM.txt`; `cliente_para_servidor\mapa_criaturas\0x9F_*` | `src/client/protocolgameparse.cpp:647-668` (default); sem enum 194 S→C; Canary `protocolgame.cpp:11763` | alta | G | sim |
| 16-29 | teste_pendente | Versão única, fases 1 a 4: telas não conferidas em jogo | — | `docs/referencia/versao-unica.md` | média | M | sim |
| 16-2 | erro | 0xA3: o oficial lê 2 u32, o OTClient lê 1 **[Fase 3: feito]** | `...\servidor_para_cliente\outros\0xA3_UPDATETARGET.txt` (r1 u32 +0x18, r2 u32 +0x1c) | `src/client/protocolgameparse.cpp:2508-2512`; Canary `protocolgame.cpp:8416-8421` manda 1 u32 | média | P | sim |
| 16-3 | erro | 0xED sai sem o u8 obrigatório (`sendPreyRequest` e `sendOpenPortableForge`) **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\cliente_para_servidor\tasks_quests\0xED_REQUESTRESOURCEBALANCE.txt` (gravar u8 +0x18) | `src/client/protocolgamesend.cpp:1449-1460` | média | P | não |
| 16-4 | divergente | `g_game.refreshContainer` (0xCA + u8) e `g_game.debugReport` (0xE8 + 4 strings) usam opcodes da 15.40 com o significado antigo **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\cliente_para_servidor\chat\0xCA_*`, `store\0xE8_*` | `src/client/protocolgamesend.cpp:769-775, 964-973`; `src/client/luafunctions.cpp:283, 337`; `protocolcodes.h:368, 395` | média | P | não |
| 16-5 | falta | Não há leitor do 0xF7 do servidor; a análise do Market diz que há **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\servidor_para_cliente\market\0xF7_MARKETLEAVE.txt` | `protocolcodes.h:248`; `game.cpp:1773`; `docs/funcionalidades/market/analise.md:73` | média | P | não |
| 16-6 | falta | 0xC9, 0xE3 e 0xBC (só opcode) caem no default **[Fase 1: corrigido em 2026-12-17 (offline)]** | `chat\0xC9_*`, `recompensa_diaria\0xE3_*`, `movimento_combate\0xBC_*` | `protocolcodes.h:202, 228`; sem case | média | P | não |
| 16-7 | melhoria | Um opcode desconhecido descarta a mensagem inteira | `INDICE.md` | `src/client/protocolgameparse.cpp:647-668` | média | M | não |
| 16-8 | falta | Outfit Memorial, amigos, detalhes de transação, nome de hireling, mensagem da guild e News | Arquivos `0xB0`, `0x74`, `0xCB`, `0xDB`, `0xAE`, `0x98` em `servidor_para_cliente\` | `protocolcodes.h:118, 176, 178, 204, 220`; `parseGameNews` | média | G | sim |
| 16-10 | otimizacao | AutoStat monta o texto antes de testar `isPaused` **[Fase 5: feito em 2026-12-18 (offline)]** | — | `protocolgameparse.cpp:73`; `luaobject.h:209`; `luainterface.h:531`; `stats.h:140-143` | média | P | não |
| 16-11 | otimizacao | `onOpcode` percorre a tabela com `pairs` a cada pacote **[Fase 5: feito em 2026-12-18 (offline)]** | — | `modules/gamelib/protocolgame.lua:7-15`; `protocolgameparse.cpp:79` | baixa | P | não |
| 16-12 | suposicao | 81 marcadores `ASSUMED(15.40)` (contagem confere) **[Fase 5: parcial: revisado em 2026-12-18]** | — | `grep -rn "ASSUMED(" src modules mods` | baixa | G | não |
| 16-13 | divergente | Restos de versão no C++ fora da lista do `versao-unica.md` **[Fase 5: feito em 2026-12-18 (offline)]** | — | `protocolcodes.cpp:33, 37, 90, 133, 140, 143, 169, 199`; `game.h:332`; `thingtype.cpp:448`; `thingtypemanager.cpp:360, 455` | baixa | P | não |
| 16-14 | existe_nao_usado | GameFeatures que ninguém lê; FIXED_FEATURES liga features mortas | — | `modules/game_features/features.lua`; amostra de 5 com 0 leituras | baixa | P | não |
| 16-15 | erro | Código morto depois de `return` em `parseMagicEffect` **[Fase 1: corrigido em 2026-12-17 (offline)]** **[Fase 5: refutado: já feito na Fase 1]** | `mapa_criaturas\0x83_*` | `protocolgameparse.cpp:1838-1851` | baixa | P | não |
| 16-16 | erro | `connect(Game, { onGameEnd = clean() })` executa `clean()` na hora e passa `nil`; `Game` não é global **[Fase 5: feito em 2026-12-18 (offline)]** | — | `modules/game_containers/containers.lua:136-138, 159-161` | baixa | P | não |
| 16-17 | otimizacao | `cycleEvent(updateDropMarker, 30)` roda sempre, mesmo sem arraste **[Fase 5: feito em 2026-12-18 (offline)]** | — | `modules/game_containers/containers.lua:85-104, 140` | baixa | P | não |
| 16-18 | otimizacao | `drawFloor` cria um vetor por andar a cada quadro e faz um `getTile` por tile; `drawCreatureInformation` percorre todas as criaturas conhecidas **[Fase 5: parcial]** | — | `src/client/mapview.cpp:175-188, 278-300` | baixa | M | não |
| 16-19 | erro | Bindings sem `meta.lua`; o `meta.lua` declara `setScheduleLastWalk` e `getLastWalkDir`, que não têm mais binding **[Fase 5: feito em 2026-12-18 (offline)]** | — | `meta.lua:741, 1172`; `src/client/luafunctions.cpp` | baixa | M | não |
| 16-20 | melhoria | Ferramentas de debug e loja custom carregadas para o jogador **[Fase 5: parcial]** | O oficial não tem | `modules/game_interface/interface.otmod:48-49`; `modules/dev_otui/dev_otui.otmod:8`; `mods/client_mods/mods.otmod` | baixa | P | não |
| 16-21 | existe_nao_usado | `src/client/shadermanager.cpp` órfão; o vcxproj cita um `format.h` que não existe **[Fase 5: feito em 2026-12-18 (offline)]** | — | `vc18/otclient.vcxproj:719`; `src/CMakeLists.txt:491` | baixa | P | não |
| 16-23 | erro | `Creature::setOutfit` sai cedo, antes de corrigir a categoria (pendência registrada, código inalterado) | — | `src/client/creature.cpp:933-953` | baixa | P | não |
| 16-24 | existe_nao_usado | 0x9D, 0xAF, 0x63 e 0x0B são lidos e descartados | `outros\0x9D, 0xAF, 0x63, 0x0B` | `protocolgameparse.cpp:851, 4843, 1215` | baixa | M | sim |
| 16-28 | melhoria | Nomes e restos menores | csv de opcodes | `protocolcodes.h:62-63, 367-368, 395, 397`; `protocolgamesend.cpp:955-962` | baixa | P | não |
| 16-30 | teste_pendente | Correções do motor HTML/CSS sem teste em jogo | — | `docs/projeto/motor-html-melhorias.md` | baixa | M | não |
| 16-N1 | divergente (NOVO) | Seis ramos de `GameMapMovePosition` nos pacotes de movimento do mapa **[Fase 5: feito em 2026-12-18 (offline)]** | `servidor_para_cliente\...\0x65_TOPROW.txt` (sem posição) | `protocolgameparse.cpp:1348, 1358, 1368, 1378, 2782, 2806` | baixa | P | não |

Correções de detalhe em relação ao relatório do auditor:
- 16-2: o leitor fica na linha 2508; o case fica na 389-390.
- 16-5: o Canary tem `Player::sendMarketLeave` (`player.cpp:2488`), mas nada o chama.
- 16-16: as linhas certas são 136-138, e não 141-143.
- 16-N1: a feature está desligada, então o comportamento está certo (o oficial não manda posição). Mesmo assim é um ramo de versão antiga, e a regra de versão única manda apagá-lo.

### Detalhe dos achados de severidade alta

**16-1, pódio de monstro (0xC2).** Ao usar um pódio de monstro, o Canary local chama `sendMonsterPodiumWindow` (`game.cpp:5312/5327`). Esse pacote manda o opcode 0xC2. O OTClient não tem enum nem case para ele e cai no `default` de `parseMessage`. O `default` registra "Unhandled opcode" e pula todos os bytes restantes, então qualquer pacote que viesse depois na mesma mensagem se perde.

Correção sugerida, em duas etapas:
1. Um leitor do 0xC2 que siga o `.txt` oficial, para que o cliente pare de perder pacotes.
2. A janela `ConfigureCreaturePodiumDialog` (QML oficial), com o envio do 0x9F (u32, u16, u8, u8, bool, bool).

A primeira etapa é pequena e já elimina o risco no parser.

## 4. Incertos (o que falta para confirmar)

- **16-9, leitores C++ duplicados por handlers Lua** (0xD9, 0xDA, 0xE4, 0xC3, 0xC7). Não conferi cada `registerOpcode` contra o leitor C++. Falta abrir os cinco módulos e ver em quais casos cada handler devolve `false`.
- **16-22, cerca de 280 imagens sem referência.** É uma busca por nome; imagens montadas por concatenação de texto dão falso positivo. Antes de apagar qualquer uma, é preciso conferir uma a uma. Sobre maiúsculas: o arquivo é `creatureInformation.otui` e o código carrega `'creatureinformation'` (`creatureinformation.lua:20`). Isso só funciona em sistema de arquivos que ignora maiúsculas; o fato está confirmado, o impacto depende da plataforma.
- **16-25, opcodes C→S nunca enviados.** A ausência de envio está certa, mas falta achar no QML e no decompilado qual ação de tela manda cada um, para separar funcionalidade que falta de telemetria.
- **16-26, `skipBytes(1)` no 0x1F.** O Canary grava `0x71` dentro do corpo do challenge (`protocolgame.cpp:1548`). O oficial lê só u32 + u8. Se esse byte não fosse pulado, o parser o leria como opcode 0x71. O skip é, portanto, um contorno para o Canary. Falta capturar tráfego do servidor oficial e ver se ele manda esse byte.
- **16-27, exceções no `packet.log`.** Não reabri o log. Falta saber se os eof de 0xDA, 0x5F e 0xD2 vêm das suítes offline (bytes errados de propósito) ou de defeito real.

## 5. Refutados

Nenhum. Todos os achados conferidos procederam, com as correções de linha listadas na seção 3.

## 6. Testes pendentes em jogo

1. Usar um pódio de monstro no Canary e ver no log se aparece "Unhandled opcode 0xC2" e se pacotes seguintes se perdem (antes e depois da correção).
2. Abrir o Prey, a Cyclopedia e a Forge portátil e conferir se o Canary responde certo ao 0xED, antes e depois de acrescentar o u8.
3. Atacar e cancelar o alvo para conferir o 0xA3 (hoje com 1 u32) e os avisos de sequência.
4. Recarregar o módulo `game_containers` com o jogo aberto: os containers não podem sumir (16-16).
5. Medir o FPS e a CPU com muitos containers abertos e sem arraste (timer de 30 ms) e com muitas criaturas na tela (16-18).
6. Percorrer as telas listadas no `versao-unica.md` como não testadas: login, mapa, contêineres, Store, Forge, Imbuing, Prey, Bosstiary, lista de personagens, barras, cooldowns, menu com Quick Loot e Browse Field, Party List e Opções de efeitos.
7. Motor HTML: reproduzir o irmão de um filho flex que não se move quando o texto muda.
