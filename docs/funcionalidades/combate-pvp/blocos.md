---
tipo: analise
status: em-andamento
area: combate-pvp
versao: "15.40"
---

# Combate e PvP: divisão em blocos e plano de trabalho

Feito em 2026-12-08. Começou só como análise; no mesmo dia todos os blocos foram corrigidos (achados da seção 4 e etapas
da seção 5). Base: manual oficial "5.3 Combat" (tibia.com, salvo em PDF) e
leitura do código do cliente, do Canary (`D:\canary-fork\canary`, commit `bc7b75592`) e das definições de pacote oficiais
(`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`). Nada foi testado em jogo.

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| tibia.com, Game Guides > Manual > 5.3 Combat (PDF em `D:\OT SERVER\TibiaWiki\Tibia - Free Multiplayer Online Role Playing Game - Game Guides.pdf`) | sem data; cita Monk, Weapon Proficiency e Task Board, então é de 2025 ou depois | Regras de todos os blocos abaixo |
| Pacotes oficiais 15.40 (`pacotes 1540`) | 15.40 | Leitura de 0x90, 0x91, 0x93, 0x95, 0xA7, 0xB7, 0xB8 (servidor→cliente) e 0x8E, 0xA0, 0xA8 (cliente→servidor) |
| Canary (fork local) | protocolo 15.40 | Handlers de 0x8E, 0xA0, 0xB7, 0xB8, 0x93 e `config.lua.dist` |

Pesquisa atualizada (fase 1) ainda **não feita**: o manual pode estar desatualizado em números (limites de caveira, bônus do
shared XP, durações). Cada bloco lista o que precisa ser confirmado.

## 2. Blocos

Cada bloco vira, na fase 3, um plano próprio (`docs/funcionalidades/combate-pvp/<bloco>.md`). Lado: **C** = cliente,
**S** = servidor, **C+S** = os dois.

| # | Bloco | Seções do manual | Lado | Prioridade |
|---|---|---|---|---|
| B1 | Caveiras e kills (ok, unjustified, assisted) + widget de Unjustified Points: [caveiras.md](caveiras.md) (fase 1 feita) | 5.3.11 a, d; 5.3.12 a, b | C+S | alta |
| B2 | Logout block e Protection Zone block (achado A18) | 5.3.12 c; 5.3.7 | C+S | alta |
| B3 | Modos de combate: Secure Mode, Expert Mode (pombo, mão branca, mão amarela, punho vermelho), bloqueio, Join Aggression, friendly fire | 5.3.11 f, g, h | C+S | alta |
| B4 | Party: formar, sair, liderança, escudos, Shared Experience | 5.3.13 | C+S | alta |
| B5 | Indicadores visuais de PvP: marcas de summon, molduras amarela/laranja/marrom, emblemas de guild | 5.3.12 d, e | C | média |
| B6 | Tipos de mundo e regras gerais de PvP (nível 8, 10 s após login, 50% de dano, party/guild sem dano, mundos optional/open/hardcore/retro): [tipos-de-mundo.md](tipos-de-mundo.md) (fase 1 feita; meta: Canary aceitar os 5 tipos pelo `config.lua`) | 5.3.11 intro, b, c, e | S | alta |
| B7 | Protection zones e áreas de nado | 5.3.7 | C+S | média |
| B8 | Rodadas de combate, ataque × defesa, máximo de 2 bloqueios, efeitos de golpe | 5.3.1 | S (C mostra efeito) | baixa |
| B9 | Tipos de dano, equipamento, Mantra e Elemental Bond (Monk) | 5.3.2, 5.3.3 | S | baixa |
| B10 | Crítico, Life Leech e Mana Leech | 5.3.5 | S | baixa |
| B11 | Combate à distância (chance por distância, penalidade adjacente, arma de arremesso some) | 5.3.6 | S | baixa |
| B12 | Tibiadrome: [tibiadrome.md](tibiadrome.md) | 5.3.14 | S (C: leaderboard) | baixa |

