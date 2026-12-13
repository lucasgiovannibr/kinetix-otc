---
tipo: analise
status: em-andamento
area: exaltation-forge
versao: "15.40"
---

# Exaltation Forge: revisão da janela contra o cliente oficial

Feito em 2026-12-13. Há código alterado (`modules/game_forge/`, `modules/corelib/ui/uidialogtabbar.lua`,
`data/locales/pt.lua`). **Testado offline** com a suíte `forge` (`powershell -File tools\run_lua_tests.ps1 -Suite forge`,
30 verificações, jogador e pacotes simulados, capturas em português e inglês). **Não testado em jogo**; nenhum pacote foi
alterado.

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| QML oficial (`recursos-exe-1540/qml`): `ExaltationForgeDialog`, `FusionPage`, `TransferPage`, `ConversionPage`, `ConversionPanel`, `HistoryPage`, `ExaltationResultDialog`, `TibiaDialogTabBar`, `TibiaButton`, `TibiaStyle` | 15.40 | montagem da janela, medidas, cores, quando cada texto aparece |
| `bin/client.en.qm` (textos oficiais em inglês) | 15.40 | texto exato de títulos, dicas de hover, ajuda, resultado e bônus |

## 2. Como a janela é montada no oficial

De cima para baixo, largura 500 (468 de área útil):

| Parte | Altura | Observação |
|---|---|---|
| `TibiaDialogTabBar` (Fusion, Transfer, Conversion, History) | 36 | não compacta; ícone à esquerda, tooltip = nome da aba |
| espaço | 5 (`marginRelated`) | |
| página da aba | 313 | |
| espaço | 5 (`marginRelated`) | |
| `TibiaHorizontalSeparator` | 2 | |
| espaço | 10 (`marginUnrelated`) | |
| linha de botões | 20 | 4 `TibiaCurrentBalanceView` (gold 130, dust 130, slivers 52, exalted cores 52, espaço 5) e Close |

Outros dados usados: fonte Verdana 11 bold; verde de sucesso `#44AD25` (`green1`), vermelho `#D33C3C`; histórico com
colunas Date 150 e Action 95, rodapé "Page %1/%2"; porcentagens de Success Rate e Tier Loss em verde quando o exalted
core está marcado e em vermelho de aviso quando não.

## 3. Diferenças encontradas e o que foi feito

| # | Diferença | Correção |
|---|---|---|
| 1 | A barra de abas começava 7 px abaixo do lugar, o separador ocupava 18 px e o rodapé passava da moldura de baixo | a `<window>` do HTML começa o conteúdo a 36 px do topo (`data/styles/custom.css`); o oficial começa a 29 (`TibiaDialog.topMarginsToContent`, o mesmo `$dialog-content-top` do design system). A janela da Forge leva `padding-top: 29px` e a barra entra direto nela, sem margem negativa nem `<div>` em volta; separador com 5 px acima e 10 abaixo; conteúdo de 391 px, a soma do QML (`game_forge.css`) |
| 2 | Texto da aba por cima do ícone ("Transferir", "Histórico") | o motor desenha o texto no widget inteiro e ignora o padding; o recuo oficial (`leftPadding` 15, +2 marcada) passou a ser dado por `text-offset` e, se a tradução for longa, o texto começa logo depois do ícone (`UIDialogTab:updateLook`). Vale para todas as janelas que usam a barra |
| 3 | Abas sobrepostas 1 px | `margin-left: 1` entre abas (`layoutTabs`) |
| 4 | Janela só em inglês, com parte dos textos diferente do oficial | todos os textos passam por `tr()` com o texto oficial como chave; 107 traduções novas em `data/locales/pt.lua` |
| 5 | Resultado de falha dizia "Your fusion attempt was failed." | oficial: "Your fusion attempt failed."; sucesso e Convergence também com as frases e os títulos oficiais ("Fusion Result", "Convergence Fusion Result", "Tier Transfer Result", "Convergence Tier Transfer Result") |
| 6 | Textos de bônus da fusão diferentes do oficial | os 8 textos oficiais ("Neat! The used %d dust were not consumed." etc.) |
| 7 | Dicas de hover incompletas | casos oficiais que faltavam: lista vazia, sem item doador escolhido, item de tier 0 x perda de tier, falta de dust ou de cores, 1 x vários exalted cores, limite de dust no máximo; hover do checkbox Convergence da fusão |
| 8 | Com Convergence marcada na fusão o texto padrão continuava o da fusão comum | as 4 linhas oficiais da Convergence fusion |
| 9 | Ícones "i" do texto padrão sem dica | tooltip com o texto oficial de ajuda (o que é fusão, classificações, cores, bônus por tier) |
| 10 | Rodapé do histórico "1/2" | "Page 1/2" (`Página 1/2`) |
| 11 | Verde do resultado `#4a8738` | `#44ad25` |

