---
tipo: analise
status: em-andamento
area: daily-reward
versao: "15.40"
---

# Daily Reward: análise consolidada e roteiro de correção

Criado em 2026-12-05. Junta o que já foi feito, o que foi conferido de novo no `client.exe` oficial 15.40 e o que
ainda falta para o Daily Reward ficar igual ao oficial. A Fase 1 do roteiro (seção 3) foi feita no mesmo dia; as
seções 1 e 2 descrevem o estado **antes** dela, menos a tabela da seção 1, atualizada em 2026-12-18 (auditoria
10-20: `0xE4` lido no Lua, `0xE3` com leitor, `0xDE` em uso).

Fontes: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540\...\recompensa_diaria\`, Ghidra sem interface
(`ghidra-scripts\consultar.ps1`, saída em `dados-protocolo\decompilado\class_TDailyReward*.c` e
`class_TRewardWallDialogController.c`) e os textos de `1540\bin\client.en.qm`. Versão da fonte: 15.40. O sistema
existe desde a 11.x; os formatos anteriores à 15.40 não mudam.

## 1. Estado atual (o que já está certo)

| Pacote | Oficial 15.40 | Canary | Cliente | Situação |
|---|---|---|---|---|
| `0xD8`, `0xD9` (pedidos) | só o opcode | lê | envia | igual |
| `0xDA` (resgate) | `bool`, `u8 n {u16, u8}` | ignora o `bool`, decide pela posição | envia `0` no shrine, `1` no painel | igual (ver 2.2) |
| `0xE4` dias | `u8 n`; por dia 2 conjuntos: `u8 n {u8 tipo ...}`; tipos 1 a 4 | envia | lê no Lua: `game_rewardwall.lua` registra o opcode (`ProtocolGame.registerOpcode`, linha 861) e `onDailyRewardPacket` lê o pacote, com `readRewardDay` para cada dia; o leitor C++ antigo (`parseDailyReward`, formato anterior à 15.40) sai na Fase 5 da auditoria (10-4) | igual |
| `0xE4` final | `u8 n {u32}`, `u16` | 7 valores (1 a 7) e o streak (Fase 1, 2026-12-05) | lê no Lua a tabela do Reward Streak Bonus e o streak | igual (2.1) |
| `0xE2` | ver 2.3 | envia estados 1 e 2 | lê os dois casos que o Canary manda | funciona; leitor não é o oficial completo |
| `0xE3` | só o opcode | não envia | leitor C++ desde 2026-12-17 (auditoria 10-1; antes caía no `default` e pulava o resto da mensagem): `onCloseRewardWall` esconde a janela | igual (só offline: suíte `fase2_outfit_dialogos`) |
| `0xE5` | `u8 n {u32, u8, string, u16}` | envia | lê | igual |
| `0xDE` | `bool` | envia 0 (coletado) ou 1 | lê; `game_rewardwall.lua` (`onDailyRewardCollectionState`) destaca o botão | igual; o valor que significa "esperando" é `ASSUMED(15.40)` (2.5) |
| `0xA9` | `bool` | envia só o `bool` | lê só o `bool` | igual (ajustado em 2026-12-03, **jogo**) |

Regras no servidor já feitas: sete recompensas (tokens 2/4 e 3/6, wildcards 1/2, scroll, XP Boost 30 min
10/25% e 20/50%), resgate grátis só no shrine (2 sqm, 15 min), Instant Reward Access fora dele, jokers no login,
descanso pela conta (Premium tudo, Free HP e mana), chance de XP de proficiência em dobro pelo streak. Testado em
jogo em 2026-12-03 com o roteiro 22 (o usuário relatou nenhum erro, sem resultado caso a caso).

## 2. Achados de 2026-12-05 (`client.exe`)

### 2.1 Final do `0xE4`: resolvido, e o que o Canary manda está errado

`handleDailyRewardBasicMessage` (`FUN_1406f6030`) entrega os `u32` e o `u16` ao `TDailyRewardStorage`:

- cada `u32` entra numa lista (`FUN_1402dba40`); o `u16` vai para o campo `+0x70` (`FUN_1402dbb40`);
- o **mesmo campo `+0x70`** recebe o último `u16` do `0xE2` (o reward streak). Logo o `u16` final do `0xE4` é o
  **reward streak atual**;
- `FUN_1402dba00` devolve `lista[min(streak, n) - 1]` (0 quando o streak é 0) e `FUN_1402dba90` monta o texto:
  streak 0 = `rewardwall_reward_streak_no_bonus` ("You currently have no Reward Streak Bonus."); senão
  `rewardwall_reward_streak_current_bonus` ("Your reward streak currently grants you a %1% chance to gain double
  weapon proficiency XP.") com esse valor.

Ou seja, os `u32` **não são ids de bônus de descanso** (como o o guia de protocolo dizia): são a **tabela do Reward Streak
Bonus**, o percentual por tamanho de streak. Hoje o Canary manda 6 valores (2 a 7) e `u16 = 1`; um cliente oficial
mostraria 2% com streak 1 e 7% já no streak 6.

Correção: mandar 7 valores (1 a 7) e `u16 = getStreakLevel()`. Os valores por nível são `ASSUMED(15.40)`: o texto
oficial só garante o teto ("up to 7%"). O cliente passa a ler a tabela em vez de calcular `min(streak, 7)`.

### 2.2 `bool` do `0xDA`: resolvido, nada a mudar

`handleCollectFixedItemsDailyRewardGameAction` (caso 4 de `FUN_14012eef0`) chama o envio com
`getter(+0x98) == 0`, e `+0x98` é gravado pelo primeiro `bool` do `0xE2` (`FUN_1406f5ca0`, slot `0x118`). O `bool`
do `0xDA` é sempre o **inverso do primeiro `bool` do último `0xE2`**. Com o primeiro `bool` = "aberto num shrine"
(textos `rewardwall_daily_reward_shrine_theretfore_free` / `..._shrine_makes_it_free`), dá 0 = shrine e
1 = Instant Reward Access, que é o que o nosso cliente envia. Que o primeiro `bool` seja o shrine não sai do
binário sozinho (a decisão está no QML), mas os textos e a inversão batem.

### 2.3 `0xE2`: nomes dos campos e duas diferenças

Leitor `FUN_14066c730` e tratador `FUN_1406f5ca0`:

| Campo | Destino no storage | Sentido |
|---|---|---|
| `bool` | `+0x98` | aberto num shrine (2.2) |
| `u32` | `+0x94` | horário da próxima recompensa |
| `u8` | `+0x90` | posição no ciclo (0 a 6) |
| `u8` + `string` se ≠ 0 | `+0x9c`, `+0xa0` | `EDailyRewardState` 0, 1 ou 2; **outro valor lança exceção** no oficial |
| `u8` | `+0xbc` | `EDailyRewardStreakState` 0 a 4 |
| se 1: `u16`; se 2: `u32`, `u16` | `+0xb8` (`u16`), `+0x74` (`u32`) | ver abaixo |
| `u16` | `+0x70` | reward streak |

- O `u16` do estado vai para `+0xb8`, que **não é o saldo de jokers**: o saldo fica em `+0x14` e vem do recurso
  `0x15` do `0xEE` (`FUN_1406f5fb0`). Pelas propriedades do diálogo (`dailyRewardJokerAmount`,
  `jokersNeededForCollecting`) o `+0xb8` é quase certamente os **jokers necessários para manter o streak**.
  O Canary manda o saldo ali e o nosso cliente o mostra como saldo, com "necessários" fixo em 0. Confiança média
  (a ligação nome↔campo é inferida).
- Os estados 0, 3 e 4 do streak (sem dados) nunca são enviados pelo Canary. Textos oficiais existentes: nunca
  coletou, correndo, já coletado, expirado, pausado. Qual número é qual: `ASSUMED(15.40)`.
- O leitor C++ do OTClient (`parseOpenRewardWall`) só acerta as duas combinações que o Canary usa; "coletado +
  estado 2" ou "não coletado + estado ≠ 2" desalinhariam o pacote.

### 2.4 Recurso `0x59` do `0xEE`

O `TDailyRewardStorage` guarda três saldos: `0x14` (Instant Reward Access), `0x15` (jokers) e **`0x59`** (`s32`).
O terceiro saldo do rodapé da Reward Wall é o de Cosmetic Tokens, então `0x59` é muito provavelmente o id oficial
deles. O fork usa o recurso 22 (`u64`), enviado só ao OTClient. Além disso, o oficial lê como `s32` os ids `0x1e` a
`0x21`, `0x3c`, `0x50` e `0x56` a `0x5a`; o nosso `parseResourceBalance` leria `0x59` como `u64`.

### 2.5 `0xDE`: destaque do botão

Texto oficial do botão: "Whenever a reward is waiting for you, this button will be highlighted." Em 2026-12-05 o C++
disparava `g_game.onDailyRewardCollectionState` sem nenhum módulo Lua escutando; desde a Fase 1 da seção 3,
`game_rewardwall.lua` escuta o evento e destaca o botão (auditoria 10-20 conferiu em 2026-12-17).
Qual valor do `bool` significa "esperando" é `ASSUMED(15.40)` (o Canary manda 1 = não coletado).

### 2.6 Textos oficiais (`client.en.qm`)

A janela usa textos nossos. Os oficiais, entre outros:

| Chave | Texto oficial | Nosso hoje |
|---|---|---|
| `rewardwall_daily_reward_xp_boost` | `%1 minutes XP Boost %2%` | `%d minutes %d%% XP Boost` |
| `rewardwall_daily_cosmetic_tokens` | `%1 Cosmetic Tokens` | `%dx Cosmetic Token` |
| `rewardwall_daily_prey_wildcard(s)` | `%1x Prey Wildcard` / `Prey Wildcards` | só singular |
| `rewardwall_daily_temple_teleport_scroll` | `1 Temple Teleport Scroll` | nome do item do servidor |
| `rewardwall_confirm_instant_reward_access_caption` | `Confirmation of Using Instant Reward Access` | `Confirm Daily Reward` |
| `..._plural` / `..._last` | `You currently own %1x Instant Reward Access. Do you really want to use one to claim your daily reward now?` / versão "last" | texto próprio |
| `rewardwall_warning_instant_reward_access_caption` + `..._not_possible` | `Warning: No Sufficient Instant Reward Access` / `You do not have an Instant Reward Access.\n\nVisit the Store to buy more!` | texto próprio |
| `rewardwall_daily_reward_shrine_theretfore_free` / `..._makes_it_free` | textos do shrine | textos próprios |
| `rewardwall_reward_streak` | `Claim your daily reward once between two regular server saves to keep your streak rising. Your streak grants a chance of up to 7% to gain double weapon proficiency XP.` | texto próprio |
| `rewardwall_jokers_explanation` | texto com nome, 1 por mês e máximo | texto próprio |

A lista completa sai de `client.en.qm` (chaves `rewardwall_*`, `dailyreward_state_*`, `currency_view_*`).
Observação: o `.qm` ainda traz textos antigos de bônus de descanso por streak ("at least daily reward streak 2"),
ao lado dos novos de proficiência. A nossa regra (Premium tudo, Free HP e mana) veio da notícia da Winter Update
2026; os textos antigos parecem sobras, mas vale reconferir se aparecer fonte nova.

### 2.7 Pontos menores já conhecidos

- Quem **ganha** Premium com o jogo aberto só passa a regenerar stamina e soul depois de relogar ou resgatar.
- A seta de volta do dia 7 usava só `icon-rewardarrow-loop-inactive` (corrigido em 2026-12-12, seção 5).
- O teste em jogo de 2026-12-03 não tem resultado caso a caso (roteiro 22).

## 3. Roteiro de correção

**Fase 1, só Lua (sem recompilar; reiniciar servidor e cliente): feita em 2026-12-05, offline.**
Canary: `data/modules/scripts/daily_reward/daily_reward.lua` (original em
`D:\OT SERVER\backup\daily-reward-fase1-2026-12-05\`); teste novo `tests/lua/test_daily_reward_wire.lua` (6 passam;
o `test_daily_reward_shrine.lua` segue com 7), rodados no LuaJIT do OTClient. Cliente: `game_rewardwall.lua`,
`.otui` e `data/locales/pt.lua`; teste novo `tests/lua/rewardwall` (8 passam, pacote `0xE4` simulado que confere o
tipo de cada leitura). Falta o teste em jogo (roteiro 22, casos 20 a 25). Os textos só têm tradução em português
(os outros idiomas nunca tiveram as chaves da Reward Wall). A frase do tooltip do dia atual junta dois textos
oficiais; a junção é `ASSUMED(15.40)` (o diálogo oficial é QML).

1. `0xE4` final: Canary manda a tabela 1 a 7 e o streak; cliente lê a tabela, usa-a no texto e mostra
   "no bonus" com streak 0 (2.1).
2. `0xE2`: Canary manda os jokers necessários (0, pois os dias perdidos já são pagos no login) no `u16` do
   estado; cliente mostra o saldo pelo recurso 21 e os necessários pelo `0xE2` (2.3). Só para `>= 1540`.
3. `0xDE`: botão da Reward Wall destacado quando há recompensa esperando (2.5).
4. Textos oficiais na janela e nos diálogos (2.6), com tradução nos 5 idiomas.

**Fase 2: feita em 2026-12-05.** O servidor não precisou de C++: o saldo de tokens sai do Lua
(`daily_reward.lua`, `Player.setCosmeticTokens`; original em `D:\OT SERVER\backup\daily-reward-fase2-2026-12-05\`), que para
`>= 1540` manda o recurso `0x59` com 32 bits a qualquer cliente (22 continua para OTClient antigo). Só o cliente
foi recompilado (`const.h`, `parseResourceBalance`, `parseOpenRewardWall`). `test_daily_reward_wire.lua` passou a
ter 8 testes. Os dois leitores C++ não têm teste offline: só compilação e os testes Lua; falta o teste em jogo.
**Servidor reiniciado e `otclient.exe` novo têm de entrar juntos** (o executável anterior desalinha no `0x59`).
Itens originais:

5. Recurso `0x59` como `s32` para `>= 1540` nos dois lados; 22 continua para versões antigas (2.4).
6. `parseOpenRewardWall` com a estrutura oficial para `>= 1540` (2.3).

**Fase 3: feita em 2026-12-05, offline e em jogo** (o usuário rodou o roteiro 22 com servidor reiniciado e
executável novo e relatou que funcionou tudo, sem detalhe por caso). Os dois leitores C++ ganharam teste:
`ProtocolGame:parseTestBuffer(bytes)` (só para testes; `protocolgame.h`, `protocolgameparse.cpp`,
`luafunctions.cpp`, `meta.lua`) passa bytes simulados pelo `parseMessage` real, sem conexão. A suíte `rewardwall`
tem agora 12 testes: os 4 novos mandam `0xE2` (estados de streak 0, 1, 2 e 3, com e sem mensagem) e `0xEE` com o
recurso `0x59`, sempre seguidos de um segundo pacote que sai errado se o primeiro ler um byte a mais ou a menos.
O ramo antigo (`< 1540`) do `parseOpenRewardWall` continua sem teste offline (trocar a versão no C++ carrega os
assets da versão). `otclient.exe` recompilado e instalado; o anterior (Fase 2) está em
`backup-exe/2026-12-05-daily-reward-fase3/`. Todas as suítes do cliente passam (rewardwall 12, anniversary 6,
bossdifficulty 21, proficiency 22, taskboard 53; a taskboard falhava em 6 por não fixar o idioma em inglês, o
que foi corrigido no teste).

## 4. Continua suposição depois disso

- Valores da tabela do streak por nível (só o teto de 7% é oficial).
- `0x59` = Cosmetic Tokens (inferido pelos nomes e pelo uso).
- Valor do `bool` do `0xDE` que significa "recompensa esperando".

## 5. Janela pelo QML oficial (2026-12-12)

Fontes: `RewardWallDialog.qml`, as funções do `TRewardWallDialogController` no `client.exe` 15.40 e os dois prints oficiais
do usuário (parede e History). Testado offline (suíte `rewardwall`, 18 casos, e capturas comparadas com os prints); **falta em
jogo** (casos 28 a 33 do roteiro de teste).

### Estados, agora confirmados

| Valor | Estado da sequência (`FUN_140486930`, `FUN_140486220`) | Barra |
|---|---|---|
| 0 | já coletado | cinza, visto |
| 1 (`u16`) | expirado: o `u16` é quantos jokers faltaram | vazia, "expired" |
| 2 (`u32`, `u16`) | correndo: prazo e jokers que serão usados | laranja, tempo |
| 3 | pausado | cinza, cadeado |
| 4 | nunca coletou | cinza, visto |

Estado do dia (`FUN_140486780`, ao clicar): 0 resgata; 1 abre "Warning" com a mensagem do servidor, Ok e Cancel; 2 abre
"Reward Not Collectable" só com Ok. `ASSUMED(15.40)`: o Ok do estado 1 segue para o resgate normal. O dia fica bloqueado só
pelo horário da próxima recompensa (`FUN_140488b70`), não pelo estado.

### O que mudou na janela

- Botão "Claim" embaixo do dia liberado, e o próprio dia vira botão; antes uma caixa própria mostrava o custo "1".
- Texto do mouse oficial: "You get:" com marcadores e "(with Premium: N)"; antes "Free Account:" e "Premium Account:", que
  não existem no cliente oficial. O texto do estado aparece no mesmo lugar, sem dica flutuante.
- Estados expirado, pausado e nunca coletou; antes tudo que não fosse "correndo" virava visto.
- "To prevent a reset..." passou da ajuda dos jokers para a da sequência; jokers insuficientes em vermelho, ">3" no teto.
- Confirmações começam com "Remember! You can always collect your daily reward for free by visiting a reward shrine!".
- Seta do ciclo acesa no dia 1 (menos na primeira recompensa da vida); entradas do History feitas pelo suporte em verde.
- O ícone do botão da Store, que estava cortado no canto, voltou ao centro.

### Pendente no servidor

`Player.sendOpenRewardWall` (`data/modules/scripts/daily_reward/daily_reward.lua`) manda o estado de sequência **1** (expirado)
depois do resgate; o oficial é **0**, sem o `u16`. O nosso cliente trata "expirado com o dia bloqueado" como coletado, então
nada muda na tela; um cliente oficial mostraria "expired".
