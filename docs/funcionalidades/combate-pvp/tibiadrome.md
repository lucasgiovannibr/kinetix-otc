---
tipo: analise
status: em-andamento
area: combate-pvp
versao: "15.40"
---

# Tibiadrome (B12): análise e plano

Feito em 2026-12-08. Análise e, no mesmo dia, implementação no Canary local (seção 7). No cliente, só a coluna "Score"
da categoria Drome Score no ranking (`modules/game_highscore/game_highscore.lua`). Roteiro de teste em jogo:
[tibiadrome-roteiro-teste.md](tibiadrome-roteiro-teste.md).

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| tibia.com, manual 5.3.14 | sem data (texto da 12.70) | regras gerais, número de monstros por jogador, 9 modificadores, fim de luta, prêmios |
| TibiaWiki "Tibiadrome" (lida em 2026-12-08) | 12.70 (Summer Update 2021), rotação atual #141 | vida dos monstros, **2 modificadores por rotação**, grupo só dentro do alcance de Shared XP, tabela de prêmios por drome points, desempate, sorteio limitado a 50 poções |
| tibia.com Highscores (lido em 2026-12-08) | atual | categoria 14 "Drome Score", coluna "Score" |
| Cliente oficial 15.40 (`client.en.qm`, `pacotes 1540`) | 15.40 | nenhum texto nem pacote próprio do Tibiadrome: o placar do jogo é um objeto no salão, e o resto usa sistemas comuns (highscores, títulos, condições) |

Divergência: o manual fala em "vários modificadores sorteados a cada round"; a TibiaWiki, mais nova, diz que dois
modificadores são sorteados no início da rotação e valem em todas as ondas e mundos. Seguir a TibiaWiki.

## 2. Como funciona no oficial

- Entradas por teleporte (cabeça de demônio) em Thais, Edron, Rathleton, Ankrahmun e Kazordoon, perto das Duelling Arenas.
  Só Premium luta; free e Premium assistem do telhado.
- 1 a 5 jogadores de nível 50+, todos dentro do alcance de Shared XP. Só um grupo por drome.
- Ondas sem fim de 120 s, com 8 s de preparação; monstros por grupo: 4, 8, 11, 14, 17.
- Monstros só do drome, vida = vida base × 1,039^onda: Domestikion 750 (apoio, buff que acumula), Hoodinion 800 (à
  distância, área), Mearidion 850 (à distância, alvo único), Murmillion 1100 (tanque), Scissorion 950 (dano alto corpo a corpo).
- Modificadores (2 por rotação): Somersault, Going Down With Me, Exploding Corpses, That Escalated Quickly, The Floor is
  Lava, Beam me Up!, Tanked Up, Sown Sorrow, Bad Roots (valores no manual e na TibiaWiki).
- Dentro: sem morte (sem perda de XP, skill, itens ou bênçãos), poções, runas, flechas e virotes não gastam, sem ganho de
  XP/skill, sem gasto de stamina, magias com soul desligadas, sem PvP, familiar e Chivalrous Challenge permitidos; XP Boost
  não corre.
- Nível de início e drome level: cada onda vencida sobe os dois em 1; grupo começa pelo menor nível de início; sair da luta
  tira 5 do nível de início; NPC baixa 5 a pedido; fim da rotação zera o drome level e tira 5 do nível de início.
- Fim da luta: onda não vencida em 120 s, todos mortos ou saída pelo teleporte; volta ao salão com a vida e a mana da
  entrada; 60 min sem lutar de novo.
- Rotação de 2 semanas, troca no server save de quarta-feira alternada.
- Prêmios: drome points = 10 × drome level (exige ao menos uma onda vencida), trocados no NPC (tabela na TibiaWiki, de
  250 a 12.500); top 5 recebe o título "Reigning Drome Champion" até o fim da rotação seguinte; poções: 3 (1º a 5º), 2 (6º a
  10º), 1 (11º a 20º) e sorteio de 20% dos demais (até 50), com chance pelo drome level; empate desempatado pela menor XP
  ao atingir o drome level.
