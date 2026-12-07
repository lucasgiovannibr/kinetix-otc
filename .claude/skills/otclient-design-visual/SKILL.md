---
name: otclient-design-visual
description: Padrão visual das janelas do OTClient: janelas NewMainWindow, cards TitledBox, SunkenBox, DarkField, DitherCover, fontes e cores dos textos, botões, estados desativados com ditherpattern, receitas de card e campo, itens reutilizáveis, estilos base de data/styles/15-boxes.otui, migração e checklist de consistência. Use ao criar ou editar qualquer janela, bloco, texto ou controle.
---

> Cópia de `docs/skills/otclient-design-visual.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: design visual das janelas (consistência)

> **Imagem só do oficial:** toda imagem vem de `graphics_resources.rcc` (`D:\OT SERVER\CLIENTES\Imagens Tibia 15.40\rcc\qresource\res\graphics_resources.rcc`). Nunca recortar de print nem editar uma imagem para imitar; se não existir lá, avisar o usuário.

## Objetivo e escopo

Usar ao criar ou editar qualquer janela, bloco, texto, item ou controle, para que a tela siga o mesmo visual
das já refeitas. Valores, decisões e o plano de migração estão em `docs/praticas/design-visual.md`. Para copiar
um print com precisão, usar junto `otclient-ui-reproducao-prints`.

## Quando NÃO usar

- Para medir um print e copiá-lo pixel a pixel: `otclient-ui-reproducao-prints` (use junto; esta define o padrão, aquela a medição).
- Para erro de sintaxe ou comportamento estranho do `.otui`/HTML: `otclient-otui-html-limitacoes`.
- Para lógica, eventos e ciclo de vida do módulo: `otclient-modulo-janela`.

## Decisões fixas (2026-11-30)

1. Diálogo novo ou refatorado: `NewMainWindow` (título `Verdana Bold-11px` `#909090`). `MainWindow` é legado:
   não usar em tela nova e não trocar fora de uma refatoração da tela.
