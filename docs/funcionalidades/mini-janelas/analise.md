---
tipo: analise
status: em-andamento
area: mini-janelas
versao: "15.40"
---

# Mini janelas da barra lateral: análise e plano

Feito em 2026-12-13. A análise não alterou nada; a **etapa 1** (seção 8) alterou o cliente (C++ e Lua), testada
**offline** (suíte `minijanelas`, 5/5) e **não testada em jogo**. A análise vem da leitura do QML oficial, do `client.en.qm`, do decompilado e dos bytes do `client.exe` 15.40, do rcc
de imagens, do código do OTClient e do Canary local, mais pesquisa web (fonte e versão anotadas em cada documento).

Janelas pedidas: Skills, Battle, Spells, VIP, Quest Tracker, Party List, Unjustified Points, Kill Tracker, Bosstiary
Tracker, Bestiary Tracker e Imbuements. A moldura comum (`TibiaSidebarWidget`: cabeçalho, botões, minimizar, alturas)
já foi analisada e corrigida em [containers/analise](../containers/analise.md) e não se repete aqui.

## 1. Documentos detalhados

Cada documento tem, por janela: fontes, estrutura e medidas do QML, imagens do rcc, textos oficiais, comportamento e
menus, regras do jogo, pacotes byte a byte (oficial x OTClient x Canary), componentes e ajustes.

| Janelas | Documento |
|---|---|
| Skills, Unjustified Points | [skills-unjust](skills-unjust.md) |
| Battle List, Party List | [battle-party](battle-party.md) |
| Spell List, Imbuement Tracker | [spells-imbuements](spells-imbuements.md) |
| VIP List, Quest Tracker | [vip-quest](vip-quest.md) |
| Kill Tracker, Boss Cooldowns, Bestiary e Bosstiary Tracker | [trackers](trackers.md) |

## 2. O que cada nome é no 15.40 (correções do pedido)

| Pedido | No oficial 15.40 | QML | Módulo no OTClient |
|---|---|---|---|
| Skills | Skills | `skillswidget.qml`, `SkillWidgetEntry.qml` | `game_skills` |
| Battle | Battle List | `battlelist.qml`, `BattleListEntry.qml` | `game_battle` |
| Party List | **o mesmo `battlelist.qml` com `isPartyView`** (não é janela própria; `PartyHuntWidget` é o analisador 0x2B) | `battlelist.qml` | `game_partylist` (separado) |
| Spells | Spell List | `spelllistwidget.qml`, `SpellListSidebarWidget.qml`, `SpellList.qml` | `game_spelllist` |
| VIP | VIP List | `vipwidget.qml`, `EditVipDialog.qml` | `game_viplist` |
| Quest Tracker | Quest Tracker | `questtrackerwidget.qml` | `game_questlog` |
| Pontos Injustificados | Unjustified Points | `unjustifiedpointswidget.qml` | `game_unjustifiedpoints` |
| Rastreador de Abates | **Kill Tracker = presas (Prey), Bounty Task e Weekly Tasks**; o loot do último abate (0xD1) vai para o Loot Tracker/Hunting Analyser | `KillTrackerWidget.qml` | `game_taskboard` (trackers) |
| Rastreador Bosstiary | **Bosstiary Tracker** = `CreatureTrackerWidget` em modo boss; o `BossTrackingWidget` é a janela **Boss Cooldowns** (0xBD) | `CreatureTrackerWidget.qml`, `BossTrackingWidget.qml` | `game_cyclopedia`, `game_analyser/classes/BossCooldown.lua` |
| Rastreador Bestiário | Bestiary Tracker = `CreatureTrackerWidget` em modo criatura | `CreatureTrackerWidget.qml` | `game_cyclopedia` |
| Imbuements | Imbuement Tracker | `ImbuementTrackerWidget.qml`, `ImbuementInfoLayout.qml` | `game_imbuementtracker` |

## 3. Protocolo: resumo por pacote

