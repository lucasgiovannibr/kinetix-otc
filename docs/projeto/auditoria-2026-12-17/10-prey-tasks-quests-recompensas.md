---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Prey, Task Board, Hunting Tasks, Quest Log, Daily Reward e Calendário

Este documento é só análise: nenhum código foi alterado. Conferi lendo o código do OTClient, os `.txt` de
`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`, as funções decompiladas de
`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado\funcoes`, o QML oficial de
`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml` e as imagens do `graphics_resources.rcc`.
Nada foi testado em jogo nem offline nesta auditoria.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 10-2 | corrigido em 2026-12-17 (offline) | 0xED: `sendPreyRequest` grava u8 0x0A e `sendOpenPortableForge` u8 0x46 (`ASSUMED(15.40)`). |
| 10-3 | corrigido em 2026-12-17 (offline) | 0x5F ação 11: u16 no lugar de u8 + u8. |
| 10-10 | corrigido em 2026-12-17 (offline) | `open` e `hasTimer` lidos como `!= 0`; `needsConfirmation` continua `== 1`, que é o que o oficial faz nesse campo (140676940.c): essa parte do achado não procedia. Valor da recompensa lido como s32. |
| 10-17 | corrigido em 2026-12-17 (offline) | 0x5B com subtipo desconhecido: aviso no log e o resto da mensagem é pulado, sem exceção. |
| N-1 (NOVO) | corrigido em 2026-12-17 (offline) | 0xD0: `bool != 0` = lista completa, senão entrada única. |
| 10-1 | parcial | O C++ agora lê o 0xE3 e chama `onCloseRewardWall` (via 02-6); falta conferir em jogo que a janela fecha (Fase 2). |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 10-5 | feito em 2026-12-18 (offline) | Ocultar e fixar ficam gravados por id de quest e por personagem (`questtracking.json`, `ASSUMED(15.40)` quanto à persistência oficial); a ordenação escolhida e os filtros são reaplicados a cada 0xF0. |
| 10-1 | feito em 2026-12-18 (offline) | Conferido: o 0xE3 (`onCloseRewardWall`) esconde a janela e desliga o ouvinte do 0xED; nada a corrigir. Teste offline novo na `fase2_outfit_dialogos`. O Canary local não manda 0xE3. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 10-9 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 10-9 | feito em 2026-12-18 (offline; Canary compilado) | O cliente abre "Welcome back!" (`ReturnerRewardNotificationDialog.qml`, 560 px) quando `session.returnernotification` é `true`, antes do aviso de pagamento, com o texto oficial e a ilustração `images/premium/illustration-welcomeback.png` do rcc (copiada para `data/images/entergame`). No site, `Returner.php` decide `isreturner` e `returnernotification` pelo último login dos personagens. A regra oficial de inatividade não foi achada: os dois ficam `false` até `OT_RETURNER_INACTIVE_DAYS` ser definido. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 10-8 | feito em 2026-12-18 (offline) | `icon_tasksystem_promotionpoint.png` copiado do rcc (64 x 64, MD5 igual); o recorte `icon-promotionpoint-elite.png` saiu; a oferta Elite monta o ícone em 32 x 32 com a marca `icon-difficulty.png` do rcc em cima à direita (`TaskboardShopOffer.qml` l.139-155); o Promotion Point comum passou de 62 para 32 px. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 10-4 | feito em 2026-12-18 (offline) | Leitor C++ antigo do `0xE4` e os structs dele apagados; o pacote é lido só no Lua (`game_rewardwall`). |
| 10-13 | parcial: revisado em 2026-12-18 | Ordem e tipos conferem com o `0x5B_TASKBOARD.txt` (anotado no código); o sentido do bool não está no dump, então o `ASSUMED(15.40)` fica. |
| 10-15 | feito em 2026-12-18 (offline) | `mods/game_tasks` foi para o backup. |
| 10-20 | parcial: feito em 2026-12-18 | Fichas de Prey, Task Board, Quest Log e Reward Wall criadas, sem capturas; `daily-reward/analise.md` atualizado. |

## 1. Resumo

A área está boa no protocolo. Quase todos os pacotes batem byte a byte com o oficial: Prey (0xE7, 0xE8, 0xE9,
0xEB), Task Board (0x5B nas três abas, 0x5F menos a ação 11), Quest Log (0xF0, 0xF1, 0xD0 nos dois sentidos),
Daily Reward (0xD8, 0xD9, 0xDA, 0xDE, 0xE2, 0xE5 e 0xE4 pelo leitor Lua) e o Calendário de Aniversário
(0x5A, 0x5E). O que falta ou está errado é pequeno e localizado:

