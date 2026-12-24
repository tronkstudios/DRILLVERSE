-- Modelos de TODOS los robots (los 5 de siempre también). Articulaciones, carcasas y brocas integradas.
--   RobotModels.build(m, root, id): construye el robot alrededor de root (en el origen, mirando a -Z).
--   RobotModels.HEIGHT[id]: altura del centro sobre el suelo.
--   RobotModels.SPECS[id].kind: cuerpo ("flyer" = vuela y taladra desde arriba).
-- Cada robot = cuerpo, cara y herramienta (RobotKinds) + adorno propio (RobotExtras) + lo que gana
-- por rareza (tierKit): cuanto más valioso, más piezas, brillo, partículas y silueta.
--
-- Las piezas cuelgan de articulaciones que anima StarterPlayerScripts.Robots:
--   Base > LegL, LegR, Wheel · Base > Body > Head, ArmL, ArmR > Bit · Prop (hélice) · Orbit (gira despacio)
-- Nombres con significado: Eye / EyeHappy (cara normal / contenta), Tocado (lo tapa el gorro de
-- Navidad), HatMount (donde va el gorro; atributo HatWidth). Atributo "Alcance" = punta de la broca.
local Parts = require(script.Parent.RobotParts)
local KINDS = require(script.Parent.RobotKinds)
local EXTRA = require(script.Parent.RobotExtras)
local Miners = require(script.Parent.Config.Miners)

local B, R, J, at, light = Parts.B, Parts.R, Parts.J, Parts.at, Parts.light
local RGB, RAD = Color3.fromRGB, math.rad
local STEEL, WHITE, GOLD, CARBON = Parts.STEEL, Parts.WHITE, Parts.GOLD, Parts.CARBON