### Achados do teste em jogo (2026-12-13)

| # | Defeito visto em jogo | Causa e correção | Conferido |
|---|---|---|---|
| 12 | Itens do botão de forja desenhados fora dele (um acima, outro abaixo do preço) | as três peças (item, setas, item) somavam exatamente os 128 px do botão e a última quebrava de linha; a última peça passou a ter só a largura do item (sobram 8 px) e a linha tem tamanho fixo. **Não reproduzido offline** (nem com item 64x64, nem com clique real): confirmar em jogo | só visual offline (posição não mudou) |
| 13 | Botões "Melhorar para 65%" / "Reduzir para 50%" pareciam desativados e piscavam ao clicar | usavam imagem própria com `*image-clip` trocado por código, somado ao estado pressionado. Agora são o botão padrão marcável (`*checked`): 108 x 20, imagem afundada quando marcado, texto cinza só quando não pode ser usado; caixa de custo 2 px depois (antes cobria a borda do botão). A dica de hover acompanha o estado ao clicar (oficial `onCheckedChanged`) | suíte `forge` |
| 14 | "Gerar 3" e "Gerar 1" com o ícone longe do texto | texto e ícone lado a lado no HTML se separam quando o texto muda; viraram um widget só (`ForgeSliverInline`, `ForgeCoreInline`) | suíte `forge` (captura após trocar o texto) |
| 15 | Histórico: botões de página altos e por cima do separador, linhas saindo da moldura | a linha de página estava dentro da moldura da tabela; agora fica abaixo dela (5 px), com 20 px de altura e botões de 86 px, como no QML. Botão sem página some por opacidade e mantém o lugar | suíte `forge` |
| 16 | Baú entregue antes de a animação do resultado terminar | **não alterado, sem confirmação do oficial**. Canary (`Player::forgeFuseItems`): cria o exaltation chest e o põe no jogador na mesma chamada, antes de mandar o 0x8A. Cliente oficial (`ExaltationResultDialog.qml`): a animação é toda local (cerca de 1 s parado, piscadas, setas, 1 s de transição, texto) e o botão só fecha a janela; nenhum pedido ao servidor depende do fim dela, e o 0x8A não traz tempo. Ou seja, nada no cliente segura a entrega: se o oficial entrega depois, é o servidor que atrasa, e isso não achamos em fonte (tibia.com, TibiaWiki, TibiaQA só dizem que o baú vem da fusão). A janela oficial é modal, o que pode dar a impressão de entrega depois | - |

| 17 | Abas e tabela do histórico desenhadas por cima da moldura de 1 px (canto de cima à esquerda) | o HTML zera o `padding` dos elementos e com ele a moldura dos componentes; `.tabs-bar` e `.history-table-view` devolvem `padding: 1px` (466 + 2 de largura). As grades de itens não tinham o defeito | suíte `forge` e cantos ampliados na captura |

### 3.1 Histórico: migrado para o `TibiaTableView`

Feito em 2026-12-13, testado offline (suíte `forge`). A `<table>` do HTML saiu; a lista é o `TibiaTableView` do design
system (`ForgeHistoryTable` em `forge_values.otui`: linhas de 30, célula de duas linhas), preenchido por
`ForgeController:fillHistoryTable`. Passaram a valer os pontos do oficial que faltavam: cabeçalho de 16 px com
separadores, texto na cor `$text-textfield`, colunas Date 150 (149 + borda) / Action 95 / Details o resto, linha
escolhida (`#585858`).

### 3.2 Componentes: o que a janela usa e o que ainda é feito à mão

Já são componentes do design system: `TibiaDialogTabBar` (abas), `TibiaItemSelectionGrid` (4 grades de itens),
`TibiaCurrentBalanceView` (4 saldos do rodapé), `TibiaTableView` (histórico), `TibiaButton` (Close, Previous/Next
Page, Improve/Reduce, pelo `<button>` do HTML), `TibiaCheckBox` (Convergence, pelo `<input type="checkbox">`) e o
separador horizontal.

