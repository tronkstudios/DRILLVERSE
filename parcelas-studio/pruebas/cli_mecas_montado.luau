-- Montado en un meca de mina: la broca toca la roca, el ritmo, la mochila llena, soltar, el dedo que mira, las
-- ventanas, bajarse picando y la caída a la capa de abajo. Código real de MecaMina*.luau; el esqueleto del meca lleva
-- las medidas de MecaModelos y se calcula la punta por la cadena de motores, como haría la física.
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local ALTO = 8.05 -- del suelo a la raíz del piloto
local RITMO = 3.2
rawset(Enum.RenderPriority.Camera, "Value", 200)
-- En Roblox todo ScreenGui mide lo que la pantalla.
local crear = Instance.new
rawset(Instance, "new", function(clase, padre)
	local x = crear(clase, padre)
	if clase == "ScreenGui" then rawset(x, "AbsoluteSize", Vector2.new(1280, 720)) end
	return x
end)

-- Un meca con los motores y atributos de MecaModelos (escala 1).
local function esqueleto(W, dos, largo, piston)
	local m = Instance.new("Model")
	m.Name = "Meca"
	local function pieza(nombre, at)
		local p = Instance.new("Part", m)
		p.Name, p.Size = nombre, V(1, 1, 1)
		p.CFrame = C(at)
		p.CanCollide, p.CanQuery = false, false
		return p
	end
	local function motor(nombre, padre, hija, at)
		local j = Instance.new("Motor6D")
		j.Name = nombre
		rawset(j, "Part0", padre)
		rawset(j, "Part1", hija)
		rawset(j, "C0", padre.CFrame:ToObjectSpace(C(at)))
		rawset(j, "C1", hija.CFrame:ToObjectSpace(C(at)))
		j.Parent = padre
		return { motor = j, c0 = j.C0 }
	end
	local base = pieza("Base", V(0, 0.2, 0))
	base.Size = V(3, 0.4, 3)
	rawset(m, "PrimaryPart", base)
	local torso = pieza("Torso", V(0, 6.6, 0.2))
	local rig = { spins = {}, waist = motor("Waist", base, torso, V(0, 4.9, 0.1)).motor }
	rig.w0 = rig.waist.C0
	for _, lado in if dos then { 1, -1 } else { 1 } do
		local letra = if lado > 0 then "R" else "L"
		local hombro = pieza("Hombro" .. letra, V(4.5 * lado, 6.55, 0.1))
		local brazo = pieza("Forearm", V(4.55 * lado, 5.45, -0.85))
		local broca = pieza("Broca" .. letra, V(4.55 * lado, 5.45, -4))
		rig["Shoulder" .. letra] = motor("Shoulder" .. letra, torso, hombro, V(3.6 * lado, 7.7, 0.1))
		rig["Elbow" .. letra] = motor("Elbow" .. letra, hombro, brazo, V(4.55 * lado, 5.45, 0.1))
		table.insert(rig.spins, motor(if lado > 0 then "DrillSpin" else "DrillSpin2", brazo, broca, V(4.55 * lado, 5.45, -3)))
	end
	local tolva = Instance.new("Model", m)
	tolva.Name = "Tolva"
	for i = 1, 9 do
		local mena = Instance.new("Part", tolva)
		mena.Name, mena.Size, mena.Transparency, mena.CanCollide, mena.CanQuery = "Mena", V(1, 1, 1), 1, false, false
		mena:SetAttribute("Desde", (i - 0.5) / 9)
	end
	m:SetAttribute("Modo", "mina")
	m:SetAttribute("Meca", if dos then 6 else 1)
	m:SetAttribute("Scale", 0.5)
	m:SetAttribute("BrocaBase", 3.1)
	m:SetAttribute("Broca", largo or 4.4)
	m:SetAttribute("Piston", piston or 2.8)
	m:SetAttribute("OwnerUserId", W.player.UserId)
	m:SetAttribute("PicaN", 0)
	return m, rig
end

-- Dónde queda la punta de verdad siguiendo los motores desde la base.
local function punta(m, rig, letra)
	local function sigue(cf, j) return cf * j.C0 * j.C1:Inverse() end
	letra = letra or "R"
	local cf = sigue(m.PrimaryPart.CFrame, rig.waist)
	cf = sigue(cf, rig["Shoulder" .. letra].motor)
	cf = sigue(cf, rig["Elbow" .. letra].motor)
	local spin
	for _, s in rig.spins do
		if (s.motor.Name == "DrillSpin") == (letra == "R") then spin = s.motor end
	end
	return (cf * spin.C0 * C(0, 0, -m:GetAttribute("Broca"))).Position
