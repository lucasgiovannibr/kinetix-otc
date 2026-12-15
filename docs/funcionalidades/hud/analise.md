---
tipo: analise
status: em-andamento
area: hud
versao: "15.40"
---

# HUD: análise da página de Opções e do que ela controla

Feito em 2026-12-15. **As quatro etapas de correção foram feitas no mesmo dia** (seção 9). Os defeitos marcados "confirmado offline" foram reproduzidos no cliente com um jogador simulado; os marcados "código"
foram vistos só na leitura. Elas foram testadas offline (suítes `hud` e `hudmap`). **Nada foi testado em jogo** (ver
[roteiro-teste.md](roteiro-teste.md)).

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| `recursos-exe-1540/qml/OptionsPageHud.qml` | 15.40 | montagem da página e o que desativa o quê |
| `CreatureHUD.qml`, `HitpointsManaArcHud.qml`, `ArcProgressBar.qml`, `StatesBar.qml` | 15.40 | desenho no mapa, arcos, lista de condições |
| `client.en.qm` | 15.40 | textos (`optionsmenu_*`, `playerstatus_*`) |
| `client.exe`: `FUN_1400f9420` (padrões), `FUN_140278400` e `FUN_140278680` (ler e gravar a página) | 15.40 | chaves e valores de fábrica |
| `client.exe`: `FUN_1401fb7b0`, `FUN_140213e50`, `FUN_140213cc0`, `FUN_1405b6520` | 15.40 | condições: padrões, ler, gravar e filtro |
| `client.exe`: `FUN_140704f10`, `FUN_140705710` | 15.40 | quem tem HUD e o que aparece |
| `graphics_resources.rcc/images/creatures/` | 15.40 | folhas de ícones de 9x9 |

## 2. A página no oficial

São dois quadros e duas caixas soltas.

### 2.1 Primeiro quadro: duas colunas

| Show HUD for Own Character | Show HUD for Other Creatures |
|---|---|
| Show Bars | Show Name |
| Show Name | Show Health |
| Show Health | Show Marks |
| Show Mana | Show NPC Icons |
| Show Harmony, com "next to Health Arc" / "next to Mana Arc" | |
| Show Marks | |

Cada caixa do topo tem um ícone de ajuda. Desmarcada, **apaga a coluna inteira** e some com o HUD daquele grupo; as
marcas de baixo continuam guardadas.

### 2.2 Segundo quadro: arcos e condições

- Metade esquerda: **Show Arcs** e o tamanho (Small, Default, Large).
- Metade direita: **Distance** (0 a 100 %) e **Opacity** (**20** a 100 %). Ficam ativos com os arcos ligados **ou** com
  "Show in HUD" ligado, porque também valem para a lista de condições do mapa.
- Linha separadora e a tabela de condições (altura 100): Special Condition, Show in HUD, Show in Bar. As duas últimas
  têm uma caixa geral no cabeçalho. Setas para subir e descer, também por Up, Down, Page Up e Page Down.

### 2.3 Caixas soltas

**Show Customisable Status Bars** (barras em volta do mapa) e **Show Status Bars** (barra lateral), cada uma com ajuda.
Não há escolha de estilo aqui: no oficial ela fica no clique direito da própria barra.

## 3. Chaves e valores de fábrica

