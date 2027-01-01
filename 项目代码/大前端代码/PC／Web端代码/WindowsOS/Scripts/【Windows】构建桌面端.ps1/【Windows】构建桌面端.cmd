@echo off
setlocal DisableDelayedExpansion
set "jobs_script=%~dpn0.ps1"
set "jobs_engine=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if defined PROCESSOR_ARCHITEW6432 if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "jobs_engine=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%jobs_script%" goto missing
if exist "%jobs_script%\" goto missing
if not exist "%jobs_engine%" goto missing
"%jobs_engine%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%jobs_script%" %*
set "jobs_code=%errorlevel%"
endlocal & exit /b %jobs_code%
:missing
>&2 echo Missing Windows PowerShell or packaged build script.
endlocal & exit /b 1
