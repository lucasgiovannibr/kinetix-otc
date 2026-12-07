---
tipo: funcionalidade
status: vivo
area: store
versao: "15.40"
---

# Cosmetic Tokens: notas de implementação

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Cosmetic Tokens na Store (2026-11-30)

- Servidor (Lua, vale ao reiniciar); originais em `D:/OT SERVER/backup/cosmetic-store-2026-11-30/`. Categorias com
  `cosmeticTokens = true` no catálogo: Mounts, Outfits, Decorations, Furniture, Beds e Hireling Dresses (a escolha
  de incluir as quatro últimas é nossa). 1 token = 1 coin; com várias quantidades, só a menor aceita tokens (como
  no print do oficial). Teste: `tests/lua/test_gamestore_cosmetic_tokens.lua`.
- Cliente testado offline (dados simulados) e, em 2026-12-03, **em jogo com o Canary real**: o usuário seguiu o roteiro `docs/funcionalidades/cosmetic-tokens/roteiro-teste.md` e relatou que funcionou (sem detalhe por caso; valor de `store_history.coin_type` da compra e logs não foram enviados).
- **Fonte oficial (notícia da Winter Update 2026, texto colado pelo usuário em 2026-12-03; tibia.com, TibiaWiki e
  Fandom bloqueiam leitura automática):** Cosmetic Tokens são moeda especial para itens cosméticos da Store
  ("such as outfits, mounts or house decorations", lista não exaustiva); 1 token vale 1 Tibia Coin; são
  **ligados ao personagem**. Daily Reward: dia 1 = 2 (Free) / 4 (Premium) e dia 5 = 3 / 6; o servidor já usa
  esses valores (`daily_reward.lua`). A notícia não diz nada sobre o pacote de compra, o History nem quais
  categorias exatas aceitam tokens: continuam suposição.
- **Categorias (confirmado em 2026-12-03):** o resumo do Community Manager Mirade (post 39616073, 29/10/2026,
  fórum oficial, thread 5002657, só a página 1 do PDF em `D:\OT SERVER\TibiaWiki`) lista mounts, outfits, house
  decorations, furniture, beds e hireling dresses, exatamente as seis do nosso catálogo; 1 token = 1 Tibia Coin;
  character-bound. O resumo do tópico cita respostas oficiais de 29/10 sobre "buying with Cosmetic Tokens" e
  "categories"; o usuário colou as respostas oficiais das páginas 2 a 7 (Mirade, 2026-12-03): **o pagamento é
  inteiro em tokens ou inteiro em Tibia Coins, sem misturar** (ex.: outfit de 750 coins com 200 tokens não
  pode pagar 200 tokens + 550 coins); sem tokens retroativos; a streak não zera com o update. Continua sem
  fonte: só a menor quantidade aceitar tokens, e como o History mostra a compra. O manual da Store não diz quais
  categorias aceitam tokens.
- **Protocolo 15.40 (2026-12-03):** o byte novo do `0xFC` de compra é o campo `buyWithCosmeticTokens` (nome
  achado em `client.exe` oficial; ordem u32 id, bool, u8 tipo confere com `protocolgamesend.cpp` e `parsers.lua`).
  Home: cliente e servidor usam o mesmo formato próprio (oferta única com o byte de tokens depois do estado, e
  os dois `u32` da promoção), então o OTClient 15.40 fica consistente; só o cliente oficial divergiria. O bool
  no fim de cada sub-oferta é, com alta probabilidade, "esta quantidade aceita tokens": o `TQmlStoreOffer` oficial
  (metadados do `client.exe`) tem as propriedades `quantities`, `cosmeticTokenQuantities`, `canBeBought` e
  `oneOrMoreQuantitiesDisabled`, ou seja, a decisão é por quantidade; o próprio byte não tem nome, e o
  consumidor do campo não foi seguido no Ghidra. A janela de confirmação oficial tem a propriedade
  `buyWithCosmeticTokens`, então a escolha de pagar com tokens também acontece na confirmação. O enum oficial de moeda da Store inclui
  `STORE_CURRENCY_COSMETIC_TOKENS`, o que sugere que o History oficial também carrega tokens. **Valores
  lidos da tabela `{ponteiro, tamanho, valor}` do `client.exe` (offset de arquivo 31992272, 24 bytes por
  entrada): TIBIA_COINS 0, TRUSTED_TIBIA_COINS 1, TOURNAMENT_COINS 2, COSMETIC_TOKENS 3.** Por isso o
  `coin_type` do token no History passou de 2 para 3 (cliente `COSMETIC_TOKEN_COIN_TYPE` e servidor
  `GameStore.CosmeticTokens.HistoryCoinType`, original em `D:\OT SERVER\backup\cosmetic-history-cointype-2026-12-03\`).
  Linhas antigas gravadas com 2 ficam com ícone de moeda comum; para corrigir (não rodei, banco não tocado):
  `UPDATE store_history SET coin_type = 3 WHERE coin_type = 2;`. Vale ao reiniciar o servidor.
- **Regra da menor quantidade (confirmada pelo usuário em 2026-12-03):** só a menor quantidade de cada produto aceita
  tokens; é o que o servidor faz (`gamestore.lua`).
- **Telas e estados (2026-12-03, teste offline com jogador e pacotes simulados, 1540):** o saldo de tokens fica
  sempre visível a 6 px à esquerda do History (a partir da 15.40, `initTokenBox`; antes só depois da lista de
  ofertas); preço em coins, "or" e preço em tokens, cada um com o seu botão Buy; o botão de tokens desativa e o
  preço fica vermelho quando o saldo não cobre; produto configurável (nome, sexo) não ganha botão de token;
  clique no botão de token chama `buyStoreOffer(id, 100)`; a linha do History com `coin_type` 3 usa o ícone do
  token. Falta testar em jogo (compra real, pacote `0xFC` com o byte, resposta do servidor).
- **History (2026-12-03):** o manual oficial descreve o History só como transações de Tibia Coins (verde soma,
  vermelho subtrai), também no site; não descreve linha de token. Mantemos a linha com o ícone do token
  (`coin_type` 2) como suposição nossa, sem o nome do personagem (o History é da conta, o saldo é do personagem).
- A compra entra no History da conta com o ícone do token. Não há confirmação de como o oficial registra.

