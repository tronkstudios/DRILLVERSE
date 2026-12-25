-- El enganche del meca de mina en MechaController, con su código real: en la mina no hay nada de titán (vida, volar,
-- fusión, poder, vapor, pisadas de cubos, cámara) y en el mundo gigante sigue como antes. Casi todos los casos usan un
-- doble de MecaMinaController que apunta lo que le llega; los de «de verdad» llevan los dos módulos reales juntos.
local V, C = Vector3.new, CFrame.new
rawset(Enum.RenderPriority.Camera, "Value", 200)
local nada = function() end

-- Los botones del banco no traen señales ni medidas: aquí se crean al pedirlas.
local SENALES = { InputBegan = true, InputEnded = true, InputChanged = true, Activated = true }
local antes = I.__index
I.__index = function(self, key)
	if SENALES[key] and rawget(self, "ClassName") ~= "UserInputService" then
		local s = newSignal()
		rawset(self, key, s)
		return s
	elseif key == "Emit" or key == "Clear" then
		return nada
	elseif key == "AbsoluteSize" then
		return Vector2.new(1200, 742)
	elseif key == "AbsolutePosition" then
		return Vector2.new(0, 0)
	end
	return antes(self, key)
end

local function dobleDeMina(W)
	local mina = { on = false, animados = 0, pisadas = 0, suya = false, estados = 0, llegan = 0 }
	W.mina = mina
	mina.start, mina.seVa = nada, nada
	function mina.llega() mina.llegan += 1 end
	function mina.tecla(input) return input.KeyCode == Enum.KeyCode.H and mina.manda() end
	function mina.estado(s) mina.estados += 1 mina.on = s.mounted == true and s.modo == "mina" end
	function mina.activo() return mina.on end
	function mina.manda() return mina.on or mina.suya end
	function mina.esMina(m) return m:GetAttribute("Modo") == "mina" end
	function mina.turno(_, _, dt) return dt end
	function mina.animar() mina.animados += 1 end
	function mina.pisada() mina.pisadas += 1 end
	W.STUBS["client/Controllers/MecaMinaController"] = mina
	W.STUBS["client/Controllers/MecaMinaPiloto"] = { sentar = function(si) table.insert(W.sentado, si) end }
end

-- Con el MecaMinaController real solo se dobla lo que pinta y suena.
local function alrededorDeMina(W)
	W.STUBS["client/Controllers/Effects"] = { setTarget = nada, impact = nada }
	W.STUBS["client/Controllers/SoundController"] = { hit = nada, play = nada }
	W.STUBS["client/Controllers/AvisoCentral"] = { mochila = function() return true end }
	W.STUBS["client/Controllers/FloatingNumbers"] = { myHit = nada, finish = nada }
	W.STUBS["client/Controllers/RockWearController"] = {
		topY = function(r) return r.Position.Y + r.Size.Y / 2 end, visual = function(r) return r end, jolt = nada,
	}
	W.STUBS["client/Controllers/HudLayout"] = {
		windowOpen = function() return false end, menuOpen = function() return false end, compact = function() return false end, Changed = { Connect = nada },
	}
	W.STUBS["client/Controllers/UiKit"] = {
		COLORS = { purple = 1, grey = 2, orange = 3, ink = 4 },
		button = function(parent, props)
			local b = Instance.new("TextButton", parent)
			b.Name = props.Name
			return { frame = b, setText = nada, setColor = nada }
		end,
	}
	W.camera.Focus = C(0, 9, 0)
	W.camera.WorldToViewportPoint = function(_, p) local x, y = W.screen(p) return V(x, y, 10) end
end

