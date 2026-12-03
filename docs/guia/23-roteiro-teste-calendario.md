# Roteiro de teste em jogo: Calendário de Aniversário

Criado em 2026-12-03. Até aqui o calendário (pacotes `0x5A` e `0x5E`) foi testado só offline: o cliente com o pacote
simulado (suíte `tests/lua/anniversary`, 6 de 6) e o servidor apenas relido, sem rodar. Este roteiro cobre o que só o
servidor real prova. Layout do pacote e o que é suposição: `docs/guia/04-protocolo-rede.md` (seção Calendário de
aniversário). Módulos: `modules/game_anniversary/` (cliente) e
`data/modules/scripts/anniversary_calendar/anniversary_calendar.lua` (servidor).

## Como o servidor decide (resumo do código)

- Só vale para OTClient 15.40 (`client.os` OTClient e `version >= 1540`); outros clientes não recebem nada.
- 38 dias a partir de **2026-12-01** (índice 0 = 1 de dezembro). Cada recompensa destrava à 00:00 do dia e pode ser
  resgatada por **2 dias** (`claimWindow`); depois fica expirada. Por isso, em 2026-12-03 o dia 01 já está expirado, os
  dias 02 e 03 estão disponíveis e o 04 em diante estão bloqueados com contagem.
- Resgatar = pacote `0x5E` com o índice. Cada resgate dá +1% de XP (somado ao bônus de XP em
  `data/events/scripts/player.lua`). Ao chegar a 30 resgates: mensagem "You are now eligible for the Anniversary Mount."
  (só grava `mount-eligible`; a montaria não existe).
- Janela abre sozinha **uma vez por dia** no login (KV `anniversary-calendar.last-open`); nos outros logins só aparece o
  botão. Depois de cada resgate o servidor reenvia o pacote com `open = 0`.
- Recompensas (ciclo de 6, nossa lista a partir dos prints): 5 Cosmetic Tokens, Weapon Proficiency XP (2 h), 1000
  Hunting Task Points, Transcendence (2 h, só guarda o tempo), 5 Cosmetic Tokens, 2 Presents (candy cane no Store Inbox).

## Preparação

1. Feche cliente e servidor. Suba MySQL, site e `canary.exe`. **Reinicie o servidor**: o script do calendário mudou e
   ainda não rodou com este layout. Olhe o console na subida: qualquer erro de Lua do `anniversary_calendar` é falha.
2. Entre com 1540 no OTClient (reiniciado, para carregar o `game_anniversary` novo) num personagem **novo ou sem
   resgates** (os resgates ficam no KV do jogador e não há comando simples para limpar). Use `/setkv`/`/getkv` no god
   para conferir: `/getkv anniversary-calendar.claimed`, `/getkv anniversary-calendar.last-open`.
3. Para reabrir a janela sozinha no mesmo dia: `/setkv anniversary-calendar.last-open,x` e relogar (se o comando não
   aceitar o escopo, troque de personagem).

## Casos

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 1 | Primeiro login do dia com o personagem novo | Janela do calendário abre sozinha; botão "Anniversary Calendar" aparece no painel; nenhum erro no console do cliente nem do servidor | |
| 2 | Conferir o cabeçalho | Contador 0, barra vazia com marcas a cada 5 até 30, "+0%", texto "Claim at least 30 rewards by January 07..." | |
| 3 | Conferir os títulos dos cartões | Do primeiro ao último: "December 01" a "January 07" (38 cartões, em ordem) | |
| 4 | Conferir os textos de recompensa | Dia 01: 5 tokens; 02: 100% Weapon Proficiency XP 2h (com `%`); 03: 1000 Hunting Task Points; 04: Transcendence 2h (`%`); 05: 5 tokens; 06: 2 Presents (candy cane); depois repete | |
| 5 | Estados em 2026-12-03 | Dia 01 expirado; dias 02 e 03 disponíveis (borda amarela, botão Claim ativo, contagem do tempo restante); dia 04 em diante bloqueado com contagem até destravar | |
| 6 | Fechar a janela e abrir pelo botão | Abre de novo com o mesmo conteúdo; botão do painel marca ligado/desligado conforme a janela | |
| 7 | Deslogar e logar de novo no mesmo dia | Janela **não** abre sozinha (já abriu hoje); botão continua no painel | |
| 8 | Claim no dia disponível 02 (Proficiency XP) | Cartão vira "coletado", contador 1, "+1%", janela continua aberta; `/getkv anniversary-calendar.proficiency-boost-until` com tempo de 2 h à frente; sem erro | |
| 9 | Claim no dia 03 (Hunting Points) | Contador 2, "+2%"; pontos de Hunting Task sobem 1000 (conferir na tela de Hunting Task) | |
| 10 | Tentar resgatar de novo o mesmo dia (outro clique ou reenvio) | Nada muda; mensagem "This reward cannot be claimed now." se o pacote chegar | |
| 11 | Clicar em Claim de um dia bloqueado/expirado (se o botão estiver ativo por engano) | Recusado com a mesma mensagem; cliente deve mostrar o botão desativado | |
| 12 | Matar monstro com 2 resgates feitos | XP ganho com +2% somado (comparar com personagem sem resgates) | |
| 13 | Dia de tokens (precisa estar disponível: aguardar a virada do dia, 04 = Transcendence, 05 = tokens) | Saldo de Cosmetic Reward Tokens sobe 5 (Store e Cosmetic Tokens atualizados sem reabrir) | |
| 14 | Dia de Presents (06) | 2 candy canes no Store Inbox; se o inbox estiver cheio, mensagem de falha e **nada** marcado como coletado | |
| 15 | Virada de dia com o cliente aberto | Contadores correm a cada segundo; ao chegar a zero o dia bloqueado muda para disponível só após novo pacote (reabrir/relogar) — anotar o comportamento | |
| 16 | Conta Free e conta Premium | Mesmo calendário e mesmas recompensas para as duas | |
| 17 | Cliente antigo (qualquer versão abaixo de 1540) ou OTClient sem o módulo | Nenhum pacote `0x5A` enviado, sem erro no servidor | |
| 18 | 30 resgates (usar `/setkv` no `claimed` ou esperar) | Mensagem "You are now eligible for the Anniversary Mount." uma vez; KV `mount-eligible` verdadeiro | |

## O que anotar ao testar

- Cada diferença de texto, ordem ou estado em relação ao cliente oficial (prints em
  `D:\OT SERVER\PARSE-CLIENT\dados-protocolo`), em especial: qual dia o oficial destaca como "hoje" quando dois dias
  estão disponíveis (o servidor manda o bool `isToday` nos dois) e se o oficial mostra o botão desativado quando o dia
  está expirado.
- Qualquer erro no console do servidor ou no log do cliente (`otclientrc`/terminal).

## Registro

Executado em jogo em 2026-12-03 pelo usuário, com servidor e cliente reiniciados: nenhum erro relatado (sem detalhe
por caso; a coluna Resultado não foi preenchida). Ficou sem registro qual dia o oficial destaca como "hoje" quando dois
dias estão disponíveis.

## Limites conhecidos (não são falhas deste roteiro)

- Tipos de recompensa 1 a 6, valores dos estados do dia (0 a 3) e o papel dos dois `bool` do dia são `ASSUMED(15.40)`.
- Recompensas dos dias 7 a 38 repetem o ciclo; não são as oficiais.
- Fim do bônus de XP (+1%), condição e nome da montaria não estão definidos.
- O cliente ainda usa ícones emprestados; o sprite oficial (`icons-reward-month.png`) não foi ligado.
