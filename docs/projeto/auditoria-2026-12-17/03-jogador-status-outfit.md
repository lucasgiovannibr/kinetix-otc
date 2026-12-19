---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---
# Auditoria 2026-12-17: Jogador: status, skills, inventário, outfit, bênçãos, inspeção

Este documento é só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient, os pacotes exportados do `client.exe` 15.40 (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`), o decompilado, os textos do `client.en.qm` e o código do Canary local. Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 03-1 | corrigido em 2026-12-17 (offline) | 0x3C, 0x50 e 0x58 lidos em 4 bytes; o 0x5A também é lido em 4 bytes, mas descartado, porque o id 0x5A já guarda os Tibia Coins do 0xDF (`ASSUMED(15.40)` no significado). |
| 03-2 | parcial | O modo é lido inteiro (0; 3 u32; 4/5 lista de pares; 5 posição `ASSUMED(15.40)`, item, stackpos, 2 bools, direção) e vai ao Lua por `onOutfitWindowMode`. Com a feature OTCR 118 ligada (caso do Canary local) o cliente tenta antes o formato do Canary e só o aceita no modo 0; senão relê no formato oficial. Formato do Canary: adiado (depende do Canary, Fase 3). A janela de pódio é o 03-8. |
| 03-22 | parcial | Formato oficial (`visual(1,1,0)`, looktype 0 sem `lookTypeEx`) feito; o u16 a mais que o Canary manda continua sendo lido só no formato do Canary (feature OTCR ligada): adiado, depende do Canary. |
| 03-27 | parcial | Mesmo arranjo do 03-2 e 03-22: pódio vazio lido no formato oficial; o do Canary, só enquanto o Canary não mudar (Fase 3). |
| 03-4 | corrigido em 2026-12-17 (offline) | Contador do 0x7B em `uint16_t`, também no laço. |
| 03-5 | corrigido em 2026-12-17 (offline) | 0xA0 não zera mais a capacidade total; ela vem só do 0xA1. |
| 03-6 | adiado: depende do Canary | O Canary não manda os 3 u16 finais; ler no cliente desalinharia o 0xA0 (Fase 3). |
| 03-7 | corrigido em 2026-12-17 (offline) | 0xD2 sai com u8 0 (`ASSUMED(15.40)`: janela do próprio personagem); o Canary ignora o byte. |
| 03-9 | corrigido em 2026-12-17 (offline) | 0x76 (item): u8 = quantidade de entradas {string16, item, u8 n × u16, u8 n × {str, str}}; a primeira vai ao `processItemDetail`. |
| 03-8 | não feito | Fase 2. O modo 5 do 0xC8 já é lido, mas a janela não tem o modo pódio. |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 03-3 | feito em 2026-12-18 (offline) | Leitor do 0xB0 (3 u32 do Golden Outfit, 3 listas de donos, 6 u16 do Royal Costume, 3 listas) chama `g_game.onOutfitMemorial`; módulo novo `game_outfitmemorial` (janela Memorial com as abas Golden Outfit e Royal Costume). Ordem base/addon/completo dentro de cada grupo `ASSUMED(15.40)`. O Canary local nunca manda o 0xB0: só testado offline. |
| 03-8 | parcial: feito em 2026-12-18 (offline) | Modo pódio feito: o 0xC8 modo 5 abre a janela como "Customise Podium" (Outfit, Mount, Preset; Show Floor; regras do `outfitdialog.js`) e o Ok manda o 0xD3 tipo 2 (`g_game.changePodiumOutfit(outfit, pos, itemId, stackpos, direção, visível)`), que o Canary lê igual. Adiados, dependem do Canary: hireling (0xD3 tipo 1 com u32, que o Canary lê e descarta; o hireling do Canary usa o layout OTCR) e Character Info (sem resposta no Canary). |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 03-6 | feito em 2026-12-18 (offline; Canary compilado) | 0xA0: o cliente lê os 3 u16 depois do mana shield (significado `ASSUMED(15.40)`); o Canary os grava no perfil 15.40. |
| 03-2 | feito em 2026-12-18 (offline; Canary compilado) | 0xC8 no layout oficial dos dois lados: visual(1,1,0) sem `lookTypeEx`, u16 montaria e 4 cores sempre, u16 familiar, listas, u8 modo, bool montado e dados do modo. Com a feature OTCR 118 o bloco do OTClient (wing, aura, effect, shader atuais e as quatro listas) vem **depois** do fim oficial, em todos os modos. O cliente perdeu o caminho `canaryOtcr` e a leitura do `lookTypeEx`. Canary: `sendOutfitWindow`, `sendPodiumWindow` (modo 5; montaria e 4 cores mesmo com `LookMount` 0) e `hireling.lua` (modo 3). |
| 03-22 | feito em 2026-12-18 (offline; Canary compilado) | Junto com o 03-2: o Canary não manda mais o `lookTypeEx` com looktype 0, e o cliente lê só o oficial. |
| 03-27 | feito em 2026-12-18 (offline; Canary compilado) | Junto com o 03-2: o pódio (modo 5) vem no layout oficial, com o bloco OTCR no fim quando a feature 118 está ligada. |
| 03-8 | parcial: feito em 2026-12-18 (offline; Canary compilado) | Hireling feito: o 0xC8 modo 3 traz o u32 do hireling (`ASSUMED(15.40)`: o `.txt` só diz u32 +0x78); a janela de outfit abre como "Customise Hireling" (só a linha Outfit, só Show Floor, "Nothing to configure", botão Close), e o Ok manda o 0xD3 tipo 1 (`g_game.changeHirelingOutfit`, u32 `ASSUMED(15.40)`). No Canary, `hireling.lua` manda o modo 3 oficial e `parseSetOutfit` só passa a 0xD3 ao módulo do hireling quando o tipo é 1. Suíte `fase3_hireling`. **Adiado:** Character Info (não se sabe qual u8 do 0xD2 abre o modo nem qual modo do 0xC8 o servidor responde; o Canary não tem resposta) e o "Try Hireling Dress" (nenhum modo do 0xC8 conhecido o abre). |
| 03-10 | parcial: feito em 2026-12-18 (offline; Canary compilado) | Bytes feitos: o 0xCE manda o u32 só nas abas 1 a 5 (constante renomeada para `ClientInspectPlayer`). **Adiado:** inspecionar outro jogador é um sistema inteiro sem as regras confirmadas (significado dos tipos 0 a 5, estados do 0x77, quem pode inspecionar quem e a resposta 0x76 com o equipamento de outro jogador no Canary). |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 03-12 | feito em 2026-12-18 (offline) | Textos de promoção e penalidade do `client.en.qm` por `tr()`, montados a partir dos campos do 0x9B; linhas `BlessPenaltyLine` com quebra automática, valor em `TibiaTextWarning`; quadro e janela acompanham a altura. `ASSUMED(15.40)`: ordem das condições e significado dos dois u8. |
| 03-13 | parcial: feito em 2026-12-18 (offline) | Entradas de 66 x 88 com o quadro de `blessings-icons.png` do rcc, `DitherCover` sem carga, carga em `TibiaCurrencyView` e botão Store (`button-store-small-*` do rcc); Premium em `BlessPremiumButton < TibiaPremiumStateButton`; histórico em `TibiaTableView` (Date 150, Event 395), linha perdida em `TibiaTableCellWarning` e dica por linha. As imagens próprias `1..8*.png` saíram. **Ficou:** o botão Store abre a categoria Blessings, não a oferta da bênção (sem função para isso no `game_store`). |
| 03-17 | feito em 2026-12-18 (offline) | Inspect Object com 450 + 2 * 16 (`BOX_WIDTH + 2 * DIALOG_MARGIN_BORDER`); "You are inspecting: %1" por uma função só; dicas do `.qm`; botão de copiar com `button-copytoclipboard-*` do rcc; lista em `TibiaScrollView`, caixa em `TibiaFrame1PixelDown`; `Label` e hex trocados. |
| 03-21 | parcial: feito em 2026-12-18 (offline) | Dicas de stamina (`stamina_left_*`, limites 40 h e 14 h `ASSUMED(15.40)`) e do XP Gain Rate na ordem do `.qm` (saiu a linha "Voucher"); valor com as cores Modifier*; botão XP Boost `TibiaIconButton` 78 x 14 com `button-store-storexp-*`. **Adiado:** as linhas `xp_gain_dailyrewardboost_*`, `xp_gain_storeboost_paused` e `xp_gain_reward_month`, que dependem dos 3 u16 finais do 0xA0, lidos e descartados no C++. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 03-20 | feito em 2026-12-18 (offline) | `game_paperdolls` saiu do `interface.otmod` e foi para o backup. O motor de paperdoll (`g_paperdolls`, `Creature:attachPaperdoll`, feature 128) fica. |

## 1. Resumo

Os pacotes básicos do jogador estão certos: 0x9F, 0xA1, 0xA2 (com o byte da Bakragore), 0xA4/0xA5/0xA6, 0x2E, 0x60, 0x9B, 0x9C, 0x28, 0x6E, 0xCF, 0xD4 e 0x74. Ainda há erros de leitura que desalinham o protocolo:

- **0xEE (saldo de recursos):** lê com o tamanho errado quatro tipos de recurso. Com o Canary local, 0x3C e 0x50 já quebram a leitura.
- **0xC8 (janela de outfit):** só entende o modo normal. O pódio quebra a leitura.
- **0xB0 (Outfit Memorial):** não tem leitor nem janela.
- **0x7B (itens vendáveis):** o contador é truncado.
- **0xA0 (status):** zera a capacidade total a cada pacote.

Do lado das telas:

- A **Customise Character** está completa no modo normal.
- **Blessings** tem textos inventados, ícones próprios e não tem o botão da Store.
- **Inspect** só funciona para o próprio personagem.
- Não existem o **PremiumPanel** nem o **aviso de capacidade** do inventário.

Números da verificação:

| Confirmados | Refutados | Incertos | Novos |
|---|---|---|---|
| 26 | 0 | 0 | 1 |

O achado 03-12 foi confirmado com uma correção. O auditor achava que a frase "Depending on the fair fight rules..." não estava no `.qm`, mas ela está (`blessings_dialog_pvp_death_range_chance`). Esse ponto foi retirado do achado.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x9F PLAYERDATABASIC (S→C) | completo | `src/client/protocolgameparse.cpp:2324-2346` | Ordem e tipos conferem. Descarta a expiração do premium, "prey enabled" e "magic shield ativo". |
| 0xA0 PLAYERDATACURRENT (S→C) | com erro | `src/client/protocolgameparse.cpp:2348-2400` | Zera a capacidade total (linhas 2356 e 2390). Faltam os 3 u16 finais (03-5, 03-6). |
| 0xA1 PLAYERSKILLS (S→C) | completo | `src/client/protocolgameparse.cpp:2402-2496` | A lista {u8,s16} já é lida. |
| 0xA2 PLAYERSTATE (S→C) | completo | `src/client/protocolgameparse.cpp:2498-2506` | u64 + u8 (Bakragore). Conferido com o .txt. |
| 0xA4 / 0xA5 / 0xA6 (S→C) | completo | `src/client/protocolgameparse.cpp:2523-2574` | Conferem. |
| 0x2E UNLOCKEDSPELLS (S→C) | completo | `src/client/protocolgameparse.cpp:2541-2551` | Confere. |
| 0x60 SPELLDATAMODIFICATION (S→C) | completo | `src/client/protocolgameparse.cpp:2555-2568` | O sentido do tipo leva ASSUMED(15.40). |
| 0x7B PLAYERGOODS (S→C) | com erro | `src/client/protocolgameparse.cpp:1700` | O contador u16 vai para um `uint8_t` (03-4). |
| 0x9B BLESSINGSDIALOG (S→C) | completo | `src/client/protocolgameparse.cpp:5006-5039` | Conferido campo a campo com o .txt. |
| 0x9C BLESSINGS (S→C) | completo | `src/client/protocolgameparse.cpp:843-849` | u16 + u8. |
| 0x9E PREMIUMTRIGGER (S→C) | existe sem uso | `src/client/protocolgameparse.cpp:2313-2322` | Lido e jogado fora. |
| 0xB0 OUTFITMEMORIAL (S→C) | falta | `src/client/protocolcodes.h:178` | Marcado como "not handled". O Canary envia (03-3). |
| 0xC1 VOCATION_SPECIFIC_PLAYERDATA (S→C) | verificar | `src/client/protocolgameparse.cpp:4587-4610` | O layout oficial não foi exportado. As virtues são lidas e descartadas. |
| 0xC8 OUTFIT (S→C) | com erro | `src/client/protocolgameparse.cpp:2827-2918` | Só o modo 0 (03-2, 03-22). |
| 0xEE RESOURCEBALANCE (S→C) | com erro | `src/client/protocolgameparse.cpp:863-890` | Tamanho errado em 0x3C, 0x50, 0x58 e 0x5A (03-1). |
| 0x28 DEAD (S→C) | completo | `src/client/protocolgameparse.cpp:1279-1292` | Confere. |
| 0x76 INSPECTIONLIST (S→C) | parcial | `src/client/protocolgameparse.cpp:1611-1638` | No ramo de item, o contador é tratado como constante (03-9). |
| 0xAF XPCHANGED (S→C) | existe sem uso | `src/client/protocolgameparse.cpp:4551-4555` | Dois s64 descartados. |
| 0x9D SWITCHPRESET (S→C) | existe sem uso | `src/client/protocolgameparse.cpp:851-854` | u32 descartado. |
| 0x1B SHOWMULTIOFFLINETRAININGDIALOG (S→C) | completo | `modules/game_skills/offlinetraining1524.lua` | Abre a janela de treino offline. |
| 0x6E SETVOCATION (C→S) | completo | `src/client/protocolgamesend.cpp:299-305` | u8. |
| 0xCF BLESSINGSDIALOG (C→S) | completo | `src/client/protocolgamesend.cpp:777-782` | Só o opcode. |
| 0xD2 GETOUTFIT (C→S) | com erro | `src/client/protocolgamesend.cpp:801-806` | Falta o u8 tipo (03-7). |
| 0xD3 SETOUTFIT (C→S) | parcial | `src/client/protocolgamesend.cpp:816-852` | Só existe o tipo 0. |
| 0xD4 MOUNT (C→S) | completo | `src/client/protocolgamesend.cpp:854-860` | bool. |
| 0xCD INSPECTOBJECT (C→S) | parcial | `src/client/protocolgamesend.cpp:1055-1080` | Os tipos 0, 1, 3 e 4 conferem com o .txt. O tipo 2 (u8+u8) não existe. |
| 0xCE INSPECTPLAYER (C→S) | com erro | `src/client/protocolgamesend.cpp:1087-1094` | Sempre manda o u32 e nenhum Lua chama a função (03-10). |
| 0x74 STARTOFFLINETRAINING (C→S) | completo | `src/client/protocolgamesend.cpp:287-297` | u8. |
| OutfitDialog e família (QML) | parcial | `modules/game_outfit/outfit.lua`, `outfitwindow.otui` | Modo normal completo. Faltam o gênero, o "Show Socket" e os modos de hireling, pódio e Character Info. |
| OutfitMemorialDialog | falta | nenhum | Depende do 0xB0. |
| BlessingsDialog | parcial | `modules/game_blessing/` | Estrutura e histórico ok. Textos, ícones e botões divergem. |
| inventory (painel) | parcial | `modules/game_inventory/` | Falta o aviso de capacidade e a cor da Cap. O tooltip do inbox diverge. |
| StatesBar | completo | `modules/game_interface/widgets/statsbar.lua` | Ver `docs/funcionalidades/hud/analise.md`. |
| StatusBar* (estilos) | verificar | `statsbar.lua` | Coberto pelos docs de HUD e opções. Não conferido aqui. |
| StatusBarProficiencyButton | verificar | `statsbar.lua:807-878` | Não conferido contra o QML. |
| skillswidget / SkillWidgetEntry | parcial | `modules/game_skills/` | Tooltips e imagens do XP Boost fora do oficial (03-21). |
| HitpointsManaPanel / EnergyBar | com erro | `modules/game_healthinfo/healthinfo.lua:8-14` | Barra com mínimo de 12 px e divisão sem testar zero (03-16). |
| ComboPointsAndSereneState | verificar | `statsbar.lua:499-528` | Ícones e tooltips não conferidos. |
| PremiumPanel / TibiaPremiumStateButton | falta | nenhum | 03-14. |
| InspectObjectDialog / ItemInfoDialog | parcial | `modules/game_inspect/` | Tamanho e rótulos diferem (03-17). |
| InspectPlayerDialog | parcial | `modules/game_inspect/` | Só o próprio personagem. |
| CharacterInfoDialog | verificar | `modules/game_cyclopedia/tab/character/` | Pertence à área Cyclopedia. |
| MultiOfflineTrainingDialog | completo | `modules/game_skills/offlinetraining1524.*` | Sem teste em jogo. |
| Janela de morte (0x28) | completo | `modules/game_playerdeath/playerdeath.lua` | Textos oficiais. Uma escolha leva ASSUMED. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 03-1 | erro | 0xEE lê como u64 os recursos 0x3C, 0x50, 0x58 e 0x5A, que o oficial lê como s32 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado\funcoes\14066c630.c:13-31` | `src/client/protocolgameparse.cpp:863-890` | alta | P | não |
| 03-2 | erro | 0xC8 só entende o modo 0, e o pódio (modo 5) desalinha **[Fase 1: parcial, ver a seção Situação]** **[Fase 3: feito]** | `...\pacotes 1540\servidor_para_cliente\jogador\0xC8_OUTFIT.txt` | `src/client/protocolgameparse.cpp:2878-2882` | alta | M | não |
| 03-3 | falta | 0xB0 OUTFITMEMORIAL sem leitor e sem janela **[Fase 2: feito em 2026-12-18 (offline)]** | `...\jogador\0xB0_OUTFITMEMORIAL.txt`; `qml/OutfitMemorialDialog.qml` | `src/client/protocolcodes.h:178` | alta | M | não |
| 03-4 | erro | 0x7B guarda o contador u16 num `uint8_t` **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\jogador\0x7B_PLAYERGOODS.txt` | `src/client/protocolgameparse.cpp:1700` | média | P | não |
| 03-5 | erro | 0xA0 zera a capacidade total a cada atualização **[Fase 1: corrigido em 2026-12-17 (offline)]** | `decompilado\funcoes\14065fdc0.c` (0xA0 não traz capacidade total) | `src/client/protocolgameparse.cpp:2356, 2390`; `modules/game_skills/skills.lua:628-643` | média | P | não |
| 03-9 | divergente | 0x76 (item) trata o contador de entradas como constante **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\cyclopedia\0x76_INSPECTIONLIST.txt` | `src/client/protocolgameparse.cpp:1626` | média | P | não |
| 03-7 | divergente | 0xD2 sai sem o byte de tipo **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\cliente_para_servidor\jogador\0xD2_GETOUTFIT.txt` | `src/client/protocolgamesend.cpp:801-806` | média | P | não |
| 03-6 | divergente | 0xA0: os 3 u16 finais do oficial não são lidos (nem enviados pelo Canary) **[Fase 1: adiado, depende do Canary]** **[Fase 3: feito]** | `decompilado\funcoes\14065fdc0.c:74-82` | `src/client/protocolgameparse.cpp:2385-2386` | média | M | sim |
| 03-8 | falta | 0xD3 tipos 1 e 2 e os modos de pódio, hireling e Character Info **[Fase 1: não feito]** **[Fase 2: parcial, feito em 2026-12-18 (offline)]** **[Fase 3: parcial]** | `...\jogador\0xD3_SETOUTFIT.txt`; `qml/OutfitDialog.qml:42-47` | `src/client/protocolgamesend.cpp:820` | média | G | não |
| 03-10 | divergente | 0xCE sempre manda o u32, e inspecionar outro jogador não existe **[Fase 3: parcial]** | `...\cyclopedia\0xCE_INSPECTPLAYER.txt` | `src/client/protocolgamesend.cpp:1087-1094`; `modules/game_interface/gameinterface.lua:868-871, 993-996` | média | M | sim |
| 03-12 | divergente | Blessings: textos de promoção inventados, penalidade fixa em 4 linhas **[Fase 4: feito em 2026-12-18 (offline)]** | `D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm` | `modules/game_blessing/blessing.lua:160-188` | média | P | não |
| 03-13 | divergente | Blessings: ícones próprios, sem dither, sem botão da Store por bênção **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `qml/BlessingsDialog.qml:53-157` | `modules/game_blessing/blessing.lua:146-150`; `modules/game_blessing/images/` | média | M | não |
| 03-14 | falta | PremiumPanel inexistente; 0x9E descartado | `qml/PremiumPanel.qml`; `...\jogador\0x9E_PREMIUMTRIGGER.txt` | `src/client/protocolgameparse.cpp:2313-2322` | média | G | não |
| 03-22 | divergente | getOutfit lê um u16 a mais quando o looktype é 0 (também no pódio vazio) **[Fase 1: parcial, ver a seção Situação]** **[Fase 3: feito]** | `0xC8_OUTFIT.txt` (visual(1,1,0)) | `src/client/protocolgameparse.cpp:3565-3566` | média | P | não |
| 03-11 | falta | Customise Character sem os botões de gênero | `qml/OutfitDialog.qml:838-871`; `qml/outfitdialog.js` | `modules/game_outfit/outfitwindow.otui` | baixa | M | não |
| 03-15 | falta | Inventário sem o aviso de capacidade e sem a cor da Cap; tooltip do inbox diverge | `qml/inventory.qml:146-236, 336-412` | `modules/game_inventory/inventory.otui:88` ("Open purse") | baixa | M | não |
| 03-16 | erro | Barra de vida e mana com mínimo de 12 px e divisão sem testar zero | `qml/EnergyBar.qml:27-30` | `modules/game_healthinfo/healthinfo.lua:8-14` | baixa | P | não |
| 03-17 | divergente | Janela Inspect com tamanho e rótulos fora do oficial **[Fase 4: feito em 2026-12-18 (offline)]** | `qml/InspectObjectDialog.qml`, `qml/InspectPlayerDialog.qml` | `modules/game_inspect/inspect.otui` | baixa | M | não |
| 03-18 | existe sem uso | onInspectionState grava log info a cada pacote | `qml/InspectPlayerDialog.qml` | `modules/game_inspect/inspect.lua:141-144` | baixa | P | não |
| 03-19 | existe sem uso | Campos descartados: virtues, 0xAF, 0x9D, premium, store boost | pacotes 1540 (`outros/0xAF`, `outros/0x9D`, `jogador/0x9F`) | `src/client/protocolgameparse.cpp:4551-4555, 851-854, 2328-2340, 2383, 4600-4606` | baixa | M | não |
| 03-20 | melhoria | game_paperdolls de demonstração carregado em todo jogo **[Fase 5: feito em 2026-12-18 (offline)]** | sem equivalente no QML | `modules/game_interface/interface.otmod:43`; `modules/game_paperdolls/paperdolls.lua:20-23` | baixa | P | não |
| 03-21 | divergente | Skills: tooltips de stamina e XP e imagem do botão XP Boost fora do oficial **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `client.en.qm` (xp_gain_*) | `modules/game_skills/skills.lua`; `skills.otui` | baixa | M | não |
| 03-23 | otimizacao | Customise Character lê a área de transferência a cada 500 ms | `qml/OutfitDialog.qml:905-915` | `modules/game_outfit/outfit.lua:890` | baixa | P | não |
| 03-24 | teste pendente | Customise Character testada só offline | — | `docs/funcionalidades/customise-character/implementacao.md` | baixa | P | não |
| 03-25 | teste pendente | Death Redemption e textos da morte sem teste em jogo | — | `modules/game_playerdeath/playerdeath.lua` | baixa | P | sim |
| 03-26 | teste pendente | Níveis de magia por elemento (0xA1) sem teste em jogo | — | `src/client/protocolgameparse.cpp:2429-2440` | baixa | P | sim |
| 03-27 (NOVO) | divergente | O pódio vazio do Canary soma o 03-22 ao 03-2 **[Fase 1: parcial, ver a seção Situação]** **[Fase 3: feito]** | `0xC8_OUTFIT.txt` | `src/client/protocolgameparse.cpp:2829` | média | P | não |

Os caminhos `qml/...` ficam na pasta do QML oficial extraído. Os caminhos `...\` começam em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540\servidor_para_cliente` (S→C) ou em `...\cliente_para_servidor` (C→S).

### Detalhe dos achados de severidade alta

**03-1. 0xEE com tamanho errado.** O decompilado `14066c630.c` lê s32 (chamada +0x58) para os tipos 0x1E-0x21, 0x3C, 0x50 e 0x56-0x5A, e u64 (chamada +0x40) para os demais. O OTClient só usa u32 em 0x1E-0x21, 0x56, 0x57 e 0x59 (`src/client/protocolgameparse.cpp:870-884`).

O Canary local já envia 0x3C e 0x50 como u32 (`resourceBalanceUsesU32`, `protocolgame.cpp:196-210`, que inclui `RESOURCE_NPC_TRADE_QUEST_FLAG_CURRENCY` e `RESOURCE_UNSPENT_SKILL_POINTS`). Assim, ao receber esses saldos, o cliente lê 4 bytes a mais e o resto do pacote vira lixo.

Correção: acrescentar `RESOURCE_NPC_STORAGE_TRADE`, `RESOURCE_WHEEL_POINTS`, `RESOURCE_ELITE_BOUNTY_POINTS` e o tipo 0x5A (sem nome hoje em `src/client/const.h`) ao ramo `getU32`.

**03-2. 0xC8 só com o modo 0.** Depois das três listas, o oficial lê u8 modo e um bool. Depois disso:

- modo 0: mais um bool;
- modo 3: mais um u32;
- modos 4 e 5: lista u16 n de {u16,u16};
- modo 5: ainda mais u16, u8, bool, bool e u8.

O OTClient sempre lê três u8 (`protocolgameparse.cpp:2878-2880`). O `sendPodiumWindow` do Canary (`protocolgame.cpp:9552-9640`) manda modo 5, contador 0, posição, itemId, stackpos e 3 u8. O cliente consome só 1 byte do contador, e os bytes que sobram são lidos como novos opcodes.

Correção: ler o modo e ramificar como o oficial. Levar modo e dados ao Lua e abrir a janela no modo de pódio (ligado ao 03-8). Corrigir junto o 03-22/03-27.

**03-3. 0xB0 sem leitor.** O script `data-otservbr-global/scripts/actions/other/outfit_memorial.lua:32-56` do Canary envia o layout do oficial:

- 3 u32 (custos do Golden Outfit);
- 3 listas u16 n de string;
- 6 u16 (tokens de prata e ouro do Royal Costume);
- mais 3 listas de nomes.

No OTClient o opcode cai em "not handled", e o resto da mensagem se perde.

Correção: leitor C++, evento Lua e janela `OutfitMemorialDialog` (500 px, abas Golden Outfit e Royal Costume, textos do `.qm`).

## 4. Incertos (o que falta para confirmar)

Nenhum achado ficou incerto. Algumas partes de achados confirmados não foram reconferidas a fundo:

- **03-13:** não abri o `graphics_resources.rcc` para conferir `images/blessings/blessings-icons.png` (576x64). Confirmei só que o módulo usa `1..8.png` e `1_on..8_on.png` próprios e escolhe o ícone pela posição `i`.
- **03-14:** a lista de mensagens por trigger do PremiumPanel ainda precisa ser tirada do `client.exe`.
- **03-6:** o sentido dos 3 u16 finais do 0xA0 continua ASSUMED(15.40) (Daily Reward e Anniversary). O decompilado só mostra que são 3 leituras u16, a terceira convertida em float.
- **0xC1:** o layout oficial não foi exportado. O leitor atual segue o Canary.

## 5. Refutados

Nenhum achado foi refutado. Uma parte do 03-12 foi retirada: a frase "Depending on the fair fight rules, you will lose between %1 and %2% less XP and skill points upon your next PvP death." **existe** no `client.en.qm`. O erro do OTClient nessa frase é só a quebra de linha manual, não o texto.

## 6. Testes pendentes em jogo

1. **0xEE:** abrir uma tela que mande o saldo 0x3C (troca com NPC que usa storage) ou 0x50 (pontos da Roda) e conferir se o cliente desconecta ou registra opcode desconhecido. Depois da correção, repetir.
2. **Pódio (0xC8 modo 5):** usar um Podium of Renown vazio e outro configurado. Hoje deve desalinhar. Depois da correção, a janela deve abrir no modo de pódio e enviar 0xD3 tipo 2.
3. **Outfit Memorial (0xB0):** usar o memorial no Canary e conferir as abas e as listas de nomes.
4. **Capacidade total:** depois de corrigir o 03-5, tomar dano (0xA0) e conferir o tooltip "You have X of Y capacity left" e a cor verde com bônus de capacidade.
5. **0x7B:** NPC de compra com mais de 255 tipos de item vendáveis no inventário.
6. **Inspeção de item (0x76):** inspecionar pelo Market e pela troca com NPC e conferir se não desalinha.
7. **Customise Character:** cores da montaria, ofertas da Store e Random Mount.
8. **Death Redemption:** morrer com e sem bênçãos e conferir a janela e os textos.
9. **Magic Level por elemento (0xA1):** personagem com bônus elemental e o tooltip do Magic Level.
10. **Barra de vida e mana:** vida e mana em 0 e máximo 0 (personagem sem mana) depois da correção do 03-16.