end

-- Lo que hace stepRigs antes de llamar a animar: deja cada motor en su postura de andar (aquí, la de reposo).
local function reposa(rig)
	rig.waist.C0 = rig.w0
	for _, k in { "ShoulderR", "ElbowR", "ShoulderL", "ElbowL" } do
		if rig[k] then rig[k].motor.C0 = rig[k].c0 end
	end
end

local function mundo(opts)
	opts = opts or {}
	local W = H.client({ position = V(0, ALTO, 0) })
	local nada = function() end
	W.golpes, W.contornos, W.sonidos, W.avisos, W.pedidos = {}, {}, {}, {}, {}
	W.STUBS["client/Controllers/Effects"] = { setTarget = function(r) table.insert(W.contornos, r or false) end, impact = function() error("lo pinta PicarEventos, no el meca") end }
	W.STUBS["client/Controllers/SoundController"] = { hit = function() error("lo suena PicarEventos, no el meca") end, play = nada }
	W.STUBS["client/Controllers/AvisoCentral"] = { mochila = function() table.insert(W.avisos, 1) return true end }
	W.STUBS["client/Controllers/FloatingNumbers"] = { myHit = nada, finish = nada }
	W.STUBS["client/Controllers/RockWearController"] = {
		topY = function(r) return r.Position.Y + r.Size.Y / 2 end, visual = function(r) return r end, jolt = nada,
	}
	W.STUBS["client/Controllers/HudLayout"] = {
		windowOpen = function() return W.player:GetAttribute("VentanaCentro") == true end, menuOpen = function() return false end,
		compact = function() return false end, Changed = { Connect = nada },
	}
	W.botones = {}
	W.STUBS["client/Controllers/UiKit"] = {
		COLORS = { purple = 1, grey = 2, orange = 3, ink = 4 },
		button = function(parent, props, texto, _, _, alPulsar)
			local b = Instance.new("TextButton", parent)
			b.Name = props.Name
			rawset(b, "InputBegan", newSignal())
			local r = { frame = b, texto = texto, pulsar = alPulsar, setColor = nada }
			r.setText = function(t) r.texto = t end
			W.botones[props.Name] = r
			return r
		end,
	}
	W.suelo = W.part({ name = "Suelo", size = V(400, 1, 400), at = V(0, -0.5, 0) })
	W.root.Size = V(2, 2, 1)
	W.root.CFrame = C(0, ALTO, 0)
	local humanoid = W.player.Character.Humanoid
	humanoid.Health, humanoid.AutoRotate, humanoid.FloorMaterial = 100, true, 1
	humanoid.RigType = Enum.HumanoidRigType.R15
	W.humanoid = humanoid
	W.camera.Focus = C(0, 9, 0)
	W.camera.WorldToViewportPoint = function(_, p) local x, y = W.screen(p) return V(x, y, 10) end
	W.player.CameraMinZoomDistance, W.player.CameraMaxZoomDistance = 0.5, 128
	W.lookFrom(V(0, 22, 20), V(0, 5, -6))
	W.modelo, W.rig = esqueleto(W, opts.dos, opts.largo, opts.piston)
	W.modelo.Parent = W.workspace
	W.modelo:AddTag("Mecha")
	-- Lo que pone DrillController al arrancar: quien pinta y suena los golpes que no son de la mano.
	W.require("shared/PicarEventos").usar({ pintar = function(info) table.insert(W.golpes, info) table.insert(W.sonidos, info.roca) end })
	W.mina = W.require("client/Controllers/MecaMinaController")
	W.mina.start({ FireServer = function(_, accion, datos) table.insert(W.pedidos, { accion, datos }) end })
	-- Lo que hacen el motor de físicas y stepRigs: el Humanoid anda y gira, el meca va soldado y se anima al final.
	function humanoid:Move(v) W.va = v end
	W.service("RunService").RenderStepped:Connect(function(dt)
		dt = if type(dt) == "number" and dt > 0 then dt else 1 / 60
		if W.va and W.va.Magnitude > 0.1 then
			local hacia = CFrame.lookAt(W.root.Position, W.root.Position + W.va)
			W.root.CFrame = W.root.CFrame:Lerp(hacia, 0.3).Rotation + (W.root.Position + W.va * 17 * dt)
			W.va = nil
		end
		W.modelo.PrimaryPart.CFrame = W.root.CFrame * C(0, 0.2 - ALTO, 0)
		reposa(W.rig)
		W.mina.animar(W.modelo, W.rig, dt, CLOCK.now)
		W.punta = punta(W.modelo, W.rig)
	end)
	W.player:SetAttribute("MecaEquipado", 1)
	W.player:SetAttribute("MecaNivel", 1)
	if opts.pie then
		W.mina.estado({ mounted = false })
	else
		W.player:SetAttribute("ConMecha", true)
		W.mina.estado({ mounted = true, modo = "mina" })
	end
	H.run(0.5)
	function W.picados()
		local n = 0
		for _, p in W.pedidos do if p[1] == "Picar" then n += 1 end end
		return n
	end
	function W.llamadas()
		local n = 0
		for _, p in W.pedidos do if p[1] == "Call" then n += 1 end end
		return n
	end
	function W.ultimo()
		for i = #W.pedidos, 1, -1 do if W.pedidos[i][1] == "Picar" then return W.pedidos[i][2] end end
		return {}
	end
	function W.sobre(tipo, at)
		local x, y = W.screen(at)
		return W.press(tipo, x, y), x, y
	end
	return W
