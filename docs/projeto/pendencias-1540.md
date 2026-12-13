---
tipo: projeto
status: vivo
area: pendencias
versao: "15.40"
---

# Pendências da 15.40 (cliente e servidor Canary)

Estado em **2026-12-08**. Atualize este arquivo a cada entrega. Detalhes de cada área estão em
`docs/projeto/ambiente-local.md` e nas notas `implementacao.md` de cada pasta de `docs/funcionalidades/`. Suposições no código levam o marcador `ASSUMED(15.40)`
(`grep -rn "ASSUMED(15.40)" src modules`); ver `docs/skills/otclient-verificacoes-obrigatorias.md`.

Legenda: **jogo** = testado pelo usuário em jogo; **offline** = testado no cliente com pacotes simulados;
**sintaxe** = só checado de sintaxe; **suposição** = campo não confirmado nos pacotes oficiais.

## Feito

- Roda 15.40 (protocolo, visual, augments por vocação, planner oficial, Reshape): **jogo**.
- 17 magias novas (ids oficiais 300 a 319 desde 2026-12-05; antes 298 a 314), ícones, efeitos 318 a 326 e `CONST_ME_*` até 353: **jogo**.
- Stances (8 novas, exclusividade, recarga compartilhada); Blood Rage, Protector e Sharpshooter como stances:
  as 8 novas em **jogo**; as 3 antigas ainda sem teste em jogo.
- Mira no `TALK` 15.40 (opção por botão, Target Options, `talkAimed`; Canary `parseSay`): cliente e Canary compilados e instalados (2026-12-02); usuário confirmou em jogo que **funciona**. Falta só capturar o tráfego oficial para tirar o `ASSUMED(15.40)` das opções 3/4.
- Modos de mira do Death Echo (`game_spellaim`, opcode 228, caminho antigo): **jogo**. Divine Grenade usa os modos de mira: sem teste.
- Canary usa o `proficiencies.json` da 1540 (ids de magia remapeados), 36 itens novos no `items.xml`: falta subir
  o servidor e ver "Weapon proficiencies loaded!".
- Daily Reward 15.40 (`0xE4`/`0xE2`/`0xA9`) e descanso: **testados em jogo em 2026-12-03** com o roteiro `docs/funcionalidades/daily-reward/roteiro-teste.md`; o usuário relatou que não houve erro (sem resultado por caso). Task Board Elite/Platinum: **offline** (Canary só
  **sintaxe**). Store com Cosmetic Tokens: testada em jogo em 2026-12-03 (roteiro `docs/funcionalidades/cosmetic-tokens/roteiro-teste.md`).
- Store, rodada de 2026-12-03 (**offline**, falta teste em jogo; ver `docs/funcionalidades/store/analise.md` e `docs/funcionalidades/store/implementacao.md`): destino dos banners da Home, casks só com coins
  transferíveis e revalidação da compra, promoção (preço antigo e prazo), selos new/sale no botão Store (`0x19`), popularidade, novidade e grupos
  (campo `group` do catálogo; nenhum definido), compra de coins no Market no History (`canary.exe` instalado). `0xE1` conferido: nada a fazer.
  **Character Auction fica para depois** (grande). Textos de promoção e de compra no Market são `ASSUMED(15.40)`.
- Calendário de Aniversário (`game_anniversary`): layout do `0x5A` conferido no client.exe e testado em jogo em 2026-12-03 (roteiro `docs/funcionalidades/calendario/roteiro-teste.md`, nenhum erro). Em 2026-12-05 foi completado (tipos oficiais 0 a 13, os 38 dias, bônus temporários de forja/loot/bestiário/XP, confirmação de troca de bônus, fim do +1% de XP, valor do calendário na Cyclopedia): testado offline (suíte `anniversary`, 8 casos) e **em jogo em 2026-12-05** pelo usuário ("o calendário funcionou", sem resultado por caso; os dias ainda bloqueados não puderam ser exercitados). Pendente: montaria (NPC Desmond Cheers), aviso de teto de Prey Wildcards, estados do dia e a lista dos 38 dias conferida em fonte oficial (hoje só tibia.gg, `ASSUMED(15.40)`).
  O `0x5A` foi conferido no `client.exe` em 2026-12-03 (ver `docs/referencia/protocolo-rede.md`): a data não vai no pacote, os dois
  bytes "dia/mês" do fork são `bool`, e na recompensa o `u8` após a quantidade é a unidade e o último é o tipo. O fork
  ainda usa o desenho antigo (funciona entre o Canary e o OTClient, mas não é o oficial).
