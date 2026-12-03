@echo off
setlocal
title GRWU - Iniciar demo
rem Levanta una segunda instancia de MySQL 8 en 3307 y arranca la demo contra ella.
rem No usa la clave del MySQL instalado en el PC.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0mysql-demo.ps1" %*
set "CODIGO=%ERRORLEVEL%"
echo.
if not "%CODIGO%"=="0" (
    echo [GRWU] La demo termino con error %CODIGO%.
) else (
    echo [GRWU] Demo lista. Cierra esta ventana cuando termines.
)
pause
exit /b %CODIGO%