- Placar no salão e no site; o Highscores soma todos os drome levels já alcançados.

## 3. Protocolo

Nada próprio. Usa: 0xB1 Highscores (categoria Drome Score), títulos de personagem, condições (bêbado, medo, raiz),
efeitos e textos comuns. Nenhum `ASSUMED(15.40)` necessário.

## 4. Diferenças (nosso × oficial)

| Parte | Canary | Cliente |
|---|---|---|
| Mapa | o `otservbr.otbm` tem o drome de **Thais** completo (salão, arena, telhado); Edron, Rathleton, Ankrahmun e Kazordoon só a entrada | nada a fazer |
| Arena, ondas, monstros, modificadores, regras internas | **2026-12-08:** feito (seção 7) | nada a fazer |
| Rotação, drome level, nível de início, drome points | **2026-12-08:** feito (KV `tibiadrome` + tabelas `tibiadrome_scores`/`tibiadrome_rewards`) | nada a fazer |
| Poções de prêmio (concoctions) | existe e confere: Strike +5% de crítico, Charm +5%, Resilience e Amplification 8%, Kooldown-Aid, Stamina Extension, Wealth Duplex, Bestiary Betterment; 1 h de duração, 24 h de espera (`tibiadromeConcoction*` no config) | já mostra |
| Título "Reigning Drome Champion" | **2026-12-08:** `player_title.cpp` lê `champion-until` do KV (top 5, até o fim da rotação seguinte) | já mostra |
| Título "Bringer of Rain" | **2026-12-08:** liberado ao vencer a onda 100 (KV `max-wave`) | já mostra |
| Highscores "Drome Score" | **2026-12-08:** categoria 12 lista `players.drome_score` (soma dos drome levels alcançados) | coluna era "Points"; **2026-12-08:** "Score", como no tibia.com |

## 5. Etapas (marcar [x] ao fazer)

- [x] Ler manual, TibiaWiki e highscores do tibia.com; conferir pacotes, cliente e Canary.
- [x] Cliente: coluna "Score" na categoria Drome Score.
- [x] Mapa: conferido lendo o `otservbr.otbm` (script em Python, sem editor): Thais completo; os outros 4 só a entrada.
- [x] Canary, dados: 5 monstros do drome com vida base e papel da seção 2; NPC Lorenzo no salão de Thais (baixar nível
      de início, loja de drome points).
- [x] Canary, sistema (Lua com KV e tabelas próprias): entrada pela alavanca com checagens (nível 50, Premium, Shared XP,
      60 min), ondas com 120 s + 8 s, escala 1,039^onda, regras internas (sem morte, consumíveis grátis, sem XP/stamina/
      soul/skill, sem PvP), fim de luta e volta ao salão.
- [x] Canary: os 9 modificadores e o sorteio de 2 por rotação.
- [x] Canary: rotação de 2 semanas, drome points, top 5 com título, distribuição e sorteio de poções, placar do salão e
      categoria Drome Score preenchida.
- [x] Roteiro de teste em jogo: [tibiadrome-roteiro-teste.md](tibiadrome-roteiro-teste.md).
- [ ] Rodar o roteiro em jogo.
- [ ] Mapa dos outros 4 dromes (salão e arena) no editor de mapa; depois, só acrescentar um bloco em `Tibiadrome.DROMES`.

## 6. Pontos em aberto

- A TibiaWiki de cada monstro (lida em 2026-12-08) só traz vida, elementos de ataque, "vê invisível" e "imune a
  paralisia"; dano, alcance, velocidade, looktype e o tamanho do buff do Domestikion não são publicados. Ficaram como
  `ASSUMED(12.70)` nos arquivos dos monstros e em `Tibiadrome.DAMAGE_GROWTH`/`DOMESTIKION_BUFF`.
