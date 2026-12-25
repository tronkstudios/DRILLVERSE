-- Lo que haces tú en la práctica: golpes, carga, guardia, esquiva y habilidad. Todo en tu cliente y en el acto;
-- las cuentas son de Shared/PracticaReglas y lo que se ve y se oye, de PracticaEfectos (por PracticaEventos).
--   Jugador.nuevo(sala, rival) -> tu
--   tu:pulsa(que, raton)  tu:suelta(que)      que = "golpe" | "guardia" | "esquiva" | "habilidad"
--   tu:paso(dt, ahora)                        una vez por fotograma, antes que el rival
--   tu:recibe(ataque, zona, desde) -> "parada"?   lo llama el rival cuando su golpe llega
--   tu:libre(ahora)   tu:suelta_todo()   tu:quita()
-- Reglas de manejo: esquivar corta cualquier cosa; un botón pulsado un poco antes de tiempo no se pierde; la
-- guardia vuelve sola mientras sigas pulsando; y un golpe nunca te da la vuelta si te estás alejando.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Practica = require(Shared.Config.Practica)
local Eventos = require(Shared.PracticaEventos)
local Reglas = require(Shared.PracticaReglas)
local Abilities = require(script.Parent.Abilities)
local AvisoAtaque = require(script.Parent.AvisoAtaque)
local Efectos = require(script.Parent.PracticaEfectos)
local Moves = require(script.Parent.Moves)

local player = Players.LocalPlayer
local Jugador = {}
Jugador.__index = Jugador

local V = Vector3.new
local NUNCA = -math.huge
local G, C, D, E = Practica.GOLPE, Practica.CARGA, Practica.GUARDIA, Practica.ESQUIVA

function Jugador.nuevo(sala, rival)
	return setmetatable({
		sala = sala, rival = rival, root = sala.root, humanoid = sala.humanoid, personaje = sala.personaje, andar = sala.antes.andar,
		-- lo que mira Reglas.juzga
		guardia = false, guardiaDesde = NUNCA, paradaLista = true, esquivaHasta = NUNCA, graciaHasta = NUNCA,
		quiereGuardia = false, bajada = NUNCA, pulsado = nil, cola = nil, contactos = {},
		golpe = 0, ultimo = NUNCA, listo = 0, compromiso = 0, aturdido = 0, esquivando = 0,
		esquivaLista = 0, habilidadLista = 0, contraHasta = NUNCA, carga = nil, llena = false,
		id = "Quake", impulso = nil, encara = nil, racha = 0, consejo = nil, consejoHasta = 0,
	}, Jugador)
end

------------------------------------------------------------------ DÓNDE ESTÁS Y HACIA DÓNDE PEGAS
function Jugador:sitio(): Vector3
	return Reglas.plano(self.root.Position - self.sala.centro)
end
function Jugador:mira(): Vector3
	return Reglas.unidad(self.root.CFrame.LookVector, V(0, 0, -1))
end
function Jugador:mundo(pos: Vector3, alto: number?): Vector3
	return self.sala.centro + pos + V(0, alto or 0, 0)
end

-- El punto del suelo que señala el ratón, si el clic ha sido en la sala.
function Jugador:puntero(from: Vector3): Vector3?
	if not self.raton or UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
		return nil
	end
	-- GetMouseLocation cuenta desde la esquina de la ventana: le corresponde ViewportPointToRay.
	local at = UserInputService:GetMouseLocation()
	local ray = workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y)
	if ray.Direction.Y > -0.03 then
		return nil
	end
	local t = (self.sala.centro.Y - ray.Origin.Y) / ray.Direction.Y
	return Reglas.plano(ray.Origin + ray.Direction * t - self.sala.centro) - from
end

function Jugador:apunta(): (Vector3, any, number)
	local from = self:sitio()
	local dir, claro = Reglas.intencion(self:puntero(from), self.humanoid.MoveDirection, workspace.CurrentCamera.CFrame.LookVector, self:mira())
	local todos = self.rival:objetivos()
	local i, gap = Reglas.elige(from, dir, claro, todos, self.anterior)
	local target = i and todos[i]
	if target then
		self.anterior = target.id
		dir = Reglas.unidad(target.pos - from, dir)
	end
	return dir, target, gap
end

