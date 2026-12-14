---
tipo: analise
status: em-andamento
area: mini-janelas
versao: "15.40"
---

# Mini janelas: VIP List e Quest Tracker (análise, 15.40)

Só análise; nada do projeto nem do servidor foi editado. Nada foi testado em jogo: tudo vem da leitura de QML, .qm, client.exe
(strings), pacotes extraídos/decompilados, código do OTClient e do Canary.

---

## VIP List (modules/game_viplist)

### Fontes
| fonte | versão | o que deu |
|---|---|---|
| `recursos-exe-1540/qml/vipwidget.qml` (173 linhas) | 15.40 | estrutura, seções de grupo, cores por estado, tooltip, cliques |
| `recursos-exe-1540/qml/EditVipDialog.qml` | 15.40 | janela Edit VIP (ícones, descrição, notificar, grupos) |
| `recursos-exe-1540/TibiaStyle.qml` | 15.40 | cores `Vip*` (l.50-56), `vipListBottomMargin` 5 (l.342), `numberOfVipIcons` 11, `maxDescriptionLength` 128 (l.347-348) |
| `client.en.qm` (`ghidra-scripts/qm_textos.py`) | 15.40 | todos os textos (lista abaixo) |
| strings do `client.exe` | 15.40 | enum de ações do menu (`OPEN_ADD_VIP_DIALOG`… `HIDE_VIPS_GROUPS`), enum `BUDDY_STATUS_*` (6 estados), classes `TVipWidgetController`, `TVipWidgetDataModelSortFilterProxy` |
| `pacotes 1540/.../amigos_vip/0xD2,0xD3,0xD4,0xDC,0xDD,0xDE,0xDF` + `decompilado/funcoes/1406858a0.c`, `140685a00.c` | 15.40 | layout byte a byte; 0xDE "revisar" resolvido abaixo |
| tibia.com premium features / manual; tibia.fandom.com/wiki/VIP | página atual (dez/2026) | limites: 20 VIPs free / 100 premium; 3 grupos padrão + 5 criados (premium) |

### Como é no oficial
**Estrutura (vipwidget.qml)**
- `TibiaSidebarWidget`, `caption` = `vip_caption` "VIP", ícone `/images/skin/classic/icon-vip-widget.png`, `initialContentHeight: 200`.
- Botão próprio no cabeçalho: só um `TibiaIconButton` de menu (`button-contextmenu-12x12-idle/pressed.png`), tooltip
  `vip_configure_tooltip`; o clique abre o mesmo menu do clique direito no fundo (`onWidgetClicked(Qt.RightButton)`).
  Sem cadeado, sem nova janela, sem filtro.
- `TibiaScrollView` > `ListView`: margens 2 (`marginNarrow`) nos 4 lados, `spacing: 3` entre linhas, rodapé de 5 px
  (`vipListBottomMargin`), `pixelAligned`, sem flick.
