---
tipo: funcionalidade
status: vivo
area: customise-character
versao: "15.40"
---

# Customise Character: notas de implementação

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Customise Character refeita (2026-11-29)

- Layout em `modules/game_outfit/outfitwindow.otui` (752x534), o mesmo da janela "Try On" da Store;
  `data/styles/40-outfitwindow.otui` ficou só com os estilos usados por outras telas.
- Figuras novas: `data/images/ui/outfits/floor-stone.png` (montada com os pisos de
  `tryhireling-floor.png`, recortados de print do cliente oficial; o piso não existe em
  `graphics_resources.rcc`). O "i" é o oficial `show-gui-help-grey` (hoje em `data/images/icons/`).
- "Random Mount" exigiu C++: `g_game.onOutfitWindowMountState(mounted, randomMount)` e
  `g_game.changeOutfit(outfit, randomMount)`. Executável anterior em `backup-exe/2026-11-29-before-random-mount/`.
- Com "Mount" desmarcado o cliente envia montaria 0, porque o servidor monta sempre que recebe uma.
- Testado só offline (dados simulados).
- Presets: lista de uma coluna (218x100); "New" não marca o preset; Rename, Save e Delete só com um marcado;
  com "Preset" escolhido as cores ficam fechadas. No "Ok", partes não possuídas de um preset ficam de fora.
- Wings, aura, efeitos e shader não existem no oficial: só aparecem quando o servidor envia. Estilo criado
  dentro de painel com `layout` não pode ter `anchors` (o cliente aplica o estilo pela metade).

