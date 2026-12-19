---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Chat, console, NPC, troca entre jogadores, VIP e amigos

Só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient, os pacotes oficiais (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`), o decompilado do client.exe, o QML oficial extraído (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`) e o Canary local (só para saber o que o servidor manda). Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 05-4 | corrigido em 2026-12-17 (offline) | O 0xCA junta as listas (atual + acrescentados - removidos, sem diferença de maiúsculas); o Apply manda só as diferenças (`ASSUMED(15.40)` na forma do diff). |
| 05-12 | corrigido em 2026-12-17 (offline) | 0xAB e 0xAC com u16 0 depois do nome (`ASSUMED(15.40)`); o Canary só lê o u16 quando ele vem. |
| 05-8 | corrigido em 2026-12-17 (offline) | 0xAA decide pelo byte bruto: posição em 1, 2, 3, 9, 10, 0x24, 0x25, 0x34 e 0x35; canal em 7, 8 e 0x0E; nos outros valores não lê nada. |
| 05-17 | corrigido em 2026-12-17 (offline) | 0xB4 com modo inválido lê a string, avisa no log e não lança exceção; `buildMessageModesMap` ficou só com a tabela da 15.40. |
| 05-7 | corrigido em 2026-12-17 (offline) | Contador do 0x7B em `uint16_t` (mesmo item do 03-4). |
| 05-2 | corrigido em 2026-12-17 (offline) | Feito junto com o 02-6: 0xAE e 0xC9 consumidos. A tela da mensagem da guild (0xAE) fica para a Fase 3 (05-5). |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 05-3 | feito em 2026-12-18 (offline) | GREET 0xEE (`ProtocolGame::sendGreet`, u32 da criatura; `g_game.npcGreet`). As 8 chamadas `talk("hi")` do menu Talk e do clique em NPC passam por `greetNpc`. O Canary lê o u32 em `parseGreet`. |
| 05-6 | feito em 2026-12-18 (offline) | 0x7A passa moeda (u16) e nome (string16) ao Lua (`onOpenNpcTrade(items, currency, currencyName)`). Com nome vazio (o Canary manda ""), usa Gold Coin ou o nome do item; moeda especial mostra "Stock:" com o saldo do recurso 2 (`ASSUMED(15.40)`) ou dos goods do 0x7B. Sem ícone em cada preço, como o `NpcTrade.qml`. |
| 05-9 | feito em 2026-12-18 (offline) | Menu do VIP com Add/Remove ... Exiva whitelist (só em Optional PvP), atalhos "Dialogs: Open Exiva Options" e "Misc.: Allow/disallow all characters to Exiva me", caixa "Exiva Options Not Available" e tooltips oficiais do botão. Os envios usam o 0xCA da janela. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 05-1 | parcial: feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 05-5 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 05-1 | parcial: feito em 2026-12-18 (offline; Canary compilado) | Sistema de amigos no protocolo oficial, cliente e Canary. Números oficiais pelas tabelas de enum protobuf do `client.exe` (`FRIENDSYSTEM_DATATYPE_*` 0 a 8, `FRIENDSYSTEM_ACTION_*` 0 a 16, `FRIENDSYSTEM_ERROR_*`, `FRIENDSYSTEM_GROUP_*`) e decompilado (`140670500`, `140685d20`). Cliente (`game_social`): leitor do 0x74 de todos os tipos e envio do 0x81 de cada ação; Friend List, Invitations (recebidos, enviados, Blacklist), Search, Badges (tipo 6, ação 13; o 0xDA não é mais usado) e Friends Config (tipo 8, ação 16), com os textos do `client.en.qm`. Canary: `data/libs/systems/friends.lua` (FriendSystem) e o módulo `data/modules/scripts/friends/friends.lua` (recvbyte 129); banco: migração 66 (`account_friends`, `account_friend_invites`, `account_friend_blacklist`, `account_friend_settings`, `account_badge_visibility`). **Falta para funcionar em jogo:** registrar o byte 129 em `data/modules/modules.xml` do Canary (sem a linha o 0x81 vai ao C++, que lê e descarta). **Ficou:** título do personagem vai vazio (a API Lua não o dá); ação 14 (SETCHARACTERTITLE) não reenvia o 0xDA; a tela de detalhes (`characterInfoDialog`) não foi feita. `ASSUMED(15.40)`: u32 final da entrada, bool do convite, addons e item do visual, padrões de Friends Config, grupo inicial de quem convidou. |
| 05-5 | feito em 2026-12-18 (offline; Canary compilado) | Cliente: o 0xAE (string16) chama `g_game.onEditGuildMessage(text)`; a aba da guild ganhou "Edit guild message", que manda o 0x9B; a janela de edição (`game_textwindow`) manda o 0x9C com a string16 (limite 255). Canary: `case 0x9B` → `Game::playerRequestEditGuildMessage` → `sendEditGuildMessage` (0xAE com o motd); `parseEditGuildMessage` → `Game::playerEditGuildMessage`: líder ou vice-líder (rank ≥ 2, tibiaqa.com, `ASSUMED(15.40)`), corta em 255, grava `guilds.motd` (`IOGuild::saveGuildMotd`) e reenvia o motd a quem está no canal. `IOGuild::loadGuild` passou a ler `motd`. Sem migração. `ASSUMED(15.40)`: a opção aparece para todo membro e o servidor decide. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 05-10 | feito em 2026-12-18 (offline) | Exiva: 2200 caracteres por caixa (`setMaxLength` e conferência no Apply); o rádio "Allow only" ativa o grupo e cada caixa segue a sua marca. |
| 05-25 | feito em 2026-12-18 (offline) | Exiva com 450 px; linhas `<TibiaMenuOptionCheckBox>` de 22 px com espaço de 5 (`marginRelated`) e legendas com recuo 17 (`paragraphIndentation`); sem hex no HTML. |
| 05-11 | parcial: feito em 2026-12-18 (offline) | Depois do Accept o botão some e aparece "Please wait for your partner to accept."; antes da contraproposta, "Please wait for a counteroffer"; dicas Accept/Reject/Cancel offer; nomes e status em `TradeText < TibiaText`. **Adiado:** casas de 37 px (`containerSlotOuterSize` do `playertrade.qml`) até haver print oficial da troca. |
| 05-14 | feito em 2026-12-18 (offline) | 1000 linhas por aba (`MAX_LINES` e padrão de `consoleMaxLines`), com migração única do 100 salvo antes. |
| 05-15 | feito em 2026-12-18 (offline); refutado em parte | "Add new group" já é o texto oficial do menu (`context_add_vip_group`); o "Add VIP group (User-Created groups left: %1)" é o título do diálogo (`add_new_vip_group_caption`), que passou a usá-lo com o número do 0xD4; edição em "Edit VIP group". |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 05-17 | refutado na Fase 5: já feito na Fase 1 | `buildMessageModesMap` já tinha só a tabela da 15.40; a Fase 5 tirou o parâmetro de versão que sobrava. |

