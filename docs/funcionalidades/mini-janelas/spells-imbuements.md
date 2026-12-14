---
tipo: analise
status: em-andamento
area: mini-janelas
versao: "15.40"
---

# Mini janelas: Spell List e Imbuement Tracker (análise, 2026-12-13)

Só análise; nada do projeto nem do servidor foi editado. Testado: **nada em jogo**; leitura de QML, `.qm`, `client.exe`
(strings), decompilado, código do OTClient e do Canary. Dados de magias comparados por script com `recursos-exe-1540/spells.json`.

Abreviações: `R` = `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\`, `P` = `...\dados-protocolo\pacotes 1540\`,
`RCC` = `D:\OT SERVER\CLIENTES\Imagens Tibia 15.40\rcc\qresource\res\graphics_resources.rcc\`.

---

## Spell List (modules/game_spelllist)

### Fontes
| fonte | versão | o que deu |
|---|---|---|
| `R\qml\spelllistwidget.qml` (= `R\SpellListSidebarWidget.qml`, conteúdo idêntico) | 15.40 | moldura, botão do cabeçalho, busca, lista, painel de detalhes, Show More, Lenshelp, alturas |
| `R\qml\SpellList.qml` (= `R\SpellList.qml`) | 15.40 | linha da lista (delegate), cores, seleção, arrastar, teclado |
| `R\qml\TibiaTextSearchField.qml`, `TibiaDisabledOverlay.qml`, `R\TibiaStyle.qml` | 15.40 | campo de busca, overlay de "não pode lançar", medidas e cores |
| `R\spells.json` | 15.40 | 198 magias: id, nome, palavras, grupos, ícone, runa, nível, premium, vocações, mana/SP, cooldowns, damagetype |
| `client.en.qm` (`ghidra-scripts/qm_textos.py`) | 15.40 | textos `spelllist_*`, `spelllistwidget_*` |
| `client.exe` (strings) | 15.40 | nomes das opções salvas do filtro; enum `SPELL_MODIFICATION_*` |
| `P\servidor_para_cliente\jogador\0x2E, 0x60, 0xA4, 0xA5` + `decompilado\funcoes\14066cea0.c` | 15.40 | layout dos pacotes |
| `docs/funcionalidades/mira-e-icones/roteiro.md` (rodadas 7–9) | 15.40 | Magic Type, formato do cooldown e runas 179/180 já resolvidos (não repetido aqui) |

### Como é no oficial
**Estrutura e medidas** (`spelllistwidget.qml`):
- `TibiaSidebarWidget`, título `spelllist_caption` "Spell List", ícone `/images/skin/classic/icon-spell-list-widget.png`.
- `initialContentHeight: 250`; `minContentHeight = widgetWithScrollBarMinContentHeight (38 = 12+12+14) + altura da busca +
  separador + painel de detalhes + botão Show More + 2*marginRelated (10)`. Comentário oficial: detalhes ocupam 196/177 px
  (Premium/Free). Sem máximo próprio.
- Botão próprio no cabeçalho (`customButtonContainerData`): `TibiaIconButton` 12x12
  `button-contextmenu-12x12-idle/pressed.png`, tooltip `spelllist_configure_tooltip` → `onShowContextMenu()`.
- **Clique direito em qualquer ponto do widget** (MouseArea de fundo) abre **o mesmo menu de filtros**.
- Coluna (spacing 0): `TibiaTextSearchField` (altura `buttonHeightDefault`, moldura 1px down, placeholder
  `type_to_search_placeholder` "Type to search", botão apagar `/images/icon-erase-small.png` /
  `icon-erase-small-disabled.png` com tooltip `clear_search_tooltip`, filtro com atraso `searchDelay`, Esc libera o foco)
  → `TibiaScrollView` com `SpellList` (`patternedBackground: true`, `allowDrag: true`) → `TibiaHorizontalSeparator` →
  `GridLayout` de 2 colunas (margem esquerda 2, columnSpacing 5, **rowSpacing -1**) → `TibiaButton` "Show More"
  (largura `buttonWidthWide` 86, centralizado, margens 5, desativado se não há magia selecionada).
- Painel de detalhes, linha a linha (rótulo alinhado à direita, cor padrão; valor estilo `ListValue` #F4F4F4):
  1. nome centralizado (2 colunas, `ListValue`);
  2. `Formula:` / `formulaRaw` com **altura preferida 26 e quebra de linha** (2 linhas);
  3. `Vocation:` / `allowedVocations`;
  4. `Group:` (tooltip `spelllist_tooltip_spell_group` "Spell Group") / `groups`;
  5. `Type:` / `type` (`spelllist_spell_type_instant` "Instant" / `_rune` "Rune");
  6. `Magic Type:` / `damagetype` ("-" ou "Variable" quando não há; já tratado no roteiro de mira);
  7. `Cooldown:` (tooltip `spelllist_tooltip_spell_cooldown` "Spell / Primary Spell Group / Secondary Spell Group") / `cooldowns`;
  8. `Mana / SP:` (tooltip "Mana / Soul Points") / `manaCost + " / " + soulPointsCost`;
  9. `Min Level:` / `minimumCasterLevel`;
  10. `Premium:` / `premiumOnly`.
- Lenshelp: `spelllistwidget_lenshelp_caption` "Spell List" + `spelllistwidget_lenshelp` (texto com a imagem do botão de menu).

**Linha da lista** (`SpellList.qml`, delegate):
- altura = 32 (ícone) + `marginNarrow` 2, +1 na primeira e na última linha; margem do conteúdo 2, topo 2 na primeira e 1 nas
  outras; spacing 2 entre ícone e textos.
- Ícone 32x32 (`iconUrl`, `smooth: false`) com `TibiaDisabledOverlay` (ditherpattern) quando `!castPossible`.
- Duas linhas: nome (`qsTrId(name)`) e fórmula (`formulaRaw`); cor **#F4F4F4** (`TextFieldTextSelected`) na linha atual,
  **#C0C0C0** (`TextFieldText`) nas outras.
- Destaque da linha atual: retângulo `comboBoxSelectionColor` **#55808080** (com fundo padronizado), sem animação.
- Clique seleciona; setas ↑/↓ mudam a seleção (←/→ ignoradas). Ao mudar o filtro mantém/rola até a seleção
  (`positionViewAtIndex(..., Contain)`); se nada selecionado, seleciona a primeira.
- Arrastar: limiar `dragThreshold` 4 px; o ícone (`spellListIconSize` 32, hotspot no centro) segue o mouse com chave
  `dragKeySpell` e cai na action bar.

**Imagens** (todas existem no rcc):
| imagem no rcc | OTClient |
|---|---|
| `images/skin/classic/icon-spell-list-widget.png` 12x12 | `data/images/ui/spells/icon-spell-list-widget.png` (mesmo md5) |
| `images/skin/classic/button-contextmenu-12x12-idle/pressed.png` | `data/images/ui/miniwindow/` (mesmo md5) |
| `images/icon-erase-small.png` / `-disabled.png` | `data/images/icons/` (mesmo md5) — **a Spell List não usa**: usa `ui/buttons/button-clear-20x20` (outro arquivo) |
| `images/spells/spell-icons-32x32.png` | `data/images/game/spells/spell-icons-32x32.png` (mesmo md5) |
| `images/spells/spellgroup-icons-20x20.png` (só no modo `showSpellgroup`, não usado no widget) | `data/images/game/spells/` com **md5 diferente** |
| `images/ditherpattern.png` (overlay) | via `TibiaDisabledOverlay` |
| `data/images/ui/spells/show-more.png` (texto "Show More" desenhado em imagem) | **não existe no rcc**; o oficial é um `TibiaButton` com texto |

**Menu de filtros** (itens montados em C++; textos do `.qm` e nomes das opções salvas lidos no `client.exe`):
- Textos: `spelllist_all_vocations` "All Vocations", `spelllist_only_current_vocation` "Character Vocation", `knight`,
  `paladin`, `sorcerer`, `druid`, `monk`; `spelllist_all_spell_groups` "All Spell Groups", `spell_attack` "Attack",
  `spell_healing` "Healing", `spell_support` "Support"; `spelllist_instant_spells` "Instant Spells",
  `spelllist_rune_spells` "Rune Spells"; `spelllist_free_account` "Free Account", `spelllist_premium_only`
  "Premium Account"; `spelllist_only_current_level` "Character Level"; `spelllist_show_only_known_spells` "Learnt Spells".
- Opções persistidas: `showOnlyCurrentVocation`, `showOnlyCurrentLevel`, `showKnightSpells`, `showPaladinSpells`,
  `showSorcererSpells`, `showDruidSpells`, `showMonkSpells`, `showAttackSpellGroup`, `showHealingSpellGroup`,
  `showSupportSpellGroup`, `showInstantSpells`, `showRuneSpells`, `showPremiumOnlySpells`, `showFreeSpells`,
  `showOnlyKnownSpells` e `showUnkownSpells` (sic). São checkboxes independentes; "All Vocations"/"All Spell Groups"
  provavelmente marcam/desmarcam o grupo inteiro. `ASSUMED(15.40)`: ordem dos itens, separadores e se "All ..." é
  checkbox ou ação — confirmar com print do menu oficial.

### Regras do jogo
- Lista estática do cliente (`spells.json`), filtrada; "Learnt Spells" depende da lista de magias liberadas que o servidor
  manda (0x2E). Valores de mana/cooldown podem ser alterados pelo servidor (0x60, ex.: Wheel/augments; `ASSUMED(15.40)`
  a origem). Widget presente desde 2017 (comentário `2017-03-20` no QML); dados de magias conferidos em 15.40.
- Runas 179/180 fora da lista: confirmado com print (roteiro de mira, 9ª rodada).

### Protocolo
| pacote | oficial (byte a byte) | OTClient | Canary |
|---|---|---|---|
| S→C **0x2E UNLOCKEDSPELLS** | `u16 n` + `n × u16 spellId` (`P\...\0x2E_UNLOCKEDSPELLS.txt`, fn 14065e1d0) | **lê desde 2026-12-13**: `GameServerUnlockedSpells = 46`, `parseUnlockedSpells` → `g_game.onUnlockedSpells(ids)` | **envia desde 2026-12-13**: `ProtocolGame::sendUnlockedSpells` logo depois do 0x9F e em `learnInstantSpell`/`forgetInstantSpell` (magias instantâneas com id > 0 que `canCast` libera) |
| S→C **0x60 SPELLDATAMODIFICATION** | `u16 n` + `n × { u16 spellId (+0x18), u8 tipo (+0x1c), s32 valor (+0x20) }` (fn 14066cea0). Tipo = enum `SPELL_MODIFICATION_COOLDOWN_MILLISECONDS / _MANA / _PRIMARY_GROUP_COOLDOWN_MILLISECONDS / _SECONDARY_GROUP_COOLDOWN_MILLISECONDS`; valores conferidos em 1406d27e0: 0 mana, 1 cooldown, 2 grupo primário, 3 grupo secundário (delta com sinal) | **lê desde 2026-12-13**: código 96 renomeado `GameServerSpellDataModification`, `parseSpellDataModification` → `g_game.onSpellDataModification({{id, tipo, valor}, ...})`. A ordem 0..3 foi conferida pelo uso em 1406d27e0 (papéis manaCost, cooldown, cooldownPrimaryGroup, cooldownSecondaryGroup) | não envia (falta ligar à Roda e aos augments) |
| S→C **0xA4 SPELLDELAY** | `u16 spellId` + `u32 ms` | `parseSpellCooldown` `protocolgameparse.cpp:2471` — igual | `sendSpellCooldown` `protocolgame.cpp:9681` — igual (ramo `oldProtocol` à parte) |
| S→C **0xA5 SPELLGROUPDELAY** | `u8 grupo` + `u32 ms` | `parseSpellGroupCooldown` `:2479` — igual | `sendSpellGroupCooldown` `:9702` — igual |

O widget oficial não mostra cooldown corrente (só os valores fixos); 0xA4/0xA5 servem à action bar e à barra de cooldown.

### Estado atual no OTClient
- `modules/game_spelllist/spelllist.lua` (359 linhas), `spelllist.otui` (206), dados em `modules/gamelib/spells.lua`
  (`SpellInfo['Default']`, não lê `spells.json`).
- Funciona: busca por nome e palavras (`spelllist.lua:111-131`), linhas com ícone/overlay de cinza
  (`:139`, `Spells.canCast` = vocação + nível), painel de detalhes com as 9 linhas e fórmula em 2 linhas
  (`:76-109`), Show More → Magical Archive (`:256`), arrastar para a action bar (`:34-58`), atalho Alt+L.
- Diferenças / faltas:
  1. (Feito em 2026-12-13: itens e textos oficiais, opções salvas no nó `spelllist` com os nomes do `client.exe`.) **Menu de filtros diferente** (`:197-216`): só "Hide spells for higher levels", "Hide spells for other vocations" e
     "Show Attack/Healing/Support spells", textos inventados; faltam vocações individuais, Instant/Rune, Free/Premium,
     Learnt Spells, "All ..." e os textos oficiais. **Filtros não são salvos** (tabela local `filters`, `:10`).
  2. **Clique direito** na linha abre "Show in Magical Archive" (`:151-158`, `:178-185`) — não existe no oficial; lá o
     clique direito em qualquer ponto abre o menu de filtros.
  3. Cor da seleção `#ffffff1c` (`spelllist.otui:11`) ≠ `#55808080`. Cores do texto (#f4f4f4/#c0c0c0, `:187`) corretas.
  4. Teclado ↑/↓ não implementado (linhas `focusable`, sem handler de setas).
  5. Botão apagar da busca usa `button-clear-20x20` (`spelllist.otui:122`) em vez de `icon-erase-small(.png|-disabled)`;
     sem tooltip `clear_search_tooltip`; busca sem atraso (ok) e Esc não solta o foco.
  6. Show More é imagem com texto (`spelllist.otui:195-206`, `show-more.png` fora do rcc) em vez de `TibiaButton`
     com `tr('Show More')`; não fica desativado sem seleção.
  7. (`tr()` feito em 2026-12-13; faltam os tooltips.) Rótulos do painel sem `tr()` (`spelllist.lua:87-95`, "Yes"/"No" fixos) e sem os tooltips de Group, Cooldown e Mana/SP.
  8. Sem Lenshelp.
  9. Cooldown mostra `exhaustion / grupo` (`:92`); oficial: "Spell / Primary / Secondary" — falta o terceiro valor
     quando há grupo secundário. `ASSUMED(15.40)` o formato exato (separador " / " como em Mana/SP).
  10. `castPossible` só olha vocação e nível; o oficial provavelmente considera também premium e magia aprendida
      (`ASSUMED(15.40)`).
  11. Dados: `spells.lua` × `spells.json` (script): 6 magias no OTClient que **não existem** no 15.40 (Conjure Poisoned
      Arrow 48, Conjure Bolt 79, Conjure Power Bolt 95, Conjure Piercing Bolt 109, Conjure Royal Star 191, Mentor Other
      277); vocações divergentes em Destroy Field Rune 30 e Disintegrate Rune 78 (json inclui Monk), Challenge 93 (json:
      Knight inteiro, OTClient só a promovida 8) e Practise 166-168 (json sem vocação). Resto (nível, mana, SP, premium,
      cooldown, palavras) bate.
  12. `spelllistWindow:setContentMinimumHeight(240)` e `height: 420` fixos; oficial: inicial 250, mínimo calculado.
  13. Ordem: OTClient ordena por nome (`:166`). `ASSUMED(15.40)` que o oficial também ordena por nome (o modelo é C++).

