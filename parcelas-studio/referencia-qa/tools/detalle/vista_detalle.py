"""Vista previa sin Studio de las piezas con más detalle (20-12): puertas de Playa de Coral y
Cantera Vieja, caseta, graderío y sillares de la cantera y el puesto de VENDER de las parcelas.
Ejecuta el código real (MapGates, MapThemes, MineStalls, ZoneGates, MapProps) sobre el Roblox
simulado de tests/luau/minerales_roblox.luau y dibuja los bloques en perspectiva (la luz es
inventada; las piezas talladas del GemKit salen como cajas: para las rocas, minerales_aspecto.py).

    python tools/detalle/vista_detalle.py SALIDA [--antes CARPETA_studio_src]
Con --antes dibuja también, desde otra copia de studio/src, la puerta y el puesto de antes.
"""
import pathlib, shutil, subprocess, sys, tempfile
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tests" / "luau"), str(ROOT / "tools" / "regiones")]
import minerales_aspecto as base  # noqa: E402
import vista_region as V  # noqa: E402

SERVER = ["MapProps", "MapGates", "ZoneGates", "MapThemes", "MineStalls"]
SHARED = base.MODULES + ["Config/Mapas", "Zonas"]

HARNESS = r"""
local Random = {}
do
	local R = {}
	R.__index = R
	function Random.new(seed) return setmetatable({ s = ((seed or 1) * 7919 + 17) % 2147483647 }, R) end
	function R:_n() self.s = (self.s * 48271) % 2147483647; return self.s / 2147483647 end
	function R:NextNumber(a, b) a, b = a or 0, b or 1; return a + (b - a) * self:_n() end
	function R:NextInteger(a, b) return math.min(b, a + math.floor(self:_n() * (b - a + 1))) end
end
I.AddTag = function() end
I.HasTag = function() return false end
local ws = inst("Workspace")
local services = inst("Folder"); services.Name = "Services"
local rs = inst("Folder"); shared.Parent = rs
env.workspace = ws
env.Random = Random
env.RaycastParams = { new = function() return {} end }
env.UDim2 = { new = function() return 0 end, fromScale = function() return 0 end, fromOffset = function() return 0 end }
env.UDim = { new = function() return 0 end }
env.Vector2 = env.Vector2 or { new = function() return 0 end }
env.warn = print
env.game = { GetService = function(_, n)
	return if n == "ReplicatedStorage" then rs elseif n == "Workspace" then ws else { AddTag = function() end, GetTagged = function() return {} end }
end }
for name, source in SSOURCES do
	local m = inst("ModuleScript"); m.Name = name; m._props.Source = source; m.Parent = services
end
local Fields = require(shared.Config.Fields)
local function field(theme)
	for _, f in Fields do if f.theme == theme then return f end end
end
local scene = inst("Model"); scene.Parent = ws
local function at(x, z, turn) return CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(turn or 0), 0) end
local MapGates = require(services.MapGates)
local ZoneGates = require(services.ZoneGates)
local MapThemes = require(services.MapThemes)
local MineStalls = require(services.MineStalls)
for _, item in SCENES do
	local m = inst("Model"); m.Name = item[1]; m.Parent = scene
	local cf = at(item[2], item[3], item[4])
	local kind = item[5]
	if kind == "puerta" then
		local f = field(item[6])
		if not MapGates.build(f.theme, m, cf, f.name) then ZoneGates.build(m, cf, f) end
	elseif kind == "marco" then ZoneGates.build(m, cf, field(item[6]))
	elseif kind == "puesto" then MineStalls.stall(m, cf)
	elseif kind == "caseta" then MapThemes.caseta(m, cf)
	elseif kind == "graderio" then MapThemes.graderio(m, cf)
	elseif kind == "sillares" then MapThemes.sillares(m, cf.Position, item[6])
	end
end
local function f(x) return string.format("%.3f", x) end
for _, top in scene:GetChildren() do
	for _, d in top:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.95 then
			local n = { d.CFrame:GetComponents() }
			for i, v in n do n[i] = f(v) end
			local s, k = d.Size, d.Color
			print("P\t" .. top.Name .. "\t" .. table.concat(n, ",") .. "\t" .. f(s.X) .. "," .. f(s.Y) .. "," .. f(s.Z) .. "\t" .. f(k.R) .. "," .. f(k.G) .. "," .. f(k.B) .. "\t" .. (if d.Material == Enum.Material.Neon then "1" else "0"))
		end
	end
end
"""

# nombre, x, z, giro, tipo, extra. Todas las puertas miran a -Z (hacia la cámara).
SCENES_NEW = [
    ("coral", 0, 0, 0, "puerta", "coral"), ("cantera", 60, 0, 0, "puerta", "quarry"), ("pradera", 120, 0, 0, "puerta", "meadow"),
    ("puesto", 0, 80, 0, "puesto", None), ("caseta", 40, 80, 0, "caseta", None), ("graderio", 95, 80, 0, "graderio", None),
    ("sillares1", 130, 70, 0, "sillares", 0), ("sillares2", 140, 82, 0, "sillares", 1),
]
SCENES_OLD = [("coral", 0, 0, 0, "marco", "coral"), ("cantera", 60, 0, 0, "marco", "quarry"), ("puesto", 0, 80, 0, "puesto", None)]

