-- SUCESOS DEL JUEGO QUE SUENAN SOLOS: aquí se escucha lo que lanzan los demás lotes, para que nadie más tenga que
-- acordarse de llamar a un sonido. Si el módulo de un lote no está todavía, no pasa nada.
--   Capas de la mina (Shared/CapaEventos): el suelo cruje, cede, caes y pisas la siguiente. Cada una se presenta
--   con su propia frase. Dentro de la mina se oye encima; desde fuera, a lo lejos.
--   Bloque de la Suerte (workspace.BloquesSuerte): aparece, llama mientras está entero y estalla al romperse.
--   Mecas (Shared/Mecha/MecaEventos): el hangar, el montaje, la llegada, los pasos, el golpe y las habilidades.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sonidos = require(Shared.Config.Sonidos)
local SoundController = require(script.Parent.SoundController)

local player = Players.LocalPlayer
local play = SoundController.play

local SonidoEventos = {}

local POZO = 50 -- medio lado del suelo que se rompe
local LEJOS = 0.5 -- volumen de lo que pasa en una mina en la que no estás
local AJENO = 0.4 -- volumen del bloque de otro

------------------------------------------------------------------ CAPAS
local function encima(centro: Vector3?): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not centro then
		return false
	end
	local d = root.Position - centro
	return math.abs(d.X) < POZO and math.abs(d.Z) < POZO
end

-- En tu mina, sin punto (te rodea); en otra, desde su centro y más bajo.
local function suena(nombre: string, info: any, gain: number?)
	if info.dentro then
		play(nombre, nil, 1, gain or 1)
	else
		play(nombre, info.centro, 1, (gain or 1) * LEJOS, 1)
	end
end

SonidoEventos.CAPAS = {
	capa_agotada = function(info)
		SoundController.callar("planta_down") -- el aviso antiguo de bajar de nivel: ya lo cuenta esto
		suena("capa_agotada", info)
	end,
	suelo_roto = function(info)
		suena("capa_quiebra", info)
		if info.dentro and encima(info.centro) then
			play("capa_caida")
		end
	end,
	capa_llegada = function(info)
		play("capa_llega_" .. math.clamp(tonumber(info.nivel) or 1, 1, 6))
	end,
	capa_lista = function(info)
		if info.dentro then
			play("capa_lista")
		end
	end,
	capa_fondo = function(info)
		suena("capa_fondo", info)
	end,
	capa_reinicio = function(info)
		if info.dentro then
			play("capa_sube")
		end
	end,
}

local function escuchar(modulo: string, tabla: { [string]: (any) -> () })
	local pieza = Shared:WaitForChild(modulo, 10)
	if not pieza then
		return
	end
	local ok, eventos = pcall(require, pieza)
	if not ok then
		warn("[SonidoEventos] no se ha podido usar " .. modulo .. ": " .. tostring(eventos))
		return
	end
	local nombres = {}
	for nombre, fn in tabla do
		eventos.conectar(nombre, fn)
		table.insert(nombres, nombre)
	end
	eventos.atender("sonido", nombres)
end

------------------------------------------------------------------ BLOQUE DE LA SUERTE
local cuenta = 0
local function bloque(roca: Instance, nuevo: boolean)
	if not roca:IsA("BasePart") then
		return
	end
	cuenta += 1
	local clave = "suerte_" .. cuenta
	local mio = roca:GetAttribute("OwnerId") == player.UserId
	local fuerza = if mio then 1 else AJENO
	local hp = roca:GetAttribute("HP") or 1
	local maxHp = math.max(roca:GetAttribute("MaxHP") or hp, 1e-6)
	local donde = roca.Position
	local llama = { en = roca, tono = 1, volumen = fuerza }
	local function llamar(activo: boolean)
		-- Según cede, llama más agudo y más fuerte: se oye que está a punto.
		local roto = 1 - math.clamp(hp / maxHp, 0, 1)
		llama.tono, llama.volumen = 1 + roto * 0.12, fuerza * (0.75 + roto * 0.5)
		SoundController.bucle(clave, "suerte_llama", activo, llama)
	end
	if nuevo then
		play("suerte_aparece", donde, 1, fuerza, if mio then 3 else 1)
	end
	llamar(true)
	roca:GetAttributeChangedSignal("HP"):Connect(function()
		hp = roca:GetAttribute("HP") or 0
		llamar(hp > 1e-3)
	end)
	roca.AncestryChanged:Connect(function()
		if roca.Parent then
			return
		end
		llamar(false)
		if hp <= 1e-3 then -- rota; si su dueño se va sin abrirla, se quita sin más
			play("suerte_estallido", donde, 1, fuerza, if mio then 3 else 1)
		end
	end)
end

------------------------------------------------------------------ MECAS
-- El sonido del mineral no va aquí: lo pone SoundController.hit, por PicarEventos. Esto es solo la máquina.
-- «meca_mochila_llena» no se atiende, porque quien lo lanza ya hace sonar la mochila.
local OTRO = 0.45 -- volumen de lo que hace el meca de otro jugador

local function maquina(nombre: string, info: any, fuerza: number, tono: number?)
	local mio = info.mio ~= false
	local grande = math.clamp((tonumber(info.escala) or 1) - 1, -0.5, 1.5) -- cuanto más grande, más grave
	play(nombre, info.posicion, (tono or 1) * (1 - 0.1 * grande), fuerza * (if mio then 1 else OTRO), if mio then nil else 1)
end

local function habilidad(clave: any, info: any)
	local nombre = "meca_hab_" .. tostring(clave)
	maquina(if SoundController.propio(nombre) then nombre else "meca_hab_Pisoton", info, 1)
end