end

H.case("contacto: la punta cae en el punto con menos de 0,05 en una rejilla delante, a los lados, alta y baja", function()
	local W = H.client({})
	local Contacto = W.require("client/Controllers/MecaMinaContacto")
	local probados, peor = 0, 0
	for _, largo in { 4.4, 5.6 } do
		local medidas = { cintura = C(0, 4.7, 0.1), torso = C(3.6, 2.8, 0), brazo = C(0.95, -2.25, 0), base = 3.1, largo = largo, piston = 2.8 }
		for x = -9, 9, 1.5 do
			for y = 0.5, 11, 1.5 do
				for z = -14, -6, 1 do
					local p = V(x, y, z)
					local a = Contacto.plan(C(0, 0.2, 0), medidas, p, 0)
					if a.falta == 0 and a.fuera == 0 and a.salida > -Contacto.RECOGE + 1e-6 then
						probados += 1
						peor = math.max(peor, (a.punta - p).Magnitude)
					elseif a.fuera == 0 and a.falta > 0 then
						-- Fuera de alcance: apunta bien y se queda corta justo lo que dice.
						H.near((a.punta - p).Magnitude, a.falta, 0.01, "lo que falta")
					end
					H.truthy(math.abs(a.yaw) <= Contacto.YAW + 1e-9 and math.abs(a.pitch) <= Contacto.PITCH + 1e-9, "topes")
					H.truthy(a.salida >= -Contacto.RECOGE and a.salida <= medidas.piston, "pistón")
				end
			end
		end
	end
	H.truthy(probados > 400, "hay bastantes puntos al alcance: " .. probados)
	H.truthy(peor < 0.05, "peor error " .. peor)
end)

