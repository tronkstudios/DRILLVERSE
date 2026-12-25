-- El rival de la sala de práctica, solo en este cliente: ni enemigos del mundo, ni daño, ni premios. Las cuentas
-- son de Shared/PracticaReglas; aquí se le pone cuerpo (EnemyModels), cartel y gestos (EnemyView) y las marcas del
-- suelo (AtaquesEnemigos), que miden justo lo que pega.
--   Rival.nuevo(sala, golpea) -> rival        golpea(ataque, zona, desde) -> "parada" si la has parado
--   rival:pon(modo, ritmo)                    qué ataca y a qué ritmo (tablas de Config/Practica)
--   rival:paso(dt, ahora, tu, libre)          una vez por fotograma; libre = se te puede empezar a atacar
--   rival:objetivos() -> { { pos, size, id } }   en studs desde el centro de la sala, como Reglas
--   rival:hiere(fuerza, aturde, empuje, dir, ahora, fuerte) -> "golpe" | "cae" | nil
--   rival:amenaza(tu, ahora, margen) -> { hit, unblockable, forma, pos, look } | nil
--   rival:quita()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Practica = require(Shared.Config.Practica)
local Eventos = require(Shared.PracticaEventos)
local Reglas = require(Shared.PracticaReglas)
local EnemyModels = require(Shared.EnemyModels)
local Ataques = require(script.Parent.AtaquesEnemigos)
local EnemyView = require(script.Parent.EnemyView)

local player = Players.LocalPlayer
local Rival = {}
Rival.__index = Rival

local V, RGB = Vector3.new, Color3.fromRGB
-- Colores que no se confunden con los avisos (rojo, naranja) ni con tu energía.
local CUERPO, DETALLE, BROCA = RGB(150, 156, 176), RGB(255, 232, 150), RGB(255, 74, 74)
local PUNTOS = 25 -- cada golpe normal, en el cartel de vida

function Rival.nuevo(sala, golpea)
	local self = setmetatable({
		sala = sala, golpea = golpea, modo = Practica.MODOS[1], ritmo = Practica.RITMOS[2], disparos = {},
		r = Reglas.rival(sala.frente * (Practica.SALA.rival / 2), -sala.frente, os.clock()),
	}, Rival)
	self.ctx = {
		limite = Practica.SALA.limite, azar = math.random,
		golpea = function(ataque, zona)
			return golpea(ataque, zona, if self.r.estado == "Strike" and self.r.sale and not Combat.Attacks[ataque].distance then self.r.sale else self.r.pos)
		end,
		falla = function() end,
	}
	self:monta()
	return self
end

function Rival:pon(modo, ritmo)
	self.modo, self.ritmo = modo, ritmo
	self.r.plan = nil
end

function Rival:mundo(pos: Vector3): Vector3
	return self.sala.centro + pos
end

------------------------------------------------------------------ CUERPO
function Rival:monta()
	local R, r = Practica.RIVAL, self.r
	local model = EnemyModels.enemy({ name = R.nombre, body = CUERPO, accent = DETALLE, size = r.size, kind = R.tipo }, false)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		end
	end
	local puntos = r.vidaMax * PUNTOS
	for key, value in {
		EnemyName = R.nombre, Kind = R.tipo, Boss = false, Elite = false, Phase = 1, FieldId = 0, Accent = DETALLE,
		Level = player:GetAttribute("CombatLevel") or 1, MaxHP = puntos, HP = puntos,
	} do
		model:SetAttribute(key, value)
	end
	self.model = model
	self:coloca(os.clock())
	model:SetAttribute("State", r.estado)
	model.Parent = self.sala.carpeta
	EnemyView.adopta(model)
end

function Rival:desmonta()
	if self.model then
		EnemyView.suelta(self.model)
		self.model:Destroy()
		self.model = nil
	end
end

function Rival:coloca(now: number)
	local r, model = self.r, self.model
	if not model then
		return
	end
	local at = self:mundo(r.pos) - r.look * r.atras
	local cf = CFrame.lookAt(at, at + r.look)
	if r.estado == "Rising" then -- sale del suelo, como los demás
		local u = math.clamp((now - r.desde) / (r.hasta - r.desde), 0, 1)
		cf += V(0, -r.size * 1.6 * (1 - u) ^ 2, 0)
	elseif r.estado == "Dying" then -- cae de espaldas
		local u = math.clamp((now - r.desde) / 0.45, 0, 1)
		cf *= CFrame.Angles(math.rad(82) * u * u, 0, 0)
	end
	model:PivotTo(cf)
end

------------------------------------------------------------------ AVISOS
function Rival:borra()
	if self.marca then
		self.marca:quita()
		self.marca = nil
	end
end

function Rival:avisa(e)
	local r, zona = self.r, e.zona
	self:borra()
	self.marca = if zona.forma == "circulo" then Ataques.circulo(self:mundo(r.pos), zona.radio, zona.imparable) else Ataques.carril(zona.largo, zona.ancho, zona.fina)
	-- El relleno llega al borde justo cuando llega el golpe.
	local def = Combat.Attacks[e.ataque]
	self.llena = e.dura + (if def.distance then 0 elseif def.speed then 0.3 * def.strike else 0.5 * def.strike)
	self.model:SetAttribute("Attack", e.ataque)
	self.model:SetAttribute("WindupTime", e.dura)
	Eventos.emite("aviso", { ataque = e.ataque, forma = zona.forma, dura = self.llena, imparable = zona.imparable, posicion = self:mundo(r.pos) })
end

