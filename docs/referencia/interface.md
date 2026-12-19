---
tipo: referencia
status: vivo
area: interface
versao: "15.40"
---

# Interface: OTUI e HTML

Há dois sistemas, ambos geram `UIWidget`.

## OTUI

Sintaxe OTML: indentação com 2 espaços define a hierarquia.

```
StashWindow < MainWindow          // estilo novo herdando de outro
  id: stashWindow
  !text: tr('Supply Stash')       // ! = expressão Lua
  size: 789 544
  @onEscape: onSupplyStashClose() // @ = evento
  &minimizedHeight: 20            // & = campo Lua (e variável OTML)

  Button
    anchors.bottom: parent.bottom
    anchors.right: parent.right
    margin: 8
    $hover !disabled:             // $ = estado
      color: #ffffff
```

- `Nome < Base` declara um estilo; nomes começando com `UI` são classes nativas (C++ ou `corelib/ui`).
- Posicionamento: `anchors.*` (`parent`, `prev`, `next` ou `<id>`) com `margin-*`; ou `layout:` (`verticalBox`, `horizontalBox`, `grid`).
- Variáveis `&nome: valor` + `$nome`: ver `docs/otml-variables.md`. Paleta e medidas em `data/styles/0-tokens.otui` (ver `docs/referencia/design-system.md`); `0-vars.otui` só guarda 5 variáveis antigas.
- Variantes por dispositivo: arquivo `<dispositivo|os>.<nome>.otui` ao lado do original.
- Propriedades aceitas: `ui/uiwidgetbasestyle.cpp`, `uiwidgettext.cpp`, `uiwidgetimage.cpp`.

### API

```lua
local w = g_ui.displayUI('arquivo')           -- na raiz
local w = g_ui.loadUI('arquivo', pai)
local w = g_ui.createWidget('Button', pai)
g_ui.importStyle('arquivo')
w:getChildById('id')
w:recursiveGetChildById('id')
w:show() w:hide() w:destroy()
```

Criação (`UIManager::createWidgetFromOTML`): `Classe.create` → `onCreate` → aplica estilo → cria filhos → `onSetup`.

## Estilos globais (`data/styles/`)

O prefixo numérico define a ordem: `0-tokens` e `0-vars`, `10-*` (botões, labels, painéis, janelas...), `20-*`, `30-*` (miniwindow, minimapa, caixas), `40-*`. Carregados por `client_styles`. `html.css` e `custom.css` valem para telas HTML.

## Molduras e janelas

Padrão visual completo (textos, cores, cards, estados, inconsistências): [13-design-visual](../praticas/design-visual.md).

Imagens oficiais em `graphics_resources.rcc/images/`; as usadas ficam em `data/images/ui/` com o nome original (com hífen).

| Imagem | Uso | `image-border` |
|---|---|---|
| `dialog-frame-borderimage` (oficial) | Diálogos: `TibiaDialog` e os nomes antigos `Window`, `NewWindow`; `WindowPanel`, `FloatingInputWindow`, caixas de mensagem, diálogo do NPC (HTML) | 4, topo 17 |
| `widget-borderimage` | Só mini janelas (painéis do jogo) | 4, topo 15 |
| `2pixel-up-frame-borderimage-dark` | `QtPanel` | 2 |
| `2pixel-up-frame-borderimage-dark-upside-down` | `SmallReversedQtPanel` (afundado) | 2 |
| `2pixel-up-frame-borderimage` + `2pixel-up-header-smoother` (`TibiaFrame2PixelUpFilledWithCaption`) | Bloco com título dentro de diálogos (Blessings, Social, Cyclopedia, Highscores, Imbuing, Wheel, Forge); a antiga `t2pixel-up-frame-borderimage`, não oficial, foi apagada | 2, faixa de 17 |
| `2pixel-up-frame-borderimage` | Bloco em relevo sem título | 2 |
| `1pixel-down-frame` | Caixa afundada (listas, prévias, slots) | 1 |
| `2pixel-up-header-smoother` | Cabeçalho de 17px sobre um bloco em relevo (Prey) | 2, base 1 |
| `1pixel-up-frame`, `2pixel-up-frame-borderimage-upside-down` | Copiadas, pouco uso | |

