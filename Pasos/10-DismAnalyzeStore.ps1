# ============================================================
#  TOMAHAWK v4.5 - Paso 10/13
#  DISM AnalyzeStore   -   analisis del almacen
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['DISM AnalyzeStore   -   analisis del almacen'] = {
        DISM /Online /Cleanup-Image /AnalyzeComponentStore
        $global:PasoNota = "analisis del almacen completado"
    }
