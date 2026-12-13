---
tipo: projeto
status: ponto-no-tempo
area: design-system
versao: "15.40"
---

# Auditoria das migrações para o design system (2026-12-12)

Revisão do que foi feito nos commits `0e74bd1a9..01da40d94` (`main` do fork, 130 arquivos, +8805/−9165 linhas): o que
mudou, o que ficou diferente do oficial, o que foi deixado como estava e o que falta conferir. Serve de lista para o teste
em jogo e para decidir o que fica assim.

**Como foi testado**: tudo **offline**, com jogador, conta e pacotes simulados (37 suítes passando, capturas em inglês e
português, log do cliente sem erros). **Nada foi testado em jogo.** Só a janela de Outfit e a Assign Spell tinham print oficial
para comparar; as demais telas foram medidas pelo QML oficial.

## 1. Resumo por commit

| Commit | Assunto | O que entrou |
|---|---|---|
| `0e74bd1a9` | Design system | Componentes `TibiaColumnLayout`/`Group`, `TibiaOutfitPreviewPanel`, `TibiaTooltipTemplate`, `TibiaRevealTextField`, `TibiaTextCheckBox`/`TibiaTextRadioButton` (14 px), `InputBoxWindow` no formato do `GenericEnterTextDialog`, `button:setDisabledReason`; tokens novos (action bar e outros); textos em português (`pt.lua`); `meta.lua` |
| `975e23508` | Outfit (Customise Character) | Janela refeita pelo QML (756x537); **C++**: cores da montaria e familiar no `Outfit`, pacotes `0xC8` e `0xD3`, `changeOutfit(outfit, randomMount, onFoot)` |
| `7d5663a45` | Store, Try Hireling | Usa a prévia e as molduras comuns; 2 imagens locais apagadas |
| `27854f130` | Login e personagens | Login, token, Select Character, Create a new Character, Start Your Journey e escolha de mundo pelo QML; 4 imagens apagadas |
| `dbe1b99f4` | Opções | 17 páginas em pilhas de altura automática, textos e ajudas oficiais; Screenshots e Control Buttons; combos da roda de vida traduzidos |
| `e80dc9297` | Proficiência | Janela principal, Shape, Reshape e Perk Shaping Options pelo QML; motivos de botão desativado |
| `e2a338442` | Barra de ações | Janelas de atribuição em OTUI (saíram do HTML), um estilo de botão, painel de multi-ação, Edit Hotkey = janela das Opções; 6 arquivos antigos apagados |
| `01da40d94` | Guias | Documentação dessas migrações |

Suítes novas: `outfitwindow` (18), `options` (34), `proficiencyui` (23), `actionbar` (15); ampliadas: `charlist` (40),
`colorgrid`, `proficiency`, `accountservice`, `bugreport`.

## 2. Precisa de executável novo

O commit do Outfit mexe no C++ (`creature.cpp`, `game.cpp/.h`, `luafunctions.cpp`, `luavaluecasts_client.cpp`,
`outfit.cpp/.h`, `protocolgame*.cpp/.h`). Sem o `otclient.exe` compilado a partir dele:

- as cores da montaria não aparecem (nem no mapa, nem na janela);
- o familiar em uso não chega à janela de Outfit;
- `changeOutfit` com o terceiro argumento (a pé com montaria escolhida) não existe.

Antes de trocar o exe: cliente fechado, backup em `backup-exe/`, conferir a versão de protocolo.

## 3. O que conferir em jogo (por tela)

### Customise Character (Outfit)
- [ ] Abrir, trocar outfit, addons, cores, montaria e familiar; Ok envia e o personagem muda no mapa.
- [ ] Cores da montaria (ex.: montaria 1282) aparecem no seu personagem e nos outros jogadores.
- [ ] "Mount" desmarcado com montaria escolhida: fica a pé e a montaria continua escolhida.
- [ ] Outfit/montaria da Store, dourado ou royal: dá para experimentar, mas Ok fica fechado.
- [ ] Presets: criar, renomear (até 60 letras), apagar; Copy/Paste entre clientes.
- [ ] Linha "Change Appearance" some sem montarias/familiares e a janela encolhe.

