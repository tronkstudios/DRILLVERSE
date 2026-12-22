## Qué cambia

<!-- Una o dos frases. Enlaza la issue: Closes #… -->

## Prueba manual del recorrido

<!-- La hace quien revisa, con la versión de esta rama cargada en Studio. Marca lo que hayas jugado de verdad. -->

- [ ] Sincronizado `studio/src` en el lugar (`tools/studio_sync/sincronizar_y_hornear_parcelas.luau`) sin fallos
- [ ] Play: la consola dice `[Drillverse] servidor listo` y no sale ningún error en rojo
- [ ] Entrar → la guía de Bujía señala la pantalla
- [ ] Llegar a la parcela 1 siguiendo la flecha
- [ ] Picar hasta llenar la mochila
- [ ] Vender
- [ ] Comprar un taladro
- [ ] Comprar un robot
- [ ] Abrir la parcela 2

Dónde se probó: PC / móvil real / mando / dos jugadores / guardado real

## Pruebas sin Studio

- [ ] `py tests/luau/qa_correr.py` (pega el resumen y explica cualquier fallo nuevo)

## Qué hizo el agente y qué decidí yo

- **Agente (IA):**
- **Yo:**
- **Qué habría hecho distinto:**

## Checklist

- [ ] Los campos nuevos de la partida llevan valor por defecto
- [ ] El servidor decide golpes, premios y precios; el cliente solo pide y dibuja
- [ ] Sin IDs reales de Robux, sin cajas ni suerte de pago
- [ ] Motivo y pruebas apuntados en `docs/BITACORA.md`
