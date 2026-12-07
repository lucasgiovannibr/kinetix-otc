# Skills do projeto OTClient

Conhecimento consolidado nas sessões de refinamento do cliente. Leia a skill da área antes de mexer.
Explicações e decisões de design: [o guia de padrões e armadilhas](../praticas/padroes-e-armadilhas.md).

| Arquivo | Quando usar |
|---|---|
| [otclient-modulo-janela.md](otclient-modulo-janela.md) | Criar ou refazer um módulo ou janela (Lua, eventos, opcodes) |
| [otclient-design-visual.md](otclient-design-visual.md) | Padrão visual: estilos base, itens reutilizáveis, textos, cores, migração e checklist |
| [otclient-ui-reproducao-prints.md](otclient-ui-reproducao-prints.md) | Deixar uma tela igual a prints de referência |
| [otclient-otui-html-limitacoes.md](otclient-otui-html-limitacoes.md) | Criar ou editar `.otui` e telas HTML/CSS |
| [otclient-filtros-exibicao.md](otclient-filtros-exibicao.md) | Filtros, ordenação, menus e estados de botões (Houses, Store, Forge) |
| [otclient-servidor-cliente.md](otclient-servidor-cliente.md) | Dados que vêm do Canary e pacotes |
| [otclient-renderizacao-cpp.md](otclient-renderizacao-cpp.md) | Itens borrados/cortados, bindings, compilação |
| [otclient-config-assets-rede.md](otclient-config-assets-rede.md) | `config.otml`, imagens, fontes, download HTTP |
| [otclient-testes-offline.md](otclient-testes-offline.md) | Testar sem servidor, com capturas |
| [otclient-canary-local.md](otclient-canary-local.md) | Compilar e trocar o Canary local (15.40), backups, versão |
| [otclient-pesquisa-regras-jogo.md](otclient-pesquisa-regras-jogo.md) | Pesquisar regras do jogo em fontes recentes e confiáveis |
| [otclient-verificacoes-obrigatorias.md](otclient-verificacoes-obrigatorias.md) | Em toda tarefa: pacotes 15.40, imagens oficiais, pesquisa recente |

Regras gerais:

- Responder em português.
- Não commitar até o usuário pedir; nunca enviar ao repositório oficial.
- Imagens só de `graphics_resources.rcc`, nunca recortadas de print.
- Pacotes iguais ao oficial 15.40; suposição marcada com `ASSUMED(15.40)` (ou `ASSUMED(<versão>)`).
- Nunca usar dado de OT server (servidor privado) como regra oficial; só tibia.com, TibiaWiki/Fandom e o cliente oficial.
- Cliente de versão única (15.40): sem seletor de versão; código novo não leva `if getClientVersion()`, feature por versão nem `minClientVersion` (`docs/referencia/versao-unica.md`).
- Na pesquisa, anotar a versão da fonte: uma mecânica pode ter nascido antes e mudado na 15.40.
- Scrollbar dentro da moldura; testar todos os estados de cada controle.
- Atualizar `docs/guia/` junto com a mudança.
- Skill nova ou alterada: rodar `python tools/sync_skills.py` (cópia em `.claude/skills/`); `--check` confere.

Como escolher: se duas skills se aplicam (ex.: design-visual + ui-reproducao-prints), leia as duas; em conflito,
vale a mais específica à tarefa.

Cada skill tem uma cópia em `.claude/skills/<nome>/SKILL.md` (com cabeçalho `name`/`description`); alterou
uma, altere a outra.
