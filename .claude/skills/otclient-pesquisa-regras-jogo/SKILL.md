---
name: otclient-pesquisa-regras-jogo
description: Pesquisar regras do Tibia 15.40 sem usar dado antigo: ordem de fontes (tibia.com, TibiaWiki, fóruns), data da fonte, PDFs em D:\OT SERVER\TibiaWiki, como tratar lacunas como suposição. Use ao depender de dano, custo, perk, tarefa, item ou mecânica do jogo.
---

> Cópia de `docs/skills/otclient-pesquisa-regras-jogo.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: pesquisar regras do jogo (Tibia 15.40)

## Objetivo e escopo

Usar quando uma tarefa depende de uma regra, valor ou texto do Tibia: dano e custo de magia, perks da Roda,
tarefas, itens, recompensas, mecânicas novas. O objetivo é nunca usar dado antigo.

## Quando NÃO usar

- Para conferir o formato de um pacote: `otclient-verificacoes-obrigatorias` (os arquivos de `pacotes 1540` são a fonte, não a wiki).
- Para dados que já estão no servidor Canary ou nos assets do cliente: ler o código/arquivo antes de pesquisar na web.
- Para decisões de visual, que não dependem de regra do jogo.

## Regras

- Buscar sempre a notícia ou nota de atualização mais recente do assunto antes de usar um valor. A versão
  atual do projeto é **15.40**.
- Ordem de confiança:
  1. Nota de atualização e notícias oficiais no tibia.com (e prints do cliente oficial que o usuário mandar).
  2. Wikis: https://tibiawiki.com.br, https://tibia.fandom.com.
  3. Comunidade: https://forum.portaltibia.com.br, https://forums.tibiabr.com,
     https://portaltibia.com.br/pt/home/, https://www.tibiaqa.com.
- PDFs de páginas da TibiaWiki salvos pelo usuário ficam em `D:\OT SERVER\TibiaWiki\`; ler com
  `pdftotext -layout -enc UTF-8` (a leitura direta de PDF falha por falta do poppler-utils).
- Anotar a data de atualização da página. Desconfiar de página sem atualização recente: o Supreme Mod da
  wiki parou em 2023 e não lista os mods novos da 15.40.
- Se duas fontes divergirem, valer a mais recente; se a divergência persistir, perguntar ao usuário em vez
  de escolher.
- Quando o dado não existir em fonte confiável, não inventar: marcar como suposição (`ASSUMED(15.40)` no
  código) e dizer isso ao usuário. Ver `docs/skills/otclient-verificacoes-obrigatorias.md`.
- Registrar no código ou no guia a fonte e a data (ex.: `-- Fonte: tibiawiki.com.br, Bounty Tasks, 2026-12-02`).
- Pesquisas independentes podem ser feitas em paralelo (várias buscas na mesma rodada).

## Checklist

- [ ] Fonte mais recente consultada e datada
- [ ] Divergências entre fontes resolvidas ou levadas ao usuário
- [ ] Lacunas marcadas como suposição, com fonte e data registradas
