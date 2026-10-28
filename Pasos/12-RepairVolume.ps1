# ============================================================
#  TOMAHAWK v4.5 - Paso 12/13
#  Repair-Volume   -   escaneo de volumenes
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['Repair-Volume   -   escaneo de volumenes'] = {
        $volumenes = @(Get-Volume -ErrorAction SilentlyContinue |
            Where-Object { $_.DriveType -eq 'Fixed' -and $_.FileSystem -eq 'NTFS' -and $_.DriveLetter } |
            Sort-Object DriveLetter)
        if ($Config.EscanearTodosLosVolumenes -eq $false) {
            $volumenes = @($volumenes | Where-Object { $_.DriveLetter -eq 'C' })
        }
        if ($volumenes.Count -eq 0) { throw "no hay volumenes fijos NTFS que escanear" }

        foreach ($v in $volumenes) {
            $l = $v.DriveLetter
            Write-Output ("=== Repair-Volume {0}: ===" -f "${l}:")
            Repair-Volume -DriveLetter $l -Scan -ErrorAction Stop
        }

        # el escaneo no falla nunca: hay que preguntarle a cada volumen,
        # consultado DESPUES del escaneo
        $advertencias = @()
        foreach ($v in $volumenes) {
            $l = $v.DriveLetter
            $actual = Get-Volume -DriveLetter $l -ErrorAction SilentlyContinue
            if (-not $actual) { continue }
            Write-Output ("Salud del volumen {0}: {1}" -f "${l}:", $actual.HealthStatus)
            if ($actual.HealthStatus -eq 'Unhealthy') { throw "el volumen ${l}: reporta estado Unhealthy" }
            if ($actual.HealthStatus -eq 'Warning') { $advertencias += "${l}:" }
        }

        if ($advertencias.Count -gt 0) {
            $global:PasoEstado = "AVISO"
            $global:PasoNota   = ("advertencias en {0} (ver log)" -f ($advertencias -join " "))
        }
        else {
            $global:PasoNota = ("escaneo de {0} volumen(es) finalizado" -f $volumenes.Count)
        }
    }
