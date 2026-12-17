---
tipo: analise
status: em-andamento
area: store
versao: "15.40"
---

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

Casks só com coins transferíveis: **feito em 2026-12-03** no servidor (ver o o guia de ambiente local).

## Pendente (decidido em 2026-11-29, retomar quando o usuário pedir)

1. **Character Auction:** análise e cronograma em `docs/funcionalidades/character-auction/plano.md` (2026-12-06). Funcionalidade grande, deixada para depois. O botão continua aparecendo sem fazer nada.
   Precisa de servidor (coins de leilão, personagem à venda) e de site, além das telas do cliente. O manual oficial
   descreve: verificações, preço inicial e data de término, até 4 itens e 5 skills em destaque, confirmação.
2. ~~**Destino dos banners da Home**~~ **feito em 2026-12-03:** `HomeBanners.offers` (`gamestore.lua`) traz o nome do
   produto de cada banner e `sendHomePage` (`senders.lua`) envia o id da oferta (tipo 4); o cliente abre a oferta
   pelo pedido `OPEN_OFFER`. Teste: `tests/lua/test_gamestore_home_banners.lua` (passa no LuaJIT do OTClient). Falta ver em
   jogo. Para trocar o destino, editar `HomeBanners.offers` (mesma posição de `images`).

## 2. Funcionalidades que faltam

| # | Item | Situação | Onde mexer |
|---|---|---|---|
| 2.2 | Botão **Character Auction** | Aparece e não faz nada; o servidor não tem o recurso (envia 0 coins de leilão) | cliente: esconder ou desativar |
| 2.3 | **Banners da Home**: destino do clique | Feito em 2026-12-03 (Armoured Archer e Podium of Tenacity); falta ver em jogo | servidor |
| 2.4 | **Histórico**: compras no Market | **Feito (2026-12-03): código compilado e `canary.exe` instalado; falta testar em jogo:** `recordMarketCoinTransaction` (`game.cpp`) grava também a compra (+coins, "Purchased via the Market", texto `ASSUMED(15.40)`) com os dados em `store_history_market`; as duas pontas da venda continuam gravando a linha de venda. O botão Details vale para as duas descrições | servidor (C++) |
| 2.6 | Indicador de **novidade/promoção** no botão Store | **Feito (2026-12-03):** `0x19` (2 bools, conferido em `pacotes 1540`) vira `g_game.onStoreButtonIndicators(sale, new)`; `mainpanel.lua` põe os triângulos da Store (`button-store-new` à esquerda, `button-store-sale` à direita, posição `ASSUMED(15.40)`) sobre o botão "Store shop". Servidor: `data/scripts/creaturescripts/player/store_button_indicators.lua` envia no login (cliente >= 1540). Lua do cliente testado offline; C++ e servidor falta ver em jogo | C++, cliente e servidor |
| 2.6b | Destino do botão Store (`0xA8`) | **Leitor corrigido (2026-12-17):** lia só um u8; agora lê o layout oficial (tipo + dado do tipo + dois u8) e chama `g_game.onStoreDeepLink(tipo, número, texto, subtexto, ordenação, serviço)`. `game_store` guarda o destino e o botão Store abre a Store nele (tipo 0 ou sem destino: Home). Testado offline (suíte `storedeeplink`, 18 casos). Servidor: `data/scripts/creaturescripts/player/store_button_indicators.lua` manda o `0xA8` no login, logo depois do `0x19` (cliente >= 1540): `STORE_DEEPLINK` no topo fixa o destino; sem ele vai a primeira oferta em promoção, senão a primeira nova (tipo 4 com o id); sem nenhuma, nada é enviado e o botão abre a Home. Os dois u8 finais vão 0 (`ASSUMED(15.40)`). É script Lua: não precisa recompilar, só reiniciar o servidor. Testado em jogo em 2026-12-17 (Canary local, cliente desta build): no login chegou `0xA8` tipo 4, oferta 45097, e o botão Store pediu essa oferta e abriu Cosmetics › Outfits com a Full Armoured Archer Outfit (nova) escolhida. Layout em [protocolo-rede](../../referencia/protocolo-rede.md) | cliente (`game_mainpanel`/`game_store`) e servidor |
| 2.7 | **Promoção** (preço antigo e prazo) | **Feito no cliente (2026-12-03):** sob o preço do painel do produto aparece "Before: <preço antigo>" e "Ends in <Nd/Nh/Nm>" (vermelho). Textos e cor são `ASSUMED(15.40)`: o client.exe oficial só mostra os ids `store_offer_sale_*` e a cor `storeColorSale`, sem o texto em inglês legível. Testado offline com pacotes simulados; falta ver em jogo (hoje não há oferta em promoção no catálogo do servidor) | cliente |
| 2.8 | Pedido de dados pelo servidor (`0xE1`) | **Conferido (2026-12-03): nada a fazer.** Servidor (`sendRequestPurchaseData`) e cliente (`parseRequestPurchaseData`) já usam o layout 15.40 (u32, bool, u8 tipo). Só o servidor aciona (jogador com name lock); o cliente lê e descarta, e o jogador compra o Name Change na Store | — |
| 2.9 | Grupos ("Show All") e ordem por popularidade/novidade | **Feito (2026-12-03):** popularidade = vezes que o produto aparece em `store_history` (compras com coins/tokens, cache de 10 min); novidade = ofertas `STATE_NEW` valem como novas por 30 dias (ou `newUntil` do catálogo), `ASSUMED(15.40)`; grupos = campo opcional `group` das ofertas do catálogo (menu "Show All" do cabeçalho + string por produto). **Nenhuma oferta do catálogo tem `group` ainda**: o menu continua vazio até alguém definir os grupos oficiais. Testado offline (servidor com decodificação do pacote, cliente com filtro e ordens); falta ver em jogo | servidor e cliente |

## 3. Problemas no servidor

| Item | Efeito |
|---|---|
| ~~Compra não revalida as restrições (`canBuyOffer`)~~ | **Feito em 2026-12-03** (ver o o guia de ambiente local) |
| Contagem diária do XP Boost | Só zera quando o servidor reinicia |
| ~~Casks sem a regra de coins transferíveis~~ | **Feito em 2026-12-03** |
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
