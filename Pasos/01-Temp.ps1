# ============================================================
#  TOMAHAWK v4.5 - Paso 01/13
#  TEMP   -   limpieza de temporales antiguos
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['TEMP   -   limpieza de temporales antiguos'] = {
        if (-not $Config.LimpiarTemporales) { $global:PasoOmitido = $true; return }

        # solo lo de mas de 7 dias: lo reciente puede estar en uso y
        # ademas lo recien escrito casi nunca es basura. Va al principio
        # para que DISM/SFC tengan mas espacio libre por delante.
        $corte = (Get-Date).AddDays(-7)
        $total = 0
        $bytes = 0L
        $enUso = 0

        $raices = @($env:TEMP, (Join-Path $env:SystemRoot 'Temp')) |
            Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique

        foreach ($raiz in $raices) {
            Write-Output "Carpeta: $raiz"
            $todo = @(Get-ChildItem $raiz -Recurse -Force -ErrorAction SilentlyContinue)

            foreach ($f in @($todo | Where-Object { -not $_.PSIsContainer -and $_.LastWriteTime -lt $corte })) {
                try {
                    Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop
                    $total++
                    $bytes += $f.Length
                }
                catch { $enUso++ }
            }

            # carpetas vacias que hayan quedado: se comprueba que no
            # tenga hijos ANTES de borrar, porque en PS 5.1 un
            # Remove-Item sin -Recurse sobre una carpeta con contenido
            # lanza un dialogo de confirmacion que el host no interactivo
            # registra como error en el log
            $dirs = @($todo | Where-Object { $_.PSIsContainer } |
                Sort-Object { $_.FullName.Length } -Descending)
            foreach ($d in $dirs) {
                $hijos = @(Get-ChildItem -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue)
                if ($hijos.Count -eq 0) {
                    Remove-Item -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue
                }
            }
        }

        if ($total -eq 0) {
            $global:PasoNota = "sin temporales antiguos"
        }
        else {
            $nota = ("{0} archivo(s), {1} MB liberados" -f $total, [math]::Round($bytes / 1MB, 1))
            if ($enUso -gt 0) { $nota += (" ({0} en uso)" -f $enUso) }
            $global:PasoNota = $nota
        }
    }
