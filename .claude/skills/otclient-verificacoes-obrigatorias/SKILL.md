---
name: otclient-verificacoes-obrigatorias
description: Checklist fixo em toda tarefa: conferir pacotes/bytes com o oficial 15.40 (D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540), usar só imagens oficiais do graphics_resources.rcc (nunca recortar de print) e pesquisar a notícia mais recente em sites confiáveis. Use em qualquer tarefa que toque pacotes, imagens ou regras do jogo.
---

> Cópia de `docs/skills/otclient-verificacoes-obrigatorias.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: verificações obrigatórias em toda tarefa

## Objetivo e escopo

Checklist fixo, pedido pelo usuário, para qualquer tarefa que toque pacotes, imagens ou regras do jogo.
Cumprir os itens aplicáveis antes de entregar e informar o que foi conferido.

## Quando NÃO usar

- Para tarefas que não tocam pacotes, imagens nem regras do jogo (ex.: renomear variável, ajuste puramente interno): os itens não se aplicam; ainda valem as regras de `CLAUDE.md`.
- Para o procedimento de pesquisa em si: `otclient-pesquisa-regras-jogo`.
- Para compilar ou instalar o servidor: `otclient-canary-local`.

## 0. Versão única no código, versão da fonte na pesquisa

O cliente é de **versão única**: só fala a **15.40**, fixada em `modules/gamelib/game.lua`
(`g_game.getFixedClientVersion()`), e não tem seletor de versão. Regra completa em `docs/referencia/versao-unica.md`.

No código:

- Código novo **não** leva `if g_game.getClientVersion() ...`, `GameFeature` ligada por versão nem `minClientVersion`
  no `.otmod`: escreve-se direto o comportamento da 15.40.
- Ramo de versão antiga encontrado no arquivo em edição pode ser apagado, com o cuidado do o guia de versão única (há features que
  são **desligadas** em versão nova: o ramo morto pode ser o do `if`, não o do `else`). No protocolo em C++, só apagar
  conferindo os bytes com os pacotes oficiais e testando.
- `GameFeature` continua valendo para opção que se liga e desliga (do usuário ou do servidor pelo opcode 67).

Na pesquisa (isto não mudou):

- Uma mecânica pode vir de versões anteriores (15.2x, 14.x...) e continuar igual, ou ter sido **alterada** na 15.40
  (ex.: Task Board nasceu na 15.2x e ganhou Elite, dust e limite de reroll na 15.40).
- Um campo ou regra só é "da 15.40" se a fonte disser; se vem de fonte de versão anterior (ex.: wiki da 15.20),
  registrar a versão da fonte e tratar como **provável, a confirmar na 15.40**.
- Marcadores: `ASSUMED(15.40)` continua sendo o marcador de suposição; quando a dúvida é de outra versão, usar
  `ASSUMED(<versão>)` com a versão em questão (o `grep` por `ASSUMED(` acha todos).
- No relatório final, dizer para cada item **a versão da fonte** e se foi conferido na 15.40.

## 1. Pacotes e bytes

Os pacotes (leitura e escrita, opcodes, ordem e tamanho dos campos) devem ficar iguais ao oficial 15.40.

Referência: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`.

- `INDICE.md`: lista todos os pacotes por área, com o status de cada um.
- `cliente_para_servidor/<área>/<0xOP>_<NOME>.json` (e `.txt`) e `servidor_para_cliente/<área>/...`: a
  estrutura de cada pacote, com `body` (sequência de `read` u8/u16/u32/string, `switch` com `cases`, laços).
- Status: **estrutura completa** (condições e laços interpretados, mas não validado com tráfego real),
  **revisar** (ver `reviews` no arquivo), **sem tratamento no tradutor** e **somente opcode** (corpo
  desconhecido). Só os dois primeiros servem de base; nos demais, o campo é suposição.

Procedimento:

1. Achar o opcode no `INDICE.md` e abrir o `.json` do pacote (`servidor_para_cliente` = o que o cliente lê).
2. Comparar campo a campo com o código: cliente em `src/client/protocolgameparse.cpp` (leitura) e
   `protocolgamesend.cpp` (envio); servidor Canary em `src/server/network/protocol/protocolgame.cpp`.
   Conferir ordem, tipo e tamanho (`u8`, `u16`, `u32`, `u64`, string com `u16` de tamanho) e as condições.
3. Se o pacote tem status "revisar" ou "somente opcode", ler os `reviews` e tratar como incerto.
4. Todo campo que não foi confirmado por esses arquivos recebe o marcador **`ASSUMED(15.40)`** no código,
   com uma frase do que foi suposto: `// ASSUMED(15.40): bool depois de cada kill task = concluída`
   (em Lua: `-- ASSUMED(15.40): ...`). O padrão já existe em `protocolgameparse.cpp` ("assumed").
5. Listar o que falta confirmar: `grep -rn "ASSUMED(15.40)" src modules` (e `src` do Canary). Ao confirmar
   um campo com tráfego real ou captura, remover o marcador.
6. Registrar no relatório final quais pacotes foram conferidos e quais seguem como suposição.

## 2. Imagens

- Usar sempre a imagem oficial de `D:\OT SERVER\CLIENTES\Imagens Tibia 15.40\rcc\qresource\res\graphics_resources.rcc`
  (inclusive `images/skin/classic/`).
- Nunca recortar de um print, nem editar uma imagem para ficar parecida. Se não existir no rcc, avisar o usuário.
- Comparar por nome e por pixels em toda a pasta antes de concluir que a imagem não existe.

## 3. Pesquisa de regras do jogo

Seguir `docs/skills/otclient-pesquisa-regras-jogo.md`: sempre a notícia mais recente, em fonte confiável,
anotando a data da fonte.

## 4. Servidor Canary

A build do servidor é local e o protocolo é 15.40. Ver `docs/skills/otclient-canary-local.md`.

## Checklist

- [ ] Pacotes conferidos com `pacotes 1540`; suposições marcadas com `ASSUMED(15.40)` (ou `ASSUMED(<versão>)`)
- [ ] Versão da fonte de cada regra anotada; nenhum `if` de versão, feature por versão ou `minClientVersion` novo
- [ ] Imagens vindas do `graphics_resources.rcc`
- [ ] Regras pesquisadas em fonte recente e confiável, com data
- [ ] Guia atualizado se algo descrito nele mudou
