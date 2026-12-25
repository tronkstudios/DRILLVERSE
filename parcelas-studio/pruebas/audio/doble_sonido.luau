-- Doble del audio del cliente, encima de qa_roblox.luau (mismo archivo al ejecutarse: comparte sus locales).
-- Imita: Sound (Play, Stop, Pause, Resume, IsPlaying y TimePosition según reloj, tono y duración real del archivo),
-- fundidos de TweenService, ContentProvider con archivos que existen o no, cámara, jugador local y AncestryChanged.
-- No imita: cómo suena. El eco, el freno y el ecualizador solo guardan sus valores.
local ARCHIVOS = {} -- duración de cada archivo propio
do
	local fn = loadstring(SOURCES["shared/Config/SonidosArchivos"])
	for nombre, ficha in fn().lista do
		ARCHIVOS["rbxasset://sounds/drillverse_2512/" .. nombre .. ".ogg"] = ficha[1]
	end
end
-- En Roblox task.wait() sin nada espera al fotograma siguiente; en el reloj de qa_roblox no avanzaba y un bucle de espera
-- no acababa nunca.
local esperaDe = task.wait
function task.wait(d)
	return esperaDe(math.max(d or 0, 1 / 60))
end
-- H.tarda = { patrón, segundos, desde }: esos archivos están, pero no contestan hasta entonces
local function tarda(id)
	local t = H.tarda
	return t ~= nil and tostring(id):find(t[1]) ~= nil and CLOCK.now - t[3] < t[2]
end
local function esta(id)
	if H.faltan and tostring(id):find(H.faltan) then -- no está en esa carpeta
		return false
	end
	if tarda(id) then
		return false
	end
	if H.biblioteca and tostring(id):find("^rbxassetid") then -- un servidor de verdad: lo de la biblioteca se descarga
		return true
	end
	return INSTALADOS and ARCHIVOS[id] ~= nil or CODEX and tostring(id):find("drillverse_arte_2412", 1, true) ~= nil
end

local REGISTRO = {} -- todo lo que ha sonado: { t, id, vol, tono, grupo, donde, sound }
local ABIERTOS = {} -- sonidos con Play en marcha
local ETIQUETA = "" -- nombre de la escena, para el registro

function C3:ToHex()
	return string.format("%02x%02x%02x", math.floor(self.R * 255 + 0.5), math.floor(self.G * 255 + 0.5), math.floor(self.B * 255 + 0.5))
end

function C3:ToHSV()
	local max, min = math.max(self.R, self.G, self.B), math.min(self.R, self.G, self.B)
	local d, h = max - min, 0
	if d > 0 then
		h = if max == self.R then ((self.G - self.B) / d) % 6 elseif max == self.G then (self.B - self.R) / d + 2 else (self.R - self.G) / d + 4
	end
	return h / 6, if max > 0 then d / max else 0, max
end
function Color3.fromHSV(h, s, v)
	local function f(n)
		local k = (n + h * 6) % 6
		return v - v * s * math.max(0, math.min(k, 4 - k, 1))
	end
	return Color3.new(f(5), f(3), f(1))
end

local function sonando(s)
	if not rawget(s, "__desde") then
		return false
	elseif s.Looped then
		return true
	end
	return rawget(s, "__pos") + (CLOCK.now - rawget(s, "__desde")) * (s.PlaybackSpeed or 1) < (rawget(s, "__dura") or 1)
end
IS_A.Sound = {}
IS_A.SoundGroup = {}
local SM = {}
function SM.Play(s)
	rawset(s, "__pos", 0)
	rawset(s, "__desde", CLOCK.now)
	rawset(s, "__dura", ARCHIVOS[s.SoundId] or H.dura or 1)
	local punto = parentOf(s)
	local item = {
		t = CLOCK.now, id = s.SoundId, vol = s.Volume or 0.5, tono = s.PlaybackSpeed or 1, grupo = s.SoundGroup and s.SoundGroup.Name or "(ninguno)",
		donde = punto and punto.ClassName == "Attachment" and punto.WorldPosition or nil, sound = s, looped = s.Looped == true, escena = ETIQUETA,
	}
	table.insert(REGISTRO, item)
	item.n = #REGISTRO
	ABIERTOS[s] = item
end
function SM.Stop(s)
	rawset(s, "__desde", nil)
	if ABIERTOS[s] then
		ABIERTOS[s].fin = CLOCK.now
		ABIERTOS[s] = nil
	end
