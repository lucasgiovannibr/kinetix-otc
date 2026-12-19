---
tipo: analise
status: em-andamento
area: mini-janelas
versao: "15.40"
---

# Mini janelas: Skills e Unjustified Points (análise, 2026-12-13)

Só análise: nada foi editado no projeto nem no servidor. Nada testado em jogo; tudo saiu da leitura de arquivos (QML, .qm,
decompilado do client.exe 15.40, rcc, código do OTClient e do Canary).

---

## Skills (`modules/game_skills`)

### Fontes
| Fonte | Versão | O que deu |
|---|---|---|
| `recursos-exe-1540/qml/skillswidget.qml` | 15.40 | Estrutura da janela, botões próprios do cabeçalho, grupos Offence/Defence/Misc, clique direito |
| `qml/SkillWidgetEntry.qml` | 15.40 | Tipos de linha (texto, legenda, separador, separador com botão de XP Boost), barra fina, piscar, cores do valor |
| `qml/CharacterCombatStatBlock.qml` | 15.40 | Linha de estatística de combate (legenda, total, ícone, lista de origens) |
| `qml/SlimProgressbar.qml`, `TibiaStyle.qml` | 15.40 | Barra de 5 px com borda preta; cores ModifierPositive/Negative/Zero; margens |
| `client.en.qm` (`ghidra-scripts/qm_textos.py`) | 15.40 | Textos e tooltips (lista abaixo) |
| `decompilado/funcoes/1406616a0.c` (0xA1) e `14065fdc0.c` (0xA0) | 15.40 | Layout byte a byte. **O `.txt` exportado de 0xA1 está truncado** (ver Protocolo) |
| rcc `graphics_resources.rcc/images` | 15.40 | Imagens (md5 conferido) |
| tibia.fandom.com "Skills Window", "Updates/14.10" | página sem versão; nota de update 14.10 | As estatísticas Offence/Defence/Misc foram criadas na 14.10 (Cyclopedia), o tooltip da barra mostra o percentual que falta. Dado de versão anterior: provável na 15.40, confirmado pelo QML 15.40 |
| `src/client/protocolgameparse.cpp`, `modules/game_skills/*` | repo atual | Estado atual |
| Canary `protocolgame.cpp` | fork local | O que o servidor manda |

### Como é no oficial

**Estrutura e medidas (skillswidget.qml)**
- `TibiaSidebarWidget` com `caption: qsTrId("skills_caption")` = "Skills", ícone `/images/skin/classic/icon-skills-widget.png`.
- `initialContentHeight: 200`, `maxContentHeight: skillsFlickable.contentHeight` (a janela cresce até o conteúdo todo; não
  há altura mínima própria, vale a da moldura comum).
- Botões próprios (`customButtonContainerData`), da esquerda para a direita antes dos botões comuns:
  1. `TibiaButton` 12×12 (`widgetControllButtonSize`), `color: "verydarkgrey"`, imagem `icon-additionalwidget.png` (8×8)
     no meio; tooltip `skills_show_more_stat_details_tooltip`; clique abre a Cyclopedia Character (`openMoreStatDetails`).
  2. `TibiaIconButton` com `button-contextmenu-12x12-idle/pressed`; tooltip `skills_configure_tooltip`; abre o menu.
- Conteúdo: `TibiaScrollView` + `Flickable` sem arrastar; conteúdo com `x = marginRelated (5)`, `y = 8`, largura
  `availableWidth - 2×5`, 5 px de folga embaixo (duas vezes: `+5` no Item e `+5` no contentHeight).
- `ColumnLayout` com `spacing: 1`:
  - Repeater do modelo `skillsModel` (montado no C++) com `SkillWidgetEntry`, depois os blocos opcionais
    `OffensiveStatsComponent`, `DefensiveStatsComponent`, `MiscStatsComponent`, cada um precedido por
    `TibiaHorizontalSeparator` com 5 px acima e abaixo.
