---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---
# Auditoria 2026-12-17: Barras de ação, atalhos, magias, cooldowns e mira

Este documento é só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient e as fontes oficiais: dumps de pacotes em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`, QML e `spells.json` em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540`, decompilado em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado` e textos de `D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm`. Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 12-1 | corrigido em 2026-12-17 (offline) | 0x5E: id da habilidade e `canDecay` chegam ao Lua; parado em current/max sem decaimento, animação até 0 com decaimento. Tipo 1 (u8, u8) chama `onPassiveDataExtra` (`ASSUMED(15.40)`). |
| 12-4 | corrigido em 2026-12-17 (offline) | 0x9F casa a magia pelo id (`Spells.getSpellByIcon`), ignorando o id 0. |
| 12-20 | corrigido em 2026-12-17 (offline) | O cooldown é guardado mesmo com as opções desligadas; religar a opção redesenha na hora. |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 12-2 | adiado: depende do Canary (feito na Fase 3, ver a seção seguinte) | A remoção foi feita e desfeita na revisão: o Canary local ainda registra as 7 magias (48, 79, 95, 108, 109, 191, 277) e manda o 0xA4 com esses ids; sem as entradas o cooldown e a action bar perdiam os dados. Ficaram no `spells.lua` com o comentário de adiado. Fase 3: tirar do Canary e depois do cliente. |
| 12-3 | feito em 2026-12-18 (offline) | `SpellGroupNames` com os textos oficiais (Ultimate Strikes, Great Beams, Bursts of Nature, Stance) e `Spells.getGroupName`; Spell List, Magical Archives e o `cooldown.otui` usam os nomes oficiais. |
| 12-9 | feito em 2026-12-18 (offline) | Monk nas runas 30 e 78; a entrada duplicada de Magic Patch (id 172) saiu. |
| 12-12 | feito em 2026-12-18 (offline) | `getVisibleSlotCount(d) = max(1, floor((d+2)/36))` e passo de rolagem 36. Sobra: a margem do 1º botão (barra 2 px mais larga) e a margem do botão vazio lateral. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 12-2 | feito em 2026-12-18 (offline; Canary compilado) | No Canary, os 7 scripts (`conjure_bolt`, `conjure_piercing_bolt`, `conjure_poisoned_arrow`, `conjure_power_bolt`, `conjure_royal_star`, `conjure_sniper_arrow`, `mentor_other`) ficaram sem `register` (linha `-- spell:register()`, nada apagado); o NPC Enpa Rudra (`data-otservbr-global/npc/enpa_rudra.lua`) deixou de oferecer Mentor Other. No cliente, as 7 magias (48, 79, 95, 108, 109, 191, 277) saíram de `SpellInfo` em `spells.lua` e das prévias do Magical Archives (`previewdata.lua`). Suíte `fase3_magias`; a `fase2_magias` foi ajustada. |
| 12-7 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 12-13 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 12-7 | feito em 2026-12-18 (offline; Canary compilado) | Um 0x96 EDITTEXT de um spellbook só para leitura abre o ShowSpellBookDialog (`SpellBookWindow`, moldura de 313 px do TextWindow): título "Spellbook", o livro, "You read the following:", o texto, "Magical Archive" (abre a Cyclopedia em Magical Archives) e Ok. Os ids de spellbook vêm do `spellbook.lua` do Canary (`ASSUMED(15.40)`). O Canary não precisou mudar. |
| 12-13 | feito em 2026-12-18 (offline; Canary compilado) | O escritor oficial do 0x96 não está no decompilado (só o montador protobuf `FUN_14071e170`; o `.txt` diz "somente opcode"). Ficou o comentário `ASSUMED(15.40)` no u8 de mira e na posição das opções 1 e 2, no `sendTalk` do cliente e no `parseSay` do Canary (leitura tolerante). |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 12-6 | feito em 2026-12-18 (offline) | Barra pelo `CooldownBar.qml`: ícone 22 x 24 com a moldura `button-textured-up`, sombra preta 0.7 sem cooldown, barra de 2 px que encolhe pelo relógio (`updateCooldowns(now)`, um `cycleEvent` de 50 ms), passo de 25 px (margem 4 pela regra de âncora do OTUI), separador de 24 px; ids e API do vBot mantidos. |
| 12-19 | refutado | Já estava certo: `modules/game_cooldown/cooldown.otui:127` tem `!tooltip: tr('Ultimate Strikes')`, igual a `spellcooldown_spell_ultimate_strikes`. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 12-10 | feito em 2026-12-18 (offline) | `gamelib/spells.lua` monta um índice por palavras e por id uma vez; as multi actions guardam a magia até o texto mudar. |
| 12-8 | adiado | Tirar a janela Ctrl+K apagaria os atalhos que o usuário já gravou nela e quebraria `game_actionbar` (`canPerformKeyCombo`, `toggleChaseMode`) e o botão das Opções. Antes é preciso migrar os atalhos e o usuário decidir para onde. |
| 12-15 | refutado | Fora do mobile o `init` sai na primeira linha; o custo é só ler o script. Tirar o módulo quebraria o modo mobile. |

## 1. Resumo

A área está bem adiantada. Todos os pacotes servidor→cliente da área (0x2E, 0x60, 0xA4, 0xA5, 0xA6, 0x5E e a lista de magias do 0x9F) são lidos na mesma ordem e com os mesmos tipos do client.exe 15.40, então nada desalinha o protocolo. As telas oficiais das barras (barra com setas, botão, multi-ação, containers laterais, diálogos Assign Spell/Object/Text/Passive e gravação de atalho) foram portadas.

Os problemas estão no uso dos dados, e não na leitura dos bytes:

- O 0x5E descarta o id e ignora o `canDecay`, por isso o cooldown do Gift of Life anda mesmo quando o servidor diz que está parado.
- A lista de magias do 0x9F é convertida por `clientId` (ícone) em vez de id da magia.
- A checagem de "magia aprendida" da barra de ação é código morto, e os deltas do 0x60 não chegam à barra.
- `spells.lua` tem 7 magias que não existem no `spells.json` 15.40 (o auditor contou 6), falta Monk em 2 runas e os nomes de grupo aparecem crus.
- A barra de cooldown tem estilo e animação diferentes do `CooldownBar.qml`.
- Falta o diálogo do Spellbook.
- O formato do byte de mira no TALK 0x96 é dedução, e o código não leva o marcador `ASSUMED(15.40)`.

Números da verificação: **17 confirmados** (2 com detalhes corrigidos), **0 refutados**, **1 incerto** e **3 novos**.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x96 TALK (cliente→servidor) com mira | verificar | `src/client/protocolgamesend.cpp:542-578`; `src/client/game.cpp` (talkAimed); `modules/game_spellaim/spellaim.lua` | O dump oficial `cliente_para_servidor/chat/0x96_TALK.txt` está como "somente opcode". O byte de mira vai em todo TALK, inclusive em privado e canal. Só foi conferido contra o Canary local, que foi modificado para ler o byte de forma tolerante (`msg.canRead`). Sem `ASSUMED(15.40)` (12-13). |
| 0xA4 SPELLDELAY | completo | `src/client/protocolgameparse.cpp:2523-2529` | u16 + u32, igual ao dump (função 140663130). Conferido. |
| 0xA5 SPELLGROUPDELAY | completo | `src/client/protocolgameparse.cpp:2531-2537` | u8 + u32, igual ao dump (140663170). Conferido. |
| 0xA6 MULTIUSEDELAY | completo | `src/client/protocolgameparse.cpp:2570-2574`; `modules/game_actionbar/game_actionbar.lua:644-658` | u32, igual ao dump. O filtro por categoria do Market (Potions/Runes/Tools) é heurística do OTC, não está no oficial. |
| 0x2E UNLOCKEDSPELLS | parcial | `src/client/protocolgameparse.cpp:2541-2550`; `modules/game_spelllist/spelllist.lua` | Bytes iguais (u16 n, n×u16). A barra de ação não usa a lista (12-5). |
| 0x60 SPELLDATAMODIFICATION | parcial | `src/client/protocolgameparse.cpp:2555-2568`; `modules/gamelib/spells.lua:951-975` | Bytes iguais (u16 n, n×{u16, u8, s32}). Só a Spell List e o Magical Archive aplicam os deltas (12-5). O comentário do C++ está errado (12-14). |
| 0x5E PASSIVEABILITYDATA | com erro | `src/client/protocolgameparse.cpp:4828-4843`; `modules/game_actionbar/game_actionbar.lua:604-610` | Os bytes são consumidos certo (u8, u8; tipo 0: u32, u32, bool; tipo 1: u8, u8), mas o uso está errado (12-1). |
| 0x9F PLAYERDATABASIC (lista de magias) | com erro | `src/client/protocolgameparse.cpp:2324-2346`; `modules/game_actionbar/game_actionbar.lua:613-621` | A ordem confere com o dump (bool, u32, u8, bool, u16 n, n×u16, bool), mas o dump oficial está com status "revisar" (laço sem contador identificado). O Lua converte pelo id errado (12-4). |
| `spells.json` × `modules/gamelib/spells.lua` | parcial | `modules/gamelib/spells.lua:35-262` | 204 entradas e 203 ids distintos. 7 magias a mais, runas 179/180 ausentes de propósito, Monk faltando em 2 runas, uma chave duplicada (12-2, 12-9). |
| ActionBar.qml (barra, setas, rolagem) | parcial | `modules/game_actionbar/otui/actionbar.otui`; `modules/game_actionbar/logics/ActionBarOptions.lua:162,241` | Setas e imagens conferem. O cálculo de botões visíveis difere do oficial (12-12). |
| ActionBarButton.qml | completo | `modules/game_actionbar/otui/actionbutton.otui`; `logics/ActionButtonLogic.lua` | Não refeito em detalhe nesta verificação. |
| ActionBarMultiActionButton / Expandable | completo | `otui/multiaction.otui`; `logics/MultiActionLogic.lua` | Sobre o desempenho, ver 12-10. |
| Horizontal/VerticalActionBarContainer | completo | `otui/sideactionbar.otui`; `modules/client_options/data_options.lua` | 9 barras (3 embaixo, 3 à esquerda, 3 à direita). |
| AssignSpellActionDialog (Target Options) | completo | `otui/assign.otui`; `logics/ActionAssignmentWindows.lua` | Testado antes (ver [roteiro de mira e ícones](../../funcionalidades/mira-e-icones/roteiro.md)). |
| AssignObjectActionDialog | completo | `otui/assign.otui`; `ActionAssignmentWindows.lua` | 6 opções de uso e Smart Mode. |
| AssignTextActionDialog | parcial | `modules/game_actionbar/otui/assign.otui:303-308` | Sem o limite de 255 caracteres (12-11). |
| AssignPassiveAbilityActionDialog / PassiveAbilityList | completo | `otui/assign.otui`; `ActionAssignmentWindows.lua` | Só o Gift of Life, como os textos oficiais indicam. |
| RecordKeyboardShortcutDialog | completo | `logics/ActionHotkeys.lua` | Também checa conflito com `game_hotkeys` e com os Keybinds. |
| CooldownBar.qml | com erro | `modules/game_cooldown/cooldown.otui`; `modules/game_cooldown/cooldown.lua` | Estilo, animação e estado oculto divergem (12-6). |
| SpellList / SpellListSidebarWidget | parcial | `modules/game_spelllist/spelllist.lua`, `spelllist.otui` | Os nomes de grupo aparecem crus (12-3), e entram as magias que não existem no oficial (12-2). |
| ShowSpellBookDialog | falta | nenhuma tela em `modules/` | Ver 12-7. |
| Mira de magias (crosshair, cursor, alvo, si mesmo) | completo | `modules/game_spellaim/spellaim.lua`; `modules/corelib/ui/uitargetselection.lua` | O `spells.json` tem 5 magias com `crossHairTarget`. O formato do envio está em "verificar" (linha do 0x96). |
| OptionsPageHotkeys (oficial) × `game_hotkeys` (Ctrl+K) | verificar | `modules/game_hotkeys/hotkeys_manager.lua:69-78` | O oficial só tem a página Custom Hotkeys nas Opções, sem janela própria (12-8). |
| `game_shortcuts` | existe sem uso | `modules/game_shortcuts/shortcuts.lua:6` | Só roda em mobile (12-15). |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 12-1 | erro | 0x5E: id e `canDecay` descartados; o cooldown do Gift of Life anda mesmo parado **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\pacotes 1540\servidor_para_cliente\outros\0x5E_PASSIVEABILITYDATA.txt` | `src/client/protocolgameparse.cpp:4828-4843`; `modules/game_actionbar/game_actionbar.lua:604-610`; `modules/game_actionbar/logics/ActionButtonLogic.lua:872-913` | média | P | não |
| 12-4 | erro | `onSpellsChange` (0x9F) busca a magia por `clientId` em vez de id **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\servidor_para_cliente\jogador\0x9F_PLAYERDATABASIC.txt`; Canary `protocolgame.cpp:6131-6146` (envia `getSpellId()`) | `modules/game_actionbar/game_actionbar.lua:613-621` | média | P | não |
| 12-5 | existe sem uso | Checagem de "magia aprendida" (`needLearn`) é código morto; 0x2E e 0x60 não chegam à barra | `0x2E_UNLOCKEDSPELLS.txt`; `0x60_SPELLDATAMODIFICATION.txt`; `...\decompilado\addr_1406d27e0.c` | `logics/ActionButtonLogic.lua:161`; `logics/MultiActionLogic.lua:58`; `modules/game_cooldown/cooldown.lua:87`; `modules/gamelib/spells.lua:929-975` | média | P | não |
| 12-2 | divergente | 7 magias que não existem no `spells.json` 15.40 entram na Spell List (corrigido: o auditor contou 6) **[Fase 2: adiado, depende do Canary]** **[Fase 3: feito]** | `...\recursos-exe-1540\spells.json` (sem 48, 79, 95, 108, 109, 191, 277) | `modules/gamelib/spells.lua:82,101,118,123,124,193,223`; `spells.lua:335-341` | média | P | não |
| 12-3 | divergente | Nomes de grupo crus ("UltimateStrikes", "GreatBeams", "BurstsOfNature", "Virtue") no lugar de "Ultimate Strikes", "Great Beams", "Bursts of Nature", "Stance" **[Fase 2: feito em 2026-12-18 (offline)]** | `client.en.qm`; `spells.json` (SPELLGROUP_STANCE) | `modules/gamelib/spells.lua:280-292,900-911`; `modules/game_spelllist/spelllist.lua:130`; `game_cyclopedia/tab/magicalArchives/magicalArchives.lua:207,227`; `modules/game_cooldown/cooldown.otui:127,163` | média | P | não |
| 12-6 | divergente | Barra de cooldown com estilo e animação diferentes do `CooldownBar.qml` **[Fase 4: feito em 2026-12-18 (offline)]** | `...\recursos-exe-1540\qml\CooldownBar.qml`; `qml\TibiaStyle.qml:329-331` | `modules/game_cooldown/cooldown.otui`; `modules/game_cooldown/cooldown.lua:180-299` | média | M | não |
| 12-13 | suposição | Byte de mira no TALK 0x96 sem marcador `ASSUMED(15.40)` **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `...\cliente_para_servidor\chat\0x96_TALK.txt` (somente opcode) | `src/client/protocolgamesend.cpp:542-578` | média | M | sim |
| 12-7 | falta | Diálogo do Spellbook (`ShowSpellBookDialog`) **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `qml\ShowSpellBookDialog.qml`; `client.en.qm` ("Spellbook", "You read the following:", "Magical Archive") | nenhuma tela em `modules/` | baixa | M | sim |
| 12-8 | divergente | Janela legada de Hotkeys (Ctrl+K) convive com as barras; o oficial só tem a página Custom Hotkeys das Opções **[Fase 5: adiado]** | `qml\OptionsPageHotkeys.qml` (não há outro QML de hotkeys) | `modules/game_hotkeys/hotkeys_manager.lua:69-78,461`; `modules/game_interface/interface.otmod:19`; `logics/ActionHotkeys.lua` | baixa | M | não |
| 12-9 | erro | Falta Monk nas runas 30 e 78; chave duplicada morta de Magic Patch com id 172 **[Fase 2: feito em 2026-12-18 (offline)]** | `spells.json` (ids 30 e 78: Paladin, Sorcerer, Druid, Monk; 172 = Mud Attack; 174 = Magic Patch) | `modules/gamelib/spells.lua:67,100,183,186` | baixa | P | não |
| 12-10 | otimização | Buscas lineares em todas as magias a cada pacote de cooldown **[Fase 5: feito em 2026-12-18 (offline)]** | n/a | `modules/game_actionbar/game_actionbar.lua:454-600` (473, 542); `modules/gamelib/spells.lua:359-368,424`; `modules/game_cooldown/cooldown.lua:56` | baixa | P | não |
| 12-11 | divergente | Assign Text sem limite de 255 caracteres | `qml\AssignTextActionDialog.qml:57`; `qml\TibiaStyle.qml:6,304` | `modules/game_actionbar/otui/assign.otui:303-308`; `src/client/protocolgamesend.cpp:547-550` | baixa | P | não |
| 12-12 | erro | Cálculo de botões visíveis difere do oficial (`floor(d/36)` contra `floor((d+2)/36)`); 36 fixo; passo de rolagem 37 **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\ActionBar.qml:94-96`; `TibiaStyle.qml:469-470` | `logics/ActionBarOptions.lua:162,241,254,265`; `otui/sideactionbar.otui:87`; `otui/actionbar.otui:102`; `data/styles/0-tokens.otui:274,279` | baixa | P | não |
| 12-14 | melhoria | Comentários desatualizados: tipos do 0x60 no C++, opcode 228 no spellaim, flag `tierUpgradeFeatureEnabled` | `...\decompilado\addr_1406d27e0.c` (tipo 0 int em +0xd8; tipos 1-3 int64) | `src/client/protocolgameparse.cpp:2552-2554`; `modules/game_spellaim/spellaim.lua:15-16`; `modules/game_cooldown/cooldown.lua:14,95,155-157` | baixa | P | não |
| 12-15 | existe sem uso | `game_shortcuts` carregado sem efeito no desktop **[Fase 5: refutado]** | n/a | `modules/game_shortcuts/shortcuts.lua:6`; `modules/game_interface/interface.otmod:11` | baixa | P | não |
| 12-19 NOVO | divergente | Tooltip "Ultimate Strike" (singular) na barra de cooldown; o oficial é "Ultimate Strikes" **[Fase 4: refutado]** | `client.en.qm` | `modules/game_cooldown/cooldown.otui:127` | baixa | P | não |
| 12-20 NOVO | erro | Com "graphicalCooldown" e "cooldownSecond" desligados, `onSpellCooldown` sai antes de gravar `spellCooldownCache`: ao religar a opção no meio de um cooldown, nada aparece até o próximo pacote. O mesmo vale para `updateActionPassive`. **[Fase 1: corrigido em 2026-12-17 (offline)]** | n/a | `modules/game_actionbar/game_actionbar.lua:454-464`; `logics/ActionButtonLogic.lua:872-876` | baixa | P | não |
| 12-21 NOVO | verificar | O dump oficial do 0x9F está com status "revisar" (laço sem contador identificado). A ordem bate com o OTC e com o Canary, mas o contador u16 é dedução. | `...\servidor_para_cliente\jogador\0x9F_PLAYERDATABASIC.txt` | `src/client/protocolgameparse.cpp:2334-2343` | baixa | P | não |