local function mundo(opts)
	opts = opts or {}
	local W = H.client({ position = V(0, 8, 0) })
	W.input.GamepadConnected = newSignal()
	W.service("Debris").AddItem = nada
	W.service("TweenService").Create = function() return { Play = nada, Cancel = nada, Pause = nada, Completed = newSignal() } end
	W.sentado, W.abierto, W.pedidos = {}, {}, {}
	if opts.real then alrededorDeMina(W) else dobleDeMina(W) end
	W.STUBS["client/Controllers/HangarController"] = { abrir = function(desde) table.insert(W.abierto, desde) return true end }
	if opts.combate ~= nil then
		SOURCES["shared/Config/Combate"] = "return {}"
		W.STUBS["shared/Config/Combate"] = { ON = opts.combate }
	else
		SOURCES["shared/Config/Combate"] = nil
	end
	local remotos = Instance.new("Folder", W.service("ReplicatedStorage"))
	remotos.Name = "MechaRemotes"
	for _, n in { "Action", "Event" } do
		local r = Instance.new("RemoteEvent", remotos)
		r.Name = n
		function r:FireServer(...) table.insert(W.pedidos, table.pack(...)) end
	end
	function W.evento(...) remotos:FindFirstChild("Event").OnClientEvent:Fire(...) end
	function W.pide(accion)
		local n = 0
		for _, p in W.pedidos do if p[1] == accion then n += 1 end end
		return n
	end
	W.player.CameraMinZoomDistance, W.player.CameraMaxZoomDistance = 0.5, 128
	W.player.Character.Humanoid.CameraOffset = V(0, 0, 0)
	W.player.Character.Humanoid.RigType = Enum.HumanoidRigType.R15
	W.mecha = W.require("client/Controllers/MechaController")
	W.mecha.start()
	H.run(0.3)
	local gui = W.gui:FindFirstChild("MechaHud")
	-- ¿Se ve el botón o el cartel que lleva ese texto?
	function W.ve(texto)
		for _, d in gui:GetDescendants() do
			if type(rawget(d, "Text")) == "string" and rawget(d, "Text"):find(texto, 1, true) then
				local x = d
				while x and x ~= gui do
					if x.Visible == false then return false end
					x = x.Parent
				end
				return true
			end
		end
		return false
	end
	-- La pulsación entra por UserInputService, como en la partida.
	function W.tecla(k)
		W.input.InputBegan:Fire({ KeyCode = Enum.KeyCode[k], UserInputType = if k:sub(1, 6) == "Button" then Enum.UserInputType.Gamepad1 else Enum.UserInputType.Keyboard, Position = V(0, 0, 0) }, false)
	end
	return W
end
local TITAN = { mounted = true, modo = "titan", unlocked = true, canFly = true, hp = 50, maxHp = 100, power = 10, mechaName = "Titán" }
local MINA = { mounted = true, modo = "mina", unlocked = true, canFly = false, hp = 0, maxHp = 0, power = 10, mechaName = "Chatarrero" }

-- Un meca con las dos caderas y la base, lo justo para stepRigs.
local function meca(W, modo)
	local m = Instance.new("Model")
	local base = Instance.new("Part", m)
	base.Name, base.Size, base.CFrame = "Base", V(3, 0.4, 3), C(0, 0.2, 0)
	base.AssemblyLinearVelocity = V(0, 0, 0)
	rawset(m, "PrimaryPart", base)
	for _, n in { "HipL", "HipR", "Waist", "DrillSpin" } do
		local j = Instance.new("Motor6D", base)
		j.Name = n
		rawset(j, "C0", C(0, 4, 0))
	end
	local tobera = Instance.new("Part", m)
	tobera.Name, tobera.Size, tobera.CFrame = "Nozzle", V(1, 1, 1), C(0, 7, 3)
	m:SetAttribute("OwnerUserId", W.player.UserId)
	m:SetAttribute("Scale", if modo then 0.5 else 1)
	m:SetAttribute("Height", if modo then 11.5 else 25)
	m:SetAttribute("Aura", true)
	m:SetAttribute("Modo", modo)
	m.Parent = W.workspace
	m:AddTag("Mecha")
	return m, base
end
-- Cubos sueltos que ha soltado la animación (vapor, aura, pisadas).
local function cubos(W)
	local n = 0
	for _, d in W.workspace:GetChildren() do if d:IsA("BasePart") then n += 1 end end
	return n
end

H.case("de verdad: H y L3 por InputBegan piden subir una sola vez, y guardar igual", function()
	for _, k in { "H", "ButtonL3" } do
		local W = mundo({ real = true })
		W.player:SetAttribute("MecaEquipado", 1)
		W.evento("State", { mounted = false, unlocked = true, canFly = false })
		H.run(0.2)
		W.tecla(k)
		H.eq(W.pide("Call"), 1, k .. ": subir")
		H.run(1)
		W.evento("State", MINA)
		H.run(0.2)
		W.tecla(k)
		H.eq(W.pide("Call"), 2, k .. ": guardar")
		H.run(1)
		W.player:SetAttribute("VentanaCentro", true)
		W.tecla(k)
		H.eq(W.pide("Call"), 2, k .. ": con una ventana abierta, nada")
		W.player:SetAttribute("VentanaCentro", nil)
		W.evento("State", { mounted = false })
		W.player:SetAttribute("MecaEquipado", nil)
		H.run(1)
		W.tecla(k)
		H.eq(W.pide("Call"), 2, k .. ": sin meca, nada")
	end
end)

