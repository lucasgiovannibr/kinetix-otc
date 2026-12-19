---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Store, Character Auction, transferência de coins, Hireling

Só análise: nenhum código foi alterado. Conferido por leitura do código do OTClient, dos pacotes oficiais
(`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`), do decompilado, dos QML oficiais
(`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`) e do Canary local (só leitura).
Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 07-1 | corrigido em 2026-12-17 (offline) | 0xFB não lê mais os 2 bytes do fim. |
| 07-2 | corrigido em 2026-12-17 (offline) | 0xF2 lê só o bool e chama `onStoreBalanceUpdating`; o 0xDF seguinte deixa de ser engolido. |
| 07-31 | corrigido em 2026-12-17 (offline) | 0xDF grava os saldos 90/91/92 e chama `onParseStoreGetCoin`, então a Store volta a saber o saldo. Precisa de novo teste em jogo. |
| 07-4 | corrigido em 2026-12-17 (offline) | Bundle lido como u16 n × {string16, Visual} no produto e na Home; a Store mostra o bloco "Bundle Contents:" (legenda `ASSUMED(15.40)`, texto do `qsTrId` não extraído). |
| 07-5 | corrigido em 2026-12-17 (offline) | Banners: string16, u8 tipo e 1/3 u8, 2 string16 + string16, 4 u32 oferta, 5 string16, e os 2 u8 do fim. Só o tipo 4 abre oferta; o clique dos tipos 1, 2, 3 e 5 não faz nada (`ASSUMED(15.40)`). |
| 07-11 | corrigido em 2026-12-17 (offline) | Gift (0xEF): string16 e u32; o valor não é mais cortado em 16 bits. |
| 07-3 | adiado: depende do Canary | A Home continua no layout próprio do Canary (o oficial usa o dos produtos); só ganhou a leitura do bundle. Fase 3. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 07-3 | fora das partes 1 e 2 da Fase 3 (pendente) | Não entrou em nenhuma das duas partes. |
| 07-6 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 07-7 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 07-8 | parcial: feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 07-9 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 07-10 | parcial: feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 07-14 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 07-15 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 07-3 | fora das partes 1 e 2 da Fase 3 (pendente) | Home do 0xFC no layout dos produtos: não entrou em nenhuma das duas partes; continua o layout próprio do Canary. |
| 07-6 | feito em 2026-12-18 (offline; Canary compilado) | O 0xE1 é lido inteiro (`14066f4e0`): u32, bool, u8 tipo; tipo 2 bool + u8 n × {string16, bool, bool, u8} + 5 bools; tipo 4 u8 n × {3 string16, u16}; tipo 6 string16. Vai a `g_game.onRequestPurchaseData(offerId, flag, type, dados)`. Tipo 2 abre o Character World Transfer, tipo 4 o Main Character Change, tipo 6 o texto com Buy Now. No Canary, `sendRequestPurchaseData` (`gamestore/senders.lua`) grava o layout oficial. `ASSUMED(15.40)`: o bool depois do id, a ordem das 5 condições e dos tipos de PvP, o diálogo do tipo 6 (não está no QML). |
| 07-7 | feito em 2026-12-18 (offline; Canary compilado) | Details do histórico manda 0xC9 (u32) e a janela (`MarketCoinTransactionDetails.qml`) abre em "Loading Data"; o 0xCB preenche, e um 0xE0 fecha. O extended opcode 225 saiu. Canary: `parseGetTransactionDetails` (recvbyte 201) consulta `store_history` e `store_history_market` e responde com `sendTransactionDetails`; os pedidos de diálogo (0xC9, 0xE9, 0xEC) ficam fora do `isUIExhausted`. |
| 07-8 | parcial: feito em 2026-12-18 (offline; Canary compilado) | O cliente lê e mostra as duas formas do 0xCB (forma 1: 6 linhas, History e tabela 560×150), com os textos `transaction_details_*`. O Canary manda só a forma 0: o banco não guarda as partes de uma oferta de coins vendida aos poucos. A forma 1 só foi testada offline. `ASSUMED(15.40)`: moeda 1 = Tibia Coins, valores em módulo. |
| 07-9 | feito em 2026-12-18 (offline; Canary compilado) | A troca de nome do hireling saiu do Configure: é comprada pelo Buy; o servidor escolhe o hireling (modal com mais de um) e manda 0xDB (u32 oferta, u32 hireling, `ASSUMED(15.40)`); o cliente abre "Hireling Name Change" e o Ok manda 0xEC (string, u32, u32). O Canary (`parseSetHirelingName`, recvbyte 236) confere compra pendente, dono, lâmpada e nome, e só então cobra, renomeia e responde 0xFE; escolha cancelada ou hireling fora da lâmpada responde 0xE0. |
| 07-10 | parcial: feito em 2026-12-18 (offline; Canary compilado) | Constantes: `ClientGetOfferDescription` (0xE8), `ClientStoreEvent` (0xE9); em `protocol.lua`, `ClientExivaRestrictions` (0xCA) e `ClientInspectPlayer` (0xCE). O 0xE9 segue o `140686700`: evento 0 com u32 **só no diálogo tipo 2**, 1 com string, 2 com u8, 3 com u32 **só no tipo 6**; o Canary (`parseStoreEvent`) decide pelo diálogo pendente (`GameStore.getPendingDialogType`) e só cobra na resposta. Oferta sem descrição manda 0xE8 uma vez por sessão. **Falta:** no Canary, `shouldDispatchRecvbyteModuleForProfile` (`protocolgame.cpp:189-191`) não deixa o 0xE8 chegar ao Lua no perfil 15.40, então a resposta 0xEA não sai. `ASSUMED(15.40)`: significado de cada evento e a escolha do personagem no tipo 4 (evento 1 com nome ou evento 2 com u8). |
| 07-14 | feito em 2026-12-18 (offline; Canary compilado) | Janela Character World Transfer em 2 passos (`CharacterWorldTransferDialog.qml`, textos `characterworldtransfer_*`, ícones yes/no do rcc). Canary: oferta "Character World Transfer" (id 65004, 750 coins, `ASSUMED(15.40)`), `processWorldTransferPurchase` manda o 0xE1 tipo 2 com as condições reais e lista de mundos vazia (o servidor tem um mundo só): Next fica desligado e nada é cobrado. A transferência real não existe no Canary. |
| 07-15 | feito em 2026-12-18 (offline; Canary compilado) | O site monta `session.charactertradepayments` com os leilões de `character_auctions` em status 2 (aguardando pagamento) que a conta venceu e cujo prazo não passou (`name`, `dueamount` = lance atual, `duetimestamp` = `payment_due_at`); sem tabela nova. O cliente abre "Character Auction Won" (`CharacterTradeDuePaymentDialog.qml`, 450 px) depois da lista de personagens; "Remind Me Later" silencia aquela mesma lista. `ASSUMED(15.40)`: formatos de data e número e o alcance do silêncio. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 07-16 | feito em 2026-12-18 (offline) | `game_shop` saiu do `interface.otmod` e a pasta foi para o backup; o extended opcode 201 não é mais mandado no login. Não foi migrado (decisão do usuário). |
| 07-25 | parcial: marcado em 2026-12-18 | O `.txt` confirma as cores do Visual do `0x80`, não os argumentos de addons e de id do item; o código ganhou `ASSUMED(15.40)` com a fonte. |
| 07-26 | feito em 2026-12-18 (offline) | `store/analise.md` e `character-auction/plano.md` atualizados. |

