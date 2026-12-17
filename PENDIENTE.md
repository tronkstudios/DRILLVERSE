# DRILLVERSE: lo que queda por hacer

Foto del 17-12-2026 a las 12:40 (hora de Madrid), con varios hilos todavía trabajando. El detalle de cada área está en `studio/docs/ESTADO_DRILLVERSE.md`.

**Importante:** el juego real es el que está en Roblox Studio. La carpeta `studio/` es una copia parcial de su código y no basta para reconstruirlo. Nada de esto está publicado.

## 1. Decisiones de josemi

- [ ] **Iconos:** subir los iconos con la cuenta dueña del juego, o dar permiso al juego para usarlos. Ahora Roblox los niega y se dibujan con cuadraditos, que pesan más.
- [ ] **Jugadores por servidor:** ¿bajar de 60 a 8? Solo hay 8 minas. Se cambia en el Creator Hub.
- [ ] **Intro:** ¿acortarla de 12 a 3 segundos?
- [ ] **Móvil de pruebas:** ¿qué teléfono modesto usamos? No hay ninguna medida en un móvil real.
- [ ] **Precios de la tienda:** 49, 79 y 99 Robux, sin aprobar. La tienda está oculta y todos los identificadores están a cero: no puede cobrar.
- [ ] **Iconos nuevos:** pedir los 25 a ChatGPT con `docs/ICONOS_PARA_CHATGPT.md` y dejarlos en `drillverse iconos\Nuevos`.
- [ ] **Plan de la auditoría:** se dio luz verde a la parte de rendimiento; el resto está por aprobar. [Auditoría y plan](https://claude.ai/artifact/H6nJdRjgTRzJzQgKoEhBH3).

## 2. A medias ahora mismo

| Área | Cómo está | Qué falta |
|---|---|---|
| Tutorial de Bujía | Código escrito, sin instalar en Studio y sin probar | Instalarlo y jugarlo entero |
| Premios del día, mina sin conexión y Megaveta | Código escrito; su hilo lo estaba instalando y probando a las 12:21 | Terminar la prueba: cobros dobles, cambio de día, ausencias, dos jugadores |
| Rediseño de la interfaz | Diseño anunciado en ESTADO | Guardarlo en Studio y hacer capturas |
| Nieve de la interfaz en Navidad | Parche escrito | Instalarlo junto con la interfaz nueva y probarlo |
| 32 puestos de VENDER junto a las minas | Puestos en el mapa | Probar que se vende en todos |
| Rendimiento del mapa | Herramienta escrita, sin aplicar | Medir, aplicar, comprobar el aspecto |
| Rocas con «?» | Cristales recolocados | Verlos en una partida |
| Comando `/demo` | Instalado en Studio | Probarlo |

Los archivos de arranque de `studio/src` ya llaman al tutorial, aunque no esté instalado en Studio.

## 3. Pruebas pendientes

- [ ] **La demo completa con cuenta nueva.** Estaba prevista para las 06:30 del 17-12 y no se hizo. [Guion de la demo](https://claude.ai/artifact/Kam6bVUVQB6tNs7QRcc1xZ).
- [ ] Móvil real y mando.
- [ ] Dos jugadores a la vez: misma roca, Megaveta y combate.
- [ ] Guardado real: en Studio no se guarda nada, así que nunca se ha probado.
- [ ] Escuchar la música y los efectos con oído humano.
- [ ] Repetir las pruebas completas de monetización y de las misiones de Bujía, porque hubo cambios después.

## 4. Fallos abiertos

- [ ] **Vagoneta:** al bajar, la cámara se queda lejos y alta. Sin reproducir.
- [ ] **Vagoneta:** un enemigo fuerte podría matar al pasajero. Visto en el código, sin reproducir.

## 5. Para después de la presentación

- [ ] Guardar en GitHub una copia completa del juego de Studio (ver el punto 6).
- [ ] Unir la decoración que no se toca, reciclar las rocas, simplificar lo lejano y crear la zona de mechas solo cuando haga falta.
- [ ] Medir qué hacen los jugadores antes de publicar.
- [ ] Compra de prueba y guardado real antes de activar la tienda.
- [ ] Olas 2 y 3 de la tienda. No se vende suerte, azar ni monedas.

## 6. Qué no está en GitHub

- El mapa, las rocas talladas (`GemKit`) y las demás piezas hechas en Studio.
- Código que solo está en Studio, entre otros: tesoros (`Config/Treasures`), aspectos (`Config/Skins`), combate del servidor, controlador de mechas y el comando `/demo`.
- Las versiones nuevas de guardado y de compras. Las copias de `DataService` y `MonetizationService` en `studio/src` son antiguas: **no pegarlas en Studio**.
- La bóveda de notas, porque es material de terceros y este repositorio es público.

`src/` y `Drillverse.rbxlx`, en la raíz, son de una versión anterior (v0.1.9).
