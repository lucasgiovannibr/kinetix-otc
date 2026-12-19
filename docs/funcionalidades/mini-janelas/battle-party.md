---
tipo: analise
status: em-andamento
area: mini-janelas
versao: "15.40"
---

# Análise: Battle List e Party List (OTClient 15.40)

Só análise; nada do projeto nem do servidor foi editado. Data: 2026-12-13.

Achado central: **no 15.40 a Party List não tem widget próprio.** É o mesmo `battlelist.qml` com
`widgetController.isPartyView = true`. O título, o ícone, a altura da linha, a mana, a segunda fileira de filtros, o
botão de lista secundária e a ajuda (lenshelp) mudam por esse flag. O `PartyHuntWidget.qml` é outra janela (Party Hunt
Analyser, 0x2B) e não faz parte da Party List.

---

## Battle List (`modules/game_battle`)

### Fontes
| fonte | versão | o que deu |
|---|---|---|
| `recursos-exe-1540/qml/battlelist.qml` (419 linhas) | 15.40 | janela inteira: cabeçalho, filtros, lista, cliques, tooltip, lenshelp, primária/secundária/party |
| `qml/BattleListEntry.qml` (189 linhas) | 15.40 | linha: outfit 18+2, molduras, cor do nome, ícones de status, barra de vida e de mana, brilho de fiendish/líder |
| `qml/SlimProgressbar.qml`, `qml/TibiaButton.qml`, `recursos-exe-1540/TibiaStyle.qml` | 15.40 | barra fina, cor dos botões, medidas e cores |
| `qml/ButtonBarPanel.qml:152-179` | 15.40 | botão da Party List no painel |
| `client.en.qm` (`ghidra-scripts/qm_textos.py`) | 15.40 | textos (`battlelist_*`, `context_*`, `show_something`/`hide_something`) |
| `pacotes 1540` + `decompilado/ann/1406571a0.ann`, `1406630f0.ann` | 15.40 | 0x03/0x6A/0x8B (criatura), 0x8C, 0x90, 0x91, 0x93, 0x95, 0xA3 (S→C); 0xA1, 0xA2, 0xBE, 0xA3–0xA9, 0x8E (C→S) |
| Manual tibia.com (Interface), lido em 2026-12-13 | atual (cita monks, então ≥ 2025) | o que cada lista mostra, filtros, renomear e ordenar, secundárias premium |
| tibiaqa.com/11726 | sem data (cita o manual) | Party List: status só até 30 campos |
| tibia.fandom.com/wiki/Battle_List | — | **não abriu (HTTP 402)** |
| `docs/funcionalidades/combate-pvp/blocos.md` (B4, A5, A8–A11) | 2026-12-08 | regras de party e shared XP já conferidas; menu de party já corrigido |
| Canary `protocolgame.cpp`, `party.cpp`, `config.lua` | local | o que o servidor manda e lê |

### Como é no oficial

**Estrutura e medidas** (`battlelist.qml`; `TibiaSidebarWidget` já analisado em `docs/funcionalidades/containers/analise.md`)
- `initialContentHeight: 75`. `minContentHeight = (filtros visíveis ? 48 : 0) + widgetWithScrollBarMinContentHeight (38)`.
  Altura mínima da janela = conteúdo + 19: **105 px com filtros, 57 sem**. Altura inicial = max(mín, 75) + 19: 105 ou 94.
  Hoje o nosso começa com 166 e tem mínimo de 80 (140 com filtros), em `battle.lua:279-287` e `battle.otui:3`.
- Título: o nome dado pelo usuário; se não houver, "Party List" (`battlelist_party_caption`) na party ou "Battle List"
  (`battlelist_caption`). `highlightCaption` só na **primária**, com o título em `WidgetCaptionHighilght` = white1.
- Ícone do cabeçalho: `icon-battlelist.png` na primária, `icon-battlelist-party-widget.png` na party,
  `icon-battlelist-secondary-widget.png` nas secundárias (todos em `skin/classic`).
- Botões próprios no cabeçalho, nesta ordem:
  1. `TibiaButton` 12x12 com `icon-additionalwidget.png` (8x8). A cor do botão é `verydarkgrey` com Premium e `blue`
     sem Premium. Tooltip: "Open secondary battle list", e sem Premium vem também " (Premium feature)" em `#1872c3`.
     Some na party (`visible: !isPartyView`).
  2. `TibiaIconButton` com `button-contextmenu-12x12-idle/pressed`. Tooltip "Click here to configure the battle list."
     Abre o menu de configuração.
  3. `TibiaIconButton` checkable com `button-expand-12x12-up/down` e o mesmo tooltip. Mostra ou esconde os filtros.
     Fica `enabled` só com a janela maximizada.
