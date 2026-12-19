---
tipo: analise
status: em-andamento
area: locker
versao: "15.40"
---

# Locker (DB) e Search Locker: análise e plano

Análise de 2026-12-15, por leitura (QML, decompilado, pacotes, fonte do cliente e do Canary) e por uma varredura do mapa
`otservbr.otbm`. No mesmo dia foi **corrigido tudo** (falta decidir o número de caixas, 20 ou 17); ver [seção 6](#6-etapas).
Testado offline (suíte `locker` e testes de unidade do Canary); S3 e S4 só compilados; **falta testar em jogo**. As seções 4 e 5 descrevem como estava antes.

Moldura, alturas, botões e paginação são os de todo container: ver [containers](../containers/analise.md).

## 1. Fontes
| Fonte | Versão | O que deu |
|---|---|---|
| `recursos-exe-1540/qml/container.qml`, `DepotSearchWidget.qml`, `MarketCategorySelection.qml`, `TibiaStyle.qml` | 15.40 | janela, lupa, tela de busca, medidas |
| `client.en.qm` | 15.40 | textos e tooltips |
| `pacotes 1540/*/containers_inventario` e decompilado (`140687b20`, `140687b70`, `140687890`) | 15.40 | bytes |
| Manual do tibia.com (Game Guides, World, Depots) | página sem data | conteúdo do locker, limites, uso |
| TibiaQA 30470 (pergunta de 2022) | Summer Update 2022 | filtro de NPC e "Show Locker only"; resposta de usuário, só apoio |
| Canary local (`canary-main`, igual ao fork nos trechos citados) | fonte local | quem liga a lupa, busca, retirada |
| `data-otservbr-global/world/otservbr.otbm` | mapa local | 572 lockers e os pisos em volta |

As páginas da Fandom (Locker, Depot, Depot Chest, Supply Stash, Inbox) não abriram (HTTP 402); não foram lidas.

## 2. Como funciona no oficial

**Conteúdo** (manual): três caixas e o Market. Na ordem da janela: Depot Chest, Stash, Inbox, Market.

| Slot | O que é | Regras |
|---|---|---|
| Depot Chest | caixas do depot | o mesmo em qualquer cidade; 17 caixas no manual; Free 2.000 objetos |
| Stash | itens negociáveis no Market | não aceita item da Store, usado em parte (anel sem o tempo cheio) nem alterado (imbuement) |
| Inbox | cartas e parcels, itens de casa perdida, compras do Market | só sai item, não entra |
| Market | abre o Market | |

- Limite Premium: 15.000. O manual dá esse número ao depot e diz que o Stash não tem limite; o texto do cliente 15.40
  (`lenshelp_depotbox_text`) diz que os 15.000 somam depot e Stash. **As duas fontes oficiais divergem.**
- Quando carrega: "Whenever you enter the field **in front of** a depot locker" (`lenshelp_depotbox_text`). Vale a posição; o texto
  não fala em tipo de piso.
- **Lupa**: `TibiaButton` "verydarkgrey" 12x12 com `icon-search-tiny`, `visible: searchButtonVisible`, tooltip "Search for items stored
  in your depot, stash and your inbox". No 0x6E vem um bool para isso. O manual diz que a lupa fica em cima do locker aberto.
- O Locker não tem "subir" nem menu de ordenação, como no seu print.

**Search Locker** (`DepotSearchWidget.qml`)
- Conteúdo inicial 350, máximo 392. Com cabeçalho 15 e borda 4: abre com **369** e vai até **411**. Encolhe até a lista ter 40 px
  (302 na nossa montagem).
- Busca: categorias (60 px), filtro de NPC, Level/Voc./1H/2H, classe (77) e tier (79), "Show Locker only", lista (36 px por linha),
  item escolhido, campo de busca (29 caracteres), recarregar e mostrar resultado.
- Categoria e texto **se excluem**: escolher categoria limpa o texto; digitar limpa a categoria.
- 1H e 2H só ligam com categoria de arma ou com texto digitado. `isHandWeaponCategory` (`0x1401670d0`): toda categoria de arma, menos
  munição; "All" não conta.
- Mudar categoria, texto ou filtro tira o item escolhido. O botão de resultado liga com qualquer item escolhido, mesmo com 0 no locker.
- Teclado no campo: setas mudam o item, Enter mostra o resultado (se houver item escolhido), Esc devolve o foco, Tab fica no campo.
- Resultado: nome, abas Depot, Stash e Inbox (desligadas quando vazias), contagens, itens com passo de 37 px. Abre na primeira aba com
  itens, nessa ordem. Voltar é o botão "subir" da moldura.
- Stash: botão "Retrieve Items" (86) ao lado do item. Depot e Inbox: "Retrieve displayed Items" (128), centrado embaixo.
- **Container não pode ser retirado por esse botão**: `isAppearanceAllowedToRetrieve` desliga o botão, com o tooltip
  "Containers cannot be retrieved".
- O item do resultado pode ser olhado, usado e arrastado para fora; nada entra (contorno vermelho). Menu: "Open item's container".
- Com muitos itens iguais, só os primeiros aparecem (a quantidade na lista é um u8).

## 3. Protocolo
Os layouts do nosso cliente batem com os oficiais, salvo as notas. `tier` só existe para item com classificação.

| Pacote | Sentido | Campos | Nota |
|---|---|---|---|
| 0x6E CONTAINER | S→C | u8 cid, item, string nome, u8 capacidade, bool tem pai, **bool lupa**, bool desbloqueado, bool páginas, u16 tamanho, u16 índice, u8 n, itens... | resto em [containers](../containers/analise.md) |
| 0x2A SPECIALCONTAINERSAVAILABLE | S→C | bool Stash, bool Market | **não fala da busca** |
| 0x92 / 0x93 | C→S | só opcode | abrir / fechar a busca |
| 0x94 DEPOTSEARCHRESULT | S→C | u16 n, n x (u16 id, [u8 tier], u16 quantidade) | acima de 65.535 o Canary manda 65.535 |
| 0x94 DEPOTSEARCHTYPE | C→S | u16 id, [u8 tier] | pede o detalhe |
| 0x99 DEPOTSEARCHDETAILLIST | S→C | u16 id, [u8 tier], u32 depot, u8 n, itens, u32 inbox, u8 n, itens, **u8 n, n x (u16 id, u32 quantidade)** stash | o Canary só manda 0 ou 1 entrada do stash |
| 0x9A CLOSEDEPOTSEARCH | S→C | só opcode | |
| 0x29 DEPOTSEARCHRETRIEVE | C→S | u16 id, [u8 tier], u8 origem | 1 depot, 0 inbox: `ASSUMED(15.40)`, é o que o Canary lê |
| 0x95 OPENPARENTCONTAINER | C→S | posição (5 bytes) | a função grava um só objeto, pelo mesmo conversor da posição do 0x28 |
| 0x28 / 0x29 | C→S / S→C | Stash | ver [stash](../stash/implementacao.md) |

Posição de item do resultado: x `0xFFFF`, y `0x20` (depot) ou `0x21` (inbox), z = índice.

## 4. Por que a lupa às vezes não aparece
O cliente só mostra o que o servidor manda (`containers.lua`, `setupDepotSearchButton`). O Canary manda 1 quando
`isDepotSearchAvailable()` **e** o container é do depot (`protocolgame.cpp`, `sendContainer`). Esse "disponível" só é ligado pelo
`onStepIn` de `data/scripts/movements/special_tiles.lua`, que olha o **id do piso** e não se há locker ao lado.

| # | Caso | Efeito | Medida no mapa |
|---|---|---|---|
| L1 | O piso em frente é o `31501`, fora da lista do script | a lupa **nunca** aparece ali; "Stow" também não | 22 de 572 lockers, 22 pisos |
| L2 | O piso já está afundado (`10146`): o script não faz nada se o id não for o "de cima" | a lupa falha para o **primeiro** jogador a pisar após ligar o servidor; ao sair, o piso volta e passa a funcionar | 21 pisos em área protegida, entre eles os 4 do grupo em 32352–32354, 32226/32230, 7 |
| L3 | Um GM em ghost sai do piso: `onStepOut` retorna sem levantar o piso | igual ao L2, para o próximo jogador | qualquer depot |
| L4 | Locker aberto de um sqm ao lado que não é o piso (na diagonal, por exemplo) | abre, porque o servidor só exige 1 sqm de distância, mas sem lupa | qualquer depot |
| L5 | Abrir no piso e andar para um sqm vizinho comum | a janela fica aberta com a lupa, mas o 0x92 é ignorado em silêncio | qualquer depot |
| L6 | Hireling: `setSpecialContainersAvailable(true)` manda só o primeiro valor | desliga a busca e o Market; "Stow" fica ligado até sair de um piso | `hireling.lua`, 2 pontos |

L1 (10 lockers no grupo 33793–33801, 32751–32757; 6 no grupo 33773–33780, 32837–32844; e 33816,32798,7; 32390 e 32392,32486,7;
33019,32914/32916,3; 33026,32914,3). Outros 19 lockers têm o piso certo, mas fora de área protegida, e o script os pula; quase todos são
do subsolo e parecem cenário (não conferido um a um).

Os casos L1 a L4 explicam o "às vezes". Qual deles você viu depende do local; anotar a posição no [roteiro](roteiro-teste.md).

## 5. Diferenças e erros (nosso x oficial)

### Servidor
| # | Gravidade | Achado |
|---|---|---|
| S1 | **crítica**, corrigido | `Player::retrieveAllItemsFromDepotSearch` não move os itens: cria novos só com id e tier (`addItemBatch`) e apaga os originais. Retirar uma **mochila** entrega uma vazia e **apaga o conteúdo**. Também se perdem cargas, duração, imbuements e texto. Nada barra containers |
| S2 | alta, corrigido | L1 a L6 (seção 4) |
| S3 | média, corrigido | depois de usar um item do resultado, `playerUseItem` e `playerUseItemEx` repedem o detalhe passando `stackPos` no lugar do **tier**: item com tier mostra outro resultado |
| S4 | média, corrigido | quantidade do 0x94 dá a volta acima de 65.535; limitar em 65.535 |
| S5 | baixa, corrigido | `getDepotUsage` chama `getDepotChest` para cada caixa, o que grava `lastDepotId` com a última (20); fica errado até abrir um locker |
| S6 | média, limite corrigido | depot fixo em 2.000 para todos (`premiumDepotLimit` não era usado); oficial 15.000 no Premium. O total só era contado ao criar o locker, então o que se guardava depois não contava até relogar; e cada caixa parava em 5.000 (`maxItem`). 20 caixas no `config.lua`, 17 no manual |

### Cliente
| # | Gravidade | Achado |
|---|---|---|
| C1 | **crítica**, corrigido | "Retrieve Items" fica ligado para container (no oficial, desligado e com tooltip). É o que dispara o S1 |
| C2 | média, corrigido | categoria e texto se somam; no oficial um limpa o outro |
| C3 | média, corrigido | Enter só devolve o teclado; no oficial mostra o resultado. Setas não mudam o item; sem limite de 29 caracteres |
| C4 | média, corrigido | a janela abre com 411 e cresce até 822; oficial 369 a 411 |
| C5 | baixa, corrigido | 1H/2H ligam também em "All" (no `client.exe`, não) |
| C6 | baixa, corrigido | faltam tooltips: filtros, abas, contagens, limpar busca, "subir" |
| C7 | baixa, corrigido | textos: "Reset filters and refresh" (oficial "Refresh your search result."), "Show search result" (com ponto), "Open Container" (oficial "Open item's container") |
| C8 | baixa, corrigido | recarregar zera os filtros; pelo tooltip oficial, só atualiza |
| C9 | baixa, corrigido | itens do resultado com passo 36 (oficial 37); item zerado com opacidade 0,6 (0,5); linha escolhida `#5c5c5c` (`#585858`) |
| C10 | baixa, corrigido | "voltar" usa a folha antiga `miniwindow_buttons`; o oficial usa o `container-level-up` |
| C11 | baixa, corrigido | 0x99: ler todas as entradas do stash, para não desalinhar o pacote |
| C12 | baixa, corrigido | 0x2A: o bool do Market é descartado; não há "Show in Market" no menu do item (`context_trade_via_market`) |

Mantido a seu pedido, embora diferente: "Retrieve Items" centrado acima da lista e o fundo escuro do resultado.

Já está igual: ordem e largura dos botões, ícone e tooltip da lupa, sem "subir" e sem menu no Locker, cor do título, alturas, abas
desligadas quando vazias, ordem da aba inicial, contorno vermelho ao arrastar para o resultado.

## 6. Etapas
- [x] 1. **Perda de itens** (S1, C1): o servidor recusa container e move o item real (`Player::moveItemsToInventory`). Os itens vão
  para os containers do player, completando pilhas primeiro; o corpo só recebe quando não há nenhum container, para um anel não ser
  equipado e começar a gastar. O que não cabe fica no depot. O cliente desliga o botão, com o tooltip oficial
- [x] 2. **Lupa** (S2): `Player::canUseDepotMenus` decide pela posição (locker a 1 sqm **e** área protegida) ao andar e ao logar. O
  script do piso e o hireling não conseguem mais desligá-la ao lado do locker; `onStepOut` também levanta o piso para GM em ghost.
  A área protegida foi mantida como regra, para não liberar Stow do lado de fora da parede do depot: os 19 lockers fora dela seguem sem lupa
- [x] 3. Servidor: S3 (`getDepotSearchTier`), S4 e S5 (`getDepotChest` do Lua não troca mais o locker aberto)
- [x] 4. Busca: C2, C3, C4, C5, C8
- [x] 5. Textos, tooltips e medidas: C6, C7, C9, C10
- [x] 6. Pacotes: C11, C12 (`LocalPlayer:isMarketAvailable`). "Show in Market" vem depois de "Trade with ...", para item que o Market
  lista: lugar e condição são `ASSUMED(15.40)`. O Market abre no item quando o 0xF6 chega, sem depender de tempo fixo
- [ ] 7. Suíte offline feita (15 testes); falta o [roteiro em jogo](roteiro-teste.md)
- [x] 8. Limites (S6): 2.000 Free e 15.000 Premium (`freeDepotLimit`, `premiumDepotLimit`), somando todas as caixas, sem Stash nem Inbox,
  como no manual. Cada pilha ou objeto conta 1, também dentro de bolsas. Com o depot cheio, ou acima do limite depois do fim do Premium, ainda
  se arruma e se retira. A mensagem ao pisar em frente ao locker mostra o limite do player

Pedem o `canary.exe` e o `otclient.exe` de 2026-12-15 ou mais novos (instalados nesse dia; anteriores em `backup-exe/2026-12-15-locker*`).

Testes: `tools/run_lua_tests.ps1 -Suite locker` (cliente) e `tests/unit/players/player_depot_retrieve_test.cpp` (Canary, 8 casos).
Originais do servidor: `D:\OT SERVER\backup\locker-retirada-e-lupa-2026-12-15` , `locker-etapa2-2026-12-15` e `locker-limites-2026-12-15`.

### Fase 4 da auditoria (2026-12-18)
- Cores do Search Locker pelos tokens: categorias alternadas pela posição (`$tableview-item-background`/`-alternate-background`),
  escolhida `$tableview-selection` com texto `$text-textfield-selected`; nome sem estoque desativado (Disabled `#707070`);
  1H/2H no texto de botão (`$font-small-dialog`/`$font-small-disabled`); borda ativa `$color-white4`. Nenhuma cor nova.
- "Retrieve Items" do Stash e do Search Locker usa a janela única de quantidade no modo `retrieve` (texto
  `selectamount_set_desired_number`), com Shift ×10, Ctrl ×100 e dígitos em 500 ms (SelectObjectAmountDialog.qml).
- Stash: "Weapons: Axes" e destaque do maior valor em `PositiveTooltip` (`#3C9921`, StashDialog.qml); antes `#0f8c0f`.
- Suíte offline `fase4_interface_inventario_depot` (rodada em 2026-12-18: 33 casos, sem falha; a suíte `locker` também passou com as categorias por `setChecked`). Nada em jogo.

## 7. Pontos em aberto
- Se o oficial deixa abrir o locker na diagonal e o que mostra nesse caso (manual: "in front of any free locker").
- Se a lupa aparece também numa mochila dentro do depot (o Canary manda 1) e no Depot Chest aberto.
- Se as contagens das abas são pilhas ou unidades. O tooltip aceita as duas leituras ("either %1 times or there are %1 stacks"); o nosso
  conta os itens da lista (até 255) e ignora o u32, que o Canary envia em unidades.
- Valores de origem do 0x29 (C→S).
- Textos exatos da mensagem ao pisar em frente ao locker: a nossa veio de um pedido anterior
  ([stash](../stash/implementacao.md)), sem fonte oficial nesta análise.