Legenda: ✔ igual ao oficial; ✘ diferente; — não trata. "Juntos" = cliente e Canary combinam entre si mas não com o
oficial; corrigir exige mudar os dois na mesma vez.

| Pacote | Janela | OTClient | Canary | Achado |
|---|---|---|---|---|
| S→C 0xA1 PLAYERSKILLS | Skills | ✔ (menos 1 item) | ✔ | O export de `pacotes 1540` para no 1º `u32`; o decompilado (`1406616a0.c`) tem o resto, que bate. A lista `u8 n × {u8, s16}` depois das skills: o cliente lê só o contador (`protocolgameparse.cpp:2391`); o Canary manda 0, então não quebra hoje |
| S→C 0xA0 PLAYERDATACURRENT | Skills | ✘ juntos | ✘ juntos | 3 `u16` a mais no fim do oficial (provável bônus de XP da Daily Reward e do Calendário, `ASSUMED(15.40)`) |
| S→C 0xB7 / 0xB8 | Unjustified Points | ✔ | ✔ | — |
| S→C 0x03/0x6A/0x8B tipo 0 (criatura) | Battle, Party | ✘ juntos | ✘ juntos | Oficial: `bool` a mais em cada ícone e lista extra `u8 n + n×u8` depois dos ícones |
| S→C 0x8B tipos 14 e 15 | Battle | ✘ | — | Tipo 15 não tratado; tipo 14 lê ícones sem o `bool` |
| S→C 0xA3 UPDATETARGET | Battle | ✘ juntos | ✘ juntos | Oficial lê 2×`u32`; cliente e Canary usam 1 |
| S→C 0x8C, 0x90, 0x91, 0x93, 0x95; C→S 0xA1, 0xA2, 0xBE, 0xA3–0xA8, 0x8E | Battle, Party | ✔ | ✔ | Canary manda status de party por distância 30 só em X/Y (ignora andar) |
| S→C 0x2E UNLOCKEDSPELLS, 0x60 SPELLDATAMODIFICATION | Spell List | — | — | Não lidos nem enviados; filtro "Learnt Spells" impossível. Código 96 mal nomeado (`protocolcodes.h:97`) |
| S→C 0xA4 / 0xA5 | Spell List | ✔ | ✔ | — |
| S→C 0x5D IMBUEMENTDURATIONS; C→S 0x60 | Imbuements | ✔ | ✔ | "revisar" resolvido: o laço é o contador `u8` |
| S→C 0xD2/0xD3/0xD4; C→S 0xDC–0xDF | VIP | ✔ (só estados 0–3) | ✔ (só 0–3) | Oficial tem 6 estados de VIP; 4 = online e 5 = offline (`vipwidget.qml`), tratados no cliente |
| C→S 0xD0 TRACKQUESTFLAGS | Quest Tracker | ✔ (corrigido) | ✔ | O cliente mandava **1 byte a mais** no fim e o `questtrack.lua` do Canary recusava; corrigido na etapa 1 |
| S→C 0xD0 TRACK_QUESTFLAGS | Quest Tracker | ✘ juntos | ✘ juntos | Ordem dos dois `u16` trocada entre lista completa e atualização; no oficial é a mesma |
| S→C 0xF0 / 0xF1 | Quest Log | ✔ | ✔ | — |
| S→C 0xD1 KILLTRACKING | Loot Tracker | ✔ | ✔ (corrigido) | "revisar" resolvido nos bytes do exe; o Canary trocava looktype 0 por 21 e agora manda `0` + id do item (etapa 2) |
| S→C 0xB9 BESTIARYTRACKER; C→S 0x2A | Bestiary/Bosstiary Tracker | ✔ | ✔ (corrigido) | O Canary mandava "completo" = 4 (oficial lê bool) e descartava o pacote de boss sem 3 etapas; agora 0/1 e pula só esse boss (etapa 2) |
| S→C 0xBD BOSSTRACKING | Boss Cooldowns | ✔ | ✔ (corrigido) | O Canary multiplicava o horário **absoluto** de fim pelo percentual do evento e cortava para `uint32`; agora manda o fim guardado, o mesmo que `canFightBoss` confere (etapa 2) |

