-- usa: servidor cuevas
-- La cadena entera, sin inventar avisos: MinaNiveles (servidor) pone los atributos, MinaNivel (cliente) los convierte en
-- CapaEventos y los efectos los dibujan, sobre los suelos, zonas y caídas del lugar guardado (cuevas.json).
FX.pone("client/Controllers/SoundController", { audible = function() return true end, hasSample = function() return true end, play = function() end })
local Fields, Niveles, Capa, Zonas = FX.pide("shared/Config/Fields"), FX.pide("shared/Config/Niveles"), FX.pide("shared/CapaEventos"), FX.pide("shared/Zonas")
local Fx, Fondo, Cuevas, VFX = FX.pide("client/Controllers/Fx"), FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxCuevas"), FX.pide("client/Combat/VFX")
-- Lo que sale de las cascadas se apunta aparte: si no, no se distingue de las gotas y burbujas de la cueva.
local mojado, normal = {}, Fondo.emite
Fondo.emite = function(capa, donde, ...) local n = #FX.emitidas local r = normal(capa, donde, ...) if #FX.emitidas > n then table.insert(mojado, donde) end return r end
FX.pide("client/Controllers/FxAgua") Fondo.emite = normal
local Minas, MinaNivel = FX.pide("server/Services/MinaNiveles"), FX.pide("client/Controllers/MinaNivel")
local camara, humano = workspace.CurrentCamera, FX.crea("Humanoid", FX.jugador.Character)
local mapa = FX.crea("Folder", workspace) mapa.Name = "Map" local cuevas = FX.crea("Model", mapa) cuevas.Name = "Cuevas"

local function marco(d) local r = d.r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 } return CFrame.new(d.p[1], d.p[2], d.p[3], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]) end
local function pieza(d, padre) local p = FX.crea("Part") p.Name = d.n p.Size = Vector3.new(d.s[1], d.s[2], d.s[3]) p.CFrame = marco(d) p.Color = Color3.fromRGB(d.c[1], d.c[2], d.c[3]) p.Material = Enum.Material.SmoothPlastic p.Transparency = d.t or 0 p.CanCollide = true p.CanQuery = true for k, v in d.a or {} do p:SetAttribute(k, v) end p.Parent = padre return p end
local caidas, servicio = {}, { fields = {} }
for id = 1, #Fields do
	local c, parcela = CUEVAS[id], FX.crea("Model", mapa) parcela.Name = Fields[id].name parcela:SetAttribute("FieldId", id)
	local rocas = FX.crea("Folder", parcela) rocas.Name = "Rocks" servicio.fields[id] = parcela
	if c then
		local cueva = FX.crea("Model", cuevas) cueva.Name = "Cueva_" .. id for k, v in c.atributos do if type(v) == "number" then cueva:SetAttribute(k, v) end end
		for n, piezas in c.capas do local capa = FX.crea("Model", cueva) capa.Name = "Capa_" .. n capa:SetAttribute("Capa", n) local s = FX.crea("Model", capa) s.Name = "Suelo" for _, d in piezas do pieza(d, s) end end
		for _, z in c.zonas do pieza(z, cueva):AddTag("CuevaZona") end
		for _, z in c.caidas do local p = pieza(z, cueva) for _, at in z.puntas do local a = FX.crea("Attachment", p) a.CFrame = CFrame.new(at[1], at[2], at[3]) end p:AddTag("Cascada") table.insert(caidas, { id = id, p = p, tipo = z.a.Tipo, pozo = z.a.Pozo }) end
		rocas:SetAttribute("Sitios", c.sitios)
	else for i = 1, 20 do local r = FX.crea("Part", rocas) r:SetAttribute("SpawnPos", Fields[id].center + Vector3.new((i - 1) % 5 * 16 - 32, 0, math.floor((i - 1) / 5) * 16 - 24)) end end
