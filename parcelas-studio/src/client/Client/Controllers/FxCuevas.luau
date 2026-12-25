-- El aire de cada cueva: once biomas y tres honduras, cada una con lo suyo flotando, cayendo o brillando.
-- El mapa pone cajas invisibles con la etiqueta CuevaZona (Parcela 1 a 12, Galeria 1 a 3); mientras la cámara está
-- dentro de una, se sueltan puñaditos sueltos delante de ti. Galeria 1 es la orilla; desde la 2 se suma lo «hondo»:
-- cuanto más bajas, más raro y más bonito.
--   aire: flota delante     suelo: sube desde el suelo     techo: cae de arriba     gotea: una gota y su aro     arco: electricidad
-- Todo es AMBIENTE y nada pasa a menos de seis studs de la cámara: no tapa ni la roca ni los botones.
local CollectionService = game:GetService("CollectionService")

local FxFondo = require(script.Parent.FxFondo)
local FxPaleta = require(script.Parent.FxPaleta)
local RockFeel = require(script.Parent.RockFeel)

local FxCuevas = {}

local RGB = Color3.fromRGB
local ARRIBA = Vector3.yAxis
local AMBIENTE = FxFondo.AMBIENTE
local azar = Random.new()
local emite = FxFondo.emite
local PAUSA = { 2, 1.3, 1 }