- **Protocolo:** o 0xE3 (fechar a Reward Wall) não tem leitor. O 0xED sai sem o `u8` que o oficial manda. A
  ação 11 do 0x5F grava `u8+u8` em vez de `u16`. O C++ do 0xE4 é código morto no formato antigo.
- **Telas:** no Quest Log, as marcas de oculta e fixada se perdem e os filtros não são reaplicados quando a
  lista chega de novo. O Prey Tracker é criado e atualizado, mas nunca aparece. O Event Schedule usa a data
  local. O ícone Elite da shop do Task Board foi recortado de print. Não existe o diálogo de boas-vindas
  (Returner).
- **Documentação e testes:** o Prey e o Quest Log não têm documento, ficha nem roteiro. O Task Board só foi
  testado offline. A análise do Daily Reward está desatualizada nos pontos do 0xE3 e do 0xDE.

Números da verificação dos 21 achados do auditor: **20 confirmados** (um deles com a correção sugerida
trocada, ver 10-8), **0 refutados**, **1 incerto** (10-6). Achei mais **2 novos** (N-1 e N-2).

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0xE7 PREYTIMELEFT (s→c): `u8` slot, `u16` tempo | completo | `src/client/protocolgameparse.cpp:5945` | Conferido nesta verificação. |
| 0xE8 PREYDATA (s→c) | completo | `src/client/protocolgameparse.cpp:5973-6080` | Bytes certos em todos os estados. A `option` final só chega ao Lua no estado ativo, e o bônus do estado 6 é descartado (10-11). Estado desconhecido não lê nada nem avisa. |
| 0xE9 PREYPRICES (s→c): `u32`, `u8`, `u8` | completo | `src/client/protocolgameparse.cpp:6083-6093` | Conferido. |
| 0xEB PREYACTION (c→s) | completo | `src/client/protocolgamesend.cpp:1435-1447` | Ações 2 e 5 levam `u8`; ação 4 leva `u16`. |
| 0xED REQUESTRESOURCEBALANCE (c→s): opcode + `u8` | com erro | `src/client/protocolgamesend.cpp:1449-1460` | Falta o `u8` (10-2). |
| 0x5B TASKBOARD (s→c): bounty, weekly, shop | completo | `src/client/protocolgameparse.cpp:4262-4543` | Um subtipo desconhecido gera exceção (10-17). |
| 0x5F TASKBOARD (c→s) | parcial | `src/client/protocolgamesend.cpp:1724-1765` | Ação 11 com erro (10-3); as demais ações conferidas com `1406881f0.c`. |
| 0xD0 TRACK_QUESTFLAGS (s→c) | completo | `src/client/protocolgameparse.cpp:2965-2995` | Bytes iguais. O `.txt` oficial está como "revisar". O bool é tratado como `==1` (N-1). |
| 0xD0 TRACKQUESTFLAGS (c→s): `u8 n`, `n×u16`, bool, bool | completo | `src/client/protocolgamesend.cpp:784-800` | Conferido. |
| 0xF0 QUESTLOG (s→c) e GETQUESTLOG (c→s) | completo | `protocolgameparse.cpp:3240-3253`; `protocolgamesend.cpp:975-980` | Conferido. |
| 0xF1 QUESTLINE (s→c) e GETQUESTLINE (c→s) | completo | `protocolgameparse.cpp:3255-3271`; `protocolgamesend.cpp:982-988` | Conferido com o `.txt`. |
| 0x5A REWARDMONTHDIALOG (s→c) | completo | `modules/game_anniversary/anniversary.lua:330-346` | Ordem certa. Bools lidos com `==1` e `s32` lido como `u32` (10-10). |
| 0x5E REWARDMONTHCLAIM (c→s): `u8` dia | completo | `modules/game_anniversary/anniversary.lua:284-293` | — |
| 0xDE DAILYREWARDCOLLECTIONSTATE (s→c) | completo | `protocolgameparse.cpp:5810-5814`; `game_rewardwall.lua:766-769` | Já é usado. O doc ainda diz que "ninguém usa" (10-20). |
| 0xE2 OPENREWARDWALL (s→c) | completo | `protocolgameparse.cpp:5816-5845` | Bate com `14066c730.c`. O `.txt` oficial está errado (10-21). |
| 0xE3 CLOSEREWARDWALL (s→c): só opcode | falta | `src/client/protocolcodes.h:228` ("Unused"); `modules/gamelib/protocol.lua:181` | Sem leitor (10-1). |
| 0xE4 DAILYREWARDBASIC (s→c) | completo | `modules/game_rewardwall/game_rewardwall.lua:98-147` (Lua); C++ `protocolgameparse.cpp:5847-5928` | O Lua está certo. O C++ está no formato antigo, sem uso (10-4). |
| 0xE5 DAILYREWARDHISTORY (s→c) | completo | `protocolgameparse.cpp:5930-5943` | — |
| 0xD8, 0xD9 e 0xDA (c→s) | completo | `protocolgamesend.cpp:1566-1591` | 0xDA conferido: bool, `u8 n`, `n×(u16,u8)`. |
| PreyDialog / PreyPreyPage | completo | `modules/game_prey/prey.otui:392-505` | Estrutura igual. |
| SinglePreyView (estados, reroll, lista, bônus, Automatic Bonus Reroll, Lock Prey) | verificar | `modules/game_prey/prey.lua:519-740` | Sem ficha, captura comparada nem teste em jogo (10-14). |
| Prey Tracker (mini janela) | existe sem uso | `modules/game_prey/prey.lua:799-836, 997-1030, 1099-1128` | O oficial não tem; ver 10-7 e N-2. |
| TaskboardDialog (Bounty, Weekly, Shop) | completo | `modules/game_taskboard/template/taskboard.otui:1264` | Testado só offline (10-18). |
| BountyTask* / PreferredList / WeeklyTask* | completo | `modules/game_taskboard/controller/*` | Reroll fixo em 1; bool das kill tasks suposto (10-13). |
| TaskRingPanel (Bounty Talisman) | parcial | `game_taskboard/controller/tab_bounty.lua:147-200, 303-321` | O botão de nível máximo diz "Maxed"; conferir o texto oficial `taskboard_fully_upgraded`. |
| TaskboardRewardShopDialogTab / TaskboardShopOffer / confirmação de compra | parcial | `game_taskboard/controller/tab_shop.lua:200-260` | Confirmação genérica e ícone Elite recortado de print (10-8). |
| QuestlogDialog | com erro | `modules/game_questlog/game_questlog.lua`; `styles/questlog_window.otui:3` (783x536) | Ver 10-5 e 10-6. O oficial mede 785 de largura (`QuestlogDialog.qml:9`). |
| questtrackerwidget | completo | `game_questlog.lua:281-412, 724-882` | Menu sem `tr()` (10-16). |
| RewardWallDialog | completo | `modules/game_rewardwall/*` | Testado em jogo em 2026-12-03, sem resultado caso a caso. |
| RewardMonthDialog | completo | `modules/game_anniversary/*` | Não usa `rewardmonth_hint_text`; estados do dia ASSUMED (10-19). |
| CalendarDialog (Event Schedule) | parcial | `modules/client_bottommenu/bottommenu.lua:308-455` | Data local e limites fixos (10-12). |
| TibiaCalendarDatePicker | verificar | — | Uso no oficial não identificado. |
| TibiaDailyRewardStatus | completo | `modules/client_entergame/characterlist.lua:770-773` | — |
| ReturnerRewardNotificationDialog | falta | — | Ver 10-9. |
| `mods/game_tasks` (sistema de OT server) | existe sem uso | `mods/game_tasks/*` | Sem equivalente oficial (10-15). |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 10-1 | falta | 0xE3 sem leitor: `onCloseRewardWall` nunca dispara e o resto da mensagem é pulado **[Fase 1: parcial, ver a seção Situação]** **[Fase 2: feito em 2026-12-18 (offline)]** | `pacotes 1540\servidor_para_cliente\recompensa_diaria\0xE3_CLOSEREWARDWALL.txt` | `src/client/protocolcodes.h:228`; `protocolgameparse.cpp:647-666` (default pula tudo); `modules/game_rewardwall/game_rewardwall.lua:861` | média | P | não |
| 10-2 | divergente | 0xED sai sem o `u8` (tipo de recurso) **[Fase 1: corrigido em 2026-12-17 (offline)]** | `pacotes 1540\cliente_para_servidor\tasks_quests\0xED_REQUESTRESOURCEBALANCE.txt`; `decompilado\funcoes\140684ef0.c` | `src/client/protocolgamesend.cpp:1449-1460`; `modules/game_prey/prey.lua:1151`; `modules/game_cyclopedia/game_cyclopedia.lua:398`; `modules/game_forge/game_forge.lua:134` | média | P | sim (valor do `u8`) |
| 10-5 | erro | Quest Log: ocultar e fixar se perdem e os filtros não são reaplicados quando o 0xF0 chega de novo **[Fase 2: feito em 2026-12-18 (offline)]** | `recursos-exe-1540\qml\QuestlogDialog.qml:183-226, 284-318` | `modules/game_questlog/game_questlog.lua:473-494, 660-664, 883-903` | média | M | não |
| 10-14 | teste pendente | Prey sem documento, ficha, roteiro e teste em jogo | `qml\SinglePreyView.qml` | `modules/game_prey/*`; `docs/catalogo/dados/` sem Prey | média | M | sim |
| 10-18 | teste pendente | Task Board 15.40 testado só offline | `qml\Taskboard*.qml`, `BountyTask*.qml`, `WeeklyTask*.qml` | `docs/funcionalidades/task-board/mapa.md:145-157, 190-201` | média | M | sim |
| 10-4 | erro | `parseDailyReward` em C++ está no formato antigo do 0xE4 (código morto) **[Fase 5: feito em 2026-12-18 (offline)]** | `decompilado\funcoes\14066c8d0.c`, `14066cb90.c`, `14066ca50.c` | `src/client/protocolgameparse.cpp:5847-5928`; `game_rewardwall.lua:98-147, 856-857` | baixa | P | não |
| 10-3 | divergente | 0x5F ação 11 grava `u8+u8` em vez de `u16` **[Fase 1: corrigido em 2026-12-17 (offline)]** | `decompilado\funcoes\1406881f0.c` (ação `0xb`: `+0x30` gravado por `+0x28`, o gravador de `u16`) | `src/client/protocolgamesend.cpp:1740-1743`; `src/client/game.cpp:1902-1908` | baixa | P | não |
| 10-7 | existe sem uso | Prey Tracker criado e atualizado a cada pacote, mas nunca mostrado | QML oficial sem tracker de prey (só `KillTrackerWidget`, `CreatureTrackerWidget`, `ImbuementTrackerWidget`, `questtrackerwidget`) | `modules/game_prey/prey.lua:799-836, 997-1030, 1074-1084, 1099-1128`; `prey.otui:554` | baixa | P | não |
| 10-8 | divergente | Ícone da oferta "Bonus Promotion Point (Elite Tasks)" recortado de print **[Fase 4: feito em 2026-12-18 (offline)]** | `qml\TaskboardShopOffer.qml:139-155` (elitePromotionPointComponent) | `modules/game_taskboard/const/const_tab_shop.lua:35`; `modules/game_taskboard/assets/images/icon-promotionpoint-elite.png` | baixa | P | não |
| 10-10 | erro | 0x5A: bools lidos com `==1` e `s32` lido como `u32` **[Fase 1: corrigido em 2026-12-17 (offline)]** | `recompensa_diaria\0x5A_REWARDMONTHDIALOG.txt` (r6 `s32`, r13 `bool`); `funcoes\140676940.c` | `modules/game_anniversary/anniversary.lua:331, 341, 343, 337` | baixa | P | não |
| 10-11 | divergente | Prey: a `option` final só chega ao Lua no estado ativo; o bônus do estado 6 é descartado | `funcoes\14066b9f0.c` | `src/client/protocolgameparse.cpp:5985-6080` (estado 6 em 6062-6066) | baixa | P | não |
| 10-12 | divergente | Event Schedule usa a data local e limites fixos (−1 a +11 meses) | `qml\CalendarDialog.qml:12-20, 53, 98-99` (`todayDateServer`, `minimumDate`, `maximumDate`) | `modules/client_bottommenu/bottommenu.lua:314-315, 438-452` | baixa | P | talvez (limites) |
| 10-15 | existe sem uso | `mods/game_tasks`: módulo antigo de OT server, não carregado **[Fase 5: feito em 2026-12-18 (offline)]** | sem equivalente | `mods/game_tasks/tasks.otmod` (sem autoload); `mods/game_tasks/tasks.lua:6-24`; `init.lua:171-173` | baixa | P | não |
| 10-16 | melhoria | Quest Log: navegação por sondagem (`scheduleEvent` sem cancelar); menu do tracker sem `tr()`; cabeçalho `@ todo` de 14.10 | `qml\questtrackerwidget.qml` | `modules/game_questlog/game_questlog.lua:1-7, 758, 797, 846, 1262-1338` | baixa | P | não |
| 10-17 | melhoria | 0x5B com subtipo desconhecido lança exceção e derruba o resto da mensagem **[Fase 1: corrigido em 2026-12-17 (offline)]** | `funcoes\140676cb0.c` (só trata 0, 1 e 2) | `src/client/protocolgameparse.cpp:4262-4278`; `catch` em `:671` | baixa | P | não |
| 10-13 | suposição | Reroll Token fixo em 1; o bool depois de cada kill task semanal é lido e ignorado (ASSUMED) **[Fase 5: parcial: revisado em 2026-12-18]** | `tasks_quests\0x5B_TASKBOARD.txt` | `src/client/protocolgameparse.cpp:4314, 4408` | baixa | P | sim |
| 10-19 | teste pendente | Daily Reward e Calendário: ASSUMED abertos (0xDE, estado do 0xE2, estados do dia do 0x5A, tipo→ícone), `showHint` não tratado | `qml\RewardMonthDialog.qml:15, 44, 358-367` | `docs/projeto/pendencias-1540.md:27, 33`; `anniversary.lua:20-42`; `game_rewardwall.lua:764-769` | baixa | M | sim |
| 10-20 | falta | Telas da área sem ficha no catálogo; análise do Daily Reward desatualizada **[Fase 5: parcial]** | — | `docs/catalogo/dados/` (só forge, login, market, mini-janelas, opcoes); `docs/funcionalidades/daily-reward/analise.md:28, 30` | baixa | M | não |
| 10-9 | falta | ReturnerRewardNotificationDialog não existe **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `qml\ReturnerRewardNotificationDialog.qml` | nenhuma ocorrência em `modules/` (só a Compendium, que é outra coisa) | baixa | M | sim (gatilho) |
| 10-21 | verificar (nota) | O `.txt` oficial do 0xE2 está errado; vale o decompilado | `recompensa_diaria\0xE2_OPENREWARDWALL.txt` contra `funcoes\14066c730.c` | `src/client/protocolgameparse.cpp:5816-5845` (segue o decompilado) | baixa | P | não |
| N-1 (NOVO) | divergente | 0xD0 (s→c): o oficial testa o bool com `!=0`; o OTClient faz `switch` em 0 e 1, então um valor 2 não lê nada e desalinha a mensagem **[Fase 1: corrigido em 2026-12-17 (offline)]** | `tasks_quests\0xD0_TRACK_QUESTFLAGS.txt` (`se r1 != 0`) | `src/client/protocolgameparse.cpp:2965-2995` | baixa | P | não |
| N-2 (NOVO) | existe sem uso | Rótulo "Prey Tracker" sobra na lista de botões do painel, sem botão correspondente | — | `modules/game_mainpanel/mainpanel.lua:26` | baixa | P | não |

