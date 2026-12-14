---
tipo: analise
status: ponto-no-tempo
area: update-1540
versao: "15.40"
---

# Update 15.40 (Winter Update 2026): mudanças e pacotes

> **Ponto no tempo (2026-12-01): não editar.** O andamento atual está em `docs/projeto/pendencias-1540.md`; a seção 5 ("Andamento") aqui é histórica.

Levantamento de 2026-12-01. O update saiu em 2026-11-30. **Nenhum código foi alterado e nada foi testado com tráfego
real.**

- Pacotes: `D:\OT SERVER\PARSE-CLIENT\pacotes 1540` (extraídos do `client.exe` 1540). Os ligados ao update estão
  copiados em `D:\OT SERVER\PARSE-CLIENT\pacotes-update-1540`.
- Comparação: leitura do código do OTClient (`src/client`). Não há um cliente 15.25 extraído, então **"diferente do
  OTClient" não prova que a mudança nasceu na 15.40**.
- Notas oficiais (tibia.com) não puderam ser lidas. As regras vêm de sites de terceiros (fim do arquivo).

## 1. O que mudou no jogo

### Daily Reward e áreas de descanso
- Ciclo de 7 dias com um clique (Free / Premium): 1) 2/4 Cosmetic Tokens; 2) 1/2 Prey Wildcards; 3) Temporary Temple
  Teleport Scroll; 4) XP Boost 30 min 10%/25%; 5) 3/6 Cosmetic Tokens; 6) 1/2 Prey Wildcards; 7) XP Boost 30 min
  20%/50%.
- Streak: até +7% (1 por dia) ligado a XP de weapon proficiency em dobro. As fontes divergem entre "chance" e "bônus".
- Áreas de descanso sem streak: Free regenera HP e mana; Premium também soul e stamina.
- XP boost diário soma o percentual com o da Store.
- Reroll diário de Bounty continua sendo resgatado na Task Board (voltou atrás do test server).
- Calendário de aniversário (1/12 a 7/1): 38 presentes diários, +1% de XP cada (até 30%) até 15/1/2027.

### Cosmetic Tokens e Store
- Presos ao personagem; 1 token = 1 coin em outfits, montarias, decorações, móveis e hireling dresses.
- Exercise weapons diárias de 50 cargas saíram; Prey Wildcards semanais subiram (uma fonte só).

### Task Board
- **Elite Bounty**: liga/desliga (inclusive depois do reroll). Alvo causa +75% e recebe -25% de dano (versões de teste:
  +100%/-50%). +100% XP, Dust (1/10/30/60 por dificuldade; Premium segundo uma fonte) e **Elite Bounty Points**.
- **Platinum**: recompensa 8x; chance progressiva por criatura rejeitada, com ícone de escudo.
- Níveis: Adept 30, Expert 150, Master 400.
- Loja de Elite: até 50 promotion points; Talisman nas Weekly Kill Tasks (2.500); teto de reroll 10 → 20 (1.000).
- Ícone de bestiário completo nas tarefas Bounty e Weekly.

### Roda do Destino, Gem Atelier e Fragment Workshop
- Fim da afinidade de domínio e da Vessel Resonance: qualquer gema entra em qualquer slot da qualidade dela.
- 8 slots de gema, liberados por 8 perks Gem Vessel (+1 dano e cura cada). Ordem: lesser, regular, greater, lesser,
  greater, regular, greater, greater.
- 4 perks Revelation Mastery (125 pontos para a Revelation do domínio).
- **Reshape** (Premium, em templo): 125k + 1 lesser fragment; 1kk + 2 lesser; 5kk + 3 greater. Pode manter o mod atual.
- Fragment Workshop: cada grau dá +5 HP, +5 mana, +5 cap. 4 supreme mods novos por vocação.
- Teto de resistência elemental de gemas 30% (por elemento ou total: fontes divergem).
- Roda, Atelier e Workshop em qualquer protection zone.

### Combate, interface e conveniências
- **Mira de magias**: waves e beams pela direção, alvo ou cursor, sem alvo; "Cast on Self" em algumas; diagonal vira
  leste ou oeste.
- Stash: fechar o Market volta para o Stash; busca, ordenação e filtros persistem; filtros de Weekly Delivery e
  imbuement; tooltip com preço de NPC e de mercado.
- Mapa: "Add marker on this tile" no clique direito, atalho "Minimap: Create Mark", 20 ícones novos.
- Weapon proficiency: Emael troca 20 lesser ou 4 regular catalysts por 1 greater.
- Shield Slam e Shield Bash usam o elemento da arma (uma fonte).

