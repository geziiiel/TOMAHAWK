# ============================================================
#  TOMAHAWK v4.5 - Paso 04/13
#  SFC   -   reparacion de archivos del sistema
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['SFC   -   reparacion de archivos del sistema'] = {
        # captura la salida: sfc devuelve exit 0 aunque no pueda reparar,
        # asi que el resultado real hay que leerlo del texto
        $buf = New-Object System.Text.StringBuilder
        sfc /scannow 2>&1 | ForEach-Object {
            [void]$buf.AppendLine("$_")
            Write-Output "$_"
        }
        $salida = $buf.ToString()

        if ($salida -match '(?i)(no\s+(se\s+)?pud\w*\s+reparar|unable to fix)') {
            throw "SFC encontro archivos corruptos y no pudo repararlos (ver log)"
        }
        elseif ($salida -match '(?i)(repar[oó].*(exito|éxito)|repaired successfully|successfully repaired)') {
            $global:PasoNota = "archivos corruptos reparados"
        }
        elseif ($salida -match '(?i)(did not find any integrity|no se encontraron violaciones|no encontraron violaciones)') {
            $global:PasoNota = "sin violaciones de integridad"
        }
        else {
            $global:PasoNota = "comprobacion finalizada"
        }
    }