- Título de diálogo: 17 px; de mini janela: 15 px. `Window` usa `padding-top: 36` (mantido, há telas com margem negativa que dependem dele) e `text-offset: 0 2`.
- Em `MiniWindow` (`TibiaSidebarWidget`) o cabeçalho vem na própria imagem; `miniwindowHeader` existe só como âncora. Ícone e título já estão no componente: a tela dá `caption`/`!caption` e `caption-icon`.
- `window.png`, `window_new.png` e `miniwindow.png` ainda são usados como fundo genérico em Cyclopedia, Highscore, Prey, Proficiency, Taskboard, comércio com NPC e vBot (bordas próprias, não convertidos).
- As cópias com sublinhado (`2pixel_up_frame_borderimage`, `1pixel_down_frame` etc.) foram removidas em 2026-11-30: use os nomes oficiais com hífen.

## Janela de opções (`modules/client_options`)

Moldura do `OptionsMenuDialog.qml`: 685 de largura, menu de 129, conteúdo de 519x470 com margem de 7, separador e botões. Páginas e opções próprias do projeto (idioma, exportar/importar, versão, Repair, Recordings, escalas, andares, auras) continuam; as iguais às do oficial têm o texto, a ajuda e a ordem do QML da página.

- `OptionResetButton` pede confirmação sozinho: a página declara `@onReset` (nunca `@onClick`).
- Peças comuns em `options.otui`: `OptionPage` > `OptionPageColumn` > linhas (`OptionLine`, `UnavailableOptionLine`, `OptionFramedSlider`, `OptionFramedVolume`) ou `OptionGroup` com `OptionCheck`, `OptionSubCheck`, `OptionSlider`, `OptionVolume` e `OptionRow`; embaixo, `OptionResetButton`. A altura sai do conteúdo: não ponha margem nem altura na mão. O id é o nome da opção e `!gui-help` é o texto do "i".
- Slider com `!label` e `unit-symbol` escreve o próprio valor; `setText` em `data_options.lua` só onde o texto não é o valor (escalas e limite de quadros).
- Controls: `styles/controls/general.otui`, com os atrasos e o botão Hotkeys Manager. `keyboardDelay` fica laranja abaixo de 250 ms e vermelho abaixo de 50, com o "i" da mesma cor (`updateKeyboardDelayWarning`).
- Sons (regras e correções em [som/analise.md](../funcionalidades/som/analise.md)): o volume geral vai de 0 ("0 % (off)") a 100, padrão 100; a música tem padrão 50. Com o geral em 0, Battle Sounds e UI Sounds mostram o aviso oficial e o filho `content` fica desativado; cada volume em 0 desativa as suas caixas (`...Channels`). As caixas sob "Spells" e "Console Messages" só ficam desativadas com ela: a marca não muda.
- Título do menu: a tabela `buttons` guarda o nome em inglês e a tela mostra `tr(...)`; `openOptionsCategory` aceita os dois.
- O quadro de ações do mouse vem de `updateMouseHelp` (`options.lua`); ao mudar `processMouseAction` em `game_interface`, atualize os textos.
- "Press CTRL to Drag Complete Stacks" é o inverso da opção `moveStack`.
- `useDefaultKeyDelay`, `keyboardDelay` e `rotateWith{Ctrl,Shift,Alt}` são aplicados por `applyKeyboardSettings` (`game_walk/walk.lua`).
- Menu lateral (`MenuWithSubMenu.qml`): `OptionsCategory` e `OptionsSubCategory`, `TibiaButton` com ícone e texto centrado; categoria aberta tem `22 + 20 por subitem` de altura. Recordings usa o ícone de Misc. por falta de imagem.
- Atalhos: General, Action Bar e Custom usam a mesma página (`styles/controls/keybinds.otui`); `setHotkeyPage` (`keybins.lua`) troca o conteúdo. Action Bar lê e grava por `getActionBarHotkeys`/`setActionBarHotkey` (`game_actionbar/logics/ActionHotkeys.lua`), só a First Key. Custom está vazio, com New Action e Reset desativados.
- Interface: `styles/interface/{interface,HUD,console,gamewindow,actionbars}.otui`. Não há abas Advanced: o que é próprio do projeto fica na página do mesmo assunto.
- Cada id de opção deve existir em uma única página (`setOption` atualiza só a primeira que achar).
- Reset de página: `resetOptions({ ... })`. "Show Messages" é `displayText` e desativa `messageChildren`.
- HUD: o personagem e as outras criaturas têm opções separadas (`player*` e `creature*`; "Show Name/Health" da coluna Other Creatures são `displayNames/displayHealth`). As regras estão em `refreshHud` (`data_options.lua`). Os arcos e o estilo das barras de status ficam aqui; a aba HP/MP Circle foi removida e `game_healthcircle` usa os widgets dessa página (`optionPanel = panels.interfaceHUD`).
- Graphics, Effects, Sound, Misc., Gameplay e Action Bars: `styles/{graphics,sound,misc,interface}/`.  "Auto Chase Off" é `autoChaseOverride`; "Ask Before Buying Products" fica em Misc., como no oficial.
- Opções ligadas em 2026-12-13, com o nome do conjunto oficial (`optionsSet.*` dos `OptionsPage*.qml`) e padrão que mantém o
  comportamento anterior: `askBeforeStowContainerContent`, `askBeforeSortContainerRecursive` e
  `askBeforeMoveContainerContentToManagedContainersRecursive` (confirmações de `game_containers`; o "Do not show this dialog
  again!" desmarca a opção; a do Stow usa os textos `confirm_move_to_stash_*`), `stayLoggedInByDefault` (a mesma
  configuração `staylogged` da caixa "Stay logged in" do login, nos dois sentidos), `openNewPrivateMessagesInNewTab`,
  `showTimestampsSeconds` e `showLinkCopyWarning` (`game_console`: aba própria para quem manda a mensagem privada, hora com
  segundos, e `copyToClipboard` abre o aviso `link_copy_warning_*` antes de copiar texto com `http(s)://` ou `www.`) e
  `alwaysTurnTowardsMoveDirection` (`game_walk`: vira para o piso bloqueado). Padrões supostos, sem fonte oficial: avisos e
  confirmações ligados, segundos e aba nova desligados, virar desligado.