| Chave oficial | Padrão | Nosso |
|---|---|---|
| `playerHudEnabled`, `playerHudShowBars`, `playerShowName`, `playerShowHealth`, `playerShowMarks` | ligado | mesmos nomes, ligados |
| `playerShowMana` | ligado | `displayMana`, ligado |
| `playerShowHarmonySerene` | ligado | `displayHarmony`, ligado |
| `playerHudShowHarmonyLeft` | ligado (arco da vida) | `playerHudHarmonyLeft`, ligado |
| `creatureHudEnabled`, `creatureShowMarks`, `creatueShowNpcIcon` (escrito assim no oficial) | ligado | `creatureHudEnabled`, `creatureShowMarks`, `creatureShowNpcIcon`, ligados |
| `creatureShowName`, `creatureShowHealth` | ligado | `displayNames`, `displayHealth`, ligados |
| `playerHudShowArcs` | **desligado** | `healthcircle_hpcircle` e `healthcircle_mpcircle` (invertidas), desligados |
| `playerHudArcDistance` | 0,25 (25 % da largura do mapa) | `playerHudArcDistance`, 25 (%) |
| `playerHudArcOpacity` | 1,0 | `playerHudArcOpacity`, 100 (%) |
| `playerHudArcHeight`, `playerHudArcWidth` | 0,35 e 10 (Default) | `playerHudArcSize`, `default` |
| `specialConditionsOptions`: Show in HUD | **desligado** | desligado |
| `specialConditionsOptions`: Show in Bar | ligado | ligado |
| `statusBarEnabled` | ligado | `statsbar_dimension` |
| `statusPanelEnabled` | **desligado** | `game_healthinfo` |

Tamanhos do arco (espessura / altura em relação ao mapa): Small 6 / 0,21; Default 10 / 0,35; Large 16 / 0,56.

Os valores de fábrica só valem para quem ainda não tem a opção gravada: uma configuração existente continua como estava.
**Resetar** (`resetHudPage`, em `game_healthcircle.lua`) volta a página inteira a eles, com a ordem e as caixas das
condições e o estilo das barras (em cima, padrão).

## 4. Condições especiais

O estado chega quase todo do `0xA2`, um bit por condição. As outras vêm da caveira, do emblema e do próprio cliente.

| Ordem | Nome oficial | Origem | No HUD de fábrica | Antes da etapa 1 |
|---|---|---|---|---|
| 1 | Anniversary Calendar | bit 30 | sim | **falta** |
| 2 | Poisoned | bit 0 | sim | ok |
| 3 | Burning | bit 1 | sim | ok |
| 4 | Electrified | bit 2 | sim | ok |
| 5 | Bleeding | bit 15 | sim | ok |
| 6 | Agony | bit 27 | sim | ok |
| 7 | Powerless | bit 28 | sim | **ícone errado na barra** |
| 8 | Rooted | bit 19 | sim | ok |
| 9 | Feared | bit 20 | sim | ok |
| 10 | Drunk | bit 3 | sim | texto de OT server |
| 11 | Magic Shield | bits 4 e 26 | sim | só o bit 26 no HUD; na barra, dois ícones |
| 12 | Monk's Virtue bonus | bit 29 | sim | "mentor other", 18º, oculto no HUD, **ícone errado na barra** |
| 13 | Slowed | bit 5 | sim | ok |
| 14 | Haste | bit 6 | sim | ok |
| 15 | Logout Block | bit 7 | não | aparece junto com o bloqueio de PZ |
| 16 | Drowning | bit 8 | sim | texto de OT server |
| 17 | Freezing | bit 9 | sim | ok |
| 18 | Dazzled | bit 10 | sim | ok |
| 19 | Cursed | bit 11 | sim | ok |
| 20 | Strengthened | bit 12 | não | ok |
| 21 | Protection Zone Block | bit 13 | não | ok |
| 22 | In Protection Zone | bit 14 | não | ok |
| 23 | Resting Area | `0xA9` | não | **nunca aparece no HUD** |
| 24 a 26 | Lesser, Intense, Greater Hex | bits 16 a 18 | sim | "intenser", "sufferring" |
| 27 | Goshnar's Taint | bits 21 a 25 | não | ok no HUD |
| 28 | Bakragore's Taint | u8 do `0xA2`, nível 1 a 9 | não | **nunca aparece**: o byte é descartado |
| 29 a 34 | Yellow Skull, Party Mode, White, Red, Black, Orange Skull | caveira do personagem | sim | ok |
| 35 | In Guild War | emblema | não | ok (só o emblema verde) |
| 36 | Hungry | cliente | não | texto de OT server |