end
function servicio.fieldAt(p) return Zonas.at(p) end
function servicio.arrivalSpots() return {} end
function servicio.spawnRock(field, sitio, carpeta)
	local r = FX.crea("Part") r.Name = "Rock" r.Size = Vector3.new(4, 4, 4) r.CFrame = CFrame.new(sitio + Vector3.new(0, 2, 0)) r.Color = field.rocks[1].stone
	for k, v in { FieldId = field.id, SpawnPos = sitio, HP = 10, MaxHP = 10, RockId = field.rocks[1].id } do r:SetAttribute(k, v) end
	return r, function() r.Parent = carpeta r:AddTag("Rock") end
end

local avisos, sacude = {}, 0
for _, n in { "capa_agotada", "suelo_roto", "capa_llegada", "capa_lista", "capa_fondo", "capa_reinicio" } do Capa.conectar(n, function(i) table.insert(avisos, { n = n, t = FX.ahora(), i = i }) end) end
local vista = VFX.shake VFX.shake = function(...) sacude += 1 return vista(...) end
local function alto(id, n) local c = CUEVAS[id] return if c then c.atributos.Suelo1 - 12 * (n - 1) else Fields[id].center.Y end
local function ponte(id, n, dx, dz) local c = Fields[id].center local p = Vector3.new(c.X + (dx or 6), alto(id, n) + 3, c.Z + (dz or 6)) FX.raiz.CFrame = CFrame.new(p) FX.suelo(alto(id, n)) humano.FloorMaterial = Enum.Material.Slate camara.CFrame = CFrame.lookAt(p + Vector3.new(14, 12, 22), p) end
local function fila(id) local o = {} for _, r in servicio.fields[id].Rocks:GetChildren() do if r:GetAttribute("Fila") and r:HasTag("Rock") then table.insert(o, r) end end return o end
local function pica(id) for _, r in fila(id) do r:RemoveTag("Rock") Minas.broken(r) end end
-- Las grietas del suelo a esa altura (los arcos de la cascada de chispas también son haces, pero van muy por encima).
local function haces(y) local o = {} for _, a in workspace.Terrain:GetChildren() do if a.Name == "FxA" then local h = a:FindFirstChildOfClass("Beam") if h and h.Enabled and math.abs(a.WorldPosition.Y - y) < 4 then table.insert(o, a.WorldPosition) end end end return o end
local function losas() local v = {} for _, p in workspace:GetDescendants() do if p.Name == "Losa" and p.Parent.Name == "MineFx" and p.Transparency < 1 then table.insert(v, p) end end return v end
local function desde(n, capa) local o = {} for i = n + 1, #FX.emitidas do if FX.emitidas[i].capa == capa then table.insert(o, FX.emitidas[i].cf.Position) end end return o end
-- Solo los de esa mina: las que se quedan solas tres minutos vuelven arriba y también avisan.
local function dichos(n, id) local o = {} for i = n + 1, #avisos do if not id or avisos[i].i.parcela == id then table.insert(o, avisos[i].n) end end return table.concat(o, " ") end

