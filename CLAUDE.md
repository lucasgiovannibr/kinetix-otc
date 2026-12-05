@AGENTS.md

# Guia do projeto

OTClient Redemption: cliente Tibia para OTServ. Motor em C++20 (`src/`), interface e regras de tela em Lua (`modules/`, `mods/`), assets em `data/`.

Responder ao usuário em português.

## Antes de mexer, leia o guia da área

| Vai mexer em | Leia |
|---|---|
| Visão geral, boot, threads | `docs/guia/01-arquitetura.md` |
| Motor (`src/framework`) | `docs/guia/02-framework-cpp.md` |
| Mapa, criaturas, itens (`src/client`) | `docs/guia/03-cliente-cpp.md` |
| Login, pacotes, opcodes, features | `docs/guia/04-protocolo-rede.md` |
| Módulos Lua, Controller, bindings | `docs/guia/05-lua-e-modulos.md` |
| Telas (OTUI, HTML/CSS) | `docs/guia/06-interface.md` |
| Qual módulo faz o quê | `docs/guia/07-catalogo-modulos.md` |
| Assets e configurações | `docs/guia/08-assets-e-dados.md` |
| Compilar, testar, CI | `docs/guia/09-build-testes.md` |
| Passo a passo para nova funcionalidade | `docs/guia/10-receitas.md` |
| Criar ou refazer uma tela: padrões e armadilhas | `docs/guia/12-padroes-e-armadilhas.md` |
| Visual de janelas: molduras, textos, cores, estados | `docs/guia/13-design-visual.md` |
| Ambiente local deste usuário | `docs/guia/11-ambiente-local.md` |
| O que falta da 15.40 (cliente e Canary) | `docs/guia/14-pendencias-1540.md` |
| Testar o Stash em jogo | `docs/guia/15-roteiro-teste-stash.md` |
| Task Board (mapa, fluxo, achados) e seu roteiro de teste em jogo | `docs/guia/19-task-board.md`, `docs/guia/20-roteiro-teste-task-board.md` |
| Cosmetic Tokens na Store e seu roteiro de teste em jogo | `docs/guia/11-ambiente-local.md` (seção Cosmetic Tokens), `docs/guia/21-roteiro-teste-cosmetic-tokens.md` |
| Daily Reward e áreas de descanso (protocolo conferido, análise com roteiro de correção e roteiro de teste em jogo) | `docs/guia/04-protocolo-rede.md` (seção Daily Reward), `docs/guia/27-daily-reward-analise.md`, `docs/guia/22-roteiro-teste-daily-reward.md` |
| Calendário de Aniversário (0x5A/0x5E, layout conferido no client.exe) e roteiro de teste em jogo | `docs/guia/04-protocolo-rede.md` (seção Calendário de aniversário), `docs/guia/23-roteiro-teste-calendario.md` |
| Dificuldade de boss (janela 0x2F/0xC2, regras, correções e roadmap) e seu roteiro de teste em jogo | `docs/guia/24-dificuldade-de-boss.md`, `docs/guia/25-roteiro-teste-dificuldade-de-boss.md` |
| Mira de magias (Target Options, crosshair) e ícones de magia/Proficiência: achados e roteiro de correção | `docs/guia/26-roteiro-mira-e-icones.md` |
| Painel principal direito (minimapa, vida/mana, inventário, Store e botões, moldura dourada): medidas dos prints oficiais | `docs/guia/28-painel-principal.md` |
| Roda do Destino, Gem Atelier, Fragment Workshop | `docs/guia/17-roda-gemas-workshop.md`, `docs/guia/18-mods-supremos-1540.md` |

Skills do projeto (regras, checklists e exemplos já testados): `docs/skills/` (índice em `docs/skills/README.md`). As mesmas skills estão em `.claude/skills/` para o Claude Code carregar sozinho; ao alterar uma, altere a outra.

## Verificações obrigatórias em toda tarefa

- **Pacotes/bytes** iguais ao oficial: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`.
- **Imagens** sempre as oficiais de `D:\OT SERVER\CLIENTES\Imagens Tibia 15.40\rcc\qresource\res\graphics_resources.rcc`; nunca recortar de print nem editar para imitar.
- **Pesquisas**: buscar a notícia mais recente em sites confiáveis (tibiawiki.com.br, tibia.fandom.com, forum.portaltibia.com.br, forums.tibiabr.com, portaltibia.com.br, tibiaqa.com), evitando dado antigo.
- **Nunca usar dado de OT server** (servidor privado, wiki de OTS) como regra oficial: só tibia.com, TibiaWiki/Fandom e o cliente oficial; OTS só como pista a confirmar.
- **Nem tudo é da 15.40**: cada funcionalidade tem versão de origem (pode ser anterior e ter sido alterada na 15.40). Anotar a versão da fonte, manter o comportamento das versões antigas (`getClientVersion()`) e usar `ASSUMED(<versão>)` quando a dúvida for de outra versão.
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
- `GameFeature` nova: `src/client/const.h` **e** `modules/gamelib/const.lua`, com o mesmo número.
- Chamada OpenGL só na thread principal (`g_mainDispatcher`).
- Ao mudar algo que o guia descreve, atualize o guia na mesma tarefa.