- Caixas de mensagem (`displayGeneralBox` e afins, `corelib/ui/uimessagebox.lua`): largura de 300 a 765 px, a regra do
  `TibiaMessageDialog.qml` (`implicitWidth` 300, máximo 0,75 de `clientMinWidth` 1020).
- Os sliders por fonte de efeito (`spellEffectGroup`) são os usados; `globalEffectGroup` fica escondido.
- Control Buttons (`game_mainpanel/option_control_buttons.otui`): `mainpanel.lua` percorre `optionControlButtonsScrollArea.panel...`; os botões só existem depois do login.
- Reset (com confirmação, só no preset e modo de chat exibidos): em Custom Hotkeys apaga as ações; em Action Bar Hotkeys volta para F1–F12 nos 12 primeiros botões da barra de baixo e remove as demais (`resetActionBarHotkeys`).
- Custom Hotkeys: são os hotkeys de `corelib/keybind.lua` (`Keybind.newHotkey` etc., salvos em `/controls/hotkeys/<preset>.otml`). New Action usa as janelas de `game_actionbar` (`assignCustomSpell/Text/Object`); `assignSpell` e `assignText` aceitam um terceiro argumento `custom`, e as janelas são as mesmas da action bar.
- Desativados, sem implementação: Second Key da action bar, "Use at cursor position" em custom hotkey, Recordings, exportar, importar, Repair, "Always turn towards the direction of movement". Para criar item desativado no menu, use `disabled = true` na tabela `buttons`.