## 4. Defeitos que já afetam o jogo (prioridade)

1. ~~**Quest Tracker não funciona com o Canary**: byte extra no 0xD0 C→S.~~ Corrigido na etapa 1.
2. ~~**Imbuement Tracker some com slot vazio antes do ocupado**~~ (o C++ grava `slots[id+1]` só dos imbuídos e o Lua usava
   `ipairs`): corrigido na etapa 1 com `pairs`. **Continua**: o tempo fica parado entre envios (o cliente não conta e
   ignora o `bool` "correndo").
3. ~~**Boss Cooldowns com horário errado** quando o evento de cooldown não é 100% (Canary).~~ Corrigido na etapa 2.
4. ~~**Bestiary/Bosstiary Tracker**: Canary manda `4` num bool e perde o pacote de boss sem 3 etapas.~~ Corrigido na etapa 2.
5. ~~**Quest Tracker ignora o limite** (5 free / 20 premium) que o servidor manda; resto de teste em `onQuestLog`
   força a 2ª quest a "não completa".~~ Corrigido na etapa 1.
6. ~~**Imagem recortada de print**: `button-secondary-premium.png` (Battle).~~ Trocada na etapa 3.

## 5. Componentes

**Já servem**: `TibiaSidebarWidget` (moldura), `TibiaSlimProgressBar`, `TibiaText`, `TibiaHorizontalSeparator`,
`TibiaProgressBarSegmented`, `TibiaTextSearchField`, os tokens de cor (`$text-vip-*`, verde `#44AD25`, laranja
`#FF9854`, vermelho `#D33C3C` em `0-tokens.otui`) — vários módulos ainda usam cor fixa no lugar deles.

**Ajuste na moldura (feito na etapa 4)**: cada janela declara seus botões (`header-buttons`) e o botão 12×12 de cor
trocável com ícone é o `TibiaSidebarButton` (`verydarkgrey`/`blue` + `icon-additionalwidget.png`), usado por Skills,
Battle (lista secundária), Quest Tracker ("Add Quest") e Bestiary/Bosstiary Tracker ("+").

**Novos** (nomes sugeridos):

| Componente | Usado por | Base |
|---|---|---|
| `TibiaBattleListEntry` | Battle e Party (linha 22/26 px, caixa 20×20 com molduras de alvo/seguido/hover, barra 5 px) | `TibiaSlimProgressBar` |
| `TibiaSkillEntry`, `TibiaCombatStatBlock` | Skills (e Cyclopedia) | `TibiaText`, `TibiaSlimProgressBar` |
| `TibiaSpellListRow` (feito na Spell List) | Spell List, Magical Archive, Assign Spell | — |
| `TibiaImbuementInfoCell` (feito) | Imbuement Tracker | `TibiaFrame1PixelUp` (criado na etapa 3) |
| `TibiaQuestTrackerRow` (feito) | Quest Tracker | `TibiaText` |
| `TibiaCreatureTrackerRow` + `TibiaCreatureUnlockProgress` (feito) | Bestiary e Bosstiary Tracker (um widget com modo) | `TibiaProgressBarSegmented` (altura 14, número no meio, dica por etapa) |
| `TibiaTrackerRow` (feito) | Kill Tracker, Loot Tracker | `TibiaSlimProgressBar` |
| `TibiaBossCooldownRow` (feito) | Boss Cooldowns | — |

## 6. Imagens

Todas as que os QML citam existem no rcc. Feito na etapa 3 (2026-12-13):

