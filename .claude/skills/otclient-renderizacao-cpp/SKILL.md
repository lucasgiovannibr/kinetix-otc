---
name: otclient-renderizacao-cpp
description: Mudanças no motor C++ do OTClient: itens ampliados nítidos (releaseFrameBuffer nearest), UIItem:setCenterContent, framebuffer de efeitos e mísseis, campos novos de pacote, bindings Lua com meta.lua, compilar com tools\build_local.cmd e instalar o exe. Use quando algo aparece borrado, cortado ou com tamanho errado, ou a correção exige C++.
---

> Cópia de `docs/skills/otclient-renderizacao-cpp.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: renderização e alterações no motor C++

## Objetivo e escopo

Usar quando a correção não é possível só em Lua/OTUI: imagem borrada, item com tamanho errado,
efeito ou míssil cortado, criatura fora de posição, campo de pacote que o Lua não recebe.
Cobre `src/client/uiitem.*`, `uieffect.cpp`, `uimissile.cpp`, `thingtype.*`, `item.*`,
`src/framework/graphics/drawpool*`, bindings Lua e compilação.

## Quando NÃO usar

- Para problema só de layout, cor ou texto em `.otui`/HTML: `otclient-otui-html-limitacoes` ou `otclient-design-visual`.
- Para compilar o **servidor**: `otclient-canary-local`.
- Para um módulo novo que só usa bindings existentes: `otclient-modulo-janela` (nenhum C++ necessário).

## Regras e padrões consolidados

- Chamada OpenGL só na thread principal; desenhar sempre via `g_drawPool`.
- `UIItem`, `UIEffect` e `UIMissile` desenham num framebuffer temporário e depois escalam para o
  retângulo do widget. O primeiro framebuffer temporário do pool FOREGROUND é suavizado.
- `releaseFrameBuffer(dest, flipDirection, nearest)`: com `nearest = true` o framebuffer é desenhado
  sem suavização só naquele desenho. `UIItem` usa isso quando a ampliação é fator inteiro.
- `antialiasingMode` das opções afeta só o mapa (framebuffer do `MapView`), não a interface.
- Não recriar a textura de um framebuffer fora do desenho: ela nasce vazia e pisca preta até o próximo redesenho. Filtro
  com `setSmooth`; tamanho com `DrawPool::setNextFramebufferSize`, junto dos objetos gravados.
- Itens de vários tiles (2x2) têm área desenhada menor que o sprite; para mostrá-los bem, usar
  a área visível: `ThingType::getContentRect` / `Item::getContentRect`.
- `UIItem:setCenterContent(true)` (Lua): desenha só os pixels visíveis, centralizados, sem esticar;
  1x em áreas até 127px, 2x em 128px+.
- Efeitos e mísseis: framebuffer com o tamanho completo do sprite (`m_width/height`), senão cortam.
- A textura carrega em segundo plano. Antes disso `ThingType`/`Item:getExactSize()` retorna 0; a criatura
  retorna ao menos o tamanho do sprite (32) e **guarda** o valor. Medir só depois de desenhar.
- `UICreature:setSharpScaling(true)` amplia a criatura por fator inteiro sem suavizar (padrão desligado).
- Função nova chamada pelo Lua é testada antes (`if widget.setSharpScaling then`): o usuário pode estar com
  um executável anterior.
- Binding novo para Lua: registrar em `src/client/luafunctions.cpp` **e** documentar em `meta.lua`.
- Arquivo `.cpp` novo: `src/CMakeLists.txt` **e** `vc18/otclient.vcxproj`.
- `GameFeature` nova: `src/client/const.h` e `modules/gamelib/const.lua` com o mesmo número.
- Funções inline no header não podem usar tipos só declarados (ex.: `ThingType` em `item.h`):
  mover a implementação para o `.cpp`.

### Compilação e instalação

- Compilar: `tools\build_local.cmd` (no bash: `cmd //c 'tools\build_local.cmd'`).
  Saída: `D:\OT SERVER\CLIENTES\otclient-build\bin\otclient.exe`.
