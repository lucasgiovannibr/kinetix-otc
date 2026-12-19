---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Containers, inventário, Stash, Locker, Depot Search e Quick Loot

Este documento é só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient, os pacotes oficiais extraídos (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`), o QML oficial (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`) e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`), que serviu só de pista. Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 04-4 | corrigido em 2026-12-17 (offline) | Coluna Loot usa a ação 2 e a Obtain a 6; nomes de `container[2]`/`[3]` destrocados e `onItemChosen` grava na coluna certa. O sentido das ações 2/6 é `ASSUMED(15.40)` (Canary `parseLootContainer`; o client.exe só confirma que 0 e 4 levam posição). |
| 04-2 | corrigido em 2026-12-17 (offline) | 0xF3 = u8 n + n × {u16 item, u8 data} (data = subType, `ASSUMED(15.40)`); o u8 sai mesmo com lista vazia. Ainda sem chamador e sem a tela do 0xF4. |
| 04-7 | parcial | A variante 2 manda só o u8. Nas variantes 0 e 1 a posição continua: o oficial não a grava, mas o Canary lê `getPosition` (adiado: depende do Canary, Fase 3). |
| 04-27 | corrigido em 2026-12-17 (offline) | `readPackedCount1500` soma `(b1 & 0x3F) << 24` no ramo de 4 bytes. |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 04-5 | feito em 2026-12-18 (offline) | Manage Containers do Quick Loot com Quivers (25) e "Weapons: Fist" (27); cores das linhas voltaram a alternar. |
| 04-6 | feito em 2026-12-18 (offline) | Opção "Loot" (0x8F variante 0) para item dentro de corpo e para corpo no mapa, antes de "Loot corpse" (`ASSUMED(15.40)` onde aparece). |
| 04-17 | feito em 2026-12-18 (offline) | Aviso "Capacity exceeded" (`CapacityWarningTooltip`, texto 1 e texto 2 do `client.en.qm`, no máximo a cada 2 minutos). Gatilho `ASSUMED(15.40)`: capacidade livre em 0 ou mensagem "too heavy". Só local. |
| 04-18 | feito em 2026-12-18 (offline) | `updateSlotMarker` de `containers.lua` ficou público e o inventário o usa: o slot mostra o marcador de Loot/Obtain como os containers. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 04-1 | refutado | No oficial (`decompilado/funcoes/140687160.c`) a ação 3 do 0x90 grava o u8 da ação e vai direto ao bool (`goto LAB_14068728d`), sem a categoria; o `.txt` não mostra o salto. O cliente (`sendManageContainer`) e o Canary (`parseLootContainer`) já fazem assim. Nada a mudar. |
| 04-7 | refutado | Posição nas variantes 0 e 1 do 0x8F: o oficial grava a posição (`140686d00.c`, pelo objeto em `param_1+8`, vfunc +0x10, `TWorldMapCoordinate`, como no 0x90 e no 0xE6); a transcrição do `.txt` não a mostra. Cliente e Canary (`parseQuickLoot` com `getPosition`) já batem com o oficial. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 04-8 | feito em 2026-12-18 (offline) | Limpar a lista pede confirmação (`managecontainer_confirm_clear_*`, Ok/Cancel); dicas oficiais; cada X ligado pela coluna que tem container; linhas `QuickLootRow < TibiaListRow`; X desativado com `TibiaDisabledOverlay` (saiu a imagem não oficial `remove-disabled.png`); textos do menu do item. |
| 04-12 | feito em 2026-12-18 (offline) | Categoria 17 = "Weapons: Axes"; as outras conferidas com `market_category_*`. |
| 04-16 | feito em 2026-12-18 (offline) | Janela de quantidade pelo `SelectObjectAmountDialog.qml`: Left/Right 1 (Shift x10, Ctrl x100), PageUp/PageDown 10, dígitos em 500 ms; texto `selectamount_set_desired_number` por modo (move, stow, retrieve) em `TibiaText` com quebra em 169 px; Stow abre como "Stow Items". |
| 04-19 | feito em 2026-12-18 (offline) | Botão do Store inbox com `button-store-inbox-up/-down` do rcc (34 x 12) e a dica "Open the Store inbox". |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 04-21 | feito em 2026-12-18 (offline) | O timer de 30 ms nasce no primeiro container aberto e morre com o último, no fim do jogo e no `terminate`. Sem arraste, cada passo só faz uma chamada e volta. |
| 04-20 | feito em 2026-12-18 (offline) | `connect(Game, ...)` trocado por um `onGameEnd` ligado ao `g_game`; recarregar o módulo refaz as janelas abertas. |
| 04-10 | feito em 2026-12-18 (offline) | O `0xC0` só redesenha (`QuickLoot.applyFilterUi`): não reenvia `0x91` nem, ao marcar a caixa de fallback, `0x90`. No fim do jogo a janela fecha (antes era `toggle`), com a confirmação de limpar e a escolha de alvo. |

## 1. Resumo

O lado C++ está quase todo alinhado ao 15.40. Os 16 pacotes servidor→cliente da área são lidos na ordem e com os tipos do oficial, entre eles o 0x6E (máscara de bits do container e os campos finais), o 0x94 e o 0x99 (tier condicional) e o 0xC0. Dos pacotes cliente→servidor, só três têm bytes diferentes do oficial:

- 0x90 ação 3 sem o byte de categoria;
- 0x8F variante 2 com a posição a mais;
- 0xF3 com o layout errado.

O 0xF5 também tem um erro: perde os bits altos de quantidades muito grandes.

O que mais falta está no Lua. O pior defeito é no Quick Loot: clicar no slot do container abre o container da outra coluna (Loot e Obtain trocados). Também faltam categorias, a opção "Loot" de um item só, a confirmação ao limpar a lista e os tooltips. No inventário falta o aviso de capacidade. Há ainda textos que não são os oficiais no Stash, no menu e na janela de quantidade, e algum código morto ou caro. Quick Loot não tem análise nem roteiro, e as outras telas da área foram testadas só offline.

| Veredito | Quantidade |
|---|---|
| Confirmados | 23 |
| Incertos | 6 (5 do auditor e 1 novo) |
| Refutados | 0 |
| Testes pendentes, todos procedem | 4 |
| Novos | 1 (incerto) |

Correções de detalhe:

- 04-15: a chamada de retirada do Stash está em `modules/game_stash/game_stash.lua:282`, não na linha 262.
- 04-26: o código diz de propósito que a aba conta pilhas, não unidades. Por isso foi para incertos.
- 0x75: o auditor marcou "completo". Os bytes batem, mas o `.txt` oficial está com status "revisar".

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x29 STASH (S→C) | completo | `src/client/protocolgameparse.cpp:4719` | |
| 0x2A SPECIALCONTAINERSAVAILABLE (S→C) | completo | `protocolgameparse.cpp:4733` | Os dois bools são usados (Stow e Show in Market). |
| 0x6E CONTAINER (S→C) | completo | `protocolgameparse.cpp:1455-1500` | Conferido campo a campo. Os 2 bools finais ficam guardados sem uso (04-25). |
| 0x6F, 0x70, 0x71, 0x72 (S→C) | completo | `protocolgameparse.cpp:1502-1539` | |
| 0x78 SETINVENTORY, 0x79 DELETEINVENTORY (S→C) | completo | `protocolgameparse.cpp:1648-1660` | |
| Estrutura de item (0x6E, 0x70, 0x71, 0x72, 0x78, 0x99, 0xCF) | verificar | `protocolgameparse.cpp` getItem | Usa `if` separados onde o oficial usa else-if (04-3). |
| 0x94 DEPOTSEARCHRESULT (S→C) | completo | `protocolgameparse.cpp:4871` | |
| 0x99 DEPOTSEARCHDETAILLIST (S→C) | completo | `protocolgameparse.cpp:4973-5004` | Conferido: u16, tier, u32, lista, u32, lista, lista (u16, u32). |
| 0x9A CLOSEDEPOTSEARCH (S→C) | completo | `protocolgameparse.cpp:4859` | |
| 0xC0 UPDATE_MANAGED_CONTAINERS (S→C) | parcial | `protocolgameparse.cpp:4557` → `modules/game_quickloot/quickloot.lua` | Os bytes estão certos. O uso no Lua tem defeitos (04-4, 04-10). |
| 0xCF ITEMLOOTED (S→C) | completo | `protocolgameparse.cpp:5104` | |
| 0xF4 OBJECTINFO (S→C) | existe sem uso | `protocolgameparse.cpp:3282-3296` | A leitura está certa, mas o pacote nunca chega porque nada pede o 0xF3. |
| 0xF5 PLAYERINVENTORY (S→C) | com erro | `protocolgameparse.cpp:3298-3311` | Erra quantidades a partir de 2^24 (04-27). |
| 0x28 STASHACTION (C→S) | parcial | `src/client/protocolgamesend.cpp:1593` | A fonte oficial tem um salto não resolvido (04-15). |
| 0x29 DEPOTSEARCHRETRIEVE (C→S) | completo | `protocolgamesend.cpp:1636` | O sentido do u8 é suposição e o código não tem o marcador ASSUMED. |
| 0x75 CONTAINERACTION (C→S) | completo | `protocolgamesend.cpp:1031-1052` | Os bytes batem, mas a fonte oficial está com status "revisar". Há uma reserva não oficial (04-22). |
| 0x77, 0x78, 0x82, 0x83, 0x85, 0x8B (C→S) | completo | `protocolgamesend.cpp` | O 0x78 tem o bool final com ASSUMED(15.40). |
| 0x87, 0x88, 0xCC, 0x95 (C→S) | verificar | `protocolgamesend.cpp:478`, `:486`, `:1019`, `:1645` | A extração oficial diz "somente opcode". O OTClient manda o mesmo que o Canary lê. |
| 0x8F QUICKLOOT (C→S) | parcial | `protocolgamesend.cpp:1777-1788` | A variante 2 manda a posição a mais (04-7) e a variante 0 nunca é usada (04-6). |
| 0x90 MANAGED_CONTAINER (C→S) | com erro | `protocolgamesend.cpp:1803-1820` | A ação 3 não manda a categoria (04-1). |
| 0x91 QUICKLOOTBLACKWHITELIST (C→S) | completo | `protocolgamesend.cpp:1790` | É reenviado sem necessidade (04-10). |
| 0x92, 0x93, 0x94 depot search (C→S) | completo | `protocolgamesend.cpp:1603-1634` | |
| 0xF3 GETOBJECTINFO (C→S) | com erro | `protocolgamesend.cpp:990-998` | Layout errado e nenhum chamador (04-2). |
| container.qml (janela de container) | parcial | `modules/game_containers/` | Falta o "+" de mais páginas e o texto não passa por tr() (04-24). |
| ContainerSlot.qml | parcial | `modules/game_containers/containers.lua` | Não há componente único (04-28). O inventário não mostra o marcador (04-18). |
| StashDialog.qml | parcial | `modules/game_stash/` | Erros de texto, tooltip e listas fixas (04-12, 04-13, 04-14). |
| ConfirmMoveObjectToStashDialog.qml | completo | `containers.lua` confirmStowContainer | |
| DepotSearchWidget.qml (Search Locker) | parcial | `modules/game_depotsearch/` | Contagem das abas a confirmar (04-26). |
| ManageLootContainerDialog.qml | com erro | `modules/game_quickloot/` | 04-4, 04-5, 04-8, 04-10. |
| SelectObjectAmountDialog.qml | parcial | `modules/game_interface/gameinterface.lua:1706` | 04-16. |
| TibiaObjectDropArea.qml, TibiaItemSelectionGrid.qml | completo | `modules/corelib/ui/` | |
| inventory.qml | parcial | `modules/game_inventory/` | 04-17, 04-18, 04-19. |
| Menus de contexto de loot e stash | parcial | `gameinterface.lua:773-777`, `:1066-1110` | 04-6, 04-8(h). |
| Atalhos de loot | parcial | `quickloot.lua:28-34` | 04-9. |
| Ordenar e mover para Obtain (0x75) | completo | `containers.lua`, `sorting.lua` | Sem teste em jogo. |
| Filtro do Store inbox (0x6E + 0xCC) | completo | `containers.lua`, `src/client/game.cpp` | Sem teste em jogo. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 04-4 | erro | Manage Containers: clicar no slot abre o container da coluna errada **[Fase 1: corrigido em 2026-12-17 (offline)]** | `qml/ManageLootContainerDialog.qml:159` (Loot → onOpenLootContainerClicked) e `:225` (Obtain); no Canary, a ação 2 abre o Loot e a 6 o Obtain | `modules/game_quickloot/quickloot.otui:87` (item2, coluna Loot, `&click: 6`) e `:133` (item, coluna Obtain, `&click: 2`) | alta | P | não |
| 04-1 | divergente | 0x90 ação 3 sem o byte de categoria **[Fase 3: refutado]** | `0x90_MANAGED_CONTAINER.txt`: u8 ação e u8 categoria sempre; bool só na ação 3 | `src/client/protocolgamesend.cpp:1816-1817`; o Canary (`parseLootContainer`) lê igual ao OTClient | média | P | sim |
| 04-2 | erro | 0xF3 com layout errado (u8 subType, u16, u8) e sem chamador; o 0xF4 nunca chega **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xF3_GETOBJECTINFO.txt`: u8 n; n×(u16, u8) | `protocolgamesend.cpp:990-998`; `src/client/game.cpp:1486`; nenhum Lua chama requestItemInfo | média | P | não |
| 04-5 | falta | Quick Loot sem Quivers (25) e Weapons: Fist (27) **[Fase 2: feito em 2026-12-18 (offline)]** | Categorias oficiais; o Canary aceita as duas | `quickloot.lua:299` (Quivers comentada), sem a 27 | média | P | não |
| 04-6 | falta | Opção "Loot" (0x8F variante 0, um item só) **[Fase 2: feito em 2026-12-18 (offline)]** | `client.en.qm` context_loot; `0x8F_QUICKLOOT.txt` | Só existe "Loot corpse" (variante 1): `gameinterface.lua:773-777` | média | P | não |
| 04-8 | divergente | Manage Containers: sem confirmação ao limpar, sem tooltips, botão Limpar ligado pela conta e não pelo container, texto do fallback com "afflected", menu "Manage Loot Containers" e "Add to loot list" **[Fase 4: feito em 2026-12-18 (offline)]** | `ManageLootContainerDialog.qml:180-195`, `:246-261`, `:531` (tooltips e `enabled: modelData.isLootContainerSet`) | `quickloot.lua:155-161`; `quickloot.otui:204`; `gameinterface.lua:1071`, `:1080` | média | M | não |
| 04-17 | falta | Aviso "Capacity exceeded" do inventário **[Fase 2: feito em 2026-12-18 (offline)]** | `qml/inventory.qml:149-236` | Nenhuma ocorrência em `modules/game_inventory/inventory.lua` | média | M | não |
| 04-22 | melhoria | Reserva não oficial da ordenação (extended opcode 224 e ordenação feita pelo cliente) | `0x75_CONTAINERACTION.txt` (quem ordena é o servidor) | `modules/game_containers/sorting.lua:27-28`, `:378-437` | média | M | não |
| 04-7 | divergente | 0x8F variante 2 manda a posição a mais **[Fase 1: parcial, ver a seção Situação]** **[Fase 3: refutado]** | `0x8F_QUICKLOOT.txt`: termina depois da variante se ela não for 0 nem 1 | `protocolgamesend.cpp:1781-1782` | baixa | P | não |
| 04-9 | falta | Atalho "Dialogs: Open Manage Containers" | `client.en.qm` label_gameactionidentifier_OpenManageLootContainer | `quickloot.lua:28-34` só tem Quick Loot Nearby Corpses | baixa | P | não |
| 04-10 | otimizacao | Cada 0xC0 reenvia o 0x91 e refaz a lista; o fim de jogo mostra a janela **[Fase 5: feito em 2026-12-18 (offline)]** | O QML só manda pedido ao trocar de lista | `quickloot.lua:257-270` → filter (`:126`); onGameEnd → toggle (`:52-58`) | baixa | P | não |
| 04-12 | divergente | Stash: "Weapons: Axe" em vez de "Weapons: Axes" **[Fase 4: feito em 2026-12-18 (offline)]** | `client.en.qm` market_category_axes | `modules/game_stash/game_stash.lua:22` | baixa | P | não |
| 04-13 | divergente | Tooltip do Stash: mostra linhas com valor 0, destaca o NPC no empate, altura fixa | `StashDialog.qml` delegate slotTooltip | `game_stash.lua:243-248` | baixa | P | não |
| 04-16 | divergente | Janela de quantidade sem Shift ×10, Ctrl ×100 e dígitos em 500 ms; o Stow sai com o título "Move Items" **[Fase 4: feito em 2026-12-18 (offline)]** | `qml/SelectObjectAmountDialog.qml:51-68` | `gameinterface.lua:1763-1768`, `:1781-1796` | baixa | P | não |
| 04-18 | falta | Slot do inventário sem o marcador de container de Loot/Obtain **[Fase 2: feito em 2026-12-18 (offline)]** | `inventory.qml:112-145` | O marcador é local de `containers.lua` | baixa | P | não |
| 04-19 | divergente | Botão do Store inbox com o tooltip "Open purse" **[Fase 4: feito em 2026-12-18 (offline)]** | `inventory.qml:336-339` (button-store-inbox-up/down, inventory_store_inbox_button_tooltip) | `modules/game_inventory/inventory.otui:86-88` | baixa | P | não |
| 04-20 | erro | `connect(Game, { onGameEnd = clean() })` não liga nada **[Fase 5: feito em 2026-12-18 (offline)]** | n/a | `containers.lua:136-138`, `:159-161`. `Game` é nil e clean() roda na hora; o connect sai sem fazer nada | baixa | P | não |
| 04-21 | otimizacao | cycleEvent de 30 ms do marcador de destino roda sempre, mesmo fora do jogo **[Fase 5: feito em 2026-12-18 (offline)]** | `container.qml` usa containsDrag, por evento | `containers.lua:140`, `:85-104` | baixa | P | não |
| 04-23 | existe sem uso | refreshContainer manda 0xCA, que na 15.40 é SETEXIVAOPTIONS; comentário "Unused" no 0x99 está desatualizado | `opcodes_cliente_para_servidor.csv` | `protocolgamesend.cpp:769-774`; `src/client/protocolcodes.h:155`, `:368` | baixa | P | não |
| 04-24 | falta | Falta o "+" de mais páginas e o texto da página não passa por tr() | `container.qml:330-343` | `containers.lua:657-660` | baixa | M | sim |
| 04-25 | existe sem uso | Os 2 bools finais do 0x6E são guardados sem uso | `0x6E_CONTAINER.txt:279-280` | `protocolgameparse.cpp:1494-1495` | baixa | M | não |
| 04-27 | erro | 0xF5: quantidade de 4 bytes perde `(b1 & 0x3F) << 24` **[Fase 1: corrigido em 2026-12-17 (offline)]** | O Canary grava `b1 = (count>>24)\|0x80` (`networkmessage.cpp:359`) | `protocolgameparse.cpp:3307-3310` | baixa | P | não |
| 04-28 | melhoria | Sem componente único de ContainerSlot | `qml/ContainerSlot.qml` | Cada módulo monta o seu; não há `data/styles/components/containerslot.otui` | baixa | M | não |

