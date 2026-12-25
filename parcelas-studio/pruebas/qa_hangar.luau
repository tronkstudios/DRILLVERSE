-- Pruebas del edificio del hangar. Necesitan el doble con geometría de verdad (piezas giradas, chapas talladas),
-- así que se lanzan con: node pruebas/qa_hangar.js [lugar.rbxl]
-- GENERAR(), REPETIR_GENERADOR() y COPIA_IGUAL los pone ese lanzador: el generador entero (tal cual y con REPETIR
-- encendido) y si su copia del módulo está al día.
if VISOR == nil then
	print("se salta: se ejecuta aparte con node pruebas/qa_hangar.js")
	return
end
local RS = game:GetService("ReplicatedStorage")
local Hangar = VISOR.require(VISOR.nodo("server/Services/HangarMecas"))
local V, C = Vector3.new, CFrame.new
local SITIO = Hangar.SITIO
local F = 0.4

local bien, mal = 0, 0
local function ok(que: string, cierto: any, detalle: any?)
	if cierto then
		bien += 1
		print("  bien  " .. que .. (if detalle ~= nil then " (" .. tostring(detalle) .. ")" else ""))
	else
		mal += 1
		print("  MAL   " .. que .. (if detalle ~= nil then " (" .. tostring(detalle) .. ")" else ""))
	end
end
local function partes(m)
	local lista = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(lista, d)
		end
	end
	return lista
end
-- Caja de una pieza en los ejes del edificio.
local function caja(p, sitio)
	local cf, s = sitio:ToObjectSpace(p.CFrame), p.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local medio = V(math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z, math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z, math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z)
	return cf.Position - medio, cf.Position + medio
end
local function con(m, etiqueta)
	local lista = {}
	for _, d in m:GetDescendants() do
		if d:HasTag(etiqueta) then
			table.insert(lista, d)
		end
	end
	return lista
end
local function cerca(a, b, margen)
	return (a - b).Magnitude <= (margen or 0.02)
end

print("CONSTRUIR")
local mapa = workspace:FindFirstChild("Map")
if not mapa then
	mapa = Instance.new("Folder")
	mapa.Name, mapa.Parent = "Map", workspace