function Jugador:encarate(look: Vector3, now: number, seconds: number)
	local angulo = Reglas.angulo(self:mira(), look)
	self.encara = { look = look, hasta = now + seconds, grados = math.max(angulo / Practica.PUNTERIA.giro, 240) }
end
function Jugador:mirar(look: Vector3)
	local at = self.root.Position
	self.root.CFrame = CFrame.lookAt(at, at + look)
end
-- Avanza `studs` en `seconds`. tope = se para al quedar a tiro del rival.
function Jugador:lanza(dir: Vector3, studs: number, seconds: number, now: number, tope: boolean?)
	studs = math.min(studs, Reglas.hasta(self:sitio(), dir, Practica.SALA.limite - 1))
	self.impulso = if studs > 0.05 then { v = dir * (studs / seconds), hasta = now + seconds, tope = tope } else nil
end

------------------------------------------------------------------ BOTONES
function Jugador:puede(que: string, now: number): boolean
	if now < self.aturdido or now < self.esquivando then
		return false
	elseif que == "esquiva" then
		return now >= self.esquivaLista
	elseif que == "habilidad" then
		return now >= self.habilidadLista and now >= self.compromiso and not self.carga
	end
	return now >= self.listo and not self.carga
end

function Jugador:intenta(que: string, now: number)
	if self:puede(que, now) then
		self.cola = nil
		if que == "golpe" then
			self:pega(now)
		elseif que == "esquiva" then
			self:esquiva(now)
		else
			self:especial(now)
		end
	else
		self.cola = { que = que, hasta = now + G.cola }
	end
end

function Jugador:pulsa(que: string, raton: boolean?)
	local now = os.clock()
	if que == "guardia" then
		self.quiereGuardia = true
		self:alza(now)
		return
	elseif que == "golpe" then
		self.pulsado, self.raton = now, raton == true
	end
	self:intenta(que, now)
end

function Jugador:suelta(que: string)
	local now = os.clock()
	if que == "golpe" then
		self.pulsado = nil
		if self.carga then
			self:perfora(now)
		end
	elseif que == "guardia" then
		self.quiereGuardia = false
		self:baja(now)
	end
end

-- Al abrir una ventana, perder el foco o irte: nada se queda pulsado ni sale después.
function Jugador:suelta_todo()
	self.pulsado, self.cola, self.quiereGuardia = nil, nil, false
	self:cancelaCarga()
	self:baja(os.clock())
end

------------------------------------------------------------------ GOLPES
function Jugador:al(en: number, fn: (number) -> ())
	table.insert(self.contactos, { en = en, fn = fn })
end

function Jugador:pega(now: number)
	if self.guardia then
		self:barrido(now)
		return
	end
	local contra = now <= self.contraHasta
	local step = if contra then 3 else Reglas.paso(self.golpe, now - self.ultimo)
	local look, _, gap = self:apunta()
	local contacto = G.contacto[step]
	self.golpe, self.ultimo = if contra then 0 else step, now
	self.listo, self.compromiso = now + G.espera[step], now + contacto
	if contra then
		self.contraHasta = NUNCA
	end
	self:encarate(look, now, contacto + 0.06)
	self:lanza(look, Reglas.avance(step, gap), contacto, now, true)
	Efectos.tajo(self.personaje, step, contra)
	self:al(self.compromiso, function(t)
		local from, dado = self:sitio(), false
		for _, target in self.rival:objetivos() do
			if Reglas.toca(from, look, target) then
				dado = true
				if contra then
					self:da(target, Practica.CONTRA.fuerza, Practica.CONTRA.aturde, 6, look, t, { paso = 3, contra = true })
				else
					self:da(target, G.fuerza[step], if step == 3 then Practica.RIVAL.aturdeFuerte else 0, G.empuje[step], look, t, { paso = step, contra = false })
				end
			end
		end
		if not dado then
			Eventos.emite("fallo", { paso = step, posicion = self:mundo(from + look * 3, 2.6) })
		end
	end)
end