ponte(1, 1) Minas.start(servicio) MinaNivel.start() Fx.start() FX.avanza(10)
ok("estoy en la primera mina", MinaNivel.actual() == 1, MinaNivel.actual()) ok("el servidor ha puesto la fila", #fila(1) == Niveles.de(1).rocas, #fila(1))
ok("al entrar no se celebra ninguna capa", #avisos == 0, dichos(0))

seccion("las once cuevas, capa a capa")
local ocultas, flotan, sobran, sinPisar, sinBrotes, orden = {}, {}, {}, {}, {}, {}
for id = 1, #Fields do
	if not CUEVAS[id] then continue end
	ponte(id, 1) FX.avanza(1)
	for n = 1, Niveles.MAX - 1 do
		local a, e, y = #avisos, #FX.emitidas, alto(id, n) local tinta = CUEVAS[id].capas[n][1].c
		pica(id) FX.avanza(0.5)
		local h, tapadas = haces(y), 0 for _, p in h do if p.Y < y then tapadas += 1 end end if #h < 6 or tapadas > 0 then table.insert(ocultas, `{id}.{n}: {#h} haces, {tapadas} bajo el suelo`) end
		FX.avanza(0.45) local v, mal, encima = losas(), 0, 0
		for _, p in v do
			if p.Position.Y > y or p.Position.Y < y - 6 then mal += 1 end
			local pisa = false for _, d in CUEVAS[id].capas[n] do if d.s[1] > 6 and d.s[3] > 6 and math.abs(p.Position.X - d.p[1]) <= d.s[1] / 2 + 0.6 and math.abs(p.Position.Z - d.p[3]) <= d.s[3] / 2 + 0.6 then pisa = true end end
			if not pisa then encima += 1 end
		end
		if #v < 9 or mal > 0 then table.insert(flotan, `{id}.{n}: {#v} losas, {mal} fuera de sitio`) end if encima > 0 then table.insert(sobran, `{id}.{n}: {encima}`) end
		ponte(id, n + 1) local cae = #FX.emitidas FX.avanza(0.2) local pisada = false for _, p in desde(cae, "onda_polvo") do if math.abs(p.Y - alto(id, n + 1)) < 1 then pisada = true end end if not pisada then table.insert(sinPisar, `{id}.{n + 1}`) end
		local b = #FX.emitidas FX.avanza(2) local brotes = 0 for _, p in desde(b, "polvo") do if math.abs(p.Y - alto(id, n + 1)) < 1.5 then brotes += 1 end end if brotes < 5 then table.insert(sinBrotes, `{id}.{n + 1}: {brotes}`) end
		if dichos(a, id) ~= "capa_agotada suelo_roto capa_llegada capa_lista" then table.insert(orden, `{id}.{n}: {dichos(a, id)}`) end
	end
	local a, e = #avisos, #FX.emitidas pica(id) FX.avanza(0.3) local sello = #desde(e, "sello") local rotas = #losas() + #haces(alto(id, 6)) FX.avanza(2.4) local brotes = 0 for _, p in desde(e, "polvo") do if math.abs(p.Y - alto(id, 6)) < 1.5 then brotes += 1 end end
	if dichos(a, id) ~= "capa_fondo capa_lista" or sello ~= 1 or rotas > 0 then table.insert(orden, `{id} fondo: {dichos(a, id)}, sello {sello}, roto {rotas}`) end if brotes < 5 then table.insert(sinBrotes, `{id} fondo: {brotes}`) end
end
local function todo(que, lista) ok(que, #lista == 0, table.concat(lista, "; "):sub(1, 260)) end
todo("los avisos llegan enteros y en orden, y el fondo no se rompe", orden) todo("la grieta se ve por encima del suelo", ocultas) todo("las losas salen del suelo que se rompe", flotan) todo("ninguna losa cae de la esquina que se queda en pie", sobran)
todo("al caer, polvo donde pisas", sinPisar) todo("la fila nueva brota, también la del fondo", sinBrotes)
FX.avanza(3) ok("no queda nada puesto", #losas() == 0 and Fondo.gasto().hacesPuestos == 0 and Fondo.gasto().pasos == 0) ok("una sacudida al ceder y otra al aterrizar", sacude == 11 * 5 * 2, sacude)

seccion("la zona sin cueva y la mina de otro")
local isla = 10 ponte(isla, 1) FX.avanza(1) local a, e = #avisos, #FX.emitidas pica(isla) FX.avanza(3) local brotes = #desde(e, "polvo") ok("en las islas no se rompe nada y la fila brota", dichos(a, isla) == "capa_fondo capa_lista" and brotes >= 5, `{dichos(a, isla)} {brotes}`)
ponte(1, 6) FX.avanza(1) e, sacude = #FX.emitidas, 0 local otra = 4 for _, r in fila(otra) do r:RemoveTag("Rock") Minas.broken(r) end FX.avanza(3) ok("si se rompe otra mina, ni tiemblo ni la veo", sacude == 0 and #losas() == 0, sacude)

seccion("rocas que llegan después del aviso")
e = #FX.emitidas local sitio = camara.CFrame.Position + Vector3.new(4, -8, 4) Capa.lanzar("capa_lista", { parcela = 1, nivel = 9, destino = 9, centro = sitio, dentro = true })
FX.avanza(0.4) local tarde = servicio.spawnRock({ id = 1, rocks = Fields[1].rocks }, sitio, workspace) tarde:SetAttribute("Fila", 9) tarde.Parent = workspace tarde:AddTag("Rock") FX.avanza(0.5)
local suyo = 0 for _, p in desde(e, "polvo") do if (p - sitio).Magnitude < 1 then suyo += 1 end end ok("brotan igual, y una sola vez", suyo == 1, suyo) tarde:Destroy()

seccion("con las opciones de comodidad")
for _, modo in { "ReducedMotion", "ReducedFlashes" } do
	ponte(2, 1) FX.jugador:SetAttribute(modo, true) FX.avanza(1) local n = servicio.fields[2]:GetAttribute("Nivel") ponte(2, n) FX.avanza(1) e, sacude = #FX.emitidas, 0 pica(2) FX.avanza(1) local quietas = #losas() FX.avanza(3)
	ok(modo .. ": se entiende igual", #FX.emitidas - e >= 6, #FX.emitidas - e) if modo == "ReducedMotion" then ok("sin losas ni sacudida", quietas == 0 and sacude == 0, `{quietas} {sacude}`) end FX.jugador:SetAttribute(modo, nil)
end

seccion("las caídas del mapa")
local secas, atras = {}, {} for _, c in caidas do c.p:RemoveTag("Cascada") end -- de una en una, para saber de quién es cada gota
for _, c in caidas do
	c.p:AddTag("Cascada")
	local y = c.p:GetAttribute("Suelo") local s = if c.p.Attachment.CFrame.Position.X > 0 then 1 else -1 local pie = Vector3.new(c.p.Position.X, y, c.p.Position.Z)
	camara.CFrame = CFrame.lookAt(pie + Vector3.new(s * 30, 8, 5), pie + Vector3.new(0, 4, 0)) FX.avanza(0.8) local n = #mojado FX.avanza(4)
	local suyas, mal = #mojado - n, 0 for i = n + 1, #mojado do local d = mojado[i] - pie if d.X * s < 0 or d.Y < 0 or d.Y > c.p:GetAttribute("Alto") + 1 or math.abs(d.Z) > c.p:GetAttribute("Ancho") then mal += 1 end end
	if suyas < 3 then table.insert(secas, `{c.id} {c.tipo}{if c.pozo then " del pozo" else ""}: {suyas}`) end if mal > 0 then table.insert(atras, `{c.id} {c.tipo}: {mal}`) end c.p:RemoveTag("Cascada")
end
ok("hay veinticuatro", #caidas == 24, #caidas) todo("todas mojan", secas) todo("por delante y sin hundirse", atras)

seccion("el aire de cada cueva")
local perdidas = {} for id, c in CUEVAS do for n = 1, 6 do local p = Fields[id].center camara.CFrame = CFrame.lookAt(Vector3.new(p.X, alto(id, n) + 8, p.Z), Vector3.new(p.X + 20, alto(id, n) + 6, p.Z)) FX.avanza(1) local par, gal = Cuevas.estado() local debe = math.ceil(n / 2) if par ~= id or gal ~= debe then table.insert(perdidas, `{id}.{n}: {par} {gal}`) end end end
todo("cada capa, su cueva y su hondura", perdidas)
camara.CFrame = CFrame.new(Fields[1].center + Vector3.new(140, 12, 0)) FX.avanza(1) ok("en el camino, aire libre", Cuevas.estado() == 0, Cuevas.estado())
