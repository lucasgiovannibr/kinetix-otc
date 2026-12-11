---
tipo: referencia
status: vivo
area: interface
versao: "15.40"
---

# Design system

Começado em 2026-12-10. O padrão visual do projeto em três camadas: **tokens** (valores), **componentes** (controles prontos) e **telas** (só montam componentes). A fonte de tudo é o cliente oficial 15.40, não a nossa preferência.

## 1. De onde vêm os valores

O oficial já tem um design system: o `TibiaStyle.qml`, um arquivo único de cores, fontes e medidas, e cerca de 100 componentes `Tibia*` (`TibiaButton`, `TibiaTextField`, `TibiaCheckBox`, `TibiaFrame1PixelDown`...). Os dois estão no QML compilado dentro do `client.exe`:

- `TibiaStyle.qml`, já extraído: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\TibiaStyle.qml`.
- Os componentes: `D:\OT SERVER\PARSE-CLIENT\ghidra-scripts\qml_unidade.py` (procurar a unidade pelo nome do componente e ler propriedades e expressões).

Regra: valor novo só entra no design system se vier daí. Medida que só uma tela usa fica na tela.

## 2. Camadas e pastas

| Camada | Onde | O que tem |
|---|---|---|
| Tokens | `data/styles/0-tokens.otui` | Cores, cores de texto por papel, fonte, margens e medidas dos controles, com o nome oficial |
| Componentes | `data/styles/components/<controle>.otui` | Um arquivo por controle, com o nome oficial `Tibia*`; só usa tokens |
| Telas | `modules/<modulo>/*.otui` | Herdam componentes e só posicionam; não repetem fonte, cor, moldura ou espaçamento |

Ordem de carga (`modules/client_styles/styles.lua`): tokens e `0-vars.otui` (`PRELOADED_STYLES`), depois a pasta `components/`, depois os demais estilos de `data/styles`. Os estilos antigos podem então herdar dos componentes.

`data/styles/0-vars.otui` é o arquivo antigo de variáveis (nomes livres, como `$var-text-cip-color`); fica até as telas migrarem, e não recebe token novo.

## 3. Tokens

Sintaxe do motor: `&nome: valor` define; `$nome` usa. Um token pode apontar para outro.

```otui
color: $text-dialog              // nunca #c0c0c0
height: $button-height-default   // nunca 20
margin-left: $margin-related     // nunca 5
```

Nomes: o nome oficial em kebab-case, com o prefixo do grupo.

| Prefixo | Origem no `TibiaStyle.qml` | Exemplo |
|---|---|---|
| `color-` | paleta (`white1`..`teal1`) | `$color-white5` = `#C0C0C0` |
| `text-` | `textColors[...]` (cor de texto **pelo papel**) | `$text-dialog`, `$text-disabled`, `$text-caption` |
| `margin-` | margens entre objetos | `$margin-narrow` 2, `$margin-related` 5, `$margin-unrelated` 10, `$margin-wide` 15 |
| `button-`, `textfield-`, `combobox-`, `tableview-`, `tooltip-`, `scrollbar-`, `progressbar-` | propriedades de cada controle | `$textfield-background` = `#363636` |
| `font-` | fontes | `$font-default` = `Verdana Bold-11px` (Verdana 11 bold do oficial) |

Prefira o token de papel (`$text-dialog`) ao da paleta (`$color-white5`): se o oficial mudar a cor do papel, muda num lugar só.

Fontes: o oficial usa Verdana do sistema e o projeto usa fontes bitmap. Só entra token de fonte que tenha uma equivalente conferida. Hoje existe só `$font-default`. Fonte sem equivalente (ex.: título do info banner, Verdana 17 bold) fica registrada como diferença na tela.

## 4. Componentes

| Componente | Arquivo | Oficial | Estados conferidos |
|---|---|---|---|
| `TibiaTextField` | `components/textfield.otui` | `TibiaTextField` | vazio, com texto, seleção, desativado |
| `TibiaPasswordField` | `components/textfield.otui` | `TibiaTextField` com `echoMode` Password | com texto |
| `TibiaTextSearchField` | `components/textfield.otui` | `TibiaTextSearchField` | vazio com "Type to search", desativado |
| `TibiaCheckBox` | `components/checkbox.otui` | `TibiaCheckBox` | desmarcado, marcado, desativado, marcado desativado, clique |
| `TibiaRadioButton` | `components/radiobutton.otui` | `TibiaRadioButton` | desmarcado, marcado, desativado, marcado desativado, grupo |
| `TibiaButton` e cores `TibiaButtonBlue`, `Green`, `Gold`, `DarkGrey`, `VeryDarkGrey` | `components/button.otui` | `TibiaButton` (`color` "grey", "blue"...) | normal, pressionado, marcado (`$on`/`$checked`), desativado, largo |
| `TibiaComboBox` (lista: `TibiaComboBoxPopupMenu`, `PopupScrollMenu` e seus `Button`) | `components/combobox.otui` | `TibiaComboBox` | normal, aberta (`$on`), desativada, lista aberta, estilo derivado sem lista própria |
| `TibiaFrame1PixelDown`, `TibiaFrame2PixelUpFilled` (e `Dark`, `UpsideDown`, `DarkUpsideDown`), `TibiaFrame2PixelUpFilledWithCaption`, `TibiaFrame3PixelFilled`, `TibiaFrame4Pixel` | `components/frame.otui` | mesmos nomes | todas no mostruário; título |
| `TibiaHorizontalSeparator`, `TibiaVerticalSeparator` | `components/frame.otui` | mesmos nomes | horizontal, vertical, nome antigo |
| `TibiaVerticalScrollBar`, `TibiaHorizontalScrollBar` | `components/scrollbar.otui` | `TibiaScrollBar` | lista longa, lista no fim, lista curta (alça cheia), horizontal no meio e no fim |
| `TibiaTabBar`, `TibiaTabButton` | `components/tabbar.otui` | `TibiaTabBar`/`TibiaTabButton` (abas de cor da janela de roupa) | escolhida (`$on`/`$checked`), não escolhida, junção com a moldura, nome antigo |
| `TibiaText` e variantes (`TibiaTextDefault`, `-Caption`, `-White`, `-WhiteCaption`, `-Error`, `-Warning`, `-Positive`, `-Negative`, `-Dark`) | `components/text.otui` | `TibiaText` (`styleType`) | cada estilo, desativado |
| `TibiaGuiHelp`, `TibiaGuiHelpOrange`, `TibiaGuiHelpRed` | `components/guihelp.otui` | `TibiaGuiHelp` (`color`, `text`) | três cores, tooltip |
| `TibiaIconButton`, `TibiaClearButton` | `components/iconbutton.otui` + `corelib/ui/uiiconbutton.lua` | `TibiaIconButton` (`sourceUp`, `sourceDown`, `tooltipTextChecked`) | só imagem: `-up` parado, `-down` pressionado ou marcado |
| `TibiaCurrencyView` | `components/currencyview.otui` + `corelib/ui/uicurrencyview.lua` | `TibiaCurrencyView` (`iconId`, `price`, `tooLowBalance`, `rightAligned`) | valor + moeda numa moldura escura |
| `TibiaCurrentBalanceView` | `components/currencyview.otui` + `corelib/ui/uicurrencyview.lua` | `TibiaCurrentBalanceView` (`balanceType`) | saldo atual do jogador numa moeda; atualiza sozinho |
| `TibiaCoinBalanceLongView` | `components/currencyview.otui` + `corelib/ui/uicurrencyview.lua` | `TibiaCurrentBalanceView` com `balanceType: TibiaCoinLong` | coins da Store: "total (Including: transferíveis)" |
| `TibiaDialogTabBar`, `TibiaDialogTab` | `components/tabbar.otui` + `corelib/ui/uidialogtabbar.lua` | `TibiaDialogTabBar` (botões `TibiaButton` checkable dentro de `TibiaFrame1PixelDown`) | normal (largura dividida), compacta (só ícone; a escolhida com texto em `activeTabWidth`), escolhida, desativada (`TibiaDisabledOverlay` + tooltip) |
| `TibiaContextMenuEntry`, `TibiaContextMenuCheckEntry` | `components/contextmenu.otui` | entradas do menu de contexto (QML `0x1798ea0`) | normal, mouse em cima (`#808080`), desativada, marcável marcada/desmarcada/marcada desativada |
| `TibiaMenuSlider` | `components/menuslider.otui` + `corelib/ui/uimenuslider.lua` | `TibiaMenuSlider` (QML `0x1c4b840`) | linha com texto, `TibiaSlider` (`valueBar`) e "i" opcional; desativada; com moldura (`with-frame`) |
| `TibiaPremiumStateButton`, `TibiaPremiumStateButtonFlat` | `components/button.otui` + `corelib/ui/uipremiumstatebutton.lua` | `TibiaPremiumStateButton` (QML `0x1c58da0`) | sem premium (azul, "Get Premium"), com premium (cinza afundado, "Premium", desativado), baixo (`Flat`, 23) |
| `TibiaScrollView` (e a chave `scroll-bar: true` em qualquer `UIScrollArea`) | `components/scrollview.otui` | `TibiaScrollView` | lista longa com barra própria, `prev` depois da área, roda do mouse, esconder e destruir |
| `TibiaTableView` (`TibiaTableRow`, `TibiaTableCell`, `TibiaTableHeaderCell`) | `components/tableview.otui` | `TibiaTableView` | cabeçalho, linhas alternadas, linha escolhida, seta de ordem, sem cabeçalho, linhas lisas, barra |
| `TibiaDisabledOverlay` (e o nome antigo `DitherCover`: `anchors.fill: parent`, `margin: 1`, escondido) | `components/disabledoverlay.otui` | `TibiaDisabledOverlay` | 32x32, 40x40, 61x16, cobertura recuada, xadrez de 1 px sem esticar |
| `TibiaTextArea`, `TibiaReadOnlyTextArea` | `components/textfield.otui` | `TibiaTextArea` (`readOnly`, `maximumLength`) | texto longo com barra, só leitura, desativado, barra dentro da moldura |
| `TibiaSidebarWidget`, `TibiaSidebarWidgetContents` (nomes antigos `MiniWindow`, `MiniWindowContents`) | `components/sidebarwidget.otui` + `corelib/ui/uiminiwindow.lua` | `TibiaSidebarWidget` (`caption`, `picSource`) | aberta, minimizada (19 px), título por `caption` e pelo `text:` antigo, ícone 12×12 e 11×11, título trocado pelo Lua |
| `TibiaPanel2PixelUpFilledWithCaption` | `components/frame.otui` + `corelib/ui/uicaptionframe.lua` | `TibiaPanel2PixelUpFilledWithCaption` (`caption`, `innerMargin`) | título por `caption`, `text:` e `setText`; filhos ancorados dentro do recuo 22/5/5/5 |
| `TibiaDialog`, `TibiaMainDialog`, `TibiaStaticDialog`, `TibiaStaticMainDialog` | `components/dialog.otui` | `TibiaDialog` (`caption`, `movable`, `onReturnPressedFunction`, `onCancelPressedFunction`) | janela de diálogo com título |
| `TibiaMenuOptionCheckBox` | `components/menuoptioncheckbox.otui` + `corelib/ui/uimenuoptioncheckbox.lua` | `TibiaMenuOptionCheckBox` (`text`, `guiHelpText`, `shouldBeChecked`) | linha de opção de 22 px com moldura, caixa e "i" |
| `TibiaFrame1PixelDownWithGuiHelp`, `-Centered` | `components/frame.otui` | `TibiaFrame1PixelDownWithGuiHelp` (`guiHelpText`, `guiHelpAlignVerticalCenter`) | moldura com o "i" no canto |
| `TibiaProgressBar`, `TibiaProgressBarSmall`, `TibiaSlimProgressBar` | `components/progressbar.otui` | `TibiaProgressBar` (`frameSource`, `backgroundSource`, `fillSource`, `fillPercentage`); `SlimProgressbar` | vazia, parcial, cheia, cores, pequena, fina, fundo cinza, texto por cima |
| `TibiaSlider` | `components/slider.otui` | `TibiaSliderWithButtons` (`TibiaStyledSlider` no meio) | no mínimo, no meio, no máximo, sem faixa, nomes antigos, dica das setas |
| `TibiaSpinBox` | `components/spinbox.otui` | `TibiaSpinBox` (`initialValue`, `minValue`, `maxValue`) | no mínimo, no meio, no máximo, desativado, ir ao mínimo/máximo, nome antigo |
| `TibiaImageButton` | `components/button.otui` | `Button` (`sourceUp`, `sourceDown`, `sourceChecked`) | a tela dá a imagem e os estados |
| `TibiaRevealTextField` | `components/textfield.otui` | montagem do login e da criação de conta: `TibiaFrame1PixelDown` de altura `buttonHeightDefault` com o `TibiaTextField` e um `TibiaButton` marcável (`icon-viewers.png`, quadrado) dentro | escondido, à mostra |

`TibiaTextField` (medidas do QML):
- altura `textFieldHeight` 16;
- espaço de `marginRelated` 5 à esquerda, `marginNarrow` 2 à direita, 2 em cima e embaixo;
- texto `#C0C0C0`, `#707070` quando desativado;
- fundo `#363636` com a moldura `1pixel-down-frame`;
- seleção `#808080` com texto `#F4F4F4`;
- texto de exemplo (placeholder) `#707070`, `#3F3F3F` quando desativado.

Os nomes antigos continuam valendo e herdam o componente (`data/styles/10-textedits.otui`): `TextEdit` é o
`TibiaTextField`, `PasswordTextEdit` é o `TibiaPasswordField`, `MultilineTextEdit` é o `TextEdit` com várias
linhas. Assim as telas antigas e os mods do bot seguem funcionando; tela nova usa o nome `Tibia*`.
Os do login também: `TextQtEdit` e `HiddenTextQtEdit` são o campo com 20 de altura (no oficial, os campos em
layout levam `Layout.preferredHeight: buttonHeightDefault`), e `HiddenTextQtToggleEdit` é o `TibiaRevealTextField`.

`TibiaCheckBox` (QML): indicador de 12x12 com as imagens `skin/classic/checkbox-unchecked`, `-checked` e
`-checked-disabled` (desmarcado usa a mesma imagem ativo ou desativado; a tira `/images/ui/checkbox` é idêntica
a elas), `spacing` = `labelMargin`, sem `padding`, texto `TibiaText` estilo `Dialog` (`#C0C0C0`, `#707070`
desativado), sem foco. Distância do texto `15 -1`: no oficial a caixa do texto começa em 16 e a Verdana do Qt
desenha a letra 1 px depois (primeiro pixel em 17); a fonte bitmap tem 2 px antes da letra, então 15 põe o
primeiro pixel em 17, e o `-1` centraliza o texto na caixa. Valor derivado, a confirmar com um print oficial.
`CheckBox` e `QtCheckBox` são o `TibiaCheckBox`.

`TibiaRadioButton` (QML): mesma regra do check box, com as imagens `skin/classic/radiobutton-unchecked`,
`-checked` e `-checked-disabled` (a tira `/images/ui/checkboxcircle` é idêntica a elas) e o texto centralizado
na vertical. Mesma distância de texto (`15 -1`). Só uma opção marcada por vez: `UIRadioGroup`
(`modules/corelib/ui/uiradiogroup.lua`), nunca na mão. `CheckBoxCircle` é o `TibiaRadioButton`.

`TibiaButton` (QML): fundo `skin/classic/button-<cor>-up.png` e `-down.png` (98x40, borda de 1 px; cor
padrão "grey"), a de baixo para pressionado e marcado; tamanho `buttonWidthDefault` x `buttonHeightDefault`;
fonte `buttonFont` (`smallFont`, Verdana 8 px negrito = `cipsoftFont`); texto `TibiaText` "Dialog"
centralizado, `#707070` desativado e a imagem igual; `pressedPadding` 2 (texto 1 px para a direita e para
baixo); ícone no centro ou a `marginRelated` da esquerda; sem foco; som ao apertar. As imagens oficiais, sem
edição, estão em `data/images/ui/buttons/button-<cor>-<up|down>.png`. `Button` e `QtButton` são o `TibiaButton`.

- **Cor da `cipsoftFont`**: a textura da fonte já vem pintada em `#C0C0C0` e o motor multiplica pela cor. Por
  isso a cor passada é `$font-small-dialog` (`#FFFFFF`, dá `#C0C0C0`) e `$font-small-disabled` (`#959595`, dá
  `#707070`). Nunca `#c0c0c0` com essa fonte: sai `#909090`.
- **Posição do texto**: `text-offset: 0 1` (Qt centraliza a Verdana de 8 px numa linha de 10 px; a fonte bitmap
  desenha uma linha acima), `1 2` pressionado. Derivado, a confirmar com print oficial.
- **Botão com imagem própria ou que troca de imagem pelo Lua** (`setImageSource`): `TibiaImageButton`. No
  `TibiaButton` o estado pressionado põe a imagem cinza de volta.
- Botão azul ou verde: `TibiaButtonBlue`/`TibiaButtonGreen`, nunca `image-source` do botão na tela.

`TibiaComboBox` (QML): fundo `skin/classic/button-9grid-idle.png` (`-pressed` apertada ou com a lista
aberta), borda de 1 px e miolo repetido; seta `button-dropdown-20x20-idle/-pressed` à direita, largura =
altura (aqui é o ícone; em altura diferente de 20, ajustar `icon-size`); texto "Dialog" centralizado entre
`marginNarrow` e a seta (`text-offset: -9 0`, porque o motor centraliza no widget inteiro); altura
`comboBoxHeight`, largura 200; desativada, só o texto fica `#707070`; roda do mouse troca a opção. Lista: fundo
`button-9grid-pressed` com borda de 1 px, item de 17 px com texto a `marginRelated` (`text-offset: 5 0`), cor
do campo de texto, item sob o mouse com fundo `comboBoxSelectionColor` e texto de seleção.

- A cor do Qt `#55808080` é `#AARRGGBB`: no OTUI fica `#80808055` (`$combobox-selection`). Vale para toda cor
  de 8 dígitos copiada do `TibiaStyle.qml`.
- A lista de um estilo derivado: `<Estilo>PopupMenu` se existir, senão a do `TibiaComboBox`. Estilo derivado
  não precisa mais repetir os quatro estilos de lista.
- `ComboBox` e `QtComboBox` são o `TibiaComboBox`; `ComboBox` mantém a largura antiga de 91.

Molduras (QML `TibiaFrame*`): imagem com borda (`borderWidth`) e conteúdo a `marginsToContent` da borda de
fora: 1 px + 4 (`1PixelDown`, 4 imagens `grid/1pixel-down-frame-*`, iguais às bordas de `1pixel-down-frame`),
2 px + 5 (`2PixelUpFilled`, `2pixel-up-frame-borderimage`, com fundo; `dark` e `pinnedToBottom` trocam a
imagem), 3 px + 5 (`3PixelFilled`, `3pixel-frame-borderimage`), 4 px + 5 (`4Pixel`, `skin/classic/4pixel-up-frame`,
esticada no oficial e repetida aqui). `WithCaption`: faixa `2pixel-up-header-smoother` de 17 px, texto "Caption"
(`#909090`) centralizado, conteúdo a 22.

- As molduras **não** põem `padding`: o conteúdo usa as margens dos tokens (`$frame-1pixel-content-margin`
  etc.) ou `padding` na instância. Assim as telas antigas não se mexeram.
- Separador (QML): linha escura e linha clara de 1 px (`skin/classic/horizontal-line-dark`/`-bright`, na
  vertical escura à esquerda), repetidas. No OTUI são os filhos `dark` e `bright`. As imagens
  `separator_horizontal`/`separator_vertical`, que eram planas e não oficiais, saíram de uso.
- `TibiaFrame1PixelDownWithGuiHelp` existe desde 2026-12-10 (ver Linha de opção). Sem componente ainda: `TibiaFrame3Pixel`
  sem fundo (2 usos no oficial).
- Nomes antigos: `SunkenBox` = `TibiaFrame1PixelDown`, `RaisedBox` = `TibiaFrame2PixelUpFilled`, `TitledBox` =
  `TibiaFrame2PixelUpFilledWithCaption`, `QtPanel` = `TibiaFrame2PixelUpFilledDark` com `padding: 10`,
  `SmallReversedQtPanel` = `TibiaFrame2PixelUpFilledDarkUpsideDown` com `padding: 4`, `HorizontalSeparator` e
  `VerticalSeparator` = os `Tibia*Separator`.

Barra de rolagem (QML `TibiaScrollBar`): largura `scrollBarWidth` 12; trilho `skin/classic/scrollbar-texture-*`
repetido; botões de 12 `scrollbar-button{up,down,left,right}-up` (`-down` apertado), que repetem segurando; alça
`scrollbar-handle-*` com pontas de 6 (`endCapSize`) e no mínimo 14 (`minimumHandleLength`). Na `TibiaScrollView` a
vertical fica sempre à mostra (`AlwaysOn`): sem o que rolar, a alça ocupa o trilho todo.

- `slider-minimum` (novo no `UIScrollBar`) dá o tamanho mínimo da alça; sem ele, o antigo (12 na vertical, 40 na
  horizontal).
- `VerticalScrollBar` e `VerticalQtScrollBar` são o `TibiaVerticalScrollBar`; o `Qt` mantém o recuo de 1 px para a
  borda da moldura aparecer. A tira `scrollbar` e a `scrollbar_new_vertical` (não oficiais) saíram das barras verticais.
- Área com rolagem (QML `TibiaScrollView`, 69 usos em 57 telas): no oficial a área traz a própria barra vertical,
  sempre à mostra, na borda direita de dentro, e o conteúdo recua `scrollBarWidth` (12). Aqui é o `TibiaScrollView`
  ou a chave `scroll-bar: true` numa `UIScrollArea` com outra aparência (`TextList`, `ScrollablePanel`, `StoreList`
  etc.); a lógica está em `modules/corelib/ui/uiscrollarea.lua`. A tela não declara mais a barra irmã:
  - `vertical-scrollbar: <id>` dá o id da barra (padrão `<id>ScrollBar`); o Lua continua achando a barra por ele;
  - `scroll-bar-step: N` é o passo; `scroll-bar-margin: <topo> <direita> <base>` tira a barra da borda (padrão: a
    largura da borda da área, para a borda aparecer; pode ser negativa, quando a barra é mais alta que a lista);
  - `scroll-bar-style: <estilo>` troca a barra (a de 8 px do bot, a do Report, a do Character Trade);
  - `scroll-bar-anchor: parent` prende a barra às bordas da mãe, e não às da área, sem recuo no conteúdo: é a barra
    da moldura da mini janela (`MiniWindowContents`: 16 do topo, 3 da direita e da base), que Battle, Party e
    Terminal movem pelas margens;
  - `scroll-bar-hidden: true`: a barra nasce escondida e quem mostra é o Lua (roupa, action bar lateral), sem recuo;
  - também vale num campo de texto de várias linhas (`MultilineTextEdit`, `TextEdit`; lógica em
    `modules/corelib/ui/uitextedit.lua`);
  - widget que encostava na barra pela âncora (`anchors.right: <barra>.left`) continua valendo, mas a área não pode
    se ancorar em algo que dependa da própria barra (laço de âncoras: foi o caso do cabeçalho do Reward Wall);
  - a área soma 12 ao `padding-right`: não reserve de novo o espaço da barra no padding;
  - a barra é irmã (filha rolaria junto), criada logo depois da área, então `prev` na linha seguinte continua
    apontando para o que apontava; ela some e volta com a área e é destruída com ela (no evento seguinte, porque a
    mãe pode estar percorrendo os filhos).
- Tabela (QML `TibiaTableView`, 46 usos, feito sobre o `TableView` antigo do Qt): moldura `TibiaFrame1PixelDown`
  com fundo `tableViewBackgroundColor` (`#404040`); cabeçalho de `tableViewHeaderHeight` (16) em `#363636`, texto a
  `marginNarrow` da esquerda, separador horizontal embaixo e vertical entre as colunas (não depois da última nem em
  coluna sem título); a coluna ordenada mostra `icon-arrow7x7-down` a `marginRelated` da direita, virada para cima na
  ordem crescente. Linhas de `tableViewRowHeight` (16): com `alternatingRowColors`, `#484848` e `#414141`; sem,
  `#404040`; a escolhida `#585858` com texto `TextFieldTextSelected`. Barra vertical sempre à mostra, uma linha
  escolhida por vez. Aqui: `TibiaTableView` (classe `UITableView` em `modules/corelib/ui/uitableview.lua`, sobre a
  `UITable`):
  - colunas pelo Lua: `t:setColumns({ { text = tr('Date'), width = 120, sortable = true }, { text = tr('Details') } })`;
    coluna sem `width` fica com o resto da largura (no oficial a última costuma encher a tabela);
  - linhas: `t:addRow({ 'texto', ... })` ou `{ { text = ..., style = ..., width = ... } }` (os campos da `UITable`);
    `t.rows`, `t.selectedRow`, `t:selectRow(row)`, `t:removeRow(row)`, `t:clearData()`, `t:scrollToTop()`;
  - `t:setSorting(coluna, TABLE_SORTING_ASC|DESC)` mostra a seta e chama `onSortChange(t, coluna, ordem)`; a ordem
    dos dados fica com a tela (ou `t:sort()`, que ordena por `sortvalue`);
  - chaves: `header-visible: false`, `alternating-row-colors: false`, `row-height: 30` (oficial
    `tableViewRowHeight2Lines`), `row-style`/`column-style` para linha e célula próprias;
  - `t:setRowDimmed(row, true)` apaga a linha (`#808080`, a escolhida continua clara); setas para cima e para baixo
    andam a linha escolhida (`t:moveSelection(±1)`, pula linhas escondidas por filtro); `t:selectFirstRow()`;
    coluna com `shortText` troca o título por ele quando o texto não cabe (tradução longa);
    célula com `align = AlignRight` recua `marginRelated` da direita (`text-offset: -5 0`, o motor não usa o
    padding no texto) e `tooltip = '...'` na célula;
  - célula própria herda `TibiaTableCell` (separador e cor do texto escolhido já vêm); a linha escolhida passa o
    estado `checked` às células (`UITableRow:onCheckChange`), o que mostra botões como o de editar dos atalhos.
- Cobertura de desativado (QML `TibiaDisabledOverlay`, 23 telas): `BorderImage` de `/images/ditherpattern.png`
  (40x40, xadrez de 1 px `#363636` e `#727272` a 60%) repetida nas duas direções, sem âncora própria: a tela põe
  `anchors.fill: parent` (ou a posição) e liga `visible` ao estado desativado. Aqui: `TibiaDisabledOverlay`, que
  não segura o mouse (`phantom`); para barrar cliques no que está embaixo, `phantom: false` (Task Board).
- Campo de várias linhas (QML `TibiaTextArea`, 18 telas): `TibiaScrollView` com `TibiaFrame1PixelDown` de fundo
  (`#363636`), barra vertical sempre visível dentro da moldura (margens = `borderWidth`), horizontal desligada;
  `TextArea` com quebra de linha, fonte e cores do campo, espaço `marginNarrow + 2` em cima e embaixo,
  `marginRelated` à esquerda e `scrollBarWidth` à direita, além da moldura de 1 (token `textarea-padding`).
  `readOnly` vira `TibiaReadOnlyTextArea` (seleciona e copia, sem cursor). O nome antigo `MultilineTextEdit`
  continua para os mods e a caixa de entrada, que declaram barra e moldura próprias.
- Mini janela da barra lateral (QML `TibiaSidebarWidget`, 24 telas): largura `sidebarWidth` 176, `widget-borderimage`
  com bordas 4/15/4/4 (`widgetBorderWidth`, `widgetHeaderLineHeight`), minimizada com `widgetMinimizedHeight` 19.
  Cabeçalho de 15: ícone 12×12 a 4 da borda, título `Caption` (`#909090`) 4 px depois, botões de 12 encostados.
  Aqui a tela não declara mais ícone e título: dá `caption` (ou `!caption: tr(...)`), `caption-icon`,
  `caption-icon-size` e `caption-margin-right` na própria janela; o Lua continua achando `miniwindowTitle` e
  `miniwindowIcon`. O `text:` da janela não é desenhado e vira o título quando não há `caption`.
- Bloco com título (`TibiaFrame2PixelUpFilledWithCaption`) e painel com título (QML
  `TibiaPanel2PixelUpFilledWithCaption`, 13 telas: criar conta e personagem, mundo, highscores, Bosstiary, pódio,
  Task Board, Magical Archive, amigos, Wheel): mesma moldura; o painel recua o conteúdo `innerMargin`
  (`marginRelated` 5) nas laterais e embaixo e `captionHeight + innerMargin` (22) em cima e empilha os filhos.
  Aqui o título é um filho (`title`), que entraria num `layout` de caixa: os filhos do painel se ancoram
  (`parent.top`, depois `prev.bottom` com `margin-top: $margin-related`). O `text:`/`!text:`/`caption:` do bloco e o
  `setText`/`getText` no Lua vão para o título (classe `UICaptionFrame`); o texto próprio do bloco não é
  desenhado. Bloco com `layout` de caixa põe as linhas num filho (`CharStoreSection.rows`).
- `SmallScrollBar` (8 px) fica só para o bot. A barra da action bar (`actionScroll`) é o `TibiaHorizontalScrollBar`.

Abas (QML `TibiaTabBar`/`TibiaTabButton`; no oficial só nas quatro abas de cor da janela de roupa): barra sem espaço
entre as abas, fundo `grey3` (`#707070`); aba de `tabWidth` (64) com `console-tab-passive` (escolhida:
`console-tab-active`), borda 2 e centro repetido; texto `buttonFont` em `buttonTextColor` (`#C0C0C0`), centralizado.
A imagem passiva tem 16 linhas e 2 transparentes embaixo, onde aparece o fundo da barra: isso faz a linha de cima da
moldura abaixo. A ativa tem 18 e se abre para a moldura.

- Na tela, a `TibiaTabBar` fica atrás das abas (irmã antes delas), da largura da moldura; as abas podem ficar soltas
  (a janela de roupa as liga pelo Lua com `setOn`) ou dentro de um `UITabBar` (`$checked`).
- `TabBarButton` é o `TibiaTabButton` (a tira `tabbutton_square` não era oficial); `TabBarRounded` (sem uso) saiu.
- Abas do console (QML `channelTabList` do chat oficial): mesmas imagens, largura `chatTabWidth` 96, mas o texto é
  o `TibiaTabCaption` (Verdana Bold 11 com contorno preto, margem de cima 2): `#7F7F7F` parada, `#DFDFDF` escolhida,
  `#F7F7F7` piscando e `#F75F5F` com mensagem nova. Por isso `ConsoleTabBarButton` não herda o `TibiaTabButton`
  (fonte pequena): usa só as imagens oficiais, e as cores vêm do `console.lua`. A tira `console_button` (metade de
  baixo não oficial) saiu.

Barra de abas de diálogo (QML `TibiaDialogTabBar`: Forge, Cyclopedia, Social, Task Board, Roda): `TibiaFrame1PixelDown`
de altura `dialogTabBarHeight` (36, token `$dialog-tab-bar-height`), abas coladas por dentro da borda de 1 px.
Cada aba é um `TibiaButton` checkable com o ícone à esquerda (`marginRelated` 5 + `buttonImageXOffset`, +1 px e
+1 px abaixo quando marcada) e o texto `defaultTextFont` centralizado depois de `buttonTextXOffset` (+2 marcada).

- Normal: largura = largura da barra / número de abas; a última leva a sobra (Forge 468: 116, 116, 116, 118).
- `compact-style: true`: aba não escolhida quadrada (largura = altura), só o ícone centralizado e o nome no tooltip;
  a escolhida tem `active-tab-width` (padrão `dialogTabBarDefaultWidth` 150; tokens `$dialog-tab-width-wider` 200 e
  `-huge` 250) ou o resto com `fill-with-current-tab: true`. A sobra à direita é `background-dark` (filho `filler`).
- Chaves: `button-image-x-offset`, `button-text-x-offset` (padrão 15, `ASSUMED(15.40)`: o QML não dá número). Abas no
  `.otui` como filhos `TibiaDialogTab` (`!text:`, `tab-icon:`, `@onSelect:`) ou no Lua com
  `bar:addTab(id, texto, ícone, {onSelect, tooltip, disabled, disabledTooltip})`.
- `bar:selectTab(id)` = clique (chama `onSelect` da aba e `onTabChange` da barra, só se mudou); `bar:setActiveTab(id)` só
  mostra (para quem já trocou a página); `setTabEnabled(id, false, tooltip)`; `selectNextTab(±1)`.
- Armadilha: o ícone da aba é `tab-icon:`, não `icon:` (essa chave liga também o ícone próprio do motor, centralizado,
  e a aba fica com dois ícones).

Botão de estado de premium (QML `TibiaPremiumStateButton`: Reward Wall e Team Finder): `TibiaButton` de
`premiumStateButtonWidth` x `premiumStateButtonHeight` (128 x 37; `Flat` 23). Sem premium é azul e habilitado com a
imagem oficial `dailyreward/icon-get-premium` (coroa e "Get Premium" desenhados, em inglês também no oficial); com
premium (`setHasPremium(true)`, liga o `$on`) é cinza afundado, desativado, com `icon-have-premium` ("Premium").
Dica `get_premium`. Os ícones ficam em `data/images/game/premium/`. Saíram o `BigPremiumButton` (tira
`ui/getpremium`, não oficial) e o "Get Premium" escrito por cima de um botão liso para outros idiomas (Reward Wall).

Linha com slider (QML `TibiaMenuSlider`, 7 usos nas Opções): texto `TibiaText` que ocupa o resto ("<texto>
<valor><unitSymbol>", ou "off" no mínimo com `offAtMinimum`), `TibiaSlider` de `sliderDefaultPreferredWidth` (175)
e `TibiaGuiHelp` a `marginRelated` dele, com o espaço do "i" reservado mesmo sem texto (por isso o slider fica a
5 + 12 + 5 = 22 da direita). `withFrame` põe a linha numa `TibiaFrame1PixelDown` de 22.

- O widget é o texto (`setText` continua valendo; com `label:` e `unit-symbol:` o texto se escreve sozinho) e tem os
  filhos `valueBar` e `guiHelp`. Chaves: `slider-width`, `slider-margin-right`, `off-at-minimum`, `with-frame`,
  `gui-help`; mínimo, máximo e passo por `&minimumScrollValue`, `&maximumScrollValue`, `&scrollSize`.
- Evento: `@onValueChange` na linha (use `self:getValue()`). A largura é aplicada pelo `UIScrollBar:onSetup` e o
  evento vem do `valueBar`, então um `@onSetup:` da tela (as linhas de som têm) não desliga o slider.
- Nas Opções: as 33 linhas `OptionText` + `HorizontalQtScrollBar` e o `OptionScaleScroll` (som) viraram
  `TibiaMenuSlider`; as larguras medidas por página (160, 222, 300, 174) ficaram em `slider-width`.

Menu de contexto (QML sem nome, `0x1798ea0`): moldura `TibiaFrame3PixelFilled` (o `PopupMenu`); cada entrada é uma
linha com `entryPartMargin` (2), um `TibiaCheckBox` só se marcável, o texto `TibiaCachedOutlineText` (Verdana Bold 11
com contorno preto, token `$font-outline`; cor `white2` do styleType `ContextMenu`), `minAfterEntrySpace` (40) e o
atalho. Com o mouse em cima, a linha fica `contextMenuSelectedBackgroundColor` (`#808080`); entradas a
`entrySpacingVertical` (3). Clicar numa entrada marcável alterna o check e dispara a ação.

- `PopupMenuButton`, `GameMenuButton`, `BattleListMenuButton`, `SkillsListOption`, `ContainersListOption` herdam
  `TibiaContextMenuEntry`; `PopupMenuCheckBox` (de `addCheckBox`), `BattleListMenuOption` (Battle e Party List),
  `SkillsSubMenuOption`, `ContainersSubMenuOption` herdam `TibiaContextMenuCheckEntry`.
- Recuo: texto a 3 px da linha (medido no print do menu do mapa); o QML não dá o espaço da linha
  (`ASSUMED(15.40)`: 2 px), então o check fica a 4 px e o texto marcável a 18 px.
- A marca é a imagem oficial do `TibiaCheckBox` (`/images/ui/checkbox`, quadros 0/12/24).

Diálogo (QML `TibiaDialog`, 82 telas): `TibiaDialogFrameWithCaption` = `skin/classic/dialog-frame-borderimage`
repetida, bordas 4 e 17 em cima (o centro já traz a textura de `background.png`); título `TibiaText` "Caption"
`#909090` centrado na faixa de 17 px; conteúdo a `dialogMarginBorder` 16 dos lados e embaixo e a 29 do topo
(`dialogHeaderLineHeight` 17 + `dialogContentToFrameMargin` 12). Tokens `$dialog-*`.

- Enter e Esc: `@onEnter`/`@onEscape` do `UIWindow` (no oficial `onReturnPressedFunction`/`onCancelPressedFunction`).
- O X só aparece com `personalMouseShield` (padrão desligado): diálogo comum não tem X, e nenhuma tela oficial
  muda isso. Arrasta pelo título (`movable`, padrão ligado; desligado = `TibiaStaticDialog`). Não há
  transparência ao arrastar (o `opacity: 0.8` do `Window` antigo saiu).
- `Window`, `MainWindow`, `StaticWindow` e `StaticMainWindow` herdam os quatro componentes. `NewWindow` herda a
  moldura e o título, com o recuo de 17/4 (as telas posicionam o conteúdo pelas medidas dos prints).
- O título vem só do componente: cerca de 30 janelas que repetiam fonte, cor e `text-offset` (0 0, 0 1, 0 2, -2 0) tiveram
  as linhas apagadas; a Select Character não força mais o título branco pelo Lua.
- Ficam de fora: `HeadlessWindow`/`NewHeadlessWindow` (no oficial, sem título = `TibiaFrame4Pixel` + `background.png`,
  ainda sem componente), `WindowHigh` (`window-high`, sem uso), `UpdaterMainWindow` e as janelas com imagem própria
  (Store, calendário). Variante sem título, X, redimensionar (`windowresizer`) e faixa de bandeira
  (`blue-golden-flag-banner`) não foram feitos.

Linha de opção (QML `TibiaMenuOptionCheckBox`, 88 usos, as caixas das páginas de Opções): altura
`optionLineFrameHeight` 22, `TibiaFrame1PixelDownWithGuiHelp` com o "i" centrado na vertical a `marginRelated`
da direita, `TibiaCheckBox` a 5 px da esquerda; um clique em qualquer ponto da moldura alterna. Tokens
`$option-line-*`.

- Aqui a linha inteira é a caixa (`UICheckBox`), então `id`, `setChecked`, `isChecked` e o `@onCheckChange` da
  tela funcionam como numa `TibiaCheckBox`. O indicador é o ícone da linha (a tira de `TibiaCheckBox`, recortada
  por estado no próprio estilo: um filho sincronizado por Lua não acompanhava o estado em página escondida) e o
  `TibiaGuiHelp` é filho. Código que reconhece caixas pela classe deve aceitar também `UIMenuOptionCheckBox`
  (ex.: `setOption` em `client_options/options.lua`).
  Texto do "i": `!gui-help: tr('...')` (sem texto o "i" some, como o oficial).
- `TibiaFrame1PixelDownWithGuiHelp` (17 usos): moldura com o "i" a `marginRelated` do topo e da direita;
  `-Centered` o centraliza na vertical. Mesma chave `gui-help`.
- Páginas de Opções (2026-12-10): como na página oficial (`TibiaOptionsPage`: `ColumnLayout` com `spacing`
  `marginRelated` e uma `TibiaMenuOptionCheckBox` por opção), os grupos feitos só de caixas viraram `OptionColumn`
  (sem moldura) com `OptionLine`/`UnavailableOptionLine` a 5 px uma da outra (`client_options/styles/controls/general.otui`).
  Grupo que mistura caixa com slider, combo ou texto continua `OptionGroup` com moldura, e a caixa dentro dele é
  `OptionPlainLine`/`UnavailablePlainLine` (sem moldura, 18 px). Fora daí ficam as caixas em linha (Hold to
  Rotate Ctrl/Shift/Alt, HUD) e Misc. → Screenshots (`game_notifications`).

Caixa de valor com moeda (QML `TibiaCurrencyView`, 66 usos): 104x20 (`currencyViewWidth` = 4 x 26,
`currencyViewHeight` = altura do botão), `TibiaFrame1PixelDown` com `backdrop-dark-grey` repetido 1 px para dentro;
numa linha o preço (`TibiaText` "Dialog"; "CurrencyLowBalance" #D33C3C quando `tooLowBalance`) e o ícone da
moeda, a `marginNarrow` + 1 px das bordas; `rightAligned` encosta a linha na direita (41 dos 51 usos com o campo),
senão ela fica centrada. O ícone sai de `iconId` (`GoldCoin`, `TibiaCoin`, `TibiaCoinTransferable`, `Dust`,
`LesserFragments`, `BountyPoints`... 22 moedas) e leva o nome da moeda como tooltip (textos do `client.en.qm`).
Tokens `$currency-view-*`.

- Uso: `TibiaCurrencyView` com `icon-id:` e `right-aligned: true`; no Lua o valor é o texto da caixa
  (`caixa:setText(...)`), `setTooLowBalance(bool)` pinta de vermelho (estado `$on`) e `setIconId` troca a moeda.
- O fundo é a imagem do próprio widget e a moldura oficial (vazada no meio) é um filho por cima: um filho de
  fundo cobriria o texto do widget, que é desenhado antes dos filhos.
- O texto fica a 2 px do ícone (medido no saldo do Character Trade: ícone de 12 px a 3 px, texto a 17 px).
- Fora do componente: preço riscado com desconto (`discountPrice`, só na Store).

Saldo atual do jogador (QML `TibiaCurrentBalanceView`, 11 telas: Cyclopedia, Forge, Imbuing, Market, Roda, Store,
Proficiência, Character Trade, Prey): uma `TibiaCurrencyView` encostada à direita cujo valor, ícone e tooltip saem
de `balanceType` (`storeAndResourceBalanceHelper` no oficial).

- Uso: `TibiaCurrentBalanceView` com `balance-type: GoldCoin` (ou `BankGoldCoin`, `TibiaCoin`,
  `TibiaCoinTransferable`, `PreyWildcards`, `PreyHuntingTaskTokens`, `Dust`, `Slivers`, `ExaltedCore`,
  `LesserFragments`, `GreaterFragments`...). A tela só posiciona a caixa: ela lê os saldos no `onSetup` e a cada
  `onResourcesBalanceChange`/`onGameStart` (tabela `BalanceSources` em `uicurrencyview.lua`).
- `GoldCoin` é inventário + banco, com o tooltip oficial "Cash: / Bank:"; `TibiaCoin` mostra o total com
  "Total Tibia Coins: / Included transferable Tibia Coins:"; `TibiaCoinTransferable` ganha a nota de moedas
  reservadas quando há alguma e volta ao nome da moeda quando zera.
- Número que não cabe vira "k" e depois "kk" (o oficial usa `...WithThousandShortcuts`).
- Fora do oficial: `MonsterBonusPoints` e `MinorCharmEchoes` mostram "pontos / máximo" (rodapé da Cyclopedia).
- A lista de caixas vivas é forte e a caixa sai dela no `onDestroy`: com chave fraca o coletor de lixo deixava
  uma caixa já finalizada na lista, e tocá-la fechava o cliente (visto no teste offline).
- `ASSUMED(15.40)`: `COIN_NORMAL` é o total, transferíveis incluídas (como a Store já lê).
- Máximo que vem de outro pacote: `BalanceMaximums.Dust = função` (a Proficiência registra `getDustLimit`, o
  limite de dust das mensagens do Forge) e `UICurrentBalanceView.refreshAll()` quando ele muda. O Dust sai no
  formato oficial "120/225", sem espaços.
- Store: `TibiaCoinBalanceLongView` (o `TibiaCoinLong` do QML), "2,500 [coin] (Including: 1,200 [coin
  transferível])" encostado à direita, com o tooltip de total na coin e o de reservadas na transferível. O
  `getCoinsBalance` da Store lê os saldos do 0xDF, e os preços se recolorem também quando o 0xDF chega depois
  do 0xF2.
- Fora do componente: o estado "(updating)" do oficial (`isUpdating`, 0xF2) ainda não aparece na caixa.

Botão de ícone (QML `TibiaIconButton`, 103 usos no cliente): `Button` cujo fundo é só uma `Image` (`fillMode`
`Pad`, sem padding, `NoFocus`), com `sourceDown` pressionado ou marcado e `sourceUp` no resto; não tem imagem de
desativado. Tooltip `tooltipText`, ou `tooltipTextChecked` quando marcado. A imagem mais usada é
`button-clear-20x20` (17 em `button-contextmenu-12x12`, depois zoom do minimapa, copiar, minimizar).

- Uso: `TibiaIconButton` com `source: <caminho sem -up/-down>` (ou `source-up`, `source-down`, `source-checked`),
  `!tooltip` e, se marcável, `checkable: true` (o clique alterna, como o `checkable` oficial) e `tooltip-checked`.
  `source-disabled` só para ícone que tem imagem de desativado no rcc (`button-expert`); o componente oficial
  não tem. `TibiaClearButton` já traz o `button-clear-20x20`. Um bloco de
  estado que dê `image-source` próprio (o `$on` do minimizar, que mostra o maximizar) prevalece.
- A classe `UIIconButton` troca a imagem no `onStyleApply`; os blocos `$pressed`/`$checked`/`$on` com
  `opacity: 1.0` existem só para o motor reaplicar o estilo a cada estado (estado sem bloco não chama o
  `onStyleApply`).
- Uma classe Lua com `onStyleApply` próprio esconde o do `UIWidget`, onde o `g_tooltip` lê o `!tooltip`: chame
  `signalcall(UIWidget.onStyleApply, self, name, node)` no começo (feito no `UIIconButton` e no `UIProgressBar`).
- Botão com borda e texto não é botão de ícone: é `TibiaButton` com cor (`TibiaButtonBlue`,
  `TibiaButtonVeryDarkGrey`).
- Ao herdar `TibiaButton` numa entrada com filhos ancorados ao pai (ícone, seta), ponha `padding: 0`: o
  `padding: 0 5` do botão desloca os filhos. Com texto fora do centro (`text-offset: 25 1`), repita o deslocamento
  nos estados `$pressed`/`$checked`/`$on` somando 1 1 (o `TibiaButton` usa `1 2`, que é para texto centrado).

Ícone de ajuda (QML `TibiaGuiHelp`): `Image` 12x12 `/images/skin/classic/show-gui-help-<color>.png` (`grey` por
padrão; `orange` e `red` para aviso) com um `Tooltip` sobre ele, sem atraso (`guiHelpDelay` 0) e largura máxima
`guiHelpTooltipWidth` (= `tooltipRestrictedWidth` 450). Tokens `$gui-help-size` e `$gui-help-tooltip-width`.

- Uso: `TibiaGuiHelp` com `!tooltip: tr('...')` na instância; as três imagens oficiais ficam em
  `data/images/icons/`. Os 41 ícones montados à mão (`UIWidget` com `size: 12 12` e `image-source`) herdam o
  componente; `skin/show-gui-help-orange`/`-red` foram para `icons/` e `skin/show-gui-help-blue` (não oficial,
  sem uso) saiu.
- A largura máxima do tooltip (450) ainda não é aplicada: o tooltip do OTClient não tem limite de largura.

Texto (QML `TibiaText`, componente mais usado do cliente oficial): `Text` com `font` `defaultTextFont` (Verdana
11 px negrito), `color` = `textColors[styleType]` (padrão `"Dialog"`, `#C0C0C0`) e `textColors.Disabled` (`#707070`)
quando desativado, `elide` à direita. Cada variante é um `styleType`; os outros papéis estão nos tokens `$text-...`
para usar com `color:`.

- Os estilos de texto das telas que repetiam o `Dialog` (Verdana Bold 11, `#C0C0C0`) herdam o `TibiaText`: 40
  estilos (por exemplo `PreyText`, `TaskBoardText`, `ImbuingText`, `BestiaryText`, `HighscoreText`, `SocialText`,
  `StoreDetailsLabel`, `WorldInfoLabel`); os que usam a variante `Verdana Bold-11-px-lowspace` (`BlessText`,
  `CharacterTradeText`) mantêm só a fonte. O estado desativado passou do `#DFDFDF88` do `Label` antigo para o
  `#707070` oficial.
- O `Label` base continua o antigo do OTClient (Verdana suavizada, `#DFDFDF`): trocá-lo mudaria centenas de
  telas. Texto novo usa `TibiaText`; ao editar uma tela, trocar `Label` com `font`/`color` à mão pelo componente.

Barra de progresso (`TibiaProgressBar`, item C++ do cliente oficial; propriedades lidas nos usos do QML): moldura
`1pixel-down-frame` (borda 1), fundo `backdrop-dark-grey` repetido, preenchimento `progressbar-<cor>-large` (1x18,
esticada) ou `-small` (1x12), 1 px para dentro (`fillOffset`). Alturas `progressBarLargeHeight` 20 e
`progressBarSmallHeight` 14.

- Uso: `bar:setValue(valor, mínimo, máximo)` ou `bar:setPercent(p)`; a cor por `fill-source` (ou
  `bar:setFillSource`), com as imagens de `data/images/bars/`; o texto por cima em `bar.label` (o texto do próprio
  widget ficaria embaixo do preenchimento). O `UIProgressBar` dimensiona o filho `fill` (largura arredondada para
  baixo, some sem progresso); sem filho `fill` continua a barra antiga de cor sólida.
- Fundo trocável por `backdrop-source` (o `splittedBar` do aniversário usa `progressbar-grey-18px`).
- Barras de 3 segmentos (Bestiary, Bosstiary, Boss Slots; o oficial `CreatureUnlockProgress` é item C++): três
  `TibiaProgressBar` lado a lado, preenchidos por `Cyclopedia.SetBestiaryProgress(bar1, bar2, bar3, mortes, metas)`;
  imagem `-large` acima de 14 de altura, `-small` abaixo; todas verdes quando a última meta é alcançada.
- `TibiaSlimProgressBar` (QML `SlimProgressbar`): retângulo preto, borda 1, preenchimento de cor sólida 1 px para
  dentro, largura arredondada, altura `progressBarSlimHeight` 5; cor por `fill-color` ou `bar:setFillColor`.
  Usada no rastreador de mortes do Task Board.
- `ProgressBar` (cor sólida, texto no widget; fila de espera, updater, analyser, criaturas) **não** mudou: não há
  equivalente oficial direto para esses usos.

Controle deslizante (QML `TibiaSliderWithButtons`): linha sem espaço `[seta][trilho][seta]`; setas
`skin/classic/slider-button{left,right}-up` (`-down` apertada), que repetem segurando, com a dica "Hold Shift, Ctrl,
or Ctrl+Shift to modify the slider's step size" (`slider_button_tooltip`); trilho `slider-texture` repetido; alça
`scrollbar-handle-horizontal` de largura fixa 12 (pontas de 6), visível só quando há faixa (`from < to`). Passos
Shift 10, Ctrl 100 (`sliderModifierShift`/`Control`) e Ctrl+Shift 1000, que o `UIScrollBar` já tinha. Largura
preferida 175 (`sliderDefaultPreferredWidth`).

- `slider-hide-empty` (novo no `UIScrollBar`) esconde a alça quando máximo = mínimo.
- `HorizontalScrollBar` e `HorizontalQtScrollBar` são o `TibiaSlider`. A alça larga (`slider-size: 13`/`27`,
  `default-scroll`) e os ajustes de Lua que mantinham a alça visível (Store, mapa da Cyclopedia) saíram.

SpinBox (QML `TibiaSpinBox`, usado no oficial só na janela de dificuldade de boss): linha sem espaço com
`[ir ao mínimo][menos][campo][mais][ir ao máximo]`. Botões `TibiaButton` de 20 com os ícones
`icon-arrowskiptoend` e `icon-arrow` (e `-disabled`); os dois da direita são os mesmos ícones espelhados
(`imageMirrored`). Campo `TibiaIntField` de 50, número à direita. Menos e mais repetem segurando; botão que não
pode agir (no mínimo ou no máximo) fica desativado.

- O widget é o próprio campo (`UISpinBox`): o fundo e a moldura (`frame`) cobrem a linha e os quatro botões
  (`first`, `down`, `up`, `last`) ficam por cima, com margens negativas iguais ao `padding` (`$spinbox-padding`).
  Largura padrão 130 (`$spinbox-width`); numa caixa de entrada a largura estica e o campo cresce.
- Espelhamento: propriedade nova do motor `icon-mirrored: true` (Lua `setIconMirrored`/`isIconMirrored`),
  que desenha o ícone invertido na horizontal; nunca uma cópia da imagem virada.
- `SpinBox` e `InputBoxSpinBox` são o `TibiaSpinBox`. As imagens `spinbox_up`/`spinbox_down` saíram de uso.

Botão dentro do campo: as âncoras do filho contam a partir da área interna (descontado o `padding`). Por isso o
olho do `TibiaRevealTextField` usa `margin-right: -20` (1 de borda menos os 21 de `padding-right`).

Como usar numa tela:

```otui
// direto
TibiaTextSearchField
  id: search
  anchors.top: parent.top
  width: 120

// ou com um nome da tela, mudando só o que a tela precisa
CharSearch < TibiaTextSearchField
```

### Como criar um componente

1. Achar o componente `Tibia*` no QML e anotar medidas, cores e estados (ativo, desativado, marcado, foco, passando o mouse).
2. Faltando token, acrescentar em `0-tokens.otui` com o nome oficial.
3. Criar `data/styles/components/<controle>.otui` só com tokens e as imagens oficiais do `graphics_resources.rcc`.
   Espaçamento e margem com **um atalho só** (`padding: $textfield-padding`), nunca `padding-left`/`-top`
   separados: com as chaves separadas na base, a tela que escreve `padding: 0 3` e depois `padding-right: 16`
   perde o `padding-right` (o OTML atualiza no lugar as chaves que a base já tem). Variável só vale como valor
   inteiro, então o atalho vira um token (`&textfield-padding: 2 2 2 5`).
4. Testar offline todos os estados numa captura (`docs/skills/otclient-testes-offline.md`).
5. Registrar na tabela acima.

### Como migrar uma tela

1. Trocar o estilo próprio da tela pelo componente (`MeuCampo < TibiaTextField`), apagando as linhas que repetiam fonte, cor, moldura e espaçamento.
2. Manter só o que a tela muda de propósito, com um comentário do porquê. Exemplo: `ChatListEdit` usa `$text-list-value`, porque é a cor dos valores da lista.
3. Trocar as cores soltas que sobrarem por tokens.
4. Capturar a tela antes e depois.

Uma tela só é migrada quando é editada por outro motivo, ou quando a migração é a tarefa. Não se migra tudo de uma vez sem testar cada tela.

## 5. Situação

Levantamento de 2026-12-10, nos `.otui` de `modules/`:
- 1399 cores soltas; as mais comuns são `#c0c0c0` (630 vezes), `#909090` (100) e `#707070` (77);
- 630 repetições de `font: Verdana Bold-11px`;
- 4 usos de variável.

| Item | Situação |
|---|---|
| Tokens do `TibiaStyle.qml` | feito: paleta, cores de texto, margens, botão, campo de texto, combo, tabela, tooltip, scrollbar, barras |
| `TibiaTextField`, `TibiaPasswordField`, `TibiaTextSearchField` | feito, testado offline |
| Migradas para o campo de texto | `CharSearch` (Cyclopedia), `CharacterTradeEdit` (Character Trade), `ChatListEdit` (console), `SocialEdit`/`SocialSearchEdit` (Social) |
| `TextEdit`, `PasswordTextEdit`, `MultilineTextEdit` e derivados (`InputBoxLineEdit`, `SpinBox`, `BotTextEdit`), cerca de 100 usos | feito em 2026-12-10: herdam o componente; 63 linhas que só repetiam o padrão saíram de 33 telas; `AccTextEdit` (sem uso) apagado |
| `TextQtEdit`, `HiddenTextQtEdit`, `HiddenTextQtToggleEdit` (login, criar conta, criar personagem, Boss Difficulty, Proficiency, Task Board, minimapa) | feito em 2026-12-10, conferido com o QML do login (`eMailAddressTextField`, `passwordTextField`) e da criação de conta: antes 22 de altura, fonte `verdana-11px-antialised`, moldura de 4 linhas e olho de 19x20 com imagem própria; agora o campo oficial com 20 e o olho oficial. Na criação de conta, o espaço da coluna de campos passou de 1 para 3, para manter o passo de 23 que os rótulos seguem |
| Barras de rolagem verticais: `VerticalScrollBar`, `VerticalQtScrollBar` e derivados (cerca de 120 usos) | feito em 2026-12-10: herdam o `TibiaVerticalScrollBar`; 90 linhas repetidas (`pixels-scroll`, `pixel-scroll` escrito errado, `width: 12`) saíram de 46 arquivos |
| `TibiaTableView` e a tabela de atalhos (Opções → Controles) | feito em 2026-12-11, testado offline (tabela de exemplo e a página de atalhos com 450 linhas). Era o único uso da `UITable`: a moldura, o cabeçalho declarado à mão e as colunas de separador saíram; colunas por `setColumns` (Action 287, First Key 96, Second Key o resto); linha de 20 passou a 16 (a oficial `tableViewRowHeight`), escolhida `#585858` como antes. As outras tabelas do jogo (Highscores, Bestiary, Reward Wall, histórico da Store etc.) são listas feitas à mão e ficam para migrar uma a uma |
| Market: as 6 tabelas (ofertas do item, Minhas Ofertas e histórico, venda e compra) | feito em 2026-12-11, testado offline com ofertas simuladas. Larguras do QML: ofertas do item nome 244, quantidade e preços 130, data o resto (150); Minhas Ofertas e histórico item o resto, quantidade 60, preços 85, data 150 e Status 70 (Minhas Ofertas deixa os 70 vazios, como o oficial). Uma linha por oferta: saiu a paginação que só desenhava as linhas visíveis (o Lua das tabelas caiu de 3294 para 2358 linhas e o `.otui` de 2342 para 1124, com os estilos `MarketOfferWidget`/`MarketCurrentWidget`/`MarketHistoryWidget` e os cabeçalhos feitos à mão); oferta que não dá para aceitar fica apagada (`#808080`); a oferta escolhida continua escolhida quando a lista volta do servidor. Corrigido junto: o histórico ligava a rolagem à barra de Minhas Ofertas (as duas abas tinham o mesmo id). Em português, "Quantidade" e "Preço por peça" não cabem nas colunas oficiais de 60 e 85: a coluna leva `shortText` ("Qtd.", "Preço/peça"), usado só quando o título inteiro não cabe (em inglês fica "Amount" e "Piece Price") |
| `TibiaDisabledOverlay`: as 18 coberturas copiadas à mão (action bar ×5, Cyclopedia ×2, Depot Search, Imbuing, roupa, Reward Wall, Spell List, Store, Try Hireling, Task Board ×2, Gem Atelier, `DitherCover`) | feito em 2026-12-11, testado offline (xadrez conferido pixel a pixel em 4 tamanhos). A `ditherpattern.png` local era 32x32 e passou a ser a oficial de 40x40 (mesmo xadrez); onde a imagem era esticada sem repetir (Charms da Cyclopedia em 40x40) os quadrados deixam de crescer. As 5 da action bar deixaram de segurar o mouse, como no oficial. Ficam como estavam: a `opacity` 0.65/0.85 da roupa e do Try Hireling (não há no oficial; foi ajuste aos prints) e a cobertura do Forge, que é HTML/CSS |
| `TibiaTextArea`: Bug Report (`ReportText`, 6 caixas), livro/carta (`game_textwindow`), descrição do VIP e Quest Log (só leitura) | feito em 2026-12-11, testado offline (componente com texto longo, só leitura e desativado; janela de livro aberta por `onGameEditText` simulado). As caixas desenhadas com `border-width` deram lugar à moldura oficial; a barra fica a 1 px da borda. Ficam como estavam: `MultilineTextEdit` do Loot Splitter, do `client_textedit` e do `InputBoxTextEdit` (sem tela oficial correspondente), e os campos do bot |
| `TibiaSidebarWidget`: os 25 cabeçalhos copiados à mão (Skills, VIP, Battle, Party, containers, Depot Search, Trade, Prey, Quest Tracker, Imbuements, Unjustified Points, Spell List, Bestiary Tracker, Kill Tracker, 10 analisadores, bot) | feito em 2026-12-11, testado offline (Skills, VIP, Battle aberta e minimizada, container, Depot Search, Quest Tracker, Prey). Unificado: título em Verdana negrito `#909090` (havia `#9d9d9d`, `#dfdfdf` e fonte monocromática), minimizada com 19 px (era 20, com a borda de baixo cortada), largura 176 (era 192; os painéis já davam 176). Removidos os widgets vazios do cabeçalho (`miniwindowHeaderBevel`, `bevelHighlight`, `bevelShadow`, `miniwindowHeaderBorder`). O Prey desenhava o próprio `text` no meio do cabeçalho; não desenha mais. Ficam como estavam: os botões extras do OTClient (cadeado, nova janela, filtro, menu), a faixa de redimensionar sem o ícone `windowresizer.png`, `MiniQtWindow`/`MiniQtScrollableWindow` (menu de baixo do login) e `PhantomMiniWindow` (painel principal) |
| Bloco com título: as 26 cópias com `t2pixel-up-frame-borderimage` (imagem **fora** do rcc oficial: cabeçalho desenhado sobre a moldura) em Blessings, Social, Cyclopedia (Character, Bestiary, Bosstiary, Boss Slots, Charms, Houses ×2, Map, Bestiary Tracker), Highscores, Imbuing, Proficiency, Wheel (×6), Fragment Workshop (×3), Gem Atelier | feito em 2026-12-11, testado offline (7 estilos criados e capturados; texto pelo estilo e pelo Lua). Mudanças: título a 1 px (alguns estavam a 2 ou deslocados −1); o Imbuing perdeu o título duplicado; `CharStoreSection` põe as linhas no filho `rows`; os `Panel` trocados mantêm `phantom`. Depois, o Forge (HTML/CSS) passou para `2pixel-up-frame-borderimage` + faixa `2pixel-up-header-smoother` no `.transfer-header` (captura da aba Transfer) e os arquivos `t2pixel-up-frame-borderimage.png` e `_2.png` foram apagados. Fica como estava: nenhuma tela antiga foi passada para o painel com recuo, porque os filhos delas têm margens medidas a partir da borda |
| Áreas com rolagem e barra irmã declarada à mão (131 pares `vertical-scrollbar`) | feito em 2026-12-11: todas usam a barra própria. Primeiro 37 áreas de 30 arquivos; depois as outras 94 (mini janelas e seus módulos, Market, Cyclopedia, Outfit, Store, Stash, Inspect, Reward Wall, roda, console, Terminal, Character Trade, Report, campos de texto, bot). Posição da barra medida antes e depois em 97 delas: igual em 91; mudaram de propósito Server List, `dev_otui` ×3 (barra de 10 px passou a 12, a oficial) e Select Character (a barra estava 7 px acima da lista desde a troca do diálogo; agora acompanha a lista). As 13 sem medida (Cyclopedia Items ×5 e Magical Archives ×2, Proficiency, roda ×3, grade da Cyclopedia ×2) foram calculadas pelas âncoras. `padding-right` que já reservava a barra caiu 12; `$!on: width: 0` saiu (o estado nunca era aplicado: a barra fica sempre `on`); o Lua de Depot Search, mini janela e roupa deixou de mexer na barra que não existe mais ou passou a usar `padding-right` |
| Linhas de opção com slider nas Opções (`OptionText` com `HorizontalQtScrollBar` dentro, `OptionScaleScroll`, `OptionScaleScrollMarked`) | feito em 2026-12-11: 37 linhas são `TibiaMenuSlider`; `OptionScaleScrollMarked` (sem uso) saiu |
| Controles deslizantes (`HorizontalScrollBar`, `HorizontalQtScrollBar`, cerca de 60 usos: Opções, Market, quantidade, Store, mapa da Cyclopedia) | feito em 2026-12-10: herdam o `TibiaSlider`; 40 linhas repetidas saíram de 12 arquivos |
| Abas de cor da janela de roupa (desenhadas com bordas à mão) e `TabBarButton` | feito em 2026-12-10: usam o `TibiaTabButton` sobre a `TibiaTabBar` |
| Barras de abas no topo das janelas (Forge com imagens de texto pronto, Cyclopedia `CyclopediaTab`, Social `SocialTab`/`SocialTabActive`, Task Board `TaskBoardTab`, Roda `WheelTabButton`) | feito em 2026-12-11: todas são `TibiaDialogTabBar` (Cyclopedia e Social compactas, com 200 e 150); o Forge usa os ícones oficiais `icon-fusion/-transfer/-conversion/-history` e o texto traduzível |
| Abas do console (`ConsoleTabBarButton`, botão de só leitura) | feito em 2026-12-10: imagens oficiais `console-tab-passive`/`-active`; a tira `console_button` saiu |
| Barras de progresso montadas à mão: Boss Slots (Cyclopedia) e barra semanal do Task Board | feito em 2026-12-10: usam o `TibiaProgressBar`; testes `taskboard` 53/53 e `cyclopedia` 5/5 |
| Barras de progresso montadas à mão: Bestiary, Bosstiary e Boss Slots (segmentos), Prey, Imbuing, Reward Wall, Aniversário, rastreador do Task Board | feito em 2026-12-10: usam `TibiaProgressBar`/`TibiaSlimProgressBar`; saíram `BestiarySegment`, as imagens `imbui-progress`/`imbui-timer-bg` e as faixas do aniversário desenhadas linha a linha; testes `cyclopedia` 5/5, `taskboard` 53/53, `rewardwall` 11/11, `anniversary` 8/8 |
| Estilos de texto das telas com o texto `Dialog` copiado (40) | feito em 2026-12-10: herdam `TibiaText` |
| `Label` antigo e cores `#C0C0C0` escritas em instâncias (cerca de 570) | a fazer: trocar por `TibiaText` ao editar cada módulo |
| Campo `<input>` das telas HTML com 4 px a mais de altura (o motor HTML soma o `padding` ao tamanho; o `TextEdit` passou a ter 2 px em cima e embaixo) | feito em 2026-12-10: o motor aceita `box-sizing: border-box` e o `html.css` o usa em `input`; saíram os descontos de 4 px da janela do NPC; `npcdialog` 86/86. janela de magias (action bar): busca 343x21 e Parameter 265x16 escritos como totais, a conferir em jogo |
| Teste `charactertradewindow` procurava a lista pelo estilo antigo `QtComboBoxPopupScrollMenu` | feito em 2026-12-10: procura pelo id `<combo>PopupMenu`; 24/24 |
| Caixas de valor com moeda montadas à mão | feito em 2026-12-10: 16 viraram `TibiaCurrencyView` (rodapé da Cyclopedia: ouro, charm points, minor charm echoes; Market: ouro e coins nas três abas; Roda: ouro e fragmentos do rodapé, custo de ouro e de fragmentos do Fragment Workshop, custo de revelar gema; saldo do Character Trade); o Lua escreve na caixa e usa `setTooLowBalance` em vez de cor fixa (em 2026-12-11 os saldos do jogador passaram a `TibiaCurrentBalanceView` e o Lua deixou de escrevê-los: Market, Roda, rodapé da Cyclopedia, Character Trade, Prey (ouro e wildcards), Imbuing, Proficiência (dust nas duas janelas), rodapé do Forge e, como `TibiaCoinBalanceLongView`, as coins da Store; ficou à mão o saldo de orbes da Proficiência, que é contagem de item e não saldo do servidor); ficaram as medidas em print com recuo próprio (Reward Wall, Proficiência) e as que carregam mais coisa (preço do charm, itens e casas da Cyclopedia, mapa) |
| Botões só de imagem com `-up`/`-down` montados à mão | feito em 2026-12-10: 28 `UIButton` viraram `TibiaIconButton` (limpar busca, setas e zoom do minimapa, borracha, fechar/minimizar da mini janela, subir container); 8 com borda e texto viraram `TibiaButtonBlue`, `TibiaButton` ou `TibiaButtonVeryDarkGrey` (Prey, Task Board, Roda, Charms, Character Trade, abas da Cyclopedia, busca do container); depois, os de base `UIWidget`/`UICheckBox`/`TibiaImageButton`: Expert Mode (os dois), dobrar painel do mapa
da Cyclopedia, páginas do container, girar roupa e girar hireling, borracha (analyser, Roda, depot, stash) e
remover bolsa do Quick Loot (o Lua não troca mais a imagem: `source-disabled`). Por fim, as molduras cinzas com
ícone e texto viraram `TibiaButton` marcável (no QML, 65 `TibiaButton` com `checkable`, 11 com
`imageAnchor: left`): entradas de menu das Opções, da Cyclopedia (personagem), da Store e da árvore
(`41-treeview`), com `padding: 0` para os ícones manterem as margens medidas; a moldura de fora delas é
`TibiaFrame1PixelDown`; `CheckBoxButton` é `TibiaButton` com `__class: UICheckBox` (o clique alterna);
`CharacterAppearance` (sem uso) saiu; `/images/ui/button-grey-up`/`-down`, cópias de `ui/buttons/`, saíram.
Opções conferidas na captura (fechada e com Controls aberta) |
| Ícones de ajuda montados à mão (41) | feito em 2026-12-10: herdam `TibiaGuiHelp`; Opções conferidas na captura |
| `ProgressBackground` (Cyclopedia) | ficou só como fundo do valor do Boss Slot (não é barra) |
| `SpinBox`, `InputBoxSpinBox` (caixa de entrada, seletor de item, janela de quantidade) | feito em 2026-12-10: herdam o `TibiaSpinBox`; o seletor de item passou a 330 de largura para caber os dois |
| Janela de dificuldade de boss (botões e campo montados à mão, ícone `icon-arrowskip`) | feito em 2026-12-10: usa o `TibiaSpinBox`, como no oficial; testes `tests/lua/bossdifficulty` 21/21 |
| `CheckBox`, `QtCheckBox` e derivados (cerca de 100 usos) | feito em 2026-12-10: herdam o `TibiaCheckBox`; 129 linhas repetidas saíram de 33 arquivos, e as distâncias de texto (15, 16, 17 e 18 conforme a tela) viraram uma só |
| Botões de opção: `CheckBoxCircle` e derivados (criar conta, criar personagem, Opções, atalhos, action bar, Cyclopedia, Quick Loot, Social) e os `CheckBox` com imagem redonda do Market e da Roda | feito em 2026-12-10: herdam o `TibiaRadioButton`; 74 linhas repetidas saíram (fonte, cor, imagem, distâncias de 15 a 18, `hover` branco que não existe no oficial, `text-offet` escrito errado) |
| Imagens soltas de opção marcada (Outfit, Store `tryhireling`) | ficam: são desenhos dentro de outro widget, não botões |
| Botões marcáveis (`ButtonBox`, `ButtonBoxRounded`, `fakeCheckBox`, com a imagem antiga `button`) | feito em 2026-12-11: viraram `CheckBoxButton` (`TibiaButton` checkable, como os filtros `oneHandFilterButton` do QML): filtros Level/Voc./1H/2H dos itens da Cyclopedia e os quatro modos de uso do Hotkeys (ainda num `UIRadioGroup`); os três estilos e `MarkListItem` (sem uso) saíram |
| `ThickCheckBox` e menus marcáveis (`PopupMenuCheckBox`, opções dos menus da Battle, dos containers e das Skills) | feito em 2026-12-11: as quatro cópias (cada uma com fonte, cor e destaque próprios) e as entradas sem marca desses menus herdam `TibiaContextMenuEntry`/`TibiaContextMenuCheckEntry`; `ThickCheckBox` saiu |
| `Button`, `QtButton` e derivados (cerca de 400 usos) | feito em 2026-12-10: herdam o `TibiaButton`; a tira `buttons` (que não era a oficial) e a `button` saíram do botão; 56 botões só de imagem (minimapa, Cyclopedia, analyser, Market, Roda, spinbox) passaram a `TibiaImageButton`; botões azuis e verdes com imagem na tela (Loot Splitter, Reward Wall, Store) viraram `TibiaButtonBlue`/`Green`; 45 linhas repetidas saíram (`cipsoftFont`, branco); a caixa de mensagem da Store usa `TibiaButtonBlue` |
| `ComboBox`, `QtComboBox` e derivados (41 usos; Cyclopedia, Depot Search, Stash, Highscores, Opções, Store, Roda, caixa de entrada) | feito em 2026-12-10: herdam o `TibiaComboBox`; as imagens `combobox_square`, `combobox_new` e `combobox_rounded` (não oficiais) saíram; `ComboBoxRounded` (sem uso) e os estilos de lista `Qt`/`Rounded` foram apagados; 29 linhas repetidas e 4 grupos de estilos de lista vazios saíram; o filtro do Magical Archives (botão que abre menu) usa as mesmas imagens |
| Molduras e separadores (cerca de 220 separadores, 30 caixas pelos nomes antigos) | feito em 2026-12-10: nomes antigos herdam os componentes; 111 blocos `UIWidget` com a imagem escrita à mão em 30 arquivos viraram o componente (54 `1PixelDown`, 15 `2PixelUpFilled` e variantes, 42 separadores verticais); separador com as imagens oficiais em duas linhas |
| Molduras com imagem à mão que sobraram (borda diferente da oficial, `image-clip`, base `Panel`/`QtPanel`/`ScrollablePanel`, janelas e menus de 3 px) | a conferir caso a caso, ao editar cada módulo |
| Janelas `Window`/`MainWindow` (imagem `popupwindow`, não oficial, título branco antialiased, recuo 36) e `NewMainWindow` | feito em 2026-12-10: herdam o `TibiaDialog`; moldura oficial `dialog-frame-borderimage` também nas caixas de mensagem, `WindowPanel`, `FloatingInputWindow` (VIP), confirmação da Store, inspetor do `dev_otui` e diálogo do NPC (HTML); `popupwindow` saiu; 31 alturas de janela caíram 7 px; conferidas em captura Enter Game, Select Character, caixa de mensagem, caixa de entrada e Opções |
| `FlatPanel` (`panel_flat`, não oficial) | feito em 2026-12-11: `FlatPanel`/`ScrollableFlatPanel` usam a moldura oficial `TibiaFrame1PixelDown` (`1pixel-down-frame`), assim como `Creature`, `FlatLabel` (janela de atribuir ação), `MessageBoxShopWindow`, o bot e o mod `game_tasks` (a barra verde virou cor de fundo); a mensagem do diálogo de compra concluída da Store é `TibiaReadOnlyTextArea`, como o `storePurchaseSuccessDialog` oficial; `LightFlatPanel`, `OptionContainer` e `StoreFlatLabel` (sem uso) saíram |
| Imagens dos módulos fora da organização do `rcc` | a fazer |

Efeitos visuais (sombra, opacidade, recorte, rotação) e a regra "código ou imagem": [design-visual.md](../praticas/design-visual.md#efeitos-visuais-código-ou-imagem).
