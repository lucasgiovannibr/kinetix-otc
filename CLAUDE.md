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
| Ambiente local deste usuário e pendências | `docs/guia/11-ambiente-local.md` |

Skills do projeto (regras, checklists e exemplos já testados): `docs/skills/` (índice em `docs/skills/README.md`). As mesmas skills estão em `.claude/skills/` para o Claude Code carregar sozinho; ao alterar uma, altere a outra.

## Regras rápidas

- Mudança só em Lua/OTUI/HTML não exige recompilar; reinicie o cliente (ou recarregue o módulo).
- Arquivo `.cpp` novo entra em `src/CMakeLists.txt` **e** em `vc18/otclient.vcxproj`.
- Binding C++ → Lua novo: atualizar também `meta.lua`.
- `GameFeature` nova: `src/client/const.h` **e** `modules/gamelib/const.lua`, com o mesmo número.
- Chamada OpenGL só na thread principal (`g_mainDispatcher`).
- Ao mudar algo que o guia descreve, atualize o guia na mesma tarefa.
