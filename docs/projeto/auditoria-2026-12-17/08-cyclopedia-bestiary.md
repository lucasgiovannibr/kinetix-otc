---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Cyclopedia, Bestiary, Bosstiary, Highscores, casas, mapa e minimapa

Este documento é só análise: nenhum código foi alterado. Conferi lendo o código do OTClient, os `.txt`/`.json` oficiais de `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`, o decompilado `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado\addr_1406652e0.c` (0xD7), os textos de `D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm` e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 08-7 | corrigido em 2026-12-17 (offline) | 0xDA tipo 10: bool e, só se for diferente de 0, bool, bool, string16 e lista. |
| 08-8 | corrigido em 2026-12-17 (offline) | 0xDA tipo 8: outfits de hireling como n × {string16, u8}. |
| 08-9 | corrigido em 2026-12-17 (offline) | 0xDA tipo 6: item desconhecido ainda tem o u32 lido (tier tomado como ausente, `ASSUMED(15.40)`). |
| 08-17 | corrigido em 2026-12-17 (offline) | Leitores C++ de reserva: 0xDA tipo 5 (u16, u16, u16 n × {u16, u32, bool; se bool: str, str, u8}), tipo 11 com o u8 id em cada título; 0xC3 com o bool só na ação 1 com resultado 0. |
| 08-18 | corrigido em 2026-12-17 (offline) | 0xDA, 0xC3 e 0xC7 desregistrados em `onGameEnd` e `onTerminate`. |
| 08-25 | parcial | O contador do 0x76 foi corrigido no 03-9; a leitura extra da feature `GameWingsAurasEffectsShader` não foi revista. |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 08-20 | feito em 2026-12-18 (offline) | A aba Map não chama mais `saveOtmm`, `g_minimap.clean()` nem `loadOtmm`: usa o minimapa que o `game_minimap` carrega. |
| 08-21 | feito em 2026-12-18 (offline) | Boss Slots desenha os dois slots; bloqueado mostra "Slot %d: Locked" e "Unlocks at %d Boss Points" (ou o texto de Prowess quando o u32 é 0); boss inativo com o texto oficial; sem `todaySlotData` não quebra. |
| 08-22 | parcial: feito em 2026-12-18 (offline) | Lua: coluna Loyalty Title (`ASSUMED(15.40)` para quando aparece), linha do jogador pelo bool `isPlayer`, "No highscores available.", título da coluna (Points/Skill Level/Score), tipos de mundo como caixas criadas de uma lista. Adiado, depende do C++ e do Canary (Fase 3): o leitor do 0xB1 não avisa o Lua quando não há dados e lê a lista de mundos e de tipos de mundo e o bool da coluna de outro jeito que o `.txt`; o Canary manda 1 mundo e 0 tipos, por isso funciona hoje. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 08-1 | feito em 2026-12-18 (offline; Canary compilado) | 0xD7: depois dos três u16 vem um bool (significado `ASSUMED(15.40)`); estrelas, ocorrência e loot só a partir do nível 1; o bloco de charm a partir do nível 2; elementos e locais a partir do nível 3. Cliente e Canary iguais (no Canary o loot ficou limitado a 255). No estágio 0 a tela deixa estrelas e diamantes vazios e as dicas com '?'. |
| 08-2 | feito em 2026-12-18 (offline; Canary compilado) | 0xD7: elementos em s16 e locais como u16 n × string16. O C++ passa `locations` (lista) e `location` (unida); a tela mostra um local por linha e valor negativo como "gets healed" (texto do `client.en.qm`), com a barra vazia. |
| 08-3 | feito em 2026-12-18 (offline; Canary compilado) | 0xD6: bool depois da raça e, com progresso, a ocorrência e mais um u8 (`flag` e `extra`, significado `ASSUMED(15.40)`). |
| 08-4 | feito em 2026-12-18 (offline; Canary compilado) | 0xB1 S→C lido inteiro como no oficial: status (diferente de 0 chama `onProcessHighscoresNoData`), u8 n mundos + mundo escolhido, u8 n tipos de mundo, s8 (BattlEye escolhido, `ASSUMED(15.40)`), vocações em s32 + escolhida, categorias + escolhida, páginas, entradas {u32, string16, string16, u8, string16, u16, bool jogador, u64}, s8, bool da coluna de título, u8 e u32. A tela mostra sempre os 5 tipos de mundo (a lista do pacote marca os que vierem, `ASSUMED(15.40)`). |
| 08-5 | feito em 2026-12-18 (offline; Canary compilado) | 0xB1 C→S: o cliente grava o terceiro u8 0 depois do mundo (`ASSUMED(15.40)`) e o Canary (`parseHighscores`) o lê. O u8 do tipo de mundo virou máscara de bits dos tipos marcados (`ASSUMED(15.40)`; o Canary lê e descarta). |
| 08-6 | feito em 2026-12-18 (offline; Canary compilado) | 0xDA tipo 1: perícias por contador u8 (id 1 = nível de magia), nível de magia especializado em s16 e os três u16 do fim (4º argumento de `onParseCyclopediaCharacterGeneralStats`, significado `ASSUMED(15.40)`). No Canary o especializado passou a `int16` e a posição do buffer é restaurada depois de regravar o contador. |
| 08-10 | feito em 2026-12-18 (offline; Canary compilado) | 0xD8: a lista final é u16 n × {u16 raça, bool, bool e, se o segundo bool for verdadeiro, u8}; o cliente guarda `finishedMonsterEntries` e mantém `finishedMonsters`. O Canary grava u16, bool 1, bool 0 no lugar do u32. |
| 08-11 | feito em 2026-12-18 (offline; Canary compilado) | 0xE4: o charm só quando a ação não é 3 e a raça só na ação 1, dos dois lados. `g_game.BuyCharmRune(action, charmId, raceId)`; "Reset all" manda `BuyCharmRune(3, 0, 0)` (antes, charm -58). |
| 08-12 | parcial: feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 08-22 | feito em 2026-12-18 (offline; Canary compilado) | Leitor C++ do 0xB1 feito com o 08-4; a tela segue o contrato novo ("No highscores available." só sem dados; com status 0 e lista vazia aparece a tabela vazia, como o `HighscorePage.qml`). |
| 08-26 | parcial: feito em 2026-12-18 (offline; Canary compilado) | O u32 do 0xCE só vai nas abas 1 a 5 (ver 03-10). `g_game.inspectCharacter` continua sem chamador (inspecionar outro jogador, adiado). |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 08-12 | parcial: feito em 2026-12-18 (offline; Canary compilado) | Cyclopedia Map no formato oficial. O decompilado (`1406693f0`, `140687a10`) mostra o que o `.txt` não mostra: os subtipos 0, 2, 5 (cada item) e 6 leem também uma posição, e o subtipo 10 existe (u16). O 0xDB tem 3 formas: 0 + u16, 1 + u16 + u32 (doação), 2 + u16. Cliente (`tab/map/map.lua`): o 0xDD é registrado em Lua (o subtipo 0 e um desconhecido voltam ao C++), os subtipos 1 a 11 são lidos e guardados; cor da subárea pelo estado, passagens com filtro e "Passage to: %1", área atual pelo subtipo 10, quadro Subarea com progresso, Start Discovering e Reset Points of Interest (0xDB 0 e 2), doação (0xDB 1) com confirmação; saíram os dois `getClientVersion()`. Canary: lib `data/libs/systems/cyclopedia_map.lua` com um gravador por subtipo, exploração por jogador no KV (sem migração), `areas_data.lua` gerado do `map-*.dat` (28 áreas, 445 subáreas, 212 com retângulo), 7 pontos por subárea achados a 1 sqm (`ASSUMED(15.40)`), módulo recvbyte 219 e creaturescript de login, think e logout. **Falta para funcionar em jogo:** registrar o byte 219 em `data/modules/modules.xml` (sem a linha o 0xDB vai ao C++, que lê e ignora). **Ficou:** doação sem efeito, raids, passagens, criaturas e Bestiary sem quem os mande (sem regra nem dado oficial); o enum C++ `CyclopediaMapData_t` sem o 11; o ramo `GameMinimapRemove` do `parseAutomapFlag` lê um byte a mais no subtipo 0; `game_cyclopedia.lua` não chama `Cyclopedia.unregisterMapPackets()` no `terminate`. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 08-19 | parcial: feito em 2026-12-18 (offline) no cliente | Acabou o pedido a cada segundo e a cada troca de aba: pede ao abrir e, com a janela visível, 500 ms depois de mudar a capacidade ou uma entrada do Bestiary, no máximo um por segundo. Adiado: o Canary mandar o `0xEE` sozinho quando o dinheiro muda. Até lá, mudança de saldo que não mexe na capacidade nem no Bestiary só aparece ao reabrir. |
| 08-29 | feito em 2026-12-18 (offline) | `refreshBossSlots` mantém um só `0xAF` pendente, cancelado ao trocar de aba ou fechar. |

