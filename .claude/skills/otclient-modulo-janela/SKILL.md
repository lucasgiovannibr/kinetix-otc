---
name: otclient-modulo-janela
description: Criar ou refazer um módulo ou janela Lua do OTClient: Controller, ciclo de vida, opcodes, estado e redesenho, dados do servidor, compatibilidade com executável antigo e checklist. Use ao criar módulo, refazer janela ou ligar tela a eventos e pacotes.
---

> Cópia de `docs/skills/otclient-modulo-janela.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: criar ou refazer um módulo ou janela (Lua)

## Objetivo e escopo

Usar ao criar um módulo, refazer uma janela inteira ou ligar uma tela a eventos e pacotes do servidor.
Para a aparência ver `otclient-ui-reproducao-prints`; para o C++, `otclient-renderizacao-cpp`.
Explicação das regras: `docs/praticas/padroes-e-armadilhas.md`.

## Quando NÃO usar

- Para o aspecto da janela: `otclient-design-visual` e, se houver print, `otclient-ui-reproducao-prints`.
- Para um defeito pontual de `.otui`/HTML (callback, tooltip, scrollbar): `otclient-otui-html-limitacoes`.
- Para conteúdo que exige mudança no motor C++ (renderização, binding): `otclient-renderizacao-cpp`.

## Fluxo

1. Ler a entrada do módulo em `docs/referencia/catalogo-modulos.md` e as pendências em
   `docs/projeto/ambiente-local.md`.
2. Rastrear os dados: Canary (envio) -> `protocolgameparse.cpp` -> evento Lua. Anotar o que o motor
   descarta e o que o servidor não trata.
3. Decidir onde mudar, nesta ordem: Lua/OTUI -> opcode lido em Lua -> extended opcode -> C++.
4. Layout em `.otui` próprio do módulo; estilo usado por várias telas em `data/styles/`.
5. Estado em uma tabela, uma função que desenha a partir dela, eventos só atualizam o estado.
6. Reusar as peças compartilhadas (menus, janela de quantidade, bloqueio da interface, tooltip).
7. Testar sem servidor (`otclient-testes-offline`) e dizer o que ficou simulado.
8. Atualizar a entrada no catálogo, as pendências e, se mudou um padrão, o o guia de padrões e armadilhas.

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
- Texto: **sempre em inglês e português**, na mesma tarefa (ver "Tradução"). Nada de texto fixo.

## Tradução (obrigatória em tela nova ou refeita)

- Decisão do usuário (2026-11-30): toda tela criada ou refeita sai com inglês e português.
- O inglês é a própria chave: `tr('Select Task')`. O português entra em `data/locales/pt.lua`, que é
  **cp1252** (não regravar em UTF-8), antes do fechamento da tabela `translation`.
- No `.otui`: `!text: tr('...')`, `!tooltip: tr('...')`, `!placeholder: tr('...')`. No Lua: também as opções de
  combo, tooltips, caixas de confirmação, avisos e nomes de tecla de atalho.
- `text:` ou `tooltip:` sem `!`, e `setText('...')` sem `tr()`, saem sempre em inglês. Conferir com
  `python tests/lua/fase5_traducoes/inventario.py` (chaves literais de `tr()` sem entrada no `pt.lua`; não vê
  `tr(variavel)`).
- Constante com texto (tabela de títulos, ajuda longa) é traduzida na hora de desenhar: `tr(CONSTANTE)`.
- Chave com quebra de linha (`\n`) fica numa linha só do `pt.lua`, com o `\n` escrito como dois caracteres. Ao gravar o arquivo por script, não deixe o `\n` virar quebra real: o Lua dá erro de sintaxe e o `client_locales` inteiro deixa de carregar. Depois de editar, abra o cliente e confira que as traduções carregam.
- Lista (combo) com texto traduzido: guardar a chave em inglês em `data` (`addOption(tr(chave), chave)`) e comparar pela chave, nunca pelo texto mostrado.
- Frase com valores é uma chave só, com `%s`/`%d` (`%%` para o sinal de porcentagem). Não montar por pedaços.
- Chave já existente vale para o cliente todo: conferir antes de adicionar e não repetir.
- O português é mais comprido: rótulo com folga ou `text-auto-resize`, ícone posicionado pela largura do texto
  (`getTextSize().width`), e conferir botões estreitos.
- Imagem com palavras: usar a oficial só em inglês; nos outros idiomas, ícone e texto.
- Ficam em inglês: nomes de criaturas e itens (assets), textos enviados pelo servidor e nomes próprios de
  sistemas e moedas (Soulseals, Hunting Task Points). Dizer isso na entrega.

## Checklist antes de entregar

- [ ] Sintaxe: `luajit -b` em cada `.lua` alterado (é o que o CI faz):
      `& "D:\OT SERVER\CLIENTES\otclient-build\vcpkg_installed\x64-windows-static-release\tools\luajit\luajit.exe" -b arquivo.lua NUL`
- [ ] Timer só com a janela aberta: cancelado ao esconder, no fim do jogo e no `terminate`; pedidos repetidos viram um só
- [ ] Entrar, sair e entrar de novo sem erro de opcode ou evento duplicado
- [ ] `otclient.log` sem erros nem "Font ... not found" novos
- [ ] Estados: vazio, com dados, selecionado, desativado, recusa do servidor, sem resposta, conta free
- [ ] Janela reaberta e personagem trocado não mostram dados do anterior
- [ ] Executável anterior não quebra (se houve C++)
- [ ] Todo texto passa por `tr()` e tem tradução em `data/locales/pt.lua`; nada cortado em português nem em inglês
- [ ] Catálogo e pendências atualizados

## Exemplos reais

- Estado + redesenho: `game_viplist/viplist.lua`, `game_prey/prey.lua`.
- Opcode lido em Lua: `game_cyclopedia/tab/house/house.lua`, `tab/bestiary/bestiary.lua`,
  `game_social/protocol.lua`.
- Extended opcode com alternativa no cliente: `game_containers/sorting.lua` (224).
- Pedido e resposta com janela: `game_store/game_store.lua` (225, Details do History).