function Rival:pinta(now: number)
	local r, marca = self.r, self.marca
	if not marca then
		return
	end
	local sigue = r.zona and (r.estado == "Windup" or r.estado == "Strike" and (not r.tocado or Combat.Attacks[r.ataque].distance ~= nil))
	if not sigue then
		self:borra()
		return
	end
	local salida = if r.estado == "Strike" and r.sale then r.sale else r.pos
	local at = self:mundo(salida)
	if r.zona.forma == "linea" then
		marca:alarga(r.zona.largo)
	end
	local desde = if r.estado == "Windup" then r.desde else self.empezo or r.desde
	marca:pinta(CFrame.lookAt(at, at + r.look), math.clamp((now - desde) / self.llena, 0, 1), now)
end

function Rival:dispara(e)
	local r = self.r
	local pos = r.pos + r.look * Reglas.boca(r.size)
	table.insert(self.disparos, { pos = pos, look = e.look, rapidez = e.rapidez, queda = e.vida, broca = Ataques.broca(self:mundo(pos) + V(0, 2.6, 0), e.look, BROCA) })
end

-- Las brocas que vuelan. Si paras una, se la devuelves.
function Rival:vuela(dt: number, now: number, tu: Vector3)
	for i = #self.disparos, 1, -1 do
		local d, r = self.disparos[i], self.r
		if d.vuelta then
			d.look = Reglas.unidad(r.pos - d.pos, d.look)
		end
		d.pos += d.look * d.rapidez * dt
		d.queda -= dt
		local at = self:mundo(d.pos) + V(0, 2.6, 0)
		d.broca:mueve(at, dt)
		local fin = d.queda <= 0
		if d.vuelta then
			if (d.pos - r.pos).Magnitude <= r.size / 2 + 1 then
				fin = true
				self:hiere(2, 1, 4, d.look, now, true)
			end
		elseif (Reglas.plano(tu) - d.pos).Magnitude <= 2.2 then
			fin = true
			if self.golpea("Shot", { forma = "linea", imparable = false }, d.pos - d.look * 4) == "parada" then
				fin, d.vuelta, d.queda, d.rapidez = false, true, 1.5, d.rapidez * 1.5
			end
		end
		if fin then
			Ataques.impacto(at, d.look, BROCA)
			d.broca:quita()
			table.remove(self.disparos, i)
		end
	end
end

------------------------------------------------------------------ CADA FOTOGRAMA
function Rival:paso(dt: number, now: number, tu: Vector3, libre: boolean)
	local r, ctx = self.r, self.ctx
	ctx.ahora, ctx.dt, ctx.jugador, ctx.libre = now, dt, Reglas.plano(tu), libre
	ctx.ataques, ctx.aviso, ctx.pausa = self.modo.ataques, self.ritmo.aviso, self.ritmo.pausa
	for _, e in Reglas.anda(r, ctx) do
		if e.tipo == "aviso" then
			self.empezo = now
			self:avisa(e)
		elseif e.tipo == "disparo" then
			self:dispara(e)
		elseif e.tipo == "vuelve" then
			self:monta()
			Eventos.emite("rival_vuelve", { posicion = self:mundo(r.pos) })
		elseif e.tipo == "estado" then
			self:estado(e.estado)
		end
	end
	self:coloca(now)
	self:pinta(now)
	self:vuela(dt, now, tu)
	Ataques.paso(dt, now)
end

function Rival:estado(estado: string)
	if estado == "Fuera" then
		self:desmonta()
	elseif self.model then
		self.model:SetAttribute("State", estado)
	end
end

function Rival:hiere(fuerza: number, aturde: number, empuje: number, dir: Vector3, now: number, fuerte: boolean): string?
	local r = self.r
	local antes, cargando = r.estado, r.zona ~= nil
	local que = Reglas.hiere(r, fuerza, aturde, empuje, dir, now)
	if not que or not self.model then
		return que
	end
	self.model:SetAttribute("HP", math.ceil(r.vida * PUNTOS))
	EnemyView.encaja(self.model, fuerte)
	if r.estado ~= antes then
		self:estado(r.estado)
	end
	if cargando and not r.zona then
		self:borra()
	end
	if que == "cae" then
		Eventos.emite("rival_cae", { posicion = self:mundo(r.pos) })
	end
	return que
end
Rival.PUNTOS = PUNTOS

function Rival:objetivos()
	local r = self.r
	if not self.model or r.estado == "Rising" or r.estado == "Dying" or r.estado == "Fuera" then
		return {}
	end
	return { { pos = r.pos, size = r.size, id = 1 } }
end

function Rival:amenaza(tu: Vector3, now: number, margen: number?)
	local r, me = self.r, Reglas.plano(tu)
	local hit = Reglas.llegada(r, me, now, margen or 3)
	local mejor = hit and { hit = hit, unblockable = r.zona.imparable, forma = r.zona.forma, pos = r.pos, look = r.look }
	for _, d in self.disparos do
		local delta = me - d.pos
		local along = delta:Dot(d.look)
		if not d.vuelta and along > -1 and (delta - d.look * along).Magnitude <= 2.2 + (margen or 3) then
			local at = now + math.max(0, along - 2.2) / d.rapidez
			if not mejor or at < mejor.hit then
				mejor = { hit = at, unblockable = false, forma = "linea", pos = d.pos, look = d.look }
			end
		end
	end
	return mejor
end

function Rival:quita()
	self:borra()
	for _, d in self.disparos do
		d.broca:quita()
	end
	table.clear(self.disparos)
	self:desmonta()
	Ataques.limpia()
end

return Rival