end
function SM.Pause(s)
	rawset(s, "__pos", s.TimePosition)
	rawset(s, "__desde", nil)
end
function SM.Resume(s)
	rawset(s, "__desde", CLOCK.now)
end
local antes = I.__index
I.__index = function(self, key)
	if rawget(self, "ClassName") == "Sound" then
		if key == "IsPlaying" then
			return sonando(self)
		elseif key == "TimePosition" then
			local desde = rawget(self, "__desde")
			local pos = (rawget(self, "__pos") or 0) + (if desde then (CLOCK.now - desde) * (self.PlaybackSpeed or 1) else 0)
			return pos
		elseif key == "TimeLength" then
			return rawget(self, "__dura") or ARCHIVOS[self.SoundId or ""] or 0
		elseif key == "IsLoaded" then
			return esta(self.SoundId or "")
		elseif SM[key] then
			return SM[key]
		end
	end
	if key == "Volume" or key == "PlaybackSpeed" then -- aparte, para enterarse de todos los cambios y no solo del primero
		return rawget(self, "__" .. key)
	end
	if key == "GetPropertyChangedSignal" then
		return function(this, name)
			return this:GetAttributeChangedSignal("prop:" .. name)
		end
	end
	return antes(self, key)
end
local escribe = I.__newindex
I.__newindex = function(self, key, value)
	if rawget(self, "ClassName") == "Sound" and key == "TimePosition" then
		rawset(self, "__pos", value)
		if rawget(self, "__desde") then
			rawset(self, "__desde", CLOCK.now)
		end
		return
	end
	if key == "Volume" or key == "PlaybackSpeed" then
		rawset(self, "__" .. key, value)
	else
		escribe(self, key, value)
	end
	if H.curvas and (key == "Volume" or key == "PlaybackSpeed") and (self.Looped and ABIERTOS[self] or self.Name == "Atenuacion") then
		table.insert(H.curvas, { ETIQUETA, CLOCK.now, self.SoundId or "musica", self.Volume or 1, self.PlaybackSpeed or 1, ABIERTOS[self] and ABIERTOS[self].n or 0 })
	end
	if key == "Parent" then
		if value then
			local s = rawget(value, "ChildAdded")
			if s then
				s:Fire(self)
			end
		end
		local s = rawget(self, "AncestryChanged")
		if s then
			s:Fire(self, value)
		end
	elseif key == "Visible" then
		local avisos = rawget(self, "__attrSignals")
		if avisos and avisos["prop:" .. key] then
			avisos["prop:" .. key]:Fire()
		end
	end
end
local destruye = I.Destroy
function I:Destroy()
	if rawget(self, "ClassName") == "Sound" then
		SM.Stop(self)
	end
	destruye(self)
end

local nuevoAzar = Random.new
Random.new = function(seed)
	local r = nuevoAzar(seed)
	function r:Shuffle(t)
		for i = #t, 2, -1 do
			local j = self:NextInteger(1, i)
			t[i], t[j] = t[j], t[i]
		end
	end
	return r
end

-- Un cliente con su jugador, su cámara y los módulos reales.
function H.cliente(o)
	o = o or {}
	table.clear(REGISTRO)
	table.clear(ABIERTOS)
	local W = H.world({ studio = o.studio })
	local run = W.service("RunService")
	function run:IsServer() return false end
	function run:IsClient() return true end
	W.G.TweenInfo = { new = function(t, estilo, dir) return { Time = t or 1, EasingStyle = estilo, EasingDirection = dir } end }
	W.G.NumberRange = { new = function(x, y) return { Min = x, Max = y or x } end }
	local tweens = W.service("TweenService")
	function tweens:Create(objeto, info, metas)
		local tween = { vivo = false }
		function tween:Play()
			self.vivo = true
			local desde, ini = {}, CLOCK.now
			for k in metas do
				desde[k] = objeto[k] or 0
			end
			task.spawn(function()
				while self.vivo do
					local u = if info.Time > 0 then math.min((CLOCK.now - ini) / info.Time, 1) else 1
					for k, meta in metas do
						if type(meta) == "number" then
							objeto[k] = desde[k] + (meta - desde[k]) * u
						end
					end
					if u >= 1 then
						self.vivo = false
						return
					end
					task.wait(1 / 60)
				end
			end)
		end
		function tween:Cancel()
			self.vivo = false
		end
		return tween
	end
	W.pedidos = {}
	local content = W.service("ContentProvider")
	function content:PreloadAsync(lista)
		for _, s in lista do
			table.insert(W.pedidos, s.SoundId)
		end
		for _, s in lista do -- como el de verdad: no vuelve hasta que ha contestado el último
			while tarda(s.SoundId) do
				task.wait(1 / 60)
			end
		end
	end
	function content:GetAssetFetchStatus(id)
		return if esta(id) then Enum.AssetFetchStatus.Success elseif tarda(id) then Enum.AssetFetchStatus.Loading else Enum.AssetFetchStatus.Failure
	end
	W.service("SoundService")
	local terreno = Instance.new("Terrain", W.workspace)
	rawset(terreno, "Name", "Terrain")
	W.camara = { CFrame = CFrame.new(0, 8, 0) }
	rawset(W.workspace, "CurrentCamera", W.camara)
	W.yo = W.newPlayer({ userId = 77, position = o.posicion or Vector3.new(0, 5, 0) })
	rawset(W.Players, "LocalPlayer", W.yo)
	function W.control(nombre)
		return W.require("client/Client/Controllers/" .. nombre)
	end
	W.sonido = W.control("SoundController")
	return W