- `MouseArea` com botão direito sobre toda a área: abre o mesmo menu de contexto.
- `Lenshelp` com `skills_caption` / `skills_lensehelp`.

**Linha (SkillWidgetEntry.qml)** — 4 tipos (`separatorType`):
- `NONE` (texto): legenda à esquerda (`TibiaText` estilo "Dialog" = `#C0C0C0`), valor à direita. Cor do valor:
  `ModifierPositive` `#44AD25`, `ModifierNegative` `#FF9854`, `ModifierZero` `#D33C3C`, senão Dialog `#C0C0C0`.
  Quando o valor muda (`changeHighlight`), a legenda pisca de `#F7F7F7` para `#C0C0C0` em 1500 ms, 5 vezes.
  Abaixo, se `progressBarVisible`: `RowLayout` com ícone (se houver) + `SlimProgressbar` de 5 px
  (`progressBarSlimHeight`), espaço 5 (`marginRelated`) entre ícone e barra, `bottomMargin: 2`, fundo transparente,
  borda preta de 1 px. Cor da barra vem do C++ (`progressBarColor`; não está no QML: ASSUMED(15.40) que siga as cores
  atuais do OTClient). Tooltip na linha toda, largura máxima 450.
- `CAPTION`: só texto (ex.: "Critical Hit:").
- `SEPARATOR`: Item de 10 px com separador no meio.
- `XP_BOOST_BUTTON`: separador de 10 px, ou 16 px com o botão `TibiaIconButton`
  `/images/button-store-storexp-up.png` / `-down.png` no centro; tooltip `store_xp_boost_tooltip`; abre a Store no XP Boost.

**Estatística de combate (CharacterCombatStatBlock.qml)**: linha com legenda (preenche), total (estilo do dado ou
Dialog), ícone opcional com tooltip; se houver mais de uma origem, linhas "`valor` from `origem`" recuadas 10 px
(`marginUnrelated`), valor alinhado à direita com largura de "* 555.55% ". Bloco invisível quando `visible` = false (o
Fandom diz que Ruse/Momentum etc. somem quando valem 0).
- Offence: flatDamageHealing, attackValue, specialAttackConversion, lifeLeech, manaLeech, legenda "Critical Hit:" +
  critChance e critExtraDamage recuados 10 px, onslaught.
- Defence: Repeater `damageReductions` (resistências por elemento), defence, armorValue, mantraValue, mitigation,
  dodge, damageReflection.
- Misc: momentum, transcendence, amplification.

**Imagens**
| Caminho no rcc | Existe | Nossa cópia |
|---|---|---|
| `skin/classic/icon-skills-widget.png` (12×12) | sim | sim, idêntica (md5 e2062d9a) em `data/images/topbuttons/skills.png` (usada no caption) |
| `skin/classic/icon-additionalwidget.png` (8×8) | sim | **não temos** |
| `skin/classic/button-contextmenu-12x12-idle/pressed.png` | sim | sim, idênticas em `data/images/ui/miniwindow/` |
| `button-store-storexp-up.png` / `-down.png` | sim | sim, idênticas em `data/images/ui/` — mas o módulo usa `ui/button-storexp-noborder-idle` e `button-storexp-pressed` (não são as do QML) |
| `icons-skills.png` (81×9, 9 ícones de 9×9) | sim | nossos `data/images/icons/icon_{fist,distance,magic,sword,club,axe,shielding,fishing}.png` são recortes exatos (tiles 0,2,3,4,5,6,7,8; o tile 1 não é usado por nós) |
| Botão `verydarkgrey` | — | temos `TibiaButtonVeryDarkGrey` (`data/styles/components/button.otui:90`) |

**Textos oficiais (.qm)**
- Janela: `skills_caption` "Skills"; `skills_configure_tooltip` "Click here to configure the skills window.";
  `skills_show_more_stat_details_tooltip` "Open the Cyclopedia Character dialog to view more information about your
  skills and stats"; `skills_lensehelp` (texto longo, termina com "By right-clicking on this window you can turn on and
  off individual or all skill bars.").