- Dificuldade de boss (15.30, pacotes 0x2F/0xC2 também na 15.40): Fases 1 a 6 do roadmap de `docs/funcionalidades/boss-difficulty/sistema.md` feitas em 2026-12-04 (correções, escala de dano/HP/summons/mana drain, textos, loot e pity, títulos, nível 0 sem Bosstiary, Phosphorus Record, protocolo conferido no `client.exe`). **jogo** em 2026-12-05 (roteiro `docs/funcionalidades/boss-difficulty/roteiro-teste.md`, com a The Pale Worm como boss de teste; o usuário relatou que os testes passaram (sem resultado por caso)); boss de teste desfeito (F14). Sem Mimar Haffar, Maior Domus e Phosphorus no servidor, o sistema não tem boss real em uso. Suposições `ASSUMED(15.30)`: pity (início, passo, teto), ids e descrições dos títulos, mensagem de início, summons do boss como monstros da sala; `ASSUMED(15.40)`: sentido do `u32` de seleção e Cancel de quem não é líder fechar para todos.
- Auditoria das magias (27 correções de nível, mana, recarga, premium e poder base).
- Marcas do mapa, **Parte 1** (2026-12-02, **offline**; sem teste em jogo): item "Create / Edit / Delete Minimap Mark" no
  menu do tile (posição e textos conferidos com prints do cliente oficial, inclusive NPC e jogador; Report
  Coordinate passou para o grupo de denúncias), diálogo "Edit Mark" com 40 ícones (folha oficial
  `images/game/minimap/markers.png`, células 0-19 clássicas e 20-39 novas, ordem da folha = **suposição**),
  uma marca por tile (adicionar sobre marca troca a antiga), hotkeys do grupo "Minimap" (10 ações, `Create Mark`
  sem tecla, como no oficial). Formato oficial do arquivo: `minimap/minimapmarkers.bin`, protobuf cru
  (`position{x,y,z}`, `type`, `description`, `unknown_4`=0). **Parte 2** (**offline**): a marca só aparece no seu andar (antes a de outro andar ia para o canto da tela), edição e exclusão pelo clique direito na marca, salvamento 1 s depois de criar, editar ou apagar. **Parte 3** (**offline**, jogador e pacotes simulados): o "Filter Marks" da aba Map da Cyclopedia tem os 40 ícones (grade de 5 colunas montada por `buildMarkButtons`, folha `images/game/minimap/markers.png`; a cópia antiga em `game_cyclopedia/images/markers.png` foi apagada) e os extras viraram ids de texto (`npc`, `passage`, `house`), sem colidir mais com os ícones 20-22; o filtro esconde a marca por `flag.filterHidden`.
  **Parte 4** (**offline**): `modules/gamelib/minimapmarkers.lua` lê e grava o `minimap/minimapmarkers.bin` oficial (protobuf cru; aceita campos omitidos e rejeita arquivo corrompido). Cada salvamento (1 s depois da mudança e ao sair) grava também esse arquivo; ao entrar sem marcas salvas, as marcas vêm dele (copie o `.bin` oficial para a pasta de dados do cliente). A Cyclopedia aberta e o minimapa se espelham (`UIMinimap:syncFlags`, `Cyclopedia.syncMapMarks`): criar, editar ou apagar em um aparece no outro e é salvo.
  **Parte 5** (**offline**): o diálogo "Edit Mark" foi medido no print oficial e refeito: janela 283x215, campo de 253x16, células de 15 px com 6 de espaço (passo 21), separador acima de Ok/Cancel; posições e molduras conferidas na captura ampliada 4x (célula desmarcada em relevo `1pixel-up-frame`, marcada afundada `1pixel-down-frame`).
  **Parte 6** (**offline**): menu de jogador conferido com o print oficial: "Invite <nome> to party" agora vem logo depois de Ignore e antes de Ask to inspect, com o texto oficial (chave nova `Invite %s to party` nos 5 idiomas); a ordem completa do menu em inglês é idêntica à do print.
  **Parte 7** (revisão, **offline**): os 5 testes (diálogo, criar/editar/apagar, andares, Cyclopedia, arquivo `.bin`) rodaram sem erro e o diff foi relido. As imagens antigas `flag0..19.png` e `flagcheckbox.png` (sem referência; a folha `markers.png` as substitui) foram apagadas. O filtro "Filter Marks" da Cyclopedia usa a mesma moldura do diálogo: botão desmarcado em relevo, marcado afundado. "Show All" e os botões se acompanham: marcar o "Show All" marca todos, desmarcar um botão desmarca o "Show All", e o filtro abre com tudo marcado (`Cyclopedia.onShowAllChange` / `onMarkButtonChange`).
  Falta: conferir em jogo (ordem dos ícones 20-39, textos de tradução, arquivo oficial real).

