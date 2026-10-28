# ======================================================
#   TOMAHAWK - Diagnostico y Reparacion (la version esta en BLOQUE 0)
#   - Nombre del comando en mayusculas
#   - Barra de carga verde de bloques ANIMADA mientras trabaja
#   - Cada herramienta corre en segundo plano (runspace):
#     la consola queda libre y la barra se mueve de verdad
#   - Salida completa de cada herramienta -> solo en el LOG
#   - Detecta todos los discos (SSD/HDD/M.2) y escanea todos
#     los volumenes fijos NTFS, no solo C:
#   - Ademas: servicios criticos, temporales antiguos y
#     optimizacion de discos (TRIM/defrag)
#   - Y: errores de WU (7 dias), espacio libre antes/despues
#     en el resumen, rotacion de logs y log limpio sin lineas
#     de progreso (el ruido solo lo lleva la barra)
#   Requiere: Windows 10/11 + PowerShell 5.1 (como Admin)
# ======================================================

# ------------------------------------------------------
# BLOQUE 0 - CONFIGURACION
# ------------------------------------------------------
$Version = "4.5"

$Config = @{
    ResetBase        = $true    # StartComponentCleanup /ResetBase. IRREVERSIBLE:
                                # dejas de poder desinstalar actualizaciones ya instaladas.
    ResetUpdate      = $true    # Reset de componentes de Windows Update
    RepararWMI       = $true    # Repara el repositorio WMI solo si sale inconsistente
    LimpiarRespaldos = $true    # Borra carpetas .bak_ de ejecuciones anteriores
    LimpiarTemporales= $true    # Borra de %TEMP% lo que tenga mas de 7 dias
    EscanearTodosLosVolumenes = $true  # chkdsk y Repair-Volume sobre TODOS los volumenes
                                       # fijos NTFS (C:, D:, ...). $false = solo C:
    OptimizarDiscos  = $true    # Optimize-Volume: TRIM en SSD / desfragmentar en HDD
    RevisarErroresWU = $true    # Ultimos 7 dias de errores de Windows Update (eventos)
    MostrarSalidaBruta= $false  # $true = ver la salida completa en pantalla (modo verbose)
    PasoTimeoutSeg   = 1800   # Corta un paso que se cuelgue (segundos). 0 = sin limite.
    LogsConservar    = 30     # Rotacion de logs: conserva los N mas recientes (0 = sin rotar)
    CarpetaLogs      = (Join-Path $env:LOCALAPPDATA "Tomahawk\Logs")
}

# ------------------------------------------------------
# BLOQUE 1 - VALIDACIONES (version y Administrador)
# ------------------------------------------------------
if ($PSVersionTable.PSVersion.Major -lt 5) {
    Write-Host ""
    Write-Host "TOMAHAWK requiere PowerShell 5.1 o superior." -ForegroundColor Red
    exit 1
}

