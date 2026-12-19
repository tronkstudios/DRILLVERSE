"""Vista de la región 1 sin Studio: ejecuta el BosqueBuilder real sobre el Roblox simulado de
tests/luau/minerales_roblox.luau y dibuja las piezas en perspectiva. Sirve para ver formas, huecos y
choques antes de hornear. No es el motor: la luz es inventada, las colisiones entre plantas no se
comprueban y Random no da los mismos sitios que en Studio.

    py tools/regiones/vista_region.py SALIDA [vista ...]      # desde qa-clasica; sin vistas, todas
"""
import pathlib, shutil, subprocess, sys, tempfile
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests" / "luau"))
import minerales_aspecto as base  # noqa: E402

SRC = ROOT / "studio" / "src"
SERVER = ["MapProps", "MapThemes", "PraderaPedrusca", "SetasGigantes", "Paisajes", "MinaGrande", "BosqueBuilder"]
SHARED = [m for m in base.MODULES] + ["Config/Mapas", "Zonas"]
HARNESS = r"""
local Random = {}
do
	local R = {}
	R.__index = R
	function Random.new(seed)
		return setmetatable({ s = ((seed or 1) * 7919 + 17) % 2147483647 }, R)
	end
	function R:_n() self.s = (self.s * 48271) % 2147483647; return self.s / 2147483647 end
	function R:NextNumber(a, b) a, b = a or 0, b or 1; return a + (b - a) * self:_n() end
	function R:NextInteger(a, b) return math.min(b, a + math.floor(self:_n() * (b - a + 1))) end
	function R:Shuffle(t) for i = #t, 2, -1 do local j = self:NextInteger(1, i); t[i], t[j] = t[j], t[i] end end
end
I.AddTag = function() end
I.ScaleTo = function() end
I.PivotTo = function() end
I.GetPivot = function() return CFrame.new() end
I.HasTag = function() return false end
I.RemoveTag = function() end
local ws = inst("Workspace")
local map = inst("Folder"); map.Name = "Map"; map.Parent = ws
ws._props.Terrain = { FillBlock = function() end }
local grid
I.Raycast = function(_, from)
	if not grid or grid.root ~= map.Bosque or grid.n ~= #map.Bosque:GetChildren() then
		grid = { root = map.Bosque, n = #map.Bosque:GetChildren() }
		for _, d in map.Bosque:GetDescendants() do
			local up, ours = d.Parent, d:IsA("BasePart")
			while ours and up ~= map.Bosque and up.Name ~= "Relieve" do up = up.Parent end
			if not ours or up == map.Bosque then continue end
			do
				local p, h = d.Position, d.Size / 2
				for x = math.floor((p.X - h.X) / 16), math.floor((p.X + h.X - 0.01) / 16) do
					for z = math.floor((p.Z - h.Z) / 16), math.floor((p.Z + h.Z - 0.01) / 16) do
						local k = x * 100000 + z
						grid[k] = math.max(grid[k] or -1e9, p.Y + h.Y)
					end
				end
			end
		end
	end
	local y = grid[math.floor(from.X / 16) * 100000 + math.floor(from.Z / 16)]
	return y and { Position = Vector3.new(from.X, y, from.Z), Normal = Vector3.yAxis, Material = 0 }
end
I.GetPartBoundsInBox = function() return {} end
local services = inst("Folder"); services.Name = "Services"
local rs = inst("Folder"); shared.Parent = rs
env.workspace = ws
env.Random = Random
env.task = { wait = function() end, spawn = function(f) f() end, defer = function(f) f() end }
local params = { new = function() return {} end }
env.RaycastParams, env.OverlapParams = params, params
env.UDim2 = { new = function() return 0 end, fromScale = function() return 0 end, fromOffset = function() return 0 end }
env.UDim = { new = function() return 0 end }
env.warn = print
env.game = { GetService = function(_, n)
	return if n == "ReplicatedStorage" then rs elseif n == "Workspace" then ws else { AddTag = function() end, RemoveTag = function() end, GetTagged = function() return {} end }
end }
local function smod(name, source, value)
	local m = inst("ModuleScript"); m.Name = name; m._props.Source = source or "return {}"; m.Parent = services
	if value then loaded[m] = value end
	return m
end
for name, source in SSOURCES do smod(name, source) end
local Models = require(shared.Models)
local B = Models.box
for name, fn in Models do -- lo que depende de taladros y robots no se dibuja
	if type(fn) == "function" and (string.find(name, "[dD]rill") or string.find(name, "[mM]iner") or string.find(name, "[rR]obot")) then Models[name] = function() return inst("Model") end end
end
smod("MapService", nil, { spawnRock = function(field, at, folder, opts)
	local def, roll, acc = nil, math.random() * 100, 0
	local w = opts and opts.planta and require(shared.Zonas).PLANTAS[opts.planta]
	for i, d in field.rocks do acc += if w then w[i] else d.weight or 20; if roll <= acc and not def then def = d end end
	local rock = Models.rock(def or field.rocks[1], field.id, at)
	return rock, function() rock.Parent = folder end
end })
smod("QuestNpcs", nil, { build = function(p, cf)
	B(p, 2, 2, 1, cf * CFrame.new(0, 3, 0), Color3.fromRGB(200, 70, 60)); B(p, 1.2, 1.2, 1.2, cf * CFrame.new(0, 4.6, 0), Color3.fromRGB(250, 210, 170)); B(p, 2, 2, 1, cf * CFrame.new(0, 1, 0), Color3.fromRGB(80, 110, 170))
end })
smod("MineStalls", nil, { stall = function(p, cf) B(p, 10, 8, 6, cf * CFrame.new(0, 4, 0), Color3.fromRGB(44, 186, 84)) end })
smod("CartService", nil, { stand = function(p, cf) B(p, 13, 8, 5, cf * CFrame.new(0, 4, 0), Color3.fromRGB(150, 104, 62)) end })
math.randomseed(7)
print("REPORT\t" .. require(services.BosqueBuilder).build())
local function f(x) return string.format("%.3f", x) end
local function dump(node, top)
	for _, d in node:GetChildren() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.95 then
			local c, s, k = d.CFrame, d.Size, d.Color
			local n = { c:GetComponents() }
			for i, v in n do n[i] = f(v) end
			print("P\t" .. top .. "\t" .. table.concat(n, ",") .. "\t" .. f(s.X) .. "," .. f(s.Y) .. "," .. f(s.Z) .. "\t" .. f(k.R) .. "," .. f(k.G) .. "," .. f(k.B) .. "\t" .. (if d.Material == Enum.Material.Neon then "1" else "0"))
		end
		dump(d, if top == "" then d.Name else top)
	end
end
dump(map.Bosque, "")
"""
O = np.array([2000.0, 4.0, -100.0])  # campamento


