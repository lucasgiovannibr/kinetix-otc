---
tipo: analise
status: em-andamento
area: combate-pvp
versao: "15.40"
---

# Tibiadrome (B12): análise e plano

Feito em 2026-12-08. Análise; a única mudança de código é a coluna "Score" da categoria Drome Score no ranking do
cliente (`modules/game_highscore/game_highscore.lua`), conferida só por leitura (não testada em jogo).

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
| Arena, ondas, monstros, modificadores, regras internas | não existe (nenhum monstro, NPC ou script; o mapa ainda precisa ser conferido no editor) | nada a fazer |
| Rotação, drome level, nível de início, drome points | não existe (sem tabela nem storage) | nada a fazer |
| Poções de prêmio (concoctions) | existe e confere: Strike +5% de crítico, Charm +5%, Resilience e Amplification 8%, Kooldown-Aid, Stamina Extension, Wealth Duplex, Bestiary Betterment; 1 h de duração, 24 h de espera (`tibiadromeConcoction*` no config) | já mostra |
| Título "Reigning Drome Champion" | cadastrado, mas a checagem do top 5 é `todo` em `player_title.cpp` | já mostra |
| Highscores "Drome Score" | categoria 12 cadastrada, sem pontuação | coluna era "Points"; **2026-12-08:** "Score", como no tibia.com |

## 5. Etapas (marcar [x] ao fazer)

- [x] Ler manual, TibiaWiki e highscores do tibia.com; conferir pacotes, cliente e Canary.
- [x] Cliente: coluna "Score" na categoria Drome Score.
- [ ] Mapa: conferir no editor se o mapa do Canary tem os 5 dromes (salão, telhado, escada, arena); se não, montar um.
- [ ] Canary, dados: 5 monstros do drome com vida base e papel da seção 2; NPC do salão (baixar nível de início, loja de
      drome points).
- [ ] Canary, sistema (Lua com storage e tabela própria): entrada pela alavanca com checagens (nível 50, Premium, Shared XP,
      60 min), ondas com 120 s + 8 s, escala 1,039^onda, regras internas (sem morte, consumíveis grátis, sem XP/stamina/
      soul), fim de luta e volta ao salão.
- [ ] Canary: os 9 modificadores e o sorteio de 2 por rotação.
- [ ] Canary: rotação de 2 semanas, drome points, top 5 com título, distribuição e sorteio de poções, placar do salão e
      categoria Drome Score preenchida.
- [ ] Roteiro de teste em jogo.

## 6. Pontos em aberto

- Valores exatos de dano e magias dos 5 monstros e o tamanho do buff do Domestikion não estão no manual; buscar na
  TibiaWiki de cada monstro antes de criar.
- Fórmula exata do sorteio de poções (só se sabe que pesa o drome level).
- O Highscores do tibia.com mostra a soma de drome levels; conferir se o Canary deve gravar a soma ou o recorde.
