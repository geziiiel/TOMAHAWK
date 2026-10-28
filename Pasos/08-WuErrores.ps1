# ============================================================
#  TOMAHAWK v4.5 - Paso 08/13
#  WU Errores   -   eventos de 7 dias
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['WU Errores   -   eventos de 7 dias'] = {
        if (-not $Config.RevisarErroresWU) { $global:PasoOmitido = $true; return }

        # Historial de Windows Update: si en los ultimos 7 dias hay
        # errores repetidos, la proxima actualizacion volvera a fallar.
        # Todo el detalle va al log; en pantalla solo se ve el estado.
        $eventos = @()
        $msgError = ""
        try {
            $eventos = @(Get-WinEvent -FilterHashtable @{
                LogName   = 'Microsoft-Windows-WindowsUpdateClient/Operational'
                Level     = 1, 2
                StartTime = (Get-Date).AddDays(-7)
            } -ErrorAction Stop)
        }
        catch {
            if ($_.Exception.Message -notmatch '(?i)(no events were found|no se encontraron eventos)') {
                $msgError = $_.Exception.Message
            }
        }

        if ($msgError) {
            Write-Output ("No se pudo leer el canal de eventos de WU: {0}" -f $msgError)
            $global:PasoOmitido = $true
            return
        }

        foreach ($e in $eventos) {
            $m = (($e.Message -split "`r?`n")[0])
            if ($m.Length -gt 150) { $m = $m.Substring(0, 147) + "..." }
            Write-Output ("[{0}] ID {1}: {2}" -f $e.TimeCreated.ToString('yyyy-MM-dd HH:mm'), $e.Id, $m)
        }

        if ($eventos.Count -eq 0) {
            $global:PasoNota = "sin errores de WU en los ultimos 7 dias"
            return
        }

        $top = $eventos | Group-Object Id | Sort-Object Count -Descending | Select-Object -First 1
        $repeticiones = if ($top) { [int]$top.Count } else { 0 }
        if ($eventos.Count -ge 3 -or $repeticiones -ge 2) {
            $global:PasoEstado = "AVISO"
            $global:PasoNota   = ("{0} error(es) de WU en 7 dias (ID {1} x{2})" -f $eventos.Count, $top.Name, $repeticiones)
        }
        else {
            $global:PasoNota = ("{0} error(es) aislado(s) de WU en 7 dias (ver log)" -f $eventos.Count)
        }
    }