------------------------------------------------------------------ RAREZA
-- Cada escalón suma a lo del anterior.
local AURA_RATE = { 0, 0, 0, 4, 8, 12 }
local function tierKit(o, k)
	local tier, front, back, height = o.tier, k.bf, k.bb, k.by
	if o.kind~="flyer" and o.kind~="mole" and o.kind~="wheeler" and o.kind~="crawler" then
		local size=if k.big then .672 else .357
		local cf=CFrame.new(0,height-.08,front-.124)
		Parts.piece(cf,size*1.38,size*1.33,.184,if tier>=4 then GOLD else CARBON,nil,"Sello")
		Parts.piece(cf*CFrame.new(0,0,-.076),size,size,.162,o.eye,nil,"Diamante")
		Parts.piece(cf*CFrame.new(0,0,-.155),size*.44,size*.41,.05,Parts.light(o.eye,.2),"N","Diamante")
	end
	if tier >= 2 and o.kind ~= "flyer" and o.kind ~= "wheeler" then -- tornillería a la vista
		for _, s in { -1, 1 } do
			for _, y in { -0.34, 0.36 } do
				Parts.piece(CFrame.new(s*(k.bx-.3),height+y,front-.06),.16,.172,.12,STEEL,"M","Sello")
			end
		end
	end
	if tier >= 3 and not o.noPack then -- mochila con dos pistones y energía
		R(k.bx * 1.1, 0.9, 0.46, 0, height + 0.1, back + 0.2, CARBON)
		B(k.bx * 0.6, 0.16, 0.1, 0, height + 0.15, back + 0.46, o.eye, "N")
		for _, s in { -1, 1 } do
			B(0.24, 0.8, 0.24, s * k.bx * 0.42, height + 0.55, back + 0.22, STEEL, "M")
			B(0.32, 0.18, 0.32, s * k.bx * 0.42, height + 0.98, back + 0.22, o.accent)
		end
	end
	if tier >= 4 then -- hombreras con filo de energía y aura
		local trim = tier >= 5 and GOLD or o.accent
		local w = k.big and 1.5 or 0.86
		for _, s in { -1, 1 } do
			B(w, 0.2, w * 1.1, s * (k.sx + 0.08), k.sy + 0.12, 0, trim, tier >= 5 and "M" or nil, 0, 0, -s * 14)
			B(w * 0.7, 0.1, w * 0.8, s * (k.sx + 0.1), k.sy + 0.26, 0, o.eye, "N", 0, 0, -s * 14)
		end
		local core = B(0.3, 0.3, 0.3, 0, height, 0, o.eye)
		core.Transparency = 1
		Parts.glow(core, o.eye, 7 + tier, tier >= 5 and 1.1 or 0.7)
		Parts.emitter(core, "Aura", {
			Color = ColorSequence.new(tier >= 6 and WHITE or o.eye, tier >= 5 and GOLD or o.accent), LightEmission = 0.8,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, tier >= 5 and 0.26 or 0.18), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(0.9, 1.5), Rate = AURA_RATE[tier], Speed = NumberRange.new(2, 3.4), SpreadAngle = Vector2.new(180, 180), Drag = 1,
		})
	end
	if tier >= 5 then -- abanico dorado a la espalda
		for _, s in { -1, 1 } do
			for i = 0, 2 do
				local a = 22 + i * 30
				local len = (k.big and 2.2 or 1.5) - i * 0.3
				local x, y, z = math.sin(RAD(a)) * len * 0.75, math.cos(RAD(a)) * len * 0.75, back + 0.5 + i * 0.06
				B(0.34, len, 0.14, s * (k.bx * 0.5 + x), height + 0.5 + y, z, i == 1 and light(GOLD, 0.35) or GOLD, "M", 0, 0, -s * a)
				B(0.2, 0.34, 0.18, s * (k.bx * 0.5 + x * 1.6), height + 0.5 + y * 1.6, z, o.eye, "N", 0, 0, -s * a)
			end
		end
		B(k.bx * 2 + 0.12, 0.16, back - front + 0.12, 0, height - 0.42, (front + back) / 2, GOLD, "M")
	end
	if tier >= 6 then -- fragmentos en órbita
		local r = k.big and 3.1 or 2.3
		J("Orbit", 0, height + 0.3, 0, function()
			for i = 0, 3 do
				local a = RAD(i * 90)
				B(0.3, 0.7, 0.3, math.cos(a) * r, height + 0.3 + (i % 2 - 0.5) * 0.7, math.sin(a) * r, i % 2 == 0 and o.eye or GOLD, "N", 20, 45, 20)
			end
		end)
	end
end

