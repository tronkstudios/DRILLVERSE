// node mecas.js [carpeta] : mide y dibuja los ocho mecas con el código real de MechaModels
const D = require('./dibujar'), escena = require('./escena'), path = require('path'); const out = process.argv[2] || '.';
const r = escena(`
local Config = VISOR.require(VISOR.nodo("shared/Mecha/MechaConfig"))
local Models = VISOR.require(VISOR.nodo("shared/Mecha/MechaModels"))
for i, def in Config.Mechas do
	local model = Models.mecha(def)
	local lo, hi = VISOR.limites(VISOR.partes(model))
	local n, vis = 0, 0
	for _, p in VISOR.partes(model) do n += 1 if p.Transparency < 1 then vis += 1 end end
	print(string.format("%d %s esc %.2f  ancho %.1f alto %.1f fondo %.1f  piezas %d  base %.2f  piso %s  brazo %s", i, def.name, def.scale or 1, hi.X - lo.X, hi.Y - lo.Y, hi.Z - lo.Z, n, model.PrimaryPart.CFrame.Y - lo.Y, tostring(model:GetAttribute("CockpitFloor")), tostring(model:GetAttribute("DrillReach"))))
	for _, l in VISOR.volcar(model) do print("@P " .. i .. "\\t" .. l) end
end
`);
console.log(r.log.join('\n')); if (r.status) { console.log(r.err.slice(0, 3000)); process.exit(1); }
if (process.argv[3] !== 'medir') { const items = Object.keys(r.groups).map(g => { const parts = D.parse(r.groups[g]), L = D.limits(parts), S = Math.max(...L.size); const a = -0.6; const eye = [L.mid[0] + Math.sin(a) * S * 1.55, L.mid[1] + S * 0.28, L.mid[2] - Math.cos(a) * S * 1.55]; return { parts, opt: { w: 420, h: 420, eye, at: L.mid, fov: 42 } }; }); D.save(path.join(out, 'mecas.png'), D.sheet(items, 4)); }