## 1. Resumo

A área está quase toda implementada. Estas partes seguem o oficial:
- as 9 abas da Cyclopedia;
- o Boss Difficulty (0x2F/0xC2);
- as casas (0xC7/0xC3 lidos em Lua);
- o 0xDA tipos 3, 4, 5, 11, 13, 14 e 15;
- os pedidos 0x2A, 0xAD, 0xAE, 0xAF, 0xB0, 0xE1, 0xE3 e 0xE5.

O maior risco é de bytes. Em vários pacotes o OTClient lê o que o Canary local manda, e não o que o `client.exe` 15.40 lê:
- 0xD6, 0xD7 e 0xD8 (Bestiary e Charms);
- 0xB1 (Highscores, nos dois sentidos);
- 0xDA tipos 1, 8 e 10;
- 0xE4 (Charms).

Hoje funciona porque os dois lados combinam. Com um servidor fiel ao oficial, o pacote sai desalinhado e o resto da mensagem se perde. A correção desses pacotes precisa ser feita no cliente e no Canary juntos.

Faltam funcionalidades inteiras:
- **Cyclopedia Map:** sem exploração, doações, raids, ocorrência de criaturas e reset de pontos de interesse. O 0xDD só aceita o subtipo 0, e um subtipo diferente lança exceção. O 0xDB não existe.
- **Dados que chegam e são descartados:** 0x61 (Bosstiary), 0xE6 (destaque) e 0xC6 (casas). Os valores ficam fixos no Lua.
- **Boss Slots:** não desenha o slot bloqueado nem o slot inativo, e pode dar erro de Lua se o slot do dia vier vazio.
- **Highscores:** sem coluna Loyalty Title, sem tela "sem dados" e com os tipos de mundo fixos.