------------------------------------------------------------------ CATÁLOGO
-- kind, body, accent, eye, tool, extra, face ("dots", "visor", "cyclops", "angry", "sleepy"),
-- top (color de la cabeza), tier (si no, el de su rareza en Config/Miners).
local SPECS = {
	Minibot = { kind = "tracked", body = RGB(48, 144, 255), top = RGB(240, 245, 255), accent = RGB(255, 138, 31), eye = RGB(90, 240, 255), tool = "drill", extra = "beacon" },
	Topo = { kind = "mole", body = RGB(150, 100, 68), accent = RGB(255, 205, 40), eye = RGB(255, 240, 150), tool = "drill", extra = "minerHat" },
	Dron = { kind = "flyer", rotors = 4, body = RGB(62, 206, 128), accent = RGB(255, 138, 31), eye = RGB(120, 255, 220), tool = "drill", face = "visor" },
	Excavadora = { kind = "wheeler", tracks = true, body = RGB(255, 190, 30), accent = RGB(255, 120, 30), eye = RGB(120, 240, 255), tool = "scoop", extra = "excavator" },
	MechaDorado = { kind = "big", tier = 5, body = RGB(255, 190, 40), top = RGB(255, 214, 96), accent = RGB(255, 250, 225), eye = RGB(60, 236, 255), tool = "drill", extra = "crown" },

	Espantabot = { kind = "walker", body = RGB(196, 150, 84), accent = RGB(206, 62, 50), eye = RGB(255, 214, 70), tool = "scoop", extra = "hat" },
	Champibot = { kind = "tracked", body = RGB(242, 232, 212), accent = RGB(236, 66, 84), eye = RGB(255, 160, 196), tool = "drill", extra = "cap" },
	Esporatron = { kind = "walker", body = RGB(250, 140, 170), accent = RGB(120, 235, 255), eye = RGB(120, 235, 255), tool = "laser", extra = "spores" },
	Micelia = { kind = "walker", body = RGB(58, 168, 108), accent = RGB(160, 246, 96), eye = RGB(160, 250, 110), tool = "hammer", extra = "leaves" },
	Cangrebot = { kind = "crawler", body = RGB(242, 86, 58), accent = RGB(255, 158, 110), eye = RGB(255, 250, 190), tool = "claw", extra = "stalks" },
	Buzo = { kind = "walker", body = RGB(70, 108, 160), top = RGB(214, 160, 60), accent = RGB(226, 172, 70), eye = RGB(140, 226, 255), tool = "drill", extra = "diver", noPack = true },
	Pulpotron = { kind = "flyer", rotors = 0, body = RGB(186, 88, 224), accent = RGB(236, 136, 255), eye = RGB(255, 255, 255), tool = "drill", extra = "tentacles" },
	Dinamitero = { kind = "walker", body = RGB(240, 120, 40), accent = RGB(255, 204, 50), eye = RGB(255, 90, 60), tool = "hammer", extra = "dynamite", face = "angry", noPack = true },
	Prismabot = { kind = "tracked", body = RGB(146, 112, 224), accent = RGB(255, 180, 230), eye = RGB(226, 150, 255), tool = "laser", extra = "prism" },
	Geodron = { kind = "flyer", body = RGB(84, 64, 142), accent = RGB(186, 84, 255), eye = RGB(110, 255, 170), tool = "drill", extra = "geode", face = "cyclops" },
	LaserAmatista = { kind = "walker", body = RGB(116, 58, 206), accent = RGB(210, 130, 255), eye = RGB(255, 120, 255), tool = "laser", extra = "prism", face = "visor" },
	Vagonetin = { kind = "tracked", body = RGB(134, 92, 60), accent = RGB(255, 176, 50), eye = RGB(255, 210, 100), tool = "scoop", extra = "cart" },
	Farolillo = { kind = "walker", body = RGB(88, 74, 70), top = RGB(120, 98, 84), accent = RGB(255, 200, 90), eye = RGB(255, 206, 100), tool = "hammer", extra = "lantern", face = "sleepy" },
	TopoJefe = { kind = "mole", body = RGB(112, 76, 54), accent = RGB(255, 205, 40), eye = RGB(255, 110, 70), tool = "drill", extra = "minerHat", face = "angry" },
	Pinguibot = { kind = "walker", body = RGB(40, 48, 72), accent = RGB(255, 170, 40), eye = RGB(120, 226, 255), tool = "drill", extra = "belly", mouth = false },
	Quitanieves = { kind = "wheeler", tracks = true, body = RGB(60, 166, 250), accent = RGB(255, 200, 40), eye = RGB(255, 255, 255), tool = "scoop", extra = "plow" },
	Yeti = { kind = "big", body = RGB(204, 230, 255), accent = RGB(70, 170, 250), eye = RGB(70, 226, 255), tool = "hammer", extra = "fur", face = "angry", brow = RGB(255, 255, 255) },
	Salamandron = { kind = "crawler", body = RGB(212, 62, 34), accent = RGB(255, 150, 20), eye = RGB(255, 234, 80), tool = "drill", extra = "salamander" },
	Termobot = { kind = "walker", body = RGB(150, 156, 172), accent = RGB(255, 100, 34), eye = RGB(255, 140, 50), tool = "scoop", extra = "gauge", noPack = true },
	Forjador = { kind = "big", body = RGB(70, 52, 60), accent = RGB(255, 140, 20), eye = RGB(255, 180, 40), tool = "hammer", extra = "anvil", face = "visor" },
	Escarabot = { kind = "crawler", body = RGB(34, 82, 214), accent = RGB(255, 206, 60), eye = RGB(60, 232, 220), tool = "claw", extra = "scarab" },
	Momitron = { kind = "walker", body = RGB(210, 196, 160), accent = RGB(255, 206, 60), eye = RGB(110, 255, 140), tool = "hammer", extra = "wraps", face = "sleepy" },
	Esfinge = { kind = "big", body = RGB(222, 158, 84), accent = RGB(255, 206, 60), eye = RGB(50, 224, 216), tool = "laser", extra = "nemes" },
	Globot = { kind = "flyer", rotors = 0, body = RGB(250, 250, 255), accent = RGB(255, 120, 190), eye = RGB(110, 180, 255), tool = "scoop", extra = "balloon" },
	Colibri = { kind = "flyer", rotors = 0, body = RGB(50, 204, 146), accent = RGB(186, 250, 70), eye = RGB(255, 255, 255), tool = "laser", extra = "hummingbird", noPack = true, mouth = false },
	Ballena = { kind = "flyer", rotors = 0, body = RGB(104, 168, 255), accent = RGB(60, 112, 224), eye = RGB(255, 255, 255), tool = "scoop", extra = "whale", noPack = true },
	Chatarrin = { kind = "tracked", body = RGB(196, 104, 62), accent = RGB(90, 224, 116), eye = RGB(100, 255, 130), tool = "drill", extra = "scrap" },
	Recicladora = { kind = "tracked", body = RGB(54, 148, 76), accent = RGB(222, 236, 248), eye = RGB(110, 255, 140), tool = "claw", extra = "recycle", noPack = true },
	MechaChatarra = { kind = "big", body = RGB(150, 120, 104), accent = RGB(90, 220, 110), eye = RGB(60, 255, 220), tool = "drill", extra = "scrap", face = "cyclops" },
	Pararrayos = { kind = "tracked", body = RGB(74, 80, 124), accent = RGB(255, 236, 90), eye = RGB(140, 186, 255), tool = "drill", extra = "coil" },
	Nubetron = { kind = "flyer", body = RGB(160, 186, 240), accent = RGB(255, 236, 90), eye = RGB(255, 250, 190), tool = "laser", extra = "cloud" },
	Titan = { kind = "big", body = RGB(66, 72, 120), accent = RGB(255, 226, 70), eye = RGB(190, 130, 255), tool = "hammer", extra = "titan", noCore = true, face = "visor" },
	Golem = { kind = "big", body = RGB(154, 148, 136), accent = RGB(120, 116, 108), eye = RGB(80, 255, 140), tool = "hammer", extra = "golem", face = "angry" },
	Dragon = { kind = "big", body = RGB(176, 44, 34), accent = RGB(255, 130, 30), eye = RGB(255, 234, 70), tool = "claw", extra = "dragon", face = "angry" },
	Coloso = { kind = "big", body = RGB(78, 88, 150), accent = RGB(130, 180, 255), eye = RGB(255, 240, 100), tool = "laser", extra = "colossus", face = "visor" },
	Nucleo = { kind = "big", body = RGB(34, 34, 56), accent = RGB(255, 70, 120), eye = RGB(255, 90, 140), tool = "drill", extra = "core", face = "cyclops" },
	Viviente = { kind = "walker", body = RGB(216, 224, 240), accent = RGB(255, 196, 40), eye = RGB(30, 240, 255), tool = "drill", extra = "living" },
	-- Robotillos de cápsula (máquinas de la plaza)
	Tornillin = { kind = "tracked", body = RGB(140, 154, 178), accent = RGB(255, 138, 31), eye = RGB(255, 232, 100), tool = "drill", extra = "bolt" },
	Latabot = { kind = "walker", body = RGB(214, 68, 58), top = RGB(236, 238, 246), accent = RGB(236, 238, 246), eye = RGB(255, 120, 100), tool = "scoop", extra = "tv" },
	Abejorro = { kind = "flyer", rotors = 0, body = RGB(255, 202, 44), accent = RGB(236, 246, 255), eye = RGB(255, 255, 255), tool = "drill", extra = "bee" },
	Cubito = { kind = "crawler", body = RGB(84, 190, 236), accent = RGB(235, 248, 255), eye = RGB(255, 240, 130), tool = "claw", extra = "icecube" },
	Regadera = { kind = "walker", body = RGB(66, 178, 116), accent = RGB(196, 220, 234), eye = RGB(150, 236, 255), tool = "scoop", extra = "water" },
	Caracolix = { kind = "crawler", body = RGB(240, 184, 124), accent = RGB(190, 104, 70), eye = RGB(255, 250, 190), tool = "claw", extra = "snail", face = "sleepy" },
	Girasolar = { kind = "walker", body = RGB(90, 170, 74), top = RGB(130, 84, 48), accent = RGB(255, 205, 40), eye = RGB(255, 190, 60), tool = "laser", extra = "sunflower" },
	Ardillon = { kind = "walker", body = RGB(204, 112, 56), accent = RGB(252, 232, 204), eye = RGB(255, 226, 150), tool = "drill", extra = "squirrel" },
	Segadora = { kind = "wheeler", body = RGB(226, 58, 48), accent = RGB(255, 210, 60), eye = RGB(255, 255, 255), tool = "claw", extra = "blades" },
	Almejatron = { kind = "crawler", body = RGB(106, 196, 222), accent = RGB(255, 160, 196), eye = RGB(255, 255, 255), tool = "scoop", extra = "shellfish" },
	Setabomba = { kind = "walker", body = RGB(242, 232, 214), accent = RGB(172, 80, 226), eye = RGB(255, 130, 255), tool = "hammer", extra = "bombcap", face = "angry" },
	Tractoron = { kind = "wheeler", body = RGB(46, 160, 82), top = RGB(255, 205, 40), accent = RGB(255, 205, 40), eye = RGB(255, 246, 150), tool = "drill", extra = "tractor", face = "angry" },
	Mareabot = { kind = "flyer", body = RGB(44, 116, 216), accent = RGB(120, 235, 255), eye = RGB(255, 255, 255), tool = "laser", extra = "tentacles", face = "visor" },
	ReyTopo = { kind = "mole", body = RGB(96, 70, 84), accent = RGB(255, 200, 50), eye = RGB(255, 80, 70), tool = "drill", extra = "crown", face = "angry" },
	Semilla = { kind = "flyer", rotors = 0, body = RGB(74, 214, 118), accent = RGB(255, 240, 140), eye = RGB(236, 255, 190), tool = "laser", extra = "sprout" },
	Pedrusco = { kind = "crawler", body = RGB(130, 128, 146), accent = RGB(94, 92, 110), eye = RGB(255, 200, 90), tool = "hammer", extra = "rocks", face = "angry" },
	Linternin = { kind = "walker", body = RGB(104, 88, 80), accent = RGB(255, 210, 90), eye = RGB(255, 232, 150), tool = "drill", extra = "lantern" },
	Copito = { kind = "tracked", body = RGB(226, 240, 255), accent = RGB(110, 200, 255), eye = RGB(110, 210, 255), tool = "scoop", extra = "snowball" },
	Brasita = { kind = "walker", body = RGB(104, 56, 46), accent = RGB(255, 120, 30), eye = RGB(255, 222, 70), tool = "drill", extra = "flames" },
	Estalactin = { kind = "flyer", body = RGB(120, 92, 200), accent = RGB(206, 168, 255), eye = RGB(140, 255, 210), tool = "laser", extra = "prism" },
	Railbot = { kind = "wheeler", body = RGB(156, 104, 60), accent = RGB(206, 210, 222), eye = RGB(255, 206, 100), tool = "scoop", extra = "cart" },
	Morsabot = { kind = "walker", body = RGB(108, 134, 172), accent = RGB(236, 244, 255), eye = RGB(130, 226, 255), tool = "hammer", extra = "walrus", mouth = false },
	Fuelle = { kind = "walker", body = RGB(160, 84, 52), accent = RGB(255, 170, 60), eye = RGB(255, 140, 50), tool = "hammer", extra = "gauge", noPack = true },
	Geoda = { kind = "walker", body = RGB(84, 74, 110), accent = RGB(190, 90, 255), eye = RGB(255, 160, 255), tool = "laser", extra = "geode", face = "cyclops" },
	Barrenador = { kind = "wheeler", tracks = true, body = RGB(214, 158, 40), accent = RGB(70, 74, 90), eye = RGB(255, 96, 70), tool = "drill", extra = "dynamite", face = "angry", noPack = true },
	Glaciar = { kind = "big", body = RGB(160, 218, 255), accent = RGB(250, 253, 255), eye = RGB(70, 210, 255), tool = "scoop", extra = "fur" },
	Obsidiana = { kind = "big", body = RGB(48, 42, 60), accent = RGB(255, 90, 30), eye = RGB(255, 160, 50), tool = "hammer", extra = "horns", face = "angry" },
	Luciernaga = { kind = "flyer", rotors = 0, body = RGB(66, 56, 104), accent = RGB(160, 255, 120), stripe = RGB(190, 255, 120), eye = RGB(220, 255, 140), tool = "laser", extra = "bee" },
	Magmadon = { kind = "big", body = RGB(92, 38, 40), accent = RGB(255, 146, 10), eye = RGB(255, 226, 70), tool = "drill", extra = "dragon", face = "visor" },
	Corazon = { kind = "big", body = RGB(84, 54, 70), accent = RGB(255, 76, 116), eye = RGB(255, 216, 130), tool = "drill", extra = "heart", noCore = true },
	Arenito = { kind = "crawler", body = RGB(232, 196, 124), accent = RGB(180, 124, 72), eye = RGB(60, 226, 216), tool = "claw", extra = "rocks" },
	Cometin = { kind = "flyer", body = RGB(255, 130, 200), accent = RGB(255, 246, 180), eye = RGB(130, 226, 255), tool = "drill", extra = "comet" },
	Tuerquita = { kind = "tracked", body = RGB(116, 126, 150), accent = RGB(90, 224, 116), eye = RGB(110, 255, 150), tool = "claw", extra = "nut" },
	Chispin = { kind = "walker", body = RGB(72, 78, 136), accent = RGB(255, 230, 70), eye = RGB(255, 250, 160), tool = "drill", extra = "sparkhair" },
	Anubot = { kind = "walker", body = RGB(44, 50, 74), accent = RGB(255, 206, 60), eye = RGB(110, 255, 140), tool = "hammer", extra = "jackal", face = "visor" },
	Veleta = { kind = "flyer", body = RGB(238, 246, 255), accent = RGB(255, 110, 110), eye = RGB(90, 186, 255), tool = "laser", extra = "weathervane" },
	Prensa = { kind = "tracked", body = RGB(214, 126, 44), accent = RGB(74, 78, 96), eye = RGB(255, 232, 110), tool = "hammer", extra = "press", face = "sleepy" },
	Trueno = { kind = "walker", body = RGB(92, 100, 166), accent = RGB(150, 226, 255), eye = RGB(255, 255, 255), tool = "drill", extra = "cloud" },
	Obelisco = { kind = "big", body = RGB(222, 188, 118), accent = RGB(36, 84, 220), eye = RGB(50, 226, 216), tool = "laser", extra = "obelisk", face = "cyclops" },
	Zepelin = { kind = "flyer", body = RGB(210, 92, 70), accent = RGB(252, 234, 198), eye = RGB(255, 232, 130), tool = "scoop", extra = "zeppelin" },
	Iman = { kind = "walker", body = RGB(92, 102, 130), accent = RGB(226, 50, 60), eye = RGB(130, 226, 255), tool = "claw", extra = "magnet" },
	Faraon = { kind = "big", body = RGB(222, 174, 72), accent = RGB(36, 84, 220), eye = RGB(110, 255, 200), tool = "laser", extra = "nemes", face = "visor" },
	Ciclon = { kind = "flyer", rotors = 4, body = RGB(66, 80, 144), accent = RGB(160, 232, 255), eye = RGB(255, 255, 255), tool = "drill", extra = "cyclone", face = "angry" },
	Leviatan = { kind = "flyer", rotors = 0, body = RGB(38, 74, 156), accent = RGB(255, 206, 60), eye = RGB(130, 240, 255), tool = "scoop", extra = "leviathan", face = "angry", noPack = true },
	Estrella = { kind = "flyer", rotors = 0, body = RGB(255, 226, 110), accent = RGB(255, 120, 200), eye = RGB(255, 255, 255), tool = "drill", extra = "star" },
}

