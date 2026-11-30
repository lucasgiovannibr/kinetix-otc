# Análise da Store: o que o servidor exige e o que falta no cliente

Feita em 2026-11-29. Base: código do Canary local (`data/libs/gamestore`, `data/modules/scripts/gamestore`),
código do cliente (`modules/game_store`, `src/client/protocolgame*.cpp`) e fontes oficiais na internet.
Os achados vêm de leitura de código; **nenhum foi reproduzido com o servidor no ar** nesta análise.

## 1. Corrigido em 2026-11-29 (testado sem servidor)

- **Saldo:** o cliente usa as mesmas regras do servidor (`canPayForOffer`): tipo "Transferable" aceita o
  total; tipo "Coin" aceita só as não transferíveis. Casks exigem transferíveis, como no oficial.
- **"Get":** abre `Services.getCoinsUrl` (`init.lua`), hoje `http://127.0.0.1:8000/shop`.
- **Atalhos:** `StoreConst` com os números do servidor; Premium (Blessings e Reward Wall) abre Premium Time;
  Task Board abre a expansão semanal; Prey vai ao Wildcard, ao Permanent Slot ou a Premium Time.
  `modules.game_store.openShortcut` evita que a Home passe por cima do atalho.

- **Try On** de outfits e mounts (testado sem servidor): mesma janela dos trajes (`tryhireling.lua`), com os
  produtos do mesmo tipo que estão na categoria, addons para outfits e a montaria sob o personagem.

- **Banners** (testado sem servidor): trocam sozinhos no tempo do servidor e, com destino informado, o clique
  abre a oferta. O cliente já recebia o destino (correção: não faltava nada no C++).

- **Gift:** usa o pacote de coins enviado no login (`coinPacketSize`) como passo e mínimo.
- **Servidor:** produtos na ordem do catálogo (`senders.lua`) e busca por texto puro (`parsers.lua`).
  Conferido com LuaJIT, ainda não com o servidor no ar.

Ainda pendente no servidor: os casks aceitam qualquer coin (no oficial, só transferíveis).

## Pendente (decidido em 2026-11-29, retomar quando o usuário pedir)

1. **Character Auction:** funcionalidade grande, deixada para depois. O botão continua aparecendo sem fazer nada.
   Precisa de servidor (coins de leilão, personagem à venda) e de site, além das telas do cliente. O manual oficial
   descreve: verificações, preço inicial e data de término, até 4 itens e 5 skills em destaque, confirmação.
2. **Destino dos banners da Home:** o cliente já troca os banners e abre `offerId` no clique; o servidor envia 0
   (`sendHomePage` em `senders.lua`). Ajuste combinado quando for feito: cada banner de `HomeBanners`
   (`gamestore.lua`) informa o nome do produto e o servidor envia o número da oferta.

## 2. Funcionalidades que faltam

| # | Item | Situação | Onde mexer |
|---|---|---|---|
| 2.2 | Botão **Character Auction** | Aparece e não faz nada; o servidor não tem o recurso (envia 0 coins de leilão) | cliente: esconder ou desativar |
| 2.3 | **Banners da Home**: destino do clique | O cliente já gira e abre a oferta; o servidor manda destino 0 nos dois banners | servidor |
| 2.4 | **Histórico**: compras no Market | Só a venda é registrada; o manual fala em detalhes por venda **ou compra** | servidor (C++) |
| 2.6 | Indicador de **novidade/promoção** no botão Store | Pacote `0x19` lido e descartado | C++ e cliente |
| 2.7 | **Promoção** (preço antigo e prazo) | O servidor envia; o cliente mostra só o selo. Hoje não há oferta em promoção no catálogo | cliente |
| 2.8 | Pedido de dados pelo servidor (`0xE1`) | Descartado no C++. Hoje não é acionado porque o cliente já envia os tipos certos | C++ (baixa prioridade) |
| 2.9 | Grupos ("Show All") e ordem por popularidade/novidade | O servidor não envia grupos, popularidade nem data; os controles ficam sem efeito | servidor |

## 3. Problemas no servidor

| Item | Efeito |
|---|---|
| Compra não revalida as restrições (`canBuyOffer`) | Já conversado; adiado a pedido |
| Contagem diária do XP Boost | Só zera quando o servidor reinicia |
| Casks sem a regra de coins transferíveis | Ver a seção 1 |
| `sendCoinBalance` em C++ (Market) | Envia só as normais no campo do total |
| Depois das categorias, o cliente lê 2 bytes que o servidor não manda | Funciona porque o pacote seguinte começa com 2 bytes dispensáveis; frágil |
| Um motivo de indisponibilidade por produto, com textos próprios | Diferente do oficial; mantido a pedido |

Correção a uma resposta anterior: o saldo enviado **antes** do desconto só acontece em ofertas do tipo "Coin".
Como todo o catálogo atual é "Transferable", isso não ocorre hoje.

## 4. Arquivos de imagem

- `64/Twist_of_Fate.png`, que faltava, já está em `WEBSITE/public/images/store`.
- Categorias (`13/`) estão completas; há 2 banners em `home/`.
- `coinImagesURL` com `127.0.0.1` só funciona no próprio computador.

## 5. O que já está coberto

Abrir loja, categorias e subcategorias, Home, busca, ordenação, descrições e todos os ícones de texto usados no
catálogo, produtos por item, outfit, mount, cama e hireling, quantidades e cargas, confirmação (com opção de
desligar), compra, volta à categoria, saldo, Gift, History com Details, nome do personagem, hireling (compra,
sexo, trajes, Try On), tooltips de indisponibilidade e mensagens de erro.

Ainda sem teste real no jogo: compra de Name Change, Sex Change, Hireling e Hireling Name Change, e os Details de
uma venda no Market.

## 6. Ordem sugerida

Saldo, "Get", atalhos e Try On já feitos. Character Auction fica para depois. Próximos: 1. Itens de servidor (ordem, busca, casks) · 2. Demais.

## Fontes

- [Manual oficial: The Store](https://www.tibia.com/gameguides/?subtopic=manual&section=store): layout, busca,
  ordenação, grupos, Try On, confirmação, Gift (múltiplos de 25), History e Character Auction. Sem data na página.
- [Suporte oficial: transferable Tibia Coins](https://www.tibia.com/support/?subtopic=faq&entryid=132): só casks
  exigem coins transferíveis; as não transferíveis viram transferíveis após 6 meses. Não diz qual saldo é gasto
  primeiro. Sem data na página.
- [Summer Update 2026 (CipSoft)](https://www.cipsoft.com/en/press/press-releases/438-tibia-summer-update-2026) e
  [notícias do Tibia](https://www.tibia.com/news/?subtopic=latestnews): não achei mudança recente no funcionamento
  da Store além de produtos novos (por exemplo, pacotes).
- A TibiaWiki recusou o acesso automático (HTTP 402); o que veio dela apareceu só em trechos de busca e não foi
  usado como base.