- Janela de conversa com NPC (`game_npctrade`, pacote `0x1C`, guia `docs/funcionalidades/janela-npc/plano.md`): análise com o QML oficial
  extraído do `client.exe` e etapas 1 a 20 feitas em 2026-12-06 (**offline**, suíte `npcdialog` com 86 verificações):
  vários NPCs e histórico, X que avisa o servidor (`0x9E` e `0x7C`, conferidos no `client.exe`), marcação `{palavra}` com junção `} {`,
  cabeçalho `Talking to`, aba NPCs sem foco automático, atalhos de texto para o NPC, layout com as medidas oficiais
  (redimensionável, lembra posição e tamanho, opacidade 0,9 sem foco) e a troca (máximo 100/10.000, slider não
  linear, textos, dicas, menu e aviso acima de 100; etapa 7: visual conferido com prints oficiais e tooltip que
  ficava após `bye`; etapa 8: recuo das falas longas no C++ e campo de busca oficial; etapa 17: menu e ordenação
  por modo, aviso `Warning` com `Do not show this dialog again!`, linha de botões que recolhe e `Price %1` sem
  peso, conferidos no `client.exe`; etapa 18: slider com a fórmula oficial, nomes com `others` pela largura,
  históricos de 1000 compartilhados com o chat e cor do link `#20A0FF`, também do `client.exe`; etapa 19: atalhos
  `Open NPC Channel` e `Open Loot Channel`, sem tecla padrão; etapa 20: `Talking to` junto com o
  0x1C e `Inspect` só para item com `take`). Falta o **teste em jogo** (roteiro na seção 7 do o guia da janela de NPC).

- Weapon Proficiency, teste do básico (2026-12-02, **offline**, jogador e pacotes simulados): 667 armas listadas (151 espadas, 141 machados, 153 clavas, 96 distância, 89 varinhas/rods, 37 punhos), 444 entradas no JSON, nenhuma arma sem entrada; janela abre, seleciona a Moonsilver Axe (7 níveis, barra de XP, 250 de dust), aplica (`0xB3` ação 3 com `[0,1] [0,1]`) e reseta. Dois defeitos achados e corrigidos: (1) tipos de perk 28 a 31 trocados no `const.lua` (agora 28 full HP, 29 low HP, 30 armor penetration, 31 pierce com `ElementId`, conforme JSON, ordem dos ícones e enum do Canary); (2) perk sem `Value` (tipo 32) derrubava a seleção. Tipos 32 (Homing Missile) e 33 (Rat Claws) agora têm nome, ícone oficial (`icons-weaponmastery-homingMissile`, célula 8 de `icons-weaponmastery-gainExtraDamageAutoAttack`, ampliados 2x com linha cinza como as outras folhas) e texto (**offline**); os textos agora são os **oficiais** (lidos de `D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm`, que também corrigiu os nomes dos tipos 28 e 29). **Ainda falta**: conferir em jogo e o reshape (ver `docs/funcionalidades/proficiencia/reshape.md`).