### Try Hireling (Store)
- [ ] Abrir a prova de hireling e trocar outfit/direção.

### Login e personagens
- [ ] Login com e-mail sem "@" (i vermelho), olho da senha, balão do Caps Lock, Tab e Shift+Tab.
- [ ] Token de dois fatores (caixa de 360).
- [ ] Select Character: ordenar pelas colunas, fixar, busca por digitação (zera em 250 ms), Show Outfits.
- [ ] Create a new Character e Start Your Journey: balões de erro, os dois olhos juntos, caixa de anúncios.
- [ ] Roteiro completo: `docs/funcionalidades/login-e-conta/roteiro-teste.md` (casos 10, 11, 26 a 29 são os novos).

### Opções
- [ ] Abrir as 17 páginas: nada cortado, valores corretos, Reset de cada página.
- [ ] Volume geral em "off" desativa Battle Sounds e UI Sounds com o aviso.
- [ ] Atraso do teclado laranja abaixo de 250 ms e vermelho abaixo de 50.
- [ ] Opções gravam e voltam depois de reiniciar o cliente.

### Proficiência de armas
- [ ] Modify/Shape com cada motivo de desativado (fora de PZ, sem dust, 2 perks, nível 3 bloqueado etc.).
- [ ] Ok/Apply/Reset/Cancel; Shape (Refine/Maximise, trava de 1 s); Reshape (Keep/Replace); tabela de opções.
- [ ] Maximise sem Lunar Ascension Orb fica desativado (conta inclui mochilas fechadas).

### Barra de ações
- [ ] Atribuir magia (com e sem Target Options), objeto (cada opção), texto (envio automático) e passiva.
- [ ] Edit Hotkey: tecla de outro botão é tirada de lá; tecla fixa do cliente bloqueia o Ok.
- [ ] Multi-ação nas barras de baixo, esquerda e direita: posição, ordem I/II/III e a seta girada da barra direita.
- [ ] Clicar e segurar um espaço da multi-ação: o botão não afunda (corrigido em 2026-12-13); nas barras continua afundando.
- [ ] Barra travada: aviso "A barra de ações está travada." e dica do cadeado nos dois estados.
- [ ] Atalhos já gravados no `clientoptions.json` continuam funcionando depois da troca.
- [ ] Smart mode: arrastar um anel (por exemplo, Might Ring) para um botão, marcar "Smart mode"; o botão equipa e, com o anel vestido, desequipa.
- [ ] Start Your Journey: cada link abre o tibia.com (ou o Google) no navegador e não marca a caixa; o balão do Caps Lock aparece ao entrar na senha com a tecla ligada.
- [ ] Customise Character: nome azul de uma roupa da Store abre a Store; familiar da Store aparece em azul.
- [ ] Proficiência: confirmação de Modify/Refine com o ícone de dust no meio da frase.

## 4. Diferenças do oficial que ficaram (decidir se ficam assim)

| Tela | Diferença | Motivo |
|---|---|---|
| Barra de ações | Janelas 1 px mais altas (Assign Spell com 4 opções: 649 contra 646) | Rótulo de uma linha tem 14 px; com 13 a fonte bitmap corta |
| Barra de ações | "->" no lugar de "→" na dica da multi-ação | As fontes bitmap não têm a seta |
| Barra de ações | Palavra maior que o botão sai cortada | Falta print do oficial |
| Opções | 24 opções aparecem desativadas (`UnavailableOptionLine`/`UnavailableCheck`) | O cliente ainda não tem a função; lista na seção 6 |
| Opções | Páginas e opções próprias (idioma, exportar/importar, versão, Repair, Recordings, escalas, andares, auras) | Do projeto; ficam nas páginas do mesmo assunto |
| Opções | Recordings usa o ícone de Misc. | Não há imagem própria no rcc |
| Login | Sem a etapa RecaptchaV2 | O oficial abre o desafio do Google num navegador embutido (Qt WebEngine), que o cliente não tem |
| Login | Caps Lock deduzido da última letra no Android e no navegador | O motor não lê a tecla nessas plataformas |
| Login | Token sem "Trusted Device" e sem código por e-mail | Depende do site de login local (2FA e envio de e-mail), não do Canary |
| Login | "Auto login", servidor/porta/HTTP e "Auto Reconnect" continuam | Uso de desenvolvimento; somem com um servidor só |
| Outfit | Asas, aura, efeitos e shader aparecem se o servidor mandar | Extras do servidor, não oficiais |
| Outfit | Preset salvo antes desta versão não tem cores da montaria | Formato antigo |