- Menu: `rest_exp_counter` "Reset Experience Counter"; `show_all_skill_bars` "Show all Skill Bars";
  `skills_show_offence_stats` "Offence Stats"; `skills_show_defence_stats` "Defence Stats"; `skills_show_misc_stats`
  "Misc. Stats". Os itens por barra usam os nomes das linhas (ASSUMED(15.40): o menu é montado no C++, os itens exatos
  não aparecem no QML; `show_something`/`hide_something` "Show %1"/"Hide %1" também existem e podem ser usados aí).
- Legendas: `level` Level, `experience` Experience, `experience_short` XP, `experience_gain` XP Gain Rate, `hit_points`
  Hit Points, `mana` Mana, `soul_points` Soul Points, `capacity` Capacity, `speed` Speed, `food` Food, `stamina`
  Stamina, `offline_training` Offline Training, `magic_level` Magic, `fist_fighting` Fist, `club_fighting` Club,
  `sword_fighting` Sword, `axe_fighting` Axe, `distance_fighting` Distance, `shielding` Shielding, `fishing` Fishing.
- Tooltips: `skill_progress_tooltip` "You have %1 percent to go"; `skill_progress_tooltip_almost_there` "You have less
  than 1 percent to go"; `stamina_left_tooltip` "You have %1 left"; `stamina_left_premium_tooltip` "You have %1 left
  and receive 50% more experience (Premium only)"; `stamina_left_malus_tooltip` "You have %1 left and receive 50% less
  experience and no loot"; `offline_training_left_tooltip` "You have %1 of offline training time left";
  `food_tooltip` "You are regenerating hit points and mana faster for %1"; `food_hungry_tooltip` "You are hungry.\nEat
  something to regenerate hit points and mana faster over time."
- XP Gain Rate (`xp_gain_*`): `xp_gain_default_tooltip` "Your current XP gain rate amounts to %1%.\nYour XP gain rate is
  calculated as follows:\n- Base XP gain rate: %2%"; depois, cada linha só se existir:
  `xp_gain_lowlevel_tooltip` "- Low level bonus: +%1% (until level 50)"; `xp_gain_storeboost_running_tooltip`
  "- Store XP boost: +%1% (%2 h remaining)" / `_paused_` "(paused)"; `xp_gain_dailyrewardboost_running_tooltip`
  "- Daily Reward XP boost: +%1% (%2 h remaining)" / `_paused_`; `xp_gain_hunting_bonus_tooltip` "- Stamina bonus: x%1
  (%2 h remaining)"; `xp_gain_hunting_malus_tooltip` "- Stamina malus: x%1"; `xp_gain_reward_month_tooltip"
  "- Anniversary Calendar bonus: +%1%".
- Combate: `charinfo_flat_damage_healing_short` "Damage/Healing", `charinfo_attack_value` "Attack Value",
  `life_leech` / `mana_leech` (+ `_tooltip` "You get %1% of the damage dealt as ..."), `critical_hit_caption`
  "Critical Hit", `skill_chance` "Chance", `skill_wheel_critical_extra_damage` "Critical Extra Damage",
  `onslaught_caption`/`_tooltip`, `charinfo_defence_value`, `charinfo_armor_value`, `charinfo_mantra_value`,
  `charinfo_mitigation_percent` "Mitigation", `dodge`/`dodge_tooltip`, `damage_reflection_tooltip`,
  `momentum_caption`, `transcendence_caption`, `amplification_caption` (todos com tooltip `%1%`).

**Comportamento**
- Clique direito no conteúdo ou no botão de menu: menu (Reset Experience Counter, barras individuais, Show all Skill Bars,
  Offence/Defence/Misc Stats).
