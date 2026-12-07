---
tipo: analise
status: ponto-no-tempo
area: roda
versao: "15.40"
---

# Análise completa da Wheel of Destiny (2026-12-04)

Só leitura: nada foi alterado em código. É a lista para decidirmos e corrigirmos por partes. Mapa do sistema em `docs/funcionalidades/roda-do-destino/mapa-do-sistema.md`, mods supremos em `docs/funcionalidades/roda-do-destino/mods-supremos.md`.

## 1. Defeito relatado: grau do mod não aumenta vida, mana e capacidade

**Causa confirmada (servidor):** o Canary não aplica o bônus de grau em vida, mana e capacidade.
- `PlayerWheel::improveGemGrade` (`player_wheel.cpp:1564`) só grava o grau (`m_basicGrades` / `m_supremeGrades`), conta `m_modsMaxGrade` (ponto de promoção no grau IV) e chama `loadPlayerBonusData()`.
- `loadPlayerBonusData` → `registerPlayerBonusData` (linha 2299) soma só `m_playerBonusData.stats.{health,mana,capacity}`, que vêm das fatias (`io_wheel.cpp`) e das gemas (`wheel_gems.cpp`). Nenhum trecho soma `grau × 5`.
- O cliente só **mostra** o número: `Workshop.updateSummary` (`workshop.lua:97`) calcula `soma dos graus × 5` localmente. Por isso o resumo diz +5 e o personagem não muda.