### Corrigido em 2026-12-13

- **Smart mode** no Assign Object: caixa "Smart mode" (`hotkeys_equip_smart_mode`) recuada sob "Equip/unequip", só para
  objetos que mudam ao vestir (flag `changedtoexpire` das appearances, lida pelo novo `getFormerObjectTypeId`) e ativa só
  com Equip marcado; grava `useEquipSmartMode` no JSON da barra. Com ela, a mesma ação tira o anel vestido (o cliente manda
  o id da versão vestida e o servidor desequipa). Não há pacote novo: é o mesmo pedido de equipar.
- **Título do espaço da multi-ação**: igual ao oficial. A função do client.exe que monta "Action Button %1.%2" só usa a
  barra e o botão, então o oficial também nomeia só o botão. Nada a mudar.
- **"Chat On"/"Chat Off"** na página de atalhos, como o oficial.
- **Links** em Start Your Journey: termos, "(More info)" dos anúncios e aviso do reCAPTCHA com os textos e endereços
  oficiais, em branco e sublinhados, abrindo no navegador (componente novo `TibiaLinkText`). Clicar no link não marca a
  caixa; clicar no resto do texto marca.
- **Caps Lock** lido da tecla (Windows; Linux e macOS desde a segunda rodada): o balão aparece ao entrar no campo de
  senha, antes de digitar.
- **Nome azul** abre a Store na oferta (`openOffer`); o C++ deixou de descartar o id da oferta e o modo do familiar (antes,
  familiar da Store aparecia como já comprado).
- **Ícones de dust e de Lunar Ascension Orb** nas confirmações da Proficiência: a caixa de mensagem desenha o
  `<img src=...>` do texto oficial no meio da linha.
- **`MiniPanel` e `RotateButton`** (título 3 px mais alto que o oficial) apagados, com `outfits/minipanel.png` e
  `outfits/rotate_button.png`: nenhuma tela os usava.
- **Menu do botão da barra**: sem o "Assign Action" nosso; ficou só o que o client.exe monta (Spell, Object, Text,
  Passive Ability, Multi-Action, Hotkey e Clear Action).
- **Select Character**: os fixados ficam no topo em todas as colunas, Level inclusive, e empate vai pelo nome em ordem
  crescente, como a comparação do client.exe (`TCharacterSelectionController`).
- **Caps Lock no Linux e no macOS**: lido da tecla (Xkb e `NSEvent`). Não compilado nem testado nessas plataformas.
- **Canary, nome azul**: o 0xC8 leva o id da oferta (montaria: id da montaria; roupa: `0x100000 + looktype`, que a Store
  traduz para a oferta), e o nome azul abre a oferta direto.
- **Canary, Proficiência**: o Modify confere o nível 3 ("Level 3 has not been unlocked yet.").
- **Oito opções ligadas**: as três confirmações de containers (Stow, ordenar e mover subcontainers), Stay Logged In for
  Session, Open New Tabs When Receiving Private Messages, Show Seconds in Timestamps, Show Link Copy Warning e Always turn
  towards the direction of movement. As caixas de mensagem seguem a largura do `TibiaMessageDialog` (300 a 765 px).

## 5. Suposições marcadas `ASSUMED(15.40)` neste trabalho

| Onde | Suposição |
|---|---|
| `data/styles/0-tokens.otui` (`$action-button-cooldown-border`) | Cor da borda do setor de cooldown (o QML não a define; vem do desenho da imagem) |
| `client_entergame` (Select Character) | `dailyrewardstate` 2 = recompensa diária desativada |
| `game_outfit` (Rename Preset) | Frase "Enter a new name for the preset:" (só o título foi identificado) |
| `game_proficiency` (Reshape) | Espaço embaixo dos botões |

