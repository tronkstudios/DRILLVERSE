-- Puestos de la Geoda Mecánica, uno por región (ver Config/Gacha). Sustituyen a las máquinas de cápsulas.
--   GachaMachines.build(padre, cf, capsuleId) -> modelo. cf: en el suelo, mirando a quien llega (-Z).
--     Su base mide 8,4 por 6,5. Conserva los tres puntos de interacción del mapa.
--   GachaMachines.refresh() -> cuántos ha cambiado. Pone el puesto nuevo en el sitio de cada máquina de
--     cápsulas que siga guardada en el mapa. Se puede llamar siempre: lo ya cambiado no se toca.
-- La piedra es la misma en los tres y para cualquier premio (Shared/GeodaModelo). Solo el color de la
-- máquina dice la región. El ProximityPrompt lo escucha el cliente (GachaController). El cartel lleva
-- los % de partida; la pantalla enseña los tuyos, exactos, antes de pagar.
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Gacha = require(Shared.Config.Gacha)
local Geo = require(Shared.GeodaModelo)
local Talla = require(Shared.Talla)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, RGB = CFrame.new, CFrame.Angles, Color3.fromRGB
local INK, GOLD, STEEL, COPPER = RGB(30, 24, 40), RGB(255, 200, 50), RGB(170, 176, 188), RGB(214, 128, 62)
local ROCK_Y = 4.30 -- centro de la piedra

local GachaMachines = {}

local function screen(part, face, lines, sizes)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 1)
	layout.Parent = gui
	for i, line in lines do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -8, 0, sizes[i] or 20)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = line[1]
		label.TextColor3 = line[2]
		label.TextStrokeTransparency = 0.3
		label.LayoutOrder = i
		label.Parent = gui
	end
	return gui
end

-- El panel individual calcula los porcentajes según zona, colección y garantía.
local function board(capsule)
	return {
		{ capsule.name, light(capsule.color, 0.35) },
		{ "Mejora · Minirrobot", GOLD },
		{ if capsule.id == 1 then "Especial desde zona 2" else "Ayudante especial", RGB(255, 155, 194) },
		{ "Ver probabilidades", RGB(140, 235, 236) },
	}, { 17, 14, 14, 14 }
end

