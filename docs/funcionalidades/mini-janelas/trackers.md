---
tipo: analise
status: em-andamento
area: mini-janelas
versao: "15.40"
---

# Rastreadores da barra lateral: Kill Tracker, Boss Cooldowns (BossTracking), Bestiary/Bosstiary Tracker

Só análise; nada do projeto nem do servidor foi editado. Testado: nada em jogo. A análise é por leitura do QML, do .qm,
do decompilado e do código; um trecho do client.exe foi conferido byte a byte (abaixo).

## Correção importante do pedido (achado principal)

No cliente 15.40 os nomes enganam:

| QML | Título oficial (.qm) | O que é | Dados |
|---|---|---|---|
| `KillTrackerWidget.qml` | **Kill Tracker** (`kill_tracker_widget_caption`) | Presas (Prey) + Bounty Task + Weekly Tasks. **Não mostra o loot do último abate** | pacotes de Prey e do Task Board (não o 0xD1) |
| `BossTrackingWidget.qml` | **Boss Cooldowns** (`bosstracker_caption`) | Tempo de espera (cooldown) de cada boss já morto | S→C **0xBD BOSSTRACKING** |
| `CreatureTrackerWidget.qml` | **Bestiary Tracker** *ou* **Bosstiary Tracker** (`widgetMode`) | Abates que faltam para liberar a criatura/o boss | S→C **0xB9** (byte de tipo 0/1), C→S **0x2A** |

- O **0xD1 KILLTRACKING** (nome + visual + itens do corpo) **não alimenta o Kill Tracker**. Quem usa esse tipo de
  dado no QML é o **Loot Tracker** (`LootTrackingWidget.qml`: "Dropped From", visual do monstro, `loottracker_monster_loot`
  "%1 (%2)") e o Hunting Analyser. O OTClient já faz isso (`modules/game_analyser/analyser.lua:454-457`:
  `HuntingAnalyser:addMonsterKilled` + `DropTrackerAnalyser:checkMonsterKilled`). Ligação do 0xD1 ao Loot Tracker =
  dedução pelo QML: `ASSUMED(15.40)`.
- **Não existe "Boss Tracker" de progresso separado**: o progresso de boss é o `CreatureTrackerWidget` em modo
  Bosstiary. O `BossTrackingWidget` mostra só os cooldowns.
- **Bosstiary Tracker e Bestiary Tracker são o mesmo QML** (`CreatureTrackerWidget`); só mudam o título, o ícone, a dica
  do botão "+" e a imagem do cooldown (que só aparece no modo boss).

Módulos do OTClient hoje:
- Kill Tracker: `modules/game_taskboard/trackers/miniwindows_tracker.lua` + `trackers/styles/kill_tracker.otui`.
- Boss Cooldowns: `modules/game_analyser/classes/BossCooldown.lua` + `styles/boss.otui` (janela filha do analisador).
- Bestiary e Bosstiary Tracker: `modules/game_cyclopedia/game_cyclopedia.lua:120-265` (duas instâncias de
  `BestiaryTracker`), `tab/bestiary/bestiary.lua:1138-1488`, `cyclopedia_widgets.otui:522-641`.

Constantes do TibiaStyle (`recursos-exe-1540/qml/TibiaStyle.qml`) usadas abaixo: marginNarrow 2, marginRelated 5,
marginUnrelated 10, scrollBarWidth 12, widgetControllButtonSize 12, battleListMonsterSize 18,
progressBarSlimHeight 5, progressBarSmallHeight 14, progressBarLargeHeight 20, maxCharacterNameLength 29,
preyProgressBarColor = orange2 `#C28400`, preyHuntingTaskFinishedProgressBarColor = green1 `#44AD25`,
preyHuntingTaskExpiredProgressBarColor = red2 `#D33C3C`.

---

## 1. Kill Tracker (game_taskboard)

### Fontes
| fonte | versão | o que deu |
|---|---|---|
| `qml/KillTrackerWidget.qml` (486 linhas) | 15.40 | estrutura, 3 seções, imagens, dicas, cliques |
| `client.en.qm` (`kill_tracker_*`, `killtracker*`, `prey_*`) | 15.40 | textos |
| rcc `graphics_resources.rcc` | 15.40 | imagens (todas existem) |
| `docs/funcionalidades/task-board/mapa.md` | doc do projeto | pacotes do Task Board/Prey que alimentam o tracker |
| tibia.com (Game Guides › Interface) | atual | widget aberto pelo botão "Kill Tracker" da barra de botões |

