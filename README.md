<h1>
  <img src="data/images/clienticon.png" width="32" alt=""/>
  OTClient - Redemption
</h1>

Cliente alternativo de Tibia para OTServ. O motor é escrito em **C++20** (`src/`), as telas e regras de interface em **Lua** (`modules/`, `mods/`) e os assets ficam em `data/`.

Este repositório é um fork de [opentibiabr/otclient](https://github.com/opentibiabr/otclient), voltado para um servidor [Canary](https://github.com/opentibiabr/canary) no protocolo **15.25**, com as janelas do jogo refeitas para se aproximarem do cliente oficial.

As atualizações deste fork são feitas e mantidas por **Lucas Giovanni** ([@lucasgiovannibr](https://github.com/lucasgiovannibr)). A base do cliente é obra do projeto original e de seus contribuidores (veja [Créditos e licença](#créditos-e-licença)).

## Sumário

- [Destaques deste fork](#destaques-deste-fork)
- [Começo rápido](#começo-rápido)
- [Configuração](#configuração)
- [Versões suportadas](#versões-suportadas)
- [Compilação](#compilação)
- [Testes e CI](#testes-e-ci)
- [Estrutura do projeto](#estrutura-do-projeto)
- [Documentação](#documentação)
- [Contribuindo](#contribuindo)
- [Créditos e licença](#créditos-e-licença)

## Destaques deste fork

### Telas refeitas ou revisadas

| Área | O que há |
|---|---|
| Tela de login | Painel inferior (Boosted, Store Mount, Event Schedule) e dicas, alimentados por um serviço web |
| Tela principal | Barra de status personalizável (topo, rodapé e laterais), action bars com multi-action, modos de redimensionamento, lag e FPS sobre o mapa |
| Chat | Abas, menus de contexto, Open Channel, Ignore List e Whitelist |
| Personagem | Skills, Customise Character (com presets), Spell List, VIP |
| Combate | Battle List, Party List, Analyser com Boss Cooldowns |
| Itens e comércio | Containers (com ordenação), Search Locker do depot, Stash, Manage Containers, Store, menus de clique direito e janela de inspect |
| Sistemas | Cyclopedia (Items, Bestiary, Charms, Bosstiary, Boss Slots, Map, Houses, Character, Magical Archive), Prey, Task Board e Kill Tracker, Exaltation Forge, Imbuement, Weapon Proficiency, Blessings, Quest Log, Highscores, Social |

O comportamento de cada módulo, inclusive o que ainda não funciona, está no [catálogo de módulos](docs/referencia/catalogo-modulos.md).

### Recursos do motor

- Scripts Lua para toda a interface, com módulos independentes que podem ser recarregados
- Interface em OTUI (sintaxe parecida com CSS) ou em HTML/CSS
- Renderização em várias threads, com OpenGL e opção de build DirectX no Windows
- Shaders, partículas, efeitos anexados (aura, asas) e sistema de som
- Download automático de assets para versões 12.81 ou mais novas
- HTTP, HTTPS e WebSocket
- Terminal Lua dentro do jogo e interface em vários idiomas (de, en, es, pl, pt, sv)
- Ports para Android e navegador (WebAssembly), herdados do projeto original

### Integração com o servidor

A maior parte funciona com um Canary comum. Alguns pontos dependem do servidor:

- **Ordenação de containers pelo servidor** e algumas correções do Team Finder usam alterações feitas em um [fork do Canary](https://github.com/lucasgiovannibr/canary). Sem elas, a ordenação é feita pelo próprio cliente, com limitações.
- **Imagens da Store** vêm apenas do endereço que o servidor envia no login (`coinImagesURL` no `config.lua` dele).
- **Painel do login e dicas** precisam de um site que responda aos endereços de `Services` no [init.lua](init.lua).
- **Só interface:** Friend List, Invitations, Search, Friends Config e Display Badge, na janela Social, não são implementados pelo Canary.
- **Denúncias** (Report Name, Report Bot/Macro) são descartadas pelo Canary enquanto ele não tratar o pacote `0xF2`.

## Começo rápido

1. Clone o repositório:

   ```powershell
   git clone https://github.com/lucasgiovannibr/otclient.git
   ```

2. [Compile o cliente](#compilação). O repositório não inclui executável.
3. Aponte o cliente para o seu servidor no [init.lua](init.lua) (veja [Configuração](#configuração)).
4. Execute o `otclient` na pasta que contém o `init.lua`.
5. No primeiro login, para versões 12.81 ou mais novas, aceite o download dos assets.

Mudanças apenas em Lua, OTUI, HTML, CSS ou imagens **não exigem recompilar**: reinicie o cliente ou recarregue o módulo.

## Configuração

### Servidores

`Servers_init`, no [init.lua](init.lua), lista os servidores. A chave é o host ou a URL de login:

```lua
Servers_init = {
    ["http://127.0.0.1:8000/api/login"] = {
        port = 7175,
        protocol = 1525,
        httpLogin = true,
        useAuthenticator = false
    }
}
```

- Com **uma** entrada, a tela de login esconde host, porta e versão.
- Para versões 12.81 ou mais novas, qualquer porta diferente de `7171` usa **login HTTP**; a porta `7171` usa sempre o login TCP.
- Um servidor já salvo nas preferências do usuário tem prioridade sobre a lista.

Os valores que vêm no repositório apontam para um ambiente local de desenvolvimento. Troque-os antes de distribuir o cliente.

### Serviços

`Services`, no mesmo arquivo, define os endereços opcionais:

| Chave | Uso |
|---|---|
| `status` | Dados do painel inferior da tela de login |
| `hints` | Dicas exibidas na tela de login |
| `getCoinsUrl` | Página de compra de coins |
| `clientAssets` | Download automático de assets ([detalhes](docs/client-assets-auto-install.md)) |
| `updater` | Atualização automática do cliente (desligada por padrão) |
| `createAccount`, `websites` | Criação de conta e recuperação de senha (desligadas por padrão) |

### Assets

| Versão | Onde ficam |
|---|---|
| Anterior a 12.81 | `data/things/<versão>/Tibia.dat` e `Tibia.spr` (copiados manualmente) |
| 12.81 ou mais nova | `data/things/<versão>/` e `data/sounds/<versão>/` (baixados pelo cliente) |

Os assets do jogo não são versionados neste repositório.

### Outros arquivos

| Arquivo | Para quê |
|---|---|
| `data/setup.otml` | Parâmetros do jogo (viewport, tempos, fontes) |
| `config.ini` | Atlas gráfico e fontes |
| `otclientrc.lua` | Código próprio executado ao final do boot |
| `src/framework/config.h` | Opções de compilação (criptografia, Discord RPC) |

## Versões suportadas

O cliente aceita protocolos de **7.40 a 15.25**; a lista completa está em `supportedClients`, em [modules/gamelib/game.lua](modules/gamelib/game.lua). O desenvolvimento e os testes deste fork se concentram no **Canary 15.25**. Versões antigas vêm do projeto original e não são verificadas aqui.

Para protocolos abaixo de 8.60, se o andar engasgar ou os itens animarem rápido demais, ajuste `force-new-walking-formula` e `item-ticks-per-frame` em `data/setup.otml`.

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

Guias: [CMake](docs/building/windows-%28cmake%29.md) · [solução do Visual Studio](docs/building/windows-%28visual-studio-solution%29.md) (`vc18/otclient.sln`)

### Linux e macOS

```bash
cmake --preset linux-release    # ou macos-release
cmake --build --preset linux-release
```

Guias: [Ubuntu](docs/building/ubuntu.md) · [Debian](docs/building/debian.md) · [WSL Ubuntu](docs/building/wsl-ubuntu.md) · [WSL Debian](docs/building/wsl-debian.md)

### Android, Web e Docker

| Alvo | Referência |
|---|---|
| Android | [android/BUILDING.md](android/BUILDING.md) |
| Navegador | `Dockerfile.browser` e `Dockerfile.browser.sh` |
| Docker (Linux) | `docker build -t otclient .` |

Para reaproveitar o cache do vcpkg entre presets, worktrees e forks, veja o [cache de build compartilhado](docs/development/shared-build-cache.md).

## Testes e CI

Os testes em C++ usam GoogleTest:

```powershell
cmake --preset windows-tests
```

```powershell
cmake --build --preset windows-tests
```

```powershell
ctest --test-dir build/windows-tests --output-on-failure
```

A cobertura é pequena (mapa, OTML, codificação de texto e estilos de interface) e não há testes de Lua. O CI em `.github/workflows/` compila para Windows, Linux, macOS, Android, Web e Docker, confere a sintaxe dos arquivos Lua e roda análise estática.

## Estrutura do projeto

| Caminho | Conteúdo |
|---|---|
| `src/framework/` | Motor: janela, gráficos, UI, rede, som |
| `src/client/` | Lógica do Tibia: mapa, criaturas, itens, protocolo |
| `modules/` | Módulos oficiais em Lua, OTUI e HTML |
| `mods/` | Módulos extras (bot, perfis, botões) |
| `data/` | Imagens, fontes, estilos, idiomas, partículas e assets |
| `tests/` | Testes em C++ |
| `tools/` | Scripts auxiliares e API PHP de updater e status |
| `android/`, `browser/` | Ports para Android e WebAssembly |
| `vc18/` | Solução do Visual Studio |
| `records/` | Gravações de sessão `.cam` ([como usar](records/README.md)) |

O `mods/game_bot` permite automação no cliente. Se o seu servidor não aceita bot, remova-o de `load-later` em `mods/client_mods/mods.otmod`.

## Documentação

| Assunto | Documento |
|---|---|
| Arquitetura, boot e threads | [arquitetura](docs/referencia/arquitetura.md) |
| Motor C++ | [framework-cpp](docs/referencia/framework-cpp.md) |
| Mapa, criaturas e itens | [cliente-cpp](docs/referencia/cliente-cpp.md) |
| Login, pacotes e features | [protocolo-rede](docs/referencia/protocolo-rede.md) |
| Módulos Lua e bindings | [lua-e-modulos](docs/referencia/lua-e-modulos.md) |
| Interface (OTUI, HTML/CSS) | [interface](docs/referencia/interface.md) |
| Catálogo de módulos | [catalogo-modulos](docs/referencia/catalogo-modulos.md) |
| Assets e configurações | [assets-e-dados](docs/referencia/assets-e-dados.md) |
| Compilação, testes e CI | [build-e-testes](docs/praticas/build-e-testes.md) |
| Receitas para novas funcionalidades | [receitas](docs/praticas/receitas.md) |
| Padrões, decisões e armadilhas | [padroes-e-armadilhas](docs/praticas/padroes-e-armadilhas.md) |
| Design visual | [design-visual](docs/praticas/design-visual.md) |

O índice completo (referência, práticas, funcionalidades e estado do projeto) está em [docs/README.md](docs/README.md). Também há [skills](docs/skills/README.md) com regras e checklists já testados, e o [CHANGELOG](CHANGELOG.md) do projeto original.

## Contribuindo

- Arquivo `.cpp` novo entra em `src/CMakeLists.txt` **e** em `vc18/otclient.vcxproj`.
- Binding novo de C++ para Lua também é declarado em `meta.lua`.
- `GameFeature` nova entra em `src/client/const.h` **e** em `modules/gamelib/const.lua`, com o mesmo número.
- Chamadas OpenGL só na thread principal (`g_mainDispatcher`).
- Mudanças no download de assets seguem as regras do [AGENTS.md](AGENTS.md).
- Estilo definido em `.editorconfig`.
- Ao mudar algo que o guia descreve, atualize o guia na mesma tarefa.

Problemas deste fork: [issues](https://github.com/lucasgiovannibr/otclient/issues). Problemas do cliente em geral: [issues do projeto original](https://github.com/opentibiabr/otclient/issues).

## Créditos e licença

- [Lucas Giovanni](https://github.com/lucasgiovannibr): atualizações e manutenção deste fork
- [edubart/otclient](https://github.com/edubart/otclient): projeto que deu origem ao cliente
- [mehah/otclient](https://github.com/mehah/otclient) e [opentibiabr/otclient](https://github.com/opentibiabr/otclient): OTClient Redemption, base deste fork, com [seus contribuidores](https://github.com/opentibiabr/otclient/graphs/contributors)
- Comunidade no [Discord do OTClient Redemption](https://discord.gg/tUjTBZzMCy)

Distribuído sob a [licença MIT](LICENSE). Tibia é marca da CipSoft GmbH; este projeto não é afiliado à CipSoft.
