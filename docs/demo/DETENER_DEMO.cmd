@echo off
setlocal
title GRWU - Detener demo
rem Detiene solo la instancia de MySQL de la demo (3307).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0detener-demo.ps1" %*
echo.
pause
