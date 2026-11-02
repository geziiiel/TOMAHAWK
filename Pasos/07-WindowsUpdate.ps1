# ============================================================
#  TOMAHAWK v4.5 - Paso 07/13
#  Windows Update   -   reset de componentes
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['Windows Update   -   reset de componentes'] = {
        if (-not $Config.ResetUpdate) { $global:PasoOmitido = $true; return }

        Write-Output "Deteniendo servicios (BITS, wuauserv, cryptsvc)..."
        Stop-Service -Name BITS, wuauserv, cryptsvc -Force -ErrorAction Stop

        # try/finally: aunque falle el rename, los servicios SIEMPRE se reinician
        try {
            if ($Config.LimpiarRespaldos) {
                Get-ChildItem $env:SystemRoot -Directory -Filter 'SoftwareDistribution.bak_*' -ErrorAction SilentlyContinue |
                    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                Get-ChildItem (Join-Path $env:SystemRoot 'System32') -Directory -Filter 'catroot2.bak_*' -ErrorAction SilentlyContinue |
                    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }

            $marca = Get-Date -Format 'yyyyMMddHHmmss'
            $sd = Join-Path $env:SystemRoot 'SoftwareDistribution'
            $cr = Join-Path $env:SystemRoot 'System32\catroot2'

            if (Test-Path $sd) { Rename-Item -Path $sd -NewName "SoftwareDistribution.bak_$marca" -ErrorAction Stop }
            if (Test-Path $cr) { Rename-Item -Path $cr -NewName "catroot2.bak_$marca" -ErrorAction Stop }
        }
        finally {
            Write-Output "Reiniciando servicios..."
            Start-Service -Name BITS, wuauserv, cryptsvc -ErrorAction SilentlyContinue
        }

        $global:PasoNota = "componentes reseteados"
    }