Na barra, todas as 36 vêm marcadas. Desde a etapa 1 as 36 estão no nosso cliente, nesta ordem e com estes padrões.

Regras do filtro (`FUN_1405b6520`), iguais para o HUD e para a barra:

1. a caixa geral da coluna e a caixa da linha precisam estar marcadas;
2. **Logout Block não aparece enquanto Protection Zone Block está ativo**;
3. os ícones seguem a ordem da lista do usuário;
4. ao carregar, condição desconhecida é descartada e a que falta entra no fim.

Cada condição tem dois textos: um curto para o ícone e um longo para a lista de Opções.

Alguns ícones mudam com o nível, e o texto curto acompanha:

- **Goshnar's Taint**: um ícone só, o do bit mais alto (21 a 25), com 1 a 5 penalidades.
- **Bakragore's Taint**: o u8 do `0xA2` escolhe a imagem (nível menos 1) e o texto (`FUN_1405b4e40`). Do nível 1 ao 4
  entra uma penalidade por nível (6 %, 6,25 %, habilidades extras, 14 %). O 5 traz só o aviso de penalidades e loot
  maiores. Do 6 ao 9 voltam as quatro, mais fortes (9 %, 9,375 %, habilidades extras, 21 %).
- **Magic Shield**: um ícone só para os bits 4 e 26.

O texto longo oficial de Goshnar fala em perder vida e mana a cada 5 segundos e o curto recebe o tempo por parâmetro. Nosso
texto curto mantém os 10 segundos que o cliente já usava, sem confirmação.

### Como está no nosso código

| Parte | Onde |
|---|---|
| Tabela das 36, ícones, textos e nível | `modules/gamelib/specialconditions.lua` |
| Filtro único do mapa e da barra | `ConditionsHUD.getActiveConditions(panel)`, em `modules/game_healthcircle/statusiconbar.lua` |
| Ícones da barra | `StatsBar.refreshConditions()`, em `modules/game_interface/widgets/statsbar.lua` |
| Nível da Bakragore | `LocalPlayer:getBakragoreTaint()` e o evento `onBakragoreTaintChange` |
| Imagens oficiais de 9x9 | `data/images/game/states/player-state-*.png` |

Para mudar uma condição, mexa só na tabela: lista, mapa e barra leem dela.

## 5. O que aparece no mapa

| Tipo | Oficial | Antes da etapa 2 |
|---|---|---|
| Próprio personagem | nome, vida, mana, harmonia e marcas, cada um com sua caixa | nome e vida seguem as opções das outras criaturas; a mana some se a vida estiver desligada |
| Outros jogadores | nome, vida, marcas (caveira, party, guild) | marcas sem opção |
| Monstros | nome, vida e ícones (com Marks) | ícones sem opção |
| NPC | nome e ícone de NPC, sem barra | ícone sem opção |
| Summons | nome, vida, marca de summon próprio ou alheio | marca sem opção |

- Barras de 31x4, uma logo abaixo da outra. O escudo de magia é **uma linha de 1 px** (`#D437FF`) entre a vida e a mana,
  do tamanho do que resta dele, para qualquer vocação. Sem Show Mana, some junto.
- Harmonia e serenidade só para monges: 5 blocos de 7x4 e, abaixo, a barra de serenidade de 11x4.
- A cor do próprio personagem tem uma luz mínima, para não sumir no escuro.

### Regras das caixas (`FUN_140704f10`, `FUN_140705710`) e como estão no nosso código

- A primeira caixa de cada coluna desliga o grupo inteiro. Se todas as de baixo estiverem desmarcadas, o efeito é o mesmo.
- Show Bars vale para vida, mana, escudo e harmonia **embaixo do nome**. Os arcos não dependem dela.
- Arcos e lista de condições do mapa fazem parte do HUD do personagem: somem com ele.
- Marks cobre caveira, party, guild, summon e os ícones de monstro. NPC Icons só vale para NPC.