-- { donde, capa, cuántas, cada (s), color, talla, ritmo, abre }
local BIOMAS: { [number]: { base: { any }, hondo: { any } } } = {
	[1] = { -- Pradera Pedrusca: polen al sol y goteras
		base = { { "aire", "mota", 1, 0.3, RGB(255, 230, 140), 0.7, 0.1 }, { "gotea", "gota", 1, 2.6, RGB(206, 232, 244), 0.7 } },
		hondo = { { "aire", "guino", 1, 1.1, RGB(255, 206, 110), 0.7 }, { "suelo", "mota", 1, 0.7, RGB(168, 240, 130), 1, 0.25 } },
	},
	[2] = { -- Bosque de Setas: esporas que suben
		base = { { "suelo", "mota", 2, 0.3, RGB(196, 140, 255), 1, 0.35, 40 }, { "aire", "mota", 1, 0.5, RGB(110, 255, 210), 0.7, 0.1 } },
		hondo = { { "suelo", "mota", 3, 0.9, RGB(255, 116, 214), 1.4, 0.55, 30 }, { "aire", "copo", 1, 0.9, RGB(150, 255, 226), 0.7, 0.2 } },
	},
	[3] = { -- Playa de Coral: burbujas y gotas
		base = { { "suelo", "burbuja", 2, 0.45, RGB(176, 238, 255), 1, 0.8 }, { "gotea", "gota", 1, 1.5, RGB(150, 226, 255), 1 } },
		hondo = { { "aire", "guino", 1, 1, RGB(255, 146, 126), 0.7 }, { "aire", "mota", 1, 0.4, RGB(96, 224, 255), 1, 0.1 } },
	},
	[4] = { -- Cantera Vieja: polvo en suspensión y chinas que se sueltan
		base = { { "aire", "polvo_lento", 1, 0.42, RGB(214, 198, 172), 0.7, 0.12, 180 }, { "techo", "polvo", 3, 2.2, RGB(196, 180, 152), 0.7, 0.4, 14 } },
		hondo = { { "aire", "guino", 1, 1.3, RGB(255, 186, 104), 0.7 } },
	},
	[5] = { -- Cueva de Cristal: destellos por todas partes
		base = { { "aire", "guino", 1, 0.42, RGB(150, 226, 255), 0.7 }, { "aire", "mota", 1, 0.55, RGB(220, 160, 255), 0.7, 0.08 } },
		hondo = { { "aire", "copo", 1, 0.55, RGB(170, 240, 255), 1, 0.2 }, { "aire", "guino", 1, 0.9, RGB(255, 160, 236), 1 } },
	},
	[6] = { -- Mina Abandonada: polvo de galería y luces que no son faroles
		base = { { "aire", "polvo_lento", 1, 0.5, RGB(178, 158, 134), 0.7, 0.12, 180 }, { "techo", "polvo", 3, 3, RGB(168, 148, 124), 0.7, 0.4, 14 } },
		hondo = { { "aire", "mota", 1, 0.4, RGB(136, 255, 172), 1, 0.12 }, { "gotea", "gota", 1, 2.2, RGB(150, 220, 190), 0.7 } },
	},
	[7] = { -- Gruta Helada: nieve fina y vaho a ras
		base = { { "techo", "copo", 2, 0.28, RGB(226, 245, 255), 0.7, 0.3, 60 }, { "suelo", "escarcha", 1, 0.55, RGB(214, 238, 252), 2, 0.25, 85 } },
		hondo = { { "aire", "guino", 1, 0.8, RGB(146, 220, 255), 0.7 } },
	},
	[8] = { -- Volcán Burbujeante: brasas, humo y escupitajos
		base = { { "suelo", "brasa", 2, 0.24, FxPaleta.COLOR.ascua, 1, 0.55 }, { "suelo", "humo", 1, 0.8, RGB(84, 70, 70), 1.4, 0.6 } },
		hondo = { { "suelo", "fuente", 4, 2, FxPaleta.COLOR.calor, 1, 0.55, 14 }, { "aire", "brasa", 1, 0.3, RGB(255, 170, 70), 0.7, 0.2 } },
	},
	[9] = { -- Desierto de Ruinas: hilos de arena y oro viejo
		base = { { "techo", "polvo", 3, 0.7, RGB(238, 208, 146), 0.7, 0.35, 8 }, { "aire", "polvo_lento", 1, 0.6, RGB(232, 202, 144), 0.7, 0.12, 180 } },
		hondo = { { "aire", "guino", 1, 0.8, FxPaleta.COLOR.oro, 0.7 }, { "aire", "mota", 1, 0.5, RGB(120, 236, 220), 0.7, 0.12 } },
	},
	[11] = { -- Chatarrería: chorros de vapor y cortocircuitos
		base = { { "suelo", "vapor", 3, 1.2, FxPaleta.COLOR.vapor, 1.4, 0.6, 12 }, { "techo", "chispa_larga", 6, 1.7, RGB(255, 178, 74), 0.7, 0.3, 40 } },
		hondo = { { "aire", "guino", 1, 0.9, RGB(110, 255, 220), 0.7 }, { "gotea", "gota", 1, 1.8, RGB(74, 62, 70), 1 } },
	},
	[12] = { -- Cumbre de la Tormenta: aire cargado
		base = { { "aire", "mota", 1, 0.26, RGB(150, 204, 255), 0.7, 0.45 }, { "arco", "", 1, 3.2, RGB(160, 214, 255) } },
		hondo = { { "aire", "guino", 1, 0.7, RGB(194, 170, 255), 0.7 }, { "arco", "", 1, 2.4, RGB(196, 170, 255) } },
	},
}
FxCuevas.BIOMAS = BIOMAS

local zona: BasePart? = nil
local parcela, galeria = 0, 0
local filas: { any } = {}
local relojes: { number } = {}
local revisa = 0

local function contiene(caja: BasePart, p: Vector3): boolean
	local d = caja.CFrame:PointToObjectSpace(p)
	local s = caja.Size / 2
	return math.abs(d.X) <= s.X and math.abs(d.Y) <= s.Y and math.abs(d.Z) <= s.Z
end

