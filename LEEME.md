# Buscar — Búsqueda interactiva de archivos

## 1. Descripción

Buscar es una función para PowerShell 7 que permite localizar contenido dentro de archivos y explorar los resultados de manera interactiva desde la terminal.

### Características

- Búsqueda recursiva en múltiples directorios.
- Filtrado por múltiples extensiones.
- Búsqueda de palabras y frases.
- Vista previa horizontal con numeración y resaltado de líneas.
- Apertura del archivo en Visual Studio Code en la línea seleccionada.
- Instalación y configuración automatizadas.

---

## 2. Requisitos

- Windows 11.
- Conexión a Internet.
- WinGet disponible en el sistema.

El instalador incorpora automáticamente las siguientes herramientas:

| Herramienta | Funcionalidad |
|---|---|
| PowerShell 7 | Ejecutar la función Buscar. |
| Ripgrep | Buscar contenido en archivos. |
| FZF | Navegar entre los resultados. |
| Bat | Visualizar el contenido de los archivos. |
| Visual Studio Code | Abrir y editar el archivo seleccionado. |

---

## 3. Instalación

1. Descomprime el archivo ZIP.
2. Ingresa en la carpeta extraída.
3. Escribe `cmd` en la barra de direcciones del Explorador de archivos.
4. Presiona `Enter`.
5. Ejecuta el siguiente comando:

```cmd
Instalar-Buscar.cmd
```

Espera a que finalice la instalación. Cierra la terminal y vuelve a abrir PowerShell 7.

La función `buscar` estará disponible automáticamente.

> El instalador es autónomo y únicamente instala las herramientas que no se encuentran disponibles en el sistema.

---

## 4. Sintaxis

```powershell
buscar "extensiones" "contenido" directorio1 directorio2
```

| Parámetro | Descripción |
|---|---|
| Extensiones | Una o varias extensiones separadas por comas. |
| Contenido | Palabras o frases separadas por el operador `\|`. |
| Directorios | Una o varias rutas separadas por espacios. |

- La búsqueda no distingue entre mayúsculas y minúsculas.
- Las rutas que contienen espacios deben escribirse entre comillas.
- Si se omiten los directorios, se utiliza el directorio actual.
- Se admiten expresiones regulares.

---

## 5. Ejemplos de uso

### Buscar una palabra

```powershell
buscar "txt" "equipo" C:\
```

### Buscar en múltiples extensiones y directorios

```powershell
buscar "log,txt,json" "equipo" C:\ E:\
```

### Buscar múltiples palabras

```powershell
buscar "log,txt" "equipo|genexus|error" C:\ E:\
```

### Buscar errores en archivos de registro

```powershell
buscar "log,txt" "error|warning|exception" C:\Logs
```

### Buscar contenido en proyectos de software

```powershell
buscar "cs,xml,json" "HttpClient|WebPanel|Transaction" D:\Proyectos
```

### Buscar en directorios con espacios

```powershell
buscar "txt,log" "error" "C:\Mis Documentos" "D:\Mis Proyectos"
```

### Buscar en el directorio actual

```powershell
buscar "txt,md" "arquitectura"
```

### Mostrar la ayuda

```powershell
buscar
```

---

## 6. Atajos de teclado

| Tecla | Acción |
|---|---|
| `↑` | Resultado anterior. |
| `↓` | Resultado siguiente. |
| `Enter` | Abrir el archivo en Visual Studio Code. |
| `Ctrl + P` | Mostrar u ocultar la vista previa. |
| `Ctrl + U` | Desplazar la vista previa hacia arriba. |
| `Ctrl + D` | Desplazar la vista previa hacia abajo. |
| `Esc` | Salir de la búsqueda. |
| Escribir texto | Refinar los resultados. |

---

## 7. Interfaz interactiva

La interfaz se divide horizontalmente en dos paneles.

| Panel | Distribución | Contenido |
|---|---:|---|
| Superior | 45 % | Resultados de la búsqueda. |
| Inferior | 55 % | Vista previa del archivo seleccionado. |

Al desplazarte entre los resultados, la vista previa se actualiza automáticamente y resalta la línea donde se encontró la coincidencia.

---

## 8. Configuración

La función se instala en la siguiente ubicación:

```text
C:\Scripts\Funciones\buscar.ps1
```

Para modificar su configuración:

```powershell
code C:\Scripts\Funciones\buscar.ps1
```

Para aplicar los cambios sin reiniciar la terminal:

```powershell
. $PROFILE
```

---

**Versión:** 1.2  
**Sistema operativo:** Windows 11  
**Entorno:** PowerShell 7