- Botão "+" (additionalwidget): abre a Cyclopedia na aba Character.
- Botão XP Boost: só quando `showButton` (C++ decide; ASSUMED(15.40): quando a compra de boost está liberada = o `bool`
  de 0xA0).
- Tooltips em todas as linhas; legenda pisca quando o valor muda.

### Regras do jogo (com fonte e versão)
- Stamina: 42 h; acima de 40 h (2400 min) +50% XP só Premium; abaixo de 14 h (840 min) 50% XP e sem loot (textos do .qm 15.40).
- Low level bonus até o nível 50 (`xp_gain_lowlevel_tooltip`, 15.40).
- Offline training: até 12 h (regra antiga, conferida no módulo; tooltip 15.40 só mostra o tempo).
- Estatísticas Offence/Defence/Misc: criadas na 14.10 (Fandom, Updates/14.10), presentes no QML 15.40.

### Protocolo

**S→C 0xA0 PLAYERDATACURRENT** (decompilado `14065fdc0.c`, completo):
```
u32 health, u32 maxHealth, u32 freeCapacity(×100), u64 experience, u16 level,
u16 levelPercent (÷ constante → float; centésimos), u16 baseXpGain, u16 lowLevel(grinding), u16 storeBoost,
u16 staminaMultiplier, u32 mana, u32 maxMana, u8 soul, u16 stamina(min), u16 baseSpeed, u16 regeneration(s),
u16 offlineTraining(min), u16 storeBoostTime(s), bool storeBoostEnabled, u32 manaShield, u32 maxManaShield,
u16 campo+0x70, u16 campo+0x74, u16 campo+0x78 (convertido para float)
```
- **Os 3 `u16` finais não são lidos pelo OTClient (`protocolgameparse.cpp:2307-2359`, para depois de `maxManaShield`) nem
  enviados pelo Canary (`protocolgame.cpp:10036-10131`).** Os dois lados batem entre si, mas diferem do oficial: com um
  servidor oficial sobrariam 6 bytes no pacote. Hipótese ASSUMED(15.40): são os itens novos do tooltip de XP Gain Rate
  que não têm campo em 0xA0 — `Daily Reward XP boost +%1%`, `(%2 h remaining)` e `Anniversary Calendar bonus +%1%`
  (o 3º vira float). Confirmar no Ghidra (quem lê `+0x70/+0x74/+0x78`).
- `levelPercent`: oficial divide o `u16` por uma constante (`DAT_1420507cc`, provável 100); OTClient guarda centésimos e
  o Lua normaliza (`skills.lua:1037-1041`). O comentário em `skills.lua:992` ("o servidor só manda o inteiro") ficou velho.

**S→C 0xA1 PLAYERSKILLS** (decompilado `1406616a0.c`; o `.txt`/`.json` exportados param no `u32` e estão errados —
o mesmo erro está em `docs/projeto/analise-update-1540.md:131`, que diz que o cliente "para" ali):
```
8 × { u16 level, u16 base, u16 loyalty(?), u16 percent(centésimos) }   // magic, fist, club, sword, axe, distance, shielding, fishing
u8 n; n × { u8 tipo, s16 valor }                                         // lista curta (sentido desconhecido)
u32 capacity, u32 baseCapacity
u16 flatDamageHealing
u16 attackValue, u8 attackElement
double convertedDamage, u8 convertedElement
double lifeLeech, double manaLeech, double critChance, double critExtraDamage, double onslaught
u16 defence, u16 armor, u16 mantra
double mitigation, double dodge
u16 damageReflection
u8 n; n × { u8 combatType, double valor }                                // resistências
double momentum, double transcendence, double amplification
```
(`double` = formato `double5` do Tibia: `u8` precisão + `u32`.)
- OTClient (`protocolgameparse.cpp:2361-2445`): confere campo a campo, **exceto a lista `u8 n {u8, s16}`**: lê só o
  `u8` (`:2390`) e não percorre os itens. Com `n > 0` o resto do pacote desalinha. Canary manda sempre `0`
  (`protocolgame.cpp:10181`, "13.10 List (U8 + U16)"), então hoje não quebra.