Fora deste plano (já têm pasta própria): Weapon Proficiency (5.3.4, [proficiencia](../proficiencia/implementacao.md)),
Prey (5.3.9, módulo `game_prey`), Task Board (5.3.10, [task-board](../task-board/mapa.md)). O "Combat Strategy Guide"
(5.3.8) é só texto de dicas, sem código.

## 3. Regras do manual por bloco (resumo, a confirmar na fase 1)

**B1. Caveiras e kills.** Kill de personagem marcado = ok; de não marcado = unjustified; assisted = ajudou nos últimos
5 min sem dano (paralisar, fazer trap, magic wall); assisted enche a barra mais devagar e não existe entre membros da
própria guild em guerra. Um kill conta inteiro para no máximo 5 atacantes dos últimos 5 min; com mais de 5, os pontos
individuais diminuem. Curar o atacante, bloquear ou debuffar a vítima também soma pontos (sistema aditivo).
- Branca: atacou ou matou não marcado; dura enquanto durar o logout block e se renova a cada agressão.
- Amarela: só visível para quem foi atacado primeiro por alguém já marcado; dura como a branca.
- Laranja: visível para a vítima e para o matador; marca quem matou você unjustified, por 7 dias ou até a vingança
  (uma por kill). Matar laranja não é unjustified, mas atacar dá amarela para a vítima e PZ block.
- Vermelha: barra cheia (regra prática: 3 a 5 em 24 h, 5 a 9 em 7 dias, 10 a 19 em 30 dias); 30 dias, renovados a cada
  ponto novo; perde todos os itens ao morrer, mesmo com bênçãos ou Amulet of Loss.
- Preta: vermelha que continua (6+ em 24 h, 10+ em 7 dias, 20+ em 30 dias); 45 dias, renovados; perde tudo; não ataca
  não marcados; não pode usar punho vermelho; recebe 100% do dano PvP; renasce com 40 HP e 0 mana.

**B2. Logout block.** Ganha ao atacar, ser atacado, causar ou receber dano, ou usar magia/runa ofensiva; dura 60 s após a
última causa. PZ block: em PvP, além de não sair, não entra em PZ; field runes dão PZ block mesmo sem alvo. Após matar
um jogador: 15 min sem sair nem entrar em PZ, renovado se houver violência no último minuto. Não dá PZ block atacar
membro da party nem revidar quem atacou primeiro.

**B3. Modos.** Secure Mode impede atacar não marcados; Join Aggression só se todos os alvos forem justificados.
Bloqueio por Expert Mode: pombo não bloqueia; mão branca bloqueia quem agrediu você, a party ou a guild; mão amarela
bloqueia todos com caveira; punho vermelho bloqueia todos. Bloquear conta como ataque. Join Aggression (menu de contexto)
coloca você nas mesmas situações PvP do aliado. Friendly fire: party/guild só se ferem quando atacam o mesmo inimigo;
ferir só membro da guild ainda deixa entrar em PZ.

**B4. Party.** Convite e entrada pelo menu de contexto; líder passa liderança; não sai com logout block; desconectar tira
da party; líder sai → liderança vai para o primeiro convidado. Shared XP: líder ativa sem battle sign; bônus 20% (criatura
de 20+ XP), 30% com 2 vocações, 60% com 3, 100% com 4+; nível mínimo ≥ 2/3 do maior; até 30 sqm do líder (vale 1 andar
acima ou abaixo); todos ativos (curou membro ou atacou monstro agressivo). Divisão igual, arredondada para cima; quem tem
pouca stamina não afeta os outros; ganha soul se a parte ≥ nível; summon recebe a parte antes. Desativado: XP por dano.

**B5. Visual.** Summon próprio × de outro (cabecinha de animal). Moldura amarela: você e quem você atacou ou que atacou
você; laranja: quem atacou membro da sua party/guild; marrom: PvP em que você não está envolvido.

