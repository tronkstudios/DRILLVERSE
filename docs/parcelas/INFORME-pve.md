# PvE, robots de combate y jefes en modo parcelas (20-12-2026)

Trabajo hecho en una copia en la nube de `parcelas-studio/studio/src`. En el PC solo he leído, sin
Studio. No he tocado los archivos del hilo del mapa (Parcelas, Mapas, ParcelasHorno, Bosque*, MapService,
MapSenderos, Travel*, GameService, HUD, guía de Bujía, Tutorial, Decorado). El mundo PvE
(`Map.Bosque.MapaSalvaje`, «Bosque Salvaje») y su puerta en la plaza se quedan como están.
Sin commit: lo instala y lo commitea el hilo del mapa.

## Qué hay ya (de antes) y qué cambia

| Pieza | Antes | Ahora |
|---|---|---|
| Mundo PvE | Bosque Salvaje: 4 campamentos, taller de Brainbots y punto seguro. Se abre con la parcela 2 | Igual |
| Bichos | 7 especies, oleadas, un solo jefe (Rey Pinzón) | **Un jefe por campamento**: Rey Pinzón, Jabalí Tostadón, Reina Remachina y Gran Seta Traca, con corona dorada |
| Vida de los jefes | 400 golpes (4-5 min a solas) | **60 a 80 golpes** (cerca de 1 min con un Brainbot) |
| Caer | Health = 0, pantalla de muerte y reaparición | **Nadie muere**: con un golpe de sobra, Bujía te rescata, con la vida llena, 3 s sin golpes y de vuelta al campamento seguro. No pierdes nada |
| Robots de combate (Brainbots) | 9, se compran y mejoran con monedas + chatarra + núcleo. Precios de la economía de regiones (de 0,8 a 4 min de picar en parcelas) | **Precios de parcelas**: de 3 a 10 min de picar según la rareza, siempre por debajo del taladro que estás ahorrando |
| Monedas del PvE | Tabla de regiones y sin techo | **Tabla de parcelas** y **techo**: las bajas pagan como mucho 12 min de picar por hora. Después siguen dando chatarra, núcleos y trofeos |
| Recompensa de jefe | 40 bajas de monedas | **Tabla propia**: la 1.ª vez 8 min de picar (10 la Seta), después 3 min (3,5 la Seta), como mucho 3 jefes pagados por hora. Además 25-40 de chatarra, 1 núcleo y la 1.ª vez una pintura de Brainbot |
| Robots mineros | Tienda con compra y mejora por monedas (hilo de robots) y techo del hilo de balance | Sin cambios |

El PvP sigue apagado. No hay cajas de pago ni Robux. Los avisos solo dicen los minutos que faltan, sin cuentas atrás.

## Balance (medido con el código real: `tests/luau/qa_pve_balance.luau`, salida en `simulacion_pve.txt`)

- **Cazar sin parar paga el 39 % de lo que paga picar** en todas las parcelas: picar sigue siendo lo principal. El techo llega a los 31 min de caza seguida.
- **En una hora**, el jugador medio (15 min cazando y 1 jefe) saca el 14-15 % de sus monedas del PvE y gana el 90 % de lo que ganaría picando. A cambio consigue la chatarra para las mejoras.
- **Como mucho**, una hora entera de PvE paga 22,5 min de picar (el 38 % de una hora picando).
- **Robots** (tope del 25 %): con la cuadrilla normal no pasan del 25 % en ningún perfil. Con la cuadrilla llena se pasan solo si cazas 40 min o más en la parcela 2: un 26 %.
- Aviso sobre el balance de robots (no lo he cambiado): con lo que pica el jugador medio, solo picando, los robots se quedan en el 10-11 % en las parcelas 10-12. En las parcelas 2-8 están entre el 12 y el 19 %.
- **Brainbots**: Pumpum 3.600 (parcela 2), Cangrejo 9.600, Tostadora 39.000, Capibarra 140.000, Brocodrilo 390.000, Saxofante 1,2 M, Pingüino 3,4 M, Gallo 33 M y Pizzapulpo 300 M. Las 5 mejoras cuestan 1,5 veces el precio y 450 de chatarra (unos 35 min de caza).

## Cómo probarlo

**Sin Studio** (desde `parcelas-studio`, después de aplicar el diff):
```
git apply pve-parcelas.diff        (o copia los archivos de studio/ y tests/ de esta carpeta)
py tests/luau/qa_correr.py pve      → qa_pve 10/10, qa_pve_parcelas 8/8, qa_pve_balance 4/4 (imprime las tablas)
py tests/luau/qa_correr.py brainbots → 14/14
py tests/luau/qa_correr.py --jugable → fallan solo las 4 de antes (qa_cantera, qa_combate_ninos, qa_renacer, qa_saldo), que esperan el modo regiones
```

**En Studio (Play)**:
1. Abre la parcela 2 y entra por la puerta «BOSQUE SALVAJE» de la plaza.
2. Pega a los bichos. Cada baja da monedas y chatarra. En el taller se ve la fila «Monedas» con el techo.
3. Déjate pegar sin defenderte. No mueres: sale «¡Uf! Bujía te ha rescatado» y apareces en el campamento seguro con la vida llena.
4. Espera a la 5.ª cacería de un campamento. Sale su jefe con corona. Al vencerlo sale «¡Primera vez que vences a…! +X monedas».
5. En el taller, compra el Pumpum (3.600) y súbele un nivel.

## Archivos

Cambian `server/Services/CombatService.lua` y `PveService.lua`, y en `shared/` cambian `Config/Pve.lua`, `Config/Brainbots.lua`, `Config/Combat.lua`, `PveFormulas.lua` y `EnemyModels.lua`. En las pruebas cambian `qa_brainbots` y `qa_pve`, y hay dos nuevas: `qa_pve_parcelas` y `qa_pve_balance`.
Cada cosa se puede apagar por separado: `Combat.ENEMIES_KILL = true` vuelve a dejar que los enemigos maten, `Pve.CAP.minutes` cambia el techo y `Pve.BOSS_REWARD` cambia lo que dan los jefes.

## Sin probar

No lo he probado en Studio ni en Play. Faltan la corona de los jefes nuevos vista en 3D, el rescate en pantalla (no he cambiado el cliente: es un salto al punto seguro) y si la fila más larga del taller cabe en móvil (el texto se encoge solo).
