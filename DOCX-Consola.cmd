@echo off
setlocal DisableDelayedExpansion
if /I "%~1"=="/interno" goto inicio
echo Buscar DOCX - Consola persistente
echo Al terminar, cierre esta ventana o escriba exit.
"%ComSpec%" /d /v:off /s /k ""%~f0" /interno"
exit /b %errorlevel%

:inicio
set "BUSCAR_DOCX_SOURCE=%~f0"
set "BUSCAR_DOCX_LOG=%TEMP%\Instalar-DOCX.log"
echo Instalando el complemento DOCX. Espere...
> "%BUSCAR_DOCX_LOG%" echo Buscar DOCX - %DATE% %TIME%
if errorlevel 1 goto sinregistro
where pwsh.exe >nul 2>&1
if errorlevel 1 goto sinpwsh
pwsh.exe -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; [Console]::OutputEncoding=[Text.UTF8Encoding]::new($false); try { $s=[IO.File]::ReadAllText($env:BUSCAR_DOCX_SOURCE); $m=[regex]::Match($s,'(?ms)^:DOCX_START\r?\n(.*?)^:DOCX_END\r?$'); if(!$m.Success){throw 'Archivo incompleto'}; & ([scriptblock]::Create($m.Groups[1].Value)); exit 0 } catch { Write-Host ('ERROR: '+$_.Exception.Message); Write-Host $_.InvocationInfo.PositionMessage; Write-Host $_.ScriptStackTrace; Write-Host $_.FullyQualifiedErrorId; exit 1 }" >> "%BUSCAR_DOCX_LOG%" 2>&1
set "rc=%errorlevel%"
goto resultado
:sinpwsh
>> "%BUSCAR_DOCX_LOG%" echo ERROR: No se encontro pwsh.exe. Abra una nueva ventana de CMD y compruebe PowerShell 7.
set "rc=1"
:resultado
>> "%BUSCAR_DOCX_LOG%" echo Codigo de salida: %rc%
type "%BUSCAR_DOCX_LOG%"
echo Registro: "%BUSCAR_DOCX_LOG%"
if "%rc%"=="0" echo Instalacion finalizada. Abra otra ventana de PowerShell 7 para usar buscar.
if not "%rc%"=="0" echo Instalacion interrumpida. Comparta el registro para revisar el error.
echo La consola queda abierta. Escriba exit para cerrarla.
exit /b %rc%
:sinregistro
echo ERROR: No se puede escribir en "%BUSCAR_DOCX_LOG%".
exit /b 1

