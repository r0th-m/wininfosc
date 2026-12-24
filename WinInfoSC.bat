@echo off
chcp 936 >nul 2>&1
setlocal EnableExtensions DisableDelayedExpansion
title WinInfoSC Launcher (YMH)

:: ============================================================
:: WinInfoSC thin launcher (GBK + CRLF, native commands only)
::  Design goal: run on the oldest / most damaged systems possible.
::  - No args        : UAC self-elevate (mshta runas, XP+), then start GUI
::  - With args      : forward to CLI (wininfosc.exe), must already be elevated
::  - Legacy flags   : /lite -> --profile lite, -Hash/--hash -> --profile strict
::  - NT >= 10.0     : win10+ build (bin\win10+ or package root or target\release)
::  - NT 6.1 - 9.x   : win7 build (bin\win7 or win7), fallback to legacy if absent
::  - NT <= 6.0 / x86: WinInfoSC-Legacy.bat
::  - Version source : kernel-written NT registry values + set /a hex parse
::                     (no ProductName, no PowerShell, no WMI; Safe Mode OK)
:: ============================================================

set "ROOT=%~dp0"
set "PATH=%SYSTEMROOT%\system32;%SYSTEMROOT%;%PATH%"

if /I "%~1"=="--legacy" goto :run_legacy_shift
if /I "%~1"=="/legacy" goto :run_legacy_shift

:: 1. No-args -> GUI (GUI itself handles native UAC); args -> CLI (admin check below)
:check_nt
set "NT_MAJOR=0"
set "NT_MINOR=0"

:: 2. Real NT version from kernel-written registry values (no ProductName)
::    Win10+ exposes CurrentMajorVersionNumber / CurrentMinorVersionNumber as REG_DWORD hex (e.g. 0xa).
::    NT 6.x exposes CurrentVersion as "6.1" / "6.2" / "6.3" / "6.0" (stays 6.3 on Win10).
for /f "tokens=3" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentMajorVersionNumber 2^>^&1 ^| findstr /I "REG_DWORD"') do (
    set /a NT_MAJOR=%%A >nul 2>&1
)
if not "%NT_MAJOR%"=="0" goto :read_minor
for /f "tokens=3" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentVersion 2^>^&1 ^| findstr /I "REG_SZ"') do (
    for /f "tokens=1,2 delims=." %%B in ("%%A") do (
        set /a NT_MAJOR=%%B >nul 2>&1
        set /a NT_MINOR=%%C >nul 2>&1
    )
)
goto :after_nt

:read_minor
for /f "tokens=3" %%A in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentMinorVersionNumber 2^>^&1 ^| findstr /I "REG_DWORD"') do (
    set /a NT_MINOR=%%A >nul 2>&1
)

:after_nt
if not "%NT_MAJOR%"=="0" goto :arch
echo [!] 无法读取 NT 版本（reg.exe 缺失？），转入 legacy 兼容模式。
goto :run_legacy

:arch
:: 3. Detect OS architecture from environment
set "ARCH=x86"
if defined PROCESSOR_ARCHITEW6432 set "ARCH=x64"
if /I "%PROCESSOR_ARCHITECTURE%"=="AMD64" set "ARCH=x64"
if /I "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "ARCH=arm64"

echo [*] NT %NT_MAJOR%.%NT_MINOR% ^| %ARCH%

if "%ARCH%"=="x86" (
    echo [*] 当前 x86 构建尚未发布，转入 legacy 兼容模式。
    goto :run_legacy
)

set "FAMILY="
if %NT_MAJOR% GEQ 10 set "FAMILY=win10+"
if "%NT_MAJOR%"=="6" if %NT_MINOR% GEQ 1 if %NT_MINOR% LEQ 9 set "FAMILY=win7"
if "%NT_MAJOR%"=="7" set "FAMILY=win7"
if "%NT_MAJOR%"=="8" set "FAMILY=win7"
if "%NT_MAJOR%"=="9" set "FAMILY=win7"

if defined FAMILY goto :find_bin
echo [*] NT %NT_MAJOR%.%NT_MINOR% 低于 Rust 构建族要求（NT 6.1+），转入 legacy 兼容模式。
goto :run_legacy

:find_bin
:: 4. Locate binaries: release package layout, package root, then dev target\release (win10+ only)
set "BIN_DIR="
if exist "%ROOT%bin\%FAMILY%\wininfosc.exe" set "BIN_DIR=%ROOT%bin\%FAMILY%"
if not defined BIN_DIR if exist "%ROOT%%FAMILY%\wininfosc.exe" set "BIN_DIR=%ROOT%%FAMILY%"
if not defined BIN_DIR if exist "%ROOT%wininfosc.exe" if /I "%FAMILY%"=="win10+" set "BIN_DIR=%ROOT%"
if not defined BIN_DIR if /I "%FAMILY%"=="win10+" if exist "%ROOT%target\release\wininfosc.exe" set "BIN_DIR=%ROOT%target\release"

if defined BIN_DIR goto :dispatch
echo [*] 未找到 Rust 采集程序（%FAMILY% 族），转入纯原生采集脚本 WinInfoSC-Legacy.bat ...
goto :run_legacy

:dispatch
set "CLI_EXE=%BIN_DIR%\wininfosc.exe"
set "GUI_EXE=%BIN_DIR%\wininfosc-gui.exe"

if not "%~1"=="" goto :cli_args
if not exist "%GUI_EXE%" goto :cli_default
echo [*] 启动图形界面：%GUI_EXE%
start "" "%GUI_EXE%"
exit /b 0

:cli_default
call :check_admin_or_exit
if errorlevel 1 exit /b 1
echo [*] 未找到 GUI，启动 CLI 标准档（--profile standard）...
"%CLI_EXE%" --profile standard
exit /b %errorlevel%

:cli_args
call :check_admin_or_exit
if errorlevel 1 exit /b 1
set "MODE=%~1"
if /I "%MODE%"=="/lite" goto :cli_lite
if /I "%MODE%"=="lite" goto :cli_lite
if /I "%MODE%"=="/quick" goto :cli_quick
if /I "%MODE%"=="quick" goto :cli_quick
if /I "%MODE%"=="/strict" goto :cli_strict
if /I "%MODE%"=="strict" goto :cli_strict
if /I "%MODE%"=="-Hash" goto :cli_strict
if /I "%MODE%"=="--hash" goto :cli_strict
"%CLI_EXE%" %*
exit /b %errorlevel%

:cli_lite
shift
"%CLI_EXE%" --profile lite %*
exit /b %errorlevel%

:cli_quick
shift
"%CLI_EXE%" --profile quick %*
exit /b %errorlevel%

:cli_strict
shift
"%CLI_EXE%" --profile strict %*
exit /b %errorlevel%

:check_admin_or_exit
if not exist "%SYSTEMROOT%\system32\cacls.exe" goto :eof
>nul 2>&1 "%SYSTEMROOT%\system32\cacls.exe" "%SYSTEMROOT%\system32\config\system"
if not errorlevel 1 exit /b 0
color 0c
echo [!] 脚本/CLI 模式需要管理员权限：请先右键以管理员身份打开 cmd，再运行本命令。
exit /b 1

:run_legacy_shift
shift
:run_legacy
if exist "%ROOT%WinInfoSC-Legacy.bat" goto :call_legacy
echo [!] 缺少 WinInfoSC-Legacy.bat，无法回退。
pause
exit /b 2

:call_legacy
echo [*] 进入 legacy 批处理采集模式...
call "%ROOT%WinInfoSC-Legacy.bat" %*
exit /b %errorlevel%
