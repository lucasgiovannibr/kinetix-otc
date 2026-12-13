---
tipo: projeto
status: ponto-no-tempo
area: motor
versao: "15.40"
---

# Motor HTML/CSS: o que vale corrigir no C++

Levantamento de **2026-12-13**, feito ao trocar as peças da Exaltation Forge por componentes
(`docs/funcionalidades/forge/analise.md`). Lista o que hoje é contornado em Lua/CSS, onde está a causa no motor e
quanto custa corrigir. Os itens 1, 3, 4 e 6 foram corrigidos no C++, o 2 e o 5 foram medidos e não precisam de correção
(ver "Corrigido"). Medição offline nas suítes `forge` e `htmlmotor` (página mínima).

O motor é o código de `src/framework`, compilado neste PC (`tools\build_local.cmd`). Toda correção abaixo exige
recompilar e trocar o `otclient.exe` (cliente fechado, backup em `backup-exe/`), e afasta o código do repositório de
origem (`mehah/otclient`), o que dá mais trabalho ao trazer atualizações dele.

## Resumo

| # | Limite | Causa | Correção | Tamanho | Risco |
|---|---|---|---|---|---|
| 1 | Tamanho do texto atrasado depois de `setText` numa página HTML | `UIWidget::setText` (`src/framework/ui/uiwidgettext.cpp`): em HTML não chama `updateText()`, só agenda (`scheduleHtmlTask(PropUpdateSize)`); `getTextSize()` devolve `m_textSize` antigo | Medir os glifos na hora (`calculateGlyphsPositions`) antes de agendar o layout | pequeno (1 função) | baixo |
| 2 | Texto desenhado na área toda do widget, ignorando o padding | `UIWidget::drawSelf` (`uiwidget.cpp`): `drawText(m_rect)`; a quebra de linha usa `getWidth()` | Desenhar e quebrar pela área interna (`getPaddingRect()`) | pequeno no código | **alto**: muda todo widget OTUI com padding e texto (botões, campos, abas); só é seguro se valer apenas para `isOnHtml()` ou por uma chave nova de estilo |
| 3 | Página HTML zera padding e tamanho do componente usado como tag | `data/styles/html.css`: regra `* { padding: 0; width: auto; height: auto ... }` aplicada por cima do estilo OTUI do componente (`htmlmanager.cpp`, `applyStyleSheet`) | A regra universal não deveria sobrescrever o que o estilo OTUI do componente definiu | médio (cascata em `htmlmanager.cpp`) | médio: páginas existentes contam com o zero |
| 4 | `margin-bottom` (e `margin-top` em alguns filhos) não empurra o irmão seguinte | cálculo de fluxo em `src/framework/ui/uiwidgethtml.cpp` (2400 linhas); não isolado | Investigar caso a caso com página mínima de teste | desconhecido | médio |
| 5 | `position: absolute` com `left/top` às vezes soma ao fluxo | `uiwidgethtml.cpp` (`updateSize`, `getVirtualParent`): o pai de referência sobe até o primeiro não estático; a página precisa de `position: relative` no pai | Provavelmente uso, não defeito; confirmar com página mínima | pequeno | baixo |
| 6 | Filho próprio do componente (título, moldura) entra no fluxo do conteúdo HTML | o filho criado pelo estilo OTUI é tratado como elemento da página | Filhos vindos do estilo OTUI ficarem fora do fluxo por padrão | médio | médio |

**Não é limite** (corrigido neste levantamento): tokens do design system no CSS. `htmlmanager.cpp` já chama
`g_ui.resolveStyleAliases(styles)`, então `color: $text-negative` ou `font: $font-default` funcionam em qualquer CSS
de módulo. Conferido offline: a cor aplicada foi 211, 60, 60 (`#D33C3C`). O CSS da Forge já usa tokens.

## Corrigido