### Conteúdo
- Quests Banner's Return (Onyx Massif, Red Gullet) e I Smell a Rat (Rattica, Ratlantis).
- Bosses Archfoe com dificuldade ajustável e pity no primeiro drop; The Greedking e três aristocratas.
- Botas/legs Corrupted Moonsilver (nível 700), Rat Claws, anéis da Gullet, outfit Omega Knight, 3 montarias
  Ratmobile; cerca de 84 itens, 17 criaturas e 13 achievements. Vêm pelos assets e pelo servidor.

## 2. Pacotes

Notação: `S→C` servidor para cliente. `{}` é repetido; `[]` é condicional.

### 2.1 Roda e gemas: o formato atual quebra

| Pacote | Cliente 15.40 | OTClient hoje |
|---|---|---|
| S→C 0x5F SKILLWHEEL, gemas equipadas | `u8 máscara` + `u16` por bit ligado (8 slots, bit 7 primeiro) | `u8 n` + n `u16` |
| idem, gema revelada | `u16 id, bool locked, u8 qualidade, u8 mod1, [u8 mod2 se 1 ou 2], [u8 mod3 se 2]` | há um byte de **domínio** antes da qualidade |
| idem, final | termina nas duas listas de graus | lê ainda achievements |
| C→S 0x62 APPLYSKILLWHEEL | 36 `u16`, `u8 máscara`, `u16` por bit | 4x `u8 tem, [u16]` + `u8 0` |
| C→S 0xE7 GEMATELIER | ação 0: `u16`; 1: `u8`; **2: `u16, u8`**; 3: `u16`; 4: `bool, u8`; **5: `u16, u8`** | 0, 2, 3: `u16`; 1: `u8`; 4: `u8, u8`; sem 5 |
| S→C 0xC5 GEMATELIERGEMRESPONSE | `u8 tipo`; 0: `u16`; 1: `u8, u8, [u8], [u8]` (mesmo desenho dos mods de uma gema) | **sem leitura** |

Inferência (não confirmada): ações 2 e 5 e a resposta tipo 1 são o Reshape (oferecer e aceitar/manter).

Código: `parseOpenWheelWindow`, `sendApplyWheelPoints`, `sendWheelGemAction`, `modules/game_wheel`.

### 2.2 Task Board (0x5B / 0x5F)

| Parte | Cliente 15.40 | OTClient hoje |
|---|---|---|
| Bounty, cada criatura | `u8, u16, u16, u32, u32, u16, u16, u8, u8, bool, u16, bool, bool, u16` | `u8, u16, u16, u32, u8, u16, u8, u8` |
| Bounty, cabeçalho | `u8, u8, u8, bool`; talisman 4x `u16, bool, u16`; preferred `u8 {bool, u16, u16}`; **`u8`** | sem o `bool` e sem o `u8` final |
| Weekly, cada kill task | `u16, u16, u16, bool` | sem o `bool` |
| Weekly, resto | mesmos tamanhos | confere |
| Shop | tipos **5, 6 e 7 sem título/descrição**; 4 e 5 levam `u16`; depois `u32 preço, u8 estado` | tipo 5 lê título e descrição; 6 e 7 não existem |
| C→S 0x5F ação 2 (dificuldade) | `u8, bool` | só `u8` |
| C→S ação 12 (liberar slot) | não grava valor | grava `u16` |

Inferência: o `bool` da ação 2 e do cabeçalho é o modo Elite; os campos novos da criatura são Elite/Platinum; os
tipos 6 e 7 da loja são o Talisman semanal e o teto de reroll. Os nomes dos campos precisam de captura real ou de
leitura do uso no Ghidra.

### 2.3 Daily Reward, calendário e descanso

| Pacote | Cliente 15.40 | OTClient / fork hoje |
|---|---|---|
| S→C 0xE4, cada dia (free e premium) | `u8 n {u8 tipo ...}`, **sem byte de modo** | lê `u8 modo` antes |
| tipos | 1: `u16, string, u8`; 2: `u8`; 3: `u16, u16`; 4: `u8` | fork usa 1, 2, 3 antigo, 4 tokens, 5 reroll, 6 XP boost |
| S→C 0xE4, final | `u8 n {u32}`, `u16` | `u8 n {string, u8}`, `u8` |
| S→C 0xE2 | `bool, u32, u8, u8 pego, [string], u8 estado, [u32, u16 se estado 2], u16` | quase igual; conferir o estado quando já pego |
| S→C 0xA9 RESTINGAREASTATE | **só `bool`** | `u8, u8, string` (Canary envia assim) |
| S→C 0x5A REWARDMONTHDIALOG | `u8, u8, u8, u8 n { u8 m { s32, u8, string, u8 }, u8, u8, u8, bool, [u32] }` | **não existe** |
| C→S 0x5E REWARDMONTHCLAIM | `u8` | **não existe** |
| C→S 0xDA, 0xD8, 0xD9; S→C 0xDE, 0xE5 | mesmo desenho | confere |