VIEWS = {
    "puerta_coral": ((0, 12, -44), (0, 13, 0)),
    "puerta_cantera": ((60, 12, -44), (60, 13, 0)),
    "puerta_pradera": ((120, 12, -44), (120, 13, 0)),
    "puerta_coral_lado": ((-26, 9, -30), (0, 12, 0)),
    "puerta_cantera_lado": ((86, 9, -30), (60, 12, 0)),
    "puesto": ((-5, 7, 64), (0, 5, 80)),
    "caseta": ((30, 10, 56), (40, 5, 80)),
    "graderio": ((118, 24, 54), (95, 6, 82)),
    "sillares": ((128, 8, 58), (135, 2, 76)),
}


def scene_lua(scenes):
    rows = []
    for n, x, z, t, k, e in scenes:
        extra = "nil" if e is None else (f'"{e}"' if isinstance(e, str) else str(e))
        rows.append(f'{{ "{n}", {x}, {z}, {t}, "{k}", {extra} }},')
    return "local SCENES = {\n" + "\n".join(rows) + "\n}\n"


def build(src, scenes):
    boxes = base.kit_boxes()
    gem = "local GEMKIT = {\n" + "\n".join(
        f'["{n}"] = {{ {hi[0]-lo[0]:.5f}, {hi[1]-lo[1]:.5f}, {hi[2]-lo[2]:.5f} }},' for n, (lo, hi) in boxes.items() if n != "perla") + "\n}\n"
    q = lambda p: base.long_string(p.read_text(encoding="utf-8").replace("\r\n", "\n"))  # noqa: E731
    sh = "local SOURCES = {\n" + "\n".join(f'["{m}"] = {q(src / "shared" / (m + ".lua"))},' for m in SHARED) + "\n}\n"
    sv = "local SSOURCES = {\n" + "\n".join(f'["{m}"] = {q(src / "server" / "Services" / (m + ".lua"))},' for m in SERVER) + "\n}\n"
    script = gem + sh + sv + scene_lua(scenes) + (ROOT / "tests/luau/minerales_roblox.luau").read_text(encoding="utf-8") + base.STUBS + HARNESS
    with tempfile.TemporaryDirectory() as tmp:
        t = pathlib.Path(tmp) / "detalle.luau"
        t.write_text(script, encoding="utf-8")
        r = subprocess.run([shutil.which("luau"), str(t)], capture_output=True, text=True, encoding="utf-8")
    if r.returncode:
        raise SystemExit(r.stdout[-1500:] + r.stderr[-3000:])
    pos, rot, size, col, neon, top = [], [], [], [], [], []
    for line in r.stdout.splitlines():
        c = line.split("\t")
        if c[0] == "P":
            n = np.array(c[2].split(","), float)
            pos.append(n[:3]); rot.append(n[3:].reshape(3, 3)); size.append(np.array(c[3].split(","), float))
            col.append(np.array(c[4].split(","), float)); neon.append(c[5] == "1"); top.append(c[1])
        elif line.strip():
            print(line[:200])
    return tuple(map(np.array, (pos, rot, size, col, neon, top)))


def ground(data):
    """Suelo de arena bajo todo, para que se vea dónde apoya cada cosa."""
    pos, rot, size, col, neon, top = data
    g = (np.array([[70.0, -0.5, 40.0]]), np.eye(3)[None], np.array([[260.0, 1.0, 200.0]]), np.array([[0.82, 0.76, 0.62]]), np.array([False]), np.array(["suelo"]))
    return tuple(np.concatenate([a, b]) for a, b in zip(data, g))


def main():
    out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    data = ground(build(ROOT / "studio" / "src", SCENES_NEW))
    names, n = np.unique(data[5], return_counts=True)
    print("piezas:", dict(zip(names.tolist(), n.tolist())))
    for name, (eye, look) in VIEWS.items():
        V.render(data, eye, look, 1280, 720, fov=60).save(out / f"{name}.png")
    if "--antes" in sys.argv:
        old = ground(build(pathlib.Path(sys.argv[sys.argv.index("--antes") + 1]), SCENES_OLD))
        names, n = np.unique(old[5], return_counts=True)
        print("piezas antes:", dict(zip(names.tolist(), n.tolist())))
        for name in ("puerta_coral", "puerta_cantera", "puerta_coral_lado", "puerta_cantera_lado", "puesto"):
            eye, look = VIEWS[name]
            V.render(old, eye, look, 1280, 720, fov=60).save(out / f"antes_{name}.png")


if __name__ == "__main__":
    main()