- Canary (`protocolgame.cpp:10133-10303`): confere com o oficial no perfil 15.40.

**S→C 0x1B SHOWMULTIOFFLINETRAININGDIALOG**: tratado pelo `offlinetraining1524.lua` (fora do escopo da janela).

**C→S**: a janela não manda pacote próprio; o botão XP Boost abre a Store (`g_game.sendRequestStorePremiumBoost()`,
`skills.otui:96-98`). "Reset Experience Counter" é local.

### Estado atual no OTClient
Arquivos: `modules/game_skills/skills.lua` (1569 linhas), `skills.otui` (610), `skills.otmod`, `offlinetraining1524.*`.
- Funciona: todas as linhas do oficial (Level, XP, XP Gain Rate, botão XP Boost, HP, Mana, Soul, Capacity, Speed, Food,
  Stamina, Offline Training, Magic…Fishing com ícone e barra, Offence/Defence/Misc com resistências), menu com os mesmos
  itens do .qm (`skills.otui:534-…`), visibilidade salva por personagem (`skills-hide`), botão "nova janela" abre a
  Cyclopedia Character (`skills.lua:83-89`).
- Diferente ou faltando:
  1. (Feito em 2026-12-13: as linhas são `TibiaSkillEntry`, ver a etapa 5 de `analise.md`.) Componentes próprios do módulo (`SkillButton`, `SkillNameLabel`, `SkillBar`, `RedPercentPanel`,
     `SkillPercentPanel`, `XpBoostButton` em `skills.otui:1-100`) em vez de `TibiaText`/`TibiaSlimProgressBar`/
     `TibiaHorizontalSeparator`/`TibiaIconButton`. Fonte `Verdana Bold-11px` nas legendas (oficial: estilo Dialog padrão).
  2. Cores fixas fora dos tokens: base positivo `#008b00`, negativo `#b22222` (`skills.lua:556-560`); oficial
     `$text-modifier-positive` `#44AD25`, `$text-modifier-negative` `#FF9854`, `$text-modifier-zero` `#D33C3C`
     (já existem em `0-tokens.otui:71-73`). XP Gain Rate usa `#ff4a4a/#00cc00/#ff9429` (`skills.lua:1266-1271`).
  3. Botão XP Boost com `button-storexp-noborder-idle`/`button-storexp-pressed` (`skills.otui:91-99`); oficial
     `button-store-storexp-up/down` (já em `data/images/ui/`), altura 16 com botão / 10 sem.
  4. Botão "mais detalhes": usa `newWindowButton` (folha `miniwindow_buttons`, clip 126) em vez de `TibiaButton`
     verydarkgrey 12×12 com `icon-additionalwidget.png` (imagem não copiada); falta o tooltip oficial.
  5. Tooltips com textos próprios: stamina ("You have %s hours and %s minutes left…", `skills.lua:1094-1113`),
     offline training (`:1139`), food (`:1158`, oficial "…faster for %1"), XP Gain Rate ("- XP Boost", "- Voucher",
     "- Low Level Bonus", "- Stamina multiplier", `:1243-1262`; oficial "- Store XP boost: +%1% (%2 h remaining)",
     "- Low level bonus: +%1% (until level 50)", "- Stamina bonus: x%1 (%2 h remaining)" / "- Stamina malus: x%1",
     além de Daily Reward e Anniversary Calendar que dependem dos campos novos de 0xA0).
  6. Sem o piscar da legenda quando o valor muda (`changeHighlight`). Igual ao QML desde 2026-12-18 (Fase 5 da
     auditoria): esmaece de `#F7F7F7` a `#C0C0C0` em 1500 ms, 5 voltas.
  7. Padding: oficial 5 à esquerda/direita, 8 no topo, 10 embaixo; atual `padding-left 7`, `right 5`, `bottom 8`,
     primeira linha `margin-top 7`.
  8. Espaço entre linhas: oficial 1 px; barras com `bottomMargin 2`.
  9. Linha "Experience" com legenda "XP" (`experience_short`): ok; Level com barra vermelha — cor da barra não está no
     QML (ASSUMED(15.40)).
  10. Faltam lenshelp e a ficha não foi conferida aqui.

