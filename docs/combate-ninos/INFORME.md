# Combate apto para niños (19-12-2026)

Pedido: «siento que no puedes matar a los enemigos que te vienen». Sin PvP, sin Studio.

## Por qué no se podía matar a los enemigos

1. **Golpes perdidos sin aviso.** El servidor solo aceptaba un enemigo que estuviera *delante* del
   personaje. En móvil (y en PC sin bloqueo de cámara) el personaje mira hacia donde anda, así que
   casi todos los golpes se iban al aire.
2. **El choque de taladros mataba.** Atacar mientras el enemigo carga su golpe (lo normal al
   machacar el botón) abría un choque. Dos de los tres estilos (ritmo y revolucionar) castigan los
   fallos, y perderlo te dejaba a 0 de vida al instante.
3. **Los enemigos del temblor salían a 2000 studs.** Las zonas 2, 3 y 4 ya son paisaje abierto,
   pero el combate seguía recortando a los enemigos a la parcela antigua (`Fields[n].center`).
   Salían lejos y no podían llegar al jugador (prueba: 1899 studs). El jefe de la Cantera salía a
   1524 studs.
4. **Demasiado duros para un niño.** 8 golpes por enemigo, el Blindado (Tortuga) quitaba el 80 %
   del daño de frente (unos 47 golpes) y la Gallina daba escudos del 60 %.

## Qué cambia

| Archivo | Cambio |
|---|---|
| `shared/Config/Combat.lua` | 5 golpes por enemigo (antes 8). Alcance 11 (antes 9). Auto-apuntado: 18 studs. Choque contra enemigos solo de machacar y sin morir al perderlo. Blindado 50 % (antes 80 %). Escudo de la Gallina 40 % (antes 60 %). Daño enemigo 11 (antes 14). Como mucho 2 atacando a la vez (antes 3). |
| `server/Services/CombatService.lua` | El golpe vale en cualquier dirección, con preferencia por el que tienes delante y por el que te ataca. Acepta el enemigo al que apunta el cliente si está al alcance. Perder un choque = empujón y un golpe normal, más 1,2 s sin recibir golpes. Las zonas abiertas usan su área (`Fields[n].area`) y relieve, y los grupos del temblor y el jefe de la Cantera salen junto al jugador. |
| `client/Controllers/CombatController.lua` | Al atacar, el personaje se gira hacia el enemigo más cercano y da un saltito hacia él. Si no llevas el taladro en la mano y hay un enemigo cerca, lo saca solo. El botón ATQ pasa de 84 a 96 px. No toca la barra de Temblor del otro hilo. |
| `client/Combat/Clash.lua` | Al perder contra un enemigo sale «¡UF! ¡OTRA VEZ!» y sales despedido. «¡TALADRO ROTO!» queda solo para PvP. |
| `tests/luau/qa_combate_ninos.luau` | 9 pruebas nuevas. |

Todo se puede volver atrás desde `Config/Combat.lua`: `CLASH_LOSE_KILLS = true` y los valores
anteriores, que están en los comentarios. Los originales están en `antes/`.

## Pruebas (sin Studio, con el CombatService real sobre el doble de Roblox)

`py tests/luau/qa_correr.py`: 39 de 39 pasan (Brainbots 14, PvE 10, combate PvE 6 y combate para niños 9).
Con el código anterior, 8 de las 9 pruebas nuevas fallan. Así se comprueba que miden los fallos de verdad.
Resultados: Grunt de tu nivel en 4 golpes (antes 6 a nivel 1), Swarm en 2. Al perder el choque
contra un enemigo 8 niveles más fuerte sigues vivo. Los enemigos del temblor salen a 29 studs del
jugador en el Bosque de Setas, a 18 en la Playa de Coral y a 26 en la Cantera Vieja. El jefe de la
Cantera sale a 16 studs.

El cliente (giro, saltito, sacar el taladro y botón) solo se ha compilado: falta probarlo jugando
en PC y en móvil.

## Pendiente

- Probarlo jugando: pegar a un bicho por la espalda o de lado, perder un choque y jugar con el
  móvil en vertical.
- Los bichos mueren antes, así que el PvE da algo más de chatarra por hora. Si hace falta, se
  ajusta con `tools/economia/sim_pve.py`.