## Checkbox e radio

Oficiais em `graphics_resources.rcc/images/skin/classic/`, 12x12. `data/images/ui/checkbox.png` e `checkboxcircle.png` são tiras 12x36 montadas com elas (desmarcado, marcado, marcado e desativado). Usadas por `CheckBox`, `CheckBoxCircle` e `QtCheckBox` (este também é o `input` checkbox/radio das telas HTML). Imagem própria num subestilo de `CheckBox` precisa ter o terceiro quadro se puder ser desativada.

## Controles que já batem com os oficiais

Comparados pixel a pixel em 2026-11-26; não precisam de troca de imagem:

- Botões (`buttons`, `button` (o antigo `tabbutton_rounded` era a mesma figura), `button-grey-qt`, `button-grey-up/down`): iguais ou quase (bordas diferem no máximo ~5 níveis).
- Seta do select (`combobox_square`), botões e alça da rolagem vertical (`scrollbar_new_vertical`), botões de slider (`scrollbar`): idênticos ou quase.
- `HorizontalQtScrollBar` usa as peças oficiais soltas (`slider-texture`, `slider-button*`, `scrollbar-handle-horizontal`), 12 px de altura; a alça some quando desativado. A antiga tira `scrollbar_new_horizontal` tinha alça e setas espelhadas.
- `slider-size: N` fixa a largura da alça de um `UIScrollBar` (sem isso, a horizontal tem no mínimo 40 px).
- `UIWidget` só restaura, ao sair de um estado (`$disabled` etc.), propriedades que também existam no estilo base: declare o valor base sempre (ex.: `opacity: 1`, `color`).
- Nunca declare `@onSetup` num `UIScrollBar`: substitui o `onSetup` da classe, que liga arrastar, setas e clique. Mínimo e máximo vão no pai (`&minimumScrollValue`, `&maximumScrollValue`).
- `VerticalQtScrollBar` tem 12 px de largura (como botões e alça), trilho `scrollbar-texture-vertical`. O antigo `VerticalScrollBar` (sem "Qt") não mudou.
- Sem equivalente direto: barras de progresso (`progressbar`) e separadores.

Antes de trocar um componente, compare os pixels: a diferença visual costuma estar no estilo (tamanho, cor do texto, layout), não na imagem.

## Janelas Assign Spell / Assign Text (`game_actionbar/otui/assign.otui`)

Desde 2026-12-12 as janelas de atribuição da action bar são OTUI com os componentes `Tibia*` (ver `docs/referencia/catalogo-modulos.md`, "Janelas de atribuição"); o texto abaixo é o histórico das versões em HTML, mantido pelas medidas do print.

Assign Spell tem o bloco **Target Options** (`#aimLabel` + `#aimOptions`, rádios `CheckBoxCircle` num `UIRadioGroup` criados em `showAimOptions`); a seleção na lista vai pelo `onClick` do item, e o campo Parameter mostra o placeholder `"name"` quando a magia aceita parâmetro (`mergeStyle({placeholder=...})`, aspas duplicadas no valor porque o OTML tira as de fora). Medidas de 2026-12-02, conferidas linha a linha contra o print 15.40 (que é a janela 375x646 mais 10 px de jogo em volta): janela 594 px de CSS (646 com a moldura), lista 340, separador do topo com margem 12, separador do Parameter com margem 24. Ver `game_spellaim`.

Medidas tiradas das referências (375x609 e 275x148), usadas pela action bar e pelos Custom Hotkeys. Cuidados do renderizador HTML: `<button>` ignora o `height` do CSS; desde a Fase 4 (2026-12-18) o `html.css` dá ao `button` `padding: 5 5`, mínimo de 43 x 20 e `$button-text`, e o texto escrito entre as tags (`<button>Ok</button>`) vira um nó de texto filho desenhado sempre no alto (os 5 px de cima o põem no meio dos 20 px); botão de tamanho próprio (`<QtButton>` da action bar e dos Custom Hotkeys, com `padding: 0` e `height: 10px`, que resulta em 20 px) zera o `min-width`/`min-height` quando precisa ser menor; `input` usa `box-sizing: border-box` (`data/styles/html.css`): `width`/`height` são o tamanho total do campo, padding incluído; `setTitle` força a cor do título (definir a cor depois). Para conferir, capture a janela e compare pixel a pixel.