- **Item 1, em 2026-12-13.** `UIWidget::setText` (`src/framework/ui/uiwidgettext.cpp`) mede o texto novo na hora, também
  no caminho HTML (com a quebra de linha na largura atual, que no HTML vem ligada por padrão). O temporizador
  `UICurrencyView:layoutLater` saiu do componente. Executável anterior em
  `backup-exe/2026-12-13-antes-tamanho-texto-html/`. Testado offline: caso novo "engine: ... size of a new text" da suíte
  `forge` (falhava no executável anterior) e as demais suítes offline; não testado em jogo. As páginas HTML sem suíte
  (`game_compendium`, `game_console`, `game_modaldialog`, `game_shaders`, `game_skills`) não foram conferidas.

- **Item 3, em 2026-12-13.** `applyAttributesAndStyles` (`src/framework/html/htmlmanager.cpp`): num elemento que não é
  HTML comum (tag de componente, como `<TibiaTableView>`; a lista de tags comuns está em `isPlainHtmlTag`, com
  `window` entre elas), o que vem só da regra universal (`*`) do `html.css` não passa por cima do que o estilo OTUI do
  componente define. Largura e altura do OTUI (`width`, `height` ou `size`) são entregues ao layout HTML como tamanho
  CSS; quando o padding é o do próprio componente, o tamanho passa a incluir o padding (`box-sizing: border-box`, como
  no OTUI). Qualquer regra de classe, estilo inline ou valor herdado continua vencendo. A lista de componentes em
  `data/styles/custom.css` saiu, e a Forge usa os tamanhos oficiais inteiros (barra de abas 468 x 36, tabela 468 x 288).
  Executável anterior em `backup-exe/2026-12-13-antes-cascata-css-componente/`. Testado offline: as 38 suítes, sem
  falha; não testado em jogo. Fora da Forge, o único componente usado como tag com padding próprio é o
  `MultilineTextEdit` da janela Exiva (`game_console`), que passa a ter o recuo do `TibiaTextField`: não conferido em
  captura.

- **Item 2, conferido em 2026-12-13: não precisa de correção no HTML.** Numa página HTML o texto de um elemento
  (`<button>Próxima</button>`, `<p>...</p>`) é um nó de texto filho, e o filho já fica dentro do padding do pai;
  o próprio elemento não tem texto. Medido na suíte `forge`: o botão "Próxima" tem texto vazio e o filho com o texto
  começa 7 px abaixo (o padding). A correção foi escrita, compilada e testada (prints da Forge iguais antes e depois)
  e depois desfeita, para não divergir do motor de origem sem ganho; o executável instalado é o do item 3. O
  `--text-offset: 0 7` dos botões da Forge não fazia nada e saiu. O texto que ignora o padding é um limite das telas
  **OTUI** (`UIDialogTab` usa `text-offset` por isso), e mudar isso lá muda todo botão, campo e aba do cliente: fica
  como está.