### Componentes
- Servem: `TibiaText`/`TibiaTextModifier` (`components/text.otui:8,69`), `TibiaSlimProgressBar`
  (`progressbar.otui:93`), `TibiaHorizontalSeparator` (`frame.otui:110`), `TibiaIconButton` (`iconbutton.otui:12`),
  `TibiaButtonVeryDarkGrey` (`button.otui:90`), moldura `sidebarwidget.otui`.
- Ajustar: `TibiaButtonVeryDarkGrey` precisa de uma variante 12×12 com ícone centralizado (para o botão "+"), ou um
  componente da moldura para "botão extra do cabeçalho" (o Bestiary/Bosstiary trackers também usam).
- Novos sugeridos: `TibiaSkillEntry` (linha legenda+valor+barra opcional com ícone, cores por estado, piscar),
  `TibiaCombatStatBlock` (espelho de `CharacterCombatStatBlock`: legenda, total, ícone, lista de origens; serve também
  para a Cyclopedia Character).

### Ajustes necessários
- **Lua/OTUI**
  - `skills.otui`/`skills.lua`: trocar componentes próprios pelos do design system; cores pelos tokens Modifier*;
    textos de tooltip pelos do .qm (lista acima); botão XP Boost com as imagens do QML; botão "+" com
    `icon-additionalwidget.png` (copiar do rcc para `data/images/ui/` ou `icons/`) e tooltip oficial; padding/espaços
    do QML; piscar ao mudar valor.
  - Mostrar Daily Reward e Anniversary Calendar no tooltip de XP Gain Rate quando o C++ expuser os campos novos.
- **Motor C++**
  - feito em 2026-12-14: `parsePlayerSkills` lê `u8 n × {u8 elemento, s16}` (CharacterInfoMagicSkillBoost) e chama `g_game.onSpecializedMagicLevels`; o Skills mostra no tooltip do Magic Level. O Canary manda o nível especializado por elemento
    para o sentido.
  - `protocolgameparse.cpp:2346`: ler os 3 `u16` finais de 0xA0 (ASSUMED(15.40): daily reward boost %, horas, bônus do
    calendário) e expor ao Lua (`setExperienceRate` com tipos novos ou campos novos + `meta.lua`).
- **Servidor Canary**
  - `protocolgame.cpp:10130` (`AddPlayerStats`): enviar os 3 `u16` finais no perfil 15.40 (junto com a mudança do
    cliente, senão desalinha). Daily Reward XP boost e o bônus do calendário existem no fork? Ver
    `docs/funcionalidades/daily-reward/analise.md` e `calendario/`.
- **Documentação**: corrigir `docs/projeto/analise-update-1540.md:131` (0xA1 confere, o export estava truncado) e avisar
  que o exportador perdeu o fim de `1406616a0` (o `.txt` de 0xA1 em `pacotes 1540` está incompleto).

### Etapas sugeridas e dúvidas
1. C++: laço da lista de 0xA1 (pequeno, sem efeito com o Canary atual).
2. Ghidra: descobrir o sentido dos 3 `u16` de 0xA0; depois cliente + Canary juntos.
3. Lua/OTUI: textos oficiais, cores por token, imagens do XP Boost e do botão "+".
4. Refazer as linhas com `TibiaSkillEntry`/`TibiaCombatStatBlock`; medidas do QML; capturas e ficha.
- Dúvidas: cor da barra de cada linha (C++); itens exatos do menu (C++); quando o botão XP Boost aparece; o que é a lista
  `{u8, s16}` de 0xA1.

---

