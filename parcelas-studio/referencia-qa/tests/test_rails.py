"""Viaducto de las vagonetas: ejecuta tests/luau/rails_check.luau con Luau suelto (sin Roblox).

Se salta si no hay `luau` en el PATH ni en /tmp/bin (en la nube se instala desde GitHub releases).
"""
import pathlib
import shutil
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
LUAU = shutil.which("luau") or (shutil.which("luau", path="/tmp/bin"))

STUBS = r"""
local Vec = {}
Vec.__index = function(v, key)
	if key == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif key == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return Vec.new(v.X / m, v.Y / m, v.Z / m)
	end
	return Vec[key]
end
function Vec.new(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, Vec) end
Vec.__add = function(a, b) return Vec.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
Vec.__sub = function(a, b) return Vec.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
Vec.__mul = function(a, k) return Vec.new(a.X * k, a.Y * k, a.Z * k) end
function Vec:Lerp(b, t) return self + (b - self) * t end
local Vector3, CFrame = Vec, { new = function() end }
local workspace = { GetAttribute = function() return true end } -- vía ya construida con viaducto
"""


class Viaducto(unittest.TestCase):
    @unittest.skipUnless(LUAU, "luau no está instalado")
    def test_viaducto(self):
        source = (ROOT / "studio/src/shared/Config/Rails.lua").read_text(encoding="utf-8")
        marker = "return Rails"
        self.assertIn(marker, source)
        # El módulo se convierte en una función: height = nil deja el del archivo, 0 lo apaga.
        body = source.replace("Rails.VIADUCT = {", "Rails.VIADUCT = HEIGHT ~= nil and { height = HEIGHT, flat = 24, ramp = 56, tunnelFlat = 12, from = \"Plaza\" } or {", 1)
        body = body.replace(marker, "Rails.sample = point\n" + marker)
        program = STUBS + "local function loadRails(HEIGHT)\n" + body + "\nend\n" + (ROOT / "tests/luau/rails_check.luau").read_text(encoding="utf-8")
        with tempfile.TemporaryDirectory() as folder:
            path = pathlib.Path(folder) / "rails.luau"
            path.write_text(program, encoding="utf-8")
            done = subprocess.run([LUAU, str(path)], capture_output=True, text=True, timeout=120)
        print(done.stdout)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("OK", done.stdout)


if __name__ == "__main__":
    unittest.main()