def build():
    boxes = base.kit_boxes()
    gem = "local GEMKIT = {\n" + "\n".join(
        f'["{n}"] = {{ {hi[0]-lo[0]:.5f}, {hi[1]-lo[1]:.5f}, {hi[2]-lo[2]:.5f} }},' for n, (lo, hi) in boxes.items() if n != "perla") + "\n}\n"
    q = lambda p: base.long_string(p.read_text(encoding="utf-8").replace("\r\n", "\n"))  # noqa: E731
    src = "local SOURCES = {\n" + "\n".join(f'["{m}"] = {q(SRC / "shared" / (m + ".lua"))},' for m in SHARED) + "\n}\n"
    ssrc = "local SSOURCES = {\n" + "\n".join(f'["{m}"] = {q(SRC / "server" / "Services" / (m + ".lua"))},' for m in SERVER) + "\n}\n"
    script = gem + src + ssrc + (ROOT / "tests/luau/minerales_roblox.luau").read_text(encoding="utf-8") + base.STUBS + HARNESS
    with tempfile.TemporaryDirectory() as tmp:
        t = pathlib.Path(tmp) / "region.luau"
        t.write_text(script, encoding="utf-8")
        r = subprocess.run([shutil.which("luau"), str(t)], capture_output=True, text=True, encoding="utf-8")
    if r.returncode:
        raise SystemExit((r.stdout[-1500:] + r.stderr[-3000:]))
    pos, rot, size, col, neon, top = [], [], [], [], [], []
    for line in r.stdout.splitlines():
        c = line.split("\t")
        if c[0] == "REPORT":
            print(c[1])
        elif c[0] == "P":
            n = np.array(c[2].split(","), float)
            pos.append(n[:3]); rot.append(n[3:].reshape(3, 3)); size.append(np.array(c[3].split(","), float))
            col.append(np.array(c[4].split(","), float)); neon.append(c[5] == "1"); top.append(c[1])
        elif line.strip():
            print(line[:200])
    return tuple(map(np.array, (pos, rot, size, col, neon, top)))