## 1. Resumo

O básico da área funciona e lê os bytes como o oficial: lista e abertura de canais, mensagens 0xB4, VIP (0xD2 a 0xD4 e 0xDC a 0xDF), janela do NPC (0x1C), troca com NPC e troca entre jogadores. O que falta ou está errado:

- **Sistema de amigos sem protocolo** (0x74 e 0x81). As abas da janela Social existem, mas não recebem dados.
- **Opções de Exiva**: depois de um Apply, a lista da tela vira só os nomes acrescentados. Os nomes antigos ficam salvos no servidor, mas somem da tela e o jogador não consegue mais tirá-los.
- **0x7B** guarda a quantidade (u16) num u8. **0x7A** descarta a moeda do NPC, então o "Stock:" e o ícone de outra moeda nunca aparecem.
- **0xAA** lê a posição no modo 12 e o canal no modo 6, o que o oficial não faz, e lança exceção em modos que o oficial aceita.
- **GREET 0xEE** nunca é enviado: "Talk" manda "hi" pelo chat.
- **Mensagem da guild** (0x9B, 0xAE, 0x9C) e **0xC9** não existem. O 0xAE e o 0xC9 caem no "opcode desconhecido", que joga fora o resto da mensagem.
- **0xAB/0xAC (convidar e excluir do canal)**: o oficial grava um u16 depois do nome, e o OTC não grava.