| Parte | Onde |
|---|---|
| O que desenhar, um grupo para o personagem e outro para as criaturas | `UIMap:setHudFlags(own, creatures)`, com `HudFlags` de `modules/gamelib/const.lua` |
| Regras das caixas | `refreshHud`, em `modules/client_options/data_options.lua` |
| Desenho | `Creature::drawInformation`, em `src/client/creature.cpp` |
| Arcos e condições somem juntos | `refreshHudShown`, em `modules/game_healthcircle/game_healthcircle.lua` |

`setDrawNames`, `setDrawHealthBars`, `setDrawManaBar`, `setDrawHarmony` e os `isDrawing...` deles deixaram de existir.

**Arcos.** Desenhados por código: vida à esquerda, mana à direita, preenchimento com 75 % de opacidade. O escudo divide
o arco da mana ao meio. A harmonia fica dentro do lado escolhido, com 5 divisões e o círculo de serenidade.
Experiência e skill em arco **não existem no oficial**: são recurso do projeto.

Regras do desenho (`HitpointsManaArcHud.qml`, `ArcProgressBar.qml`, `CreatureHUD.qml`):

- Cada arco é um quarto de círculo, com borda preta de 1,25 px. O vazio é preto a 25 % e a parte cheia sobe de baixo.
- Duas barras no mesmo arco dividem a espessura ao meio. Com escudo, a harmonia do lado da mana não aparece.
- Sem o arco da vida, a harmonia do lado dela aparece sozinha. Sem o da mana, a do lado da mana some com ele.
- A distância é o vão entre os dois arcos: porcentagem do que sobra da largura do mapa depois deles.
- As condições ficam a 6 px (na escala do mapa) do arco da vida e não saem do mapa: o arco é que cede espaço.

No nosso código, `UIArcProgressBar` (`src/client/uiarcprogressbar.cpp`) desenha e `refreshArcs`
(`modules/game_healthcircle/game_healthcircle.lua`) escolhe barras, tamanhos e posições. O desenho só é refeito quando
um valor muda. As imagens de `data/images/game/healthcircle/` deixaram de existir.

`ASSUMED(15.40)`: altura do centro dos arcos (14 px acima do centro do mapa, na escala dele), tirada da âncora do nome.

**Condições no mapa.** Coluna preta translúcida à esquerda, com ícones 9x9, espaço de 4 e no máximo 6; passando disso,
reticências (`icon-dots.png`, 9x3). Fundo preto a 50 % com pontas redondas, margens de 2 e 6, e altura que muda em 100 ms.
Tudo cresce com a escala do mapa e usa a opacidade dos arcos. Funciona mesmo com os arcos desligados. Não tem texto ao
passar o mouse nem segura o clique no mapa.

A nossa segue essas medidas (`statusiconbar.lua`; o fundo é o `UICapsule`, `src/client/uicapsule.cpp`).
`ASSUMED(15.40)`: a lista é cortada em 6; o QML só mostra que as reticências entram depois disso.

## 6. Bytes

A página **não envia nem pede nada** ao servidor: só grava configuração local. O que ela mostra vem destes pacotes:

| Pacote | Campos | Nosso |
|---|---|---|
| `0xA2` PLAYERSTATE | u64 condições, u8 nível da Bakragore's Taint (0 a 9) | ok |
| `0xA9` RESTINGAREASTATE | bool | ok |
| `0xA0` PLAYERDATACURRENT | vida, mana e escudo de magia em u32 | ok |
| `0xC1` dados da vocação | u8 tipo; harmonia u8, serenidade bool, ou virtudes | ok; o dump oficial só traz o opcode, então o layout é o do nosso leitor |
| `0x8C` CREATUREHEALTH | u32 id, u8 porcentagem | ok |
| `0x90` CREATURESKULL, `0x91` CREATUREPARTY | u32 id, u8 | ok |
| `0x95` CREATURETYPE | u32 id, u8 tipo, u32 dono se o tipo é 3 | ok |

