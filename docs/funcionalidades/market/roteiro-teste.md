---
tipo: roteiro-teste
status: vivo
area: market
versao: "15.40"
---

# Market: roteiro de teste em jogo

Pré-requisitos: Canary 15.40 local, um personagem **Premium** e outro **Free**, ambos perto de um depot; no depot,
alguns itens empilháveis (ex.: 100 mana potions), um item com tier (se houver) e Tibia Coins transferíveis na conta;
pelo menos 10.000 gold no banco. Regras e fontes: [analise.md](analise.md).

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 1 | Abrir o Market no depot | Janela "Market" 1000x645, nenhuma categoria marcada, lista de itens vazia; Gold e Tibia Coins no rodapé com os valores da conta | |
| 2 | Escolher uma categoria e um item com ofertas | Ofertas de venda e de compra carregam; colunas Name, Amount, Piece Price, Total Price, Ends At; data `aaaa-mm-dd, hh:mm:ss` | |
| 3 | Marcar uma oferta de venda | Slider de quantidade vai até mín.(quantidade, dinheiro/preço); Total atualiza; Accept liga | |
| 4 | Oferta de compra de um item que não está no depot | Linha cinza `#808080`, Accept desligado | |
| 5 | Create Offer → Sell, quantidade 10, preço 1000 | Resumo: Gross Profit 10.000, Fee 250, Total Profit 9.750; Create liga | |
| 6 | Create Offer → Sell, preço 1 e quantidade 1 | Fee 20 (mínimo) | |
| 7 | Trocar para Buy | Preço e quantidade zeram; resumo vira Price / Fee / Total Price | |
| 8 | Criar a oferta | Oferta aparece na lista; contador de ofertas ativas sobe; servidor desconta a mesma taxa do resumo (2,5%) | |
| 9 | Escolher Tibia Coin | Slider e campo andam de 25 em 25; aceitar oferta também em múltiplos de 25 | |
| 10 | Personagem Free: tentar criar oferta de item comum | Create desligado; com Tibia Coin, Create liga | |
| 11 | Details | 26 campos e as estatísticas Number of Transactions, Highest, Average, Lowest | |
| 12 | My Offers | Título "My Offers", coluna da esquerda some, Close vira Market; Cancel Offer cancela e a oferta some | |
| 13 | Offer History (pelo botão do estado My Offers) | Título "Offer History"; estados active/cancelled/expired/bought/sold | |
| 14 | Esc em My Offers ou History | Volta para Offers; Esc de novo fecha. Aberto pelo "Show in Market" do Stash, o Stash reabre com os filtros | |
| 15 | Item com preço ≥ média + 25% e estatística suficiente | Linha da oferta de venda com a cor de duvidosa `#C87D7D` | |
| 16 | Trocar o idioma para português | Textos traduzidos, nenhum cortado | |