Trocados em 2026-12-13 (testado offline, suíte `forge`):

| Peça | Antes | Agora |
|---|---|---|
| Caixas de valor (custos de dust, cores, preço, "2/1", custos da Conversão) e os valores sem caixa ("Gerar 3", "100 a 120") | `ForgeValue` com imagens próprias e o código `layoutForgeValue` (65 linhas, saiu) | `TibiaCurrencyView` (`forge_values.otui` só dá tamanho e moeda); texto por `*text`, vermelho por `*too-low-balance="self:isLow(...)"`; sem caixa pela chave nova `flat: true` |
| Ícones "i" do texto padrão | `<img info.png>` | `<TibiaGuiHelp>` |
| Cobertura do que não pode ser usado | `<div>` com `ditherpattern` no CSS | `<TibiaDisabledOverlay>` |

O `TibiaCurrencyView` foi aprimorado para funcionar em página HTML (vale para todas as telas): reposiciona texto e
ícone quando o tamanho chega depois e quando o texto muda (no HTML o tamanho do texto novo só é medido no quadro
seguinte), e ganhou `flat: true`. Suítes `storeui`, `rewardwall`, `wheel`, `market`, `cyclopediaui`, `taskboard`,
`options` e `charlist` rodadas depois da mudança, todas sem falha.

Trocados em seguida, no mesmo dia (testado offline, suíte `forge`, 26 verificações):

| Peça | Antes | Agora |
|---|---|---|
| Painéis com título (2 por aba em Fusion e Transfer, 3 colunas da Conversão) | `<div>` com a moldura no CSS + `<span class="transfer-header">`; colunas com as imagens próprias `conversion-body` e `conversion-header-line` | `<TibiaFrame2PixelUpFilledWithCaption *text="...">` |
| Molduras de item 66x66 (8) | `<div>` com a imagem `item66` | `<TibiaFrame1PixelDownBackdrop>` (componente novo em `frame.otui`: `1pixel-down-frame` sobre `backdrop-dark-grey`) |
| Caixas de descrição (6) | `<div>` com a moldura no CSS | `<TibiaFrame2PixelUpFilled>` |
| Botão de forja (2) e botões da Conversão (3) | `<div>` com as imagens próprias `bigger-button` / `bigger-button-disabled` | `<TibiaButton>`; sem poder usar, `TibiaDisabledOverlay` no lugar da imagem `forge-empty`: 1 px para dentro no botão de forja (`anchors.margins: 1`) e 2 px (marginNarrow) nos da Conversão, como o QML |
| Janela de resultado | imagem própria `boxdragon` (400x277, dragão parado desenhado nela) e título posicionado à mão | `<window *title>` padrão + `<TibiaDialogHeaderDragon>` (dragão com os olhos acendendo, como o oficial) |

Para os componentes funcionarem com conteúdo de página HTML dentro deles, mudou no design system (vale para todas
as telas): o título do `TibiaFrame2PixelUpFilledWithCaption` e a moldura do `TibiaFrame1PixelDownBackdrop` levam
`position: absolute` (ficam fora do fluxo do conteúdo), e o `UICaptionFrame` recoloca o título quando o tamanho ou o
padding chegam depois. Suítes `storeui`, `rewardwall`, `wheel`, `market`, `cyclopediaui`, `taskboard`, `options`,
`charlist`, `bossdifficulty`, `storeconfirm`, `proficiencyui` e `houses` rodadas depois, sem falha.

CSS: 146 linhas a menos; saíram as regras sem uso (`.base-*-bg`, `.fusion-text-chance-cost`, `.default-line`,
`.transfer-requirement-item-cost`, `.conversion-column-item-cost`, `ForgeDustPair`).

O que ficou:

- **Cores e fontes por token**: feito. O CSS aceita `$token` (o motor resolve os tokens de `0-tokens.otui` nos valores);
  o CSS da Forge não tem mais cor nem fonte escrita.
- **Medidas dos painéis** (prints do usuário em jogo, 2026-12-13: conteúdo encostado na borda de baixo e descrição por
  cima do painel): os dois painéis seguem agora o QML (`ExaltationForgeFusionPage`): conteúdo 22 px abaixo do topo e
  5 px acima da base, 5 px entre os blocos, 2 px entre moldura/botão e a caixa de valor. Painel de cima 109, de baixo
  115 (era 127, com a descrição entrando 5 px por cima), descrição 79. Coberto por teste nas abas Fusion e Transfer.