Números da verificação: **21 confirmados** (20 do auditor e 1 novo), **0 refutados**, **1 incerto**, **3 testes pendentes**. Correções em relação ao relatório do auditor:

- 05-3 caiu de alta para média: no Canary, o GREET também fala "hi" em público.
- 05-4: o efeito descrito foi corrigido. Os nomes antigos ficam salvos no servidor, mas somem da tela; não é uma remoção sem querer.
- 05-11: o botão Cancel/Reject já troca de texto.
- 05-12 passou de "verificar" a confirmado, pelo decompilado 140685250.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0xAA TALK (S→C) | com erro | `src/client/protocolgameparse.cpp:2576-2627` | Lê posição também no modo 12 e canal no 6; lança exceção nos modos fora da lista (05-8). |
| 0xAB CHANNELS (S→C) | completo | `src/client/protocolgameparse.cpp:2629-2641` | Conferido: u8 n; n×(u16, string). |
| 0xAC OPENCHANNEL (S→C) | verificar | `src/client/protocolgameparse.cpp:2643-2659` | O .txt oficial diz "somente opcode". Bate com o Canary. As listas de nomes são descartadas (05-18). |
| 0xAD PRIVATECHANNEL (S→C) | completo | `src/client/protocolgameparse.cpp:2661-2665` | Igual. |
| 0xAE EDITGUILDMESSAGE (S→C) | falta | `src/client/protocolcodes.h:176` | Cai no default (05-2, 05-5). |
| 0xB2 OPENOWNCHANNEL (S→C) | completo | `src/client/protocolgameparse.cpp:2667-2682` | Conferido. As listas são descartadas (05-18). |
| 0xB3 CLOSECHANNEL (S→C) | completo | `src/client/protocolgameparse.cpp:2684-2688` | Igual. |
| 0xB4 MESSAGE (S→C) | parcial | `src/client/protocolgameparse.cpp:2690-2765` | Ramos conferidos (6/0x21-0x23 u16; 0x17/0x18/0x1B; 0x19/0x1C/0x2B; 0x1A/0x1D). Modos sem mapa lançam exceção (05-17). |
| 0xC9 EXIVASUPPRESSED (S→C) | falta | `src/client/protocolcodes.h:202` | Cai no default (05-2). |
| 0xCA UPDATEEXIVAOPTIONS (S→C) | com erro | `src/client/protocolgameparse.cpp:2922-2962`; `modules/game_console/exiva_option.lua:168-185` | Bytes iguais; o Lua trata errado as listas (05-4). |
| 0xF3 CHANNELEVENT (S→C) | completo | `src/client/protocolgameparse.cpp:3273-3280` | Conferido: u16, string, u8. |
| 0x1C NPCTALKPARTERS (S→C) | completo | `src/client/protocolgameparse.cpp:758-783` | Igual (conferido em `docs/funcionalidades/janela-npc/plano.md`). |
| 0x96 TALK (C→S) | verificar | `src/client/protocolgamesend.cpp:542-578` | O oficial só tem o opcode (05-21). |
| 0x97, 0x98, 0x99, 0x9A, 0x9E (C→S) | completo | `src/client/protocolgamesend.cpp:580-616` | Iguais. |
| 0x9B GUILDMESSAGE / 0x9C EDITGUILDMESSAGE (C→S) | falta | `src/client/protocolcodes.h:339-340` | Não enviados (05-5). |
| 0xAA OPENCHANNEL (C→S) | completo | `src/client/protocolgamesend.cpp:727-732` | Só opcode. |
| 0xAB INVITE / 0xAC EXCLUDE (C→S) | com erro | `src/client/protocolgamesend.cpp:734-748` | Falta o u16 depois do nome (05-12). |
| 0xCA SETEXIVAOPTIONS (C→S) | parcial | `src/client/protocolgamesend.cpp:1486-1520` | Bytes iguais; as listas saem com conteúdo errado (05-4); o enum tem nome antigo (05-16). |
| 0x74 FRIENDSYSTEMDATA (S→C) | falta | `src/client/protocolcodes.h:118` | 05-1. |
| 0x81 FRIENDSYSTEMACTION (C→S) | falta | — | 05-1. |
| 0xD2, 0xD3, 0xD4 VIP (S→C) | completo | `src/client/protocolgameparse.cpp:3014-3058` | Conferidos campo a campo. |
| 0xDC a 0xDF VIP (C→S) | completo | `src/client/protocolgamesend.cpp:862-917` | Iguais (conferência do auditor). |
| 0x7A NPCOFFER (S→C) | com erro | `src/client/protocolgameparse.cpp:1662-1692`; `src/client/game.cpp:421-424` | Bytes iguais; a moeda é descartada (05-6). O oficial tem um salto não interpretado (05-21). |
| 0x7B PLAYERGOODS (S→C) | com erro | `src/client/protocolgameparse.cpp:1694-1711` | u16 guardado em u8 (05-7). |
| 0x7C a 0x7F troca (S→C) | completo | `src/client/protocolgameparse.cpp:1713-1745` | Iguais. |
| 0x80 / 0x76 Character Trade | verificar | `protocolgameparse.cpp:260`; `protocolgamesend.cpp:1656` | Coberto por `docs/funcionalidades/character-auction/plano.md`; sem teste em jogo. |
| 0x79 a 0x80 troca (C→S) | completo | `src/client/protocolgamesend.cpp:347-421` | Iguais. |
| 0xEE GREET (C→S) | falta | — | 05-3. |
| Chat.qml (abas, setas) | parcial | `modules/game_console/console.otui`, `console.lua` | Faltam os estados flash e update das setas (05-13). |
| ChatInput.qml | completo | `modules/game_console/console.otui` | 255 caracteres. |
| ChatOutput.qml (backlog) | parcial | `modules/client_options/data_options.lua:398-399` | 100 linhas contra 1000 (05-14). |
| OpenChatChannelDialog.qml | parcial | `modules/game_console/channelswindow.otui` | Sem tr() e sem limite de 29 caracteres (05-19). |
| ExivaOptionsDialog.qml | com erro | `modules/game_console/exiva_option.html`, `exiva_option.lua` | 05-4, 05-9, 05-10, 05-25. |
| NpcDialog.qml + NpcTrade.qml | parcial | `modules/game_npctrade` | Só testado offline; a moeda nunca chega (05-6). |
| playertrade.qml | parcial | `modules/game_playertrade` | Texto de espera e tooltips diferentes (05-11). |
| vipwidget.qml + EditVipDialog.qml | parcial | `modules/game_viplist` | Falta Exiva no menu (05-9) e o texto oficial do novo grupo (05-15). |
| WhiteBlacklistDialog.qml | completo | `modules/game_console/communicationwindow.otui` | Textos fora do tr(). |
| EditTextDialog.qml | completo | `modules/game_textwindow/textwindow.lua` | O caso da mensagem da guild não existe (05-5). |
| SocialDialog.qml | parcial | `modules/game_social/social.lua` | Abas de amigos sem dados (05-1). |
| FriendsFriendListPage / FriendsInvitesPage | existe sem uso | `modules/game_social/tab_friends.lua:83,142` | setFriends/setInvitations nunca chamadas. |
| FriendsAccountSearchPage | falta | `modules/game_social/tab_friends.lua:176` | Texto fixo. |
| FriendsBadgesPage / FriendsConfigurationPage | parcial | `modules/game_social/tab_badges.lua`, `tab_config.lua` | Só local. |
| MessageHistoryWidget.qml | falta | — | Ferramenta interna da CipSoft; não precisa. |
| Atalhos e aviso de Exiva | falta | — | 05-9. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 05-1 | falta | Sistema de amigos sem protocolo: 0x74 sem leitor, 0x81 nunca enviado; abas Social sem dados **[Fase 3, parte 2: parcial: feito em 2026-12-18 (offline; Canary compilado)]** | `pacotes 1540\servidor_para_cliente\amigos_vip\0x74_FRIENDSYSTEMDATA.txt`; `cliente_para_servidor\amigos_vip\0x81_FRIENDSYSTEMACTION.txt`; `qml\Friends*Page.qml` | `src/client/protocolcodes.h:118`; `modules/game_social/tab_friends.lua:83,142,176` | alta | G | sim |
| 05-4 | erro | Exiva: o 0xCA substitui a lista pelo bloco "acrescentados" e ignora os "removidos" **[Fase 1: corrigido em 2026-12-17 (offline)]** | `servidor_para_cliente\chat\0xCA_UPDATEEXIVAOPTIONS.txt`; Canary `protocolgame.cpp:12601-12650` | `modules/game_console/exiva_option.lua:168-185, 42-91` | alta | P | não |
| 05-3 | falta | GREET 0xEE nunca enviado; "Talk" e Alt+clique mandam "hi" pelo 0x96 **[Fase 2: feito em 2026-12-18 (offline)]** | `cliente_para_servidor\comercio_npc_players\0xEE_GREET.txt` (u32) | `modules/game_interface/gameinterface.lua:899,1136,1215,1367,1397,1482,1571,1630` | média | P | não |
| 05-7 | erro | 0x7B: quantidade u16 guardada em `uint8_t` **[Fase 1: corrigido em 2026-12-17 (offline)]** | `servidor_para_cliente\jogador\0x7B_PLAYERGOODS.txt` | `src/client/protocolgameparse.cpp:1700` | média | P | não |
| 05-8 | divergente | 0xAA: posição no modo 12, canal no 6, exceção nos modos fora da lista **[Fase 1: corrigido em 2026-12-17 (offline)]** | `decompilado\funcoes\14065ed30.c` (switch: posição em 1,2,3,9,10,0x24,0x25,0x34,0x35; u16 em 7,8,0xE) | `src/client/protocolgameparse.cpp:2593-2622` | média | P | não |
| 05-2 | falta | 0xAE e 0xC9 sem leitor: o default descarta o resto da mensagem **[Fase 1: corrigido em 2026-12-17 (offline)]** | `servidor_para_cliente\chat\0xAE_EDITGUILDMESSAGE.txt`, `0xC9_EXIVASUPPRESSED.txt` | `src/client/protocolgameparse.cpp:647-666` | média | P | não |
| 05-5 | falta | Mensagem da guild (0x9B, 0xAE, 0x9C, "Edit guild message") **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `cliente_para_servidor\chat\0x9B_GUILDMESSAGE.txt`, `0x9C_EDITGUILDMESSAGE.txt` | `src/client/protocolcodes.h:339-340` | média | M | sim |
| 05-6 | existe sem uso | 0x7A: moeda e nome da moeda descartados; "Stock:" e ícone nunca usados **[Fase 2: feito em 2026-12-18 (offline)]** | `servidor_para_cliente\comercio_npc_players\0x7A_NPCOFFER.txt` (r2 u16, r3 string16) | `src/client/protocolgameparse.cpp:1664-1667`; `src/client/game.cpp:421-424`; `modules/game_npctrade/controllers/npc_trader.lua:1-21,586-603` | média | P | não |
| 05-12 | com erro | 0xAB/0xAC (C→S): o oficial grava string16 + u16; o OTC só a string **[Fase 1: corrigido em 2026-12-17 (offline)]** | `decompilado\funcoes\140685250.c` (grava sempre o u16 do campo +0x20, sem condição); `cliente_para_servidor\chat\0xAB_INVITETOCHANNEL.txt` | `src/client/protocolgamesend.cpp:734-748` | média | P | não |
| 05-9 | falta | Exiva: menu do VIP, os dois atalhos e o aviso "Exiva Options Not Available" **[Fase 2: feito em 2026-12-18 (offline)]** | client.en.qm (`context_add_vip_to_exiva_whitelist`, `exivaoptions_*`) | `modules/game_viplist/viplist.lua` (sem Exiva); `modules/game_console/console.lua:2724-2733` | média | M | não |
| 05-10 | divergente | Janela Exiva: limite de 200 linhas em vez de 2200 caracteres; o rádio ativa tudo junto em vez de cada caixa pela sua marca **[Fase 4: feito em 2026-12-18 (offline)]** | `qml\ExivaOptionsDialog.qml:175-178, 210-213` | `modules/game_console/exiva_option.lua:33-56, 72-77` | baixa | P | não |
| 05-25 NOVO | divergente | Janela Exiva com 420 px de largura; o QML tem 450 **[Fase 4: feito em 2026-12-18 (offline)]** | `qml\ExivaOptionsDialog.qml:11` | `modules/game_console/exiva_option.html:2` | baixa | P | não |
| 05-11 | divergente | Troca: o Accept só se desativa, sem o texto "wait for partner"; faltam tooltips; casas de 35 px contra 37 **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `qml\playertrade.qml:143-209` (linha 184 `player_trade_wait_for_partner`) | `modules/game_playertrade/playertrade.lua:65-71`; `tradewindow.otui:99-122` | baixa | P | não |
| 05-13 | falta | Setas das abas sem os estados flash e update | `qml\Chat.qml:69-101` (`console-buttonleft-flash-up.png`, `-update-up.png`) | `modules/corelib/ui/uimovabletabbar.lua:21-56` | baixa | M | não |
| 05-14 | divergente | Console guarda 100 linhas por aba; o oficial, 1000 **[Fase 4: feito em 2026-12-18 (offline)]** | citado em `modules/game_console/console.lua:165` | `modules/client_options/data_options.lua:398-399` | baixa | M | não |
| 05-15 | divergente | Menu VIP: "Add new group" em vez de "Add VIP group (User-Created groups left: %1)" **[Fase 4: feito em 2026-12-18 (offline); refutado em parte]** | client.en.qm | `modules/game_viplist/viplist.lua:599-609` | baixa | P | não |
| 05-16 | existe sem uso | `g_game.refreshContainer` envia 0xCA (Exiva na 15.40) + u8; nenhum módulo chama | `cliente_para_servidor\chat\0xCA_SETEXIVAOPTIONS.txt` | `src/client/protocolgamesend.cpp:768-774`; `src/client/game.cpp:941-947`; `src/client/luafunctions.cpp:283`; `src/client/protocolcodes.h:368` | baixa | P | não |
| 05-17 | melhoria | `buildMessageModesMap(version)` com ramos por versão; modos 45 a 47 e acima de 54 viram MessageInvalid e lançam exceção **[Fase 1: corrigido em 2026-12-17 (offline)]** **[Fase 5: refutado: já feito na Fase 1]** | `servidor_para_cliente\chat\0xB4_MESSAGE.txt` (qualquer modo lê a string) | `src/client/protocolcodes.cpp:29-110`; `src/client/protocolgameparse.cpp:2756-2757` | baixa | P | não |
| 05-18 | existe sem uso | Participantes e convidados do 0xAC/0xB2 lidos e descartados | `servidor_para_cliente\chat\0xB2_OPENOWNCHANNEL.txt` | `src/client/protocolgameparse.cpp:2647-2656, 2671-2679` | baixa | M | não |
| 05-19 | melhoria | Abrir canal manda 0x99 e depois 0x98; Open Channel sem tr() e sem limite de 29 caracteres | `qml\OpenChatChannelDialog.qml`; `qml\TibiaStyle.qml:5` | `modules/game_console/console.lua:2334-2336`; `modules/game_console/channelswindow.otui:14,33,53,62` | baixa | P | não |
| 05-20 | suposição | Canal Help fixo como 7 (id do Canary) | `servidor_para_cliente\chat\0xAB_CHANNELS.txt` (ids vêm do servidor) | `modules/game_console/console.lua:824-826` | baixa | P | não |

