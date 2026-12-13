---
tipo: analise
status: em-andamento
area: combate-pvp
versao: "15.40"
---

# Tipos de mundo: regras oficiais e suporte no Canary

Bloco B6 de [blocos.md](blocos.md), com o que é específico de caveira em [caveiras.md](caveiras.md). Feito em 2026-12-08
(tibia.com e Fandom). **Só pesquisa e leitura de código**, nada alterado, nada testado em jogo.

**Objetivo do usuário:** o Canary deve aceitar **todos** os tipos de mundo oficiais, escolhidos no `config.lua`
(`worldType`), cada um com as regras do oficial.

## 1. Fontes

| Fonte | Data / versão | O que deu |
|---|---|---|
| Manual 5.3 Combat (PDF local) | 2025+ (cita Monk) | Optional, Open, Hardcore, Retro Hardcore; caveiras; logout/PZ |
| Manual 2 "Setting Up the Game" (`section=starting`) | atual | Descrição curta de cada tipo |
| Manual 3.5 "Combat Controls" (`section=interface`) | atual | Secure mode, Expert Mode, punho vermelho fixo no Hardcore |
| Manual 5.1.11 "Death" (`section=characters`) | atual | Penalidade de morte, itens, bênçãos, Twist of Fate, Adventurer's Blessing, fair fight, Death Redemption |
| Manual 5.2 e 5.8.4 (`section=world`, `section=guilds`) | atual | Sem PvP em Rookgaard/Newhaven; guerra de guild |
| FAQ tibia.com `entryid=100` (Retro Open) e `101` (Retro Hardcore) | sem data | Regras dos dois retro |
| Lista de mundos tibia.com | 2026-12-08 | Optional 38, Open 34, Retro Open 13, Retro Hardcore 3, Hardcore 2 (Zuna, Zunera; experimentais) |
| Fandom: `Game_Worlds`, `Open_PvP` (seção Retro Open), `Optional_PvP`, `Hardcore_PvP`, `Retro_Hardcore_PvP`, `Skull_System`, `Death`, `Protection_Zone_Block`, `War_System` | lidas em 2026-12-08 | Detalhes que o tibia.com não traz (marcados "Fandom" abaixo) |
| Fandom: notas de update 10.00 (05/06/2013), 10.37 (12/03/2014), 10.53 (26/08/2014), 10.73 (20/01/2015), 11.44.5516 | históricas | Quando cada regra nasceu |
| Canary fork `D:\canary-fork\canary` (`bc7b75592`) | protocolo 15.40 | Como cada `worldType` é tratado hoje |

Não lidos: notícias do tibia.com (403 para leitura automática) e TibiaWiki BR (verificação anti-robô da Cloudflare; não foi
contornada). Páginas da Fandom inexistentes: `Unjustified_Points`, `Expert_Mode`, `Fair_Fight_Rules`.

Regra de uso: tibia.com vale mais que Fandom. Onde discordam, fica o tibia.com e a divergência é anotada.

## 2. Regras oficiais por tipo de mundo

Legenda: **—** = nenhuma fonte fala; *(ASSUMED)* = deduzido, a confirmar.

### 2.1 Quem ataca quem

| Regra | Optional | Open | Retro Open | Hardcore | Retro Hardcore |
|---|---|---|---|---|---|
| PvP livre | não: só em guerra de guild | sim, com caveiras | sim, com caveiras | sim, sem restrição | sim, sem restrição |
| Nível mínimo para atacar | — | 8 | 8 *(ASSUMED)* | 8 | 8 *(ASSUMED)* |
| Proteção após login | 10 s (todas) | | | | |
| Rookgaard e Newhaven (até 8) | sem PvP em todos os tipos | | | | |
| Dano em PvP | 50% (todas), exceto contra caveira preta = 100% | | | | |
| Summons em PvP | não atacam nem são atacados (contam como jogador; Fandom) | normal | normal | normal | normal |
| Party e guild se ferem | não (todas), salvo friendly fire. Hardcore: não dá para mirar no aliado, mas área fere (Fandom) | | | | |
| Treina skill atacando jogador | não, na guerra | — | — | — | — |
| Curar monstro selvagem | não (Fandom) | não | — | não (desde 10.00) | — |
| Curar, de dentro da PZ, quem ataca unjustified | — | **não** (desde 10.73) | — | — | — |

