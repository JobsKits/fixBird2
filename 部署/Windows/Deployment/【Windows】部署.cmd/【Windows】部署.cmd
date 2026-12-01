@echo off
rem Compatibility entry: use the same packaged implementation and system host checks.
setlocal DisableDelayedExpansion
set "shortcut_target=%~dp0..\%~n0.ps1\%~n0.ps1"
if not exist "%shortcut_target%" goto shortcut_missing
set "shortcut_engine=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if defined PROCESSOR_ARCHITEW6432 if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "shortcut_engine=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%shortcut_engine%" goto shortcut_host_missing
"%shortcut_engine%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%shortcut_target%" %*
set "deploy_exit=%errorlevel%"
if "%~1"=="" if not "%deploy_exit%"=="0" pause
endlocal & exit /b %deploy_exit%
:shortcut_missing
>&2 echo Packaged PowerShell deployment script was not found.
if "%~1"=="" pause
endlocal & exit /b 1
:shortcut_host_missing
>&2 echo Windows PowerShell was not found in the system directory.
if "%~1"=="" pause
endlocal & exit /b 1