local Mascotas=require(script.Parent.Mascotas)
local RobotModels = {}
RobotModels.SPECS = SPECS
RobotModels.HEIGHT = {}
local HEIGHTS = { tracked = 1.1, walker = 2.15, crawler = 0.9, flyer = 4, big = 3.15, wheeler = 1.35, mole = 1.3 }
for id, spec in SPECS do
	RobotModels.HEIGHT[id] = id == "Dron" and 5 or HEIGHTS[spec.kind]
	local def = Miners.byId[id]
	spec.tier = spec.tier or (def and Miners.RARITY[def.rarity].order) or 1
	spec.top = spec.top or light(spec.body, 0.22)
	-- El neón se quema a blanco: los ojos llevan siempre un color vivo.
	local hue, saturation = spec.eye:ToHSV()
	spec.eye = saturation < 0.08 and RGB(70, 215, 255) or Color3.fromHSV(hue, math.max(saturation, 0.72), 1)
end

for id,spec in Mascotas.designs do
	RobotModels.HEIGHT[id]=spec[2]
end
function RobotModels.has(id)
	return SPECS[id] ~= nil or Mascotas.designs[id]~=nil
end

function RobotModels.build(m, root, id)
	local o = SPECS[id]
	Parts.begin(m)
	-- La raíz del chasis es invisible: la mueve el servidor. Todo lo que se ve cuelga de "Base".
	root.Size = Vector3.new(1.2, 1.2, 1.2)
	root.Transparency = 1
	root.CastShadow = false
	if Mascotas.designs[id] then
		Mascotas.build(m,id,o and o.tier)
		return
	end
	local ornament = o.extra and EXTRA[o.extra]
	J("Base", 0, 0, 0, function()
		local k = KINDS[o.kind](o)
		local function dress()
			local before = {}
			for _, part in m:GetChildren() do
				before[part] = true
			end
			if ornament.where == "head" then
				at(0, k.top, k.hz, function()
					ornament.fn(o, k)
				end)
			else
				ornament.fn(o, k)
			end
			if ornament.tocado then
				for _, part in m:GetChildren() do
					if not before[part] and part.Name == "Part" then
						part.Name = "Tocado"
					end
				end
			end
		end
		local function headTop(here) -- gorro y adorno de cabeza, en la articulación que toque
			if (k.headIn or "Head") == here then
				local mount = B(0.2, 0.2, 0.2, 0, k.top, k.hz, WHITE, nil, 0, 0, 0, "HatMount")
				mount.Transparency = 1
				mount:SetAttribute("HatWidth", k.hat)
				if ornament and ornament.where == "head" then
					dress()
				end
			end
		end
		J("Body", 0, k.pivot, 0, function()
			k.body()
			J("Head", 0, k.neck, k.neckZ or 0, function()
				k.head()
				headTop("Head")
			end)
			headTop("Body")
			if ornament and ornament.where == "body" then
				dress()
			end
			tierKit(o, k)
			J("ArmR", k.drop and 0 or k.sx, k.drop or k.sy - 0.3, 0, function() k.armR(k.reach) end)
			if k.armL then
				J("ArmL", -k.sx, k.sy - 0.3, 0, function() k.armL(k.reach) end)
			end
		end)
		m:SetAttribute("Alcance", k.reach)
	end)
	m:SetAttribute("Cuerpo", o.kind)
	m:SetAttribute("Rareza", o.tier)
end

return RobotModels