2. Card: `TitledBox` (montagem oficial da Prey). `t2pixel-up-frame-borderimage` é legado.
3. Título de card com `text-offset: 0 1`, ainda a conferir em captura ampliada.
4. `verdana-11px-monochrome` (login, atalhos de Opções): pendente de medição; não alterar.
5. Estilos base em `data/styles/15-boxes.otui`; módulo não cria cópia de card, caixa, campo ou quadriculado.
6. Uma imagem, um arquivo: compartilhada fica na pasta central de `data/images/` (tabela "Onde cada imagem
   mora" do o guia de design visual) e todos os estilos usam o mesmo caminho.

## Regras

- Mini janela lateral: `MiniWindow`. Tamanho e posições do print, `margin-*` absolutas a partir da borda.
- Fonte padrão `Verdana Bold-11px`; botão `cipsoftFont`; menu `verdana-11px-rounded`; parágrafo de linhas de
  13px `Verdana Bold-11-px-lowspace`; tooltip global, sem mexer.
- Cores: texto `#c0c0c0`, título `#909090`, destaque `#f4f4f4`, desativado `#707070`, botão `#ffffff`,
  erro `#d33c3c`. Não inventar tons.
- Molduras pelo estilo base: `TitledBox`, `RaisedBox`, `SunkenBox`, `DarkField`, `DitherCover`. Variação de
  tamanho, posição, `background-color` da `SunkenBox` e `opacity` da `DitherCover` é permitida; nova moldura ou
  cor vai para `15-boxes.otui`.
- Botão `cipsoftFont` desativado: `cipsoftFont-alpha` + `#6f6f6f` + `opacity: 1`.
- Nada encosta por cima da borda de uma área: barra, X e ícone recuam 1px.
- Um tipo de controle por tela: `QtCheckBox`, `QtComboBox`, `TextQtEdit`, `VerticalQtScrollBar`.
- Imagem nova só depois de procurar em `graphics_resources.rcc` (nome e pixels) **e** no repositório:
  `python tools/find_duplicate_images.py <nome>` (compara pixels; precisa do Pillow, sem ele só acha bytes
  iguais). Recorte de print é avisado.
- Ícone que pode servir a mais de uma tela (cadeado, setas, ajuda, sim/não, moedas) nasce em
  `data/images/icons/`, com o nome oficial; nunca na pasta de um sistema (`game/<sistema>/`) ou do módulo.
- Imagem que um segundo módulo precisa vai para a pasta central, com o nome oficial (hífen); não copiar.
- Mover ou apagar imagem: mapear antes todos os usos, inclusive caminhos montados com `..` em Lua, nomes soltos
  em `.otml`, caminhos relativos do módulo e `src/`. "0 refs" na ferramenta não prova que está sem uso.

### Itens reutilizáveis

- Slot deriva de `Item` (34px, `item.png`) ou `UIItem` (sem moldura). Um estilo por papel: 34 virtual, 66 de
  detalhe (`item66.png`), 32 sem moldura. Antes de criar outro, procurar um com o mesmo papel
  (`StashItem`, `InspectSlot`, `LootItem`).
- Moldura de raridade só com `ItemsDatabase.setRarityItem`; tier só com `ItemsDatabase.setTier`.
- `virtual: true` quando o item é só desenho; contagem por `setItemCount`/`setDisplayCount`.
- Ampliação só por fator inteiro; móvel grande com `setCenterContent(true)`; cama com `setSouthPartnerId`.
- Preço ou saldo: `DarkField` com valor centralizado e ícone logo depois (`margin-left: 1`).
- Ouro: `/images/icons/icon-goldcoin`. Ajuda: `/images/icons/show-gui-help-grey`. Sim/não:
  `/images/icons/icon-yes` / `icon-no`. Limpar: `/images/ui/buttons/button-clear-20x20-up/-down`.
  Tibia Coin: `/images/icons/icon-tibiacoin` e `icon-tibiacointransferable`. Fundo de preço:
  `/images/ui/price-box`. Botão azul: `/images/ui/buttons/button-blue-up/-down`.
  Estrelas: `/images/icons/icon-star-gold/-silver/-dark/-inactive`. Barras laranja e verde:
  `/images/bars/progressbar-<cor>-<large|small>`.
- Criatura: `setSharpScaling(true)` (testar se existe) e medir só depois de desenhar.

## Receitas

### Card

```otui
TitledBox
  id: summary
  size: 218 120
  anchors.top: parent.top
  anchors.left: parent.left

  Label
    anchors.top: parent.top
    anchors.left: parent.left
    margin-top: 22
    margin-left: 7
```

```lua
window.summary.title:setText(tr('Summary'))
```

Não redeclarar o filho `title` no `.otui` (cria um segundo widget com o mesmo id).

### Caixa afundada, relevo e campo de valor

```otui
SunkenBox
  id: preview
  size: 134 134
  background-color: #404040

DarkField
  id: price
  size: 66 20
```

Preço com ícone: copiar a estrutura de `CharmPriceBox` (`Value` centralizado, `Icon` em
`anchors.left: Value.right`) sobre um `DarkField`.

### Controle desativado com quadriculado

```otui
Button
  id: buy

DitherCover
  id: buyDither
  anchors.fill: buy
```

```lua
window.buyDither:setVisible(not window.buy:isEnabled())
```

A âncora `parent` usa a área interna (padding) do pai: dentro de um `Button` (padding 10) a cobertura
encolheria. Por isso ela é irmã do controle, ancorada pelo id e declarada depois dele (fica por cima).

### Slot de item

```otui
Item
  id: slot
  virtual: true
```

```lua
slot:setItemId(id)
ItemsDatabase.setRarityItem(slot, slot:getItem())
ItemsDatabase.setTier(slot, slot:getItem())
```

## Migração de uma tela existente

Uma janela por vez: capturar antes, trocar as cópias locais pelos estilos base, apagar o estilo local sem
uso, capturar depois e comparar. Só pode mudar o que a tabela "Impacto por tipo de troca" do o guia de design visual prevê
(card legado → `TitledBox` e `MainWindow` → `NewMainWindow` mudam o desenho; as demais trocas não). Atualizar
o "Estado da migração" do guia.

## Unificar imagens duplicadas

1. `python tools/find_duplicate_images.py <nome>`: grupo, caminhos e referências (por pixels). Conferir também
   o nome oficial comparando os pixels com `graphics_resources.rcc`.
2. Buscar o nome em `src/`, `modules/`, `mods/`, `data/` e `init.lua`, inclusive montagens com `..`, pastas
   guardadas em variável (`ICONS .. nome`), nomes soltos em tabelas Lua (`'icon-yes'`), nomes de cursor no
   `cursors.otml` e texturas de fonte (`texture:` nos `.otfont`). Se o código monta o
   caminho a partir da pasta do módulo, trocar a entrada pelo caminho completo e aceitar os dois formatos.
3. Trocar todas as referências para o caminho central (mover com `git mv` a cópia que vira a central); apagar as
   cópias só quando a busca não achar mais nada. Cópia com pixels diferentes só sai se não tiver uso.
4. Abrir as telas afetadas (teste offline) e olhar o `otclient.log`.
5. Um grupo por vez; anotar no o guia de design visual.

## Checklist de consistência visual

- [ ] `NewMainWindow` em diálogo novo; `MiniWindow` em mini janela; nada de `widget-borderimage` em diálogo
- [ ] Cards e caixas pelos estilos de `15-boxes.otui`, sem cópia local
- [ ] Toda imagem conferida com `graphics_resources.rcc/images` (e `skin/classic`)
- [ ] Nenhuma imagem nova que já exista no repositório; compartilhada na pasta central
- [ ] Fontes e cores só da tabela do o guia de design visual
- [ ] Título de card alinhado (`text-offset: 0 1`) conferido em captura ampliada
- [ ] Slots derivados de `Item`/`UIItem`, raridade e tier pelos helpers, nenhum estilo de slot repetido
- [ ] Ícone de moeda pelo caminho único; preço com `DarkField`
- [ ] Barras, X e ícones recuados 1px da borda
- [ ] Estados capturados: normal, hover, pressionado, marcado, desativado, vazio, texto longo ("...")
- [ ] Itens e criaturas nítidos (fator inteiro)
- [ ] Nenhum controle antigo ao lado de um novo
- [ ] Textos por `tr()`, com inglês e português; larguras conferidas nos dois (ver `otclient-modulo-janela`)
- [ ] Captura comparada com o print; diferenças restantes informadas
- [ ] o guia de design visual atualizado (estado da migração, nova decisão ou inconsistência)

## Exemplos já resolvidos

- **Prey**: origem do `TitledBox` (`PreySlot`), da `SunkenBox` (`PreySunken`) e do `DarkField` (`PreyField`).
- **Assign Spell / Assign Object**: botão desativado com `cipsoftFont-alpha`.
- **Customise Character e Try On**: `tryhireling-panel` com topo 19, porque o `MiniPanel` ficava 3px alto.
- **Stash e Inspect**: `StashItem` (34 virtual) e `InspectSlot` (66), bases da proposta `ItemSlot`.
