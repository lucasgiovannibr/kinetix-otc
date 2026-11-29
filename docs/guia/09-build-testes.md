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

Nesta máquina use `tools/build_local.cmd` (ver `11-ambiente-local.md`).

### Solução Visual Studio

`vc18/otclient.sln`, configurações `Debug`, `OpenGL`, `DirectX` (Win32 e x64).

### Atenção

Arquivos `.cpp`/`.h` novos precisam entrar em `src/CMakeLists.txt` **e** `vc18/otclient.vcxproj`. A build usa unity build e precompiled header: um `#include` esquecido pode passar localmente e quebrar em outra configuração.

## Outras plataformas

- Linux: `docs/building/ubuntu.md`, `debian.md`, `wsl-*.md`
- Android: `android/BUILDING.md`
- Web: `Dockerfile.browser`
- Docker: `Dockerfile`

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

Cobertura atual é pequena: `tests/map` (spectators), `tests/otml` (aliases), `tests/stdext` (codificação), `tests/ui` (nomes de estilo por dispositivo). Não há testes de Lua.

## CI (`.github/workflows/`)

- Build para Windows, Linux, macOS, Android, Web e Docker
- Sintaxe Lua: `luajit -b` em todos os `.lua` de `data/`, `modules/`, `mods/`
- reviewdog: cppcheck, luacheck, xmllint (`.reviewdog.yml`)

## Estilo

- `.editorconfig`: 4 espaços em C++ e Lua; OTML/OTUI com 2.
- C++20 (MSVC); GCC/Clang usam C++23.
- Nomes: classes `PascalCase`, métodos `camelCase`, membros `m_`, globais `g_`, ponteiros `XxxPtr`.
