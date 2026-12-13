---
name: otclient-canary-local
description: Servidor Canary local 15.40: build feita neste PC (D:\canary-build-compilar.cmd, sem GitHub Actions), como trocar o canary.exe com backup e conferência de protocolo, backups dos arquivos alterados, nunca enviar ao oficial. Use ao alterar o servidor, compilar, trocar o executável ou conferir a versão.
---

> Cópia de `docs/skills/otclient-canary-local.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: servidor Canary local (build e instalação)

## Objetivo e escopo

Usar quando a tarefa altera o servidor Canary, pede para compilar ou trocar o `canary.exe`, ou precisa saber
em que versão o servidor está. Complementa `otclient-servidor-cliente` (que cobre o caminho dos pacotes).

## Quando NÃO usar

- Para como o pacote chega do servidor ao Lua, ou onde um dado nasce: `otclient-servidor-cliente`.
- Para compilar ou instalar o **cliente** (`otclient.exe`): `otclient-renderizacao-cpp` e `docs/praticas/build-e-testes.md`.
- Para tela que só consome dados já disponíveis: nenhuma mudança no servidor é necessária.

## Estado fixo

- Servidor: `D:\OT SERVER\meu-server\canary\canary-main` (desde 2026-12; a pasta antiga
  `D:\OT SERVER\CANARY SERVER\canary-main` não existe mais), protocolo **15.40**; o cliente entra com **1540**
  (o 1525 não entra mais). O log mostra "Allowed client protocols: 15.40, 10x and 8.6".
- O código-fonte que vale é o `src` dessa pasta. Ela tem git (`origin` = fork, branch `main` de 2026-11-05), mas o
  `git status` mostra milhares de arquivos só por fim de linha: não commitar dali. Commits vão pelo clone
  `D:\canary-fork\canary` (branch `main`, o único do fork), copiando só os arquivos mudados. Ao mudar um arquivo do
  servidor, deixar os dois iguais.
- O servidor é **só lido** por padrão; alterar apenas quando o usuário pedir.

## Build local (padrão)

- A build do servidor é feita **neste PC**: não enviar ao fork nem usar o GitHub Actions para compilar, salvo
  pedido explícito do usuário.
- Ferramentas: Visual Studio 2026 Community + vcpkg em `D:\vcpkg`.
- Script: `D:\canary-build-compilar.cmd` (compila o `src` da pasta do servidor). Saída:
  `D:\canary-build\bin\canary.exe` (e o `.pdb`). Se o CMake reclamar que o cache é de outra fonte, renomear
  `D:\canary-build\CMakeCache.txt` e rodar de novo.
  Sem `-DTOGGLE_BIN_FOLDER=ON` o CMake grava o exe na pasta do servidor e falha com o servidor aberto
  (LNK1104). A 1ª compilação leva 30 a 60 min; as seguintes, minutos.
- O usuário compila e informa o caminho do resultado; confirmar o caminho antes de usá-lo.
- Passo a passo e detalhes: `docs/projeto/ambiente-local.md` (seção "Compilar o servidor Canary neste computador").

## Trocar o `canary.exe`

1. Pedir ok ao usuário e conferir que o **servidor está fechado**.
2. Comparar a versão de protocolo do exe atual com a do novo (já houve falha de login por trocar sem conferir).
3. Backup do exe e do `.pdb` atuais em `backup-exe/<data>-<motivo>/` (pasta do servidor).
4. Copiar o novo e subir o servidor; conferir no log: versão do protocolo, "Weapon proficiencies loaded!" e
   avisos de magia ou script não encontrado.

## Alterar arquivos do servidor

- Guardar os originais antes: `D:\OT SERVER\backup\<assunto>-<data>\` (ou `backup-exe/` para executáveis).
- Nunca enviar `config.lua`, chaves ou dados a repositório algum.
- Nunca enviar nada ao repositório oficial `opentibiabr/canary` (nem `mehah/otclient`); só ao fork do
  usuário e só quando ele pedir.
- Senhas ou contas de teste que o usuário passar em chat: não gravar em arquivo nem memória, não repetir.
- Antes de dizer que algo funciona no servidor: compilar, subir e olhar o log. "Só checado de sintaxe" deve
  ser dito como tal.

## Checklist

- [ ] Versão de protocolo conferida antes de trocar o exe
- [ ] Servidor fechado e backup feito em `backup-exe`
- [ ] Originais dos arquivos alterados guardados em `D:\OT SERVER\backup`
- [ ] Log do servidor lido depois de subir
- [ ] Resultado informado como testado em jogo, testado offline ou só sintaxe
