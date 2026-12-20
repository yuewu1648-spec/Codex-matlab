@echo off
setlocal DisableDelayedExpansion
chcp 65001 >nul
cd /d "%~dp0"
node "%~dp0codex\workspace.mjs" "%~1"
set "result=%errorlevel%"
pause
exit /b %result%