**04-4 (alta).** Na linha de cada categoria, os ids dos botões estão certos:

- coluna Loot (`item2`): Select 0, Clear 1;
- coluna Obtain (`item`): Select 4, Clear 5.

O abrir está trocado: o slot da coluna Loot manda 6 (abrir Obtain) e o da coluna Obtain manda 2 (abrir Loot). A correção é trocar `&click: 6` por `&click: 2` no bloco `item2` e nos dois botões dele, e o contrário no bloco `item`. Os botões não usam esse campo, mas convém manter tudo igual.

Aproveite para trocar os nomes invertidos em `quickloot.lua:304-310`. Ali `lootContainerId = container[3]` é, na verdade, o Obtain, pois o 0xC0 traz u16 Loot e depois u16 Obtain.

O erro passaria num teste simples: escolher containers diferentes nas duas colunas e clicar em cada slot.

## 4. Incertos (o que falta para confirmar)

- **04-3 Estrutura de item com `if` separados.** O `.txt` oficial mostra uma cadeia else-if (cumulativo, líquido, container, pódio, tier, desgaste, expiração, kit), mas a nota diz "transcrita à mão". O OTClient lê expiração antes de desgaste e ainda inclui `isChargeable` na contagem e `hasExpireStop`. Isso só quebra com item de duas flags. Para confirmar: procurar no appearances 15.40 itens com flags combinadas (tier com desgaste ou expiração, chargeable sem cumulativo, ExpireStop sem Expire) e olhar o decompilado 140656be0 para ver se a cadeia é mesmo exclusiva.
- **04-11 Listas de Quick Loot guardadas no cliente.** Não há pacote S→C com a lista. Falta saber se no oficial ela fica no servidor ou no cliente.
- **04-14 Stash: Astral Sources e Delivery Task Items em listas fixas.** O QML usa propriedades do modelo. Falta ver se o appearances 15.40 tem essas flags.
- **04-15 0x28 retirada: 3º campo fixo em 1, sem ASSUMED** (`game_stash.lua:282`). A fonte oficial tem um salto não resolvido depois do u32. Falta ver no decompilado se o trecho compartilhado grava esse u8.
- **04-26 Contagem das abas do Search Locker.** O código conta pilhas de propósito ("counts stacks, not units"). O tooltip oficial aceita as duas leituras. Falta ver no decompilado de onde vem totalCountDepot (do u32 ou do tamanho da lista).
- **04-N1 (NOVO) Posição no 0x90 (ações 0 e 4) e no 0x8F (variantes 0 e 1).** O `.txt` oficial mostra só u16 e u8, sem a posição que o OTClient e o Canary mandam. A explicação provável é que a posição é gravada por uma função auxiliar que o extrator não transcreve. Falta confirmar no decompilado (140687160 e 140686d00).
- **04-19, parte da imagem.** Falta conferir se `/images/inventory/purse` saiu de `graphics_resources.rcc` e se ele é o button-store-inbox-up/down oficial.

## 5. Refutados

Nenhum. O único detalhe corrigido foi a linha citada em 04-15 (282, e não 262).

## 6. Testes pendentes em jogo

- **04-29 Containers:** 0x75 ordenar e mover para Obtain, 0xCC com categoria, marcadores, alturas. Hoje só a suíte offline (11/11); seguir `docs/funcionalidades/containers/roteiro-teste.md`.
- **04-30 Locker e Search Locker:** retirada real, lupa, limites. Hoje só a suíte offline e testes do Canary; seguir `docs/funcionalidades/locker/roteiro-teste.md`.
- **04-31 Quick Loot:** não existe análise, roteiro nem suíte offline. É preciso criar `docs/funcionalidades/quick-loot/` e testar 0x8F, 0x90, 0x91, 0xC0 e a janela Manage Containers. Os erros 04-4 e 04-5 apareceriam num roteiro simples.
- **04-32 Stash:** filtros 15.40, retirada e Manage Containers a partir do Stash. Seguir `docs/funcionalidades/stash/roteiro-teste.md`; o último teste em jogo registrado é da ordenação antiga.
