---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---
# Auditoria 2026-12-17: Party, Team Finder, Battle List, controles de combate e PvP

Este documento é só análise: nenhum código foi alterado. Conferimos lendo o código do OTClient, os pacotes oficiais extraídos (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`), os QML oficiais (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`) e o Canary local (só leitura). Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 11-1 | parcial | O cliente manda o u8 na ação 1 (0 Market, 1 Leader, `ASSUMED(15.40)`) e a lista de preços na ação 2. O Canary ainda só alterna o tipo e ignora o u8 (adiado: depende do Canary, Fase 3). |
| 11-4 | corrigido em 2026-12-17 (offline) | 0x2D: 1º byte como bool; com lista excedida só mostra o aviso e mantém a lista da tela. |
| 11-6 | corrigido em 2026-12-17 (offline) | Desmarcar o Expert manda e seleciona o White Dove; botões de PvP sincronizados pelo 0xA7 e pelo login, sem reenviar. |
| 11-17 | corrigido em 2026-12-17 (offline) | Um só `guardBattleResize` por janela; sem reinstalar o `onResize` a cada clique. |
| 11-20 | corrigido em 2026-12-17 (offline) | Sem o intervalo mínimo de 1 s no 0x2B; `m_lastPartyAnalyzerCall` ficou sem uso em `protocolgame.h` (limpeza). |
| 11-5 | corrigido em 2026-12-17 (offline) | Feito junto com o 02-6: 0xBC consumido (sem efeito, `ASSUMED(15.40)`). |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 11-15 | feito em 2026-12-18 (offline) | "Set as primary battle list", título destacado (#DFDFDF) e ícone da lista principal, escolha gravada; limite de listas com "You cannot open more battle lists." (`MAX_BATTLE_LISTS = 5`, `ASSUMED(15.40)`); sem Premium, "You need to have Premium Time to use this feature.". |
| 11-19 | feito em 2026-12-18 (offline) | Party List só com Premium e dentro do limite de listas. No login a lista aberta é fechada sem gravar e reaberta em `onPremiumChange(true)` (o 0x9F chega depois do `onGameStart`). |
| 11-23 | feito em 2026-12-18 (offline) | Faixa do shared XP como o `TeamAssemblePage.qml`: max = floor(líder×6/5), min = floor(max×2/3); tooltip e ícone oficiais. |
| 11-33 | feito em 2026-12-18 (offline) | Atalhos sem tecla padrão: Toggle Secure Mode, PvP Mode (Dove/White Hand/Yellow Hand/Red Fist, só com Expert Mode), Attack First Target, Open secondary battle list e Show/hide party hunt analyser. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 11-26 | feito em 2026-12-18 (offline; Canary compilado) | Canary `sendTeamFinderList` (0x2D): o u16 é reservado e gravado no fim com o número de times enviados; time sem líder ou sem dados é pulado; o laço de membros usa `itt.first`. |
| 11-N1 | feito em 2026-12-18 (offline; Canary compilado) | Canary `sendLeaderTeamFinder` (0x2C): procura o líder antes de montar o pacote e grava o u16 no fim, com o líder primeiro. |
| 11-3 | feito em 2026-12-18 (offline; Canary compilado) | 0x2C sem o u8 a mais, dos dois lados: o `parseOwnTeam` (`game_social/protocol.lua`) lê u8 reset, o time, u16 n e n membros {u32, string16, u16, u8, u8}; saiu a heurística de pacote quebrado. O primeiro membro é o líder (`ASSUMED(15.40)`). |
| 11-2 | feito em 2026-12-18 (offline; Canary compilado) | 0xA3: o cliente lê o segundo u32 (significado `ASSUMED(15.40)`); o Canary grava um u32 0 a mais no perfil 15.40, e a sonda de GM `update-target` (`protocol_probe.lua`) também. |
| 11-34 | feito em 2026-12-18 (offline; Canary compilado) | Ícones de criatura no formato oficial (ver 02-1). |
| 11-1 | feito em 2026-12-18 (offline; Canary compilado) | Completado com o 13-3: o Canary passou a ler o u8 da ação 1 do 0x2B. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 11-8 | feito em 2026-12-18 (offline) | Dicas `combatpanel_*` nos dois painéis; PvP alterna `secure_mode_on/_off`; fora do Open PvP o Expert fica visível e desativado com `button-expert-disabled` do rcc, sem enviar nada. |
| 11-13 | feito em 2026-12-18 (offline) | Dicas "Show %1"/"Hide %1" com os nomes `battlelist_configure_menuentry_*`, também na Party List; `BattleIcon` = `TibiaButton` 20 x 20 com `button-grey-down/up` e o ícone deslocado 1 px nos estados afundados (`TibiaButton.qml`). |
| 11-14 | feito em 2026-12-18 (offline) | Clique direito abre o mesmo menu do botão de configuração, sem os itens inventados; 12 entradas marcáveis dos grupos com `tr()`; "(Premium feature)" em `TibiaText`. Ordem do menu `ASSUMED(15.40)`. |
| 11-16 | parcial: feito em 2026-12-18 (offline) | Altura inicial 94, mínimo 105 com filtros e 57 sem; botão de filtros desativado com a janela minimizada. **Adiado:** o brilho de fiendish, líder e minion, que pede um estado novo no `TibiaBattleListEntry` (`data/styles/components/battlelistentry.otui`). |
| 11-24 | feito em 2026-12-18 (offline) | Team Finder com os textos do `client.en.qm` (tempos, "Immediately", "Any", lista vazia, dicas de status, 4 erros do `validateTeam`, "N x Any", Update Team Settings/Unlist Team, caixa Info). Entrada direta no time `ASSUMED(15.40)`. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 11-10 | feito em 2026-12-18 (offline) | O modo de luta saiu inteiro: `sendChangeFightModes` manda só chase, secure e pvp; saíram `setFightMode`/`getFightMode`, `onFightModeChange`, o enum e as features 50 e 136 (sem renumerar). |
| 11-18 | feito em 2026-12-18 (offline) | Battle List: um passo marca a lista e há uma só reordenação 100 ms depois; os atalhos de ataque reordenam antes de ler a lista. Party List: o ciclo de 500 ms só roda com a janela visível e o jogador em party. |
| 11-35 | feito em 2026-12-18 (offline) | Cache único das atividades do Team Finder, sem chave por versão. |
| 11-25 | parcial: marcado em 2026-12-18 | A máscara 2^id não aparece no pacote, no QML nem no decompilado; ganhou `ASSUMED(15.40)`. |

## 1. Resumo

Movimento, ataque, follow, party (0xA3 a 0xA8), Join Aggression (0x8E), 0x91, 0xB5, 0xB6, 0xB7, 0xB8 e o Report (0xF2) seguem o oficial campo por campo. Os problemas se juntam em quatro grupos.

- **Bytes diferentes do oficial.** São cinco pacotes:
  - 0x2B C→S (Party Hunt Analyser): erro real no cliente.
  - 0xA3 S→C: o oficial manda 2 u32 e o cliente lê 1.
  - 0x2C S→C: o cliente espera um u8 de contagem a mais.
  - 0x2D S→C: o cliente lê a contagem sempre, mesmo quando não deve.
  - 0xBC S→C: não é tratado.

  Cliente e Canary combinam entre si, mas não falariam com um servidor no formato oficial.
- **Controles de combate.** Desligar o Expert não volta o modo para pombo. Os botões não acompanham o estado vindo do servidor. Não há nenhum tooltip nem lenshelp. O Expert do painel encolhido não faz nada. Sobra código do antigo fight mode.
- **Battle List e Party List.** Faltam os tooltips Show/Hide, o menu oficial no clique direito, "Set as primary", o limite de listas e o Premium da Party List. O `onResize` empilha closures a cada clique.
- **Team Finder.** Está todo em Lua e nunca foi testado em jogo. A fórmula do botão de faixa do shared XP é diferente da oficial, e há vários textos não oficiais.

**Números:**

| Veredito | Quantidade |
|---|---|
| Confirmados | 26 |
| Refutados | 0 |
| Incertos | 5 |
| Testes pendentes (seção 6) | 4 |
| Novos, achados nesta verificação | 2 (11-N1, 11-N2) |

Em dois achados confirmados corrigimos um detalhe: o 11-16 (a altura oficial depende de uma constante do `TibiaStyle`) e o 11-26 (o mesmo defeito existe em outra função do Canary).

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x64 GOPATH (C→S) | completo | `src/client/protocolgamesend.cpp` sendAutoWalk | u8 n + n×u8 |
| 0x65 a 0x6D GO*, 0x69 STOP (C→S) | completo | `src/client/protocolgamesend.cpp` sendWalk*, Game::stop | só o opcode |
| 0x6F a 0x72 ROTATE* (C→S) | completo | `src/client/protocolgamesend.cpp` sendTurn* | só o opcode |
| 0x73 TELEPORT (C→S) | verificar | `src/client/protocolgamesend.cpp:279`, `modules/gamelib/ui/uiminimap.lua:366` | só GM; o extrator oficial não achou a escrita (11-27) |
| 0xA0 SETTACTICS (C→S) | verificar | `src/client/protocolgamesend.cpp:618` | 3 bytes (chase, secure, pvp) como o Canary; sem `ASSUMED(15.40)`, com código morto depois do `return` (11-10, 11-11) |
| 0xA1 ATTACK / 0xA2 FOLLOW (C→S) | completo | sendAttack, sendFollow | u32, u32 |
| 0xBE CANCEL (C→S) | completo | sendCancelAttackAndFollow | só o opcode |
| 0xA3 a 0xA8 party (C→S) | completo | `modules/game_interface/gameinterface.lua:873-991` | textos do menu oficiais |
| 0xA9 DISBANDPARTY (C→S) | existe sem uso | `src/client/protocolcodes.h` | o oficial também não usa; nada a fazer |
| 0x8E JOINAGGRESSION (C→S) | completo | sendJoinAggression | u32 |
| 0x2B PARTYHUNTANALYSER (C→S) | com erro | `src/client/protocolgamesend.cpp:709-724` | 11-1 |
| 0x2C / 0x2D Team Finder (C→S) | completo | `modules/game_social/protocol.lua:17-90` | confere campo a campo |
| 0xF2 RULEVIOLATIONREPORT (C→S) | completo | `modules/game_bugreport/report.lua:270-292` | o papel das strings ainda está por confirmar (11-28) |
| 0x2B PARTYHUNTANALYSER (S→C) | parcial | `src/client/protocolgameparse.cpp:4743` | bytes certos; a trava de 1 s descarta pacotes (11-20) |
| 0x2C TEAMFINDERTEAMLEADER (S→C) | com erro | `modules/game_social/protocol.lua:122-183` | 11-3 e 11-N2 |
| 0x2D TEAMFINDERTEAMMEMBER (S→C) | parcial | `modules/game_social/protocol.lua:92-111` | 11-4 |
| 0x91 CREATUREPARTY (S→C) | completo | `src/client/protocolgameparse.cpp:2251` | u32, u8 (conferido) |
| 0xA7 SETTACTICS (S→C) | verificar | `src/client/protocolgameparse.cpp:2514` | 3×u8 sem confirmação oficial nem marcador (11-11) |
| 0xB5 SNAPBACK / 0xB6 WAIT (S→C) | completo | `src/client/protocolgameparse.cpp:2766-2776` | u8 / u16 (conferido) |
| 0xBC STOP (S→C) | falta | sem enum nem case | 11-5 |
| 0xA3 UPDATETARGET (S→C) | com erro | `src/client/protocolgameparse.cpp:2508` | 11-2 |
| 0xB7 UNJUSTIFIEDPOINTS (S→C) | completo | `src/client/protocolgameparse.cpp:1193` | 3×(u8, u8) + u8 (conferido) |
| 0xB8 PvP SITUATIONS (S→C) | completo | `src/client/protocolgameparse.cpp:1209` | u8 |
| Criatura 0x6A/0x8B (ícones, tipo 15) | com erro | `src/client/protocolgameparse.cpp:2093-2111`, 2168 | 11-34 (também é da área das mini janelas) |
| CombatControls.qml | parcial | `modules/game_inventory/inventory.lua`, `inventory.otui` | 11-6, 11-7, 11-8, 11-9 |
| battlelist.qml / BattleListEntry.qml | parcial | `modules/game_battle/battle.lua`, `data/styles/components/battlelistentry.otui` | 11-13 a 11-17 |
| Party List (battlelist com isPartyView) | parcial | `modules/game_partylist/partylist.lua` | 11-18, 11-19 |
| PartyHuntWidget.qml | parcial | `modules/game_analyser/classes/PartyHuntAnalyser.lua` | 11-21, 11-22 |
| TeamAssemblePage / TeamJoinPage / TibiaTeamFinderStatus | parcial | `modules/game_social/tab_assemble.lua`, `tab_join.lua` | 11-23, 11-24 |
| unjustifiedpointswidget.qml | completo | `modules/game_unjustifiedpoints/` | falta só o teste de PvP em jogo |
| ReportViolationDialog.qml | completo | `modules/game_bugreport/` | partes vistas só offline (11-32) |
| Atalhos oficiais de combate, PvP e Battle List | falta | só `battle.lua:1458`, `partylist.lua:581`, `gameinterface.lua:239` | 11-33 |
| game_playerdeath | verificar | `modules/game_playerdeath/playerdeath.lua` | não comparado com o QML nesta auditoria |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 11-1 | erro | 0x2B C→S: a ação 1 sai sem o u8, e a lista de preços só sai com `action == 3`, mas PRICEVALUE vale 2 **[Fase 1: parcial, ver a seção Situação]** **[Fase 3: feito]** | `...\pacotes 1540\cliente_para_servidor\party_team\0x2B_PARTYHUNTANALYSER.txt` (r1==1: u8; r1==2: u16 + u16/u64) | `src/client/protocolgamesend.cpp:715`; `src/client/const.h:1089` | alta | P | sim |
| 11-2 | divergente | 0xA3 S→C: o oficial manda u32 + u32, o cliente lê 1 u32 **[Fase 3: feito]** | `...\servidor_para_cliente\outros\0xA3_UPDATETARGET.txt` | `src/client/protocolgameparse.cpp:2508-2512`; Canary `sendCancelTarget` (8416) manda 1 u32 | alta | P | sim |
| 11-3 | divergente | 0x2C S→C: o cliente lê um u8 de contagem a mais depois do líder **[Fase 3: feito]** | `...\servidor_para_cliente\party_team\0x2C_TEAMFINDERTEAMLEADER.txt` (u16 N; N×{u32, str, u16, u8, u8}) | `modules/game_social/protocol.lua:122-183`; Canary `sendLeaderTeamFinder` `addByte(count)` | alta | P | sim |
| 11-34 | divergente | Criatura: o ícone sem o bool, sem a lista extra e sem o tipo 15 do 0x8B **[Fase 3: feito]** | `docs/funcionalidades/mini-janelas/battle-party.md` (FUN_1406571a0, FUN_14065f5c0) | `src/client/protocolgameparse.cpp:2093-2111` e 2168 (só até o case 14) | alta | M | sim |
| 11-4 | divergente | 0x2D S→C: o u16 é lido mesmo com o 1º byte ≠ 0 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\party_team\0x2D_TEAMFINDERTEAMMEMBER.txt` (se r1 == 0: u16...) | `modules/game_social/protocol.lua:92-94` | média | P | não |
| 11-5 | falta | 0xBC STOP S→C sem tratamento; cai no default e descarta o resto da mensagem **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\movimento_combate\0xBC_STOP.txt` (só o opcode) | `src/client/protocolgameparse.cpp:647-666` | média | P | não |
| 11-6 | erro | Desligar o Expert não manda o pombo; os botões PvP e as mãos não refletem o 0xA7 nem o login **[Fase 1: corrigido em 2026-12-17 (offline)]** | `CombatControls.qml` buttonExpert `onCheckedChanged` → `onPvPModeDoveRequested` | `modules/game_inventory/inventory.lua:96-102`, 352-358, 472-483 | média | P | não |
| 11-8 | divergente | Nenhum tooltip nem lenshelp nos controles; fora do Open PvP o Expert some em vez de ficar desativado **[Fase 4: feito em 2026-12-18 (offline)]** | `CombatControls.qml` (tooltipText `combatpanel_*`, `button-expert-disabled.png`) | `modules/game_inventory/inventory.otui` (só "Open purse"); `inventory.lua:366-383` | média | P | não |
| 11-13 | divergente | Filtros da Battle List com tooltip fixo "Hide ..." em vez de "Show %1" / "Hide %1" **[Fase 4: feito em 2026-12-18 (offline)]** | `battlelist.qml:147-148` | `modules/game_battle/battle.otui:167-222` | média | P | não |
| 11-14 | divergente | O clique direito abre um menu inventado, sem `tr()` **[Fase 4: feito em 2026-12-18 (offline)]** | `battlelist.qml:104,128,338` (`onShowConfigurationMenu`) | `modules/game_battle/battle.lua:375-388` | média | P | não |
| 11-15 | falta | Sem "Set as primary", sem título destacado e sem limite de listas **[Fase 2: feito em 2026-12-18 (offline)]** | `battlelist.qml:26` (`highlightCaption`); `battlelist_make_primary`, `battlelist_can_not_open_more` | `modules/game_battle/battle.lua` (nada de "primary") | média | M | não |
| 11-17 | erro | `restrictResize` põe um wrapper novo de `onResize` a cada clique no filtro e a cada maximizar **[Fase 1: corrigido em 2026-12-17 (offline)]** | não se aplica | `modules/game_battle/battle.lua:261-276`, 328, 392, 405, 1517-1562 | média | P | não |
| 11-19 | falta | Party List sem a exigência de Premium e fora do limite de listas **[Fase 2: feito em 2026-12-18 (offline)]** | `battlelist_party_lenshelp`, `buttonbar_lenshelp_party` | `modules/game_partylist/partylist.lua` (nada de "premium") | média | M | não |
| 11-20 | erro | Party Hunt Analyser descarta o 0x2B que chega menos de 1 s depois do anterior **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\party_team\0x2B_PARTYHUNTANALYSER.txt` (S→C) | `src/client/protocolgameparse.cpp:4743-4788` | média | P | não |
| 11-22 | falta | O líder nunca manda os preços (ação 2); ninguém chama `sendPartyAnalyzerPriceValue` | `decompilado/funcoes/140687d00.c` | `src/client/game.cpp:1178-1186` | média | M | sim |
| 11-23 | divergente | Faixa do shared XP: o oficial usa max = floor(nível×6/5) e min = floor(max×2/3); o nosso usa ceil(×2/3) e floor(×3/2), com outro tooltip e outro ícone **[Fase 2: feito em 2026-12-18 (offline)]** | `recursos-exe-1540\qml\TeamAssemblePage.qml:102-118` | `modules/game_social/tab_assemble.lua:271-280` | média | P | não |
| 11-26 | erro | Canary `sendTeamFinderList`: `return` depois de já ter escrito a contagem; conta os membros com `it.first` (o líder) em vez de `itt.first` **[Fase 3: feito]** | `...\party_team\0x2D_TEAMFINDERTEAMMEMBER.txt` | Canary `protocolgame.cpp:3917-3945` | média | P | sim |
| 11-33 | falta | Faltam os atalhos oficiais Toggle Secure Mode, Set PvP Mode, Attack First Target, Open secondary battle list e Party Hunt Analyser **[Fase 2: feito em 2026-12-18 (offline)]** | `client.en.qm` `label_gameactionidentifier_*` | `Keybind.new` só em `battle.lua:1458`, `partylist.lua:581`, `gameinterface.lua:239` | média | M | não |
| 11-7 | existe sem uso | O Expert do painel encolhido chama `expertMode()`, que sai na hora; no oficial ele fica oculto e aparece o `smallButtonSecureMode` | `CombatControls.qml:56-87` (MINIMIZED) | `modules/game_inventory/inventory.lua:472-477`; `inventory.otui:484-494` | baixa | P | não |
| 11-10 | melhoria | Restos do fight mode: código morto em `sendChangeFightModes`, `setFightMode` no login, constantes FightOffensive/Balanced/Defensive, features `GamePVPMode` e `GameTacticsWithoutFightMode` **[Fase 5: feito em 2026-12-18 (offline)]** | `CombatControls.qml` (sem fight mode) | `src/client/protocolgamesend.cpp:618-636`; `modules/game_inventory/inventory.lua:342`; `modules/gamelib/const.lua:98-100`; `modules/game_features/features.lua:49,104` | baixa | P | não |
| 11-16 | divergente | Alturas mínima e inicial diferentes; o botão de filtros não fica desativado com a janela minimizada; falta o brilho de fiendish, líder e minion **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `battlelist.qml:12,14` (inicial 75; mínima 48 + `widgetWithScrollBarMinContentHeight`); `BattleListEntry.qml` (Glow) | `modules/game_battle/battle.lua:268-275`, 390 | baixa | M | não |
| 11-18 | otimizacao | A Battle List percorre e reordena tudo a cada passo; a Party List faz `refresh` a cada 500 ms **[Fase 5: feito em 2026-12-18 (offline)]** | não se aplica | `modules/game_battle/battle.lua:2207-2250`; `modules/game_partylist/partylist.lua:370` | baixa | M | não |
| 11-21 | divergente | Menu do Party Hunt Analyser com "Use %s Prices" em vez de `partyhunt_set_loot_type_*`; faltam os tooltips de balanço e de membros acima do limite | `PartyHuntWidget.qml:160-200` | `modules/game_analyser/classes/PartyHuntAnalyser.lua:450-480` | baixa | P | não |
| 11-24 | divergente | Team Finder: textos de botão, erros, caixa Info, linha "x Any", lista vazia e tooltips de status não oficiais; entrar e sair por menu **[Fase 4: feito em 2026-12-18 (offline)]** | `TeamAssemblePage.qml`, `TeamJoinPage.qml`, `TibiaTeamFinderStatus.qml` | `modules/game_social/tab_assemble.lua`, `tab_join.lua:140-180` | baixa | M | não |
| 11-25 | suposição | A máscara de vocações 2^id é convenção nossa e não tem `ASSUMED(15.40)` **[Fase 5: parcial: marcado em 2026-12-18]** | 0x2C/0x2D (u8 sem significado) | `modules/game_social/data.lua:9-17` | baixa | P | sim |
| 11-35 | melhoria | `game_social` faz o cache por `getClientVersion()` num cliente de versão única **[Fase 5: feito em 2026-12-18 (offline)]** | não se aplica | `modules/game_social/data.lua:187` | baixa | P | não |
| 11-N1 (NOVO) | erro | Canary `sendLeaderTeamFinder`: se o líder não é achado, faz `return` depois de montar meio pacote, e a janela do líder não recebe nada (mesmo padrão do 11-26) **[Fase 3: feito]** | `...\party_team\0x2C_TEAMFINDERTEAMLEADER.txt` | Canary `protocolgame.cpp:3978-4060` (`if (!leader) return;`) | baixa | P | sim |
| 11-N2 (NOVO) | melhoria | `readMembers` tem uma heurística para um layout "quebrado" do Canary que não existe mais (hoje o Canary escreve o u8 separado), e ela erra se o byte baixo do tamanho do nome for 0 | não se aplica | `modules/game_social/protocol.lua:118-160` | baixa | P | não |

### Detalhe dos achados de severidade alta

**11-1 (0x2B C→S).** O oficial escreve o u8 da ação. Na ação 1 vem mais um u8 com o tipo de preço. Na ação 2 vêm um u16 n e n pares (u16 item, u64 preço). O cliente só monta a lista quando `action == 3`, mas `PARTYANALYZERACTION_PRICEVALUE` vale 2. Por isso a ação 2 sai sem o u16. O Canary (`parsePartyAnalyzerAction`) lê o u16 e os pares, e então lê fora do pacote. A ação 1 também sai sem o u8, e o Canary hoje só alterna o tipo.

Correção:
- no cliente, trocar a condição para `action == 2`;
- na ação 1, escrever o u8 do tipo (Leader ou Market);
- no Canary, ler esse u8.

O 11-22 depende deste.

**11-2 (0xA3 S→C).** O decompilado lê dois u32, em +0x18 e +0x1c. O cliente e o Canary usam um só. Com um servidor no formato oficial, os 4 bytes que sobram viram o próximo opcode. Correção: ler e mandar `u32 alvo, u32 sequência`, nos dois lados ao mesmo tempo. O significado dos campos fica `ASSUMED(15.40)`.

**11-3 (0x2C S→C).** No oficial, depois da estrutura do time vem um u16 N e N entradas {u32, string, u16, u8, u8}, com o líder incluído. O cliente lê o u16, o líder e depois um u8 de contagem, que o Canary escreve (`msg.addByte(count)`). Com o layout oficial, o 1º byte do id do 2º membro vira essa contagem. Com só o líder, o cliente lê além do fim do pacote. Correção: um laço único de N entradas no cliente e no Canary, e retirar a heurística do 11-N2.

**11-34 (ícones de criatura).** Afeta a Battle List, a Party List e os ícones de status. O oficial tem um bool por ícone, uma lista extra u8 n×u8 e o tipo 15 no 0x8B. O cliente não tem nenhum dos três, e o Canary combina com o cliente. É a etapa 7 aberta em `docs/funcionalidades/mini-janelas/analise.md`. A correção é mudar cliente e Canary juntos.

## 4. Incertos (o que falta para confirmar)

- **11-9:** stand, follow, pombo e mãos usam as folhas `data/images/inventory/buttons_general.png` e `data/images/game/combatmodes/*.png`, e não as imagens oficiais separadas (`button-stand-up.png`, `button-combat-dovemode-up.png`...). Falta comparar pixel a pixel com o `graphics_resources.rcc` para saber se o recorte é igual. A troca pelas oficiais é recomendada mesmo assim.
- **11-11:** o layout de 3 bytes do 0xA0 e do 0xA7 vem do Canary. O extrator oficial deixou os dois como "somente opcode", sem função achada. Falta achar no `client.exe` quem monta o 0xA0 e quem lê o 0xA7. Que falta o marcador `ASSUMED(15.40)` no código está confirmado.
- **11-12:** ligar o Secure Mode chama `g_game.cancelAttack()` (`modules/game_inventory/inventory.lua:438-453`), e o login reaplica o `LastCombatControls` salvo por cima do 0xA7. O QML não cancela o ataque. Falta ver se o C++ oficial ou o servidor cancela, e se as táticas ficam guardadas no servidor.
- **11-27:** 0x73 TELEPORT. O oficial ficou como "revisar" (função 140684fa0, sem escrita achada). Falta ler o assembly para saber se ele escreve a posição de 5 bytes.
- **11-28:** 0xF2. O decompilado reaproveita a mesma variável nas três strings, e não dá para saber qual é o comentário e qual é a tradução. O doc `docs/funcionalidades/denuncias-e-menus/implementacao.md` se contradiz (linhas 50 e 167). Falta confirmar a ordem no assembly e corrigir o doc.

## 5. Refutados

Nenhum achado foi refutado. Dois tiveram um detalhe corrigido:
- **11-16:** a altura mínima oficial é `48 + TibiaStyle.widgetWithScrollBarMinContentHeight`, e o valor da constante não foi conferido. Os números 57 e 105 do auditor ficam como prováveis.
- **11-26:** o mesmo defeito de `return` no meio do pacote também existe em `sendLeaderTeamFinder` (11-N1).

## 6. Testes pendentes em jogo

- **11-29:** PvP, fase 5 de `docs/funcionalidades/combate-pvp/blocos.md`. Precisa de 2 ou 3 personagens e dos tipos de mundo. Cobre Expert Mode, Join Aggression, shared XP, caveiras e o widget de Unjustified Points.
- **11-30:** Team Finder. Até hoje só foi testado com pacotes simulados. Falta ver em jogo o canal do time, a expiração e a Ignore List do Canary. Os achados 11-3, 11-4, 11-26 e 11-N1 devem aparecer nesse teste.
- **11-31:** linhas novas da Battle List e da Party List (`TibiaBattleListEntry`). Foram vistas só na suíte offline `minijanelas`; é a etapa 9 de `docs/funcionalidades/mini-janelas/analise.md`.
- **11-32:** Report. Ainda não foram vistos em jogo: o Report Name de hireling, os avisos da janela, a espera de 10 min e o "Report Text" pelo menu do item.
- Depois de corrigir: os controles de combate (Expert desligado volta ao pombo; botões seguem o 0xA7 no login), o 0x2B (o líder manda os preços e o servidor aplica) e o 0xA3 com 8 bytes.