## 6. Opções que aparecem desativadas (sem função no cliente)

Effects: Ignore Opacity for Special Effects, Stack Effects, Unlimited Effects, Show Shader Effects. Graphics: Scale Using
Only Integral Multiples. Action Bars: Auto-Insert New Spells. Console: Use New NPC Dialog Window, Show Spells in a Separate
Channel, Show Raids in a Separate Channel. Game Window/HUD/Interface: Show Textual Effects, Show Loot
Highlighting, Show Combat Frames, Show HUD for Own Character, Show HUD for Other Creatures, Show Right/Left Horizontal
Panel. Gameplay: Show Expiry On Unused Items, Allow All to Inspect Me, Quick Loot Nearby Corpses, Dash
Walk, Show Spell Preview Tooltips. Misc.: Optimise Connection Stability, Quick Login, ExitLag Debug Mode.

Ordem proposta (2026-12-13): Show Textual Effects (trava pequena em `Map::addAnimatedText`, exige recompilar); depois as
médias, Auto-Insert New Spells, Allow All to Inspect Me e Quick Loot Nearby Corpses (as duas últimas dependem de campo
de pacote a conferir); o resto é grande.

## 7. O que foi deixado como estava (de propósito)

- `getMultiActionPosition` (posição do painel de multi-ação): já batia com o oficial.
- Barras da action bar (sliders, layout das barras, menus, ícones de grupo de cooldown).
- "Chat On"/"Chat Off" sem tradução: o botão do console usa os mesmos textos.
- Fora das telas migradas, `TibiaCheckBox`/`TibiaRadioButton` de 12 px continuam cortando "g", "p", "y"; a troca para as
  versões de 14 px é feita quando cada módulo for migrado.
- No Bug Report, o teste passou a esperar o texto traduzido ("Texto:"); a tela não mudou.

## 8. Arquivos apagados

| Arquivo | Por quê |
|---|---|
| `data/images/game/entergame/hidden.png`, `sort-button.png` | Trocados pelos componentes/imagens oficiais |
| `data/images/ui/createaccount/button_startplaying*.png` | Botão virou `TibiaButton` |
| `data/images/ui/outfits/floor-stone.png`, `modules/game_store/images/tryhireling-floor.png`, `tryhireling-panel.png` | Recortes de print; o piso é o objeto 429 do jogo |
| `modules/game_actionbar/html/{spells,text,object,passive,hotkeys}.html`, `otui/style.otui` | Janelas refeitas em `otui/assign.otui` |

Nova imagem: `modules/game_proficiency/images/icon_forge_disabled.png`.

## 9. Fora destes commits (alterações locais que não são deste trabalho)

Continuam alterados no PC, sem commit: `docs/projeto/ambiente-local.md`, `docs/skills/otclient-canary-local.md` (e a cópia
em `.claude/skills/`), `docs/funcionalidades/combate-pvp/tipos-de-mundo.md` e um trecho de
`docs/projeto/pendencias-1540.md`, todos com a nota de que o branch `container-sort` do Canary foi apagado.

O GitHub informou que o fork agora se chama `lucasgiovannibr/kinetix-otc`; o `origin` local ainda usa o nome antigo
(funciona pelo redirecionamento).

## 10. O que falta migrar

Módulos ainda com `Label` antigo e cores escritas: `game_charactertrade`, `game_console`, `game_taskboard`,
`30-statsbar.otui`, `game_hotkeys`, `game_depotsearch`, `game_viplist`, `client_serverlist`, `game_inventory`,
`game_stash`, `game_highscore`, `game_prey`, `game_questlog`, `game_spelllist`, `game_anniversary`, `game_lootsplitter`,
`game_skills`, `game_bugreport`, `game_inspect` e menores; `ActionAssignWindow`/`RulesWindow` em
`data/styles/10-windows.otui`; a caixa de mensagem em `30-messageboxes.otui`.
