"""Mochila base en zona pública, sin suerte ni legado. Venta al llenarse."""
from pathlib import Path
import random
import re
from statistics import mean

ROOT = Path(__file__).resolve().parents[2] / "studio/src/shared"
def config():
    drops = (ROOT / "Config/Drops.lua").read_text(encoding="utf8")
    formulas = (ROOT / "Formulas.lua").read_text(encoding="utf8")
    def number(key, source):
        return int(re.search(r"\b" + key + r"\s*=\s*(\d+)\b", source)[1])
    rows = drops.split("Drops.TABLE = {",1)[1].split("\n}",1)[0].splitlines()
    weights, amounts = [], []
    for row in rows:
        if 'kind =' not in row:
            continue
        kind = re.search(r'kind = "(\w+)"', row)[1]
        amounts.append(number("amount", row) if kind in ("ore","shiny") else 0)
        weights.append(None if "base = true" in row else number("weight",row))
    assert weights.count(None)==1
    weights[weights.index(None)] = number("TOTAL",drops)-sum(filter(None,weights))
    assert min(weights)>0
    return number("BASE_BACKPACK",formulas), number("ROLLS",drops), amounts, weights

def sample(n=20000, seed=318):
    cap, rolls, amounts, weights = config()
    rng = random.Random(seed)
    trips = []
    for _ in range(n):
        count = rocks = 0
        while count < cap:
            count += sum(rng.choices(amounts, weights, k=rolls))
            rocks += 1
        trips.append((rocks,count-cap))
    return trips

if __name__ == "__main__":
    cap, rolls, amounts, weights = config()
    expected = rolls * sum(a*w for a,w in zip(amounts,weights))/sum(weights)
    rocks, overflow = zip(*sorted(sample()))
    print("20 000 viajes, semilla 318. Unidades por roca",expected)
    print("Rocas por venta, modelo continuo",round(cap/expected,3),
          "simulado",round(mean(rocks),3),"P10/50/90",*[rocks[int(len(rocks)*q)-1] for q in (.1,.5,.9)])
    print("Exceso medio por venta",round(mean(overflow),3),
          "fracción perdida",round(sum(overflow)/(len(rocks)*cap+sum(overflow)),5))