$esAdmin = ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole( `
    [Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $esAdmin) {
    Write-Host ""
    Write-Host "TOMAHAWK requiere permisos de Administrador." -ForegroundColor Red
    Write-Host "Reinicia PowerShell como Administrador e intenta de nuevo." -ForegroundColor Yellow
    Write-Host ""
    Read-Host "Presione ENTER para salir"
    exit 1
}

# Doble instancia (doble clic mientras corre otra copia): una segunda
# copia no repara nada, solo puede estorbar a las herramientas que ya
# estan trabajando. Mutex con nombre: si el proceso anterior murio,
# Windows lo libera solo y no deja nada bloqueado.
$mutexUnico = New-Object System.Threading.Mutex($false, "Local\TOMAHAWK_en_ejecucion")
$yaCorriendo = $false
try {
    $yaCorriendo = -not $mutexUnico.WaitOne(0)
}
catch [System.Threading.AbandonedMutexException] {
    $yaCorriendo = $false
}
if ($yaCorriendo) {
    Write-Host ""
    Write-Host "TOMAHAWK ya esta en ejecucion en otra ventana." -ForegroundColor Yellow
    Write-Host "Cierra esa ventana antes de abrir otra copia." -ForegroundColor Yellow
    Write-Host ""
    Read-Host "Presione ENTER para salir"
    exit 1
}

# Consolas antiguas rompen el arte ASCII con bloques Unicode
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ------------------------------------------------------
# BLOQUE 2 - CABECERA
# ------------------------------------------------------
function Show-Cabecera {
    Clear-Host
    Write-Host ""
    Write-Host "  ████████╗ ██████╗ ███╗   ███╗ █████╗ ██╗  ██╗ █████╗ ██╗    ██╗██╗  ██╗" -ForegroundColor Red
    Write-Host "  ╚══██╔══╝██╔═══██╗████╗ ████║██╔══██╗██║  ██║██╔══██╗██║    ██║██║ ██╔╝" -ForegroundColor Red
    Write-Host "     ██║   ██║   ██║██╔████╔██║███████║███████║███████║██║ █╗ ██║█████╔╝ " -ForegroundColor Red
    Write-Host "     ██║   ██║   ██║██║╚██╔╝██║██╔══██║██╔══██║██╔══██║██║███╗██║██╔═██╗ " -ForegroundColor Red
    Write-Host "     ██║   ╚██████╔╝██║ ╚═╝ ██║██║  ██║██║  ██║██║  ██║╚███╔███╔╝██║  ██╗" -ForegroundColor Red
    Write-Host "     ╚═╝    ╚═════╝ ╚═╝     ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝ ╚══╝╚══╝ ╚═╝  ╚═╝" -ForegroundColor Red
    Write-Host ""
    Write-Host "==============================================================" -ForegroundColor Yellow
    Write-Host ("        Diagnostico y Reparación  |  v{0}" -f $Version) -ForegroundColor White
    Write-Host "==============================================================" -ForegroundColor Yellow
}

# ------------------------------------------------------
# BLOQUE 3 - LOG A ARCHIVO
# ------------------------------------------------------
function Write-Log {
    param([string]$Texto)
    if ($LogActual) {
        Add-Content -LiteralPath $LogActual -Value $Texto -Encoding UTF8
    }
}

function Convertir-SalidaLog {
    # De la salida cruda deja para el log solo lo que aporta algo: la
    # barra de consola ya consumo las lineas con % (incluidos los
    # fragmentos que un programa escribe con \r, tipo "Verificando
    # 73%"). Asi el log queda legible y sin inflar la numeracion de
    # lineas de las herramientas de analisis.
    param([string]$Texto)
    if ([string]::IsNullOrWhiteSpace($Texto)) { return "" }
    $vivas = New-Object 'System.Collections.Generic.List[string]'
    foreach ($p in ($Texto -split "`r")) {
        $t = $p.Trim()
        if (-not $t) { continue }
        if ($t -match '\d{1,3}(?:[.,]\d+)?\s*%') { continue }
        $vivas.Add($t)
    }
    if ($vivas.Count -eq 0) { return "" }
    return ($vivas -join "`r`n")
}

# ------------------------------------------------------
# BLOQUE 4 - COLOR DE ESTADO Y BARRA DE CARGA
#   La barra se dibuja SIEMPRE desde el hilo principal
#   con \r, por lo que nunca pisa el nombre del comando.
# ------------------------------------------------------
function Get-ColorEstado {
    param([string]$Estado)
    switch ($Estado) {
        "OK"      { [ConsoleColor]::Green }
        "AVISO"   { [ConsoleColor]::Yellow }
        "OMITIDO" { [ConsoleColor]::DarkGray }
        default   { [ConsoleColor]::Red }
    }
}

function Get-BarraTexto {
    # Unico sitio donde se calcula la barra de 24 bloques: la usan la
    # animacion y la linea final, para que no puedan divergir.
    param([int]$Porcentaje)
    if ($Porcentaje -lt 0)   { $Porcentaje = 0 }
    if ($Porcentaje -gt 100) { $Porcentaje = 100 }
    $llenos = [int][math]::Round(24 * $Porcentaje / 100)
    return (("█" * $llenos) + ("░" * (24 - $llenos)))
}