- Filtros: `ColumnLayout` com `topMargin 2` e `spacing 2`. Botões `TibiaButton` 20x20 (`iconButtonSize`), na cor
  padrão **grey** (`button-grey-up/down`). Cada botão tem o ícone `icon-battlelist-<sufixo>.png` e o recuo esquerdo de
  8 px centraliza as fileiras. Embaixo vem um `TibiaHorizontalSeparator`.
  - Fileira 1 (7): players, knight, paladin, druid, sorcerer, monk, **summon**.
  - Fileira 2 (5): npc, monster, skull (Non-Skulled Players), party, own-guild. **Não aparece na party**.
  - Estado: `buttonShouldBeChecked = !isFilterActive`. O botão fica **afundado enquanto o grupo aparece**.
  - Tooltip dinâmico: "Show %1" quando o grupo está escondido e "Hide %1" quando aparece. O %1 vem de
    `battlelist_configure_menuentry_*`, por exemplo "Hide Players", "Show Non-Skulled Players" ou
    "Hide Members of Own Guild".
- Lista: `TibiaScrollView` com um `ListView` (sem flick), rodapé de 5 px e largura `contentItem.width - 2`.
  **A linha tem 22 px na battle list e 26 px na party.**
- Linha (`BattleListEntry`): `GridLayout` de 3 colunas e 3 linhas, `columnSpacing 2`, `rowSpacing 0`.
  - Coluna 0, linhas 0–1: caixa de **20x20** (`battleListMonsterSize 18` + 2). Dentro dela, o outfit com margem 1,
    sem animação, reduzido para caber e mostrando também o outfit invisível. Por cima, um `Repeater` de **molduras
    concêntricas de 1 px**, da externa para a interna, uma por estado (`frameColorsOuterToInner`, calculado em C++).
  - Coluna 1, linha 0: nome `TibiaText` estilo "Dialog", cortado à direita com tooltip do nome inteiro quando corta.
    Cor `#F7F7F7` se `isTemporarySelected` (hover), `#C0C0C0` se a criatura está **no viewport**, `#808080` se não.
    **O nome não fica vermelho nem verde**: alvo e seguido aparecem só nas molduras da caixa.
  - Coluna 2, linha 0: `Row` de **ícones de status**, imagens com spacing 2, à **direita** do nome.
  - Linha 1, colunas 1–2: `SlimProgressbar` de vida, 5 px, borda preta de 1 px e fundo transparente.
  - Linha 2 (só party, com `showMana`): barra de mana a 1 px abaixo da vida, cor padrão `"blue"` (#0000FF).
  - Party fora do alcance (`!isInSharedXPDistance`): as duas barras ficam **cheias em grey3 #707070**, não somem.
  - Brilho (`Glow`) no nome: fiendish `#EE8413` (raio 3, spread 0,4, nome com contorno), líder `#FF2020` (raio 4,
    spread 0,5), minion de líder `#C850C0` (raio 3). Há também o marcador de tutorial.
- Cor da vida: sai do C++ (`GetColorForHealthPercent`). As faixas do QML (`TibiaStyle.qml:536`) são **<4%, <10%,
  <30%, <60%, <95% e o resto**. As nossas são >92/60/30/8/3 (`uicreaturebutton.lua:20-45`). As cores exatas não estão
  no QML: `ASSUMED(15.40)`.

**Imagens** (rcc `images/...`; md5 conferido)
| imagem oficial | existe | temos |
|---|---|---|
| `skin/classic/icon-battlelist*.png` (15 arquivos: players, knight, paladin, druid, sorcerer, monk, npc, monster, skull, party, summon, own-guild, battlelist, party-widget, secondary-widget) | sim | **idênticas**, em `data/images/game/battle/` |
| `skin/classic/icon-additionalwidget.png` (8x8) | sim | **não temos**. O cabeçalho usa a folha `ui/miniwindow_buttons` |
| `skin/classic/button-blue-up/down.png`, `button-verydarkgrey-*` | sim | idênticas em `data/images/ui/buttons/` |
| `skin/classic/button-contextmenu-12x12-*`, `button-expand-12x12-*` | sim | idênticas em `data/images/ui/miniwindow/` |
| `skin/classic/button-grey-up/down.png` (98x40, nove partes) | sim | o filtro usa `/images/options/button_empty` (40x20), que não é cópia direta do rcc |
| `creatures/hud/flags/playerkiller.png` (6x 11x11) | sim | `game/skulls/*.png` iguais pixel a pixel (só muda o RGB dos pixels transparentes) |
| `creatures/hud/flags/party.png` (11x 11x11) | sim | `game/shields/*` cobre todas: conferido em 2026-12-13, as fatias 8 e 9 são iguais à 7 (amarelo com X, só os pixels transparentes diferem) |
| `creatures/hud/flags/guild.png` (5), `summon.png` (2) | sim | `game/emblems/*`, `game/creaturetype/*` idênticos |
| `creatures/hud/flags/modifications.png` | sim | `game/creatureicons/modifications.png` **difere** (md5 2bc8039f contra abafbe28). Conferir |
| `button-battlelist-up/down.png`, `button-battlelist-party-up.png`, `icon-battlelist-party-button.png` | sim | nossos `options/button_battlelist.png` e `button_partylist.png` (40x20) não batem por md5 (são montagens). É assunto do painel principal |
| `data/images/game/battle/button-secondary-premium.png` | — | **recortado de print** (`catalogo-modulos.md:266`), contra a regra. O oficial é `TibiaButton color: blue` + `icon-additionalwidget.png` |

**Textos oficiais** (`client.en.qm`)
- `battlelist_caption` "Battle List" · `battlelist_party_caption` "Party List"
- `battlelist_configure_tooltip` "Click here to configure the battle list."
- `battlelist_open_secondary` "Open secondary battle list" · `context_premium_feature` "(Premium feature)" em `#1872c3`
- `battlelist_make_primary` "Set as primary battle list" · `battlelist_rename` "Edit Name" ·
  `battlelist_rename_text` "Enter a new name for this list. Leave empty to reset the name:"
- `battlelist_can_not_open_more` "You cannot open more battle lists." · `battlelist_need_premium` "You need to have
  Premium Time to use this feature." · `battlelist_party_can_not_open_more` "You cannot open the party list if there
  are too many battle lists open. Close a battle list first."
- Ordenação: `battlelist_configure_menuentry_sortby_{age,distance,hitpoints,name}_{ascending,descending}`, por
  exemplo "Sort Ascending by Display Time", "Sort Descending by % Hit Points".
- Filtros: `battlelist_configure_menuentry_` + players "Players", knights, paladins, druids, sorcerers, monks, npcs
  "NPCs", monsters, non_skulled_players "Non-Skulled Players", party_members "Party Members", player_summons
  "Summons", own_guild "Members of Own Guild". Tooltip: `show_something` "Show %1", `hide_something` "Hide %1".
- `battlelist_lenshelp`: vermelho = atacado, verde = seguido, branco = sob o mouse. `battlelist_party_lenshelp`: ver
  a Party List.
- Atalhos: `label_gameactionidentifier_ToggleBattlelist` "Windows: Show/hide battle list",
  `OpenSecondaryBattleList` "Windows: Open secondary battle list".
- Tutorial: `tutorial_attack_monster_battlelist_hint`, `tutorial_greet_npc_battlelist_hint`.

**Comportamento** (QML)
- Clique esquerdo ou direito numa linha → `creatureClicked(id, botão, modificadores)`. A ação (atacar, menu, look
  com Shift) é decidida no C++ conforme as opções de controle.
- Esquerdo e direito juntos → `creatureClicked(id, Qt.MiddleButton)`.
- Clique direito **fora de uma linha** (área vazia, filtros) → o mesmo menu de configuração do botão.
- Mira (`TibiaTargetSelection`, runa ou "use with") na lista → `creatureTargetSelected(id)`.
- Hover: a cada 50 ms o widget avisa a criatura sob o mouse (`currentlyHoveredCreatureChanged`). O C++ desenha a
  moldura branca no mapa e marca `isTemporarySelected`.
- Tooltip do nome só quando ele está cortado, depois de 500 ms (`tooltipDelay`).
- Menu de configuração (`onShowConfigurationMenu`): montado em C++, o QML não traz a ordem. Pelos textos do .qm tem
  Edit Name, Open secondary battle list (com a marca Premium), Set as primary battle list (nas secundárias) e as 8
  ordenações. Não se sabe se os filtros entram no menu: `ASSUMED(15.40)`.
- Menu da criatura: o menu comum (`context_*`), também em C++. O nosso já segue os textos oficiais de party
  (`blocos.md` A11).

### Regras do jogo
- Manual tibia.com (Interface, lido em 2026-12-13): a lista mostra criaturas e personagens "within battle range" com
  retrato, vida e caveiras. A seta abre os grupos, cada um mostrado ou escondido. O botão de lista abre o menu para
  renomear e ordenar por tempo, distância, vida e nome. **Listas secundárias só com Premium**; o manual não diz
  quantas (o cliente avisa "You cannot open more battle lists.").
- Molduras: vermelho atacado, verde seguido, branco sob o mouse (lenshelp 15.40).

### Protocolo
**S→C**
| op | oficial 15.40 | OTClient | Canary | diferença |
|---|---|---|---|---|
| 0x6A/0x03/0x8B tipo 0: criatura (`FUN_1406571a0`) | u16 0x61/0x62/0x63; [0x61: u32 remover], u32 id, [0x61: u8 tipo, (tipo 3: u32 dono), str nome]; u8 vida, u8 dir, outfit, outfit da montaria, u8 luz, u8 cor, u16 velocidade, **u8 n ícones × {u8 ícone, u8 categoria, u16 valor, bool}**, **u8 n extra × {u8}**, u8 skull, u8 escudo, [0x61: u8 emblema], u8 tipo, (3: u32 dono / 0: u8 vocação, guardada como `valor % 10`), u8 balão, u8 marca, u8 inspeção, bool não passável | `getCreature` (`protocolgameparse.cpp`, perto de 2000–2150): ícones **sem o bool** e **sem a lista extra** (`addCreatureIcon`, `:2052`) | `AddCreature` `protocolgame.cpp:9916`, `addCreatureIcon:4811`: também sem o bool e sem a lista extra | **Cliente e Canary combinam entre si e divergem do oficial.** Com um ou mais ícones cada entrada fica 1 byte menor, e a lista extra falta sempre. Num servidor oficial o skull seria lido como a contagem extra. Confirmar no decompilado (`ann/1406571a0.ann:122-165` mostra a leitura `slot 0x88` por ícone e o laço extra) |
| 0x8B CREATUREUPDATE (`FUN_14065f5c0`, status "revisar") | u32 id, u8 tipo: 0 = criatura; **0x0B** u8 (+0x90, mana %); **0x0C** bool (+0x95, mostra status); **0x0D** u8 (vocação); **0x0E** u8 n × {u8, u8, u16, bool} (ícones); **0x0F** u8 n × u8 | `parseCreatureData:2096`: trata 0, 11, 12, 13 e 14. **Falta o 15**. O 14 lê sem o bool (`addCreatureIcon`) | manda 0 (`:8596`), 11 (`:8660`), 12 (`:8678`), 13 (`:8701`, `:8714`) e 14 (`:4850`, sem o bool) | o 15 não é tratado; o 14 tem 1 byte a menos por ícone. `ASSUMED(15.40)`: o significado dos u8 do 15 é desconhecido |
| 0x8C CREATUREHEALTH | u32 id, u8 % | `parseCreatureHealth:2133` igual | `sendCreatureHealth:8568` e `sendPartyCreatureHealth:8635` iguais | confere |
| 0x90 CREATURESKULL | u32, u8 | `:2196` igual | `:4922` e `:8617` (só em mundo PvP) | confere |
| 0x91 CREATUREPARTY | u32, u8 | `parseCreatureShields:2210` igual | `:4888` e `:8603` | confere |
| 0x93 CREATUREMARKS ("revisar") | u32 id, u8 tipo; o byte de cor só vem nos tipos 1–3 | `parseCreaturesMark:3336` já segue isso, com o tipo 3 marcado `ASSUMED(15.40)` | `sendCreatureSquare:4958` | confere com o achado |
| 0x95 CREATURETYPE | u32, u8 tipo, (3: u32 dono) | `parseCreatureType:3371` igual | `sendCreatureType:4938` igual | confere |
| **0xA3 UPDATETARGET** (`FUN_1406630f0`) | **u32 (+0x18) e u32 (+0x1c)**, 8 bytes | `parsePlayerCancelAttack:2456` lê **só um u32** (seq) | `sendCancelTarget:8380` manda **só um u32** 0 | **diferença de tamanho.** `ASSUMED(15.40)`: o 1º é o id do alvo (0 = nenhum) e o 2º é a sequência, mesma ordem do 0xA1. O par cliente/Canary funciona entre si, mas não segue o oficial |

**C→S**
| op | oficial | OTClient (`protocolgamesend.cpp`) | Canary | diferença |
|---|---|---|---|---|
| 0xA1 ATTACK | u32 id, u32 (+0x1c) | `sendAttack:636`: id, seq | `parseAttack:2867` lê só o id e ignora o resto | confere (o Canary pula 4 bytes) |
| 0xA2 FOLLOW | u32, u32 | `sendFollow:645` | `parseFollow:2873` | confere |
| 0xBE CANCEL | só o opcode | `sendCancelAttackAndFollow:762` | case 0xBE (`:2039`) | confere |

### Estado atual no OTClient
- Arquivos: `modules/game_battle/battle.lua` (2619 linhas, com instâncias via `BattleListManager`), `battle.otui`,
  `battlebutton.otui`, `style/changeListName.otui`. A linha é o `TibiaBattleListEntry` (`data/styles/components/battlelistentry.otui`, desde 2026-12-13; antes `10-creaturebuttons.otui`) e
  `modules/gamelib/ui/uicreaturebutton.lua`.
- Funciona: os 12 filtros e o salvamento, as 8 ordenações, a lista secundária com várias instâncias salvas,
  renomear, o bloqueio Premium da secundária, atacar e seguir, look com Shift e com os dois botões, ícones de criatura
  (0x8B tipo 14).
- Diferente ou faltando:
  1. **Linha**: 20 px de altura com margem de 5 (oficial: 22, ou 26 na party). Caveira e emblema ficam **à esquerda**
     do nome (oficial: à direita, em `Row` com spacing 2). **Não mostra o escudo de party** na battle list.
  2. **Cor do nome**: o nosso pinta o nome de vermelho, verde ou branco. O oficial deixa o nome em #808080 ou #C0C0C0
     (viewport) ou #F7F7F7 (hover) e usa só molduras empilhadas (ataque e seguido podem aparecer juntos). Hoje há só
     uma borda de 1 px, e o "hovered" claro (#FF8888, #88FF88) não existe no oficial.
  3. Nome em #888888 fixo. Falta a regra do viewport (#C0C0C0 dentro, #808080 fora).
  4. Faixas de cor da vida diferentes (ver acima). A barra (`LifeProgressBar`) não é o `TibiaSlimProgressBar` com
     borda preta de 1 px.
  5. Falta o brilho de fiendish, líder e minion no nome.
  6. **Tooltips dos filtros** fixos e com texto não oficial ("Hide Npcs", "Hide non-skull players", "Hide own guild
     members"). O oficial alterna "Show %1"/"Hide %1" com os nomes oficiais.
  7. **Clique direito na janela** abre um menu inventado ("Create New Battle List", "Clear Configurations",
     "Close Battle List", `battle.lua:390-401`). O oficial abre o mesmo menu de configuração.
  8. O menu de configuração não tem **"Set as primary battle list"** e não destaca o título da primária
     (`highlightCaption`).
  9. Não há limite de listas nem as mensagens `battlelist_can_not_open_more` e `battlelist_need_premium`.
  10. Botão de lista secundária: folha `miniwindow_buttons` mais a imagem recortada `button-secondary-premium.png`. O
      oficial é `TibiaButton` 12x12 `verydarkgrey`/`blue` com `icon-additionalwidget.png`.
  11. Altura inicial e mínima diferentes (166 e 80/140 contra 94–105 e 57/105).
  12. O botão de filtros não fica desativado com a janela minimizada (oficial: `enabled: maximized`). Hoje o painel só
      se esconde.
  13. O tooltip do nome cortado não existe (o rótulo usa `text-auto-resize`, sem corte).

### Componentes
- Servem: `TibiaSidebarWidget` (`components/sidebarwidget.otui`), `TibiaIconButton` (menu e expandir),
  `TibiaButtonBlue`/`TibiaButtonVeryDarkGrey` (secundária), `TibiaButton` grey (filtros), `TibiaSlimProgressBar`
  (`components/progressbar.otui:93`), `TibiaContextMenuEntry`/`CheckEntry` (menu), `TibiaScrollView`,
  `TibiaHorizontalSeparator`.
- Ajustar: o `newWindowButton` do `TibiaSidebarWidget` vira um `TibiaButton` 12x12 de cor trocável com ícone
  (`icon-additionalwidget`). Assim também serve aos analisadores. O filtro `BattleIcon` deve herdar o `TibiaButton`
  grey em vez de `/images/options/button_empty`.
- **Componente novo: `TibiaBattleListEntry`** (no lugar de `CreatureButton` e `PartyListButton`), igual para battle
  list e party:
  - caixa de 20x20 com o outfit e N molduras concêntricas (lista de cores);
  - nome com as cores de viewport e hover, corte à direita e tooltip;
  - fileira de ícones de status à direita;
  - barras `TibiaSlimProgressBar` de vida e de mana (a de mana opcional);
  - modo "fora do alcance" (barras cheias em #707070);
  - altura 22 ou 26 e brilho opcional.

### Ajustes necessários
- **Lua/OTUI**
  - `uicreaturebutton.lua` e `10-creaturebuttons.otui`, ou o componente novo: layout, cores, molduras empilhadas,
    faixas de vida (<4/10/30/60/95) e escudo de party na battle list.
  - `battle.lua`:
    - tooltips "Show/Hide %1";
    - clique direito na janela abrindo o menu de configuração;
    - "Set as primary battle list" e o título destacado da primária;
    - limite de listas e as mensagens oficiais;
    - alturas mínima e inicial;
    - botão de filtros desativado quando a janela está minimizada.
  - `battle.otui`: textos dos filtros pelos nomes oficiais.
  - Trocar `button-secondary-premium.png` (recortado de print) por `button-blue` + `icon-additionalwidget.png`, que
    precisa ser copiado do rcc.
  - Conferir `creatureicons/modifications.png` (md5 diferente do rcc).
- **Motor C++**
  - `protocolgameparse.cpp`:
    - `addCreatureIcon` deve ler o `bool` por ícone;
    - `getCreature` deve ler a lista extra (`u8 n` + `n×u8`) depois dos ícones;
    - `parseCreatureData` deve tratar o tipo 15.
  - `parsePlayerCancelAttack` deve ler 2×u32 (0xA3). Marcar `ASSUMED(15.40)` no significado.
  - Expor ao Lua um "está no viewport" (para a cor do nome), se ainda não existir.
- **Canary**
  - `addCreatureIcon` (`protocolgame.cpp:4811`) deve escrever o `bool` por ícone; `AddCreature` (`:9976`) deve
    escrever a lista extra (`u8 0`).
  - `sendCancelTarget` (`:8380`) deve mandar 2×u32.
  - **Mudar junto com o cliente** (mudança que quebra a compatibilidade entre os dois).

### Etapas sugeridas e dúvidas
1. Confirmar no decompilado o `bool` por ícone e a lista extra (`1406571a0`, laços nas linhas 122–165 do `.ann`) e
   os 2 u32 do 0xA3. Depois mudar o C++ do cliente e o Canary juntos e recompilar os dois.
2. Criar `TibiaBattleListEntry` e trocar a linha nas duas listas.
3. Cabeçalho (botão secundário oficial), alturas, tooltips, menus e primária.
4. Limite de listas e mensagens.
5. Ficha e capturas do catálogo.

Dúvidas e suposições:
- Ordem dos ícones no `statusIcons` (1406965c0): ícones da criatura, summon, guild, party, skull. Aplicada em `battlelistentry.otui`.
- `ASSUMED(15.40)`: cores de `GetColorForHealthPercent`.
- `ASSUMED(15.40)`: cores das molduras (vermelho, verde, branco pelo lenshelp; tons exatos desconhecidos).
- `ASSUMED(15.40)`: itens e ordem do menu de configuração e o número máximo de listas.
- `ASSUMED(15.40)`: significado do tipo 0x0F e do `bool` do ícone.
- Fatias 8 e 9 do `party.png`: iguais à 7, nada a copiar (conferido em 2026-12-13).

---

## Party List (`modules/game_partylist`)

### Fontes
As mesmas da Battle List, mais:
| fonte | versão | o que deu |
|---|---|---|
| `battlelist.qml` com `isPartyView` | 15.40 | a Party List é este widget |
| `ButtonBarPanel.qml:152-179`, `:898` | 15.40 | botão no painel (`ButtonBar.PARTY_WIDGET`): `icon-battlelist-party-button.png`, tooltips "Open party list"/"Close party list", checado com `partyListVisible` |
| `.qm` | 15.40 | `battlelist_party_lenshelp`, `buttonbar_lenshelp_party`, `buttonbar_partylist_*`, `TogglePartyBattlelist`, `context_*party*`, `context_shared_exp_*` |
| Canary `party.cpp:745-830`, `config.lua:445` | local | status mostrado ou escondido por distância (`partyListMaxDistance = 30`) |
| `blocos.md` B4/A10/A11 | 2026-12-08 | regras de party e shared XP (TibiaWiki "Party"): 20/35/70/100%, 2/3 do nível, 30 sqm e 1 andar do líder |

### Como é no oficial
- Mesmo widget da Battle List, com estas diferenças:
  - título "Party List" ou o nome dado;
  - ícone `icon-battlelist-party-widget.png`;
  - **sem** o botão de lista secundária;
  - só a 1ª fileira de filtros (players, knight, paladin, druid, sorcerer, monk, summon);
  - `minContentHeight` continua 48+38 com filtros;
  - linhas de **26 px** com barra de mana quando `showMana`;
  - `isInSharedXPDistance` falso deixa vida e mana cheias em **#707070**.
- Lenshelp (`battlelist_party_lenshelp`): mostra todos os personagens da party e os summons deles, **em qualquer lugar
  de Tibia**. Mana, vida e caveira aparecem só até **30 campos**. "Note that this list is only available on accounts
  with Premium Time."
- `buttonbar_lenshelp_party`: "The party list is only available if you have Premium Time."
  `battlelist_party_can_not_open_more`: a Party List conta no limite de listas.
- Escudos (ícone de status): fatias de `creatures/hud/flags/party.png`. Já temos todas (as fatias 8 e 9 são iguais à 7).
- Menu da criatura: invite, join, revoke, pass leadership, leave, enable/disable shared XP e join aggression, com os
  textos oficiais já aplicados (`gameinterface.lua:860-980`; `blocos.md` A11).
- Botão no painel principal: `TibiaButton` com `icon-battlelist-party-button.png` (16x14). Ainda não conferido contra
  `options/button_partylist.png` (é análise do painel principal).
- Atalho "Windows: Show/hide party list" (`TogglePartyBattlelist`). Ao abrir com muitas listas abertas aparece
  `battlelist_party_can_not_open_more`.

### Regras do jogo
- Manual tibia.com (2026-12-13): a Party List mostra os personagens da party e os summons deles. Até 30 campos mostra
  também vida, mana e caveiras. Filtros: players, knights, monks, paladins, druids, sorcerers, summons. Renomear e
  ordenar como a Battle List. O manual não fala de Premium, mas o cliente 15.40 diz que é só com Premium Time
  (lenshelp e `buttonbar_lenshelp_party`). Vale o cliente.
- Party e shared XP já conferidas em `blocos.md` B4/A10: bônus 20/35/70/100%, nível ≥ 2/3 do maior, 30 sqm e
  1 andar do líder, membros ativos nos últimos 2 min, ligar e desligar só sem battle sign.
- `ASSUMED(15.40)`: se o próprio personagem aparece na lista. O lenshelp diz "all characters that are in your
  party"; o nosso inclui o próprio.

### Protocolo
**S→C**
| op | oficial | OTClient | Canary | nota |
|---|---|---|---|---|
| 0x8B tipo 11 (mana %) | u32, u8 0x0B, u8 | `parseCreatureData:2109` → `setManaPercent` | `sendPartyPlayerMana:8649` | confere |
| 0x8B tipo 12 (mostrar status) | u32, u8 0x0C, bool | `:2116` → `onPartyShowStatusChange` | `sendPartyCreatureShowStatus:8667`, chamado por `Party::showPlayerStatus` (`party.cpp:758`) | confere. O Canary mede a distância com `partyListMaxDistance` = 30 em X e Y, **sem olhar o andar** (`party.cpp:784-830`). Pelo manual são "30 fields"; o andar é `ASSUMED(15.40)` |
| 0x8B tipo 13 (vocação) | u32, u8 0x0D, u8 | `setCreatureVocation:2039` | `:8701`, `:8714` | o oficial guarda `vocação % 10` (na criatura completa). Conferir se o cliente faz o mesmo |
| 0x8B tipo 0 (criatura completa da party, mesmo longe) | ver Battle List | `getCreature` | `sendPartyCreatureUpdate:8585` | mesmas diferenças de ícones e lista extra |
| 0x8C, 0x90, 0x91 | ver Battle List | iguais | `sendPartyCreatureHealth/Skull/Shield` | confere |
| 0x2B PARTYHUNTANALYSER | — | `parsePartyAnalyzer:4658` | — | **não é usado pela Party List** (é o Party Hunt Analyser) |

**C→S** (todos conferidos)
| op | oficial | OTClient | Canary |
|---|---|---|---|
| 0xA3 INVITETOPARTY | u32 id | `sendInviteToParty:662` | `parseInviteToParty:4608` |
| 0xA4 JOINPARTY | u32 | `sendJoinParty:670` | `parseJoinParty:4613` |
| 0xA5 REVOKEINVITATION | u32 | `sendRevokeInviteToParty` | `parseRevokePartyInvite:4618` |
| 0xA6 PASSLEADERSHIP | u32 | `sendPassLeadership:686` | `parsePassPartyLeadership:4623` |
| 0xA7 LEAVEPARTY | só o opcode | `sendLeaveParty:694` | case 0xA7 (`:2000`) |
| 0xA8 SHAREEXPERIENCE | bool | `sendShareExperience:701` (u8) | `parseEnableSharedPartyExperience:4628` (byte == 1) |
| 0xA9 DISBANDPARTY | só o opcode, "sem tratamento no tradutor" | não envia (Unused) | — |
| 0x8E JOINAGGRESSION | u32 | `sendJoinAggression:654` | `parseJoinAggression` (`blocos.md` A1) |

Não existe pacote de "lista de party": a lista é montada no cliente com as criaturas que têm escudo de party
(0x91, ou o byte de escudo na criatura) e os summons delas. O servidor mantém os membros conhecidos mesmo longe, via
0x8B tipo 0.

### Estado atual no OTClient
- Arquivos: `modules/game_partylist/partylist.lua` (635 linhas), `partylist.otui`, `partylist.otmod`. Reaproveita
  de `game_battle` os filtros, os itens do menu e o "Edit Name".
- Funciona: membros (incluindo o próprio) e summons, escudo, vida e mana (0x8B 11), status escondido por 0x8B 12,
  filtros da 1ª fileira, 8 ordenações, renomear, runas pela linha, atalho sem tecla. Começa fechada.
- Diferente ou faltando:
  1. **Fora de 30 campos as barras somem** (`partylist.lua:252-264`). No oficial elas ficam cheias em #707070.
  2. Linha de 25 px para jogador e outra altura para summon (oficial: **26 px para todas**). Escudo isolado à
     direita, sem caveira nem emblema (oficial: a `Row` de ícones de status com caveira e escudo).
  3. Nome em #C0C0C0 fixo e vermelho/verde no hover ou alvo. O oficial usa a regra do viewport e as molduras.
  4. Faixas de vida antigas (>92…), duplicadas da battle list. Mana com `background-color #0000ff` sobre um
     `LifeProgressBar`, sem borda preta.
  5. **Não exige Premium** (o oficial exige: lenshelp e botão) e não conta no limite de listas.
  6. O menu não tem "Open secondary" (certo), mas também não tem "Set as primary" (também certo, porque a party não
     é primária). Conferir se no oficial a party tem "Edit Name": tem, o caption usa `widgetController.name`.
  7. Tooltips dos filtros fixos ("Hide players"…). O oficial alterna "Show %1"/"Hide %1".
  8. Tooltip do fechar "Close party list": esse texto oficial é do **botão do painel** (`buttonbar_partylist_close_tooltip`),
     não do X da janela.
  9. Ícone do painel `options/button_partylist.png` diferente das imagens oficiais (ver painel principal).

### Componentes
- O mesmo `TibiaBattleListEntry` da Battle List (modo party: 26 px, mana e status fora do alcance). Melhor ainda:
  **unificar os módulos** num widget de lista com `isPartyView`, como no oficial. Assim acaba a duplicação de cores,
  menus e filtros entre `game_battle` e `game_partylist`.
- `TibiaSlimProgressBar` para vida e mana; o resto como na Battle List.

### Ajustes necessários
- **Lua/OTUI**
  - `partylist.lua`/`.otui`:
    - barras em #707070 fora do alcance;
    - altura 26;
    - ícones de status à direita (caveira e escudo);
    - cores de nome e molduras;
    - faixas de vida;
    - Premium obrigatório (botão e lenshelp; se não for Premium, `battlelist_need_premium`);
    - limite de listas (`battlelist_party_can_not_open_more`);
    - tooltips "Show/Hide %1";
    - tooltip do X corrigido.
  - Ou fundir na `game_battle` como instância party.
- **Motor C++**: o mesmo da Battle List (ícones com `bool`, lista extra, tipo 15). Conferir a vocação `% 10` no tipo
  13 e na criatura completa.
- **Canary**
  - Mesmo da Battle List.
  - Opcional: decidir se o alcance de 30 considera o andar (`party.cpp:784-830` só olha X e Y). A regra oficial é
    "30 fields": `ASSUMED(15.40)`.

### Etapas sugeridas e dúvidas
1. Componente `TibiaBattleListEntry`, comum às duas listas.
2. Modo party (26 px, mana, #707070 fora do alcance).
3. Premium e limite de listas.
4. Avaliar a fusão `game_partylist` → instância party de `game_battle`.
5. Teste em jogo com 2 personagens (roteiro de `combate-pvp`) e capturas.

Dúvidas e suposições:
- `ASSUMED(15.40)`: o próprio personagem aparece na lista?
- `ASSUMED(15.40)`: o alcance de 30 conta andares?
- Cor da mana confirmada em 2026-12-18: "blue" (#0000FF), padrão de `BattleListEntry.qml` que `battlelist.qml` nunca troca.
- Fatias 8 e 9 do escudo: iguais à 7 (conferido em 2026-12-13).

Testado: nada em jogo nem offline. Análise feita só pela leitura do QML, do .qm, dos pacotes, do decompilado, do
código do cliente e do Canary, e pela comparação de imagens por md5 e pixel.
