-- La pantalla en la que se taladra la Geoda Mecánica. El premio ya está sorteado, cobrado y guardado:
-- aquí solo se enseña. La llama GachaController (capa vacía a pantalla completa):
--   GeodaEscena(capa, run, result, seen, close, recovered)
--     run       = { alive, skip }: alive = false la corta; skip = true va directa al premio
--     result    = lo que manda GachaService: { kind = "boost" | "miner" | "combat", id, chance, new, where, swap, forced... }
--     seen()    = se llama una vez, al leerse el premio; close() = el jugador ha terminado
--     recovered = quedó sin ver en otra sesión: se enseña directamente
--
--   1. Baja el taladro y la piedra se agrieta a golpes. Cada grieta dura lo mismo y es igual en todas las
--      geodas; lo que cambia es cuántas aguanta, según el premio DE VERDAD (tabla CRACKS). Si tarda
--      más, es mejor. No hay grietas de adorno, amagos ni nada que se quede «a punto».
--   2. Mejora: se abre y flota la mejora. Minirrobot: sale, se planta en la peana y enseña cómo trabaja.
--      Legendario y mítico salen en silueta y cogen color mientras acaba su melodía.
--   3. ayudante especial: dos ojos dentro de la piedra, tres golpes, la revienta con esquirlas y una onda,
--      cae con peso y pelea al aire; su nombre llega con la última nota.
-- Con movimiento reducido sale directamente el premio, quieto y con toda la información.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Brainbots = require(Shared.Config.Brainbots)
local BrainbotModels = require(Shared.BrainbotModels)
local Firmas = require(Shared.Firmas)
local Gacha = require(Shared.Config.Gacha)
local Geo = require(Shared.GeodaModelo)
local Talla = require(Shared.Talla)
local LuckyBlock = require(Shared.Config.LuckyBlock)
local Miners = require(Shared.Config.Miners)
local GeodaLuz = require(script.Parent.GeodaLuz)
local EscenaRobot = require(script.Parent.EscenaRobot)
local Motion = require(script.Parent.Motion)
local RockFeel = require(script.Parent.RockFeel)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local WHITE, GOLD, GREY = Color3.new(1, 1, 1), RGB(255, 214, 90), RGB(196, 210, 226)
local CENTER = Enum.TextXAlignment.Center

------------------------------------------------------------------ AJUSTES
-- Grietas que aguanta la piedra. El orden de menos a más es el de lo que vale el premio.
local CRACKS = { boost = 2, miner = { 3, 3, 3, 4, 5, 5 }, combat = 6 } -- miner: por orden de rareza
local DESCEND = 0.35 -- s que tarda en bajar el taladro
local BEAT = 0.3     -- s por grieta, siempre
local SINK = 0.13    -- studs que entra la broca con cada una
local OPEN = 0.35    -- s que tarda en salir lo de dentro
-- De que se abre a que se lee el nombre: la melodía de legendario y mítico acaba con él.
local RESOLVE = { [5] = 0.77, [6] = 0.98 }
local RESOLVE_RAINBOW = 0.32
local COMBAT = { eyes = 0.43, blow = 0.20, blows = 3, jump = 0.53, pose = 0.95, early = 0.15 } -- early: la música entra antes de caer
local FLOOR = -Geo.RADIUS -- lo alto de la peana
local ROBOT, FIGHTER = 3.5, 4.4 -- studs
local EYE = CFrame.lookAt(V(2.2, 2.2, -12.6), V(0, 1, 0)) -- caben la piedra y el taladro
local CLOSE = CFrame.lookAt(V(1.9, 1.3, -10.9), V(0, 0.05, 0)) -- y luego se acerca al premio

------------------------------------------------------------------ SONIDO
-- GeodaSound es del hilo de audio. Sin él (copias donde aún no está) valen los sonidos de picar.
local Sound = {}
do
	local module = script.Parent:FindFirstChild("GeodaSound")
	local ok, real = pcall(function()
		return module and require(module)
	end)
	if ok and real then
		Sound = real
	else
		local play = SoundController.play
		function Sound.start() play("crack_stone", nil, 0.85, 0.6) end
		function Sound.crack(n) play("crack_stone", nil, 1.05 - n * 0.03, 0.8) end
		function Sound.stop() end
		function Sound.open(_, robotId)
			play("break_stone")
			if robotId then
				play(Firmas.forRobot(robotId))
			end
		end
		function Sound.combat(step) play(({ ojos = "streak", golpe = "crack_stone", estallido = "break_stone", pose = "streak_big" })[step]) end
	end