Assign Spell segue o print do cliente alvo de 2026-11-28: 13 px entre as linhas (`Verdana Bold-11px-13line`, na prévia e em `SpellPreview`), lista sem fundo próprio, com borda preta em cima; busca, lista, filtro e Parameter terminam na mesma coluna (x=359 na janela) e o X da busca recua 1px (`left: 340px`) para a borda do campo aparecer, ícones recuados 2 px e campo Parameter com fundo sólido mesmo desativado (`:disabled { opacity: 1 }`). Busca 343x21 e Parameter 265x16 (totais, desde o `border-box` de 2026-12-10); confira o `getRect`. `cipsoftFont` escurece a cor (`#ffffff` aparece como `#c0c0c0`).

Assign Object foi a primeira a ter o conteúdo em OTUI dentro da moldura HTML; hoje é `AssignObjectDialog`.

## Listas com scrollbar

Tabela nova: `TibiaTableView` (colunas por `setColumns`, linhas por `addRow`). Lista nova: `TibiaScrollView` ou `scroll-bar: true` na `UIScrollArea` ou no campo de texto (a área cria a própria barra, sem barra irmã no `.otui`; mini janela: `MiniWindowContents` já traz a barra da moldura); ver `docs/referencia/design-system.md`.

Vale para qualquer objeto encostado numa área com borda (barra, botão X etc.): ele recua para a moldura aparecer. A barra fica **dentro** da moldura de 1px, com a borda clara aparecendo à direita dela. Já vem do estilo: `TextList` tem borda direita/inferior `#747474` e `VerticalQtScrollBar` tem margem 1 (topo, direita, base). Use `VerticalQtScrollBar` e não zere essas margens; em painel que não seja `TextList`, use moldura `1pixel-down-frame`. Em HTML, a área com `overflow: scroll` e borda direita recua a barra sozinha (`uihtml.lua`).

## Select

Desativado: terceiro quadro de `combobox_new.png` (moldura normal com seta apagada) e texto `#707070`.

`QtComboBox` e sua lista usam `Verdana Bold-11px`, cor `#c0c0c0` (`data/styles/10-comboboxes.otui`), como na referência.

## Página Screenshots

`game_notifications/templates/screenshot.otui` + `controllers/screenshot.lua`. Misc. → Screenshots só é criada ao entrar no jogo. Usa `OptionPage`, `OptionPageColumn` e `OptionResetButton` de `client_options`; os 17 eventos são `ScreenshotEventCheckBox` criados pelo Lua em duas colunas de layout vertical (`firstColumn` com 8, `secondColumn` com 9), desativadas com a captura automática desmarcada. Opções gravadas na hora com as chaves do `clientoptions.json` oficial (`screenshots<Evento>Enabled`). Gatilhos, nome do arquivo, backlog e atalho: [capturas-de-tela/analise.md](../funcionalidades/capturas-de-tela/analise.md).

## HTML/CSS

Exemplo completo em `modules/game_htmlsample/`; exemplos de flexbox em `docs/exampleHTML_flex/`.

```lua
MeuController = Controller:new()
function MeuController:onInit()
  self.titulo = "Teste"
  self.itens = {}
  self:loadHtml('tela.html')
end
```

```html
<link href="tela.css" />
<html>
  <window placement="center" *title="self.titulo">
    <input type="text" *value="self.nome" />
    <div *visible="self.nome ~= ''">{{self.nome}}</div>
    <ul>
      <li *for="local item in self.itens">{{index}} - {{item}}</li>
    </ul>
    <button onclick="self:unloadHtml()">Fechar</button>
  </window>
</html>
```

