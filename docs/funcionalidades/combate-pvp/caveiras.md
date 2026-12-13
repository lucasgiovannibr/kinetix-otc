---
tipo: analise
status: em-andamento
area: combate-pvp
versao: "15.40"
---

# B1. Caveiras, kills e Unjustified Points

Bloco B1 de [blocos.md](blocos.md). Fases 1 (pesquisa) e 2 (arquivos oficiais, seção 5) feitas em 2026-12-08.
Nenhum código alterado, nada testado em jogo. A fase 3 (plano) entra neste mesmo arquivo.

## 1. Fontes

| Fonte | Data / versão | Lida? | O que deu |
|---|---|---|---|
| tibia.com, Manual 5.3 Combat (PDF local) | sem data; cita Monk e Weapon Proficiency, logo 2025 ou depois | sim | Regras completas de Open PvP (seção 2) |
| tibia.com, Support "Retro Open PvP Game World" (`support/?subtopic=gethelp&entryid=100`) | sem data | sim | Regras próprias do Retro Open PvP (seção 3) |
| tibia.com, notícias `id=2749` e `id=2863` (redesenho do sistema de unjustified, 2014) | 2014 | não (403 / ECONNRESET) | Só o trecho que aparece na busca: teto de "5 unjustified kills" somados, repartidos entre os atacantes; no ar nos mundos Open PvP em 26/08/2014 |
| tibia.com, notícia `id=996` (introdução da caveira preta, 8.50) | 2009 | não (403) | Só pela busca e pela Fandom citada no TibiaQA |
| Fandom "Skull System", "Protection Zone Block", "Death" (lidas pelo navegador em 2026-12-08) | página criada na 7.2 (2003) | sim | Confirma o manual; branca de 15 min após matar; verde removida dos mundos normais em 2013 e mantida no Retro; lista de proibições da preta; fair fight com redução até 80% |
| Fandom notas de update 10.00 (2013) e 10.53 (26/08/2014) | históricas | sim | 10.53: barra do widget, frags de 20 para 5; 10.00: preta **pode** invocar e convencer, e não usa punho vermelho |
| TibiaWiki BR | — | não (verificação anti-robô da Cloudflare, não contornada) | — |
| TibiaQA 19989 e 19133 | 2020 (respostas citam o manual e a Fandom) | sim | Confirma o manual; detalha a caveira preta |
| TibiaQA 225 | antiga | só pela busca | Após matar: logout block de pelo menos 15 min |
| Busca por mudanças 2025–2026 | — | — | Nenhuma notícia oficial mudando o sistema. Única citação recente: correção de jan/2026 sobre cura das virtudes do Monk "while skulled" (não muda regra) |

A Fandom foi lida pelo navegador do app; a TibiaWiki BR continua sem leitura (seção 6).

Descartados como regra (servidores privados, só pista): Minibia, Realera, Tibiara, Tibia-MU, OTLand.

## 2. Regras oficiais: Open PvP (manual, confirmado pelo TibiaQA)

**Tipos de kill**

| Kill | Definição | Efeito |
|---|---|---|
| Ok | Vítima marcada (branca, vermelha, preta para todos; amarela e laranja para quem as vê) | Nenhum; sem limite |
| Unjustified | Vítima sem marca | Pontos no widget |
| Assisted | Sem dano, mas ajudou nos 5 min antes da morte: paralisar, fazer parte de trap (ficar ao redor ou pôr magic wall) | Conta para a caveira, enche a barra mais devagar; não existe entre membros da própria guild em guerra |

**Distribuição dos pontos.** A morte unjustified tem um valor; quem ajudou recebe uma parte. Dano dá a maior parte; bloquear
ou debuffar a vítima e curar o atacante também somam; o sistema é aditivo (dano + bloqueio > só dano). O kill conta
inteiro para até 5 personagens que causaram dano nos últimos 5 min; com mais de 5, a parte de cada um cai. Desde 2014 a
soma de todas as sanções de uma morte é limitada ao valor de 5 unjustified kills, repartido entre os atacantes.

