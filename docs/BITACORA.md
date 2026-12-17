# Bitácora técnica de DRILLVERSE

## 17 de diciembre de 2026 · Organización del proyecto

**Motivo.** Integrar las ramas en main conserva el historial, pero el código del repositorio y las ediciones de Studio pueden divergir. Separar originales, fuentes, pruebas y resultados permite revisar cambios y reconstruir versiones sin sobrescribir el mundo de trabajo.

**Decisiones.** Se mantiene src/ para las fuentes de Rojo. El archivo antiguo pasa a places/historico/ y las compilaciones se escriben en builds/. Se unifican los nombres de audio e iconos. Las pruebas de Studio van en tests/studio/. Los directorios maps/, models/ y assets/animations/ quedan preparados para exportaciones revisadas. Los modelos que se generan con código permanecen en sus módulos.

**Mundo abierto.** Se incorporaron a src/world/ los cinco módulos de mechas del paquete mechas-v2, incluidos el controlador y los módulos compartidos. Se quitó del proyecto del mundo la ruta inexistente a GachaService porque sus scripts de arranque no la usan. Las implementaciones de cápsulas siguen disponibles en los paquetes de referencia. Se conservan las versiones anteriores para comparar.

**Validación.** Rojo 7.7.1 generó los dos lugares con 82 rutas de scripts en el principal y 79 en el mundo abierto. La prueba de comparación contra una copia del principal dio 82 coincidencias. Se ejecutaron la vista previa de Syncback y la prueba de diferencias con scripts duplicados. Compilar no demuestra que los módulos funcionen juntos en Play.

**Siguiente comprobación.** Exportar los lugares actuales y seguir la [guía de recuperación](../places/README.md). Validar el recorrido en Studio antes de cambiar la referencia del juego. No se modificó ni publicó ninguna experiencia de Roblox.

## 17 de diciembre de 2026 · Inicio en cada equipo

Para evitar que un colaborador dependa de la instalación de otro, README, AGENTS y CLAUDE enlazan una [guía común](INICIO.md). El diagnóstico consulta las versiones locales y busca copias en la raíz, snapshots/ y, si se llama DRILLVERSE, la carpeta superior. No abre los mundos ni instala herramientas. El complemento y la conexión se comprueban en Studio.

Se probaron la detección de copias, el diagnóstico con y sin Rojo en PATH y la compilación local con Rojo 7.7.1. Falta validar la conexión desde cada equipo y comparar la exportación actual. Esta entrada solo afecta al arranque del entorno y se puede revertir sin tocar los scripts del juego.

## 17 de diciembre de 2026 · Comparación de copias binarias

La vista previa anterior cubría solo los contenedores principales y omitía scripts vecinos. El nuevo comando tools/extraer.py amplía la extracción a los servicios de scripts y admite .rbxl directamente. Genera un proyecto independiente bajo snapshots/ para que Syncback nunca modifique la configuración de trabajo. Se probaron dos extracciones locales y se compararon rutas y contenidos. Mantener el archivo fuente intacto ante advertencias de compatibilidad del terreno. El resultado contiene código y modelos compartidos, sin sustituir el mapa original.

## Para futuras entradas

Indica fecha, motivo, decisión, rutas afectadas, pruebas ejecutadas, pendientes y cómo revertir. Para recuperar la estructura previa consulta el commit 812e72f en una carpeta separada.