Detalhes conferidos e correções sugeridas:

**10-1 (0xE3).** Confirmado: o opcode 227 está como "Unused" em `protocolcodes.h` e em `gamelib/protocol.lua`,
não há `case` nem `registerOpcode` em Lua. Se chegar, o `default` registra "Unhandled opcode" e pula todos os
bytes que restam, perdendo os pacotes que vinham na mesma mensagem. O Canary hoje não manda o 0xE3.
Correção: um `case Proto::GameServerSendCloseRewardWall` que chama
`g_lua.callGlobalField("g_game", "onCloseRewardWall")` sem ler campos. Corrigir também a linha do 0xE3 em
`docs/funcionalidades/daily-reward/analise.md:28`.

**10-2 (0xED).** Confirmado: `140684ef0.c` grava um `u8` (campo `+0x18`) depois do opcode, e o OTClient manda só
o opcode em `sendPreyRequest` e `sendOpenPortableForge`. O Canary lê `getByte(true)` e, como a mensagem está
vazia, cai no ramo "todos os saldos" (`protocolgame.cpp:4549-4577`). O mesmo leitor do Canary já trata os
valores de Bounty Points e Soulseals, o que indica que o `u8` é o tipo de recurso pedido. Falta saber qual
valor o oficial manda ao abrir o Prey, a Cyclopedia e a Forge. Achar quem preenche o `+0x18` no client.exe,
passar o `u8` e manter `ASSUMED(15.40)` até confirmar.

