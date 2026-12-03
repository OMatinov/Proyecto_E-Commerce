@echo off
rem Lanzador para el PC de la entrega. Ejemplo con MySQL local:
rem   levantar-demo.cmd -DbUser grwu -DbPassword grwu -AdminUser root -AdminPassword "clave-root"
rem Pasa todos los argumentos al script de PowerShell. Usa -SoloBaseDatos para preparar MySQL sin levantar servicios.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0levantar-demo.ps1" %*
echo.
pause
