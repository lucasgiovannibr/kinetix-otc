---
tipo: analise
status: ponto-no-tempo
area: update-1540
versao: "15.40"
---

# Auditoria da implementação 15.40 (2026-12-01 e 2026-12-02)

> **Ponto no tempo (2026-12-01/02): não editar.** O estado atual está em `docs/projeto/pendencias-1540.md`; o que esta auditoria chamou de "desatualizado" nos guias deve ser conferido lá.

Objetivo: dizer tudo o que foi alterado, o que foi deduzido, o que ainda não funciona e o que precisa ser conferido de novo.
Nada do cliente (`otclient`) foi commitado; o Canary local não tem git. Para o fork do Canary há dois commits desta fase (ver 1.3).

Legenda das situações:

- **Testado em jogo**: o usuário abriu o servidor e disse que funcionou.
- **Teste offline**: conferido no cliente sem servidor, com pacotes ou dados simulados.
- **Só sintaxe**: o Lua compila (`loadfile` no cliente) ou o XML/JSON abre, mas nada foi executado.
- **Compilou**: o C++ compilou, sem teste de execução.
- **Sem retorno**: o usuário abriu o servidor e testou, mas não disse o que viu.
- **Suposição**: o desenho do pacote vem da captura do cliente oficial, o significado de cada campo é nosso.

---

## 1. Ambiente

### 1.1 Executáveis

| O quê | Estado | Backup do anterior |
|---|---|---|
| `otclient.exe` (raiz) | build de 2026-12-02 (Store 15.40): inclui Roda, Task Board e Store 15.40 | `backup-exe/2026-12-02-before-store-1540/` (e anteriores: `...before-taskboard-1540`, `...before-wheel-1540`) |
| `canary.exe` (servidor) | build local de 2026-12-02 00:51 (perks 32/33, boost de proficiência do calendário, constantes, tabelas da Roda); o usuário copiou de `D:\canary-build\bin` | `canary-main/backup-exe/2026-12-02-before-perks3233/` (e `...before-wheel-tables`, `...before-effects`) |
| Build do servidor | **sempre local**: `D:\canary-build-compilar.cmd` (grava em `D:\canary-build\bin`, não toca na pasta do servidor). Decisão do usuário em 2026-12-02 | — |

Pendência: a troca do `canary.exe` pelo do calendário foi feita pelo usuário. Confirmar que o log mostra a data de compilação "Dec 2 2026" posterior a 00:51.

### 1.2 Arquivos de dados trocados (originais guardados)

- `canary-main/data/items/proficiencies.json`: agora é o oficial da 1540 (original da 1525 em `backup-exe/2026-12-02-proficiencies/`).
- `canary-main/data/items/items.xml`: +37 itens no fim (36 Moonsilver/Rat Claws etc. + `auric moon sigil`); original em `backup-exe/2026-12-02-proficiencies/items.xml` (só a cópia feita antes dos 36 itens; o sigil entrou depois, sem backup próprio).
- `canary-main/data/items/appearances.dat`: 1540 (feito antes desta fase de auditoria).
- `backup-removed-spells/` do Canary: `expose_weakness.lua` e `sap_strength.lua` (removidos de `data/scripts`).

### 1.3 Fork `lucasgiovannibr/canary` (branch `container-sort`)

Commits desta fase: `d1c18b6` (constantes de efeito), `52536ac` (tabelas da Roda), `5ec0d34` (scripts de magia, stances, `spell_aim.lua`).
**O fork está desatualizado em relação ao Canary local** (calendário, Task Board 15.40, Store 15.40, proficiências, itens, NPC, perks 32/33, Divine Grenade, auditoria de magias, stances antigas). Como a build agora é local, isso só importa se o fork voltar a ser usado. A build do GitHub Actions só passa se o fork tiver todos os scripts citados pelas tabelas da Roda (aconteceu: o teste de fumaça reprovou por "Forked Thorns não encontrada").

### 1.4 Documentação e memória

- Novo: `docs/projeto/analise-update-1540.md` (levantamento do update), este arquivo.
- Atualizados: `docs/referencia/protocolo-rede.md`, `docs/referencia/catalogo-modulos.md`, `docs/projeto/ambiente-local.md`.
- Memória: `pendencias-1540.md` (lista viva), `servidor-build-pelo-fork.md` (build local), `servidor-protocolo-1525.md` (corrigido hoje: o servidor é 15.40).
- **Pontos desatualizados que ainda estão nos guias** (não corrigidos): `docs/projeto/ambiente-local.md` ainda traz "Canary 15.40 (ainda não compilado)" e "O servidor ainda é 15.25: continuar entrando com 1525"; a tabela de pendências antiga do mesmo arquivo lista itens já feitos.