**B6. Mundos.** Ataque livre a partir do nível 8 (exceto optional). Hardcore: sem restrição, bloquear não é ataque,
secure sempre desligado, expert fixo em punho vermelho, campos ferem todos, cancel invisibility pode destruir stealth ring.
Retro hardcore: kill dá XP se nível parecido ou maior, secure padrão em punho vermelho (alterável), sem expert mode, campos
ferem só nos primeiros 5 s, sem Twist of Fate. Optional: só em guild war; não atravessa inimigos de guerra; campo não fere
o criador; não treina skill atacando. Todas: sem dano em party/guild (salvo friendly fire), 10 s de proteção após login,
50% do dano em PvP (exceto contra caveira preta).

**B7. PZ.** Ícone no campo de condições; nada ofensivo entra ou sai; sem regeneração (comida gasta normal); pode andar
sobre jogadores; pode ser empurrado dentro, nunca para fora. Pirâmides de Ankrahmun barram quem tem PZ block. Nado:
limpa condições, proíbe Invisible, Creature Illusion, Chameleon, stealth ring e trade.

**B8 a B12.** Mecânicas de servidor; o resumo fica para o plano de cada bloco (fase 3).

## 4. Achados preliminares (cliente × oficial × Canary)

Primeira leitura na fase 0; A1 a A8 revistos e A9 a A11 acrescentados na fase 2 de B1 e B6 (2026-12-08, só leitura de
arquivos, nada testado em jogo).

