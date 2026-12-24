import re
import unittest
from pathlib import Path
from tools.economia.nuevo import NUEVO
from tools.economia.sim_economia import ANTES, cap_for, next_levels, simulate

ROOT = Path(__file__).resolve().parents[1]
SHARED = ROOT / "studio/src/shared"


class Candidate(unittest.TestCase):
    def test_persistent_levels(self):
        levels = dict(Power=5, Speed=3, Backpack=4, Luck=2)
        self.assertEqual(next_levels(NUEVO, levels), dict(Power=0, Speed=0, Backpack=4, Luck=2))
        self.assertEqual(sum(next_levels(ANTES, levels).values()), 0)
        config = (SHARED / "Config/Upgrades.lua").read_text(encoding="utf8")
        for key in ("Backpack", "Luck"):
            step = int(re.search(key + r"\s*=.*keep = true, perDrill = (\d+)", config)[1])
            for d in range(1,15):
                self.assertEqual(cap_for(NUEVO,key,d),min(20,d*step))
        self.assertEqual(cap_for(NUEVO,"Speed",1),20)

    def test_progress(self):
        config = (SHARED / "Config/Drills.lua").read_text(encoding="utf8")
        self.assertEqual([int(v) for v in re.findall(r"price = (\d+)",config)],NUEVO["prices"])
        for speed in (.7,1,1.3):
            times, final = simulate(NUEVO,skill=speed)
            self.assertTrue(all(times[d]<times[d+1] for d in range(1,14)))
            self.assertGreater(final[14],times[14])

    def test_pixels(self):
        pixels = (SHARED / "HudPixels.lua").read_text(encoding="utf8")
        for key in ("menu","speed","luck"):
            raw = pixels.split(key+" = table.concat({")[1].split("})")[0]
            self.assertEqual(len(re.findall(r"\\x[\dA-F]{2}",raw)),40*40*4)

    def test_atlas(self):
        try:
            from PIL import Image
        except ImportError:
            self.skipTest("Requiere Pillow")
        folder = ROOT / "assets/icons/hud3"
        source = (SHARED / "Icons.lua").read_text(encoding="utf8")
        slots = re.findall(r'"(\w+)"',source.split("for i, key in {")[1].split("} do")[0])
        self.assertEqual(len(set(slots)),48)
        with Image.open(folder/"Atlas3.png") as atlas:
            self.assertEqual(atlas.size,(1024,1024))
            for i,key in enumerate(slots[32:]):
                x,y = i%4*256,i//4*256
                with Image.open(folder/(key+".png")) as tile:
                    self.assertEqual(tile.size,(256,256))
                    self.assertEqual(tile.getchannel("A").getextrema(),(0,255))
                    self.assertEqual(tile.tobytes(),atlas.crop((x,y,x+256,y+256)).tobytes())