### 2.2 Caveiras e kills

| Regra | Optional | Open | Retro Open | Hardcore | Retro Hardcore |
|---|---|---|---|---|---|
| Sistema de caveiras | não (nem verde) | sim | sim | não | não |
| Caveiras existentes | — | branca, amarela, laranja, vermelha, preta | branca, **verde**, vermelha, preta (amarela e laranja: —) | nenhuma | nenhuma |
| Branca | — | atacar não marcado | **só por usar Paralyse** | — | — |
| Verde | — | removida em 2013 | membros da party; matar verde é justificado; atacar verde não dá PZ block | — | — |
| Quem é punido por morte | — | até 5 com dano nos últimos 5 min; fração; teto de 5 kills somados (desde 10.53); assisted conta | **só 2**: mais dano e golpe final, kill inteiro cada | — | 2 identificados, só para o PZ |
| Apoio (cura, bloqueio) | — | dá pontos | **não pune** | — | sempre permitido |
| Vermelha | — | 3–5 / 24 h, 5–9 / 7 d, 10–19 / 30 d; 30 dias | 3 / 24 h, 5 / 7 d, 10 / 30 d | — | — |
| Preta | — | 6+ / 24 h, 10+ / 7 d, 20+ / 30 d; 45 dias | 6 / 10 / 20 | — | — |
| XP por matar jogador | não (manual 5.1) | não | não | não (já teve; Fandom) | **sim** (2.6) |
| Bosses de Killing in the Name of | — | — | 1 vez a cada 22 h (10.73) | — | — |

### 2.3 Logout, PZ e campos

| Regra | Optional | Open | Retro Open | Hardcore | Retro Hardcore |
|---|---|---|---|---|---|
| Logout block | 60 s após a última violência (geral) | | | | |
| PZ após kill | — | 15 min (renova se houver violência no último minuto) | 15 min para os 2 matadores; 1 min para os outros com dano | — | 15 min para os 2; 1 min para os outros |
| Revidar dá PZ block | — | não | **sim** (atacante ou defensor) | **sim** (não dá para revidar e entrar na PZ; Fandom) | sim |
| Atacar membro da party | sem PZ block | | | | |
| Guild em guerra | atacar dá PZ block; quem revida também (Fandom) | | | | |
| Campo fere o criador | **não** | — | — | sim | sim |
| Campo de jogador | pisa sem efeito ("puff"), cor diferente; Magic Wall e Wild Growth amarelos (10.00) | fere | fere só nos primeiros 5 s | fere sempre | fere só nos primeiros 5 s |
| Criar campo dá PZ e logout block | — | sim (field runes) | sim | — | sim |
| Área fere todos no sqm | — | — | sim | — | sim |
| Atirar e curar através de Magic Wall alheia | — | sim, se você não tem moldura amarela (10.00) | — | sim, mesma regra | parede bloqueia todos os tiros, inclusive os seus; Magic Wall não conta como ataque |
| Empilhar Magic Wall e Wild Growth | — | — | — | — | **não** |

### 2.4 Movimento, modos e visual

| Regra | Optional | Open | Retro Open | Hardcore | Retro Hardcore |
|---|---|---|---|---|---|
| Atravessar jogadores | sim; não atravessa inimigos de guerra e seus summons | sim | **não** ("sem ghosting/swapping") | só em PZ | só em PZ |
| Bloquear conta como ataque | — | sim | — | **não** | Magic Wall bloqueia sem ser ataque |
| Secure mode | sem efeito | sim | sim | sem efeito | padrão punho vermelho, pode mudar |
| Expert mode | pombo, mão branca, mão amarela (mão amarela deixa matar o próprio summon; 10.00) | pombo, mão branca, mão amarela, punho vermelho | **não aparece no cliente** (10.73) | **fixo em punho vermelho; não aparece no cliente** (10.73) | não; fixo em punho vermelho |
| Join Aggression | — | sim | — | — | — |
| Molduras PvP (amarela, laranja, marrom) | — | sim | **não** (Fandom) | — | **não** |
| Escudo de guild (dourado = sua, prateado = outra) e raio vermelho (5+ da guild/party online) | — | sim (10.00) | — | — | — |
| Cancel Invisibility destrói stealth ring | — | — | — | 20% (Fandom) | chance |

