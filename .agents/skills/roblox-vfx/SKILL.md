---
name: roblox-vfx
description: Diseñar y ajustar efectos de Roblox en DRILLVERSE. Usar al pedir chispas de taladro, rotura de roca, polvo, recompensa rara, estelas, partículas, destellos, impactos, explosiones, haces o sacudida de cámara. Coordinar con animación y sonido sin cambiar premios ni daño.
---

# Efectos de DRILLVERSE

1. Identificar qué debe entender el jugador y desde qué cámara. Distinguir impacto repetido, rotura, botín y ataque peligroso. Reservar la mayor intensidad para el evento menos frecuente.
2. Leer el proyecto Rojo elegido y buscar el emisor actual. En el principal, seguir `src/client/Controllers/DrillController.lua` hasta `Effects.impact` y `Effects.rockBreak` de `Effects.lua`. Revisar `DrillAnimator.lua`, `SoundController.hit` y `src/client/Combat/VFX.lua` según el caso. En world, comprobar primero el mapeo de `world.project.json`. Preservar el estilo de cubos, el color por mineral y la superficie que recibe el clic.
3. Proponer un cambio pequeño y ajustable. Para un golpe, localizar el contacto de la punta, orientar las chispas hacia fuera y mantener visible la siguiente acción. Para la rotura, sincronizar sonido y destello con la confirmación existente, dejar salir fragmentos y terminar con la recogida. No conceder monedas ni calcular daño desde un efecto. Si dos eventos representan el mismo impacto, evitar dispararlo dos veces.
4. Mantener el efecto en el cliente. Para ráfagas usar `:Emit(n)` con el emisor continuo desactivado. Reutilizar instancias cuando interese, limitar los efectos simultáneos y limpiar conexiones, tweens y partículas al cambiar de objetivo o morir. Si hay piezas decorativas, evitar colisión, contacto y consultas de apuntado. Reducir primero polvo, brillos y objetos lejanos en móvil. Respetar preferencias de movimiento reducido y evitar destellos rápidos de pantalla completa.
5. Contrastar la lectura a distancia normal y de cerca en una copia local. Observar antes del golpe, contacto, máxima expansión y final. Probar dos taladros a la vez, minado sostenido con velocidad alta, cámara pegada a la roca y salida de la zona. Comprobar que se libera el efecto y que se puede seguir apuntando. Informar de lo observado y las pruebas que falten. Compilar no demuestra que la animación se vea bien.

## Referencias opcionales

Consultar `references/vfx-design.md` para ritmo y color, `references/vfx-motion.md` para estelas, `references/vfx-camera-world.md` para cámara y `references/vfx-craft.md` secciones 3, 5 y 6 para partículas, coste y comprobación. Son lecturas de RoClicks y Roqer con licencias adjuntas. Aplicar sus principios al código actual. El paquete local prescinde de sus plantillas, scripts y procesos de subida. Usar las herramientas que anuncie Studio y los recursos propios del juego.

- https://github.com/zriptic/roclicks-skills/tree/main/roblox-vfx
- https://create.roblox.com/docs/effects/particle-emitters
