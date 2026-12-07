---
tipo: roteiro-teste
status: vivo
area: task-board
versao: "15.40"
---

# Roteiro de teste em jogo do Task Board

Mapa do sistema em `docs/funcionalidades/task-board/mapa.md`. Até 2026-12-03 o Task Board 15.40 só foi testado **offline** (pacotes gerados
pelo código do servidor e tocados com `playRecord`); nada abaixo foi executado em jogo. Marque cada linha e anote o
que divergiu na coluna "Resultado".

## Preparação

1. Subir MySQL, o site (`php artisan serve`, porta 8000) e o `canary.exe` (build de 2026-12-03 08:46; conferir "Weapon proficiencies loaded!" no log).
2. Abrir `otclient.exe` (build de 2026-12-02 22:41) e entrar com protocolo **1540** com personagem **premium**, nível 150 ou mais (libera Expert) e GM.
3. Deixar a janela do servidor visível (o módulo registra `Taskboard.diagnostics.trace` em `recv`/`send`/`action`) e o `otclient.log` aberto.
4. Comandos GM (talkactions): `/bountypoints nome,qtd`, `/elitepoints nome,qtd`, `/soulseals nome,qtd`, `/taskpoints nome,qtd`, `/taskslot`, `/taskboarddelivery`. Sem a quantia, mostram o saldo.
5. Dar saldo: `/bountypoints nome,5000`, `/taskpoints nome,3000`, `/elitepoints nome,3000`, `/soulseals nome,100`.
6. Ter equipado o Bounty Talisman (Jeweller, 5.000 gp) para os testes de talismã.

## Bloco 1 - Bounty

| # | Ação | Esperado | Resultado |
|---|---|---|---|
| 1 | Abrir pelo botão do painel e pela tecla (configurar em Options > Keybinds) | Janela 1000x633 abre na aba Bounty; saldos no rodapé; botão aceso apaga | |
| 2 | Ver os 3 cartões | Nome, criatura animada, abates, XP, bounty points, reroll; escudo prata/ouro/platina quando houver | |
| 3 | Selecionar uma tarefa | Só ela fica, no meio; botão "In Progress" | |
| 4 | Matar a criatura | Contagem sobe; Kill Tracker acompanha; ao terminar, aviso e botão "Claim Reward" | |
| 5 | Resgatar | Pontos, XP e dust (premium) entram; cartões novos; sem pergunta de confirmação | |
| 6 | Reroll sem tarefa ativa | Pergunta "gasta 1 token?"; 3 novos cartões; token -1 | |
| 7 | Reroll com tarefa ativa | Aviso de perder progresso; tarefa abandonada | |
| 8 | Reroll com tarefa concluída | Botão desligado (precisa resgatar antes) | |
| 9 | Claim diário | Token +1, botão apaga; volta após o server save | |
| 10 | Chegar a 10 tokens | Ícone de aviso e tooltip; claim não perde o token | |
| 11 | Trocar dificuldade | Lista mostrada não muda; vale no próximo reroll/resgate | |
| 12 | Ligar Elite (antes e depois do reroll) | Caixa só marca quando o servidor confirma; cartões ainda oferecidos viram Elite (caveira, XP dobrada) | |
| 13 | Matar criatura de tarefa Elite | Causa 75% mais dano e recebe 25% menos; Elite Bounty Points e dust no resgate | |
| 14 | Descartar criaturas várias vezes | Surgem Silver, Gold e depois Platinum; escolher o especial zera a chance | |

## Bloco 2 - Talismã

| # | Ação | Esperado | Resultado |
|---|---|---|---|
| 15 | Nível 0 | 2.5% (5% no bestiário) em cada caminho | |
| 16 | Melhorar cada um dos 4 caminhos | Saldo desce, percentual sobe igual ao do servidor (conferir dano, leech, loot, bestiary em combate) | |
| 17 | Sem pontos | Botão desligado com tooltip "not enough" | |
| 18 | Loot com charm Gut na mesma criatura | Bônus não soma | |

## Bloco 3 - Preferred List

