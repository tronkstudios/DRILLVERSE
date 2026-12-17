# DRILLVERSE · Integración en Studio
Base comprobada en tronkstudios/DRILLVERSE, commit 1f668ac. Revisa antes qué copia sincroniza Rojo. Conserva los cambios del equipo y trabaja en una rama.

1. Desde la raíz del proyecto ejecuta `git apply --check /ruta/DRILLVERSE.patch` y después `git apply /ruta/DRILLVERSE.patch`. Si difiere la versión, adapta los cambios en Icons, HudController y SquadController manualmente. Icons.lua es una copia de consulta del módulo ya parcheado.
2. Importa únicamente Atlas1.png y Atlas2.png como imágenes en Studio bajo el propietario de la experiencia. Cada atlas mide 1024 × 1024 con 16 celdas de 256. Los PNG individuales son opcionales.
3. En src/shared/Icons.lua sustituye los ceros de `local atlas = {0, 0}` por los IDs numéricos de las imágenes en ese orden. Comprueba permisos y carga. El valor cero conserva los dibujos anteriores. Si un ID falla, vuelve a cero mientras lo corriges.
4. Sincroniza y prueba en Play en PC y móvil. Al aumentar el saldo la moneda simula un giro, al llenar la mochila esta salta una vez. Los iconos hijos directos de botones reaccionan a Activated. Comprueba que Mis robots muestre la pareja, que la tienda muestre uno y que no cambien precios, controles ni zonas táctiles. Para desactivar el movimiento cambia motion a false.
5. Los nombres de PNG coinciden con las claves del módulo. Para controles del lugar que no usen Icons.new, llama a `Icons.new(button, "power", {Size = UDim2.fromOffset(28,28)})` con la clave y posición correspondientes. Evita duplicar imágenes. Los extras quedan disponibles para esos controles. No publiques sin revisar el resultado.

La demo HTML se abre en navegador y simula las reacciones. La animación real se ejecuta en Luau mediante TweenService. Los archivos PNG son estáticos.