### Componentes
- Servem: `TibiaSidebarWidget`/`MiniWindow` (moldura), `TibiaIconButton` (botão de menu), `TibiaTextSearchField`
  (`data/styles/components/textfield.otui`; conferir se já traz o botão apagar `icon-erase-small`), `TibiaScrollView`,
  `TibiaHorizontalSeparator`, `TibiaDisabledOverlay`, `TibiaButton` (Show More), `TibiaKeyValueRowLayout`
  (talvez para o painel; o oficial é grid com rowSpacing -1), `TibiaContextMenuCheckEntry`/`TibiaMenuOptionCheckBox`
  para o menu.
- Ajuste: token de seleção já existe (`&combobox-selection: #80808055` em `0-tokens.otui:177`) — usar no `$focus` da linha.
- Componente novo sugerido: **`TibiaSpellListRow`** (linha 32+2 px com ícone+overlay, 2 textos, cor por seleção, arraste),
  reaproveitável no Magical Archive e no Assign Spell (o oficial usa o mesmo `SpellList.qml` nos três, com
  `smallIcons`/`showSpellgroup`).
  **Feito na Spell List em 2026-12-13** (`components/spelllistrow.otui`): destaque, cores, setas e clique direito no
  menu de filtros; o Magical Archive e o Assign Spell ainda não usam.

