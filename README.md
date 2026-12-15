# Buscar 1.0 para Windows 11

Busca texto en varios directorios y recorre las coincidencias con una vista previa horizontal.

## Vista previa

Estas ilustraciones muestran la misma búsqueda en dos momentos, con archivos de ejemplo.

### Explora las coincidencias

Usa ↑ y ↓ para recorrer los resultados. El panel inferior muestra el archivo seleccionado y resalta la línea encontrada .

Formato soportado: pdf, docx, log, txt y md, 

![](docs/img/Ejemplo2.png)

![](docs/img/Ejemplo1.png)

![](docs/img/Ejemplo4PDF.png)

![](docs/img/Ejemplo5Docx.png)

### Filtra los resultados sin repetir la búsqueda

Escribe `array` para quedarte con una de las cuatro coincidencias. Presiona **Enter** para abrir el archivo o **Esc** para salir.

![](docs/img/Ejemplo3.png)

## Instalación

![](docs/img/Instalacion.png)

1. Extrae el ZIP y abre la carpeta en el Explorador de archivos.
2. Escribe `cmd` en la barra de direcciones, ejecutalo como "Administrador" y presiona Enter.
3. Ejecuta `Instalar-Buscar.cmd` como Administrador.
4. Ejecuta Instalar-PDF.cmd  como usuario local.
5. Ejecuta  DOCX-Consola.cmd  como usuario local.
6. Cuando termine, cierra la terminal y vuelve a abrir PowerShell 7.

![](docs/img/Verificacion.png)

El instalador autónomo incluye la misma función que el archivo de código fuente `buscar.ps1`. Instala únicamente las herramientas que falten entre PowerShell 7, ripgrep, fzf y bat. Necesitas WinGet e Internet para descargarlas. Acepta los acuerdos de WinGet automáticamente. Windows puede pedir permisos.

La función se guarda en `C:\Scripts\Funciones\buscar.ps1` y se carga desde el perfil de consola de PowerShell 7. El instalador guarda copias .bak antes de modificar archivos. Si la política predeterminada es Restricted y todos los ámbitos están sin definir, configura RemoteSigned para tu usuario. El registro se guarda en la ruta temporal indicada al inicio.

## Uso

```powershell
buscar "log,txt" "equipo|genexus" C:\ E:\
buscar "xml,cs" "WebPanel|Transaction" "D:\Mis proyectos"
buscar "txt,md" "arquitectura"
buscar "pdf,docx" "proyecto" C:\ D:\
```

Separa las extensiones con comas y las alternativas de búsqueda con `|`. Si omites las rutas, se busca en el directorio actual. La búsqueda admite expresiones regulares e ignora las diferencias entre mayúsculas y minúsculas. Por defecto, ripgrep omite archivos ocultos e ignorados y la función oculta errores de lectura.

| Tecla | Acción |
|---|---|
| ↑ y ↓ | Cambiar de resultado |
| Ctrl + P | Mostrar u ocultar la vista inferior |
| Ctrl + U y Ctrl + D | Desplazar la vista previa |
| Enter | Abrir el archivo seleccionado |
| Esc | Salir |

Enter abre el Bloc de notas si el comando opcional `code` no está disponible. Si ya está disponible, abre el archivo en la línea encontrada. El instalador no instala ni desinstala editores.
