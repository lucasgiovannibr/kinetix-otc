---
tipo: roteiro-teste
status: vivo
area: combate-pvp
versao: "15.40"
---

# Tibiadrome: roteiro de teste em jogo

Plano e o que foi feito: [tibiadrome.md](tibiadrome.md). O sistema está no Canary local (não no cliente): núcleo em
`data/libs/systems/tibiadrome.lua`, registros em `data/scripts/systems/tibiadrome.lua`, monstros em
`data-otservbr-global/monster/tibiadrome/`, NPC em `data-otservbr-global/npc/lorenzo.lua`, banco na migration 65.

**Pré-requisitos**
- Canary local 15.40 (entrar com 1540) com o `canary.exe` desta tarefa. No log do boot: `Updating database to version 65`
  (só na 1ª vez) e `[Tibiadrome] rotation #<n>; modifiers: <a>, <b>`. Nenhum erro com "tibiadrome" no log.
- Um GOD (para o comando `/drome`) e de 1 a 5 personagens Premium de nível 50+ (para grupo: party com shared XP dentro do
  alcance, ou seja, menor nível ≥ 2/3 do maior).
- Caminho: em Thais, prédio da entrada em 32352,32221,7 (duas chamas místicas). A chama de 32352,32221 leva ao **salão**
  (32249–32261, 32201–32208, andar 11); a de 32353,32223 leva ao **telhado** de espectadores (andar 8).
- Comando de GM: `/drome info` (rotação, modificadores, níveis, pontos, espera), `/drome reset` (tira a espera de 60 min),
  `/drome start <n>` (nível de início), `/drome points <n>` (soma pontos), `/drome mods lava,roots` (troca os
  modificadores da rotação atual), `/drome close` (fecha a rotação atual e passa para a próxima).

## 1. Salão, NPC e placar

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 1 | Entrar pela chama de 32352,32221,7 | Chega ao salão (andar 11), ao lado da chama de volta | |
| 2 | Olhar o salão | Alavanca em 32257,32202; Lorenzo atrás do balcão (32251,32207); placar ("arena leaderboard") em 32260,32202 | |
| 3 | Pisar numa das chamas do corredor norte (32255/32256,32198) sem luta | Volta para 32255,32201 com a mensagem "Use the lever to start a Tibiadrome fight..." | |
| 4 | Usar o placar | Janela com a rotação, tempo até a próxima, os 2 modificadores e o ranking (vazio no início) | |
| 5 | Lorenzo: `hi`, `information`, `level`, `starting level`, `drome points`, `trade`, `phants`, `attires` | Respostas da TibiaWiki (Emilio); `trade` lista os 18 prêmios e preços | |
| 6 | `/drome start 12`; Lorenzo: `starting level`, `yes`, `yes`, `yes` | 12 → 7 → 2 → "I can't lower your level any further!" | |
| 7 | `/drome points 300`; Lorenzo: `arena badge replica`, `yes` | Item na Store inbox; sobram 50 pontos. Pedir de novo: "For 250 drome points..." | |

## 2. Entrada pela alavanca

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 8 | Personagem nível < 50 usa a alavanca | Cancela: "needs at least level 50" | |
| 9 | Conta free usa a alavanca | Cancela: "needs a Premium account" | |
| 10 | Party: um membro (não líder) usa a alavanca | Cancela: "Only the leader of your party..." | |
| 11 | Party com níveis fora do alcance de shared XP (ex.: 50 e 100) | Cancela: "level range of a shared experience party" | |
| 12 | Solo nível 50+ Premium usa a alavanca | Vai para a arena (32255,32187,11); mensagem com onda inicial e modificadores; alavanca muda de lado | |
| 13 | Party de 2 a 5 no salão; líder usa a alavanca | Todos os membros que estão no salão entram juntos | |
| 14 | Outro grupo usa a alavanca com a luta em andamento | Cancela: "There is already a group fighting..." | |