### 2.5 Morte

| Regra | Optional | Open | Retro Open | Hardcore | Retro Hardcore |
|---|---|---|---|---|---|
| Perda de XP | fórmula geral | geral | **igual à morte por criatura** | geral | **16% mais dura** |
| Redução por bênção | 8% cada (7 bênçãos + promoção = 86%) | 8% | 8% | 8% | **6,31%** (74,17%); a Fandom diz 6,4%, vale o tibia.com |
| Twist of Fate | sim | sim | **não** | sim | **não** (ignorado mesmo se tiver) |
| Death Redemption | sim | sim | sim | sim | **não** |
| Adventurer's Blessing (até nível 20) | — | **só Open** | — | — | — |
| Fair fight | sim | sim | **não** ("sem compensação por morte injusta") | sim | **não** |
| Vermelha/preta perdem tudo | — | sim | sim | — | — |

**Fair fight (Fandom `Death`):** se a soma dos níveis dos matadores passa o nível da vítima, a perda de XP e skill é
multiplicada por `nível da vítima / soma dos níveis dos matadores`, com redução máxima de 80%. Membros da própria guild em
guerra não contam (manual).

### 2.6 XP por matar jogador no Retro Hardcore (Fandom)

- Ganha XP se `floor(nível da vítima × 1,1) > seu nível` (ex.: nível 40 só ganha matando 38 ou mais).
- Teto por kill: 200% da sua XP atual a partir do nível 50; 25% abaixo de 50.
- Só os 5 primeiros kills do mesmo jogador entre dois server saves dão XP, e cada kill dá 10% menos que o anterior.
- Todos que participaram ganham, proporcional ao dano. Matar membro da party não dá XP. Bônus de XP (boost, fim de semana
  dobrado) não se aplicam.

### 2.7 Guerra de guild (manual 5.8.4 e Fandom `War_System`)

Vale em todos os tipos; no Optional é a **única** forma de PvP. Requisitos: líder + 4 vice-líderes; até 5 guerras ao
mesmo tempo; duração de 7 a 180 dias; 10 a 1.000 kills para vencer; taxa de 0 a 2.000.000.000 gold para cada lado,
mais 1.000 gold; começa no server save seguinte (tenta de novo nos próximos se faltar dinheiro); recusa bloqueia nova
declaração por 7 dias; matar o mesmo inimigo conta no máximo 5 vezes em 24 h; não convida membros durante a guerra; rendição
dá a vitória ao outro. Matar inimigo de guerra é sempre justificado; atacar dá PZ block e revidar também. Personagens em
guerra têm ícones próprios; o canal da guild avisa mortes e o resultado.

### 2.8 Divergências entre fontes

| Assunto | tibia.com | Fandom | Fica |
|---|---|---|---|
| Bênção no Retro Hardcore | 6,31% | 6,4% | 6,31% |
| Caveira preta invoca e convence criaturas | — | `Skull_System`: não pode; `Updates/10.00`: **pode** desde 10.00 | pode (nota de update mais recente); confirmar |
| Branca após matar | dura o logout block (15 min após kill) | 15 min, renovados a cada ofensa | iguais na prática |

## 3. O que o Canary faz hoje

