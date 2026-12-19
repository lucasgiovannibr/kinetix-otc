---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Exaltation Forge, Imbuement, Roda do Destino, Gem Atelier e Weapon Proficiency

Este documento é só análise: nenhum código foi alterado. Conferi lendo o código do OTClient, os `.txt` oficiais de `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`, as funções decompiladas de `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado`, o QML oficial (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`) e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 09-4 | corrigido em 2026-12-17 (offline) | 0xC0 = u16 0 (campo +0x18, `ASSUMED(15.40)`) + u8 página (+0x1c), página limitada a 0..255. O Canary passa a ler a página certa. |
| 09-3 | corrigido em 2026-12-17 (offline) | 0x87: cada entrada de fusão é u8 n × {u16 id, tier só se o item for classificado, u16 count} (`readTierIfClassified`). |
| 09-6 | corrigido em 2026-12-17 (offline) | 0xEB: u8 tipo e bool sempre; tipo 1 item/tier/slots/lista, tipo 2 dois bools; depois, para qualquer tipo, u16 n imbuements e u32 n {u16, u16}. Sem `return` nem `throw`. |
| 09-5 | parcial | Os bools de core só saem na fusão sem Convergence. A ordem oficial na Convergence e na transferência (bool, u8 tier, u16 item, sem o 1º u16) ficou adiada: o Canary lê u16, u8, u16 (adiado: depende do Canary, Fase 3). |
| N2 | corrigido em 2026-12-17 (offline) | 0x8A: tier do item esquerdo, do direito e do bônus 4 a 8 só com item classificado. |
| 09-2 | não feito | Fase 3: o 0x87 oficial termina em u8, o cliente lê u16 de dust (o Canary manda u16). |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 09-8 | feito em 2026-12-18 (offline) | Título "<nome>'s Wheel of Destiny" para a roda de outro jogador, que fica só leitura (sem Ok/Apply/Reset nem saldos; Apply não manda 0x62). Preview: `isPreview = false` com `ASSUMED(15.40)` (com `canView` 0 a roda nem abre). Corrigido de quebra `translateWheelVocation`. |
| 09-9 | feito em 2026-12-18 (offline) | O C++ passa ao Lua, como argumentos 13 a 15 de `onDestinyWheelVessels`, os pontos por scroll (pares `{itemId, pontos}`), a quest do Monk e o u16 do Hunting Task Shop; o tooltip de pontos segue o `SkillWheelPage.qml`. O u16 do Hunting Task Shop ficou adiado (o Canary punha ali o bônus do Monk); feito na Fase 3, ver a seção seguinte. |
| 09-10 | feito em 2026-12-18 (offline) | A cópia rápida monta o preset atual e usa o mesmo `getExportCode` da exportação (com a vocação da roda aberta). |
| 09-15 | feito em 2026-12-18 (offline) | Fechar o Imbuement Tracker pelo X manda 0x60 false (uma vez só). |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 09-1 | adiado | O 0x86 oficial tem a tabela de classes, 3 tabelas e um u8 (+0x58) de significado desconhecido (09-19). O Canary manda nos campos extras os custos de dust, as chances e o limite máximo de dust, que a janela usa, e não há fonte oficial de onde esses valores vêm na 15.40. Passar ao formato oficial tiraria os dados da janela sem substituto. Falta seguir o +0x58 e o `ExaltationForgeDialogController` no Ghidra. |
| 09-2 | adiado | O u8 final do 0x87 (achado novo da Fase 1: o cliente lê u16) é o mesmo campo +0x58 do 0x86. O Canary manda ali o limite de dust (u16, passa de 255); sem saber de onde o oficial tira o limite (não é um tipo conhecido do 0xEE), trocar por u8 perde o dado. Fazer junto com o 09-1, depois do Ghidra. |
| 09-7 | adiado | O modo só leitura depende do 09-19 (se o u8 +0x58 é o `readOnlyMode`) e de saber qual pedido abre a Forge pelo painel no oficial. |
| 09-5 | fora das partes 1 e 2 da Fase 3 (pendente) | Não entrou em nenhuma das duas partes. |
| 09-9 | feito em 2026-12-18 (offline; Canary compilado) | O Canary passou a mandar no u16 do Hunting Task Shop do 0x5F só os pontos comprados com Hunting Task Points (KV `task-board`/`wheel`, `getHuntingTaskShopPoints()` em `player_wheel.cpp`); o bônus da quest do Monk segue só nos pontos extras, e o Elite Bounty fica fora do u16 (`ASSUMED(15.40)`). O layout do 0x5F não mudou: a suíte `fase3_roda` só confere o lado do cliente, e a mudança do Canary foi conferida por leitura e compilação. |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 09-5 | fora das partes 1 e 2 da Fase 3 (pendente) | Ordem dos campos do 0xBF na Convergence e na transferência: não entrou em nenhuma das duas partes. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 09-13 | feito em 2026-12-18 (offline) | Apagados o leitor antigo do `0x5F`, `sendApplyWheelPoints` e o enum 197 duplicado. O leitor da 15.40 agora se chama `parseOpenWheelWindow`. |
| 09-20 | parcial: feito em 2026-12-18 | Fichas de Imbuing, Roda, Gem Atelier, Fragment Workshop e Proficiência criadas; sem capturas. |

## 1. Resumo

A área está quase toda montada. Dos 24 pacotes, 18 batem byte a byte com o oficial: Roda (0x5F, 0x61, 0x62), Gem Atelier (0xC5, 0xE7), Proficiência (0x5C, 0xC4, 0xBB, 0xB3) e quase todo o Imbuing (0x5D, 0xB2, 0xD5, 0xD6, 0xD7, 0xEC, 0x60). Os pacotes 0x88, 0x89 e 0x8A da Forge também batem.

Os erros de bytes estão na Forge e no Imbuing:

- **0x86** (dados base da Forge): o OTClient lê uns 15 bytes que o pacote oficial não tem.
- **0x87** (janela da Forge): o fim é lido como u16, e no oficial é u8. A lista de fusão também supõe 1 item por entrada.
- **0xC0** (pedido do histórico): o cliente manda 1 byte, e o oficial e o Canary 15.40 esperam 3. A troca de página do histórico não funciona nem no nosso servidor.
- **0xBF** (ação da Forge): manda 2 bytes a mais na fusão Convergence e na transferência.
- **0xEB tipo 0** (Imbuing): lê campos com nomes e tipos errados. Só funciona porque o Canary manda as duas listas vazias.

Hoje tudo isso funciona com o Canary porque ele usa o mesmo formato antigo (13.x) nos pacotes 0x86 e 0x87. Com um servidor que siga o 15.40 oficial, a Forge quebra.

Também faltam funcionalidades: o modo só leitura da Forge, o título da Roda ao ver outro jogador e as fontes de pontos no tooltip da Roda. Há código morto (o parser antigo da Roda, com cerca de 180 linhas). A cópia rápida do código da Roda gera um código que a própria importação lê errado.

Contagem da verificação: **23 confirmados** (19 erros, divergências, faltas e melhorias, mais 4 testes pendentes e suposições que procedem), **0 refutados**, **2 incertos** e **2 novos**.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x86 EXALTATIONBASEDATA (S→C) | com erro | `src/client/protocolgameparse.cpp:1918-1993` | Até a tabela de convergence transfer bate. Depois o cliente lê 13 campos (linhas 1974-1990), e o oficial tem só 1 u8. Ver 09-1 e N1. |
| 0x87 EXALTATIONDIALOGREFRESH (S→C) | com erro | `protocolgameparse.cpp:1995-2076` | 1 item por entrada da fusão (linha 2003) e u16 final (linha 2075). |
| 0x88 EXALTATIONHISTORY (S→C) | completo | `protocolgameparse.cpp:2113-2130` | u16, u16, u8 n{u32,u8,string,u8}. |
| 0x89 CLOSEEXALTATIONDIALOG (S→C) | completo | `protocolgameparse.cpp:2132` | Só o opcode. |
| 0x8A EXALTATIONRESULT (S→C) | completo | `protocolgameparse.cpp:1889-1916` | O tier é lido sempre; no oficial, só se o item tem classificação (N2). |
| 0x5D IMBUEMENTDURATIONS (S→C) | completo | `protocolgameparse.cpp:4789-4827` | O estado pausado/decaindo é lido e não aparece na tela. |
| 0xEB IMBUINGDIALOGREFRESH (S→C) | parcial | `protocolgameparse.cpp:6134-6219` | Tipos 1 e 2 batem. O tipo 0 está errado (09-6). |
| 0xEC CLOSEIMBUINGDIALOG (S→C) | completo | `protocolgameparse.cpp:6221` | ok |
| 0x5C WEAPONPROFICIENCYNOTIFICATION (S→C) | completo | `protocolgameparse.cpp:6739-6745` | ok |
| 0xC4 WEAPONPROFICIENCY (S→C) | completo | `protocolgameparse.cpp:6747-6784` | A segunda lista só é lida se ainda sobram bytes (09-14). |
| 0xBB SHAPEDPERKRESHAPEOFFERS (S→C) | completo | `protocolgameparse.cpp:6787-6801` | O enum ainda se chama `GameServerTaskHuntingData`. |
| 0x5F SKILLWHEEL (S→C) | completo | `protocolgameparse.cpp:6805-6884` | Os bytes batem. Três campos são lidos e descartados (09-9). |
| 0xC5 GEMATELIERGEMRESPONSE (S→C) | parcial | `protocolgameparse.cpp:6886-6904` | O tipo 0 não tem ouvinte em Lua (09-12). |
| 0x60 TRACKIMBUEMENTS (C→S) | completo | `src/client/protocolgamesend.cpp:1769-1775` | Não manda false quando a janela é fechada pelo X (09-15). |
| 0xB2 PICK_OBJECT_TO_IMBUE (C→S) | completo | `protocolgamesend.cpp:1551-1563` | ok |
| 0xD5 APPLYIMBUEMENT (C→S) | completo | `protocolgamesend.cpp:1527-1534` | O parâmetro `protectionCharm` é aceito e não é usado. |
| 0xD6 APPLYCLEARINGCHARM (C→S) | completo | `protocolgamesend.cpp:1536-1542` | ok |
| 0xD7 CLOSEIMBUINGDIALOG (C→S) | completo | `protocolgamesend.cpp:1544-1549` | ok |
| 0xBF EXALTATIONACTION (C→S) | com erro | `protocolgamesend.cpp:1462-1477` | 2 bytes a mais fora da fusão comum (09-5). |
| 0xC0 OPENEXALTATIONHISTORY (C→S) | com erro | `protocolgamesend.cpp:1479-1484` | Manda u8; o oficial manda u16 + u8 (09-4). |
| 0x61 REQUESTSKILLWHEEL (C→S) | completo | `protocolgamesend.cpp:1862-1867` | ok |
| 0x62 APPLYSKILLWHEEL (C→S) | completo | `protocolgamesend.cpp:1869-1893` | `sendApplyWheelPoints` (formato antigo) continua exposto ao Lua sem uso. |
| 0xE7 GEMATELIER (C→S) | completo | `protocolgamesend.cpp:928-960` | Os bytes batem. Há comentários velhos e log de debug. |
| 0xB3 WEAPONPROFICIENCYCOMMAND (C→S) | completo | `protocolgamesend.cpp:1822-1860` | A ação 2 (reset) nunca é usada pelo Lua (09-18). |
| 0xED usado para abrir a Forge pelo painel | com erro | `protocolgamesend.cpp:1456-1460` | É o mesmo opcode de `sendPreyRequest` (REQUESTRESOURCEBALANCE). Não abre a forja em modo leitura (09-7). |
| ExaltationForgeDialog (abas, rodapé, readOnlyMode) | parcial | `modules/game_forge/game_forge.html/.css/.lua` | Falta o readOnlyMode. |
| ExaltationForgeFusionPage / TransferPage | parcial | `game_forge.html`, `game_forge_helpers.lua` | Sem ícone de moeda no meio das frases. Teste em jogo pendente. |
| ExaltationForgeConversionPage / ConversionPanel | parcial | `game_forge.lua:1250-1340` | Os custos dependem dos campos extras do 0x86 (têm valor padrão no Lua). |
| ExaltationForgeHistoryPage | com erro | `game_forge.lua:1382-1549` | O visual está conforme, mas a troca de página depende do 0xC0 errado. Não distingue Convergence. |
| ExaltationResultDialog | parcial | `game_forge.lua` (`forgeResultData`) | O bônus BackfillDust não está mapeado. |
| ImbuingDialog | parcial | `modules/game_imbuing/new_design/main.lua` | Sem premium, o oficial leva à Store e o OTClient desativa os botões (09-16). Não há ficha nem análise. |
| ImbuementInfoLayout | completo | `modules/corelib/ui/uiimbuementinfocell.lua` | Os limites de cor são ASSUMED. |
| ImbuementTrackerWidget | parcial | `modules/game_imbuementtracker/` | Sem clique no item e sem Lenshelp. |
| SkillWheelDialog | parcial | `modules/game_wheel/wheel.otui`, `classes/wheelclass.lua` | Título fixo, sem prefixo/sufixo e sem "No Changes" (09-8). |
| SkillWheelPage / SkillWheel / Corner / TileInformation / LargePerkInformation | parcial | `styles/wheelMenu.otui`, `classes/bonus.lua` | O tooltip de pontos não mostra Shrines of Insight nem Hunting Task Shop. |
| SkillWheelPresetManagmentDialog | parcial | `classes/presets.lua` | A importação funciona. A cópia rápida usa outra ordem (09-10) e o botão URL não faz nada (09-11). |
| SkillWheelGemAtelierPage | parcial | `styles/gemMenu.otui`, `classes/gematelier.lua` | Resposta 0xC5 tipo 0 ignorada. |
| GemAtelierGemReshapeDialog | completo | `classes/gematelier.lua:301-420` | Teste em jogo pendente. |
| SkillWheelFragmentWorkshopPage | parcial | `styles/fragmentMenu.otui`, `classes/workshop.lua` | O resumo de +5 por grau é calculado só no cliente. |
| TibiaWheelHandler | verificar | - | Componente de roda do mouse (9 linhas); provavelmente irrelevante. |
| WeaponProficiencyDialog | parcial | `modules/game_proficiency/proficiency.lua/.otui` | Testado só offline. |
| WeaponProficiencyPerkCard / TibiaProficiencyPerk | completo | `data/styles/components/proficiencyperk.otui` | Testado offline. |
| WeaponProficiencyShapeDialog / ShapeOptionsDialog / ReshapeDialog | parcial | `proficiency_shape.otui`, `proficiency_options.otui`, `proficiency_reshape.otui`, `shaped_perks.lua` | Os valores por rank são ASSUMED (interpolação). |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 09-1 | erro | 0x86 lê cerca de 15 bytes que não existem no 15.40 **[Fase 3: adiado]** | `...\decompilado\funcoes\140675170.c`: 4 tabelas e um u8 final em +0x58 | `src/client/protocolgameparse.cpp:1974-1990` | alta | M | sim |
| 09-2 | erro | 0x87 termina em u16 `dustLevel`; no oficial é u8 (+0x58) **[Fase 1: não feito]** **[Fase 3: adiado]** | `...\pacotes 1540\servidor_para_cliente\forja_imbuement\0x87_EXALTATIONDIALOGREFRESH.txt` (r19 u8) | `protocolgameparse.cpp:2075`; Canary `protocolgame.cpp:7673-7676` | alta | M | sim |
| 09-4 | erro | 0xC0 manda só u8; oficial e Canary 15.40 esperam u16 + u8 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\decompilado\funcoes\140688970.c` | `src/client/protocolgamesend.cpp:1479-1484`; Canary `protocolgame.cpp:7715-7728` | alta | P | não |
| 09-3 | erro | 0x87: a lista de fusão supõe 1 item por entrada **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0x87_EXALTATIONDIALOGREFRESH.txt` (u8 r2, repetir r2 vezes) | `protocolgameparse.cpp:2000-2008` | média | P | não |
| 09-5 | divergente | 0xBF manda os bools de core na fusão Convergence e na transferência **[Fase 1: parcial, ver a seção Situação]** **[Fase 3: fora das partes 1 e 2 (pendente)]** | `...\decompilado\funcoes\140688890.c` | `protocolgamesend.cpp:1462-1477` | média | P | não |
| 09-6 | erro | 0xEB tipo 0 lido como `u16 itemId` + `u32 unknown`; o tipo maior que 2 sai sem consumir o pacote **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xEB_IMBUINGDIALOGREFRESH.txt` (u8, bool, depois u16 lista + u32 lista) | `protocolgameparse.cpp:6134-6149` | média | P | não |
| 09-7 | falta | Forge sem modo só leitura; o botão do painel manda 0xED (pedido de saldos) **[Fase 3: adiado]** | `...\qml\ExaltationForgeDialog.qml:22,122-123` | `protocolgamesend.cpp:1456-1460`; `modules/game_forge/game_forge.lua:121-135` | média | M | sim |
| 09-8 | falta | Roda: título sem o nome do outro jogador nem " - Preview"; Apply sem conferir se é o jogador local; sem "No Changes" **[Fase 2: feito em 2026-12-18 (offline)]** | `...\qml\SkillWheelDialog.qml:12-24,44-48` | `modules/game_wheel/wheel.otui:3`; `modules/game_inspect/inspect.lua:555` | média | M | não |
| 09-9 | existe sem uso | 0x5F: pontos por scroll, quest do Monk e pontos do Hunting Task Shop descartados **[Fase 2: feito em 2026-12-18 (offline)]** **[Fase 3: feito]** | `...\qml\SkillWheelPage.qml:103-133` | `protocolgameparse.cpp:6833-6839`; `modules/game_wheel/classes/bonus.lua:2` | média | P | não |
| 09-10 | erro | A cópia rápida (hotCopy) gera o código em ordem diferente da importação **[Fase 2: feito em 2026-12-18 (offline)]** | `...\qml\SkillWheelDialog.qml:184-188` | `modules/game_wheel/classes/presets.lua:198-227` (sem exportMap) contra 231-295 e 48-131 | média | P | não |
| 09-15 | erro | Imbuement Tracker fechado pelo X não manda 0x60 false **[Fase 2: feito em 2026-12-18 (offline)]** | `0x60_TRACKIMBUEMENTS.txt` | `modules/game_imbuementtracker/imbuementtracker.lua:104-108` | baixa | P | não |
| 09-16 | divergente | Imbuing sem premium: o oficial leva à Store e o OTClient desativa os botões | `...\qml\ImbuingDialog.qml:116-133,264-275` | `modules/game_imbuing/new_design/main.lua:225-226,316-336` | baixa | P | não |
| 09-11 | existe sem uso | Botão "URL" da exportação da Roda é um TODO; título sem `tr()` | `SkillWheelDialog.qml:184` (só copiar a string) | `presets.lua:174-194` | baixa | P | não |
| 09-12 | existe sem uso | 0xC5 tipo 0 (gema revelada) sem ouvinte | `...\decompilado\ann\140672750.ann` | `protocolgameparse.cpp:6889-6891`; `modules/game_wheel/wheel.lua` | baixa | P | não |
| 09-13 | otimização | Código morto: parser antigo da Roda, `sendApplyWheelPoints`, enum 197 duplicado **[Fase 5: feito em 2026-12-18 (offline)]** | `0x5F_SKILLWHEEL.txt`, `0x62_APPLYSKILLWHEEL.txt` | `protocolgameparse.cpp:6906-7090`; `protocolgamesend.cpp:1896-1930`; `src/client/protocolcodes.h:189,197-198`; `luafunctions.cpp:475` | baixa | P | não |
| 09-14 | melhoria | 0xC4: segunda lista lida só se sobram bytes | `0xC4_WEAPONPROFICIENCY.txt` (r6 sempre lido) | `protocolgameparse.cpp:6771-6782` | baixa | P | não |
| 09-17 | melhoria | Imbuing: texto "Lasts for ... while ..." montado fora do `tr()`; seletor de "design" com uma opção só; `protectionCharm` sem uso | `ImbuingDialog.qml` (textos por qsTrId) | `new_design/main.lua:81-89`; `modules/game_imbuing/imbuing.lua:15-30`; `protocolgamesend.cpp:1527` | baixa | P | não |
| 09-20 | falta | Sem ficha no catálogo para Imbuing, Roda, Gem Atelier, Fragment Workshop e Proficiência **[Fase 5: parcial]** | regra do `CLAUDE.md` | `docs/catalogo/dados/forge/exaltation-forge.json` e `docs/catalogo/dados/mini-janelas/imbuement-tracker.json` são as únicas fichas da área | baixa | M | não |
| 09-21 | falta | Forge: sem ícones de moeda nas frases, BackfillDust sem mapear, histórico não distingue Convergence | `ExaltationResultDialog.qml`, `ExaltationForgeFusionPage.qml` | `game_forge.lua:1396-1402`; [análise da Forge](../../funcionalidades/forge/analise.md) | baixa | M | não |
| N1 | erro (fonte) | NOVO: o `.txt` oficial do 0x86 está incompleto: tem só a tabela de classes e diz "estrutura completa" | `...\decompilado\funcoes\140675170.c` tem 4 tabelas | `...\pacotes 1540\servidor_para_cliente\forja_imbuement\0x86_EXALTATIONBASEDATA.txt` | média | P | não |
| N2 | divergente | NOVO: 0x8A lê o tier sempre; o oficial lê só se o item tem classificação **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0x8A_EXALTATIONRESULT.txt` (`se item_com_tier`) | `protocolgameparse.cpp:1895-1898,1910-1911` | baixa | P | não |

Correções feitas ao relatório do auditor:

- **09-8**: o sufixo " - Preview" só aparece quando o jogador vê a própria Roda em modo preview. Ao ver a Roda de outro jogador, o título leva só o prefixo com o nome. O Apply também tem uma proteção parcial: o `changeState` do 0x5F bloqueia a edição (`wheelclass.lua:173,181,303`). Assim, o risco de mandar 0x62 com a Roda de outro jogador depende de o servidor mandar `changeState` 0.
- **09-20**: a ficha `imbuement-tracker.json` fica em `docs/catalogo/dados/mini-janelas/`, não em `forge/`.
- **09-10**: o corpo de `onExportConfig` vai até a linha 227.

### Detalhe dos achados de severidade alta

**09-1 (0x86).** A função oficial `FUN_140675170` lê 4 tabelas: preço por classe e tier, grades (tier e cores), preço de convergence fusion e preço de convergence transfer. Depois lê um único u8 em +0x58 e retorna. O OTClient, depois das mesmas 4 tabelas, lê `dustPercent`, `dustToSliver`, `sliverToCore`, `dustPercentUpgrade`, `maxDustLevel` (u16), `maxDustCap` (u16), quatro custos de dust e três chances. Isso dá 15 bytes, quando o oficial tem 1. Hoje funciona porque o Canary `sendForgingData` (`protocolgame.cpp:7373-7450`) ainda manda o formato antigo. **Correção sugerida:** ler só o u8 final (nome `ASSUMED(15.40)` até fechar 09-19), manter no Lua os valores padrão que já existem em `game_forge.lua` e mudar o Canary junto. Mudar só o cliente quebra a Forge com o nosso servidor.

**09-2 (0x87).** O oficial termina com um u8 em +0x58, o mesmo campo do fim do 0x86. O OTClient e o Canary usam u16 `dustLevel`. Como o limite de dust passa de 255, no oficial ele deve chegar por outro caminho (provavelmente o saldo 0xEE). **Correção sugerida:** igual a 09-1, cliente e servidor juntos, depois de descobrir o que é o u8 (09-19).

**09-4 (0xC0).** O oficial grava u16 (+0x18) e depois u8 (+0x1c). O Canary 15.40, com `CurrentPayload`, lê o u16 e depois a página no u8. O OTClient manda só `addU8(page)`, e o Canary lê esse byte como parte do u16. A página pedida se perde e o histórico fica sempre na primeira página. **Correção sugerida:** em `sendForgeBrowseHistoryRequest`, mandar `addU16(0)` (`ASSUMED(15.40)`, campo de significado desconhecido) e depois `addU8(page)`. Só o cliente muda. Testar a paginação em jogo com mais de uma página de histórico.

## 4. Incertos (o que falta para confirmar)

- **09-18. Reset da Proficiência.** O Lua reseta mandando a ação 3 com a lista vazia no Apply. A ação 2 (RESET_PERKS) existe no C++ e no Canary e não é chamada. Falta descobrir no decompilado o que `controller.resetPerks()` (`WeaponProficiencyDialog.qml:673`) manda: a ação 2 na hora ou nada até o Apply.
- **09-19. O que é o u8 final do 0x86 e do 0x87 (campo +0x58).** Pode ser o `readOnlyMode` ou um limite. Falta seguir no Ghidra o uso de +0x58 pelo `ExaltationForgeDialogController` e descobrir de onde vêm, no oficial, os custos de dust e as chances que o OTClient hoje tira do 0x86. Sem isso, 09-1, 09-2 e 09-7 não se fecham por completo.

## 5. Refutados

Nenhum. Todos os achados de erro, divergência, falta, existe sem uso e otimização foram conferidos no código e nas fontes oficiais. Três tiveram detalhes corrigidos (ver a seção 3).

## 6. Testes pendentes em jogo

- **09-22. Forge:** fusão comum e Convergence, transferência, as três conversões, histórico com várias páginas (depois de corrigir 09-4) e resultado com cada bônus. Hoje só existe a suíte offline `forge`.
- **09-23. Proficiência:** Shape, Refine, Maximise, Reshape e Clear, e as 4 janelas, com tráfego real de 0xC4 e 0xBB. Hoje só existem as suítes offline `proficiency` e `proficiencyui`.
- **09-24. Roda:** grupos B, E, F, Sanctuary e Guiding Presence instalados no Canary e ainda não testados, e o resumo do Fragment Workshop com pacote simulado (ver a [análise completa da Roda](../../funcionalidades/roda-do-destino/analise-completa.md)).
- **09-25. Imbuement Tracker:** limites de cor (menos de 1 h, 3 h ou mais) e formato do tempo marcados como ASSUMED. Conferir com o cliente oficial e com um imbuement pausado (fora de proteção) e um decaindo.
- **Imbuing:** abrir pelo item, pelo scroll e pelo Clear, com e sem premium. Conferir o que o tipo 0 do 0xEB faz depois de corrigir 09-6.
- **Roda de outro jogador:** abrir pela inspeção e conferir o título, o Apply e o `changeState` que o Canary manda.
