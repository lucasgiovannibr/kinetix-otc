@AGENTS.md

# Guia do projeto

OTClient Redemption: cliente Tibia para OTServ. Motor em C++20 (`src/`), interface e regras de tela em Lua (`modules/`, `mods/`), assets em `data/`.

Responder ao usuário em português.

## Antes de mexer, leia o guia da área

Índice completo e convenções: `docs/README.md` e `docs/COMO-MANTER.md`. Pastas: `docs/referencia/` (como o cliente é), `docs/praticas/` (como trabalhar), `docs/funcionalidades/<sistema>/` (tudo de um sistema do jogo), `docs/projeto/` (pendências e ambiente). Cada documento nosso tem cabeçalho `tipo/status/area/versao`; `python tools/check_docs.py` confere links e cabeçalhos.

| Vai mexer em | Leia |
|---|---|
| Visão geral, boot, threads | `docs/referencia/arquitetura.md` |
| Motor (`src/framework`) | `docs/referencia/framework-cpp.md` |
| Mapa, criaturas, itens (`src/client`) | `docs/referencia/cliente-cpp.md` |
| Login, pacotes, opcodes, features | `docs/referencia/protocolo-rede.md` |
| Módulos Lua, Controller, bindings | `docs/referencia/lua-e-modulos.md` |
| Telas (OTUI, HTML/CSS) | `docs/referencia/interface.md` |
| Qual módulo faz o quê | `docs/referencia/catalogo-modulos.md` |
| Assets e configurações | `docs/referencia/assets-e-dados.md` |
| Compilar, testar, CI | `docs/praticas/build-e-testes.md` |
| Passo a passo para nova funcionalidade | `docs/praticas/receitas.md` |
| Criar ou refazer uma tela: padrões e armadilhas | `docs/praticas/padroes-e-armadilhas.md` |
| Visual de janelas: molduras, textos, cores, estados | `docs/praticas/design-visual.md` |
| Design system: tokens (`data/styles/0-tokens.otui`) e componentes `Tibia*` (`data/styles/components/`) | `docs/referencia/design-system.md` |
| Páginas HTML da documentação e fichas de tela (o usuário lê em `docs/catalogo/index.html`): fontes, gerador, capturas | `docs/catalogo/README.md` |
| Ambiente local deste usuário | `docs/projeto/ambiente-local.md` |
| O que falta da 15.40 (cliente e Canary) | `docs/projeto/pendencias-1540.md` |
| Testar o Stash em jogo | `docs/funcionalidades/stash/roteiro-teste.md` |
| Task Board (mapa, fluxo, achados) e seu roteiro de teste em jogo | `docs/funcionalidades/task-board/mapa.md`, `docs/funcionalidades/task-board/roteiro-teste.md` |
| Cosmetic Tokens na Store e seu roteiro de teste em jogo | `docs/funcionalidades/cosmetic-tokens/implementacao.md`, `docs/funcionalidades/cosmetic-tokens/roteiro-teste.md` |
| Daily Reward e áreas de descanso (protocolo conferido, análise com roteiro de correção e roteiro de teste em jogo) | `docs/referencia/protocolo-rede.md` (seção Daily Reward), `docs/funcionalidades/daily-reward/analise.md`, `docs/funcionalidades/daily-reward/roteiro-teste.md` |
| Calendário de Aniversário (0x5A/0x5E, layout conferido no client.exe) e roteiro de teste em jogo | `docs/referencia/protocolo-rede.md` (seção Calendário de aniversário), `docs/funcionalidades/calendario/roteiro-teste.md` |
| Capturas de tela (página Screenshots das Opções, 0x75 e eventos locais, atalho, backlog de 5 s, nome do arquivo oficial) e roteiro de teste em jogo | `docs/funcionalidades/capturas-de-tela/analise.md`, `docs/funcionalidades/capturas-de-tela/roteiro-teste.md` |
| HUD (página HUD das Opções, nomes e barras no mapa, arcos, condições especiais, 0xA2): análise, erros e ordem de correção; roteiro de teste em jogo | `docs/funcionalidades/hud/analise.md`, `docs/funcionalidades/hud/roteiro-teste.md` |
| Console, Janela do Jogo e Barras de Ação (páginas das Opções, filtro das mensagens 0xB4/0xAA, molduras e golpe do 0x93, 0x2E): análise, erros e ordem de correção; roteiro de teste em jogo | `docs/funcionalidades/opcoes-interface/analise.md`, `docs/funcionalidades/opcoes-interface/roteiro-teste.md` |
| Som (páginas Sound, Battle Sounds e UI Sounds, filtro por tipo e origem, 0x83/0x85, música e hino, sons do chat e da interface) e roteiro de teste em jogo | `docs/funcionalidades/som/analise.md`, `docs/funcionalidades/som/roteiro-teste.md` |
| Modo HD (filtro de contornos do mapa, recurso do projeto) e roteiro de teste em jogo | `docs/funcionalidades/modo-hd/analise.md`, `docs/funcionalidades/modo-hd/roteiro-teste.md` |
| Dificuldade de boss (janela 0x2F/0xC2, regras, correções e roadmap) e seu roteiro de teste em jogo | `docs/funcionalidades/boss-difficulty/sistema.md`, `docs/funcionalidades/boss-difficulty/roteiro-teste.md` |
| Mira de magias (Target Options, crosshair) e ícones de magia/Proficiência: achados e roteiro de correção | `docs/funcionalidades/mira-e-icones/roteiro.md` |
| Painel principal direito (minimapa, vida/mana, inventário, Store e botões, moldura dourada): medidas dos prints oficiais | `docs/funcionalidades/painel-principal/medidas.md` |
| Exaltation Forge (montagem da janela pelo QML, textos oficiais, tradução, pendências; suíte offline `forge`) | `docs/funcionalidades/forge/analise.md` |
| Versão única do cliente: regra, o que já foi limpo, como trocar de versão | `docs/referencia/versao-unica.md` |
| Character Auction (venda de personagem pela Store): pacotes 0x76/0x80, textos, regras e cronograma | `docs/funcionalidades/character-auction/plano.md` |
| Janela de conversa com NPC (0x1C, QML oficial extraído, diferenças e etapas de correção) | `docs/funcionalidades/janela-npc/plano.md` |
| Login, Start Your Journey (criar conta), Select Character, Create a new Character: textos e pedidos oficiais, diferenças e etapas; roteiro de teste em jogo | `docs/funcionalidades/login-e-conta/analise.md`, `docs/funcionalidades/login-e-conta/roteiro-teste.md` |
| Combate e PvP (manual 5.3 em blocos: caveiras, logout block, modos, Join Aggression, party, shared XP) e achados de protocolo; plano dos 5 tipos de mundo no Canary, Tibiadrome (plano, implementação no Canary e roteiro próprio) e roteiro de teste em jogo | `docs/funcionalidades/combate-pvp/blocos.md`, `docs/funcionalidades/combate-pvp/tipos-de-mundo.md`, `docs/funcionalidades/combate-pvp/tibiadrome.md`, `docs/funcionalidades/combate-pvp/tibiadrome-roteiro-teste.md`, `docs/funcionalidades/combate-pvp/roteiro-teste.md` |
| Mini windows e containers (moldura, botões, alturas do QML, 0x6E, byte de container, 0x75 ordenar/Obtain, 0xCC, Store inbox, marcadores) e roteiro de teste em jogo | `docs/funcionalidades/containers/analise.md`, `docs/funcionalidades/containers/roteiro-teste.md` |
| Locker (DB) e Search Locker (por que a lupa some, busca, retirada, 0x2A, 0x92 a 0x95, 0x99, 0x29): análise, erros e ordem de correção; roteiro de teste em jogo | `docs/funcionalidades/locker/analise.md`, `docs/funcionalidades/locker/roteiro-teste.md` |
| Market (janela pelo `market.qml`, taxa, Tibia Coins em pacotes de 25, limites, oferta duvidosa, estados, 0xF4 a 0xF9 e 0xCD) e roteiro de teste em jogo | `docs/funcionalidades/market/analise.md`, `docs/funcionalidades/market/roteiro-teste.md` |
| Mini janelas da barra lateral (Skills, Battle, Party, Spells, VIP, Quest Tracker, Unjustified Points, trackers, Imbuements): estilo, pacotes, componentes e ajustes | `docs/funcionalidades/mini-janelas/analise.md` |
| Roda do Destino, Gem Atelier, Fragment Workshop | `docs/funcionalidades/roda-do-destino/mapa-do-sistema.md`, `docs/funcionalidades/roda-do-destino/mods-supremos.md` |