H.case("de verdad: titán con los dos módulos; la H guarda una vez y el de mina no se mete", function()
	local W = mundo({ real = true })
	W.player:SetAttribute("MecaEquipado", 1)
	meca(W, nil)
	W.evento("State", TITAN)
	H.run(0.5)
	H.eq(W.player.CameraMaxZoomDistance, 150, "cámara del titán")
	W.tecla("H")
	H.eq(W.pide("Call"), 1, "H")
	W.press("raton", 600, 400)
	H.run(0.5)
	H.eq(W.pide("Picar"), 0, "no pica como un meca de mina")
	W.evento("State", { mounted = false, unlocked = true })
	H.run(2)
	H.eq(W.player.CameraMaxZoomDistance, 128, "cámara al bajar")
end)

H.case("estados de titán, mina y a pie: cada uno enseña lo suyo", function()
	local W = mundo()
	W.evento("State", TITAN)
	H.run(0.3)
	H.eq(W.ve("PODER"), true, "vida en el titán")
	H.eq(W.ve("VOLAR"), true, "volar en el titán")
	H.eq(W.ve("GUARDAR"), true, "guardar en el titán")
	H.eq(W.player:GetAttribute("ConMecha"), true, "ConMecha")
	W.evento("State", { mounted = false, unlocked = true })
	H.run(0.3)
	H.eq(W.player:GetAttribute("ConMecha"), nil, "ConMecha a pie")
	W.evento("State", MINA)
	H.run(0.3)
	for _, texto in { "PODER", "VOLAR", "GUARDAR", "FUSIÓN" } do H.eq(W.ve(texto), false, texto .. " en la mina") end
	H.eq(W.player:GetAttribute("ConMecha"), true, "ConMecha en la mina")
	H.truthy(W.mina.estados >= 3, "el módulo de mina recibe los estados")
end)