- Combate e PvP, manual 5.3 do tibia.com em 12 blocos (2026-12-08; guia `docs/funcionalidades/combate-pvp/blocos.md`,
  achados A1 a A17; roteiro `docs/funcionalidades/combate-pvp/roteiro-teste.md`, casos 1 a 19 e 13a a 13zb). Cliente e
  Canary compilados e instalados (exes anteriores em `backup-exe\2026-12-08-*`), subida do servidor limpa a cada troca;
  suíte offline `pvp` com 8 casos passando. **Nada testado em jogo.** Commits enviados aos forks em 2026-12-08
  (`lucasgiovannibr/canary` branch `container-sort`, hoje apagado: tudo está no `main`; `lucasgiovannibr/otclient` branch `main`).
  - B1 caveiras e kills (`caveiras.md`): durações 30/45 dias, janela de 24 h, preta renovada, kill aditivo (5 atacantes,
    assisted, cura e bloqueio somam; `player_kills.weight`, migração 64), widget de Unjustified Points com o byte de
    progresso do 0xB7, cores e textos oficiais; regras do Retro Open (verde só nele, branca por Paralyse, 2 punidos).
  - B2 logout block e PZ block: 15 min de logout e PZ block em toda morte de jogador (antes só na injustificada),
    PZ block sozinho também impede o logout, entrar em PZ tira o logout block e o ícone de PZ block esconde o de
    logout block.
  - Site (A11 do B6): o `pvptype` do login sai 3 (Retro Open), lido do `worldType` do `config.lua` em uso; o
    `OT_EVENTS_JSON` do `.env` também apontava para a pasta antiga e foi corrigido (o calendário de eventos do login
    voltava vazio). Conferido chamando o controlador do login, sem o site no ar.
  - B3 modos: Join Aggression (0x8E) no menu e no Canary; Expert Mode lido do 0xA0 e enviado no 0xA7.
  - B4 party: Shared XP 20/35/70/100% e só com criatura de 20+ XP; textos oficiais do menu de party.
  - B5 visual: moldura de PvP separada do hover, opção "Show PvP Frames" ligada, moldura no próprio personagem e nos
    summons (`ASSUMED(15.40)`); emblemas de guild e marcas de summon recortados das folhas oficiais.
  - B6 tipos de mundo (`tipos-de-mundo.md`): `worldType` aceita os 5 tipos oficiais; 0x17 com os dois bools; Expert Mode
    só no Open.
  - B7 nado: invisibilidade, Invisible, Creature Illusion, Chameleon e trade bloqueados na água.
  - B8 rodadas de combate: confere, nada mudado.
  - B9 Mantra (passou a reduzir dano de vida, 8 tipos e Mana Drain) e Elemental Bond (sem arma, metade como Physical).
  - B10 Strike com os valores de 2025 (5% e 5/15/40%); leech arredondado para cima, com overkill e sem o Prey.
  - B11 chance de acerto à distância pelas fórmulas da TibiaWiki (antes a munição tinha chance fixa) e Max Hit Chance
    oficial de 17 munições.
  - B12 Tibiadrome: arena no Canary (5 monstros, NPC Lorenzo, ondas, 9 modificadores, rotação, drome points, títulos,
    poções e categoria Drome Score; fork `1c02e8c11`) e coluna "Score" no ranking do cliente (`tibiadrome.md` seção 7).
    Compilado e servidor subido; **não testado em jogo**.

## Falta no servidor

- Combate e PvP (`docs/funcionalidades/combate-pvp/`):
  - **Teste em jogo** de todos os blocos (roteiro `roteiro-teste.md`), com dois ou três personagens ao mesmo tempo.
  - Tibiadrome: rodar o roteiro `tibiadrome-roteiro-teste.md` em jogo; mapa (salão e arena) dos dromes de Edron,
    Rathleton, Ankrahmun e Kazordoon (só Thais está completo); suposições `ASSUMED(12.70)` (dano, alcance e looktype dos
    monstros, buff do Domestikion, raio das explosões, sorteio das poções) em `tibiadrome.md` seção 6.
  - Suposições: moldura de summon igual à do dono, mensagem genérica ao recusar algo na água, distância 7 com munição.

- **Supreme mods novos** (ids 94 a 113, 4 por vocação): dados achados no `client.exe` (ver `docs/funcionalidades/roda-do-destino/mods-supremos.md`) e aplicados no Canary
  (enum, `wheel_gems.cpp`, listas por vocação, grades 114) e no cliente (`icons.lua`, `workshop.lua`) em 2026-12-03. O efeito "10 e 5" (alcance e alvos
  extras) de Divine Dazzle (25), Chivalrous Challenge (97) e Lightning (105) **foi feito em 2026-12-08** (servidor compilado, sem teste em jogo).
  Pendente: o nome da magia oficial 317 (suposto Forked Glacier).
  **Testar em jogo** depois de trocar o `canary.exe`.
