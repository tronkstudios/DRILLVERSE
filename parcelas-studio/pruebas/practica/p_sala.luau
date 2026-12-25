-- La sala entera, con los módulos de verdad: entrar, luchar, salir y que no quede nada.
-- @con sala_comun.luau
local V, K = Vector3.new, Enum.KeyCode
local Practica, Eventos = CARGA("shared/Config/Practica"), CARGA("shared/PracticaEventos")
local gui = JUGADOR.PlayerGui
local tecla, toca = TECLA, TOCA
-- Todo lo que la sala no puede dejar cambiado.
local character, humanoid, root = PERSONAJE("AnimationConstraint", CFrame.new(10, 3, 20))
TALADRO(1)
PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode.UserChoice)
JUGADOR:SetAttribute("Spin", 12)
local otra = Instance.new("ScreenGui")
otra.Name, otra.Parent = "DrillverseHUD", gui
CARGA("client/Combat/VFX").start()
local Practicar = CARGA("client/Controllers/PracticaController")
PUERTA()
Practicar.start()
CORRE(7)
ES("con puerta en el mapa no hay botón en la pantalla", gui:FindFirstChild("PracticaEntrada") == nil)
local function cuenta(t) local n = 0 for _ in t do n += 1 end return n end
local function foto()
	return { conexiones = CONEXIONES, binds = cuenta(BINDS), mundo = #workspace:GetChildren(), pantallas = #gui:GetChildren(), andar = humanoid.WalkSpeed, girar = humanoid.AutoRotate,
		zoom = JUGADOR.CameraMinZoomDistance, tactil = JUGADOR.DevTouchCameraMode.Name, giro = JUGADOR:GetAttribute("Spin"), hud = otra.Enabled, cine = tostring(JUGADOR:GetAttribute("Cinematic")),
		dentro = tostring(JUGADOR:GetAttribute("EnPractica")), taladro = character:FindFirstChild("Taladro 1") ~= nil, etiquetas = cuenta(TAGS.PanelGrande), x = math.floor(root.Position.X + 0.5), y = math.floor(root.Position.Y + 0.5), z = math.floor(root.Position.Z + 0.5) }
end
local function igual(name, a, b)
	for k, v in a do
		ES(name .. ": " .. k .. " como estaba", v == b[k], tostring(b[k]) .. " y era " .. tostring(v))
	end
end
local sucesos = {}
for _, e in { "entra", "sale", "aviso", "golpe", "fallo", "carga", "guardia", "parada", "esquiva", "recibe", "habilidad", "rival_cae", "rival_vuelve" } do
	Eventos.conectar(e, function(info) sucesos[e] = (sucesos[e] or 0) + 1 sucesos[e .. "_ultimo"] = info sucesos[e .. "_hora"] = RELOJ end)
end
local limpio = foto()

