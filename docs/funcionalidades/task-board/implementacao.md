---
tipo: funcionalidade
status: vivo
area: task-board
versao: "15.40"
---

# Task Board: notas de implementação

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Task Board refeito (2026-11-30)

- Testado só offline (dados simulados); falta conferir no servidor, em especial a Preferred List.
- Executável novo (`Game::bountyPreferredAction` aceita o slot 0). Anterior em `backup-exe/2026-11-30-before-preferred-slot/`.
- Imagens novas copiadas de `D:\OT SERVER\CLIENTES\Imagens Tibia 15.40` (fornecidas pelo usuário).
- **Pendente, Elite Bounty Tasks** (Winter Update 2026): o Canary 15.25 não tem a mecânica nem o campo no protocolo.
- Talisman, recusa de compra e janela Soulseals corrigidos; executável anterior em
  `backup-exe/2026-11-30-before-talisman-shop/`.
- Tecla de atalho da Task Board em Options > Keybinds ("Show/hide Task Board", sem tecla padrão).

### Regras do servidor ajustadas ao oficial (2026-11-30)

Em `canary-main/data/modules/scripts/taskboard/` (valem após reiniciar o servidor); originais em
`D:/OT SERVER/backup/taskboard-rules-2026-11-30/`. Os testes `tests/lua/test_taskboard_module.lua` (78) foram
ajustados às regras novas e passam.

- Reroll também abandona a tarefa ativa; tarefa concluída precisa ser resgatada antes.
- Trocar a dificuldade não muda a lista mostrada: vale no próximo reroll ou resgate. Personagem novo começa em Beginner.
- Abates: Beginner 50-110, Adept 80-190, Expert 150-310, Master 300-600 (listas já geradas não mudam).
- Talisman sem aprimoramento dá 2.5% (5% no bestiário).
- A janela Soulpit recebe as criaturas já dominadas (`catalog.getMasteredRaceIds`).

### Soulpit por Soulseals e catálogo da loja (2026-11-30)

Originais em `D:/OT SERVER/backup/soulpit-shop-2026-11-30/`. Valem após reiniciar o servidor.

- Usar o obelisco da Soulpit (32375, 31157, 8) abre a janela Soulseals (nível 8, a até 3 sqm, pit livre). A luta
  é a mesma das soul cores, solo, e dá Animus Mastery. `SoulPit.startEncounter` (em
  `data-otservbr-global/scripts/quests/soulpit/soulpit_fight.lua`) serve às duas entradas.
- Elegíveis: criaturas comuns e incomuns (`BestiaryOccurrence <= 1`) que têm soul core. Custo 10 a 60 pela
  dificuldade. 2 minutos para escolher. `config.soulpit.raceIds` preenchido restringe a lista.
- A janela do cliente lista todas as criaturas; o servidor recusa com mensagem as que não são elegíveis.
- Loja: crystal coin, Falconer e Beastmaster (base e addons), montarias Antelope, Black Stag e Rapid Boar, e o
  bônus de Promotion Points. Cadastro em `taskboard/settings.lua` (`shopOffers`).
- Testado com o motor simulado; falta testar a luta no jogo.

**Ainda pendente no servidor**: Elite, Platinum e chances progressivas (adiados pelo usuário, 15.40).

### Revisão da Task Board (2026-11-30)

- Corrigido: durante a escolha da dificuldade semanal a janela fica vazia, como no oficial; abrir pelo Kill Tracker
  não pede a mesma aba duas vezes; "Bounty/Weekly Task Completed" aparece como aviso (textos nossos).
- Abas: com a dificuldade semanal pendente, Bounty e Shop continuam abertas (o aviso é só da aba Weekly). É
  inferência a partir de fontes de terceiros e do print; não há confirmação oficial.
- Soulseals: a lista mostra só criaturas com item "<nome> soul core" nos assets. Raras e muito raras com soul core
  ainda aparecem (o cliente não tem a ocorrência) e o servidor as recusa.
- Removidos os três eventos que o cliente nunca emitia. Avisos: Bounty usa `icon-infobanner-unlock` com a criatura,
  Weekly usa `icon-infobanner-weeklytask`.
- Fonte `cipsoftFont-wide` (nova, derivada de `cipsoftFont-alpha`: 1px entre letras e "%" redesenhado) no botão de
  aprimorar o Talisman.

