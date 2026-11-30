---
name: otclient-modulo-janela
description: Criar ou refazer um módulo ou janela Lua do OTClient: Controller, ciclo de vida, opcodes, estado e redesenho, dados do servidor, compatibilidade com executável antigo e checklist. Use ao criar módulo, refazer janela ou ligar tela a eventos e pacotes.
---

> Cópia de `docs/skills/otclient-modulo-janela.md`. Ao alterar uma, altere a outra.

# Skill: criar ou refazer um módulo ou janela (Lua)

## Objetivo e escopo

Usar ao criar um módulo, refazer uma janela inteira ou ligar uma tela a eventos e pacotes do servidor.
Para a aparência ver `otclient-ui-reproducao-prints`; para o C++, `otclient-renderizacao-cpp`.
Explicação das regras: `docs/guia/12-padroes-e-armadilhas.md`.

## Fluxo

1. Ler a entrada do módulo em `docs/guia/07-catalogo-modulos.md` e as pendências em
   `docs/guia/11-ambiente-local.md`.
2. Rastrear os dados: Canary (envio) -> `protocolgameparse.cpp` -> evento Lua. Anotar o que o motor
   descarta e o que o servidor não trata.
3. Decidir onde mudar, nesta ordem: Lua/OTUI -> opcode lido em Lua -> extended opcode -> C++.
4. Layout em `.otui` próprio do módulo; estilo usado por várias telas em `data/styles/`.
5. Estado em uma tabela, uma função que desenha a partir dela, eventos só atualizam o estado.
6. Reusar as peças compartilhadas (menus, janela de quantidade, bloqueio da interface, tooltip).
7. Testar sem servidor (`otclient-testes-offline`) e dizer o que ficou simulado.
8. Atualizar a entrada no catálogo, as pendências e, se mudou um padrão, o guia 12.

## Regras

- Opcodes (`registerOpcode`, `registerExtendedOpcode`): registrar em `onInit` ou desregistrar antes de
  registrar. O `Controller` **não** os remove ao sair do jogo.
- `self:registerEvents` só em `onInit` ou `onGameStart`; depois disso não conecta.
- Pacote que chega no login: escutar desde o `onInit`.
- Handler de evento compartilhado não devolve valor.
- Handler de `registerOpcode` devolve `false` (sem ler) para o motor tratar.
- Marcar opção ou saldo só quando o servidor confirmar; pedido sem resposta tem prazo.
- Envio em lote respeita o limite de 25 pacotes por segundo.
- Preferência global em `g_settings`; dado por personagem em `characterdata/<id>/`
  (id de `g_game.getLocalPlayer()`).
- Função nova do C++ é testada antes de chamar (`if widget.funcao then`).
- Texto: seguir o módulo (`tr()` ou fixo em inglês). `data/locales/pt.lua` é cp1252.

## Checklist antes de entregar

- [ ] Sintaxe: `luajit -b` em cada `.lua` alterado (é o que o CI faz):
      `& "D:\OT SERVER\CLIENTES\otclient-build\vcpkg_installed\x64-windows-static-release\tools\luajit\luajit.exe" -b arquivo.lua NUL`
- [ ] Entrar, sair e entrar de novo sem erro de opcode ou evento duplicado
- [ ] `otclient.log` sem erros nem "Font ... not found" novos
- [ ] Estados: vazio, com dados, selecionado, desativado, recusa do servidor, sem resposta, conta free
- [ ] Janela reaberta e personagem trocado não mostram dados do anterior
- [ ] Executável anterior não quebra (se houve C++)
- [ ] Catálogo e pendências atualizados

## Exemplos reais

- Estado + redesenho: `game_viplist/viplist.lua`, `game_prey/prey.lua`.
- Opcode lido em Lua: `game_cyclopedia/tab/house/house.lua`, `tab/bestiary/bestiary.lua`,
  `game_social/protocol.lua`.
- Extended opcode com alternativa no cliente: `game_containers/sorting.lua` (224).
- Pedido e resposta com janela: `game_store/game_store.lua` (225, Details do History).