-- Un contacto, un aviso para quien lo pinta.
function Jugador:da(target, fuerza: number, aturde: number, empuje: number, dir: Vector3, now: number, info)
	local at = self:mundo(target.pos - Reglas.unidad(target.pos - self:sitio(), dir) * target.size * 0.45, 2.7)
	local que = self.rival:hiere(fuerza, aturde, empuje, dir, now, info.paso == 3)
	if not que then
		return
	end
	self:giro(if info.paso == 3 then Combat.SPIN.perHeavy else Combat.SPIN.perHit)
	info.fuerza, info.posicion, info.direccion = fuerza, at, dir
	info.puntos = math.floor(fuerza * self.rival.PUNTOS + 0.5)
	Eventos.emite("golpe", info)
end

-- El Giro se llena luchando, como en el combate de siempre. Solo en tu pantalla: al salir vuelve el de verdad.
function Jugador:giro(suma: number)
	player:SetAttribute("Spin", math.clamp((player:GetAttribute("Spin") or 0) + suma, 0, 100))
end

function Jugador:barrido(now: number)
	local B = Practica.BARRIDO
	self.golpe, self.ultimo, self.listo, self.compromiso = 0, now, now + B.espera, now + B.contacto
	Moves.dibuja.Sweep(player)
	self:al(self.compromiso, function(t)
		local from = self:sitio()
		for _, target in self.rival:objetivos() do
			local delta = Reglas.plano(target.pos - from)
			if delta.Magnitude - target.size / 2 <= B.radio then
				self:da(target, B.fuerza, B.aturde, B.empuje, Reglas.unidad(delta, self:mira()), t, { paso = 2, contra = false })
			end
		end
	end)
end

------------------------------------------------------------------ CARGA
function Jugador:empiezaCarga(now: number)
	self.carga, self.llena, self.apuntaA = now, false, self:mira()
	Eventos.emite("carga", { fase = "empieza", carga = 0, posicion = self.root.Position })
end
function Jugador:cancelaCarga()
	if self.carga then
		self.carga = nil
		Efectos.punteria(nil)
		Eventos.emite("carga", { fase = "cancela", carga = 0, posicion = self.root.Position })
	end
end
function Jugador:cargando(dt: number, now: number)
	local carga = Reglas.carga(now - self.carga)
	-- La mira sigue a tu intención, sin saltos.
	self.apuntaA = Reglas.gira(self.apuntaA, (self:apunta()), C.gira * dt)
	self:mirar(self.apuntaA)
	local p = Reglas.perfora(carga)
	Efectos.punteria(self:mundo(self:sitio()), self.apuntaA, p.largo, p.ancho, carga >= 1)
	if carga >= 1 and not self.llena then
		self.llena = true
		Eventos.emite("carga", { fase = "lista", carga = 1, posicion = self.root.Position })
	end
end
function Jugador:perfora(now: number)
	local held, look = now - self.carga, self.apuntaA
	if held < C.minima then -- soltado enseguida: no se castiga, sale el golpe que tocaba
		self:cancelaCarga()
		self.listo = now
		self:pega(now)
		return
	end
	local carga = Reglas.carga(held)
	local giga = (player:GetAttribute("Spin") or 0) >= 100
	local p = Reglas.perfora(carga, if giga then Combat.SPIN.overdriveMult else 1)
	self.carga = nil
	Efectos.punteria(nil)
	self:mirar(look)
	if giga then
		player:SetAttribute("Spin", 0)
	end
	local from = self:sitio()
	self.golpe, self.ultimo, self.listo, self.compromiso = 0, now, now + 0.55, now + 0.12
	self:encarate(look, now, 0.3)
	self:lanza(look, p.avance, 0.2, now, true)
	Eventos.emite("carga", { fase = "suelta", carga = carga, giga = giga, posicion = self.root.Position })
	self:al(self.compromiso, function(t)
		for _, target in self.rival:objetivos() do
			if Reglas.enLinea(from, look, p.largo, p.ancho, target.pos, target.size / 2) then
				self:da(target, p.fuerza, p.aturde, p.empuje, look, t, { paso = 3, contra = false })
			end
		end
	end)
end

------------------------------------------------------------------ GUARDIA
function Jugador:alza(now: number)
	if self.guardia or now < self.aturdido or now < self.compromiso or now < self.esquivando then
		return
	end
	self:cancelaCarga()
	self.guardia, self.guardiaDesde, self.paradaLista = true, now, now - self.bajada >= D.rearme
	Eventos.emite("guardia", { activa = true })
end
function Jugador:baja(now: number)
	if self.guardia then
		self.guardia, self.bajada = false, now
		Eventos.emite("guardia", { activa = false })
	end
