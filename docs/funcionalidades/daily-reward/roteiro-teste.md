---
tipo: roteiro-teste
status: vivo
area: daily-reward
versao: "15.40"
---

# Roteiro de teste em jogo: Daily Reward e áreas de descanso

Criado em 2026-12-03. Até aqui o Daily Reward 15.40 foi testado só offline (cliente com pacote simulado) e o
servidor só por sintaxe. O `0xA9` (descanso) só com `bool` foi instalado em 2026-12-03 e o usuário o testou em jogo
(sem detalhe por caso). Este roteiro cobre o que só o servidor real prova. Regras e pacotes:
`docs/referencia/protocolo-rede.md` (Daily Reward), `docs/funcionalidades/daily-reward/implementacao.md`.

## Como o servidor decide (resumo do código)

- Dia atual = `getDayStreak()` (0 a 6, storage 14897) + 1; ao pegar o 7º volta a 0. Streak = KV `daily-reward/streak`.
- Janela de resgate: a cada server save (`global_server_save.lua` chama `UpdateDailyRewardServerSave`). Resgatar
  uma vez por janela; perder uma janela gasta 1 Joker por janela perdida (no login) ou zera o streak.
- Resgate grátis: parede aberta num shrine (ids 25720 a 25723, 25802, 25803), a até 2 sqm, no mesmo andar, nos
  últimos 15 min. Fora disso gasta 1 Instant Reward Access (recurso 20, storage 14901).
- Descanso: Premium sempre nível 7 (HP e mana dobrados, stamina, soul); Free nível 3 (HP e mana). Vale em
  qualquer tile de zona de proteção. Texto do ícone montado no cliente (15.40).

## Preparação

1. Feche cliente e servidor. Suba MySQL, site e `canary.exe` (instalado em 2026-12-03, com o `0xA9` só bool).
2. Entre com 1540 num personagem **god**. Comandos úteis (god): `/setstorage 14897, 0` (dia 1),
   `/setstorage 14901, 3` (Instant Reward Access), `/setstorage 14903, 1` (Jokers),
   `/setkv daily-reward.streak,0`, `/getkv daily-reward.cosmetic-tokens`.
3. Zerar o "já resgatou hoje": `/setstorage 13412, 0` (storage `avoidDouble`).

## Casos

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 1 | Abrir a Reward Wall pelo botão do painel | Janela com 7 cartões, dia atual destacado, saldo de tokens, jokers e Instant Reward Access | |
| 2 | Passar o mouse nos cartões | "You get:" com a recompensa da sua conta; Free vê também "(with Premium: N)" | |
| 3 | Resgatar pelo painel sem Instant Reward Access | Mensagem "No Instant Reward Access", nada resgatado | |
| 4 | Resgatar pelo painel com 1 acesso | Confirmação; ao aceitar, recompensa entregue e acesso cai para 0 | |
| 5 | Voltar ao dia 1 (caso 2 do preparo) e abrir a parede **no shrine** | Texto "it's absolutely free" no botão Claim; resgate grátis, acesso não é gasto | |
| 6 | No shrine, afastar-se mais de 2 sqm e resgatar | Resgate cobrado como painel (gasta acesso) ou erro sem acesso | |
| 7 | Dia 1 e dia 5: tokens | Free 2 e 3, Premium 4 e 6; saldo muda sem reabrir a Store | |
| 8 | Dia 2 e 6: Prey Wildcards | Free 1, Premium 2 (conferir em Prey) | |
| 9 | Dia 3 | 1 Temporary Temple Teleport Scroll no Store Inbox | |
| 10 | Dia 4 e 7: XP Boost | 30 min, 10% e 20% (Free) ou 25% e 50% (Premium); soma com o da Store na janela de skills | |
| 11 | Resgatar de novo na mesma janela | Mensagem "already collected"; cartão em estado coletado e contagem até o próximo | |
| 12 | Botão History | Últimas 15 entradas (data, streak, "Claimed reward no.N") | |
| 13 | Deslogar/logar após 1 server save sem resgatar, com 1 Joker | Mensagem de joker usado, streak mantido | |
| 14 | Idem sem Joker | "You just lost your daily reward streak", streak 0 | |
| 15 | Streak 7 e 30 | Ícone do streak muda (bronze a 25, prata a 50, ouro a 100) | |
| 16 | Descanso Premium: entrar em PZ ferido | Ícone aparece; tooltip com 4 bônus; HP e mana sobem dobrados; stamina +1 a cada 3 min (6 min acima de 39h) e soul +1 por ciclo | |
| 17 | Descanso Free | Tooltip só HP e mana; stamina e soul **não** sobem | |
| 18 | Sair da PZ | Ícone some; regeneração volta ao normal | |
| 19 | Perder Premium com o jogo aberto (`/removepremium` ou zerar os dias) e ficar na PZ | Stamina e soul **param** de subir; HP e mana seguem no nível Free | |