Há também:
- handlers de opcode que nunca são desregistrados;
- um pedido de saldo (0xED) a cada 1 s;
- a aba Map grava e recarrega o `g_minimap` global a cada abertura.

| Veredito | Quantidade |
|---|---|
| Confirmados | 28 (mais 2 testes pendentes que procedem) |
| Refutados | 0 achados inteiros (2 detalhes corrigidos, ver seção 5) |
| Incertos | 2 |
| Novos (NOVO) | 1 (incerto) |

## 2. Cobertura

Conferi por amostragem, lendo o `.txt` oficial e o leitor ou envio do OTClient: 0x61, 0x62, 0x73, 0xB9, 0xD5, 0xD6, 0xD7, 0xD8, 0xD9, 0xDD, 0xE6, 0xB1, 0xC3, 0xC6, 0x76, 0x77, o 0xDA inteiro, 0xAD, 0xB1 (envio), 0xCD, 0xCE, 0xDB, 0xE2, 0xE4 e 0xE5.

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x2F BOSSDIFFICULTYSELECTION (S→C) | completo | `modules/game_bossdifficulty/bossdifficulty.lua:239-283` | Conferido pelo auditor com o leitor 14065e240; testado em jogo em 2026-12-05. |
| 0xC2 BOSSDIFFICULTYSELECTION (C→S) | completo | `modules/game_bossdifficulty/bossdifficulty.lua:51-63` | u16 só nas ações 0 e 2. |
| 0x61 BOSSTIARYSTATICDATA | existe sem uso | `src/client/protocolgameparse.cpp:6397-6422` | 18 u16 alinhados e descartados (08-14). |
| 0x62 BOSSSLOTS | parcial | `src/client/protocolgameparse.cpp:6424-6475`; `tab/boss_slots/boss_slots.lua` | Bytes alinhados (a lista final só vem se o bool for 1, e o OTClient faz igual). A tela não usa o slot bloqueado nem o `inactive` (08-21). |
| 0x73 BOSSTIARY | parcial | `src/client/protocolgameparse.cpp:1542-1558` | Alinhado; u8 em +0x24 descartado (08-24). |
| 0xB9 BESTIARYTRACKER | completo | `src/client/protocolgameparse.cpp:3989-4007` | Igual (conferido). |
| 0xBA SOULSEALSDIALOG | completo | `modules/game_taskboard/controller/modal_soulseal.lua` | Área do Task Board. |
| 0xBD BOSSTRACKING | completo | `src/client/protocolgameparse.cpp:6477-6491` | Igual. |
| 0xD5 MONSTERCYCLOPEDIA | completo | `src/client/protocolgameparse.cpp:3061-3076` | Igual (conferido). |
| 0xD6 MONSTERCYCLOPEDIA_MONSTERS | com erro | `src/client/protocolgameparse.cpp:3078-3106` | Faltam o bool e um u8 por criatura (08-3). |
| 0xD7 MONSTERCYCLOPEDIA_RACE | com erro | `src/client/protocolgameparse.cpp:3108-3166` | Falta o bool; loot condicional; s16; lista de locais (08-1, 08-2). |
| 0xD8 MONSTERCYCLOPEDIA_BONUSEFFECTS | com erro | `src/client/protocolgameparse.cpp:3168-3210` | Lista final lida como u32 (08-10). A parte dos charms está igual. |
| 0xD9 MONSTERCYCLOPEDIA_NEWDETAILS | completo | `tab/bestiary/bestiary.lua:216-224` | u16; tratado em Lua. |
| 0xE6 BOSSTIARYHIGHLIGHT | existe sem uso | `src/client/protocolgameparse.cpp:569, 6493-6496` | 08-15. |
| 0x76 INSPECTIONLIST | parcial | `src/client/protocolgameparse.cpp:1610-1639` | 08-25. |
| 0x77 INSPECTIONSTATE | completo | `src/client/protocolgameparse.cpp:1641-1646` | Igual. |
| 0xB1 HIGHSCORES (S→C) | com erro | `src/client/protocolgameparse.cpp:6676-6734` | 08-4. |
| 0xC3 CYCLOPEDIAHOUSEACTIONRESULT | parcial | `tab/house/house.lua:242-249` certo; C++ `4605-4614` errado | 08-17. |
| 0xC6 CYCLOPEDIASTATICHOUSEDATA | existe sem uso | `src/client/protocolgameparse.cpp:4616-4638` | 08-16. |
| 0xC7 CYCLOPEDIACURRENTHOUSEDATA | completo | `tab/house/house.lua` (handler Lua) | Testado só offline. |
| 0xDA tipo 0 | completo | `src/client/protocolgameparse.cpp:5134-5143` | Lido e descartado. |
| 0xDA tipo 1 | com erro | `src/client/protocolgameparse.cpp:5144-5196` | 08-6. |
| 0xDA tipo 2 | verificar | `src/client/protocolgameparse.cpp:5199-5250` | Não existe na 15.40 (08-27). |
| 0xDA tipos 3 e 4 | completo | `tab/character/character1410.lua` | Lua igual ao oficial. |
| 0xDA tipo 5 | completo | Lua certo; C++ `5286-5289` vazio | 08-17. |
| 0xDA tipo 6 | parcial | `src/client/protocolgameparse.cpp:5290-5388` | 08-9. |
| 0xDA tipo 7 | completo | `src/client/protocolgameparse.cpp:5390-5445` | Igual. |
| 0xDA tipo 8 | com erro | `src/client/protocolgameparse.cpp:5447-5494` | 08-8. |
| 0xDA tipo 9 | parcial | `src/client/protocolgameparse.cpp:5495-5501` | Igual, menos o ramo da feature de wings/auras (08-25). |
| 0xDA tipo 10 | com erro | `src/client/protocolgameparse.cpp:5502-5520` | 08-7. |
| 0xDA tipo 11 | completo | Lua certo; C++ `5521-5531` sem o u8 de cada título | 08-17. |
| 0xDA tipos 13, 14 e 15 | completo | `src/client/protocolgameparse.cpp:5537+` | Testados em jogo em 2026-12-05. |
| 0xDD CYCLOPEDIAMAPDATA | parcial | `src/client/protocolgameparse.cpp:3218-3236` | Só o subtipo 0 (08-12, 08-13). |
| 0x2A, 0xAE, 0xAF, 0xB0, 0xBA (C→S) | completo | `src/client/protocolgamesend.cpp` | Iguais. |
| 0xAD CYCLOPEDIAHOUSEACTION | completo | `src/client/protocolgamesend.cpp:1144-1184` | Igual (conferido tipo a tipo). |
| 0xB1 HIGHSCORES (C→S) | com erro | `src/client/protocolgamesend.cpp:1705-1719` | 08-5. |
| 0xCD INSPECTOBJECT | parcial | `src/client/protocolgamesend.cpp:1055-1078` | Tipos 1/3/4 iguais; tipo 0 a confirmar (08-13). |
| 0xCE INSPECTPLAYER | existe sem uso | `src/client/protocolgamesend.cpp:1087-1094` | Sem chamador; u32 sempre (08-26). |
| 0xDB CYLOPEDIAMAPACTION | falta | — | 08-12. |
| 0xE1, 0xE3, 0xE5 | completo | `src/client/protocolgamesend.cpp` | Iguais (0xE5 conferido). |
| 0xE2 OPENMONSTERCYCLOPEDIAMONSTERS | verificar | `src/client/protocolgamesend.cpp:1096-1110` | NOVO 08-33. |
| 0xE4 MONSTERBONUSEFFECTACTION | com erro | `src/client/protocolgamesend.cpp:1120-1128` | 08-11. |
| Tela CyclopediaDialog | parcial | `modules/game_cyclopedia/` | Falta o saldo do Guild Bank; polling de saldo (08-19, 08-28). |
| Bestiary (MonstersDialog e afins) | parcial | `tab/bestiary/` | Depende de 0xD6/0xD7. |
| Charms (MonsterBonusEffectsDialog) | parcial | `tab/charms/` | Envio 0xE4 divergente. |
| Bosstiary | parcial | `tab/bosstiary/` | Tooltips fixos e com erro; limite de rastreio (08-23, 08-24). |
| Boss Slots | parcial | `tab/boss_slots/` | 08-21. |
| BossOutfitSelection | verificar | não localizado | Seleção de outfit no pódio; procurar em outro módulo. |
| Boss Difficulty | completo | `modules/game_bossdifficulty/` | Sem ficha no catálogo. |
| HighscorePage | parcial | `modules/game_highscore/` | 08-22. |
| HousesInfoDialog | parcial | `tab/house/` | Faltam o 0xC6 e o Guild Bank. |
| CyclopediaMapDialog | parcial | `tab/map/` | 08-12, 08-20. |
| MagicalArchive | parcial | `tab/magicalArchives/` | Filtros ASSUMED(15.40); testado só offline. |
| Minimapa e marcas | completo | `modules/game_minimap/`, `modules/gamelib/minimapmarkers.lua` | Testados só offline. |
| game_compendium | verificar | `modules/game_compendium/game_compendium.lua` | 08-30. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 08-1 | divergente | 0xD7: falta o bool depois dos 3 limites; estrelas, ocorrência e loot só vêm com nível != 0 **[Fase 3: feito]** | `...\servidor_para_cliente\bestiary_bosstiary\0xD7_MONSTERCYCLOPEDIA_RACE.txt` r10; `...\decompilado\addr_1406652e0.c` (vcall +0x88 em +0x7c, depois `if (+0x54 != 0)`) | `src/client/protocolgameparse.cpp:3108-3124` | alta | M | sim |
| 08-3 | divergente | 0xD6: falta um bool antes do progresso e um u8 a mais com progresso != 0, por criatura **[Fase 3: feito]** | `...\bestiary_bosstiary\0xD6_MONSTERCYCLOPEDIA_MONSTERS.json` r4, r6, r7 | `src/client/protocolgameparse.cpp:3078-3106` | alta | M | sim |
| 08-4 | divergente | 0xB1 S→C: lista de mundos, lista de tipos de mundo e s8 lidos como valores fixos; vocação e categoria selecionadas descartadas; status != 0 não avisa a tela **[Fase 3: feito]** | `...\servidor_para_cliente\cyclopedia\0xB1_HIGHSCORES.txt` r1-r7, r11, r15 | `src/client/protocolgameparse.cpp:6676-6734` | alta | M | sim |
| 08-12 | falta | Cyclopedia Map sem exploração, doações, raids, ocorrência e pontos de interesse: 0xDD subtipos 1-9 e 0xB e 0xDB inexistentes; subtipo != 0 lança exceção **[Fase 3, parte 2: parcial: feito em 2026-12-18 (offline; Canary compilado)]** | `...\cyclopedia\0xDD_CYCLOPEDIAMAPDATA.txt`; `...\cliente_para_servidor\cyclopedia\0xDB_CYLOPEDIAMAPACTION.txt` | `src/client/protocolgameparse.cpp:3218-3236`; `modules/game_cyclopedia/tab/map/map.lua:32-34` | alta | G | sim |
| 08-2 | divergente | 0xD7: locais são u16 n + n strings (OTClient lê 1); elementos são s16 (OTClient u16, valor negativo vira "weak" verde) **[Fase 3: feito]** | `0xD7_MONSTERCYCLOPEDIA_RACE.txt` r27-r31; `addr_1406652e0.c` (vcall +0x50 = short; laço `uVar15 < uVar6`) | `src/client/protocolgameparse.cpp:3151-3162`; `modules/game_cyclopedia/utils.lua:566-580` | média | P | sim |
| 08-5 | divergente | 0xB1 C→S: o oficial grava 3 u8 depois do mundo; o OTClient grava 2 **[Fase 3: feito]** | `...\cliente_para_servidor\cyclopedia\0xB1_HIGHSCORES.txt` r5-r7 | `src/client/protocolgamesend.cpp:1705-1719` | média | P | sim |
| 08-6 | divergente | 0xDA tipo 1: os 3 u16 finais não são lidos; a lista de skills é fixa (8, com o ML primeiro) **[Fase 3: feito]** | `...\cyclopedia\0xDA_CYCLOPEDIACHARACTERINFO.txt` r30-r37 | `src/client/protocolgameparse.cpp:5144-5196` | média | M | sim |
| 08-7 | erro | 0xDA tipo 10: o resto do pacote só vem se o 1º bool for 1; o OTClient lê sempre **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xDA_CYCLOPEDIACHARACTERINFO.txt` r282 (a condição `ppuVar16 + 6` = +0x30 é o próprio r282) | `src/client/protocolgameparse.cpp:5502-5520` | média | P | não |
| 08-8 | erro | 0xDA tipo 8: outfits de hireling são u8 n {string, u8}; o OTClient lê n u8 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xDA_CYCLOPEDIACHARACTERINFO.txt` r263-r265 | `src/client/protocolgameparse.cpp:5480-5483` | média | P | não |
| 08-10 | divergente | 0xD8: lista final é u16 n {u16, bool, bool, [u8]}; o OTClient lê u32 por entrada **[Fase 3: feito]** | `...\bestiary_bosstiary\0xD8_MONSTERCYCLOPEDIA_BONUSEFFECTS.txt` r9-r13 | `src/client/protocolgameparse.cpp:3200-3207` | média | P | sim |
| 08-11 | divergente | 0xE4: charm só se ação != 3, u16 só se ação == 1; o OTClient manda 4 bytes sempre e "Reset all" manda charm -58 (0xC6) **[Fase 3: feito]** | `...\cliente_para_servidor\bestiary_bosstiary\0xE4_MONSTERBONUSEFFECTACTION.txt` | `src/client/protocolgamesend.cpp:1120-1128`; `modules/game_cyclopedia/tab/charms/charms.lua:599, 612, 739, 780` | média | P | sim |
| 08-14 | existe sem uso | 0x61 (kills e pontos por nível) descartado; valores fixos no Lua | `...\bestiary_bosstiary\0x61_BOSSTIARYSTATICDATA.txt` | `src/client/protocolgameparse.cpp:6397-6422`; `tab/bosstiary/bosstiary.lua` | média | P | não |
| 08-16 | existe sem uso | 0xC6 lido com 1 entrada fixa e descartado; textos de erro 4, 12 e 13 sem números | `...\cyclopedia\0xC6_CYCLOPEDIASTATICHOUSEDATA.txt` | `src/client/protocolgameparse.cpp:4616-4638`; `tab/house/house.lua:14-16` | média | M | não |
| 08-17 | erro | Leitores C++ de reserva errados: 0xC3 (1 byte a mais em lance recusado), 0xDA tipo 5 (não lê nada), 0xDA tipo 11 (sem o u8 de cada título) **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xC3_CYCLOPEDIAHOUSEACTIONRESULT.txt`; `0xDA_...txt` tipos 5 e 0xb | `src/client/protocolgameparse.cpp:4605-4614, 5286-5289, 5521-5531` | média | P | não |
| 08-18 | erro | Handlers Lua de 0xDA, 0xC7 e 0xC3 registrados ao abrir abas e nunca desregistrados em `onTerminate`/`onGameEnd` **[Fase 1: corrigido em 2026-12-17 (offline)]** | — | `tab/character/character1410.lua:1210-1211`; `tab/house/house.lua:251-257`; `game_cyclopedia.lua:265-328` | média | P | não |
| 08-19 | otimização | Pedido 0xED (`preyRequest`) a cada 1 s com a Cyclopedia aberta, e de novo a cada troca de aba **[Fase 5: parcial]** | QML sem polling (`TibiaCurrentBalanceView`) | `modules/game_cyclopedia/game_cyclopedia.lua:395-427` | média | M | sim |
| 08-20 | erro | Aba Map faz `saveOtmm` e `g_minimap.clean()` + recarga do minimapa global a cada abertura; tenta `/data/minimap.otmm` antes do arquivo do jogador **[Fase 2: feito em 2026-12-18 (offline)]** | QML com renderer próprio | `tab/map/map.lua:109-110, 196-231, 40-48`; `modules/game_minimap/minimap.lua:164-193` | média | M | não |
| 08-21 | falta | Boss Slots: `setEmptySlot` nunca é chamado (slot bloqueado e "Unlocks at %1 Boss Points" nunca aparecem); `inactive` ignorado; `data.todaySlotData` sem checagem de nil **[Fase 2: feito em 2026-12-18 (offline)]** | `client.en.qm` ("Slot %1: Locked", "Unlocks at %1 Boss Points") | `tab/boss_slots/boss_slots.lua:42-138`; `src/client/staticdata.h:648` (`std::optional`) | média | M | não |
| 08-22 | falta | Highscores: sem coluna Loyalty Title, sem "sem dados", tipos de mundo fixos em rádio, cabeçalho sem "Level", jogador marcado pelo nome e não pelo bool **[Fase 2: parcial, feito em 2026-12-18 (offline)]** **[Fase 3: feito]** | `qml/HighscorePage.qml` | `modules/game_highscore/game_highscore.lua:9-15, 75, 99-168, 229-254` | média | M | não |
| 08-26 | existe sem uso | 0xCE: `g_game.inspectCharacter` não tem nenhum chamador em `modules/`; e o envio manda o u32 sempre (oficial: só nos tipos 1 a 5) **[Fase 3: parcial]** | `...\cliente_para_servidor\cyclopedia\0xCE_INSPECTPLAYER.txt` | `src/client/protocolgamesend.cpp:1087-1094`; `src/client/game.cpp:2234-2242` | baixa | P | não |
| 08-9 | erro | 0xDA tipo 6: na lista stash, id desconhecido faz `continue` sem ler tier/u32 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xDA_...txt` tipo 6 | `src/client/protocolgameparse.cpp:5330-5348` | baixa | P | não |
| 08-15 | existe sem uso | 0xE6 lido e descartado; enum com nome de outro pacote (`GameServerSendPreyFreeRerolls`) | `0xE6_BOSSTIARYHIGHLIGHT.txt` | `src/client/protocolcodes.h:231`; `src/client/protocolgameparse.cpp:569, 6493-6496` | baixa | P | não |
| 08-23 | erro | Tooltips do Bosstiary diferentes do oficial ("Expertise Level", "youl will", quebras manuais) | `client.en.qm`: "Once you have reached the Mastery level, you will receive an additional 25% loot bonus when the boss is assigned to a boss slot." | `tab/bosstiary/bosstiary.lua:10-16` | baixa | P | não |
| 08-25 | divergente | 0x76 tipo item: contador lido como "constante 0x01" e só 1 entrada; a feature `GameWingsAurasEffectsShader` lê bytes que o oficial não tem **[Fase 1: parcial, ver a seção Situação]** | `...\cyclopedia\0x76_INSPECTIONLIST.txt` (r4 e laço) | `src/client/protocolgameparse.cpp:1597-1602, 1626` | baixa | P | não |
| 08-27 | suposição (procede) | Restos de versão: `GameMinimapRemove` (só usado no 0xDD) e 0xDA tipo 2, que não existe no leitor 15.40 | `0xDA_...txt` (sem caso 2); `0xDD_...txt` | `src/client/protocolgameparse.cpp:3232, 5199-5250`; `modules/gamelib/const.lua:145`; `src/client/const.h:594` | baixa | P | não |
| 08-28 | falta | Rodapé das Casas sem o saldo do Guild Bank | `qml/CyclopediaDialog.qml` (`GuildBankGoldCoin`) | `tab/house/house.lua:1109`; `tab/house/house.otui:179` | baixa | P | sim |
| 08-29 | melhoria (procede) | `refreshBossSlots` agenda novo 0xAF 500 ms depois de cada ação sem cancelar o anterior **[Fase 5: feito em 2026-12-18 (offline)]** | — | `tab/boss_slots/boss_slots.lua:194-201` | baixa | P | não |
| 08-30 | verificar (fato confirmado) | game_compendium baixa página de `raw.githubusercontent.com/opentibiabr/otclient` e faz POST em `Services.status`; decidir se fica ligado e para onde aponta | — | `modules/game_compendium/game_compendium.lua:10, 312, 564` | baixa | P | não |

