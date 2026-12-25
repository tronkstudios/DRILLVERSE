------------------------------------------------------------------ Lo que faltaba para ver efectos sin Studio
-- Va detrás de roblox3d.luau (mismo archivo al ejecutar). Reloj propio, hilos que esperan, bucle por fotograma,
-- partículas soltadas (EMITIDAS), piezas movidas, rayos contra un suelo y unas rocas, etiquetas y atributos que avisan.
local reloj = 0
local cola = {}
local EMITIDAS, AVISOS = {}, {}
local SUELO = 0

local function sigue(co, ...)
	local bien, espera = coroutine.resume(co, ...)
	if not bien then
		table.insert(AVISOS, tostring(espera) .. "\n" .. debug.traceback(co))
	elseif coroutine.status(co) ~= "dead" then
		table.insert(cola, { cuando = reloj + math.max(tonumber(espera) or 0, 1 / 60), co = co, datos = {} })
	end
end
env.task = {
	wait = function(t) if coroutine.isyieldable() then coroutine.yield(t or 0) end return t or 0 end,
	spawn = function(f, ...) local co = realType(f) == "thread" and f or coroutine.create(f) sigue(co, ...) return co end,
	defer = function(f, ...) table.insert(cola, { cuando = reloj, co = coroutine.create(f), datos = { ... } }) end,
	delay = function(t, f, ...) local co = coroutine.create(f) table.insert(cola, { cuando = reloj + t, co = co, datos = { ... } }) return co end,
	cancel = function(co) for i = #cola, 1, -1 do if cola[i].co == co then table.remove(cola, i) end end end,
}
env.os = setmetatable({ clock = function() return reloj end }, { __index = os })
env.debug = { profilebegin = function() end, profileend = function() end, traceback = debug.traceback, info = debug.info }
env.warn = function(...) local t = {} for _, v in { ... } do table.insert(t, tostring(v)) end table.insert(AVISOS, table.concat(t, " ")) end
for _, n in { "NumberRange", "NumberSequence", "ColorSequence" } do
	local viejo = env[n].new
	env[n] = { new = function(...) for _, v in { ... } do assert(v == v and v ~= nil, n .. " con un valor raro") end return viejo(...) end }
end

local antes = mt.__newindex
mt.__newindex = function(self, k, v)
	if k == "WorldCFrame" or k == "WorldPosition" then
		local base = self.Parent and self.Parent.CFrame or CFrame.identity
		local cf = if k == "WorldCFrame" then v else CFrame.new(v)
		assert(cf.X == cf.X and cf.a == cf.a and cf.e == cf.e, "marco sin sentido (NaN)")
		self._p.CFrame = base:Inverse() * cf
		return
	end
	if k == "CFrame" then assert(v.X == v.X and v.a == v.a, "CFrame sin sentido (NaN)") end
	if k == "Size" and v.__kind == "Vector3" then assert(v.X == v.X and v.X >= 0 and v.Y >= 0 and v.Z >= 0, "tamaño sin sentido") end
	antes(self, k, v)
	local s = rawget(self, "_sig")["#" .. k]
	if s then s:Fire() end
end
function I:SetAttribute(k, v) self._attr[k] = v local s = self._sig["@" .. k] if s then s:Fire() end end
local quitados = {}
rawset(CS, "GetInstanceRemovedSignal", function(_, t) quitados[t] = quitados[t] or signal() return quitados[t] end)
function I:AddTag(t) if self._tags[t] then return end self._tags[t] = true tags[t] = tags[t] or {} tags[t][self] = true if added[t] then added[t]:Fire(self) end end
function I:RemoveTag(t) if self._tags[t] then self._tags[t] = nil tags[t][self] = nil if quitados[t] then quitados[t]:Fire(self) end end end
function I:Destroy() for t in table.clone(self._tags) do self:RemoveTag(t) end self.Parent = nil for _, c in table.clone(self._children) do c:Destroy() end end
function I:Emit(n)
	assert(realType(n) == "number" and n >= 1 and n == math.floor(n), "Emit con " .. tostring(n))
	local marco = if self.Parent.ClassName == "Attachment" then self.Parent.WorldCFrame else self.Parent.CFrame
	table.insert(EMITIDAS, { t = reloj, capa = self.Name, n = n, cf = marco, e = self, color = self._p.Color, ritmo = self._p.Speed, abre = self._p.SpreadAngle, talla = self._p.Size })
