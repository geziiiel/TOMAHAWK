# ============================================================
#  TOMAHAWK v4.5 - Paso 05/13
#  WMI Repository   -   verificacion y reparacion
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['WMI Repository   -   verificacion y reparacion'] = {
        if (-not $Config.RepararWMI) { $global:PasoOmitido = $true; return }
        $salidaWmi = (winmgmt /verifyrepository 2>&1 | Out-String).Trim()
        Write-Output $salidaWmi
        if ($salidaWmi -match "inconsistente|inconsistent") {
            Write-Output "Reparando repositorio WMI (puede tardar)..."
            "Y" | winmgmt /salvagerepository
            if ($global:LASTEXITCODE -ne 0) { throw "salvagerepository fallo (codigo $global:LASTEXITCODE)" }
            $global:PasoNota = "repositorio reparado"
        }
        else {
            $global:PasoNota = "repositorio consistente"
        }
    }