### Ajustes necessários
- **Lua/OTUI**: refazer `showFilterMenu` com os itens/textos oficiais e salvar em `g_settings` (nomes das opções oficiais);
  clique direito do widget → menu de filtros; seleção `$combobox-selection`; ↑/↓; Show More como `TibiaButton`
  desativável; `tr()` + tooltips no painel; Lenshelp (se houver componente); cooldown com 3 valores; tirar as 6 magias
  inexistentes e corrigir vocações em `gamelib/spells.lua` (com cuidado: action bar e Magical Archive usam a mesma tabela).
- **C++**: parse de **0x2E** (lista de ids → `g_game.onUnlockedSpells(ids)`) e de **0x60** (renomear o código 96 para
  `GameServerSpellDataModification`; `onSpellDataModification({spellId, tipo, valor})`). Layout oficial já conhecido.
- **Canary**: enviar **0x2E** no login e quando o jogador aprende magia (lista de `learnedInstantSpells` + magias
  `autoUnlock`); opcional 0x60 quando Wheel/augments alteram mana/cooldown. Sem isso, "Learnt Spells" não funciona.

### Etapas sugeridas e dúvidas
1. Menu de filtros oficial + persistência + clique direito (só Lua). 2. Visual: seleção, Show More, busca com
icon-erase, tooltips, ↑/↓. 3. Limpar dados de `spells.lua`. 4. C++ 0x2E/0x60 + suíte offline com pacote simulado.
5. Canary 0x2E. Dúvidas `ASSUMED(15.40)`: ordem/forma do menu, valores do enum `SPELL_MODIFICATION_*`, regra de
`castPossible`, ordenação, formato de "cooldowns".