:DOCX_START
$ErrorActionPreference='Stop'
Write-Host ('[1/4] Permisos y requisitos. PowerShell ' + $PSVersionTable.PSVersion)
$principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Cierre esta consola de administrador. Abra CMD normal con su cuenta y ejecute Instalar-DOCX.cmd.'
}
$original='C:\Scripts\Funciones\buscar.ps1'
if (![IO.File]::Exists($original)) { throw 'Instale Buscar 1.0 antes de agregar DOCX. No se encontro C:\Scripts\Funciones\buscar.ps1.' }
foreach ($exe in 'rg.exe','fzf.exe','bat.exe') {
    if (!(Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue)) { throw "No se encontro $exe. Revise Buscar 1.0." }
}
if ((Get-ExecutionPolicy) -in @('Restricted','AllSigned')) { throw 'La politica actual impide cargar este complemento. No se modifico.' }
Write-Host '[2/4] Perfil y sintaxis del complemento'
$target = $PROFILE.CurrentUserCurrentHost
$utf=[Text.UTF8Encoding]::new($false,$true)
$encoding=$utf
$old=''
if ([IO.File]::Exists($target)) {
    $reader=[IO.StreamReader]::new($target,$utf,$true)
    try { $old=$reader.ReadToEnd(); $encoding=$reader.CurrentEncoding } finally { $reader.Dispose() }
    if ($old -match '# SIG # Begin signature block') { throw 'El perfil esta firmado. No se modifico.' }
}
$loader = '. (Join-Path $env:LOCALAPPDATA "BuscarDOCX\Complemento.ps1") # BuscarDOCX'
$updated=$old
if (($old -split '\r?\n') -notcontains $loader) { $updated += [Environment]::NewLine + $loader + [Environment]::NewLine }
[void][scriptblock]::Create($updated)
$body = @'
function Export-BuscarDocxText([string]$SourceFile,[string]$OutputFile) {
    $ErrorActionPreference = 'Stop'
    $opts = [Xml.XmlReaderSettings]::new()
    $opts.DtdProcessing = [Xml.DtdProcessing]::Prohibit
    $opts.XmlResolver = $null
    $opts.MaxCharactersInDocument = 64000000
    $opts.CloseInput = $true
    $file = [IO.File]::Open($SourceFile,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
    $archive = $null
    $writer = $null
    try {
        $archive = [IO.Compression.ZipArchive]::new($file,[IO.Compression.ZipArchiveMode]::Read)
        if (!$archive.GetEntry('word/document.xml')) { throw 'No existe word/document.xml' }
        $writer = [IO.StreamWriter]::new($OutputFile,$false,[Text.UTF8Encoding]::new($false))
        $parts = @($archive.Entries | Where-Object { $_.FullName -match '^word/(document|header[0-9]+|footer[0-9]+|footnotes|endnotes)\.xml$' } | Sort-Object FullName)
        $count = 0
        $size = 0L
        foreach ($part in $parts) {
            $size += $part.Length
            if ($size -gt 128MB) { throw 'XML demasiado grande' }
            $reader = [Xml.XmlReader]::Create($part.Open(),$opts)
            $line = [Text.StringBuilder]::new()
            try {
                while ($reader.Read()) {
                    if ($reader.NamespaceURI -notin @('http://schemas.openxmlformats.org/wordprocessingml/2006/main','http://purl.oclc.org/ooxml/wordprocessingml/main')) { continue }
                    if ($reader.NodeType -eq [Xml.XmlNodeType]::Element) {
                        switch ($reader.LocalName) {
                            't' { if (!$reader.IsEmptyElement) { [void]$line.Append($reader.ReadString()) } }
                            'tab' { [void]$line.Append(' ') }
                            'br' { [void]$line.Append(' ') }
                            'cr' { [void]$line.Append(' ') }
                            'noBreakHyphen' { [void]$line.Append('-') }
                        }
                    } elseif ($reader.NodeType -eq [Xml.XmlNodeType]::EndElement -and $reader.LocalName -eq 'p') {
                        $value = ($line.ToString() -replace '\s+',' ').Trim()
                        if ($value.Length) { $writer.WriteLine($value); $count++ }
                        [void]$line.Clear()
                    }
                }
            } finally { $reader.Dispose() }
        }
        return $count
    } finally {
        if ($writer) { $writer.Dispose() }
        if ($archive) { $archive.Dispose() }
        $file.Dispose()
    }
}
$priorBuscar = Get-Command buscar -CommandType Function -ErrorAction SilentlyContinue
if (!$priorBuscar) {
    . "C:\Scripts\Funciones\buscar.ps1"
    $priorBuscar = Get-Command buscar -CommandType Function
}
if ($priorBuscar.ScriptBlock.File -ne $PSCommandPath) {
    Set-Item -Path Function:Invoke-BuscarSinDocx -Value $priorBuscar.ScriptBlock
}
function buscar {

    param(
        [Parameter(Position = 0)]
        [string]$Extensiones,

        [Parameter(Position = 1)]
        [string]$Contenido,

        [Parameter(Position = 2, ValueFromRemainingArguments = $true)]
        [string[]]$Directorios
    )

    if ($Extensiones -and $Contenido -and $Extensiones -notmatch '(?i)(?:^|,)\s*\.?docx\s*(?:,|$)') {
        Invoke-BuscarSinDocx @PSBoundParameters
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
        Write-Host 'buscar "docx,pdf,txt" "WebPanel|GeneXus" .'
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
    if ($Filtros -contains '*.docx') {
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
        $includePdf = $Filtros -contains '*.pdf'
        $pdfTool = if ($includePdf) { Find-BuscarPdfTool }
        if ($includePdf -and !$pdfTool) {
            throw 'Falta pdftotext. Ejecuta Instalar-PDF.cmd y abre una nueva terminal.'
        }
        $texto = @()
        for ($i = 1; $i -lt $Filtros.Count; $i += 2) {
            if ($Filtros[$i] -notin @('*.pdf','*.docx')) { $texto += @('--iglob', $Filtros[$i]) }
        }
        $cache = Join-Path ([IO.Path]::GetTempPath()) ('BuscarDOCX-' + [guid]::NewGuid())
        $stats = @{ EmptyWord=0; ErrorWord=0; SinTexto=0; ErrorPDF=0; Leidos=0 }
        $OpcionesFzf += '--with-nth=3..'
        # Campos 1 y 2 para bat. Desde el tercero, ruta original, pagina o linea y texto.
        function Get-BuscarRows {
            if ($texto.Count) {
                rg @Opciones @texto --iglob '!*.pdf' --iglob '!*.docx' -e $Contenido -- @Rutas | ForEach-Object {
                    $parts = $_ -split "`t",3
                    if ($parts.Count -eq 3) { "$($parts[0])`t$($parts[1])`t$_" }
                }
            }
            $docs = @(rg --files --no-messages --iglob '*.docx' --iglob '!~$*' -- @Rutas)
            foreach ($docPath in $docs) {
                $stats.Leidos++
                $temp = Join-Path $cache ("word-" + $stats.Leidos + ".txt")
                $keep = $false
                try {
                    try { $total = Export-BuscarDocxText $docPath $temp }
                    catch { $stats.ErrorWord++; continue }
                    if (!$total) { $stats.EmptyWord++; continue }
                    $hits = @(rg -i -n --no-heading --no-filename --color=never --field-match-separator '\t' -e $Contenido -- $temp)
                    if ($LASTEXITCODE -gt 1) { throw 'Error de ripgrep al buscar en el DOCX.' }
                    foreach ($hit in $hits) {
                        $item = $hit -split "`t",2
                        $n = [int]$item[0]
                        $keep = $true
                        "$temp`t$n`t$docPath`tParr. $n`t$($item[1])"
                    }
                } finally {
                    if (!$keep -and [IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
                }
            }
            if (!$includePdf) { return }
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
            if ($stats.ErrorWord) { Write-Warning "DOCX ilegibles o protegidos: $($stats.ErrorWord)." }
            if ($stats.EmptyWord) { Write-Warning "DOCX sin texto extraible: $($stats.EmptyWord)." }
            if ($stats.SinTexto) { Write-Warning "PDF sin texto extraible: $($stats.SinTexto). Si son escaneos, aplica OCR." }
            if ($stats.ErrorPDF) { Write-Warning "PDF que no se pudieron leer: $($stats.ErrorPDF). Revisa permisos, clave o formato." }
            if (!$row) { return }
            $fields = $row -split "`t",5
            if ($fields[3] -match '^(Pag|Parr)\. ') {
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
Write-Host '[3/4] Prueba DOCX de parrafo y tabla'
$readerCode=$body.Substring(0,$body.IndexOf('$priorBuscar ='))
. ([scriptblock]::Create($readerCode))
$tmp=Join-Path ([IO.Path]::GetTempPath()) ('BuscarDOCX-test-'+[guid]::NewGuid())
try {
    [void][IO.Directory]::CreateDirectory($tmp)
    $sample=Join-Path $tmp 'Prueba Word.docx'
    [IO.File]::WriteAllBytes($sample,[Convert]::FromBase64String('UEsDBBQAAAAIACubjl10JJxTuwAAAD4BAAATAAAAW0NvbnRlbnRfVHlwZXNdLnhtbJWQuQ7CMAyGX6XKiqgRAwNquwArMPACVuq2EbkUuxxvT8o1sDHa//FZrk73SFzcnPVcq0EkrgFYD+SQyxDJZ6ULyaHkMfUQUZ+xJ1guFivQwQt5mcvUoZpqSx2OVordLa/ZBF+rRJZVsXkZJ1atMEZrNErW4eLbH8r8TShz8unhwUSeZYOCpjpcKCXTUnHEJHt0uQ6uIbXQBj26jCgn41+80HVG0zc/tcUUNDEb3ztbfhWHxn/ugOfbmgdQSwMEFAAAAAgAK5uOXWF7L0OJAAAA8gAAAAsAAABfcmVscy8ucmVsc43POw4CIRAG4KsQDrCzWlgYoLLZ1ngBAsMjLo8MGPX2UlisxsJy5p98f0accdU9ltxCrI090pqb5KH3egRoJmDSbSoV80hcoaT7GMlD1eaqPcJ+ng9AW4MrsTXZYiWnxe44uzwr/mMX56LBUzG3hLn/qPi6GLImj13yeyEL9r2eBstBCfh4Ub0AUEsDBBQAAAAIACubjl3SWKmuxQAAAGQBAAARAAAAd29yZC9kb2N1bWVudC54bWxtUDkOwjAQ/EqUB7AWEhRRSENBG1HRJvYSLMUHawfDu3gCHyPG4RTNzNi7O551GQph+KBQ++yseu2KsMoP3tsCwPEDqsbNjEU91vaGVOPHI3UQDAlLhqNzUneqhzljS1CN1HlVhqI14hLZRqAIvtqgxhKiikivCtUPaiHd11P7bnBf3TC5+bafqCaY1IakiLIbeW36LMQlFoyxPJl+tPhkz3/TbfEknbxddSYww+MgrfnzPKRRSD7wSuOQ+0cceO4O73+t7lBLAQIUAxQAAAAIACubjl10JJxTuwAAAD4BAAATAAAAAAAAAAAAAACAAQAAAABbQ29udGVudF9UeXBlc10ueG1sUEsBAhQDFAAAAAgAK5uOXWF7L0OJAAAA8gAAAAsAAAAAAAAAAAAAAIAB7AAAAF9yZWxzLy5yZWxzUEsBAhQDFAAAAAgAK5uOXdJYqa7FAAAAZAEAABEAAAAAAAAAAAAAAIABngEAAHdvcmQvZG9jdW1lbnQueG1sUEsFBgAAAAADAAMAuQAAAJICAAAAAA=='))
    $plain=Join-Path $tmp 'texto.txt'
    $count=Export-BuscarDocxText $sample $plain
    $found=@(rg.exe -i -n -e 'genexus|equipo' -- $plain)
    Write-Host "Parrafos: $count. Coincidencias: $($found.Count). Codigo rg: $LASTEXITCODE"
    if ($count -ne 2 -or $found.Count -ne 2 -or $found[0] -ne '1:GeneXus' -or $found[1] -notlike '2:*equipo') { throw 'Fallo la prueba de texto y tabla DOCX.' }
    Write-Host 'OK: extraccion de texto y tabla DOCX.'
} finally {
    if ([IO.Directory]::Exists($tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force }
}
function Save-BuscarDocxFile($path,$data,$codec) {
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
Write-Host '[4/4] Guardando complemento y perfil'
$dest=Join-Path $env:LOCALAPPDATA 'BuscarDOCX\Complemento.ps1'
if (![IO.File]::Exists($dest) -or [IO.File]::ReadAllText($dest) -cne $body) { Save-BuscarDocxFile $dest $body $utf }
if ($old -cne $updated) { Save-BuscarDocxFile $target $updated $encoding }
Write-Host "Complemento DOCX instalado para $env:USERNAME. Abra PowerShell 7 de nuevo."
Write-Host 'Ejemplo: buscar "docx,pdf,txt" "equipo|genexus" .'
:DOCX_END
