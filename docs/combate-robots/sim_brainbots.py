"""Precios propuestos de Brainbots (robots de combate) y lo que retrasan el avance.

NO toca el juego. Toma como base la partida real del perfil «medio» que sale de
tools/economia/partida.py (código de studio/src del 19-12-2026):

  py tools/economia/partida.py --runs 6 --hours 8 --perfil medio

y responde a tres preguntas:
  1. ¿Cuánto cuesta cada Brainbot y cada mejora, en monedas y en minutos de juego?
  2. Si el jugador compra TODO lo de combate en cuanto se abre, ¿cuánto tarda más
     en llegar al taladro 14? (objetivo: como mucho +15 %)
  3. Si solo compra un Brainbot por tramo (el camino barato), ¿cuánto? (objetivo: +5 %)

Uso:
  py docs/combate-robots/sim_brainbots.py
  py docs/combate-robots/sim_brainbots.py --minutos 1.3     # escala todos los precios
"""
import argparse
import sys

# Medianas del perfil medio (partida.py, 6 partidas, 19-12-2026).
LLEGADA_ZONA_MIN = {1: 0, 2: 4.9, 3: 12.1, 4: 24.2, 5: 36.2, 6: 50.8, 7: 73.1,
                    8: 100.8, 9: 126, 10: 162, 11: 192, 12: 240}
TALADRO14_MIN = 7.9 * 60
MONEDAS_MIN = {1: 172, 2: 473, 3: 1305, 4: 4879, 5: 11603, 6: 30692, 7: 77780,
               8: 301205, 9: 661748, 10: 2782069, 11: 5175192, 12: 11032737}

# Brainbots: (id, nombre, rareza, zona en la que se abre, minutos de ingreso de esa zona)
# Minutos de precio: lo que cuesta, medido en minutos de picar y vender en la zona donde se abre.
BRAINBOTS = [
    ("Pumpum",     "Pumpum Pistón",          "Común",      2, 2.0),
    ("Cangrejillo", "Cangrejo Martillejo",   "Común",      3, 3.0),
    ("Tostavuela", "Tostadora Voladora",     "Poco común", 4, 3.5),
    ("Capibarra",  "Capibarra de Hierro",    "Raro",       5, 4.0),
    ("Brocodrilo", "Brocodrilo Barrenero",   "Raro",       6, 4.5),
    ("Saxofante",  "Saxofante Turbina",      "Épico",      7, 5.0),
    ("Pinguidrino", "Pingüino Taladrino",    "Épico",      8, 5.5),
    ("Bobinon",    "Gallo Bobinón Galáctico", "Legendario", 10, 6.0),
    ("Pizzapulpo", "Pizzapulpo Supremo",     "Mítico",     12, 7.0),
]
# Mejoras de cada Brainbot: 5 niveles. Coste en monedas = precio x MEJORA_BASE x MEJORA_CRECE^(n-1).
# Además piden minerales de su zona (lo que farmean tus robots) y piezas de PvE (no se compran).
MEJORA_BASE = 0.20
MEJORA_CRECE = 1.35
NIVELES = 5
# Las mejoras se compran a lo largo de la zona siguiente (no todas el mismo minuto).


def bonito(n):
    """Redondea a 2 cifras significativas, como los precios del juego."""
    if n < 100:
        return int(round(n))
    import math
    p = 10 ** (int(math.log10(n)) - 1)
    return int(round(n / p) * p)


def fmt(n):
    for unidad, d in (("B", 1e9), ("M", 1e6), ("K", 1e3)):
        if n >= d:
            return f"{n / d:.1f}{unidad}".replace(".0", "")
    return str(int(n))


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--minutos", type=float, default=1.0, help="escala de precios")
    a = ap.parse_args()

    print("| Brainbot | Rareza | Se abre en | Precio | = min de juego | Mejora 1 | Mejora 5 | Total con 5 mejoras |")
    print("|---|---|---|---|---|---|---|---|")
    extra_todo = 0.0      # minutos de más si compra todo
    extra_barato = 0.0    # uno por tramo y 2 mejoras
    tramos = {}
    for bid, nombre, rareza, zona, minutos in BRAINBOTS:
        precio = bonito(MONEDAS_MIN[zona] * minutos * a.minutos)
        mejoras = [bonito(precio * MEJORA_BASE * MEJORA_CRECE ** i) for i in range(NIVELES)]
        total = precio + sum(mejoras)
        # El robot se paga con el ingreso de su zona; las mejoras, con el de la siguiente.
        z2 = min(zona + 1, 12)
        min_robot = precio / MONEDAS_MIN[zona]
        min_mejoras = sum(mejoras) / MONEDAS_MIN[z2]
        extra_todo += min_robot + min_mejoras
        tramo = (zona - 1) // 3
        if tramo not in tramos:
            tramos[tramo] = bid
            extra_barato += min_robot + sum(mejoras[:2]) / MONEDAS_MIN[z2]
        print(f"| {nombre} | {rareza} | zona {zona} | {fmt(precio)} | {min_robot:.0f} | {fmt(mejoras[0])} | {fmt(mejoras[-1])} | {fmt(total)} ({min_robot + min_mejoras:.0f} min) |")

    print()
    print(f"Base (sin combate): taladro 14 a los {TALADRO14_MIN / 60:.1f} h.")
    print(f"Comprando TODO al abrirse: +{extra_todo:.0f} min = +{extra_todo / TALADRO14_MIN:.0%} "
          f"-> {(TALADRO14_MIN + extra_todo) / 60:.1f} h (objetivo <= +15 %)")
    print(f"Camino barato (1 por tramo de 3 zonas, 2 mejoras): +{extra_barato:.0f} min = "
          f"+{extra_barato / TALADRO14_MIN:.0%} (objetivo <= +5 %)")
    # Comprobación: ningún Brainbot puede costar más que el taladro de su zona.
    DRILL_PRICE = {2: 1500, 3: 10000, 4: 48000, 5: 180000, 6: 720000, 7: 2.4e6, 8: 8e6,
                   9: 26e6, 10: 80e6, 11: 240e6, 12: 750e6}
    print()
    print("Brainbot frente al taladro que se compra en esa zona (debe ser < 100 %):")
    for bid, nombre, rareza, zona, minutos in BRAINBOTS:
        precio = bonito(MONEDAS_MIN[zona] * minutos * a.minutos)
        print(f"  {nombre:<26} {precio / DRILL_PRICE[zona]:.0%} del taladro de la zona {zona}")


if __name__ == "__main__":
    main()
