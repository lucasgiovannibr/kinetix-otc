---
tipo: analise
status: em-andamento
area: market
versao: "15.40"
---

# Market: análise e plano

Feito em 2026-12-17. Há código alterado (`modules/game_market`, `data/locales/pt.lua`). Testado **offline** com
pacotes e jogador simulados (suíte `market`, 17 de 17); **não** testado em jogo com o Canary. Roteiro em jogo:
[roteiro-teste.md](roteiro-teste.md).

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| QML oficial extraído (`recursos-exe-1540/qml`): `market.qml`, `MarketOffersView`, `MarketCategorySelection`, `MarketDetailsView`, `MarketOwnOffers`, `MarketHistoryView`, `MarketCoinTransactionDetails`, `TibiaStyle.qml` | 15.40 | Montagem da janela, medidas, `tradePacketSize`, estados, textos usados |
| `client.en.qm` do cliente 15.40 | 15.40 | Textos em inglês (títulos, colunas, estados, dicas, categorias) |
| `client.exe` 15.40 (Ghidra) | 15.40 | Data das ofertas, estados, oferta duvidosa, máximo aceitável, ordem das estatísticas e das armas, ordenação das categorias, cores |
| `pacotes 1540/servidor_para_cliente/market` e `cliente_para_servidor/market` | 15.40 | Bytes de `0xF6`, `0xF7`, `0xF8`, `0xF9`, `0xCD` (servidor) e `0xF4` a `0xF8`, `0xD1` (cliente) |
| tibia.com (notícias e manual) e TibiaWiki/Fandom | 2026 | Taxa, limites, prazos, quem pode criar oferta, Tibia Coins |
| Canary (`canary-main`) | só pista | Confere com o oficial em limite de 100 ofertas e 64.000 itens; a taxa era a antiga (2%, máx. 1.000.000) e foi atualizada em 2026-12-17 |

## 2. Como funciona no oficial

**Janela** (`market.qml`): coluna da esquerda com a lista de categorias (160x137), botões Level / Voc. / 1H / 2H,
filtros de classe e de tier, "Show Locker only", lista de itens, item escolhido e busca. À direita, em cima, as ofertas
de venda e as de compra do item (cada uma com linha de aceitar: quantidade com slider de 150, total e **Accept**), e
embaixo o bloco **Create Offer** (Sell/Buy, quantidade, preço por peça, resumo de três linhas, Anonymous, Create). No
rodapé: dinheiro (Gold) e Tibia Coins transferíveis, botão **Get** para comprar coins, e os botões **Offers**,
**Details**, **My Offers**, **Close**.

**Estados** (cada um pede ao servidor `0xF5` com o tipo dele):

| Estado | Título | Pedido | Mostra |
|---|---|---|---|
| Offers | Market | `0xF5` 3 + item | ofertas do item e Create Offer |
| Details | Market | `0xF5` 3 + item | 26 campos de detalhe (`0xF8`) e estatísticas |
| My Offers | My Offers | `0xF5` 2 | ofertas ativas do personagem, com **Cancel Offer** |
| Offer History | Offer History | `0xF5` 1 | ofertas terminadas, com estado |

Em My Offers e Offer History a coluna da esquerda some e o botão **Close** vira **Market**. Esc volta para Offers;
em Offers, Esc fecha (manda `0xF4`). Na 15.40, fechar o Market reabre o Stash com os filtros.

**Regras** (fonte entre parênteses):

- Taxa: 2,5% do total, mínimo 20, máximo 2.500.000 gold; não é devolvida (tibia.com, desde o server save de
  2026-10-06; antes 2% e máximo 1.000.000; a página do Fandom ainda mostra a antiga).
- Até 100 ofertas ativas por personagem; até 64.000 itens numa oferta; preço até 999.999.999.999 (12 dígitos).
- Oferta vale 30 dias. Venda vencida devolve os itens para a Inbox; compra vencida devolve o dinheiro ao banco.
- Só Premium cria ofertas; Free pode aceitar. Tibia Coins (só as transferíveis) podem ser negociadas por Free e Premium.
- Tibia Coins andam de 25 em 25: o `tradePacketSize` do QML vem do `coinsPacketSize` do login
  (`g_game.onStoreInit(url, coinsPacketSize)`); quantidade e slider só aceitam múltiplos dele.
