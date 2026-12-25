// node postura.js salida.png [id] : la secuencia "revienta" (sale de la roca) y la guardia; y un meca de geoda
const D = require('./dibujar'), escena = require('./escena'); const [, , out, id = '3'] = process.argv;
const r = escena(`
VISOR.require(VISOR.nodo("shared/Mecha/MecaForja")).publicar() VISOR.require(VISOR.nodo("shared/BrocaHelicoidal")).publicar()
local Modelos = VISOR.require(VISOR.nodo("shared/Mecha/MecaModelos"))
local geo = { id = "geo_granate", name = "Granate", base = ${id}, main = Color3.fromRGB(150, 20, 60), accent = Color3.fromRGB(40, 30, 60), glow = Color3.fromRGB(255, 90, 130), geoda = true }
for i, t in { 0, 0.35, 0.6, 0.78, 1 } do
	local m = Modelos.construir(geo) Modelos.postura(m, "revienta", t, true)
	for _, l in VISOR.volcar(m) do print("@P " .. i .. "\\t" .. l) end
end
local m = Modelos.construir(geo) for _, l in VISOR.volcar(m) do print("@P 6\\t" .. l) end
`);
if (r.log.length) console.log(r.log.join('\n')); if (r.status || r.err) { console.log(r.err.slice(0, 3000)); if (r.status) process.exit(1); }
const items = Object.keys(r.groups).map(g => ({ parts: D.parse(r.groups[g]), opt: { w: 480, h: 480, eye: [Math.sin(0.5) * 27, 8.5, -Math.cos(0.5) * 27], at: [0, 6, -1], fov: 40, ao: true } }));
D.save(out, D.sheet(items, 3));