**10-5 (Quest Log).** Confirmado no código: `onQuestLog` recria todos os itens com `isPinned=false` e
`isHiddenQuestLog=nil`, ordena sempre A-Z e não chama `filterQuestList`. Como `show()` pede o 0xF0 a cada
abertura, ao reabrir a janela a ordenação do combo, a busca, "Show completed" e as marcas de oculta e fixada
são perdidas. No oficial, `controller.setHidden` e `controller.setPinned` guardam o estado. Correção: guardar
hidden e pinned por personagem (como o `questtracking.json`) e, no fim de `onQuestLog`, aplicar a ordenação
escolhida e `filterQuestList()`.

**10-14 e 10-18 (testes).** Nenhum código errado aqui: falta prova. O Prey precisa de uma pasta em
`docs/funcionalidades/prey/` com roteiro, cobrindo os estados 0 a 6, unlock, Lock Prey, Automatic Bonus Reroll e
a escolha pela lista. O Task Board já tem o roteiro em `mapa.md` §7, mas falta rodá-lo em jogo.

**Correção na sugestão do 10-8.** O auditor sugeriu trocar a imagem por
`images/skin/classic/icon-currency-elite-bountypoints.png`. Isso não bate com o oficial. O
`TaskboardShopOffer.qml` monta o Promotion Point Elite com `/images/taskboard/icon_tasksystem_promotionpoint.png`
(32x32, `mapWindowPixelPerField`) e põe por cima, no canto superior direito, `/images/taskboard/icon-difficulty.png`.
As duas imagens existem no rcc. Basta compor as duas no widget e apagar o recorte `icon-promotionpoint-elite.png`.

