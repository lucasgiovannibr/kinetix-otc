# Guia de desenvolvimento do OTClient Redemption

Documentação interna, escrita a partir da leitura do código (commit `4955a3fa2`) e atualizada com as mudanças do fork (até `80704adff`, branch `main`).

## O que é

Cliente alternativo de Tibia para OTServ (TFS, Canary). Origem: `edubart/otclient`; este é o fork Redemption (`mehah/otclient`, hoje em `opentibiabr/otclient`). Licença MIT.

O projeto tem três camadas:

```
modules/ , mods/     Lua + OTUI/HTML   telas, janelas, hotkeys, regras de interface
src/client/          C++               Tibia: protocolo, mapa, criaturas, itens, sprites
src/framework/       C++               motor genérico: gráficos, UI, rede, som, Lua, arquivos
```

Regra prática: **interface e comportamento de tela → Lua**. **Protocolo, desempenho e renderização → C++**.

## Índice

1. [Arquitetura, boot e threads](01-arquitetura.md)
2. [Framework C++](02-framework-cpp.md)
3. [Cliente C++](03-cliente-cpp.md)
4. [Protocolo e rede](04-protocolo-rede.md)
5. [Lua e módulos](05-lua-e-modulos.md)
6. [Interface: OTUI e HTML](06-interface.md)
7. [Catálogo de módulos](07-catalogo-modulos.md)
8. [Assets e dados](08-assets-e-dados.md)
9. [Build, testes e CI](09-build-testes.md)
10. [Receitas](10-receitas.md)
11. [Ambiente local e pendências](11-ambiente-local.md)
12. [Padrões, decisões de design e armadilhas](12-padroes-e-armadilhas.md)
13. [Design visual: molduras, textos, cores e componentes](13-design-visual.md)
14. [Pendências da 15.40 (cliente e Canary)](14-pendencias-1540.md)
15. [Roteiro de teste em jogo do Stash](15-roteiro-teste-stash.md)

## Documentação que já existia no repositório

- `README.md` (lista de recursos)
- `AGENTS.md` (regras obrigatórias para assets)
- `docs/client-assets-auto-install.md`
- `docs/building/*.md`, `docs/development/shared-build-cache.md`, `android/BUILDING.md`
- `docs/otml-variables.md`, `docs/string-encoding-policy.md`
- `docs/exampleHTML_flex/` (exemplos de layout flex)

## Alcance deste guia

Foi lido o suficiente para entender a estrutura e o fluxo de cada subsistema. Não é uma leitura linha a linha de ~112 mil linhas de C++ e de todos os módulos Lua: antes de alterar uma área, abra o código dela. O que foi testado, e como (simulado ou no servidor), está no catálogo e em [11-ambiente-local](11-ambiente-local.md).