## 1. Resumo

A Store (`modules/game_store`) cobre o fluxo principal: categorias, Home com banners, ofertas, busca, compra
com coins ou Cosmetic Tokens, Gift, History, Try On, Hireling, deeplink `0xA8` e selos `0x19`. O visual segue os
QML 15.40.

O ponto fraco é o protocolo. Vários leitores em C++ só funcionam com o formato exato que o Canary manda hoje:

- `0xFB` (categorias) lê 2 bytes a mais; hoje engole o `0xF2 00` que o Canary manda em seguida.
- `0xF2` lê 14 bytes a mais (o `0xDF` inteiro). Resultado: **com o Canary, o saldo de coins nunca é gravado
  no jogador** (nem normal, nem transferível, nem reservado do Character Auction).
- `0xFC` na Home usa um layout próprio; a lista do pacote (bundle) e os banners são lidos errado fora dos casos
  que o Canary usa.
- `0xE1` lê só o cabeçalho.

Faltam por inteiro: Transaction Details oficial (`0xC9`/`0xCB`), troca de nome do hireling (`0xDB`/`0xEC`),
`0xE9`, `0xE8` (pedido de descrição), janela de Character World Transfer e aviso de pagamento pendente do
Character Auction.

Números da verificação: **29 confirmados**, **0 refutados**, **1 incerto**, **1 novo** (07-31).

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x19 STOREBUTTONINDICATORS (S→C): bool, bool | completo | `src/client/protocolgameparse.cpp:802-808` | Conferido. Posição dos selos é ASSUMED(15.40). |
| 0xA8 SETSTOREBUTTONDEEPLINK (S→C) | completo | `src/client/protocolgameparse.cpp:810-842` | Conferido: mesma estrutura dos banners e do 0xFB. Em jogo só o tipo 4. |
| 0xCB TRANSACTIONDETAILS (S→C) | falta | `src/client/protocolcodes.h:204` (Unused), sem `case` | Janela usa extended opcode 225 próprio. |
| 0xDB HIRELING_NAMECHANGE (S→C): u32, u32 | falta | `src/client/protocolcodes.h:220` (Unused) | Canary também não envia. |
| 0xDF CREDITBALANCE (S→C) | com erro | `src/client/protocolgameparse.cpp:947-964` | Leitor certo, mas nunca roda com o Canary: é engolido pelo 0xF2 (07-2). |
| 0xE0 STOREERROR (S→C): u8, str | completo | `src/client/protocolgameparse.cpp:1185-1191` | Tipo ignorado no Lua (07-24). |
| 0xE1 REQUESTPURCHASEDATA (S→C) | com erro | `src/client/protocolgameparse.cpp:856-861` | Lê só u32, bool, u8; tipos 2, 4 e 6 desalinham (07-6). |
| 0xEA OFFERDESCRIPTION (S→C) | completo | `src/client/protocolgameparse.cpp` (GameServerSendShowDescription) | Não reconferido em detalhe. |
| 0xF2 UPDATINGSHOPBALANCE (S→C): só bool | com erro | `src/client/protocolgameparse.cpp:966-979` | Com bool 1 lê mais 14 bytes (07-2). |
| 0xFB STORECATEGORIES (S→C) | com erro | `src/client/protocolgameparse.cpp:899-919` | 2 `getU8` a mais no fim (07-1). |
| 0xFC STOREOFFERS (S→C) | com erro | `src/client/protocolgameparse.cpp:1018-1183` | Fora da Home, quantidades e Visual conferidos e certos; erros na Home, bundle e banners (07-3, 07-4, 07-5). |
| 0xFD TRANSACTIONHISTORY (S→C) | completo | `src/client/protocolgameparse.cpp:988-1016` | Conferido campo a campo. |
| 0xFE STORESUCCESS (S→C): u8, str | completo | `src/client/protocolgameparse.cpp:981-986` | u8 descartado. |
| 0x80 CHARACTER_TRADE_CONFIGURATION (S→C) | verificar | `src/client/protocolgameparse.cpp:4888-4970` | Visual com parâmetros não identificados no oficial (07-25). |
| 0xC9 GETTRANSACTIONDETAILS (C→S): u32 | falta | `modules/game_store/game_store.lua:907-912` usa extended opcode | Canary lê e descarta. |
| 0xE8 GETOFFERDESCRIPTION (C→S): u32 | falta | `Proto::ClientDebugReport = 232` com 4 strings | Ver 07-10. |
| 0xE9 STOREEVENT (C→S) | falta | não existe | Significado dos eventos desconhecido. |
| 0xEC SETHIRELINGNAME (C→S): str, u32, u32 | falta | não existe | Depende do 0xDB. |
| 0xEF TRANSFERCURRENCY (C→S): str, u32 | com erro | `src/client/protocolgamesend.cpp:1337-1344` | Bytes certos, valor truncado em u16 (07-11). |
| 0xFA REQUESTSTORECATEGORIES (C→S) | verificar | `src/client/protocolgamesend.cpp:1326-1335` | OTC manda u8 + str; oficial "somente opcode" sem função localizada (07-13). |
| 0xFB REQUESTSTOREOFFERS (C→S) | completo | `src/client/protocolgamesend.cpp:1253-1324` | Conferido com `decompilado/tree_140686170.c`: tipos 1 e 3 gravam u8, 2 str+str, 4 u32, 5 str, depois 2 u8. |
| 0xFC BUYSTOREOFFER (C→S) | parcial | `src/client/protocolgamesend.cpp:1218-1241` | Tipos 0 a 4 certos; ramo 5 não existe no oficial (07-12). |
| 0xFD OPENTRANSACTIONHISTORY (C→S): u8 | existe sem uso | `src/client/protocolgamesend.cpp:1346-1352` | Nenhum chamador Lua (07-17). |
| 0xFE GETTRANSACTIONHISTORY (C→S): u32, u8 | completo | `src/client/protocolgamesend.cpp:1243-1251` | Tamanho da página não confirmado. |
| 0x76 CHARACTERTRADECONFIGURATIONACTION (C→S) | verificar | `src/client/protocolgamesend.cpp:1656-1690` | Oficial em "revisar"; sem teste em jogo. |
| StoreDialog.qml | parcial | `modules/game_store/game_store.otui`, `game_store.lua:1623-1638` | History abre com 0xFE e não fica desativado no carregamento; 0xFA reenviado a cada abertura. |
| StoreMainPage.qml (Home, banners) | parcial | `modules/game_store/game_store.lua:222-252` | Clique no banner só trata oferta (tipo 4). |
| StoreOfferPage.qml | parcial | `modules/game_store/game_store.lua` | Falta conteúdo do bundle; só o último motivo de indisponibilidade; ordenação local. |
| StoreOfferDisplay / StoreOfferVisualisation | parcial | `modules/game_store/game_store.lua` (STORE_BEDS, STORE_HIRELINGS) | Camas e hirelings por tabelas locais. |
| StoreHighlightState / StoreHighlightImage | completo | `modules/game_store/game_store.lua` (HIGHLIGHTS) | Não reconferido. |
| StoreCategoryWithSubcategory.qml | completo | `modules/game_store/game_store.lua` | Não reconferido. |
| StoreButton.qml (painel) | completo | `modules/game_mainpanel/mainpanel.lua` | Selos e deeplink ligados. |
| StorePurchaseConfirmationDialog / StorePurchaseSuccessDialog | completo | `modules/game_store/style/confirmpurchase.otui`, `purchasesuccess.otui` | Testados só offline. |
| StoreTransactionHistoryPage.qml | parcial | `modules/game_store/game_store.lua` | Details pelo extended opcode 225. |
| MarketCoinTransactionDetails.qml | parcial | `modules/game_store/style/transactiondetails.otui` | Só a forma simples, rótulos fixos (07-8). |
| TransferCreditsDialog.qml (Gift) | parcial | `modules/game_store/style/transferpoints.otui`, `game_store.lua:2147` | Exige 3 letras (oficial: mais de 0); u16 no C++. |
| HirelingConfigurationDialog.qml | parcial | `modules/game_store/style/customisehireling.otui`, `game_store.lua:932` | Exige 3 letras (oficial: 2 ou mais). |
| CharacterWorldTransferDialog.qml | falta | só a constante em `game_store.lua:44` | 07-14. |
| CharacterTradeDialog.qml e auxiliares | parcial | `modules/game_charactertrade/` | Só testado offline. |
| CharacterTradeDuePaymentDialog.qml | falta | não existe | 07-15. |
| TibiaGetCoinsButton / TibiaCurrencyView / TibiaCurrentBalanceView | com erro | `data/styles/components/currencyview.otui`, `modules/corelib/ui/uicurrencyview.lua` | Componentes existem, mas o saldo que mostram nunca é gravado com o Canary (07-2, 07-31). |
| TibiaBalanceTextWithIcon | parcial | inline em `transactiondetails.otui` | Não é componente reutilizável. |
| Módulo legado game_shop | existe sem uso | `modules/game_interface/interface.otmod:49` | 07-16. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 07-2 | erro | 0xF2 engole o 0xDF; o saldo de coins não é gravado **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\servidor_para_cliente\store\0xF2_UPDATINGSHOPBALANCE.txt` (só bool) | `src/client/protocolgameparse.cpp:966-979`; `modules/game_store/game_store.lua:1128-1137` | alta | P | não |
| 07-1 | erro | 0xFB categorias lê 2 bytes a mais **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\servidor_para_cliente\store\0xFB_STORECATEGORIES.txt` | `src/client/protocolgameparse.cpp:917-918` | alta | P | não |
| 07-3 | divergente | 0xFC na Home com layout próprio **[Fase 1: adiado, depende do Canary]** **[Fase 3: fora das partes 1 e 2 (pendente)]** | `...\servidor_para_cliente\store\0xFC_STOREOFFERS.txt` (laço único de produtos) | `src/client/protocolgameparse.cpp:1036-1091` | alta | M | não |
| 07-4 | erro | Bundle de cada produto lido como str, u8, u16 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xFC_STOREOFFERS.txt` (r28/r29 + Visual 140657e70); `qml\StoreOfferPage.qml:507-515` | `src/client/protocolgameparse.cpp:1163-1167` | alta | M | não |
| 07-6 | erro | 0xE1 lê só o cabeçalho; tipos 2, 4, 6 desalinham **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `...\servidor_para_cliente\store\0xE1_REQUESTPURCHASEDATA.txt` | `src/client/protocolgameparse.cpp:856-861` | alta | M | sim |
| 07-7 | falta | Transaction Details oficial (0xC9 → 0xCB) **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `0xC9_GETTRANSACTIONDETAILS.txt`, `0xCB_TRANSACTIONDETAILS.txt`; `qml\StoreTransactionHistoryPage.qml:174` | `modules/game_store/game_store.lua:907-912`; `src/client/protocolcodes.h:204` | alta | G | sim |
| 07-31 (NOVO) | erro | Saldo reservado do Character Auction e todo TibiaCurrencyView ficam em 0 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xDF_CREDITBALANCE.txt` (3 u32) | `modules/corelib/ui/uicurrencyview.lua:272-282, 436`; `modules/game_charactertrade/charactertrade.lua:73, 346` | média | P (sai com 07-2) | não |
| 07-5 | erro | Banners da Home lidos só no tipo 4 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xFC_STOREOFFERS.txt` (r30/r31 + estrutura 140657960) | `src/client/protocolgameparse.cpp:1093-1102`; `modules/game_store/game_store.lua:247-252` | média | P | não |
| 07-8 | divergente | Transaction Details: só forma simples, rótulos fixos **[Fase 3, parte 2: parcial: feito em 2026-12-18 (offline; Canary compilado)]** | `qml\MarketCoinTransactionDetails.qml` | `modules/game_store/style/transactiondetails.otui:55, 79` | média | M | sim |
| 07-9 | falta | Troca de nome do hireling (0xDB → 0xEC) **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `0xDB_HIRELING_NAMECHANGE.txt`, `0xEC_SETHIRELINGNAME.txt` | `src/client/protocolcodes.h:220`; `game_store.lua:2075-2103` | média | M | sim |
| 07-10 | falta | 0xE9 e 0xE8 nunca enviados; 0xE8 ainda é "debug report" **[Fase 3, parte 2: parcial: feito em 2026-12-18 (offline; Canary compilado)]** | `0xE8_GETOFFERDESCRIPTION.txt`, `0xE9_STOREEVENT.txt` | `src/client/protocolgamesend.cpp:964-970`; `src/client/luafunctions.cpp:337` | média | M | sim |
| 07-11 | erro | Gift truncado em 16 bits **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xEF_TRANSFERCURRENCY.txt` (u32) | `src/client/game.h:312`, `game.cpp:1616`, `protocolgame.h:131`, `protocolgamesend.cpp:1337` | média | P | não |
| 07-14 | falta | Character World Transfer **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `qml\CharacterWorldTransferDialog.qml`; 0xE1 tipo 2 | `modules/game_store/game_store.lua:44` | média | G | sim |
| 07-15 | falta | Aviso de pagamento pendente do Character Auction **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `qml\CharacterTradeDuePaymentDialog.qml` | `docs/funcionalidades/character-auction/plano.md` (fase 7) | média | M | sim |
| 07-25 | suposição | Visual do 0x80 com parâmetros não identificados, sem ASSUMED **[Fase 5: parcial: marcado em 2026-12-18]** | `comercio_npc_players\0x80_CHARACTER_TRADE_CONFIGURATION.txt` (visual(1,?,?)) | `src/client/protocolgameparse.cpp:4898` (`getOutfit(msg, false)`) | média | P | não |
| 07-12 | divergente | Ramo de compra tipo 5 inexistente no oficial | `0xFC_BUYSTOREOFFER.txt` | `src/client/protocolgamesend.cpp:1231-1237`; `game_store.lua:41-49` | baixa | P | não |
| 07-16 | existe sem uso | Módulo game_shop carregado e mandando extended opcode 201 a cada login **[Fase 5: feito em 2026-12-18 (offline)]** | não se aplica | `modules/game_interface/interface.otmod:49`; `modules/game_shop/game_shop.lua:89-99` | baixa | P | não |
| 07-17 | existe sem uso | 0xFD OPENTRANSACTIONHISTORY sem uso; History não fica desativado no carregamento | `qml\StoreDialog.qml:31-37, 252` | `modules/game_store/game_store.lua:1681`; `protocolgamesend.cpp:1346` | baixa | P | não |
| 07-18 | otimização | Extended opcode 226 (tokens) redundante com o bool do 0xFC | `0xFC_STOREOFFERS.txt` (r22) | `modules/game_store/game_store.lua:617, 989, 1088-1096, 1265-1275` | baixa | P | sim |
| 07-19 | divergente | Só o último motivo de indisponibilidade; bool lido como ==1 | `0xFC_STOREOFFERS.txt` (r16-r18) | `src/client/protocolgameparse.cpp:1124-1129` | baixa | P | não |
| 07-20 | divergente | Ordenação local; sortOrder 0 e serviceType 1 fixos | `0xFB_REQUESTSTOREOFFERS.txt` (r7/r8) | `src/client/protocolgamesend.cpp:1264-1273` | baixa | M | sim |
| 07-21 | divergente | Limites de nome mais rígidos (Gift e Hireling) | `qml\TransferCreditsDialog.qml:99`; `qml\HirelingConfigurationDialog.qml:93` | `modules/game_store/game_store.lua:932, 2147, 2177` | baixa | P | não |
| 07-22 | otimização | 0xFA reenviado a cada abertura; aviso "[game_store BUG]" no log | `qml\StoreDialog.qml` | `modules/game_store/game_store.lua:1623-1638` | baixa | P | não |
| 07-23 | otimização | Rotação de banners continua com a Store fechada | não se aplica | `modules/game_store/game_store.lua:240`, `hide()` em 1550-1555 | baixa | P | não |
| 07-24 | melhoria | Tipo do erro 0xE0 ignorado no Lua | `0xE0_STOREERROR.txt` | `src/client/protocolgameparse.cpp:1185-1191` | baixa | P | não |
| 07-26 | erro (doc) | Docs da Store e do Character Auction desatualizadas **[Fase 5: feito em 2026-12-18 (offline)]** | não se aplica | `docs/funcionalidades/store/analise.md` linhas 37, 49, 55; `docs/funcionalidades/character-auction/plano.md:10` | baixa | P | não |
| 07-30 | melhoria | Comentários e constantes antigos em game_store.lua | não se aplica | `modules/game_store/game_store.lua:20-77, 1634` | baixa | P | não |