- Oferta duvidosa (`client.exe`): com pelo menos 10 transações e 5 registros com transação, e média > 0, uma oferta
  de compra com preço ≤ média − média/4, ou de venda com preço ≥ média + média/4, fica com a cor `#C87D7D`
  (selecionada `#B01111`). Linha que não pode ser aceita fica `#808080`.
- Máximo aceitável (`client.exe`): oferta de compra (eu vendo) = mín.(quantidade, itens no depot); oferta de venda
  (eu compro) = mín.(quantidade, dinheiro / preço).
- Estatísticas (`client.exe`): Number of Transactions, Highest, Average, Lowest, números em inglês; últimos 30 dias.
- Histórico: últimas 600 ofertas.
- Data das ofertas: `yyyy-MM-dd, HH:mm:ss`. Estados: 0 active, 1 cancelled, 2 expired, 3 bought (compra) / sold (venda).
- Categorias ordenadas sem diferenciar maiúscula; armas na ordem Axes, Clubs, Distance, Fist, Swords, Wands, All.
- Mensagem do servidor no modo Market abre a caixa **Market Message**.

## 3. Protocolo

Os leitores e as funções de envio em C++ já batiam com os pacotes 15.40, com duas exceções corrigidas na Fase 1 da auditoria (2026-12-17, offline; `docs/projeto/auditoria-2026-12-17/06-market.md`): o `0xF7` do servidor não tinha `case` (agora chama `onMarketLeave`) e o `0xF9` não passava o tipo, o item e o tier ao Lua (agora `onMarketBrowse(intOffers, nameOffers, requestType, itemId, itemTier)`). No Lua, a resposta do `0xF9` é despachada pelo tipo e substitui a lista inteira; a fusão parcial só vale para a resposta de um cancelamento (quantidade 0) ou aceite pendente (o Canary responde com uma oferta só); a resposta de outro item ou tier é descartada (também no `0xF8`); `hide()` limpa o estado; o filtro de classe "All" volta a -1.

| Sentido | Opcode | Layout | Nosso |
|---|---|---|---|
| S→C | `0xF6` MARKETENTER | u8 ofertas ativas, u16 n, {u16 item, [u8 tier se classificado], u16 quantidade no depot} | `parseMarketEnter` |
| S→C | `0xF7` MARKETLEAVE | só opcode | `onMarketLeave` |
| S→C | `0xF8` MARKETDETAIL | item+tier, 26 × string16, u8 n {u32 transações, u64 total, u64 máx, u64 mín} de compra, u8 n de venda | `parseMarketDetail` |
| S→C | `0xF9` MARKETBROWSE | u8 tipo (1 histórico, 2 minhas, 3 item) [+item+tier se 3], u32 n compras {u32 tempo, u16 contador, [item+tier se 1/2], u16 qtd, u64 preço, tipo 1: u8 estado, tipo 3: string16 nome}, depois as vendas | `parseMarketBrowse` |
| S→C | `0xCD` MARKETSTATISTICS | u16 n {u16 item, [u8 tier], u64 preço} | `parseItemsPrice` |
| C→S | `0xF4` MARKETLEAVE | só opcode | `sendMarketLeave` |
| C→S | `0xF5` MARKETBROWSE | u8 tipo; se 3: u16 item [+u8 tier] | `sendMarketBrowse` |
| C→S | `0xF6` MARKETCREATE | u8 tipo, u16 item, [u8 tier], u16 qtd, u64 preço, bool anônimo | `sendMarketCreateOffer` |
| C→S | `0xF7` MARKETCANCEL | u32 tempo, u16 contador | `sendMarketCancelOffer` |
| C→S | `0xF8` MARKETACCEPT | u32 tempo, u16 contador, u16 qtd | `sendMarketAcceptOffer` |
| C→S | `0xD1` MARKETSTATISTICS | só opcode | (não usado pelo Market) |

Suposições no código (`ASSUMED(15.40)` em `modules/game_market/t_market.lua`):