- Perks de proficiência: tipos 32 (homing) e 33 (maior skill no ataque automático) já estão no C++ do servidor. Falta uma fonte para o Lunar Ascension Orb do
  Maximise (item; dropado pelos devoted radiants, que não estão no servidor) (ver `docs/funcionalidades/proficiencia/reshape.md`).
- Make Believe Quest (Thalassara, Mimar Haffar, Maior Domus e Phosphorus): precisa de mapa novo.
- Itens de luz (3 sqm): **resolvido em 2026-12-08**, a luz vem do `appearances.dat` oficial (igual no servidor). Suposições nos itens novos (dano dos Stellar, mana 20 das varinhas,
  slotType dos katars/claws, imbuements dos elmos e da snowball).
- Daily Reward (análise de 2026-12-05 no `client.exe`, ver `docs/funcionalidades/daily-reward/analise.md`): o `0xA9` e o `bool` do
  `0xDA` estão resolvidos e certos. **Fase 1 feita em 2026-12-05 (só Lua, offline; vale ao reiniciar servidor e
  cliente; falta o teste em jogo, casos 20 a 25 do roteiro 22):** final do `0xE4` (tabela do Reward Streak Bonus e
  streak), `u16` do estado no `0xE2` (jokers necessários), destaque do botão pelo `0xDE` e textos oficiais da
  janela. **Fase 2 feita em 2026-12-05:** recurso `0x59` (provável Cosmetic Tokens, 32 bits) no Canary (Lua) e no
  C++ do cliente, e leitor oficial do `0xE2` no cliente; `otclient.exe` recompilado e instalado. Servidor
  reiniciado e executável novo entram juntos. **Fase 3, parte offline, feita em 2026-12-05:** os leitores C++ do
  `0xE2` e do `0x59` têm teste com bytes simulados (`ProtocolGame:parseTestBuffer`, suíte `rewardwall` com 12).
  **Testado em jogo em 2026-12-05** pelo usuário (roteiro 22): funcionou tudo, sem detalhe por caso. Restam só as
  suposições `ASSUMED(15.40)` listadas no a análise do Daily Reward.
  O calendário (`0x5A`/`0x5E`) tem item próprio em "Feito".
