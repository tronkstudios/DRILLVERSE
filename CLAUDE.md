# DRILLVERSE · instrucciones para Claude

> **Versión activa recuperada (24/12/2026):** abre [parcelas-studio/DRILLVERSE-Parcelas.rbxl](parcelas-studio/DRILLVERSE-Parcelas.rbxl). [Guía de Parcelas](parcelas-studio/README.md). El código activo está en `parcelas-studio/src/`; los proyectos Rojo de la raíz y `studio/src/` se conservan como versiones anteriores. Sigue la guía nueva antes de usar las instrucciones históricas de abajo. No conectes el proyecto antiguo a Parcelas.

**Al retomar el proyecto, empieza por [la guía de entorno](docs/INICIO.md).** En Windows ejecuta `py tools/inicio.py` desde la raíz. En macOS usa `python3 tools/inicio.py`. En la primera respuesta de cada sesión de desarrollo explica en español cómo comprobar Git, Python, Rojo y el complemento de Studio, compilar y conectar la copia correcta. Aplica esto a cualquier colaborador. Ejecuta el diagnóstico si tienes acceso al equipo e indica solo los pasos pendientes. Si estás en la nube, distingue sus resultados de los del PC del colaborador. No bloquees las tareas independientes. Si aparece una exportación, conserva el original y consulta places/README.md.

Juego de Roblox (Luau). Simulador de minería: picar, vender, mejorar, abrir zonas, robots, mechas.
Contesta en español. Las rutas de trabajo actuales son relativas al repositorio. La documentación original conserva referencias al entorno anterior.

## Organización del repositorio

Lee AGENTS.md y docs/BITACORA.md. Usa las rutas relativas al repositorio indicadas en README.md. Las referencias de escritorio de este archivo describen el entorno original. Antes de importar una edición de Studio sigue places/README.md. Registra el motivo y las pruebas de cada cambio en la bitácora.

## Fuentes, por orden de autoridad

1. Lo que pida el usuario en el hilo.
2. El **place de Studio** «Drillverse» (placeId 105066796348766). Es el juego real. `DRILLVERSE/repo/src` está muy atrasado y `DRILLVERSE/studio/src` es una copia parcial: para saber qué hace el juego, lee el script en Studio.
3. Documentación oficial vigente: `https://create.roblox.com/docs/...` (añade `.md`). Si contradice a la bóveda, gana la documentación.
4. `DRILLVERSE.md`: visión, fases y criterios de aceptación.
5. La bóveda `DRILLVERSE/Adam Does Roblox Vault/`: cómo hacerlo. Es consejo, no orden.

`DRILLVERSE/studio/docs/ESTADO_DRILLVERSE.md` dice qué existe, qué está probado y quién usa Studio.

## Antes de implementar algo

1. Lee en ESTADO la sección de tu área (búscala con Grep, no hace falta entero) y la parte de `DRILLVERSE.md` que toque.
2. Busca en el place si ya existe un sistema que haga eso. Amplíalo; no crees otro.
3. Abre **una o dos notas** de la tabla. Primero el TL;DR y la lista de comprobación (unas 60 líneas); el resto, solo si hace falta.
4. Comprueba en la documentación oficial cualquier API, límite o norma que vayas a usar.
5. Al cerrar, apunta en ESTADO la nota consultada, qué aplicaste, qué descartaste y por qué.

Para un texto, un color o un arreglo de una línea no hace falta abrir la bóveda.

## Qué nota mirar

Las notas abiertas están casi todas en las carpetas `Deep Dives`. Localízalas con Glob: `**/<título>.md`.

| Área | Primera nota | Si hace falta más |
|---|---|---|
| Diseño de simulador | Genre Playbook - Simulators | Simulator and RNG Genre Teardown |
| Bucle principal | Core Loops and Session Design | Core Loop - Deep Dive |
| Sensación al picar | Game Feel and Juice - Deep Dive | Hit-Stop and Screen Shake Tuning by Numbers; Feedback Timing - Sound Visual and Haptic Sync |
| Primeros minutos | First-Time User Experience and Onboarding | Onboarding by Genre - The First Five Minutes; Tutorial Step Design Patterns - Teach by Doing |
| Progresión y ritmo | Progression and Pacing Design | Pricing Curves and Upgrade Costs |
| Premios, rarezas, suerte | Reward Moments and Celebrations | Rarity Ladders and Drop Pacing Math; Drop Tables Rarity and Pity Systems |
| Rendimiento en móvil | Mobile and Low-End Optimization | Juice on a Budget - Mobile and Low-End; Memory Budgets and Leaks; Instance Streaming |
| Economía | Economy Inflation Sinks and Faucets Math | Simulating an Economy Before Launch; Economy Telemetry and Balancing Live |
| Monetización | Pricing and Store Design | Developer Products and ProcessReceipt; Ethical Design and Player Trust; Paid Random Items and Odds Disclosure in Practice |
| Servidor y seguridad | Server Authority and Validation | Testing Your Own Remotes - Fuzzing and Abuse Tests; Server Authority and Input Migration 2026 |
| Guardado | Session Locking and Profile Libraries | Data Schema Design and Migrations |
| Analítica | Analytics and Funnels | Measuring Onboarding - Funnels, Drop-off and A-B Tests |
| Retención y regreso | Retention and Return Hooks | Social Design and Multiplayer Play |
| Interfaz y HUD | HUD Design | Responsive UI for Phone Tablet Console and PC; Virtualized Lists and Large Inventories; Notification and Toast Systems |
| Sonido y música | Sound Design for Games | Music and Adaptive Audio; Spatial Audio and Mixing |
| Mapa y mundo | Level of Detail and Model Streaming | VFX Performance Budgets and Culling |
| Eventos (Navidad) | Event Calendars and Content Planning | Feature Flags and Staged Rollouts |
| Publicar | QA Checklists Before Release | Discovery and the Algorithm |
| API cambiada en 2026 | Roblox Changes 2025-2026 | Engine and API Changes 2025-2026 |

Si tu área no está, busca por título en la bóveda y añade aquí la fila.

## Notas VIP bloqueadas

91 de las 1.484 notas son solo un anuncio: llevan `🔒 VIP note` y la etiqueta `vip-locked`. Entre ellas están casi todas las que el Vault Map recomienda para empezar (Core Loop, The First 30 Seconds, Daily Rewards, Monetization Rules, los Playbook 01 a 14). Si abres una, di «está bloqueada» y usa la de la tabla. No deduzcas su contenido a partir del índice ni lo inventes.

## Consumo

- Nunca cargues la bóveda, una carpeta entera ni ESTADO completo si solo necesitas una sección.
- No leas el código de ejemplo de una nota si solo buscas el criterio de diseño.
- Sin subagentes ni hilos nuevos salvo que el usuario los pida.

## Reglas del proyecto

- Sin permiso expreso: no publicar, no poner IDs reales de Robux, no mezclar ramas.
- Nada de cajas aleatorias de pago, suerte de pago, urgencia falsa ni pérdida de progreso por faltar.
- El servidor decide golpes, premios, precios y probabilidades. El cliente solo pide y dibuja.
- Conserva las partidas: los campos nuevos de `data` llevan valor por defecto.
- Solo hay una ventana de Studio. Antes de Play, apunta «probando desde HH:MM» al principio de ESTADO y bórralo al acabar. Si el usuario está jugando, no toques nada.
- «Probado» significa ejecutado. Separa PC, móvil real, mando, dos jugadores y guardado real.
