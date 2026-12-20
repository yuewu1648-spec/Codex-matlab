@echo off
setlocal
cd /d "%~dp0"
node "%~dp0codex\launch.mjs" %*
if errorlevel 1 (
  echo Codex startup or verification failed. See the message above.
  if "%~1"=="" pause
  exit /b 1
)
exit /b 0