**Caveiras**

| Caveira | Quem vê | Como ganha | Duração | Observações |
|---|---|---|---|---|
| Branca | todos | Atacar ou matar não marcado | Enquanto durar o logout block; renovada a cada ação ofensiva (com o logout e o PZ block) | — |
| Amarela | só quem foi atacado | Atacar primeiro alguém que já tem caveira (direito de defesa) | Igual à branca | Matá-la não é kill ruim |
| Laranja | vítima e matador | Ter matado a vítima unjustified | 7 dias ou até a vingança; uma por kill nos últimos 7 dias | Matá-la não é unjustified; atacá-la dá amarela (para a vítima) e PZ block normal |
| Vermelha | todos | Encher uma barra do widget | 30 dias, voltando a 30 a cada ponto novo | Perde todos os itens ao morrer, mesmo com bênçãos ou Amulet of Loss |
| Preta | todos | Encher a barra estando de vermelha | 45 dias, voltando a 45 a cada ponto novo | Ver abaixo |

**Regra prática dos limites** (o manual avisa que a porcentagem por kill depende da luta):

| Janela | Vermelha | Preta |
|---|---|---|
| 24 horas | 3 a 5 | 6 ou mais |
| 7 dias | 5 a 9 | 10 ou mais |
| 30 dias | 10 a 19 | 20 ou mais |

**Caveira preta.** Perde todos os itens; não ataca não marcados (quem ele atacou ainda de vermelha fica protegido e não
ganha amarela enquanto durar o battle sign); não escolhe o punho vermelho; recebe 100% do dano PvP (o normal é 50%);
renasce no templo com 40 HP e 0 mana. Fandom `Skull_System`: também não usa magias e runas de área (ex.: Hell's Core,
Explosion), Burst Arrow, Diamond Arrow, nem strikes sem alvo (ex.: Energy Strike), para não matar não marcados de forma
indireta. A mesma página diz que não invoca nem convence criaturas, mas a nota da 10.00 (2013) diz que **passou a poder**;
fica valendo a nota mais recente, a confirmar.

**Branca após matar (Fandom):** 15 min, renovados a cada ofensa; quem só atacou fica branco até o logout block acabar.
Matar um branco deixa o matador 1 min com PZ block. **Amarela (Fandom):** também nasce ao atacar quem tem laranja.
**Verde (Fandom):** atacar ou matar membro da party não dá PZ block (desde 2009); removida dos mundos normais no verão de
2013, ficou só nos Retro.

**Logout e PZ após kill.** Matar jogador: 15 min sem sair e sem entrar em PZ; violência no último minuto renova. Isto é
do bloco B2, citado aqui porque a branca dura o mesmo que o logout block.

## 3. Regras oficiais: Retro Open PvP (diferentes!)

Página de suporte do tibia.com (sem data):

- Limites: vermelha com 3 unjustified em 24 h, 5 em 7 dias ou 10 em 30 dias; preta com 6, 10 ou 20. Números fixos, sem a
  "faixa" do Open PvP.
- **Só 2 personagens são punidos** por morte: o que causou mais dano e o que deu o golpe final; para os dois conta como
  um unjustified kill inteiro. Curar, bloquear e outros apoios **não** são punidos (não há pontos parciais nem assisted).
- Branca **só por usar Paralyse**.
- **Verde**: membros da party; matar verde conta como kill justificado. Não há outra regra especial para guild ou party.
- PZ block de 15 min para os 2 identificados como matadores; 1 min para os outros que causaram dano. Quem tenta causar
  dano ou paralisar sempre recebe PZ e logout block; o atacado recebe logout block; quem se defende causando dano recebe
  PZ e logout block; criar campo dá PZ e logout block.
- Morte em PvP tem a mesma penalidade de morte por criatura; sem Twist of Fate; sem Expert Mode (o botão PvP funciona);
  não atravessa personagens; dano de campo só nos primeiros 5 s; todos no mesmo sqm levam o dano de área.