H.case("ratón mantenido: pica esa roca, al ritmo, con la punta dentro de la cara", function()
	local W = mundo()
	local roca = W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
	W.stone(V(7, 0, -9))
	W.sobre("raton", V(0, 3, -6.6))
	H.run(0.4)
	H.truthy(W.picados() >= 1, "primer golpe pronto")
	local antes = W.picados()
	H.run(10)
	H.near(W.picados() - antes, 10 * RITMO, 1, "golpes en 10 s")
	for _, p in W.pedidos do H.eq(p[2].roca, roca, "roca") end
	-- La cara de delante está en z = -6,5: la punta entra y sale de ella, sin pasarse.
	local minimo, maximo = math.huge, -math.huge
	for _ = 1, 60 do
		H.run(1 / 60)
		local fondo = (-6.5) - W.punta.Z -- cuánto ha entrado
		minimo, maximo = math.min(minimo, fondo), math.max(maximo, fondo)
	end
	H.truthy(maximo > 0.2 and maximo < 0.6, "entra " .. maximo)
	H.truthy(minimo < -0.2 and minimo > -1.2, "retrocede " .. minimo)
	H.eq(#W.sonidos, W.picados(), "se pinta y suena una vez por golpe")
	H.eq(W.golpes[1].fuente, "meca") H.eq(W.golpes[1].mio, true)
	H.eq(W.player:GetAttribute("Taladrando"), true, "aviso al HUD")
end)

H.case("soltar: se acaban los golpes y el brazo vuelve a su sitio", function()
	local W = mundo()
	W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
	local dedo = W.sobre("raton", V(0, 3, -6.6))
	H.run(1)
	local antes = W.picados()
	W.release(dedo)
	H.run(1)
	H.eq(W.picados(), antes, "golpes después de soltar")
	H.near(W.punta.Z - W.root.Position.Z, -3 - 4.4, 0.05, "punta en reposo")
	H.eq(W.player:GetAttribute("Taladrando"), nil, "aviso al HUD")
	H.eq(W.contornos[#W.contornos], false, "contorno apagado")
end)

H.case("lejos: anda solo hasta que llega el brazo y entonces golpea", function()
	local W = mundo()
	local roca = W.stone(V(0, 0, -30), { size = V(5, 5, 5), max = 1000 })
	W.sobre("raton", V(0, 3, -27.6))
	H.run(0.5)
	H.eq(W.picados(), 0, "aún no llega")
	H.run(3)
	H.truthy(W.picados() > 2 and W.ultimo().roca == roca, "golpea al llegar")
	H.truthy(W.root.Position.Z < -12 and W.root.Position.Z > -22, "se queda a su distancia: " .. W.root.Position.Z)
end)

H.case("de lado: el cuerpo se gira hacia la roca y golpea", function()
	local W = mundo()
	local roca = W.stone(V(9, 0, 3), { size = V(5, 5, 5), max = 1000 })
	W.lookFrom(V(-6, 24, 10), V(9, 2, 3))
	W.sobre("raton", V(9, 5, 3))
	H.run(2)
	H.truthy(W.picados() > 2 and W.ultimo().roca == roca, "golpea")
	H.truthy(W.root.CFrame.LookVector:Dot(V(9, 0, 3).Unit) > 0.7, "mira hacia la roca")
end)

H.case("mochila llena: ni un golpe, un aviso por pulsación; el Prisma de la Suerte sí", function()
	local W = mundo()
	W.modelo:SetAttribute("Carga", 1)
	W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
	local dedo = W.sobre("raton", V(0, 3, -6.6))
	H.run(1)
	H.eq(#W.sonidos, 0, "golpes")
	H.eq(#W.avisos, 1, "avisos")
	W.release(dedo)
	W.sobre("raton", V(0, 3, -6.6))
	H.run(0.3)
	H.eq(#W.avisos, 2, "aviso en la segunda pulsación")
	local S = mundo()
	S.modelo:SetAttribute("Carga", 1)
	S.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000, attrs = { Lucky = true } })
	S.sobre("raton", V(0, 3, -6.6))
	H.run(1)
	H.truthy(S.picados() > 1, "el Prisma sí")
end)

H.case("mochila: salen los trozos que tocan según Carga", function()
	local W = mundo()
	local function vistos()
		local n = 0
		for _, p in W.modelo:FindFirstChild("Tolva"):GetChildren() do if p.Transparency == 0 then n += 1 end end
		return n
	end
	H.eq(vistos(), 0, "vacía")
	W.modelo:SetAttribute("Carga", 0.5)
	H.run(0.5)
	H.eq(vistos(), 5, "a medias")
	W.modelo:SetAttribute("Carga", 1)
	H.run(0.5)
	H.eq(vistos(), 9, "llena")
	W.modelo:SetAttribute("Carga", 0)
	H.run(0.1)
	H.eq(vistos(), 0, "vendida")
end)

H.case("la roca desaparece picando: sigue con la de delante y, si no hay, no pide nada", function()
	local W = mundo()
	local roca, otra = W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 }), W.stone(V(3, 0, -12), { size = V(5, 5, 5), max = 1000 })
	W.sobre("raton", V(0, 3, -6.6))
	H.run(1)
	roca:Destroy()
	H.run(1.5)
	H.eq(W.ultimo().roca, otra, "sigue con la otra")
	otra:Destroy()
	H.run(0.1)
	local antes = W.picados()
	H.run(1)
	H.eq(W.picados(), antes, "sin rocas")
end)

H.case("suelo, aire, robot y geoda: no se pica nada, con ratón ni con dedo", function()
	for _, tipo in { "raton", "dedo" } do
		for i = 1, 4 do
			local W = mundo()
			W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
			local at = V(-8, 0, -6)
			if i == 2 then
				at = V(0, 60, -60)
			elseif i == 3 then
				local robots = Instance.new("Folder", W.workspace)
				robots.Name = "Miners"
				local robot = Instance.new("Model", robots)
				robot:SetAttribute("OwnerId", W.player.UserId)
				rawset(robot, "GetBoundingBox", function() return C(-8, 2, -6), V(3, 5, 3) end)
				rawset(robot, "PrimaryPart", W.part({ name = "Cuerpo", size = V(3, 5, 3), at = V(-8, 2.5, -6), collide = false, parent = robot }))
				at = V(-8, 4, -5)
			elseif i == 4 then
				local puesto = Instance.new("Model", W.workspace)
				puesto:AddTag("GachaMachine")
				W.part({ name = "Body", size = V(5, 6, 5), at = V(-8, 3, -6), alpha = 1, collide = false, parent = puesto })
				at = V(-8, 4, -4)
			end
			W.sobre(tipo, at)
			H.run(1)
			H.eq(W.picados(), 0, tipo .. " caso " .. i)
		end
	end
end)

H.case("dedo que se arrastra nada más tocar una roca: mira, y al soltar tampoco pica", function()
	local W = mundo()
	W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
	local dedo, x, y = W.sobre("dedo", V(0, 3, -6.6))
	H.run(0.05)
	W.drag(dedo, x + 40, y)
	H.run(0.6)
	H.eq(W.picados(), 0, "mirando")
	W.release(dedo)
	H.run(0.6)
	H.eq(W.picados(), 0, "al soltar")
end)

-- El dedo de PICAR es otro: el botón se lo queda la pantalla y no llega a la puntería.
local function pulsaPicar(W)
	local dedo = { UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Unknown, Position = V(900, 500, 0) }
	W.botones.Picar.frame.InputBegan:Fire(dedo)
	return dedo
end
local function taladra(W) return W.player:GetAttribute("Taladrando") == true end

H.case("PICAR con otro dedo mientras uno mueve la cámara, y el relevo cuando el que picaba suelta", function()
	for i, donde in { V(30, 0, 10), V(0, 3, -6.6) } do -- el de la cámara empieza en el aire, o sobre la propia roca
		local W = mundo()
		local roca = W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
		local mira, x, y = W.sobre("dedo", donde)
		H.run(0.05)
		W.drag(mira, x + 40, y)
		H.run(0.4)
		H.eq(W.picados(), 0, i .. ": mirando") H.eq(taladra(W), false, i .. ": mirar no es taladrar")
		local dedo = pulsaPicar(W)
		W.drag(mira, x + 90, y + 10)
		H.run(1.2)
		H.truthy(W.picados() > 2 and W.ultimo().roca == roca, i .. ": pica moviendo la cámara")
		H.eq(taladra(W), true, i .. ": taladrando")
		W.release(mira)
		local antes = W.picados()
		H.run(1)
		H.truthy(W.picados() > antes + 1, i .. ": sigue al soltar la cámara")
		W.release(dedo)
		H.run(0.1)
		antes = W.picados()
		H.run(1)
		H.eq(W.picados(), antes, i .. ": al soltar PICAR para") H.eq(taladra(W), false)
	end
	local W = mundo()
	W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
	local uno = W.sobre("dedo", V(0, 3, -6.6))
	H.run(1)
	local dedo = pulsaPicar(W)
	H.run(0.3)
	W.release(uno)
	H.run(0.1)
	local antes = W.picados()
	H.run(1)
	H.truthy(W.picados() > antes + 1, "PICAR toma el relevo")
	W.player:SetAttribute("VentanaCentro", true)
	H.run(0.1)
	W.player:SetAttribute("VentanaCentro", nil)
	antes = W.picados()
	H.run(1)
	H.eq(W.picados(), antes, "tras una ventana hay que volver a pulsar")
	W.release(dedo)
end)

H.case("Taladrando solo cuando la broca toca: ni sin roca, ni yendo hacia ella, ni al quedarse sin ninguna", function()
	local W = mundo()
	local dedo = pulsaPicar(W)
	H.run(1)
	H.eq(taladra(W), false, "PICAR sin roca")
	W.release(dedo)
	local lejos = W.stone(V(0, 0, -24), { size = V(5, 5, 5), max = 1000 })
	dedo = W.sobre("raton", V(0, 3, -21.6))
	H.run(0.15)
	H.eq(W.picados(), 0) H.eq(taladra(W), false, "andando hacia la roca")
	H.run(2)
	H.truthy(W.picados() > 1, "ha llegado") H.eq(taladra(W), true, "tocando")
	lejos.Parent = nil
	H.run(1)
	H.eq(taladra(W), false, "ya no queda roca y se sigue pulsando")
	W.release(dedo)
end)

H.case("rocas de otro jugador: R2 y PICAR van a la libre; señalada, se pregunta una vez y no se finge el golpe", function()
	local W = mundo()
	local ajeno = W.stone(V(0, 0, -8), { size = V(4, 4, 4), max = 1000, attrs = { Lucky = true, OwnerId = W.player.UserId + 1 } })
	local libre = W.stone(V(4, 0, -9), { size = V(4, 4, 4), max = 1000 })
	rawset(W.input, "PreferredInput", Enum.PreferredInput.Gamepad)
	H.run(0.6)
	H.eq(W.contornos[#W.contornos], libre, "el contorno enseña la libre")
	local r2 = W.press("mando")
	H.run(1.7)
	H.truthy(W.picados() > 2, "R2 pica")
	for _, p in W.pedidos do H.truthy(p[1] ~= "Picar" or p[2].roca == libre, "nunca la ajena") end
	W.release(r2)
	H.run(0.3)
	local antes, pintados = W.picados(), #W.golpes
	local raton = W.sobre("raton", V(0, 2, -6))
	H.run(2)
	H.eq(W.picados() - antes, 1, "una pregunta") H.eq(W.ultimo().roca, ajeno) H.eq(#W.golpes, pintados, "sin golpe fingido")
	W.release(raton)
end)

H.case("mochila llena: R2 y PICAR eligen antes el Prisma propio o la Megaveta que la roca común", function()
	for _, extra in { { Lucky = true }, { Megaveta = true } } do
		local W = mundo()
		W.modelo:SetAttribute("Carga", 1)
		W.stone(V(0, 0, -8), { size = V(4, 4, 4), max = 1000 })
		if extra.Lucky then extra.OwnerId = W.player.UserId end
		local buena = W.stone(V(4.5, 0, -9), { size = V(4, 4, 4), max = 1000, attrs = extra })
		local r2 = W.press("mando")
		H.run(1.5)
		H.truthy(W.picados() > 2 and W.ultimo().roca == buena, "R2") H.eq(#W.avisos, 0, "sin aviso de mochila")
		W.release(r2)
		H.run(0.3)
		local antes, dedo = W.picados(), pulsaPicar(W)
		H.run(1.5)
		H.truthy(W.picados() > antes + 2 and W.ultimo().roca == buena, "PICAR")
		W.release(dedo)
	end
end)

H.case("dedo quieto y toque corto: uno pica y el otro da su golpe", function()
	local W = mundo()
	W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
	local dedo = W.sobre("dedo", V(0, 3, -6.6))
	H.run(0.06)
	W.release(dedo)
	H.run(1)
	H.eq(W.picados(), 1, "toque corto")
	dedo = W.sobre("dedo", V(0, 3, -6.6))
	H.run(2)
	H.truthy(W.picados() > 5, "mantenido")
	-- Con el dedo ya picando, mover la cámara no cambia la roca.
	W.lookFrom(V(12, 22, 16), V(3, 5, -6))
	local antes = W.picados()
	H.run(1)
	H.truthy(W.picados() > antes, "sigue al girar la cámara")
	W.release(dedo)
end)

H.case("mando: el contorno antes de apretar, R2 pica la de delante, y al pasar a táctil no se queda pillado", function()
	local W = mundo()
	local roca = W.stone(V(0, 0, -11), { size = V(5, 5, 5), max = 1000 })
	rawset(W.input, "PreferredInput", Enum.PreferredInput.Gamepad)
	H.run(0.6)
	H.eq(W.contornos[#W.contornos], roca, "contorno")
	H.eq(W.picados(), 0, "sin apretar")
	local r2 = W.press("mando")
	H.run(1.5)
	H.truthy(W.picados() > 2 and W.ultimo().roca == roca, "R2 pica")
	-- Se desconecta el mando con R2 apretado y se sigue con el dedo.
	W.input.GamepadDisconnected:Fire()
	H.run(0.2)
	local antes = W.picados()
	H.run(1)
	H.eq(W.picados(), antes, "al desconectar")
	local dedo = W.sobre("dedo", V(0, 3, -8.6))
	H.run(1)
	H.truthy(W.picados() > antes, "con el dedo")
	W.release(dedo)
	W.release(r2)
	H.run(0.6)
	antes = W.picados()
	H.run(1)
	H.eq(W.picados(), antes, "al soltar todo")
end)

H.case("ventana, viaje y bajarse cortan, y no se reanuda hasta otra pulsación", function()
	for i, nombre in { "VentanaCentro", "Viajando", "bajar" } do
		local W = mundo()
		W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
		local dedo = W.sobre("raton", V(0, 3, -6.6))
		H.run(1)
		H.truthy(W.picados() > 1, nombre .. ": picaba")
		if i == 3 then W.mina.estado({ mounted = false }) else W.player:SetAttribute(nombre, if i == 2 then "Cueva" else true) end
		H.run(0.1)
		local antes = W.picados()
		H.run(1)
		H.eq(W.picados(), antes, nombre .. ": cortado")
		if i == 3 then W.mina.estado({ mounted = true, modo = "mina" }) else W.player:SetAttribute(nombre, nil) end
		H.run(1)
		H.eq(W.picados(), antes, nombre .. ": no se reanuda solo")
		W.release(dedo)
		W.sobre("raton", V(0, 3, -6.6))
		H.run(1)
		H.truthy(W.picados() > antes, nombre .. ": con otra pulsación sí")
	end
end)

H.case("se rompe el suelo: cae montado y sigue con las rocas de abajo, no con las de arriba", function()
	local W = mundo()
	local arriba = W.stone(V(3, 0, -12), { size = V(5, 5, 5), max = 1000 })
	W.press("mando")
	H.run(1)
	H.eq(W.ultimo().roca, arriba, "arriba")
	local abajo = W.stone(V(0, -12, -9), { size = V(5, 5, 5), max = 1000 })
	W.suelo:Destroy()
	arriba.CFrame = C(3, 40, -12) -- se queda lejos de su altura
	W.root.AssemblyLinearVelocity = V(0, -40, 0)
	for _ = 1, 18 do
		W.root.CFrame = W.root.CFrame + V(0, -12 / 18, 0)
		H.run(1 / 60)
	end
	W.root.AssemblyLinearVelocity = V(0, 0, 0)
	H.run(1.5)
	H.eq(W.ultimo().roca, abajo, "abajo")
end)

H.case("dos brocas: se turnan y las dos tocan", function()
	local W = mundo({ dos = true })
	W.stone(V(0, 0, -10), { size = V(8, 6, 6), max = 1000 })
	W.sobre("raton", V(0, 3, -6.8))
	H.run(1.5)
	local mejor = { R = -math.huge, L = -math.huge }
	for _ = 1, 60 do
		H.run(1 / 60)
		for _, k in { "R", "L" } do mejor[k] = math.max(mejor[k], -7 - punta(W.modelo, W.rig, k).Z) end
	end
	H.truthy(mejor.R > 0.1 and mejor.R < 0.7, "derecha " .. mejor.R)
	H.truthy(mejor.L > 0.1 and mejor.L < 0.7, "izquierda " .. mejor.L)
end)

H.case("dos mecas de otros jugadores a la vez: cada broca va a su Pica y vuelve sola", function()
	local W = mundo({ pie = true })
	local otros = {}
	for i, dato in { { 98, V(1, 3, -9) }, { 99, V(6, 4, -8) } } do
		local m, rig = esqueleto(W)
		m:SetAttribute("OwnerUserId", dato[1])
		m.Parent = W.workspace
		m:AddTag("Mecha")
		otros[i] = { m = m, rig = rig, punto = dato[2] }
	end
	W.service("RunService").RenderStepped:Connect(function()
		for _, o in otros do
			reposa(o.rig)
			W.mina.animar(o.m, o.rig, 1 / 60, CLOCK.now)
		end
	end)
	H.run(0.2)
	for _, o in otros do o.reposo = punta(o.m, o.rig) end
	for golpe = 1, 6 do
		for _, o in otros do
			o.m:SetAttribute("Pica", o.punto)
			o.m:SetAttribute("PicaN", golpe)
		end
		H.run(1 / RITMO)
	end
	for i, o in otros do o.m:SetAttribute("PicaN", 7) end
	H.run(1 / 60)
	for i, o in otros do H.truthy((punta(o.m, o.rig) - o.punto).Magnitude < 0.6, "toca su punto, meca " .. i) end
	H.run(1.5)
	for i, o in otros do H.truthy((punta(o.m, o.rig) - o.reposo).Magnitude < 0.05, "vuelve, meca " .. i) end
	H.eq(#W.pedidos, 0, "no se pide nada por los golpes de otros")
end)

H.case("cámara: zoom de 9 a 30 sin recorte de golpe, y al bajar todo como estaba", function()
	local W = mundo()
	H.eq(W.player.CameraMinZoomDistance, 9, "mínimo")
	H.run(0.6)
	H.near(W.player.CameraMaxZoomDistance, 30, 0.01, "máximo")
	-- Bajarse: el servidor deja al personaje 5 studs más abajo de golpe; la cámara baja poco a poco.
	W.mina.estado({ mounted = false })
	local antes = W.root.Position.Y + W.humanoid.CameraOffset.Y
	W.root.CFrame = W.root.CFrame + V(0, -5, 0)
	H.run(1 / 60)
	H.near(W.root.Position.Y + W.humanoid.CameraOffset.Y, antes, 0.8, "altura de la cámara al bajar")
	H.run(3)
	H.eq(W.player.CameraMinZoomDistance, 0.5, "mínimo de antes")
	H.eq(W.player.CameraMaxZoomDistance, 128, "máximo de antes")
	H.near(W.humanoid.CameraOffset.Y, 0, 1e-6, "sin desplazamiento")
end)

H.case("subir y guardar con el botón, la H y L3; dos seguidas cuentan como una", function()
	local W = mundo({ pie = true })
	H.eq(W.botones.MiMeca.frame.Visible, true, "a la vista a pie")
	H.eq(W.botones.MiMeca.texto, "MI MECA", "texto a pie")
	W.botones.MiMeca.pulsar()
	W.botones.MiMeca.pulsar()
	H.eq(W.llamadas(), 1, "botón")
	H.run(1)
	H.eq(W.mina.tecla({ KeyCode = Enum.KeyCode.H }), true, "la H es suya")
	H.eq(W.llamadas(), 2, "H")
	H.run(1)
	H.eq(W.mina.tecla({ KeyCode = Enum.KeyCode.ButtonL3 }), true, "L3 es suya")
	H.eq(W.llamadas(), 3, "L3")
	H.eq(W.mina.tecla({ KeyCode = Enum.KeyCode.G }), false, "las demás no")
	H.run(1)
	W.mina.estado({ mounted = true, modo = "mina" })
	H.eq(W.botones.MiMeca.texto, "GUARDAR", "texto montado")
	W.mina.tecla({ KeyCode = Enum.KeyCode.H })
	H.eq(W.llamadas(), 4, "H para guardar")
	H.run(1)
	W.player:SetAttribute("VentanaCentro", true)
	W.mina.tecla({ KeyCode = Enum.KeyCode.H })
	H.eq(W.llamadas(), 4, "con una ventana abierta, no")
	W.player:SetAttribute("VentanaCentro", nil)
	W.mina.estado({ mounted = false })
	W.player:SetAttribute("MecaEquipado", nil)
	W.mina.estado({ mounted = false })
	H.eq(W.botones.MiMeca.frame.Visible, false, "sin meca, sin botón")
	W.mina.tecla({ KeyCode = Enum.KeyCode.H })
	H.eq(W.llamadas(), 4, "sin meca, la H no hace nada")
end)

H.case("montado en un titán: este módulo no toca nada", function()
	local W = mundo({ pie = true })
	W.modelo:SetAttribute("Modo", nil)
	W.stone(V(0, 0, -9), { size = V(5, 5, 5), max = 1000 })
	W.player:SetAttribute("ConMecha", true)
	W.mina.estado({ mounted = true, modo = "titan" })
	W.sobre("raton", V(0, 3, -6.6))
	H.run(1)
	H.eq(#W.pedidos, 0, "peticiones")
	H.eq(W.mina.activo(), false, "activo")
	H.eq(W.mina.manda(), false, "la tecla sigue siendo de MechaController")
	H.eq(W.mina.tecla({ KeyCode = Enum.KeyCode.H }), false, "H")
	H.eq(W.player.CameraMinZoomDistance, 0.5, "cámara")
	H.eq(W.botones.MiMeca.frame.Visible, false, "botón")
	H.eq(W.botones.Picar.frame.Visible, false, "botón de picar")
end)

H.finish("Montado en el meca")