function Write-Barra {
    param(
        [int]$Llena = 0,
        [ConsoleColor]$Color = [ConsoleColor]::Green,
        [string]$Etiqueta = "CARGA"
    )
    if ($Llena -lt 0)   { $Llena = 0 }
    if ($Llena -gt 100) { $Llena = 100 }
    $barra = Get-BarraTexto $Llena

    $anterior = [ConsoleColor]::Gray
    try { $anterior = [Console]::ForegroundColor } catch { }
    try {
        [Console]::ForegroundColor = $Color
        [Console]::Write(("`r  {0}" -f $barra))
        [Console]::ForegroundColor = [ConsoleColor]::Gray
        [Console]::Write((" {0,3}%  {1}" -f $Llena, $Etiqueta))
        [Console]::Write((" " * 8))
    }
    catch { }
    finally { try { [Console]::ForegroundColor = $anterior } catch { } }

    $global:BarraUltimo = $Llena
}

function Write-LineaFinal {
    param(
        [string]$Estado
    )

    $colorCons = Get-ColorEstado $Estado

    $pctFinal = if ($Estado -eq "FALLO") { $global:BarraUltimo } else { 100 }
    if ($null -eq $pctFinal) { $pctFinal = 0 }
    if ($pctFinal -lt 0)   { $pctFinal = 0 }
    if ($pctFinal -gt 100) { $pctFinal = 100 }
    $barra = Get-BarraTexto $pctFinal

    $anterior = [ConsoleColor]::Gray
    try { $anterior = [Console]::ForegroundColor } catch { }
    try {
        [Console]::ForegroundColor = [ConsoleColor]::Cyan
        [Console]::Write(("`r  {0}" -f $barra))
        [Console]::ForegroundColor = [ConsoleColor]::Gray
        [Console]::Write((" {0,3}%  " -f $pctFinal))
        [Console]::ForegroundColor = $colorCons
        [Console]::Write(("{0,-8}" -f $Estado))
        [Console]::ForegroundColor = [ConsoleColor]::Gray
        [Console]::Write((" " * 10))
        [Console]::WriteLine("")
    }
    catch { try { [Console]::WriteLine("") } catch { } }
    finally { try { [Console]::ForegroundColor = $anterior } catch { } }
}

# ------------------------------------------------------
# ESPACIO LIBRE (para el resumen: inicio vs fin)
# ------------------------------------------------------
function Get-EspacioLibre {
    # @{ letra = bytesLibres } de cada volumen fijo con unidad
    $mapa = @{}
    foreach ($v in (Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter })) {
        $mapa[[string]$v.DriveLetter] = [int64]$v.SizeRemaining
    }
    return $mapa
}

# ------------------------------------------------------
# BLOQUE 5 - MOTOR DE EJECUCION
#   La herramienta corre en un runspace en segundo plano.
#   Mientras trabaja, el hilo principal:
#     1. drena la salida (para el log y para detectar %)
#     2. anima la barra de carga
#   Todo lo que se dibuja en consola sale de este hilo,
#   asi que nunca se pisan lineas.
# ------------------------------------------------------
$Resultados = New-Object 'System.Collections.Generic.List[object]'

