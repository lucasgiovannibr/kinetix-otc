---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Market

Este documento é só análise: nenhum código foi alterado. Conferi lendo o código do OTClient, os `.txt` oficiais de `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`, o QML oficial (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`) e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 06-1 | corrigido em 2026-12-17 (offline) | 0xF9 leva tipo, item e tier ao `onMarketBrowse`; a resposta é despachada pelo tipo, e a vazia esvazia a lista certa. |
| 06-2 | corrigido em 2026-12-17 (offline) | Acabou a regra "uma oferta sozinha = cancelada": a resposta substitui a lista; a fusão só vale para a resposta de um pedido pendente (`pendingCancels`/`pendingAccepts`, chave tempo:contador, expira em 5 s; no cancelamento só com quantidade 0, como o Canary manda). |
| 06-3 | corrigido em 2026-12-17 (offline) | As ofertas do tipo 3 recebem o tier do item pedido, e o máximo do slider conta o tier certo no depot. Resta: `onMarketReadOffer` ainda recebe tier 0 nas buscas do tipo 3. |
| 06-4 | corrigido em 2026-12-17 (offline) | Lista inteira substitui; o aceite pendente atualiza só a oferta aceita. |
| 06-6 | corrigido em 2026-12-17 (offline) | "All" volta o filtro de classe a -1. |
| 06-13 | corrigido em 2026-12-17 (offline) | Resposta 0xF9 tipo 3 e 0xF8 de outro item ou tier são descartadas. |
| NOVO-3 | corrigido em 2026-12-17 (offline) | `hide()` limpa ofertas lidas, listas próprias, depot e pedidos pendentes. |
| 06-5 | corrigido em 2026-12-17 (offline) | Feito junto com o 02-6: o 0xF7 do servidor tem `case` e chama `onMarketLeave`. |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 06-7 | feito em 2026-12-18 (offline) | "Show in Market" do Stash e da Task Board chama `modules.game_market.onRedirect`, que manda 0xF5 tipo 3; o Market abre com a resposta do servidor (o Canary responde 0xF6 e depois a busca). O Stash espera o Market pelo mesmo tempo do `REDIRECT_TIMEOUT` (5 s) para reabrir. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 06-8 | parcial: feito em 2026-12-18 (offline; Canary compilado) | No Canary, o ramo 15.40 do 0xF8 deixou de cortar o total de venda em `UINT32_MAX`. **Adiado:** vários registros de estatística. O formato (u8 n registros) é oficial, mas o que cada registro representa (um por dia? quantos dias?) não tem fonte e exigiria nova agregação do `market_history` no `IOMarket`. |
| 06-10 | adiado | 0xD1 MARKETSTATISTICS: o `.txt` é só o opcode e a função que o grava não foi achada no `client.exe`; não se sabe quando o cliente manda nem o que o servidor responde. |
| 06-12 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 06-12 | feito em 2026-12-18 (offline; Canary compilado) | Feito com o 07-7: o Transaction Details usa o 0xC9/0xCB oficiais; o extended opcode 225 saiu do cliente (`store_history_details.lua` do Canary virou stub sem efeito). Ver 07-7 e 07-8. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 06-11 | feito em 2026-12-18 (offline); refutado em parte | Class só ativo em categoria classificada ou com busca; Tier só fora de "None", com opções até o tier máximo da classe (`ASSUMED(15.40)`); ao limpar a busca sem categoria os dois voltam a desativados. A parte dos controles foi refutada: `Button`, `ComboBox`, `CheckBox` e `TextEdit` já herdavam os componentes. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 06-9 | feito em 2026-12-18 (offline) | A lista de itens é montada uma vez por sessão (`marketItemsReady`) e refeita só depois do fim do jogo. A contagem do depot é um índice por item e tier refeito a cada `0xF6`. Na revisão: fim do jogo e `terminate` cancelam o "Show in Market" pendente. |
| NOVO-1 | feito em 2026-12-18 (offline) | O `0xCD` lê o tier por `readTierIfClassified` (`g_things.getThingType`), sem criar `Item`. Id fora da faixa devolve tier 0 sem erro no log. |
| 06-16 | feito em 2026-12-18 (offline) | Saíram `0xFFFE`/`0xFFFF` (C++ e Lua) e as constantes e funções sem uso de `gamelib/market.lua`, `market_helpers.lua` e `market_constants.lua`; o 22118 fixo virou `isTibiaCoin`. |
| 06-20 | parcial: revisado em 2026-12-18, sem prova | Os 4 `ASSUMED(15.40)` do `t_market.lua` ficam. Pista: o decompilado mostra um bloco único de estatísticas para oferta de compra e de venda, sem dizer qual. |
| 06-5 | refutado na Fase 5: já feito na Fase 1 | O `0xF7` tem `case` e chama `onMarketLeave`, e o `market/analise.md` já diz isso. |

## 1. Resumo

Os pacotes do Market estão certos byte a byte nos dois sentidos. Leitura (servidor para cliente): 0xF6, 0xF8, 0xF9 e 0xCD. Envio (cliente para servidor): 0xF4 a 0xF8. Nenhum deles desalinha o protocolo hoje.

Há dois opcodes oficiais sem tratamento:
- o 0xF7 MARKETLEAVE do servidor não tem `case` e cai no `default`;
- o 0xD1 MARKETSTATISTICS do cliente não existe nem no OTClient nem no Canary.

O lado direito da janela (ofertas, Create Offer, Details, My Offers, History) segue o QML oficial. Os problemas sérios estão na lógica em Lua que trata as respostas 0xF9:
- o tipo da resposta é adivinhado pelas ofertas recebidas;
- uma oferta sozinha é tratada como cancelamento ou aceite;
- o tier do item pedido é descartado.

Por causa disso, My Offers e History podem mostrar dados velhos ou apagar a oferta real. O máximo aceitável também erra em itens com tier.

A coluna da esquerda ainda usa controles antigos, e o filtro de classe não volta para "All". Stash e Task Board abrem o Market sem passar pelo servidor.

| Veredito | Quantidade |
|---|---|
| Confirmados | 20 |
| Refutados | 0 |
| Incertos | 1 (06-19) |
| Novos (achados nesta verificação) | 3 |

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0xF6 MARKETENTER (S→C) | completo | `src/client/protocolgameparse.cpp:6247-6262`; `modules/game_market/t_market.lua:1283` | Bytes conferidos com o `.txt` (u8, u16 n, item_e_tier + u16). Saldo e vocação vão como -1 e não são usados. |
| 0xF7 MARKETLEAVE (S→C) | falta | `src/client/protocolcodes.h:248` (marcado `Unused`), sem `case` | Cai no `default` (`protocolgameparse.cpp:647-667`), que descarta o resto da mensagem (06-5). |
| 0xF8 MARKETDETAIL (S→C) | completo | `protocolgameparse.cpp:6311-6324`, `readMarketStatsList :6279` | 26 strings (`const.h:856-884`) e 2 listas {u32,u64,u64,u64} conferidas. O campo "dia" é lixo sem uso (06-14). |
| 0xF9 MARKETBROWSE (S→C) | com erro | `protocolgameparse.cpp:6326-6395`; `t_market.lua:1380-1418`, `1923-1989` | Bytes certos (tipo 1 = histórico com u8 de estado, tipo 2 = minhas ofertas, tipo 3 = item com nome). O tier do tipo 3 é descartado e o tipo não chega ao Lua (06-1 a 06-4). |
| 0xCD MARKETSTATISTICS / ItemsPrice (S→C) | parcial | `protocolgameparse.cpp:5070-5093` | Layout igual ao do Canary. A condição oficial do tier não foi interpretada no Ghidra (é preciso verificar). Os preços de tier > 0 são descartados (06-15). |
| 0xF4 MARKETLEAVE (C→S) | completo | `src/client/protocolgamesend.cpp:1374-1379` | Ok. |
| 0xF5 MARKETBROWSE (C→S) | completo | `protocolgamesend.cpp:1381-1397` | Bate com o oficial e com o Canary. A condição do u16 é frágil (06-17). |
| 0xF6 MARKETCREATE (C→S) | completo | `protocolgamesend.cpp:1399-1414` | Ok (o bool vai como u8). |
| 0xF7 MARKETCANCEL (C→S) | completo | `protocolgamesend.cpp:1416-1423` | Ok. |
| 0xF8 MARKETACCEPT (C→S) | completo | `protocolgamesend.cpp:1425-1432` | Ok. |
| 0xD1 MARKETSTATISTICS (C→S) | falta | inexistente | O Canary também não trata. Não se sabe quando o client.exe manda (06-10). |
| `market.qml` (janela, estados, rodapé) | parcial | `t_market.otui:574-655`; `t_market.lua:244-332` | Estados e títulos iguais. Falta conferir o botão Get e o saldo "updating" (06-19). |
| `MarketCategorySelection.qml` | com erro | `t_market.otui:77-235`; `t_market.lua:494-1260` | Usa controles antigos, Class/Tier não ficam desativados e "All" não limpa o filtro (06-6, 06-11). 1H/2H já ligam e desligam certo. |
| `MarketOffersView.qml` + Create Offer | completo | `t_market.otui:237-405`; `t_market.lua:1420-1800` | Tela igual. A lógica de dados tem erros (06-3, 06-4). |
| `MarketDetailsView.qml` | completo | `t_market.otui:409-460`; `t_market.lua:1882-1900` | Não confere o item nem o tier da resposta (06-13). |
| `MarketOwnOffers.qml` (My Offers) | com erro | `t_market.lua:1912-1960` | A lista some ou fica velha (06-1, 06-2). |
| `MarketHistoryView.qml` | com erro | `t_market.lua:1964-1989` | Um histórico vazio não limpa a tabela (06-1). |
| `MarketCoinTransactionDetails.qml` + 0xC9/0xCB | parcial | `modules/game_store/game_store.lua:862-966` (opcode estendido 225) | Só existe a variante de uma transação. Faltam a variante múltipla e a espera (06-12). |
| Show in Market (menu, Stash, Task Board) | com erro | `modules/game_interface/gameinterface.lua:806-808`; `modules/game_stash/game_stash.lua:361-375`; `modules/game_taskboard/controller/tab_weekly.lua:497-510` | Stash e Task Board abrem o Market localmente (06-7). |
| Regras (taxa, limites, coins, duvidosa) | parcial | `t_market.lua:36-46`, `1420-1460`, `1690-1715` | Implementadas. A oferta duvidosa nunca aparece com o Canary (06-8) e o máximo aceitável erra com tier (06-3). |
| Modo de mensagem Market | completo | `t_market.lua:136-138`, `178` | Ok. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 06-1 | erro | Uma resposta 0xF9 sem ofertas não diz o tipo ao Lua: My Offers e History ficam com dados velhos, e as ofertas do item escolhido são zeradas **[Fase 1: corrigido em 2026-12-17 (offline)]** | `pacotes 1540/servidor_para_cliente/market/0xF9_MARKETBROWSE.txt` (u8 tipo sempre presente; u32 n pode ser 0) | `src/client/protocolgameparse.cpp:6394` (`onMarketBrowse` sem o tipo); `modules/game_market/t_market.lua:416-440`, `1380-1418` | alta | P | não |
| 06-2 | erro | My Offers apaga a única oferta real ao reabrir a aba (regra "uma oferta sozinha = cancelada") **[Fase 1: corrigido em 2026-12-17 (offline)]** | `MarketOwnOffers.qml` (o modelo é trocado por inteiro); Canary `sendMarketCancelOffer` (1 oferta) e `sendMarketBrowseOwnOffers` (lista toda) | `t_market.lua:1923-1950`; `myBuyOffers`/`mySellOffers` nunca são limpos em `hide()` (`:212-225`) | alta | P | não |
| 06-3 | erro | O tier do 0xF9 tipo 3 é lido e jogado fora: o máximo aceitável usa a quantidade do tier 0 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0xF9_MARKETBROWSE.txt` (se tipo 3: item_e_tier) | `protocolgameparse.cpp:6360-6368`, `6326-6338` (itemTier fica 0); `t_market.lua:1424-1432` | alta | P | não |
| 06-4 | erro | A fusão "parcial" mantém na tabela ofertas que já não existem (qualquer resposta com uma só oferta do mesmo item é fundida) **[Fase 1: corrigido em 2026-12-17 (offline)]** | `market.qml` OFFERS → `onMarketRefreshOffers` (lista nova inteira) | `t_market.lua:1366-1378`, `1405-1413` | média | P | não |
| 06-5 | falta | 0xF7 MARKETLEAVE do servidor sem `case`; `analise.md` §3 diz o contrário **[Fase 1: corrigido em 2026-12-17 (offline)]** **[Fase 5: refutado: já feito na Fase 1]** | `servidor_para_cliente/market/0xF7_MARKETLEAVE.txt` (só opcode) | `src/client/protocolcodes.h:248`; `protocolgameparse.cpp:617-667`; `docs/funcionalidades/market/analise.md:73` | média | P | não |
| 06-6 | erro | Voltar o filtro de classe para "All" não desfaz o filtro **[Fase 1: corrigido em 2026-12-17 (offline)]** | `MarketCategorySelection.qml:252` (combo de classes) | `t_market.lua:1108-1113` (só muda com `checked > 1`) | média | P | não |
| 06-7 | divergente | Stash e Task Board chamam `onMarketEnter({},0,0,0)` sem o servidor **[Fase 2: feito em 2026-12-18 (offline)]** | `market.qml` (o controlador abre a janela); Canary `parseMarketBrowse` responde 0xF6 a cada 0xF5 tipo 3 | `game_stash/game_stash.lua:368`; `game_taskboard/controller/tab_weekly.lua:505`; o caminho certo está em `t_market.lua:1903-1911` | média | P | não |
| 06-8 | divergente | A cor de oferta duvidosa nunca aparece com o Canary: ele manda uma só estatística agregada e corta o total de venda em uint32 **[Fase 3: parcial]** | `servidor_para_cliente/market/0xF8_MARKETDETAIL.txt` (u8 n estruturas) | `t_market.lua:1438-1460`; Canary `src/server/network/protocol/protocolgame.cpp:8176-8211` (`addByte(0x01)`; venda com `min(UINT32_MAX, totalPrice)`) | média | M | sim |
| 06-9 | otimização | `configureList()` refaz a lista de todos os itens do Market a cada 0xF6, e o Canary manda 0xF6 a cada clique em item **[Fase 5: feito em 2026-12-18 (offline)]** | n/a | `t_market.lua:1283-1285`, `494-640`; `getDepotItemCount` linear (`:391-405`); Canary `protocolgame.cpp:4672` | média | M | não |
| 06-12 | divergente | Transaction Details de coins por opcode estendido 225, sem 0xC9/0xCB e sem a variante de várias transações **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `recursos-exe-1540/qml/MarketCoinTransactionDetails.qml`; `pacotes 1540/cliente_para_servidor/store/0xC9_GETTRANSACTIONDETAILS.txt`; `servidor_para_cliente/store/0xCB_TRANSACTIONDETAILS.txt` | `modules/game_store/game_store.lua:864`, `911`, `966`; `protocolcodes.h:204` (`GameServerTransactionDetails` sem uso) | média | G | sim |
| 06-21 | teste pendente | Market só testado offline, sem roteiro em jogo | `docs/funcionalidades/market/roteiro-teste.md` | `docs/funcionalidades/market/analise.md` | média | M | sim |
| 06-10 | falta | 0xD1 MARKETSTATISTICS (C→S) não existe **[Fase 3: adiado]** | `cliente_para_servidor/market/0xD1_MARKETSTATISTICS.txt` (só opcode, função não achada) | nada em `src/client/protocolcodes.h`; o Canary usa 0xD1 só no sentido S→C para o Kill Tracker (`protocolgame.cpp:10717`), sem conflito | baixa | P | sim |
| 06-11 | divergente | Coluna esquerda com `Button`/`ComboBox`/`CheckBox`/`TextEdit`; Class/Tier sempre ativos; Tier sempre 0 a 10 **[Fase 4: feito em 2026-12-18 (offline); refutado em parte]** | `MarketCategorySelection.qml:252`, `275-276`, `511` | `t_market.otui:84-210`; `t_market.lua:730-747`, `870-884` | baixa | M | não |
| 06-13 | erro | Respostas 0xF9 e 0xF8 não são conferidas contra o item escolhido (corrida ao clicar rápido). A estatística confere só o id, não o tier **[Fase 1: corrigido em 2026-12-17 (offline)]** | 0xF9 tipo 3 e 0xF8 trazem item_e_tier | `t_market.lua:1400-1418`, `1882-1900` (`lastSelectedItem.itemId == itemID` sem tier) | baixa | P | não |
| 06-14 | existe sem uso | O campo "dia" das estatísticas é calculado com uma conta sem sentido e não é usado | `0xF8_MARKETDETAIL.txt` (sem data) | `protocolgameparse.cpp:6279-6309`, `6318` | baixa | P | não |
| 06-15 | existe sem uso | 0xCD: os preços de tier > 0 são lidos e descartados | `servidor_para_cliente/market/0xCD_MARKETSTATISTICS.txt` (tier +0x24 guardado) | `protocolgameparse.cpp:5087-5089` | baixa | P | não |
| 06-16 | melhoria | Restos de versão antiga (0xFFFE/0xFFFF) e constantes e funções mortas **[Fase 5: feito em 2026-12-18 (offline)]** | `docs/referencia/versao-unica.md` | `src/client/const.h:898-899`; `protocolgameparse.cpp:6333`, `6345-6347`; `modules/gamelib/market.lua:1-34`; `modules/game_market/market_helpers.lua:35-169`; `t_market.lua:1267` (22118 fixo) | baixa | P | não |
| 06-17 | melhoria | `sendMarketBrowse` escreve o u16 quando `browseType > 0`, e não quando o tipo é 3 | `cliente_para_servidor/market/0xF5_MARKETBROWSE.txt` (u16 só se tipo 3) | `protocolgamesend.cpp:1386-1387` | baixa | P | não |
| 06-18 | melhoria | Eventos agendados sem dono, `redirectEvent` não cancelado em `terminate()`, três construtores de lista duplicados, busca sem debounce | n/a | `t_market.lua:182-202`, `798-806`, `1134-1146`, `690-1010` | baixa | M | não |
| 06-20 | suposição | `ASSUMED(15.40)` em aberto: botão da Store só em Potions, estatística usada na duvidosa, taxa no máximo de compra, arredondamento, ordem das categorias **[Fase 5: parcial: revisado em 2026-12-18, sem prova]** | `MarketDetailsView.qml`/`MarketOffersView.qml` (`showStoreDeeplink` em C++) | `t_market.lua:81-85`, `1434-1437`, `1690-1692` | baixa | M | não |
| NOVO-1 | otimização | `parseItemsPrice` cria um `Item` para cada entrada só para ler a classificação, enquanto o resto do Market usa `g_things.getThingType` **[Fase 5: feito em 2026-12-18 (offline)]** | n/a | `protocolgameparse.cpp:5079-5084` (compare com `readMarketItemTier :6233`) | baixa | P | não |
| NOVO-2 | melhoria | `configureList` exclui os ids 49870 e 14258 sem comentário nem fonte | n/a | `t_market.lua:517` | baixa | P | não |
| NOVO-3 | erro | `hide()` não limpa o estado das respostas (`lastBrowseKind`, listas acumuladas de `onMarketReadOffer`, `myBuyOffers`/`mySellOffers`, `depotLockerItems`), que passa para a próxima abertura e reforça 06-1 e 06-2 **[Fase 1: corrigido em 2026-12-17 (offline)]** | n/a | `t_market.lua:212-225`, `408-414`, `1912-1913` | baixa | P | não |

### Detalhe dos achados de severidade alta

**06-1. Resposta 0xF9 vazia.** O C++ só passa o tipo (`var`) dentro de cada oferta, em `onMarketReadOffer`. O Lua guarda o tipo em `lastBrowseKind`, que só muda quando chega pelo menos uma oferta. Quando a resposta tem 0 compras e 0 vendas, `onMarketBrowse` (`t_market.lua:1380`) vai para o ramo das ofertas do item. Por isso My Offers e History nunca mostram "nenhuma oferta": continua a lista anterior. Exemplo: todas as ofertas venceram. E, se houver um item escolhido, as ofertas dele são zeradas e a criação de oferta é reiniciada.

Correção: em `parseMarketBrowse`, passar o u8 do tipo (e o item e o tier, no tipo 3) como argumentos de `onMarketBrowse`, e o Lua despacha por esse tipo.

**06-2. My Offers apaga a única oferta.** `onParseMyOffers` (`t_market.lua:1923`) trata qualquer resposta com exatamente uma oferta como confirmação de cancelamento e tira essa oferta da lista guardada. Passos para reproduzir:
1. Ter uma oferta ativa e abrir My Offers.
2. Ir para Offers.
3. Voltar para My Offers.

O Canary manda a lista completa, que tem uma oferta só. Ela casa com a guardada e é removida, e a aba mostra "Sell Offers (0)".

Correção: guardar o par timestamp/counter do cancelamento pendente e só remover quando a resposta for dele. Nos outros casos, substituir a lista inteira. Limpar também a lista em `hide()`.

**06-3. Tier descartado no tipo 3.** Em `protocolgameparse.cpp:6366` o u8 do tier é lido e jogado fora. `readMarketOffer` devolve `itemTier = 0` para todas as ofertas, e `getMaximumAcceptAmount` (`t_market.lua:1427`) conta no depot os itens de tier 0. Ao aceitar uma oferta de compra de um item tier 2, isso pode bloquear a venda ou deixar escolher mais do que o jogador tem.

Correção: guardar o tier lido em `parseMarketBrowse` e passá-lo em cada oferta (ou como argumento de `onMarketBrowse`, junto com a correção de 06-1).

## 4. Incertos (o que falta para confirmar)

- **06-19. Botão Get e saldo "updating".** `buyPoints` (`t_market.lua:255-262`) fecha o Market e abre a Store. O oficial chama `controller.onGetCoinsButtonClicked`, e não se sabe se ele fecha o Market nem em que página abre a Store. O estado `market_coins_updating` do `TibiaCurrentBalanceView.qml` não existe no componente do projeto. Para confirmar, falta ler no client.exe a função C++ do botão e testar em jogo.
- **Condições não interpretadas no oficial.** Não são achados, mas limitam os veredictos de "completo":
  - 0xCD, tier lido se `lVar2 != +0x178`;
  - 0xF5, tier gravado se `flag & 2`;
  - 0xF9, nome lido se `cVar2 != 2`.

  O OTClient usa `classification > 0`, como o Canary, e isso funciona com o Canary. Falta confirmar no Ghidra se é a mesma regra do client.exe.
- **06-10.** Falta achar no client.exe quem grava o 0xD1 antes de implementar.

## 5. Refutados

Nenhum. Todos os achados do auditor foram conferidos no código e nas fontes. Correções de detalhe feitas aqui:
- 06-5: a afirmação errada do `analise.md` está na linha 73.
- 06-8: as linhas do Canary são 8176-8211.
- 06-11: os botões 1H e 2H já ficam desativados fora de armas (`t_market.lua:1038-1043`), como no QML. A divergência fica só nos combos Class/Tier e nos controles antigos.

## 6. Testes pendentes em jogo

Com o Canary local, seguindo `docs/funcionalidades/market/roteiro-teste.md`:

1. Abrir My Offers com uma única oferta ativa, ir para Offers e voltar: a oferta deve continuar (06-2).
2. Deixar todas as ofertas vencerem ou cancelar a última, e reabrir My Offers e History: as tabelas devem ficar vazias (06-1).
3. Item com tier (por exemplo tier 2) no depot: aceitar uma oferta de compra e conferir o máximo do slider (06-3).
4. Ofertas A e B de um item: outro personagem compra B, e o primeiro vai a Details e volta. B deve sumir (06-4).
5. Filtro de classe Class 2 e depois All: a lista deve voltar completa (06-6).
6. "Show in Market" pelo Stash e pela Task Board, com 100 ofertas ativas: o Create deve ficar bloqueado (06-7).
7. Clicar rápido em dois itens seguidos: Offers e Details devem ser do último item (06-13).
8. Criar, aceitar e cancelar ofertas; Tibia Coins em pacotes de 25; limite de 100 ofertas; conta Free; taxa de 2,5% (06-21).
9. Botão Get com a Store disponível (06-19).