| # | Bloco | Achado | Situação |
|---|---|---|---|
| A1 | B3 | **0x8E JOINAGGRESSION** (u32 id da criatura) existe no oficial e o Canary trata (`parseJoinAggression`), mas o cliente **não envia** e não tem a opção "Join Aggression" no menu. **2026-12-08:** o cliente envia 0x8E (`g_game.joinAggression`) pela opção "Join aggression of <nome>" no menu de um membro de party ou de guild (só com Expert Mode); o Canary junta o jogador às situações de PvP do aliado (`ExpertPvp::joinAggression`), respeitando o Secure Mode. Compilado, não testado em jogo. | corrigido C+S |
| A2 | B3 | 0xA0 (set tactics): o cliente envia chase, secure e pvpMode (3 bytes; `protocolgamesend.cpp:615`, com código morto depois do `return`). No perfil 15.40 o Canary (`TacticsWithoutFightMode`) **lê e descarta** o byte do Expert Mode: o servidor não aplica pombo/mão/punho. Fase 2: a ordem chase, secure, pvp do cliente confere (commit `f7ae4d17e` do Canary); o Canary ainda descarta o byte e envia sempre pombo em 0xA7. **2026-12-08:** o Canary lê o byte no Open e envia o modo real em 0xA7 (modo fixo nos outros tipos); compilado, não instalado nem testado em jogo. | corrigido S |
| A3 | B5 | 0x93 (marks): oficial lê `u32 id, u8 tipo` e só lê o byte de cor quando o tipo é 1, 2 ou 3; o cliente lê sempre os dois bytes. Com tipo 0 vindo do servidor, o cliente leria um byte a mais. O Canary só envia tipos com cor, então hoje não quebra. Fase 2: no oficial o tipo 3 é outro tipo de marca, não "esconder"; a cor 255 do Canary vira transparente no nosso `Color::from8bit` (≥216). **2026-12-08:** `parseCreaturesMark` lê o byte de cor só nos tipos 1, 2 e 3 ([caveiras.md](caveiras.md) seção 7). | corrigido C |
| A4 | B1 | 0xB7 (Unjustified Points): oficial = 3 × (u8, u8) + u8; cliente e Canary = 7 × u8. | confere |
| A5 | B1, B4 | 0x90 skull e 0x91 party: oficial `u32 id, u8`; cliente igual. | confere |
| A6 | B5 | 0x95 tipo de criatura: oficial lê `u32 master` só quando tipo = 3; cliente igual (`parseCreatureType`). | confere |
| A7 | B1 | Canary `config.lua.dist`: `redSkullDuration = 1`, `blackSkullDuration = 3` (padrão do código: 30 e 45 dias, como no manual); `whiteSkullTime = 15 min`; `protectionLevel = 7`; `worldType = "retro-pvp"`. Fase 2: o `config.lua` em uso (`meu-server`) tem `worldType = "pvp"` (= Retro Open) e as mesmas durações 1 e 3 dias, contra 30 e 45 do oficial. **2026-12-08:** 30 e 45 dias no `config.lua` em uso e no `config.lua.dist` ([caveiras.md](caveiras.md) seção 7). | corrigido S |
| A8 | B1, B4, B5 | Imagens: o cliente usa `/images/game/skulls`, `/shields`, `/emblems` separadas; no rcc oficial são folhas `images/creatures/hud/flags/playerkiller.png`, `party.png`, `guild.png`, `summon.png`, além de `skin/classic/unjustified-points-*` e `icon-battlelist-skull.png`. Fase 2: caveiras e escudos de party batem pixel a pixel com as folhas oficiais; os emblemas de guild não (folha oficial de 56 px), fica para B5. **2026-12-08 (B5):** a folha `guild.png` tem 55 × 11 px (5 emblemas: verde, vermelho, azul, membro, outro) e `summon.png` 22 × 11 (próprio, de outro). Os desenhos eram os mesmos, mas as cores diferiam em 1 a 3 pontos por canal; `data/images/game/emblems/*` e `creaturetype/summon_*` agora são recortes exatos das folhas (0 pixels diferentes). | confere |
| A10 | B4 | Shared XP no Canary (`data/events/scripts/party.lua`): a fórmula tirava 10 pontos do bônus em toda party de 4 ou mais pessoas (1 vocação dava 10%, 2 davam 20%, 3 davam 50%) e não exigia criatura de 20+ XP. Valores atuais (TibiaWiki "Party", lida em 2026-12-08, e TibiaQA): 20%, 35%, 70%, 100% para 4 ou mais vocações; o manual do tibia.com ainda mostra os antigos 30% e 60%. **2026-12-08:** tabela 20/35/70/100 sem depender do tamanho da party; sem bônus quando a experiência base da criatura é menor que 20 (`Party::shareExperience` passa `bonusAllowed` ao evento). Conferido e já certo no Canary: 2/3 do nível maior (`partyShareRangeMultiplier = 1.5`), 30 sqm e 1 andar do líder, atividade nos últimos 2 min, ligar só sem battle sign, sair só sem battle sign. Compilado, não testado em jogo. | corrigido S |
| A11 | B4 | Menu de party do cliente com textos diferentes do oficial 15.40: "Join %s's Party", "Revoke %s's Invitation", "Pass Leadership to %s". **2026-12-08:** agora "Join %1's party", "Revoke %1's party invitation", "Pass leadership to %1" (`context_join_party`, `context_revoke_party_invitation`, `context_pass_party_leadership`); chaves das traduções renomeadas junto. | corrigido C |
| A12 | B7 | Protection zones (manual 5.3.7). Já certo: ícone e textos de PZ e PZ block no cliente iguais aos oficiais (`playerstatus_pz_description_tooltip`, `playerstatus_pzblock_description_tooltip`); no Canary, sem regeneração em PZ (exceto área de descanso do Daily Reward), andar sobre jogadores em PZ (0x92 a cada passo), não empurra para fora da PZ, PZ block barra entrar em qualquer PZ. Faltava no nado: tirar invisibilidade e bloquear Invisible, Creature Illusion, Chameleon e trade na água. **2026-12-08:** `isSwimming`/`cancelWhileSwimming` em `data/global.lua`; ao entrar na água tira invisibilidade (magia e stealth ring), rooted e feared; as três magias e o trade são recusados na água (mensagem genérica, `ASSUMED(15.40)`). Lacuna: pôr o stealth ring já dentro da água dá invisibilidade até o próximo passo. Servidor ligado sem erro de script; não testado em jogo. | corrigido S |
| A13 | B8 | Rodadas de combate (manual 5.3.1), conferido no Canary em 2026-12-08: ataque em intervalo fixo e um alvo por vez; até 2 bloqueios guardados, repostos a 1 por segundo (`Creature::onThink`/`blockHit`), o que dá no máximo 2 bloqueios numa rodada de 2 s, como em TibiaWiki "Formulae" ("protects you only from hits of two creatures in a single round"); puff (`CONST_ME_POFF`) quando a defesa bloqueia e faíscas (`CONST_ME_BLOCKHIT`) quando a armadura segura. Armadura: Canary reduz entre armadura/2 e armadura − 1; a TibiaWiki dá 0,475 × armadura a 0,95 × armadura − 1, mas sem fonte oficial e com cópias divergentes (OTLand, TibiaQA); o exemplo do TibiaQA (4 a 7) bate com o Canary. Mantido como está. Cliente: só mostra os efeitos e o número de dano. | confere |
| A14 | B9 | Tipos de dano, Mantra e Elemental Bond (manual 5.3.2 e 5.3.3, tibia.com, lido em 2026-12-08). Fontes divergem sobre o Mantra: a TibiaWiki (página "Mantra", 15.00) diz só fire, ice, energy e earth; o manual do tibia.com, mais recente, lista Fire, Earth, Ice, Energy, Holy, Death, Life Drain e Mana Drain; seguido o manual. Canary antes: o Mantra **nunca reduzia dano de vida** (`applyMantraAbsorb` só agia em valor negativo, mas `combatBlockHit` já passa o dano positivo), cobria só 4 elementos e não valia para Mana Drain; monk sem arma de punho lançava magia com dano inteiro (o manual diz metade, como Physical; toda arma de punho da TibiaWiki tem bond). **2026-12-08:** `applyMantraAbsorb` age nos dois sinais e nos 8 tipos; Mana Drain direto passa pelo Mantra em `combatChangeMana`; em `Combat::getCombatDamage`, monk sem bond em magia de ataque causa metade do dano como Physical. Já certo: Mantra depois das resistências e fora do dano por condição; ataque normal não muda com o bond. Lacuna: o Mantra é redução fixa, e o manual diz que soma "como armadura" (sem fórmula oficial). Compilado, não testado em jogo. | corrigido S |
| A15 | B10 | Crítico, Life Leech e Mana Leech (manual 5.3.5). O texto do manual é antigo: fala em "chance" de leech e em itens carregados por tempo (Charging, removido na 11.40); hoje vêm de imbuements, Wheel e augments e o leech sempre acontece. Fontes atuais (TibiaWiki "Imbuing", "Basic Strike", "Powerful Strike" e "Formulae", lidas em 2026-12-08): Vampirism 5/10/25%, Void 3/5/8%, Strike +5% de chance e +5/15/40% de dano crítico desde o Summer Update 2025 (21/07/2025, com a Weapon Proficiency; antes 10% e 15/25/50%); leech por criatura = dano × leech × (0,1·N + 0,9)/N, **arredondado para cima**; o dano além da vida do alvo conta; o bônus de dano do Prey não conta; o crítico conta. Canary: Vampirism e Void certos; Strike com os valores antigos; leech arredondado ao mais próximo, limitado pela vida do alvo e somando o bônus do Prey. **2026-12-08:** `imbuements.xml` com os valores de 2025; `calculateLeechAmount` arredonda para cima; `combatChangeHealth` calcula o leech sobre o dano sem limite e sem o bônus do Prey (`CombatDamage::leechExcludedDamage`). Lacuna: com Magic Shield no alvo, a parte absorvida pela mana não conta para o leech (sem fonte oficial). Cliente: textos dos imbuements vêm do servidor, nada a mudar. Compilado, não testado em jogo. | corrigido S |
| A16 | B11 | Combate à distância (manual 5.3.6: chance cai com a distância, penalidade a 1 sqm, arco/besta de 2 mãos, arma de arremesso às vezes quebra). Fontes: TibiaWiki "Formulae" > Chance to hit (página já cita os ajustes de vocação de 2026), "Ammunition" e "Throwing Weapons", lidas em 2026-12-08. Canary tinha três defeitos: (1) toda munição com `maxhitchance` diferente de 75, 90 ou 100 (flecha comum 91, bolt 87, onyx 94...) ganhava **chance fixa**, sem perícia nem distância; o mesmo para armas de arremesso com 76 ou 80; (2) os limites eram aplicados à perícia e não ao resultado (arco parava em 89%), e a coluna da Sniper Arrow tinha números diferentes nas distâncias 2 e 3; (3) o bônus de chance da Weapon Proficiency só entrava com arco que tem Hit% próprio. **2026-12-08:** `WeaponDistance::useWeapon` usa as três colunas da TibiaWiki (arremesso até 75%; munição limitada pelo Max Hit Chance dela; Sniper Arrow na coluna própria), Hit% do arco e proficiência somados depois; `maxhitchance` de 17 munições igual à TibiaWiki (arrow 90, bolt e piercing bolt 86, sniper 99, onyx e envenomed 92, simple arrow 90, spectral bolt 90 etc.); arma de arremesso ignora o `maxhitchance` (a TibiaWiki não dá esse valor para ela). Suposição: distância 7 com munição fica com os valores antigos (a tabela não tem a linha). Já certo: quebra de arma de arremesso (`breakChance`), nível mínimo (uso "impróprio" abaixo do nível). Compilado, não testado em jogo. | corrigido S |
| A17 | B12 | Tibiadrome (manual 5.3.14): plano em [tibiadrome.md](tibiadrome.md). O Canary não tem a arena (monstros, NPC, ondas, modificadores, rotação); tem as poções de prêmio (conferem com a TibiaWiki), o título sem checagem e a categoria Drome Score sem pontos. O cliente oficial não tem pacote próprio. **2026-12-08:** cliente com a coluna "Score" na categoria Drome Score (tibia.com). **2026-12-08 (sessão à parte):** arena construída no Canary (seção 7 de [tibiadrome.md](tibiadrome.md); fork `1c02e8c11`), só Thais com mapa completo; não testado em jogo. | corrigido S e C |
| A18 | B2 | Logout block e PZ block (manual 5.3.12 c, 5.3.7; TibiaWiki "Logout Block" e "Protection Zone Block", lidas em 2026-12-08). Já certo no Canary: logout block de 60 s ao atacar, ser atacado, causar ou receber dano por qualquer meio (condições e campos passam por `blockHit`) e ao lançar magia ou runa ofensiva; PZ block ao atacar jogador, exceto party, guild e revide; campos dão PZ block no Retro Open (B6) e no Expert Mode (B3); PZ block barra entrar em PZ (inclusive as pirâmides de Ankrahmun, que são PZ comum); não sai da party com logout block (B4); mensagens "You may not logout during or immediately after a fight!" e "You can not enter a protection zone after attacking another player.". Faltava: (1) os 15 min só valiam para morte **injustificada**; a TibiaWiki diz "no matter if it's justified or not"; (2) PZ block sozinho (situações do Expert Mode, `addPzLockTicks`) não impedia o logout; (3) entrar em PZ não tirava o logout block (só escondia o ícone; voltava ao sair); (4) os ícones de logout block e PZ block apareciam juntos. **2026-12-08:** `Player::onKilledPlayer` dá 15 min a todo golpe final em jogador fora de arena; `ProtocolGame::logout` recusa também com `isPzLocked()`; `Player::onChangeZone` tira o `CONDITION_INFIGHT` ao entrar em PZ sem PZ block; `getClientIcons` tira as espadas comuns quando há PZ block. Suposição: só o golpe final recebe os 15 min (o manual fala em "killed"; sem fonte para quem só ajudou). Cliente: ícones e textos já conferidos (A12), nada a mudar. Compilado e instalado (backup em `backup-exe/2026-12-08-b2-logout-pz-block`), servidor subiu até "server online"; não testado em jogo. | corrigido S |
| A9 | B5 | Molduras de PvP: o cliente desenhava a moldura no mesmo quadrado que a battle list e a party list usam para hover/alvo, então passar o mouse na lista apagava a moldura; a opção "Show PvP Frames" estava desativada ("Not available yet."). O Canary não punha moldura no próprio personagem nem nos summons, contra o manual 5.3.12 e. **2026-12-08:** moldura separada (`Creature:setPvpFrame`), opção ligada com o texto oficial (`optionsmenu_show_frames_pvp_help`); no Canary, amarela no próprio personagem em situação ativa e summon com a moldura do dono (`ASSUMED(15.40)`: o Canary guarda situações só por jogador). Compilado, não testado em jogo. | corrigido C+S |
| A9 | B1 | Widget `game_unjustifiedpoints`: a barra ignora o byte de progresso de 0xB7 e usa limites fixos 3/5/10; cor e textos diferentes dos oficiais. Detalhes em [caveiras.md](caveiras.md), seção 5. **2026-12-08:** barra pelo byte de progresso, cores e textos oficiais ([caveiras.md](caveiras.md) seção 7). | corrigido C |
| A10 | B6 | 0x17: o cliente descarta o bool das molduras de PvP e ignora o bool do Expert Mode (botões sempre visíveis); o Canary envia os dois como 0 no perfil 15.40. Ver [tipos-de-mundo.md](tipos-de-mundo.md), 4.1. **2026-12-08:** Canary envia os dois bools no Open; cliente guarda os dois e esconde o Expert Mode fora do Open (seção 6.2). | corrigido C+S |
| A11 | B6 | Site: `pvptype` do login vem de `CanaryWorld.php`, mas o `.env` aponta para um `config.lua` que não existe; o mundo aparece como Open (0) em vez de Retro Open (3). **2026-12-08:** `OT_CANARY_CONFIG` aponta para `meu-server` e `CanaryWorld::pvpType()` devolve 3 com `worldType = "pvp"`; no mesmo `.env`, `OT_EVENTS_JSON` também apontava para a pasta antiga (calendário de eventos do login vazio) e foi corrigido (backup em `D:\OT SERVER\backup\site-env-2026-12-08`). Conferido com `php artisan tinker` e chamando `ClientLoginController` (tipo `eventschedule`); site fora do ar, login com personagem não testado. | corrigido site |

