# ============================================================
#  TOMAHAWK v4.5 - Paso 03/13
#  DISM Restore   -   reparacion de imagen
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['DISM Restore   -   reparacion de imagen'] = {
        # Solo dos fases: ScanHealth se elimino (ahorro de 30-60 s). Su
        # resultado nunca se leia (solo se comprueba el codigo de la fase
        # final) y RestoreHealth escanea de todas formas antes de reparar.
        Write-Output "Fase 1/2: CheckHealth"
        DISM /Online /Cleanup-Image /CheckHealth
        Write-Output "Fase 2/2: RestoreHealth"
        DISM /Online /Cleanup-Image /RestoreHealth
        if ($global:LASTEXITCODE -ne 0) { throw "RestoreHealth fallo (codigo $global:LASTEXITCODE)" }
        $global:PasoNota = "imagen verificada y reparada"
    }