## Casos da Fase 1 de 2026-12-05 (reiniciar servidor e cliente antes)

Mudanças só em Lua (ver `docs/funcionalidades/daily-reward/analise.md`). Testadas offline; faltam em jogo. Os casos 26 e 27 são da
Fase 2 e pedem o `otclient.exe` instalado em 2026-12-05 (11:00) **e** o servidor reiniciado depois das mudanças
de 2026-12-05: um sem o outro desalinha a leitura do `0xEE`/`0xE2`. Anote na coluna Resultado "ok" ou o que
apareceu de diferente; se a janela não abrir, mande o `otclient.log`.

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 20 | `/setkv daily-reward.streak,3` e abrir a parede | "Your reward streak currently grants you a 3% chance to gain double weapon proficiency XP." | |
| 21 | Streak 0 e streak 30 | "You currently have no Reward Streak Bonus." e 7% | |
| 22 | Logar com recompensa não coletada | Botão da Reward Wall com moldura dourada e brilho; some ao resgatar | |
| 23 | `/setstorage 14903, 2` e abrir a parede | Rodapé mostra 2 jokers; bloco de sequência mostra 0 (necessários) | |
| 24 | Resgatar pelo painel com 1 e com 3 Instant Reward Access | Título "Confirmation of Using Instant Reward Access"; texto do "last" com 1 e "You currently own 3x..." com 3 | |
| 25 | Resgatar pelo painel sem acesso; passar o mouse nas caixas e nos ícones de ajuda | "Warning: No Sufficient Instant Reward Access"; tooltips com os textos oficiais (em português, traduzidos) | |

| 26 | (Fase 2, `otclient.exe` de 2026-12-05) Abrir a Store e a Reward Wall com tokens; resgatar o dia 1 ou 5 | Saldo de Cosmetic Tokens certo nas duas janelas e sobe na hora; nenhum erro de pacote no log do cliente | |
| 27 | Abrir a parede antes e depois de resgatar, no painel e no shrine | Janela abre nos dois estados, contagens e streak certos (leitor novo do `0xE2`) | |

## Casos da janela refeita pelo QML (2026-12-12, só Lua: reiniciar o cliente)

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 28 | Abrir a parede com a recompensa liberada | O dia atual é um botão, com "Claim" embaixo; os dois resgatam e afundam ao clicar | |
| 29 | Resgatar e olhar de novo | O dia seguinte mostra a contagem; a sequência mostra o visto (não "expired") | |
| 30 | Passar o mouse nos dias e nas barras | Texto no bloco da direita do Premium, sem dica flutuante; some ao tirar o mouse | |
| 31 | Esperar a contagem chegar a zero com a janela aberta | A barra vira o botão Claim sozinha | |
| 32 | Resgatar fora do shrine | A confirmação começa com "Remember! You can always collect..." | |
| 33 | History com mais de 7 entradas | Linhas de duas linhas, primeira escolhida, barra de rolagem | |

## Correção do caso 19 (2026-12-03, vale ao reiniciar o servidor)

`RegenStamina` e `RegenSoul` (`data/libs/systems/daily_reward.lua`) agora conferem `getRestingAreaBonusLevel()` a cada ciclo, então quem perde o Premium com o jogo aberto para de regenerar. Original em `D:\OT SERVER\backup\resting-premium-check-2026-12-03\`. Não testado em jogo. Limite: quem **ganha** Premium com o jogo aberto só começa a regenerar stamina e soul depois de relogar ou resgatar a recompensa (os eventos nascem em `loadDailyRewardBonuses`).

## Registro

2026-12-03: o usuário rodou o roteiro (inclusive a correção do caso 19, servidor reiniciado) e relatou **nenhum erro**. A coluna Resultado não foi preenchida caso a caso; valores de recompensa e tempos não foram reportados um a um.

2026-12-05: com o servidor reiniciado e o `otclient.exe` da Fase 3, o usuário testou em jogo as Fases 1 e 2 (casos 20 a 27) e relatou que **funcionou tudo**. A coluna Resultado não foi preenchida caso a caso e nenhum log foi enviado.
