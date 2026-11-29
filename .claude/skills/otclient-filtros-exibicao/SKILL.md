---
name: otclient-filtros-exibicao
description: Regras de filtros, ordenação, menus e estados de botões já definidas no OTClient: Cyclopedia Houses (Own Houses mostra casas e guildhalls juntas), Store (menu segue a categoria, Search Results, ordenações, selos, Buy/Gift), cores de custo da Forge. Use quando uma lista mostra itens a mais ou a menos, ou um menu, filtro ou botão não acompanha a tela.
---

> Cópia de `docs/skills/otclient-filtros-exibicao.md`. Ao alterar uma, altere a outra.

# Skill: lógica de filtros, ordenação e estado de exibição

## Objetivo e escopo

Usar quando uma lista mostra itens a mais ou a menos, quando um filtro, ordenação ou seleção não
acompanha o que está na tela, ou quando botões precisam ligar/desligar conforme dados. Cobre a aba
Houses da Cyclopedia, a Store (menu, busca, ordenação, Home) e estados de botões.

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

## Checklist / fluxo de trabalho

1. Confirmar no servidor se o dado chega (ler o pacote no Canary). Se chega, o problema é filtro
   do cliente.
2. Escrever a regra de cada filtro em uma função (`matches`, `sortedProducts`) e testar cada
   combinação de filtros.
3. Ao trocar de filtro, limpar seleção e detalhes que não valem mais.
4. Garantir que menus/abas acompanham o conteúdo recebido, não só o clique.
5. Testar botões em todos os estados (sem dados, dados parciais, completos).
6. Testar ida e volta (ex.: cidade -> Own Houses; History -> lista; busca -> categoria).

## Exemplos práticos desta conversa

- **Warriors' Guildhall** (client id 10801) do personagem não aparecia em "Own Houses": o servidor
  enviava, o cliente escondia pelo radio "Houses and Flats". Teste: Own Houses = 1 casa; Thais +
  Houses = 0; Thais + Guildhalls = 1; volta a Own Houses = 1.
- **Clique na Home da Store**: abria a categoria certa mas o menu ficava em "Home"; agora mostra,
  por exemplo, "Consumables > Kegs" com o grupo aberto.
- **Busca "days"**: mostra os quatro Premium Time e a aba "Search Results".
- **Ordenação alfabética** testada: "180 days | 30 days | 360 days | 90 days".
- **Forge Conversion**: com saldo os custos ficam cinza, sem saldo vermelhos, e voltam a cinza.