## Unjustified Points (`modules/game_unjustifiedpoints`)

### Fontes
| Fonte | Versão | O que deu |
|---|---|---|
| `qml/unjustifiedpointswidget.qml`, `TibiaUnjustifiedPointsProgressBar.qml`, `TibiaUnjustifiedPointsSkull.qml` | 15.40 | Layout, regras de cor, tooltips |
| `client.en.qm` | 15.40 | Textos |
| `pacotes 1540/servidor_para_cliente/outros/0xB7_UNJUSTIFIEDPOINTS.txt`, `0xB8_PvpSITUATIONS.txt` | 15.40 | Layout |
| `docs/funcionalidades/combate-pvp/caveiras.md` e `blocos.md` | pesquisa de 2026-12-08 (manual tibia.com 5.3, Fandom, TibiaQA) | Regras completas de caveira e frags; não repetidas aqui |
| rcc | 15.40 | Imagens (md5) |
| Canary `player.cpp`, `protocolgame.cpp` | fork local | Envio |

### Como é no oficial
- `TibiaSidebarWidget`, caption `unjustified_caption` "Unjustified Points", ícone
  `skin/classic/icon-unjustified-points-widget.png`, **sem botões próprios**, `minContentHeight = maxContentHeight = 55`
  (não redimensiona).
- `RowLayout` com margens 3:
  - Coluna esquerda (preenche): `TibiaText` "Open: %1" (`open_pvp_situations`, tooltip `open_pvp_situations_tooltip`
    "Open PvP situations."); caveira atual centralizada (tooltip `current_skull_tooltip` "This is your current skull." ou
    `no_skull_tooltip` "You currently have no red or black skull."); texto `skull_time_left(_plural)` "%1 day(s)" com
    `opacity 0` quando 0 dias (ocupa o lugar), tooltip `skull_time_left_tooltip` "Remaining skull time.".
  - Coluna direita: 3 linhas (24 h, 7 dias, 30 dias) com espaço 2 (`skullBarSpacing`); cada linha = barra + caveira
    seguinte, tooltip na linha toda: `unjustified_point_24h_tooltip(_plural)` "UPs gained in 24h. %1 full kill(s)
    left.", idem `_7days_` e `_30days_`.
- Barra (`TibiaUnjustifiedPointsProgressBar`): `BorderImage` `unjustified-points-bar-background.png` borda 1;
  preenchimento com margem 1 e largura `floor(fração × largura total)`; textura `unjustified-points-bar-texture-{green|
  yellow|red}.png`: mais de 2 kills restantes verde, mais de 1 amarela, senão vermelha.
- Caveira (`TibiaUnjustifiedPointsSkull`): `unjustified-points-skull-dent.png` com a caveira centralizada; padrão da
  próxima caveira `image://creaturestateflags-playerkiller/3` (vermelha).
- Lenshelp: `unjustified_lenshelp_caption` / `unjustified_lenshelp`.
- Botão da barra de atalhos: `buttonbar_unjustwidget_open/close_tooltip` "Open/Close unjustified points window".

**Imagens** — todas existem no rcc e são idênticas às nossas (md5): `icon-unjustified-points-widget.png`
(`data/images/icons/`), `unjustified-points-bar-background.png`, `-bar-texture-green/yellow/red.png`,
`unjustified-points-skull-dent.png` (`data/images/ui/`). Caveiras: `data/images/game/skulls/*` batem com a folha
`creatures/hud/flags/playerkiller.png` (caveiras.md, A8).

### Regras do jogo
Ver `docs/funcionalidades/combate-pvp/caveiras.md` seções 2-3 (manual tibia.com 5.3, sem data, cita Monk → 2025+;
Fandom; TibiaQA): limites 3/5/10 kills em 24 h/7 d/30 d para vermelha, dobro para preta; vermelha 30 dias, preta 45,
renovadas a cada ponto; fração por participação (até 5 atacantes, teto de 5 kills por morte desde 2014). Nenhuma
mudança oficial 2025-2026 encontrada (busca registrada lá).