Os achados 12-16 e 12-17 (testes pendentes) foram confirmados e estão na seção 6.

### Detalhes dos achados de severidade média

Nenhum achado ficou com severidade alta. Seguem os de severidade média.

**12-1 (0x5E).** `parsePassiveCooldown` lê e descarta o primeiro u8 (id da habilidade) e, no tipo 1, os dois u8. O `canDecay` chega a `onPassiveData(current, max, canDecay)`, mas o Lua guarda só `cooldown` e `max`. `updateActionPassive` sempre inicia a animação com `current*1000` e agenda o fim para esse mesmo tempo. Quando o servidor manda `canDecay=0` (por exemplo, em PZ), o botão mostra o tempo caindo e "termina" antes da hora. A porcentagem também parte do restante, e não da razão restante/total que o oficial usa. Correção: guardar `canDecay` e `max`; com `canDecay=0`, congelar o botão na fração `current/max`; com `canDecay=1`, animar de `current/max` até 0 em `current` segundos. Guardar o id para quando houver mais de uma habilidade.

**12-4 (0x9F).** O 0x9F manda ids de magia. `Spells.getSpellByClientId(spellId)` procura pelo índice do ícone: o id 1 (Light Healing, ícone 5) vira outra magia. Correção: buscar pelo id (`Spells.getSpellByIcon` já compara `spell.id`, apesar do nome) ou montar um índice por id. Hoje o erro não aparece porque quem lê `spellListData` depende de `needLearn` (12-5).