function Invoke-Async {
    param(
        [Parameter(Mandatory = $true)][ScriptBlock]$Bloque,
        [switch]$Animar
    )

    $resultado = [pscustomobject]@{
        Salida        = New-Object 'System.Collections.Generic.List[string]'
        Codigo        = $null
        Nota          = ""
        Omitido       = $false
        EstadoForzado = ""
        Fallo         = $null
    }

    $rs = $null
    $ps = $null

    try {
        $rs = [runspacefactory]::CreateRunspace()
        $rs.Open()
        $rs.SessionStateProxy.PSVariable.Set('Config', $Config)

        $ps = [powershell]::Create()
        $ps.Runspace = $rs
        # 2>&1 captura el stderr de los comandos nativos dentro de la salida
        [void]$ps.AddScript("& { " + $Bloque.ToString() + " } 2>&1")

        $entrada = New-Object 'System.Management.Automation.PSDataCollection[psobject]'
        $salida  = New-Object 'System.Management.Automation.PSDataCollection[psobject]'

        if ($Animar) { Write-Barra -Llena 0 -Etiqueta "CARGA" }

        $mano = $ps.BeginInvoke($entrada, $salida, $null, $null, $null)

        $drenados = 0
        $frames   = 0
        $progreso = -1
        $inicioAsync = Get-Date

        while (-not $mano.IsCompleted) {
            # 1) drenar la salida producida hasta ahora
            try {
                while ($salida.Count -gt $drenados) {
                    $item = $salida[$drenados]
                    $drenados++
                    if ($null -eq $item) { continue }
                    $texto = $item.ToString()
                    # el log se queda con lo util: la barra ya consumo
                    # las lineas con % (y los fragmentos de \r)
                    $textoLog = Convertir-SalidaLog $texto
                    if ($textoLog) { $resultado.Salida.Add($textoLog) }

                    if ($Config.MostrarSalidaBruta) {
                        Write-Host ("         {0}" -f $texto) -ForegroundColor DarkGray
                    }
                    else {
                        # detecta progreso real: "Etapa: 70%; Total: 25%"
                        if ($texto -match '(\d{1,3}(?:[.,]\d+)?)\s*%') {
                            $valor = $Matches[1] -replace ',', '.'
                            try {
                                $pct = [int][math]::Round([double]::Parse($valor, [Globalization.CultureInfo]::InvariantCulture))
                                if ($pct -ge 0 -and $pct -le 100) { $progreso = $pct }
                            }
                            catch { }
                        }
                    }
                }
            }
            catch { }

            # 2) animar la barra
            if ($Animar) {
                if ($progreso -ge 0) {
                    Write-Barra -Llena $progreso -Etiqueta "PROGRESO"
                }
                else {
                    $frames++
                    $pct = $frames * 5
                    if ($pct -gt 100) { $frames = 1; $pct = 5 }
                    Write-Barra -Llena $pct -Etiqueta "CARGA"
                }
            }

            # 3) timeout: corta pasos que se cuelguen
            if ($Config.PasoTimeoutSeg -gt 0) {
                if (((Get-Date) - $inicioAsync).TotalSeconds -gt $Config.PasoTimeoutSeg) {
                    try { $ps.Stop() } catch { }
                    $resultado.Fallo = ("timeout: el paso supero los {0}s" -f $Config.PasoTimeoutSeg)
                    break
                }
            }

            Start-Sleep -Milliseconds 120
        }

        # drenar lo que haya quedado
        try {
            while ($salida.Count -gt $drenados) {
                $item = $salida[$drenados]
                $drenados++
                if ($null -ne $item) {
                    $texto = $item.ToString()
                    $textoLog = Convertir-SalidaLog $texto
                    if ($textoLog) { $resultado.Salida.Add($textoLog) }
                    if ($Config.MostrarSalidaBruta) { Write-Host ("         {0}" -f $texto) -ForegroundColor DarkGray }
                }
            }
        }
        catch { }

        # errores del bloque (throw u otros); no pisa un timeout ya registrado
        try { [void]$ps.EndInvoke($mano) }
        catch {
            if (-not $resultado.Fallo) {
                $motivo = $ps.InvocationStateInfo.Reason
                if ($motivo) { $resultado.Fallo = $motivo.Message }
                else { $resultado.Fallo = ($_.Exception.Message -split "`n")[0] }
            }
        }

        if (-not $resultado.Fallo -and $ps.Streams.Error.Count -gt 0) {
            $resultado.Fallo = (($ps.Streams.Error | ForEach-Object { $_.Exception.Message }) -join " | ")
        }

        # variables devueltas por el runspace
        $vCod = $rs.SessionStateProxy.PSVariable.Get('LASTEXITCODE')
        if ($vCod) { $resultado.Codigo = $vCod.Value }
        $vNota = $rs.SessionStateProxy.PSVariable.Get('PasoNota')
        if ($vNota -and $vNota.Value) { $resultado.Nota = [string]$vNota.Value }
        $vOmitido = $rs.SessionStateProxy.PSVariable.Get('PasoOmitido')
        if ($vOmitido -and $vOmitido.Value) { $resultado.Omitido = $true }
        $vEstado = $rs.SessionStateProxy.PSVariable.Get('PasoEstado')
        if ($vEstado -and $vEstado.Value) { $resultado.EstadoForzado = [string]$vEstado.Value }
    }
    catch {
        $resultado.Fallo = ($_.Exception.Message -split "`n")[0]
    }
    finally {
        try { if ($ps) { $ps.Dispose() } } catch { }
        try { if ($rs) { $rs.Dispose() } } catch { }
    }

    return $resultado
}

