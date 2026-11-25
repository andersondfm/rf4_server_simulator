@echo off
chcp 65001 >nul
cd /d "%~dp0"
docker stop rf4-server-single
if errorlevel 1 (
  echo Nao consegui parar o container rf4-server-single.
  echo.
  pause
  exit /b 1
)
echo Container parado.
echo.
pause
