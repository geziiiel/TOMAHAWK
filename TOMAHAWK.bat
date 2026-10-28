@echo off
rem ======================================================
rem  TOMAHAWK - lanzador
rem  - Se eleva solo (UAC) con el MISMO criterio que el
rem    script: rol Administrador. No se usa 'net session'
rem    porque falla si el servicio Server esta deshabilitado
rem    y provocaria un bucle infinito de UAC.
rem  - El .ps1 corre en una ventana PROPIA: nunca toma la
rem    consola de otra herramienta ni depende del
rem    directorio de trabajo de quien lo lance.
rem  - Si hay que elevar, la instancia elevada (/elevado)
rem    salta el chequeo y sostiene su ventana 3s mientras
rem    arranca la de resultados: nunca queda un hueco.
rem  - "%~dp0" y "%~f0" son rutas absolutas: da igual
rem    desde donde se ejecute este archivo.
rem ======================================================

if "%~1"=="/elevado" goto :lanzar

powershell -NoProfile -Command "$i=[Security.Principal.WindowsIdentity]::GetCurrent(); $p=New-Object Security.Principal.WindowsPrincipal($i); if ($p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { exit 0 } else { exit 1 }"

if %errorlevel% neq 0 (
    echo Solicitando permisos de Administrador...
    powershell -NoProfile -Command "try { Start-Process -FilePath \"%~f0\" -Verb RunAs -ErrorAction Stop -ArgumentList '/elevado' } catch { exit 99 }"
    if errorlevel 99 (
        echo.
        echo Se cancelo el permiso de Administrador: TOMAHAWK no se ejecuto.
        pause
    )
    exit /b
)

:lanzar
start "TOMAHAWK - Mantenimiento" "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoExit -ExecutionPolicy Bypass -File "%~dp0TOMAHAWK.ps1"
echo Ventana TOMAHAWK abriendose...
timeout /t 3 /nobreak >nul
