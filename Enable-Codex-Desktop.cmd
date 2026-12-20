@echo off
setlocal
cd /d "%~dp0"
echo BioModel-MATLAB - enable for this project only
echo Adds .codex\config.toml and .agents\skills under "%CD%".
echo Existing files with different contents will not be overwritten.
node "%~dp0codex\desktop.mjs"
if errorlevel 1 (
  echo Activation did not finish. Start-Codex.cmd works without this setup.
  pause
  exit /b 1
)
echo Open this project in a fresh Codex session. Review project trust if asked.
pause