---

## Imbuement Tracker (modules/game_imbuementtracker)

### Fontes
| fonte | versão | o que deu |
|---|---|---|
| `R\qml\ImbuementTrackerWidget.qml` | 15.40 | moldura, botão de menu, lista, medidas, Lenshelp |
| `R\qml\ImbuementInfoLayout.qml` | 15.40 | célula do imbuement: moldura, ícone, tempo, cores, tooltip |
| `R\TibiaStyle.qml` | 15.40 | `containerSlot*`, cores `RemainingTime*` |
| `client.en.qm` | 15.40 | textos `imbuement_tracker_*`, `imbuementtrackerwidget_*`, `imbuing_time_remaining` |
| `client.exe` (strings) | 15.40 | enum `EVisualizationType {AlmostNew, Used, AlmostGone}`; opções `showAlmostGone`, `showUsed`, `showAlmostNew`, `showEmptySlots`(?); papéis `imbuementNRemainingTimeMs/String/Visualization` |
| `P\...\forja_imbuement\0x5D_IMBUEMENTDURATIONS.*` + `decompilado\funcoes\1406763f0.c` | 15.40 | layout conferido à mão (o "revisar" é só o laço) |
| `P\cliente_para_servidor\forja_imbuement\0x60_TRACKIMBUEMENTS.txt` | 15.40 | `u8 bool` |
| TibiaWiki BR, PDF local "Imbuements" (modif. 22/07/2025) | ≤15.x | tempo para fora do corpo e em PZ, exceto backpack; 20 h; até 3 slots |
| Fandom "Version 13 Updates" (busca) | 13.10 (Winter Update 2022) | widget criado: imbuements por item, slot e indicador de tempo |