| Imagem | O que era | Agora |
|---|---|---|
| `ui/miniwindow/icon-additionalwidget.png` | faltava | copiada do rcc (`skin/classic`); usada no botão da lista secundária da Battle |
| `icons/icon-bosstiarytracker-widget.png` | faltava; o Bosstiary Tracker usava o ícone do Boss Cooldowns | copiada e usada (`game_cyclopedia.lua`) |
| `icons/icon-cooldown-running.png`, `icon-cooldown-finished.png` | faltavam | copiadas (para o modo boss do tracker, etapa 5) |
| `icons/icon-killtracker-widget.png` | 12×12 refeito de print | a oficial de 11×11 |
| `game/creatureicons/modifications.png` | 9 fatias | a oficial, com a 10ª (as 9 primeiras eram iguais) |
| `game/spells/spellgroup-icons-20x20.png` | último ícone diferente | a oficial |
| `game/battle/button-secondary-premium.png` | recorte de print | apagada: `TibiaButtonVeryDarkGrey` (Premium) ou `TibiaButtonBlue` (free) de 12×12 com o `icon-additionalwidget`, como o `battlelist.qml` |
| `ui/spells/show-more.png` | texto desenhado em imagem (fora do rcc) | apagada: o "Show More" é `TibiaButton` com o texto `spelllistwidget_show_more` |
| `game/imbuing/slot_inactive.png` | fora do rcc | apagada: slot vazio é o componente novo `TibiaFrame1PixelUp` (`1pixel-up-frame.png`) com "Empty slot" |

Conferido sem mudança: as fatias 8 e 9 de `party.png` são iguais à 7 (escudo amarelo com X) e já estão em
`game/shields/` (o relatório da Battle dizia que faltavam); `icon-questtracker-widget`, `icon-bosstracker-widget`,
`icon-bestiarytracker-widget`, `icon-prey-widget` (é o ícone oficial do Kill Tracker), `icon-erase-small`,
`1pixel-up-frame`, `button-blue-*` iguais ao rcc; `vip-icons.png` difere nos bytes, mas os pixels são iguais.
`icon-questtracker.png` (13×14, ícone da barra de botões) fica para quando o botão do Quest Tracker for refeito.

## 7. Onde mexer

| Camada | Itens |
|---|---|
| Lua/OTUI | Estilo e menus de todas as janelas (cores por token, medidas do QML, textos do `.qm` com `tr()`, tooltips, menus oficiais); Party como instância de `game_battle`; limite do Quest Tracker; filtros da Spell List salvos; contagem do tempo no Imbuement Tracker; tirar resto de teste do Quest Log; remover magias que não existem na 15.40 e acertar vocações em `spells.lua` |
| Motor C++ | 0xD0 sem o byte extra; slots do imbuement sem buraco; ler 0x2E e 0x60 (spells); percorrer a lista do 0xA1; (juntos com o Canary) 0xA0 com 3 `u16`, criatura com `bool` por ícone e lista extra, 0x8B tipos 14/15, 0xA3 com 2×`u32`, ordem dos `u16` do 0xD0 |
| Canary | ~~0xBD, 0xB9, 0xD1~~ (feito na etapa 2); enviar 0x2E/0x60, distância da party com andar; e os pacotes "juntos" acima |

## 8. Etapas (marcar [x] ao fazer)

- [x] 1. Defeitos que só mexem no cliente (2026-12-13, offline `minijanelas` 5/5, exe instalado; backup em
  `backup-exe/2026-12-13-mini-janelas-etapa1/`; falta testar em jogo):
  - 0xD0 sem o byte extra (`protocolgamesend.cpp`, `game.cpp/.h`, `protocolgame.h`, `game_questlog.lua`);
  - slots do imbuement percorridos com `pairs` (`imbuementtracker.lua`);
  - resto de teste de `onQuestLog` removido;
  - limite do Quest Log: limite = vagas do 0xD0 + rastreadas; sem vaga, a caixa "Show in quest tracker" desativa para
    missão não rastreada e aparece o `TibiaGuiHelp` com `iteminfo_maximum_number_of_tracked_items` (`questlog_window.otui`).
    A missão selecionada é a focada ou a marcada (a primeira da quest é marcada por código ao abrir).