- Linha: `RowLayout spacing 4` = imagem do ícone (`image://vip-icons/<id>`, sem suavizar) + `TibiaText` com elide à direita.
- Seções (só quando `showGroups`): `section.property = "groupName"`; cabeçalho = espaço 2 px, `TibiaText` estilo
  `VipGroup` (#F7F7F7) com o nome (vazio = `vip_ungrouped_group_name` "No Group"), `TibiaHorizontalSeparator`, espaço 2 px;
  `spacing 2` no ColumnLayout. Clique direito no cabeçalho → `onVipOrGroupClicked("", section, …)`.
- Altura mínima de conteúdo: padrão do TibiaSidebarWidget (não redefine `minContentHeight`).

**Cores por estado** (`styleType` do nome; comentário cita `enum class EVipState`):
| estado | estilo | cor | texto do tooltip |
|---|---|---|---|
| 0 | VipOffline | #F86060 | `vip_offline` "Offline" |
| 1 | VipOnline | #60F860 | `vip_online` "Online" |
| 2 | VipPending | orange1 #FF9854 | `vip_pending` "Pending" |
| 3 | VipExerciseWeaponTraining | purple3 #9966CC | `vip_exerciseweapon_training` "Exercise Dummy Training" |
| 4 | VipOnline | #60F860 | "Online" |
| 5 | VipOffline | #F86060 | "Offline" |
| `vipHighlighted` | VipHighlight | #F7F7F7 | — |
Enum do exe (ordem alfabética nas strings): `BUDDY_STATUS_EXERCISEWEAPONTRAINING, INITIAL_LOGIN, LOGOUT, OFFLINE, ONLINE, PENDING`.
Conferido no `vipwidget.qml`: 4 usa o estilo "VipOnline" (vip_online) e 5 o "VipOffline" (vip_offline). O cliente trata 4 como online e 5 como offline.

**Tooltip da linha**: `vip_entry_tooltip` = "Name: %1\nStatus: %2". O QML não mostra grupo nem descrição no tooltip.

**Cliques**: direito na linha → `onVipOrGroupClicked(vipName, "", …)`; duplo clique esquerdo → `onVipDoubleClicked(vipName)`
(conversa privada, ASSUMED: ação dentro do C++); direito no fundo → `onWidgetClicked`.

**Menu de contexto** (montado em C++; itens = chaves do .qm e enum do exe). A **ordem exata não está no QML**; a ordem do
enum no exe é: abrir Add VIP, adicionar, remover, abrir Edit VIP, …, abrir Add group, adicionar grupo, remover grupo, abrir
Edit group, …, Sort by name/type/status, Hide/Show offline, Show/Hide groups. Itens e textos:
- `context_edit_vip` "Edit %1", `context_remove_vip` "Remove %1", `context_message_to` "Message to %1"
- `context_add_vip` "Add new VIP", `context_add_vip_group` "Add new group"
- `context_edit_vip_group` "Edit group %1", `context_remove_vip_group` "Remove group %1"
- `context_sort_vip_by_name` "Sort by name", `context_sort_vip_by_icon` "Sort by type", `context_sort_vip_by_status` "Sort by status"
- `context_hide_offline_vips`/`context_show_offline_vips` "Hide/Show offline VIPs", `context_hide_vip_groups`/`context_show_vip_groups` "Hide/Show groups"
- Existem também `context_add_vip_to_exiva_whitelist` "Add %1 to Exiva whitelist" / `context_remove_vip_from_exiva_whitelist` —
  provável no menu do VIP (ASSUMED(15.40); o OTClient não tem).
- Comuns de nome: `context_invite_to_channel` "Invite to private chat", `context_report_name` "Report Name", `context_copy_name` "Copy Name".

**Diálogos**
- Add VIP: `add_new_vip_caption` "Add to VIP list", `add_new_vip_text` "Please enter a character name:".
- Add grupo: `add_new_vip_group_caption` "Add VIP group (User-Created groups left: %1)", `add_new_vip_group_text` "Please enter a group name:".
- Edit grupo: `edit_vip_group_caption` "Edit VIP group", `edit_vip_group_text` "Please enter a group name:".
- Edit VIP (EditVipDialog.qml, `TibiaDialog` largura 285): nome + separador; `edit_vip_select_type` "Select a type:" + 11
  `TibiaIconSelectionButton` (ButtonGroup, ícones 0..10, spacing 5); `edit_vip_description` "Enter a short description:" +
  `TibiaTextArea` altura 50, texto puro, máx. 128; `TibiaMenuOptionCheckBox` `edit_vip_notify_on_login` "Notify on login";
  separador; `edit_vip_groups_caption` "Member of the following groups:" + lista de `TibiaCheckBox` (spacing 2, largura −7);
  separador; botões `ok`/`cancel` à direita (spacing 10). Enter = OK.
- Lens help: `vip_widget_lenshelp` (4 parágrafos). Botão da barra: `buttonbar_vipwidget_open/close_tooltip`.
- Notificação: `speech_volume_vip_has_logged_in` "%1 has logged in."; som `optionsmenu_sound_vip_enabled`.

**Imagens**
| caminho no rcc | existe | no OTClient |
|---|---|---|
| `images/skin/classic/icon-vip-widget.png` 12x12 | sim | sim, idêntica: `data/images/topbuttons/viplist.png` |
| `images/skin/classic/button-contextmenu-12x12-idle/pressed.png` | sim | sim, idênticas: `data/images/ui/miniwindow/` |
| `images/creatures/vip-icons.png` 132x12 (11 ícones 12x12) | sim | `data/images/game/viplist/icons.png`: bytes diferentes, **pixels idênticos** (comparado com PIL) |
| `images/button-viplist-up/down.png` | sim | não conferido (botão antigo da barra) |

### Regras do jogo
- 20 VIPs (free) / 100 (premium); ex-premium acima do limite não perde ninguém, só não adiciona (tibia.com premium features e manual; fandom VIP, página atual).
- 3 grupos padrão (Friends, Enemies, Trading Partners, não editáveis) + até 5 criados por premium (`premium_more_vip_groups`).
- Descrição até 128 caracteres; 11 tipos de ícone (TibiaStyle 15.40).

### Protocolo
| pacote | oficial 15.40 | OTClient | Canary |
|---|---|---|---|
| S→C 0xD2 BUDDYDATA | u32 id, str nome, str descrição, u32 ícone, bool notificar, u8 estado, u8 n, u8[n] grupos | `protocolgameparse.cpp:2937-2959` igual | `protocolgame.cpp:9628-9659` igual (ícone limitado a 10 = ok) |
| S→C 0xD3 BUDDYSTATUSCHANGE | u32 id, u8 estado | `:2961-2967` igual | `:9606-9626` igual; só manda 0..3 (nunca 4/5) |
| S→C 0xD4 BUDDYGROUPDATA | u8 n, {u8 id, str nome, bool editável}×n, u8 grupos que ainda pode criar | `:2969-2982` igual (nome da função "parseVipLogout" é herança) | `:9661-9679` igual |
| C→S 0xDC ADDBUDDY | str nome | `protocolgamesend.cpp:862` igual | `:2932` igual |
| C→S 0xDD REMOVEBUDDY | u32 id | `:870` igual | `:2937` igual |
| C→S 0xDE EDITBUDDY ("revisar") | u32 id, str descrição, u32 ícone, bool notificar, **u8 n, u8[n] grupos**. O "laço sem contador" do extrator é o laço limitado pelo tamanho do campo repetido +0x1c, que é gravado antes como u8 (decompilado `1406858a0.c`). Revisão resolvida. | `:878-891` igual | `:2942-2952` igual |
| C→S 0xDF BUDDYGROUP | u8 ação: 1 = str nome (criar); 2 = u8 id + str nome (renomear); 3 = u8 id (remover) (`140685a00.c` grava a constante 1/2/3) | `:893-919` igual | `:2954-2978` igual |
| 0x81 FRIENDSYSTEMACTION / 0x74 FRIENDSYSTEMDATA | sistema de Amigos (Friends*Page.qml), **não usado pela janela VIP** | — | — |

### Estado atual no OTClient
- `viplist.lua` (859 l.), `viplist.otui`, `addvip.otui`, `editvip.otui`. Bem completo: grupos, ordenação com
  critério recente primeiro, ocultar offline, menus, diálogos, ícones, descrição máx. 128 (`editvip.otui:75`), notificar.
- Diferenças vistas:
  1. **Cores** (`viplist.lua:7-15`): Pending `#f8a830` (oficial #FF9854), Training `#b070f8` (oficial #9966CC), destaque
     `#f8f8f8` (oficial #F7F7F7); cabeçalho de grupo `#f8f8f8` (`viplist.otui:27`, oficial #F7F7F7). Os tokens certos já
     existem em `0-tokens.otui:53-59` (`$text-vip-*`) e não são usados.
  2. **Estados 4 e 5** não existem em `VipState` (`modules/gamelib/const.lua:355`) nem em `src/client/const.h:743`
     (C++ não tem nem Training). Com 4/5, o nome sairia na cor de offline e o "Status" ficaria errado.
  3. **Tooltip** com grupo e descrição a mais (`viplist.lua:155-171`); oficial só "Name/Status".
  4. Linhas: `VipListLabel` altura 16 e `text-offset 17` (ícone e texto com 5 px); oficial spacing 4 e 3 px entre linhas;
     margens do conteúdo `padding-left 3`, oficial 2 nos 4 lados + rodapé 5.
  5. Menu sem itens de Exiva whitelist (ASSUMED que existem) e com ordem própria; "Message to" só se online
     (oficial: não conferido).
  6. Aviso de login como `displayFailureMessage` (vermelho); o oficial usa a mensagem `speech_volume_vip_has_logged_in` +
     som "VIP login/logout" (canal/cor não conferidos).
  7. Ordem dos grupos: alfabética no OTClient; oficial, `TVipWidgetDataModelSortFilterProxy` (não conferido).
  8. Diálogo de grupo: título "Add VIP Group" sem "(User-Created groups left: %1)".
- Moldura/cabeçalho: herda MiniWindow (= `TibiaSidebarWidget`), esconde filtro/nova janela/cadeado; ok.

### Componentes
- Servem: `TibiaSidebarWidget`, `TibiaIconSelectionButton`/`TibiaVipIconSelectionButton` (`iconselectionbutton.otui:28`),
  `TibiaCheckBox`, `TibiaMenuOptionCheckBox`, `TibiaTextArea`/textfield, `TibiaDialog`, separador, tokens `$text-vip-*`.
- Ajuste: `VipListLabel`/`VipGroupHeader` deveriam usar os tokens e `TibiaText` com `styleType` VipOnline/…; diálogos
  `VipDialogWindow` deveriam migrar para `TibiaDialog` (dialog.otui) se ainda não seguem.
- Componente novo: não é necessário.

### Ajustes necessários
- **Lua/OTUI**: cores via tokens (viplist.lua:7-15, viplist.otui:27); estados 4/5 em `VipState` com mapeamento 4→online,
  5→offline; tooltip só Name/Status; spacing 3/4 e margens 2+5; título do diálogo de grupo com "%1" restante; itens de Exiva
  whitelist se confirmados.
- **C++**: opcional, `Otc::VipState` em `const.h:743` com Training/4/5 (só documentação; o valor passa como u8).
- **Canary**: nada obrigatório; não envia 4/5 (o oficial provavelmente usa no login/logout). Grupos/limites ok.

### Etapas sugeridas e dúvidas
1. Trocar cores para os tokens e ajustar medidas da linha. 2. Estados 4/5. 3. Tooltip. 4. Texto do diálogo de grupo.
5. Confirmar ordem do menu e itens Exiva (decompilar o handler de `TVipWidgetController::onVipOrGroupClicked`).
- ASSUMED(15.40): ordem do menu; itens Exiva; ação do duplo clique. (4/5 conferidos: online/offline.)

---

## Quest Tracker (modules/game_questlog, parte do tracker)

### Fontes
| fonte | versão | o que deu |
|---|---|---|
| `recursos-exe-1540/qml/questtrackerwidget.qml` (199 l.) | 15.40 | estrutura, linha, destaque, pin, cliques |
| `QuestlogDialog.qml` l.455-529 | 15.40 | checkbox "Show in quest tracker", aviso de limite, botão "Quest Tracker" |
| `ButtonBarPanel.qml` l.288-312 | 15.40 | botão da barra `icon-questtracker.png` |
| `TibiaStyle.qml` | 15.40 | `widgetControllButtonSize` 12, `widgetWithScrollBarMinContentHeight` = 38, `WhiteCaption`/`TrackedQuestHighlight` #F7F7F7, `Dialog` #C0C0C0 |
| `client.en.qm` | 15.40 | textos (abaixo) |
| strings do exe | 15.40 | `CHANGE_QUESTTRACKER_OPTIONS`, `TGameActionChangeQuesttrackerOptions`, `TQuestTrackerWidgetController` |
| pacotes 0xD0 (C→S e S→C, "revisar"), 0xF0, 0xF1 + `decompilado/funcoes/140686c50.c`, `14066d910.c` | 15.40 | layout resolvido |
| tibia.com news (id 4160) e premium features; tibiawiki.com.br/wiki/Quest_Tracker | notícia de lançamento + página atual | 5 missões free / 20 premium |

### Como é no oficial
**Estrutura**
- `TibiaSidebarWidget`, caption `quest_tracker_caption` "Quest Tracker", ícone `/images/skin/classic/icon-questtracker-widget.png`,
  `initialContentHeight: 75`, `minContentHeight` 38.
- Botões próprios (12x12): `TibiaButton` cor `verydarkgrey` com `/images/skin/classic/icon-additionalwidget.png` (8x8),
  tooltip `quest_tracker_track_new` "Add Quest" → abre o Quest Log; `TibiaIconButton` de menu (contextmenu 12x12), tooltip
  `quest_tracker_options_tooltip` "Click here to configure the Quest Tracker." Sem cadeado.
- `TibiaScrollView` > `Flickable` > `ListView` com margens 2 (esq./dir./topo), conteúdo + 2×2.
- Linha (delegate `MouseArea`, hover):
  - a partir da 2ª linha, `Item` de 10 px com `TibiaHorizontalSeparator` centralizado;
  - `RowLayout spacing 2`: nome da quest line (`WhiteCaption` #F7F7F7, fill width) + botão pin 12x12
    (`/images/icon-pin.png`, checkable, opacidade 1 com hover ou fixado, 0 caso contrário) → `onPinnedChanged(id, !checked)`;
  - `RowLayout spacing 2`: `icon-yes.png` (só se `questLinePartCompleted`, tooltip `quest_log_completed` "Completed") + nome
    da missão (`Dialog` #C0C0C0);
  - descrição (`Dialog`, quebra de linha, `topMargin 5`);
  - tooltip da linha = `model.tooltip`.
  - **Destaque**: se `lastUpdateTimestamp` < 5000 ms, missão e descrição ficam `WhiteCaption` até completar 5 s.
- Cliques: direito → `onShowContextMenuForQuestFlag(questFlagID)`; duplo clique → `onShowQuestInQuestLog(questFlagID)`.
- Lens help: `quest_tracker_widget_lenshelp_caption` / `quest_tracker_widget_lenshelp`.

**Menus** (C++; textos do .qm; ordem não está no QML, ASSUMED):
- linha: `quest_tracker_remove_tracked` "Remove", `quest_tracker_show_in_questlog` "Show in Quest Log";
- configuração: `quest_tracker_remove_completed` "Remove completed quests", `quest_tracker_remove_all` "Remove all quests",
  `quest_tracker_auto_add` "Automatically track new quests", `quest_tracker_auto_remove` "Automatically untrack completed quests".

**Ligação no Quest Log**: `TibiaCheckBox` `quest_tracker_show_in_quest_tracker` "Show in quest tracker", habilitado se
`canTrackAdditionalQuestFlags || checked`; quando desabilitado mostra `TibiaGuiHelp` `iteminfo_maximum_number_of_tracked_items`
("You are tracking the maximum number of items. …"); botão `quest_log_open_quest_tracker` "Quest Tracker" (largura
`buttonWidthWide`).
- Barra de botões: `icon-questtracker.png`, tooltips `buttonbar_questtracker_open/close_tooltip`, lens `buttonbar_lenshelp_questtracker`.
- Premium: `premium_track_more_quests` "Track up to 20 quests".

**Imagens**
| caminho no rcc | existe | no OTClient |
|---|---|---|
| `images/skin/classic/icon-questtracker-widget.png` 12x12 | sim | idêntica: `data/images/topbuttons/icon-questtracker-widget.png` |
| `images/skin/classic/icon-additionalwidget.png` 8x8 | sim | **não existe** |
| `images/skin/classic/icon-questtracker.png` 13x14 (barra) | sim | **não existe** (usa `/images/options/button_questlog_tracker`) |
| `images/icon-pin.png` 5x8 | sim | idêntica: `modules/game_questlog/images/icon-pin.png`, `data/images/game/entergame/icon-pin.png` |
| `images/icon-yes.png` 12x9 | sim | idêntica: `data/images/icons/icon-yes.png` |
| contextmenu 12x12 | sim | idênticas (`data/images/ui/miniwindow/`) |

### Regras do jogo
- Free 5 / premium 20 missões rastreadas ao mesmo tempo (tibia.com news 4160 e premium features; TibiaWiki BR). O revamp de
  2024 do Quest Log não mudou o limite pelo que se achou (provável, a confirmar na 15.40).
- Opções do servidor: rastrear novas quests automaticamente; deixar de rastrear as completadas.

### Protocolo
**C→S 0xD0 TRACKQUESTFLAGS** ("revisar", resolvido em `140686c50.c`): u8 n, u16[n] id da missão (questFlag), bool
autoTrack, bool autoUntrack. **Fim. Nada depois.**
- OTClient `protocolgamesend.cpp:784-800` grava **um u8 `extra` a mais** depois dos dois bools (o Lua manda
  `math.random(0,0xff)`, `game_questlog.lua:253`; padrão 0x2A em `game.h:490`). Veio do upstream #1711 (git log).
- Canary `data/modules/scripts/questtrack/questtrack.lua` exige exatamente `n*2+2` bytes e **descarta o pacote** se sobrar
  byte ("unexpected trailing bytes"). O padding XTEA já é removido (`protocol.cpp:197-204`). Logo **todo 0xD0 do OTClient é
  ignorado pelo servidor**: rastrear/remover/opções não chegam ao Canary. Defeito principal.

**S→C 0xD0 TRACK_QUESTFLAGS** ("revisar", resolvido em `14066d910.c`): bool lista completa; se verdadeiro: u8 (+0x2c) +
u8 n (se n = 0, fim); se falso, n = 1. Depois n × {u16 (+0x30), u16 (+0x34), str, str, str}. **A ordem dos campos é a mesma nos
dois modos.**
- Canary (`quests.lua:1204-1240`): lista completa = `0x01, u8 restantes, u8 n, {missionId, questId, …}`; atualização =
  `0x00, questId, missionId, …` → **os dois u16 trocam de ordem entre os modos**; no oficial não trocam. Um dos dois está
  errado; não se sabe qual dos campos +0x30/+0x34 é quest e qual é missão (ASSUMED(15.40); confirmar no handler que consome a
  mensagem). O OTClient (`protocolgameparse.cpp:2888-2918`) copia a mesma troca, então os dois se entendem hoje.
- O u8 +0x2c: Canary manda "restantes" (`getAllowedTrackedQuestCount() - #tracked`, 5/20). Pode ser "restantes" ou "máximo"
  (ASSUMED(15.40)); o QML usa `canTrackAdditionalQuestFlags`. O OTClient recebe (`remainingQuests`) e **não usa**.
- Strings: nome da quest line, nome da missão, descrição (o QML tem `questLinePartCompleted` sem campo no pacote: vem de
  outro lugar, ASSUMED).

**C→S 0xF0 GETQUESTLOG**: só opcode. OTClient `protocolgamesend.cpp:975` ok; Canary `protocolgame.cpp:2151` ok.
**S→C 0xF0 QUESTLOG**: u16 n, {u16 id, str nome, bool completa}. OTClient `:3163-3176` ok; Canary `quests.lua:1158-1176` ok.
**C→S 0xF1 GETQUESTLINE**: u16 questId. OTClient `:982` ok; Canary `:4633` ok.
**S→C 0xF1 QUESTLINE**: u16 questId, u8 n, {u16 missionId, str nome, str descrição}. OTClient `:3178-3193` ok; Canary `quests.lua:1179-1197` ok.

### Estado atual no OTClient
- Tudo em `game_questlog.lua` (1395 l.) + `styles/game_questlog.otui` (`QuestLogTracker` l.79; a linha era `QuestTrackerLabel`, hoje é o componente `TibiaQuestTrackerRow`).
- Funciona: lista de missões vinda do servidor, cache local `/settings/questtracking.json`, menu do cabeçalho com
  "Remove all quests", "Remove completed quests", separador, 2 checkboxes de auto; menu da linha "remove"; clique esquerdo na
  descrição abre o Quest Log na missão.
- Diferenças e defeitos:
  1. **Byte extra no 0xD0** → Canary descarta (acima).
  2. **Limite não aplicado**: `remainingQuests` ignorado (`:885`); o checkbox do Quest Log não desabilita nem mostra o aviso
     `iteminfo_maximum_number_of_tracked_items`.
  3. Linha: tudo `Verdana Bold-11px #f4f4f4` (`game_questlog.otui:125-150`); oficial quest = #F7F7F7, missão e descrição =
     #C0C0C0, destaque branco por 5 s após atualizar (falta), separador só entre linhas (OTClient põe após cada linha).
  4. Completa detectada procurando "(completed)" no texto (`:270-300`) e nome cortado em 24 caracteres; oficial usa
     `questLinePartCompleted` e elide pela largura.
  5. **Sem botão pin** na linha (o pin existe só na lista do Quest Log) e sem tooltip da linha.
  6. Menu da linha: só `tr('remove')` minúsculo (`:1154`); oficial "Remove" + "Show in Quest Log". Duplo clique não usado
     (oficial: duplo clique abre no Quest Log; OTClient abre com clique simples).
  7. Cabeçalho: mostra cadeado e usa `newWindowButton` (sprite `miniwindow_buttons`) como "abrir Quest Log"; oficial: botão
     "Add Quest" com `icon-additionalwidget.png` (sem imagem no projeto) + menu, sem cadeado.
  8. Altura mínima 80 (`:819`); oficial conteúdo inicial 75, mínimo 38.
  9. Textos fixos em inglês sem `tr()` ("Quest Tracker", itens do menu) e botão da barra "Open QuestLog Tracker" com imagem
     não oficial; oficial "Open quest tracker window"/"Close quest tracker window" e `icon-questtracker.png`.
  10. Resto de teste em `onQuestLog`: `if _ == 2 and true then questCompleted = false end` (força a 2ª quest como não completa).

### Componentes
- Servem: `TibiaSidebarWidget` (MiniWindow), `TibiaText`/`TibiaTextWhiteCaption` (`text.otui:49`), separador, `TibiaIconButton`,
  `TibiaButton`, `TibiaCheckBox`, `TibiaGuiHelp` (`guihelp.otui`), menu de contexto (`contextmenu.otui`,
  `menuoptioncheckbox.otui`), token `$text-tracked-quest-highlight`.
- Novo sugerido: `TibiaQuestTrackerRow` (quest + pin com opacidade por hover + ícone de completa + missão + descrição +
  separador condicional + destaque temporizado), e um botão de cabeçalho reutilizável `TibiaSidebarAddButton`
  (12x12 verydarkgrey + `icon-additionalwidget.png`), que também serve a outras janelas com "+" no cabeçalho.

### Ajustes necessários
- **C++**: remover o byte `extra` de `ProtocolGame::sendRequestTrackerQuestLog` (`protocolgamesend.cpp:797`), `game.h:490`,
  `game.cpp:2349`, binding `luafunctions.cpp:461` e chamada Lua `game_questlog.lua:253-270`. Depois de confirmar +0x30/+0x34,
  ler os dois u16 na mesma ordem nos dois modos (`protocolgameparse.cpp:2896-2910`).
- **Lua/OTUI**: limite (`remainingQuests` → habilitar/desabilitar checkbox + GuiHelp); estilo da linha (cores, destaque 5 s,
  separador só entre linhas, pin, tooltip); menus com textos oficiais via `tr()` ("Remove", "Show in Quest Log"); duplo clique;
  cabeçalho sem cadeado com botão "Add Quest"; altura inicial 75/mín. 38; apagar o resto de teste em `onQuestLog`.
- **Imagens**: copiar do rcc `icon-additionalwidget.png` e `icon-questtracker.png`.
- **Canary**: deixar a ordem dos u16 igual em `sendTrackedQuests` e `sendUpdateTrackedQuest` (`quests.lua:1215-1216` x
  `1234-1235`), depois de confirmar o oficial; conferir se +0x2c é "restantes" ou "máximo". Nada mais é obrigatório:
  0xF0/0xF1 e o recebimento de 0xD0 batem com o oficial.

### Etapas sugeridas e dúvidas
1. Tirar o byte extra do 0xD0 (resolve o tracker que hoje não chega ao servidor). Testar em jogo: rastrear, desmarcar e
   ligar as opções, conferindo o log `[QuestTracker]` do Canary.
2. Confirmar no decompilado qual u16 (+0x30/+0x34) é quest e qual é missão, e o significado do u8 +0x2c; corrigir OTClient e Canary juntos.
3. Aplicar o limite e o aviso. 4. Linha e cabeçalho conforme o QML (componente novo). 5. Menus e textos. 6. Imagens oficiais.
- ASSUMED(15.40): campos +0x30/+0x34; u8 +0x2c; origem de `questLinePartCompleted`; ordem dos menus.