| Recurso | Significado |
|---|---|
| `{{ expr }}` | texto reativo |
| `*prop="expr"` | atributo ligado ao controller |
| `*if`, `*visible`, `*for` | condição e repetição |
| `onclick`, `onchange` | eventos em Lua |

Widgets nativos viram tags (`<uicreature *outfit="...">`). Código: `framework/html/` e `ui/uiwidgethtml.cpp`, `uilayoutflexbox.cpp`. O suporte é um subconjunto de HTML/CSS, não um navegador.

## Painéis do jogo

`game_interface` cria a tela principal (mapa + painéis laterais). Janelas encaixáveis usam `MiniWindow`; obtenha o painel com `modules.game_interface.getMainRightPanel()` e funções equivalentes em `gameinterface.lua`.

## Menu de clique direito e inspeção

- `createThingMenu` (`game_interface/gameinterface.lua`) monta o menu do mapa, da Battle List e da Party
  List com o estilo `GameMenu` (`data/styles/20-popupmenus.otui`): linhas de 20px; `fitThingMenu` tira
  separadores sobrando e usa largura = maior opção + maior atalho + 14.
- Ordem: Look, Use, Browse Field | Report Coordinate | ações da criatura | (jogadores) Report Name e
  Report Bot/Macro | Copy Name. NPC tem Talk no lugar de Attack (Alt+clique também conversa).
- Os atalhos mostrados seguem o preset de mouse das Opções: Regular mostra (Shift), (Ctrl) e (Alt); Classic
  Controls não mostra nenhum; Left Smart-Click mostra (Shift) e (Alt), e (Ctrl) só em contêiner no chão.
  O que cada clique faz está em `processMouseAction`; confira os três presets ao mexer ali.
- Menus de nome no chat (`processMessageMenu`) e na VIP (`viplist.lua`): linhas de 19px, largura = maior
  opção + 49.
- Report Coordinate abre a janela de bug report e envia a categoria "mapa" com a posição (0xE6 montado em Lua).
- O Canary só inspeciona o próprio personagem, pela Cyclopedia (`requestCharacterInfo(0, 9)`,
  `modules.game_inspect.inspectOwnCharacter()`); o pacote 0xCE é lido e descartado por ele.
- Sem suporte no servidor, mostram só um aviso: Ask to inspect e Invite to inspect me.
- Denúncias e bugs ficam em `game_bugreport`: `report.lua` (Report Name, Report Statement, Report Bot/Macro e
  Report Text, 3 passos, 545x455, pacote 0xF2) e `bugreport.lua` ("Reporting", 300x317, categorias do Canary, pacote 0xE6), estilos em
  `report.otui`. Os motivos de nome usam os códigos `ReportReason_t`; o motivo escolhido vai no começo do comentário.
- `officialConfirmation` troca a mensagem de confirmação do Canary pelo texto do oficial (chamado em
  `game_textmessage`); se o texto do servidor mudar em `data/events/scripts/player.lua`, ajustar os padrões.
- Parágrafos com linhas de 13px: fonte `Verdana Bold-11-px-lowspace`.
- Janela de inspect (`game_inspect`): clicar num item mostra os dados dele. Os espaços de imbuement vêm das
  linhas `Imbuement Slot N` da descrição (o servidor só envia o ícone dos preenchidos); `empty` mostra o
  espaço vazio.
- Layout em `game_inspect/inspect.otui` (OTUI, não mais HTML): 700x404, medido do oficial; slots de 66px
  com passo de 71, caixa de 450px, linhas de 20px. A janela de um objeto avulso usa as mesmas peças em 482x328
  (posições em `InspectConst.LAYOUTS`).
- Slot vazio: a silhueta de 32px (`/images/inventory/inventory-*`) é desenhada a 64px (`setIconSize`), como no oficial.
- A prévia do outfit é um `UICreature` de 192px com `setSharpScaling(true)` (ampliação 3x sem suavizar).
- A visão de inspeção da Cyclopedia (`character1410.lua`) também abre os itens ao clicar; a mão da arma
  (`InventorySlotLeft`) fica na coluna da esquerda.

