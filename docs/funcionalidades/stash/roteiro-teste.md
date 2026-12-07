---
tipo: roteiro-teste
status: vivo
area: stash
versao: "15.40"
---

# Roteiro de teste em jogo do Stash

Roteiro para conferir o Stash com o Canary real (protocolo 15.40). Até 02/12/2026 o Stash só foi testado offline (pacotes simulados e capturas); nada abaixo foi executado em jogo.

Referências: formatos dos pacotes 0x28 e 0x29 em `docs/referencia/protocolo-rede.md`; módulo e filtros em `docs/referencia/catalogo-modulos.md`; regras do servidor lidas em `canary-main/src/items/item.cpp` (`isItemStorable`) e `game/game.cpp` (`loadItemsPrice`).

## Regras do servidor que o teste precisa respeitar

- O menu de Stow só aparece quando o servidor liga o 0x2A (`player:setSpecialContainersAvailable`): o Canary liga em `data/scripts/movements/special_tiles.lua` ao pisar num tile com depot e desliga ao sair. Fora da área do depot (ou do hireling) não há "Stow" e o 0x28 é recusado ("You can't use stash right now.").
- O 0x28 tem limite de uso a cada 500 ms (`isUIExhausted`): cliques rápidos recebem "You need to wait to do this again."
- Retirar exige pelo menos 1 oz livre (`getFreeCapacity() < 100`) e leva só o que o peso permite.

- Só entra no Stash o que `Item::isItemStorable` aceita: não é item de Store, sem dono, não decai, e é stowable (tem Market, sem tier, `wareId > 0`, `wareId == id`, não é container) ou é container com conteúdo. O `ITEM_GOLD_POUCH` é exceção.
- `stashMoving = false` no `config.lua`: não guarda container dentro do Stash.
- `stashCountByEachTime` não está no `config.lua`: vale o padrão 100000 por retirada.
- O preço do pacote 0xCD é a média do histórico de compras do Market, ou a maior oferta de compra ativa se for maior; recalculado a cada `marketRefreshPricesInterval` (30 min). Sem histórico nem ofertas o pacote vai vazio e Market Value fica 0.

## Defeito achado em 03/12/2026: fragments não saíam do Stash ("There is not enough room.")

- Causa (servidor): `Player::addItemFromStash` calculava `availableCapacity / itemWeight`. O peso vem só do `items.xml`, e os Lesser/Greater Fragment (46625, 46626) não estão lá: peso 0, divisão por zero, `static_cast<uint32_t>(inf)` virava 0 e a retirada era recusada com `RETURNVALUE_NOTENOUGHROOM`. Vale para qualquer item guardável sem peso no `items.xml`.
- Correção no `player.cpp` do Canary (peso 0 = sem limite por peso; resultado limitado a `UINT32_MAX`). Original em `D:\OT SERVER\backup\stash-peso-zero-2026-12-03\player.cpp`. Só sintaxe conferida: precisa compilar (`D:\canary-build-compilar.cmd`) e testar em jogo (retirar 1 e 55 Lesser Fragment, 91 Greater Fragment).
- Bytes conferidos com `0x28_STASHACTION` e `0x29_STASH` do 15.40: cliente e Canary batem (retirada = u8 ação 3, u16 id, u32 quantidade, u8 stackpos). O cliente não tinha defeito aqui.

### Auditoria de 03/12/2026 (leitura do código, nada testado em jogo)

- Bytes: 0x28 (ações 0 a 3) e 0x29 conferem com os pacotes oficiais 15.40; 0xCD confere (id u16, tier u8 só quando o item tem classificação, preço u64).
- Stow: o servidor exige premium, item guardável, distância 1 do item e não aceita item de Store. A quantidade da ação 0 é 1 byte, então empilhar mais de 255 de uma vez no menu guarda no máximo 255 (igual ao oficial; use "Stow all items of this type" para o resto).
- Retirada: depois de uma retirada o Canary manda o 0x29 duas vezes (`addItemFromStash` e `playerStashWithdraw`); o cliente só atualiza a lista, sem efeito visível.
- Limite do Canary: `processStashItem` recebe a quantidade em `uint16_t`; só truncaria se um único item passasse de 65535, o que não acontece (pilhas têm no máximo 100). Sem ação.
- Pendente de teste em jogo: todo o roteiro abaixo. Itens guardáveis sem peso no `items.xml` ficavam sem retirada; depois da correção qualquer um sai sem limite de peso.

## Preparação

