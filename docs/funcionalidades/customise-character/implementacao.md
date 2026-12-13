---
tipo: funcionalidade
status: vivo
area: customise-character
versao: "15.40"
---

# Customise Character: notas de implementação

## Janela refeita pelo QML oficial (2026-12-12)

Fontes: `OutfitDialog.qml`, `OutfitDialogLayout.qml`, `OutfitSelection.qml`, `OutfitPresetSelection.qml`,
`OutfitPreviewPanel.qml`, `outfitdialog.js` e o `client.exe` 15.40. Medida contra o print oficial da janela.
Testada **offline** (suíte `outfitwindow`, 18 casos, e capturas em inglês e português); falta conferir em jogo.

Arquivos: `modules/game_outfit/outfitwindow.otui` e `outfit.lua`; a prévia é o componente `TibiaOutfitPreviewPanel`, o mesmo
da janela "Try" da Store.

Como funciona agora:

- Tamanho 756x537. A altura segue as linhas de "Change Appearance": sem montarias ou familiares a linha some e a janela
  encolhe; com asas, aura, efeitos ou shader (extras do servidor, não oficiais) ela cresce.
- Piso: objeto 429 com os sprites do jogo, ampliado 2x. Andando, um piso a cada 600 ms.
- Lista: primeiro o que é possuído, por id; depois Golden Outfit, Royal Costume e o que a Store vende (azul). As células
  mostram todos os addons que o personagem tem, não só os marcados.
- **Ok só abre com tudo o que aparece possuído**: outfit ou montaria da Store, dourado ou royal pode ser experimentado, mas
  não confirmado (o Enter também não faz nada).
- Os addons desejados são lembrados: voltam a ser marcados no próximo outfit que os tiver.
- Com montarias, uma está sempre escolhida (a primeira, se nenhuma veio do servidor) e "Mount" diz se ela é usada.
  "Show Outfit" só pode ser desmarcado com "Mount" marcado.
- A busca e o "Only mine" recomeçam a cada lista; "Only mine" não existe para familiares.
- As cores ficam fechadas para familiar, preset e para outfit ou montaria sem camada de cor.
- Presets: nenhum vem escolhido ao abrir; "Rename" abre a caixa "Rename Preset" (até 60 letras). `ASSUMED(15.40)`: a frase
  "Enter a new name for the preset:" é a dos presets de atalho, porque só o título desta caixa foi identificado.
- Copy e Paste usam a área de transferência do sistema, com o texto do cliente oficial: base64 de um JSON. Tudo:
  `{name, outfit:{id, firstAddOn, secondAddOn, color}, mount:{id, color}, summon:{id}}`; cores:
  `{head, torso, legs, detail}`. Dá para trocar visuais entre clientes.

No motor (2026-12-12, testado offline com bytes reais; exige o executável dessa data ou mais novo):

- `Outfit` guarda as quatro cores da montaria (`mountHead`, `mountBody`, `mountLegs`, `mountFeet` no Lua). `getOutfit` as lê
  em todo pacote com montaria, então a cor aparece também no mapa, inclusive nos outros jogadores.
- `0xC8`: o familiar em uso e as cores da montaria chegam à janela (as cores vêm mesmo sem montaria).
- `0xD3`: envia as cores da montaria. `g_game.changeOutfit(outfit, randomMount, onFoot)`: a pé, a montaria escolhida vai com o
  byte "montado" em 0, como no oficial. Sem o terceiro argumento, vale montado quando há montaria.
- Na linha "Mount", a paleta, o Copy e o Paste de cores agem na montaria, só quando ela tem camada de cor (ex.: 1282).
  Preset salvo antes desta versão não tem essas cores e não muda as atuais.

Nome azul (2026-12-13): o C++ guarda o id da oferta das três listas (roupas `{id, nome, addons, modo, oferta}`,
montarias e familiares `{id, nome, modo, oferta}`) e o modo do familiar, que antes era descartado (familiar da Store
aparecia como comprado). Clicar no nome azul chama `modules.game_store.openOffer(oferta, nome)`: abre a Store e pede a
oferta pelo id; com id 0 busca a oferta pelo nome. O Canary (2026-12-13) manda, na montaria, o id da montaria (é o id da
oferta no catálogo) e, na roupa, `0x100000 + looktype`: os ids das ofertas de roupa são dados ao carregar o catálogo, e
o pedido `OPEN_OFFER` da Store traduz esse número para a oferta da roupa (`GameStore.getOfferIdByOutfitLookType`, pelos
`sexId` dos dois sexos). O Canary não lista familiares da Store.

As seções abaixo são do histórico; onde divergirem, vale esta.

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Customise Character refeita (2026-11-29)

- Layout em `modules/game_outfit/outfitwindow.otui` (752x534), o mesmo da janela "Try On" da Store;
  `data/styles/40-outfitwindow.otui` ficou só com os estilos usados por outras telas.
- Figuras novas: `data/images/ui/outfits/floor-stone.png` (montada com os pisos de
  `tryhireling-floor.png`, recortados de print do cliente oficial; o piso não existe em
  `graphics_resources.rcc`). Apagadas em 2026-12-12: o piso agora é o objeto 429 do jogo. O "i" é o oficial `show-gui-help-grey` (hoje em `data/images/icons/`).
- "Random Mount" exigiu C++: `g_game.onOutfitWindowMountState(mounted, randomMount)` e
  `g_game.changeOutfit(outfit, randomMount)`. Executável anterior em `backup-exe/2026-11-29-before-random-mount/`.
- Com "Mount" desmarcado o cliente envia montaria 0, porque o servidor monta sempre que recebe uma.
- Testado só offline (dados simulados).
- Presets: lista de uma coluna (218x100); "New" não marca o preset; Rename, Save e Delete só com um marcado;
  com "Preset" escolhido as cores ficam fechadas. No "Ok", partes não possuídas de um preset ficam de fora.
- Wings, aura, efeitos e shader não existem no oficial: só aparecem quando o servidor envia. Estilo criado
  dentro de painel com `layout` não pode ter `anchors` (o cliente aplica o estilo pela metade).

