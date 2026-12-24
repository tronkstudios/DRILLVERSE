import tempfile
import unittest
from pathlib import Path
from tools.places import compare


class PlaceDiff(unittest.TestCase):
    def test_inventory(self):
        def script(name, text):
            return (f'<Item class="ModuleScript"><Properties><string name="Name">{name}</string>'
                    f'<ProtectedString name="Source">{text}</ProtectedString></Properties></Item>')

        with tempfile.TemporaryDirectory() as folder:
            a, b = [Path(folder) / file for file in ("a.rbxlx", "b.rbxlx")]
            for path, exclusive, value in [(a, "A", "1"), (b, "B", "2")]:
                path.write_text("<roblox>" + script(exclusive, "rbxassetid://123")
                                + script("Same", "ok") + script("Twice", "ok") * 2
                                + script("Change", value) + "</roblox>", encoding="utf-8")
            report = compare(a, b)
            self.assertEqual(report["iguales"], 1)
            self.assertEqual(report["distintos"], ["/Change"])
            self.assertEqual(report["revisar"], ["/Twice"])
            self.assertEqual(report["solo_compilacion"], ["/A"])
            self.assertEqual(report["solo_exportacion"], ["/B"])
            self.assertEqual(report["ids_literales"], ["123"])