**12-5 (magia aprendida).** Nenhuma entrada de `spells.lua` define `needLearn`, então a checagem nunca liga. Correção: trocar por `Spells.isUnlocked(spellData) == false`, que usa o 0x2E. Aplicar `Spells.applyModification(info, SpellModification.Mana, info.mana)` na checagem de mana e `CooldownMilliseconds` no tooltip da barra de cooldown (`cooldown.lua:87`).

**12-2 (magias a mais).** As magias Conjure Poisoned Arrow (48), Conjure Bolt (79), Conjure Power Bolt (95), Conjure Sniper Arrow (108), Conjure Piercing Bolt (109), Conjure Royal Star (191) e Mentor Other (277) não existem no `spells.json`. Correção do auditor: só 48, 79 e 191 têm `clientId = 0`; 95 usa 89, 108 usa 105 e 109 usa 48 (ícones de outras magias). A base veio do Canary (comentário "spells from canary" em `spells.lua:32`). Correção: tirá-las de `SpellInfo` ou marcá-las para não entrarem em `Spells.getSpellList`. O servidor pode até aceitá-las, mas o cliente oficial não as mostra.

**12-3 (nomes de grupo).** `getGroupTexts` concatena os valores de `SpellGroups`, que também servem de id de widget. Correção: criar uma tabela separada de rótulos (`tr('Ultimate Strikes')`, `tr('Great Beams')`, `tr('Bursts of Nature')`, `tr('Stance')`) e usá-la na Spell List, no Magical Archive e nos tooltips de `cooldown.otui` (inclui 12-19).

