// node picando.js salida.png [ids] : cada meca con su modelo DE VERDAD picando una roca, movido por MecaMinaCuerpo como en el juego.
// Mide cuánto entra la punta (attachment DrillTip) en la cara de la roca con rocas bajas, medias y altas, de frente y de lado.
const D = require('./dibujar'), escena = require('./escena'); const [, , out, ids = '1,2,3,4,5,6,7,8'] = process.argv;
const r = escena(`
VISOR.require(VISOR.nodo("shared/Mecha/MecaForja")).publicar() VISOR.require(VISOR.nodo("shared/BrocaHelicoidal")).publicar()
local Modelos = VISOR.require(VISOR.nodo("shared/Mecha/MecaModelos"))
local Cuerpo = VISOR.require(VISOR.nodo("client/Controllers/MecaMinaCuerpo"))
local Contacto = VISOR.require(VISOR.nodo("client/Controllers/MecaMinaContacto"))
local function rigDe(model)
	local rig = { spins = {}, waist = model:FindFirstChild("Waist", true) }
	rig.w0 = rig.waist.C0
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and string.sub(d.Name, 1, 9) == "DrillSpin" then table.insert(rig.spins, { motor = d, c0 = d.C0 }) end
	end
	for _, n in { "ShoulderL", "ShoulderR", "ElbowL", "ElbowR" } do
		local j = model:FindFirstChild(n, true)
		if j then rig[n] = { motor = j, c0 = j.C0 } end
	end
	return rig
end
local peor = 0
for _, id in { ${ids} } do
	for caso, P in { Vector3.new(0.5, 4.2, -9.5), Vector3.new(2.5, 1.6, -9), Vector3.new(-2.5, 8.5, -9.5) } do
		local model = Modelos.construir(id, { casco = true })
		local rig = rigDe(model)
		local base = model.PrimaryPart
		-- El meca anda hasta que llega: lo mismo que hace el controlador con el plan.
		Cuerpo.paso(model, rig, 1 / 60, 0)
		local med = Cuerpo.medidas(model)
		local plan = Contacto.plan(base.CFrame, med, P)
		local anda = plan.falta
		P = P + Vector3.new(0, 0, anda + 0.02)
		local function cuadro(t)
			rig.waist.C0 = rig.w0
			for _, n in { "ShoulderL", "ShoulderR", "ElbowL", "ElbowR" } do if rig[n] then rig[n].motor.C0 = rig[n].c0 end end
			Cuerpo.apuntar(model, P)
			Cuerpo.paso(model, rig, 1 / 60, t)
		end
		local t, tarda = 0, nil
		for i = 1, 90 do
			t += 1 / 60
			if Cuerpo.toca(model) and not tarda then tarda = i end
			if tarda and (i - tarda) % 19 == 0 then Cuerpo.golpe(model, t) end
			cuadro(t)
		end
		Cuerpo.golpe(model, t)
		cuadro(t) -- el fotograma del golpe
		Modelos.asentar(model)
		local punta = nil
		for _, d in model:GetDescendants() do if d.Name == "DrillTip" and d:IsA("Attachment") then punta = punta or d.Parent.CFrame * (d.CFrame or CFrame.new(d.Position)) end end
		local lejos = punta and (punta.Position - P).Magnitude or 99
		peor = math.max(peor, tarda and lejos or 99)
		print(string.format("%s caso %d: llega en %s fotogramas, la punta queda a %.2f del punto (entra %.1f), anda %.2f", tostring(id), caso, tostring(tarda), lejos, Contacto.HUNDE, anda))
		if caso == 1 then
			local roca = Instance.new("Model") roca.Parent = model
			for i, q in { { 0, 0, 6.4, 5.6, 5 }, { -2.2, -1.4, 3.6, 3, 4 }, { 2.4, -1.7, 3.2, 2.6, 3.6 } } do
				local p = Instance.new("Part") p.Anchored = true p.Size = Vector3.new(q[3], q[4], q[5]) p.Color = Color3.fromRGB(126 - i * 8, 132 - i * 8, 150 - i * 8)
				p.CFrame = CFrame.new(P.X + q[1], q[4] / 2 + 0.2, P.Z - q[5] / 2) p.Parent = roca
			end
			for _, l in VISOR.volcar(model) do print("@P " .. tostring(id) .. "\\t" .. l) end
		end
	end
end
print(string.format("PEOR: %.2f studs", peor))
`);
console.log(r.log.join('\n')); if (r.status || r.err) { console.log(r.err.slice(0, 2500)); if (r.status) process.exit(1); }
const items = Object.keys(r.groups).map(g => { const parts = D.parse(r.groups[g]); const a = 1.05, d = 30; return { parts, opt: { w: 480, h: 400, eye: [Math.sin(a) * d, 10, -4 - Math.cos(a) * d], at: [0, 5, -4.5], fov: 36, ao: true } }; });
D.save(out, D.sheet(items, Math.min(4, items.length)));
