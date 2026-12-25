const fs=require('fs');const f=process.argv[2];let t=fs.readFileSync(f,'utf8');const crlf=t.includes('\r\n');t=t.replace(/\r\n/g,'\n');
const once=(a,b)=>{const n=t.split(a).length-1;if(n!==1)throw new Error(n+' veces: '+a.slice(0,80));t=t.replace(a,()=>b)};
// 1) cabina abierta: función nueva justo antes de MechaModels.mecha
once(`function MechaModels.mecha(def, scale, withPilot)
	local s = scale or def.scale or 1`,`-- CABINA ABIERTA (def.abierta): la del modo mina. El meca mide unos 12 studs y el avatar del jugador
-- va sentado a la vista, a su tamaño real: la cara del meca queda delante de él, como el morro de un
-- coche, y detrás solo hay medio respaldo y un arco fino, para que la cámara no lo tape.
-- Todo en studs y medido desde la tarima (floorY); la cara entera cuelga del motor "Jaw" y se abate
-- hacia delante para subir y bajar.
local function openCockpit(model, torso, groups, floorY, def, steel, shade)
	local main, accent, glow = def.main, def.accent, def.glow
	local style = def.design and def.design.head or "fin"
	local neon = { Material = NEON }
	local dim = RGB(40, 42, 54)
	local function p(sx, sy, sz, x, y, z, color, extra)
		return box(model, sx, sy, sz, C(x, floorY + y, z), color, extra)
	end
	-- Bañera: tarima, costados bajos con pasamanos y trasera.
	p(5.2, 0.5, 5, 0, -0.05, 0, shade)
	for _, side in { -1, 1 } do
		p(0.5, 1.5, 4.2, side * 2.55, 0.85, 0.1, main)
		p(0.7, 0.3, 4.4, side * 2.55, 1.72, 0.1, accent)
		p(0.2, 0.4, 2.2, side * 2.85, 0.9, 0.1, glow, neon)
	end
	p(4.6, 1.7, 0.5, 0, 0.95, 2.25, main)
	-- Asiento con medio respaldo, consola y palancas.
	p(2.4, 1, 1.4, 0, 0.55, 0.2, dim)
	p(2.6, 2.6, 0.5, 0, 1.5, 1.15, dim)
	p(1.4, 0.4, 0.6, 0, 2.95, 1.15, accent)
	p(2.2, 0.9, 0.5, 0, 1.1, -1.85, steel)
	p(1.7, 0.2, 0.4, 0, 1.65, -1.85, glow, neon)
	for _, side in { -1, 1 } do
		local lever = {
			p(0.3, 1.8, 0.3, side * 1.5, 1.1, -1.4, RGB(30, 30, 40)),
			p(0.5, 0.5, 0.5, side * 1.5, 2.2, -1.4, glow, neon),
		}
		table.insert(groups, { name = side < 0 and "LeverL" or "LeverR", parts = lever, parent = torso, joint = C(side * 1.5, floorY + 0.2, -1.4) })
	end
	-- Arco antivuelco detrás de la cabeza, con dos focos.
	for _, side in { -1, 1 } do
		p(0.4, 3.6, 0.4, side * 2.4, 3.5, 2.25, steel)
		p(0.8, 0.8, 0.5, side * 2.4, 5.1, 1.85, dim)
		p(0.6, 0.6, 0.2, side * 2.4, 5.1, 1.5, glow, { Material = NEON, Name = "Foco" })
	end
	p(5.2, 0.4, 0.5, 0, 5.4, 2.25, accent)
	-- La cara: placa, ceja, ojos, dientes y mandíbula. Se abate entera con "Jaw".
	local face = {
		p(5.2, 1.5, 0.6, 0, 1, -2.6, main, { Name = "JawPlate" }),
		p(5.6, 0.4, 0.9, 0, 1.95, -2.65, accent),
		p(4.2, 0.4, 0.3, 0, 0.05, -2.75, WHITE),
		p(5, 0.8, 0.7, 0, -0.5, -2.7, accent),
	}
	for _, x in { -1.4, 0, 1.4 } do
		table.insert(face, p(0.15, 0.4, 0.35, x, 0.05, -2.76, RGB(20, 20, 26))) -- juntas de los dientes
	end
	if style == "mono" then
		table.insert(face, p(3.2, 0.7, 0.2, 0, 1.05, -2.95, glow, { Material = NEON, Name = "Eye" }))
	else
		for _, side in { -1, 1 } do
			table.insert(face, p(1.3, 0.7, 0.2, side * 1.25, 1.05, -2.95, glow, { Material = NEON, Name = "Eye" }))
		end
		table.insert(face, p(0.5, 0.9, 0.35, 0, 0.95, -2.95, accent))
	end
	-- Parabrisas bajo: llega al pecho del avatar, nunca a la cara.
	table.insert(face, box(model, 4.4, 0.9, 0.15, C(0, floorY + 2.55, -2.45) * CFrame.Angles(math.rad(-18), 0, 0), glow:Lerp(WHITE, 0.5), { Material = Enum.Material.Glass, Transparency = 0.6 }))
	-- El adorno de cada meca, en la cara o en el arco, sin tapar al avatar.
	if style == "horns" then
		for _, side in { -1, 1 } do
			table.insert(face, p(0.7, 0.7, 1.4, side * 3.05, 1.95, -2.9, WHITE))
			table.insert(face, p(0.5, 1.3, 0.5, side * 3.05, 2.8, -3.35, WHITE))
		end
	elseif style == "jaw" then
		table.insert(face, p(6, 0.9, 1.1, 0, -0.75, -3.05, accent))
		for _, side in { -1, 1 } do
			table.insert(face, p(0.6, 1, 0.5, side * 1.9, 0.05, -3.35, WHITE)) -- colmillos
		end
	elseif style == "crown" then
		for _, side in { -1, 1 } do
			p(0.5, 1.3, 0.5, side * 1.5, 6.2, 2.25, accent)
			p(0.4, 0.4, 0.4, side * 1.5, 7, 2.25, glow, neon)
		end
		p(0.6, 1.8, 0.6, 0, 6.45, 2.25, accent)
		p(0.5, 0.5, 0.5, 0, 7.55, 2.25, glow, neon)
	elseif style == "mono" then
		for _, side in { -1, 1 } do
			p(0.6, 1.4, 1.8, side * 3.05, 0.9, 0.9, accent)
		end
		p(0.25, 2.4, 0.25, 2, 6.75, 2.25, steel)
		p(0.45, 0.45, 0.45, 2, 8.05, 2.25, glow, neon)
	else -- "fin": aleta en el arco
		p(0.4, 1.7, 1.6, 0, 6.3, 2.5, accent)
		p(0.3, 0.3, 0.3, 0, 7.3, 2.2, glow, neon)
	end
	table.insert(groups, { name = "Jaw", parts = face, parent = torso, joint = C(0, floorY - 0.3, -2.5) })
end

function MechaModels.mecha(def, scale, withPilot)
	local s = scale or def.scale or 1`);