------------------------------------------------------------------ ENTRAR
workspace.PracticaPuerta.Accion.PracticaEntrar.Triggered:Fire(JUGADOR)
ES("se entra por la puerta", Practicar.dentro(), AVISOS[#AVISOS])
ES("entrar dos veces no hace nada", Practicar.entra() == false)
local sala = workspace:FindFirstChild("PracticaCombate")
CENTRO = sala.Suelo.Position + V(0, 1, 0)
ES("a gran altura", CENTRO.Y > 300)
ES("de pie en la sala", math.abs(root.Position.Y - CENTRO.Y - 3) < 0.5, root.Position.Y - CENTRO.Y)
CORRE(1.2)
ES("el resto de la pantalla se aparta", otra.Enabled == false)
otra.Enabled = true
ES("y no vuelve a mitad", otra.Enabled == false)
ES("estás dentro", JUGADOR:GetAttribute("EnPractica") == true and JUGADOR:GetAttribute("Cinematic") == true)
ES("con el taladro en la mano", character:FindFirstChild("Taladro 1") ~= nil)
local piezas = 0
for _, d in sala:GetChildren() do if d:IsA("BasePart") then piezas += 1 ES("anclada y sin sombra " .. d.Name, d.Anchored and not d.CastShadow) end end
ES("menos de 60 piezas de sala", piezas < 60, piezas)
ES("nada de enemigos del mundo", cuenta(TAGS.DrillEnemy) == 0 and workspace:FindFirstChild("CombatEnemies") == nil)
ES("la cámara no se acerca demasiado", JUGADOR.CameraMinZoomDistance == Practica.CAMARA.zoom)
local hud = gui.PracticaCombate
local titulo, contador = hud.Paso.Titulo, hud.Paso.Cuenta
ES("primer paso", hud.Paso.Visible and titulo.Text == Practica.PASOS[1].titulo, titulo.Text)
local rival = nil
for _, m in sala:GetChildren() do if m:IsA("Model") then rival = m end end
ES("el rival está y tiene cartel", rival ~= nil and rival.Root:FindFirstChild("EnemyInfo") ~= nil)
local function lejos() return (Vector3.new(1, 0, 1) * (rival:GetPivot().Position - root.Position)).Magnitude end

------------------------------------------------------------------ LOS PASOS, CON EL TECLADO
local function acerca(distancia)
	CORRE(6, nil, function()
		local d = (rival:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
		humanoid.MoveDirection = if d.Magnitude > distancia then d.Unit else Vector3.zero
		return d.Magnitude <= distancia
	end)
	humanoid.MoveDirection = Vector3.zero
end
local tiro = hud:FindFirstChild("Seleccion", true)
CORRE(0.1)
ES("lejos, la barra dice «Acércate»", tiro.Text == "Acércate", tiro.Text)
acerca(9)
CORRE(0.1)
ES("cerca, «A tiro»", tiro.Text == "A tiro", tiro.Text)
local vida = rival:GetAttribute("HP")
toca(K.F)
CORRE(0.4)
ES("un golpe da y baja la vida", (sucesos.golpe or 0) == 1 and rival:GetAttribute("HP") < vida, sucesos.golpe)
toca(K.F) CORRE(0.4) toca(K.F) CORRE(0.7)
ES("tres golpes: el tercero es fuerte", sucesos.golpe == 3 and sucesos.golpe_ultimo.paso == 3, sucesos.golpe)
CORRE(1)
ES("segundo paso", titulo.Text == Practica.PASOS[2].titulo, titulo.Text)
-- Mantener y soltar.
local antes = sucesos.golpe
tecla(K.F, true)
CORRE(1.6)
ES("mantener carga", (sucesos.carga or 0) == 2 and sucesos.carga_ultimo.fase == "lista", sucesos.carga)
ES("cargando andas más despacio", humanoid.WalkSpeed < 10 and not humanoid.AutoRotate)
tecla(K.F, false)
CORRE(0.4)
ES("al soltar perfora y da", sucesos.carga_ultimo.fase == "suelta" and sucesos.golpe >= antes + 2 and sucesos.golpe_ultimo.fuerza > 2.5, sucesos.golpe_ultimo.fuerza)
CORRE(1)
ES("tercer paso: guardia", titulo.Text == Practica.PASOS[3].titulo, titulo.Text)
-- Guardia mantenida: bloquea dos.
tecla(K.C, true)
CORRE(0.1)
ES("en guardia", humanoid.WalkSpeed == Practica.GUARDIA.velocidad and sucesos.guardia_ultimo.activa)
CORRE(20, nil, function() return (sucesos.parada or 0) >= 2 end)
ES("la guardia para dos golpes sin moverte", (sucesos.parada or 0) >= 2 and not sucesos.recibe, sucesos.parada)
tecla(K.C, false)
CORRE(1)
ES("cuarto paso: parada", titulo.Text == Practica.PASOS[4].titulo, titulo.Text)
-- Parada: levantar la guardia justo antes. La hora la dice el aviso.
local perfecta = false
CORRE(30, nil, function()
	local a = sucesos.aviso_ultimo
	if a and not perfecta and RELOJ > sucesos.aviso_hora + a.dura - 0.1 and RELOJ < sucesos.aviso_hora + a.dura then
		tecla(K.C, true)
		CORRE(0.2)
		tecla(K.C, false)
		perfecta = sucesos.parada_ultimo.perfecta
	end
	return perfecta
end)
ES("levantarla justo a tiempo es una parada", perfecta)
ES("y deja al rival aturdido", rival:GetAttribute("State") == "Stagger", rival:GetAttribute("State"))
vida = rival:GetAttribute("HP")
CORRE(0.2)
toca(K.F)
CORRE(0.5)
ES("tras parar, contraataque", sucesos.golpe_ultimo.contra == true and vida - rival:GetAttribute("HP") >= 60, vida - rival:GetAttribute("HP"))
CORRE(1)
ES("quinto paso: esquiva", titulo.Text == Practica.PASOS[5].titulo, titulo.Text)
-- Esquivar dos pisotones.
local vistos, buenas = sucesos.aviso, 0
sucesos.recibe = nil
CORRE(40, nil, function()
	local a = sucesos.aviso_ultimo
	if sucesos.aviso > vistos and RELOJ > sucesos.aviso_hora + a.dura - 0.3 then
		vistos = sucesos.aviso
		ES("el pisotón avisa en naranja", a.imparable == true and a.forma == "circulo")
		toca(K.Q)
		CORRE(0.5)
		if sucesos.esquiva_ultimo.perfecta then buenas += 1 end
		return buenas >= 2
	end
	return false
end)
ES("dos esquivas perfectas sin recibir", buenas >= 2 and not sucesos.recibe, buenas)
CORRE(1)
ES("sexto paso: habilidad", titulo.Text == Practica.PASOS[6].titulo, titulo.Text)
CORRE(8)
acerca(9)
antes = sucesos.golpe
toca(K.R)
CORRE(1)
ES("la habilidad sale y da", sucesos.habilidad == 1 and sucesos.golpe > antes)
toca(K.R)
CORRE(0.5)
ES("y tiene recarga", sucesos.habilidad == 1)
ES("al acabar los pasos lo dice", titulo.Text == Practica.FIN.titulo, titulo.Text)

------------------------------------------------------------------ LIBRE: TODO MEZCLADO, SEIS MINUTOS
local azar, maximo, efectos, conexionesMax = 7, 0, 0, 0
local function al() azar = (azar * 16807) % 2147483647 return azar / 2147483647 end
local teclas = { K.F, K.F, K.F, K.C, K.Q, K.R, K.T, K.V }
local VFX = CARGA("client/Combat/VFX")
for vuelta = 1, 360 do
	local k = teclas[1 + math.floor(al() * #teclas)]
	local a = al() * 6.28
	humanoid.MoveDirection = if al() < 0.6 then V(math.cos(a), 0, math.sin(a)) else Vector3.zero
	toca(k, if al() < 0.3 then 0.9 else 0.06)
	CORRE(0.3 + al() * 0.7, 1 / 30)
	efectos = math.max(efectos, #VFX.folder():GetChildren())
	conexionesMax = math.max(conexionesMax, CONEXIONES)
	maximo = math.max(maximo, (V(1, 0, 1) * (root.Position - CENTRO)).Magnitude)
	if not Practicar.dentro() then break end
end
humanoid.MoveDirection = Vector3.zero
ES("sigue en marcha tras seis minutos", Practicar.dentro(), AVISOS[#AVISOS])
ES("nunca sales de la sala", maximo < Practica.SALA.limite + 3, maximo)
ES("el rival cae y vuelve", (sucesos.rival_cae or 0) >= 1 and (sucesos.rival_vuelve or 0) >= 1, sucesos.rival_cae)
ES("también te dan a ti", (sucesos.recibe or 0) >= 1)
ES("efectos vivos con tope (PC, con habilidades)", efectos <= 180, efectos) -- medidos, 161 en un instante con Golpe Sísmico
ES("sin acumular conexiones", conexionesMax < limpio.conexiones + 160, conexionesMax - limpio.conexiones)

------------------------------------------------------------------ SALIR
Practicar.sale()
CORRE(2)
local vibra = 0
for _, o in workspace:GetChildren() do if o.ClassName == "HapticEffect" then vibra += 1 end end
limpio.mundo += vibra -- RockFeel guarda sus dos vibraciones, como al picar
igual("al salir", limpio, foto())
ES("avisa de la salida", sucesos.sale == 1)
-- Tres veces más, con la guardia y la carga a medias.
for i = 1, 3 do
	toca(K.P) -- sin efecto: la tecla va por InputAction, que el doble no dispara
	ES("vuelve a entrar " .. i, Practicar.entra() == true, AVISOS[#AVISOS])
	CORRE(1.5)
	tecla(if i == 2 then K.C else K.F, true)
	CORRE(if i == 3 then 0.02 else 0.8)
	Practicar.sale()
	tecla(if i == 2 then K.C else K.F, false)
	CORRE(2)
	igual("vuelta " .. i, limpio, foto())
end

------------------------------------------------------------------ CORTES
-- Un viaje: ni te devuelve ni deja nada.
Practicar.entra()
CORRE(1)
character:PivotTo(CFrame.new(150, 3, 150))
CORRE(1)
ES("si viajas, la sala se cierra", not Practicar.dentro() and workspace:FindFirstChild("PracticaCombate") == nil)
ES("y te quedas donde has ido", math.abs(root.Position.X - 150) < 1, root.Position.X)
character:PivotTo(CFrame.new(10, 3, 20))
CORRE(0.5)
igual("tras un viaje", limpio, foto())
-- Si el suelo se cae bajo tus pies, te devuelve al centro.
Practicar.entra()
CORRE(1)
CENTRO = workspace.PracticaCombate.Suelo.Position + V(0, 1, 0)
character:PivotTo(CFrame.new(CENTRO + V(30, -9, 0)))
CORRE(0.1)
ES("una caída te devuelve al centro", Practicar.dentro() and (root.Position - CENTRO).Magnitude < 5, (root.Position - CENTRO).Magnitude)
-- Un fallo por dentro: avisa y te saca.
local avisos = #AVISOS
local anda = CARGA("shared/PracticaReglas").anda
CARGA("shared/PracticaReglas").anda = function() error("fallo de prueba") end
CORRE(0.2)
CARGA("shared/PracticaReglas").anda = anda
ES("un fallo te saca de la sala", not Practicar.dentro() and #AVISOS == avisos + 1, #AVISOS - avisos)
CORRE(2)
igual("tras un fallo", limpio, foto())
-- Morir dentro.
Practicar.entra()
CORRE(1)
JUGADOR.CharacterRemoving:Fire(character)
CORRE(0.2)
ES("al reaparecer no queda nada", not Practicar.dentro() and workspace:FindFirstChild("PracticaCombate") == nil and JUGADOR:GetAttribute("Cinematic") == nil)
-- Sin taladro, o en el aire, no se entra.
character, humanoid, root = PERSONAJE("Motor6D", CFrame.new(10, 3, 20))
for _, t in JUGADOR.Backpack:GetChildren() do t:Destroy() end
ES("sin taladro no se entra", Practicar.entra() == false and #DICHO == 1)
TALADRO(5)
humanoid.FloorMaterial = Enum.Material.Air
ES("en el aire no se entra", Practicar.entra() == false)
humanoid.FloorMaterial = Enum.Material.Plastic
JUGADOR:SetAttribute("MenuAbierto", true)
ES("con un menú abierto no se entra", Practicar.entra() == false)
JUGADOR:SetAttribute("MenuAbierto", nil)
JUGADOR:SetAttribute("PracticaCombate", true)
ES("el atributo también abre", Practicar.dentro() and JUGADOR:GetAttribute("PracticaCombate") == nil)
CORRE(1)
ES("la segunda vez, sin pasos", not gui.PracticaCombate.Paso.Visible)
Practicar.sale()
CORRE(1)
ES("los avisos son solo los provocados", #AVISOS == avisos + 1, table.concat(AVISOS, " / "))
RESUMEN()