Servidor Canary local: envia os bits 0 a 29 e o u8 da Bakragore. **Não conhece o bit 30**, então o ícone do Calendário
só aparecerá quando o servidor também for ajustado.

## 7. Componentes da nossa página

| Parte | Componente | Arquivo |
|---|---|---|
| Página e coluna | `OptionPage`, `OptionPageColumn` | `modules/client_options/styles/interface/HUD.otui` |
| Quadros | `TibiaFrame1PixelDown`, `OptionGroup` | idem |
| Colunas do HUD | `TibiaColumnLayoutGroup`, `TibiaVerticalSeparator` | idem |
| Opção ativa | `OptionSubCheck`, `OptionCheck`, `OptionInlineCheckBox` | idem |
| Lado da harmonia | `OptionHarmonySide` (`TibiaTextRadioButton`) | idem |
| Barras de status | `OptionLine` | idem |
| Sliders | `OptionSubSlider` (`TibiaSlider`) | idem |
| Lista | `TibiaSunkenRectangle`, `SpecialConditionLabelSettings` | `modules/game_healthcircle/statusiconbar.lua` |
| Setas | `TibiaIconButton`, `TibiaDisabledOverlay` | `HUD.otui` |

Medidas (cliente em 1920x1009): página de 505 px de largura; quadros com 163 e 210 px de altura, linhas soltas de 22;
linhas de 14 px a cada 17; tabela de 100 de altura.

Fora do oficial, mantidos: a linha Health, Mana, Experience e Skill dos arcos e a escolha de lado e estilo na linha de Show
Customisable Status Bars.

## 8. Erros encontrados

**Corrigidos na etapa 1:** E1, E2, E7, E9, E10, E11, E17, E18, E19, E21 e E24. Da E12, só o padrão da Monk's Virtue.

**Corrigidos na etapa 2:** E4, E5, E20 e, da E3, 8 dos 9 controles. Faltam o par de harmonia e o tamanho dos arcos, que
dependem do desenho dos arcos.

**Corrigidos na etapa 3:** o resto da E3, E6, E13, E14, E15 e E16. 

**Corrigidos na etapa 4:** E8, E12, E22 e E23.

### Graves: a opção não faz o que diz

| # | Erro | Como foi visto |
|---|---|---|
| E1 (corrigido) | **Show in Bar não funciona**: com a caixa geral ou a da linha desmarcada, o ícone aparece igual. A ordem da lista também é ignorada (`toggleIcon`, em `statsbar.lua`) | confirmado offline |
| E2 (corrigido) | Na barra, **Powerless e Monk's Virtue usam o ícone errado**: um pedaço do ícone da Bakragore (recortes 33 e 34; o certo é 29 e 30) | confirmado offline e na imagem |
| E3 (corrigido) | **9 controles não fazem nada**: as duas caixas do topo, Show Bars, nome, vida e marcas próprios, marcas e ícones de NPC dos outros, e o par de harmonia. O tamanho do arco também | confirmado offline |
| E4 (corrigido) | **Nome e vida** das "outras criaturas" também ligam e desligam os do próprio personagem | código |
| E5 (corrigido) | Desligar a **vida** apaga a barra de **mana** do personagem | código |
| E6 (corrigido) | Desligar o arco de **vida** apaga o arco do **escudo de magia**, que é da mana | confirmado offline |
| E7 (corrigido) | Resting Area e Bakragore's Taint **nunca aparecem** na lista do mapa: usam funções do jogador que não existem | confirmado offline (Resting Area) e código |
| E8 (corrigido) | **Resetar** só volta 4 opções; arcos, condições e barras ficam como estavam | confirmado offline |

### Médios: regra ou valor diferente