Skills do projeto (regras, checklists e exemplos já testados): `docs/skills/` (índice em `docs/skills/README.md`). As mesmas skills estão em `.claude/skills/` para o Claude Code carregar sozinho; ao alterar uma, altere a outra.

## Verificações obrigatórias em toda tarefa

- **Pacotes/bytes** iguais ao oficial: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`.
- **Imagens** sempre as oficiais de `D:\OT SERVER\CLIENTES\Imagens Tibia 15.40\rcc\qresource\res\graphics_resources.rcc`; nunca recortar de print nem editar para imitar.
- **Pesquisas**: buscar a notícia mais recente em sites confiáveis (tibiawiki.com.br, tibia.fandom.com, forum.portaltibia.com.br, forums.tibiabr.com, portaltibia.com.br, tibiaqa.com), evitando dado antigo.
- **Nunca usar dado de OT server** (servidor privado, wiki de OTS) como regra oficial: só tibia.com, TibiaWiki/Fandom e o cliente oficial; OTS só como pista a confirmar.
- **Cliente de versão única (15.40)**: não existe seletor de versão e o cliente só fala a versão fixada em `modules/gamelib/game.lua`. Código novo **não** leva `if getClientVersion()`, `GameFeature` por versão nem `minClientVersion`: escreve-se direto o comportamento da versão atual. Ramo de versão antiga encontrado num arquivo em edição pode ser apagado (regras e ressalvas em `docs/referencia/versao-unica.md`).
- **Versão da fonte na pesquisa**: uma mecânica pode ter nascido antes da 15.40 e ter sido alterada nela. Anotar a versão da fonte e tratar dado de versão anterior como provável, a confirmar na 15.40; `ASSUMED(<versão>)` quando a dúvida for de outra versão.
- Suposição de campo de pacote leva o marcador `ASSUMED(15.40)` no código (`grep -rn "ASSUMED(15.40)" src modules`).
- Detalhes: `docs/skills/otclient-verificacoes-obrigatorias.md` e `docs/skills/otclient-pesquisa-regras-jogo.md`.

## Regras de trabalho (valem sempre)

- **Nunca enviar nada** (push, PR, issue, comentário) ao repositório oficial (`mehah/otclient`, `opentibiabr/canary`); só ao fork do usuário e só quando ele pedir.
- **Não commitar** nem abrir PR até o usuário pedir. Trabalho fica local.
- Servidor Canary: protocolo **15.40** (entrar com 1540) e **build local** neste PC; ver `docs/skills/otclient-canary-local.md`. Não enviar ao fork nem usar GitHub Actions para compilar, salvo pedido.
- Antes de trocar um `canary.exe` ou `otclient.exe`: servidor/cliente fechado, backup em `backup-exe/` e conferência da versão de protocolo.
- Dizer sempre o que foi testado: em jogo, offline com pacotes simulados ou só sintaxe.
- Ao alterar uma skill em `docs/skills/`, rodar `python tools/sync_skills.py` (copia para `.claude/skills/`); `--check` confere.

## Regras rápidas

- Mudança só em Lua/OTUI/HTML não exige recompilar; reinicie o cliente (ou recarregue o módulo).
- Arquivo `.cpp` novo entra em `src/CMakeLists.txt` **e** em `vc18/otclient.vcxproj`.
- Binding C++ → Lua novo: atualizar também `meta.lua`.
- `GameFeature` nova só para opção que se liga e desliga (do usuário ou do servidor), nunca para diferença de versão: `src/client/const.h` **e** `modules/gamelib/const.lua`, com o mesmo número.
- Chamada OpenGL só na thread principal (`g_mainDispatcher`).
- O usuário lê a documentação nas páginas HTML de `docs/catalogo/`. Depois de mudar um `.md` de `docs/` ou uma ficha, rode `python tools/gen_catalogo.py`. Ao mudar uma tela, atualize a ficha dela (`docs/catalogo/dados/`) e, depois da suíte offline, as capturas (`python tools/capturas_catalogo.py`). Informação nova sobre uma tela vai na ficha; todo layout de pacote tirado do oficial (servidor → cliente e cliente → servidor) vai no campo `pacotes` da ficha, com a fonte.
- Ao mudar algo que o guia descreve, atualize o guia na mesma tarefa. Documento novo entra no índice `docs/README.md` e leva o cabeçalho de `docs/_modelos/`; antes de entregar, rode `python tools/check_docs.py`.
