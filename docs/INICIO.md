# Retomar DRILLVERSE en otro ordenador

> **Versión activa recuperada (24/12/2026):** abre [parcelas-studio/DRILLVERSE-Parcelas.rbxl](../parcelas-studio/DRILLVERSE-Parcelas.rbxl). [Guía de Parcelas](../parcelas-studio/README.md). El código activo está en `parcelas-studio/src/`; los proyectos Rojo de la raíz y `studio/src/` se conservan como versiones anteriores. Sigue la guía nueva antes de usar las instrucciones históricas de abajo. No conectes el proyecto antiguo a Parcelas.

Cada persona trabaja con su propia copia de Git. GitHub guarda el historial, Rojo convierte los archivos en lugares y Roblox Studio permite abrirlos y jugar. La primera vez sigue los pasos en orden. Si ya tienes las herramientas, empieza por el diagnóstico y omite lo que esté listo.

## 1. Preparar el equipo

Instala [Roblox Studio](https://create.roblox.com/), [Git](https://git-scm.com/downloads) y [Python 3.10 o posterior](https://www.python.org/downloads/). En Windows abre PowerShell desde la carpeta que contiene README.md y default.project.json. Si ya tienes un repositorio, consérvalo y revisa sus cambios. Si todavía no tienes uno, ejecuta esto desde una carpeta que no contenga el juego original.

```powershell
git clone https://github.com/tronkstudios/DRILLVERSE.git DRILLVERSE-dev
cd DRILLVERSE-dev
```

Ejecuta `py tools/inicio.py`. En macOS usa `python3` en lugar de `py` en toda la guía. Si la copia es antigua y falta ese archivo, revisa primero `git status`. Con main limpio, usa `git pull --ff-only origin main`. Si hay trabajo local, guárdalo en tu rama antes de actualizar. No descartes cambios para seguir esta guía.

## 2. Instalar Rojo una vez

1. Descarga [Rojo 7.7.1](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1) para tu sistema. En Windows x64 extrae el ZIP y coloca rojo.exe en una carpeta estable como C:\Tools\Rojo.
2. En Windows busca «Editar las variables de entorno de esta cuenta». En Path de usuario añade la carpeta que contiene rojo.exe como entrada nueva. Conserva las demás entradas. En macOS coloca el ejecutable en una carpeta de tu PATH.
3. Abre otra terminal en el repositorio y ejecuta `rojo --version`. La versión probada es 7.7.1. La extensión de VS Code por sí sola no instala el comando.
4. Si el complemento falta en Studio, cierra Studio, ejecuta `rojo plugin install` y vuelve a abrirlo. Comprueba Plugins → Rojo. Si ya existe, evita reinstalarlo sin revisar su versión. [Instalación oficial](https://rojo.space/docs/v7/getting-started/installation/).

## 3. Arrancar y probar en local

Desde la raíz, ejecuta estos comandos uno a uno. Si falla alguno, revisa el mensaje antes de continuar.

```powershell
py tools/inicio.py
py -m unittest discover -s tests
py tools/places.py
rojo serve default.project.json --port 34872
```

Deja abierta la terminal. En Studio abre desde archivo **builds/default.rbxlx**. En Plugins → Rojo conecta a localhost, puerto 34872. Revisa los cambios propuestos antes de aceptarlos. Si ves borrados inesperados, cancela. Prueba Play y Stop. Al acabar desconecta el complemento y pulsa Ctrl+C en la terminal.

Para el mundo abierto usa `rojo serve world.project.json --port 34872` después de detener el anterior y abre **builds/world.rbxlx**. Empareja siempre el archivo y el servidor del mismo lugar.

## 4. Conservar lo que ya hay en Studio

La compilación sustituye los archivos generados de builds/. Guarda las ediciones de Studio por separado. Si el diagnóstico detecta una copia, valida con su autor qué lugar y fecha representa. Conserva el original en privado. Para comparar, guarda una copia XML en snapshots/principal.rbxlx y sigue la [guía de comparación](../places/README.md). Para un .rbxl del lugar principal usa directamente el procedimiento binario de esta guía.

No conectes Rojo al lugar original durante la migración. No subas el mundo completo a un repositorio público sin revisarlo. Los cambios hechos en Studio requieren exportación y revisión para llegar a Git.

## 5. Trabajar entre dos

Con main limpio y actualizado crea una rama por tarea, por ejemplo `git switch -c mejora/hud-movil`. Acordad quién integra el lugar si ambos tocáis la misma zona. Antes de subir revisa `git status`, añade solo los archivos de tu tarea con `git add` y comprueba `git diff --cached`. Registra motivo y pruebas en la [bitácora](BITACORA.md). Tras el commit sube la rama y revisad los cambios antes de integrarlos.

## Copia binaria del lugar principal

Conserva una copia privada intacta. Desde la raíz ejecuta `py tools/extraer.py "snapshots/drillverse.rbxl"` o sustituye la ruta entre comillas por la de tu archivo. En macOS usa python3. El script compila la referencia, crea una carpeta local nueva en snapshots/ y muestra una previsualización. Acepta en Rojo solo si los destinos pertenecen a la nueva carpeta. El comando usa extraccion.project.json en una copia de trabajo aislada.

En snapshots/revision-… encontrarás comparacion.json, los scripts y codigo.rbxlx. Las raíces son ReplicatedStorage/Shared, ServerScriptService y StarterPlayer/StarterPlayerScripts. Incluyen los scripts de arranque independientes. Workspace, Terrain y ServerStorage quedan fuera. Este archivo de código no permite recuperar por sí solo el mundo. Si hay diferencias, revisa los dos lados antes de pasar módulos a src/. Mantén el archivo original y los informes fuera del repositorio público.