end
local terreno = make("Terrain") terreno.Name = "Terrain" terreno._p.CFrame = CFrame.identity terreno.Parent = workspace
rawset(workspace, "BulkMoveTo", function(_, piezas, sitios) assert(#piezas == #sitios, "BulkMoveTo con listas distintas") for i, p in piezas do p.CFrame = sitios[i] end end)
-- El suelo de las pruebas: una pieza sin sitio que solo dice de qué es.
local PISO = make("Part") PISO.Name = "Piso" PISO.Color = Color3.fromRGB(150, 130, 100)
rawset(workspace, "Raycast", function(_, desde, dir, filtro)
	local mejor, donde, normal, pieza = 1, nil, nil, nil
	local incluye = filtro and filtro.FilterType == Enum.RaycastFilterType.Include
	if incluye then
		for _, roca in filtro.FilterDescendantsInstances do
			local r = math.min(roca.Size.X, roca.Size.Y, roca.Size.Z) / 2
			local o = desde - roca.Position
			local a, b, c = dir:Dot(dir), 2 * o:Dot(dir), o:Dot(o) - r * r
			local d = b * b - 4 * a * c
			if d >= 0 then
				local s = (-b - math.sqrt(d)) / (2 * a)
				if s >= 0 and s <= mejor then mejor, donde, pieza = s, desde + dir * s, roca normal = (donde - roca.Position).Unit end
			end
		end
	elseif dir.Y < 0 and desde.Y >= SUELO then
		local s = (SUELO - desde.Y) / dir.Y
		if s <= 1 then donde, normal, pieza = desde + dir * s, V(0, 1, 0), PISO end
	end
	return donde and { Position = donde, Normal = normal, Instance = pieza, Material = pieza.Material } or nil
end)
rawset(workspace, "GetPartBoundsInRadius", function(self, donde, radio)
	local o = {}
	for _, p in self:GetDescendants() do if isPart(p) and (p.Position - donde).Magnitude <= radio + p.Size.Magnitude / 2 then table.insert(o, p) end end
	return o
end)
local jugador = make("Player") jugador.Name = "Yo" jugador._p.UserId = 7 jugador.Parent = service("Players")
rawset(service("Players"), "LocalPlayer", jugador)
local JUGADORES = { jugador }
rawset(service("Players"), "GetPlayers", function() return table.clone(JUGADORES) end)
local cuerpo = make("Model") cuerpo.Name = "Yo" cuerpo.Parent = workspace
local raiz = make("Part") raiz.Name = "HumanoidRootPart" raiz.Size = V(2, 2, 1) raiz.CFrame = CFrame.new(0, 3, 9) raiz.Parent = cuerpo
jugador._p.Character = cuerpo
make("PlayerGui").Parent = jugador
workspace.CurrentCamera.Parent = workspace

local function fotograma(dt)
	reloj += dt
	local tocan = {}
	for i = #cola, 1, -1 do if cola[i].cuando <= reloj then table.insert(tocan, 1, table.remove(cola, i)) end end
	table.sort(tocan, function(a, b) return a.cuando < b.cuando end)
	for _, t in tocan do sigue(t.co, table.unpack(t.datos)) end
	service("RunService").Heartbeat:Fire(dt)
	service("RunService").RenderStepped:Fire(dt)
end
local function avanza(segundos, cadaUno, fps)
	local dt = 1 / (fps or 60)
	for i = 1, math.floor(segundos / dt + 0.5) do fotograma(dt) if cadaUno then cadaUno(i * dt, dt) end end
end
local function pone(ruta, valor) modules[ruta] = { value = valor } end
local FX = {
	avanza = avanza, emitidas = EMITIDAS, avisos = AVISOS, pone = pone, jugador = jugador, raiz = raiz, crea = function(c, padre) return Instance.new(c, padre) end,
	ahora = function() return reloj end, instancias = function() return count end, suelo = function(y) SUELO = y end, servicio = service,
	piso = function(material, color) PISO.Material = material PISO.Color = color or PISO.Color end,
	-- Otro jugador con su cuerpo.
	entra = function(nombre, donde)
		local otro = make("Player") otro.Name = nombre
		local suyo = make("Model") suyo.Name = nombre suyo.Parent = workspace
		local r = make("Part") r.Name = "HumanoidRootPart" r.Size = V(2, 2, 1) r.CFrame = CFrame.new(donde) r.Parent = suyo
		otro._p.Character = suyo table.insert(JUGADORES, otro)
		return otro, r
	end,
	pide = function(ruta) return require(node(ruta)) end, existe = function(ruta) return SOURCES[ruta] ~= nil end,
}
env.FX = FX
-- Un remoto del servidor: devuelve la función que lo dispara. Lo que se manda sin nadie escuchando se pierde aquí (en
-- Roblox se guarda y se lo lleva el primero que se conecta).
function FX.remoto(nombre)
	local caja = service("ReplicatedStorage"):FindFirstChild("Remotes")
	if not caja then caja = make("Folder") caja.Name = "Remotes" caja.Parent = service("ReplicatedStorage") end
	local r = caja:FindFirstChild(nombre)
	if not r then r = make("RemoteEvent") r.Name = nombre rawset(r, "OnClientEvent", signal()) r.Parent = caja end
	return function(...) r.OnClientEvent:Fire(...) end
end
FX.remoto("Sold") -- el servidor lo crea siempre
-- Una roca del juego, con los atributos que leen los efectos.
function FX.roca(donde, lado, datos)
	local r = Instance.new("Part") r.Name = "Rock" r.Size = V(lado, lado, lado) r.CFrame = CFrame.new(donde) r.Color = datos and datos.piedra or Color3.fromRGB(150, 152, 162) r.Parent = workspace
	for k, v in datos and datos.atributos or {} do r:SetAttribute(k, v) end
	r:AddTag("Rock")
	return r
end
do -- Random:NextUnitVector no estaba en el doble
	local viejo = env.Random.new
	env.Random = { new = function(semilla)
		local r = viejo(semilla)
		function r:NextUnitVector() local z, a = r:NextNumber(-1, 1), r:NextNumber(0, 6.2831853) local k = math.sqrt(1 - z * z) return V(k * math.cos(a), k * math.sin(a), z) end
		return r
	end }
end
do -- los moldes de Talla, con su forma real
	local caja = make("Folder") caja.Name = "TallasDrillverse"
	for _, m in MOLDES do
		local p = make("UnionOperation") p.Name = m[1] p.Size = V(m[2][1], m[2][2], m[2][3]) p.CFrame = CFrame.new(0, 0, 0)
		local nums = string.split(m[3], " ") local tri = {}
		for i = 1, #nums, 9 do
			local n = {} for k = 0, 8 do n[k + 1] = tonumber(nums[i + k]) end
			table.insert(tri, { V(n[1], n[2], n[3]), V(n[4], n[5], n[6]), V(n[7], n[8], n[9]) })
		end
		rawset(p, "_malla", tri) rawset(p, "_idMalla", "m" .. m[1])
		p.Parent = caja
	end
	caja.Parent = service("ReplicatedStorage")
	local leer = mt.__index
	mt.__index = function(self, k)
		if k == "ExtentsCFrame" then return self.CFrame end
		if type(leer) == "function" then return leer(self, k) end
		return leer[k]
	end
end
do -- TweenInfo recuerda cuánto dura
	local viejo = env.TweenInfo.new
	env.TweenInfo = { new = function(t, ...) local i = viejo(t, ...) rawset(i, "Time", t or 1) return i end }
end
do -- Animaciones con su duración: el valor final se pone al empezar, pero Completed espera lo que dura.
	rawset(service("TweenService"), "Create", function(_, x, info, goal)
		local t = make("Tween") count -= 1 local fin, dura = signal(), info and info.Time or 0
		rawset(fin, "Wait", function() if coroutine.isyieldable() then coroutine.yield(dura) end end)
		rawset(t, "Completed", fin)
		rawset(t, "Play", function() for k, v in goal do x[k] = v end env.task.delay(dura, function() fin:Fire() end) end)
		return t
	end)
end
