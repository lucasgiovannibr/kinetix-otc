---
tipo: roteiro-teste
status: vivo
area: store
versao: "15.40"
---

# Roteiro de teste em jogo: Cosmetic Tokens na Store

Criado em 2026-12-03. Antes disso, tudo foi testado só offline (cliente com dados simulados) e por leitura de
código. Este roteiro cobre o que só o servidor real prova. Regras e fontes: `docs/funcionalidades/cosmetic-tokens/implementacao.md`
(seção "Cosmetic Tokens na Store").

## O que muda neste teste

- Servidor (Lua, vale ao reiniciar): `HistoryCoinType` passou de 2 para 3 em
  `data/libs/gamestore/constants.lua` (original em `D:\OT SERVER\backup\cosmetic-history-cointype-2026-12-03\`).
- Cliente (Lua e OTUI, vale ao reiniciar o cliente): saldo de tokens sempre visível a partir da 15.40, ao lado do
  History; produto configurável sem botão de token.
- O `otclient.exe` não precisou ser recompilado (só comentários mudaram no C++).

## Preparação

1. Feche o cliente e o servidor. Suba o MySQL, o site (`http://127.0.0.1:8000`) e o `canary.exe`.
2. Opcional, linhas antigas do History (compras com token gravadas com 2): rodar no banco
   `UPDATE store_history SET coin_type = 3 WHERE coin_type = 2;`
3. Entre com 1540 num personagem **god** (para usar `/setkv`) e, se possível, num segundo personagem da mesma
   conta sem tokens.
4. Dar saldo: `/setkv daily-reward.cosmetic-tokens,1000` e conferir com `/getkv daily-reward.cosmetic-tokens`.
   O saldo chega ao cliente quando a Store abre (o servidor reenvia ao abrir).

## Casos

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 1 | Abrir a Store na Home | Caixa de tokens com 1,000 a 6 px à esquerda do History, desde a Home | |
| 2 | Categorias Mounts, Outfits, Decorations, Furniture, Beds, Hireling Dresses | Cada produto: Buy (coins), "or", Buy (tokens) com o mesmo preço; produto em várias quantidades: só a menor tem o painel de tokens | |
| 3 | Premium Time, Boosts, Consumables, Bundles | Nenhum painel de tokens | |
| 4 | Comprar um móvel de 50 tokens (confirmação ligada) | Confirmação com "Price: 50 Cosmetic Tokens"; depois o aviso de compra; saldo cai para 950; coins não mudam; item na Store Inbox | |
| 5 | History depois da compra | Linha -50 com o ícone do token (coin_type 3) | |
| 6 | `/setkv daily-reward.cosmetic-tokens,10` e reabrir a Store; produto de 750 | Buy de tokens desativado, preço vermelho, tooltip "You do not have enough Cosmetic Tokens."; Buy de coins continua ativo | |
| 7 | Sem tokens misturados | Com 10 tokens e produto de 750 não existe como pagar 10 + 740 | |
| 8 | Compra normal com coins (produto qualquer) | Continua funcionando; History com ícone de coin | |
| 9 | Segundo personagem da conta | Saldo de tokens próprio (0), sem tokens do primeiro | |
| 10 | Daily Reward: pegar o dia 1 (2 Free / 4 Premium) com a Store aberta | Saldo sobe na hora, sem reabrir | |
| 11 | Outfit e Mount comprados com tokens | Aparecem no Outfit/Mount do personagem | |
| 12 | Hireling Dress com tokens | Entrega o traje; sem pedido de nome | |

## O que anotar e me enviar

- Casos que falharam e o que apareceu na tela.
- Linhas novas de erro: `otclient.log` em `%APPDATA%\otcr\otclient\otclient\` e o console do servidor.
- Para o item 4: o valor exato de `store_history.coin_type` da linha nova
  (`SELECT coin_type, coin_amount, description FROM store_history ORDER BY id DESC LIMIT 3;`).

## Ainda sem como provar neste teste

- O que o pacote do cliente oficial faz (só o OTClient fala com o nosso servidor).
- Se o History oficial mostra a linha de token e com qual texto.
- Se só a menor quantidade aceita tokens no oficial.
