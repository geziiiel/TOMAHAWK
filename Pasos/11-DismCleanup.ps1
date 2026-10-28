# ============================================================
#  TOMAHAWK v4.5 - Paso 11/13
#  DISM Cleanup   -   limpieza profunda (/ResetBase)
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['DISM Cleanup   -   limpieza profunda (/ResetBase)'] = {
        if (-not $Config.ResetBase) { $global:PasoOmitido = $true; return }
        DISM /Online /Cleanup-Image /StartComponentCleanup /ResetBase
        if ($global:LASTEXITCODE -eq 0) { $global:PasoNota = "espacio recuperado" }
    }
