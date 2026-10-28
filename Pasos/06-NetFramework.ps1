# ============================================================
#  TOMAHAWK v4.5 - Paso 06/13
#  .NET Framework   -   diagnostico y habilitado
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['.NET Framework   -   diagnostico y habilitado'] = {
        $fx3 = Get-WindowsOptionalFeature -Online -FeatureName NetFx3 -ErrorAction Stop
        Write-Output ("NetFx3: {0}" -f $fx3.State)
        if ($fx3.State -eq 'Disabled') {
            Enable-WindowsOptionalFeature -Online -FeatureName NetFx3 -All -NoRestart -ErrorAction Stop | Out-Null
            $fx3 = Get-WindowsOptionalFeature -Online -FeatureName NetFx3 -ErrorAction Stop
            if ($fx3.State -eq 'Disabled') { throw "no se pudo habilitar NetFx3" }
            $global:PasoNota = "NetFx3 habilitado"
        }
        else {
            $global:PasoNota = "NetFx3 correcto"
        }
        $net4 = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" -ErrorAction SilentlyContinue
        if (-not $net4) { throw ".NET Framework 4.x no detectado" }
        Write-Output ("NetFx4 Release: {0}" -f $net4.Release)
    }