Inferência: 0x5A/0x5E são o calendário de presentes (aniversário). Tipos 3 = XP boost (minutos, percentual).

### 2.4 Bosses, Store, recursos

| Pacote | Observação |
|---|---|
| S→C 0x2F / C→S 0xC2 BOSSDIFFICULTYSELECTION | sem leitura no OTClient; provável tela de dificuldade dos Archfoe. 0xC2: `u32, u8, [u16]`. 0x2F está como "revisar" |
| S→C 0xFC STOREOFFERS, C→S 0xFC, S→C 0xE1 | um `bool`/`u8` novo; detalhes em `dados-protocolo\store.md` (provável Cosmetic Tokens) |
| S→C 0xEE RESOURCEBALANCE | 32 bits para 0x1E-0x21, 0x3C, 0x50, 0x56-0x5A; resto `u64`. OTClient lê `u64` em 0x3C, 0x50, 0x58-0x5A. 0x58/0x59 são candidatos a Elite Bounty Points (não confirmado) |
| S→C 0x29 STASH, C→S 0x28 | `u16 n {u16, u32}` confere; filtros e preços novos parecem locais |

### 2.5 Outras diferenças, sem ligação confirmada com o update

- S→C 0xA1 PLAYERSKILLS: o export de `pacotes 1540` para no primeiro `u32`, mas o decompilado (`1406616a0.c`) continua
  (capacidade, ataque, defesa, resistências...) e bate com o OTClient e o Canary; só a lista `u8 n {u8, s16}` não é
  percorrida pelo cliente (o Canary manda 0). Conferido em 2026-12-13: [mini-janelas/skills-unjust](../funcionalidades/mini-janelas/skills-unjust.md).
- S→C 0xC4 WEAPONPROFICIENCY tem uma segunda lista; 0xBB SHAPEDPERKRESHAPEOFFERS (no OTClient 0xBB é Task Hunting).
- S→C 0x60 SPELLDATAMODIFICATION (`u16 n {u16, u8, s32}`) e 0x2E UNLOCKEDSPELLS: lidos desde 2026-12-13 (`parseSpellDataModification`, `parseUnlockedSpells`); o Canary envia o 0x2E e ainda não o 0x60.
- **Mira de magias**: não identifiquei o pacote. `TALK` (0x96) e `SETTACTICS` (0xA0) ficaram "somente opcode".
- Marcadores de mapa e filtros do Stash: nenhum pacote identificado.

## 3. O que já existe no fork e vai divergir

Daily Reward, Cosmetic Tokens e Task Board foram feitos antes, com formato próprio entre este cliente e o Canary
15.25. O desenho oficial 15.40 é diferente (itens 2.2 e 2.3). Qualquer mudança deve valer só para `>= 1540`, para não
quebrar o cliente 1525 em uso.

Para entrar como 1540 ainda faltam: assets em `data/things/1540`, o Canary aceitar a versão (`src/core.hpp`) e os
ajustes de login/Store de `dados-protocolo\comparacao_servidor.md`.

## 4. Ordem sugerida

1. Capturar nomes e sentido dos campos novos (Ghidra: Task Board, 0xA1, mira de magias).
2. Roda e Gem Atelier (maior quebra de formato; precisa de regra no servidor).
3. Daily Reward e descanso no formato oficial.
4. Task Board Elite/Platinum.
5. Calendário, dificuldade de boss, Store.
6. Itens só de cliente: Stash, marcadores, mira.

## 5. Andamento

### Assets 1540 (2026-12-01)

- `data/things/1540` e `data/sounds/1540` (adicionados pelo usuário) carregam: 1540 entrou na lista de versões
  (`modules/gamelib/game.lua`).
- A 15.40 inseriu uma lista de classes de monstro no campo 2 do `staticdata`; o cliente lê o formato novo quando a
  versão é `>= 1540` (`Staticdata1540` em `staticdata.proto`).
- Falta só o `assets.json.sha256` na pasta (aviso no log).
- O Canary continua recusando login com 1540.

### Roda e Gem Atelier: protocolo (2026-12-01)

Feito no C++, só para cliente `>= 1540` (1525 não muda):

- 0x5F lido sem domínio e com 8 encaixes. Chega ao Lua em `g_game.onDestinyWheelVessels` (`vessels` tem 8
  entradas, -1 é vazio; `gemDomain` fica 0).
- 0xC5 lido: `g_game.onGemAtelierGem(id)` e `g_game.onGemAtelierMods(quality, mods)`.
- Salvar: `g_game.sendApplyWheelVessels(pontos, vessels)`.
- `g_game.gemAction` nas ações 2 e 5 envia `u16, u8`.