- Categorias com botão **Buy %s** da Store: só Potions (deeplink). O oficial tem a tabela no `client.exe`; não achada.
- Duvidosa: usa as estatísticas do mesmo tipo da oferta (compra com as de compra, venda com as de venda).
- Máximo de uma oferta de compra: maior n com n × preço + taxa ≤ dinheiro.

## 4. Diferenças (nosso x oficial) e o que foi corrigido

| Antes | Agora |
|---|---|
| Lado direito montado à mão, com medidas diferentes do QML | Montado pelo `market.qml` e `TibiaStyle.qml` (sliders 150, totais 72, quantidades 45, colunas 130/150, resumo 200x53, botões 75x20) |
| Taxa de 2% e máximo 1.000.000 | 2,5%, mínimo 20, máximo 2.500.000 (`getMarketFee`) |
| Tibia Coins de 1 em 1 | Pacotes de `coinsPacketSize` (25) no slider, no campo e no aceitar |
| Sem cor de oferta duvidosa | `#C87D7D` / `#B01111` pela regra do `client.exe` |
| Linha não aceitável igual às outras | `#808080` e Accept desligado |
| Resumo com textos fixos | Sell: Gross Profit / Fee / Total Profit; Buy: Price / Fee / Total Price |
| Sem limite de 100 ofertas nem de Premium | Create desligado com 100 ofertas ou conta Free (exceto Tibia Coins) |
| Histórico e Minhas Ofertas em arquivos `classes/` separados, com colunas diferentes | No `t_market.lua`, com Ends At / Ended At, Status e data `yyyy-MM-dd, HH:mm:ss` |
| Close não mudava; Esc fechava em qualquer estado | Close vira Market fora de Offers; Esc volta para Offers |
| "Weapons: All" sem as armas de punho | Inclui Fist |
| Sem caixa Market Message | Modo de mensagem Market abre a caixa |
| Textos novos sem tradução em português | 33 textos novos em `data/locales/pt.lua` |
| Class e Tier sempre ativos, Tier sempre de 0 a 10 | Fase 4 (06-11, 2026-12-18, offline): Class ativo só em categoria com itens classificados ou com busca; Tier ativo só fora de "None", com as opções até o tier máximo da classe (classe n → n, classe 4 e "All" → 10). Regra do C++ (`enableTierSelection`, `availableTiers`) é `ASSUMED(15.40)`; desativado, só o texto fica `#707070` (TibiaComboBox) |
| Lista de itens refeita a cada `0xF6` | Fase 5 (06-9, 2026-12-18, offline): montada uma vez por sessão; o `0xF6` só troca as quantidades |
| Cores de oferta duvidosa em constantes do Lua | Fase 4: estilos `MarketDubiousText` / `MarketDubiousTextSelected` do `t_market.otui` (cores literais do `MarketOffersView.qml`), lidos pelo Lua |

## 5. Etapas

- [x] Ler o QML, o `.qm` e as funções do `client.exe`; conferir os pacotes.
- [x] Refazer o lado direito do `t_market.otui` e o `t_market.lua` (estados, regras, tabelas).
- [x] Suíte offline `market` com regras, estados e capturas (17 de 17).
- [x] Traduções em português.
- [ ] Testar em jogo com o Canary ([roteiro](roteiro-teste.md)).
- [ ] Achar no `client.exe` a tabela de categorias com botão da Store e tirar o `ASSUMED`.

## 6. Pontos em aberto

- Canary atualizado em 2026-12-17 para 2,5%, mínimo 20, máximo 2.500.000, arredondando para cima como o cliente
  (`Game::playerCreateMarketOffer` em `src/game/game.cpp`; original em `D:\OT SERVER\backup\market-taxa-2026-12-17`).
  O arredondamento do oficial não foi confirmado: cliente e servidor usam o mesmo (para cima) para o resumo bater.
- `parseSetStoreDeepLink` (`0xA8`) lê só um u8, mas o layout oficial tem tipo com variantes (1: u8; 2: duas strings;
  3: u8; 4: u32; 5: string) e mais dois u8. Fora do Market; tarefa à parte.
- A lista de categorias abre com Armors antes de Amulets, como a suíte já exigia antes desta tarefa. A ordenação sem
  maiúscula do `client.exe` poria Amulets primeiro; a ordem atual foi mantida até conferir no cliente oficial em jogo.