| # | Ação | Esperado | Resultado |
|---|---|---|---|
| 19 | Abrir a lista | Só criaturas de 2 a 5 estrelas; busca filtra 100 ms depois da tecla; rolagem sem travar | |
| 20 | Atribuir preferida na vaga principal | Grátis; vale na próxima lista (peso 5x) | |
| 21 | Atribuir evitada | Nunca sai nos próximos sorteios | |
| 22 | Criatura em dois lugares, vaga ocupada, criatura não sorteável | Servidor recusa; cliente volta ao estado real | |
| 23 | Limpar vaga | Custa 10 bounty points | |
| 24 | Destravar vagas 2 a 5 | Só a próxima; custo 300 x (N-1); sem pontos, botão desligado | |

## Bloco 4 - Weekly

| # | Ação | Esperado | Resultado |
|---|---|---|---|
| 25 | Personagem sem semana | Aba vazia atrás do aviso de dificuldade; Bounty e Shop abrem normal | |
| 26 | Escolher dificuldade | Só até a liberada pelo nível; botão travado mostra o nível mínimo no tooltip | |
| 27 | Kill tasks | Cartões com abates; "Any Creature" aparece; concluída mostra "done" | |
| 28 | Delivery: deliver | Pergunta "Confirm" com quantidade e nome; item sai; cartão conclui | |
| 29 | Mover o item com a aba aberta | Quantidade e botão atualizam sozinhos (0xF5) | |
| 30 | Barra e tooltip de pontos | 18 tarefas; multiplicadores 1/2/3/5/8 em 0/4/8/12/16; tabela do tooltip bate com os pontos recebidos | |
| 31 | Tempo restante | Dias; no último dia, horas | |
| 32 | Concluir tarefa com a janela fechada | Botão do painel acende; apaga ao abrir | |
| 33 | Sem expansão | "Unlock permanently" na primeira linha vazia abre a Store; some após comprar | |
| 34 | Soulseals da semana | Sobem a cada tarefa; saldo bate com o rodapé | |

## Bloco 5 - Shop

| # | Ação | Esperado | Resultado |
|---|---|---|---|
| 35 | Listar ofertas | Item, montaria, outfit (cores do personagem), Promotion Point, 3 ofertas Elite no fim | |
| 36 | Comprar item com Store Inbox cheia | Aviso de recusa 1,5 s depois, saldo intacto | |
| 37 | Comprar outfit sem o base | Botão desligado com motivo | |
| 38 | Promotion Point | Sobe até 50; Roda soma os dois tipos | |
| 39 | Ofertas Elite: talismã semanal e limite 20 | Compra confirma; talismã vale nas kill tasks (não em Any Creature); limite sobe para 20 | |
| 40 | Saldo insuficiente | Buy desligado com "Not enough ..." | |

## Bloco 6 - Soulseals e Kill Tracker

| # | Ação | Esperado | Resultado |
|---|---|---|---|
| 41 | Usar o obelisco da Soulpit (32375, 31157, 8) | Janela Soulseals abre sozinha; criaturas com soul core; dominadas marcadas | |
| 42 | Escolher criatura elegível | Pergunta de confirmação com ícone; saldo desce; luta começa | |
| 43 | Criatura rara ou sem elegibilidade | Servidor recusa com mensagem | |
| 44 | Kill Tracker | Prey, Bounty ("Inactive" sem tarefa) e Weekly ("Expired" sem tarefas); clique abre a aba certa | |

## Bloco 7 - Sessão

| # | Ação | Esperado | Resultado |
|---|---|---|---|
| 45 | Relogar | Botão acende só com pendência; estados limpos entre personagens | |
| 46 | Highscores | Categorias "Bounty Points earned" (15) e "Weekly Tasks completed" (16) sobem | |
| 47 | `otclient.log` e log do servidor | Sem `Unhandled opcode`, `invalid packet size`, nem `rejected ... reason` do `taskboard` | |

## O que registrar

- Qualquer linha divergente vira item no fim de `docs/funcionalidades/task-board/mapa.md` (seção 6) com o trecho do log.
- Campos supostos (`ASSUMED(15.40)`): se algum número estiver trocado (dust, pontos, limite de reroll, estado), anotar o
  valor visto e o esperado; é a prova que falta para tirar a suposição.
- Achados 1, 2 e 8 da seção 6 do mapa: linhas 5, 35/39 e 28.