## 5. Etapas (marcar [x] ao fazer)

- [x] Fase 0: separar o manual em blocos e fazer a primeira leitura de pacotes (este documento).
- [x] Fase 1 (B1 a B12 feitos em 2026-12-08): pesquisa atualizada por bloco (tibia.com, TibiaWiki/Fandom), anotando a
      data e a versão de cada fonte. A TibiaWiki BR e as notícias do tibia.com de 2014 pedem verificação anti-robô e não
      foram lidas (ver [tipos-de-mundo.md](tipos-de-mundo.md) seção 5).
- [x] Fase 2 (B1 a B12 feitos em 2026-12-08): análise dos arquivos oficiais por bloco: pacotes (`pacotes 1540`), `client.exe`
      (0x93, 0xA0, 0xA7), imagens do rcc, textos do cliente oficial; e o caminho no Canary.
- [x] Fase 3 (2026-12-08): plano próprio para os blocos maiores ([caveiras.md](caveiras.md), [tipos-de-mundo.md](tipos-de-mundo.md),
      [tibiadrome.md](tibiadrome.md)); os outros ficaram nos achados da seção 4 (A1 a A18). Roteiros:
      [roteiro-teste.md](roteiro-teste.md) e [tibiadrome-roteiro-teste.md](tibiadrome-roteiro-teste.md).
- [x] Fase 4 (2026-12-08): correções e implementações de B1 a B12 no Canary e no cliente, compiladas, instaladas e com o
      servidor subindo sem erro; testes offline onde havia (suíte `pvp`). Enviadas aos forks.
- [ ] Fase 5: rodar os dois roteiros em jogo, com dois ou três personagens, nos tipos de mundo que cada caso pede.
- [ ] Tibiadrome: mapa dos dromes de Edron, Rathleton, Ankrahmun e Kazordoon ([tibiadrome.md](tibiadrome.md) seção 5).

## 6. Pontos em aberto

- O manual não traz data. Números que costumam mudar e precisam de fonte recente: limites e durações de caveira, bônus de
  Shared XP, regra de 2/3 de nível, duração do PZ após kill, regras de Retro Open PvP (o manual não fala desse tipo).
- Testar PvP em jogo exige dois personagens conectados ao Canary local ao mesmo tempo.
