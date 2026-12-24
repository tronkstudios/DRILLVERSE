"""Arte de minerales y premios: que cada mineral y tesoro del juego tenga icono, que los atlas
preparados tengan margen en cada celda y que DropsController solo pida iconos que existen.
python -m unittest discover -s tests  (o: python tests/test_arte_minerales.py)"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "studio" / "src"
ART = ROOT / "assets" / "icons" / "minerales"


def read(path):
    return (SRC / path).read_text(encoding="utf-8")


def sprites_module():
    text = read("shared/MineralSprites.lua")
    cells_text = text[text.index("local cells = {"):text.index("local sprites = {")]
    cells = {}
    for key_a, key_b, atlas, slot in re.findall(r'\t(?:\["([^"]+)"\]|(\w+)) = \{ (\d+), (\d+) \},', cells_text):
        cells[key_a or key_b] = (int(atlas), int(slot))
    sprites = {}
    body = text[text.index("local sprites = {"):]
    for match in re.finditer(r'\t(?:\["([^"]+)"\]|(\w+)) = \{\n\t\tpalette = \{ (.*?) \},\n\t\trows = \{\n(.*?)\t\t\},', body, re.S):
        key = match.group(1) or match.group(2)
        palette = set(re.findall(r"(\w) = Color3", match.group(3)))
        rows = re.findall(r'"([^"]*)"', match.group(4))
        sprites[key] = (palette, rows)
    return cells, sprites


class ArteMinerales(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cells, cls.sprites = sprites_module()

    def test_cada_mineral_y_tesoro_tiene_icono(self):
        fields = read("shared/Config/Fields.lua")
        rocks = [m for line in fields.splitlines() if "shape" in line for m in re.findall(r'\{ id = "([^"]+)"', line)]
        self.assertEqual(len(rocks), 60)
        treasures = read("shared/Config/Treasures.lua")
        treasures = re.findall(r'\{ id = "([^"]+)"', treasures[treasures.index("Treasures.LIST"):treasures.index("Treasures.PITY")])
        for key in rocks + treasures:
            self.assertIn(key, self.cells, key)

    def test_celdas_unicas_y_en_rango(self):
        self.assertEqual(len(self.cells), 80)
        self.assertEqual(len(set(self.cells.values())), 80)
        for atlas, slot in self.cells.values():
            self.assertTrue(1 <= atlas <= 5 and 0 <= slot <= 15)
        icons = read("shared/Icons.lua")
        self.assertRegex(icons, r"Icons\.ART = \{ 0, 0, 0, 0, 0 \}")

    def test_sprites_32x32_con_paleta(self):
        self.assertEqual(set(self.sprites), set(self.cells))
        for key, (palette, rows) in self.sprites.items():
            self.assertEqual(len(rows), 32, key)
            for row in rows:
                self.assertEqual(len(row), 32, key)
                self.assertTrue(set(row) - {"."} <= palette, key)
            filled = sum(ch != "." for row in rows for ch in row)
            self.assertGreater(filled, 32 * 32 * 0.15, f"{key}: casi vacío a 32 px")

    def test_drops_pide_iconos_que_existen(self):
        drops = read("client/Controllers/DropsController.lua")
        asked = set(re.findall(r'= "(\w+)"', drops[drops.index("local BADGE"):drops.index("local gui")]))
        asked |= set(re.findall(r'setArt\(gift, (?:if still then )?"(\w+)"', drops))
        asked |= {"regalo", "regaloAbierto"}
        for key in asked:
            self.assertIn(key, self.cells, key)

    def test_atlas_preparados_con_margen(self):
        try:
            from PIL import Image
        except ImportError:
            self.skipTest("sin Pillow")
        for i in range(1, 6):
            image = Image.open(ART / f"Minerales{i}.png")
            self.assertEqual(image.size, (1024, 1024))
            alpha = image.getchannel("A")
            for slot in range(16):
                x, y = slot % 4 * 256, slot // 4 * 256
                box = alpha.crop((x, y, x + 256, y + 256)).point(lambda a: 255 if a > 16 else 0).getbbox()
                self.assertIsNotNone(box, f"Minerales{i} celda {slot + 1} vacía")
                self.assertGreaterEqual(min(box[0], box[1], 256 - box[2], 256 - box[3]), 6, f"Minerales{i} celda {slot + 1} sin margen")


if __name__ == "__main__":
    unittest.main()
