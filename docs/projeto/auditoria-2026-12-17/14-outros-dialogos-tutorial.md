---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Diálogos do servidor, avisos, tutorial, denúncias, painéis e barra lateral

Este documento é só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient, o código do Canary local e as fontes oficiais (pacotes 1540, funções decompiladas do client.exe, QML extraído e client.en.qm). Nada foi testado em jogo.

Fontes oficiais usadas:

- Pacotes: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540\` (`servidor_para_cliente\outros\`, `cliente_para_servidor\outros\`).
- Decompilado: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado\funcoes\`.
- QML: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml\`.
- Canary (só como referência de comportamento do servidor): `D:\OT SERVER\meu-server\canary\canary-main\src\server\network\protocol\protocolgame.cpp`.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 14-1 | corrigido em 2026-12-17 (offline) | 0xED S→C lê o u8 extra no tipo 0x5A e o u32 extra no 0x50 e passa o extra a `onServerError` (`ASSUMED(15.40)` no significado). A janela genérica é o 14-2 (Fase 2). |
| 14-3 | corrigido em 2026-12-17 (offline) | 0x1A: `canReportBugs = (byte == 0)`. |
| 14-10 | corrigido em 2026-12-17 (offline) | Feito junto com o 02-6: 0x01, 0x02, 0x04 e 0x05 consumidos. |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 14-2 | feito em 2026-12-18 (offline) | Módulo novo `game_resultdialog`: mensagem do 0xED sem dono abre uma caixa "Message" (`ASSUMED(15.40)` no título), uma por vez; Prey e Reward Wall marcam a mensagem que já mostram (`markHandled`). |
| 14-6 | parcial: feito em 2026-12-18 (offline) | 0x86 `sendConfigureShowOffSocket` (posição `ASSUMED(15.40)`, u16 item, u8 stackpos) e opção "Customise Podium" no menu. Por ora só no Podium of Renown (35973/35974, `ASSUMED(15.40)`): nos outros pódios o Canary responde 0xC2, que o cliente ainda não lê. Adiado, depende do Canary (0xC2, Fase 3). |
| 14-7 | feito em 2026-12-18 (offline) | 0xFF `sendGatherAll` (posição `ASSUMED(15.40)`, u16 item, u8 stackpos) e opção "Collect all" na Reward Chest (19250, `ASSUMED(15.40)`), o mesmo item que o Canary aceita. |
| 14-16 | feito em 2026-12-18 (offline) | Módulo novo `game_playerguide`: mini janela e botão; no level up mostra por 15 s as magias novas, separadas em disponíveis e a aprender (0x2E lido depois de 500 ms, `ASSUMED(15.40)`). Sem fonte: as entradas desbloqueadas e os popups dos níveis 9, 10 e 20 vêm das notícias do Player Guide. |
| 14-17 | feito em 2026-12-18 (offline) | Módulo novo `game_lenshelp`: botão, cursor de lupa, caixa com título e texto (155 chaves do `client.en.qm`), tabela de widgets e objetos do mapa. Saída com clique ou Esc `ASSUMED(15.40)`. Sobra C++: `ThingType::m_lensHelp` é `uint8_t` e corta os ids 1000..1112 (o Lua aceita as duas formas). |
| 14-20 | feito em 2026-12-18 (offline) | Dicas do tutorial 1, 3-11, 13 e 14 conforme o `client.exe` (Arrival in Thais com uma imagem só; Welcome to Tibia com mapa, zoom, arraste e pino). Posição do pino por ajuste linear `ASSUMED(15.40)`. |
| 14-21 | feito em 2026-12-18 (offline) | Popup de Dawnport com as 3 páginas (Vocations, Combat, Loot and Gold), Back/Next/Ok e animação dos cartões. Só existe a API `showDawnportPopup()`: o gatilho não foi achado. Cena dos cartões simplificada. |
| 14-22 | feito em 2026-12-18 (offline) | Marcadores, caixa verde em 12 posições, filtros de mouse em volta do alvo e cursor animado do tutorial, como o QML (que não escurece a tela). Uso por API. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 14-4 | feito em 2026-12-18 (offline; Canary compilado) | 0xE6: saíram o `sendBugReport` em C++ (categoria 3 fixa) e o binding `g_game.reportBug`; o `bugreport.lua` grava a categoria escolhida, e o Typo (1) grava duas strings vazias (`ASSUMED(15.40)`: o `BugReportDialog.qml` não tem campos para elas). Limite de texto 1024 (`BugReportDialog.qml`). O `parseBugReport` do Canary lê as duas strings do Typo. |
| 14-6 | feito em 2026-12-18 (offline; Canary compilado) | Com o leitor do 0xC2 (02-4), "Customise Podium" aparece em todo pódio: o servidor responde 0xC8 modo 5 no Podium of Renown e 0xC2 nos de Tenacity e Vigour. |
| 14-15 | parcial: feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 14-23 | adiado (parte 2) | Ver "Situação depois da Fase 3, parte 2". |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 14-15 | parcial: feito em 2026-12-18 (offline; Canary compilado) | Bytes do 0x75 conferidos caso a caso no `1406717b0` (13 e 14 com s32). Cliente: banners pelo `InfoBannerWrapper.qml`/`InfoBannerIcon.qml` com os textos `info_banner_*`: outfit, addon e montaria separados, nível 20 como promoção, skill pelos ids do fio oficial (1 a 8), Bestiário/Bosstiário, quest, conquista e título (sem nome, sem banner), Attack Stopped, weekly "Any creature", bounty, proficiência, magia desbloqueada (tipo 13); fila de até 5 banners sem repetidos. Canary: `ProtocolGame::sendGameEvent` para os tipos 3 e 7 a 16, `player:sendGameEvent` no Lua e envio automático em `addOutfit`, `addOutfitAddon`, `addMount`, `addTitle` e `learnSpell`; o id da skill no tipo 5 passou do `CipbiaSkills_t` para o id do fio oficial. **Ficou:** sem regra no Canary para líder morto (14) e área/subárea (15/16); quest, bounty, weekly, bosstiary e proficiência ainda não chamam `player:sendGameEvent`; títulos automáticos (`checkAndUpdateNewTitles`) sem banner; Promotion Unlocked sem tipo conhecido. `ASSUMED(15.40)`: ordem dos kinds do cosmético, u16 do bounty como raça. |
| 14-23 | adiado | Sem fonte do gatilho: no `client.exe` os diálogos Nagging, Survey e ShowImage saem de ações internas (`SHOW_NAGGING_DIALOG`, `OPEN_URL_SURVEY`, `handleShowImageDialogGameAction`) e não foi achado o pacote ou evento do servidor que as dispara (procurado nos `.txt` de `pacotes 1540` e nas strings). Os casos 4, 0xB, 0xC e 0xF do 0x75 podem ser isso, sem confirmação. O Important Balancing usa um JSON local do rcc, mas não se sabe quando o oficial o mostra. Falta o Ghidra nessas funções. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 14-12 | feito em 2026-12-18 (offline) | Modal pelo `ServerModalDialog.qml`: lista de 3 a 10 linhas de 16 px (`modalChoiceListHeight`), cores por tokens, sem hover vermelho, moldura `1pixel-down-frame` com a barra de rolagem por dentro, botões de 20 px. |
| 14-14 | refutado | Feito na Fase 3, parte 2: `infobanner.lua` usa os textos `info_banner_*` do `InfoBannerWrapper.qml` por `tr()`. |
| 14-18 | feito em 2026-12-18 (offline) | Setas da sidebar `SidebarArrowButton` (9 x 27) com as 12 imagens `button-sidebar-*` do rcc; dicas "Open new sidebar"/"Close this sidebar" e, desativadas, as dos motivos (num widget por cima, porque widget desativado não recebe hover). |
| 14-19 | feito em 2026-12-18 (offline) | Tabela `BUTTON_BAR_TOOLTIPS` em `game_mainpanel` com os pares `buttonbar_*_open/_close_tooltip`; `setOn` troca a dica pelo estado; sem os atalhos entre parênteses. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 14-27 | feito em 2026-12-18 (offline) | `terminate()` do `topmenu.lua` cancela o `fpsEvent`. |

## 1. Resumo

O protocolo desta área está quase todo alinhado. Os pacotes 0x0B, 0x18, 0x1A, 0x1B, 0x1D/0x1E, 0x63, 0x81, 0x96, 0x97, 0x98 e 0xFA são lidos com os mesmos bytes do oficial. As janelas de editar texto/lista e a denúncia (0xF2) estão bem feitas.

Os problemas principais:

- **0xED (mensagem de resultado do servidor) não tem janela genérica.** Só Prey e Reward Wall escutam. Mensagens como "Not enough capacity" da Reward Chest e o resultado do imbuement somem. Além disso, o leitor ignora dois campos condicionais do oficial (tipos 0x5A e 0x50), o que desalinharia a leitura se o servidor mandar esses tipos.
- **0x1A (bug report permitido) tem o sentido invertido** e nenhuma tela usa o valor.
- **Janela modal (0xFA)** funciona, mas difere do oficial em 6 pontos (mínimo de linhas, corte de texto, hover vermelho, HTML, atraso).
- **Bug Report**: limite de 1000 caracteres (oficial 1024), sem o estado "Currently not available" e sem as duas strings da categoria Typo.
- **Pacotes cliente → servidor nunca enviados**: 0x86 (Customise Podium), 0xFF (collect da Reward Chest), 0x63 (resposta ao probe), 0xC1 e 0x1C.
- **Funcionalidades inteiras ausentes**: Player Guide (widget lateral), modo Lens Help, overlays do tutorial, páginas animadas Combat/Loot, dicas 7-10 e 13, diálogos Nagging/Survey/Balancing/ShowImage.
- **Textos**: Info Banners, tooltips da barra de botões e da sidebar diferem do client.en.qm.

Números da verificação: **24 confirmados**, **0 refutados**, **3 incertos**, **0 novos**. Há ainda 3 testes pendentes em jogo.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0xFA SHOWMODALDIALOG (S→C) | completo | `src/client/protocolgameparse.cpp:3350-3384` | Bytes iguais ao .txt (u32, str, str, u8 n {str,u8}, u8 n {str,u8}, u8, u8, bool). Ordem escape/enter igual à do Canary (`protocolgame.cpp:9946-9948`). O byte priority é ignorado na tela. |
| 0xF9 ANSWERMODALDIALOG (C→S) | completo | `src/client/protocolgamesend.cpp:1000-1008` | u32, u8, u8. Sem escolha manda 0xFF (ver 14-13). |
| 0xED SHOWRESULTDIALOG (S→C) | com erro | `src/client/protocolgameparse.cpp:6226-6231` | Lê só u8 + string; o oficial lê mais um campo nos tipos 0x5A e 0x50. Sem janela genérica. |
| 0x96 EDITTEXT (S→C) | completo | `src/client/protocolgameparse.cpp:2279-2302`, `modules/game_textwindow/textwindow.lua` | Igual. |
| 0x97 EDITLIST (S→C) | completo | `src/client/protocolgameparse.cpp:2304-2311` | Igual. |
| 0x89 EDITTEXT / 0x8A EDITLIST (C→S) | completo | `src/client/protocolgamesend.cpp:494-511` | Igual. |
| 0x81 TEXTFORREPORT (S→C) | completo | `src/client/protocolgameparse.cpp:1221-1229`, `modules/game_bugreport/bugreport.lua:61` | Igual. |
| 0x9D GETTEXTFORREPORT (C→S) | completo | `src/client/protocolgamesend.cpp:524-532` | Igual ao decompilado (posição + u16 + u8). |
| 0xF2 RULEVIOLATIONREPORT (C→S) | completo | `modules/game_bugreport/report.lua:313-335` | Igual. |
| 0xE6 BUGREPORT (C→S) | parcial | `modules/game_bugreport/bugreport.lua:72-92` | Categoria 0 (Map) com posição está certa; falta o par de strings da categoria 1 (Typo). |
| 0x1A BUGREPORTSALLOWED (S→C) | com erro | `src/client/protocolgameparse.cpp:747-751` | Byte certo, sentido invertido, sem uso. |
| 0x1D PING / 0x1E PINGBACK (S→C e C→S) | completo | `src/client/protocolgameparse.cpp`, `src/client/game.cpp:241-262`, `src/client/protocolgamesend.cpp:129-145` | Funciona. Sobra o ramo morto GameExtendedClientPing. |
| 0x1C CONNECTION_PINGBACK (C→S) | falta | inexistente | Gatilho desconhecido; o Canary também não trata. |
| 0x14 QUITGAME (C→S) | completo | `src/client/protocolgamesend.cpp:122-127` | Igual. |
| 0x63 CLIENTCHECK (S→C) | completo | `src/client/protocolgameparse.cpp:4843-4849` | Lê u32 + bytes e descarta. |
| 0x63 CLIENTCHECK (C→S) | falta | inexistente | Nunca responde ao probe. |
| 0xC1 CLIENTDETAILS (C→S) | falta | inexistente | Conteúdo da string não conferido. |
| 0x86 CONFIGURE_SHOW_OFF_SOCKET (C→S) | falta | inexistente | Sem opção "Customise Podium". |
| 0xFF GATHER_ALL (C→S) | falta | inexistente | Collect da Reward Chest. |
| 0x01, 0x02, 0x04, 0x05 (S→C) | falta | sem case; cai no default de `src/client/protocolgameparse.cpp:647-663` | Só em gravação de sessão; o default descarta o resto da mensagem. |
| 0x0B READYFORSECONDARYCONNECTION (S→C) | parcial | `src/client/protocolgameparse.cpp:1215-1219` | Lê e descarta. |
| 0x18 SESSIONENDINFORMATION (S→C) | parcial | `src/client/game.cpp:145-148`, `modules/client_entergame/characterlist.lua:524-527` | O motivo é ignorado. |
| 0x1B SHOWMULTIOFFLINETRAININGDIALOG (S→C) | completo | `src/client/protocolgameparse.cpp:753-756` | Igual. |
| 0x98 SHOWGAMENEWS (S→C) | existe sem uso | `src/client/protocolgameparse.cpp:4851-4857` | Lê u32 + u8 (oficial u32 + bool) e descarta (TODO). |
| 0xDC TUTORIALHINT (S→C) | verificar | `src/client/protocolgameparse.cpp:3212-3216` | Lê u8 como o Canary manda; o .txt oficial diz "somente opcode". |
| ServerModalDialog.qml | parcial | `modules/game_modaldialog/modaldialog.lua`, `modaldialog.html` | Ver 14-12. |
| BugReportDialog.qml | parcial | `modules/game_bugreport/report.otui`, `bugreport.lua` | Limite 1000 e sem "Currently not available". |
| TibiaMessageDialog / GenericConfirmWithDontShowAgainDialog | verificar | `modules/corelib/ui/uimessagebox.lua` | Caixa genérica existe; medidas e variante "não mostrar de novo" não conferidas. |
| NaggingMessageDialog, SurveyInvitatioDialog, ImportantBalancingMessageDialog, ShowImageDialog | falta | inexistente | Origem dos dados desconhecida. |
| InfoBanner / Wrapper / Icon | parcial | `modules/game_notifications/controllers/infobanner.lua` | Tempos e animação iguais; textos e tipos divergem. |
| DawnportTutorialPopup + animações Combat/Loot | parcial | `modules/game_tutorial/template/html/tutorial.html` | Só a página de vocações. |
| TutorialHintDialog | parcial | `modules/game_tutorial/controller/tutorial_controller.lua:240-262` | Faltam dicas 7-10 e 13 e o mapa com pin. |
| Overlays, marcadores e cursor do tutorial | falta | inexistente | |
| PlayerGuideWidget | falta | só a aba em `modules/game_compendium/game_compendium.lua:15` | |
| SidebarManager | parcial | `modules/game_interface/gameinterface.otui:391-450`, `gameinterface.lua` | Imagem não oficial, sem tooltips oficiais. |
| ButtonBarPanel / NewsButton | parcial | `modules/game_mainpanel/mainpanel.lua` e `addToggleButton` de cada módulo | Tooltips diferentes; sem destaque de notícias, Lens Help e Player Guide. |
| LenshelpTemplate (modo Lens Help) | falta | inexistente | |
| TibiaGuiHelp | completo | `data/styles/components/guihelp.otui` | |
| ProgressWidget (XP Analyser) | parcial | `modules/game_analyser/classes/XPAanalyser.lua:400-413` | Tooltip sem tr() e sem "Target XP Per Hour:". |
| game_htmlsample | existe sem uso | `modules/game_htmlsample/` | Amostra não carregada. |

Amostragem feita: li os .txt oficiais de 0x1A, 0x18, 0x63, 0x96, 0x98, 0xFA, 0xDC e 0x04 e os leitores correspondentes no OTClient. As linhas "completo" de 0xFA, 0x63 e 0x98 batem byte a byte.

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 14-2 | falta | 0xED sem janela genérica: mensagens do servidor se perdem **[Fase 2: feito em 2026-12-18 (offline)]** | Canary `protocolgame.cpp:10600, 10608` (manda 0xED); `qml/TibiaMessageDialog.qml` | `modules/game_prey/prey.lua:951`, `modules/game_rewardwall/game_rewardwall.lua:603`; nenhum outro `onServerError` | alta | P | não |
| 14-1 | erro | 0xED não lê o u8 extra (tipo 0x5A) nem o u32 extra (tipo 0x50) **[Fase 1: corrigido em 2026-12-17 (offline)]** | `decompilado\funcoes\14066c4f0.c` (if bVar2==0x5a lê u8; else if 0x50 lê u32) | `src/client/protocolgameparse.cpp:6226-6231` | média | P | não |
| 14-3 | erro | 0x1A com sentido invertido e sem uso em tela **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0x1A_BUGREPORTSALLOWED.txt` (u8); Canary `protocolgame.cpp:8889-8890` "0x01 = DISABLE"; `qml/BugReportDialog.qml:81-99` | `src/client/protocolgameparse.cpp:749` (`canReportBugs = u8 > 0`), `:720,742`; `canReportBugs` só no binding `src/client/luafunctions.cpp:349` | média | P | não |
| 14-6 | falta | 0x86 Customise Podium não existe **[Fase 2: parcial, feito em 2026-12-18 (offline)]** **[Fase 3: feito]** | `cliente_para_servidor\outros\0x86_CONFIGURE_SHOW_OFF_SOCKET.txt` | sem ocorrência em `src/client/protocolgamesend.cpp` nem `modules/game_interface/` | média | M | não |
| 14-7 | falta | 0xFF GATHER_ALL (collect da Reward Chest) não é enviado **[Fase 2: feito em 2026-12-18 (offline)]** | `decompilado\funcoes\140686f00.c`; `0xFF_GATHER_ALL.txt` | sem envio em `src/` nem `modules/` | média | M | não |
| 14-12 | divergente | Janela modal diferente do ServerModalDialog **[Fase 4: feito em 2026-12-18 (offline)]** | `qml/ServerModalDialog.qml:11, 57-62` (width 245, minimumRows 3, maximumRows 10, lineHeight 16) | `modules/game_modaldialog/modaldialog.lua:5,8,133,136,224-228`; `modaldialog.html:13` (hover `#ff000055`) | média | P | não |
| 14-14 | divergente | Textos dos Info Banners diferentes do client.en.qm e sem tr() **[Fase 4: refutado]** | `qml/InfoBannerWrapper.qml:95-229` (chaves `info_banner_*`) | `modules/game_notifications/controllers/infobanner.lua:118, 160-210` | média | P | não |
| 14-15 | falta | Tipos de Info Banner faltando e ícones trocados **[Fase 3, parte 2: parcial: feito em 2026-12-18 (offline; Canary compilado)]** | `qml/InfoBannerWrapper.qml:122-229`; `qml/InfoBannerIcon.qml` | `modules/game_notifications/controllers/infobanner.lua:47-81, 340-354` | média | M | sim |
| 14-16 | falta | Player Guide (widget lateral) inexistente **[Fase 2: feito em 2026-12-18 (offline)]** | `qml/PlayerGuideWidget.qml`; `qml/ButtonBarPanel.qml` | só a aba em `modules/game_compendium/game_compendium.lua:15` | média | G | não |
| 14-20 | falta | Dicas de tutorial 7-10 e 13 e mapa "you are here" **[Fase 2: feito em 2026-12-18 (offline)]** | `qml/TutorialHintDialog.qml` | `modules/game_tutorial/controller/tutorial_controller.lua:240-262` (cai em `print('unexpected tutorial hint')`, linha 261) | média | M | não |
| 14-4 | divergente | 0xE6: Typo sem as duas strings; limite 1000 em vez de 1024; `sendBugReport` em C++ com categoria 3 fixa **[Fase 3: feito]** | `decompilado\funcoes\1406865a0.c:22-49`; `qml/BugReportDialog.qml:67` | `modules/game_bugreport/bugreport.lua:9, 72-92`; `src/client/protocolgamesend.cpp:919-926` | baixa | P | sim |
| 14-5 | existe sem uso | 0x98 lido e descartado: botão de notícias nunca destaca | `0x98_SHOWGAMENEWS.txt` (u32, bool); `qml/NewsButton.qml` | `src/client/protocolgameparse.cpp:4851-4857` | baixa | P | não |
| 14-8 | falta | 0x63 sem resposta do cliente | `cliente_para_servidor\outros\0x63_CLIENTCHECK.txt`; Canary `protocolgame.cpp:3369, 6877` | `src/client/protocolgameparse.cpp:4843-4849` | baixa | P | não |
| 14-9 | falta | 0xC1 CLIENTDETAILS e 0x1C CONNECTION_PINGBACK nunca enviados | `0xC1_CLIENTDETAILS.txt`, `0x1C_CONNECTION_PINGBACK.txt` | sem ocorrência | baixa | P | não |
| 14-10 | falta | 0x01/0x02/0x04/0x05 sem case: o default descarta o resto da mensagem **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0x04_SESSIONDUMPSTART.txt` (u32, u16, 3 double5), `0x05_SESSIONDUMPMARKER.txt` | `src/client/protocolgameparse.cpp:647-663` | baixa | P | não |
| 14-17 | falta | Modo Lens Help inexistente **[Fase 2: feito em 2026-12-18 (offline)]** | `qml/LenshelpTemplate.qml`; `qml/SidebarManager.qml:54,86` | nenhum "lenshelp" de interface em `modules/` | baixa | G | não |
| 14-18 | divergente | Botões da sidebar sem imagens e tooltips oficiais **[Fase 4: feito em 2026-12-18 (offline)]** | `qml/SidebarManager.qml:33-35, 65-67` (`button-sidebar-{pos}-{add/remove}-{up/down/disabled}.png`) | `modules/game_interface/gameinterface.otui:396, 410, 426` (`/images/ui/topstats_button_panel`) | baixa | P | não |
| 14-19 | divergente | Tooltips da barra de botões diferentes (sem par abrir/fechar) **[Fase 4: feito em 2026-12-18 (offline)]** | `qml/ButtonBarPanel.qml` (`buttonbar_*_open/close_tooltip`) | ex.: `modules/game_battle/battle.lua:1433` ("Battle (Ctrl+B)") e os demais listados pelo auditor | baixa | P | não |
| 14-21 | falta | Páginas animadas Combat e Loot do DawnportTutorialPopup **[Fase 2: feito em 2026-12-18 (offline)]** | `qml/DawnportTutorialPopup.qml`; `TutorialAnimationCombat.qml`; `TutorialAnimationLoot.qml` | `modules/game_tutorial/template/html/tutorial.html`; `template/combat_basics.otui` | baixa | G | não |
| 14-22 | falta | Overlays, marcadores e cursor animado do tutorial **[Fase 2: feito em 2026-12-18 (offline)]** | `qml/TutorialOverlayTemplate.qml`, `TutorialMouseCursor.qml`, `TibiaTutorialMarkerTemplate.qml` | inexistente em `modules/game_tutorial` | baixa | G | não |
| 14-23 | falta | Diálogos Nagging, Survey, Important Balancing e ShowImage **[Fase 3, parte 2: adiado]** | `qml/NaggingMessageDialog.qml`, `SurveyInvitatioDialog.qml`, `ImportantBalancingMessageDialog.qml`, `ShowImageDialog.qml` | inexistente | baixa | M | sim |
| 14-24 | melhoria | 0x18: motivo do fim de sessão ignorado | `0x18_SESSIONENDINFORMATION.txt` (u8) | `modules/client_entergame/characterlist.lua:524-527` | baixa | P | não |
| 14-25 | otimização | Restos mortos de ping e bug report | - | `src/client/protocolgamesend.cpp:129-138` (GameExtendedClientPing), `:919-926`; `modules/game_features/features.lua:37, 93` (GameClientPing e GameDynamicBugReporter sem consulta no C++); `modules/game_htmlsample/` | baixa | P | não |
| 14-27 | otimização | `fpsEvent` não é cancelado no `terminate()` **[Fase 5: feito em 2026-12-18 (offline)]** | - | `modules/client_topmenu/topmenu.lua:20, 143-160, 229-234` | baixa | P | não |

Correções de detalhe feitas na verificação:

- 14-15: o OTClient **tem** um banner de cosmético (`infobanner.lua:340-354`) que acrescenta " (Addon 1)"/" (Addon 2)" ao nome. O que falta são as legendas separadas do oficial (`info_banner_outfit_unlocked`, `info_banner_addon_unlocked` com `%1 (Addon %2)` e `info_banner_mount_unlocked`), não o tipo inteiro.
- 14-18: a imagem `topstats_button_panel.png` existe em `data/images/ui/`, mas não é a do `graphics_resources.rcc`; o oficial usa as nove imagens `button-sidebar-*`.
- 14-4: o C++ é `ProtocolGame::sendBugReport` (`protocolgamesend.cpp:919-926`); o comentário em `bugreport.lua:71` já diz que ele não é usado.

### Detalhe do achado de severidade alta

**14-2. 0xED sem janela genérica.** Hoje só dois módulos escutam `g_game.onServerError`: o Prey (`modules/game_prey/prey.lua:951`, só com a janela aberta) e a Reward Wall (`modules/game_rewardwall/game_rewardwall.lua:603`, só com um claim pendente). O Canary manda 0xED em outras situações (Reward Chest "Not enough capacity/space", resultado do imbuement tipo 0x01, Prey com a janela fechada), e essas mensagens não aparecem para o jogador. No oficial o resultado abre um TibiaMessageDialog.

Correção sugerida: criar um ouvinte padrão (por exemplo em `game_interface` ou num módulo pequeno) que mostre a mensagem numa caixa do design system quando nenhum módulo específico a consumir. Prey e Reward Wall devem poder marcar a mensagem como tratada para não abrir duas janelas. Fazer junto a 14-1: ler o u8 extra (tipo 0x5A) e o u32 extra (tipo 0x50) em `parseError` e passá-los ao `onServerError`, com `ASSUMED(15.40)` no significado dos campos.

## 4. Incertos (o que falta para confirmar)

- **14-11. 0xDC TUTORIALHINT lê u8.** O `.txt` oficial está como "somente opcode" (função não identificada). O OTClient lê u8, que é o que o Canary manda (`protocolgame.cpp:4999-5003`). Falta achar o leitor no client.exe.
- **14-13. 0xF9 sem escolha.** O QML oficial chama `answerButtonClicked(ButtonIndex, -1)` (`ServerModalDialog.qml:20`). Qual byte o controller C++ grava para -1 (0xFF?) não foi extraído. Com lista, o oficial passa o índice da linha e o controller o converte; o OTClient manda o choiceId direto. Falta o controller.
- **14-26. Laço de ping pode parar.** A lógica foi confirmada: `Game::processPingBack` (`src/client/game.cpp:247-262`) reagenda `ping()` mesmo quando as contagens divergem, mas `ping()` (`game.cpp:1632-1638`) retorna cedo enquanto `m_pingReceived != m_pingSent`, e nada mais reagenda. Um 0x1E não pedido faria a medida parar para sempre. Falta saber se o servidor manda 0x1E sem pedido (teste em jogo).

## 5. Refutados

Nenhum. Todos os achados de erro, divergência, falta, existe sem uso e otimização foram confirmados no código (alguns com correção de detalhe, ver seção 3).

## 6. Testes pendentes em jogo

- **14-28.** Tutorial (dicas 1, 2, 3-6, 11 e 14 e escolha de vocação) testado só offline; Combat Basics conferido só para Paladin (`docs/funcionalidades/tutorial/escolha-de-vocacao.md`, seção 5).
- **14-29.** Painel principal e sidebars (controle de botões, painéis extras, realocação de mini janelas) testados só offline (`docs/funcionalidades/painel-principal/medidas.md`).
- **14-30.** Janela modal (0xFA/0xF9) com escolhas e Enter/Esc, e Bug Report de Map, Technical e Other, sem registro de teste com o Canary. O Report Coordinate segue pendente em `docs/funcionalidades/denuncias-e-menus/implementacao.md`.
- Ainda: confirmar em jogo se o laço de ping para (14-26) e se as mensagens 0xED da Reward Chest e do imbuement realmente se perdem (14-2).