**12-6 (barra de cooldown).** Oficial: ícone com moldura `button-textured-up.png`; barra embaixo do ícone, com fundo preto e preenchimento branco que encolhe por `NumberAnimation` de restante/total; sombra preta 0.7 quando não está em cooldown; altura 24; espaçamento 3. OTC: `UIProgressRect` radial, com o progresso somando `10000/duration` a cada `scheduleEvent` de 100 ms (`cooldown.lua:186`), o que atrasa quando o cliente está carregado; grupos fixos mostrados por índice (`cooldown.lua:105`). Com a janela oculta, `onSpellCooldown` e `onSpellGroupCooldown` saem sem gravar o estado (`cooldown.lua:226,261`). Correção: animar pelo relógio (`g_clock.millis()` contra o fim gravado), gravar o estado mesmo oculta e refazer o visual com as imagens do rcc.

**12-13 (mira no TALK).** O código grava `aimOption` sempre e a posição só para as opções 1 e 2. Não há decompilado nem captura do envio oficial. Correção imediata: pôr o marcador `ASSUMED(15.40)` em `sendTalk`. Para confirmar, decompilar a função de envio do TALK ou capturar o tráfego do cliente oficial.

## 4. Incertos (o que falta para confirmar)

- **12-18: tipo 1 do 0x5E (dois u8).** O client.exe aceita o tipo 1 (campos +0x2c e +0x30). O OTC descarta esses bytes e o Canary nunca os envia. Para saber o que significam (outra habilidade passiva ou outro estado), falta decompilar `FUN_140676330` e o consumidor desses campos.
- **12-7 (como o Spellbook é aberto).** Que a tela falta está confirmado. Falta saber como o oficial a abre (texto de item via 0x96 EDITTEXT/READ, ou evento local) para ligá-la ao pacote certo.