### Como é no oficial
**Estrutura e medidas** (`ImbuementTrackerWidget.qml`):
- Título `imbuement_tracker_widget_caption` "Imbuements", ícone `/images/skin/classic/icon-imbuementtracker-widget.png`.
- Botão próprio: `TibiaIconButton` contextmenu 12x12, tooltip `imbuementtrackerwidget_configure_tooltip`
  "Click here to configure the Imbuement Tracker." → `optionsContextMenu()`. **Sem** clique direito de fundo.
- `maxImbueableSlots 6`; linha externa = `containerSlotSize 34 + containerSlotsMargin 3` = 37.
  `minContentHeight = 37 + 4` = 41; `maxContentHeight = 37*6 + 4 + 6` = 232; `initialContentHeight 200`.
- Conteúdo: `TibiaScrollView` > Flickable > coluna: cabeçalho 4 px (`containerContentTopMargin`), `ListView` com margem
  esquerda 7 (`containerContentLeftMargin`), spacing 3 entre linhas, rodapé 6 px (`containerContentBottomMargin`).
- Linha (`RowLayout`, spacing 3): `ContainerSlot` 34x34 (item com tier, contagem, `slotID = inventoryPosition`,
  tooltip de container gerenciado; clique → `onObjectClicked(slot, botão, modificador)`) + **3** `ImbuementInfoLayout`
  sempre presentes; os de índice ≥ `slotCount` ficam invisíveis (`opacity 0`, mas ocupam espaço).