-- La zona de la cámara. Si coinciden dos (la escalera cruza varias), gana la más honda.
local function busca(ahora: number)
	if ahora < revisa then
		return
	end
	revisa = ahora + 0.5
	local camara = workspace.CurrentCamera
	local ojo = camara and camara.CFrame.Position
	local mejor: BasePart?, honda = nil, 0
	if ojo then
		for _, caja in CollectionService:GetTagged("CuevaZona") do
			if caja:IsA("BasePart") then
				local g = tonumber(caja:GetAttribute("Galeria")) or 1
				if g > honda and contiene(caja, ojo) then
					mejor, honda = caja, g
				end
			end
		end
	end
	zona = mejor
	local id = if mejor then tonumber(mejor:GetAttribute("Parcela")) or 0 else 0
	if id ~= parcela or honda ~= galeria then
		parcela, galeria = id, honda
		table.clear(filas)
		table.clear(relojes)
		local bioma = BIOMAS[id]
		if bioma then
			for _, fila in bioma.base do
				table.insert(filas, fila)
			end
			if honda >= 2 then
				for _, fila in bioma.hondo do
					table.insert(filas, fila)
				end
			end
		end
	end
end

local function suelta(fila: any)
	local camara = workspace.CurrentCamera
	local caja = zona
	if not camara or not caja then
		return
	end
	local donde, capa, color = fila[1], fila[2], fila[5]
	-- Delante de ti: el aire llena la vista; lo que sale del suelo o del techo, algo más lejos.
	local mira = camara.CFrame.LookVector
	local plano = Vector3.new(mira.X, 0, mira.Z)
	plano = if plano.Magnitude > 0.05 then plano.Unit else -Vector3.zAxis
	local lado = plano:Cross(ARRIBA)
	local lejos = azar:NextNumber(9, if donde == "aire" then 30 else 38)
	local p = camara.CFrame.Position + plano * lejos + lado * azar:NextNumber(-0.62, 0.62) * lejos + ARRIBA * (if donde == "aire" then azar:NextNumber(-0.42, 0.3) * lejos else 0)
	if not contiene(caja, p) then
		return
	end
	if donde == "aire" then
		emite(capa, p, nil, color, fila[3], AMBIENTE, fila[6], fila[7], fila[8])
		return
	end
	local suelo = FxFondo.suelo(p, 100) -- 100: sin suelo debajo (un hueco), no se dibuja
	if p.Y - suelo > 60 then
		return
	end
	local pie = Vector3.new(p.X, suelo + 0.15, p.Z)
	if donde == "suelo" then
		emite(capa, pie, ARRIBA, color, fila[3], AMBIENTE, fila[6], fila[7], fila[8])
	elseif donde == "techo" then
		emite(capa, pie + ARRIBA * azar:NextNumber(12, 17), -ARRIBA, color, fila[3], AMBIENTE, fila[6], fila[7], fila[8])
	elseif donde == "gotea" then
		local alto = azar:NextNumber(7, 11)
		if emite("gota", pie + ARRIBA * alto, -ARRIBA, color, fila[3], AMBIENTE, fila[6], 0.05, 1) > 0 then
			FxFondo.luego(math.sqrt(2 * alto / 78), emite, "onda_polvo", pie, nil, color, 1, AMBIENTE, 0.5)
		end
	elseif donde == "arco" then
		local otro = pie + lado * azar:NextNumber(5, 9) * (if azar:NextNumber() < 0.5 then 1 else -1)
		local alto = azar:NextNumber(12, 17)
		FxFondo.rayo(pie + ARRIBA * alto, otro + ARRIBA * (alto + azar:NextNumber(-3, 1)), color, 0.18, 0.2, AMBIENTE)
	end
end

local function paso(_dt: number, ahora: number)
	busca(ahora)
	if #filas == 0 then
		return
	end
	local pausa = PAUSA[RockFeel.tier()] * (if RockFeel.reducedMotion() then 2 else 1)
	for i, fila in filas do
		local toca = relojes[i]
		if not toca then
			relojes[i] = ahora + azar:NextNumber(0, fila[4])
		elseif toca <= ahora then
			relojes[i] = ahora + fila[4] * pausa * azar:NextNumber(0.7, 1.3)
			suelta(fila)
			return -- una por fotograma
		end
	end
end

function FxCuevas.estado(): (number, number, number)
	return parcela, galeria, #filas
end

function FxCuevas.start()
	FxFondo.cada("Cuevas", paso)
end

return FxCuevas