- **Itens 4, 5 e 6, em 2026-12-13.** Isolados numa página mínima (suíte `htmlmotor`,
  `tests/lua/htmlmotor/zz_lua_tests_page.html`, 11 casos comparados com o que um navegador faz). Medido antes da
  correção: margens entre `div` já funcionavam; falhavam a margem entre componentes, a junção de duas margens e o filho
  próprio do componente.
  - **Item 4 (margens).** Três causas. (a) Componente usado como tag recebia `display: inline` da regra universal, e
    num elemento inline a margem de cima e de baixo não conta (é a regra do CSS). Agora o componente é
    `inline-block`, como uma imagem ou um botão (`applyAttributesAndStyles`, `htmlmanager.cpp`); regra da página
    continua vencendo. (b) Uma linha que começa debaixo de um bloco ignorava o `margin-bottom` do bloco; agora soma
    (`UIAnchorLayout::updateWidget`, `uianchorlayout.cpp`). (c) A junção de duas margens verticais conferia o
    `margin-bottom` do próprio elemento no lugar do `margin-top` (erro de digitação do motor de origem) e somava as
    duas; agora fica a maior, como no navegador.
  - **Item 5 (posição absoluta): não é defeito.** `left`/`top` contam a partir do pai posicionado mais próximo, o
    absoluto não ocupa lugar no fluxo: os três casos passaram antes de qualquer mudança. O que parecia soma era falta
    de `position: relative` no pai.
  - **Item 6 (filho próprio do componente).** Filho que não é elemento da página (o título ou a moldura que o estilo
    OTUI cria, ou um widget posto pelo Lua) entrava no fluxo e empurrava o conteúdo. Agora fica fora do fluxo
    (`skipInFlow`, `uiwidgethtml.cpp`) e só obedece às próprias âncoras. O `position: absolute` nos estilos de
    `frame.otui` deixou de ser necessário, mas ficou (não atrapalha e protege um executável antigo).
  - Executável anterior em `backup-exe/2026-12-13-antes-margens-e-fluxo-html/`. Testado offline: `htmlmotor` 11/11,
    `forge` 30/30 com capturas iguais às anteriores, e as demais suítes (ver `docs/praticas/build-e-testes.md`). Os
    `<div style="height: 2px">` da Forge viraram `margin-top: 2px`. Não testado em jogo; as páginas HTML sem suíte
    (`game_compendium`, `game_console`, `game_modaldialog`, `game_shaders`, `game_skills`) não foram conferidas, e são
    as que mais podem notar componentes passando de inline a inline-block.

- **Posição absoluta contada duas vezes, em 2026-12-13** (achado ao corrigir a Forge, prints do usuário em jogo). O
  item 5 passava na página mínima, mas quando o motor medía de novo uma caixa absoluta (texto trocado, elemento
  mostrado por `*if`), `UIWidget::updateSize` (`uiwidgethtml.cpp`) copiava `left`/`top` para as margens, e o
  `UIAnchorLayout` somava a posição outra vez: o quadriculado da Forge (`left: 2px`) ia 4 px para dentro e cobria a
  borda de baixo e da direita do botão. As margens agora guardam só o valor do CSS. Caso novo na suíte `htmlmotor`
  (15 casos), que falhava antes. Executável anterior em `backup-exe/2026-12-13-antes-absoluto-dobrado/`.
- **Achado, não corrigido no motor:** numa linha `display: flex`, quando o texto de um filho muda (tradução, troca de
  texto), o irmão seguinte fica onde o texto terminava na primeira montagem. Na Forge o ícone "i" das linhas de ajuda
  ficava colado ao texto em jogo e longe dele offline. Contornado na Forge com a linha em fluxo normal (o ícone é
  ancorado ao fim do texto e acompanha); falta reproduzir na página `htmlmotor` e corrigir.

## Como está contornado hoje

| # | Contorno | Onde |
|---|---|---|
| 2 | `text-offset` no lugar de padding (só em OTUI) | `UIDialogTab:updateLook` |
| 6 | `position: absolute` no filho, dentro do estilo do componente (já não é preciso; ficou) | `data/styles/components/frame.otui` |
| flex | linha de texto + ícone em fluxo normal, não `flex` | `.default-text` em `modules/game_forge/game_forge.css` |

## Recomendação

1. Item 1: feito.
2. Item 3: feito.
3. Item 2: não precisa no HTML (ver "Corrigido"); em OTUI não vale o risco.
4. Itens 4 e 6: feitos. Item 5: não era defeito.
5. Problema novo de layout HTML: reproduzir primeiro na página da suíte `htmlmotor`, com o valor que um navegador dá.

Alternativa sem tocar no motor: refazer em OTUI as janelas que ainda são HTML (a Forge é uma das poucas). As janelas já
padronizadas (Store, Market, Roda) são OTUI e não passam por nenhum destes limites.

## O que não foi verificado

- Nada destas correções foi testado em jogo.
- Se o repositório de origem já corrigiu algum destes pontos depois da versão que temos.