- A página não fala de amarela, laranja, durações nem das penalidades da preta.

## 4. O que isso muda para o projeto

- **Decidido em 2026-12-08:** o Canary deve aceitar todos os tipos de mundo, escolhidos no `config.lua`; cada um com
  as regras do oficial. Matriz completa, situação do Canary e proposta de `worldType` em [tipos-de-mundo.md](tipos-de-mundo.md).
  O local está hoje em `pvp`, que o Canary trata como `retro-pvp` ([blocos.md](blocos.md), achado A7).
- No **cliente**, quase tudo é igual nos dois tipos: mostrar a caveira recebida em 0x90, o widget 0xB7 e o 0xB8. A
  diferença visível é a **verde** (party), que só existe no Retro Open PvP; o cliente já tem `SkullGreen = 2`.
- O widget no Retro Open PvP enche por kill inteiro (só os 2 matadores); no Open PvP enche por fração. O cliente só mostra
  o que o servidor manda, então a regra fica no servidor.
- `config.lua.dist` do Canary: `redSkullDuration = 1` e `blackSkullDuration = 3` contrariam o oficial (30 e 45 dias, que
  são os padrões do código do Canary); `whiteSkullTime = 15 min` mistura duas coisas que no oficial são diferentes (branca
  dura o logout block; 15 min é o PZ após kill). A fase 2 confere o `config.lua` em uso e o código.

## 5. Fase 2: arquivos oficiais (feita em 2026-12-08)

Só leitura de arquivos (client.exe decompilado no Ghidra, `client.en.qm`, folhas do rcc, código do Canary). Nada testado
em jogo.

- [x] **0xB7** (`addr_1406615a0.c`): 3 pares `(u8 progresso, u8 restante)` para 24 h, 7 dias e 30 dias, e `u8` dias de
      caveira. O progresso é a **porcentagem da barra** (0 a 100); o restante é o número de **kills inteiros** que faltam
      ("%1 full kill left"). O último byte são os dias que faltam da vermelha ou da preta ("%1 day(s)"; com 0 aparece
      "You currently have no red or black skull."). Cliente e Canary leem e enviam os 7 bytes: confere.
