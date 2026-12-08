---
name: otclient-servidor-cliente
description: Integração entre o servidor Canary (D:\OT SERVER\meu-server\canary\canary-main, só leitura) e o OTClient 1540 (protocolo 15.40): caminho de um pacote do servidor até o evento Lua, Store (coinImagesURL, pedidos e respostas, busca), lista de casas da Cyclopedia, Highscores. Use quando uma tela depende de dados do servidor ou é preciso saber se o defeito é do cliente ou do servidor.
---

> Cópia de `docs/skills/otclient-servidor-cliente.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: integração entre o servidor Canary e o cliente

## Objetivo e escopo

Usar quando uma tela depende de dados do servidor (Store, Cyclopedia Houses, Highscores, Forge,
Bosstiary) ou quando é preciso descobrir se um defeito é do cliente ou do servidor. O servidor do
usuário é o Canary em `D:\OT SERVER\meu-server\canary\canary-main`, protocolo **15.40**: o cliente entra com
**1540** (o 1525 não entra mais). Antes de dar um defeito como do cliente ou do servidor, conferir os
pacotes com `docs/skills/otclient-verificacoes-obrigatorias.md`.

## Quando NÃO usar

- Para compilar ou trocar o `canary.exe`: `otclient-canary-local`.
- Para o visual da tela: `otclient-design-visual`.
- Para conferir bytes de um pacote com o oficial: `otclient-verificacoes-obrigatorias`.

## Regras e padrões consolidados

- Por padrão o servidor é **só lido**. Não alterar nada no Canary sem o usuário pedir; quando houver
  problema lá, descrever onde e deixar a decisão com o usuário.
- Quando ele pede a mudança: guardar os originais em `D:\OT SERVER\backup\<assunto>-<data>\`. O Canary
  é **compilado localmente** neste PC (script `D:\canary-build-compilar.cmd`, saída em
  `D:\canary-build\bin\canary.exe`; passo a passo em `docs/projeto/ambiente-local.md`). Não enviar ao fork nem usar
  o GitHub Actions para compilar, salvo pedido do usuário. Nunca enviar nada ao repositório oficial. Antes
  de trocar o `canary.exe`: servidor fechado, backup do atual em `backup-exe`, comparar a versão de protocolo
  e pedir confirmação. Ver `docs/skills/otclient-canary-local.md`.
- Para senhas ou contas de teste que o usuário passar em chat: não gravar em arquivo nem memória, não
  repetir.
- Caminho de leitura de um pacote: servidor (`src/server/network/protocol/protocolgame.cpp`,
  `data/libs/...`) -> cliente (`src/client/protocolgameparse.cpp`) -> conversão para Lua
  (`src/client/luavaluecasts_client.cpp`) -> evento Lua (`g_game.onParse...`).
- Pacotes que o motor lê e descarta podem ser lidos no Lua com `ProtocolGame.registerOpcode`
  (exemplo: lista de casas, opcode 199, e mensagem de leilão, opcode 195). Tabela completa de opcodes lidos
  em Lua e de extended opcodes: `docs/referencia/protocolo-rede.md`.
- `registerOpcode` toma o opcode do motor; retornar `false` sem ler devolve ao C++.
- Campo novo vindo do servidor: adicionar em `staticdata.h`, ler em `protocolgameparse.cpp` e
  expor em `luavaluecasts_client.cpp`.

### Store

- No login, o servidor manda `coinImagesURL` (config do Canary) e o tamanho do pacote de coins;
  o cliente recebe em `onStoreInit(url, coinsPacketSize)` e **sempre usa o último endereço**.
- Pedidos: `g_game.openStore`, `sendRequestStoreHome`, `requestStoreOffers(nome, "", 0, 1)`,
  `sendRequestStoreOfferById(id)`, `sendRequestStoreSearch(texto, 0, 1)`, `buyStoreOffer`,
  `transferCoins`, `requestTransactionHistory`.
- Respostas: `onParseStoreGetCategories`, `onParseStoreCreateHome`, `onParseStoreCreateProducts`
  (busca vem com `categoryName == "Search"`), `onParseStoreOfferDescriptions`,
  `onParseStoreGetCoin`, `onParseStoreGetHistory`, `onParseStoreGetPurchaseStatus`,
  `onParseStoreError`.
- Catálogo do Canary: `data/modules/scripts/gamestore/catalog/*.lua` (nomes de ícone como
  `Premium_Time_30.png`, `Category_PremiumTime.png`).
- Todo pedido de loja (opcode de ofertas) a partir da 12.00 termina em dois bytes (ordenação e tipo
  de serviço); o Canary os lê mesmo na Home, Premium Boost e Useful Things. Se faltarem, o console
  do servidor mostra "Not enough data to read a byte" (`addStoreRequestTail` em `protocolgamesend.cpp`).
- Details do History (venda de coins no Market): o servidor grava em `store_history` e
  `store_history_market` (`game.cpp`, `recordMarketCoinSale`; migration 60), marca a linha com
  `details = 1` e responde pelo extended opcode 225 (`store_history_details.lua`):
  `ok|time|coins|piecePrice|total|character|description`, `none|data` ou `wait`.
- Saldo de coins: a tela só muda quando o servidor envia o saldo; coins postas pelo site ou banco só
  aparecem ao reabrir a Store (a consulta periódica foi removida a pedido do usuário).
- `player:addTransferableCoins` não envia saldo: o item de coin (`actions/items/store_coins.lua`) chama
  `sendUpdatedStoreBalances` logo depois. O NPC de teste e as coins por tempo online fazem o mesmo.
- Store: os produtos vão na ordem do catálogo e a busca é por texto puro (antes: `pairs` e padrão Lua).
  Para checar Lua do servidor sem abrir o jogo: `otclient-build/vcpkg_installed/*/tools/luajit/luajit.exe`.
- Home: oferta bloqueada vem com `hasDisabledReason`; o cliente agora expõe `disabled`.

### Cyclopedia Houses

- Pedido de lista: tipo 0 com nome da cidade; vazio = casas do personagem.
- Servidor (`Game::playerCyclopediaHousesByTown`): com cidade, todas as casas da cidade; sem cidade,
  casas cujo dono é o personagem mais a casa em que ele é o maior lance.
- Lista enviada em `ProtocolGame::sendCyclopediaHouseList` com estados 0 disponível, 2 alugada,
  3 transferência, 4 mudança.

### Highscores

- `sendHighscoreInfo`: a página só é enviada quando a ação é 0. Só Vocation e Category vão para o
  servidor; os demais filtros são visuais.

### Limites conhecidos do Canary local

- `0xF2` (Report Name, Report Bot/Macro) está comentado em `protocolgame.cpp`: o envio é descartado sem
  mensagem.
- Só inspeciona o próprio personagem, pela Cyclopedia; `0xCE` é lido e descartado.
- Não implementa Friend List, Invitations, Search nem Display Badge da janela Social.
- Desconecta acima de 25 pacotes por segundo.

## Checklist / fluxo de trabalho

1. Reproduzir o problema com dados simulados no cliente (teste offline).
2. Ler o envio no Canary e a leitura no cliente, campo a campo, e comparar.
3. Se o dado chega e some, corrigir no cliente; se não chega, explicar ao usuário o ponto do servidor.
4. Ao adicionar campo no C++: `staticdata.h`, `protocolgameparse.cpp`, `luavaluecasts_client.cpp`,
   recompilar e testar.
5. Testar com o servidor real quando possível e dizer claramente quando o teste foi simulado.

## Exemplos já resolvidos

- **Guildhall em Own Houses**: confirmado no Canary que ela vinha na lista; o defeito era filtro no
  cliente.
- **Imagens da Store**: `config.lua` do Canary aponta `coinImagesURL = "http://127.0.0.1/images/store/"`;
  nada respondia na porta 80, por isso a loja mostrava "carregando" e depois "?".
- **Item bloqueado da Home**: o campo de motivo era lido mas não exposto; adicionado `disabled`.
- **Busca "days"**: servidor responde como categoria `Search`, cliente cria "Search Results".
- **Highscore**: o envio da página foi restrito à ação 0 em `protocolgamesend.cpp`.