A leitura foi testada reproduzindo um pacote montado por nós (`g_game.playRecord`). O **envio não foi testado** e nada
foi comparado com tráfego real.

### Roda e Gem Atelier: telas (2026-12-01)

`modules/game_wheel` passou a ser **só 15.40** (a pedido do usuário). Em servidor anterior o botão mostra um aviso.
Regras e pendências em `docs/referencia/catalogo-modulos.md`, seção "Wheel of Destiny".

## 6. Protocolo da Roda para o Canary (só OTClient, mesmos bytes do oficial)

Os bytes são os do cliente oficial 15.40; o sentido das ações é o que o OTClient usa.

**S→C 0x5F** (abrir a Roda), nesta ordem: `u32 playerId`, `u8 canView` (0 encerra aqui), `u8 changeState`,
`u8 vocação`, `u16 pontos`, `u16 pontos extras`, 36 `u16` (pontos por fatia, na ordem das fatias 1 a 36),
`u16 n` `{u16 itemId, u8 pontos}` (scrolls), `u8 monk`, `u16 pontos da Hunting Task Shop`, `u8 máscara` (bit 7 = encaixe 1;
um `u16` com o id da gema por bit ligado, na ordem), `u16 n` gemas `{u16 id, u8 travada, u8 qualidade, u8 mod1, [u8 mod2 se
qualidade 1 ou 2], [u8 mod3 se qualidade 2]}`, `u8 n` `{u8 mod, u8 grau}` (básicos), `u8 n` `{u8 mod, u8 grau}`
(supremos). **Não há domínio, nem byte de achievements no fim.**

**C→S 0x62** (aplicar): 36 `u16`, `u8 máscara`, um `u16` por bit ligado (mesma ordem de 0x5F).

**C→S 0xE7** (`gemAction`): `u8 ação` e, conforme a ação: 0 destruir `u16 gem`; 1 revelar `u8 qualidade`; 2 **Reshape**
`u16 gem, u8 mod (0..2)`; 3 travar ou destravar `u16 gem`; 4 melhorar grau `bool supremo, u8 posição`. A ação 5 não é usada.

**Encaixes**: oito, nas qualidades `{0,1,2,0,2,1,2,2}`. O enésimo perk Gem Vessel completo (fatias 5, 7, 10, 15, 22,
27, 30, 32) abre o enésimo encaixe; cada perk completo dá +1 de dano e cura. Revelation Mastery (fatias 9, 17, 20, 28)
soma 125 pontos ao Revelation Perk do domínio (TL, TR, BL, BR). O grau desbloqueado de um mod vale sempre.

**Magias por par de fatias** (iguais em todas as vocações): spell_1 em 6 e 21, spell_2 em 8 e 29, spell_3 em 11 e 26,
spell_4 em 13 e 24, spell_5 em 16 e 31. Os augments de cada vocação e seus efeitos estão em `modules/game_wheel/classes/perks.lua`
(copiados do planner oficial). O Canary 15.25 tem spell_2 e spell_4 em fatias diferentes e vários augments antigos
(Chivalrous Challenge, Sharpshooter, Swift Foot, Sap Strength, Magic Shield, Nature's Embrace, Sweeping Takedown) que
saíram; entraram Shield Slam, Ethereal Barrage, Divine Barrage, Focus Spells, Special Spells, Death Echo, Forked Spells,
Chained Penance, Thousand Fist Blows. Lifeleech nas fatias 3, 18, 25 e 35; manaleech em 2, 12, 19 e 34.

**Limites do planner oficial:** recuo de cooldown de magia no máximo 50%; resistência de gemas no máximo 30% somada;
alcance de magia no máximo 10; alvos de cadeia no máximo 12.

## Fontes

- [TibiaMonk: Winter Update 2026](https://www.tibiamonk.com/en/info/winter-update-2026)
- [TibiaRoute: Winter Update 2026](https://tibiaroute.com/news/Winter-Update-2026-9067-Rhob)
- [TibiaRoute: Gems Polished Up](https://tibiaroute.com/news/Gems-Polished-Up-9030-yJge) (prévia, pode estar desatualizada)
- [tibia.gg: guia do update](https://tibia.gg/en/articles/winter-update-2026-guide) (parte lida só em resumo)
- [tibia.gg: Task Board](https://tibia.gg/en/articles/task-board)
- [tibia.gg: Update 15.40](https://tibia.gg/en/wiki/update-15-40-bc14e9)
- [TibiaRealm: Elite Bounty](https://tibiarealm.com/materias/elite-bounty-tasks-get-their-own-points-and-bring-the-bounty-talisman-to-weekly-tasks)
- [MMOHuts](https://mmohuts.com/news/tibias-winter-update-2026-adds-new-quests-elite-bounties-and-anniversary-rewards)
