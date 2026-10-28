# ============================================================
#  TOMAHAWK v4.5 - Paso 09/13
#  SERVICIOS   -   reinicio de criticos
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['SERVICIOS   -   reinicio de criticos'] = {
        # BITS/wuauserv/cryptsvc son Windows Update y Spooler es la
        # impresion: si estan parados o caidos, el resto de pasos no
        # sirven de mucho. Solo se toca lo que no este en marcha.
        $criticos   = @('BITS', 'wuauserv', 'cryptsvc', 'Spooler')
        $reiniciados = @()
        $fallidos     = @()

        foreach ($n in $criticos) {
            $svc = Get-Service -Name $n -ErrorAction SilentlyContinue
            if (-not $svc) {
                Write-Output "servicio $n no encontrado (omitido)"
                continue
            }
            Write-Output ("{0}: {1}  |  inicio: {2}" -f $n, $svc.Status, $svc.StartType)
            if ($svc.Status -eq 'Running') { continue }

            try {
                Start-Service -Name $n -ErrorAction Stop
                $svc.WaitForStatus('Running', (New-TimeSpan -Seconds 15))
                $reiniciados += $n
                Write-Output ("{0} -> Running" -f $n)
            }
            catch {
                $fallidos += $n
                Write-Output ("{0}: no se pudo iniciar ({1})" -f $n, $_.Exception.Message)
            }
        }

        if ($fallidos.Count -gt 0) {
            $global:PasoEstado = "AVISO"
            $global:PasoNota   = ("no se pudo iniciar: {0}" -f ($fallidos -join " "))
        }
        elseif ($reiniciados.Count -gt 0) {
            $global:PasoNota = ("servicios reiniciados: {0}" -f ($reiniciados -join " "))
        }
        else {
            $global:PasoNota = "servicios criticos activos"
        }
    }