## 3. Ondas

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 15 | Esperar | "Wave N starts in 8 seconds", depois "Wave N! Defeat all creatures within 120 seconds" | |
| 16 | Contar os monstros | 1 jogador: 4; 2: 8; 3: 11; 4: 14; 5: 17. Só Domestikion, Hoodinion, Mearidion, Murmillion e Scissorion | |
| 17 | Olhar a vida de um monstro (onda 1) | Base × 1,039 (ex.: Murmillion 1142, Domestikion 779) | |
| 18 | `/drome start 49`, entrar e olhar a vida (onda 50) | Base × 1,039^50 ≈ 6,77 × (Murmillion 7.450) | |
| 19 | Matar todos | "Wave N beaten!"; 8 s depois começa N+1; `/drome info` mostra drome level e nível de início = N | |
| 20 | Deixar o tempo da onda acabar | "The wave was not beaten in time. The fight is over."; volta ao salão | |
| 21 | Ver o visual dos monstros | Looktypes 1422–1426 (Domestikion a Scissorion, em ordem alfabética) são `ASSUMED(12.70)`: anotar qual aparece e comparar com a TibiaWiki | |

## 4. Regras dentro da arena

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 22 | Usar poções de vida/mana | A quantidade não diminui | |
| 23 | Usar runa (ex.: SD) e atacar com flechas/virotes | Runa e munição não diminuem | |
| 24 | Magia com custo de soul | Cancela ("Sorry, not possible.") | |
| 25 | Treinar skill/magic level na arena | Sem progresso de skill nem de ML | |
| 26 | Matar monstros | Sem XP; stamina não cai | |
| 27 | Em grupo, atacar outro membro | Sem dano | |
| 28 | Deixar a vida chegar a 0 | Não morre: sai da luta, volta ao salão com a vida e a mana da entrada, sem perda | |
| 29 | Sair pela chama de um canto da arena ou subir a escada | Sai da luta (mensagem "You have left..."), volta ao salão | |
| 30 | Deslogar na arena e logar de novo | Está no salão; luta encerrada para ele | |
| 31 | Tentar a alavanca logo depois de sair | Cancela: "has to wait 60 more minutes"; `/drome reset` libera | |
| 32 | Depois de sair, `/drome info` | Nível de início = o anterior − 5 (mínimo 0) | |

## 5. Modificadores (usar `/drome mods <a>,<b>` para cada par)

| # | Modificador | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 33 | `somersault` | Monstros corpo a corpo às vezes (15% por golpe) aparecem ao lado do jogador mais distante | |
| 34 | `goingdown` | Ao matar, quem deu o último golpe e quem está a 1 sqm dele perdem 40% da vida atual | |
| 35 | `corpses` | Monstro explode ao morrer: quem está a 1 sqm perde 25% da vida atual | |
| 36 | `escalated` | Monstro abaixo de 25% da vida bate como 5 ondas acima (≈ 21% mais) | |
| 37 | `lava` | A cada 15 s, 100 casas piscam por 3 s; quem fica nelas perde 60% da vida atual | |
| 38 | `beam` | Idem; quem fica é levado a um ponto aleatório da arena | |
| 39 | `tanked` | Idem; quem fica fica bêbado 10 s e recebe 10% mais dano | |
| 40 | `sorrow` | Sementes a cada 20/17/14/11/8 s (por nº de jogadores); pisar some com ela; senão em 6 s todos ficam com medo 2 s (+15% de dano) | |
| 41 | `roots` | Idem; todos presos 3 s (+25% de dano) | |
| 42 | Vários Domestikions vivos | Dano dos monstros maior com cada Domestikion (`ASSUMED(12.70)`: +10% cada) | |

## 6. Fim da rotação

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 43 | Com 1 a 3 personagens tendo vencido ondas, `/drome close` | Log: "rotation #n closed: X participant(s)". Online recebem mensagem com posição, pontos (10 × drome level), poções na Store inbox e, no top 5, o título | |
| 44 | Personagem offline que participou loga | Recebe a mesma mensagem e os prêmios no login | |
| 45 | `/drome info` depois do fechamento | Drome level 0; nível de início − 5 | |
| 46 | Cyclopedia → títulos (relogar) | "Reigning Drome Champion" para o top 5, até o fim da rotação seguinte | |
| 47 | Highscores → "Drome Score" | Lista com a soma dos drome levels alcançados | |
| 48 | Placar do salão | Ranking da nova rotação vazio; modificadores trocados | |
| 49 | `/drome start 99`, vencer a onda 100 | Título "Bringer of Rain" | |
