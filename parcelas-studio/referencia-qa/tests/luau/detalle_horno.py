"""Prueba sin Studio de DetalleHorno (20-12): monta un Workspace.Map de juguete con lo que hay
guardado en Parcelas-Studio.rbxl (marco viejo con ZoneSign, barrera con PlacaRequisito, caseta,
graderío y bloques de la Cantera, puestos PuestoMina viejos y rocas etiquetadas), corre
DetalleHorno.run() dos veces sobre el Roblox simulado y comprueba que cambia lo que debe, que
conserva lo de juego (atributos, barra de vida, etiquetas) y que la segunda vez no duplica nada.

    python tests/luau/detalle_horno.py        (devuelve 0 si todo pasa)
"""
import pathlib, shutil, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tests" / "luau"), str(ROOT / "tools" / "detalle")]
import minerales_aspecto as base  # noqa: E402

SERVER = ["MapProps", "MapGates", "ZoneGates", "MapThemes", "MineStalls", "DetalleHorno"]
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
local TAGS = {}
local CS = {}
function CS:AddTag(i, t) TAGS[t] = TAGS[t] or {}; TAGS[t][i] = true end
function CS:HasTag(i, t) return TAGS[t] ~= nil and TAGS[t][i] == true end
function CS:GetTags(i) local o = {} for t, set in TAGS do if set[i] then table.insert(o, t) end end return o end
local ws = inst("Workspace")
function I:IsDescendantOf(a) local p = self.Parent while p do if p == a then return true end p = p.Parent end return false end
function CS:GetTagged(t)
	local o = {}
	for i in TAGS[t] or {} do if i:IsDescendantOf(ws) then table.insert(o, i) end end
	return o
end
I.AddTag = function(self, t) CS:AddTag(self, t) end
I.HasTag = function(self, t) return CS:HasTag(self, t) end
function I:GetPivot() local p = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart") return p and p.CFrame or CFrame.new() end
function I:PivotTo(cf)
	local delta = cf * self:GetPivot():Inverse()
	for _, d in self:GetDescendants() do if d:IsA("BasePart") then d.CFrame = delta * d.CFrame end end
end
local services = inst("Folder"); services.Name = "Services"
local rs = inst("Folder"); shared.Parent = rs
env.workspace = ws
env.Random = Random
env.RaycastParams = { new = function() return {} end }
env.UDim2 = { new = function() return 0 end, fromScale = function() return 0 end, fromOffset = function() return 0 end }
env.UDim = { new = function() return 0 end }
env.Vector2 = env.Vector2 or { new = function() return 0 end }
env.warn = print
local RUN = { IsRunning = function() return false end }
env.game = { GetService = function(_, n)
	if n == "ReplicatedStorage" then return rs elseif n == "Workspace" then return ws
	elseif n == "CollectionService" then return CS elseif n == "RunService" then return RUN end
	return { AddTag = function() end, GetTagged = function() return {} end }
end }
for name, source in SSOURCES do
	local m = inst("ModuleScript"); m.Name = name; m._props.Source = source; m.Parent = services