**10-4 (C++ do 0xE4).** O auditor marcou severidade média. Baixei para baixa, porque o `game_rewardwall` é
carregado sempre e o `onOpcode` do Lua tem prioridade (`protocolgameparse.cpp:80`). O risco só existe se o módulo
falhar. Remover o `case` e as structs `DailyReward*`, ou reescrevê-los igual ao Lua. Também confirmado: num tipo
de recompensa desconhecido, o oficial (`14066cb90.c`) não lê nada e segue o laço, enquanto o Lua para a leitura.

## 4. Incertos (o que falta para confirmar)

- **10-6 (Quest Log, "Show hidden").** O código trata a caixa como "mostrar só as ocultas"
  (`game_questlog.lua:1050-1054`). Ao desocultar uma linha com a caixa marcada, a linha some (`:620`). O QML só
  chama `controller.setShowHidden(checked)` (`QuestlogDialog.qml:306-314`), e a regra do filtro fica no C++ do
  controller. Para confirmar, falta achar `setShowHidden` e o filtro no client.exe, ou um print do oficial com a
  caixa marcada.
- **TaskRingPanel, texto "Maxed".** Falta achar `taskboard_fully_upgraded` nas traduções oficiais.
- **TibiaCalendarDatePicker.** Não sei em qual janela o oficial usa esse componente.
- **Largura do Quest Log** (785 no oficial, 783 no OTClient). Pode ser só a moldura; conferir com captura.

