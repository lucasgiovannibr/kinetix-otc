---
tipo: analise
status: em-andamento
area: opcoes-interface
versao: "15.40"
---

# Console, Janela do Jogo e Barras de Ação: análise das três páginas de Opções

Análise de 2026-12-15. **Etapas 1 (Barras de Ação), 2 (Mensagens e Console), 3 (Janela do Jogo), 4 (motor), 5
(Auto-Insert New Spells) e 6 (Reset com confirmação) corrigidas no mesmo dia**: ver as seções 11 a 16. As seções 3 a 6 e 8 descrevem o estado de antes da correção. "Offline" = reproduzido no nosso cliente com sessão e
pacotes simulados; "código" = visto só na leitura. **Nada foi testado em jogo.**

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| `recursos-exe-1540/qml/OptionsPageConsole.qml`, `OptionsPageGameWindow.qml`, `OptionsPageActionBars.qml`, `OptionsPageActionBarsShowHideSection.qml` | 15.40 | montagem, ordem e o que desativa o quê |
| `TibiaMenuOptionCheckBox.qml`, `TibiaOptionsPage.qml`, `OptionsMenuDialog.qml`, `TibiaStyle.qml` | 15.40 | linha, botão Reset, janela, medidas |
| `ActionBarButton.qml` | 15.40 | o que cada caixa mostra no botão |
| `client.en.qm` | 15.40 | textos (`optionsmenu_*`, `actionbar_tooltip_*`) |
| `client.exe`: `FUN_1400f9420` (padrões), `FUN_140003410` (nomes) | 15.40 | chaves e valores de fábrica |
| `client.exe`: `FUN_140277070`/`FUN_140277170`, `FUN_140277e50`/`FUN_140278030`, `FUN_140276bd0`/`FUN_140276e20` | 15.40 | ler e gravar cada página |
| `client.exe`: `FUN_14026c630` (`0xB4`), `FUN_14026bcd0` (`0xAA`), `FUN_14026df90` (loot), `FUN_14026dd00` (privada), `FUN_14026db90` (números), `FUN_14026d380` (`0xF3`), `FUN_1406e3940` (`0x93`), `FUN_1405ce4f0` (`0x2E`) | 15.40 | quem obedece a cada opção |
| `pacotes 1540` | 15.40 | bytes |
| [TibiaQA: loot highlight](https://tibiaqa.com/33797/how-to-use-the-loot-highlight-feature) | 2023 | o realce de loot é opcional e fica em Interface > Game Window. Versão anterior, compatível com o QML 15.40 |

Não achei notícia de mudança destas páginas na 15.40; as regras abaixo vêm do próprio cliente.

## 2. Estilo das páginas no oficial

- Janela de 685 px, conteúdo de 470 de altura, Reset no canto inferior direito da página.
- **Cada opção é uma linha solta**, com moldura rebaixada própria de **22 px**, caixa a 5 px da esquerda e "i" à direita.
  Clicar em qualquer ponto da linha marca. Não há grupos nem recuo.
- Espaço entre linhas: **5 px** no Console e **4 px** na Game Window. Com 17 linhas, a Game Window ocupa quase toda a altura.
- Quadros com várias caixas só nas Action Bars (Show e Clear), com um "i" por quadro.
- Reset pede confirmação, e o novo valor só vale ao clicar Ok ou Apply.

| Peça oficial | Nosso componente (usar este) |
|---|---|
| `TibiaMenuOptionCheckBox` | `OptionLine` |
| linha desativada por outra opção | `OptionLine` com `setEnabled(false)`; a marca fica guardada |
| `TibiaFrame1PixelDownWithGuiHelp` | `OptionGroup` com `OptionRow` e `OptionInfo` |
| `TibiaText` + `TibiaComboBox` (150 px) | `OptionText` + `OptionComboBox` |
| `TibiaCheckBox` em linha | `OptionInlineCheckBox` |
| `TibiaButton` marcável (Clear) | `TibiaButton`; falta o estado marcado (afundado) |
| Reset | `OptionResetButton` |
| coluna | `OptionPage` + `OptionPageColumn` |

Os componentes já existem em `modules/client_options/options.otui` e `data/styles/components/`. Nenhuma imagem nova é
necessária: as do design system vêm do `graphics_resources.rcc`.

## 3. Console

Oito opções, nesta ordem. Só filtram o **console**, não a tela.

| # | Opção | Chave oficial | Padrão | Nosso |
|---|---|---|---|---|
| 1 | Show Info Messages | `consoleShowInfoMessages` (0x1D) | ligado | `showInfoMessagesInConsole` |
| 2 | Show Event Messages | `consoleShowEventMessages` (0x1C) | ligado | `showEventMessagesInConsole` |
| 3 | Show Status Messages | `consoleShowStatusMessagesOwn` (0x20) | ligado | `showStatusMessagesInConsole` |
| 4 | Show Status Messages of Others | `consoleShowStatusMessagesOfOthers` (0x1F) | **ligado** | `showOthersStatusMessagesInConsole`, **desligado** |
| 5 | Open New Tabs When Receiving Private Messages | `openNewPrivateMessagesInNewTab` (0x1A) | desligado | igual |
| 6 | Show Timestamps | `consoleShowTimestamps` (0x21) | ligado | `showTimestampsInConsole` |
| 7 | Show Seconds in Timestamps | `consoleShowTimestampsSeconds` (0x22) | desligado | `showTimestampsSeconds` |
| 8 | Show Levels | `consoleShowLevels` (0x1E) | ligado | `showLevelsInConsole` |

- **Seconds** só fica ativo com Show Timestamps marcado.
- Hora e nível valem também para as **linhas já escritas**: o oficial refaz o texto delas (`FUN_14037a880`).
- Privada sem aba: com a opção 5 desligada vai para o Local Chat; ligada, abre a aba de quem escreveu.
- `consoleShowJoinLeaveMessages` (0x1B, ligado) filtra o `0xF3`, mas nenhuma tela oficial mostra essa opção.
- "Hide/Show server messages in this channel" (botão "M" ao lado das abas, **Ctrl+M**, menu da aba) é outra coisa: repete
  na aba o que entra no **Server Log** (`Chat.qml`, `isSubscribedToServerLog`). O Local Chat e o Server Log não têm o botão.

**Só nossas**, fora do oficial: Show Private Messages, Use New NPC Dialog Window, Show Spells in a Separate Channel, Show
Raids in a Separate Channel, Show Highlighted Text Underline e Chat Scrollback.

## 4. Janela do Jogo

Dezesseis caixas e uma lista, todas **ligadas de fábrica**. "Depende" = só fica ativa com Show Messages marcado.

| # | Opção | Chave oficial (`gameWindow…`) | Depende | O que controla | Nosso |
|---|---|---|---|---|---|
| 1 | Show Textual Effects | `ShowTextualEffects` (0x4E) | | números de dano, cura, mana e experiência no mapa | falta |
| 2 | Show Messages | `ShowMessages` (0x44) | | falas no mapa e textos na tela | `displayText` |
| 3 | Show Private Messages | `ShowPrivateMessages` (0x49) | sim | privada na tela | `showPrivateMessagesOnScreen` |
| 4 | Show Potion Sound Effects | `ShowPotionSoundEffects` (0x48) | sim | "Aaaah..." sobre o personagem (modo 52) | falta |
| 5 | Show Spells | `ShowOwnSpells` (0x47) | sim | palavras das suas magias no mapa | falta |
| 6 | Show Spells of Others | `ShowOthersSpells` (0x46) | sim | palavras das magias alheias | falta |
| 7 | Show Hotkey Usage Notifications | `ShowHotkeyUsage` (0x40) | sim | "Using one of 50..." (modo 39) | falta |
| 8 | Show Loot Messages | `ShowLootMessages` (0x43) | sim | loot na tela (modo 31) | `showLootMessagesOnScreen` |
| 9 | Show Loot Highlighting | `ShowLootHighlighting` (0x42) | | brilho nos corpos que têm loot | falta a opção; o brilho já é desenhado |
| 10 | Show Boosted Creature | `ShowBoostedCreature` (0x3E) | sim | modo 49 | falta |
| 11 | Show Offline Training Progress | `ShowOfflineTraining` (0x45) | sim | modo 50 | falta |
| 12 | Show Store Notifications in Combat | `ShowStore` (0x4B) | sim | modo 51 | falta |
| 13 | Show Combat Frames | `combatShowFrames` (0x3F) | | moldura temporizada (`0x93` tipo 1) | falta |
| 14 | Show PvP Frames | `combatShowPvpFrames` (0x4A) | | moldura PvP (`0x93` tipo 2) | `showPvpFrames` |
| 15 | Show Melee Attack Animation | `ShowAttackAnimation` (0x3D) | | golpe no alvo (`0x93` tipo 3) | `showAttackAnimation` |
| 16 | Show Info Banner | `ShowInfoBanner` (0x41) | | faixa de eventos; desligar **fecha a que está aberta** | `showInfoBanner` |
| 17 | Mark Target Visually: | `gameWindowShowTragetFrame` (0x4C, escrito assim) e `ShowTargetHighlight` (0x4D) | | Frame & Highlight, Frame Only, Highlight Only, None | falta |

- As opções de mensagem só escondem da **tela**. O console continua recebendo.
- O realce do alvo pinta a própria criatura (atacada ou seguida). Na Battle List, a moldura aparece se Frame **ou**
  Highlight estiver ligado.
- As quatro **escalas** (HUD, informações, mensagens, mensagens animadas) são do projeto; não existem no oficial.

## 5. Barras de Ação

| # | Opção | Id oficial | Padrão | Nosso |
|---|---|---|---|---|
| 1 | Quadro Show: Bottom, Left, Right x All, Bar 1, Bar 2, Bar 3 | 0x03 a 0x0E | os três All **ligados**; só Bottom 1 ligada | All da esquerda e da direita **desligados** |
| 2 | Show Assigned Hotkey for Action Button | 0x14 | ligado | `showAssignedHKButton` |
| 3 | Show Amount of Assigned Objects | 0x11 | ligado | `showHKObjectsBars` |
| 4 | Show Spell Parameters | 0x15 | ligado | `showSpellParameters` |
| 5 | Show Graphical Cooldown | 0x13 | ligado | `graphicalCooldown` |
| 6 | Show Cooldown in Seconds | 0x12 | ligado | `cooldownSecond` |
| 7 | Show Action Button Tooltip | 0x0F | ligado | `actionTooltip` |
| 8 | Auto-Insert New Spells | 0x10 | ligado | **falta** |
| 9 | Quadro Clear: Bottom, Left, Right x Bar 1, 2, 3 | não é salvo | | `clearBottomBar1` etc. |

- **All desmarcado** some com as três barras do lado. As caixas das barras ficam apagadas, mas **continuam clicáveis**.
- **Clear** é um botão que fica afundado: a barra só é limpa ao clicar **Ok** ou **Apply**, e dá para desistir. As teclas
  continuam nos botões; só saem pelo menu de contexto.
- **Auto-Insert**: ao chegar uma magia nova no `0x2E`, se ela não está em nenhuma barra, entra no primeiro botão livre,
  voando até ele (625 ms), com destaque até o mouse passar em cima.
- No botão: tecla em cima à direita, quantidade embaixo à direita (curta, até 999k), parâmetro centrado embaixo, recarga
  como um relógio e o número no centro. Sem nenhuma das duas opções de recarga, a contagem não corre.
- A dica some ao pressionar ou arrastar. Campos: Action, Amount, Formula, Hotkeys, Auto sent, Passive Ability, mana e cooldown.

"Clear All Bars" é só nosso.

## 6. Mensagens: modo x opção

`0xB4` (MESSAGE), `FUN_14026c630`. "Sempre" = nenhuma opção do console filtra. Na tela, tudo depende também de Show Messages.

| Modo | Nome | Console no oficial | Tela no oficial | Nosso (offline) |
|---|---|---|---|---|
| 17 | Login | Event | sim | igual |
| 18, 20 | Admin, Game Highlight | sempre | sim, vermelho | igual |
| 19 | Game | Event | sim | igual |
| 21 | Failure | nunca | sim | igual |
| 22, 32 | Look, Trade | Info | sim, verde | igual |
| 23, 24, 25, 26 | dano dado, recebido, cura, experiência | Status | número no mapa | igual |
| 27, 28, 29 | os mesmos, dos outros | Status of Others | número no mapa | igual |
| 30 | Status | Status | sim | igual |
| 31 | Loot | Info, **ou sempre se o canal Loot estiver aberto** | Show Loot Messages | o canal aberto não é levado em conta |
| 33, 35 | Guild, Party | **no canal do `u16`** | não | vai ao Server Log, filtrado por Status |
| 34 | Party Management | **no canal do `u16`** | sim, verde | vai ao Server Log, filtrado por Info |
| 38, 44 | Report, aviso geral | sempre | sim | filtrado por Event |
| 39 | Hotkey Use | Info | Show Hotkey Usage | sem opção de tela |
| 43 | Mana | Status | número no mapa | **não aparece no console** |
| 48 | Server Log (nosso "Attention") | sempre | **não** | aparece na tela e é filtrado por Event |
| 49, 50, 51 | Boosted, Offline Training, Store | sempre | cada um com sua opção | filtrados por Event; tela sem opção |
| 54 | sem nome confirmado | nunca | sim, branco | **modo desconhecido: perde o resto do pacote** |

Cores oficiais: amarelo `#F0F000`, verde `#00F000`, vermelho `#F86060`, laranja `#FF6600`, azul `#A0A0FF`, azul-claro
`#60F8F8`, branco `#F0F0F0`, destaque de canal `#F0B400`.

`0xAA` (TALK), `FUN_14026bcd0`:

| Modo | Nome | Console | Mapa ou tela | Nosso |
|---|---|---|---|---|
| 1, 2, 3 | Say, Whisper, Yell | sim | Show Messages | igual (offline) |
| 4 | Private From | sim | Show Private Messages e Show Messages | ignora Show Messages (offline) |
| 9 | Spell | **sim** | Show Spells ou Show Spells of Others | **não vai ao console** (offline); sem opção |
| 36, 37 | Bark (monstros) | não | Show Messages | igual (offline) |
| 52 | Potion | não | Show Potion Sound Effects | **nunca aparece** (offline) |
| 53 | Bark com registro (nome provável) | sim | Show Messages | **modo desconhecido: perde o resto do pacote** (offline) |

## 7. Bytes

As páginas **não enviam nada** ao servidor: tudo é guardado no computador. Estes são os pacotes que elas filtram.

| Pacote | Bytes depois do opcode |
|---|---|
| `0xB4` MESSAGE | `u8` modo; 6, 33, 34, 35: `u16` canal; 23, 24, 27: posição, `u32` valor, `u8` cor, `u32` valor, `u8` cor; 25, 28, 43: posição, `u32`, `u8`; 26, 29: posição, `u64`, `u8`; `string` |
| `0xAA` TALK | `u32` id da fala, `string` nome, `u8` só se id ≠ 0, `u16` nível, `u8` modo, posição (falas no mapa) **ou** `u16` canal (7, 8, 14), `string` |
| `0x93` CREATUREMARKS | `u32` criatura, `u8` tipo, `u8` valor se tipo 1 a 3 |
| `0xF3` CHANNELEVENT | `u16` canal, `string` nome, `u8` evento (0 entrou, 1 saiu; 2 a 4 sem texto no oficial) |
| `0x2E` UNLOCKEDSPELLS | `u16` quantidade, `u16` id de cada magia |
| `0xA4`, `0xA5`, `0xA6` | recarga: `u16` magia e `u32` ms; `u8` grupo e `u32` ms; `u32` ms |
| item com container | byte de bits; **valor 4 = corpo com loot** (Show Loot Highlighting) |

**`0x93` tipo 3 é a animação de ataque.** O servidor manda o golpe: valores 1 a 6 viram os efeitos `0x130`, `0x131`,
`0x132`, `0x135`, `0x133` e `0x134` (304, 305, 306, 309, 307, 308), virados para o alvo. Isto responde à pergunta em aberto
da [análise da animação](../animacao-de-ataque/analise.md): quem dispara é o **servidor**, não o cliente.

**Canary local** (só leitura): tem os modos 17 a 52 do `0xB4`, o `0x2E`, o `0xF3` e o `0x93` tipos 1 e 2. **Não manda o
tipo 3.** Os modos 53 e 54 não existem na lista dele.

## 8. Erros encontrados

### Graves: a opção não faz o que diz, ou algo se perde

| # | Página | Erro | Visto em |
|---|---|---|---|
| E1 (corrigido) | Barras | **Tecla e parâmetros voltam a aparecer ao entrar no jogo**, mesmo desmarcados: a opção só muda os botões que já existem (`updateVisibleOptions`) | offline |
| E2 (corrigido) | Barras | **Show Action Button Tooltip não faz nada**: a dica aparece igual (`setupButtonTooltip` não lê a opção) | offline |
| E3 (corrigido) | Barras | **Limpar barra apaga na hora e sem perguntar**; "Clear All Bars" também. Cancelar não desfaz | offline (uma barra), código (todas) |
| E4 (corrigido) | Janela | **Show Messages desmarcado não esconde os textos da tela** (look, eventos, status, loot, privada). Só somem as falas do mapa | offline |
| E5 (corrigido) | Janela | Show Messages apaga também os **números de dano, cura e experiência**, que são de outra opção (Show Textual Effects) | código |
| E6 (corrigido) | Console | **Show Private Messages desmarcada não esconde nada**: abre uma aba nova, como a opção seguinte | offline |
| E7 (corrigido) | Mensagens | Modos **53** (`0xAA`) e **54** (`0xB4`) quebram a leitura: o resto do pacote se perde | offline |
| E8 (corrigido) | Mensagens | O texto da **poção** ("Aaaah...") nunca aparece no mapa | offline |
| E9 (corrigido) | Janela | `0x93` tipo 3 desenha um **quadrado** na criatura, não o golpe. A animação atual é deduzida do texto do dano, com no máximo um golpe a cada 1,5 s | código |
| E10 (corrigido) | Janela | **11 das 17 opções estão indisponíveis**: dez caixas e a lista do alvo | offline |

### Médios: regra ou valor diferente

| # | Página | Erro | Visto em |
|---|---|---|---|
| E11 (corrigido) | Barras | Falta **Auto-Insert New Spells** | offline |
| E12 (corrigido) | Mensagens | Guild, Party e Party Management vão ao Server Log; o número do canal é lido e jogado fora | offline |
| E13 (corrigido) | Mensagens | Magias faladas não vão ao console | offline |
| E14 (corrigido) | Mensagens | Mana (43) não vai ao console; Server Log (48) aparece na tela; 38, 44, 48, 49, 50 e 51 somem com Show Event Messages | offline |
| E15 (corrigido) | Console | Show Seconds continua ativo com Show Timestamps desmarcado | offline |
| E16 (corrigido) | Console | **Resetar** esquece Open New Tabs e Show Seconds | offline |
| E17 (corrigido) | Console | Hora e nível não mudam nas linhas já escritas | código |
| E18 (corrigido) | Console | Show Status Messages of Others desligada de fábrica; o oficial liga | código |
| E19 (corrigido) | Barras | All da esquerda e da direita desligados de fábrica; e as barras não podem ser marcadas com All desmarcado | código |
| E20 (análise corrigida) | Console | "Hide/Show server messages" já repetia o Server Log na aba, como no oficial, e não esconde entradas e saídas. Faltavam o botão e o Ctrl+M | QML |
| E21 (corrigido) | Janela | Show Info Banner desligado não fecha a faixa aberta | código |
| E22 (corrigido) | Janela | O loot valioso ignora Show Loot Messages | código |
| E23 (corrigido) | Todas | Reset vale na hora e não pede confirmação | código |

### Textos e visual

| # | Página | Erro | Visto em |
|---|---|---|---|
| E24 (corrigido) | Janela | Ordem e montagem diferentes: quadros e recuo no lugar de linhas soltas | offline |
| E25 (corrigido) | Barras | O parâmetro vira `"...`: o corte em 4 letras não deixa nada legível | offline |
| E26 (corrigido) | Barras | Dica do botão montada em inglês fixo, alinhada com espaços, sem tradução | código |
| E27 (corrigido) | Barras | Ajuda do quadro Clear não é a oficial | código |
| E28 (corrigido) | Mensagens | Quatro cores um pouco diferentes (verde, vermelho, laranja, destaque de canal); entrada e saída de canal em laranja, no oficial é branco | código |
| E29 (corrigido) | Console | Três opções que o oficial não tem aparecem apagadas (NPC, magias e raids) | QML |

## 9. Ordem de correção sugerida

| Etapa | O que | Erros | Recompila? |
|---|---|---|---|
| 1 (**feita**) | Barras: opções que se perdem, dica, parâmetro, limpar com Ok/Apply, padrões | E1, E2, E3, E19, E25, E26, E27 | Não |
| 2 (**feita**) | Mensagens e Console: tabela da seção 6, privada, segundos, Reset, canais, cores | E6, E8, E12 a E18, E20, E22, E28, E29 | **Sim** (E12 e o texto do mapa) |
| 3 (**feita**) | Janela do Jogo: página no formato oficial; filtros de tela e de magias; banner | E4, E10 (mensagens), E21, E24 | Não |
| 4 (**feita**) | Motor: modos 53 e 54, números separados das falas, molduras de combate e do alvo, brilho de loot, `0x93` tipo 3 | E5, E7, E9, E10 (resto) | **Sim** |
| 5 (**feita**) | Auto-Insert New Spells, com o voo e o destaque | E11 | Não |
| 6 (**feita**) | Reset com confirmação, em todas as páginas de Opções | E23 | Não |

Decisões para o usuário:

- **Show Private Messages (Console)**: removida na etapa 2; não existe no oficial e se confundia com a opção de abas.
- **Escalas**: foram para a página **Interface** na etapa 3. A sugestão era Gráficos, mas lá não sobra altura.
- **Clear All Bars**: ficou como extra e agora só marca as nove barras; quem limpa é o Ok ou o Apply.

Na etapa 4, a animação de golpe oficial depende do servidor. Sem o tipo 3 no Canary, é preciso manter a atual.

## 10. O que não foi confirmado

- Nomes dos modos 53 e 54: `BARK_LOGGED` e `ACHIEVEMENT` existem no `client.exe`, mas a ligação com os números é dedução.
- O que o oficial faz com a mensagem de um canal **fechado** (modos 6, 33, 34 e 35). A nossa vai ao Server Log.
- Onde o `client.exe` consulta Show Loot Highlighting: não achei o ponto. A ajuda e o valor 4 do Canary indicam o corpo com loot.
- A espessura das molduras no mapa (usamos 2 px cada) e a posição do texto do modo 54 na tela.

## 11. Etapa 1: o que foi corrigido (2026-12-15)

| Erro | Correção | Onde |
|---|---|---|
| E1 | As duas opções são aplicadas sempre que o botão é montado | `applyButtonOptions` |
| E2, E26 | Dica no formato oficial (`FUN_140313d20` e `FUN_1403168e0`), traduzida; some com a opção desligada | `setupButtonTooltip`, `g_tooltip.displaySpecial` |
| E3 | Os botões de limpar ficam afundados; Ok, Apply ou Enter limpam, Cancelar desiste | `OptionClearBarButton`, `saveOptions`, `hide` |
| E19 | Os três All ligados de fábrica; barras apagadas, mas clicáveis, com All desmarcado | `OptionBarCheckBox`, `data_options.lua` |
| E25 | Parâmetro cortado pela largura do botão, como foi digitado, sem as aspas | `setParameterText` |
| E27 | Texto de ajuda oficial | `actionbars.otui` |
| extra | Desmarcar All regravava as barras como desligadas: a escolha se perdia ao reabrir o cliente | `ApiJson.setBarVisibility` |
| extra | Barras mudadas na tela de login não valiam ao entrar no jogo | `configureActionBar` |

Formato da dica: "Action Button 1.01" (número com dois dígitos) e uma tabela com o rótulo à direita e 5 px até o valor.

| Ação | Linhas |
|---|---|
| Magia | Action, Formula, Cooldown (`%1s`, `%1min`, `%1min %2s`), Mana (0 = Variable), Soul Points se não for 0, Hotkeys |
| Texto | Action (`Say "..."`), Auto sent, Hotkeys |
| Objeto | Action, Amount, Hotkeys. Runas não mostram mana nem cooldown |
| Passiva | Passive Ability, Hotkeys |
| Vazio | Action: None, Hotkeys |

Quem já usava o cliente mantém os valores gravados: os padrões novos valem para instalação nova ou para o Reset.
Testado offline: suítes `actionbar` (24) e `options` (41), sem falhas. Nada testado em jogo.

## 12. Etapa 2: o que foi corrigido (2026-12-15)

| Erro | Correção | Onde |
|---|---|---|
| E6, E29 | Saíram Show Private Messages e as três opções apagadas. Privada sem aba: Local Chat, ou aba nova com a opção ligada | `console.otui`, `addPrivateText` |
| E8 | Poção ("Aaaah...") aparece no mapa, em laranja | `onTalk`, `StaticText::compose` |
| E12 | O `u16` do canal chega ao Lua: Guild e Party saem no canal, sem texto na tela; Party Management, no canal e na tela | `parseTextMessage`, `g_game.onTextMessage`, `displayMessage` |
| E13 | Magia vai ao Local Chat, em amarelo, e ao mapa como "Nome casts:" (volume 4 de `FUN_14061bfb0`) | `SpeakTypes`, `StaticText::compose` |
| E14 | Mana com Show Status; 38, 44, 48 a 51 sempre no console; 48 fora da tela | `MessageTypes` |
| E15 a E18 | Segundos apagados sem a hora, com a marca guardada; Reset completo; hora e nível refazem as linhas escritas, também no painel de leitura e na janela do NPC; Others ligado de fábrica | `data_options.lua`, `refreshLines` |
| E20 | Botão "M" oficial ao lado das abas e atalho Ctrl+M | `serverMessagesButton`, `toggleServerMessages` |
| E22 | Loot valioso obedece a Show Loot Messages; canal Loot aberto recebe tudo, mesmo sem Show Info | `displayMessage` |
| E28 | Cores do `client.exe`; entrada e saída de canal em branco, com o texto oficial ("has entered the channel.") | `TextColors`, `ChannelEventFormats` |
| extra | Com a guild aberta (canal 0 no Canary), a fala comum saía na aba da guild | `onTalk` |
| extra | "Copy Message" de um loot copiava os códigos de cor | `bindMessageLabel` |

**Canary**: manda as mensagens de party (34 e 35) com canal **0**, que é o da guild. O cliente ignora esse 0 e escreve no
Server Log. Para saírem no canal da party, o servidor precisa mandar o canal 1.

**Executável**: o novo é necessário para E12, "casts:" e a cor da poção. O anterior está em
`backup-exe/2026-12-15-mensagens-console/`. Com ele, Guild e Party continuam no Server Log.

Quem já tinha Show Status Messages of Others gravada como desligada continua assim até marcar ou usar o Reset.
Testado offline: suítes `console` (15), `options` (41), `npcdialog` (86), `sounds` (39), `actionbar` (24) e `hudmap` (20,
com o texto no mapa), sem falhas. Nada testado em jogo.

## 13. Etapa 3: o que foi corrigido (2026-12-15)

| Erro | Correção | Onde |
|---|---|---|
| E4 | Show Messages desligada esconde falas do mapa e textos da tela; o console continua recebendo | `isShownOnScreen` (`game_textmessage`) |
| E5 | Show Messages não mexe mais nos números de dano, cura e experiência. A opção própria deles (Show Textual Effects) fica para a etapa 4 | `displayText` |
| E10 | Sete opções novas: Potion Sound Effects, Spells, Spells of Others, Hotkey Usage, Boosted Creature, Offline Training e Store. Só ativas com Show Messages, e a marca é guardada | `ScreenOptions`, `SCREEN_MESSAGE_OPTIONS` |
| E21 | Desligar Show Info Banner fecha a faixa aberta, com a animação, e descarta as que esperavam | `closeInfoBanners` |
| E24 | Dezesseis linhas com moldura e a lista do alvo, na ordem do QML, a 4 px uma da outra; escalas na página Interface | `gamewindow.otui`, `interface.otui` |

Continuam apagadas, à espera da etapa 4 (motor): Show Textual Effects, Show Loot Highlighting, Show Combat Frames e Mark
Target Visually.

`ASSUMED(15.40)`: descartar as faixas que esperam na fila; no oficial só se viu que a aberta fecha. O modo 51 também é usado
pelo Canary nas compras e trocas com NPC: Show Store Notifications in Combat esconde essas mensagens da tela.

Testado offline: suítes `console` (20), `options` (41), `npcdialog` (86), `sounds` (39), `actionbar` (24), `hudmap` (20) e
`pvp` (11), sem falhas. Nada testado em jogo. Não precisou de executável novo.


## 14. Etapa 4: o que foi corrigido (2026-12-15)

Precisou de executável novo (o anterior está em `backup-exe/2026-12-15-molduras-motor/`).

| Erro | Correção | Onde |
|---|---|---|
| E5 | Show Textual Effects liga e desliga só os números de dano, cura e experiência; as falas não dependem mais dela | `Map::addStaticText`, `showTextualEffects` |
| E7 | Modo 53: fala no mapa e linha no Local Chat. Modo 54: texto branco na tela, nunca no console. O resto do pacote não se perde mais | `MessageBarkLogged`, `MessageScreenOnly` |
| E9 | `0x93` tipo 3 desenha o golpe oficial (304 a 309) na criatura, virado a partir do seu personagem. Depois do primeiro, o golpe deduzido do texto do dano para, até o próximo login | `g_game.onMeleeSwing`, `attackanimation.lua` |
| E10 | Show Combat Frames, Show Loot Highlighting e Mark Target Visually funcionam; mudar a opção vale na hora, também para os corpos já no chão | `Creature::drawFrames`, `AttachedEffect`, `markTarget` |
| novo | Golpes seguidos: o relógio do primeiro apagava a moldura de combate do segundo. Agora cada golpe reinicia o segundo inteiro | `Creature::addTimedSquare` |

Regras lidas no `client.exe` 15.40:

- **Três molduras, uma dentro da outra**, de fora para dentro: alvo, PvP, combate (`FUN_1405cd650`; `frameColorsOuterToInner` no
  QML da Battle List). A de combate dura 1 s (`FUN_140297b00`).
- **Cor do alvo** (`FUN_1405b2530`): atacado `#FF0000`, seguido `#00FF00`, só sob o mouse `#FFFFFF`; atacado sob o mouse `#FF8080`,
  seguido sob o mouse `#80FF80`. É **uma** moldura, não três empilhadas: a nossa Battle List foi corrigida.
- **Realce** (shader `worldmap-highlight`, `FUN_140e5d410`): mistura a cor na criatura, vermelho `#FF0000` no atacado e verde
  `#00FF00` no seguido. Transparência: `(sen(ms / 100) x 0,15 + 0,65) x 0,75`, de 0,375 a 0,6.
- A Battle List mostra a moldura com Frame **ou** Highlight (`FUN_1406952f0`); o mapa, só com Frame.

`ASSUMED(15.40)`: 2 px por moldura no mapa; laranja na linha do modo 53; centro da tela no modo 54.

**Ainda diferente:** a Battle List oficial mostra também as molduras PvP e de combate dentro da do alvo. A nossa só as mostra no mapa.

**Depende do servidor:** o Canary local não manda o `0x93` tipo 3 nem os modos 53 e 54.

Testado offline: suítes `console` (22), `hudmap` (24), `options` (41), `minijanelas` (31), `npcdialog` (86), `sounds` (39),
`actionbar` (24) e `pvp` (11), sem falhas; molduras, realce, brilho e golpe conferidos nas capturas da `hudmap`. Nada testado em jogo.

## 15. Etapa 5: Auto-Insert New Spells (2026-12-15)

Só Lua e OTUI: `modules/game_actionbar/logics/AutoInsertSpells.lua`, opção `autoInsertSpells` (ligada de fábrica).

Regras do `client.exe` 15.40 (`FUN_1405ce4f0`, `FUN_14030d9b0`) e do `ActionBarButton.qml`:

- A magia não entra se já estiver em **qualquer** barra, mesmo escondida ou dentro de um multi-action.
- Ordem das barras: 1 de baixo, 1 da esquerda, 1 da direita; depois as três barras 2; depois as três barras 3 (tabela em
  `14248ac40`: 1, 4, 7, 2, 5, 8, 3, 6, 9). Barra **bloqueada** é pulada. Só contam os botões que estão à vista.
- Sem botão livre, nada acontece: sem aviso e sem nova tentativa.
- Voo: sai do meio da janela do jogo, a 10% da base, em arco de 120 px, por 625 ms; começa 30% maior e transparente
  (aparece em 300 ms) e, ao chegar, dá um pulo (100 + 160 ms). O botão fica vazio enquanto isso.
- Moldura dourada (`TibiaRectangleHighlight`) até o mouse passar. Magia premium em conta grátis entra sem moldura.

**O que é "magia nova".** No oficial, o `0x2E` traz só as recém-aprendidas: cada id do pacote é tratado como novo
(`FUN_1406e40d0`). O Canary manda a lista inteira no login e a cada mudança, sem olhar o nível. Por isso o nosso cliente
compara: a primeira lista da sessão não insere nada; depois, é nova a magia que aparece na lista **e** cujo nível o personagem
já tem. Subir de nível também libera as que estavam esperando. Uma magia só é nova uma vez por sessão.

A notícia oficial, lida num espelho ([TibiaRoute](https://tibiaroute.com/news/Changes-Balancing-and-Fixes-8675-FW2f), sem data na
página), diz o mesmo: magias antes compradas se liberam sozinhas ao subir de nível e vão para a barra se houver espaço.

**Corrigido junto:** o painel das barras de baixo começava 1 px embaixo do divisor e cortava a linha de cima da moldura. Ele
desceu 1 px, e o `tabBar` das barras não recorta mais o que passa do botão.

`ASSUMED(15.40)`: barras escondidas não recebem magia. **Diferente:** com a dica do botão desligada, a nossa moldura também
some ao passar o mouse; no oficial ela só some quando a dica aparece.

Testado offline: suítes `actionbar` (34), `hudmap` (26), `options` (41), `console` (22), `minijanelas` (31) e `npcdialog` (86), sem
falhas; voo e moldura conferidos nas capturas da `hudmap`. Nada testado em jogo.

## 16. Etapa 6: Reset com confirmação (2026-12-15)

Só Lua e OTUI. Regra do `client.exe` 15.40 (`FUN_14045a4f0`, botões em `FUN_14021fd20`):

- Clicar em Reset abre a caixa **Reset Options**, com **Ok** à esquerda e **Cancel** à direita. Enter vale Ok; Esc vale Cancel.
- Texto: "You are about to reset all options in the current section to their default value.", linha em branco e "To confirm
  these changes, click on "Ok" below."

Está no componente `OptionResetButton` (`options.otui`) e em `requestReset` (`options.lua`). A página só declara o que
fazer em `@onReset`; `@onClick` na página pularia a pergunta. Vale para as 16 páginas com Reset, também Screenshots, Control
Buttons e Hotkeys. As Opções continuam abertas atrás da caixa.

**Diferenças:**

- No oficial, o padrão só vale depois de sair das Opções com Ok ou Apply, e o texto avisa isso. No nosso cliente toda opção
  vale na hora, então o Ok da caixa já aplica e essa frase ficou de fora.
- Nas Hotkeys, o oficial volta as três listas de uma vez. Nós resetamos só a lista aberta, e o aviso das listas Custom e Action
  Bar diz qual preset e modo de chat são afetados. Lista Custom vazia não pergunta nada.
- "Reset All Options", da página Help, não foi feito.

**Corrigido junto:** "Enchant Staff" dividia o id 92 com "Conjure Wand of Darkness" em `spells.lua`, e o Auto-Insert podia pôr a
magia errada na barra. Ela não existe no `spells.json` oficial e saiu da lista. O Canary ainda tem as duas com o id 92.

Testado offline: suítes `options` (43), `actionbar` (35), `hudmap` (27), `console` (22), `sounds` (39), `screenshots` (21),
`minijanelas` (31) e `cyclopediaui` (17), sem falhas; caixa conferida na captura em português. Nada testado em jogo.

## 17. Fase 4 da auditoria de 2026-12-17: console, Exiva, troca, VIP e Frame Rate Limit (2026-12-18)

Testado **offline**: a suíte `fase4_console_social_opcoes` rodou em 2026-12-18 com 29 casos, sem falha, incluindo a
migração do Frame Rate Limit salvo (501 ou 0 viram a caixa marcada; acima de 200 vira 200). Nada em jogo.

| Item | O que mudou | Fonte |
|---|---|---|
| 05-14 | O chat guarda **1000 linhas** por aba (antes 100): `MAX_LINES` do `game_console` e o padrão de `consoleMaxLines`. Quem tinha o 100 salvo (o antigo padrão, salvo na primeira abertura) passa uma vez para 1000 (`consoleMaxLinesRevision`). A suíte mede e grava no log o tempo de encher 1005 linhas e de abrir a aba. | `client.exe` 15.40, `CHAT/maxChatBacklogLength` = 1000 |
| 13-N1 | "Frame Rate Limit:" vai de **10 a 200** e só a caixa "No Frame Rate Limit" desliga o limite (a caixa virou a opção `noFrameLimit`, ligada de fábrica como antes). O controle fica desativado com a caixa marcada e guarda o valor. O texto é o oficial (sem "fps" e sem "off") e ganhou a ajuda oficial. Valores salvos do slider antigo: 501 vira a caixa marcada; acima de 200 vira 200. | `OptionsPageGraphics.qml` l.204-216; `client.en.qm` `optionsmenu_framerate_limit`, `_help` |
| 15-4 | Cores da tabela de atalhos lidas de estilos com tokens (`KeybindColor*` em `styles/controls/keybinds.otui`); a cor azul do atalho de objeto continua do projeto (`ASSUMED(15.40)`). | `OptionsPageHotkeys.qml` l.377-390 |

Os demais itens do grupo (Exiva, troca, VIP e abas do chat) estão na ficha de cada tela e no resultado da Fase 4 da
auditoria. A suíte `options` passou com a regra nova (2026-12-18).