## Trade com jogador

- `game_playertrade` (miniwindow 176x100): sua oferta à esquerda, contraproposta à direita, uma única barra de
  rolagem (`offers`). A barra padrão da miniwindow fica escondida. Esperando: aviso e "Cancel"; com a
  contraproposta: "Accept" e "Reject". Textos em `cipsoftFont` branco; nomes longos terminam em "...". O seu nome é alinhado à
  esquerda e o do outro jogador à direita.

## Ferramenta

`modules/dev_otui`: editor/inspetor de `.otui` dentro do cliente. Não carrega sozinho desde a Fase 5 da auditoria: no terminal, `g_modules.ensureModuleLoaded('dev_otui')`.

## Textos e fontes

- Traduções: `tr('...')`, arquivos em `data/locales/` (inclui `pt.lua`).
- Fontes em `data/fonts/`; TTF com `nome|tamanho|contorno|cor` (`config.ini`).
- Codificação de strings: `docs/string-encoding-policy.md`.
- Recuo das linhas quebradas (`text-wrap-indent: <px>`, em OTUI): as linhas criadas pela quebra começam com
  espaços (o número inteiro mais próximo dos pixels pedidos); as que vêm de um `\n` do texto não recuam. Vale
  para `UILabel` e `UITextEdit` com `text-wrap: true`; seleção, cópia e links de palavra seguem o texto original.
  Exemplo: `NpcDialogLabel` (`modules/game_npctrade/styles/npcdialog.otui`, 8 px como o `ChatOutput` oficial).

## Tooltips

Um só para o cliente inteiro (`modules/corelib/ui/tooltip.lua`, também usado pelo atributo `title` do HTML): fundo `#c0c0c0`, borda preta, texto `#3f3f3f` em `Verdana Bold-11px-new`, 4px de folga. Mude as constantes no topo do arquivo; não crie tooltip próprio num módulo.

## Cursores do mouse

Definidos em `data/cursors/cursors.otml` (nome, imagem, hot-spot), carregados por `client_styles`. PNG animado (APNG) é animado no Windows e no X11; macOS e Web mostram só o primeiro quadro.

Os `cursor-*.png` são gerados a partir das tiras originais (fora do git, em `graphics_resources.rcc/cursors`):

```powershell
python tools/make_cursors.py graphics_resources.rcc/cursors --delay 100
```

| Nome | Imagem | Quando aparece |
|---|---|---|
| `default` | cursor-default | padrão |
| `walk`, `attack`, `talk` | animados | chão, monstro, NPC (`MapView::updateMouseCursor`) |
| `containercursor`, `quicklootcursor` | cursor-open, cursor-quick-loot | container, corpo |
| `pointinghand` | cursor-use (animado) | item usável no mapa |
| `target` | cursor-crosshair | "usar com", arrastar |
| `pointerbutton` | cursor-pointinghand | botões e links |
| `horizontal`, `vertical` | cursor-resize-* | bordas redimensionáveis |
| `text`, `window` | textcursor, default_window | campos de texto, cursor nativo |
| `lookcursor`, `reject`, `default-reject`, `target-reject`, `lenshelp`, `resize-diagonal-*` | | carregados, sem uso |

Os cursores do mapa só mudam com a opção "Show Animated Mouse Cursor" ligada.

`highlight-baseplate.png` não é cursor e não é usado.

Os PNG antigos que eram cópias dos `cursor-*` (`default_tibia`, `targetcursor`, `pointinghand`, `horizontalcursor`, `verticalcursor`) foram removidos em 2026-11-30. Outros antigos e diferentes (`attackcursor`, `walkcursor`, `usecursor`...) continuam na pasta, sem referência. O nome `pointinghand` que aparece em `mapview.cpp` e nos estilos é o nome do cursor no `cursors.otml`, não um arquivo.
