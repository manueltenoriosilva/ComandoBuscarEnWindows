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