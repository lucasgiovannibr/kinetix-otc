<h1>
  <img src="data/images/clienticon.png" width="32" alt=""/>
  OTClient - Redemption
</h1>

Cliente alternativo de Tibia para OTServ, com as janelas do jogo refeitas para ficarem iguais às do cliente oficial **15.40**.

| | |
|---|---|
| **Versão do jogo** | 15.40, e só ela (cliente de versão única) |
| **Servidor** | [Canary](https://github.com/opentibiabr/canary) no protocolo 15.40 |
| **Motor** | C++20 em `src/` |
| **Interface** | Lua, OTUI e HTML/CSS em `modules/` e `mods/` |
| **Base** | Fork de [opentibiabr/otclient](https://github.com/opentibiabr/otclient) |
| **Manutenção** | Lucas Giovanni ([@lucasgiovannibr](https://github.com/lucasgiovannibr)) |

<p>
  <img src="docs/catalogo/capturas/login/select-character.png" height="300" alt="Janela Select Character"/>
  <img src="docs/catalogo/capturas/forge/fusao.png" height="300" alt="Exaltation Forge, aba de fusão"/>
</p>

Capturas do próprio cliente, tiradas pela suíte de testes offline.

## Sumário

- [Documentação](#documentação)
- [O que este fork tem](#o-que-este-fork-tem)
- [Começo rápido](#começo-rápido)
- [Configuração](#configuração)
- [Compilação](#compilação)
- [Testes e CI](#testes-e-ci)
- [Estrutura do projeto](#estrutura-do-projeto)
- [Contribuindo](#contribuindo)
- [Créditos e licença](#créditos-e-licença)

## Documentação

A documentação é lida em **páginas HTML**, com menu e busca:

**[lucasgiovannibr.github.io/kinetix-otc](https://lucasgiovannibr.github.io/kinetix-otc/)**

As mesmas páginas estão no repositório, para ler sem internet a partir do clone:

```powershell
start docs\catalogo\index.html
```

| Seção das páginas | O que traz |
|---|---|
| **Telas** | Uma ficha por janela: controles, regras, estados, pacotes, capturas e a situação em relação ao cliente oficial |
| **Funcionalidades** | Uma pasta por sistema do jogo: como funciona, o que falta, roteiro de teste em jogo |
| **Referência** | Como o cliente é: arquitetura, motor, protocolo, módulos Lua, interface, design system |
| **Práticas** | Como trabalhar: build, receitas, padrões de tela, design visual |
| **Projeto** | Pendências da 15.40, ambiente local, auditorias |
| **Skills** | Regras e checklists usados pelos agentes de código |

As páginas são **geradas**; ninguém edita `.html` à mão. A fonte são os `.md` de `docs/` e as fichas JSON de `docs/catalogo/dados/`:

```powershell
python tools/gen_catalogo.py
```

```powershell
python tools/check_docs.py
```

Quem preferir ler no GitHub encontra o mesmo conteúdo em texto:

| Assunto | Documento |
|---|---|
| Índice de tudo | [docs/README.md](docs/README.md) |
| Arquitetura, boot e threads | [arquitetura](docs/referencia/arquitetura.md) |
| Login, pacotes e opcodes | [protocolo-rede](docs/referencia/protocolo-rede.md) |
| Módulos Lua e bindings | [lua-e-modulos](docs/referencia/lua-e-modulos.md) |
| Interface (OTUI, HTML/CSS) | [interface](docs/referencia/interface.md) |
| Design system (tokens e componentes `Tibia*`) | [design-system](docs/referencia/design-system.md) |
| Qual módulo faz o quê | [catalogo-modulos](docs/referencia/catalogo-modulos.md) |
| Regra do cliente de versão única | [versao-unica](docs/referencia/versao-unica.md) |
| Compilação, testes e CI | [build-e-testes](docs/praticas/build-e-testes.md) |
| Receitas para funcionalidade nova | [receitas](docs/praticas/receitas.md) |
| O que falta da 15.40 | [pendencias-1540](docs/projeto/pendencias-1540.md) |
| Como escrever e manter a documentação | [COMO-MANTER](docs/COMO-MANTER.md) · [páginas HTML](docs/catalogo/README.md) |

## O que este fork tem

### Versão única

O cliente fala **só a 15.40**. Não há seletor de versão, e o código novo não leva condição por versão. A versão fica em `FIXED_CLIENT_VERSION`, em [modules/gamelib/game.lua](modules/gamelib/game.lua). Regras e histórico da limpeza: [versao-unica](docs/referencia/versao-unica.md).

### Telas refeitas ou revisadas

| Área | O que há |
|---|---|
| Login e conta | Login, dois fatores, Start Your Journey (criar conta), Select Character, Create a new Character, fila de espera |
| Tela principal | Barra de status personalizável, action bars com multi-action, painel direito (minimapa, vida/mana, inventário), lag e FPS sobre o mapa |
| Chat e NPC | Abas, menus de contexto, Open Channel, Ignore List e Whitelist, janela de conversa com NPC |
| Personagem | Skills, Customise Character (com presets), Spell List, VIP, Weapon Proficiency, Roda do Destino |
| Combate | Battle List, Party List, Analyser com Boss Cooldowns, dificuldade de boss, mira de magias |
| Itens e comércio | Containers (com ordenação), Search Locker, Stash, Manage Containers, Store com Cosmetic Tokens, Market, inspect |
| Sistemas | Cyclopedia, Prey, Task Board, Exaltation Forge, Imbuement, Daily Reward, calendário de aniversário, Blessings, Quest Log, Highscores, Social |

O estado de cada módulo, inclusive o que ainda não funciona, está no [catálogo de módulos](docs/referencia/catalogo-modulos.md). O que falta para fechar a 15.40 está em [pendencias-1540](docs/projeto/pendencias-1540.md).

### Como as telas são conferidas

- **Pacotes** comparados byte a byte com os do cliente oficial 15.40. Suposição de campo leva o marcador `ASSUMED(15.40)` no código.
- **Imagens** tiradas dos recursos do cliente oficial, nunca recortadas de print.
- **Regras do jogo** vindas de tibia.com, TibiaWiki e do cliente oficial. Dado de servidor privado não vale como regra.
- **Design system**: tokens em `data/styles/0-tokens.otui` e componentes `Tibia*` em `data/styles/components/`, reutilizados por todas as janelas.

### Recursos do motor

- Módulos Lua independentes, recarregáveis sem recompilar
- Interface em OTUI (sintaxe parecida com CSS) ou em HTML/CSS
- Renderização em várias threads, com OpenGL e opção de build DirectX no Windows
- Shaders, partículas, efeitos anexados (aura, asas) e som
- HTTP, HTTPS e WebSocket
- Terminal Lua dentro do jogo e interface em vários idiomas (de, en, es, pl, pt, sv)
- Ports para Android e navegador (WebAssembly), herdados do projeto original e não testados neste fork

### O que depende do servidor

| Ponto | Dependência |
|---|---|
| Ordenação de containers, Team Finder e outros ajustes da 15.40 | Alterações do [fork do Canary](https://github.com/lucasgiovannibr/canary) |
| Imagens da Store | Endereço que o servidor envia no login (`coinImagesURL` no `config.lua` dele) |
| Painel do login, dicas, criação de conta | Um site que responda aos endereços de `Services` no [init.lua](init.lua) |
| Friend List, Invitations e Search da janela Social | Só interface: o Canary não implementa |

## Começo rápido

1. Clone o repositório:

   ```powershell
   git clone https://github.com/lucasgiovannibr/kinetix-otc.git
   ```

2. [Compile o cliente](#compilação). O repositório não inclui executável.
3. Coloque os assets da 15.40 em `data/things/1540/` e `data/sounds/1540/` (veja [Assets](#assets)).
4. Aponte o cliente para o seu servidor no [init.lua](init.lua) (veja [Configuração](#configuração)).
5. Execute o `otclient` na pasta que contém o `init.lua`.

Mudanças apenas em Lua, OTUI, HTML, CSS ou imagens **não exigem recompilar**: reinicie o cliente ou recarregue o módulo.

## Configuração

### Servidores

`Servers_init`, no [init.lua](init.lua), lista os servidores. A chave é o host ou a URL de login:

```lua
Servers_init = {
    ["http://127.0.0.1:8000/api/login"] = {
        port = 7175,
        httpLogin = true,
        useAuthenticator = false
    }
}
```

- Com **uma** entrada, a tela de login esconde host e porta.
- Não existe campo de versão: um `protocol` colocado aqui é ignorado.
- Um servidor já salvo nas preferências do usuário tem prioridade sobre a lista.

Os valores que vêm no repositório apontam para um ambiente local de desenvolvimento. Troque-os antes de distribuir o cliente.

### Serviços

`Services`, no mesmo arquivo, define os endereços opcionais:

| Chave | Uso |
|---|---|
| `status` | Dados do painel inferior da tela de login |
| `hints` | Dicas exibidas na tela de login |
| `createAccount` | Start Your Journey e Create a new Character |
| `recoverAccount`, `manageAccount` | Recuperação de senha e Manage Account |
| `getCoinsUrl` | Página de compra de coins |
| `clientAssets` | Download automático de assets, desligado por padrão ([detalhes](docs/client-assets-auto-install.md)) |
| `updater` | Atualização automática do cliente, desligada por padrão |

### Assets

Os assets do jogo não são versionados neste repositório. Eles ficam em `data/things/1540/` e `data/sounds/1540/`, copiados à mão ou baixados pelo cliente quando `clientAssets.enabled` está ligado.

### Outros arquivos

| Arquivo | Para quê |
|---|---|
| `data/setup.otml` | Parâmetros do jogo (viewport, tempos, fontes) |
| `config.ini` | Atlas gráfico e fontes |
| `otclientrc.lua` | Código próprio executado ao final do boot |
| `src/framework/config.h` | Opções de compilação (criptografia, Discord RPC) |

## Compilação

Dependências são gerenciadas pelo **vcpkg** em modo manifesto ([vcpkg.json](vcpkg.json)). Defina a variável `VCPKG_ROOT` e use o commit indicado em `builtin-baseline`.

### Windows (CMake)

Requisitos: Windows 11, Visual Studio 2026 com C++, ATL e o pacote de idioma inglês. No "Developer PowerShell":

```powershell
cmake --preset windows-release -DTOGGLE_BIN_FOLDER=ON -DOPTIONS_ENABLE_IPO=OFF
```

```powershell
cmake --build --preset windows-release
```

O executável sai em `build/windows-release/bin/`. Sem `TOGGLE_BIN_FOLDER=ON`, ele é gravado na raiz do projeto e substitui o `otclient.exe` existente.

O script [tools/build_local.cmd](tools/build_local.cmd) faz os dois passos, mas tem os caminhos do Visual Studio e do vcpkg fixos: ajuste-os para a sua máquina.

Guias: [build e testes](docs/praticas/build-e-testes.md) · [CMake](docs/building/windows-%28cmake%29.md) · [solução do Visual Studio](docs/building/windows-%28visual-studio-solution%29.md) (`vc18/otclient.sln`)

### Outras plataformas

Herdadas do projeto original; este fork é desenvolvido e testado só no Windows.

| Alvo | Referência |
|---|---|
| Linux | `cmake --preset linux-release` · [Ubuntu](docs/building/ubuntu.md) · [Debian](docs/building/debian.md) · [WSL Ubuntu](docs/building/wsl-ubuntu.md) · [WSL Debian](docs/building/wsl-debian.md) |
| macOS | `cmake --preset macos-release` |
| Android | [android/BUILDING.md](android/BUILDING.md) |
| Navegador | `Dockerfile.browser` e `Dockerfile.browser.sh` |
| Docker (Linux) | `docker build -t otclient .` |

Para reaproveitar o cache do vcpkg entre presets e worktrees, veja o [cache de build compartilhado](docs/development/shared-build-cache.md).

## Testes e CI

### Suítes offline em Lua

As telas são testadas sem servidor: a suíte abre o cliente, simula jogador e pacotes, confere o resultado e grava as capturas usadas na documentação. Há uma pasta por suíte em `tests/lua/`.

```powershell
powershell -File tools\run_lua_tests.ps1 -Suite forge
```

Precisa de um `otclient.exe` compilado na raiz. Os arquivos de configuração do usuário são copiados antes e restaurados depois.

### Testes em C++

Usam GoogleTest e cobrem mapa, OTML, codificação de texto e estilos de interface:

```powershell
cmake --preset windows-tests
```

```powershell
cmake --build --preset windows-tests
```

```powershell
ctest --test-dir build/windows-tests --output-on-failure
```

### CI

Os workflows de `.github/workflows/` vêm do projeto original: compilam para Windows, Linux, macOS, Android, Web e Docker, conferem a sintaxe dos arquivos Lua e rodam análise estática. As suítes offline não rodam no CI. O workflow `pages.yml`, deste fork, publica as páginas da documentação.

## Estrutura do projeto

| Caminho | Conteúdo |
|---|---|
| `src/framework/` | Motor: janela, gráficos, UI, rede, som |
| `src/client/` | Lógica do Tibia: mapa, criaturas, itens, protocolo |
| `modules/` | Módulos do cliente em Lua, OTUI e HTML |
| `mods/` | Módulos extras (bot, perfis, botões) |
| `data/` | Imagens, fontes, estilos, idiomas, partículas e assets |
| `data/styles/` | Design system: tokens e componentes `Tibia*` |
| `docs/` | Documentação em texto (`.md`) e as páginas geradas em `docs/catalogo/` |
| `tests/` | Testes em C++ e suítes offline em `tests/lua/` |
| `tools/` | Build local, gerador e verificador da documentação, execução das suítes |
| `android/`, `browser/` | Ports para Android e WebAssembly |
| `vc18/` | Solução do Visual Studio |
| `records/` | Gravações de sessão `.cam` ([como usar](records/README.md)) |

O `mods/game_bot` permite automação no cliente. Se o seu servidor não aceita bot, remova-o de `load-later` em `mods/client_mods/mods.otmod`.

## Contribuindo

- Código novo escreve direto o comportamento da 15.40, sem `if getClientVersion()`.
- Arquivo `.cpp` novo entra em `src/CMakeLists.txt` **e** em `vc18/otclient.vcxproj`.
- Binding novo de C++ para Lua também é declarado em `meta.lua`.
- `GameFeature` nova só para opção que se liga e desliga, em `src/client/const.h` **e** em `modules/gamelib/const.lua`, com o mesmo número.
- Chamadas OpenGL só na thread principal (`g_mainDispatcher`).
- Mudanças no download de assets seguem as regras do [AGENTS.md](AGENTS.md).
- Ao mudar uma tela, atualize a ficha dela; ao mudar um documento, rode `python tools/gen_catalogo.py`.
- Estilo definido em `.editorconfig`.

Problemas do cliente em geral, sem relação com as mudanças deste fork: [issues do projeto original](https://github.com/opentibiabr/otclient/issues).

## Créditos e licença

- [Lucas Giovanni](https://github.com/lucasgiovannibr): atualizações e manutenção deste fork
- [edubart/otclient](https://github.com/edubart/otclient): projeto que deu origem ao cliente
- [mehah/otclient](https://github.com/mehah/otclient) e [opentibiabr/otclient](https://github.com/opentibiabr/otclient): OTClient Redemption, base deste fork, com [seus contribuidores](https://github.com/opentibiabr/otclient/graphs/contributors)
- Comunidade no [Discord do OTClient Redemption](https://discord.gg/tUjTBZzMCy)

Distribuído sob a [licença MIT](LICENSE). Tibia é marca da CipSoft GmbH; este projeto não é afiliado à CipSoft.
