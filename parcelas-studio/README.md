# DRILLVERSE — versión Parcelas recuperada

**Versión jugable recomendada:** [DRILLVERSE-Parcelas.rbxl](DRILLVERSE-Parcelas.rbxl).
Guardada en Studio el 22/12/2026 a las 13:41:42 (hora local), recuperada del USB y comprobada en Play en PC el 23/12. Contiene la plaza, Bujía, las cápsulas, la Caja Fuerte, las 12 parcelas y sus recursos integrados. Sigue siendo un archivo local de desarrollo; no se ha publicado en Roblox.

## Cómo abrirlo en otro PC

1. Instala [Roblox Studio](https://create.roblox.com/) y [Git](https://git-scm.com/downloads).
2. Clona el repositorio si no lo tienes: `git clone https://github.com/tronkstudios/DRILLVERSE.git`. Si ya tienes cambios, consérvalos en tu rama antes de actualizar. Usa `git status` y `git pull --ff-only origin main` cuando tu rama main esté limpia.
3. Abre **parcelas-studio/DRILLVERSE-Parcelas.rbxl** desde Studio. Pulsa Play. Para editar, detén Play y guarda con Ctrl+S. El mapa está integrado en ese archivo.
4. Si necesitas modificar código con IA, abre la carpeta del repositorio en Claude Code o Codex. Abajo están Rojo y MCP.

## Rojo y MCP

- Instala [Rojo 7.7.1](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1) para tu sistema y su plugin (`rojo plugin install` si falta).
- Desde la raíz del repositorio: `rojo serve parcelas-studio/default.project.json --address 127.0.0.1 --port 34872`.
- En **una copia de trabajo de Parcelas**, detén Play, pulsa Plugins → Rojo → Connect, usa 127.0.0.1:34872. Comprueba que se llama DRILLVERSE-Parcelas y revisa los cambios. Cancela si propone borrar o modificar elementos inesperados. Guarda la copia y desconecta al terminar.
- El proyecto Rojo solo administra scripts. Conserva los demás objetos del archivo original. Los builds de este proyecto contienen solo scripts: **no los abras para jugar**. No conectes el proyecto raíz `default.project.json` ni `world.project.json` a Parcelas.
- En Studio, Assistant → Settings → MCP Servers → Enable Studio as MCP server. Usa Quick Connect para tu cliente. La configuración de Claude Code en `.mcp.json` corresponde a Windows y usa el servidor oficial local; en otros sistemas sigue la [documentación de Roblox](https://create.roblox.com/docs/studio/mcp). No compartas tokens ni ajustes de cuenta. Pide a la IA identificar el archivo correcto antes de editarlo.

## Qué contiene

- `src/`: 209 scripts Luau activos extraídos del archivo exacto, con rutas de Studio y configuración Rojo. El archivo completo contiene además 33 scripts de respaldo o fuera de los servicios mapeados; se conservan dentro del .rbxl.
- `recursos/modelos-extraidos/`: 26 modelos de la exportación para editar por separado.
- `recursos/arte-original/`: imágenes originales adicionales del respaldo. Los materiales idénticos ya presentes continúan en [assets](../assets/), incluidos los iconos y sonidos. Los archivos con diferencias relevantes se conservan como variantes sin sobrescribir los del compañero.
- `referencia-fuentes/` y `referencia-qa/`: fuentes y herramientas históricas del respaldo. Pueden diferir de Studio; no son el código activo y no se ejecutan automáticamente. Sus rutas y pruebas pueden necesitar adaptación.
- `../.agents/skills/` y `../.claude/skills/`: 12 guías de IA con licencias y referencias. [Guía rápida](../docs/skills/Guia-DRILLVERSE.txt).

## Comprobaciones

- Identidad SHA-256 del archivo: 67042485886349342bccf26ac370be0350e54906aeb6d749a592d302437b5c8e
- Código: revisión de correspondencia de los 209 scripts con sus fuentes serializadas del .rbxl, compilación de Luau y Rojo correctas. Sin coincidencias de patrones usuales de credenciales en el análisis del place (incluidas las secciones descomprimidas) y los archivos de texto nuevos.
- Play en PC: plaza, HUD, Bujía y ruta a la parcela observados el 23/12. Las pruebas completas de economía, multijugador, móvil, guardado real, compras y sincronización en Studio siguen pendientes.
- El ZIP completo, archivos privados, cachés, copias antiguas y biblioteca de terceros no se publican. El mapa y los modelos del .rbxl preservan su estado original.

Pruebas de los proyectos antiguos (sin modificar su código): los dos builds de raíz correctos; suite Python 10 correctas, 2 fallos previos (niveles y precios), 2 omitidas por falta de Pillow. No son pruebas del lugar Parcelas.