- Fórmula exata do sorteio de poções: só se sabe que pesa o drome level; usamos sorteio sem reposição com peso = drome level.
- Raio das explosões de Going Down With Me e Exploding Corpses: `ASSUMED(12.70)` 1 sqm.
- Drome level: tratado como a maior onda vencida na rotação (o grupo que começa no nível de início 40 e vence a onda 41
  fica com drome level 41). Highscores: soma dos drome levels de todas as rotações (cada nível novo soma 1).
- "Sair da luta tira 5 do nível de início": aplicado em qualquer fim de participação (tempo esgotado, derrota, saída).

## 7. Implementação no Canary (2026-12-08)

Pasta do servidor `D:\OT SERVER\meu-server\canary\canary-main`, com os mesmos arquivos no fork `D:\canary-fork\canary`.

| Arquivo | O que faz |
|---|---|
| `data/libs/systems/tibiadrome.lua` | Regras (constantes oficiais e suposições), rotação (#141 = 2026-11-25, 14 dias, no horário do server save), KV do jogador (`rota`, `drome-level`, `start-level`, `points`, `cooldown`, `max-wave`, `champion-until`, `fighting`), luta (ondas, tempo, vida, dano, sem PvP), os 9 modificadores (sorteio determinístico de 2 pelo número da rotação), fechamento da rotação e entrega dos prêmios |
| `data/scripts/systems/tibiadrome.lua` | Boot (alavanca criada em 32257,32202,11; chamas salão→arena sem destino; placar 23548; NPC), checagem da rotação a cada minuto, alavanca, placar, sementes, zona da arena (sair encerra), eventos dos lutadores (dano, mana, sem morte, logout), morte dos monstros, login (premios pendentes), comando `/drome` de GOD |
| `data-otservbr-global/monster/tibiadrome/*.lua` | Domestikion, Hoodinion, Mearidion, Murmillion, Scissorion (XP 0, sem loot, sem corpo) |
| `data-otservbr-global/npc/lorenzo.lua` | Diálogo do Emilio na TibiaWiki; troca de pontos pelos 18 prêmios (itens na Store inbox, Phant, Lion of War) |
| `data-otservbr-global/migrations/65.lua`, `schema.sql` | `players.drome_score`, `tibiadrome_scores` (drome level e XP ao atingi-lo, por rotação), `tibiadrome_rewards` (prêmios pendentes) |
| `data/scripts/actions/items/potions.lua` | Poções não gastam na luta |
| `data/events/scripts/player.lua` | Sem ganho de skill/ML na luta |
| `src/creatures/combat/spells.cpp` | Runas não gastam e magias com soul canceladas na luta (KV `fighting`) |
| `src/items/weapons/weapons.cpp` | Munição não gasta na luta |
| `src/game/game.cpp` | Categoria "Drome Score" na lista e na consulta (`drome_score`) |
| `src/creatures/players/components/player_title.cpp` | "Reigning Drome Champion" e "Bringer of Rain" |

Sem XP, stamina e XP Boost: os monstros dão 0 de experiência, e o Canary só gasta stamina e XP Boost quando há XP.
O telhado (espectadores) já existe no mapa (chama de 32353,32223,7).

Looktypes: 1422 a 1426 (em ordem alfabética, `ASSUMED(12.70)`): são os únicos ids de criatura do `appearances.dat` sem uso
logo depois do Phant (1417) e do Carnisylvan (1418–1419), também da 12.70; 1420 e 1421 não existem no appearances.

**Testado (2026-12-08):** compilado (`D:\canary-build-compilar.cmd`), instalado com backup em
`backup-exe/2026-12-08-tibiadrome/` (originais dos arquivos em `D:\OT SERVER\backup\tibiadrome-2026-12-08\`), servidor
subido: migration 65 aplicada (tabelas e coluna conferidas no banco), log com `[Tibiadrome] rotation #141; modifiers:
tanked, somersault` e nenhum aviso (alavanca, chamas, placar, NPC e monstros carregados). **Não testado em jogo**: falta
rodar o [roteiro](tibiadrome-roteiro-teste.md).