(07-27, 07-28 e 07-29 são testes pendentes: ver seção 6.)

### Detalhe dos achados de severidade alta

**07-2: 0xF2 engole o 0xDF e o saldo nunca é gravado.** O oficial lê só um bool no `0xF2`. O OTC, com bool 1,
lê u8, u8 e três u32: exatamente o `0xDF 01 u32 u32 u32` que o Canary manda logo depois, tanto pelo Lua
(`data/libs/gamestore/senders.lua`, `sendUpdatedStoreBalances`) quanto pelo C++ (`protocolgame.cpp`,
`sendCoinBalance`, que grava `0xF2 01` e `0xDF 01 ...`). Os valores vão só para `onParseStoreGetCoin`, que não
os grava. `setResourceBalance(COIN_NORMAL/TRANSFERRABLE/AUCTION)` só existe em `parseCoinBalance`, que nunca
roda com o Canary. Pela leitura, o rodapé da Store, o Gift (que lê `COIN_TRANSFERRABLE`), o "pode comprar" e o
Character Auction mostram saldo 0 ou antigo. Correção: no `0xF2`, ler só o bool; deixar o `0xDF` com seu leitor.
Fazer junto com 07-1, senão o `0xF2 00` passa a ser lido duas vezes de forma errada.

**07-1: 0xFB lê 2 bytes a mais.** `parseStore` termina com `msg->getU8(); msg->getU8();`. O oficial termina no
laço. Com o Canary isso consome o `0xF2 00` que `sendStoreBalanceUpdating` manda numa mensagem separada; só
funciona se as duas mensagens caírem no mesmo buffer de saída. Correção: remover as duas leituras (em conjunto
com 07-2).

