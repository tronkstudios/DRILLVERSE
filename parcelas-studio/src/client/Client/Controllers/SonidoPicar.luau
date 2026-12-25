-- PICAR CON LOS SONIDOS PROPIOS (josemi, 25-12: «elevar MUCHO el tacto y sonido de cada contacto con la herramienta,
-- desde el primer golpe»; «cada profundidad, un sonido y rotura propios»). Lo que se oye entre la broca y la roca:
--   golpe    el material del mineral, con un segundo por debajo si lo tiene, y el carácter de la capa. El primero
--            muerde; según cede sube de tono y cruje; el último avisa antes de que conteste el servidor
--   etapa    grieta del material y un golpe grave
--   rotura   material, capa y rareza en el tono de la zona, y encima la melodía del mineral o la nota de la racha
--   motor    una voz por familia de taladros, cargada al apretar, y el roce de la broca con ese material
--   suerte   el bloque canta la sintonía del juego a medias: cada grieta añade una nota y la última es el estallido
-- La mezcla está en Config/Sonidos. SoundController lo enchufa solo si están los archivos.
-- `info` es la ficha de Shared/PicarEventos. Si quien llama no la trae, basta con los atributos de la roca.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Fields = require(Shared.Config.Fields)
local Firmas = require(Shared.Firmas)
local Sonidos = require(Shared.Config.Sonidos)

local player = Players.LocalPlayer

local SEGUNDO = 0.42 -- volumen del segundo material de un mineral
local SUBE = 0.12 -- cuánto sube de tono una roca, de entera a casi rota
local SERIE = 0.9 -- s sin tocar una roca para que el siguiente golpe vuelva a ser «el primero»
local ACENTO = { 1, 0.986, 1.013, 0.994 } -- vaivén: una fila de golpes no suena a máquina
local ESCALA = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 } -- pentatónica mayor: cualquier nota casa con la anterior
local CANSA, DESCANSA = 60, 25 -- s taladrando sin parar hasta bajar del todo; s de pausa hasta recuperarse
local AJENO = 0.4 -- lo que rompen otros

local HIELO = { "ice", 0.92 }
local MEGAVETA = { "gold", 0.88, "cosmic", 0.9 }

local rareza: { [string]: number } = {}
local porColor: { [string]: string } = {}
for _, field in Fields do
	for i, rock in field.rocks do
		rareza[rock.id] = math.clamp(i, 1, 5)
		porColor[rock.color:ToHex()] = rock.id
	end
end