- [x] **0xB8** (`addr_14065f590.c`): `u8` com o número de situações de Open PvP ("Open: %1"). Confere.
- [x] **Caveiras**: valores 0 a 6 (nenhuma, amarela, verde, branca, vermelha, preta, laranja); nomes internos no
      `client.en.qm`: aggressor = branca, attacker = amarela, playerkiller = vermelha, excplayerkiller = preta,
      revenge = laranja. Os tooltips oficiais de vermelha, preta, laranja e amarela repetem o manual (30 dias, 45 dias,
      7 dias, 40 HP e 0 mana). Textos em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\textos-pvp-1540.txt`.
- [x] **Imagens**: nossas `/images/game/skulls/*` batem pixel a pixel com a folha oficial
      `images/creatures/hud/flags/playerkiller.png`.
- [x] **Widget `game_unjustifiedpoints`** × oficial (diferenças, corrigir na fase 4, só cliente):
      - a largura da barra é calculada com limites fixos 3/5/10 (6/10/20 se vermelha ou preta) a partir do "restante";
        o oficial usa o **byte de progresso**. Com limites diferentes no servidor, ou fração no Open PvP, a barra erra;
      - cor da barra: o oficial usa o número de kills que faltam: verde com 2 ou mais, amarela entre 2 e 1, vermelha com
        1 ou menos (`#36902E`, `#DBB14F`, `#DB4F4F`);
      - textos diferentes dos oficiais: tooltip das barras ("UPs gained in 24h. %1 full kill(s) left."), dias
        ("%1 day" / "%1 days"), "Remaining skull time." e "You currently have no red or black skull.";
      - `hasRedBlackSkull` (`unjustifiedpoints.lua`) tem precedência errada de `and`/`or` e chama `getSkull()` mesmo sem
        jogador.
- [x] **Canary** (`D:\canary-fork\canary`, commit `bc7b75592`):
      - `Player::sendUnjustifiedPoints` conta kills inteiros em 24 h, 7 e 30 dias e calcula o progresso sobre os limites
        do `config.lua` (dobrados com vermelha ou preta). A janela de 24 h aqui está certa; a de 4 h é só em
        `addUnjustifiedDead` (D1 de [tipos-de-mundo.md](tipos-de-mundo.md)), então a barra e a caveira podem discordar;
      - não há fração nem assisted (D2); branca, verde e os punidos seguem D3, D7 e D9;
      - `config.lua` em uso (`D:\OT SERVER\meu-server\canary\canary-main\config.lua`): `worldType = "pvp"`
        (Retro Open), `redSkullDuration = 1`, `blackSkullDuration = 3` (oficial 30 e 45), `whiteSkullTime = 15 min`,
        `dayKillsToRedSkull = 3`, `weekKillsToRedSkull = 5`, `monthKillsToRedSkull = 10`, `orangeSkullDuration = 7`.

## 6. Pontos em aberto

- Ler à mão: TibiaWiki BR (página de skulls) e notícias tibia.com `id=2749` e `id=2863` (redesenho de 2014: como a fração
  de pontos é calculada).
- Caveira preta pode invocar e convencer? Fandom se contradiz (ver [tipos-de-mundo.md](tipos-de-mundo.md), 2.8).

## 7. Plano (fase 3, 2026-12-08)

Só plano; nada implementado. A base dos 5 tipos de mundo é a etapa 1 de [tipos-de-mundo.md](tipos-de-mundo.md), seção 6;
aqui ficam só as etapas de caveira. Etapas marcadas "rápida" não dependem dessa base.

**Etapa B1-1. Configuração (rápida, servidor)**
- [x] (2026-12-08) `config.lua` em uso e `config.lua.dist` do fork: `redSkullDuration = 30`, `blackSkullDuration = 45`. Os limites 3/5/10 e
      `orangeSkullDuration = 7` já conferem. Trocar config exige servidor fechado e backup (regra do projeto).

**Etapa B1-2. Contagem de kills (rápida, servidor)**
- [x] (2026-12-08) `Player::addUnjustifiedDead` (`player.cpp:7275`): janela de 24 h em vez de 4 h (D1).
- [x] (2026-12-08) Juntar a contagem de `addUnjustifiedDead` e `sendUnjustifiedPoints` (`player.cpp:7889`) numa função só (`Player::countUnjustifiedKills`), para a
      barra e a caveira usarem o mesmo número.
- [x] (2026-12-08) Preta: antes, já de preta, um kill novo não renova o tempo (`if (getSkull() != SKULL_BLACK)`). Oficial: volta a 45
      dias a cada ponto novo. Vermelha já renova.

**Etapa B1-3. Widget de Unjustified Points (rápida, cliente)** — achado A9
- [x] (2026-12-08) `game_unjustifiedpoints/unjustifiedpoints.lua`: largura da barra pelo byte de progresso (0 a 100) de 0xB7, sem
      limites fixos no cliente.
- [x] (2026-12-08) Cor da barra pelo número de kills restantes: mais de 2 verde, 2 amarela, 1 ou menos vermelha
      (limite confirmado no QML em 2026-12-12). As imagens `skin/classic/unjustified-points-*` do rcc são iguais às nossas.
- [x] (2026-12-08) Textos oficiais: "UPs gained in 24h. %1 full kill left." (e plural, 7 e 30 dias), "%1 day" / "%1 days",
      "Remaining skull time.", "You currently have no red or black skull.", tooltip "Open PvP situations.".
- [x] (2026-12-12) Janela pelo QML `unjustifiedpointswidget`: `TibiaUnjustifiedPointsProgressBar` e `TibiaUnjustifiedPointsSkull`;
      limites de cor confirmados no QML (mais de 2, mais de 1); tempo da caveira só aparece com caveira; dica "This is your
      current skull.".
- [x] (2026-12-08) Corrigir `hasRedBlackSkull` (precedência de `and`/`or`, jogador nulo); com o byte de progresso ele deixa de ser
      necessário.

**Etapa B1-4. 0x93 (pequena, cliente)** — achado A3
- [x] (2026-12-08) `parseCreaturesMark`: ler o byte de cor só nos tipos 1, 2 e 3, como o `client.exe`; o tipo 3 continua
      como quadrado temporário (`ASSUMED(15.40)`). Conferir com o Canary que
      nenhum envio quebra (o Canary hoje sempre manda cor).

**Etapa B1-5. Retro Open (servidor, depois da base)**
- [x] (2026-12-08) Verde só em Retro Open (D3).
- [x] (2026-12-08) Branca só por Paralyse (D7): `Player::onParalysedPlayer`, chamado em `CombatConditionFunc`.
- [x] (2026-12-08) Punidos: maior dano e golpe final, kill inteiro para os dois (antes o de mais dano ficava de fora
      quando o golpe final já era unjustified); um summon conta para o dono.
- [x] (2026-12-08) PZ de 15 min para os 2 matadores; os outros com dano ficam com o PZ normal de luta (1 min).
- [x] (2026-12-08) Amarela e laranja no Retro Open: nova busca em 2026-12-08 sem fonte que diga.
      - A Fandom "Open PvP" (seção Retro Open PvP) lista o que muda no Retro Open e não cita as duas: 2 punidos, sem
        ghosting, sem fair fight, sem Twist of Fate, verde de volta, PZ block para atacante e defensor, sem Expert Mode
        e sem molduras.
      - A Fandom "Skull System" e a "Talk:Skull System" não separam o Retro Open.
      - As notícias do tibia.com de 2014 (ids 2936 e 2946) pedem verificação anti-robô e não foram lidas.
      - Ficam como no Open, com `ASSUMED(15.40)` em `Player::getSkullClient`.
- [x] (2026-12-08) Amarela corrigida no Retro Open. Como lá o ataque não dá branca, o atacante sem marca aparecia de
      amarela para qualquer vítima. Agora a amarela só aparece se quem vê tem caveira (branca, vermelha ou preta) ou se é
      o matador ainda não vingado do atacante (laranja), como manda o manual 5.3.12 b. O Open não muda.
- [x] (2026-12-08) PZ ao revidar no Retro Open. A página de suporte diz que quem se defende causando dano recebe PZ e
      logout block. `WorldRules::pzBlockOnAnyAttack()` (Hardcore, Retro Hardcore e Retro Open) substitui o teste de
      `WORLD_TYPE_PVP_ENFORCED` em `Player::onAttackedCreature`.
- [x] (2026-12-08) Duração da vermelha e da preta no Retro Open: 30 e 45 dias, como no Open; nada a mudar no Canary
      (`redSkullDuration = 30` e `blackSkullDuration = 45`, iguais para todo tipo de mundo).
      - O cliente oficial 15.40, que é um só para todos os mundos, diz "The red skull lasts 30 days" e "The black skull
        lasts 45 days", sem texto próprio para o Retro Open (`textos-pvp-1540.txt`).
      - A Fandom "Skull System" (lida em 2026-12-08) dá 30 e 45 dias junto com os limites fixos 3/5/10 e 6/10/20, que
        são os do Retro Open na página de suporte.
      - Nenhuma fonte dá outra duração para o Retro Open; a página de suporte não fala de duração.
- [x] (2026-12-08) PZ ao criar campo no Retro Open. A página de suporte diz "creating a field spell leads to a
      protection zone block and a logout block", e o Canary só dava o logout block. Em `Combat::combatTileEffects`, o
      campo de dano (fire, poison, energy) e a magic wall ou wild growth de jogador passam a dar também PZ quando
      `WorldRules::pzBlockOnFieldCreation()` vale (só Retro Open). `ASSUMED(15.40)`: magic wall e wild growth contam
      como campo, como já contavam para o logout block. Compilado e instalado em 2026-12-08 (exe anterior em
      `backup-exe\2026-12-08-b1-retro-campo-pz\`); subida de teste online sem erro nem aviso. Não testado em jogo.
      Compilado e instalado em 2026-12-08 (exe anterior em `backup-exe\2026-12-08-b1-retro-amarela\`); subida de teste
      online sem erro nem aviso. Não testado em jogo.

**Etapa B1-6. Open PvP: pontos fracionados (servidor, a maior)**
- [x] (2026-12-08) Banco: `player_kills.weight` (milésimos, padrão 1000), migração 64 e `schema.sql`; load, save e
      `player:getKills()`/`setKills()` com o peso. Migração aplicada no banco local em 2026-12-08 (dump anterior em
      `D:\OT SERVER\backup\b6-etapa3-2026-12-08\banco\`).
- [x] (2026-12-08) Distribuição aditiva (`Creature::onDeath`). Até 5 participantes com dano nos últimos 5 min recebem
      kill inteiro; com mais de 5, 5 kills repartidos pelo dano. Somam também, nos 5 min: paralisar (0,5), outro debuff
      na vítima (0,25), curar um atacante (0,25) e fazer parte do trap (0,5), com no máximo 0,75 de apoio por
      personagem. Cada um fica com no máximo 1 kill; se a soma passa de 5 kills, todos caem na mesma proporção.
      **A fórmula exata não é pública**: os valores levam `ASSUMED(15.40)` e são constantes no código (não no
      `config.lua`).
- [x] (2026-12-08) Assisted: quem ajudou sem dar dano recebe a parte por `Player::onAssistedKill`, que não exige ter
      atacado; vale só contra vítima sem caveira, fora de guerra (sem assisted entre guilds em guerra), fora de party e
      guild. Registro: `Player::addPvpSupportFrom` (debuff e paralyse em `CombatConditionFunc`, cura em
      `Game::combatChangeHealth`). Trap: os 8 quadrados em volta tomados no instante da morte; contam quem está em pé
      neles e o dono de magic wall ou wild growth (`ASSUMED(15.40)`: o manual fala dos últimos 5 min).
      Compilado e instalado em 2026-12-08 (exe anterior em `backup-exe\2026-12-08-b1-assisted\`); subida de teste
      online sem erro nem aviso no log (mundo Retro Open, então o assisted não age). Não testado em jogo.
- [x] (2026-12-08) Limites e progresso de 0xB7 somando os pesos (o "restante" continua em kills inteiros, arredondado
      para cima).

**Etapa B1-7. Caveira preta (servidor, conferir)**
- [x] (2026-12-08) Conferido regra por regra. Fontes: manual 5.3.12 b, textos do cliente 15.40 e Fandom
      "Skull System" (lida em 2026-12-08).

      | Regra | Fonte | No Canary |
      |---|---|---|
      | Vira preta com o dobro dos limites da vermelha | manual | já existia (`addUnjustifiedDead`; 6/10/20 com 3/5/10) |
      | Dura 45 dias e volta a 45 a cada ponto novo | manual | já existia (correção rápida 7.1) |
      | Perde todos os itens, mesmo com bênção ou Amulet of Loss | manual | já existia (`Player::death`, `hasSkull`) |
      | Não ataca não marcado | manual | já existia (`Combat::canDoCombat` e `Game::combatChangeHealth`/`combatChangeMana`); vale também para cada alvo de magia, runa ou flecha de área |
      | Recebe 100% do dano PvP (o normal é 50%) | manual | já existia (`CombatHealthFunc`, `CombatManaFunc`) |
      | Renasce com 40 HP e 0 mana | manual | já existia (`Player::death`) |
      | Não escolhe o punho vermelho | manual e tooltip do cliente | **corrigido**: `Player::getPvpMode` devolve mão amarela quando a preta está de punho vermelho (vale para o modo salvo no banco e para quem ganha a preta de punho vermelho; 0xA7 é reenviado na hora). Mão amarela como substituto é `ASSUMED(15.40)` |
      | Não usa Burst nem Diamond Arrow | só Fandom (o manual não cita) | Burst já era barrada em `burst_arrow.lua`; **Diamond Arrow corrigida** (`diamond_arrow.lua`, mesma checagem) |
      | Não usa magia ou runa de área, nem strike sem alvo | só Fandom | em parte: `Spell::playerSpellCheck` barra magia agressiva sem alcance e com alcance sem alvo; com alvo, runa de área funciona, mas não fere não marcados. Mantido |
      | Não invoca nem convence | só Fandom; a nota da 10.00 diz que passou a poder | o Canary deixa, exceto Animate Dead (`animate_dead_rune.lua` barra a preta); mantido, a confirmar |

      Compilado e instalado em 2026-12-08 (exe anterior em `backup-exe\2026-12-08-b1-7-preta\`); subida de teste
      online sem erro nem aviso, com o `diamond_arrow.lua` novo carregado. Não testado em jogo.

**Teste:** [roteiro-teste.md](roteiro-teste.md).

### 7.1 Correções rápidas feitas (fase 4, 2026-12-08)

| Onde | O que mudou | Como foi testado |
|---|---|---|
| Site (`D:\OT SERVER\WEBSITE`) | `.env` aponta para o `config.lua` em uso; `CanaryWorld.php` aceita os 5 nomes novos e os antigos (`pvptype` 0 a 4) | `php -l` e chamada direta de `CanaryWorld`: `pvp` → 3 "Retro Open PvP". Login real não testado |
| `config.lua` em uso e `config.lua.dist` do fork | `redSkullDuration = 30`, `blackSkullDuration = 45` | Só leitura do arquivo; vale ao reiniciar o servidor |
| Canary (fork, `player.cpp`/`player.hpp`) | `countUnjustifiedKills` com janelas de 24 h, 7 e 30 dias, usada pela caveira e por 0xB7; preta renova 45 dias a cada kill | Ver o resultado da compilação abaixo; não testado em jogo |
| Cliente (`game_unjustifiedpoints`) | Barra pelo byte de progresso, cor por kills restantes, textos oficiais, tooltip "Open PvP situations." | Offline: `tools/run_lua_tests.ps1 -Suite pvp -Exe ..\otclient-build\bin\otclient.exe` |
| Cliente (`parseCreaturesMark`) | Cor só nos tipos 1, 2 e 3 | Mesma suíte: com o exe novo 4 de 4 passam; com o exe antigo da raiz o teste do 0x93 falha (confirma o defeito) |

Backups dos arquivos do site e do `config.lua`: `D:\OT SERVER\backup\pvp-correcoes-rapidas-2026-12-08\`.

- **`otclient.exe` da raiz trocado em 2026-12-08** pela build nova (`otclient-build\bin`, hash conferido); o exe e o pdb
  anteriores estão em `backup-exe\2026-12-08-pvp-correcoes-rapidas\`. Suítes offline com o exe novo: pvp 4/0,
  bugreport 27/0, rewardwall 11/0, charactertrade 10/0, taskboard 53/0. Uma execução do bugreport ficou sem fechar o
  cliente no fim (timeout de 90 s, apesar de 27/0); repetida 2 vezes com o exe novo e 2 com o antigo, todas fecharam
  normalmente: intermitente, não ligado à mudança do 0x93.
- **Canary do fork compilado** em `D:\canary-build-fork\bin\canary.exe` (build local OK) e **instalado em 2026-12-08**
  em `D:\OT SERVER\meu-server\canary\canary-main` (servidor fechado, `CLIENT_VERSION = 1540` conferido no fonte,
  hash conferido). O exe e o pdb anteriores (de 2026-12-06) estão em `backup-exe\2026-12-08-unjustified-kills\` dentro
  dessa pasta. O servidor ainda não foi iniciado com ele nem testado em jogo.