---

## 2. O que foi feito, por sistema

### 2.1 Roda do Destino 15.40 (cliente e servidor) — **testado em jogo**
- Cliente: `parseOpenWheelWindow` com ramo 1540, 8 gem vessels, máscara de vessels, ações de gema (reshape, lock, improve), `modules/game_wheel` só 15.40 (perks por vocação copiados do planner, visual pelas imagens oficiais). Servidor: `player_wheel.cpp`, `io_wheel.cpp`, `protocolgame.cpp` (perfil 1540).
- Tabelas de augments reescritas (`io_wheel.cpp`) pelo planner. **Testado em jogo**. Sem valor nos dados: Flurry of Blows +1 alcance e duração do Divine Dazzle (ver 4.2).
- Suposições: máscara de vessels (bit 7 = primeiro), o planner como fonte da verdade, Special Spells/Focus Spells/Forked Spells como um augment para várias magias (nome com `|`).
- **Falta**: supreme mods novos (bloqueado, ver 5.1); visual dos graus II a IV bloqueados no Workshop e cor dos encaixes travados diferem um pouco do oficial; regras do Reshape no servidor foram feitas, mas só o fluxo principal foi testado.

### 2.2 Magias novas (17) e efeitos — **testado em jogo ("funcionou tudo")**
Ids 298–314: Ethereal Barrage, Divine Barrage, Shield Slam, Death Echo, Thousand Fist Blows, Forked Thorns, Forked Glacier, Lesser Mystic Repulse, Shield Bash e as 8 stances. Cliente: `spells.lua`, ícones nas folhas 32/20 (tiles 187–203). Servidor: `data/scripts/spells/{attack,support}`.
- Efeitos (`CONST_ME_*`) pelos números que o usuário indicou; 55 constantes sem nome (`CONST_ME_EFFECT_<id>`).
- **Suposições**: o ícone de cada magia foi achado por semelhança com a wiki (fracos: Ethereal Barrage, Thousand Fist Blows, Forked Thorns/Forked Glacier); o alcance 1 do Thousand Fist Blows; mana de Shield Slam 90 (da lista da wiki).
- **Ids de magia ≠ ids oficiais**: os do arquivo oficial de proficiências são outros (ver 2.9). O cliente usa os oficiais só nos rótulos da Proficiência.

### 2.3 Stances (8 novas + 3 antigas) — **sem retorno** nos efeitos
- Novas: Master of Decay/Flames/Thunder, Elemental Synthesis, Shared Conservation, Divine Defiance, Aura of Sapped Strength, Aura of Exposed Weakness (efeitos em `eventcallbacks/creature/on_combat_stances.lua`, exclusividade e recarga em `StanceGroup.toggle`).
- Antigas viraram stances: Blood Rage, Protector, Sharpshooter (condições permanentes). Virtues dos monks já eram stances.
- **Aproximações**: críticos do Master of Thunder/Decay (o crítico já foi sorteado quando o callback roda; o de Thunder é uma rolagem extra de 4%, o de Decay escala a parte extra); Magic Level extra do Elemental Synthesis e da Divine Defiance viram % de dano (fórmula `magicLevelShare`); conversão das Masters por janela de 150 ms; Shared Conservation cura outro membro da party num raio de 7 sqm; Aura aplica condição de 16 s com SUBID 77001/77002 em monstros.
- **Não existe**: grupo de recarga "stance" no motor (feito em Lua); o desvio de 12% da Divine Defiance é um evento de Lua; estado das stances não é limpo na morte (só no logout), exceto as com condição (Blood Rage, Protector, Sharpshooter).
- Expose Weakness e Sap Strength foram removidos (a 15.25 os aposentou); a Roda ainda tinha uma tabela citando "Sap Strength" (resolvido pela reescrita).

### 2.4 Fraqueza do Shield Slam e Shield Bash — **sem retorno**
Evento `ShieldSlamWeaken` (50%; 75% com o 2º augment): só reduz o ataque automático de um **jogador** atacado, não o de monstros atacando monstros nem o de um jogador marcado contra monstro.

### 2.5 Modos de mira (crosshair, cursor, alvo) — Death Echo **sem retorno**, Divine Grenade **não testado**
Módulo `game_spellaim` (troca `g_game.talk`), opcode estendido 228, `spell_aim.lua`, opção "Spell aim mode". **Suposição**: o pacote oficial de mira não foi identificado; o esquema (posição por opcode estendido antes das palavras) é nosso. Testado offline: lógica dos 3 modos e o caminho do clique com tile simulado; **falta** o clique real com o mapa real. Divine Grenade passou a `needTarget(false)` e usa a posição (máx. 4 sqm).