local function nota(paso: number): number
	return 2 ^ (ESCALA[math.clamp(paso, 1, #ESCALA)] / 12)
end

-- Tono de la zona del mineral: notas, brillos y melodía van juntos.
local function clave(id: any): number
	return 2 ^ (Firmas.keyOf(id) / 12)
end

return function(SoundController: any)
	local play = SoundController.play
	local salida = SoundController.contactOutput

	-- Eco de la capa, agudos que se suavizan al cansar el oído y un freno para que muchos golpes juntos no se amontonen.
	local eco = Instance.new("ReverbSoundEffect")
	eco.Name = "EcoCapa"
	eco.DryLevel, eco.WetLevel, eco.DecayTime = 0, -80, 1
	eco.Parent = salida
	local agudos = Instance.new("EqualizerSoundEffect")
	agudos.Name = "Descanso"
	agudos.LowGain, agudos.MidGain, agudos.HighGain = 0, 0, 0
	agudos.Parent = salida
	local freno = Instance.new("CompressorSoundEffect")
	freno.Name = "Freno"
	freno.Threshold, freno.Ratio, freno.Attack, freno.Release, freno.GainMakeup = -14, 3, 0.005, 0.12, 0
	freno.Parent = salida

	local ultima = { roca = nil :: any, posicion = nil :: Vector3?, at = -math.huge, id = "", voz = { "stone", 1 } :: any, nivel = 1, roto = 0, suerte = false, talla = 1 }
	local serie, cansancio, capaEco = 0, 0, 0
	local racha, rachaAt, ajena = 0, 0, -math.huge
	local animo, animoAt = 0, 0

	local function ponerEco(nivel: number)
		if nivel ~= capaEco then
			capaEco = nivel
			local capa = Sonidos.CAPA[nivel]
			TweenService:Create(eco, TweenInfo.new(0.6), { WetLevel = capa.eco, DecayTime = capa.cola }):Play()
		end
	end

	-- Para la música: cuánto estás picando, de 0 (paseando) a 1 (sin parar). Llega arriba en unos 5 s de golpes seguidos,
	-- aguanta mientras buscas la siguiente roca y vuelve a cero en unos 12.
	function SoundController.actividad(): number
		return math.clamp(animo - math.max(os.clock() - animoAt - 2.5, 0) / 9, 0, 1)
	end

	-- { material, tono, segundo material, tono del segundo }
	local function vozDe(id: any, material: string?): any
		return Sonidos.MINERAL[id] or { Sonidos.MATERIAL[material or ""] or "stone", Sonidos.RAREZA_TONO[rareza[id] or 1] }
	end

	local function nivelDe(rock: any, info: any): number
		return math.clamp(tonumber(info and info.nivel or rock and rock:GetAttribute("Fila")) or 1, 1, #Sonidos.CAPA)
	end

	------------------------------------------------------------------ GOLPE
	function SoundController.hit(rock: BasePart, position: Vector3?, info: any?)
		local now = os.clock()
		local id = tostring(info and info.mineral or rock:GetAttribute("RockId"))
		local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
		local roto = if info and info.vida then 1 - info.vida elseif hp and maxHp and maxHp > 0 then 1 - math.clamp(hp / maxHp, 0, 1) else 0
		local helada = (tonumber(rock:GetAttribute("Ice")) or 0) > 0
		local suerte = rock:GetAttribute("Lucky") == true
		if info and info.mio == false then -- un robot o el meca de otro: solo su material, bajo y sin tocar tu ritmo
			local voz = if helada then HIELO else vozDe(id, info.material)
			play(if suerte then "suerte_golpe" else "hit_" .. voz[1], position or rock.Position, voz[2] * Sonidos.CAPA[nivelDe(rock, info)].tono, AJENO, 1)
			return
		end
		local pausa = now - ultima.at
		local primero = ultima.roca ~= rock or pausa > SERIE
		serie = if primero then 1 else serie + 1
		cansancio = math.clamp(cansancio + (if pausa < 0.6 then pausa / CANSA else -pausa / DESCANSA), 0, 1)
		agudos.HighGain = -4 * cansancio
		animo, animoAt = math.min(SoundController.actividad() + math.clamp(pausa, 0.05, 0.5) / 5, 1), now

		local voz = if helada then HIELO elseif rock:GetAttribute("Megaveta") then MEGAVETA elseif rock:GetAttribute("Pearl") then Sonidos.PERLA else vozDe(id, info and info.material)
		local nivel = nivelDe(rock, info)
		local talla = if rock:GetAttribute("Giant") then 0.84 elseif rock:GetAttribute("Mini") then 1.16 else 1
		ultima.roca, ultima.posicion, ultima.at, ultima.id = rock, rock.Position, now, id
		ultima.voz, ultima.nivel, ultima.roto, ultima.suerte, ultima.talla = voz, nivel, roto, suerte, talla
		ponerEco(nivel)

		local at = position or rock.Position
		if suerte then -- sube con cada golpe: algo quiere salir
			play("suerte_golpe", at, 1 + roto * 0.26, if primero then 1.15 else 1, 2)
			if info and info.ultimo then
				play("suerte_aguanta", at)
			end
			return
		end
		local capa = Sonidos.CAPA[nivel]
		local fuerza = 1 - 0.3 * cansancio
		local tono = capa.tono * talla * (1 + roto * SUBE) * ACENTO[(serie - 1) % #ACENTO + 1]
		play("hit_" .. voz[1], at, voz[2] * tono, if primero then 1.2 else fuerza, 2)
		if voz[3] then
			play("hit_" .. voz[3], at, voz[4] * tono, SEGUNDO * fuerza, 1)
		end
		if primero then
			play("muerde", at, capa.tono * talla, 1, 3)
		end
		if capa.golpe > 0 and serie % 2 == 1 then
			play("hondo_golpe_" .. nivel, at, 1, capa.golpe * fuerza, 1)
		end
		local raro = rareza[id] or 1
		if raro >= 3 and not helada and serie % 4 == 1 then -- el brillo sube por la escala según cede: se nota que es especial
			play("shine_" .. raro, at, clave(id) * nota(1 + math.floor(roto * 4)), 1, 1)
		end
		if info and info.debil then
			play("debil", at, capa.tono)
		end
		if info and info.ultimo then
			play("cede", at, capa.tono * talla, 1, 2)
		elseif roto > 0.45 and serie % 3 == 0 then
			play("crack_" .. voz[1], at, voz[2] * tono, 0.35 + roto * 0.4, 1)
		end
	end

	------------------------------------------------------------------ ETAPA
	function SoundController.stage(material: string, etapa: number, position: Vector3, info: any?)
		etapa = math.clamp(math.floor(tonumber(etapa) or 1), 1, 3)
		local reciente = os.clock() - ultima.at < 1
		local mio = if info and info.mio ~= nil then info.mio else reciente
		if (info and info.especial == "prisma") or (mio and reciente and ultima.suerte) then
			play("suerte_grieta_" .. etapa, position, 1, if mio then 1 else AJENO)
			return
		end
		local propia = mio and reciente
		local voz = if propia then ultima.voz else vozDe(info and info.mineral, material)
		local tono = Sonidos.CAPA[if propia then ultima.nivel else nivelDe(nil, info)].tono * (if propia then ultima.talla else 1)
		local fuerza = if mio then 1 else AJENO
		play("crack_" .. voz[1], position, voz[2] * tono * (1.06 - etapa * 0.06), (0.8 + etapa * 0.2) * fuerza, if mio then 2 else 1)
		play("stage", position, tono * (1.12 - etapa * 0.1), (0.5 + etapa * 0.17) * fuerza, 1)
	end

	------------------------------------------------------------------ ROTURA
	function SoundController.streak(): number
		return racha
	end

	function SoundController.rockBroken(position: Vector3, color: Color3, info: any?)
		local now = os.clock()
		local cerca = ultima.posicion ~= nil and now - ultima.at < 1.5 and (ultima.posicion - position).Magnitude < 1
		local mia = if info and info.mio ~= nil then info.mio else cerca
		local id = info and info.mineral or (if cerca then ultima.id else porColor[color:ToHex()])
		local voz = if mia and cerca then ultima.voz else vozDe(id, info and info.material)
		if voz == HIELO then
			voz = vozDe(id) -- el hielo ya se fue: se rompe el mineral de dentro
		end
		local nivel = if mia and cerca then ultima.nivel else nivelDe(nil, info)
		local capa = Sonidos.CAPA[nivel]
		local tono = capa.tono * (if mia and cerca then ultima.talla else 1)
		if not mia then
			if now - ajena >= 0.08 then -- las ajenas (robots, otros jugadores) no se amontonan
				ajena = now
				play("break_" .. voz[1], position, voz[2] * tono, AJENO, 1)
			end
			return
		end
		if cerca then -- si ya estás con otra roca, su golpe sigue siendo el último
			ultima.roca, ultima.posicion = nil, nil
		end
		if cerca and ultima.suerte or info and info.especial == "prisma" then
			return -- el estallido del bloque lo pone SonidoEventos al desaparecer: vale igual para el de otro
		end
		racha = if info and (info.racha or 0) > 0 then info.racha elseif now - rachaAt < Assets.STREAK_SECONDS then racha + 1 else 1
		rachaAt = now

		play("break_" .. voz[1], position, voz[2] * tono, 1, 3)
		if voz[3] then
			play("break_" .. voz[3], position, voz[4] * tono, SEGUNDO, 2)
		end
		play("hondo_rotura_" .. nivel, position, 1, capa.rotura, 2)
		local raro, zona = rareza[id] or 1, clave(id)
		if raro >= 2 then
			play("rareza_" .. raro, nil, zona, 1, 3)
			local propia = Firmas.forBreak(id)
			if propia then
				play(propia)
			end
		end
		-- La racha sube de diez en diez: nueve escalones y un remate. Sobre un mineral que ya canta, no se pisa.
		local paso = (racha - 1) % 10 + 1
		if paso == 10 then
			play("streak_big", nil, zona)
		elseif racha > 1 and raro < 2 then
			play("streak", nil, nota(paso) * zona, 0.6 + paso * 0.04, 3)
		end
	end

	-- Cada gema que llega: un escalón más, y empieza más arriba con la racha. Si llegan juntas, la segunda espera.
	local ENTRE, ESPERA = 0.045, 0.3
	local siguiente = 0
	function SoundController.collect(index: number, rocksInARow: number?, _position: Vector3?, info: any?)
		local now = os.clock()
		local at = math.max(now, siguiente)
		if at - now > ESPERA then
			return -- demasiadas: mejor perder una nota que oírla tarde
		end
		siguiente = at + ENTRE
		local base = math.clamp((rocksInARow or racha) - 1, 0, 4)
		local tono = nota(base + math.max(index, 1)) * clave(info and info.mineral or ultima.id)
		if at <= now then
			play("pickup", nil, tono, 1, 2)
		else
			task.delay(at - now, play, "pickup", nil, tono, 1, 2)
		end
	end

	------------------------------------------------------------------ MOTOR Y ROCE
	-- Se llama en cada fotograma: no crea tablas. Un solo motor para la mano y la geoda.
	local pide: { [string]: boolean } = {}
	local girando = false
	local taladro, taladroAt = 1, -math.huge
	local motorDe, roceDe = { tono = 1, volumen = 1 }, { tono = 1, volumen = 1 }

	local function taladroEnMano(now: number): number
		if now - taladroAt > 0.5 then
			taladroAt = now
			local character = player and player.Character
			local tool = character and character:FindFirstChildWhichIsA("Tool")
			taladro = tool and tonumber(tool:GetAttribute("DrillId")) or taladro
		end
		return taladro
	end

	function SoundController.setDrilling(active: boolean, hitsPerSecond: number?, who: string?, motor: any?)
		pide[who or "hand"] = active or nil
		local on = next(pide) ~= nil
		if not on and not girando then
			return
		end
		local now = os.clock()
		if on ~= girando then
			girando = on
			play(if on then "taladro_arranca" else "taladro_para")
		end
		local tocando = now - ultima.at < 0.34 and ultima.roca ~= nil
		local carga = if motor and motor.carga then motor.carga elseif tocando then 1 else 0
		local descanso = 1 - 0.35 * cansancio
		motorDe.tono = (0.9 + 0.025 * (hitsPerSecond or 4)) * (1 - 0.05 * carga + 0.06 * (if tocando then ultima.roto else 0))
		motorDe.volumen = (0.7 + 0.3 * carga) * descanso
		SoundController.bucle("motor", Sonidos.motorDe(motor and motor.taladro or taladroEnMano(now)), on, motorDe)
		local roce = Sonidos.ROCE[ultima.voz[1]] or Sonidos.ROCE.stone
		roceDe.tono = roce[2] * Sonidos.CAPA[ultima.nivel].tono * (1 + 0.06 * ultima.roto)
		roceDe.volumen = carga * descanso
		SoundController.bucle("roce", roce[1], on and tocando and carga > 0.1, roceDe)
	end
end
