"""Economía nueva (17-12-2026). Los mismos números que studio/src/shared/Config."""
import math

NUEVO = dict(
    nombre="NUEVO",
    prices=[0, 60, 1500, 10000, 48000, 180000, 720000, 2400000, 8000000, 26000000, 80000000, 240000000, 750000000, 1800000000],
    # mejora = (parte del precio del taladro en el nivel 1, efecto por nivel, crecimiento por nivel)
    up=dict(Power=(0.016, 0.05, 1.20), Speed=(0.0135, 0.05, 1.20), Backpack=(0.008, 10, 1.20), Luck=(0.021, 0.001, 1.20)),
    per_drill={"Backpack": 4, "Luck": 4},
    up_floor=150, max_level=20, base_hits=4,
    board=lambda z, p: 3 * math.floor(p[z + 1] * 0.06),   # tres encargos de nivel 1: 6 % del taladro siguiente cada uno
    chest=lambda z, p: math.floor(p[z + 1] * 0.15),        # cofre escondido: 15 %
    ores=3.586,        # tres tiradas de Config/Drops: 3 x (0,8553x1 + 0,11x2 + 0,03x4)
    shiny=0.012 / 3.586,  # 3 tiradas x 0,4 % de brillante (cada uno vale x5), por mineral
    vein_rate=0.06, vein_coins=19.85,   # Config/Veins: 5 % a la vista + veta escondida cada 30 rocas
    weights=[48, 27, 15, 8, 2],         # Config/Fields
    treasure=1.675,                     # Config/Treasures
)
