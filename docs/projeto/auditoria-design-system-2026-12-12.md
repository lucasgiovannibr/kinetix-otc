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

## 4. Diferenças do oficial que ficaram (decidir se ficam assim)

| Tela | Diferença | Motivo |
|---|---|---|
| Barra de ações | Janelas 1 px mais altas (Assign Spell com 4 opções: 649 contra 646) | Rótulo de uma linha tem 14 px; com 13 a fonte bitmap corta |
| Barra de ações | "->" no lugar de "→" na dica da multi-ação | As fontes bitmap não têm a seta |
| Barra de ações | Sem "Smart mode" no Assign Object | O cliente não grava a opção; falta conferir o pacote |
| Barra de ações | Título da janela aberta de um espaço da multi-ação nomeia só o botão | Não identifiquei o texto oficial do espaço |
| Barra de ações | "Assign Action" no fim do menu do botão | Opção nossa, não existe no oficial |
| Barra de ações | Palavra maior que o botão sai cortada | Falta print do oficial |
| Opções | Página de atalhos diz "Chat Mode On"; o oficial diz "Chat On" | Não mexido (mesmo texto usado pelo botão do console) |
| Opções | 32 opções aparecem desativadas (`UnavailableOptionLine`/`UnavailableCheck`) | O cliente ainda não tem a função; lista na seção 6 |
| Opções | Páginas e opções próprias (idioma, exportar/importar, versão, Repair, Recordings, escalas, andares, auras) | Do projeto; ficam nas páginas do mesmo assunto |
| Opções | Recordings usa o ícone de Misc. | Não há imagem própria no rcc |
| Login | Termos sem links e sem "(More info)" dos anúncios | Apontam para o tibia.com |
| Login | Sem estado RecaptchaV2; Caps Lock deduzido da última letra | Motor não lê o estado da tecla |
| Login | Token sem "Trusted Device" e sem código por e-mail | O site local não tem 2FA |
| Login | "Auto login", servidor/porta/HTTP e "Auto Reconnect" continuam | Uso de desenvolvimento; somem com um servidor só |
| Login | Fixados no topo em todas as ordens, menos Level | Regra nossa antiga, não conferida no oficial |
| Outfit | Asas, aura, efeitos e shader aparecem se o servidor mandar | Extras do servidor, não oficiais |
| Outfit | Nome azul (oferta da Store) não abre a Store | O C++ descarta o id e o Canary envia 0 |
| Outfit | Preset salvo antes desta versão não tem cores da montaria | Formato antigo |
| Proficiência | Confirmações escrevem "dust" e "Lunar Ascension Orb" em texto | A caixa de mensagem não desenha ícone no meio do texto |
| Proficiência | O Canary não barra o nível 3 não desbloqueado | Só o cliente barra |
| Painéis antigos | `MiniPanel` tem título 3 px mais alto | Telas não migradas; as novas usam `TibiaFrame2PixelUpFilledWithCaption` |

## 5. Suposições marcadas `ASSUMED(15.40)` neste trabalho

| Onde | Suposição |
|---|---|
| `data/styles/0-tokens.otui` (`$action-button-cooldown-border`) | Cor da borda do setor de cooldown (o QML não a define; vem do desenho da imagem) |
| `client_entergame` (Select Character) | `dailyrewardstate` 2 = recompensa diária desativada |
| `game_outfit` (Rename Preset) | Frase "Enter a new name for the preset:" (só o título foi identificado) |
| `game_proficiency` (Reshape) | Espaço embaixo dos botões |

## 6. Opções que aparecem desativadas (sem função no cliente)

Effects: Ignore Opacity for Special Effects, Stack Effects, Unlimited Effects, Show Shader Effects. Graphics: Scale Using
Only Integral Multiples. Controls: Always turn towards the direction of movement. Action Bars: Auto-Insert New Spells.
Console: Open New Tabs When Receiving Private Messages, Show Seconds in Timestamps, Use New NPC Dialog Window, Show Spells
in a Separate Channel, Show Raids in a Separate Channel. Game Window/HUD/Interface: Show Textual Effects, Show Loot
Highlighting, Show Combat Frames, Show HUD for Own Character, Show HUD for Other Creatures, Show Link Copy Warning, Show
Right/Left Horizontal Panel. Gameplay: Show Expiry On Unused Items, Allow All to Inspect Me, Quick Loot Nearby Corpses, Dash
Walk, Show Spell Preview Tooltips. Misc.: Ask Before Stowing Container Content, Ask Before Sorting Nested Containers, Ask
Before Moving Contents of Nested Containers, Stay Logged In for Session, Optimise Connection Stability, Quick Login,
ExitLag Debug Mode.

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
