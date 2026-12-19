# Documentação do OTClient Redemption

Documentação interna do fork (cliente Tibia **15.40**, versão única). Escrita a partir da leitura do código e dos testes feitos
neste projeto. A pasta mistura duas coisas: o que é **nosso** (organizado abaixo) e o que veio do **upstream**
(`mehah/otclient`, listado no fim; não mover, para não gerar conflito em merges).

Como escrever e manter: [COMO-MANTER.md](COMO-MANTER.md). Verificação automática: `python tools/check_docs.py`.

## Por onde começar

| Quero... | Leia |
|---|---|
| Entender o projeto e o boot | [referencia/arquitetura.md](referencia/arquitetura.md) |
| Compilar e testar | [praticas/build-e-testes.md](praticas/build-e-testes.md) |
| Criar uma funcionalidade nova | [praticas/receitas.md](praticas/receitas.md) |
| Criar ou refazer uma tela | [praticas/padroes-e-armadilhas.md](praticas/padroes-e-armadilhas.md) e [praticas/design-visual.md](praticas/design-visual.md) |
| Saber o que falta da 15.40 | [projeto/pendencias-1540.md](projeto/pendencias-1540.md) |
| Ler a documentação em páginas (telas e documentos, com busca) | [catalogo/index.html](catalogo/index.html) (como manter: [catalogo/README.md](catalogo/README.md)) |
| Mexer em uma funcionalidade existente | pasta dela em [funcionalidades/](#funcionalidades) |
| Regras e checklists de trabalho | [skills/README.md](skills/README.md) |

## Estrutura

```
docs/
  referencia/        Como o cliente é. Estável; muda quando o código muda.
  praticas/          Como trabalhar: build, receitas, padrões de tela, design visual.
  funcionalidades/   Uma pasta por sistema do jogo, com tudo sobre ele.
  projeto/           Estado do projeto: ambiente local, pendências, auditorias.
  catalogo/          Páginas HTML de toda a documentação e fichas de tela, geradas por tools/gen_catalogo.py.
  skills/            Regras e checklists para agentes (espelhadas em .claude/skills/).
  _modelos/          Modelos para criar um documento novo.
```

Cada documento nosso começa com um bloco `tipo / status / area / versao` (ver [COMO-MANTER.md](COMO-MANTER.md)).
O **status** diz se o texto deve acompanhar o código (`vivo`), se é uma tarefa em curso (`em-andamento`) ou se é uma
foto de uma data que não se atualiza (`ponto-no-tempo`).

## Referência

| Documento | Assunto |
|---|---|
| [arquitetura](referencia/arquitetura.md) | Visão geral, boot, threads |
| [framework-cpp](referencia/framework-cpp.md) | Motor genérico (`src/framework`) |
| [cliente-cpp](referencia/cliente-cpp.md) | Mapa, criaturas, itens (`src/client`) |
| [protocolo-rede](referencia/protocolo-rede.md) | Login, pacotes, opcodes, features |
| [lua-e-modulos](referencia/lua-e-modulos.md) | Módulos Lua, Controller, bindings |
| [interface](referencia/interface.md) | OTUI e HTML/CSS |
| [design-system](referencia/design-system.md) | Tokens e componentes oficiais (`TibiaStyle`, `Tibia*`), como criar e migrar |
| [catalogo-modulos](referencia/catalogo-modulos.md) | Qual módulo faz o quê |
| [assets-e-dados](referencia/assets-e-dados.md) | Assets e configurações |
| [versao-unica](referencia/versao-unica.md) | Regra do cliente de versão única |

## Práticas

| Documento | Assunto |
|---|---|
| [build-e-testes](praticas/build-e-testes.md) | Compilar, testar, CI |
| [receitas](praticas/receitas.md) | Passo a passo para funcionalidade nova |
| [padroes-e-armadilhas](praticas/padroes-e-armadilhas.md) | Padrões, decisões e armadilhas de tela |
| [design-visual](praticas/design-visual.md) | Molduras, textos, cores, estados |

## Funcionalidades

Convenção dos arquivos: `mapa`/`sistema` (como funciona), `analise`/`plano` (o que falta e em que ordem),
`implementacao` (notas do que foi feito), `roteiro-teste` (checklist para testar em jogo).

| Funcionalidade | Arquivos |
|---|---|
| Boss Difficulty | [sistema](funcionalidades/boss-difficulty/sistema.md) · [roteiro-teste](funcionalidades/boss-difficulty/roteiro-teste.md) |
| Calendário de Aniversário | [roteiro-teste](funcionalidades/calendario/roteiro-teste.md) |
| HUD (página HUD das Opções, nomes e barras no mapa, arcos, condições especiais, 0xA2): análise, o que foi corrigido e o que falta | [analise](funcionalidades/hud/analise.md) · [roteiro-teste](funcionalidades/hud/roteiro-teste.md) |
| Opções de Interface (páginas Console, Janela do Jogo e Barras de Ação; filtro do 0xB4 e do 0xAA): análise, erros e ordem de correção | [analise](funcionalidades/opcoes-interface/analise.md) · [roteiro-teste](funcionalidades/opcoes-interface/roteiro-teste.md) |
| Som (páginas Sound, Battle Sounds e UI Sounds, 0x83 e 0x85, música, hino, sons do chat e da interface) | [analise](funcionalidades/som/analise.md) · [roteiro-teste](funcionalidades/som/roteiro-teste.md) |
| Capturas de tela (página Screenshots das Opções, eventos automáticos, atalho, backlog) | [analise](funcionalidades/capturas-de-tela/analise.md) · [roteiro-teste](funcionalidades/capturas-de-tela/roteiro-teste.md) |
| Character Auction | [plano](funcionalidades/character-auction/plano.md) |
| Combate e PvP (caveiras, logout block, modos, party, shared XP, Tibiadrome) | [blocos](funcionalidades/combate-pvp/blocos.md) · [caveiras](funcionalidades/combate-pvp/caveiras.md) · [tipos-de-mundo](funcionalidades/combate-pvp/tipos-de-mundo.md) · [tibiadrome](funcionalidades/combate-pvp/tibiadrome.md) · [roteiro-teste](funcionalidades/combate-pvp/roteiro-teste.md) · [tibiadrome-roteiro-teste](funcionalidades/combate-pvp/tibiadrome-roteiro-teste.md) |
| Animação de ataque corpo a corpo | [analise](funcionalidades/animacao-de-ataque/analise.md) |
| Cosmetic Tokens | [implementacao](funcionalidades/cosmetic-tokens/implementacao.md) · [roteiro-teste](funcionalidades/cosmetic-tokens/roteiro-teste.md) |
| Customise Character | [implementacao](funcionalidades/customise-character/implementacao.md) |
| Mini windows e containers (moldura, alturas, ordenação, Store inbox, marcadores) | [analise](funcionalidades/containers/analise.md) · [roteiro-teste](funcionalidades/containers/roteiro-teste.md) |
| Locker (DB) e Search Locker (lupa, 0x92 a 0x95, 0x99, 0x29): análise, erros e ordem de correção | [analise](funcionalidades/locker/analise.md) · [roteiro-teste](funcionalidades/locker/roteiro-teste.md) |
| Market (janela pelo QML, taxa 2,5%, Tibia Coins de 25 em 25, oferta duvidosa, 0xF4 a 0xF9, 0xCD): análise, regras e roteiro de teste em jogo | [analise](funcionalidades/market/analise.md) · [roteiro-teste](funcionalidades/market/roteiro-teste.md) |
| Mini janelas da barra lateral (Skills, Battle, Party, Spells, VIP, Quest Tracker, Unjustified Points, Kill/Bestiary/Bosstiary Tracker, Boss Cooldowns, Imbuements): estilo, pacotes, componentes e ajustes | [analise](funcionalidades/mini-janelas/analise.md) · [skills-unjust](funcionalidades/mini-janelas/skills-unjust.md) · [battle-party](funcionalidades/mini-janelas/battle-party.md) · [spells-imbuements](funcionalidades/mini-janelas/spells-imbuements.md) · [vip-quest](funcionalidades/mini-janelas/vip-quest.md) · [trackers](funcionalidades/mini-janelas/trackers.md) |
| Cyclopedia | [revisao](funcionalidades/cyclopedia/revisao.md) |
| Daily Reward | [analise](funcionalidades/daily-reward/analise.md) · [implementacao](funcionalidades/daily-reward/implementacao.md) · [roteiro-teste](funcionalidades/daily-reward/roteiro-teste.md) |
| Exaltation Forge | [analise](funcionalidades/forge/analise.md) |
| Denúncias, menus e inspect | [implementacao](funcionalidades/denuncias-e-menus/implementacao.md) |
| Magias, stances e mira | [implementacao](funcionalidades/magias-e-stances/implementacao.md) |
| Janela de NPC | [plano](funcionalidades/janela-npc/plano.md) |
| Login, conta e personagens | [analise](funcionalidades/login-e-conta/analise.md), [roteiro-teste](funcionalidades/login-e-conta/roteiro-teste.md) |
| Tutorial: escolha de vocação e Alternative Controls | [escolha-de-vocacao](funcionalidades/tutorial/escolha-de-vocacao.md) |
| Mira de magias e ícones | [roteiro](funcionalidades/mira-e-icones/roteiro.md) |
| Modo HD (recurso do projeto: filtro de contorno no mapa, medidas) | [analise](funcionalidades/modo-hd/analise.md) · [roteiro-teste](funcionalidades/modo-hd/roteiro-teste.md) |
| Painel principal direito | [medidas](funcionalidades/painel-principal/medidas.md) |
| Proficiência (Reshape) | [reshape](funcionalidades/proficiencia/reshape.md) · [implementacao](funcionalidades/proficiencia/implementacao.md) |
| Roda do Destino, gemas e workshop | [mapa-do-sistema](funcionalidades/roda-do-destino/mapa-do-sistema.md) · [mods-supremos](funcionalidades/roda-do-destino/mods-supremos.md) · [protocolo-1540](funcionalidades/roda-do-destino/protocolo-1540.md) · [analise-completa](funcionalidades/roda-do-destino/analise-completa.md) |
| Stash e containers | [roteiro-teste](funcionalidades/stash/roteiro-teste.md) · [implementacao](funcionalidades/stash/implementacao.md) |
| Store | [analise](funcionalidades/store/analise.md) · [implementacao](funcionalidades/store/implementacao.md) |
| Task Board | [mapa](funcionalidades/task-board/mapa.md) · [implementacao](funcionalidades/task-board/implementacao.md) · [roteiro-teste](funcionalidades/task-board/roteiro-teste.md) |

## Projeto

| Documento | Assunto | Status |
|---|---|---|
| [pendencias-1540](projeto/pendencias-1540.md) | O que falta no cliente e no Canary | vivo |
| [ambiente-local](projeto/ambiente-local.md) | Máquina, servidor, build, regras de troca de executável | vivo |
| [historico-canary](projeto/historico-canary.md) | Alterações datadas do Canary local | ponto-no-tempo |
| [motor-html-melhorias](projeto/motor-html-melhorias.md) | Limites do motor HTML/CSS, causa no C++ e custo de corrigir | ponto-no-tempo |
| [analise-update-1540](projeto/analise-update-1540.md) | Levantamento do update 15.40 | ponto-no-tempo |
| [auditoria-1540](projeto/auditoria-1540.md) | Auditoria de 2026-12-01 e 2026-12-02 | ponto-no-tempo |
| [auditoria-design-system-2026-12-12](projeto/auditoria-design-system-2026-12-12.md) | Migrações para o design system: o que mudou, diferenças do oficial, o que conferir em jogo | ponto-no-tempo |
| [auditoria-2026-12-17](projeto/auditoria-2026-12-17/README.md) | Auditoria completa contra o oficial 15.40: 16 áreas + lacunas, achados verificados e roteiro em fases | ponto-no-tempo |
| [auditoria 01-login-conta](projeto/auditoria-2026-12-17/01-login-conta.md) | Login, conta, mundo e seleção de personagem | ponto-no-tempo |
| [auditoria 02-mapa-criaturas-render](projeto/auditoria-2026-12-17/02-mapa-criaturas-render.md) | Mapa, criaturas, efeitos e renderização no mundo | ponto-no-tempo |
| [auditoria 03-jogador-status-outfit](projeto/auditoria-2026-12-17/03-jogador-status-outfit.md) | Jogador: status, skills, inventário, outfit, bênçãos, inspeção | ponto-no-tempo |
| [auditoria 04-containers-depot](projeto/auditoria-2026-12-17/04-containers-depot.md) | Containers, inventário, Stash, Locker, Depot Search e Quick Loot | ponto-no-tempo |
| [auditoria 05-chat-npc-social](projeto/auditoria-2026-12-17/05-chat-npc-social.md) | Chat, console, NPC, troca entre jogadores, VIP e amigos | ponto-no-tempo |
| [auditoria 06-market](projeto/auditoria-2026-12-17/06-market.md) | Market | ponto-no-tempo |
| [auditoria 07-store-auction](projeto/auditoria-2026-12-17/07-store-auction.md) | Store, Character Auction, transferência de coins, Hireling | ponto-no-tempo |
| [auditoria 08-cyclopedia-bestiary](projeto/auditoria-2026-12-17/08-cyclopedia-bestiary.md) | Cyclopedia, Bestiary, Bosstiary, Highscores, casas, mapa e minimapa | ponto-no-tempo |
| [auditoria 09-forge-imbue-roda-proficiencia](projeto/auditoria-2026-12-17/09-forge-imbue-roda-proficiencia.md) | Exaltation Forge, Imbuement, Roda do Destino, Gem Atelier e Weapon Proficiency | ponto-no-tempo |
| [auditoria 10-prey-tasks-quests-recompensas](projeto/auditoria-2026-12-17/10-prey-tasks-quests-recompensas.md) | Prey, Task Board, Hunting Tasks, Quest Log, Daily Reward e Calendário | ponto-no-tempo |
| [auditoria 11-party-combate-pvp](projeto/auditoria-2026-12-17/11-party-combate-pvp.md) | Party, Team Finder, Battle List, controles de combate e PvP | ponto-no-tempo |
| [auditoria 12-actionbar-magias-hotkeys](projeto/auditoria-2026-12-17/12-actionbar-magias-hotkeys.md) | Barras de ação, atalhos, magias, cooldowns e mira | ponto-no-tempo |
| [auditoria 13-opcoes-som-analisadores](projeto/auditoria-2026-12-17/13-opcoes-som-analisadores.md) | Opções, som, capturas de tela e analisadores (Hunting/Loot/Impact/Kill/Party Hunt) | ponto-no-tempo |
| [auditoria 14-outros-dialogos-tutorial](projeto/auditoria-2026-12-17/14-outros-dialogos-tutorial.md) | Diálogos do servidor, avisos, tutorial, denúncias, painéis e barra lateral | ponto-no-tempo |
| [auditoria 15-design-system-componentes](projeto/auditoria-2026-12-17/15-design-system-componentes.md) | Design system: componentes base Tibia*, cores, fontes, molduras e janelas | ponto-no-tempo |
| [auditoria 16-motor-codigo-otimizacao](projeto/auditoria-2026-12-17/16-motor-codigo-otimizacao.md) | Motor C++, código Lua geral, restos de versão, suposições e otimizações | ponto-no-tempo |
| [auditoria 17-lacunas](projeto/auditoria-2026-12-17/17-lacunas.md) | lacunas entre áreas | ponto-no-tempo |

## Herdado do upstream (não mover)

| Caminho | Assunto |
|---|---|
| [building/](building/) | Compilar por sistema (Windows, Ubuntu, Debian, WSL, Android) |
| [development/shared-build-cache.md](development/shared-build-cache.md) | Cache de build compartilhado |
| [client-assets-auto-install.md](client-assets-auto-install.md) | Instalação automática de assets (regra em `AGENTS.md`) |
| [otml-variables.md](otml-variables.md) | Variáveis do OTML |
| [string-encoding-policy.md](string-encoding-policy.md) | Política de codificação de texto |
| [exampleHTML_flex/](exampleHTML_flex/) | Exemplos de layout flex (usados pelo módulo `game_htmlsample`) |
| `game_compendium.html` | Página baixada pelo cliente em tempo de execução (URL fixa no módulo `game_compendium`; não mover) |
| `generate_spell_data.py`, `convert_stdext_format.py` | Scripts de apoio |
