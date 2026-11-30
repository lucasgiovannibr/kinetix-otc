# Skills do projeto OTClient

Conhecimento consolidado nas sessões de refinamento do cliente. Leia a skill da área antes de mexer.
Explicações e decisões de design: [guia 12](../guia/12-padroes-e-armadilhas.md).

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

Regras gerais: responder em português; não commitar até o usuário pedir; usar imagens de
`graphics_resources.rcc`; scrollbar dentro da moldura; testar todos os estados; atualizar
`docs/guia/` junto com a mudança.

Cada skill tem uma cópia em `.claude/skills/<nome>/SKILL.md` (com cabeçalho `name`/`description`); alterou
uma, altere a outra.