**Célula** (`ImbuementInfoLayout.qml`), 34x34:
- Moldura `BorderImage` borda 1, `/images/1pixel-down-frame.png` se há imbuement, `/images/1pixel-up-frame.png` se slot vazio.
- Ícone `image://imbuement-icons/<iconID>` dentro da moldura (margem 1) — recorte da folha `images/imbuing/imbuement-icons.png`.
- Tempo restante: texto no topo, centralizado, `leftMargin -1`, contorno (`Text.Outline`), Verdana 11 bold; se não
  cabe, fonte apertada (`letterSpacing -0.8`). Visível só com imbuement. Cor por `visualization`:
  `AlmostGone` = **#D33C3C** (red2), `Used` = **#F8DB38** (yellow1), `AlmostNew` = **#BFBFBF** (grey1).
- Tooltip (largura máx. 450): com imbuement `"<nome>\n\nTime remaining: <mesmo texto do tempo>"`
  (`imbuing_time_remaining` "Time remaining:"); vazio: `imbuement_tracker_empty_slot` "Empty slot".

**Imagens** (todas existem no rcc):
| imagem no rcc | OTClient |
|---|---|
| `images/skin/classic/icon-imbuementtracker-widget.png` 12x12 | `data/images/icons/icon-imbuementtracker-widget.png` (mesmo md5) |
| `images/1pixel-down-frame.png` / `1pixel-up-frame.png` 96x96 | `data/images/ui/` (mesmo md5); OTClient usa `TibiaFrame1PixelDown`; o "up" não é usado (vazio usa `slot_inactive`, fora do rcc) |
| `images/imbuing/imbuement-icons.png` 5248x64 (82 ícones 64x64) | recortado em `data/images/game/imbuing/icons/<id>.png` (82 arquivos) |
| `images/skin/classic/icon-imbuementtracker-button.png` (botão do painel) | não encontrado com esse nome; OTClient usa `images/options/button_imbuementtracker` |

**Menu de configuração** (textos `.qm`, com parâmetros):
- `imbuementtrackerwidget_show_almoste_gone` (sic) "Show imbuements that last less than %1h"
- `imbuementtrackerwidget_show_used` "Show imbuements that last between %1h and %2h"
- `imbuementtrackerwidget_show_almost_new` "Show imbuements that last more than %1h"
- `imbuementtrackerwidget_show_without_imbuements` "Show items with no active imbuement"
- Opções salvas: `showAlmostGone`, `showUsed`, `showAlmostNew` e provavelmente `showEmptySlots`. `ASSUMED(15.40)`:
  limites 1 h e 3 h (os mesmos que o OTClient usa); não foram achados no decompilado.