**05-1 (amigos).** O 0x74 (subtipos 0, 2, 3, 4, 5, 6 e 8) não tem leitor. Se o servidor mandar, o default descarta o resto da mensagem. Nenhuma ação 0x81 é enviada. `setFriends` e `setInvitations` existem em `modules/game_social/tab_friends.lua`, mas ninguém as chama. A busca mostra um texto fixo, a configuração fica só na memória e Badges usa a Cyclopedia (0xE5). Correção: leitor C++ do 0x74 por subtipo, com a estrutura visual do outfit no caso 2; envio do 0x81; ligação com as abas. O decompilado 140670500 ainda tem condições não interpretadas nos casos 0 e 5: abrir antes de escrever o leitor. O Canary lê o 0x81, mas só age na ação 0x0E. Para testar de verdade, é preciso mudar o servidor.

**05-4 (Exiva).** No login, o Canary manda as listas inteiras. Depois de cada Apply, manda só os nomes que entraram de fato e os que saíram (`protocolgame.cpp:12601-12650`). O `onReceiveExivaOptions` grava `characterWhiteList = acrescentados` e ignora os removidos. Exemplo: o servidor tem {A, B} e o jogador acrescenta C. O cliente manda {A, B, C} como acrescentados (o `collectData` sempre manda a lista inteira), e o servidor responde só {C}. A tela passa a mostrar {C}. A e B continuam valendo no servidor, mas somem da janela, e o jogador não consegue mais tirá-los. Correção no Lua: lista = (antiga ∪ acrescentados) − removidos, e mandar como "acrescentados" só a diferença. O QML oficial passa o texto inteiro ao controller (`applyButtonClicked(characterWhitelist.text, …)`). Como o oficial calcula a diferença é ASSUMED(15.40).