-- aviso = { sonido que necesita, lo que suena }. Si ese sonido no ha cargado, el aviso no se atiende y sigue la reserva
-- del hangar.
SonidoEventos.MECAS = {
	hangar_elegir = { "mecha_grip", function(info) -- el clic ya suena en la ventana: esto es el meca que se planta
		play("mecha_grip", nil, 1.05 - 0.02 * (tonumber(info.id) or 1), 0.55)
	end },
	hangar_sin_saldo = { "mecha_glitch", function()
		play("ui_no")
		play("mecha_glitch")
	end },
	hangar_compra = { "meca_compra", function()
		play("meca_compra")
	end },
	montaje_pieza = { "meca_pieza", function(info) -- sube con la obra: se oye lo que falta
		local parte = (tonumber(info.indice) or 1) / math.max(tonumber(info.total) or 1, 1)
		play("meca_pieza", info.posicion, 0.92 + 0.2 * math.clamp(parte, 0, 1), 0.6)
	end },
	montaje_listo = { "meca_listo", function()
		play("meca_listo")
	end },
	meca_equipar = { "meca_equipa", function()
		play("meca_equipa")
	end },
	meca_pintar = { "meca_pinta", function()
		play("meca_pinta")
	end },
	meca_llegada = { "meca_llega", function(info)
		maquina("meca_llega", info, 1)
	end },
	meca_arranque = { "meca_arranca", function(info)
		maquina("meca_arranca", info, 0.85)
	end },
	meca_guardar = { "meca_guarda", function(info)
		maquina("meca_guarda", info, 1)
	end },
	meca_paso = { "mecha_step", function(info)
		maquina("mecha_step", info, 0.6, if info.pie == "L" then 0.97 else 1.03)
	end },
	meca_golpe = { "meca_golpe", function(info)
		maquina("meca_golpe", info, 0.5)
	end },
	meca_onda = { "meca_onda", function(info)
		maquina("meca_onda", info, 0.35)
	end },
	meca_habilidad = { "meca_hab_Pisoton", function(info)
		habilidad(info.clave, info)
	end },
	meca_habilidad_lista = { "meca_habil_lista", function()
		play("meca_habil_lista")
	end },
}

-- Las habilidades todavía no pasan por MecaEventos: el servidor las cuenta por el remoto de los mecas.
local function habilidades(Config: any)
	local remotos = ReplicatedStorage:WaitForChild("MechaRemotes", 60)
	local remoto = remotos and remotos:WaitForChild("Event", 60)
	if not remoto then
		return
	end
	local tanda = 0
	remoto.OnClientEvent:Connect(function(que, modelo, clave, origen, _hacia, _alcance, _puntos, segundo)
		if que ~= "Ability" or typeof(modelo) ~= "Instance" then
			return
		end
		local mio = modelo:GetAttribute("OwnerUserId") == player.UserId
		local cuerpo = Config.Mechas[tonumber(string.match(tostring(clave), "^F(%d+)_"))] -- «F3_5», dos mecas combinados: empieza el 3
		habilidad(if cuerpo then cuerpo.ability else clave, { mio = mio, posicion = origen })
		local def = Config.Abilities[clave]
		if mio and def and not segundo then -- y avisa cuando vuelve a estar lista, si sigues a bordo
			tanda += 1
			local esta = tanda
			task.delay(def.cooldown, function()
				if esta == tanda and player:GetAttribute("ConMecha") then
					play("meca_habil_lista")
				end
			end)
		end
	end)
end

-- Se llama cuando ya se sabe qué archivos han cargado (SoundController.preload).
function SonidoEventos.mecas()
	local carpeta = Shared:WaitForChild("Mecha", 10)
	local avisos = carpeta and carpeta:WaitForChild("MecaEventos", 10)
	local config = carpeta and carpeta:WaitForChild("MechaConfig", 10)
	if not avisos or not config then
		return
	end
	local MecaEventos, Config = require(avisos), require(config)
	local nombres = {}
	for nombre, dato in SonidoEventos.MECAS do
		if SoundController.propio(dato[1]) then
			MecaEventos.conectar(nombre, dato[2])
			table.insert(nombres, nombre)
		end
	end
	MecaEventos.atender("sonido", nombres)
	-- La subida a bordo y la fusión suenan con la función de MechaController, que lee Config.Sounds: aquí solo se le cambia
	-- el archivo, así que no suena dos veces. Lo pregunta cada vez, y así alterna las tomas. Del volumen elegido por el
	-- jugador se ocupa Audio.client, que mete en Efectos todo sonido sin grupo. Si alguno lleva ya su número, no se toca.
	for nombre, suyo in Config.Sounds do
		local propio = "mecha_" .. nombre
		if (suyo.id or 0) == 0 and SoundController.propio(propio) then
			Config.Sounds[nombre] = setmetatable({ id = 0, speed = 1, vary = 0.04, volume = Sonidos.TABLA[propio].capas[1][2] }, { __index = function(_, campo)
				return if campo == "fallback" then SoundController.toma(propio) or suyo.fallback else nil
			end })
		end
	end
	habilidades(Config)
end

function SonidoEventos.start()
	if not SoundController.hasSample("capa_quiebra") then
		return -- sin los archivos propios, cada cosa sigue con lo que ya tenía
	end
	task.spawn(escuchar, "CapaEventos", SonidoEventos.CAPAS)
	task.spawn(function()
		local carpeta = workspace:WaitForChild("BloquesSuerte", 60)
		if carpeta then
			carpeta.ChildAdded:Connect(function(roca)
				bloque(roca, true)
			end)
			for _, roca in carpeta:GetChildren() do
				bloque(roca, false)
			end
		end
	end)
end

return SonidoEventos
