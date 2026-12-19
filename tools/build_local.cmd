@echo off
rem Compila o cliente nesta maquina. Saida: ..\otclient-build\bin\otclient.exe
rem (pasta otclient-build ao lado do projeto).
rem Use "build_local.cmd fresh" para reconfigurar do zero.
setlocal
rem Sem VCPKG_ROOT definido, usa a pasta vcpkg na raiz do mesmo disco do projeto.
rem Guardado antes do vcvars64, que pode trocar VCPKG_ROOT pelo vcpkg do Visual Studio.
set "MEU_VCPKG=%VCPKG_ROOT%"
if not defined MEU_VCPKG set "MEU_VCPKG=%~d0\vcpkg"
set "PATH=%PATH%;C:\Program Files (x86)\Microsoft Visual Studio\Installer"
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat" || exit /b 1
set "VCPKG_ROOT=%MEU_VCPKG%"
cd /d "%~dp0.." || exit /b 1
set "FRESH="
if /i "%~1"=="fresh" set "FRESH=--fresh"
cmake %FRESH% --preset windows-release -B ../otclient-build -DTOGGLE_BIN_FOLDER=ON -DOPTIONS_ENABLE_IPO=OFF || exit /b 1
cmake --build ../otclient-build