| # | Erro | Como foi visto |
|---|---|---|
| E9 (corrigido) | Logout Block aparece junto com Protection Zone Block | confirmado offline, no HUD e na barra |
| E10 (corrigido) | Falta o Anniversary Calendar (bit 30) e o ícone dele: `Rewards` vale 30 em vez do bit 30 | confirmado offline |
| E11 (corrigido) | O escudo de magia antigo (bit 4) não aparece no HUD; com os dois bits, a barra mostra dois ícones | confirmado offline |
| E12 (corrigido) | Valores de fábrica diferentes: arcos, distância, opacidade, Show in HUD, Monk's Virtue | confirmado offline |
| E13 (corrigido) | Opacidade aceita de 0 a 100; o oficial começa em 20, para o arco nunca sumir | confirmado offline |
| E14 (corrigido) | Distância em pixels e sem "%"; no oficial é porcentagem da largura do mapa | confirmado offline |
| E15 (corrigido) | Sliders só ligados com os arcos; o oficial também os liga com Show in HUD | código |
| E16 (corrigido) | Com monge, o arco de harmonia ignora a opção Show Harmony e o lado escolhido | código |

### Textos e visual

| # | Erro | Como foi visto |
|---|---|---|
| E17 (corrigido) | Três descrições dizem **"RubinOT"**, nome de servidor privado: drunk, drowning e hungry (`modules/gamelib/player.lua`) | código |
| E18 (corrigido) | Nomes das condições em minúsculas e **sem tradução** em português; "intenser hex", "sufferring", "mentor other" | confirmado offline |
| E19 (corrigido) | Sem texto curto: Resting Area, Bakragore's Taint e Black Skull | confirmado offline |
| E20 (corrigido) | Ajuda das duas caixas do topo mostra "Ainda não disponível" em vez do texto oficial | confirmado offline |
| E21 (corrigido) | Serenidade fala em 5 monstros; o oficial diz 7 | código |
| E22 (corrigido) | **Show Division Icon não existe** na página oficial 15.40 | QML |
| E23 (corrigido) | Ordem da coluna: o oficial põe Harmony antes de Marks, com os rádios um embaixo do outro | confirmado offline |
| E24 (corrigido) | Ícones da lista em cópias de 18x18, que não são as imagens oficiais ampliadas | comparação de pixels |

## 9. Ordem de correção sugerida

| Etapa | O que | Erros | Recompila? |
|---|---|---|---|
| 1 (**feita em 2026-12-15**) | Condições: um filtro só para HUD e barra, ícones certos, 36 condições, textos e nomes oficiais com tradução | E1, E2, E7, E9, E10, E11, E17, E18, E19, E21, E24 | sim, pelo u8 da Bakragore |
| 2 (**feita em 2026-12-15**) | HUD no mapa: separar personagem das outras criaturas e ligar os controles | E3 (menos harmonia e tamanho), E4, E5, E20 | sim |
| 3 (**feita em 2026-12-15**) | Arcos: tamanhos e par de harmonia (resto da E3), distância em %, opacidade de 20 a 100, escudo na mana, harmonia no lado escolhido | E3, E6, E13, E14, E15, E16 | sim |
| 4 (**feita em 2026-12-15**) | Página: montagem oficial, ajuda, valores de fábrica e Resetar completo | E8, E12, E22, E23 | não |

Decisão do projeto em aberto: manter ou não os arcos de experiência e skill, as caixas próprias de vida e mana dos arcos e a
escolha de estilo na página, que não existem no oficial. Por enquanto continuam.

Depois das etapas, no mesmo dia: lista de condições do mapa com as medidas oficiais (seção 5) e teclas Up, Down, Page Up e
Page Down (12 linhas) na tabela.

## 10. O que não foi confirmado

- Texto curto oficial da Resting Area e a ligação dele com a sequência de recompensa. O nosso usa o do Reward Wall.
- Intervalo da perda de vida e mana da quinta Goshnar's Taint (5 ou 10 segundos).
- O que o Ctrl+N ("Show/hide Creature Names and Bars") muda no oficial: só o nome do atalho foi achado. O nosso passa
  por nome, vida, mana e harmonia em sequência.
- Se a lista do mapa é cortada em 6 ícones ou só escondida.
- Aparência do HUD e dos arcos com o personagem em jogo.
