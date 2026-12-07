---
tipo: pratica
status: vivo
area: build
versao: "15.40"
---

# Build, testes e CI

Para mudanças só em Lua, OTUI, HTML ou imagens **não é preciso compilar**.

## Windows

Requisitos (`docs/building/`): Visual Studio 2026 com C++, vcpkg próprio com `VCPKG_ROOT` definido.

### CMake (presets)

Rodar no "Developer PowerShell" do Visual Studio:

```powershell
cmake --preset windows-release -DTOGGLE_BIN_FOLDER=ON -DOPTIONS_ENABLE_IPO=OFF
```

```powershell
cmake --build --preset windows-release
```

Com `TOGGLE_BIN_FOLDER=ON` o executável sai em `build/windows-release/bin/`. **Sem essa opção ele é gravado na raiz e substitui o `otclient.exe`.** As duas opções são as mesmas do CI. Outros presets: `windows-debug`, `windows-release-asan`, `windows-tests`, `windows-debug-msbuild`, `linux-*`, `macos-*`.

Nesta máquina use `tools/build_local.cmd` (ver `docs/projeto/ambiente-local.md`).

### Solução Visual Studio

`vc18/otclient.sln`, configurações `Debug`, `OpenGL`, `DirectX` (Win32 e x64).

### Atenção

Arquivos `.cpp`/`.h` novos precisam entrar em `src/CMakeLists.txt` **e** `vc18/otclient.vcxproj`. A build usa unity build e precompiled header: um `#include` esquecido pode passar localmente e quebrar em outra configuração.

## Outras plataformas

- Linux: `docs/building/ubuntu.md`, `debian.md`, `wsl-*.md`
- Android: `android/BUILDING.md`
- Web: `Dockerfile.browser`
- Docker: `Dockerfile`

### Problemas já vistos nesta máquina

- `LNK1235` (`otclient_core.lib` corrompida): apagar a lib e o `.obj` recém-gerado em `otclient-build/src` e compilar de novo.
- vcpkg mais novo que o `builtin-baseline` falha ao compilar `angle`.
- Instalar o executável só com o cliente fechado, guardando o anterior em `backup-exe/<data>-<motivo>/`.

## Conferir Lua sem abrir o cliente

O CI compila cada `.lua` de `data/`, `modules/` e `mods/` com LuaJIT. Localmente:

```powershell
& "D:\OT SERVER\CLIENTES\otclient-build\vcpkg_installed\x64-windows-static-release\tools\luajit\luajit.exe" -b "modules\game_store\game_store.lua" NUL
```

Telas são verificadas pelo teste offline com capturas (skill [otclient-testes-offline](../skills/otclient-testes-offline.md)).

## Testes (GoogleTest)

```powershell
cmake --preset windows-tests
```

```powershell
cmake --build --preset windows-tests
```

```powershell
ctest --test-dir build/windows-tests --output-on-failure
```

Cobertura atual é pequena (nada cobre as telas): `tests/map` (spectators), `tests/otml` (aliases), `tests/stdext` (codificação), `tests/ui` (nomes de estilo por dispositivo). 
### Testes de Lua (Proficiência)

`tests/lua/proficiency/zz_lua_tests.lua` roda dentro do próprio cliente (LuaJIT do motor), sem servidor nem jogador:

```powershell
powershell -File toolsun_lua_tests.ps1
```

O script copia o módulo de teste para `mods/zz_lua_tests`, abre e fecha o `otclient.exe`, lê as linhas `LUATEST PASS|FAIL`
no `otclient.log`, apaga o módulo e devolve código 0 (tudo passou) ou 1. 21 casos: custos de Shape e Refine, as 184
opções válidas, o mapa do X (augment, bestiary, gerais), valores lineares do rank 0 ao 10, nome, texto e ícone de cada
opção, selo de augment (helper, cartão do Shape e linha do Options) e a imagem oficial do destaque. Novo caso: uma
função `test('nome', function() ... end)` no arquivo. Ele já achou o Terra Burst (id 262) sem nome.

Suíte `bugreport` (`-Suite bugreport`, 27 casos): o id da fala lido pelo C++ no `0xAA`, o `0x81` do Report Text
abrindo a janela, os bytes do `0xF2` (Report Statement, Report Name, Report Bot/Macro, Report Text) e a janela Edit
Text com o botão "Report Text". No fim grava a captura `wtest_textwindow.png` na pasta de dados do cliente. Os títulos são
comparados com `tr()`, porque o cliente de teste pode estar em português.
Ela também confere um **envio feito no C++** (`0x9D`): `ProtocolGame:setTestCapture(true)` guarda o que as funções
de envio escrevem em vez de mandar à conexão e `takeTestSent()` devolve os bytes.

Suíte `cyclopedia` (`-Suite cyclopedia`, 5 casos): o leitor C++ do `0xDA` tipos 13, 14 e 15 (Offence, Defence, Misc)
no formato oficial 15.40, com `ProtocolGame:parseTestBuffer`; cada pacote é seguido de outro para acusar byte a mais
ou a menos. Para testar um executável ainda não instalado: `-Exe "..\otclient-build\bin\otclient.exe"`.

## CI (`.github/workflows/`)

- Build para Windows, Linux, macOS, Android, Web e Docker
- Sintaxe Lua: `luajit -b` em todos os `.lua` de `data/`, `modules/`, `mods/`
- reviewdog: cppcheck, luacheck, xmllint (`.reviewdog.yml`)

## Estilo

- `.editorconfig`: 4 espaços em C++ e Lua; OTML/OTUI com 2.
- C++20 (MSVC); GCC/Clang usam C++23.
- Nomes: classes `PascalCase`, métodos `camelCase`, membros `m_`, globais `g_`, ponteiros `XxxPtr`.