`worldType` aceita `expert-pvp`, `retro-pvp`, `pvp` (alias de `retro-pvp`), `no-pvp` e `pvp-enforced`
(`src/canary_server.cpp:319`). Por dentro existem só 3 tipos (`WORLD_TYPE_NO_PVP`, `WORLD_TYPE_PVP`,
`WORLD_TYPE_PVP_ENFORCED`); `expert-pvp` e `retro-pvp` viram o mesmo `WORLD_TYPE_PVP`, e a diferença fica em
`ExpertPvp::isEnabled()` (módulo `src/creatures/players/components/pvp/expert_pvp.cpp`, PR upstream #4033).

| Oficial | Canary | Situação |
|---|---|---|
| Optional PvP | `no-pvp` | Falta conferir guerra de guild, summons, campos sem efeito e cores |
| Open PvP | `expert-pvp` | Tem Expert Mode, molduras e Join Aggression; caveiras pelo sistema antigo (D1, D2) |
| Retro Open PvP | `retro-pvp` | O mais próximo, com as diferenças D3, D4, D7 |
| Hardcore PvP | `pvp-enforced` | Sem caveiras; falta conferir passagem só em PZ, campos, PZ ao revidar e punho vermelho fixo |
| Retro Hardcore PvP | **não existe** | Precisa de um tipo novo (XP por kill, 16% e 6,31%, sem Twist/Redemption/fair fight) |

**Diferenças encontradas no código** (conferidas na fase 2, 2026-12-08, só leitura):

| # | Onde | O que acontece | Oficial |
|---|---|---|---|
| D1 | `Player::addUnjustifiedDead` (`player.cpp:7275`) | Janela "dia" conta kills das últimas **4 horas** (`4 * 60 * 60`) | 24 horas |
| D2 | `addUnjustifiedDead` | Cada kill = 1 frag inteiro, nos dois tipos | Open: fração por participação, teto de 5 kills somados, assisted; Retro Open: kill inteiro (confere) |
| D3 | `Player::getSkullClient` (`player.cpp:7135`) | Verde para party em **qualquer** `WORLD_TYPE_PVP` | Verde só no Retro Open |
| D4 | `Player::getLostPercent` (`player.cpp:7381`) | Bênção reduz 6,31% quando `retro-pvp` | 6,31% é do **Retro Hardcore**; Retro Open usa 8% e penalidade de criatura |
| D5 | `ProtocolGame::sendBlessingWindow` (`protocolgame.cpp:6139`) | Esconde Twist of Fate em `retro-pvp` | Confere para Retro Open e Retro Hardcore |
| D6 | `parseFightModes` | No perfil 15.40 o byte do Expert Mode é descartado | Open usa o modo; ver achado A2 em [blocos.md](blocos.md) |
| D7 | `Player::onAttackedCreature` (`player.cpp:6513`) | Branca ao atacar não marcado em qualquer `WORLD_TYPE_PVP` | Retro Open: branca só por Paralyse |
| D8 | `config.lua.dist` | `redSkullDuration = 1`, `blackSkullDuration = 3` | 30 e 45 dias. (`whiteSkullTime = 15 min` confere com a Fandom: branca e PZ de 15 min após kill) |
| D9 | `Creature::onDeath` (`creature.cpp:583`) | Punidos: golpe final e maior dano | Confere com Retro; no Open são até 5, com fração |

## 4. Proposta de configuração (para o plano da fase 3)

Um valor de `worldType` por tipo oficial, mantendo os nomes antigos como apelido:

| `worldType` novo | Oficial | Apelidos aceitos |
|---|---|---|
| `optional-pvp` | Optional PvP | `no-pvp` |
| `open-pvp` | Open PvP | `expert-pvp` |
| `retro-open-pvp` | Retro Open PvP | `retro-pvp`, `pvp` |
| `hardcore-pvp` | Hardcore PvP | `pvp-enforced` |
| `retro-hardcore-pvp` | Retro Hardcore PvP | — |

Por dentro, um enum com os 5 tipos e funções de regra (`hasSkullSystem()`, `usesFractionalUnjustifiedPoints()`,
`canWalkThroughPlayers()`, `isExpertModeAvailable()`, `fieldDamageWindow()`, `blessingReduction()`,
`isTwistOfFateAvailable()`, `hasFairFight()`, `givesPlayerKillExperience()`...) no lugar de comparações espalhadas com
`WORLD_TYPE_PVP`. Os valores numéricos (limites, durações, porcentagens) ficam no `config.lua` com os padrões oficiais.

**Cliente:** quase nada depende do tipo de mundo; ele mostra o que o servidor manda (caveira 0x90, molduras 0x93,
widget 0xB7/0xB8, diálogo de bênçãos 0x9B). Exceção confirmada: desde a 10.73 o cliente oficial **esconde o Expert Mode**
no Hardcore e no Retro Open. Como ele sabe disso está na seção 4.1. Join Aggression no cliente (A1) foi feito em 2026-12-08 (bloco B3).

### 4.1 Como o tipo de mundo chega ao cliente (fase 2, 2026-12-08)

Só leitura de arquivos; nada testado em jogo.

| Caminho | Oficial 15.40 | Nosso cliente | Canary / site |
|---|---|---|---|
| JSON do login, campo `pvptype` de cada mundo | 0 Open, 1 Optional, 2 Hardcore, 3 Retro Open, 4 Retro Hardcore | `client_entergame` guarda o valor, mas nada o usa | O site monta o JSON: `D:\OT SERVER\WEBSITE\app\Support\CanaryWorld.php` faz `expert-pvp` → 0, `retro-pvp` e `pvp` → 3, `no-pvp` → 1, `pvp-enforced` → 2. Não existe 4 |
| 0x17 (entrar no jogo), 1º bool depois dos 3 doubles | Liga a opção "Show PvP Frames" | Lido e descartado (`parseLogin`: "can change pvp frame option") | — |
| 0x17, 2º bool | Mostra os botões do Expert Mode | Guardado em `setExpertPvpMode`, mas `game_inventory` mostra os botões sempre | `protocolgame.cpp` envia `expertPvpControlsEnabled`, que no perfil 15.40 é **sempre 0** (falta `ExpertPvpModeByte`): Expert Mode e molduras ficam desligados até no `expert-pvp` |

Achados para a fase 3:

- **Site:** o `.env` do site aponta `OT_CANARY_CONFIG` para `D:/OT SERVER/CANARY SERVER/canary-main/config.lua`, que não
  existe mais. Sem ler o `config.lua`, `CanaryWorld::configWorldType()` devolve nulo e o `pvptype` cai em 0 (Open), embora
  o servidor esteja em `pvp` (Retro Open). O caminho certo hoje é `D:/OT SERVER/meu-server/canary/canary-main/config.lua`.
  **Corrigido em 2026-12-08** (etapa 4 e A11 de [blocos.md](blocos.md)).
- **Cliente:** usar o 2º bool de 0x17 para mostrar ou esconder os botões do Expert Mode e o 1º para a opção "Show PvP
  Frames" (texto oficial `optionsmenu_show_frames_pvp`).
- **Canary:** enviar os dois bools conforme o tipo de mundo (ligados só no Open PvP), aceitar o byte de PvP de 0xA0 no
  perfil 15.40 e enviar o modo real em 0xA7 (hoje sempre pombo). Ver A2 em [blocos.md](blocos.md).
- Com 5 tipos, o site precisa mandar 4 para Retro Hardcore.

## 5. Pontos em aberto

- ~~Qual pacote informa o tipo de mundo ao cliente?~~ Respondido em 4.1: `pvptype` do login e os 2 bools de 0x17.
- Retro Open: amarela e laranja existem? Nenhuma fonte lida diz (nova busca em 2026-12-08); ficaram como no Open, com
  `ASSUMED(15.40)`. ~~Duração da vermelha e da preta?~~ 30 e 45 dias, pelo texto do cliente oficial 15.40 (um só para
  todos os mundos) e pela Fandom. Ver [caveiras.md](caveiras.md) etapa B1-5.
- Caveira preta pode invocar e convencer? (2.8)
- Ler a TibiaWiki BR à mão (bloqueio anti-robô) e as notícias do tibia.com de 2014 (introdução do Retro Open, 15/10/2014,
  e do novo sistema de unjustified) para fechar as células "—" e *(ASSUMED)*.

## 6. Plano (fase 3, 2026-12-08)

Fase 4 começou em 2026-12-08 (itens marcados abaixo). Servidor = fork local `D:\canary-fork\canary` (build local, sem enviar ao oficial).
Cliente = este repositório. Site = `D:\OT SERVER\WEBSITE`.

### 6.1 Decisão de desenho

Manter o enum antigo `WorldType_t` (1 NO_PVP, 2 PVP, 3 PVP_ENFORCED), porque scripts Lua e o Character Auction dependem
dele, e acrescentar **um segundo enum com os 5 tipos oficiais**. Cada tipo novo aponta para um antigo:

| `PvpWorldType_t` (novo) | `worldType` no config | Apelidos | `WorldType_t` antigo | `pvptype` do site |
|---|---|---|---|---|
| `PVP_WORLD_OPTIONAL` | `optional-pvp` | `no-pvp` | `WORLD_TYPE_NO_PVP` | 1 |
| `PVP_WORLD_OPEN` | `open-pvp` | `expert-pvp` | `WORLD_TYPE_PVP` | 0 |
| `PVP_WORLD_RETRO_OPEN` | `retro-open-pvp` | `retro-pvp`, `pvp` | `WORLD_TYPE_PVP` | 3 |
| `PVP_WORLD_HARDCORE` | `hardcore-pvp` | `pvp-enforced` | `WORLD_TYPE_PVP_ENFORCED` | 2 |
| `PVP_WORLD_RETRO_HARDCORE` | `retro-hardcore-pvp` | — | `WORLD_TYPE_PVP_ENFORCED` | 4 |

As regras ficam num só lugar, `src/game/world_rules.hpp/.cpp` (namespace `WorldRules`), com funções como
`hasSkulls()`, `usesFractionalUnjustified()`, `punishedKillersPerDeath()`, `hasGreenPartySkull()`,
`whiteSkullOnlyByParalyse()`, `isExpertModeAvailable()`, `canWalkThroughPlayers()`, `blessingReductionPercent()`,
`isTwistOfFateAvailable()`, `hasFairFight()`, `givesPlayerKillExperience()`, `fieldDamagesPlayersSeconds()`.
O código deixa de comparar `WORLD_TYPE_PVP` ou o texto do config espalhado (hoje: `ExpertPvp::isEnabled()`,
`ExpertPvp::isRetroPvpWorldType()`, `IsExpertPVP()`/`IsRetroPVP()` em `data/global.lua`).

### 6.2 Etapas (marcar [x] ao fazer)

**Etapa 1. Base dos 5 tipos (servidor)**
- [x] `game_definitions.hpp`: enum `PvpWorldType_t` (valores = `pvptype` do site: 0 Open, 1 Optional, 2 Hardcore,
      3 Retro Open, 4 Retro Hardcore); `Game::getPvpWorldType()`/`setPvpWorldType()` (este também ajusta o
      `WorldType_t` antigo).
- [x] `canary_server.cpp` `setWorldType`: aceita os 5 nomes e os apelidos; erro com a lista nova; log
      "World type set as Retro Open PvP (retro-open-pvp)". Passou a rodar **antes** de `loadModules()`: scripts que leem o
      tipo de mundo ao carregar (ex.: `trap.lua`) viam sempre o padrão.
- [x] `configmanager.cpp`: padrão mantido em `retro-pvp` (= Retro Open), para não mudar servidores existentes.
- [x] `src/game/world_rules.hpp/.cpp` (namespace `WorldRules`); no `CMakeLists.txt` e no `vcproj`.
- [x] `ExpertPvp::isEnabled()` pergunta `WorldRules::isExpertModeAvailable()` (só Open); `isExpertPvpWorldType()`,
      `isRetroPvpWorldType()` e os `...WorldTypeName()` foram removidos (testes unitários trocados por `WorldRulesTest`).
- [x] Lua: `Game.getPvpWorldType()` e enums `PVP_WORLD_*`. `data/global.lua` lê o nome do config (os scripts carregam
      antes do jogo) com a mesma tabela de apelidos: `IsExpertPVP()` = Open, `IsRetroPVP()` = Retro Open, novos
      `IsOptionalPVP()`, `IsHardcorePVP()`, `IsRetroHardcorePVP()`.
- [x] `config.lua.dist`: comentário com os 5 valores e o que cada um faz.

**Etapa 2. Protocolo do Expert Mode no perfil 15.40 (servidor)**
- [x] `parseFightModes`: no perfil 15.40 lê o 3º byte como modo PvP no Open; nos outros tipos usa
      `WorldRules::fixedPvpMode()` (punho vermelho no Hardcore e Retro Hardcore, pombo nos demais).
- [x] `sendFightModes`: 0xA7 leva o modo real no Open e o modo fixo nos outros.
- [x] 0x17: os dois bools ligados só no Open. A exigência de `ExpertPvpModeByte` virou `clientCarriesPvpMode()`
      (`ExpertPvpModeByte` **ou** `TacticsWithoutFightMode`), também no login e no relogin, que não zeram mais o modo
      guardado de quem entra pelo 15.40.

**Etapa 3. Regras por tipo (servidor)** — usar as matrizes da seção 2
- [x] Optional (2026-12-08): guerra de guild passou a ser o único PvP (`canDoCombat` deixa o membro da guerra atacar
      o inimigo; `ASSUMED(15.40)`: summons continuam fora); summons não atacam nem são atacados, campos de jogador não
      ferem e a magic wall segura (`ITEM_MAGICWALL_SAFE`) já existiam.
- [x] Open (2026-12-08): kill dividido entre quem deu dano nos últimos 5 min: inteiro para até 5; com mais, 5 kills
      repartidos pelo dano (`ASSUMED(15.40)`, a fórmula não é pública). Peso em milésimos no `Kill` e na coluna nova
      `player_kills.weight` (migração 64); caveira e 0xB7 somam os pesos e o "full kills left" arredonda para cima.
      Assisted e apoio aditivo (paralisar, debuff, cura do atacante, trap) entraram em 2026-12-08: regras e valores em
      [caveiras.md](caveiras.md), etapa B1-6.
- [x] Retro Open (2026-12-08): verde só aqui (D3); bênçãos 8% (D4); sem Twist of Fate (D5); sem fair fight; não
      atravessa jogadores fora da PZ (já era). Branca só por Paralyse (D7): `onAttackedCreature` não dá mais branca e
      `CombatConditionFunc` chama `Player::onParalysedPlayer` quando um jogador paralisa outro. Punidos: maior dano e
      golpe final (um summon conta para o dono), kill inteiro e PZ de 15 min cada, mesmo quando são o mesmo caso que antes
      deixava o de mais dano de fora; os outros com dano ficam com o PZ normal de luta (1 min). Campo de jogador fere
      outros jogadores só nos primeiros 5 s (o criador sempre).
- [x] Hardcore: sem caveiras nem unjustified (já); atravessar só em PZ (já: fora da PZ só Optional e Open deixam);
      PZ ao revidar (já: `onAttackedCreature` dá PZ em qualquer ataque no `WORLD_TYPE_PVP_ENFORCED`); punho vermelho
      fixo (`fixedPvpMode`); molduras e Expert Mode desligados (0x17 com 0).
- [x] Retro Hardcore (2026-12-08): aceita `retro-hardcore-pvp`, bênçãos 6,31%, morte 16% mais dura, sem Twist of Fate,
      sem fair fight, punho vermelho fixo, campo de jogador só nos primeiros 5 s. XP por matar jogador
      (`Player::getGainedExperience`, Fandom `Retro_Hardcore_PvP` lida em 2026-12-08): só se `floor(nível da vítima ×
      1,1)` passa o nível do matador; 5 primeiros kills do mesmo jogador, −10% cada; teto de 200% da XP do matador (25%
      abaixo do 50); por dano; nada por membro da party; sem bônus. `ASSUMED(15.40)`: a quantidade base não é pública
      (usa a do Canary, 75% do que a vítima perde) e o "ciclo do servidor" vale até o servidor reiniciar. Death
      Redemption não existe no Canary.
- [x] Revisar os outros pontos que comparam `WORLD_TYPE_*` (2026-12-08: os que testam `WORLD_TYPE_PVP` para caveira
      e marcas valem para Open e Retro Open; os de `PVP_ENFORCED` valem para os dois Hardcore; nada mudado) (lista: `combat.cpp`, `spells.cpp`, `player.cpp`,
      `game.cpp:9715`, `protocolgame.cpp:4906/8601`, `iologindata_*`, `character_auction.cpp:243`, scripts de runa e
      `trap.lua`) e decidir caso a caso se valem igual nos tipos Retro.

**Etapa 4. Site**
- [x] (2026-12-08) `.env`: `OT_CANARY_CONFIG="D:/OT SERVER/meu-server/canary/canary-main/config.lua"` (hoje aponta para pasta
      inexistente; achado A11).
- [x] (2026-12-08) `app/Support/CanaryWorld.php`: mapear os 5 nomes e apelidos para `pvptype` 0 a 4 (tabela 6.1).

**Etapa 5. Cliente**
- [x] `parseLogin`: guarda os dois bools de 0x17; `g_game.isPvpFramesAllowed()` e `g_game.getExpertPvpMode()` no Lua
      (o segundo não tinha binding) e no `meta.lua`.
- [x] `game_inventory/inventory.lua`: o botão do Expert Mode (e as mãos) só aparecem quando `g_game.getExpertPvpMode()`.
- [x] Opção "Show PvP Frames" (`gamewindow.otui:223`): já era um `UnavailableCheckBox` ("Not available yet.") e as
      molduras 0x93 aparecem sempre que o servidor manda; nada mudado. Se um dia virar opção de verdade, depende de
      `g_game.isPvpFramesAllowed()`.
- [x] Join Aggression (A1, 0x8E): cliente envia pelo menu e o Canary aplica no Open (2026-12-08, bloco B3; não testado em jogo).

**Etapa 6. Testes** — roteiro em [roteiro-teste.md](roteiro-teste.md): subir o servidor uma vez com cada `worldType` e
repetir os casos com dois personagens.

### 6.3 O que foi testado (2026-12-08)

Nada em jogo. Canary compilado do `src` da pasta do servidor (`D:\canary-build\bin\canary.exe`, sem erro nem aviso);
código igual no clone do fork. **Instalados juntos em 2026-12-08** (servidor e cliente fechados, protocolo 1540 nos
dois, hash conferido): `canary.exe` na pasta do servidor e `otclient.exe` na raiz do cliente; os anteriores estão em
`backup-exe\2026-12-08-b6-tipos-de-mundo\` em cada pasta. Originais em `D:\OT SERVER\backup\b6-tipos-de-mundo-2026-12-08\`.

| Teste | Resultado |
|---|---|
| Canary novo subindo na pasta do servidor com o `config.lua` em uso (`pvp`) | "World type set as Retro Open PvP (retro-open-pvp)" antes do Lua; online em 27 s; nenhum erro ou aviso |
| Subida com `optional-pvp`, `open-pvp`, `hardcore-pvp`, `retro-hardcore-pvp`, `expert-pvp` e `nada-pvp` (config trocado e restaurado, hash conferido) | Os 5 tipos e o apelido reconhecidos; nome inválido para a subida com a lista nova |
| Cliente, suíte `pvp` (`run_lua_tests.ps1 -Suite pvp -Exe ..\otclient-build\bin\otclient.exe`) | 5/0, com o teste novo do 0x17 (bools 1/1, 0/0 e 1/0 chegam a `g_game`) |
| Cliente, regressão: bugreport, taskboard, charactertrade | 27/0, 53/0, 10/0 |
| Testes unitários do Canary (`WorldRulesTest`) | **Não rodados**: a build local tem os testes desligados |
| Botões do Expert Mode escondidos fora do Open | Não testado (só aparece com o jogo aberto) |

**Etapa 3, compilação e instalação (2026-12-08):** `D:\canary-build\bin\canary.exe` sem erro nem aviso; instalado
(hash conferido, protocolo 1540), exe anterior em `backup-exe\2026-12-08-b6-etapa3\`. Antes, dump completo do banco em
`D:\OT SERVER\backup\b6-etapa3-2026-12-08\banco\otservbr-global.sql` (versão 63). Na primeira subida a migração 64
rodou: banco na versão 64 e `player_kills.weight` (smallint, padrão 1000) criada. Segunda subida: "World type set as
Retro Open PvP (retro-open-pvp)", online em cerca de 50 s, sem erro nem aviso no log. Originais do código em
`D:\OT SERVER\backup\b6-etapa3-2026-12-08\`. Nada testado em jogo.

### 6.4 Ordem sugerida

1. Etapa 4 (site) e as correções rápidas do B1 (config, janela de 24 h, widget do cliente): pequenas e independentes.
2. Etapa 1 (base) e Etapa 2 (protocolo), juntas: sem elas nada mais por tipo funciona.
3. Etapa 5 (cliente), que depende da etapa 2 para ser testada.
4. Etapa 3, um tipo por vez: Retro Open (é o do servidor local), Open, Hardcore, Optional, Retro Hardcore.
