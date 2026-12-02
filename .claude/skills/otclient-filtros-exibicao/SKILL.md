---
name: otclient-filtros-exibicao
description: Regras de filtros, ordenação, menus e estados de botões já definidas no OTClient: Cyclopedia Houses (Own Houses mostra casas e guildhalls juntas), Store (menu segue a categoria, Search Results, ordenações, selos, Buy/Gift), cores de custo da Forge. Use quando uma lista mostra itens a mais ou a menos, ou um menu, filtro ou botão não acompanha a tela.
---

> Cópia de `docs/skills/otclient-filtros-exibicao.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: lógica de filtros, ordenação e estado de exibição

## Objetivo e escopo

Usar quando uma lista mostra itens a mais ou a menos, quando um filtro, ordenação ou seleção não
acompanha o que está na tela, ou quando botões precisam ligar/desligar conforme dados. Cobre a aba
Houses da Cyclopedia, a Store (menu, busca, ordenação, Home) e estados de botões.

## Quando NÃO usar

- Para a aparência do botão, do menu ou da lista: `otclient-design-visual`.
- Quando a lista chega errada do servidor (dado, não filtro): `otclient-servidor-cliente`.
- Para criar a janela do zero: `otclient-modulo-janela`.

## Regras e padrões consolidados

### Cyclopedia > Houses (`modules/game_cyclopedia/tab/house/house.lua`)

- "Own Houses" pede a lista ao servidor com **nome de cidade vazio**; o servidor devolve as casas
  do personagem (dono) e a casa em que ele tem o lance mais alto.
- Em "Own Houses" aparecem **casas e guildhalls juntas**. O filtro "Houses and Flats / Guildhalls"
  não se aplica ali: os dois radios ficam **desativados e esmaecidos**.
- Ao escolher uma cidade, os radios voltam a valer e filtram por `static.guildhall`.
- Filtro de estado: "Auctioned" = estado 0 (disponível); "Rented" = qualquer outro estado.
- Ordenações: nome, tamanho, aluguel, lance (maior primeiro, sem lance por último) e fim do leilão.
- Dados fixos (nome, sqm, camas, aluguel, guildhall) vêm dos assets (`housedata.lua`); a lista do
  servidor só traz id, estado e dados de leilão/aluguel.

### Store (`modules/game_store/game_store.lua`)

- O menu sempre reflete a categoria exibida: ao receber produtos, `showInMenu(categoryName)` marca
  a categoria, ou abre o grupo e marca a subcategoria. Vale para clique na Home e links do servidor.
- Um grupo já aberto mantém a subcategoria marcada (não volta para a primeira).
- Busca: só com Enter ou clique na lupa. O servidor responde com a categoria `Search`; o menu ganha
  a entrada "Search Results" (id `SearchResults`, ícone `icon-store-search-result`) no fim, marcada.
  Ela some ao escolher outra categoria. O campo é limpo após pesquisar. Sem resultado, o servidor
  manda uma mensagem e a tela não muda.
- Lupa desativada (com quadriculado) com o campo vazio.
- Ordenação: "Most Popular First" (ordem do servidor), "Alphabetically" e "Newest First"
  (`stateNewUntil`, empate pela ordem original).
- "Show All" só fica ativo se o servidor mandar filtros (`menuFilter`).
- Categoria vazia: limpar nome e descrição do produto anterior.
- Preço vermelho quando o saldo não cobre; transferível usa só o saldo transferível.
- Botão Buy desativado sem saldo ou com oferta bloqueada (tooltip com o motivo).
- Item bloqueado na Home: a linha fica com opacidade 0,5 (`disabled` vindo do C++).
- Selos: `STATE_NEW` (verde) no canto **superior esquerdo** do quadro; `STATE_SALE` (vermelho) no
  canto superior direito.
- Gift Tibia Coins: "Gift" só ativo com destinatário de 3+ letras e valor maior que zero.
- Confirmação de compra: "Do not show this dialog again!" só é gravado com "Yes".

### Forge

- Cor do custo depende do saldo: prefixo `\1` = vermelho, `\2` = cinza. Os dois são marcados para
  que o texto ligado sempre mude e a cor seja reavaliada.
- Botões e listas seguem as regras do servidor (Canary `Player::forgeFuseItems`/`forgeTransferItemTier`):
  a poeira exigida é a do modo (`requiredDust`: 100 ou 130 na fusão, 100 ou 160 na transferência);
  fusão normal confere os núcleos das opções marcadas; fusão por convergência só oferece parceiro do
  mesmo espaço (`item.slot`) e tier, e o próprio item só com 2 unidades; conversão aceita o saldo exato.
- Preço: tabela indexada pelo tier cobrado (`tier + 1` na fusão e nas convergências, tier do doador na
  transferência normal), busca direta, sem depender da ordem do `pairs`.
- Histórico: o servidor conta as páginas a partir de 0 e manda o total como última página; a tela mostra
  a partir de 1 e pede `página - 2` (anterior) ou `página` (seguinte).
- Fechar pelo botão ou Esc limpa as listas de itens (o servidor só as manda quando a forja é usada);
  o botão da barra abre só com Conversion e History úteis. O pacote 0x89 fecha a janela.

### Janelas da Store

- Nenhuma janela da Store fica por cima dela: abrir por `openOverStore`, que esconde a Store e a
  traz de volta quando a última janela é destruída. Mensagens usam `showStoreMessage`.
- Busca sem resultado: título "Information", "There are no search results for 'x'." em negrito.
- O número da oferta é quantidade, menos em exercise weapons, kegs, casks e gold converters, que são
  cargas (`isChargeOffer`, pelo nome do produto): como no print, não aparecem na lista nem no botão
  (só "Buy"); a descrição já informa "usable N times".
- Hireling Apprentice: botões masculino/feminino sobre a figura (`createGenderButtons`); o sexo
  escolhido vai na compra. Produto configurável usa o botão "Configure".
- Trajes de hireling: botões de sexo e "Try On" (janela `tryhireling.lua`/`.otui`, só prévia). "Only
  mine" fica desativado: o servidor não informa os trajes que o jogador tem.
- Hireling Sex Change compra direto (o servidor pergunta qual hireling depois); Hireling Name Change
  é enviado como troca de nome (tipo 1), não como hireling novo (tipo 3).
- Try On: só Banker, Trader, Cook, Steward e Servant têm cores (`colors = true`); nos outros as abas e
  a grade ficam sob o quadriculado (`ditherpattern`), e "Copy (colours)" e "Paste" desativados.
- Hireling Apprentice abre "Customise Hireling" (nome e sexo, "Buy Now" com 3+ letras); a janela de
  nome fica só para renomear (personagem ou hireling).
- Botão de compra desativado: tooltip vermelho "The product is not available for this character:" com um
  "•" por motivo (do servidor, mais falta de coins), quebrado em 450px, e o aviso vermelho na descrição.
- Depois de uma compra a Store pede de novo a página atual (categoria, busca ou Home) e mantém o
  produto selecionado (`reloadCurrentPage`); não vai mais para Boosts.
- Coins: o primeiro número do rodapé é o total. Oferta "Transferable" (1) paga com o total; "Coin" (0) só
  com as não transferíveis; casks só com transferíveis (`canAfford(offer, product)`).
- Atalho de outra janela para a Store: `modules.game_store.openShortcut(pedido)`, com os ids de
  `StoreConst` iguais aos `SubActions` do servidor.
- Try On (trajes, outfits e mounts) é uma janela só: `createTryWindow` em `tryhireling.lua`; a lista traz
  os produtos do mesmo tipo que estão na categoria.
- Banners da Home: giram a cada `bannerDelay` segundos (só com a Home na tela; seta reinicia a contagem)
  e abrem `offerId` quando o servidor manda um número diferente de 0.
- History é um painel dentro da própria Store, não uma janela.
- History pede 26 linhas por página (`HISTORY_PAGE_SIZE`); pedir 0 faz o servidor responder que não
  há registros. Prev/Next só aparecem quando existe a página. A 4ª coluna tem o botão Details nas
  linhas que o servidor marca (vendas de coins no Market); ver a skill de servidor-cliente.

### Prey, Charms, Bosstiary e Bestiary

- Prey: a opção de reroll automático ou lock só é marcada quando o servidor devolve o slot; custos em
  wildcards vêm do servidor (`onPreyRerollPrice`); recusa chega em `onServerError` código 20.
- Charms: a lista segue o que o servidor aceita (um charm por tipo; maior só em bestiary completo); sem
  slot livre a escolha fica desativada (255 = sem limite).
- Bosstiary: tipo, nível e busca são combinados (`applyBosstiaryFilters`), faixas sem sobreposição.
- Bestiary: uma busca sempre volta sem nome, mesmo vazia.

## Checklist / fluxo de trabalho

1. Confirmar no servidor se o dado chega (ler o pacote no Canary). Se chega, o problema é filtro
   do cliente.
2. Escrever a regra de cada filtro em uma função (`matches`, `sortedProducts`) e testar cada
   combinação de filtros.
3. Ao trocar de filtro, limpar seleção e detalhes que não valem mais.
4. Garantir que menus/abas acompanham o conteúdo recebido, não só o clique.
5. Testar botões em todos os estados (sem dados, dados parciais, completos).
6. Testar ida e volta (ex.: cidade -> Own Houses; History -> lista; busca -> categoria).

## Exemplos já resolvidos

- **Warriors' Guildhall** (client id 10801) do personagem não aparecia em "Own Houses": o servidor
  enviava, o cliente escondia pelo radio "Houses and Flats". Teste: Own Houses = 1 casa; Thais +
  Houses = 0; Thais + Guildhalls = 1; volta a Own Houses = 1.
- **Clique na Home da Store**: abria a categoria certa mas o menu ficava em "Home"; agora mostra,
  por exemplo, "Consumables > Kegs" com o grupo aberto.
- **Busca "days"**: mostra os quatro Premium Time e a aba "Search Results".
- **Ordenação alfabética** testada: "180 days | 30 days | 360 days | 90 days".
- **Forge Conversion**: com saldo os custos ficam cinza, sem saldo vermelhos, e voltam a cinza.
