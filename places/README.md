# Cómo recuperar y comparar los lugares

> **Versión activa recuperada (24/12/2026):** abre [parcelas-studio/DRILLVERSE-Parcelas.rbxl](../parcelas-studio/DRILLVERSE-Parcelas.rbxl). [Guía de Parcelas](../parcelas-studio/README.md). El código activo está en `parcelas-studio/src/`; los proyectos Rojo de la raíz y `studio/src/` se conservan como versiones anteriores. Sigue la guía nueva antes de usar las instrucciones históricas de abajo. No conectes el proyecto antiguo a Parcelas.

El archivo de historico/ se conserva para poder consultar la versión anterior. Los resultados de builds/ se pueden regenerar. Ninguno sustituye la copia de Studio.

1. Detén Play y guarda cada lugar desde Studio mediante Archivo → Guardar en archivo como. Conserva un respaldo privado de cada .rbxl y una exportación XML .rbxlx con fecha y versión. No uses builds/ como destino. Guarda una segunda copia fuera de la carpeta de Git.
2. En la raíz del repositorio crea snapshots/ y coloca allí copias de trabajo llamadas principal.rbxlx y, si existe el segundo lugar, mundo.rbxlx. Las exportaciones y los informes locales están excluidos de Git.
3. Ejecuta los comandos correspondientes en una terminal desde la raíz con Python 3.10+ y Rojo 7.7.1 disponibles en PATH.

```sh
python tools/places.py --compare snapshots/principal.rbxlx --preview
python tools/places.py --project world --compare snapshots/mundo.rbxlx --preview
```

En Windows puedes usar py en lugar de python. Los resultados quedan en reports/default.json y reports/world.json. Cada ejecución reemplaza el informe de ese lugar. Las rutas se comparan por nombre, clase y contenido de los scripts. Revisa a mano duplicados, cambios de nombre, recursos externos y referencias construidas dinámicamente. El inventario de clases e IDs literales sirve de orientación. El informe no comprueba permisos, geometría ni equivalencia visual.

## Importación controlada

La opción --preview ejecuta Rojo Syncback con --dry-run --list en un directorio temporal vacío con los dos scripts de arranque. Por eso enumera toda la extracción prevista. El informe JSON compara con el código de Git. El proyecto syncback.project.json se limita a Shared, Server y Client. Workspace, Terrain y otros servicios quedan en el respaldo privado.

Para integrar, utiliza una rama aislada. Revisa cada diferencia antes de trasladar scripts a src/. Exporta modelos seleccionados como .rbxm o .rbxmx y conserva el terreno completo en la copia del lugar. Comprueba derechos de distribución antes de versionar recursos. Mapea en el proyecto Rojo solo los modelos necesarios y evita duplicar objetos creados durante la partida. Reconstruye y abre el resultado local en Studio. Verifica permisos, enlaces, aspecto, recorrido y guardado aislado antes de considerar equivalente la copia. No uses rojo serve sobre el original durante la migración.

[Archivos de lugar](https://create.roblox.com/docs/es-es/projects/place-files) · [Syncback](https://create.roblox.com/docs/projects/rojo/syncback)

## Copia binaria del lugar principal

Conserva una copia privada intacta. Desde la raíz ejecuta `py tools/extraer.py "snapshots/drillverse.rbxl"` o sustituye la ruta entre comillas por la de tu archivo. En macOS usa python3. El script compila la referencia, crea una carpeta local nueva en snapshots/ y muestra una previsualización. Acepta en Rojo solo si los destinos pertenecen a la nueva carpeta. El comando usa extraccion.project.json en una copia de trabajo aislada.

En snapshots/revision-… encontrarás comparacion.json, los scripts y codigo.rbxlx. Las raíces son ReplicatedStorage/Shared, ServerScriptService y StarterPlayer/StarterPlayerScripts. Incluyen los scripts de arranque independientes. Workspace, Terrain y ServerStorage quedan fuera. Este archivo de código no permite recuperar por sí solo el mundo. Si hay diferencias, revisa los dos lados antes de pasar módulos a src/. Mantén el archivo original y los informes fuera del repositorio público.