## 4. Incertos (o que falta para confirmar)

- **05-21: 0x96 TALK e 0x7A NPCOFFER.**
  - O .txt do 0x96 só tem o opcode. Para conferir o byte da mira e saber quais modos levam o u16 de canal, é preciso achar a função de envio da fala no exe. O OTC manda o u16 nos modos 6, 7, 8 e 14; o Canary lê só nos modos 7 e 14 (`parseSay`). Se o console mandar um modo 6 ou 8 algum dia, o Canary lê errado.
  - O 0x7A tem um salto não interpretado no laço de itens (`LAB_140662901` no 140662590). Abrir para saber se algum item leva um campo a mais.
- **0xAC OPENCHANNEL (S→C)**: a função não foi achada no exe. A leitura do OTC bate com o Canary, mas não com o oficial.
- **05-11 (casas de 37 px)**: conferir num print oficial antes de mudar.

## 5. Refutados

Nenhum achado foi refutado. Detalhes corrigidos:

- **05-3**: no Canary, o GREET (`Game::playerNpcGreet`) também fala "hi" em público (TALKTYPE_SAY para os jogadores em volta). A diferença real está em outras quatro coisas: só o NPC clicado recebe, "trade" ou "sail" vai direto, há a exaustão de UI e a checagem de hireling. Por isso a severidade caiu de alta para média.
- **05-4**: o efeito não é "tirar nomes do servidor sem querer". Os nomes ficam salvos, mas invisíveis e impossíveis de remover pela janela.
- **05-11**: o botão da direita já alterna entre Cancel e Reject (`modules/game_playertrade/playertrade.lua:99`). O que falta é o texto de espera depois do Accept e os tooltips. Existe um rótulo "Please wait for a counteroffer", mas ele não é o texto oficial `player_trade_wait_for_partner`.
- **05-12**: confirmado. A função 140685250 grava o u16 sem nenhuma condição. O Canary aceita os dois formatos porque lê o u16 só quando ele vem.

## 6. Testes pendentes em jogo

- **05-22**: janela do NPC (etapas 1 a 20 de `docs/funcionalidades/janela-npc/plano.md`). Só a suíte offline passou.
- **05-23**: console e mensagens (modos 53 e 54, canais de guild e party, server log, cores, Ctrl+M). Só offline (`docs/funcionalidades/opcoes-interface/analise.md`).
- **05-24**: Exiva (0xCA), VIP (0xD2 a 0xDF) e troca entre jogadores (0x7D a 0x80) não têm roteiro nem registro de teste. O Exiva só funciona com `worldType` no-pvp no Canary.
- Depois das correções:
  - 05-4: aplicar duas vezes seguidas e conferir se a lista se mantém.
  - 05-7: NPC que compra mais de 255 tipos de item.
  - 05-6: NPC com moeda que não é ouro.
  - 05-3: "Talk" num NPC de troca e num barqueiro.