## 5. Refutados

Nenhum achado foi refutado. Só a correção sugerida no 10-8 estava errada: a imagem certa não é a moeda Elite
Bounty Points, e sim o Promotion Point com a marca de dificuldade por cima.

## 6. Testes pendentes em jogo

1. Prey: estados 0 a 6, unlock, reroll grátis e pago, escolha pela lista com wildcards, troca de bônus,
   Automatic Bonus Reroll, Lock Prey, saldos atualizados ao abrir (depende de 10-2).
2. Task Board: o roteiro inteiro de `docs/funcionalidades/task-board/mapa.md` §7 (Bounty, Elite, talismã,
   Preferred List, Weekly, Shop, Soulseals, trackers). Conferir em especial a recompensa de Reroll Token e o bool
   das kill tasks (10-13) e comprar uma oferta da shop (10-3).
3. Quest Log: ocultar, fixar e ordenar, depois fechar e reabrir (10-5). Marcar "Show hidden" (10-6). Navegar pelo
   tracker até a missão (10-16).
4. Daily Reward: resgate no shrine e fora dele, histórico, destaque do botão pelo 0xDE e estados 1 e 2 do 0xE2,
   anotando o resultado caso a caso (10-19).
5. Calendário de Aniversário: dias bloqueados, confirmação e timer (10-10, 10-19).
6. Event Schedule perto da meia-noite do servidor, ou com o PC num fuso diferente (10-12).
