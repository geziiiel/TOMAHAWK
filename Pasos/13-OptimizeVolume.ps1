# ============================================================
#  TOMAHAWK v4.5 - Paso 13/13
#  Optimize-Volume   -   TRIM y desfragmentacion
#  Clave EXACTA: la usan la consola ([n/13]), el RESUMEN y el
#  log. Cuerpo original byte a byte; lo ejecuta el motor con
#  Invoke-Async (timeout PasoTimeoutSeg) y $Config via runspace.
# ============================================================
    $Pasos['Optimize-Volume   -   TRIM y desfragmentacion'] = {
        if (-not $Config.OptimizarDiscos) { $global:PasoOmitido = $true; return }

        # va el ultimo paso: solo se optimiza un sistema con el filesystem
        # ya verificado (CHKDSK y Repair-Volume pasaron antes)
        $volumenes = @(Get-Volume -ErrorAction SilentlyContinue |
            Where-Object { $_.DriveType -eq 'Fixed' -and $_.FileSystem -eq 'NTFS' -and $_.DriveLetter } |
            Sort-Object DriveLetter)
        if ($Config.EscanearTodosLosVolumenes -eq $false) {
            $volumenes = @($volumenes | Where-Object { $_.DriveLetter -eq 'C' })
        }
        if ($volumenes.Count -eq 0) { throw "no hay volumenes fijos NTFS que optimizar" }

        # una sola consulta de discos fisicos para todo el bucle; y ojo:
        # el pipeline Get-Partition -> Get-PhysicalDisk no entrega nada
        # en PS 5.1, se busca el disco por su numero (DeviceId), el
        # mismo enlace que ya usa el paso DISCOS
        $discosFisicos = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
        $hechos = @()
        $omitidos = @()
        foreach ($v in $volumenes) {
            $l = $v.DriveLetter

            # cuidado con el medio: un volumen que no reporta salud buena
            # no se optimiza (CHKDSK y Repair-Volume ya corrieron antes y
            # si esta malo el paso 12 ya suena; aqui solo se omite)
            if ($v.HealthStatus -ne 'Healthy') {
                $omitidos += ("{0} (salud {1})" -f "${l}:", $v.HealthStatus)
                $global:PasoEstado = "AVISO"
                continue
            }

            $part = Get-Partition -DriveLetter $l -ErrorAction SilentlyContinue
            $pd = $null
            if ($part) {
                $num = [string]$part.DiskNumber
                $pd = @($discosFisicos |
                    Where-Object { [string]$_.DeviceId -eq $num }) | Select-Object -First 1
            }

            # solo SSD/NVMe y HDD se tratan de forma explicita; cualquier
            # otro tipo (Unspecified, vacio) NO se adivina como HDD
            $tipo = ''
            if ($pd) { $tipo = [string]$pd.MediaType }
            $esSsd = $false
            if ($pd) { $esSsd = ($tipo -eq 'SSD') -or ([string]$pd.BusType -eq 'NVMe') }

            if ($pd -and $esSsd) {
                Write-Output "=== TRIM (ReTrim) ${l}: SSD ==="
                Optimize-Volume -DriveLetter $l -ReTrim -ErrorAction Stop
                $hechos += ("{0} TRIM" -f "${l}:")
            }
            elseif ($pd -and $tipo -eq 'HDD') {
                Write-Output "=== desfragmentar ${l}: HDD ==="
                Optimize-Volume -DriveLetter $l -Defrag -ErrorAction Stop
                $hechos += ("{0} defrag" -f "${l}:")
            }
            else {
                # disco no identificado o de tipo ambiguo (Unspecified):
                # sin adivinar. /O es el modo automatico de Windows y lo
                # decide EL: retrim si el medio es SSD, defrag si es HDD
                Write-Output "=== optimizar ${l}: modo automatico (/O) ==="
                defrag "${l}:" /O
                if ($global:LASTEXITCODE -ne 0) { throw "defrag /O fallo en ${l}: (codigo $global:LASTEXITCODE)" }
                $hechos += ("{0} automatico" -f "${l}:")
            }
        }

        $notaOpt = ("{0} volumen(es) optimizados: {1}" -f $hechos.Count, ($hechos -join "; "))
        if ($omitidos.Count -gt 0) { $notaOpt += ("  |  omitidos: {0}" -f ($omitidos -join "; ")) }
        $global:PasoNota = $notaOpt
    }
