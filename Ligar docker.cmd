@echo off
chcp 65001 >nul
cd /d "%~dp0"
docker start rf4-server-single
if errorlevel 1 (
  echo Nao consegui iniciar o container rf4-server-single.
  echo Abra o Docker Desktop e tente de novo.
  echo.
  pause
  exit /b 1
)
echo Container ligado.
echo Admin: http://127.0.0.1:8080/
start "" http://127.0.0.1:8080/
echo.
pause