### Protocolo
- **S→C 0xB7**: `3 × {u8 progresso%, u8 killsRestantes}` (24 h, 7 d, 30 d) + `u8 diasDeCaveira`. OTClient
  `protocolgameparse.cpp:1159-1172` lê 7 × u8 na mesma ordem: confere. Canary `protocolgame.cpp:6557-6572` envia os
  7 bytes; os valores vêm de `Player::sendUnjustifiedPoints` (`player.cpp:8077-8103`): progresso arredondado sobre os
  limites do config (dobrados com vermelha/preta), restantes arredondados para cima, dias de `computeSkullTimeFromLastKill`.
  Confere.
- **S→C 0xB8**: `u8` situações de Open PvP. Canary `player.cpp:8105` (tamanho de `attackedSet`). Confere.
- Caveira atual: vem do byte de caveira da criatura (0x90 etc.), não de 0xB7.
- Sem C→S.

### Estado atual no OTClient
Arquivos: `modules/game_unjustifiedpoints/unjustifiedpoints.{lua,otui,otmod}`, componente
`data/styles/components/unjustifiedpoints.otui`, classes `modules/corelib/ui/uitibiaunjustifiedpoints.lua`.
- Já refeito pelo QML em 2026-12-08/12 (caveiras.md, etapa B1-3): barra pelo byte de progresso, cores com os limites do
  QML, textos oficiais, altura fixa (`height: 74`, conteúdo 55), linhas a 0/17/34, caveira em `margin-left 29`
  (≈ centro da coluna esquerda de 74 px), `disableResize`.
- Diferenças pequenas:
  1. Botões do cabeçalho: o módulo esconde `toggleFilterButton`, `contextMenuButton`, `newWindowButton` e reposiciona o
     `lockButton` à mão no Lua (`unjustifiedpoints.lua:38-62`). Melhor ter uma opção na moldura
     (`sidebarwidget.otui`) para "sem botões extras" em vez de mexer nos filhos por código (vale para várias janelas).
  2. Caveira centralizada por `margin-left: 29` fixo: se a largura da barra lateral mudar, sai do centro (oficial usa
     `AlignHCenter`). Usar `anchors.horizontalCenter` numa coluna esquerda de largura `parent - 88`.
  3. Texto de dias: `setVisible(false)` em vez de opacidade 0 — sem efeito visual com âncoras; ok.
  4. Caption fixo em inglês, sem `tr` (de propósito, comentário no otui). Lenshelp não existe no OTClient.
  5. O preenchimento a 100% passa 1 px da borda direita — igual ao oficial (`floor(p × largura total)` com margem 1).

### Componentes
- `TibiaUnjustifiedPointsProgressBar` e `TibiaUnjustifiedPointsSkull` já existem e espelham o QML; `TibiaText` serve.
- Nenhum componente novo necessário. Ajuste sugerido na moldura comum (opção para esconder botões extras).

### Ajustes necessários
- **Lua/OTUI**: centralizar a caveira por âncora; trocar o esconde-botões do Lua por propriedade da moldura.
- **Motor C++**: nada.
- **Canary**: nada no pacote. Regras pendentes (fração por participação, assisted) estão em caveiras.md/tipos-de-mundo.md.

### Etapas e dúvidas
1. Opção na moldura para janelas sem botões extras (beneficia Skills? não — Skills tem 2 botões próprios; beneficia esta e outras).
2. Âncora da caveira.
- Sem ASSUMED novo; 0xB7/0xB8 conferidos.

---

Fontes da web: [Skills Window (Fandom)](https://tibia.fandom.com/wiki/Skills_Window),
[Updates/14.10 (Fandom)](https://tibia.fandom.com/wiki/Updates/14.10.4e0c16),
[Manual: Interface (tibia.com)](https://www.tibia.com/gameguides/?subtopic=manual&section=interface).