**07-3: Home com layout próprio.** O ramo "Home" lê um único preço (o contador vira `unknownByte`), pula 1 byte e
lê um único motivo, não lê o Visual tipo 4 (hireling), lê o grupo como u16 e lê o contador do bundle sem ler a
lista. Só funciona com a Home do Canary (1 quantidade, grupo vazio, 0 itens de bundle). Correção: usar o mesmo
laço de produtos das outras páginas e depois ler banners e atraso.

**07-4: bundle lido errado.** O oficial tem `u16 n x {string16, Visual}` e o Visual varia (tipo 0 str, 1 u16,
2 u16+4 u8, 3 u16, 4 u8+u16+u16+4 u8). O OTC lê `str, u8, u16`: certo só com Visual tipo 1 ou 3 (ou tipo 0 com
texto vazio). Correção: extrair a leitura do Visual numa função e usá-la no produto e no bundle; mostrar o bloco
`store_offer_bundle_contents`.

**07-6: 0xE1 incompleto.** Tipos 2 (transferência de mundo: bool, lista de mundos, 5 bools), 4 (lista de 3
strings + u16) e 6 (string) têm dados que o OTC não lê. Correção: ler todos os tipos e levar os dados ao Lua
(base para 07-14). A análise da Store (item 2.8) diz "nada a fazer": vale só para o que o Canary manda hoje.