### 2.6 Auditoria das magias existentes — **sem retorno**
27 correções de mana, nível, cooldown, premium e poder base (lista no histórico desta sessão e em `docs/projeto/ambiente-local.md`) a partir da wiki. **Limites**: só se comparou poder base onde o script tem `SPELL_BASE_POWER`; scripts com fórmula própria não foram auditados; o comportamento novo do Swift Foot (permite atacar e lançar, -30% de dano) **não foi feito**; Lesser Ethereal Spear e Lesser Front Sweep entraram na lista do cliente com ícones emprestados.

### 2.7 Daily Reward formato 15.40 — **teste offline** (cliente); servidor só sintaxe
`0xE4` sem byte de modo, tipos 1 item, 2 Prey Wildcards, 3 XP Boost (`u16`,`u16`), 4 Cosmetic Tokens; trailer `u8 n {u32}` + `u16`; `0xE2` sempre manda estado e tokens quando já pego. **Suposições**: o sentido dos campos do trailer e dos tipos 3 e 4; o `0xA9` (descanso) **não foi mudado** (oficial só `bool`, o nosso manda zona/estado/texto).

### 2.8 Task Board Elite/Platinum nos pacotes oficiais — **teste offline** (cliente); servidor só sintaxe
O canal 227 deixou de ser usado para 1540. **Suposições**: os campos novos por criatura (`u32` dust, `u16` pontos, bool Elite, `u16` Elite Bounty Points, 3 reservados), o bool do cabeçalho, o `u8` final (limite de reroll), o bool de cada kill task semanal ("concluída"), os tipos 5/6/7 da loja, o recurso `0x58` para Elite Bounty Points, a ação 2 com bool para ligar/desligar Elite. **Mudança de comportamento**: custos de limpar e de destravar a Preferred List deixaram de vir do servidor (cliente usa 10 e 300).

### 2.9 Store com Cosmetic Tokens nos pacotes oficiais — **teste offline** (cliente); servidor só sintaxe
Bool por sub-oferta (aceita tokens), byte de pagamento no `0xFC` do cliente (o Lua ainda passa o tipo 100 e o C++ converte), bool no `0xE1`, promoção na Home com 2 `u32`. **Suposições**: o sentido do bool e do byte (a análise anterior só dizia "provável Cosmetic Tokens"). O opcode 226 não é mais enviado para 1540.

### 2.10 Proficiências 1540 — **servidor sobe** (log); efeitos **sem teste**
- `proficiencies.json` oficial instalado com ajustes: 22 perks tipo 32 ganharam `Value: 0`; ids de magia das 24 proficiências novas remapeados (316→300, 301→302, 302→298, 303→299, 310→301, 318→303, 21→0). **Suposição**: esse mapa (inferido pelas armas); a ordem 302/303 e o "21" são palpite.
- C++: perk 32 (1% de chance por magia ofensiva de disparar míssil homing, dano = 200% do level, no elemento da arma, no alvo atacado) e perk 33 (+5% da maior skill de combate nos ataques automáticos, Rat Claws). **Aproximação**: o míssil só vale para magias instantâneas, não runas; sem alvo atacado não dispara.
- Cliente: rótulos dos augments da Proficiência pelos ids oficiais (301 Thousand Fist, 302/303 Barrages, 310 Death Echo, 316 Shield Slam, 318 Forked Thorns).
- Importante: a proficiência **só sobe ao matar monstros com estrelas no Bestiary**; o multiplicador do `config.lua` é 0.33 (1 estrela ≈ 10 de XP; primeiro nível de espada de knight pede 1.250).

### 2.11 Itens Moonsilver, Stellar e Rat Claws — **servidor sobe**; atributos **sem conferência em jogo**
36 entradas em `items.xml` (armas Moonsilver/Stellar, 5 elmos, botas e calças corrompidas, Rat Claws, Snowball with Ice Shards, Ice Shard, Moonsilver Crystals) + `auric moon sigil` (id 54480). **Suposições**: dano dos Stellar channeler/sceptre igual ao dos comuns (a wiki mostra "6" por erro); mana 20 das varinhas; `slotType dualwielding` de katars e claws; imbuements dos elmos (só proteção elemental) e da snowball; luz (3 sqm) não configurada; `ammotype` arrow/bolt; pesos em oz×100.