- Task Board: campos do 0x5B, tipos 5/6/7 da shop, `u8` final, `bool` Elite e preços da Preferred List **conferidos no `client.exe` oficial em 2026-12-03** (ver `docs/funcionalidades/task-board/mapa.md` §6b); resta o `bool` das kill tasks semanais e a ligação campo a campo do registro, que dependem de teste em jogo.
- Dificuldade de boss: os 4 bosses (Mimar Haffar, Maior Domus, Phosphorus, Banner's Nemesis), os itens novos, os itens por nível e o pity das peças Moonsilver foram feitos em 2026-12-05 só com dados (**jogo** em 2026-12-05, casos 29 a 34 do roteiro 25; o usuário relatou que os testes passaram (sem resultado por caso); Fase 7 de `docs/funcionalidades/boss-difficulty/sistema.md`, muitos valores `ASSUMED`). Falta: as salas (Thalassara, Moonstone Crater, Radiant Ascendancy não estão no mapa), as mecânicas dos níveis 10 e 25, a janela do Banner's Nemesis (P11) e os achievements das lutas (P10).
- Cyclopedia, `0xDA` tipos 13, 14 e 15 (Offence, Defence, Misc): alinhados ao oficial 15.40 em 2026-12-05 no Canary
  (C++) e no cliente (C++), ver `docs/referencia/protocolo-rede.md`. Testado offline (suíte `cyclopedia`, 5 casos) e **em jogo em 2026-12-05** pelo usuário (as três abas
  funcionaram com os dois executáveis novos). O Reward of the Month (o `double` novo) passou a ser
  enviado e mostrado em 2026-12-05 (offline, sem jogo). Pendente: confirmar a posição dele em cada grupo e o sétimo valor do critical chance (`ASSUMED(15.40)`).
- Magias do Vocation Adjustments Update 2026, **feito em 2026-12-08** (servidor compilado, sem teste em jogo; roteiro 13zi a 13zn em
  `docs/funcionalidades/combate-pvp/roteiro-teste.md`): Swift Foot novo (-30% de dano, ataca e lança), Lightning (poder 110, alcance 7,
  2 alvos extras, salto 3 pelo `spells.json`), Chivalrous Challenge (4 alvos, salto 7), strikes com alcance 7 e poder base novo, Divine Caldera,
  Salvation, Wrath of Nature, Nature's Embrace, Front Sweep, Great Death/Energy Beam, Sharpshooter 32%, Chained Penance, Spiritual Outburst,
  Explosion com 9 sqm e Mystic Repulse com poder 85 (`spells.json`). As fórmulas antigas foram escaladas pela razão novo/antigo (`ASSUMED(15.40)`).
  Pendente: fórmula nova das curas de Knight com shielding (Wound Cleansing 70, Fair 225, Intense 500, Bruise Bane 15); poder base 50 de
  Avalanche, Great Fireball, Thunderstorm e Stone Shower (valor antigo desconhecido).
  Efeitos de corrente **resolvidos em 2026-12-08** pela página Effects/IDs da TibiaWiki (só Lua, servidor sobe sem erro, sem teste em jogo):
  Lightning usa 303 "Chain Effect (Purple)" (`CHAIN_LIGHTNING_ENERGY`; roxo é a cor de energia, como o Death Echo (Purple) do Master of Thunder)
  e Spiritual Outburst usa 301 "Chain Effect (White)" (`CHAIN_LIGHTNING_WHITE`, antes 285). Chained Penance já usava 180 "Chain Effect (Grey)".
  Constantes 301 a 303 renomeadas em 2026-12-08: `CONST_ME_CHAIN_LIGHTNING_WHITE`, `CONST_ME_CHAIN_LIGHTNING_LIGHT_GREEN` (nome oficial
  desconhecido) e `CONST_ME_CHAIN_LIGHTNING_ENERGY` (antes `GRAY/GREEN/PURPLE_ELECTRIC_SPARK`).
  Falta: a variante `CHAIN_LIGHTNING_DEATH` do Lightning (troca pelo tipo de dano, provável Master of Decay) não existe no Canary.
- Death Redemption, **feito em 2026-12-08** (servidor e cliente compilados, sem teste em jogo; roteiro 13zo a 13zr): o servidor guarda na morte
  a diferença de XP, magic level e skills que as 7 bênçãos teriam salvo (kv `death-redemption`), manda o `bool` do `0x28` quando dá para usar
  (24 h, só a última morte, nunca no Retro Hardcore) e a oferta da Store (260 coins, tipo 28) devolve sem rates. Toda a janela de morte usa os textos
  oficiais `death_dialog_*` do `client.exe` (desde 2026-12-08, testado offline), com o botão Store sempre visível; o parágrafo da Store é o da
  Death Redemption quando o servidor a oferece e o geral (`death_dialog_store_button`) nos outros casos. O botão entra de novo e abre a Store em
  Blessings. `ASSUMED(15.40)`: textos de recusa e de sucesso da compra, e o tipo de morte que usaria `death_dialog_no_penalty`.
- Aproximações: críticos do Master of Thunder/Decay, Magic Level extra das stances (viram % de dano). Sem campo
  nos dados: +1 de alcance do Flurry of Blows; duração do Divine Dazzle.
- Nomes das constantes `CONST_ME_EFFECT_<id>`: em 2026-12-08 entraram os 14 nomes da página Effects/IDs da TibiaWiki (211, 212, 253 a 255,
  262, 297, 298, 322, 323, 331, 332, 341, 342; conferidos pelas sprites oficiais) e os 3 das correntes (301 a 303). Faltam 40 ids que a
  TibiaWiki não lista (77 a 80, 200, 260, 261, 300, 304 a 317, 327 a 330, 333 a 340, 343, 347 a 351, 353); 304 a 309 são as animações de
  ataque (ver `docs/funcionalidades/animacao-de-ataque/analise.md`).

## Falta no cliente

**Análise e roteiro de correção destes itens (2026-12-05): `docs/funcionalidades/mira-e-icones/roteiro.md`.** A seção 4 dela traz os dados
oficiais achados dentro do `client.exe` (`spells.json` e o QML da janela Assign Spell, extraídos para
`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\`), que **corrigem parte do resumo abaixo**: os ícones
incertos estão certos (só Lesser Ethereal Spear, Lesser Front Sweep, Mass Spirit Mend e Sharpshooter diferem; o tile 193
é o do Sharpshooter); Terra Burst é 262 e Ice Burst 263 (o `spells.lua` e o Canary é que estão trocados); o id 21 da
Proficiência é Sudden Death Rune; o byte do `TALK` é 0 None, 1 Crosshair, 2 AtMousePosition, 3 AtTargetOrSelf,
4 OnYourself; as magias de crosshair são 5 (faltam Thousand Fist Blows, Divine Barrage e Ethereal Barrage) e têm 4 opções.
Resumo da primeira análise:

- **Mira e ícones de magia (roteiro do o roteiro de mira e ícones, Fases 1 a 6): testado em jogo pelo usuário em 2026-12-05, correto.** Os itens abaixo ficam como registro; as notas "falta o teste em jogo" deles não valem mais.
- Ícones da Proficiência: **feito em 2026-12-05 (offline)**. Entraram o id 21 (Sudden Death Rune) e o Terra Burst com o tile oficial; 302/303 destrocados; ids 262/263 corrigidos no `spells.lua` e no Canary. A célula do Avatar of Balance (283) foi refeita com o tile oficial no mesmo dia. Mana, recarga e premium de 27 scripts de magia do Canary e os ids das runas de tutorial também foram para o oficial e depois os grupos de recarga, as posturas, o Swift Foot e o nível das magias da Roda (**testado em jogo pelo usuário em 2026-12-05, correto**); ver a Fase 5 do o roteiro de mira e ícones.
- Ícones de magia: **feito em 2026-12-05 (offline)**. As folhas `spell-icons-*` agora são os arquivos oficiais e todo `clientId`, id e nome do `spells.lua` vem do `spells.json` oficial. Os ids oficiais das magias novas (300 a 319) também foram para o Canary, com o `canary.exe` novo instalado em 2026-12-05 (log de subida limpo; falta o teste em jogo).
- Mira conferida no jogo oficial pelo usuário em 2026-12-05 (alcance 7, parede recusa, sem alvo sai ao redor do personagem, chat abre o crosshair, battle list mira na criatura, Esc cancela, diagonal vai para leste/oeste): Esc implementado e `ASSUMED(15.40)` da mira retirados (**offline**). Falta o teste em jogo.
- Crosshair: o clique fora do mapa foi corrigido em 2026-12-05 (`getSpellAimPosition`, `cancelSpellAim`; clique na battle list mira na criatura, `ASSUMED(15.40)`): **offline**. Falta o teste em jogo com o mapa real.
- Target Options: texto "Cast at target" corrigido em 2026-12-05 e opções de direção escondidas antes da 15.40 (**offline**). A opção "Cast on yourself" e as três magias de crosshair que faltavam (Thousand Fist Blows, Divine Barrage, Ethereal Barrage) entraram em 2026-12-05, no cliente e nos scripts do Canary (**offline** e teste isolado; falta reiniciar o servidor e testar em jogo).
- **Mira de magias oficial (2026-12-02)**: a escolha é por botão, na janela "Assign Spell" (Target Options: facing
  direction, cursor position, target; "None" nas magias sem opção), para 17 magias de onda e feixe (anúncio do CM,
  fórum tibia.com, 03/11/2026). **Já existe no cliente** (ver "Feito" e `docs/funcionalidades/roda-do-destino/protocolo-1540.md`); o opcode 228 ficou só
  para protocolo anterior à 15.40. O que segue é o registro da leitura do Ghidra. Pacote: nenhum opcode novo cliente→servidor liga a magia (os 22 opcodes oficiais ausentes no
  OTClient são de outras telas). **Achado no Ghidra (2026-12-02)**: o escritor do `TALK` 0x96 do client.exe 15.40
  é `FUN_140684ff0` (slot 0xc0 da vftable `0x141FBEE00`) e grava `u8 modo`, `[u16 canal se modo 7 ou 0x0E]`,
  `[string destinatário se modo 5 ou 0x10]`, `string texto` e, **novidade, um `u8` final** (campo opcional da
  mensagem `GameclientMessageTalk`): `0` quando ausente; senão o valor, e **se for 1 ou 2 vem em seguida uma
  posição** (`ObjectPosition`, gravada pelo mesmo par de chamadas que o `LOOK` 0x8C usa para x `u16`, y `u16`,
  z `u8`; no `LOOK` a posição pode ser de mapa, inventário ou container, então no `TALK` o ideal é mandar a de
  mapa). O OTClient atual (`sendTalk`) não envia nada disso.
  **Quem preenche** (`FUN_14071e170`, ação de jogo `tibia::input`): quando a ação é de tipo 2 ou 0x0B (provável
  magia/uso com alvo) e **ainda não há alvo, inicia a seleção de alvo (`TGameActionStartTargetSelection`) = o
  crosshair**; quando já há alvo/posição, monta o `TALK` com as palavras (`+0x40`), o modo e `opção = 1` fixo,
  mais a posição escolhida. Nenhum outro ponto do client.exe cria a mensagem com opção diferente de 1, então
  **1 = "lançar na posição"** e o valor 2 não é produzido por esse caminho (possivelmente reservado).
  Leitura provável das três opções da janela: *facing direction* e *target* não mandam o byte (0; o servidor usa a
  direção do jogador ou o alvo atacado) e *cursor position* manda `1` + a posição do tile sob o cursor.
  Confirmar: capturar um cast real de onda/feixe nos três modos. Até lá é `ASSUMED(15.40)`.
  **Correção/refino (2026-12-02)**: `FUN_14071e170` é o tratador de `TGameActionCrossHairSpell` (tipo 0x14c) em
  `TCrossHairSpellGameActionHandler`; o "tipo 2 ou 0x0B" é propriedade da magia, não do mapa. O client.exe também
  tem `TGameActionSpellAtMouseCursor`, `TGameActionAssignSpellToActionButton` e `TAssignSpellActionDialogController`
  (a janela dos prints). Marcadores do minimapa são outra coisa: `TMinimapMarkerStorage` + `MinimapMarkerFileContent`
  (arquivo local) e `TGameActionForMinimapMarkerUsingCoordinate`, sem pacote de rede.
  **Mapa das opções (2026-12-02, leitura do Ghidra, sem captura real)**. `FUN_140269bf0` recebe a ação "falar as
  palavras da magia" (`+0x10` palavras, `+0x28` volume da fala, **`+0x2c` = opção de mira guardada no botão**),
  descobre o id da magia pelas palavras e consulta duas flags da magia (vcalls `0xc8` = A e `0xd0` = B; sem id ou
  com A e B falsas, vai um `TALK` comum com byte final `0`):
  - opção do botão `2` → ação `SpellAtMouseCursor`, tratada em `FUN_140325320`: pega o tile sob o mouse (se não
    houver tile válido, não envia nada) e manda `TALK` com **byte `2` + posição do tile**;
  - opção `0` ou `1` com flag A → ação `CrossHairSpell` (clique no mapa), tratada em `FUN_14071e170`: `TALK` com
    **byte `1` + posição**; com só a flag B → `TALK` com byte `0` explícito e sem posição;
  - opção `3` ou `4` → `TALK` com **byte `3` ou `4`, sem posição** (a posição só vai para 1 e 2). Prováveis
    "alvo" e "em si mesmo" (a "Cast on Self" do anúncio); `ASSUMED(15.40)`, falta captura.
  Também `ASSUMED(15.40)`: qual valor do botão corresponde a "facing direction" (0 ou 1) e o que são as flags A/B.

- Customise Character: o nome azul já abre a Store na oferta (2026-12-13; o Canary manda o id da oferta da roupa e da
  montaria, ver `docs/funcionalidades/customise-character/implementacao.md`). Teste em jogo do familiar e das cores da montaria.
- Janela de NPC (o guia da janela de NPC, seção 8): teste em jogo; largura mínima 186 da bandeira e corte de 110 px (medidos
  nos prints); exaustão (item 15).

## Build e versão

- Cliente de versão única desde 2026-12-05 (sem seletor; limpeza do código antigo por fases em `docs/referencia/versao-unica.md`).
- Servidor Canary: protocolo **15.40** (o cliente entra sempre com 1540); **build local** neste PC (ver
  `docs/skills/otclient-canary-local.md`).
- Cliente: `tools\build_local.cmd` (ver `docs/praticas/build-e-testes.md`).
- Nada do otclient foi commitado sem o usuário pedir.