### Detalhe dos achados de severidade alta

**08-1 (0xD7).** No decompilado, logo depois dos três u16 de limite (+0x68, +0x6c, +0x70), vem um `vcall +0x88` (1 byte, bool) gravado em +0x7c. Só então aparece `if (*(int*)(param_2+0x54) != 0)`, ou seja, nível diferente de 0, e dentro dele vêm estrelas, ocorrência e loot. O OTClient e o Canary (`protocolgame.cpp:3777-3800`) não têm esse byte e mandam estrelas, ocorrência e loot sempre. Com um servidor oficial, o OTClient lê o bool como "estrelas" e desalinha o resto. Os blocos de combate (`r3 != 1`) e de elementos (`r3 != 2`) equivalem aos `> 1` e `> 2` do OTClient.

Correção, no cliente e no Canary juntos:
1. Ler o bool depois do 3º u16.
2. Pôr estrelas, ocorrência e loot dentro de `if (currentLevel != 0)`.
3. Ler os elementos com `getS16`.
4. Ler os locais como lista (é o 08-2).

**08-3 (0xD6).** O tradutor (mesmo método que acertou o 0xD7) mostra, por criatura: u16, bool (+0x2c), u8 progresso e, com progresso != 0, dois u8. O OTClient e o Canary (`protocolgame.cpp:4443-4480`) usam u16, u8 e [u8]. O decompilado `addr_1406650d0.c` não foi extraído. Antes de mexer, vale extraí-lo para confirmar a ordem do bool. Correção no cliente e no Canary juntos.