function Invoke-Paso {
    param(
        [Parameter(Mandatory = $true)][int]$Indice,
        [Parameter(Mandatory = $true)][int]$Total,
        [Parameter(Mandatory = $true)][string]$Titulo,
        [Parameter(Mandatory = $true)][ScriptBlock]$Bloque
    )

    # --- Nombre del comando (mayusculas, separado) ---
    Write-Host ""
    Write-Host ("  [{0}/{1}]   " -f $Indice, $Total) -NoNewline -ForegroundColor DarkGray
    Write-Host ($Titulo.ToUpper()) -ForegroundColor White

    $conBarra = -not $Config.MostrarSalidaBruta
    $global:BarraUltimo = 0
    $inicio = Get-Date

    $res = Invoke-Async -Bloque $Bloque -Animar:$conBarra

    # --- Evaluacion del resultado ---
    $estado  = "OK"
    $detalle = ""
    if ($res.Omitido) {
        $estado = "OMITIDO"
    }
    elseif ($res.Fallo) {
        $estado = "FALLO"
        $detalle = $res.Fallo
    }
    elseif ($res.EstadoForzado) {
        # el propio paso pidio otro estado (advertencia detectada en su salida)
        $estado = $res.EstadoForzado
        if ($res.Nota) { $detalle = $res.Nota }
    }
    else {
        $codigo = $res.Codigo
        if ($codigo -eq 1) {
            $estado = "AVISO"; $detalle = "codigo 1 (ver log)"
        }
        elseif ($codigo -eq 3010) {
            $estado = "AVISO"; $detalle = "requiere reinicio"
        }
        elseif ($null -ne $codigo -and $codigo -ne 0) {
            $estado = "FALLO"; $detalle = "codigo $codigo"
        }
        elseif ($res.Nota) {
            $detalle = $res.Nota
        }
    }

    $segundos = ((Get-Date) - $inicio).TotalSeconds

    # --- Linea final: barra completa + estado. El detalle va al log y,
    #     si es AVISO/FALLO, tambien al resumen (el tiempo va ahi) ---
    if ($conBarra) {
        Write-LineaFinal -Estado $estado
    }
    else {
        Write-Host ("         {0,-8}" -f $estado) -ForegroundColor (Get-ColorEstado $estado)
    }

    # --- Registro en log ---
    Write-Log ("[{0}]  Paso {1}/{2}: {3}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Indice, $Total, $Titulo)
    if ($res.Salida.Count -gt 0) { Write-Log (($res.Salida -join "`r`n")) }
    Write-Log ("Resultado: {0}  {1}  ({2:N1}s)" -f $estado, $detalle, $segundos)
    Write-Log ("-" * 70)

    $Resultados.Add([pscustomobject]@{
        Numero   = $Indice
        Titulo   = $Titulo
        Segundos = $segundos
        Estado   = $estado
        Detalle  = $detalle
    })
}

# ------------------------------------------------------
# BLOQUE 6 - PASOS (orden corregido de reparacion)
#   DISM RestoreHealth va ANTES de SFC porque si el
#   component store esta danado, SFC no puede reparar.
#   El inventario de discos corre FUERA del flujo visual:
#   el inventario completo va al log y en pantalla solo queda
#   una linea por disco en blanco (letra, tipo, GB, serie).
# ------------------------------------------------------
function Invoke-DiscosDetectados {
    # Devuelve una linea por disco (letra, tipo, GB y serie) para
    # pantalla; el inventario completo (salud, volumenes) al log.
    $discos = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Sort-Object { [int]$_.DeviceId })
    if ($discos.Count -eq 0) {
        Write-Log "DISCOS: Get-PhysicalDisk no devolvio discos"
        return @("No se detectaron discos")
    }

    # mapa disco -> letras de unidad (enlace DeviceId/DiskNumber,
    # el mismo que usa el paso Optimize-Volume)
    $letras = @{}
    foreach ($p in (Get-Partition -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter })) {
        $k = [string]$p.DiskNumber
        if (-not $letras.ContainsKey($k)) { $letras[$k] = @() }
        $letras[$k] += ("{0}:" -f $p.DriveLetter)
    }

    $pantalla = @()
    foreach ($d in $discos) {
        $bus  = [string]$d.BusType
        $tipo = switch ([string]$d.MediaType) {
            "SSD" { if ($bus -eq "NVMe") { "M.2/NVMe" } else { "SSD" } }
            "HDD" { "HDD" }
            default { if ($bus -eq "NVMe") { "M.2/NVMe" } else { "HDD?" } }
        }
        $id    = [string]$d.DeviceId
        $tam   = [math]::Round($d.Size / 1GB)
        $ltr   = if ($letras.ContainsKey($id)) { ($letras[$id] -join " ") } else { "(sin unidad)" }
        $serie = ([string]$d.SerialNumber).Trim()
        if (-not $serie) { $serie = "sin serie" }
        Write-Log ("Disco #{0}: {1}  |  {2}  |  {3}  |  {4} GB  |  serie {5}  |  Salud: {6}  |  Unidades: {7}" -f `
            $id, $d.FriendlyName, $tipo, $bus, $tam, $serie, $d.HealthStatus, $ltr)
        $pantalla += ("Disco {0}  |  {1}  |  {2} GB  |  serie {3}" -f $ltr, $tipo, $tam, $serie)
    }

    $vols = @(Get-Volume -ErrorAction SilentlyContinue |
        Where-Object { $_.DriveType -eq 'Fixed' -and $_.FileSystem -eq 'NTFS' -and $_.DriveLetter } |
        Sort-Object DriveLetter)
    Write-Log ("Volumenes fijos NTFS: {0}" -f (($vols | ForEach-Object { "{0}:" -f $_.DriveLetter }) -join " "))

    return $pantalla
}

$Pasos = [ordered]@{
}

# --- Los 13 pasos viven en Pasos\ (uno por archivo, orden 01..13) ---
# Cada archivo registra su scriptblock con la clave EXACTA de la
# consola. Si falta la carpeta o no son 13, NO se arranca.
$carpetaPasos = Join-Path $PSScriptRoot 'Pasos'
if (-not (Test-Path -LiteralPath $carpetaPasos)) {
    Write-Host 'FALLO: falta la carpeta Pasos\ junto a TOMAHAWK.ps1' -ForegroundColor Red
    return
}
$archivosPasos = @(Get-ChildItem -LiteralPath $carpetaPasos -Filter '*.ps1' -File)
$archivosPasos = @($archivosPasos | Sort-Object Name)
if ($archivosPasos.Count -ne 13) {
    Write-Host ('FALLO: en Pasos\ debe haber 13 archivos y hay {0}' -f $archivosPasos.Count) -ForegroundColor Red
    return
}
foreach ($archivoPaso in $archivosPasos) { . $archivoPaso.FullName }
if ($Pasos.Count -ne 13) {
    Write-Host ('FALLO: los archivos registraron {0} pasos; deben ser 13' -f $Pasos.Count) -ForegroundColor Red
    return
}

# ------------------------------------------------------
# BLOQUE 7 - EJECUCION AUTOMATICA
# ------------------------------------------------------
Show-Cabecera

New-Item -ItemType Directory -Path $Config.CarpetaLogs -Force | Out-Null
$LogActual = Join-Path $Config.CarpetaLogs ("TOMAHAWK_{0:yyyyMMdd_HHmmss}.log" -f (Get-Date))
Set-Content -LiteralPath $LogActual -Value ("TOMAHAWK v{0}  -  inicio {1}" -f $Version, (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) -Encoding UTF8

# rotacion de logs: conserva solo los N mas recientes (el actual
# cuenta como el mas nuevo, asi que nunca se borra a si mismo)
if ($Config.LogsConservar -gt 0) {
    try {
        $viejos = @(Get-ChildItem -LiteralPath $Config.CarpetaLogs -Filter "TOMAHAWK_*.log" -File -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending | Select-Object -Skip $Config.LogsConservar)
        if ($viejos.Count -gt 0) {
            foreach ($v in $viejos) { Remove-Item -LiteralPath $v.FullName -Force -ErrorAction SilentlyContinue }
            Write-Log ("Rotacion de logs: {0} eliminado(s), se conservan los ultimos {1}" -f $viejos.Count, $Config.LogsConservar)
        }
    }
    catch { }
}

$inicioTotal = Get-Date

# inventario de discos: detalle al log, en pantalla una linea por
# disco en blanco (letra, tipo, GB y serie)
$discosLineas = @("No se detectaron discos")
try { $discosLineas = @(Invoke-DiscosDetectados) }
catch { Write-Log ("DISCOS: " + $_.Exception.Message) }
foreach ($dl in $discosLineas) { Write-Log $dl }
Write-Host ""
foreach ($dl in $discosLineas) { Write-Host ("  {0}" -f $dl) -ForegroundColor White }

# espacio libre por volumen: se vuelve a medir en el resumen para
# mostrar lo que cambio durante la limpieza
$EspacioInicio = Get-EspacioLibre
$iniTxt = (($EspacioInicio.GetEnumerator() | Sort-Object Name | ForEach-Object { "{0}: {1:N1} GB" -f $_.Key, ($_.Value / 1GB) }) -join "  ")
Write-Log ("Espacio libre al inicio: {0}" -f $iniTxt)

$numero = 0

foreach ($titulo in $Pasos.Keys) {
    $numero++
    Invoke-Paso -Indice $numero -Total $Pasos.Count -Titulo $titulo -Bloque $Pasos[$titulo]
}

# ------------------------------------------------------
# BLOQUE 8 - RESUMEN
# ------------------------------------------------------
$total   = (Get-Date) - $inicioTotal
$ok      = @($Resultados | Where-Object { $_.Estado -eq "OK" })
$avisos  = @($Resultados | Where-Object { $_.Estado -eq "AVISO" })
$fallos  = @($Resultados | Where-Object { $_.Estado -eq "FALLO" })
$omitidos= @($Resultados | Where-Object { $_.Estado -eq "OMITIDO" })

Write-Host ""
Write-Host ("  {0}" -f ("=" * 60)) -ForegroundColor DarkGray
Write-Host "   RESUMEN DEL MANTENIMIENTO" -ForegroundColor White
Write-Host ("   Duracion total: {0:hh\:mm\:ss}" -f $total) -ForegroundColor White
Write-Host ("  {0}" -f ("=" * 60)) -ForegroundColor DarkGray

foreach ($r in $Resultados) {
    $color = Get-ColorEstado $r.Estado
    Write-Host ("   [{0:D2}]   " -f $r.Numero) -NoNewline -ForegroundColor DarkGray
    Write-Host ("{0,-8}   " -f $r.Estado) -NoNewline -ForegroundColor $color
    Write-Host ("{0,-50}" -f $r.Titulo.ToUpper()) -NoNewline -ForegroundColor White
    Write-Host ("{0,7:N1}s" -f $r.Segundos) -NoNewline -ForegroundColor Gray
    # el detalle NUNCA se pega a la fila: en consola de 80 la fila mide ya
    # 79 cols y cualquier apendice la rompe. Linea propia, indentada al
    # mismo sitio donde arranca el estado (col 11). El log conserva el
    # detalle completo en la linea Resultado.
    Write-Host ""
    if ($r.Estado -ne "OK" -and $r.Detalle) { Write-Host ("          -> {0}" -f $r.Detalle) -ForegroundColor Yellow }
}

# --- espacio libre: comparacion inicio vs fin (la limpieza debe notarse) ---
$EspacioFin = Get-EspacioLibre
$iniVar  = Get-Variable -Name EspacioInicio -ErrorAction SilentlyContinue
$EspacioIni = if ($iniVar) { $iniVar.Value } else { @{} }
if ($null -eq $EspacioIni) { $EspacioIni = @{} }
Write-Host ""
Write-Host "==============================================================" -ForegroundColor Yellow
Write-Host "   Espacio libre en disco:" -ForegroundColor White
foreach ($k in ($EspacioFin.Keys | Sort-Object)) {
    $gbFin = $EspacioFin[$k] / 1GB
    $poco = $EspacioFin[$k] -lt 10GB
    $color = if ($poco) { [ConsoleColor]::Yellow } else { [ConsoleColor]::White }
    if ($EspacioIni.ContainsKey($k)) {
        $gbIni = $EspacioIni[$k] / 1GB
        $delta = $gbFin - $gbIni
        # la linea se arma una sola vez: se imprime por partes (base en
        # color normal, delta en verde) y ese mismo texto va al log
        $base   = ("   {0}:  {1:N1} GB -> {2:N1} GB  " -f $k, $gbIni, $gbFin)
        $deltaT = ("({0:+0.0;-0.0;0.0} GB)" -f $delta)
        $txt = $base + $deltaT
        Write-Host $base   -NoNewline -ForegroundColor $color
        Write-Host $deltaT -NoNewline -ForegroundColor Green
    }
    else {
        $txt = ("   {0}:  {1:N1} GB" -f $k, $gbFin)
        Write-Host $txt -NoNewline -ForegroundColor $color
    }
    if ($poco) {
        # -NoNewline: la linea la cierra el Write-Host de abajo; con
        # salto propio quedaba una linea en blanco de mas
        $txt += "  [poco espacio]"
        Write-Host "  [poco espacio]" -NoNewline -ForegroundColor Yellow
    }
    Write-Host ""
    Write-Log ("Espacio: {0}" -f $txt.Trim())
}
Write-Host "==============================================================" -ForegroundColor Yellow

Write-Host ""
Write-Host "   Totales: " -NoNewline -ForegroundColor White
Write-Host ("{0} OK" -f $ok.Count) -NoNewline -ForegroundColor Green
Write-Host "  |  " -NoNewline -ForegroundColor DarkGray
Write-Host ("{0} aviso(s)" -f $avisos.Count) -NoNewline -ForegroundColor Yellow
Write-Host "  |  " -NoNewline -ForegroundColor DarkGray
Write-Host ("{0} fallo(s)" -f $fallos.Count) -NoNewline -ForegroundColor Red
Write-Host "  |  omitidos: " -NoNewline -ForegroundColor DarkGray
Write-Host ("{0}" -f $omitidos.Count) -NoNewline -ForegroundColor Gray
Write-Host ""

if ($fallos.Count -gt 0) {
    Write-Host ""
    Write-Host "   Revisa el log para ver el detalle de los fallos." -ForegroundColor Red
}

Write-Log ""
Write-Log ("FIN  |  Total: {0:hh\:mm\:ss}  |  OK: {1}  AVISO: {2}  FALLO: {3}  OMITIDO: {4}" -f `
    $total, $ok.Count, $avisos.Count, $fallos.Count, $omitidos.Count)

Write-Host ""