end
-- Defenderse bien adelanta tu habilidad.
function Jugador:adelanta(seconds: number)
	self.habilidadLista -= seconds
end

function Jugador:recibe(ataque: string, zona, desde: Vector3): string?
	local now = os.clock()
	local me = self:sitio()
	local de_frente = Reglas.deFrente(me, self:mira(), desde)
	local que = Reglas.juzga(self, now, zona.imparable, de_frente, 0)
	local hacia = Reglas.unidad(desde - me, self:mira())
	if que == "parada" or que == "bloqueo" then
		local perfecta = que == "parada"
		if perfecta then
			self.contraHasta = now + Practica.CONTRA.dura
			self.racha += 1
			self:giro(Combat.SPIN.perParry)
		else
			self:lanza(-hacia, 1.5, 0.1, now)
		end
		self:adelanta(if perfecta then D.recarga.parada else D.recarga.bloqueo)
		AvisoAtaque.bien()
		Eventos.emite("parada", { perfecta = perfecta, posicion = self:mundo(me + hacia * 2.2, 3) })
		return if perfecta then "parada" else nil
	elseif que == "recibe" then
		local R = Practica.RECIBE
		local consejo = if zona.imparable then "esquiva" elseif self.guardia then "espalda" else "guardia"
		self:cancelaCarga()
		self:baja(now)
		table.clear(self.contactos)
		self.cola, self.golpe, self.pulsado, self.racha = nil, 0, nil, 0
		self.aturdido, self.graciaHasta = now + R.aturde, now + R.gracia
		self:lanza(-hacia, R.empuje, 0.22, now)
		self.consejo, self.consejoHasta = Practica.CONSEJO[consejo], now + 2.4
		Eventos.emite("recibe", { ataque = ataque, consejo = consejo, posicion = self.root.Position, rival = self.rival.model })
	end
	return nil
end

------------------------------------------------------------------ ESQUIVA Y HABILIDAD
function Jugador:esquiva(now: number)
	local me = self:sitio()
	local amenaza = self.rival:amenaza(me, now, 0.4)
	local dir = Reglas.salida(me, self.humanoid.MoveDirection, self:mira(), amenaza or self.rival:amenaza(me, now, 3))
	self:cancelaCarga()
	self:baja(now)
	table.clear(self.contactos)
	self.cola, self.encara, self.golpe = nil, nil, 0
	self.esquivando, self.esquivaHasta, self.esquivaLista = now + E.dura, now + E.invulnerable, now + E.espera
	self.listo, self.compromiso = self.esquivando, now
	self:lanza(dir, E.distancia, E.dura, now)
	-- Perfecta: el golpe te habría dado mientras te apartas. Abre la contra.
	local perfecta = amenaza ~= nil and amenaza.hit <= self.esquivaHasta
	if perfecta then
		self.contraHasta = self.esquivando + Practica.CONTRA.dura
		self.racha += 1
		self:adelanta(D.recarga.esquiva)
		self:giro(Combat.SPIN.perPerfect)
	end
	if amenaza then
		AvisoAtaque.bien()
	end
	Eventos.emite("esquiva", { perfecta = perfecta, amenaza = amenaza ~= nil, posicion = self.root.Position, direccion = dir })
end

-- Cambia de habilidad (la tienda). Sin esperas heredadas de la anterior.
function Jugador:lleva(id: string)
	if Combat.Abilities[id] and id ~= self.id then
		self.id, self.habilidadLista = id, os.clock() + 0.4
	end
end
function Jugador:especial(now: number)
	local def = Combat.Abilities[self.id]
	if self.guardia then
		self:baja(now)
	end
	local look = self:apunta()
	local impacto = Abilities.IMPACTO[self.id] or 0.2
	self.golpe, self.habilidadLista = 0, now + def.cooldown
	self.compromiso, self.listo = now + impacto, now + impacto + 0.3
	self:encarate(look, now, impacto + 0.3)
	local from = self:sitio()
	local puntos = {}
	if def.shape == "chain" then
		local todos = self.rival:objetivos()
		for _, i in Reglas.habilidad(def, from, look, todos) do
			table.insert(puntos, self:mundo(todos[i].pos, 2.6))
		end
	end
	Eventos.emite("habilidad", { id = self.id, posicion = self.root.Position, direccion = look, puntos = puntos, color = nil })
	for i = 0, (def.ticks or 1) - 1 do
		self:al(now + impacto + i * (def.interval or 0.3), function(t)
			if i == 0 and def.dash then
				self:lanza(look, def.dash, 0.3, t, true)
			end
			local todos = self.rival:objetivos()
			for _, k in Reglas.habilidad(def, if def.shape == "circle" then self:sitio() else from, look, todos) do
				self:da(todos[k], def.mult, def.stagger, 3, Reglas.unidad(todos[k].pos - from, look), t, { paso = if i == 0 then 3 else 2, contra = false })
			end
		end)
	end