**07-7: Transaction Details oficial.** Implementar envio `0xC9` (u32 id), leitor `0xCB` (tipo 0 simples, tipo 1
com várias partes) e as duas formas da janela (07-8). Depois, retirar o extended opcode 225 do cliente e do
servidor (o Canary hoje lê o `0xC9` e descarta).

## 4. Incertos (o que falta para confirmar)

- **07-13: 0xFA com u8 + string.** O OTC manda `0xFA` + u8 serviceType + string (3 bytes ou mais; `g_game.openStore()`
  usa serviceType 0, enquanto os pedidos 0xFB usam 1). No material oficial o `0xFA` está como "somente opcode",
  mas a função não foi localizada (`funcao: -`), então não dá para afirmar que o oficial não grava nada. Falta achar
  no client.exe quem grava o `0xFA`. Se não houver dados, mandar só o opcode.
- Dentro de achados confirmados ficam pontos ainda abertos: o significado dos dois u32 do `0xDB`/`0xEC` (07-9),
  quando o oficial manda cada evento do `0xE9` (07-10), qual pacote traz a lista de pagamentos devidos (07-15) e
  os valores reais de p2/p3 do Visual do `0x80` (07-25).

## 5. Refutados

Nenhum. Correções de detalhe feitas no relatório do auditor:

- 07-1: os dois `getU8` estão em `protocolgameparse.cpp:917-918`; o `0xF2 00` vem de uma mensagem separada do
  Canary, por isso o acerto depende de as duas irem no mesmo buffer.
- 07-2: o `0xF2 01` + `0xDF` também sai do C++ do Canary (`sendCoinBalance`), não só do Lua.
- 07-10: o Canary trata `0xE8` como `parseOfferDescription` (`protocolgame.cpp:2134`), o que confirma o risco de
  `g_game.debugReport`.
- 07-11: na tabela de cobertura passou de "parcial" para "com erro".
- 07-12: o tipo 5 não tem chamador (só a constante `CLIENT_STORE_OFFER_TOURNAMENT`).
- Pacote `0xFB` (C→S): o `.txt` mostra o tipo 1 sem dados, mas o decompilado (`tree_140686170.c`) grava um u8
  nos tipos 1 e 3. O OTC está certo.

## 6. Testes pendentes em jogo

- **Saldo de coins** (depois de corrigir 07-1 e 07-2): abrir a Store, conferir rodapé, tooltip, Gift e o saldo
  reservado no Character Auction; comprar algo e ver o saldo mudar.
- **Home e páginas** com bundle, hireling, grupo e banners de outros tipos (exige mudar o Canary para mandar esses
  casos).
- **07-27: Character Auction** (`0x80`/`0x76` e janela): só testado offline (suíte `charactertrade`).
- **07-28: compras configuráveis**: Name Change, Sex Change, Hireling, Hireling Name Change e Details de venda no
  Market.
- **07-29: design system da Store**, promoção (preço riscado), grupos, popularidade, destino dos banners e
  compras de coins no History: só offline.
- **Gift acima de 65535 coins** depois da correção de 07-11.
- **Deeplink 0xA8** com os tipos 1, 2, 3 e 5 (só o tipo 4 foi testado).