- Instalar: copiar `otclient.exe` e `otclient.pdb` para a raiz do projeto **só com o cliente
  fechado**, depois de guardar o anterior em `backup-exe\<data>-<motivo>\` (nunca como `otclient*.exe`
  na raiz: o cliente apaga).
- `LNK1235` em `otclient_core.lib`: apagar a lib e o `.obj` recém-gerado e compilar de novo.
- Lua/OTUI/HTML/CSS/imagens não precisam recompilar: basta reabrir o cliente.

## Checklist / fluxo de trabalho

1. Confirmar com captura ampliada que o defeito é de renderização (borrado, cortado, deslocado).
2. Medir no cliente (`getExactSize`, retângulos) depois que a textura carregou.
3. Fazer a mudança mais restrita possível (parâmetro novo com padrão antigo) para não afetar outras
   telas.
4. Se expor algo ao Lua: `luafunctions.cpp` + `meta.lua`.
5. Compilar, verificar erros, instalar com o cliente fechado.
6. Capturar antes/depois e conferir outras telas que usam o mesmo widget.
7. Avisar o usuário o que mudou fora da tela pedida.

## Exemplos já resolvidos

- **Sombra de widget (drop shadow, 2026-12-10)**: `UIWidget::drawShadow` desenha o widget e os filhos num
  framebuffer temporário do tamanho do FOREGROUND (coordenadas absolutas e `clipping` continuam valendo) e o devolve
  deslocado e pintado com a cor da sombra (`bindFrameBuffer(size, cor)`). Igual ao `MultiEffect` do oficial: uma
  silhueta só, sem escurecer em dobro nas sobreposições. Estilo `shadow-offset`, `shadow-color`, `shadow-opacity`.
  Correção 2026-12-14: a cor passada a `bindFrameBuffer` era gravada no estado de fora e não era desfeita; depois
  do info banner (sombra preta), os itens do inventário e da mochila saíam como silhuetas pretas. Agora a cor fica
  em `m_framebufferColors` (uma por nível) e só tinge o desenho de volta no `releaseFrameBuffer`.

- **Ícone espelhado (2026-12-10)**: `icon-mirrored` (Lua `setIconMirrored`) desenha o ícone invertido na
  horizontal, como o `imageMirrored` do QML (setas do `TibiaSpinBox`). Método de desenho
  `HORIZONTALLY_FLIPPED_RECT` no `DrawPool` (`g_drawPool.addHorizontallyFlippedTexturedRect`), que entra no hash
  do pool para não ser pulado como repetição do desenho sem espelho.

- **Dust da Forge borrado**: item de 32px em widget de 64px saía suavizado; com `nearest` em
  ampliação inteira ficou nítido. Vale para qualquer item em 2x/3x.
- **Primeiro dust do limite da Forge borrado**: ficava 64x62 (cortado em 2px), escala quebrada;
  virou o widget `ForgeDustPair` com os dois itens em 64x64.
- **Móveis da Store grandes e borrados** (Artist Chest 39px, Vengothic Table 43px, Artist Shelf 64px,
  Verdant Cabinet 61px, Artist Table 53px): eram esticados até o quadro; com `setCenterContent`
  ficaram em tamanho real na lista e 2x no detalhe.
- **Previews do Magical Archive**: efeitos como Rage of the Skies cortados; framebuffer passou a
  usar o tamanho completo do sprite.
- **Home da Store**: campo `disabled` adicionado em `HomeOffer`.
- **Erro de compilação**: `getContentRect` inline em `item.h` usava `ThingType` incompleto; movido
  para `item.cpp`.
- **Recuo das linhas longas da conversa com NPC**: `WrapOptions::hangingIndent` (tag OTUI
  `text-wrap-indent`); `BitmapFont::wrapText` põe espaços depois de cada quebra criada por ele. Os mapas
  texto original → texto quebrado (`buildSrcPosToDrawPosMap` em `uiwidgettext.cpp` e
  `UITextEdit::updateDisplayedText`) pulam esses espaços, senão os links de palavra (`[text-event]`) e a
  seleção ficam deslocados. Padrão 0: as outras telas não mudam.