FACES = [(0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1)]
SUN = np.array([-0.45, 0.8, 0.4]) / np.linalg.norm([-0.45, 0.8, 0.4])


def render(data, eye, look, w=1280, h=720, fov=70, inside=False, far=1500):
    pos, rot, size, col, neon, _ = data
    eye, look = np.array(eye, float), np.array(look, float)
    f = look - eye; f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0]); r = r / np.linalg.norm(r) if np.linalg.norm(r) > 1e-6 else np.array([1.0, 0, 0])
    u = np.cross(r, f)
    k = (h / 2) / np.tan(np.radians(fov / 2))
    img = np.zeros((h, w, 3)); img[:] = np.linspace([120, 175, 235], [215, 232, 250], h)[:, None, :] if not inside else [18, 15, 20]
    zb = np.full((h, w), np.inf)
    quads = []
    half = size / 2
    for ax, s in FACES:
        n = rot[:, :, ax] * s
        c = pos + n * half[:, ax:ax + 1]
        vis = ((eye - c) * n).sum(1) > 0
        a, b = [i for i in range(3) if i != ax]
        ea, eb = rot[:, :, a] * half[:, a:a + 1], rot[:, :, b] * half[:, b:b + 1]
        v = np.stack([c - ea - eb, c + ea - eb, c + ea + eb, c - ea + eb], 1)[vis]
        lit = np.clip(n[vis] @ SUN, 0, 1)
        shade = np.where(neon[vis], 1.25, (0.5 + 0.28 * np.abs(n[vis][:, 1]) if inside else 0.55 + 0.5 * lit))
        quads.append((v, col[vis] * 255 * shade[:, None]))
    V = np.concatenate([q[0] for q in quads]); K = np.clip(np.concatenate([q[1] for q in quads]), 0, 255)
    rel = V - eye
    Z = rel @ f
    ok = (Z.max(1) > 0.5) & (Z.min(1) < far)
    rel, Z, K = rel[ok], Z[ok], K[ok]
    for i in np.argsort(Z.mean(1)):
        pts = np.stack([rel[i] @ r, rel[i] @ u, Z[i]], 1)
        if pts[:, 2].min() < 0.5:  # recorte con el plano cercano
            out = []
            for j in range(4):
                p, q = pts[j], pts[(j + 1) % 4]
                if p[2] >= 0.5: out.append(p)
                if (p[2] >= 0.5) != (q[2] >= 0.5):
                    t = (0.5 - p[2]) / (q[2] - p[2]); out.append(p + (q - p) * t)
            pts = np.array(out)
            if len(pts) < 3: continue
        x, y = w / 2 + k * pts[:, 0] / pts[:, 2], h / 2 - k * pts[:, 1] / pts[:, 2]
        x0, x1 = int(max(0, np.floor(x.min()))), int(min(w, np.ceil(x.max()) + 1))
        y0, y1 = int(max(0, np.floor(y.min()))), int(min(h, np.ceil(y.max()) + 1))
        if x0 >= x1 or y0 >= y1: continue
        n = np.cross(pts[1] - pts[0], pts[2] - pts[0]); d = n @ pts[0]
        X, Y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        m = np.ones(X.shape, bool)
        area = np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y)
        for j in range(len(x)):
            jn = (j + 1) % len(x)
            m &= ((x[jn] - x[j]) * (Y - y[j]) - (y[jn] - y[j]) * (X - x[j])) * area >= 0
        den = n[0] * (X - w / 2) / k - n[1] * (Y - h / 2) / k + n[2]
        with np.errstate(divide="ignore", invalid="ignore"): z = d / den
        m &= (z > 0) & (z < zb[y0:y1, x0:x1])
        if m.any():
            zb[y0:y1, x0:x1][m] = z[m]
            fog = 0 if inside else np.clip((z[m] - 250) / 1400, 0, 0.6)[:, None]
            img[y0:y1, x0:x1][m] = K[i] * (1 - fog) + np.array([205, 225, 245]) * fog
    return Image.fromarray(img.astype(np.uint8))