1. Servidor Canary local aberto e `otclient.exe` com o byte de quantidade do Stow corrigido (ver `docs/skills/otclient-canary-local.md`).
2. Entrar com o protocolo 1540 em conta premium (sem premium o Stash não abre).
3. Deixar ofertas de compra no Market para uns 5 itens, para o Market Value não ficar em 0.
4. Ter no inventário: itens empilháveis (uma pilha acima de 255), itens com preço de NPC alto e baixo, um ingrediente de imbuement (Astral), um item de Delivery, um item sem Market, um item com tier, um item de Store e um container com itens dentro.
5. Deixar a janela do servidor visível para ler o log nas falhas.

## Bloco 1 - Abrir e guardar (Stow)

| # | Ação | Esperado |
|---|---|---|
| 1 | Abrir o Locker pelo item 28750 | Janela do Stash abre |
| 2 | Guardar um empilhável (clique direito) | Entra e a janela atualiza |
| 3 | Guardar uma pilha acima de 255 | Entra a pilha inteira, sem cortar (teste do byte de quantidade do 0x28) |
| 4 | Guardar um container com itens | Os itens dele entram (`stashMoving = false`) |
| 5 | Guardar item sem Market e item com tier | Servidor recusa com mensagem, nada some |
| 6 | Guardar item de Store | Recusado |
| 6a | Clique direito num item (não container) > "Stow all items of this type" | Entram todos os itens daquele tipo da backpack e do locker (ação 2) |
| 6b | Clique direito num container > "Stow container's content" | Entra o que é guardável dentro dele; o container fica |
| 6c | Arrastar um item para o ícone do Stash no Locker (slot 1) | Item entra no Stash (servidor: `isTryingToStow`) |
| 6d | Guardar mais de 10 000 de uma vez (limite oficial; no Canary vale `stashCountByEachTime`) | Entra só até o limite, com mensagem se houver |

## Bloco 2 - Retirar (Withdraw)

| # | Ação | Esperado |
|---|---|---|
| 7 | Retirar quantidade pequena | Chega na mochila; Stash desconta certo |
| 8 | Retirar a pilha toda | Item some da lista; janela não trava |
| 9 | Retirar com a mochila cheia | Mensagem de falta de espaço, nada se perde |
| 10 | Retirar com a capacidade quase cheia: (a) com menos de 1 oz livre; (b) uma quantidade que pesa mais que o livre | (a) o servidor recusa com a mensagem de capacidade (`getFreeCapacity() < 100`, unidade de 1/100 oz); (b) traz só o que cabe no peso, com a mensagem "Not enough capacity" se não couber nada; sem perda |
| 11 | Retirar acima de 100000 por vez | Limita ao máximo, sem erro |

## Bloco 3 - Filtros e ordenação

| # | Ação | Esperado |
|---|---|---|
| 12 | Busca por nome | Filtra enquanto digita |
| 13 | Categoria "Show Astral Sources" | Só ingredientes de imbuement |
| 14 | Categoria "Show Delivery Task Items" | Só itens de Delivery |
| 15 | "Hide Astral Sources" e "Hide Delivery Task Items" em cada filtro | Escondem esses grupos em qualquer filtro |
| 16 | Combo "Sell to" (trader) | Só itens que aquele NPC compra |
| 17 | Ordenações (NPC Value, Market Value, totais) | Ordem coerente com os valores |

Anotar todo item da lista Astral ou Delivery que apareça fora do grupo ou falte nele: as duas listas são suposição (`ASSUMED(15.40)`).

## Bloco 4 - Tooltip e bordas

| # | Ação | Esperado |
|---|---|---|
| 18 | Mouse sobre item com oferta no Market | Tooltip com NPC Value e Market Value |
| 19 | Item sem oferta | Market Value 0 |
| 20 | Cores das bordas por valor | Cinza (1-999), verde (1k), azul (10k), roxo (100k), amarelo (1M) |
| 21 | Cyclopedia > Items: mudar o valor próprio com o Stash aberto | Borda atualiza sozinha |
| 22 | Cyclopedia: trocar a fonte do valor (Market/NPC) | Bordas seguem a fonte |

Comparar o roxo com o jogo oficial (o cliente usa o fallback `#c07cff`).

## Bloco 5 - Persistência e idioma

23. Fechar e abrir o Stash: filtros, ordenação e checkboxes se mantêm.
24. Sair e entrar de novo: conteúdo e preços voltam.
25. Repetir os blocos 1 a 4 em português e conferir textos cortados.

## Ao reportar falhas

Informar o número do passo, um print da janela e o trecho dos logs do cliente (`otclient*.log`) e do servidor no momento do erro. Com isso dá para separar defeito do cliente, do servidor ou das listas supostas.