### Regras do jogo
- Imbuement dura 20 h; o tempo só corre com o item equipado e fora de PZ, exceto backpack (TibiaWiki BR, 07/2025).
  Até 3 slots por item. Slots equipáveis com imbuement: cabeça, armadura, mãos (2), pés, backpack = os 6 do widget.
- Widget desde 13.10 (Winter Update 2022, Fandom). Canary também pausa imbuement agressivo fora de combate
  (`protocolgame.cpp:11037-11040`) — **a confirmar** em fonte oficial (não achei; não usar Canary como regra).

### Protocolo
**S→C 0x5D IMBUEMENTDURATIONS** (fn 1406763f0; conferido no `.c`, o "revisar" do índice é só o `while(true)` que na
verdade conta até o primeiro byte):
```
u8  nItens
repetir nItens:
  u8  slot do inventário          (+0x30)
  item: u16 id + dados do item (leitor genérico, vtable +0x78)
  u8  nSlots
  repetir nSlots:
    bool temImbuement             (+0x24)
    se temImbuement:
      string16 nome               (+0x18)
      u16  iconId                 (+0x20)
      u32  tempo restante         (+0x28)   ASSUMED(15.40): segundos (o modelo guarda RemainingTimeMs)
      bool                        (+0x25)   ASSUMED(15.40): "tempo correndo" (1) / pausado (0)
```
- OTClient: `ProtocolGame::parseImbuementDurations` `src/client/protocolgameparse.cpp:4704-4741` — **layout igual**
  (bool final lido como `state`). Lua recebe `{slot, totalSlots, item, slots}` (`luavaluecasts_client.cpp:337-362`).
- Canary: `ProtocolGame::sendInventoryImbuements` `protocolgame.cpp:10994-11050` — **layout igual**; nome =
  `"<nível base> <nome>"`; duração em segundos; bool 0 se agressivo e (PZ ou sem combate), ou não agressivo fora do
  corpo; manda **todos** os itens do inventário (inclusive com 0 slots: colar, anel, munição) —
  `game.cpp:11828-11857`. Reenvio só em eventos (equipar, imbuir, expirar, PZ) com limite de 1 s
  (`player.cpp:3400-3441`, `imbuements.cpp:600/611`), **não a cada segundo**.

**C→S 0x60 TRACKIMBUEMENTS**: `u8 opcode` + `bool aberto` (fn 1406852c0).
- OTClient: `sendImbuementDurations` `protocolgamesend.cpp:1769-1774` — igual. Canary: `parseInventoryImbuements`
  `protocolgame.cpp:10983-10992` — igual (case 0x60 em `:1790`).

### Estado atual no OTClient
- `modules/game_imbuementtracker/imbuementtracker.lua` (303), `.otui` (87), `.otmod` (depende de `game_imbuing`).
- Funciona: botão no painel, abrir/fechar envia 0x60, menu com 4 checkboxes salvo em `g_settings`, filtros por faixa,
  ordem fixa (cabeça, armadura, mãos, pés, backpack), ícones oficiais recortados, slots vazios.
