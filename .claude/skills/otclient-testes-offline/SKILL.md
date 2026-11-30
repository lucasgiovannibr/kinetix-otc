---
name: otclient-testes-offline
description: Testar telas do OTClient sem servidor: módulo temporário mods/zz_tmp_shot, jogador e pacotes simulados, capturas com g_app.doScreenshot, backup e restauração de config.otml e clientoptions.json, comparação com os prints. Use para verificar qualquer mudança visual ou de comportamento antes de entregar.
---

> Cópia de `docs/skills/otclient-testes-offline.md`. Ao alterar uma, altere a outra.

# Skill: testar telas sem servidor (teste offline com capturas)

## Objetivo e escopo

Usar para verificar qualquer mudança visual ou de comportamento sem entrar no jogo: abrir a janela,
simular os pacotes do servidor, clicar, digitar, capturar a tela e ler resultados. Cobre o módulo
temporário `mods/zz_tmp_shot`, scripts PowerShell e comparação de imagens.

## Regras e padrões consolidados

- O cliente precisa estar **fechado** (o teste abre o `otclient.exe` da raiz).
- O teste cria `mods/zz_tmp_shot` (`autoload`, prioridade 9999), espera, fecha o cliente e **apaga**
  o módulo. Conferir no fim que não sobrou `zz_` em `mods/`.
- Backup e restauração de `config.otml` e `settings/clientoptions.json` em toda rodada.
- Versão simulada: `g_game.setClientVersion(1525)` **e** `g_game.setProtocolVersion` correspondente (sem o
  segundo, desenhar itens derruba o cliente).
- Se o teste abrir o mapa da Cyclopedia, desativar `g_minimap.saveOtmm` para não gravar o minimapa real.
- Jogador falso: tabela com `getLevel`, `getVocation`, `getResourceBalance`, `getTotalMoney`,
  `getName` etc., colocada em `g_game.getLocalPlayer`.
- Pacotes simulados: substituir funções `g_game.send...`/`request...` e chamar os
  `onParse...` com tabelas no formato do C++.
- Passos em sequência com intervalo (~900 ms) para dar tempo de layout e carga de texturas.
- Resultados em `wtest.txt` (`g_resources.writeFileContents`) e linhas `WTEST` no log.
- Capturas com `g_app.doScreenshot('wtest_charN.png')`; o script move para a pasta de rascunho.
- Erros ao descarregar `game_forge` ("expired lua function", `cancel` nil) já existiam antes e não
  vêm das mudanças.
- Dizer sempre ao usuário quando o teste foi simulado e não com o servidor real.
- Botão novo: conferir quem está por cima no centro dele (`rootWidget:recursiveGetChildByPos`);
  chamar `onClick` direto não pega um widget sobreposto (o "Try On" ficou sem clique assim).
- Testar eventos pelo mesmo caminho do jogo (o callback que o widget tem), senão bugs escapam.

## Checklist / fluxo de trabalho

1. Escrever o `.ps1` e o módulo na pasta de rascunho da sessão (não há script versionado no repositório).
2. Simular os dados mínimos que a tela precisa.
3. Incluir passos para cada estado: vazio, com dados, selecionado, desativado, erro. Capturar em inglês e em
   português: chamar `modules.client_locales.setLocale('en')` ou `('pt')` **antes** de criar a janela (o `tr()`
   é avaliado na criação). O `config.otml` é restaurado no fim.
4. Registrar medidas (`getRect`, `getTextSize`, `isEnabled`, `isChecked`, cores).
5. Rodar, ler `WTEST` e erros do log.
6. Recortar a janela na captura (janela centralizada em 1920x1009) e comparar com o print,
   lado a lado e ampliado.
7. Conferir limpeza (`mods/` sem `zz_`, configs restauradas, servidores temporários parados).

## Exemplos já resolvidos

- **Store**: catálogo falso (Premium Time, Consumables, Bundles), Home com banner e quatro produtos,
  histórico, busca; quatro capturas comparadas com os prints.
- **Busca**: letras enviadas uma a uma por `field.onKeyPress(field, tecla)`; o campo acumulou
  "days" e só o Enter pesquisou.
- **Confirmação e Gift**: compra com "No", com caixa marcada e "Yes", compra direta, Gift vazio,
  com nome e apagado.
- **Houses**: lista simulada com a Warriors' Guildhall alugada pelo personagem; troca entre
  Own Houses e Thais, Houses e Guildhalls.
- **Imagens por URL**: `python -m http.server 8765 --bind 127.0.0.1 --protocol HTTP/1.1` servindo
  uma pasta temporária; parado no fim.
- **Medição de fonte**: um `Label` temporário imprimiu a largura das frases em oito fontes.