end

------------------------------------------------------------------ PREMIOS
local function smooth(u)
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Una mejora de 60 s (o tuercas si ya no cabe): se mueve como un actor, pero solo flota y gira.
local function boostActor(result)
	local model = Instance.new("Model")
	model.WorldPivot = C()
	if result.nuts then
		Talla.shape(model,"Tuerca","Aro",V(3.21,3.21,1.15),C(),GOLD)
		for j=0,5 do
			local turn=A(0,0,j*math.pi/3)
			Talla.shape(model,"Reborde","Bisel",V(1.58,.63,1.19),turn*C(0,1.26,0),RGB(239,151,35))
		end
		Talla.shape(model,"Reflejo","Aro",V(2.22,2.22,.092),C(0,0,-.565),RGB(255,230,136))
	elseif result.id == "speed" then
		local speed=Geo.drill(model,C(0,-1.92,0),RGB(251,77,45))
		speed:PivotTo(C(0,-1.70,0)*A(.16,.3,.22))
		for _,x in {-1,1} do
			Talla.shape(model,"Estela","Cristal",V(.41,2.1,.42),C(x*1.35,-.2,0)*A(0,0,x*.25),GOLD,Enum.Material.Neon)
		end
	else -- racimo de minerales
		for i, spec in { { 0, 0.2, 2.5, 0 }, { -0.75, -0.25, 1.7, 0.45 }, { 0.75, -0.2, 1.8, -0.42 }, { 0.2, -0.45, 1.3, -0.15 } } do
			local tint = ({ RGB(80, 230, 255), RGB(180, 120, 255), RGB(120, 240, 150), RGB(255, 160, 210) })[i]
			local at = C(spec[1], spec[2], if i == 4 then -0.7 else 0) * A(0, i, spec[4])
			Talla.shape(model, "Cristal", "Cristal", V(.97, spec[3]*1.18, .99), at, tint)
			Talla.shape(model, "Reflejo", "Cristal", V(.22,.62,.22),at * C(0,spec[3]*.27,-.32),tint:Lerp(WHITE,.58),Enum.Material.Neon)
		end
		Talla.shape(model, "Roca", "Roca", V(2.8, .91, 1.9), C(0, -1.25, 0), RGB(84, 66, 130))
	end
	return { model = model }
end

-- Los dos guanteletes se mueven por separado. El modelo comparte su rig con el de la mina.
local function fighterActor(def)
	return EscenaRobot.new(BrainbotModels.build(def, false, true), FIGHTER)
end

-- Qué se enseña: { actor, order, name, tint, detail, ring }
local function describe(result)
	if result.kind == "combat" then
		local def = assert(Brainbots.byId[result.id], "ayudante especial desconocido")
		return { fighter = true, cracks = CRACKS.combat, name = def.name, tint = GOLD, detail = if result.working then "¡Ya trabaja en tu mejor mina!" else "Ayudante especial · Elige el relevo en el taller", make = function()
			return fighterActor(def)
		end }
	elseif result.kind == "boost" then
		local boost = LuckyBlock.BOOSTS[result.id]
		return {
			boost = true, cracks = CRACKS.boost, tint = GOLD, name = if result.nuts then "+" .. result.nuts .. " tuercas" else boost.name,
			detail = if result.nuts then boost.name .. " ya está al máximo" else boost.short .. " · " .. (result.seconds or 60) .. " segundos más",
			make = function()
				return boostActor(result)
			end,
		}
	end
	local def = assert(Miners.byId[result.id], "robot desconocido")
	local rarity = Miners.RARITY[def.rarity]
	local mutation = def.mutation and Miners.MUTATIONS[def.mutation]
	return {
		robot = def.id, order = rarity.order, cracks = CRACKS.miner[rarity.order], name = def.name, tint = if mutation then mutation.color else rarity.color,
		resolve = if RESOLVE[rarity.order] then RESOLVE[rarity.order] + (if def.mutation == "A" then RESOLVE_RAINBOW else 0) else OPEN,
		detail = string.rep("★", rarity.order) .. " " .. rarity.name .. (if mutation then " " .. mutation.name else "") .. (if result.where == "miners" then " · Ya está trabajando" else " · En tu almacén"),
		make = function()
			return EscenaRobot.new(def.id, ROBOT)
		end,
	}
end