**Regra confirmada** (notícia oficial CipSoft "Gems Polished Up!", 09/11/2026, texto lido por inteiro em <https://tibiaroute.com/news/Gems-Polished-Up-9030-yJge>): "Each mod upgrade from Grade I to Grade IV will grant you +5 hit points, mana and capacity." O grau IV continua dando 1 ponto de promoção, e há uma caixa de resumo no Fragment Workshop. Cada mod tem 3 melhorias (II, III, IV), então um mod no máximo dá +15 de cada. O texto não limita a mods que estejam em gema, e o resumo do cliente já conta todos os mods melhorados; manter assim.

**Correção proposta (servidor, pequena):** em `loadPlayerBonusData`, depois de `loadRevelationPerks`, somar `5 × (soma dos graus de m_basicGrades e m_supremeGrades das vocações válidas)` em `stats.health`, `stats.mana` e `stats.capacity`. Capacidade já é multiplicada por 100 em `player.cpp:5463`, então somar 5 inteiro. Precisa recompilar o servidor (regra: servidor fechado, backup em `backup-exe/`).

## 2. Outros achados no servidor (`player_wheel.cpp`, `wheel_gems.cpp`)

| # | Achado | Gravidade |
|---|---|---|
| 1 | Graus só são gravados em `saveKVModGrades` no logout/salvamento do jogador. Se o servidor cair depois de gastar fragmentos e ouro, o grau some e o gasto fica perdido. Gravar no `improveGemGrade`. | média |
| 2 | Regra de grau por gema: a de 2024 (grau limitado pelos mods anteriores) foi **substituída** pela notícia de 09/11/2026: "the highest grade you have unlocked for a mod now always applies", sem olhar os mods anteriores. O servidor (`processActiveGems`) já faz isso. Nada a mudar. | ok (confirmado) |
| 3 | Limite de gemas reveladas está em 225 (`WHEEL_MAX_REVEALED_GEMS`, `wheel_definitions.hpp:310`; no cliente `MAX_GEMS` em `gematelier.lua:21` e o texto em `icons.lua:1170`). A notícia oficial de **21/06/2024** (print do usuário, "Summer Update Changes during Test Server") diz: limite do Gem Atelier de 225 para **600**. Nenhuma notícia posterior muda isso. Trocar nos três lugares. | **divergente** |
| 10 | Beam Mastery: a notícia de 21/06/2024 diz que o dano aumentado vale para **todos** os alvos do feixe, não só os 3 primeiros. `getBeamAffectedTotal` (`player_wheel.cpp:4177`) fixa em 3. Manter o corte de 3 só para a redução de recarga, se for essa a regra (não confirmada). | **divergente** |
| 11 | Os custos de grau e os fragmentos de desmontar (1-5 / 2-10 / 1-5) e de triturar (1-4 / 2-8 / 1-4, `crushers.lua`) batem com a notícia de 21/06/2024. Grau IV = 50% do grau I, regra de 50% mínimo de recarga (`spells.cpp:872`), recarga de grupo 2 s das magias de alvo único (Ultimate Flame Strike e Annihilation) e pontos de promoção (pergaminhos 3+5+9+13+20 = 50, Monk 10) também conferem. | ok |
| 4 | `improveGemGrade` não confere se a posição é um mod válido da vocação do jogador (só confere o tamanho do vetor). Um cliente adulterado gasta recursos num mod inexistente. | baixa |
| 5 | `m_modsMaxGrade` é `uint8_t` e só soma, nunca recalcula; seguro hoje, mas frágil se os mods passarem de 255. | baixa |
| 6 | Multiplicador de grau do servidor (1,1 / 1,2 / 1,5) bate com o oficial (grau IV = +50%). | ok |
| 7 | Custos de grau do servidor: básicos 2kk/5kk/30kk com 5/15/30 lesser; conferem com o post oficial (07/06/2024: 30kk). Supremos: conferir 5kk/12,5kk/75kk com 5/15/30 greater. | conferir |
| 8 | Reshape: fluxo oficial (ações 2 e 5, 0xC5 tipo 1) segue sem captura; Canary cobra e sorteia na hora. | já listado |
| 9 | Mods de redução de recarga: regra oficial de não baixar da metade do recarga base (arredondada para cima); o o guia da Roda cita 50%, conferir no código. | conferir |

## 2.0 Segunda rodada de auditoria (2026-12-04)

| # | Achado | Fonte | Situação |
|---|---|---|---|
| 12 | **Custo do grau III de mod supremo**: servidor cobra 12.000.000 (`getGreaterGradeCost`, `player_wheel.cpp:1652`); oficial e cliente (`icons.lua:963`) usam 12.500.000. O cliente mostra um preço e o servidor cobra outro. | notícia 21/06/2024 + wiki | **divergente, corrigir no servidor** |
| 13 | **Estágio de Revelation**: `getPlayerSliceStage` (`player_wheel.cpp:3042`) soma `m_modsMaxGrade` (pontos de promoção dos mods) aos pontos de **cada** domínio. Os pontos dos mods entram no total gastável, não num domínio; somar nos quatro adianta os estágios sem o jogador ter investido no domínio. Limiares 250/500/1000 estão certos. | notícias 2022 e 2026 (estágio = pontos investidos no domínio + Revelation Mastery) | **suspeito**; confirmar em jogo e no planner |
| 14 | **Teto de resistência de gemas (30%)**: `addResistance` só soma, sem teto. O o guia da Roda cita o teto do planner. | planner (bloqueado por Cloudflare) | a confirmar, depois implementar |
| 15 | Momentum dos mods de recarga: servidor (`0,33 × grau`, 1 no grau III) e cliente (`baseII = 0.33`) concordam entre si; **nenhuma fonte oficial** do valor. Mesmo caso dos 900 s do Avatar (cliente e servidor iguais). | sem fonte | só confirmar no jogo oficial |
| 16 | Pontos de vida, mana e capacidade por ponto de cada fatia e por vocação (`io_wheel.cpp` 520-940; `bonusStep` do cliente) e perks de magia: não dá para conferir sem o planner oficial. | planner/prints | **precisa de prints do usuário** |

## 2.0b Dados oficiais do planner (tibia.com, lidos em 2026-12-04)

Fonte: `https://static.tibia.com/javascripts/wheelofdestiny/SkillwheelStringsJsonLibrary.json` (versão 622d5ad2…; 118 KB, aberta no navegador do app, que o Cloudflare não bloqueou). O cálculo em si está em `skillgrid.js`, um módulo WebAssembly de 480 KB que não consegui ler como texto; o `wheelofdestinyplanner.min.js` é só a interface. O JSON tem 49 mods básicos, 114 supremos (bate com o client.exe), perks pequenos, médios e grandes, e os limites.

**Limites oficiais (texto do planner):** recarga nunca abaixo de 50% da base; resistências de gemas somam no máximo 30%; alcance de magia no máximo 10; alvos em cadeia no máximo 12.

**Conferido contra o servidor** (`wheel_gems.cpp`): resistências dos 49 mods básicos (1%, 2%, 1,5%/-1%, 3%/-2%, 3% de drain), vida/mana/capacidade por vocação dos mods de vida (31, 38-41) e de mana (33-37), multiplicador de grau (1,1 / 1,2 / 1,5), Dodge 0,28%, Crítico 2%, Life Leech 2%, Mana Leech 0,8%, Ultimate Healing 5%, Gift of Life 150, Momentum dos mods de recarga (0 / 0,33 / 0,66 / 1%) e Avatar -900 s. **Tudo certo.** O texto oficial do Revelation Mastery confirma que ele conta como pontos do domínio.

| # | Divergência nova | Oficial | Servidor | Cliente |
|---|---|---|---|---|
| 17 | **Monk sem capacidade nos mods de capacidade** (ids 44-48) | Monk: +250 (cap + resistência) e +500 (cap) | `getCapacityValue` não tem entrada do Monk, devolve 0 | conferir `bonusStep` do Monk (tem capacidade) |
| 18 | **Mitigation Multiplier** (mod 30) | 20% / 22% / 24% / 30% nos graus I a IV | 500 (5%) com os mesmos multiplicadores | 5% (`icons.lua:816`, `:1015`) |
| 19 | **Teto de 30% de resistência de gemas** (resolve o item 14) | existe | não existe (`addResistance` só soma) | não existe |
| 20 | Mods 32, 42 e 43 do oficial não têm efeito (ficam "unknown"); o servidor define `Vocation_Mixed`/`Mixed2` (42/43) mas eles nunca são sorteados | n/a | código morto, sem efeito | n/a |

Sobre o 18: o texto oficial diz "Increases your mitigation multiplicatively" com 20,00%; confirmar em jogo se o valor mostrado no cliente oficial é 20% ou se é 5% somado ao do Dedication. Sobre o 19: o texto não diz se o teto é por elemento ou somado entre elementos; o mais provável é por elemento.

## 2.0c Perks de Revelation (grandes) e de convicção (médios): planner oficial x servidor

Fonte: o mesmo JSON do planner (`LargePerkInfos` com 16 perks e `MediumPerkInfos` com 47). O valor por ponto das fatias (Dedication) e os valores numéricos dos perks médios não estão no JSON (ficam no WebAssembly `skillgrid.js`); só aparecem nos tooltips do planner.

**Estágio de Revelation:** estágio 1, 2 e 3 dão +4, +9 e +20 de dano e cura; o servidor usa 4/9/20 (`io_wheel.hpp:45`). Certo.

**Conferidos e certos:** Gift of Life (20/25/30% de vida e mana, recarga 30/20/10 h), Executioner's Throw (100/125/150%, 18/14/10 s), Divine Empowerment (8/10/12%, 32/28/24 s), Twin Bursts (20/40/60%, 22/18/14 s), os cinco Avatars (5/10/15% e recarga 120/90/60 min) e Spiritual Outburst (24/20/16 s). Beam Mastery: bônus de 10/12/14% por alvo com teto de 30/36/42% (3 alvos) e -1 s de recarga por alvo até 3 s, como o servidor faz. Isso **reduz** o item 10: o corte em 3 está certo; só falta confirmar que o bônus acumulado vale para todos os alvos do feixe e o dano de 25/40/70% nos tiles adjacentes.

| # | Divergência | Oficial (planner 2026) | Servidor / cliente |
|---|---|---|---|
| 21 | **Sorcerer: Lord of Destruction no lugar de Drain Body** | perk grande 8 = Lord of Destruction; o mod supremo 58 é "RM Lord of Destruction"; "Drain Body" não aparece em nenhum texto | servidor: `applyBlueStageBonus` usa `drainBody`; cliente: `bonus.lua:1598`, `icons.lua:896/1106`, `wheelclass.lua:1406` ainda dizem Drain Body; `Lord of Destruction` não existe no servidor |
| 22 | **Lord of Destruction** (a implementar) | +2/3/4% de dano de fogo (Master of Flames), +2/3/4% de chance de crítico (Master of Thunder), +15/25,5/30% de dano crítico (Master of Decay) | ausente |
| 23 | **Combat Mastery** (Knight) | menos dano recebido quanto menor a sua vida (1% a cada 14/12/10% de vida perdida, dobrado com escudo) e mais dano causado quanto menor a vida do alvo (idem, dobrado com arma de duas mãos) | servidor usa a versão antiga: defesa +10/20/30 com escudo e +4/8/12% de crítico com duas mãos (`checkCombatMastery`) |
| 24 | **Divine Grenade** | +16% de dano base por estágio adicional | servidor: +30/60/100% (`checkDivineGrenade`) |
| 25 | **Blessing of the Grove** | cura +5/7,5/10% em alvos abaixo de 60% de vida, dobrada abaixo de 30% | servidor: 6/9/12% (≤60%) e 12/18/24% (≤30%) |
| 26 | Ascetic, Lord of Destruction, Spiritual Outburst (37,5/50/62,5% na repetição) e Combat Mastery: sem conferência de código | texto oficial acima | só conferir lendo `spiritual_outburst.lua` e o combate do Monk |

Não são regras da 15.40 recente, mas da versão atual do planner (que já traz os 114 mods supremos da 15.40). O item 21 é o mais sério: o servidor e o cliente tratam como Drain Body o que na 15.40 já é Lord of Destruction.

## 2.1 Por que o defeito do +5 passou despercebido, e como evitar

O +5 por grau saiu na notícia de 09/11/2026, que muda a regra de 2024 (por exemplo, a regra "grau limitado pelos mods anteriores" caiu). As páginas antigas (TibiaWiki, fórum do test server de 2024) ainda mostram a regra velha e não trazem o +5. Regra de trabalho: **a notícia mais recente vence**, e cada regra da Roda precisa de uma linha com fonte, data e onde é aplicada (matriz abaixo). Só a tela do cliente mostrar o número não prova que o servidor aplica.

## 2.2 Matriz de regras (ordem para auditar; ok = conferido no código em 2026-12-04 ou no o guia da Roda)

| Funcionalidade | Regra e fonte | Situação |
|---|---|---|
| Pontos | 1 por nível a partir do 51, Premium promovido (wiki, 2022); pergaminhos 50, Hunting Task 50, Monk 10 | ok |
| Pontos por mods | +1 por mod no grau IV (notícias 2024 e 2026) | ok no servidor; limite de 69 do wiki não é aplicado, só informativo |
| Bônus de grau | +5 vida, mana e capacidade por melhoria (09/11/2026) | **faltando no servidor** |
| Grau no gem | maior grau liberado vale sempre (09/11/2026) | ok |
| Grau IV | 50% do grau I (21/06/2024) | ok |
| Custos de grau | 2/5/30 kk básicos, 5/12,5/75 kk supremos; 5/15/30 fragmentos | ok (supremos: conferir valor exato no código) |
| Encaixes | 8 encaixes na ordem fixa, +1 dano e cura por perk (09/11/2026) | ok |
| Revelation Mastery | 125 pontos no domínio, 4 fatias (09/11/2026) | ok |
| Sem domínio/afinidade | qualquer encaixe da mesma qualidade (09/11/2026) | ok |
| Reshape | Premium, em templo, ouro e fragmentos por slot (09/11/2026) | ok; texto "temple" x zona de proteção: o servidor usa protection zone |
| Revelar | custos 125k/1kk/6kk; limite de gemas | **limite divergente (600)** |
| Desmontar e triturar | fragmentos acima | ok |
| Novos mods supremos | 4 por vocação (09/11/2026) | aplicado sem teste em jogo |
| Recarga | mínimo 50% da base; mods de recarga dão chance de Momentum; Avatar com 900 s | 50% ok; Momentum e Avatar conferir valores |
| Beam Mastery | dano em todos os alvos (21/06/2024) | **divergente** |
| Revelation stages | 250/500/1000 pontos por domínio (wiki) | conferir no código |
| Gift of Life, perks de magia, resistências (teto 30%) | planner oficial | conferir por vocação (próxima etapa) |
| Presets, exportar/importar | só no cliente | testado em jogo |

## 3. Achados no cliente

- Resumo de bônus em `workshop.lua` conta tudo que o servidor mandou; depois da correção do servidor o número passa a bater com a ficha do jogador. Acrescentar teste offline com pacote simulado.
- Pendências já listadas no o guia da Roda (seção 5): visual dos graus bloqueados, texto dos ids 97 e 105 (`ASSUMED(15.40)`), exportação antiga de 4 bytes, `onGemAtelierGem`/`onGemAtelierMods` sem uso.
- Troca de domínio da gema (post oficial): "não deve ser limitada por melhorias"; para liberar, a gema sai do encaixe. Conferir se o cliente respeita.
- Filtros do Workshop (qualidade, grau, mods nas gemas encaixadas): conferir contra o oficial.

## 4. Fontes e limites da pesquisa

- Lido por inteiro: backup do fórum do test server 2024 (<https://tibia-forum-backup.pages.dev/2024-summer-test/433>). Dados de **2024**, podem ter mudado no live. Não menciona o +5 por grau nem pontos de promoção.
- O +5 por grau, a regra "maior grau vale sempre", os 8 encaixes, Revelation Mastery (125 pontos), Reshape em templo para Premium e os 8 novos mods supremos estão na notícia oficial de 09/11/2026 (via espelho TibiaRoute, texto assinado "CipSoft"). Tudo isso já bate com o que o projeto implementa.
- O tibia.com direto bloqueou o navegador do app com verificação anti-bot (Cloudflare); não contornei. Fandom (402) e Reddit (403) também recusaram.
- TibiaWiki (Fandom) abriu no navegador do app (<https://tibia.fandom.com/wiki/Wheel_of_Destiny>), mas o conteúdo é **anterior à 15.40** (ainda fala de afinidade de domínio e Vessel Resonance). Serve só para: limite de 225 gemas reveladas, custos de grau (2kk/5kk/30kk básicos, 5kk/12,5kk/75kk supremos, 5/15/30 fragmentos) e até 69 pontos extras por mods.
- Ainda sem fonte da 15.40 para o **limite de gemas** (225 hoje; 600 no test server de 2024) e para os custos dos supremos; ficam como pendência, sem mudar o valor atual.

## 5. Ordem sugerida

1. (Feito) Regra do +5 por grau confirmada na notícia oficial de 09/11/2026. Resta confirmar o limite de gemas.
2. Servidor: aplicar +5 por grau (vida, mana, capacidade), gravar grau na hora, validar posição do mod. Recompilar com backup.
3. (Fechado) Regra de grau por gema já está certa no servidor.
4. Cliente: teste offline do resumo e teste em jogo (subir grau e ver vida, mana e capacidade mudarem).
5. Reshape só com captura real.

## 6. Lista final de correções (2026-12-04)

**Grupo A, pequenas e confirmadas (servidor, uma recompilação):**
1. +5 vida, mana e capacidade por melhoria de mod (`loadPlayerBonusData`).
2. Gravar o grau no `improveGemGrade` e validar a posição do mod.
3. Limite de gemas 225 para 600 (servidor `wheel_definitions.hpp:310`; cliente `gematelier.lua:21`, `icons.lua:1170`).
4. Custo do grau III supremo 12.000.000 para 12.500.000 (`player_wheel.cpp:1652`).
5. Monk com capacidade nos mods 44 a 48 (`getCapacityValue`: +250 e +500).
6. Teto de 30% de resistência vinda de gemas (por elemento, a confirmar).

**Grupo A aplicado em 2026-12-04 (código alterado; servidor compilado sem erros em `D:\canary-build\bin\canary.exe` (04/12 00:39), instalado em 04/12 com backup em `backup-exe/2026-12-04-roda-grupo-a/`; **testado em jogo pelo usuário: correto**. Teto de 30% por elemento e Monk não foram citados no teste.).** Originais em `D:\OT SERVER\backup\canary-1540-roda-grupoA-2026-12-04\` (servidor e `cliente\`).
- Servidor `player_wheel.cpp`: +5 de vida, mana e capacidade por grau em `loadPlayerBonusData` (soma os graus de todos os mods básicos e dos supremos da vocação); `improveGemGrade` grava o grau na hora (`saveKVModGrades`) e recusa posição que não é mod do jogador; grau III supremo cobra 12.500.000; `addResistance` com teto de 30% por elemento para resistência de gemas (`m_gemResistance`, `ASSUMED(15.40)`: por elemento).
- Servidor `wheel_definitions.hpp`: `WHEEL_MAX_REVEALED_GEMS = 600`, `WHEEL_GEM_RESISTANCE_CAP = 3000`.
- Servidor `wheel_gems.cpp`: Monk com +250 (capacidade + resistência) e +500 (capacidade).
- Cliente: `MAX_GEMS = 600` (`gematelier.lua`), texto "600 revealed gems" e Monk `capacity = 5` em `bonusStep` (`icons.lua`, arquivo em cp1252, editado preservando a codificação). O 5 vem do servidor (`wheelCapacityPerPoint`) e do oficial (gema do Monk +250, igual ao Knight).
- Teste em jogo: subir um grau de mod e ver vida, mana e capacidade +5; revelar gema acima de 225; mod de capacidade num Monk.

**Grupo B, a confirmar antes:**
7. Mitigation Multiplier 5% ou 20% (mod 30).
8. `getPlayerSliceStage` somando pontos de mods nos domínios.
9. Beam Mastery: bônus em todos os alvos e dano de 25/40/70% nos tiles adjacentes.

**Grupo C, grandes (servidor e cliente):**
10. Lord of Destruction no lugar de Drain Body (Sorcerer, perk, mod supremo 58, textos).
11. Combat Mastery novo.
12. Divine Grenade +16% por estágio.
13. Blessing of the Grove 5/7,5/10%.

**Grupo C aplicado em 2026-12-04 (compilado, instalado com backup em `backup-exe/2026-12-04-roda-grupo-c/`; testado em jogo pelo usuário: correto, sem erro no log).** Originais em `D:\OT SERVER\backup\canary-1540-roda-grupoC-2026-12-04\`.
- Divine Grenade: `checkDivineGrenade` = (estágio-1) × 16% (0/16/32). `ASSUMED(15.40)`: estágio 1 é a base.
- Blessing of the Grove: `checkBlessingGroveHealingByTarget` devolve `double` (5/7,5/10%, dobrado abaixo de 30%, só abaixo de 60%). **Não feito:** "curas podem dar crítico" (não achado/investigado no servidor).
- Combat Mastery: `checkCombatMasteryTaken` e `checkCombatMasteryDealt`, chamados em `Game::applyWheelOfDestinyEffectsToDamage` (`game.cpp`). Escudo = item no slot esquerdo com `WEAPON_SHIELD`; duas mãos = `SLOTP_TWO_HAND`. O efeito antigo (defesa e crítico) é zerado em `checkCombatMastery`.
- Lord of Destruction: o estágio continua guardado como "Drain Body" (`stages.drainBody`, lido no Lua por `player:revelationStageWOD("Drain Body")`). Efeito em `data/scripts/eventcallbacks/creature/on_combat_stances.lua` (+2/3/4% fogo, +2/3/4% chance de crítico, +15/25,5/30% dano crítico extra, `ASSUMED(15.40)`: somado ao bônus-base dos Masters). O vazamento do Drain Body segue no código, mas inerte.
- Cliente: textos em `bonus.lua`, `icons.lua` (mod 58) e `wheelclass.lua`.

**Grupo B aplicado em 2026-12-04 (compilado e instalado com backup do exe em `backup-exe/2026-12-04-roda-grupo-b/`; ainda não testado em jogo).** Decisões do usuário: remover a soma (7 e 8 confirmados) e Beam só nos alvos.
- Item 7: planner oficial (`BasicModConfig` mod 30, efeito 9) = 20/22/24/30% nos graus I a IV; servidor `wheel_gems.cpp` passou de 500 para 2000 × multiplicador do grau; cliente `icons.lua` (`bonus1` e `baseI` de 5 para 20).
- Item 8: `getPlayerSliceStage` não soma mais `m_modsMaxGrade` aos quatro domínios (o ponto é gasto como qualquer outro e já entra pelos slots). O total gastável (linha ~934) continua somando.
- Item 9: o bônus de dano do Beam Mastery (10/12/14% por alvo, até 3 alvos) agora é somado uma vez antes do laço em `combat.cpp` e vale para todos os alvos do feixe; `updateBeamMasteryDamage` só reduz a recarga (1 s por alvo, máx. 3 s). Os 25/40/70% nos tiles adjacentes seguem sem confirmação (Grupo D). Original de `combat.cpp` não foi guardado (servidor sem git); a mudança é só o bloco comentado "beam mastery" antes do laço.
- Teste em jogo: mod 30 no grau I deve dar +20% de mitigação; estágio da Revelation não sobe só por ter mods grau IV; Sorcerer com Beam Mastery atinge 1, 2 e 3+ alvos com o mesmo bônus em todos.

**Grupo B testado em jogo pelo usuário: correto (2026-12-04).**

**Grupo D, resultado da conferência dos perks médios (planner oficial `MediumPerkInfos` x servidor, 2026-12-04; nada alterado ainda):**

| Perk | Planner oficial | Servidor | Situação |
|---|---|---|---|
| Battle Instinct | +6 escudo e +1 arma a cada criatura a partir de 5 adjacentes (até 8) | `checkBattleInstinct` igual | ok |
| Positional Tactics | +3 distância sem monstro a 1 sqm; senão +3 mágica santa e +3 cura | `checkPositionalTactics` igual | ok |
| Runic Mastery | 25% de chance de +10% (ou +20% com runa da vocação) no nível mágico | `combat.cpp:141/1973` igual | ok |
| Focus Mastery | +35% no próximo dano em 12 s; **recarga primária -2 s** | +35% e 12 s ok; o -2 s não foi achado | conferir |
| Sanctuary | +10% dano/cura em alvos adjacentes; Harmony consumida: campo de 5 s, +2% por Harmony | só o campo com 2% por Harmony (`spells.cpp`); os +10% adjacentes não foram achados | conferir |
| **Battle Healing** | magias de cura +10%, **dobrado com escudo** | `checkBattleHealingAmount`/`healIfBattleHealingActive`: cura própria de escudo×0,2 quando um monstro ataca (versão antiga) | **divergente** |
| **Ballistic Mastery** | besta: +10% dano crítico extra; arco: **+4%** pierce físico e santo | arco com **2%** | **divergente** |
| **Healing Link** | cura 25% do valor aplicado em si ao usar Nature's Embrace/Heal Friend | `damage.healingLink += 10` (10%) | **divergente** |
| Guiding Presence | aura que divide a mantra e aumenta bônus passivos de grupo em 33% | `party.cpp:applyGuidingPresence` (não conferido o valor) | conferir |

**Aplicado em 2026-12-04 (compilado e instalado, backup do exe em `backup-exe/2026-12-04-roda-grupo-d/`, originais em `D:\OT SERVER\backup\canary-1540-roda-grupoD-2026-12-04\`; ainda não testado em jogo):** Battle Healing agora é +10% (20% com escudo) nas magias de cura (`checkBattleHealingBonus`, usado em `applyWheelOfDestinyHealing`; a cura própria antiga foi desligada em `healIfBattleHealingActive`); Ballistic Mastery com arco 4%; Healing Link 25%. Textos do cliente em `bonus.lua` atualizados.

**Grupo D testado em jogo pelo usuário: correto.** **Sanctuary aplicado em 2026-12-04 (instalado, backup em `backup-exe/2026-12-04-roda-sanctuary/`; não testado):** +10% de dano e cura em alvos adjacentes (distância 1, mesmo andar, não em si mesmo, `ASSUMED(15.40)`) em `applyWheelOfDestinyEffectsToDamage` e `applyWheelOfDestinyHealing` (`game.cpp`). **Ainda não implementados:** Focus Mastery com recarga primária -2 s (não há mecanismo simples; falta saber quais magias entram) e Guiding Presence com +33% nos bônus passivos de grupo (o servidor só divide metade da mantra, `party.cpp`); Beam Mastery nos tiles adjacentes (25/40/70%) e crítico de cura do Blessing of the Grove continuam sem fonte confirmada.

**TibiaWiki Conviction Perks (PDF de 2026, histórico cita a "Vocation Adjustments Update 2026" de 16/06/2026) x planner:** confirmam o planner: Sanctuary (+10% dano em inimigos adjacentes e +10% cura em aliados adjacentes), Ballistic Mastery (arco +4% pierce), Guiding Presence (+33% nos bônus passivos de grupo), Focus Mastery +35% em 12 s. **Conflitam com o planner (a decidir com a notícia de 16/06/2026):** Battle Healing "triplicado com escudo" (wiki) x dobrado (planner, aplicado); Healing Link 10% (wiki) x 25% (planner, aplicado); Focus Mastery "reduz a recarga **de grupo** das Focus Spells em 2 s" (wiki) x "recarga **primária** -2 s" (planner), ainda não implementado; Battle Instinct na wiki repete o texto de Battle Healing (página incompleta). Augmentations da wiki a conferir contra o planner: Strong Ethereal Spear, Divine Dazzle, Shield Slam (75% total), Front Sweep (+2 sqm).

**Decisão do usuário (2026-12-04): em conflito entre a wiki e o planner, vale o planner** (Battle Healing dobrado, Healing Link 25%, Focus Mastery com recarga primária; este último ainda não implementado).

**Conferência de augmentations, Ascetic e Spiritual Outburst contra o planner (2026-12-04, sem alterar código):**
- Todas as 25 augmentations de `IOWheel::initialize*Spells` (`io_wheel.cpp`) batem com `MediumPerkInfos` do planner. Diferenças só de arredondamento (o campo é inteiro): Terra Wave 6,5% vira 7% e Groundshaker 12,5% vira 13%. Flurry of Blows +1 de alcance não é aplicado (sem campo). O crítico de 10% que a wiki cita na Great Fire Wave não existe no planner, então não vale.
- Ascetic: autoataques +100/200/300% da mantra (`combat.cpp:859`) e base do Harmony +1/2/3% (`Player::getHarmonyBonus`) conferem.
- Spiritual Outburst: repetição 37,5/50/62,5% (`spiritual_outburst.lua`) e recarga 24/20/16 s conferem. A cadeia usa 6 (mais o alvo inicial); o planner diz "7 inimigos adicionais" igual em todos os estágios, então a contagem exata do servidor fica a confirmar em jogo.

**Pendências resolvidas pelo planner em 2026-12-04 (compilado e instalado, backup do exe em `backup-exe/2026-12-04-roda-grupo-e/`, originais em `D:\OT SERVER\backup\canary-1540-roda-grupoE-2026-12-04\`; não testado em jogo; decisão do usuário: o planner vale mais que a wiki):**
- Focus Mastery: recarga de Hell's Core e Rage of the Skies -2 s (`addSpellBonus` em `loadPlayerBonusData`; `ASSUMED(15.40)`: é a recarga da própria magia).
- Blessing of the Grove: magias de cura (`instantSpellName` preenchido) podem dar crítico com a chance e o dano crítico do jogador (`applyWheelOfDestinyHealing`, `ASSUMED(15.40)`). O crítico de cura não tem destaque visual próprio.
- Beam Mastery: os tiles vizinhos ao feixe recebem 25/40/70% do dano inicial (`checkBeamMasteryAdjacentPercent` e bloco depois do laço em `Combat::CombatFunc`).
- Guiding Presence +33% nos bônus passivos de grupo: o servidor não tem "bônus passivos de grupo" para multiplicar (só a mantra compartilhada), então continua sem implementar.
- Dedication por ponto: o planner não traz esses números (cálculo em WebAssembly); continua pendente.

**Guiding Presence aplicado em 2026-12-04 (fonte: print da TibiaWiki.com.br, versão de 02/09/2026, e planner; instalado com backup em `backup-exe/2026-12-04-roda-guiding-presence/`; originais de `party.cpp/.hpp` em `D:\OT SERVER\backup\canary-1540-roda-grupoE-2026-12-04\`; não testado):** a mantra agora é compartilhada em 100% (`Party::applyGuidingPresence`, antes 50%). Para membros da party com um Monk com Guiding Presence (o Monk não recebe): Knight leva 4% menos dano, Paladin causa 8% mais com ataques básicos (melee/ranged), Sorcerer causa 8% mais com magias e runas (`ORIGIN_SPELL`), Druid cura 16% mais com magias e runas (`game.cpp`, `partyHasGuidingPresence`). `ASSUMED(15.40)`: valem para qualquer membro, sem limite de distância, e os valores são os já com o +33% (3/6/6/12% × 1,33). Os bônus passivos de grupo sem o perk não estão implementados (valores desconhecidos).

**Dedication (print da TibiaWiki "Wheel of Destiny/Dedication Perks", 2026-12-04):** mana por ponto 1/3/6/6 e capacidade 5/4/2/2 (Knight/Paladin/Druid/Sorcerer) já conferem com `wheelManaPerPoint` e `wheelCapacityPerPoint`; vida por ponto 3/2/1/1 (Knight/Paladin/Druid/Sorcerer) também confere com `wheelHealthPerPoint` (print completo da wiki; o Monk não é citado na wiki e o servidor usa 2 por ponto de vida, 2 de mana e 5 de capacidade, sem fonte). **Mitigation:** 0,075% por ponto (a "Vocation Adjustments Update 2026", 16/06/2026, subiu de 0,03%); `MITIGATION_INCREASE` em `io_wheel.cpp` e `bonus.lua` (`["mitigation"]`) passaram de 0,03 para 0,075 (instalado com backup em `backup-exe/2026-12-04-roda-mitigation-dedication/`; não testado). Originais em `D:\OT SERVER\backup\canary-1540-roda-grupoE-2026-12-04\`.

**Grupo D, só conferir:** valor por ponto das fatias (Dedication), perks médios, Ascetic, Spiritual Outburst (repetição), Reshape (captura).


**Grupo F (2026-12-04; compilado e instalado, backup do exe em `backup-exe/2026-12-04-roda-grupo-f/`, originais em `D:\OT SERVER\backup\canary-1540-roda-grupoF-2026-12-04\`; não testado em jogo):**
- Flurry of Blows, augmentation 1 (Enlarges the affected area): `increase.area` no `io_wheel.cpp`; `flurry_of_blows.lua` usa o novo `AREA_FLURRY_OF_BLOWS_EXPANDED` (`register_spells.lua`) quando `player:getWheelSpellAdditionalArea("Flurry of Blows")`. `ASSUMED(15.40)`: o formato exato da área ampliada não está em nenhuma fonte; é uma fileira a mais à frente e mais larga.
- Decimais: novo `WheelSpellBoost_t::DAMAGE_HALF` (cada unidade = +0,5%), `Increase::damageHalf`, `CombatDamage::damageMultiplierHalf`, somado em `Game::applyWheelOfDestinyEffectsToDamage`. Terra Wave estágio 1 = 6 + 0,5 = 6,5% e Groundshaker estágio 2 = 12 + 0,5 = 12,5% (antes 7% e 13%).
- Limpeza do Drain Body: tudo o que é interno virou Lord of Destruction (`WheelStage_t::LORD_OF_DESTRUCTION`, `stages.lordOfDestruction`, nome "Lord of Destruction" no `setSpellInstant`/`revelationStageWOD`, `on_combat_stances.lua`). Removidos `checkDrainBodyLeech` (e o uso em `game.cpp`, que nunca valia nada porque o debuff não era mais aplicado) e o `addSpellToVector("Drain_Body_Spells")`. Ficaram com o nome antigo, de propósito, só os nomes de enum que o Lua e a Gem Atelier usam (`Sorcerer_RevelationMastery_DrainBody`, `CONDITION_PARAM_DRAIN_BODY`, `drainBodyStage`, `wheelOfDestinyDrainBodyDebuff`).


**Prints da TibiaWiki.com.br (2026-12-04, atualizadas em 16/06/2026):** Spiritual Outburst atinge até 8 inimigos, salto de 2 sqm (`spiritual_outburst.lua`, as duas correntes passaram de 6 para 8 alvos). Divine Dazzle acorrenta até 3 criaturas por 8 s (`divine_dazzle.lua`: base passou de 12 s para 8 s; com o augment, 12 s). Dedication do Monk: um texto colado dava 2 HP, 3 mana e 4 cap por ponto, mas não cita fonte e foge do padrão 1/5 do ganho por nível das outras vocações (Monk 10/10/25 dá 2/2/5), então ficam 2/2/5; a mitigação 0,075% já está aplicada. Só Lua, sem recompilar; originais em `D:\OT SERVER\backup\canary-1540-roda-grupoF-2026-12-04\`.

**Dedication do Monk (2026-12-04, a pedido do usuario, a partir de texto colado sem fonte oficial):** 2 HP, 3 mana e 4 capacidade por ponto (wheelManaPerPoint/wheelCapacityPerPoint em io_wheel.cpp e `bonusStep` em icons.lua; antes 2/2/5). Instalado com backup em `backup-exe/2026-12-04-roda-dedication-monk/`; nao testado.

**Nomes antigos do Drain Body trocados (2026-12-04; instalado com backup em `backup-exe/2026-12-04-roda-rename-lord/`, originais em `D:\OT SERVER\backup\canary-1540-roda-grupoF-2026-12-04\rename\`; nao testado):** `Sorcerer_RevelationMastery_LordOfDestruction`, `CONDITION_PARAM_LORD_OF_DESTRUCTION` (mesmo valor 61), `lordOfDestructionStage` e `wheelOfDestinyLordOfDestructionDebuff`. O servidor nao tem mais nenhum 'Drain Body'. No cliente, `data/json/SkillwheelStringsJsonLibrary.json` (texto oficial extraido do cliente, anterior ao rework) foi trocado para 'Lord of Destruction' (6 ocorrencias; original em `backup/canary-1540-roda-grupoF-2026-12-04/rename/`).

**Visual do critico de cura (pesquisa, 2026-12-04):** a TibiaWiki (Critical Heal e Updates/15.25.3a4a52, 16/06/2026) so diz que existe um efeito proprio, 'Critical Heal Effect' (GIF de 64x64, 1 sqm, causado por uma cura critica). Cor do numero e id do efeito no 15.40 nao constam em nenhuma fonte e nao consegui ver o GIF; por isso nao implementei, a cura critica continua sem efeito visual.