**08-4 (0xB1 S→C).** O oficial manda, em ordem:
1. u8 n e n strings de mundo;
2. a string do mundo selecionado;
3. u8 n e n u8 (tipos de mundo);
4. s8 selecionado.

O OTClient lê `skip(u8)`, 1 string, 1 string, `worldType` (que na verdade é o contador de tipos) e `battlEye` (que é o s8). Só alinha com 1 mundo e 0 tipos. O s32 da vocação e o u8 da categoria selecionadas são pulados, então "Show Me" não posiciona os combos. Com status != 0 há um `return` antes de avisar a tela, e os botões ficam desativados (`game_highscore.lua` `disableButtons`).

Correção: ler as listas de verdade e levá-las ao Lua, que monta os combos e os checkboxes pelo pacote (08-22). Mandar um evento de "sem dados". O Canary precisa mandar no mesmo formato, então o pacote depende do servidor. O auditor tinha marcado como só cliente.

**08-12 (Cyclopedia Map).** O 0xDD oficial tem os casos 0 a 9 e 0xB. Não existe o 0xA. O OTClient lança `Exception` em qualquer subtipo diferente de 0, e o resto da mensagem se perde. O 0xDB (três formas de envio) não existe no cliente, e o Canary só o lê e ignora.

Primeiro passo, barato: ler e guardar todos os subtipos (layout no `.txt`) em vez de lançar exceção. Depois vêm a tela (progresso da área, doação, ocorrência, raids, reset de pontos de interesse) e o envio do 0xDB. O servidor também precisa mandar esses dados.