end

local function archivoDe(id)
	return tostring(id):match("([^/]+)%.%w+$") or tostring(id)
end
-- Lo que ha sonado desde una marca: lista de nombres de archivo, o cuántos casan con un patrón.
function H.marca()
	return #REGISTRO
end
function H.oido(desde, patron)
	local lista = {}
	for i = desde + 1, #REGISTRO do
		local nombre = archivoDe(REGISTRO[i].id)
		if not patron or nombre:find(patron) then
			table.insert(lista, { nombre = nombre, t = REGISTRO[i].t, vol = REGISTRO[i].vol, tono = REGISTRO[i].tono, grupo = REGISTRO[i].grupo, donde = REGISTRO[i].donde, sound = REGISTRO[i].sound })
		end
	end
	return lista
end
function H.nombres(desde, patron)
	local n = {}
	for _, x in H.oido(desde, patron) do
		table.insert(n, x.nombre)
	end
	return table.concat(n, " ")
end
function H.escena(nombre)
	ETIQUETA = nombre
end
-- Escribe el registro para mezcla.js: una línea por sonido y, en los bucles, su volumen y su tono según cambian.
function H.graba(W)
	local cam = W.camara.CFrame.Position
	for _, x in REGISTRO do
		local d = if x.donde then (x.donde - cam).Magnitude else 0
		print(string.format("@%s\t%.4f\t%s\t%.5f\t%.5f\t%s\t%.1f\t%s\t%.4f\t%d", x.escena, x.t, archivoDe(x.id), x.vol, x.tono, x.grupo, d, if x.looped then "bucle" else "uno", x.fin or 0, x.n))
	end
	print(string.format("@#%s\t%.4f\t%.4f", ETIQUETA, 1000, CLOCK.now))
	for _, c in H.curvas or {} do
		print(string.format("@~%s\t%.4f\t%s\t%.5f\t%.5f\t%d", c[1], c[2], archivoDe(c[3]), c[4], c[5], c[6]))
	end
end
-- Una roca de verdad: atributos del servidor y pieza con sitio.
function H.roca(W, datos)
	local roca = Instance.new("Part")
	roca.Name = "Roca"
	roca.Position = datos.posicion or Vector3.new(0, 4, -8)
	for k, v in datos.atributos or {} do
		roca:SetAttribute(k, v)
	end
	roca:SetAttribute("RockId", datos.id)
	roca:SetAttribute("HP", datos.hp or 10)
	roca:SetAttribute("MaxHP", datos.max or datos.hp or 10)
	if datos.fila then
		roca:SetAttribute("Fila", datos.fila)
	end
	roca.Parent = datos.padre or W.workspace
	return roca
end

local function igual(a, b, texto)
	if a ~= b then
		error(string.format("%s: esperaba %s y salió %s", texto or "", tostring(b), tostring(a)), 2)
	end
end
local function cierto(x, texto)
	if not x then
		error(texto or "no se cumple", 2)
	end
end
function FIN()
	print(string.format("%d bien, %d mal", H.results.pass, H.results.fail))
	if H.results.fail > 0 then
		error("fallan: " .. table.concat(H.results.failed, " · "), 0)
	end
end