def unit(v): return v / np.linalg.norm(v)


P = lambda x, y, z: O + [x, y, z - 14]  # coordenadas «plaza» del campamento  # noqa: E731
# Centro de cada mapa (Config/Mapas) y sus minas: (cima x, z, radio), como en Config/Fields.
M = {i: np.array([2200.0 + 1400 * i, 4.0, -100.0]) for i in range(1, 6)}
MINES = {i: [(0, -132, 112)] for i in range(1, 5)}
VIEWS = {
    "hub_plano": dict(eye=O + [0, 400, 1], look=O + [0, 0, 0], w=1000, h=1000, fov=48),
    "hub_llegada": dict(eye=P(0, 12, 138), look=P(0, 9, 30), fov=70),
    "hub_alto": dict(eye=P(0, 60, 170), look=P(0, 0, 20), fov=70),
    "hub_entradas": dict(eye=P(0, 10, 100), look=P(-60, 6, 60), fov=80),
    "hub_tiendas": dict(eye=P(0, 22, 46), look=P(0, 4, -50), fov=80),
}
for _m, _n in {1: "pradera", 2: "setas", 3: "playa", 4: "cantera", 5: "salvaje"}.items():
    c = M[_m]
    VIEWS[f"{_n}_plano"] = dict(eye=c + [0, 520, 1], look=c, w=1000, h=1000, fov=60)
    VIEWS[f"{_n}_llegada"] = dict(eye=c + [0, 12, 160], look=c + [0, 12, 40], fov=70)
    VIEWS[f"{_n}_puestos"] = dict(eye=c + [0, 12, 104], look=c + [0, 6, 150], fov=80)
    VIEWS[f"{_n}_alto"] = dict(eye=c + [-90, 80, 215], look=c + [30, 0, -20], fov=70)
    for _i, (x, z, r) in enumerate(MINES.get(_m, []), 1):
        out = unit(np.array([-x, 0.0, -z])); mouth = c + [x, 0, z] + out * (r + 5)
        VIEWS[f"{_n}_boca{_i}"] = dict(eye=mouth + out * 55 + [0, 12, 0], look=mouth + [0, 10, 0])
        for _k, (_dx, _dz, _lx, _lz) in enumerate([(0, 1, 12, 60), (38, 88, -20, 20), (-38, 88, 20, 20)]):  # planta 1, 2 y 3
            VIEWS[f"{_n}_planta{_k + 1}"] = dict(eye=mouth - out * (28 + _dz) + [_dx, 9 - 31 * _k, 0], look=mouth - out * (28 + _lz) + [_lx, 3 - 31 * _k, 0], inside=True, fov=80)

if __name__ == "__main__":
    out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    data = build()
    names, n = np.unique(data[5], return_counts=True)
    print("piezas:", len(data[0]), dict(zip(names.tolist(), n.tolist())))
    for name in sys.argv[2:] or VIEWS:
        render(data, **VIEWS[name]).save(out / f"{name}.png")