- Limites do motor e o que vale corrigir no C++: `docs/projeto/motor-html-melhorias.md`. Corrigidos no motor em
  2026-12-13: tamanho do texto atrasado (item 1) e página HTML apagando o padding/tamanho dos componentes (item 3).
- **Botão de forja e ícones de ajuda** (prints do usuário em jogo, 2026-12-13: item caindo para baixo do botão,
  quadriculado cobrindo a borda de baixo e da direita, ícone "i" colado ao texto). O conteúdo do botão segue o QML: uma
  faixa de 100x32 centralizada (14, 17), item ancorado à esquerda, `icon_3arrows` no meio e o resultado à direita,
  todos em posição absoluta (nada quebra para a linha de baixo); sem item, mostra "?" setas "?" como o oficial
  (`noObjecSelectedComponent`), em vez de botão vazio. O quadriculado ia 4 px para dentro por um defeito do motor
  (posição absoluta contada duas vezes, corrigido em `docs/projeto/motor-html-melhorias.md`) e agora fica 1 px para
  dentro, 126x64. As linhas de ajuda deixaram o `flex` (que guardava a posição do fim do texto da primeira montagem):
  o ícone vem 5 px (marginRelated) depois do texto e centralizado nele, como o `RowLayout` do QML. Suíte `forge` com
  34 verificações. O deslocamento de 1 px do conteúdo com o botão pressionado (`verticalCenterOffset` do QML) não foi
  feito.
- **Increase Dust Limit e janela de resultado depois da correção do motor** (print do usuário em jogo, 2026-12-13:
  montes de dust saindo do botão e o "a" fora do meio de "730 a 750"). Posições absolutas que tinham sido acertadas
  em cima do defeito antigo (offset contado duas vezes) passaram aos valores reais: os dois montes seguem o QML
  (`showDoubleIcon`: 64x64 centrados no botão de 128x66, deslocados (-25, +5) e (+25, -5), ou seja (7, 6) e (57, -4));
  o Close do resultado volta a alinhar com o fim do separador (`right: 15px; bottom: 14px`); o dragão do resultado
  zera a margem de -97 do próprio estilo OTUI (que o motor agora mantém) e fica 2 px sobre a moldura. A segunda linha
  do limite virou "730 [dust] a 750 [dust]" centralizada como um todo: cada valor é um `ForgeDustInText`
  (`TibiaCurrencyView` com `fit-width: true`, da largura do texto e do ícone) e o "a" é a chave `to` traduzida, com
  4 px de cada lado. Suíte `forge` com 38 verificações.
- **Imagens próprias sem uso**: as 11 (`boxdragon`, `bigger-button`, `bigger-button-disabled`, `conversion-body`,
  `conversion-header-line`, `conversion-column-header`, `forge-empty`, `info`, `button`, `cardBg`, `scrollarea`) foram
  apagadas em 2026-12-13 com autorização do usuário, depois de conferido que nada as usa. `info-bg` também não aparece
  em nenhum arquivo da Forge, mas não estava na lista: ficou.
- A página continua HTML/CSS (herdada do upstream); as janelas já padronizadas (Store, Market, Roda) são OTUI.

## 4. Tradução

- As chaves em `pt.lua` são o texto oficial em inglês, igual ao do Lua. Como `tr()` sempre passa por `string.format`,
  um `%` literal é escrito `%%` na chave e na tradução ("100%% success rate").
- Nomes próprios ficaram em inglês: "Exaltation Forge", dust, slivers, exalted cores, tier, gold.
- `pt.lua` é ISO-8859-1: editar só por script com `encoding='latin-1'`.

## 5. Pendências

| Item | Situação |
|---|---|
| Teste em jogo (fusão, transferência, conversão, histórico, resultado com bônus) | a fazer |
| Modo só leitura (forja portátil): oficial acrescenta "Visit the Exaltation Forge to carry out a %1." e desativa as ações | não implementado |
| Ícones dentro dos textos de bônus e de hover (o oficial mostra a moeda no meio da frase) | não implementado; hoje só texto |
| Tipos de ação "Convergence Fusion" / "Convergence Transfer" no histórico | o pacote do histórico não distingue; conferir em jogo |
| Peças feitas à mão que têm componente (seção 3.2, itens 1 a 9) | a migrar |
| Bônus "BackfillDust" do oficial | número do bônus no pacote não identificado |