end
local m = Hangar.construir(mapa, SITIO)
local todas = partes(m)
ok("450 piezas como mucho", #todas <= 450 and m:GetAttribute("Piezas") == #todas, #todas)
local luces, conSombra, sueltas, tocan, adornos = 0, 0, 0, 0, 0
local chocan = {}
for _, d in m:GetDescendants() do
	if d:IsA("Light") then
		luces += 1
		conSombra += if d.Shadows then 1 else 0
	end
end
for _, p in todas do
	sueltas += if p.Anchored then 0 else 1
	tocan += if p.CanTouch then 1 else 0
	if p.CanCollide then
		chocan[p.Parent.Name] = (chocan[p.Parent.Name] or 0) + 1
	elseif p.CanQuery then
		adornos += 1
	end
end
ok("8 luces como mucho y sin sombras", luces <= 8 and conSombra == 0, luces)
ok("todo anclado y sin CanTouch", sueltas == 0 and tocan == 0)
ok("los adornos no se consultan", adornos == 0)
local grupos = {}
for g in chocan do
	table.insert(grupos, g)
end
table.sort(grupos)
ok("solo chocan suelo, plataforma, pilares y muros", table.concat(grupos, " ") == "Muros Pilar Plataforma Suelo", table.concat(grupos, " "))
ok("carga de una vez", m.ModelStreamingMode == Enum.ModelStreamingMode.Atomic)
ok("lleva quién lo hizo", m:GetAttribute("Generador") == "mecas-2512" and m:GetAttribute("Version") == Hangar.VERSION)

print("ETIQUETAS")
local function una(etiqueta)
	local lista = con(m, etiqueta)
	ok(etiqueta .. ": una", #lista == 1, #lista)
	return lista[1]
end
local losa = una("MecaPlataforma")
local centro = losa:FindFirstChild("Centro")
local cl = SITIO:ToObjectSpace(centro.WorldCFrame)
ok("Centro en la cara de arriba, mirando al frente", cerca(cl.Position, V(0, 1, 0.5)) and cerca(cl.LookVector, V(0, 0, -1)) and cerca(cl.UpVector, V(0, 1, 0)), cl.Position)
ok("radio útil de 7", losa.Size.Y >= 14 and losa.Size.Z >= 14, losa.Size)
local consola = una("MecaCatalogo")
local aviso = consola:FindFirstChildWhichIsA("ProximityPrompt")
local llegada = consola:GetAttribute("Llegada")
ok("consola con su aviso", aviso and aviso.Name == "Consola" and consola.Name == "Consola" and aviso.ActionText == "Ver mecas" and aviso.HoldDuration == 0)
local ll = SITIO:PointToObjectSpace(llegada)
ok("Llegada: de pie sobre el suelo y a mano de la consola", math.abs(ll.Y - F - 3) < 0.05 and (llegada - consola.Position).Magnitude < aviso.MaxActivationDistance - 4, ll)
local tablon = una("MecaTablon")
local tl = SITIO:ToObjectSpace(tablon.CFrame)
ok("tablón de 12 x 6 mirando al frente", tablon.Size.X == 12 and tablon.Size.Y == 6 and cerca(tl.LookVector, V(0, 0, -1)), tablon.Size)
local pintar = una("MecaPintura"):FindFirstChildWhichIsA("ProximityPrompt")
ok("rincón de pintura con su aviso", pintar and pintar.ActionText == "Pintar")
local salida = una("MecaSalida")
local sl = SITIO:ToObjectSpace(salida.CFrame)
ok("salida invisible, en el suelo y mirando a la plaza", salida.Transparency == 1 and cerca(sl.LookVector, V(0, 0, -1)) and sl.Z < -22 and math.abs(sl.Y) < 0.5, sl.Position)
local punto = una("PuntoGuia")
ok("punto de la guía", punto:GetAttribute("Punto") == "hangar" and punto.Transparency == 1 and not punto.CanCollide and not punto.CanQuery and not punto.CanTouch)
ok("el punto de la guía cae donde Llegada", cerca(punto.Position * V(1, 0, 1), llegada * V(1, 0, 1), 0.1))
local vistos, telas = {}, con(m, "MecaEstandarte")
for _, t in telas do
	vistos[t:GetAttribute("Meca")] = true
end
ok("ocho estandartes, del 1 al 8", #telas == 8 and #vistos == 8)
local brazos = con(m, "MecaBrazo")
ok("dos brazos", #brazos == 2, #brazos)
for i, b in brazos do
	local hombro, codo = b:FindFirstChild("Hombro", true), b:FindFirstChild("Codo", true)
	local bases = hombro and codo and hombro:IsA("Motor6D") and codo:IsA("Motor6D") and hombro.Part0.Name == "Base" and hombro.Part1.Name == "Brazo" and codo.Part0 == hombro.Part1 and codo.Part1.Name == "Antebrazo"
	local unidas, junta = { [hombro.Part0] = true }, true
	while junta do -- todo tiene que colgar de Base: si no, al soltarlo se caería
		junta = false
		for _, w in b:GetDescendants() do
			if (w:IsA("Motor6D") or w:IsA("WeldConstraint")) and unidas[w.Part0] ~= unidas[w.Part1] then
				unidas[w.Part0], unidas[w.Part1], junta = true, true, true
			end
		end
	end
	local fuera = 0
	for _, p in partes(b) do
		fuera += if unidas[p] then 0 else 1
	end
	local encaja = cerca((hombro.Part0.CFrame * hombro.C0).Position, (hombro.Part1.CFrame * hombro.C1).Position) and cerca((codo.Part0.CFrame * codo.C0).Position, (codo.Part1.CFrame * codo.C1).Position)
	ok("brazo " .. i .. ": Hombro y Codo bien puestos y todo soldado", bases and encaja and fuera == 0, fuera .. " sueltas")
end

print("MEDIDAS")
local lo, hi = V(1, 1, 1) * math.huge, V(1, 1, 1) * -math.huge
local puerta, techo, enterradas = {}, {}, {}
local cajas = {}
for i, p in todas do
	local a, b = caja(p, SITIO)
	cajas[i] = { a, b }
	if p.Parent.Name ~= "Suelo" and p ~= salida then
		lo, hi = lo:Min(a), hi:Max(b)
	end
	-- La puerta: 16 de ancho por 16 de alto entre los pilares.
	if a.X < 8 and b.X > -8 and a.Z < -11.2 and b.Z > -18 and a.Y < F + 16 and b.Y > F + 0.5 then
		table.insert(puerta, p.Name)
	end
	-- Y de la puerta a la plataforma, 15 de ancho (el meca más ancho mide 14,5).
	if a.X < 7.5 and b.X > -7.5 and a.Z < -8.5 and b.Z > -18 and a.Y < F + 16 and b.Y > F + 0.5 then
		table.insert(puerta, p.Name)
	end
	-- Encima de la plataforma: un tubo de radio 7 hasta el cielo.
	if b.Y > 1.05 then
		local cf, menor = SITIO:ToObjectSpace(p.CFrame), math.huge
		for x = -1, 1, 0.125 do
			for y = -1, 1, 0.25 do
				for z = -1, 1, 0.125 do
					local q = cf * (p.Size / 2 * V(x, y, z))
					if q.Y > 1.05 then
						menor = math.min(menor, math.sqrt(q.X ^ 2 + (q.Z - 0.5) ^ 2))
					end
				end
			end
		end
		if menor < 7 then
			table.insert(techo, string.format("%s/%s a %.1f", p.Parent.Name, p.Name, menor))
		end
	end
	if a.Y < (if p.Parent.Name == "Suelo" then -1.2 else -0.5) then
		table.insert(enterradas, p.Name)
	end
end
print(string.format("  sin explanada: x %.1f a %.1f, y %.1f a %.1f, z %.1f a %.1f", lo.X, hi.X, lo.Y, hi.Y, lo.Z, hi.Z))
ok("la puerta deja 16 x 16 libres", #puerta == 0, table.concat(puerta, " "))
ok("nada encima de la plataforma", #techo == 0, table.concat(techo, " "))
ok("nada enterrado", #enterradas == 0, table.concat(enterradas, " "))
local sale = {}
for i, p in todas do
	if p.CanCollide and not p.Name:find("Explanada") and (cajas[i][1].X < -22.01 or cajas[i][2].X > 22.01 or cajas[i][1].Z < -18.01 or cajas[i][2].Z > 18.01) then
		table.insert(sale, p.Name)
	end
end
ok("lo que choca cabe en 44 x 36", #sale == 0, table.concat(sale, " "))
-- Nada flota: cada pieza toca a otra, y tirando del hilo se llega al suelo.
local tocadas, cola = { [1] = true }, { 1 }
while #cola > 0 do
	local i = table.remove(cola)
	for j = 1, #todas do
		if not tocadas[j] then
			local a, b = cajas[i], cajas[j]
			if a[1].X < b[2].X + 0.06 and b[1].X < a[2].X + 0.06 and a[1].Y < b[2].Y + 0.06 and b[1].Y < a[2].Y + 0.06 and a[1].Z < b[2].Z + 0.06 and b[1].Z < a[2].Z + 0.06 then
				tocadas[j] = true
				table.insert(cola, j)
			end
		end
	end
end
local flotan = {}
for j, p in todas do
	if not tocadas[j] and p.Transparency < 1 and p.Name ~= "Holograma" then
		table.insert(flotan, p.Parent.Name .. "/" .. p.Name)
	end
end
ok("nada flota", #flotan == 0, table.concat(flotan, " "))
-- Parpadeo de verdad: dos caras en el mismo plano, mirando igual, de distinto color o material y a la vista. (Settle
-- trata cada pieza como un bloque y cuenta también lo tapado y lo tallado: aquí se mira la forma real.)
local function tallada(p)
	return p.ClassName ~= "Part" and p.ClassName ~= "WedgePart"
end
local function dentro(p, punto)
	local q, s = p.CFrame:PointToObjectSpace(punto), p.Size / 2
	if tallada(p) then
		s *= 0.8 -- los chaflanes
	elseif p:IsA("WedgePart") then
		return math.abs(q.X) < s.X and math.abs(q.Z) < s.Z and q.Y > -s.Y and q.Y < q.Z / s.Z * s.Y
	elseif p.Shape == Enum.PartType.Cylinder then
		return math.abs(q.X) < s.X and q.Y ^ 2 + q.Z ^ 2 < s.Y ^ 2
	elseif p.Shape == Enum.PartType.Ball then
		return q.Magnitude < s.X
	end
	return math.abs(q.X) < s.X and math.abs(q.Y) < s.Y and math.abs(q.Z) < s.Z
end
local caras = {}
for _, p in todas do
	if p.Transparency < 1 and not tallada(p) and p.Shape ~= Enum.PartType.Ball then
		local cf, s = p.CFrame, p.Size / 2
		local redonda = p.Shape == Enum.PartType.Cylinder
		for eje, d in { { cf.RightVector, s.X, cf.UpVector, s.Y, cf.LookVector, s.Z }, { cf.UpVector, s.Y, cf.LookVector, s.Z, cf.RightVector, s.X }, { -cf.LookVector, s.Z, cf.RightVector, s.X, cf.UpVector, s.Y } } do
			for _, signo in { 1, -1 } do
				if not (redonda and eje > 1) and not (p:IsA("WedgePart") and ((eje == 2 and signo == 1) or (eje == 3 and signo == -1))) then
					table.insert(caras, { p = p, n = d[1] * signo, c = cf.Position + d[1] * signo * d[2], u = d[3], hu = d[4], v = d[5], hv = d[6] })
				end
			end
		end
	end
end
local parpadean, casos = 0, {}
for i, a in caras do
	for j = i + 1, #caras do
		local b = caras[j]
		if a.p ~= b.p and a.n:Dot(b.n) > 0.9999 and math.abs((a.c - b.c):Dot(a.n)) < 0.03 and (a.p.Color ~= b.p.Color or a.p.Material ~= b.p.Material) then
			local chica, otra = a, b
			if a.hu * a.hv > b.hu * b.hv then
				chica, otra = b, a
			end
			local visto = false
			for x = -0.9, 0.9, 0.3 do
				for y = -0.9, 0.9, 0.3 do
					local punto = chica.c + chica.u * chica.hu * x + chica.v * chica.hv * y
					if not visto and dentro(a.p, punto - a.n * 0.04) and dentro(b.p, punto - a.n * 0.04) then
						local tapado = false
						for _, q in todas do
							if q.Transparency < 0.05 and dentro(q, punto + a.n * 0.05) then
								tapado = true
								break
							end
						end
						visto = not tapado
					end
				end
			end
			if visto then
				parpadean += 1
				local donde = SITIO:PointToObjectSpace(chica.c)
				local caso = string.format("%s/%s con %s/%s en %.1f %.1f %.1f", a.p.Parent.Name, a.p.Name, b.p.Parent.Name, b.p.Name, donde.X, donde.Y, donde.Z)
				table.insert(casos, caso)
			end
		end
	end
end
ok("ninguna cara a la vista parpadea con otra", parpadean == 0, parpadean)
for _, caso in casos do
	print("        " .. caso)
end

print("REPETIR Y ASEGURAR")
local otro = Hangar.construir(nil, C(300, 0, 0))
ok("el segundo sale igual y no toca al primero", #partes(otro) == #todas and #partes(m) == #todas and otro ~= m)
local igual = true
for i, p in partes(otro) do
	local a, b = SITIO:ToObjectSpace(todas[i].CFrame), C(300, 0, 0):ToObjectSpace(p.CFrame)
	igual = igual and cerca(a.Position, b.Position, 0.01) and cerca(a.LookVector, b.LookVector, 0.001)
end
ok("mismas piezas en el mismo sitio, con otro giro", igual)
otro:Destroy()
ok("sin nieve si se pide", Hangar.construir(nil, C(), { nieve = false }):FindFirstChild("Nieve") == nil)
ok("asegurar no toca el de la misma versión", Hangar.asegurar() == m and #partes(m) == #todas)
m:SetAttribute("Version", Hangar.VERSION + 1)
ok("ni uno más nuevo", Hangar.asegurar() == m and m.Parent == mapa)
for _, vieja in { Hangar.VERSION - 1, false } do
	local viejo = Hangar.asegurar()
	viejo:SetAttribute("Version", if vieja then vieja else nil)
	local nuevo = Hangar.asegurar()
	local cuantos = 0
	for _, h in mapa:GetChildren() do
		cuantos += if h.Name == "HangarMecas" then 1 else 0
	end
	ok(if vieja then "cambia el de una versión anterior" else "y el que no dice versión", nuevo ~= viejo and viejo.Parent == nil and nuevo.Parent == mapa and cuantos == 1 and nuevo:GetAttribute("Version") == Hangar.VERSION)
end
mapa:FindFirstChild("HangarMecas").Parent = nil
local prestado = Instance.new("Model")
prestado.Name, prestado.Parent = "HangarMecas", mapa
ok("no toca uno que no es suyo", Hangar.asegurar() == prestado and prestado.Parent == mapa)
prestado.Parent = nil
local puesto = Hangar.asegurar()
ok("asegurar lo pone si falta", puesto ~= nil and puesto.Parent == mapa and puesto ~= m and cerca(puesto.WorldPivot.Position, SITIO.Position))
puesto.Parent = nil

print("GENERADOR")
ok("su copia del módulo está al día", COPIA_IGUAL)
local historia, marcha = VISOR.servicio("ChangeHistoryService"), VISOR.servicio("RunService")
local grabaciones, finales = 0, {}
rawset(historia, "TryBeginRecording", function()
	grabaciones += 1
	return "g" .. grabaciones
end)
rawset(historia, "FinishRecording", function(_, _, como)
	table.insert(finales, como)
end)
rawset(marcha, "IsRunning", function()
	return false
end)
local function cuantos()
	local k = 0
	for _, h in mapa:GetChildren() do
		k += if h.Name == "HangarMecas" then 1 else 0
	end
	return k
end
for _, nombre in { "PiezasMeca", "BrocasTalladas" } do
	RS:FindFirstChild(nombre):Destroy()
end
GENERAR()
ok("lo pone", cuantos() == 1 and grabaciones == 1 and finales[1] == Enum.FinishRecordingOperation.Commit)
ok("no deja las chapas talladas en el lugar", RS:FindFirstChild("PiezasMeca") == nil and RS:FindFirstChild("BrocasTalladas") == nil)
local primero = mapa:FindFirstChild("HangarMecas")
ok("sale con las chapas talladas", #partes(primero) == #todas, #partes(primero))
GENERAR()
ok("al repetir no toca el de la misma versión", cuantos() == 1 and mapa:FindFirstChild("HangarMecas") == primero and finales[#finales] == Enum.FinishRecordingOperation.Cancel)
primero:SetAttribute("Version", Hangar.VERSION - 1)
GENERAR()
local segundo = mapa:FindFirstChild("HangarMecas")
ok("cambia el de una versión anterior", cuantos() == 1 and segundo ~= primero and segundo:GetAttribute("Version") == Hangar.VERSION and finales[#finales] == Enum.FinishRecordingOperation.Commit)
REPETIR_GENERADOR()
ok("con REPETIR lo levanta otra vez", cuantos() == 1 and mapa:FindFirstChild("HangarMecas") ~= segundo)
mapa:FindFirstChild("HangarMecas").Parent = nil
local ajeno = Instance.new("Model")
ajeno.Name, ajeno.Parent = "HangarMecas", mapa
GENERAR()
ok("si hay otro que no es suyo, no lo toca", cuantos() == 1 and ajeno.Parent == mapa and finales[#finales] == Enum.FinishRecordingOperation.Cancel)

print(string.format("\n%d bien, %d mal", bien, mal))
if mal > 0 then
	error("qa_hangar: hay fallos", 0)
end