## 5. Refutados

Nenhum achado foi refutado. Dois tiveram detalhes corrigidos:

- **12-2:** são 7 magias a mais, não 6 (faltava a Conjure Sniper Arrow, 108). Só 3 delas têm `clientId = 0`.
- **12-11 e 12-12:** linhas corrigidas. O `maximumLength` está em `AssignTextActionDialog.qml:57`, e o `step: 37` está em `otui/actionbar.otui:102`.

## 6. Testes pendentes em jogo

- **12-16:** comparar a mira (TALK 0x96 com as opções 0 a 4) com o tráfego do cliente oficial. Hoje só funcionou com o Canary modificado (`docs/funcionalidades/magias-e-stances/implementacao.md`).
- **12-17, 0x60:** deltas da Roda e dos augments na Spell List e, depois de corrigido, na barra de ação (mana e cooldown).
- **12-17, 0x2E:** filtro Learnt Spells, auto-inserção na barra e, depois do 12-5, botão desativado para magia não aprendida.
- **12-17, 0x5E:** Gift of Life com `canDecay` 0 (dentro de PZ) e 1 (em combate); conferir que o botão para e retoma.
- **0xA4/0xA5:** barra de cooldown com a janela oculta e depois mostrada no meio de um cooldown (12-6), e opções de cooldown religadas no meio de um cooldown (12-20).
- **Magias 300-319:** dependem do Canary compilado (ver [roteiro de mira e ícones](../../funcionalidades/mira-e-icones/roteiro.md)).