function GachaMachines.build(parent, cf, capsuleId)
	local capsule = Gacha.CAPSULES[capsuleId]
	local color = capsule.color
	local m = Instance.new("Model")
	m.Name = "Gacha_" .. capsuleId

	-- El cuerpo conserva el área de interacción y la colisión del puesto.
	local body=box(m,4.7,4,4.7,cf*C(0,3,0),color,{CanCollide=true,Transparency=1,CastShadow=false,Name="Body"})
	local V,PI=Vector3.new,math.pi
	local navy,steel,trim=RGB(44,43,78),RGB(140,160,197),RGB(255,176,35)
	local tone=({RGB(26,190,126),RGB(169,79,238),RGB(29,165,233)})[capsuleId] or color
	local beam=({RGB(81,255,194),RGB(250,156,255),RGB(110,249,255)})[capsuleId] or color
	local function make(name,style,x,y,z,w,h,d,tint,rot,lit)
		return Talla.shape(m,name,style,V(w,h,d),cf*C(x,y,z)*(rot or C()),tint,if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	end
	local function disc(y,w,h,d,tint,lit)
		return make("Estrado","Rueda",0,y,0,h,w,d,tint,A(0,0,PI/2),lit)
	end
	local function rivet(x,y,z,r,depth,tint,lit)
		return make("Remache","Rueda",x,y,z,depth,r,r,tint,A(0,PI/2,0),lit)
	end
	disc(.30,7.27,.60,6.43,navy).CanCollide=true
	disc(.69,6.59,.36,5.97,steel).CanCollide=true
	disc(.93,5.69,.45,5.22,INK)
	disc(1.13,5.11,.27,4.72,dark(tone,.52))
	make("Anillo","Aro",0,1.278,0,4.67,4.26,.085,beam,A(PI/2,0,0),true)
	disc(1.28,3.54,.12,3.17,navy)
	for i=-1,1 do
		local x=i*1.35
		local z=-2.56+math.abs(i)*.35
		rivet(x,1.03,z,.47,.21,trim)
		rivet(x,1.03,z-.10,.315,.09,beam,true)
	end

	-- La Geoda Mecánica
	local rock = Geo.build(m, cf * C(0, ROCK_Y, 0))
	local glow = Instance.new("PointLight")
	glow.Name = "Brillo"
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = Geo.LIGHT, 10, 1.1, false
	glow.Parent = rock:FindFirstChild("Nucleo")
	-- La grieta de muestra: por aquí se empieza a taladrar. Es igual en las tres.
	for i, part in Geo.crack(rock, 1) do
		if i <= 5 then
			part.Transparency = 0
		else
			part:Destroy()
		end
	end

	-- Arco acorazado y joyas regionales, a partir de la referencia de la plaza.
	for _,side in {-1,1} do
		local x=side*3.47
		local shoe=make("Pie","Bisel",x,.68,.12,1.42,1.36,2.52,navy)
		shoe.CanCollide=true
		make("Estribo","Bisel",x,1.48,.13,1.13,.48,1.82,steel)
		local leg=make("Columna","Bisel",x,4.05,.16,.99,5.18,1.38,dark(tone,.56))
		leg.CanCollide=true
		make("Capitel","Bisel",x,6.44,.14,1.22,.36,1.67,tone)
		make("Canal","Bisel",x,4.97,-.557,.68,2.11,.22,INK)
		make("Carga","Visor",x,4.97,-.702,.32,1.76,.154,beam,nil,true)
		make("Biela","Bisel",x+side*.085,2.51,-.72,.53,2.28,.6,trim,A(0,0,side*.17))
		rivet(x-side*.05,3.56,-.70,1.17,.77,trim)
		rivet(x-side*.05,3.56,-1.15,.66,.28,navy)
		rivet(x-side*.05,3.56,-1.31,.45,.16,steel)
	end
	make("Boveda","Sonrisa",0,8.29,.21,8.32,3.66,1.61,dark(tone,.45))
	make("Armadura","Sonrisa",0,8.29,-.36,8.23,3.65,1.27,tone)
	make("Canto","Sonrisa",0,8.25,-1,8.14,3.56,.092,light(tone,.21))
	for _,side in {-1,1} do
		for i=1,2 do
			local a=if i==1 then .34 else .93
			rivet(side*math.cos(a)*3.54,6.51+math.sin(a)*3.04,-1.18,.41,.26,steel)
		end
	end
	local top=Geo.surface(rock, Vector3.yAxis)
	Geo.drill(m,cf*C(0,ROCK_Y+top-.12,0),tone)
	make("Cabeza","Bisel",0,9.73,-.37,1.85,1.51,1.72,navy)
	make("Corona","Sello",0,10.05,-1.23,1.33,1.36,.40,trim)
	make("Alma","Diamante",0,10.1,-1.49,.73,.92,.44,beam,nil,true)
	for j=-1,1 do
		local main=j==0
		local y=if main then 10.36 else 9.89
		local x=j*1.32
		local tilt=A(0,0,-.17*j)
		make("Engaste","Rueda",x,y,.04,.48,if main then 1.59 else 1.07,1.21,trim,tilt*A(0,0,PI/2))
		make("Cristal","Cristal",x+j*.106,y+(if main then 1.01 else .75),.03,if main then 1.25 else .81,if main then 2.20 else 1.52,1.06,light(tone,.19),tilt)
		make("Destello","Cristal",x+j*.106-.16,y+(if main then 1.14 else .87),-.47,.144,if main then .81 else .47,.125,beam,tilt,true)
	end
	-- La placa baja deja ver la piedra entera y la dirección de la broca.
	make("Orla","Bisel",0,.535,-3.04,4.49,1.02,.37,trim)
	local sign=make("Sign","Bisel",0,.55,-3.203,4.18,.754,.17,navy)
	screen(sign,Enum.NormalId.Front,{{string.upper(capsule.name),light(beam,.6)}},{23})
	-- Las probabilidades exactas se consultan antes de confirmar. El atril trasero
	-- mantiene la información de la región accesible desde el otro camino.
	local panel=make("Odds","Bisel",0,1.20,2.97,4.95,1.92,.34,INK,A(0,PI,0))
	screen(panel,Enum.NormalId.Front,board(capsule))

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ver geoda" -- primero se ven el precio y los %; se taladra en la pantalla
	prompt.ObjectText = "Geoda Mecánica"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

	m.PrimaryPart = body
	m:SetAttribute("CapsuleId", capsuleId)
	m:SetAttribute("Objeto", true)
	CollectionService:AddTag(m, "GachaMachine") -- la busca GachaController
	CollectionService:AddTag(m, "GeodaMecanica") -- la buscan Bujía y GeodaPuesto
	m.Parent = parent
	return m
end

function GachaMachines.refresh(): number
	local changed = 0
	for _, old in CollectionService:GetTagged("GachaMachine") do
		local id = old:GetAttribute("CapsuleId")
		local body = old:FindFirstChild("Body")
		if not CollectionService:HasTag(old, "GeodaMecanica") and Gacha.CAPSULES[id] and body and old:IsDescendantOf(workspace) then
			local parent, cf = old.Parent, body.CFrame * C(0, -3, 0)
			local ok, err = pcall(GachaMachines.build, parent, cf, id) -- si algo falla, la vieja se queda
			if ok then
				old:Destroy()
				changed += 1
			else
				warn("[GachaMachines] no he podido cambiar la máquina", id, err)
			end
		end
	end
	return changed
end

return GachaMachines