## 4. Incertos (o que falta para confirmar)

- **08-13: 0xDD subtipo 0 e 0xCD tipo 0 sem posição no tradutor.** O `.txt` do 0xDD caso 0 mostra só u8 e string. O do 0xCD tipo 0 mostra "fim" logo depois do tipo, mesmo com "estrutura completa". O OTClient e o Canary usam posição nos dois. A causa provável é uma função auxiliar de posição que o tradutor não segue. Para confirmar, extrair os decompilados `1406693f0` (0xDD) e `140684de0` (0xCD).
- **08-24: limite de bosses rastreados e u8 do 0x73.** O u8 em +0x24 de cada boss é lido e descartado (`src/client/protocolgameparse.cpp:1553`), com sentido desconhecido. No `bosstiary.lua` não há nada equivalente ao `canTrackMoreBosses` do `BosstiaryDialog.qml`. Falta achar no QML ou no controlador do client.exe de onde vem o limite.
- **08-33 (NOVO): 0xE2 tipo 1 (busca por race).** O `.txt` oficial, marcado como "estrutura completa", grava `u16 (+0x1c)` e mais um `u16`. O OTClient grava `u16 n` e n u16 (`src/client/protocolgamesend.cpp:1096-1110`). A busca da Cyclopedia e a lista de criaturas terminadas dos Charms mandam várias raças (`tab/bestiary/bestiary.lua:199, 717`; `tab/charms/charms.lua:722`). Só fica igual com n = 1. Pode ser um laço que o tradutor não identificou. Para confirmar, extrair o decompilado `140685b40`.