### Como é no oficial
- **Moldura**: `TibiaSidebarWidget`, título "Kill Tracker", ícone `/images/skin/classic/icon-killtracker-widget.png`.
  **Nenhum botão próprio no cabeçalho** (não tem `customButtonContainerData`). `minContentHeight: 52` ("1,5 linha de
  presa"); `maxContentHeight` = altura do conteúdo + 10 (não cresce além do conteúdo).
- **Conteúdo**: `TibiaScrollView` (margem esq./topo 2); coluna com largura = largura − 12 (scroll) − 5, spacing 2.
  Três seções, cada uma com: `TibiaText` de título + `TibiaHorizontalSeparator` (spacing 2), a lista e um espaço de 10
  entre seções. Cada lista tem um rodapé de 5 px.
  - **Prey Creatures** (`kill_tracker_prey_caption`): uma linha por slot **não bloqueado** (os `isLocked` saem da lista).
  - **Bounty Task** (`kill_tracker_bounty_tasks_caption`).
  - **Weekly Tasks** (`kill_tracker_weekly_tasks_caption`).
- **Linha** (todas as listas): altura 22, largura da lista − 2, RowLayout com spacing 2:
  1. caixa quadrada (22×22) com a criatura de 18×18 no centro (Prey: `OutfitAppearanceInstanceRenderer` com
     outfit/cores/addons, `shrinkToFit`; Bounty/Weekly: `RaceAppearanceInstanceRenderer` `autofit`, parado). Sem criatura
     aparece a imagem substituta;
  2. ícone de 15×15: Prey = `bonusIconSmall` do bônus (ou `prey-bonus-none-small.png`); Bounty =
     `taskboard/icon-currency-bountypoints.png`; Weekly = `preyhuntingtask-tokens.png`;
  3. coluna (spacing 2): nome (`TibiaText`, corta com "…") e embaixo uma linha com `SlimProgressbar` de 5 px (fundo
     transparente) + ícone de extensão (Prey) ou um ícone invisível do mesmo tamanho (Bounty/Weekly, só para alinhar).
- **Imagens** (todas existem no rcc; coluna "já temos" por md5 ou pixels):

| rcc | já temos no OTClient |
|---|---|
| `images/skin/classic/icon-killtracker-widget.png` (11×11) | **não como killtracker**: o `data/images/icons/icon-killtracker-widget.png` usado hoje é **outro** (12×12, pixels diferentes); a cópia oficial está como `data/images/icons/icon-prey-widget.png` |
| `images/prey-noprey-small.png` | sim, `data/images/game/prey/official/` |
| `images/prey-bonus-none-small.png` | sim, mesma pasta |
| `images/prey-auto-reroll-enabled(-failing).png`, `prey-lock-prey-enabled(-failing).png`, `prey-auto-extend-disabled.png` | sim, mesma pasta |
| `images/taskboard/icon-currency-bountypoints.png` | sim (pixels iguais), `modules/game_taskboard/assets/images/` |
| `images/taskboard/icon-arbitrarymonster.png` | sim (pixels iguais), mesma pasta |
| `images/preyhuntingtask-tokens.png` | sim, `data/images/icons/` e `game_taskboard/assets/images/task-tokens.png` |

- **Textos oficiais**:
  - `kill_tracker_widget_caption` "Kill Tracker"; `kill_tracker_prey_caption` "Prey Creatures";
    `kill_tracker_bounty_tasks_caption` "Bounty Task"; `kill_tracker_weekly_tasks_caption` "Weekly Tasks".
  - `prey_inactive` "Inactive"; `kill_tracker_finished_monster_name` "Inactive"; `kill_tracker_expired_monster_name`
    "Expired"; `kill_tracker_arbitrary_monster_name` "Any Creature".
  - Dica da presa ativa: `prey_hover_prey_view_active` "Creature: %1<br>Duration: %2<br>Value: %3<br>Type: %4" +
    `<br>` + texto da extensão automática + `<br>` + descrição da presa + `<br><br>` + `killtracker_tooltip_click_widget`
    "Click in this window to open the prey dialog."
  - Presa inativa: `killtracker_tooltip_inactive` "Inactive prey.<br><br>Use the prey dialog to activate it. You can open
    the prey dialog by clicking in this window."
  - Bounty ativa: `kill_tracker_active_bounty_task_tooltip` "Creature: %1<br>Amount: %2 / %3<br><br>Click in this window
    to open the Task Board dialog."; inativa: `kill_tracker_finished_bounty_task_tooltip` "Inactive Task.<br><br>Click in
    this window to open the Task Board dialog. Select a monster to start a new task."
  - Weekly em andamento: `kill_tracker_running_weekly_task_tooltip` (mesmo formato Creature/Amount); expirada:
    `kill_tracker_expired_weekly_task_tooltip` "Expired Task.<br><br>Click in this window to open the Task Board dialog.
    Claim your reward to start a new task."
  - Lens help: `killtrackerwidget_lenshelp_caption` "Kill Tracker" e `killtrackerwidget_lenshelp` (texto longo sobre
    presas: até 3 slots, 2º com Premium ou Store, 3º pela Store; "The widget also shows your active Bounty task and Weekly
    Kill tasks.").
  - Barra de botões: `buttonbar_killtracker_open_tooltip` "Open Kill Tracker window" / `..._close_tooltip` "Close Kill
    Tracker window"; `optionsmenu_buttonbar_button_killtracker` "Kill Tracker".
- **Comportamento**:
  - Clique em qualquer ponto da lista: Prey abre o diálogo de Prey; Bounty abre o Task Board na aba Bounty; Weekly abre
    na aba Weekly (`requestOpenPreyDialog/BountyTasksDialog/WeeklyTasksDialog`). Sem menu de contexto.
  - Cor da barra: andamento orange2; Bounty concluída (`amountHunted == amountToHunt`) green1; Weekly concluída green1,
    **Weekly expirada red2** (a linha continua com o nome "Expired").
  - Weekly com `raceID == 0` mostra `icon-arbitrarymonster` e o nome "Any Creature".
  - Ícone de extensão da presa: auto reroll (normal / `-failing` sem cartas suficientes), lock prey (normal / `-failing`),
    nenhuma = `prey-auto-extend-disabled`.

### Regras do jogo
- Até 3 presas: 1 para todos, 2ª com Premium (ou comprada na Store por Free), 3ª comprada na Store (texto do lens help no
  `client.en.qm` 15.40). Bounty e Weekly vêm do Task Board (ver `docs/funcionalidades/task-board/mapa.md`).

### Protocolo
- O widget não tem pacote próprio. Usa os pacotes de Prey (0xE8 etc.) e do Task Board, já documentados em
  `docs/funcionalidades/task-board/mapa.md`. Fora do escopo aqui; não foram conferidos de novo.

### Estado atual no OTClient
- `miniwindows_tracker.lua` já monta as 3 seções a partir de um estado guardado (bom). Linhas de 19 + 3 de espaço
  (= 22 do oficial), criatura 18, nome Verdana Bold 11 `#c0c0c0`, `TibiaSlimProgressBar`, ícone de extensão.
- Diferenças:
  1. **Ícone do cabeçalho errado**: `kill_tracker.otui:93` usa `/images/icons/icon-killtracker-widget`, que não é o
     oficial. O oficial está hoje em `data/images/icons/icon-prey-widget.png`.
  2. **Dicas diferentes do oficial**: presa (`miniwindows_tracker.lua:177-185`) não tem Value/Type, extensão nem
     descrição; Bounty (`:226-228`) usa "Bounty Task: %s\nProgress: %d/%d kills" em vez de "Creature: %1 / Amount: %2 /
     %3"; Weekly (`:250-253`) tem "Weekly Task:… Completed!", que não existe no oficial.
  3. **Weekly expirada**: o oficial mantém as linhas com o nome "Expired" e a barra red2; o OTClient esvazia a lista
     quando `expired` (`:423-427`) e mostra uma linha "Expired" sem cor.
  4. Bounty concluída: o OTClient usa `#00aa00`; o oficial usa green1 `#44AD25` (`FILL_COMPLETED`, `:36`). O andamento
     `#c28400` está certo.
  5. Altura mínima: oficial 52 de conteúdo; OTClient `ROWS_TOP + ROW_HEIGHT + WINDOW_CHROME` (`:265`), parecido, mas não
     é o mesmo número.
  6. Sem Lens help (vale para todos os widgets; ver containers/analise.md).

### Componentes
- Servem: `TibiaSidebarWidget` (MiniWindow), `TibiaSlimProgressBar`, `TibiaHorizontalSeparator`, `TibiaText`.
- Novo sugerido: **`TibiaTrackerRow`** (linha de 22: caixa de criatura 18, ícone 15, nome com "…", barra fina 5, ícone
  final opcional), para trocar o `KillTrackerRow` local. Serve também para a linha "Dropped From" do Loot Tracker.
  **Feito em 2026-12-13** (`components/trackerrow.otui`), com as dicas oficiais, green1 e Weekly expirada; ver `analise.md`, etapa 5.

### Ajustes necessários
- Lua/OTUI: trocar o ícone do cabeçalho para a cópia oficial (copiar do rcc `skin/classic/icon-killtracker-widget.png`);
  passar as dicas para os textos oficiais (`kill_tracker_*`, `prey_hover_prey_view_active`); Weekly expirada com nome
  "Expired" e cor red2; green1 `#44AD25`.
- C++: nada.
- Canary: nada específico deste widget.

### Etapas e dúvidas
1. Ícone. 2. Textos das dicas. 3. Estado expirado e cores. 4. Extrair `TibiaTrackerRow`.
- Dúvida: o formato de "Duration" na presa (`modelData.timeLeft`, formatado pelo C++ do oficial; o OTClient usa `hh:mm`):
  `ASSUMED(15.40)`.

---

## 2. Boss Cooldowns, o "BossTracking" (game_analyser)

### Fontes
| fonte | versão | o que deu |
|---|---|---|
| `qml/BossTrackingWidget.qml` (162 linhas) | 15.40 | estrutura, busca, linhas, clique |
| `client.en.qm` (`bosstracker_*`) | 15.40 | textos |
| `pacotes 1540/servidor_para_cliente/bestiary_bosstiary/0xBD_BOSSTRACKING.txt` | 15.40, estrutura completa | layout |
| tibia.fandom.com/wiki/Boss_Cooldowns | Summer Update 2022 (12.90), lido em 12/2026 | só Archfoe já mortos (20–48 h) e alguns Nemesis; ordena por tempo/nome; clique abre o Bosstiary |
| Canary `protocolgame.cpp:11764-11810`, `data/libs/functions/player.lua:610-640` | local | o que o servidor manda |

### Como é no oficial
- **Moldura**: título "Boss Cooldowns", ícone `skin/classic/icon-bosstracker-widget.png`; `minContentHeight: 45`;
  **`highlightFocus`** quando a busca tem o foco (a moldura acende). Botão próprio: `TibiaIconButton`
  `button-contextmenu-12x12-idle/pressed`, dica `bosstracker_options_tooltip` "Show sorting options", abre o menu de ordem.
- **Conteúdo**: `TibiaScrollView` (margem esq. 2) → Flickable:
  - `TibiaTextSearchField` (margens esq. 2, dir. 5, topo 2; máx. 29 caracteres), visível só se `hasUnlockedAnyBosses`.
    Filtra pelo nome enquanto digita; Esc solta o foco; Tab fica no próprio campo.
  - Sem boss liberado: `TibiaText` com quebra de linha `bosstracker_no_unlocked_bosses` "Only bosses that have been killed
    at least once are displayed."
  - Lista (margens 2/2, topo 2 abaixo da busca): linha = `OutfitAppearanceInstanceRenderer` 32×32 (outfit, cores,
    addons, **`outfitIsObject`** para boss com visual de item, `shrinkToFit`) + coluna (spacing 2): nome (`TibiaText`
    "Default") e embaixo o cooldown: com cooldown, `cooldownEndString` no estilo **"ModifierNegative"** (vermelho); sem
    cooldown, `bosstracker_no_cooldown` "No Cooldown" no estilo **"Dialog"**.
  - Clique na linha: `requestOpenBosstiary(bossRaceId)`, que abre o **verbete daquele boss** no Bosstiary.
- **Imagens**: `skin/classic/icon-bosstracker-widget.png`, que já temos (`data/images/icons/icon-bosstracker-widget.png`, md5
  igual); `button-contextmenu-12x12-idle/pressed.png`, que já temos (`data/images/ui/miniwindow/`, md5 igual).
- **Textos**: `bosstracker_caption` / `bosstracker_lenshelp_caption` "Boss Cooldowns"; `bosstracker_lenshelp` "Check here
  to see how much longer you need to wait until you can fight a certain boss in Tibia again. You can search for bosses or
  sort them by name or cooldown."; `bosstracker_no_cooldown` "No Cooldown"; `bosstracker_no_unlocked_bosses`;
  `bosstracker_options_tooltip` "Show sorting options"; menu: `bosstracker_sort_name` "Sort by name",
  `bosstracker_sort_remaining_cooldown` "Sort by cooldown"; atalho `label_gameactionidentifier_ToggleBossCooldownsWidget`
  "Windows: Show/hide boss cooldowns"; botão na Cyclopedia `cyclopedia_open_boss_tracker` "Boss Cooldowns".

### Regras do jogo
- Mostra os Archfoe (cooldown de 20 a 48 h) já mortos pelo menos uma vez, mais alguns Nemesis (Ferumbras Mortal Shell,
  Goshnar's Megalomania, The Last Lore Keeper, World Devourer). Ordena por tempo restante ou nome; o clique abre o
  Bosstiary. Fonte: tibia.fandom.com/wiki/Boss_Cooldowns (12.90, 2022). Dado anterior à 15.40: provável.

### Protocolo
- **S→C 0xBD BOSSTRACKING** (oficial, `funcao 14065db60`, estrutura completa):
  `u8 opcode; u16 n; n × { u32 bossRaceId (+0x20); u64 tempo (+0x18) }`.
  - Nome e visual **não vêm no pacote**: o cliente tira dos dados de raça que ele já tem (assets/estático do Bosstiary).
  - O u64 é usado como **instante de fim** (`cooldownEndString`, "hasCooldown"): `ASSUMED(15.40)` que seja timestamp
    Unix em segundos.
- **OTClient**: `protocolcodes.h:189` `GameServerBosstiaryCooldownTimer = 189` (0xBD, nome diferente do oficial, mas o
  layout é igual); `protocolgameparse.cpp:6388-6402` lê u16 + (u32, u64) e chama `onBossCooldown`. Igual ao oficial.
- **Canary**: `protocolgame.cpp:11764-11810` manda só os bosses com chave `boss.cooldown.<raceId>` no KV do jogador (o
  que bate com "só bosses já mortos"); o valor guardado é **instante absoluto** (`player.lua:636`
  `cooldown <= os.time()`). **Erro**: multiplica esse instante absoluto pelo percentual do evento
  (`timer * schedulePercentage / 100`, `:11799`) e ainda converte para `uint32`. Com evento de cooldown ≠ 100 % o horário
  enviado sai errado (o certo seria escalar só o tempo restante). Também é por isso que o cliente não sabe, sem esse
  pacote, quais bosses estão liberados (lista vazia = "Only bosses…").

### Estado atual no OTClient
- `game_analyser/classes/BossCooldown.lua` + `styles/boss.otui`: janela filha do analisador (`moveChildAnalyser`
  'bossCooldowns'), não um widget próprio.
- Funciona: lista, busca, menu de ordem, contagem regressiva, cor vermelha (`$text-modifier-negative`) com cooldown.
- Diferenças:
  1. Menu com textos em minúsculas e sem `tr` oficial ("sort by cooldown"/"sort by name", `BossCooldown.lua:437-444`);
     o oficial usa "Sort by cooldown"/"Sort by name". Botão sem a dica "Show sorting options".
  2. Clique abre só a aba Bosstiary (`:291-295`); o oficial abre o verbete do boss.
  3. Falta o texto de lista vazia "Only bosses that have been killed at least once are displayed." e a regra de esconder
     a busca quando não há boss.
  4. "No Cooldown" deve usar o estilo "Dialog" (cor de diálogo), não a cor padrão.
  5. Texto do tempo: o OTClient mostra contagem ("1d 02h 03min", "45s"); o oficial mostra `cooldownEndString`
     (fim do cooldown). Formato exato desconhecido: `ASSUMED(15.40)`.
  6. Nome passa por `short_text(..., 17)` e `capitalize`; o oficial mostra o nome inteiro (corta pela largura).
  7. Visual de item (boss com `outfitIsObject`) não é tratado; o OTClient cai num outfit 130 fixo (`:266-274`).
  8. Busca: `TextEdit` comum com placeholder 'Type to search' e muito código para soltar as teclas de andar
     (`:88-134`, `:379-502`); o design system já tem `TibiaTextSearchField`. Falta `highlightFocus` na moldura.
  9. Altura da lista calculada à mão (`contentsPanel.bosses:setHeight(40 + (35 * c))`, `:331`).

### Componentes
- Servem: `TibiaSidebarWidget`, `TibiaIconButton` (menu), **`TibiaTextSearchField`** (`data/styles/components/textfield.otui:40`),
  `TibiaText` com estilos Default/ModifierNegative/Dialog.
- Novo sugerido: **`TibiaBossCooldownRow`** (criatura 32 + duas linhas de texto). É pequeno; pode ser uma variação de
  `TibiaTrackerRow` com criatura grande e sem barra.
  **Feito em 2026-12-13** como componente próprio (`components/bosscooldownrow.otui`), com a lista vazia oficial, o
  clique no verbete e os textos do menu; ver `analise.md`, etapa 5.
- Falta no design system: estado "foco realçado" (`highlightFocus`) do `TibiaSidebarWidget`, se ainda não existe
  (ver containers/analise.md).

### Ajustes necessários
- Lua/OTUI: textos oficiais do menu e da dica; clique abre o verbete (`Cyclopedia` com raceId); texto de lista vazia;
  `TibiaTextSearchField`; estilo Dialog em "No Cooldown"; suportar visual de item.
- C++: nada (o parse está certo). Para `outfitIsObject` basta `g_things.getRaceData`, que já traz o outfit.
- Canary: corrigir `sendBosstiaryCooldownTimer` para escalar só o tempo restante (`(fim − agora) × % + agora`), sem
  converter para `uint32`.

### Etapas e dúvidas
1. Textos e menu. 2. Clique no verbete. 3. Estado vazio e busca. 4. Formato do tempo (decidir depois de ver um print
oficial). 5. Correção no Canary.
- `ASSUMED(15.40)`: u64 = timestamp Unix em segundos; o formato de `cooldownEndString`.

---

## 3. Bestiary Tracker e Bosstiary Tracker (game_cyclopedia)

### Fontes
| fonte | versão | o que deu |
|---|---|---|
| `qml/CreatureTrackerWidget.qml` (147) + `qml/CreatureUnlockProgress.qml` | 15.40 | estrutura, modos, cliques, barra de 3 etapas |
| `client.en.qm` (`bestiary_tracker_*`, `bosstiary_tracker_*`, `monsters_*`) | 15.40 | textos |
| `0xB9_BESTIARYTRACKER.txt`, `0x2A_TRACKBESTIARYRACE.txt`; decompilado `140661e30` | 15.40, estrutura completa | layout e tipo do último campo |
| tibia.com notícia do Winter Update 2019 (12.30); tibia.fandom.com/wiki/Cyclopedia | 2019 / atual | "Track kills" no verbete; rastreio até completar; **até 50 criaturas** (só a wiki diz; tibia.com não dá o número) |
| tibia.fandom.com (Summer Update 2023, 13.20) | 2023 | widget Bosstiary Tracker; cooldown dentro dele (passar o mouse mostra o tempo) |

### Como é no oficial
- **Moldura**: título `bestiary_tracker_caption` "Bestiary Tracker" ou `bosstiary_tracker_caption` "Bosstiary Tracker";
  ícone `skin/classic/icon-bestiarytracker-widget.png` ou `skin/classic/icon-bosstiarytracker-widget.png`.
  Botões próprios, nesta ordem:
  1. **"+"**: `TibiaButton` 12×12, imagem `skin/classic/icon-additionalwidget.png`, cor "verydarkgrey"; dica
     `bestiary_tracker_add_creature_tooltip` "Open the entry of a creature in the Bestiary to add it to this list" /
     `bosstiary_tracker_add_creature_tooltip` "Open the entry of a boss in the Bosstiary to add it to this list"; abre o
     Bestiary/Bosstiary.
  2. **Menu**: `TibiaIconButton` contextmenu 12×12, dica `bestiary_tracker_options_tooltip` "Show sort options" (a
     mesma nos dois modos).
- **Conteúdo**: `TibiaScrollView` → ListView. Linha (altura = conteúdo + 5):
  - RowLayout (margem dir. 5, spacing 5): `RaceAppearanceInstanceRenderer` **16×16 animado** (`moving: true`) + nome
    (`TibiaText`, ocupa o resto) + (só quando `creatureHasCooldown`) imagem `icon-cooldown-running.png` ou
    `icon-cooldown-finished.png` (quando o cooldown já acabou), com dica imediata (`delayInMs: 0`) = `cooldownEndText`.
  - Embaixo (spacing 2): **`CreatureUnlockProgress`**, altura 14 (progressBarSmallHeight), 3 `TibiaProgressBar` lado a
    lado com 1 px entre eles, cada um com moldura `1pixel-down-frame.png` (borda 1), fundo `backdrop-dark-grey.png` e
    preenchimento `progressbar-orange-large.png` (andamento) ou `progressbar-green-large.png` (completo, todos os 3 cheios).
    Etapa *i* enche pela sua faixa (0→k1, k1→k2, k2→k3). **O número de abates aparece só no centro da barra do meio**
    (com separador de milhar). Cada barra tem dica `monsters_unlock_state` "%1 / %2%3" (abates / meta daquela etapa +
    `monsters_fully_unlocked` " (fully unlocked)" se completo).
  - Mouse sobre a faixa da criatura: cursor de mão. Clique esquerdo abre o verbete (`requestOpenBestiaryEntry(raceID)`);
    **clique direito** abre o menu de contexto da criatura (`requestContextMenu(raceID, name)`), com o item
    `bestiary_tracker_stop_tracking` **Stop tracking "%1"**.
- **Menu de ordem** (botão do cabeçalho; textos do .qm): `bestiary_tracker_sort_name` "Sort by name",
  `bestiary_tracker_sort_percentage` "Sort by completion percentage", `bestiary_tracker_sort_remaining` "Sort by
  remaining kills", separador, `bestiary_tracker_sort_ascending` "Sort ascending", `bestiary_tracker_sort_descending`
  "Sort descending". A ordem padrão não está no QML: `ASSUMED(15.40)`.
- **Imagens**:

| rcc | já temos |
|---|---|
| `skin/classic/icon-bestiarytracker-widget.png` | sim, `data/images/icons/icon-bestiarytracker-widget.png` (md5 igual) |
| `skin/classic/icon-bosstiarytracker-widget.png` | **não** (o Bosstiary Tracker usa hoje o ícone do Boss Cooldowns) |
| `skin/classic/icon-additionalwidget.png` | **não** |
| `icon-cooldown-running.png`, `icon-cooldown-finished.png` | **não** |
| `1pixel-down-frame.png` | sim, `data/images/ui/` |
| `backdrop-dark-grey.png` | sim, `data/images/ui/` (md5 igual) |
| `progressbar-orange-large.png`, `progressbar-green-large.png` | sim, `data/images/bars/` |
| `button-contextmenu-12x12-idle/pressed.png` | sim, `data/images/ui/miniwindow/` |
| (barra de botões) `skin/classic/icon-bestiarytracker.png`, `icon-bosstiarytracker.png` | não conferido; o OTClient usa `/images/options/bestiaryTracker` e `bosstiaryTracker` |

- **Outros textos**: lens help só no modo bestiary: `bestiary_tracker_widget_lenshelp_caption` "Bestiary Tracker",
  `bestiary_tracker_widget_lenshelp` "Use this widget to track the kills… check the box "Track Kills"." (o QML usa o mesmo
  texto nos dois modos). No verbete: `monsters_track_monster` "Track Kills", `monsters_untrack_monster_tooltip`;
  Bosstiary: `bosstiary_track_boss_checkbox` "Track", `bosstiary_track_boss_tooltip`, `bosstiary_untrack_boss_tooltip`.
  Barra de botões: `buttonbar_bestiarytracker_open/close_tooltip` "Open/Close Bestiary tracker window",
  `buttonbar_bosstiarytracker_open/close_tooltip`; atalhos `ToggleBestiaryTrackerWidget`,
  `ToggleBosstiaryTrackerWidget`.

### Regras do jogo
- Adiciona-se pela caixa "Track Kills" do verbete (Bestiary) ou "Track" (Bosstiary); a criatura fica até completar o
  verbete (tibia.com, 12.30, 2019). **Limite de 50 criaturas**: só a TibiaWiki/Fandom diz; a confirmar na 15.40. O pacote
  oficial usa u8 na contagem (máx. 255). O Canary aceita até 254 (`player.cpp:957`) e o OTClient não tem limite.
- Bosstiary Tracker: Summer Update 2023 (13.20); o cooldown do boss aparece como ícone com a dica do tempo.

### Protocolo
- **S→C 0xB9 BESTIARYTRACKER** (oficial `140661e30`):
  `u8 opcode; u8 tipo (+0x28: 0 = Bestiary, 1 = Bosstiary); u8 n; n × { u16 raceId; u32 abates; u16 meta1; u16 meta2;
  u16 meta3; bool completo }`. O último campo é lido pelo **leitor de bool** (slot 0x88 do leitor, diferente do u8,
  slot 0x20).
  - OTClient: `protocolgameparse.cpp:3908-3926` (`GameServerBestiaryRefreshTracker = 185`) lê igual, mas guarda o bool
    como `u8 status`. Ok.
  - Canary: `protocolgame.cpp:4274-4314`. Diferenças: (a) manda **4** no completo (`msg.addByte(4)`), e o oficial lê
    bool; se o leitor de bool do oficial recusar valor > 1, o pacote quebra no cliente oficial. Recomendo mandar 0/1:
    `ASSUMED(15.40)`. (b) No modo boss, um boss sem 3 etapas faz `return` no meio do laço e **descarta o pacote
    inteiro** (`:4287-4289`); o certo seria pular só aquele boss e acertar a contagem.
- **C→S 0x2A TRACKBESTIARYRACE** (oficial `1406845f0`): `u8 opcode; u16 raceId; bool rastrear`. **Serve para os dois
  modos** (boss também; não existe opcode próprio de boss).
  - OTClient: `protocolgamesend.cpp:1209-1215` `sendStatusTrackerBestiary(raceId, status)` = u16 + u8. Igual.
  - Canary: `protocolgame.cpp:1769` → `parseCyclopediaMonsterTracker` (`:3867-3901`): primeiro tenta como boss (só se o
    jogador já matou: `getBestiaryKillCount`), senão bestiary. Depois reenvia o 0xB9 (`player.cpp:950-988`).
- **0xBD** (cooldowns) dá ao modo Bosstiary o ícone de cooldown (`creatureHasCooldown`, `cooldownIsExpired`,
  `cooldownEndText`): é o mesmo pacote do Boss Cooldowns (seção 2).
- 0x61 BOSSTIARYSTATICDATA, 0x62 BOSSSLOTS, 0x73 BOSSTIARY, 0xE6 BOSSTIARYHIGHLIGHT: são do diálogo Bosstiary/slots,
  não dos trackers; não foram conferidos aqui.

### Estado atual no OTClient
- Funciona: duas mini janelas criadas do mesmo estilo `BestiaryTracker` (`game_cyclopedia.lua:131` e `:202`); linha
  `TrackerButton` (criatura em caixa de 16, nome, 3 barras 51×13, número no centro); menu de ordem com os 5 itens e
  ordem salva por personagem (`bestiary.lua:1188-1333`); clique esquerdo abre o verbete; clique direito "parar";
  cursor de mão.
- Diferenças:
  1. **Ícone do Bosstiary Tracker errado**: `game_cyclopedia.lua:216` usa `icon-bosstracker-widget` (o do Boss Cooldowns);
     o certo é `icon-bosstiarytracker-widget.png` (falta copiar do rcc).
  2. **Falta o botão "+"** (`icon-additionalwidget`) com as dicas oficiais. Hoje o `newWindowButton` faz algo parecido
     (`toggle("bestiary")`), mas com outra imagem e sem dica.
  3. **Falta o ícone de cooldown** no modo Bosstiary (`icon-cooldown-running/finished` + dica com o fim do cooldown,
     cruzando com o 0xBD; `BossCooldown:hasCooldown` já existe em `BossCooldown.lua:517`).
  4. Menu de contexto: texto "stop Tracking Nome" (`bestiary.lua:1475`); o oficial é `Stop tracking "Nome"`.
  5. Dica: uma só "abates / máx" no número (`bestiary.lua:1185`); o oficial tem uma por barra, "%1 / %2" da etapa +
     " (fully unlocked)".
  6. Altura da barra 13; oficial 14. Espaço entre as barras 1 px (ok).
  7. O título é cortado em 12 caracteres ("Bestiary Tra...", `game_cyclopedia.lua:136-141`); o oficial corta pela
     largura, se precisar.
  8. Ordem padrão = "remaining kills ascending" (`bestiary.lua:1188-1202`): não confirmada.
  9. (Corrigido em 2026-12-13: o estilo `ImbuementTrackerMenuOption` não existia mais e o menu nem abria; agora são
     `TibiaContextMenuCheckEntry` com `tr()` e os textos `bestiary_tracker_sort_*` do `.qm`.) O menu reaproveita `ImbuementTrackerMenuOption` com id `imbuementTrackerMenu` (`cyclopedia_widgets.otui:610-641`) e
     textos fixos sem `tr`; os nomes (`ShortByPercentage`, `sortByKills`) estão bagunçados.
  10. Sem limite de 50 (se a regra se confirmar, quem controla é o servidor).
  11. O byte `completo` é ignorado: a cor verde vem de `kills >= meta3` (`bestiary.lua:254`); dá o mesmo resultado.

### Componentes
- Servem: `TibiaSidebarWidget`, `TibiaIconButton` (menu), `TibiaContextMenuEntry`/`TibiaContextMenuCheckEntry`
  (`components/contextmenu.otui`) no lugar do `ImbuementTrackerMenuOption`.
- **`TibiaProgressBarSegmented`** (`components/progressbar.otui:165`, Lua `corelib/ui/uiprogressbarsegmented.lua`) já faz
  o que o `CreatureUnlockProgress` faz: etapas de mesma largura, cheias por um total, `fill-source` laranja e
  `fill-source-full` verde, fundo `backdrop-dark-grey`. Falta: número no centro da etapa do meio, dica por etapa
  ("%1 / %2%3") e altura 14 (hoje usa `$progressbar-large-height`). Melhor estender esse componente (ou criar
  `TibiaCreatureUnlockProgress < TibiaProgressBarSegmented`) do que manter as 3 barras do `TrackerButton`.
- Novo: **`TibiaCreatureTrackerRow`** (raça 16 animada + nome + ícone de cooldown opcional + `TibiaCreatureUnlockProgress`,
  cursor de mão, clique esquerdo/direito), no lugar do `TrackerButton`.
  **Feito em 2026-12-13** (`components/trackercreaturerow.otui`), com o cooldown do modo Bosstiary; ver `analise.md`, etapa 5.
- **Um só widget, dois modos**: `TibiaCreatureTrackerWidget` com `&mode: bestiary|bosstiary`, como o QML. O OTClient já
  usa um estilo para os dois; falta concentrar ícone, título, dicas do "+" e ícone de cooldown num só lugar.

### Ajustes necessários
- Lua/OTUI (`game_cyclopedia`): ícone do Bosstiary; botão "+" com `icon-additionalwidget` e as dicas; ícone de cooldown
  no modo boss (cruzar com o 0xBD); textos oficiais do menu/contexto (`Stop tracking "%1"`); dica por etapa; barra de 14;
  sem corte de 12 caracteres no título; trocar o menu para os componentes de contextmenu.
- Imagens a copiar do rcc: `skin/classic/icon-bosstiarytracker-widget.png`, `skin/classic/icon-additionalwidget.png`,
  `icon-cooldown-running.png`, `icon-cooldown-finished.png`.
- C++: nada obrigatório (o 0xB9, o 0x2A e o 0xBD batem com o oficial).
- Canary: mandar 0/1 no campo `completo` do 0xB9; não descartar o pacote quando um boss não tem 3 etapas; limite de 50
  rastreados, se a regra se confirmar.

### Etapas e dúvidas
1. Imagens do rcc. 2. Ícone e botão "+". 3. `TibiaCreatureUnlockProgress` + `TibiaCreatureTrackerRow`. 4. Menu e
textos. 5. Cooldown no modo boss. 6. Correções no Canary.
- `ASSUMED(15.40)`: a ordem padrão do menu; (o limite de 50 foi conferido no `client.exe`: `canTrackMoreMonsters` = quantidade < 0x32); se o leitor de bool do oficial aceita o 4.

---

## 4. Os três widgets compartilham componente?

- **BossTracking × CreatureTracker: não.** O Boss Cooldowns usa outfit de 32 + duas linhas de texto + busca; o
  CreatureTracker usa raça de 16 + barra de 3 etapas. O que se repete é a moldura, o botão de menu 12×12 e o padrão
  "clique abre o verbete".
- **CreatureTracker serve dois widgets** (Bestiary e Bosstiary) só com `widgetMode`. É o reaproveitamento real.
- **KillTracker** não usa nenhum dos dois. A linha dele (criatura 18 + ícone 15 + nome + barra fina 5) é parecida com a
  do Loot Tracker e com a do Imbuement Tracker.

Proposta:
1. `TibiaCreatureTrackerWidget` (um só, com modo) + `TibiaCreatureTrackerRow` + `TibiaCreatureUnlockProgress`
   (herda de `TibiaProgressBarSegmented`).
2. `TibiaTrackerRow` (linha de 22 com barra fina) para Kill Tracker e Loot Tracker.
3. `TibiaBossCooldownRow` (ou `TibiaTrackerRow` com `&large: true`, sem barra) para o Boss Cooldowns.
4. Na moldura (`TibiaSidebarWidget`): botões próprios declarados no estilo (equivalente a `customButtonContainerData`),
   para não reposicionar `contextMenuButton` à mão em cada módulo (`game_cyclopedia.lua:152-157`,
   `BossCooldown.lua:57-69`), e o estado `highlightFocus`.

## Conferência byte a byte do 0xD1 (pedido do status "revisar")

O texto do pacote marcava "argumento não identificado para visual". No client.exe (`14066bc20`, bytes em
`0x14066bd73`): `c6 44 24 20 01` (5º arg = 1), `41 b1 01` (r9b = 1), `45 0f b6 c1` (r8d = 1), ou seja
**visual(1,1,1)**. Layout confirmado:
`u8 0xD1; string16 nome; u16 looktype; se looktype == 0 → u16 id do item usado como visual; senão → u8 cabeça, u8 corpo,
u8 pernas, u8 pés, u8 addons` (sem montaria); `u8 n; n × item (u16 id + campos do item conforme o tipo)`.
- OTClient `protocolgameparse.cpp:2920-2935`: `getOutfit(msg, false)` + `getItem`: bate (precisa que `getOutfit` leia
  o id do item quando looktype = 0, o que é o padrão).
- Canary `protocolgame.cpp:10654-10680`: nunca mandava looktype 0 (trocava por 21 com cores zeradas), e o boss ou monstro
  com visual de item aparecia como outra criatura. **Corrigido em 2026-12-13** (etapa 2 da [análise](analise.md)): manda `0` + `lookTypeEx`.

## Fontes da web
- [Boss Cooldowns – TibiaWiki (Fandom)](https://tibia.fandom.com/wiki/Boss_Cooldowns)
- [Cyclopedia – TibiaWiki (Fandom)](https://tibia.fandom.com/wiki/Cyclopedia)
- [tibia.com – Game Guides, Interface](https://www.tibia.com/gameguides/?subtopic=manual&section=interface)
- [tibia.com – notícia 5259 (Bestiary / Track kills)](https://www.tibia.com/news/?subtopic=newsarchive&id=5259)
- [Updates/13.20.13560 – TibiaWiki](https://tibia.fandom.com/wiki/Updates/13.20.13560)
- [Updates/12.90.12182 – TibiaWiki](https://tibia.fandom.com/wiki/Updates/12.90.12182)
