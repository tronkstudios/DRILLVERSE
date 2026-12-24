# DRILLVERSE · Flujo de trabajo

> **Versión activa recuperada (24/12/2026):** abre [parcelas-studio/DRILLVERSE-Parcelas.rbxl](parcelas-studio/DRILLVERSE-Parcelas.rbxl). [Guía de Parcelas](parcelas-studio/README.md). El código activo está en `parcelas-studio/src/`; los proyectos Rojo de la raíz y `studio/src/` se conservan como versiones anteriores. Sigue la guía nueva antes de usar las instrucciones históricas de abajo. No conectes el proyecto antiguo a Parcelas.

**Al retomar el proyecto, empieza por [la guía de entorno](docs/INICIO.md).** En Windows ejecuta `py tools/inicio.py` desde la raíz. En macOS usa `python3 tools/inicio.py`. En la primera respuesta de cada sesión de desarrollo explica en español cómo comprobar Git, Python, Rojo y el complemento de Studio, compilar y conectar la copia correcta. Aplica esto a cualquier colaborador. Ejecuta el diagnóstico si tienes acceso al equipo e indica solo los pasos pendientes. Si estás en la nube, distingue sus resultados de los del PC del colaborador. No bloquees las tareas independientes. Si aparece una exportación, conserva el original y consulta places/README.md.

- Lee README.md y docs/BITACORA.md. Consulta CLAUDE.md para las reglas específicas del proyecto. Si falta un documento local, indica esa limitación.
- Trabaja desde la última versión de main en una rama limpia. Revisa los cambios ajenos y evita copiar carpetas completas entre versiones.
- El código mantenido en Git va en src/. El lugar activo de Studio sigue siendo la referencia de juego hasta validar una exportación actual de cada lugar. No sincronices el repositorio sobre el original.
- Usa incoming/, integracion-misiones/ y studio/ como referencias históricas. Guarda mapas y modelos revisados en maps/ y models/. Guarda originales redistribuibles en assets/. Las exportaciones completas se mantienen fuera del repositorio público salvo revisión y autorización específicas.
- Antes de integrar ejecuta python -m unittest discover -s tests y python tools/places.py. Si hay una exportación, compara el lugar correcto siguiendo places/README.md. Revisa git diff y registra pruebas, límites y motivos en docs/BITACORA.md.
- Distingue compilación, ejecución en Studio y pruebas de dispositivos. Conserva los datos de jugadores. No publiques en Roblox ni actives cobros como parte de una sincronización de Git.
- Tras una subida autorizada, comprueba el SHA remoto de main y comunica cualquier diferencia. No incluyas credenciales, datos de jugadores ni archivos privados.
