@echo off
setlocal DisableDelayedExpansion
set "BUSCAR_PDF_SOURCE=%~f0"
where pwsh.exe >nul 2>&1
if errorlevel 1 (
    echo Falta PowerShell 7. Instale primero Buscar 1.0 y abra una nueva ventana de CMD.
    exit /b 1
)
pwsh.exe -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; try { $s=[IO.File]::ReadAllText($env:BUSCAR_PDF_SOURCE); $m=[regex]::Match($s,'(?ms)^:PDF_START\r?\n(.*?)^:PDF_END\r?$'); if(!$m.Success){throw 'Archivo incompleto'}; & ([scriptblock]::Create($m.Groups[1].Value)); exit 0 } catch { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }"
exit /b %errorlevel%

:PDF_START
$ErrorActionPreference='Stop'
$principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Cierre esta consola de administrador. Abra CMD normal con su cuenta y ejecute Instalar-PDF.cmd.'
}
$original='C:\Scripts\Funciones\buscar.ps1'
if (![IO.File]::Exists($original)) { throw 'Instale Buscar 1.0 antes de agregar PDF. No se encontro C:\Scripts\Funciones\buscar.ps1.' }
foreach ($exe in 'rg.exe','fzf.exe','bat.exe') {
    if (!(Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue)) { throw "No se encontro $exe. Revise Buscar 1.0." }
}
if ((Get-ExecutionPolicy) -in @('Restricted','AllSigned')) { throw 'La politica actual impide cargar este complemento. No se modifico.' }
$target = $PROFILE.CurrentUserCurrentHost
$utf=[Text.UTF8Encoding]::new($false,$true)
$encoding=$utf
$old=''
if ([IO.File]::Exists($target)) {
    $reader=[IO.StreamReader]::new($target,$utf,$true)
    try { $old=$reader.ReadToEnd(); $encoding=$reader.CurrentEncoding } finally { $reader.Dispose() }
    if ($old -match '# SIG # Begin signature block') { throw 'El perfil esta firmado. No se modifico.' }
}
$loader = '. (Join-Path $env:LOCALAPPDATA "BuscarPDF\Complemento.ps1") # BuscarPDF'
$updated=$old
if (($old -split '\r?\n') -notcontains $loader) { $updated += [Environment]::NewLine + $loader + [Environment]::NewLine }
[void][scriptblock]::Create($updated)
function Refresh-Path {
    $env:Path = [Environment]::ExpandEnvironmentVariables(([Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User') + ';' + $env:Path))
}
function Find-BuscarPdfTool {
    $found = @(Get-Command pdftotext.exe -CommandType Application -All -ErrorAction SilentlyContinue)
    foreach ($app in $found) {
        if ($app.Source) { return $app.Source }
    }
    foreach ($root in @($env:LOCALAPPDATA,$env:ProgramFiles,"${env:ProgramFiles(x86)}")) {
        if (!$root) { continue }
        foreach ($relative in @('Microsoft\WinGet\Links\pdftotext.exe','WinGet\Links\pdftotext.exe','Git\mingw64\bin\pdftotext.exe','Programs\Git\mingw64\bin\pdftotext.exe','poppler\Library\bin\pdftotext.exe')) {
            $candidate = Join-Path $root $relative
            if ([IO.File]::Exists($candidate)) { return $candidate }
        }
        foreach ($sub in @('Microsoft\WinGet\Packages','WinGet\Packages')) {
            $packages = Join-Path $root $sub
            if (![IO.Directory]::Exists($packages)) { continue }
            $dirs = Get-ChildItem -LiteralPath $packages -Directory -Filter 'oschwartz10612.Poppler*' -ErrorAction SilentlyContinue
            foreach ($dir in $dirs) {
                $tool = Get-ChildItem -LiteralPath $dir.FullName -File -Filter 'pdftotext.exe' -Recurse -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
                if ($tool) { return $tool.FullName }
            }
        }
    }
}
function Install-BuscarPopplerLocal {
    # El paquete WinGet del usuario se mantiene intacto.
    $base = Join-Path $env:LOCALAPPDATA 'poppler'
    $library = Join-Path $base 'Library'
    if (Test-Path -LiteralPath $library) {
        throw "Carpeta existente sin extractor: $library. Revise la instalacion de Poppler."
    }
    $work = Join-Path $env:LOCALAPPDATA ('Buscar-Staging-' + [guid]::NewGuid())
    $download = Join-Path $work 'download'
    $extract = Join-Path $work 'unpacked'
    [void][IO.Directory]::CreateDirectory($download)
    try {
        Write-Host 'Descargando Poppler para uso local sin modificar el paquete registrado...'
        winget.exe download --id oschwartz10612.Poppler --exact --source winget --download-directory $download --accept-source-agreements --accept-package-agreements --disable-interactivity
        $downloadRC = $LASTEXITCODE
        if ($downloadRC -ne 0) { throw "WinGet download: $downloadRC. Abra CMD sin privilegios de administrador y repita la instalacion." }
        $archives = @(Get-ChildItem -LiteralPath $download -Recurse -File -Filter '*.zip' | Where-Object { $_.Name -like '*poppler*' })
        if ($archives.Count -ne 1) { throw 'Se esperaba un ZIP de Poppler. Ejecute el instalador desde CMD normal.' }
        Expand-Archive -LiteralPath $archives[0].FullName -DestinationPath $extract
        $bins = @(Get-ChildItem -LiteralPath $extract -Recurse -File -Filter 'pdftotext.exe' | Where-Object { $_.Directory.Name -eq 'bin' -and $_.Directory.Parent.Name -eq 'Library' })
        if ($bins.Count -ne 1) { throw 'El paquete no contiene un unico Library\bin\pdftotext.exe.' }
        [void][IO.Directory]::CreateDirectory($base)
        [IO.Directory]::Move($bins[0].Directory.Parent.FullName,$library)
        Write-Host "Poppler local: $library"
    } finally {
        if ([IO.Directory]::Exists($work)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
$tool = Find-BuscarPdfTool
if (!$tool) {
    if (!(Get-Command winget.exe -ErrorAction SilentlyContinue)) { throw 'Falta WinGet. Actualice el Instalador de aplicaciones de Windows.' }
        Write-Host 'Instalando Poppler para el usuario actual...'
        winget.exe install --id oschwartz10612.Poppler --exact --source winget --scope user --silent --disable-interactivity --accept-source-agreements --accept-package-agreements
        $pdfRC = $LASTEXITCODE
        Write-Host "Resultado WinGet Poppler: $pdfRC"
        Refresh-Path
        $tool = Find-BuscarPdfTool
    if (!$tool) {
        Install-BuscarPopplerLocal
        $tool = Find-BuscarPdfTool
    }
    if (!$tool) { throw 'No se pudo localizar pdftotext.exe despues de la descarga.' }
}
Write-Host "Extractor PDF: $tool"
$body = @'
# Complemento PDF para Buscar 1.0
. "C:\Scripts\Funciones\buscar.ps1"
Set-Item -Path Function:Invoke-BuscarTextoOriginal -Value (Get-Command buscar -CommandType Function).ScriptBlock
function buscar {

    param(
        [Parameter(Position = 0)]
        [string]$Extensiones,

        [Parameter(Position = 1)]
        [string]$Contenido,

        [Parameter(Position = 2, ValueFromRemainingArguments = $true)]
        [string[]]$Directorios
    )

    if ($Extensiones -and $Contenido -and $Extensiones -notmatch '(?i)(?:^|,)\s*\.?pdf\s*(?:,|$)') {
        Invoke-BuscarTextoOriginal @PSBoundParameters
        return
    }

    # 1. Mostrar ayuda
    if (!$Extensiones -or !$Contenido) {
        Write-Host ""
        Write-Host "BUSCAR INTERACTIVO" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Sintaxis:" -ForegroundColor Yellow
        Write-Host 'buscar "extensiones" "contenido" directorios'
        Write-Host ""
        Write-Host "Ejemplos:" -ForegroundColor Yellow
        Write-Host 'buscar "pdf,txt" "WebPanel|GeneXus" .'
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
    # Los PDF requieren extraer el texto. El flujo de texto plano sigue intacto.
    if ($Filtros -contains '*.pdf') {
        function Find-BuscarPdfTool {
            $found = @(Get-Command pdftotext.exe -CommandType Application -All -ErrorAction SilentlyContinue)
            foreach ($app in $found) {
                if ($app.Source) { return $app.Source }
            }
            foreach ($root in @($env:LOCALAPPDATA,$env:ProgramFiles,"${env:ProgramFiles(x86)}")) {
                if (!$root) { continue }
                foreach ($relative in @('Microsoft\WinGet\Links\pdftotext.exe','WinGet\Links\pdftotext.exe','Git\mingw64\bin\pdftotext.exe','Programs\Git\mingw64\bin\pdftotext.exe','poppler\Library\bin\pdftotext.exe')) {
                    $candidate = Join-Path $root $relative
                    if ([IO.File]::Exists($candidate)) { return $candidate }
                }
                foreach ($sub in @('Microsoft\WinGet\Packages','WinGet\Packages')) {
                    $packages = Join-Path $root $sub
                    if (![IO.Directory]::Exists($packages)) { continue }
                    $dirs = Get-ChildItem -LiteralPath $packages -Directory -Filter 'oschwartz10612.Poppler*' -ErrorAction SilentlyContinue
                    foreach ($dir in $dirs) {
                        $tool = Get-ChildItem -LiteralPath $dir.FullName -File -Filter 'pdftotext.exe' -Recurse -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
                        if ($tool) { return $tool.FullName }
                    }
                }
            }
        }
        $pdfTool = Find-BuscarPdfTool
        if (!$pdfTool) {
            throw 'Falta pdftotext. Ejecuta Instalar-Buscar.cmd y abre una nueva terminal.'
        }
        $texto = @()
        for ($i = 1; $i -lt $Filtros.Count; $i += 2) {
            if ($Filtros[$i] -ne '*.pdf') { $texto += @('--iglob', $Filtros[$i]) }
        }
        $cache = Join-Path ([IO.Path]::GetTempPath()) ('BuscarPDF-' + [guid]::NewGuid())
        $stats = @{ SinTexto=0; ErrorPDF=0; Leidos=0 }
        $OpcionesFzf += '--with-nth=3..'
        # Campos 1 y 2 para bat. Desde el tercero, ruta original, pagina o linea y texto.
        function Get-BuscarRows {
            if ($texto.Count) {
                rg @Opciones @texto --iglob '!*.pdf' -e $Contenido -- @Rutas | ForEach-Object {
                    $parts = $_ -split "`t",3
                    if ($parts.Count -eq 3) { "$($parts[0])`t$($parts[1])`t$_" }
                }
            }
            $pdfFiles = @(rg --files --no-messages --iglob '*.pdf' -- @Rutas)
            foreach ($pdf in $pdfFiles) {
                $stats.Leidos++
                $temp = Join-Path $cache ("doc-" + $stats.Leidos + ".txt")
                $keep = $false
                try {
                    & $pdfTool -q -enc UTF-8 -eol unix $pdf $temp 2>$null
                    if ($LASTEXITCODE -ne 0 -or ![IO.File]::Exists($temp)) {
                        $stats.ErrorPDF++
                        if ($env:BUSCAR_PRUEBA_PDF) { throw "Fallo pdftotext ($LASTEXITCODE) con $pdfTool" }
                    } else {
                        $raw = [IO.File]::ReadAllText($temp)
                        if ([string]::IsNullOrWhiteSpace($raw)) {
                            $stats.SinTexto++
                        } else {
                            # Los saltos de pagina forman lineas separadas en la vista de bat.
                            $starts = [Collections.Generic.List[int]]::new()
                            $number = 1
                            $pages = $raw.Split([char]12)
                            foreach ($pageText in $pages) {
                                $starts.Add($number)
                                $number += 1 + [regex]::Matches($pageText,"`n").Count
                            }
                            [IO.File]::WriteAllText($temp,($pages -join "`n"),[Text.UTF8Encoding]::new($false))
                            $page = 1
                            $hits = @(rg -i -n --no-heading --no-filename --color=never --field-match-separator '\t' -e $Contenido -- $temp)
                            if ($LASTEXITCODE -gt 1) { throw 'Error de ripgrep al buscar en el PDF.' }
                            foreach ($hit in $hits) {
                                $item = $hit -split "`t",2
                                $n = [int]$item[0]
                                while ($page -lt $starts.Count -and $n -ge $starts[$page]) { $page++ }
                                if (![string]::IsNullOrWhiteSpace($item[1])) {
                                    $keep = $true
                                    "$temp`t$n`t$pdf`tPag. $page`t$($item[1])"
                                }
                            }
                        }
                    }
                } finally {
                    if (!$keep -and [IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
                }
            }
        }
        try {
            [void][IO.Directory]::CreateDirectory($cache)
            $row = Get-BuscarRows | fzf @OpcionesFzf
            if ($stats.SinTexto) { Write-Warning "PDF sin texto extraible: $($stats.SinTexto). Si son escaneos, aplica OCR." }
            if ($stats.ErrorPDF) { Write-Warning "PDF que no se pudieron leer: $($stats.ErrorPDF). Revisa permisos, clave o formato." }
            if (!$row) { return }
            $fields = $row -split "`t",5
            if ($fields[3] -like 'Pag. *') {
                Write-Host "Archivo: $($fields[2])" -ForegroundColor Cyan
                Write-Host $fields[3] -ForegroundColor Yellow
                Invoke-Item -LiteralPath $fields[2]
                return
            }
            $Seleccion = $fields[2..4] -join "`t"
        } finally {
            if ([IO.Directory]::Exists($cache)) { Remove-Item -LiteralPath $cache -Recurse -Force }
        }
    } else {
        $Seleccion = rg @Opciones @Filtros -e $Contenido -- @Rutas |
            fzf @OpcionesFzf
    }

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
$tmp=Join-Path ([IO.Path]::GetTempPath()) ('BuscarPDF-test-'+[guid]::NewGuid())
try {
    [void][IO.Directory]::CreateDirectory($tmp)
    $sample=Join-Path $tmp 'Prueba de texto.pdf'
    [IO.File]::WriteAllBytes($sample,[Convert]::FromBase64String('JVBERi0xLjcKJcK1wrYKCjEgMCBvYmoKPDwvVHlwZS9DYXRhbG9nL1BhZ2VzIDIgMCBSPj4KZW5kb2JqCgoyIDAgb2JqCjw8L1R5cGUvUGFnZXMvQ291bnQgMy9LaWRzWzQgMCBSIDcgMCBSIDkgMCBSXT4+CmVuZG9iagoKMyAwIG9iago8PC9Gb250PDwvaGVsdiA1IDAgUj4+Pj4KZW5kb2JqCgo0IDAgb2JqCjw8L1R5cGUvUGFnZS9NZWRpYUJveFswIDAgNTk1IDg0Ml0vUm90YXRlIDAvUmVzb3VyY2VzIDMgMCBSL1BhcmVudCAyIDAgUi9Db250ZW50c1s2IDAgUl0+PgplbmRvYmoKCjUgMCBvYmoKPDwvVHlwZS9Gb250L1N1YnR5cGUvVHlwZTEvQmFzZUZvbnQvSGVsdmV0aWNhL0VuY29kaW5nL1dpbkFuc2lFbmNvZGluZz4+CmVuZG9iagoKNiAwIG9iago8PC9MZW5ndGggNzcvRmlsdGVyL0ZsYXRlRGVjb2RlPj4Kc3RyZWFtCnic4yrkcgrhMlQwAEJDBXMjBXMzI4WQXC79jNScMgVDQ4WQNIVoG1MDM0MzczNLs1QzQyMDMG1pZgzEhmbJdrEhXlyuIVyBXAB7fxEKCmVuZHN0cmVhbQplbmRvYmoKCjcgMCBvYmoKPDwvVHlwZS9QYWdlL01lZGlhQm94WzAgMCA1OTUgODQyXS9Sb3RhdGUgMC9SZXNvdXJjZXMgMyAwIFIvUGFyZW50IDIgMCBSL0NvbnRlbnRzWzggMCBSXT4+CmVuZG9iagoKOCAwIG9iago8PC9MZW5ndGggODYvRmlsdGVyL0ZsYXRlRGVjb2RlPj4Kc3RyZWFtCnicFcmhCoBQDEbhvqfYG7gN96+IQbDYLqyJSa4YNFh8fq+c8sGhh6YkZWkph3HAOG/qznq9rMp58Dp4wGEuUNSm3QQ93CQkLPx/0HHLheakQh8DuBJmCmVuZHN0cmVhbQplbmRvYmoKCjkgMCBvYmoKPDwvVHlwZS9QYWdlL01lZGlhQm94WzAgMCA1OTUgODQyXS9Sb3RhdGUgMC9SZXNvdXJjZXMgMyAwIFIvUGFyZW50IDIgMCBSL0NvbnRlbnRzWzEwIDAgUl0+PgplbmRvYmoKCjEwIDAgb2JqCjw8L0xlbmd0aCA3OS9GaWx0ZXIvRmxhdGVEZWNvZGU+PgpzdHJlYW0KeJzjKuRyCuEyVDAAQkMFcyMFczMjhZBcLv2M1JwyBUNDhZA0hWgbU1OzZHMTM0uzFDNDIwNzAzNDM3MgL9XM0C42xIvLNYQrkAsAXRAQmQplbmRzdHJlYW0KZW5kb2JqCgp4cmVmCjAgMTEKMDAwMDAwMDAwMCA2NTUzNSBmIAowMDAwMDAwMDE2IDAwMDAwIG4gCjAwMDAwMDAwNjIgMDAwMDAgbiAKMDAwMDAwMDEyNiAwMDAwMCBuIAowMDAwMDAwMTY3IDAwMDAwIG4gCjAwMDAwMDAyNzQgMDAwMDAgbiAKMDAwMDAwMDM2MyAwMDAwMCBuIAowMDAwMDAwNTA4IDAwMDAwIG4gCjAwMDAwMDA2MTUgMDAwMDAgbiAKMDAwMDAwMDc2OSAwMDAwMCBuIAowMDAwMDAwODc3IDAwMDAwIG4gCgp0cmFpbGVyCjw8L1NpemUgMTEvUm9vdCAxIDAgUi9JRFs8QzJCN0MzOTVDM0JCMkVDMkE5NTc2QTFCMjM2OTU5Nzg+PDBDRDZGOUYyNkI1RTZBMkFFMzcyQUI1MTlDNkVFQzZCPl0+PgpzdGFydHhyZWYKMTAyNQolJUVPRgo='))
    $direct=Join-Path $tmp 'pagina.txt'
    & $tool -f 2 -l 2 -enc UTF-8 -eol unix $sample $direct
    if ($LASTEXITCODE -ne 0 -or ![IO.File]::Exists($direct)) { throw 'No se pudo extraer la segunda pagina del PDF de prueba.' }
    rg.exe -qi -e 'webpanel de prueba' -- $direct
    if ($LASTEXITCODE -ne 0) { throw 'No se encontro el texto en la pagina extraida.' }
} finally {
    if ([IO.Directory]::Exists($tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force }
}
function Save-BuscarPdfFile($path,$data,$codec) {
    $tag = [guid]::NewGuid().ToString()
    $tmpFile = "$path.$tag.tmp"
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path))
    try {
        [IO.File]::WriteAllText($tmpFile,$data,$codec)
        if ([IO.File]::Exists($path)) {
            [IO.File]::Replace($tmpFile,$path,"$path.$tag.bak")
            Write-Host "Respaldo: $path.$tag.bak"
        } else { [IO.File]::Move($tmpFile,$path) }
    } finally { if ([IO.File]::Exists($tmpFile)) { [IO.File]::Delete($tmpFile) } }
}
$dest=Join-Path $env:LOCALAPPDATA 'BuscarPDF\Complemento.ps1'
if (![IO.File]::Exists($dest) -or [IO.File]::ReadAllText($dest) -cne $body) { Save-BuscarPdfFile $dest $body $utf }
if ($old -cne $updated) { Save-BuscarPdfFile $target $updated $encoding }
Write-Host "Complemento PDF instalado para $env:USERNAME. Abra PowerShell 7 de nuevo."
Write-Host 'Ejemplo: buscar "pdf,txt" "equipo|genexus" .'
:PDF_END