------------------------------------------------------------------ LA ESCENA
return function(layer, run, result, seen, close, recovered)
	local prize = describe(result)
	local calm = Ui.reducedMotion() or recovered == true
	local finished = false

	-- Todo se coloca desde abajo en píxeles: en un móvil tumbado el botón sigue siendo de dedo.
	local function line(props, text, tint)
		props.TextXAlignment, props.Text, props.TextColor3, props.ZIndex = CENTER, text, tint, 5
		return Ui.text(layer, props)
	end
	local title = line({ Name = "Titulo", Position = UDim2.new(0.05, 0, 0, 8), Size = UDim2.new(0.9, 0, 0.11, 0) }, "Taladrando…", Geo.LIGHT)
	local detail = line({ Name = "Detalle", Position = UDim2.new(0.03, 0, 1, -122), Size = UDim2.new(0.94, 0, 0, 26) }, "", WHITE)
	local odds = line({ Name = "Probabilidad", Position = UDim2.new(0.03, 0, 1, -95), Size = UDim2.new(0.94, 0, 0, 20) }, "", GREY)
	local view = Ui.make("ViewportFrame", layer, {
		Name = "Vista", Position = UDim2.fromScale(0, 0.1), Size = UDim2.new(1, 0, 0.9, -126), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3,
		Ambient = RGB(150, 146, 184), LightColor = RGB(255, 244, 224), LightDirection = V(-0.6, -1.2, 1),
	})
	local camera = Ui.make("Camera", view, { FieldOfView = 36, CFrame = EYE })
	view.CurrentCamera = camera
	local fx = GeodaLuz(layer,view,title,detail,odds,calm)
	local button, label = Ui.button(layer, { Name = "Seguir", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(220, 50), BackgroundColor3 = Ui.COLORS.blue, ZIndex = 6 }, nil, function()
		if finished then
			close()
		else
			run.skip = true
		end
	end)
	label.Text, label.ZIndex = "Saltar", 7
	local function fitButton()
		local h=layer.AbsoluteSize.Y
		button.Size=UDim2.fromOffset(math.clamp(layer.AbsoluteSize.X*.48,152,290),math.clamp(h*.085,44,68))
		button.Position=UDim2.new(.5,0,1,-math.clamp(h*.024,6,24))
	end
	fitButton()
	local resize=layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitButton)
	button.Destroying:Once(function() resize:Disconnect() end)
	local cover = layer:FindFirstChild("Saltar") -- el fondo: tocar en cualquier sitio también salta
	if cover and cover:IsA("GuiButton") then
		cover.Activated:Connect(function()
			run.skip = true
		end)
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = button
	end

	-- Peana, piedra y taladro
	for i, spec in { { 0.5, 4.4, RGB(38, 34, 54) }, { 0.16, 4.7, Geo.LIGHT } } do
		local disc = Geo.part(view, "Peana", V(spec[1], spec[2], spec[2]), C(0, FLOOR - 0.36 + i * 0.1, 0) * A(0, 0, math.rad(90)), spec[3], i == 2)
		disc.Shape = Enum.PartType.Cylinder
	end
	local drawn, actor = pcall(prize.make)
	if not drawn then -- si su modelo falla, el premio se anuncia y se da por visto igual: ya está entregado
		warn("[GeodaEscena]", result.id, actor)
		actor = EscenaRobot.new(Instance.new("Model"), ROBOT)
	end
	local rock, drill, pieces, top = nil, nil, {}, 0
	local strain = 0 -- cuánto se ha abierto la corteza, en studs
	local function hold(part) -- cada trozo recuerda su sitio y hacia dónde saldría
		local at = part.CFrame.Position
		table.insert(pieces, { part = part, rest = part.CFrame, out = if at.Magnitude > 0.1 then at.Unit else V(0, 1, 0) })
	end
	local function placeRock(shake)
		for _, item in pieces do
			item.part.CFrame = shake * (item.rest + item.out * strain)
		end
	end

	-- time segundos de step(avance 0..1, dt); se corta al saltar o al cerrar.
	local flying, flown, burst = false, 0, nil
	local function fly(dt) -- esquirlas: salen, caen y se apagan
		if not flying then
			return
		end
		flown += dt
		for _, item in pieces do
			local go = item.out * burst.speed * item.push * flown - V(0, 9 * flown * flown, 0)
			item.part.CFrame = (item.rest + go) * A(flown * 7 * item.push, flown * 5, 0)
			item.part.Transparency = math.clamp((flown - burst.time * 0.45) / (burst.time * 0.55), 0, 1)
		end
		if flown >= burst.time then
			flying = false
			rock:Destroy()
			rock = nil
		end
	end
	local function during(time, step)
		local clock = 0
		while run.alive and not run.skip and not calm and clock < time do
			local dt = task.wait()
			clock += dt
			fly(dt)
			fx.step(dt)
			step(math.min(clock / time, 1), dt)
		end
		return run.alive and not run.skip and not calm
	end
	local function shatter(speed, time, rainbow)
		fx.prize(prize.tint,prize.fighter,false)
		if not rainbow then
			TweenService:Create(camera,TweenInfo.new(.43,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{CFrame=CLOSE}):Play()
		end
		flying, flown, burst = true, 0, { speed = speed, time = time }
		for i, item in pieces do
			item.push = 0.7 + (i * 0.37) % 0.6
			if item.part.Name == "Corteza" then -- las losas se parten: esquirlas que dejan ver lo de dentro
				item.part.Size *= 0.55
			elseif item.part.Name == "Nucleo" then -- ya no hace falta y taparía la cara
				item.part.Size *= 0.2
			end
			if rainbow and item.part.Name == "Corteza" then
				item.part.Color = Color3.fromHSV(i / #pieces, 0.65, 1)
			end
		end
	end
	local function wave(size, time, thick) -- la onda: un aro que se abre
		local ring = Ui.make("Frame", layer, { Name = "Onda", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.1, 0.1), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, ZIndex = 2 })
		Ui.make("UICorner", ring, { CornerRadius = UDim.new(1, 0) })
		local edge = Ui.make("UIStroke", ring, { Thickness = thick, Color = prize.tint })
		local info = TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(ring, info, { Size = UDim2.fromScale(size, size) }):Play()
		TweenService:Create(edge, info, { Transparency = 1 }):Play()
		task.delay(time, ring.Destroy, ring)
	end

	-- Dónde se pone cada premio
	local hover = if actor.flyer then 0.45 else 0
	local function stand(lift, angle, pose, dt)
		if prize.boost then
			actor.model:PivotTo(C(0, 0.1 + lift, 0) * A(0, angle, 0))
		else
			actor:place(C(0, FLOOR + hover + lift, 0) * A(0, angle, 0), pose, dt)
		end
	end
	local sang = false
	local function sing() -- lo que suena al abrirse, una sola vez aunque se salte
		if sang then
			return
		end
		sang = true
		if prize.fighter then
			Sound.combat("pose")
		else
			Sound.open(if prize.boost then "mejora" else "trabajo", prize.robot)
		end
	end
	-- Perfil a tres cuartos. La punta de la broca no oculta los ojos al descansar.
	local FACE = math.rad(if prize.fighter then -29 else -15)

	------------------------------------------------ 1. Taladrar
	if not calm then
		rock = Geo.build(view, C())
		for _, part in rock:GetChildren() do
			hold(part)
		end
		top = Geo.surface(rock, V(0, 1, 0))
		drill = Geo.drill(view, C(0, top + 3, 0), RGB(255, 124, 39))
		local turn = 0
		Sound.start()
		local go = during(DESCEND, function(u, dt)
			turn += dt * 14
			Geo.spin(drill, C(0, top + 3 * (1 - u * u), 0), turn)
		end)
		for n = 1, prize.cracks do
			if not go then
				break
			end
			Sound.crack(n)
			fx.strike(Geo.LIGHT,.58)
			RockFeel.haptic("hit")
			local lines = Geo.crack(rock, n)
			for _, part in lines do
				hold(part)
			end
			go = during(BEAT, function(u, dt)
				turn += dt * 34
				local kick = (1 - u) ^ 2
				Geo.spin(drill, C(0.03 * math.sin(u * 60) * kick, top - SINK * (n - 1 + smooth(u * 3)) + 0.12 * math.sin(math.pi * u), 0), turn)
				placeRock(A(0, 0, 0.035 * math.sin(u * 40) * kick) * C(0, -0.05 * kick, 0))
				for i, part in lines do -- la grieta corre hacia abajo
					part.Transparency = if u * 1.8 >= i / #lines then 0 else 1
				end
			end)
		end
		if drill then
			drill:Destroy()
		end
		if not run.alive then
			Sound.stop()
			return
		end
	end

	------------------------------------------------ 2. Se abre
	local shown = calm or run.skip
	if not shown and prize.fighter then
		-- Solo aquí hay ojos y golpes: los hay porque el robot está dentro de verdad.
		title.Text = "¡Algo empuja desde dentro!"
		Sound.combat("ojos")
		local eyes = {}
		for _, side in { -1, 1 } do
			local out = Geo.toward(side * 0.27, 0.12)
			local at = out * (Geo.surface(rock, out) + 0.06)
			local eye = Geo.part(rock, "Ojo", V(0.62, 0.3, 0.14), CFrame.lookAt(at, at + out) * A(0, 0, side * 0.24), GOLD, true)
			hold(eye)
			table.insert(eyes, eye)
		end
		local go = during(COMBAT.eyes, function(u)
			for _, eye in eyes do -- se encienden y parpadean una vez
				eye.Transparency = if u < 0.12 or (u > 0.6 and u < 0.72) then 1 else 0
			end
			placeRock(CFrame.identity)
			camera.CFrame=EYE:Lerp(CLOSE,smooth(u)*.72)
		end)
		for beat = 1, COMBAT.blows do
			if not go then
				break
			end
			Sound.combat("golpe")
			RockFeel.haptic("hit")
			local from = strain
			local side = if beat%2==1 then 1 else -1
			fx.strike(if beat==2 then RGB(255,123,72) else GOLD,.98)
			go = during(COMBAT.blow, function(u)
				strain = from + 0.13 * math.sin(math.pi / 2 * math.min(u * 2.5, 1))
				local shock=math.sin(math.pi*math.min(u*1.55,1))*(1-u)
				placeRock(C(side*.32*shock,.22*shock,-.21*shock)*A(.055*shock,0,side*.094*shock))
				camera.CFrame=EYE:Lerp(CLOSE,.72+.08*(beat-1+u))*C(0,.05*shock,.20*shock)
			end)
		end
		if go then
			Sound.combat("estallido")
			RockFeel.haptic("break")
			wave(2.4, 0.6, 9)
			if RockFeel.tryFlash() then
				local flash = Ui.make("Frame", layer, { Name = "Destello", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 4 })
				TweenService:Create(flash, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play()
				task.delay(0.24, flash.Destroy, flash)
			end
			shatter(12, 0.85, true)
			actor:light(0)
			actor:eyes("on")
			actor.model.Parent = view
			title.Text = ""
			go = during(COMBAT.jump, function(u, dt)
				if (1 - u) * COMBAT.jump <= COMBAT.early then
					sing()
				end
				local arc=4*u*(1-u)
				local snap=math.sin(math.min(u*1.8,1)*math.pi)
				local track=smooth(math.min(u*1.42,1))
				camera.CFrame=CFrame.lookAt(V(2-5*arc,1.3-2.4*arc,-10.9-2.25*arc),V(0,.05+arc*.94,0))
				actor:light(.05+.35*track)
				stand(1.34*arc,FACE+.50*(1-track)-.44*arc,{punch=snap,left=.21*arc,tuck=arc,stride=arc,joy=.40*arc},dt)
			end)
		end
		if go then -- cae con peso, coge color y pelea al aire
			SoundController.play("stage", nil, 0.7, 0.8, 2)
			RockFeel.haptic("hit")
			wave(1.3, 0.35, 5)
			local echoed={false,false}
			during(COMBAT.pose-COMBAT.early,function(u,dt)
				actor:light(.40+u*1.9)
				local squash=math.sin(math.pi*math.min(u/.27,1))*(1-u)
				-- Preparar, descargar, mantener un instante y recuperar. La segunda
				-- mano arranca antes de que termine de volver la primera.
				local function blow(index,at)
					local x=math.clamp((u-at)/.37,0,1)
					if x<.22 then return -.24*smooth(x/.22) end
					if x<.41 then return -.24+1.24*smooth((x-.22)/.19) end
					if not echoed[index] then
						echoed[index]=true
						fx.strike(if index==1 then Geo.LIGHT else GOLD,.86)
						SoundController.play("hit_metal",nil,if index==1 then 1.12 else .91,.34,2)
					end
					return 1-smooth(math.max(0,x-.53)/.47)
				end
				local a,b=blow(1,.17),blow(2,.48)
				camera.CFrame=CLOSE*C(.08*(a-b),-.11*squash,-.59*math.max(a,b,0))
				stand(-.22*squash,FACE+.28*(a-b),{punch=a,left=b,stride=(a-b)*.68,tuck=squash,joy=.5*smooth((u-.83)/.17)},dt)
			end)
		end
	elseif not shown then
		RockFeel.haptic("break")
		sing()
		wave(1.4, 0.45, 3)
		shatter(6.5, 0.6, false)
		if prize.boost then
			actor.model.Parent = view
			during(OPEN, function(u)
				stand(-0.6 * (1 - Motion.outBack(u)), FACE + (1 - u) * 3, nil, 0)
			end)
		else
			local big = prize.order >= 5
			actor:light(if big then 0 else 1)
			actor:eyes("on")
			actor.model.Parent = view
			during(prize.resolve, function(u, dt)
				local out = math.min(u * prize.resolve / OPEN, 1)
				local after = math.clamp((u * prize.resolve - OPEN) / math.max(prize.resolve - OPEN, 0.01), 0, 1)
				if big then
					actor:light(after * 1.3)
				end
				stand(4 * 0.7 * out * (1 - out), FACE + (1 - out) ^ 2 * 2, { fold = 1 - Motion.outBack(out), drill = if big then math.sin(math.pi * after) else 0 }, dt)
			end)
		end
	end
	if not run.alive then
		Sound.stop()
		return
	end

	------------------------------------------------ 3. El premio, con todo escrito
	-- Aquí se llega siempre, también al saltar o con movimiento reducido.
	if (calm or run.skip) and rock then
		flying = false
		rock:Destroy()
		rock = nil
	end
	if not sang then
		Sound.stop()
		sing()
	end
	if not prize.boost then
		actor:light(1)
		actor:eyes(if prize.fighter then "on" else "happy")
	end
	if calm or run.skip then
		camera.CFrame=CLOSE
		fx.prize(prize.tint,prize.fighter,true)
	end
	stand(0, FACE, { joy = 0.5 }, 0)
	actor.model.Parent = view
	title.Text, title.TextColor3 = (if result.new then "¡NUEVO! " else "") .. prize.name, prize.tint:Lerp(WHITE, 0.2)
	detail.Text = prize.detail
	odds.Text = "Probabilidad: " .. Gacha.percent(result.chance or 0) .. (if result.forced then " · por garantía" else "")
	if not calm then
		Motion.pop(title)
	end
	finished = true
	run.finished = true
	label.Text = "Continuar"
	button.BackgroundColor3 = Ui.COLORS.green
	if prize.fighter or (result.swap and result.where=="stored") then
		-- Dos botones: a los lados del centro, y más estrechos si la pantalla lo es.
		resize:Disconnect()
		button.AnchorPoint, button.Position, button.Size = Vector2.new(1, 1), UDim2.new(0.5, -6, 1, -14), UDim2.new(0.46, 0, 0, 50)
		local _, swap = Ui.button(layer, { Name = if prize.fighter then "Taller" else "Relevo", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 6, 1, -14), Size = UDim2.new(0.46, 0, 0, 50), BackgroundColor3 = Ui.COLORS.blue, ZIndex = 6 }, nil, function()
			if prize.fighter then
				require(script.Parent.GachaController).close()
				require(script.Parent.BrainbotController).open(nil,result.id)
			else
				close()
				ReplicatedStorage.Remotes.RobotWork:InvokeServer("Relevo",result.id)
			end
		end)
		swap.Text, swap.ZIndex = (if prize.fighter then "Ver en el taller" else "Poner a trabajar"), 7
		for _, each in { button, swap.Parent } do
			Ui.make("UISizeConstraint", each, { MaxSize = Vector2.new(240, 50) })
		end
	end
	seen()

	-- Se queda vivo hasta que se cierre: respira, se mece y de vez en cuando trabaja o pelea.
	local clock = 0
	while run.alive and not calm do
		local dt = task.wait()
		if not run.alive then
			break
		end
		clock += dt
		fx.step(dt)
		fly(dt)
		if clock > 1.4 and prize.robot then
			actor:eyes("on")
		end
		local sway = FACE + math.sin(clock * 1.3) * (if prize.fighter then .128 else .28)
		local act = math.max(math.sin(clock * 1.6 - 1.2), 0) ^ 2
		local joy = 0.5 * (1 - smooth(clock / 0.7))
		if prize.boost then
			stand(math.sin(clock * 2) * 0.12, FACE + clock * 1.2, nil, dt)
		elseif prize.fighter then
			local hand=math.sin(clock*6)
			stand(.028*math.sin(clock*3),sway+.08*hand*act,{joy=joy,punch=act*math.max(0,hand),left=act*math.max(0,-hand),stride=act*hand*.44},dt)
		else
			stand(math.sin(clock * 2.4) * 0.03 + 0.03, sway, { joy = joy, drill = act }, dt)
		end
	end
end
