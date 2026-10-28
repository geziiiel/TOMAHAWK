# ============================================================
#  TOMAHAWK v4.5 - Paso 02/13
#  CHKDSK   -   escaneo de discos
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['CHKDSK   -   escaneo de discos'] = {
        # escanea todos los volumenes fijos NTFS (o solo C: si la config lo dice).
        # captura la salida mientras se transmite (para el log y para detectar
        # si encontro problemas: el /scan solo detecta, no repara)
        $volumenes = @(Get-Volume -ErrorAction SilentlyContinue |
            Where-Object { $_.DriveType -eq 'Fixed' -and $_.FileSystem -eq 'NTFS' -and $_.DriveLetter } |
            Sort-Object DriveLetter)
        if ($Config.EscanearTodosLosVolumenes -eq $false) {
            $volumenes = @($volumenes | Where-Object { $_.DriveLetter -eq 'C' })
        }
        if ($volumenes.Count -eq 0) { throw "no hay volumenes fijos NTFS que escanear" }

        $patMalo = '(?i)(found problems|se encontraron problemas|se han encontrado problemas|uncorrectable|irrecuperable)'
        $patOk   = '(?i)(no problems were found|found no problems|no se encontraron problemas|no se han encontrado problemas|no ha encontrado problemas)'
        $conErrores = @()
        $sinErrores = @()

        foreach ($v in $volumenes) {
            $l = $v.DriveLetter
            Write-Output ("=== chkdsk {0}: ===" -f "${l}:")
            $buf = New-Object System.Text.StringBuilder
            chkdsk "${l}:" /scan 2>&1 | ForEach-Object {
                [void]$buf.AppendLine("$_")
                Write-Output "$_"
            }
            $salida = $buf.ToString()
            # primero lo sano: una frase sana en espanol ("No se han
            # encontrado problemas") CONTIENE la frase mala como
            # subcadena, y el patron malo daria un falso aviso
            if ($salida -match $patOk) { $sinErrores += "${l}:" }
            elseif ($salida -match $patMalo) { $conErrores += "${l}:" }
        }

        if ($conErrores.Count -gt 0) {
            $global:PasoEstado = "AVISO"
            $global:PasoNota   = ("errores de disco en {0} (requiere chkdsk /f)" -f ($conErrores -join " "))
        }
        elseif ($sinErrores.Count -gt 0) {
            $global:PasoNota = ("sin errores de disco en {0}" -f ($sinErrores -join " "))
        }
    }