H.case("sentarse: en el titán lo pide este módulo; en la mina, el suyo", function()
	local W = mundo()
	W.evento("State", MINA)
	W.evento("State", { mounted = false })
	H.run(0.1)
	H.eq(#W.sentado, 0, "en la mina")
	W.evento("State", TITAN)
	W.evento("State", { mounted = false })
	H.run(0.1)
	H.eq(#W.sentado, 2, "en el titán")
	H.eq(W.sentado[1], true, "se sienta")
	H.eq(W.sentado[2], false, "se levanta")
end)

H.case("cámara: la del titán se pone y se quita; en la mina no la toca, ni a pie si la mueve otro", function()
	local W = mundo()
	meca(W, nil)
	local humanoid = W.player.Character.Humanoid
	W.evento("State", TITAN)
	H.run(0.5)
	H.eq(W.player.CameraMaxZoomDistance, 150, "lejos en el titán")
	H.near(humanoid.CameraOffset.Y, 3, 0.5, "desplazamiento en el titán")
	W.evento("State", { mounted = false })
	H.run(0.5)
	H.eq(W.player.CameraMaxZoomDistance, 128, "vuelve")
	H.near(humanoid.CameraOffset.Magnitude, 0, 1e-6, "sin desplazamiento")
	humanoid.CameraOffset = V(0, 0.7, 0)
	H.run(0.3)
	H.eq(humanoid.CameraOffset.Y, 0.7, "a pie no borra lo de otro")
	W.evento("State", MINA)
	H.run(0.5)
	H.eq(W.player.CameraMaxZoomDistance, 128, "zoom en la mina")
	H.eq(humanoid.CameraOffset.Y, 0.7, "desplazamiento en la mina")
	-- De titán a mina sin bajarse: primero devuelve lo suyo.
	W.evento("State", TITAN)
	H.run(0.3)
	W.evento("State", MINA)
	H.eq(W.player.CameraMaxZoomDistance, 128, "de titán a mina")
end)

H.case("animación: el de mina pasa por su módulo y no suelta cubos", function()
	local W = mundo()
	local _, base = meca(W, "mina")
	W.evento("State", MINA)
	H.run(0.2)
	local habia = cubos(W)
	H.run(8)
	H.eq(cubos(W), habia, "parado: ni vapor ni aura")
	base.AssemblyLinearVelocity = V(0, 0, -18)
	H.run(3)
	H.eq(cubos(W), habia, "andando")
	H.truthy(W.mina.pisadas > 2, "avisa de las pisadas: " .. W.mina.pisadas)
	H.truthy(W.mina.animados > 200, "se anima")
end)

H.case("animación del titán: conserva su aura y no pasa por el módulo de mina", function()
	local T = mundo()
	meca(T, nil)
	T.evento("State", TITAN)
	local habia = cubos(T)
	H.run(1)
	H.truthy(cubos(T) > habia, "el titán conserva su aura")
	H.eq(T.mina.animados, 0, "y no pasa por el módulo de mina")
end)

H.case("teclas: en la mina ni volar, ni fusión, ni poder, ni llamada doble; en el titán, como siempre", function()
	local W = mundo()
	W.evento("State", MINA)
	H.run(0.1)
	for _, k in { "G", "B", "R", "H", "ButtonL1", "ButtonR1", "ButtonL2", "ButtonX", "ButtonL3" } do W.tecla(k) end
	for _, accion in { "Fly", "Combine", "Ability", "Call" } do H.eq(W.pide(accion), 0, accion .. " en la mina") end
	W.evento("State", TITAN)
	H.run(0.1)
	W.tecla("G")
	W.tecla("H")
	H.eq(W.pide("Fly"), 1, "volar en el titán")
	H.eq(W.pide("Call"), 1, "guardar el titán con H")
	W.evento("State", { mounted = false, unlocked = true, canFly = true })
	W.mina.suya = true
	W.tecla("H")
	H.eq(W.pide("Call"), 1, "a pie en la mina, la H no se pide dos veces")
end)

H.case("puntería del titán: ratón con ScreenPointToRay y R2 en el centro exacto, sin mezclar", function()
	local W = mundo()
	local usados = {}
	local bueno = W.camera.ScreenPointToRay
	rawset(W.camera, "ScreenPointToRay", function(self, x, y) table.insert(usados, { "Screen", x, y }) return bueno(self, x, y) end)
	rawset(W.camera, "ViewportPointToRay", function(self, x, y) table.insert(usados, { "Viewport", x, y }) return bueno(self, x, y) end)
	local montana = Instance.new("Model", W.workspace)
	W.part({ name = "Roca", size = V(30, 30, 10), at = V(0, 3, -30), parent = montana })
	rawset(montana, "WorldPivot", C(0, 3, -30))
	montana:AddTag("MechaTarget")
	W.evento("State", TITAN)
	local x, y = W.screen(V(0, 3, -25))
	local raton = W.press("raton", x, y)
	H.run(0.5)
	H.truthy(W.pide("Drill") > 0, "taladra con el ratón")
	H.eq(usados[#usados][1], "Screen", "ratón")
	W.release(raton)
	table.clear(usados)
	W.press("mando")
	H.run(0.2)
	H.eq(usados[#usados][1], "Viewport", "mando")
	H.eq(usados[#usados][2], 600, "centro X")
	H.eq(usados[#usados][3], 400, "centro Y")
	W.evento("State", MINA)
	H.run(0.1)
	table.clear(usados)
	W.press("raton", x, y)
	local habia = W.pide("Drill")
	H.run(0.5)
	H.eq(#usados, 0, "en la mina no lanza rayos")
	H.eq(W.pide("Drill"), habia, "ni taladra como un titán")
end)

H.case("combate en pausa: ni enemigos ni pilotos, montado o a pie; con Config/Combate.ON sí", function()
	for _, caso in { { nil, 0 }, { false, 0 }, { true, 1 } } do
		local que = "Combate.ON = " .. tostring(caso[1])
		local W = mundo({ combate = caso[1] })
		local enemigo = Instance.new("Model", W.workspace)
		W.part({ name = "Cuerpo", size = V(20, 20, 10), at = V(0, 3, -30), parent = enemigo })
		rawset(enemigo, "WorldPivot", C(0, 3, -30))
		enemigo:AddTag("MechaEnemy")
		W.evento("State", TITAN)
		local x, y = W.screen(V(0, 3, -25))
		W.press("raton", x, y)
		H.run(0.2)
		H.eq(math.min(W.pide("Attack"), 1), caso[2], "titán contra enemigo, " .. que)
		-- A pie, contra un piloto que ha saltado de su mecha.
		local P = mundo({ combate = caso[1] })
		local piloto = Instance.new("Model", P.workspace)
		P.part({ name = "Cuerpo", size = V(4, 6, 4), at = V(0, 3, -9), parent = piloto })
		rawset(piloto, "WorldPivot", C(0, 3, -9))
		piloto:AddTag("MechaPilot")
		P.evento("State", { mounted = false, unlocked = true })
		x, y = P.screen(V(0, 3, -7))
		P.press("raton", x, y)
		H.run(0.2)
		H.eq(math.min(P.pide("Attack"), 1), caso[2], "a pie contra un piloto, " .. que)
	end
	SOURCES["shared/Config/Combate"] = nil
end)

H.case("la tienda de mecas abre la ventana del hangar", function()
	local W = mundo()
	W.mecha.openShop()
	W.evento("OpenShop")
	H.eq(#W.abierto, 2, "veces que se abre")
end)

H.finish("Enganche con MechaController")
