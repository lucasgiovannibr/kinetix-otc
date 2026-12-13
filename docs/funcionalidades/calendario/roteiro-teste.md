---
tipo: roteiro-teste
status: vivo
area: calendario
versao: "15.40"
---

# Roteiro de teste em jogo: Calendário de Aniversário

Criado em 2026-12-03. Até aqui o calendário (pacotes `0x5A` e `0x5E`) foi testado só offline: o cliente com o pacote
simulado (suíte `tests/lua/anniversary`, 8 de 8 em 2026-12-05) e o servidor apenas relido, sem rodar. Este roteiro cobre o que só o
servidor real prova. Layout do pacote e o que é suposição: `docs/referencia/protocolo-rede.md` (seção Calendário de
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
- Janela abre sozinha **em todo login enquanto houver recompensa para resgatar** (a de hoje ou a de ontem ainda no
  prazo), mesmo que o jogador a tenha fechado; resgatado tudo o que está disponível, ela não abre mais até o próximo
  dia destravar (`AnniversaryCalendar.hasClaimable`, regra pedida pelo usuário em 2026-12-05; o KV `last-open` deixou
  de ser usado). Depois de cada resgate o servidor reenvia o pacote com `open = 0`.
- **Desde 2026-12-05** (casos 19 a 32): o dia vira no server save (`serverSaveTime` do `config.lua`), não à 00:00; o
  +1% de XP tem teto de 30% e acaba no server save de 2027-01-15; os 38 dias têm lista própria (tibia.gg,
  `ASSUMED(15.40)`): 01 tokens, 02 Proficiency XP +100%, 03 1000 Hunting Points, 04 Transcendence +1%, 05 tokens,
  06 2 Presents, 07 Loot +50%, 08 3 Prey Wildcards, 09 Onslaught +4%, 10 tokens, 11 Bestiary +50%, 12 tokens,
  13 Bounty Points, 14 combo de forja, 15 tokens, 16 Momentum +13%, 17 Wildcards, 18 Bounty Task XP +100%,
  19 tokens, 20 Amplification +25%, 21 Bounty Points, 22 Loot, 23 Wildcards, 24 Proficiency XP, 25 Hunting Points,
  26 combo, 27 tokens, 28 Ruse +3.5%, 29 tokens, 30 Loot, 31 Wildcards, Jan 01 Bounty XP, 02 Hunting Points,
  03 combo, 04 Bounty Points, 05 Bestiary, 06 tokens, 07 último dia (várias recompensas).
- Bônus temporário: 2 h que só correm com o sinal de batalha (evento a cada 5 s); KV `anniversary-calendar.buff-seconds`
  (restante) e `buff-<nome>` (porcentagem). Resgatar outro bônus temporário **troca** o que está ativo; o cliente
  pergunta antes.

## Preparação

1. Feche cliente e servidor. Suba MySQL, site e `canary.exe`. **Reinicie o servidor**: o script do calendário mudou e
   ainda não rodou com este layout. Olhe o console na subida: qualquer erro de Lua do `anniversary_calendar` é falha.
2. Entre com 1540 no OTClient (reiniciado, para carregar o `game_anniversary` novo) num personagem **novo ou sem
   resgates** (os resgates ficam no KV do jogador e não há comando simples para limpar). Use `/setkv`/`/getkv` no god
   para conferir: `/getkv anniversary-calendar.claimed`.
3. A janela reabre sozinha a cada login enquanto houver dia disponível sem resgate; não é preciso mexer em KV.

## Casos

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 1 | Primeiro login do dia com o personagem novo | Janela do calendário abre sozinha; **nenhum** botão do calendário no painel (o oficial não tem); nenhum erro no console do cliente nem do servidor | |
| 2 | Conferir o cabeçalho | Contador 0, barra vazia com marcas a cada 5 até 30, "+0%", texto "Claim at least 30 rewards by January 07..." | |
| 3 | Conferir os títulos dos cartões | Do primeiro ao último: "December 01" a "January 07" (38 cartões, em ordem) | |
| 4 | Conferir os textos de recompensa | Dia 01: 5 tokens; 02: 100% Weapon Proficiency XP 2h (com `%`); 03: 1000 Hunting Task Points; 04: Transcendence 2h (`%`); 05: 5 tokens; 06: 2 Presents (candy cane); depois repete | |
| 5 | Estados em 2026-12-03 | Dia 01 expirado; dias 02 e 03 disponíveis (borda amarela, botão Claim ativo, contagem do tempo restante); dia 04 em diante bloqueado com contagem até destravar | |
| 6 | Fechar a janela | Fecha; não há botão para reabrir (só volta no próximo login em que o servidor mandar abrir) | |
| 7 | Fechar a janela **sem resgatar**, deslogar e logar de novo | Janela abre sozinha de novo (ainda há recompensa disponível) | |
| 7a | Resgatar só um dos dois dias disponíveis e relogar | Janela abre de novo (ainda falta um) | |
| 7b | Resgatar tudo o que está disponível e relogar no mesmo dia | Janela **não** abre | |
| 7c | Relogar depois do server save seguinte | Janela abre de novo (dia novo disponível) | |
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
| 19 | Subir o servidor com o `canary.exe` e os scripts de 2026-12-05 | Nenhum erro de Lua de `anniversary_calendar` nem de `anniversary_calendar_buff` no console | |
| 20 | Conferir os textos dos 38 cartões | Iguais à lista do resumo; porcentagens com "+" e uma casa quando preciso ("+3.5%", "+100%"); ícone diferente por tipo | |
| 21 | Dia de combo de forja (14 de dezembro) e último dia | Um cartão com todas as recompensas no texto, tooltip com uma por linha, ícone de combo | |
| 22 | Virada do dia | O dia novo destrava no horário do server save, não à meia-noite | |
| 23 | Resgatar um bônus de forja (por exemplo Onslaught, dia 09) sem item com tier | Mensagem do bônus; Cyclopedia > Offence mostra Onslaught com a linha "from Reward of the Month" 4%; golpes fatais acontecem | |
| 24 | Ruse, Momentum, Transcendence, Amplification ativos (um por vez) | Cyclopedia: Dodge em Defence; Momentum, Transcendence e Amplification em Misc, cada um com "from Reward of the Month"; efeito acontece em combate | |
| 25 | Ficar 1 minuto parado sem sinal de batalha, depois 1 minuto em combate | `/getkv anniversary-calendar.buff-seconds` só diminui em combate (passos de 5 s) | |
| 26 | Com bônus ativo, clicar em Claim de outro dia com bônus temporário | Janela "Overwrite Bonus" ("Substituir bônus" em português, texto traduzido); o calendário some enquanto ela está aberta e volta ao fechar (nunca sobrepostas); No não envia nada; Yes resgata, o bônus antigo some e o novo começa com 2 h | |
| 27 | Com bônus ativo, resgatar dia de tokens/pontos | Sem pergunta; o bônus ativo continua | |
| 28 | Loot +50% (dia 07) | Mensagem de loot com "anniversary calendar bonus 50%"; mais loot que sem o bônus | |
| 29 | Bounty Task XP +100% (dia 18) e Weapon Proficiency XP +100% (dia 02) | XP da bounty entregue em dobro; XP de proficiência em dobro ao matar | |
| 30 | Bestiary +50% (dia 11) | Parte das mortes conta 2 no Bestiário (`ASSUMED`) | |
| 31 | Prey Wildcards e Bounty Points | Saldo sobe 3 wildcards; Bounty Points sobem no Task Board | |
| 32 | Fim do bônus | Ao zerar: mensagem "Your Anniversary Calendar bonus has ended." e a linha some da Cyclopedia ao reabrir | |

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

Executado em jogo de novo em 2026-12-05 pelo usuário, com os executáveis e scripts do calendário completo (casos 19 a
32 e a abertura em todo login, 7 a 7c): "o calendário funcionou", sem detalhe por caso. Não há registro de quais
bônus temporários foram de fato resgatados (só os dias já destravados podem ser testados).

## Limites conhecidos (não são falhas deste roteiro)

- Valores dos estados do dia (0 a 3) e o papel do segundo `bool` do dia são `ASSUMED(15.40)`; os tipos (0 a 13) são os
  oficiais.
- A lista dos 38 dias e os valores vêm só do tibia.gg (`ASSUMED(15.40)`); a regra de troca de bônus, o bônus de
  bestiário e o ícone de cada tipo também são suposição.
- A montaria (NPC Desmond Cheers) não existe; o aviso de teto de Prey Wildcards no cliente não foi feito.
- Os casos 19 a 32 exigem os dois executáveis de 2026-12-05 (servidor e cliente trocados juntos).