### 2.12 NPC Wayland Smythers (craft do Stellar) — **só sintaxe**
Em `data-otservbr-global/npc/wayland_smythers.lua`, spawn no templo de Thais (centro 32370,32240,7, raio 1) em `otservbr-npc.xml`. **Suposições**: o tile pode estar bloqueado (NPC não aparece); o tier das armas não é conferido; ids das armas Soul/Sanguine por tipo (do `items.xml`); o sigil só sai por `/i`.

### 2.13 Anniversary Calendar — **teste offline** (janela com pacote simulado); servidor **não executado**
Módulo `game_anniversary`, `anniversary_calendar.lua` (opcode 94 em `modules.xml`), callback de login, XP +1% por dia resgatado (`events/scripts/player.lua`) e boost de proficiência (`weapon_proficiency.cpp`). **Suposições**: todos os campos do `0x5A` e do `0x5E`; a lista de 38 dias (só os dias 1–6 vêm dos prints, o resto repete os tipos); janela de resgate de 2 dias; libera à meia-noite do servidor; Transcendence sem efeito; Montaria de Aniversário só registra elegibilidade com 30 resgates; ícones emprestados (proficiência, Transcendence).
**Bug achado e corrigido nesta auditoria**: o item "Presents from Santa Claus" usava o id 2688 (uma `feather decoration`); trocado para o `candy cane` (3599) no servidor e no cliente.

---

## 3. Lista consolidada de suposições (o que conferir contra o cliente oficial)

1. Significado dos campos novos de `0xE4`/`0xE2` (Daily Reward).
2. Campos novos de `0x5B`/`0x5F` (Task Board), incluindo o recurso `0x58`.
3. Bool/byte novos da Store (`0xFC` do servidor e do cliente, `0xE1`).
4. Campos de `0x5A`/`0x5E` (calendário).
5. Pacote e semântica dos modos de mira (inexistente na captura).
6. Mapa de ids de magia oficial → nossos (316, 301–303, 310, 318, 21).
7. Valores dos itens Moonsilver não mostrados pela wiki (ver 2.11).
8. Cálculo das aproximações de combate (stances, ML extra, críticos).
9. Ordem e comportamento do míssil homing do perk 32 e a base do perk 33.
10. Ícones escolhidos por semelhança.

## 4. O que ainda não funciona ou está faltando

### 4.1 Sistemas sem implementação
- **Supreme mods novos** (4 por vocação, 73 vs 69): sem dados.
- **Make Believe Quest** (mapa de Thalassara, bosses, drops, o sigil só do Phosphorus Final).
- **Calendário do mês oficial** (`0x5A/0x5E`) no formato do jogo: o que existe é uma versão nossa.
- **Swift Foot** novo, **Transcendence**, **Montaria de Aniversário**.
- `0xA9` do descanso no formato oficial (bool).
- Perk de `Flurry of Blows` +1 alcance e duração do Divine Dazzle (sem campo nos dados).
- Tipos de **perk** além de 32/33 nas proficiências novas: nenhum pendente, mas os itens Moonsilver dependem da conferência dos atributos.
- Grupo de recarga "stance" real no motor, runas com o míssil do perk 32, Aura/Master em runas (as Auras valem para qualquer origem; as Masters só para magias).

### 4.2 Aproximações que podem precisar de ajuste fino
Críticos das Masters, ML extra, dano do Thousand Fist Blows (fórmula, alcance), mana das varinhas, XP do calendário, ritmo de ganho de proficiência (config 0.33).

### 4.3 Dívidas técnicas
- Estados em tabelas globais de Lua (`_G.ActiveStances`, `_G.ShieldSlamWeakened`, `_G.StanceSpellContext`, `_G.SpellAim`) crescem até o logout; a de Shield Slam só limpa quando o alvo ataca.
- `login.lua` do Canary ganhou várias linhas de `registerEvent`; se um evento não existir, o pedido é descartado sem aviso.
- O fork do Canary e o Canary local divergiram (1.3).
- Nenhum teste automatizado do repositório foi estendido para estas mudanças (os testes em `tests/lua/` citados nos guias são anteriores).
- 55 constantes `CONST_ME_EFFECT_<id>` sem nome.

---

## 5. Checklist para voltar a verificar (ordem sugerida)

Cada item: o que fazer → o que deve acontecer → onde olhar se falhar.

### 5.1 Subida do servidor
1. Abrir o Canary e ler o log: sem avisos de item, magia, módulo (`anniversary_calendar`), NPC ("Wayland Smythers") ou `Unknown Proficiency ID`; deve haver "Weapon proficiencies loaded!" e protocolo 15.40.

