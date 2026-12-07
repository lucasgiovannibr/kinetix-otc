---
tipo: funcionalidade
status: vivo
area: tutorial
versao: "15.40"
---

# Tutorial: dicas do servidor (0xDC) e escolha de vocação

Módulo `modules/game_tutorial/`. Referência: prints do cliente oficial 15.40 e capturas offline do nosso cliente
(2026-12-07).

## 1. Peças

| Camada | Arquivo | Papel |
|---|---|---|
| Pacote 0xDC (servidor → cliente) | `TUTORIALHINT`, só um `u8` (id da dica) | decide qual janela abre (tabela abaixo) |
| Pacote 0x6E (cliente → servidor) | `SETVOCATION`, um `u8` com a vocação | enviado por `g_game.sendTutorialChangeVocation` ao confirmar |
| Welcome + escolha de vocação | `template/html/tutorial.html` | popup "Welcome to Newhaven" e os 5 cards |
| Alternative Controls, Combat Basics, The World Awaits | `template/*.otui` | janelas pequenas com imagem oficial e Ok/Start |
| Lógica | `controller/tutorial_controller.lua` | hover, seleção, confirmação, abertura por dica |
| Dados | `const/vocations.lua` | textos, magias e equipamentos por vocação, ids das dicas |

## 2. Ids de dica e janelas

| Id | Janela | Situação |
|---|---|---|
| 1 | Alternative Controls (430x422, imagem `hint_01`, Ok) | feita, conferida com print |
| 2 | Welcome to Newhaven ("Journey on") e depois Choose your vocation | feita, conferida com prints |
| 3, 4, 5, 6, 11 | Combat Basics (430x470, imagem `hint_NN_vocation*` com strengths, "How to play" e spells, Ok): Knight, Paladin, Sorcerer, Druid, Monk | feita; só o print do Paladin foi conferido |
| 14 | The World Awaits (880x417, arte oficial com o texto "Dear Tibian", botão Start) | feita, conferida com print; id 14 vem do nome em `tutorialStep` `ASSUMED(15.40)` |
| 7 a 10, 13 | chegada ao continente (mapa com "Travel around", "Wolf Den") e "Welcome to the Main Continent" | **não feitas**: faltam prints |

Canary: `dawnport_tiles.lua` envia 1 e 2; outras dicas saem de NPCs e missões. Não conferi quando o servidor envia 14.

## 3. Escolha de vocação: o que foi acertado

- Textos dos cards em branco e negrito (`Verdana Bold-11px`), linha 1 a 62 px e linha 2 a 88 px alinhada ao topo.
  Paladin: "Bows, Crossbows and Holy Magic".
- Ícones de magia conferidos **pixel a pixel** contra a folha `spell-icons-32x32` com os prints: Knight 21/19,
  Sorcerer 102/41, Druid 46/**150**, Paladin 38/**152**, Monk **172**/166 (as três em negrito foram corrigidas).
  Equipamentos das cinco vocações conferidos visualmente (iguais).
- O banner "Welcome to Beginner Island!" é o oficial do popup de boas-vindas; "Choose your vocation" é o da escolha.
- Textos passam por `tr()`; pt em `data/locales/pt.lua`.

## 4. Duas variantes nos prints

Os primeiros prints oficiais mostravam a faixa **"Your goal: Reach level 8 and head for the main continent."** e
nenhum popup de boas-vindas (ilha com mar, estilo Dawnport). Os prints seguintes mostram o fluxo **Newhaven**
(Welcome → "Choose your vocation"). O padrão é o Newhaven, que é o mais novo. A faixa "Your goal" continua pronta:
`TutorialController.goalRibbon = true` (montada com as pontas da imagem oficial e `setColoredText`).
Confirmar qual vale para o servidor Canary 15.40.

## 5. Estado e pendências

- Testado **offline** (módulo temporário, sem servidor): todas as janelas acima, clique no Start (fecha), fluxo
  Welcome → lista, hover de Knight, Druid, Paladin e Monk. Falta testar em jogo com o Canary.
- O botão "Select X" do oficial nos prints novos é mais claro e suave que o nosso; não alterei.
- Conferir os Combat Basics dos outros quatro, as dicas 7 a 10 e 13, e os pop-ups de nível/Depot/Market.