## 5. Refutados

Nenhum achado foi refutado por inteiro. Dois detalhes do relatório foram corrigidos:
- **08-18:** a frase "na recarga, `registerOpcode` com um handler já existente dá `error()`" não procede. `character1410.lua:1210` e `house.lua:254` chamam `unregisterOpcode` antes de `registerOpcode`. O resto do achado vale: nada desregistra no `onTerminate`/`onGameEnd`, e o callback antigo fica vivo até a aba ser reaberta.
- **Cobertura do 0x62:** no oficial, a lista final de bosses liberados (u16 n {u32, u8}) só vem quando o bool anterior é 1. O OTClient já faz assim (`protocolgameparse.cpp:6463-6471`), então não há divergência.

## 6. Testes pendentes em jogo

- **08-31:** as abas Items, Bestiary, Charms, Bosstiary, Boss Slots, Map e Magical Archive, e a migração para os componentes `Tibia*` de 2026-12-12, foram testadas só offline (`docs/funcionalidades/cyclopedia/revisao.md`).
- **08-32:** marcas do minimapa (Partes 1 a 7, `minimapmarkers.bin`, filtro da Cyclopedia) e atualização pelo 0xD9, testadas só offline.

Depois de cada correção de bytes, roteiro mínimo em jogo:
- abrir cada criatura do Bestiary nos níveis 0 a 4;
- abrir Charms e usar "Reset all";
- Highscores: página, "Show Me" e uma categoria de skill;
- Character: General Stats, Store Summary e Badges de outro personagem;
- Casas: lance recusado e lance aceito;
- Boss Slots: com slot bloqueado e com o boss do dia no slot.

Não há ficha no catálogo (`docs/catalogo/dados/`) para Cyclopedia, Highscores, minimapa nem Boss Difficulty.