// 2) el modo abierto usa cabina a tamaño real y un taladro algo mayor
once(`	local u = withPilot and s or math.max(s, 0.92)
`,`	local open = def.abierta == true and not withPilot -- cabina abierta (modo mina)
	local u = withPilot and s or open and 1 or math.max(s, 0.92)
`);
// 3) envolver la cabina cerrada
const a=t.indexOf('	local wall = 5.4\n'),z=t.indexOf('	-- Hombros. Cada hombro, con su brazo, gira sobre el torso');if(a<0||z<0)throw new Error('cabina');
const old=t.slice(a,z).trimEnd();
t=t.slice(0,a)+'	if open then\n		openCockpit(model, torso, groups, floorY, def, steel, shade)\n	else\n'+old.split('\n').map(l=>l?'\t'+l:l).join('\n')+'\n	end\n\n'+t.slice(z);
// 4) broca mayor en modo mina: se ve y alcanza más
once(`	local shape = DRILL_SHAPES[design.drill or "cone"] or DRILL_SHAPES.cone
`,`	local shape = DRILL_SHAPES[design.drill or "cone"] or DRILL_SHAPES.cone
	if open then
		-- En pequeño, el taladro es lo que manda: más gordo y nunca más largo de lo que cabe en una cueva.
		shape = { length = math.min(shape.length * 1.15, 13), width = shape.width * 1.35, rings = shape.rings, forearm = shape.forearm * 1.15 }
	end
`);
once('-- La cabina va siempre cerrada, con asiento y palancas; el piloto conduce sentado.','-- La cabina va cerrada, con asiento y palancas; el piloto conduce sentado. Con def.abierta (modo mina)\n-- va abierta y el avatar se ve entero.');
fs.writeFileSync(f,crlf?t.replace(/\n/g,'\r\n'):t);console.log('ok');
