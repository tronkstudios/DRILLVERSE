# DRILLVERSE

Juego de Roblox para niños pequeños: picas rocas con un taladro, vendes lo que llevas en la mochila, compras taladros y robots mejores y abres parcelas nuevas. Lo hace TronkStudios como proyecto final en grupo.

[Arquitectura](docs/arquitectura.md) · [Recorrido de la demo](docs/recorrido.md) · [Guion de la demo](docs/demo.md) · [Decisiones y recortes](docs/decisiones.md) · [Pruebas con jugadores](docs/entrevistas/README.md) · [Bitácora](docs/BITACORA.md) · [Guía de entorno](docs/INICIO.md)

## Ficha

| | |
|---|---|
| Qué es | Simulador de minería incremental («modo parcelas»): 12 parcelas; la siguiente se abre con más potencia de taladro. |
| Para quién | Niños de unos 5 años que juegan en Roblox (PC y móvil). |
| Dónde se juega | Experiencia de Roblox «DRILLVERSE» (place 105066796348766). Ahora es **privada**: solo entran sus colaboradores desde Studio. |
| Versión jugable | La de `main` del 22-12-2026 (commit 0a397d6), cargada en `Parcelas-Studio.rbxl` y probada en Play en PC ese día. **Aún no está publicada en el place** (ver [decisiones](docs/decisiones.md)). En pantalla sigue poniendo «v0.1.9» (`Config/Version`): **pendiente** de cambiar. |
| Modelo de ingresos | **Pendiente.** La tienda de Robux está oculta y todos sus IDs están a cero, así que no puede cobrar. No se venden cajas aleatorias, suerte ni monedas. Faltan los números: coste al mes, quién paga, cuánto y cuántos jugadores hacen falta. |
| Ficha v2 | **Pendiente**: se escribe después de las pruebas con jugadores de fuera ([docs/entrevistas](docs/entrevistas/README.md)). |

## Arrancar el juego desde cero

El juego tiene dos partes: el **mundo** (mapa, terreno y piezas), que vive en un archivo de lugar de Roblox, y el **código**, que vive en este repositorio, en `studio/src`. Una herramienta copia el código de Git dentro del lugar abierto en Studio.

### 1. Herramientas

- [Roblox Studio](https://create.roblox.com/) con una cuenta que sea colaboradora de DRILLVERSE.
- [Git](https://git-scm.com/downloads) y [Python 3.10 o posterior](https://www.python.org/downloads/).
- En Windows, PowerShell. En macOS, cambia `py` por `python3`.

### 2. Clonar

```powershell
git clone https://github.com/tronkstudios/DRILLVERSE.git
cd DRILLVERSE
```

### 3. Abrir el mundo

- **Opción A (equipo):** en Studio abre la experiencia DRILLVERSE desde «Mis experiencias» o «Compartidas conmigo». Hace falta que el dueño te añada con el botón Colaborar.
- **Opción B (copia local):** abre un archivo `.rbxl` del mundo de parcelas. Está en el PC de josemi (`parcelas-studio/Parcelas-Studio.rbxl`) y **no** se sube a este repositorio porque es público y pesa unos 5 MB. Pídelo al equipo.

**Pendiente:** no hay ninguna forma de levantar el mundo solo con lo que hay en Git. Ver [decisiones](docs/decisiones.md).

### 4. Cargar el código de Git en el lugar

En una terminal, desde la raíz del repositorio, deja corriendo:

```powershell
py tools/studio_sync/servir_src.py 34902
```

En Studio, con el lugar abierto en modo Edit, pega en la barra de comandos (o ejecuta con el asistente) el contenido de `tools/studio_sync/sincronizar_y_hornear_parcelas.luau`. Copia todos los scripts de `studio/src`, renueva los módulos y vuelve a construir parcelas, plaza y gachapón. Al acabar devuelve qué scripts han cambiado y si ha fallado alguno.

### 5. Jugar

Pulsa **Probar** (Play) en Studio. En la consola deben salir `[Drillverse] servidor listo` y ningún error en rojo. Studio avisa de que sin publicar no se guarda la partida: es normal.

### 6. Pruebas sin Studio

```powershell
py tests/luau/qa_correr.py
py -m unittest discover -s tests
```

Las pruebas de `tests/luau` ejecutan el código real de `studio/src` sobre un Roblox simulado (necesitan `luau` en el PATH). Qué mira cada una: `tests/luau/QA_LEEME.md`. Algunas todavía esperan el mapa de antes del modo parcelas y fallan; la lista está en `docs/parcelas/INFORME-montaje.md`.

### Claves y datos

El juego no usa claves ni variables de entorno: Roblox da el guardado (DataStore) y las compras. Por eso no hay `.env.example`. Las partidas se guardan con la clave `player_<UserId>`. No se suben datos de jugadores ni archivos privados.

## Estructura

| Ruta | Qué hay |
|---|---|
| `studio/src` | **Código del juego actual**: servidor, cliente, módulos comunes, audio, Navidad. Ver [arquitectura](docs/arquitectura.md). |
| `studio/docs/ESTADO_DRILLVERSE.md` | Qué está hecho, qué se ha probado y cómo, día a día |
| `tools/studio_sync` | Copiar `studio/src` dentro del lugar abierto en Studio |
| `tests/luau`, `tests/studio`, `tests` | Pruebas sin Studio, guiones para Studio y pruebas de las herramientas |
| `tools/economia` | Simulaciones de ritmo y economía (`partida.py`, `sim_pve.py`) |
| `assets` | Iconos, sonidos e imágenes propios |
| `docs` | Documentos del proyecto y bitácora |
| `src`, `default.project.json`, `world.project.json` | Versión anterior (v0.1.9) que se compila con Rojo. **No** es el juego actual. |
| `incoming`, `integracion-misiones`, `places`, `snapshots` | Referencias e importaciones de versiones anteriores |

## Cómo trabajamos

- `main` es la versión que se enseña. Cada tarea va en su rama y entra en `main` con una PR que revisa otra persona del equipo, con la prueba manual del recorrido (plantilla en `.github/pull_request_template.md`).
- Cada cambio deja motivo y pruebas en la [bitácora](docs/BITACORA.md) y en `studio/docs/ESTADO_DRILLVERSE.md`.
- «Probado» quiere decir ejecutado. Se separa PC, móvil real, mando, dos jugadores y guardado real.
- Se usa un agente de IA (Claude). En cada PR se dice qué hizo el agente y qué decidió la persona.
- No se publica en Roblox ni se activan cobros sin permiso expreso del equipo.

## Dónde equilibrar

`studio/src/shared/Config/` (parcelas, taladros, robots, premios) y `studio/src/shared/Formulas.lua`.