- Defeitos e diferenças:
  1. **Bug de slots com buraco**: `push_luavalue` grava os slots com `rawSeti(id + 1)` só para slots imbuídos
     (`luavaluecasts_client.cpp:359`); se o slot 0 está vazio e o 1 ocupado, `ipairs(item['slots'])`
     (`imbuementtracker.lua:233`) não vê nada e `#item['slots']` (`:271`) dá 0 → o imbuement some e o item pode ser
     escondido pelo filtro. Corrigir no Lua com `pairs` ou no C++ (lista contínua com `id`).
  2. **Tempo parado**: o cliente não conta o tempo localmente e o Canary só reenvia em eventos, então o número fica
     velho entre envios. O oficial guarda `RemainingTimeMs` e o bool de "correndo" — `ASSUMED(15.40)` que conta sozinho;
     o OTClient ignora `state` (lido, nunca usado no Lua).
  3. Cores do tempo `#ff0000/#ffff00/#c0c0c0` (`:188-197`) ≠ `#D33C3C/#F8DB38/#BFBFBF`; sem contorno; sem fonte
     apertada; formato próprio (`%2.fs`, `%2.fm`, `%2.fh%02.f`, `%02.fh`) — `ASSUMED(15.40)` o formato oficial (não achado).
  4. Tooltip usa outro formato (`formatRemaining` "13h 15min", `:204-214`, `tr('Time remaining') .. ': '`); oficial
     repete o texto da célula após "Time remaining:". Slot vazio sem tooltip "Empty slot".
  5. Slot vazio desenhado com `slot_inactive` (fora do rcc, `.otui:30-34`); oficial: `1pixel-up-frame.png` sem ícone.
     Slots além de `slotCount` não reservam espaço (oficial: 3 células sempre, invisíveis).
  6. Textos do menu fixos com "1h"/"3h" (`:48-53`) e sem as chaves oficiais (`%1`/`%2`).
  7. **Abertura restaurada**: `onGameStart` envia `imbuementDurations(button:isOn())` **antes** de
     `imbuementTracker:setupOnStart()` (`:292-297`); se o layout salvo reabre a janela, `onMiniWindowOpen` só liga o
     botão e não envia 0x60 → janela vazia até reabrir. Provável; testar em jogo.
  8. Medidas: `setContentMinimumHeight(80)` (`:79`), sem máximo; oficial 41/232/200. Padding esquerdo 8+3, oficial 7.
  9. Item: tooltip com o nome do item (`:228`) e item virtual — sem clique (oficial: `onObjectClicked` com botão e
     modificador, `ASSUMED(15.40)` Look/menu do item).
  10. `setFilter` reenvia 0x60 para refazer a lista (`:45`) — funciona, mas basta refiltrar o último pacote guardado.

### Componentes
- Servem: `TibiaSidebarWidget`, `TibiaIconButton`, `TibiaScrollView`, `TibiaFrame1PixelDown` (célula com imbuement),
  `TibiaMenuOptionCheckBox`/`TibiaContextMenuCheckEntry` (menu), `Item` com tier (`10-items.otui`, containerslot).
- Falta: **`TibiaFrame1PixelUp`** (moldura 1px up, `1pixel-up-frame.png`, para o slot vazio) se ainda não existir em
  `frame.otui`; **`TibiaImbuementInfoCell`** (34x34: moldura up/down, ícone por id, texto de tempo com contorno e cor
  por estado, tooltip) — reaproveitável na janela de Imbuing e no Inventory/Cyclopedia; token de cores
  `$text-remaining-almost-gone/used/almost-new` em `0-tokens.otui`.
- Texto com contorno: conferir se `UILabel` tem `text-outline`; senão é ajuste C++ pequeno (ver abaixo).

### Ajustes necessários
- **Lua/OTUI**: corrigir o buraco de slots (`pairs`); contagem local do tempo com `state` (timer de 1 s só nos que
  correm); cores/tooltip/"Empty slot" oficiais; célula vazia com 1pixel-up; 3 células fixas; menu com chaves oficiais
  e `%1h/%2h`; medidas 41/232/200 e margens 7/4/6; enviar 0x60 também em `onMiniWindowOpen` (e `false` no close).
- **C++**: opcional — lista de slots contínua em `push_luavalue` (`luavaluecasts_client.cpp:337`); contorno de texto
  em label se não houver; nada no layout do pacote.
- **Canary**: o layout bate. Revisar (a) mandar só itens com `getImbuementSlot() > 0` — `ASSUMED(15.40)` o oficial
  não manda itens sem slot; (b) regra de pausa de imbuement agressivo fora de combate, confirmar em fonte oficial.

### Etapas sugeridas e dúvidas
1. Bug dos slots + envio ao reabrir (Lua, rápido). 2. Contagem local do tempo + cores/tooltip oficiais.
3. Componente da célula + medidas + menu com textos oficiais. 4. Suíte offline com 0x5D simulado (slot 0 vazio e
slot 1 ocupado, pausado/correndo, <1h, 1–3h, >3h, item sem slot). 5. Teste em jogo com Canary.
Limites 1 h/3 h conferidos (1404021f0). Dúvidas `ASSUMED(15.40)`: unidade do u32 (segundos), sentido do bool final, formato do texto do tempo,
se o oficial filtra itens sem slot, ação do clique no item.