end
local Fields = require(shared.Config.Fields)
local Models = require(shared.Models)
local function field(theme) for _, f in Fields do if f.theme == theme then return f end end end
local V, C = Vector3.new, CFrame.new
local function part(parent, name, size, cf)
	local p = inst("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Parent = parent; return p
end
local fails = 0
local function check(ok, msg) if not ok then fails += 1; print("FALLO", msg) else print("ok", msg) end end

-- Mapa de juguete, como el guardado en Parcelas-Studio.rbxl (20-12)
local map = inst("Model"); map.Name = "Map"; map.Parent = ws
local parcels = {}
for _, theme in { "coral", "quarry", "meadow" } do
	local fd = field(theme)
	local m = inst("Model"); m.Name = fd.name; m:SetAttribute("FieldId", fd.id); m.Parent = map
	parcels[theme] = m
	local f = if fd.entry == "E" then 1 else -1
	local function P(x, y, z) return fd.center + V(x * f, y, z) end
	-- Playa de Coral está movida 3 studs a mano en el mapa guardado: la puerta nueva debe seguirla.
	local shift = if theme == "coral" then V(3, 0.2, 0) else V(0, 0, 0)
	local gate = CFrame.lookAt(P(68, 0, 0) + shift, P(80, 0, 0) + shift)
	if theme ~= "meadow" then
		local marco = inst("Model"); marco.Name = "Marco"; marco.Parent = m
		part(marco, "ZoneSign", V(36, 7, 2), gate * C(0, 23, 0))
		part(marco, "Part", V(3, 20, 3), gate * C(12, 10, 0))
	end
	local barrier = part(m, "Barrier", V(22, 16.4, 0.8), gate * C(0, 16.6 / 2, 0))
	barrier:SetAttribute("FieldId", fd.id); CS:AddTag(barrier, "FieldBarrier")
	local plaque = inst("Model"); plaque.Name = "PlacaRequisito"; plaque.Parent = barrier
	part(plaque, "Sign", V(12.2, 4.2, 0.6), gate * C(0, 16.6 - 3.4, -1.1))
	if theme == "quarry" then
		part(m, "Part", V(16, 9, 10), C(P(50, 4.5, -56)))
		part(m, "Part", V(17.4, 1.4, 11.4), C(P(50, 9.6, -56)))
		for i = 0, 3 do part(m, "Part", V(24 - i * 5, 4, 24 - i * 5), C(P(-54 + i * 1.5 * f, 2 + i * 4, 54 + i * 1.5))) end
		part(m, "Part", V(5, 4, 5), C(P(-26, 2, 58)))
		part(m, "Part", V(3.6, 3, 3.6), C(P(-26.5, 5.5, 58)))
		part(m, "Part", V(5, 4, 5), C(P(60, 2, 3)))
	end
	-- puesto viejo: mostrador a (0, 1.5, -1) del suelo
	local st = inst("Model"); st.Name = "PuestoMina"; st.Parent = m
	local counter = part(st, "Counter", V(10, 3, 2.4), C(P(40, 0, -58)) * C(0, 1.5, -1))
	local pr = inst("ProximityPrompt"); pr.Parent = counter
	-- rocas guardadas
	local rocks = inst("Folder"); rocks.Name = "Rocks"; rocks.Parent = m
	for k = 1, 3 do
		local def = fd.rocks[k]
		local at = P(-20 + k * 8, 0, -10)
		local r = Models.rock(def, fd.id, at)
		r:SetAttribute("FieldId", fd.id); r:SetAttribute("RockId", def.id); r:SetAttribute("SpawnPos", at)
		r:SetAttribute("MaxHP", 50); r:SetAttribute("HP", 50); r:SetAttribute("Value", 7)
		r:SetAttribute("Height", r:GetAttribute("Height") * (if k == 3 then 2 else 1))
		local hb = inst("BillboardGui"); hb.Name = "Health"; hb.Parent = r
		CS:AddTag(r, "Rock")
		r.Parent = rocks
	end
end
-- un puesto en una mina del Bosque: no se toca
local bosque = inst("Model"); bosque.Name = "Bosque"; bosque.Parent = map
local bst = inst("Model"); bst.Name = "PuestoMina"; bst.Parent = bosque
part(bst, "Counter", V(10, 3, 2.4), C(2000, 1.5, 0))

local H = require(services.DetalleHorno)
local rep = H.run()
for _, l in rep do print("informe:", l) end
local coral, quarry, meadow = parcels.coral, parcels.quarry, parcels.meadow
check(coral:FindFirstChild("Puerta") ~= nil and coral:FindFirstChild("Marco") == nil, "Playa: puerta nueva y marco viejo fuera")
check(quarry:FindFirstChild("Puerta") ~= nil and quarry:FindFirstChild("Marco") == nil, "Cantera: puerta nueva y marco viejo fuera")
check(meadow:FindFirstChild("Puerta") == nil, "Pradera: sin tocar (ya tenía la suya)")
local fc = field("coral")
local cb = coral.Barrier
check(math.abs(cb.Position.X - (fc.center.X + 68 + 3)) < 0.01, "Playa: la barrera sigue en su sitio movido (x " .. cb.Position.X .. ")")
check(math.abs(cb.Size.Y - 13.4) < 0.01, "Playa: barrera a la altura nueva")
local pp = coral.Puerta:GetPivot()
check(math.abs((coral.Puerta:FindFirstChildWhichIsA("BasePart").Position.X)) > 0, "Playa: puerta con piezas")
local sign = cb.PlacaRequisito.Sign
check(math.abs(sign.Position.Y - (2.2 + 13.6 - 3.4)) < 0.05, "Playa: placa bajada con la barrera (y " .. sign.Position.Y .. ")")
check(quarry:FindFirstChild("CanteraDetalle") ~= nil, "Cantera: caseta, graderío y sillares nuevos")
local left = 0
for _, p in quarry:GetChildren() do
	if p:IsA("BasePart") and p.Name == "Part" then left += 1 end
end
check(left == 0, "Cantera: no quedan piezas viejas (" .. left .. ")")
local nst = 0
for _, m in { coral, quarry, meadow } do
	local s = m:FindFirstChild("PuestoMina")
	if s and s:GetAttribute("Detalle") and s:FindFirstChild("Counter", true) and s:FindFirstChild("ProximityPrompt", true) then nst += 1 end
end
check(nst == 3, "Puestos de las parcelas cambiados, con mostrador y botón (" .. nst .. "/3)")
check(bst.Parent == bosque and bst:GetAttribute("Detalle") == nil, "Puesto del Bosque sin tocar")
local good, total = 0, 0
for _, r in CS:GetTagged("Rock") do
	total += 1
	if r:GetAttribute("Monton") and r:GetAttribute("HP") == 50 and r:GetAttribute("Value") == 7 and r:FindFirstChild("Health")
		and r:GetAttribute("SpawnPos") and r.Name == "Rock" then good += 1 end
end
check(total == 9 and good == 9, "Rocas: 9 rehechas con vida, valor, sitio y barra (" .. good .. "/" .. total .. ")")
local n1 = #map:GetDescendants()
local rep2 = H.run()
for _, l in rep2 do print("informe 2:", l) end
check(#map:GetDescendants() == n1, "Segunda pasada: no duplica nada (" .. n1 .. " -> " .. #map:GetDescendants() .. ")")
print("FALLOS " .. fails)
"""


def main():
    vd = __import__("vista_detalle")
    boxes = base.kit_boxes()
    gem = "local GEMKIT = {\n" + "\n".join(
        f'["{n}"] = {{ {hi[0]-lo[0]:.5f}, {hi[1]-lo[1]:.5f}, {hi[2]-lo[2]:.5f} }},' for n, (lo, hi) in boxes.items() if n != "perla") + "\n}\n"
    src = ROOT / "studio" / "src"
    q = lambda p: base.long_string(p.read_text(encoding="utf-8").replace("\r\n", "\n"))  # noqa: E731
    sh = "local SOURCES = {\n" + "\n".join(f'["{m}"] = {q(src / "shared" / (m + ".lua"))},' for m in SHARED) + "\n}\n"
    sv = "local SSOURCES = {\n" + "\n".join(f'["{m}"] = {q(src / "server" / "Services" / (m + ".lua"))},' for m in SERVER) + "\n}\n"
    script = gem + sh + sv + (ROOT / "tests/luau/minerales_roblox.luau").read_text(encoding="utf-8") + base.STUBS + HARNESS
    with tempfile.TemporaryDirectory() as tmp:
        t = pathlib.Path(tmp) / "horno.luau"
        t.write_text(script, encoding="utf-8")
        r = subprocess.run([shutil.which("luau"), str(t)], capture_output=True, text=True, encoding="utf-8")
    print(r.stdout[-6000:], r.stderr[-3000:])
    return 0 if r.returncode == 0 and "FALLOS 0" in r.stdout else 1


if __name__ == "__main__":
    sys.exit(main())