end

------------------------------------------------------------------ CADA FOTOGRAMA
function Jugador:libre(now: number): boolean
	return now >= self.aturdido and now >= self.graciaHasta - 0.3
end

function Jugador:paso(dt: number, now: number)
	local humanoid, root = self.humanoid, self.root
	-- Contactos que tocan ahora. Se copia: uno puede cancelar los demás.
	for i = #self.contactos, 1, -1 do
		local c = self.contactos[i]
		if c and now >= c.en then
			table.remove(self.contactos, i)
			c.fn(now)
		end
	end
	if self.cola then
		local cola = self.cola
		if now > cola.hasta then
			self.cola = nil
		elseif self:puede(cola.que, now) then
			self:intenta(cola.que, now)
		end
	end
	if self.quiereGuardia and not self.guardia and not self.carga and now >= self.listo - 0.1 then
		self:alza(now)
	end
	if self.pulsado and not self.carga and not self.guardia and now - self.pulsado >= C.empieza and self:puede("golpe", now + 0.12) and #self.contactos == 0 then
		self:empiezaCarga(now)
	end

	-- Hacia dónde miras.
	if self.carga then
		self:cargando(dt, now)
	elseif self.guardia then
		local amenaza = self.rival:amenaza(self:sitio(), now, 6)
		local otro = self.rival:objetivos()[1]
		local hacia = if amenaza then amenaza.pos elseif otro then otro.pos else nil
		if hacia then
			self:mirar(Reglas.gira(self:mira(), hacia - self:sitio(), D.gira * dt))
		end
	elseif self.encara then
		if now >= self.encara.hasta then
			self.encara = nil
		else
			self:mirar(Reglas.gira(self:mira(), self.encara.look, self.encara.grados * dt))
		end
	end
	local gira = not (self.carga or self.guardia or self.encara or now < self.esquivando or now < self.aturdido)
	if humanoid.AutoRotate ~= gira then
		humanoid.AutoRotate = gira
	end
	local andar = if now < self.aturdido then 0 elseif self.guardia then D.velocidad elseif self.carga then self.andar * C.paso else self.andar
	if humanoid.WalkSpeed ~= andar then
		humanoid.WalkSpeed = andar
	end

	-- El rival no tiene choque: si os metéis uno en otro, te aparta con suavidad.
	local cuerpo = self.rival:objetivos()[1]
	if cuerpo then
		local delta = Reglas.plano(self:sitio() - cuerpo.pos)
		local falta = cuerpo.size / 2 + 1.3 - delta.Magnitude
		if falta > 0 then
			root.CFrame += Reglas.unidad(delta, -self:mira()) * math.min(falta, 24 * dt)
		end
	end
	-- Avances y retrocesos, siempre por el suelo.
	local impulso = self.impulso
	if impulso then
		local fin = now >= impulso.hasta
		if not fin and impulso.tope then
			local otro = self.rival:objetivos()[1]
			local delta = otro and Reglas.plano(otro.pos - self:sitio())
			fin = delta ~= nil and delta.Magnitude - otro.size / 2 <= G.tope and delta:Dot(impulso.v) > 0
		end
		local caida = root.AssemblyLinearVelocity.Y
		if fin then
			self.impulso = nil
			local sigue = humanoid.MoveDirection * andar
			root.AssemblyLinearVelocity = V(sigue.X, caida, sigue.Z)
		else
			root.AssemblyLinearVelocity = V(impulso.v.X, caida, impulso.v.Z)
		end
	end
end

function Jugador:quita()
	self:suelta_todo()
	table.clear(self.contactos)
	self.impulso, self.encara = nil, nil
end

return Jugador