### 5.2 Login e telas (cliente novo, versão 1540)
2. Entrar: o calendário abre uma vez por dia; o botão "Anniversary Calendar" do painel principal reabre.
3. Reward Wall: abrir num shrine; 7 cartões; resgatar.
4. Task Board: bounty (3 tarefas, caveira/marcador, Elite on/off, também depois do reroll), weekly, loja (3 ofertas de Elite compram), saldo de Elite Bounty Points, Preferred List.
5. Store: categoria de montarias ou outfits; botão de tokens só nas ofertas que aceitam; compra com tokens e registro no History.
6. Roda: abrir, gemas, reshape; augments de cada vocação (tabela em 2.1).
7. Proficiência: abrir a janela; ver os perks novos nas Moonsilver (rótulos dos augments).

### 5.3 Combate
8. Magias novas: dano, efeito, cooldown, vocação (as 9 de ataque); mana/nível/cooldown das 27 corrigidas.
9. Stances: ligar e desligar cada uma; exclusividade (Blood Rage ou Protector; elemental + crippling no sorcerer); recarga ("You are exhausted"); efeitos.
10. Shield Slam/Bash: o monstro atingido bate mais fraco no próximo ataque (50% ou 75%).
11. Death Echo e Divine Grenade nos 3 modos de mira (opção "Spell aim mode").

### 5.4 Itens e proficiência
12. `/i moonsilver axe` e `Look` (comparar com a wiki: Atk 6 + 50 terra, Def 33 +3, axe fighting +6, nível 1000); idem `moonsilver battle visor`, `rat claws`.
13. Matar monstros com estrelas (ou subir temporariamente `weaponProficiencyGainMultiplier` no `config.lua`) e ver a barra; perk 32 (míssil, raro) e 33 (Rat Claws).
14. Wayland Smythers: aparecer no templo; "craft" + arma + "yes" com sigil e 3 armas.
15. Calendário: resgatar o dia disponível; tokens, +1% de XP, boost de proficiência (dia 2), candy canes no Store Inbox (dia 6, id 3599).

### 5.5 O que fazer se algo quebrar
- Servidor não sobe: restaurar o `canary.exe` do backup mais recente, depois `proficiencies.json`/`items.xml` dos backups.
- Cliente: restaurar `otclient.exe` de `backup-exe/` (pasta de data indicada em 1.1).
- Scripts novos de magia com erro de execução: copiar a mensagem do log; os arquivos estão em `data/scripts/spells/{attack,support}`, `eventcallbacks/creature/on_combat_stances.lua`, `creaturescripts/others/spell_aim.lua`.

---

## 6. Referência rápida: arquivos tocados

### Cliente (`otclient`)
- C++: `src/client/` (`const.h`, `game.cpp/.h`, `luafunctions.cpp`, `luavaluecasts_client.cpp`, `protocolcodes.h`, `protocolgame.h`, `protocolgameparse.cpp`, `protocolgamesend.cpp`, `staticdata.h`, `thingtypemanager.cpp`), `src/protobuf/staticdata.proto`, `meta.lua`.
- Lua e telas: `modules/game_wheel/*`, `modules/game_taskboard/*`, `modules/game_store/game_store.lua`, `modules/game_rewardwall/game_rewardwall.lua`, `modules/game_proficiency/const.lua` e imagens `icons-9*.png`, `modules/game_interface/*`, `modules/client_options/*`, `modules/gamelib/{const,game,spells}.lua`, novos `modules/game_spellaim/` e `modules/game_anniversary/`, `data/locales/pt.lua`, `data/images/game/spells/*`, `init.lua`.
- Ícones oficiais substituídos na Roda: `data/images/game/wheel/*`.

### Canary (`canary-main`)
- C++: `src/utils/utils_definitions.hpp` (constantes), `src/io/io_wheel.cpp`, `src/creatures/players/components/wheel/*`, `src/creatures/players/components/weapon_proficiency.{hpp,cpp}`, `src/enums/weapon_proficiency.hpp`, `src/enums/player_wheel.hpp`, `src/creatures/combat/spells.cpp`, `src/server/network/protocol/protocolgame.cpp`, `src/game/game.cpp`, `src/core.hpp`.
- Lua: `data/scripts/spells/{attack,support,healing}`, `eventcallbacks/{creature,player}`, `creaturescripts/{others,player}`, `data/modules/scripts/{taskboard,daily_reward,anniversary_calendar}`, `data/modules/modules.xml`, `data/libs/gamestore/{senders,parsers}.lua`, `data/events/scripts/player.lua`.
- Dados: `data/items/{items.xml,proficiencies.json,appearances.dat}`, `data-otservbr-global/npc/wayland_smythers.lua`, `data-otservbr-global/world/otservbr-npc.xml`.
