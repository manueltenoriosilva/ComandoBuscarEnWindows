@echo off
setlocal DisableDelayedExpansion
set "BUSCAR_SELF=%~f0"
set "BUSCAR_LOG=%TEMP%\Instalar-Buscar-%RANDOM%-%RANDOM%.log"
echo Registro: "%BUSCAR_LOG%"
powershell.exe -NoProfile -NoLogo -Command "$ErrorActionPreference='Stop'; $s=[IO.File]::ReadAllText($env:BUSCAR_SELF); & ([scriptblock]::Create(((($s -split '(?m)^:INICIO_PS\r?$',2)[1]) -split '(?m)^:PERFIL_PS7\r?$',2)[0]))"
set "rc=%errorlevel%"
if not "%rc%"=="0" echo Revise los mensajes anteriores.
exit /b %rc%
:INICIO_PS
$ErrorActionPreference = 'Stop'
$runId = Get-Date -Format 'yyyyMMdd-HHmmss-fff'

Start-Transcript -Path $env:BUSCAR_LOG -Force | Out-Null
try {
Write-Host '[1/4] Instalando requisitos faltantes'
function Refresh-Path {
    $env:Path = [Environment]::ExpandEnvironmentVariables(([Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User') + ';' + $env:Path))
}
function Require-Tool($exe,$id) {
    if (Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue) {
        Write-Host "Disponible: $exe"
        return
    }
    if (!(Get-Command winget.exe -ErrorAction SilentlyContinue)) { throw 'Instale o actualice App Installer desde Microsoft Store y reinicie la terminal.' }
    Write-Host "Instalando $id"
    winget.exe install --id $id --exact --source winget --silent --disable-interactivity --accept-source-agreements --accept-package-agreements
    $rc = $LASTEXITCODE
    Write-Host "WinGet $id = $rc"
    Refresh-Path
    if (!(Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue)) { throw "Falta $exe en PATH. WinGet: $rc. Reinicie la terminal y vuelva a ejecutar el instalador." }
}
Refresh-Path
Require-Tool 'pwsh.exe' 'Microsoft.PowerShell'
Require-Tool 'rg.exe' 'BurntSushi.ripgrep.MSVC'
Require-Tool 'fzf.exe' 'junegunn.fzf'
Require-Tool 'bat.exe' 'sharkdp.bat'
Write-Host '[2/4] Comprobando versiones'
foreach ($exe in 'pwsh.exe','rg.exe','fzf.exe','bat.exe') {
    & $exe --version
    if ($LASTEXITCODE -ne 0) { throw "Error al comprobar $exe" }
}

} finally { Stop-Transcript | Out-Null }
$stage = @'
$ErrorActionPreference='Stop'
$src=[IO.File]::ReadAllText($env:BUSCAR_SELF)
& ([scriptblock]::Create(($src -split '(?m)^:PERFIL_PS7\r?$',2)[1]))
'@
& pwsh.exe -NoLogo -NoProfile -NonInteractive -Command $stage
if ($LASTEXITCODE -ne 0) { throw 'Error de configuracion. Revise el registro.' }
exit 0
:PERFIL_PS7
$ErrorActionPreference = 'Stop'
Start-Transcript -Path $env:BUSCAR_LOG -Append | Out-Null
try {
    if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'Se necesita PowerShell 7.' }
    Write-Host '[3/4] Configurando el perfil de PowerShell 7'
    $runId = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $target = $PROFILE.CurrentUserCurrentHost
    $folder = 'C:\Scripts\Funciones'
    $dest = Join-Path $folder 'buscar.ps1'
    $body = @'
function buscar {

    param(
        [Parameter(Position = 0)]
        [string]$Extensiones,

        [Parameter(Position = 1)]
        [string]$Contenido,

        [Parameter(Position = 2, ValueFromRemainingArguments = $true)]
        [string[]]$Directorios
    )

    # 1. Mostrar ayuda
    if (!$Extensiones -or !$Contenido) {
        Write-Host ""
        Write-Host "BUSCAR INTERACTIVO" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Sintaxis:" -ForegroundColor Yellow
        Write-Host 'buscar "extensiones" "contenido" directorios'
        Write-Host ""
        Write-Host "Ejemplos:" -ForegroundColor Yellow
        Write-Host 'buscar "txt" "equipo" C:\'
        Write-Host 'buscar "log,txt" "error|warning" C:\ E:\'
        Write-Host 'buscar "cs,json" "Ollama" .'
        Write-Host ""
        return
    }

    # 2. Directorio actual por defecto
    if (!$Directorios) {
        $Directorios = @(".")
    }

    # 3. Obtener rutas completas
    $Rutas = @(
        foreach ($Directorio in $Directorios) {
            if (Test-Path -LiteralPath $Directorio -PathType Container) {
                (Get-Item -LiteralPath $Directorio -Force).FullName
            } else {
                Write-Warning "Directorio inexistente: $Directorio"
            }
        }
    )
    if ($Rutas.Count -eq 0) {
        return
    }

    # 4. Construir filtros de extensiones
    $Filtros = @(
        foreach ($Extension in $Extensiones.Split(',')) {
            $Extension = $Extension.Trim().TrimStart('.')
            if ($Extension) {
                '--iglob'
                "*.$Extension"
            }
        }
    )
    if ($Filtros.Count -eq 0) {
        Write-Warning "Indica una extension valida."
        return
    }

    # 5. Configurar Ripgrep
    $Opciones = @(
        '--ignore-case'
        '--line-number'
        '--with-filename'
        '--no-heading'
        '--no-messages'
        '--color=never'
        '--field-match-separator'
        '\t'
    )

    # 6. Configurar vista previa
    $Preview = 'bat --color=always --style=numbers --paging=never --highlight-line {2} -- {1}'

    # 7. Configurar interfaz interactiva
    $OpcionesFzf = @(
        '--delimiter=\t'
        '--layout=reverse'
        '--border=rounded'
        '--height=95%'
        '--prompt=Buscar > '
        '--info=inline'
        '--header=ENTER: Abrir | CTRL+P: Preview | ESC: Salir'
        '--preview'
        $Preview
        '--preview-window=down:55%:border-top:+{2}/2:wrap'
        '--bind=ctrl-p:toggle-preview'
        '--bind=ctrl-u:preview-half-page-up'
        '--bind=ctrl-d:preview-half-page-down'
    )

    # 8. Ejecutar busqueda interactiva
    $Seleccion = rg @Opciones @Filtros -e $Contenido -- @Rutas |
        fzf @OpcionesFzf

    # 9. Abrir archivo seleccionado
    if ($Seleccion) {
        $Datos = $Seleccion -split "`t", 3
        $Archivo = $Datos[0]
        $Linea = $Datos[1]
        Write-Host "Archivo: $Archivo" -ForegroundColor Cyan
        Write-Host "Linea:   $Linea" -ForegroundColor Yellow
        if (Get-Command code -ErrorAction SilentlyContinue) {
            code --goto "${Archivo}:${Linea}"
        } else {
            notepad.exe $Archivo
        }
    }
}
'@
    [void][scriptblock]::Create($body)
    $loader = '. "C:\Scripts\Funciones\buscar.ps1"'
    $utf = [Text.UTF8Encoding]::new($false,$true)
    $encoding = $utf
    $old = ''
    if ([IO.File]::Exists($target)) {
        $reader = [IO.StreamReader]::new($target,$utf,$true)
        try { $old = $reader.ReadToEnd(); $encoding = $reader.CurrentEncoding } finally { $reader.Dispose() }
        if ($old -match '# SIG # Begin signature block') { throw 'Perfil firmado. No se modifico.' }
    }

    $previous = '. (Join-Path $PSScriptRoot "Buscar\buscar.ps1")'
    $updated = $old -replace ('(?im)^' + [regex]::Escape($previous) + '\r?\n?'), ''
    if (($updated -split '\r?\n') -notcontains $loader) {
        $updated += [Environment]::NewLine + $loader + [Environment]::NewLine
    }
    [void][scriptblock]::Create($updated)
    $policy = Get-ExecutionPolicy
    Write-Host "Politica inicial: $policy"
    if ($policy -eq 'Restricted' -and (Get-ExecutionPolicy -Scope CurrentUser) -eq 'Undefined' -and
        (Get-ExecutionPolicy -Scope MachinePolicy) -eq 'Undefined' -and (Get-ExecutionPolicy -Scope UserPolicy) -eq 'Undefined' -and
        (Get-ExecutionPolicy -Scope LocalMachine) -eq 'Undefined' -and (Get-ExecutionPolicy -Scope Process) -eq 'Undefined') {
        Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
        Write-Host 'RemoteSigned aplicado al usuario actual.'
    }
    if ((Get-ExecutionPolicy) -in @('Restricted','AllSigned')) { throw 'La politica configurada impide cargar la funcion. Revise Get-ExecutionPolicy -List.' }
    function Save-Config($path,$value,$codec) {
        $tempFile = "$path.$runId.tmp"
        try {
            [IO.File]::WriteAllText($tempFile,$value,$codec)
            if ([IO.File]::Exists($path)) {
                [IO.File]::Replace($tempFile,$path,"$path.$runId.bak")
                Write-Host "Respaldo: $path.$runId.bak"
            } else { [IO.File]::Move($tempFile,$path) }
        } finally {
            if ([IO.File]::Exists($tempFile)) { [IO.File]::Delete($tempFile) }
        }
    }
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
    [void][IO.Directory]::CreateDirectory($folder)
    if (![IO.File]::Exists($dest) -or [IO.File]::ReadAllText($dest) -cne $body) { Save-Config $dest $body $utf }
    if ($updated -cne $old) { Save-Config $target $updated $encoding }
    Write-Host "Perfil: $target"
    Write-Host "Funcion: $dest"
    Write-Host '[4/4] Probando filtros, selector y vista previa sin abrir el editor'
    if ([IO.File]::ReadAllText($dest) -cne $body) { throw "Contenido inesperado en $dest" }
    . $dest
    Get-Command buscar -CommandType Function | Out-Null
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
try {
    $a = Join-Path $tmp 'A uno'
    $b = Join-Path $tmp 'B dos'
    New-Item -ItemType Directory -Path $a,$b | Out-Null
    'Equipo' | Set-Content "$a\uno.log"
    'README.txt' | Set-Content "$a\otro.log"
    'GeneXus' | Set-Content "$b\dos.txt"
    'Equipo' | Set-Content "$b\tres.json"
    # Solo en la prueba, pasar los argumentos reales de buscar a fzf sin interfaz.
    function fzf {
        $options = $args
        $rows = @($input)
        if ($rows.Count -ne 2 -or !($rows -match 'uno\.log\t1\tEquipo') -or !($rows -match 'dos\.txt\t1\tGeneXus')) { throw 'Error en filtros de buscar.' }
        $match = @($rows | fzf.exe @options --filter=GeneXus)
        if ($LASTEXITCODE -ne 0 -or $match.Count -ne 1) { throw 'Error en fzf.' }
        $script:checked = $true
    }
    $script:checked = $false
    buscar 'log,txt' 'equipo|genexus' $a $b
    if (!$script:checked) { throw 'No se ejecuto la prueba de fzf.' }
    bat.exe --paging=never --style=numbers --highlight-line 1 -- "$b\dos.txt" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Error en bat.' }
} finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
}
    Write-Host 'OK. Cierre la terminal, abra pwsh y ejecute: buscar "log,txt" "equipo|genexus" .'
} catch {
    Write-Host ("ERROR: " + $_.Exception.Message)
    throw
} finally { Stop-Transcript | Out-Null }