- [x] 2. Canary (2026-12-13, `src/server/network/protocol/protocolgame.cpp`, igual em `canary-main` e no clone
  `D:\canary-fork\canary`, sem commit; original em `D:\OT SERVER\backup\mini-janelas-etapa2-2026-12-13\`). Build local OK,
  exe trocado com o servidor fechado (anterior em `canary-main\backup-exe\2026-12-13-mini-janelas-etapa2\`); servidor subiu
  com "Allowed client protocols: 15.40" e "Weapon proficiencies loaded!". **Não testado em jogo**:
  - 0xBD: manda o fim do cooldown guardado no kv, sem multiplicar pelo percentual do evento nem cortar para `uint32`
    (o percentual nunca foi aplicado ao bloqueio real, `Player:canFightBoss`);
  - 0xB9: último campo 0/1; boss sem 3 etapas é pulado e o contador é escrito depois do laço (máx. 255);
  - 0xD1: looktype 0 vai como `0` + `lookTypeEx` (como o oficial lê); sem visual nenhum mantém o 21 antigo.
- [x] 3. Imagens do rcc que faltam e troca das erradas/recortadas (2026-12-13, seção 6; offline `minijanelas` 7/7 com captura; não testado em jogo)
- [x] 4. Moldura: botões próprios declarados e botão 12×12 com ícone (2026-12-13; offline `minijanelas` 17/17 e
  `containers` 12/12, com captura; não testado em jogo):
  - `header-buttons` na janela e `UIMiniWindow.layoutHeaderButtons` (ordem e espaços do `TibiaSidebarWidget.qml`);
  - `TibiaSidebarButton` (12×12, ícone 8×8 no centro, cor trocável) como `additionalButton` da moldura;
  - filtro e menu da moldura com as imagens oficiais 12×12 (`button-expand-12x12`, `button-contextmenu-12x12`);
  - janelas: Skills e Quest Tracker ("+" e menu), Battle ("+", menu, filtros), Party (menu, filtros), Bestiary e
    Bosstiary Tracker ("+" e menu), Spell List, VIP, Imbuements e Boss Cooldowns (menu), Unjustified Points e Kill
    Tracker (nenhum). Cada uma com a dica oficial; o código que escondia e reposicionava botões saiu dos módulos;
  - sem cadeado em Unjustified Points e Quest Tracker (o oficial não tem): ao entrar, a janela é destravada para
    um cadeado salvo antes não prendê-la;
  - a lupa do container usa o mesmo componente (antes o `icon-size` desenhava o ícone no canto de cima).
  Fica para depois: os 10 analisadores e o bot ainda escondem botões pelo Lua; "Rastreador de abates" (tradução)
  não cabe no cabeçalho.
- [x] 5. Componentes novos da seção 5 e migração das janelas (uma por vez, com suíte offline e ficha). Feitos em
  2026-12-13 (offline `minijanelas` 24/24 e `analyser` 8/8 com capturas; `containers`, `cyclopedia`, `cyclopediaui`,
  `taskboard`, `actionbar` e `progressbar` sem falha; não testado em jogo):
  - [x] `TibiaImbuementInfoCell` no Imbuement Tracker: moldura afundada ou saliente, tempo com contorno nas cores
    oficiais (`#D33C3C` < 1 h, `#F8DB38` 1–3 h, `#BFBFBF` > 3 h; limites e formato `ASSUMED(15.40)`), fonte apertada
    quando não cabe, dica "<nome>\n\nTime remaining: <tempo>", sempre 3 células (as que o item não tem ficam
    invisíveis no lugar);
  - [x] `TibiaQuestTrackerRow` no Quest Tracker: cores `WhiteCaption`/`Dialog`, separador só entre linhas, ícone de
    completa com dica, corte pela largura (antes 24 caracteres), destaque de 5 s na atualização (0xD0 tipo 0), pin
    que leva a quest line ao topo (`ASSUMED(15.40)`: só na sessão), menu "Remove" e "Show in Quest Log", duplo clique
    abre o Quest Log (antes era o clique esquerdo);
  - [x] `TibiaBossCooldownRow` no Boss Cooldowns: criatura 32, nome inteiro cortado pela largura (antes 17
    caracteres), cooldown em `ModifierNegative` e "No Cooldown" em `Dialog`; sem boss liberado, o texto oficial "Only
    bosses that have been killed at least once are displayed." e sem busca; o clique abre o verbete do boss no
    Bosstiary (antes só a aba); menu "Sort by cooldown"/"Sort by name". Continuam: contagem em vez do fim do cooldown
    (`ASSUMED(15.40)`), busca `TextEdit` em vez de `TibiaTextSearchField`, boss com visual de item;
  - [x] `TibiaTrackerRow` no Kill Tracker (substitui o `KillTrackerRow` local): dicas oficiais de Bounty e Weekly
    ("Creature: %1 / Amount: %2 / %3", sem "Completed!"), concluída em green1 `#44AD25`, Weekly expirada mantém as
    linhas com o nome "Expired" e a barra red2. Continua: dica da presa sem Value/Type/extensão;
  - [x] `TibiaCreatureTrackerRow` + `TibiaCreatureUnlockProgress` no Bestiary e no Bosstiary Tracker (substituem o
    `TrackerButton`): barra de 3 etapas de 14 px com 1 px entre elas, número de abates só na do meio, dica por etapa
    "%1 / %2" + " (fully unlocked)", nome cortado pela largura, cursor de mão na linha toda, menu
    `Stop tracking "Nome"`; no modo Bosstiary, o ícone de cooldown do 0xBD (`icon-cooldown-running`/`-finished`, dica
    com o tempo restante, `ASSUMED(15.40)`: o texto oficial do fim não foi achado). Continuam: menu de ordem com
    `ImbuementTrackerMenuOption` (corrigido no mesmo dia, ver abaixo), título cortado em 12 caracteres;
  - [x] `TibiaSpellListRow` na Spell List: destaque `$combobox-selection` (#55808080), textos #F4F4F4/#C0C0C0, setas
    para cima e para baixo, clique direito abre o menu de filtros (saiu o "Show in Magical Archive", que o oficial não
    tem). Continuam (etapa 6): itens oficiais do menu de filtros, 0x2E/0x60, busca;
  - [x] `TibiaSkillEntry` (variantes `Bar`, `Icon`, `Resist`) nas 49 linhas do Skills (saíram `SkillButton`,
    `SkillBar`, `RedPercentPanel` e os outros estilos locais): valor em `ModifierPositive`/`ModifierNegative`/`Dialog`
    pelos tokens (antes `#008b00`/`#b22222`), legenda pisca #F7F7F7→#C0C0C0 quando o valor muda (5 vezes,
    `ASSUMED(15.40)`), barra `TibiaSlimProgressBar` de fundo transparente e borda preta. `TibiaCombatStatBlock` não
    foi preciso: as linhas de Offence/Defence/Misc usam o mesmo `TibiaSkillEntry`. Continuam: cores do XP Gain Rate,
    padding/spacing do QML sem conferir com print;
  - [x] `TibiaBattleListEntry` na Battle List e `TibiaBattleListEntryParty` na Party List (saíram
    `10-creaturebuttons.otui` e `PartyListButton`; a classe continua `UICreatureButton`, que a mira de runa usa):
    22/26 px, caixa 20×20 com a moldura do alvo (atacado, seguido ou sob o mouse; ver opcoes-interface, seção 14), nome #F7F7F7/#C0C0C0/#808080
    (hover, viewport, fora) cortado com dica, caveira, escudo de party (novo na battle list), emblema e ícones à
    direita, faixas de vida <4/10/30/60/95, mana #0000FF 1 px abaixo, fora do alcance as barras cheias em #707070.
    Continuam: brilho de fiendish/líder/minion, viewport aproximado por 8×6 campos (`ASSUMED(15.40)`), cores exatas
    das molduras e da vida (`ASSUMED(15.40)`).
- [x] Ajustes do teste em jogo (2026-12-13, prints do usuário; offline `minijanelas` 26/26):
  - Kill Tracker: a barra fina tinha fundo preto; o `KillTrackerWidget.qml` usa `progressbarBackgroundColor:
    "transparent"` (só a borda preta). Variante nova `TibiaSlimProgressBarTransparent`, usada também no Skills e na
    Battle/Party. A barra agora ocupa a linha até o ícone final de 6 px (5 px de `RowLayout` entre eles; antes 95 px
    fixos);
  - Imbuement Tracker: conferido com `ImbuementTrackerWidget.qml`/`ImbuementInfoLayout.qml` (célula 34, borda 1
    `1pixel-up-frame` vazia e `1pixel-down-frame` com imbuement, tempo no topo); só o espaço entre o item e a 1ª
    célula estava em 2 px (oficial 3). Quais itens aparecem vem do servidor (0x5D);
  - Bestiary/Bosstiary Tracker: o botão de menu com a dica "Show sort options" existe no oficial
    (`bestiary_tracker_options_tooltip`, `requestWidgetConfigurationMenu`) e abre as 5 ordenações
    `bestiary_tracker_sort_*`; o nosso não abria porque o menu usava o estilo `ImbuementTrackerMenuOption`, que não
    existe mais. Agora usa `TibiaContextMenuCheckEntry` com `tr()` (traduções em `pt.lua`).
- [x] 6. Spells: 0x2E/0x60 no cliente e no Canary, filtros oficiais (2026-12-13; offline `minijanelas` com os dois
  pacotes pelo leitor C++; cliente e Canary compilados; não testado em jogo):
  - cliente: lê 0x2E (`parseUnlockedSpells`) e 0x60 (`parseSpellDataModification`; o 96 tinha o nome errado
    `GameServerInventoryImbuements`); `Spells.setUnlockedSpells`/`isUnlocked` e `Spells.setModifications`/
    `getModification` em `gamelib/spells.lua`; o painel usa a mana e os cooldowns alterados (`Cooldown` mostra os
    grupos só quando há grupo);
  - menu de filtros com os 16 itens e textos oficiais, salvo no nó `spelllist` com os nomes do `client.exe`
    (`showRuneSpells`...); "All ..." marca o grupo inteiro; Learnt Spells usa o 0x2E. `ASSUMED(15.40)`: ordem,
    separadores, forma do "All ...", Learnt Spells sem a lista não esconde nada, ordem do enum do 0x60;
  - Canary: `ProtocolGame::sendUnlockedSpells` depois do 0x9F e ao aprender ou esquecer uma magia (igual em
    `canary-main` e no clone do fork; backup em `D:\OT SERVER\backup\spells-0x2E-2026-12-13`). O 0x60 continua sem
    envio.
- [ ] 7. Pacotes "juntos" (0xA0, criatura, 0x8B 14/15, 0xA3, ordem do 0xD0): confirmar no decompilado e mudar cliente e Canary na mesma vez
- [ ] 8. Party List como modo da Battle List (Premium, limite de listas)
- [ ] 9. Roteiro de teste em jogo

## 9. Pontos em aberto: o que foi fechado em 2026-12-14

Pesquisa no `client.exe` 15.40 (Ghidra, endereços entre parênteses), no QML e nos textos oficiais (`qm`).

Teste em jogo (2026-12-14, Canary recompilado com o envio do 0xA1 e `quests.lua` corrigido): tooltip do Magic Level com os níveis por elemento e Quest Tracker com missão e quest certas, aprovados pelo usuário. Os demais itens foram testados offline (suíte `minijanelas`).

| Ponto | Resultado | Situação |
|---|---|---|
| Lista `{u8, s16}` do 0xA1 | `CharacterInfoMagicSkillBoost`: u8 elemento (0 físico, 1 fogo, 2 terra, 3 energia, 4 gelo, 5 sagrado, 6 morte, 7 cura, 8 afogamento, 9 dreno de vida, 10 dreno de mana, 11 agonia; tabela 140629f00) e s16 = nível mágico especializado. O oficial mostra no tooltip do Magic Level: "Additional magic level modifiers:" + "%1 magic level %2%3" (1405b3800) | **fechado**: cliente lê e mostra; Canary manda `getSpecializedMagicLevel` por elemento (precisa recompilar o Canary) |
| Estados 4/5 do VIP | `vipwidget.qml`: 4 usa "VipOnline"/vip_online, 5 usa "VipOffline"/vip_offline | **fechado**: 4 → online, 5 → offline (`normalizeState`) |
| Ordem do 0xD0 | 1º u16 = missão (chave do mapa de rastreio), 2º u16 = linha da quest, nos dois modos (1406af5a0) | **fechado**: cliente lê missão primeiro; Canary `sendUpdateTrackedQuest` corrigido (só Lua, reiniciar o servidor) |
| Tipo do 0x60 | 0 = mana, 1 = cooldown, 2 = cooldown do grupo primário, 3 = do secundário; valor é delta com sinal sobre a base; cada pacote troca a tabela inteira (1406d27e0, 1405a7e50) | **fechado** no cliente; o Canary ainda não manda 0x60 |
| Ordem dos ícones da Battle List | 1406965c0 monta `statusIcons` nesta ordem: ícones da criatura (`CreatureOtherIcons`), summon, guild, party, skull | **fechado**: `battlelistentry.otui` na mesma ordem |
| Lista extra da criatura (0x6A) | `u8 n × u8` vira um conjunto de `u8` passado à criatura (vfunc 0x2f8, 1406e3160); o nome do conjunto não aparece no exe | parcial: layout certo, significado `ASSUMED(15.40)` |
| Filtro do Imbuement Tracker | textos com `%1h`/`%2h` recebem 1 e 3 (1404021f0) | **fechado**: 1 h e 3 h; a borda exata (< ou ≤) segue `ASSUMED(15.40)` |
| Contagem do tempo do imbuement | `TImbuementDurationsStorage` e `TImbuementTrackerWidgetController` não têm cronômetro próprio (não sobrescrevem `timerEvent`) | indício de que o oficial não conta sozinho; `ASSUMED(15.40)` |
| Limite do Bestiary Tracker | `canTrackMoreMonsters` = quantidade `< 0x32` (metacall 140178ce0); texto `monsters_maximum_tracked_monster` | **fechado**: 50; "Track Kills" desativa no 50º e mantém ativo o que já está marcado |
| Horário do Boss Cooldowns | `cooldownEndString` (140349a30): até 1 h → "%1s", "%1min" ou "%1min %2s"; acima → "%1h %2min" até 24 h e "%1d %2h %3min" depois, sem zero à esquerda | **fechado**: `UIBossCooldownRow.formatRemaining` |
| 3 `u16` finais do 0xA0 | componentes do tooltip de XP do oficial (1405b7320): os que sobram são boost do Daily Reward (%), tempo dele e bônus do Calendário | provável, consumidor não achado: `ASSUMED(15.40)`, cliente e Canary seguem sem eles |
| 2º `u32` do 0xA3 | a mensagem vai por um slot virtual (+0xe0, 14024ca0c) sem o consumidor achado | aberto, `ASSUMED(15.40)` |
| Menus montados em C++ (Battle, VIP) | não pesquisado nesta rodada | aberto |
| Party List: o próprio personagem e andares | manual oficial (seção 3.6.3): "no more than 30 fields away from you", sem falar de andar nem do próprio personagem; a origem da distância (+0xb8 do item da lista) não foi achada | aberto, `ASSUMED(15.40)` |

