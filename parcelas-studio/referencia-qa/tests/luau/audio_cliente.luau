-- Pruebas de sonido y música sin Studio (19-12-2026). Simula lo mínimo de Roblox (reloj, tareas,
-- Sound, SoundGroup, TweenService) y ejecuta el código real de SoundController, MusicController,
-- AudioSettings, AudioAjustes y la tabla de avisos de Audio.client. SRC lo antepone audio_cliente.py.
-- No mide volúmenes reales: eso solo se puede oír en Play.
local failures, passes = 0, 0
local function check(cond, label)
	if cond then
		passes += 1
	else
		failures += 1
		print("  FALLA: " .. label)
	end
end

------------------------------------------------------------------ reloj y planificador
local now = 0
local queue = {} -- { at, co/fn, args }
local function fakeClock() return now end
local function schedule(at, co, args) table.insert(queue, { at = at, co = co, args = args }) end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then error(err) end
end
local task = {}
function task.spawn(f, ...) local co = coroutine.create(f); resume(co, ...); return co end
function task.defer(f, ...) local co = coroutine.create(f); schedule(now, co, { ... }); return co end
function task.delay(t, f, ...) local co = coroutine.create(f); schedule(now + t, co, { ... }); return co end
function task.wait(t) schedule(now + (t or 0.03), coroutine.running(), {}); coroutine.yield(); return t end
local function advance(dt)
	local target = now + dt
	while true do
		local best, bi
		for i, e in queue do
			if e.at <= target and (not best or e.at < best.at) then best, bi = e, i end
		end
		if not best then break end
		table.remove(queue, bi)
		now = math.max(now, best.at)
		if coroutine.status(best.co) == "suspended" then resume(best.co, table.unpack(best.args)) end
	end
	now = target
end

------------------------------------------------------------------ valores
local V3 = {}
V3.__index = function(t, k) if k == "Magnitude" then return math.sqrt(t.X ^ 2 + t.Y ^ 2 + t.Z ^ 2) end return V3[k] end
V3.__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, V3) end
V3.__add = function(a, b) return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, Z = a.Z + b.Z }, V3) end
V3.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	return setmetatable({ X = a.X * b, Y = a.Y * b, Z = a.Z * b }, V3)
end
V3.__div = function(a, b) return setmetatable({ X = a.X / b, Y = a.Y / b, Z = a.Z / b }, V3) end
V3.__unm = function(a) return setmetatable({ X = -a.X, Y = -a.Y, Z = -a.Z }, V3) end
local Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end }
local Color3 = { fromRGB = function(r, g, b) return { r = r, g = g, b = b, ToHex = function() return string.format("%02x%02x%02x", r, g, b) end } end,
}
Color3.new = function(r, g, b) return Color3.fromRGB(r * 255, g * 255, b * 255) end
local function passthrough() return setmetatable({}, { __index = function() return passthrough end, __call = function() return {} end }) end
local Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, k2) return k .. "." .. k2 end }) end })
local TweenInfo = { new = function(t) return { time = t } end }
local NumberRange = { new = function(a, b) return { a, b } end }
local UDim2 = setmetatable({}, { __index = function() return function(...) return { ... } end end })
local UDim = UDim2
local Vector2 = UDim2

local rng = { state = 12345 }
local Random = { new = function()
	return {
		NextNumber = function(_, a, b) rng.state = (rng.state * 1103515245 + 12345) % 2147483648; return a + (b - a) * (rng.state / 2147483648) end,
		Shuffle = function(self, t) for i = #t, 2, -1 do local j = 1 + math.floor(self:NextNumber(0, 1) * i) % i; t[i], t[j] = t[j], t[i] end end,
	}
end }

------------------------------------------------------------------ instancias
local created = {} -- todos los Sound creados
local TweenService = { active = 0 }
function TweenService:Create(inst, info, props)
	local tween = { cancelled = false, playing = false }
	function tween:Play()
		self.playing = true
		schedule(now + (info.time or 0), coroutine.create(function()
			if not self.cancelled then for k, v in props do inst[k] = v end end
		end), {})
	end
	function tween:Cancel() self.cancelled = true end
	return tween
end

local function newInstance(class)
	local o = { ClassName = class, Name = class, children = {} }
	function o:IsA(c) return self.ClassName == c end
	function o:GetAttribute(k) return self.attrs and self.attrs[k] end
	function o:WaitForChild(n) return self.children[n] end
	function o:FindFirstChild(n) return self.children[n] end
	if class == "BindableEvent" then
		local listeners = {}
		o.Event = { Connect = function(_, f) table.insert(listeners, f) return { Disconnect = function() end } end }
		function o:Fire(...) for _, f in listeners do f(...) end end
	end
	if class == "Sound" then
		o.Volume, o.PlaybackSpeed, o.IsPlaying, o.TimePosition, o.TimeLength, o.IsLoaded, o.Looped = 0.5, 1, false, 0, 1.0, true, false
		o.plays, o.stops, o.token = 0, 0, 0
		function o:Play()
			self.IsPlaying = true
			self.plays += 1
			self.token += 1
			local tk = self.token
			if not self.Looped then
				if self.Name:find("^Musica") then self.TimeLength = 120 end
				local len = self.TimeLength
				schedule(now + len / math.max(self.PlaybackSpeed, 0.01), coroutine.create(function()
					if self.token == tk and self.IsPlaying then self.IsPlaying = false end
				end), {})
			end
		end
		function o:Stop() self.IsPlaying = false; self.stops += 1; self.TimePosition = 0 end
		function o:Pause() self.IsPlaying = false; self.paused = true end
		function o:Resume() self.IsPlaying = true; self.paused = false end
		table.insert(created, o)
	end
	return o
end
local Instance = { new = newInstance }

local workspace = newInstance("Workspace")
workspace.Terrain = newInstance("Terrain")
workspace.CurrentCamera = { CFrame = { Position = Vector3.new(0, 0, 0) } }

local ReplicatedStorage = newInstance("ReplicatedStorage")
local Shared = newInstance("Folder")
ReplicatedStorage.children.Shared = Shared
ReplicatedStorage.attrs = {}
function ReplicatedStorage:GetAttribute(k) return self.attrs[k] end

local localPlayer = newInstance("Player")
localPlayer.Character = nil
local PlayerGui = newInstance("PlayerGui")
localPlayer.children.PlayerGui = PlayerGui
local Players = { LocalPlayer = localPlayer }
function Players.PlayerRemoving() end
Players.PlayerRemoving = { Connect = function() end }

local services = { ReplicatedStorage = ReplicatedStorage, TweenService = TweenService, Players = Players,
	SoundService = newInstance("SoundService"), ContentProvider = { PreloadAsync = function() end },
	ServerScriptService = newInstance("ServerScriptService") }
local game = { GetService = function(_, n) return services[n] or newInstance(n) end }

------------------------------------------------------------------ carga de módulos
local modules = {} -- por nombre
local function env(extra)
	local e = setmetatable({
		os = { clock = fakeClock, time = os.time }, task = task, game = game, workspace = workspace, Instance = Instance,
		Vector3 = Vector3, Color3 = Color3, Enum = Enum, TweenInfo = TweenInfo, NumberRange = NumberRange, Random = Random,
		UDim2 = UDim2, UDim = UDim, Vector2 = Vector2, pcall = pcall, script = { Parent = {} },
		require = function(m) return m end,
	}, { __index = _G })
	for k, v in extra or {} do e[k] = v end
	return e
end
local function load(name, extra)
	local src = SRC[name]
	local fn, err = loadstring(src, name)
	if not fn then error(name .. ": " .. tostring(err)) end
	setfenv(fn, env(extra))
	return fn
end

local Assets = load("assets")()
local Fields = load("fields")()
Shared.children.Config = { children = {} }
local sharedConfig = { Assets = Assets, Fields = Fields }
-- game.Shared:WaitForChild("Shared").Config.Assets
Shared.WaitForChild = function(_, n) return n end
-- Los módulos hacen require(Shared.Config.Assets): Shared.Config = tabla con Assets y Fields.
Shared.Config = sharedConfig
ReplicatedStorage.children.Shared = Shared
sharedConfig.Treasures = load("treasures")()
sharedConfig.LuckyBlock = load("lucky")()
sharedConfig.Miners = load("miners")()
local Firmas = load("firmas", { script = { Parent = { Config = sharedConfig } } })()
Shared.Firmas = Firmas
Shared.Zonas = load("zonas", { script = { Parent = { Config = sharedConfig } } })()

local Sound = load("sound", { script = { Parent = { SoundController = nil } } })()
local function findSounds(pred) local t = {} for _, s in created do if pred(s) then table.insert(t, s) end end return t end
local function playingCount() local n = 0 for _, s in created do if s.IsPlaying then n += 1 end end return n end
local function playsOf(id) local n = 0 for _, s in created do if s.SoundId == id then n += s.plays end end return n end

------------------------------------------------------------------ PRUEBAS
print("== SoundController")

-- 1. Repetición: 20 golpes en 0.2 s con el mismo material solo suenan cada 0.04 s
local rock = newInstance("Part")
rock.attrs = { RockId = "x", HP = 10, MaxHP = 10 }
rock.Position = Vector3.new(0, 0, 5)
local before = #created
for i = 1, 20 do
	Sound.hit(rock, Vector3.new(0, 0, 5))
	advance(0.01)
end
local hitPlays = 0
for _, s in created do hitPlays += s.plays end
-- 20 intentos, 10 ms: gap 0.04 => unos 5 golpes (cada uno son 2 capas)
check(hitPlays <= 5 * 2 + 2, "golpes seguidos limitados por gap (reproducciones: " .. hitPlays .. ")")
check(hitPlays >= 4 * 2, "los golpes siguen sonando a ritmo (reproducciones: " .. hitPlays .. ")")
advance(3)

-- 2. Golpes a ritmo normal (8/s) no se pierden
local ids = {}
local c0 = 0
for _, s in created do c0 += s.plays end
for i = 1, 8 do Sound.hit(rock, Vector3.new(0, 0, 5)); advance(0.125) end
local c1 = 0
for _, s in created do c1 += s.plays end
check(c1 - c0 >= 8 * 2 - 0, "8 golpes/s suenan todos (" .. (c1 - c0) .. " capas)")
advance(3)

-- 3. Presupuesto de voces: roturas ajenas seguidas se limitan, pero venta y premio siguen sonando
for i = 1, 30 do
	Sound.rockBroken(Vector3.new(i * 2, 0, 0), Color3.fromRGB(1, 2, 3))
	advance(0.09)
end
check(playingCount() <= 26, "voces simultáneas dentro del presupuesto (" .. playingCount() .. ")")
advance(5)
-- Muchos sonidos distintos de adorno a la vez (todos los materiales): el presupuesto los recorta
local names = {}
for name in Assets.Sounds do
	if name:match("^hit_") or name:match("^crack_") or name:match("^break_") then table.insert(names, name) end
end
table.sort(names)
local peak = 0
for round = 1, 3 do
	for _, name in names do
		Sound.play(name, Vector3.new(0, 0, 5))
		advance(0.03)
		peak = math.max(peak, playingCount())
	end
end
check(peak <= 26, "pico de voces con todos los materiales a la vez: " .. peak .. " (presupuesto 24)")
check(peak >= 10, "el presupuesto no apaga todo: pico " .. peak)
local okSell = Sound.play("sell")
check(okSell == true, "la venta suena aunque haya muchas voces")
advance(0.2)
check(Sound.play("reveal_3") == true, "un premio raro suena con muchas voces")
advance(5)

-- 4. Lejos de la cámara no se crea voz
workspace.CurrentCamera.CFrame.Position = Vector3.new(0, 0, 0)
local n0 = #created
local ok = Sound.play("break_stone", Vector3.new(500, 0, 0))
check(ok == false and #created == n0, "sonido a 500 studs no se reproduce ni crea voces")
check(Sound.play("break_stone", Vector3.new(30, 0, 0)) == true, "sonido cercano sí suena")
advance(5)

-- 5. Ajustes: silenciar todo
Sound.setVolume("master", 0)
advance(0.2)
local before5 = 0
for _, s in created do before5 += s.plays end
check(Sound.play("sell") == false, "con todo silenciado play devuelve false")
Sound.hit(rock, Vector3.new(0, 0, 5))
local after5 = 0
for _, s in created do after5 += s.plays end
check(after5 == before5, "silenciado no arranca ninguna voz")
check(Sound.audible("music") == false and Sound.audible("sfx") == false, "audible() refleja el silencio")
Sound.setVolume("master", 1)
advance(0.2)
check(Sound.play("sell") == true, "al activar el sonido vuelve a sonar")
advance(3)

-- 6. Volúmenes: nivel al cuadrado y valores inválidos
Sound.setVolume("sfx", 0.5)
advance(0.2)
check(Sound.getVolume("sfx") == 0.5, "getVolume devuelve el nivel")
Sound.setVolume("sfx", 0 / 0)
check(Sound.getVolume("sfx") == 0.5, "NaN no cambia el volumen")
Sound.setVolume("sfx", 7)
check(Sound.getVolume("sfx") == 1, "volumen se recorta a 1")
Sound.setVolume("sfx", 0)
check(Sound.audible("sfx") == false and Sound.audible("music") == true, "sfx a 0 no apaga la música")
Sound.setVolume("sfx", 0.9)
Sound.setVolume("music", 0.7)
advance(0.3)

-- 7. Duck: uno largo y luego uno corto no devuelven la música antes de tiempo
local duckGroup = Sound.musicOutput
duckGroup.Volume = 1
Sound.duck(7)
advance(0.3)
check(math.abs(duckGroup.Volume - 0.35) < 1e-6, "duck largo baja la música")
Sound.duck(2.5, 0.5)
advance(3)
check(math.abs(duckGroup.Volume - 0.35) < 1e-6, "duck corto no devuelve la música en mitad del largo (vol " .. duckGroup.Volume .. ")")
advance(5)
check(math.abs(duckGroup.Volume - 1) < 1e-6, "la música vuelve al acabar el duck (vol " .. duckGroup.Volume .. ")")

-- 8. Voz robada con fundido en curso no queda muda
advance(5)
local weight = "rbxasset://sounds/action_jump_land.mp3"
Sound.play("hit_stone", Vector3.new(0, 0, 5)); advance(0.05)
Sound.play("hit_stone", Vector3.new(0, 0, 5)); advance(0.05)
Sound.play("hit_stone", Vector3.new(0, 0, 5)); advance(0.05)
Sound.play("hit_stone", Vector3.new(0, 0, 5)); advance(0.045) -- t = 0.195 : la 1.ª ya tiene su fundido (cut 0.15) en marcha
Sound.play("hit_stone", Vector3.new(0, 0, 5))
advance(0.1) -- el fundido de la voz robada (empezó en 0.15) aún está en curso
local weights = findSounds(function(s) return s.SoundId == weight and s.Parent and s.Parent.Name == "SonidoDrillverse" end)
local silentButPlaying = 0
for _, s in weights do if s.IsPlaying and s.Volume < 0.01 then silentButPlaying += 1 end end
check(silentButPlaying == 0, "ninguna voz robada queda sonando a volumen 0")
advance(3)

-- 9. Racha: sube de nota y se reinicia
local note1 = nil
Sound.hit(rock, Vector3.new(0, 0, 5))
Sound.rockBroken(rock.Position, Color3.fromRGB(1, 2, 3))
check(Sound.streak() == 1, "primera rotura propia: racha 1")
advance(0.2)
Sound.hit(rock, Vector3.new(0, 0, 5))
Sound.rockBroken(rock.Position, Color3.fromRGB(1, 2, 3))
check(Sound.streak() == 2, "segunda rotura propia: racha 2")
advance(12)
Sound.hit(rock, Vector3.new(0, 0, 5))
Sound.rockBroken(rock.Position, Color3.fromRGB(1, 2, 3))
check(Sound.streak() == 1, "tras 9 s sin romper la racha vuelve a 1")
advance(3)

-- 10. Compra y mejora: misma familia
advance(1)
Sound.play("upgrade"); advance(0.05)
check(Sound.play("buy") == false, "buy tras upgrade no se superpone")
advance(1)
check(Sound.play("buy") == true, "buy suena solo")
advance(0.05)
check(Sound.play("upgrade") == true, "upgrade tras buy sí suena y manda")
advance(3)

-- 11. Todos los sonidos usados existen en Assets
for _, name in { "click", "error", "buy", "sell", "bag_full", "reward", "level_up", "upgrade", "unlock", "notice", "reveal_1", "reveal_5", "streak_big", "flake" } do
	check(Assets.Sounds[name] ~= nil, "existe Assets.Sounds." .. name)
end
-- ningún id nuevo: todas las tomas de upgrade/unlock/notice reutilizan tomas ya presentes
local known = {}
for n, def in Assets.Sounds do
	if n ~= "upgrade" and n ~= "unlock" and n ~= "notice" then
		for _, l in def.layers do for _, t in l.takes do known[t[1]] = true end end
	end
end
for _, n in { "upgrade", "unlock", "notice" } do
	for _, l in Assets.Sounds[n].layers do for _, t in l.takes do check(known[t[1]], n .. " usa una toma que ya existía (" .. tostring(t[1]) .. ")") end end
end

-- 12. Importancias: con el cupo de adornos lleno, tu rotura y su nota siguen entrando
advance(5)
local mixNames = {}
local CLASSIC = { stone = true, crystal = true, ice = true, metal = true, lava = true, cosmic = true }
for name in Assets.Sounds do
	local material = name:match("^crack_(%a+)$") or name:match("^hit_(%a+)$")
	if material and CLASSIC[material] then table.insert(mixNames, name) end -- los seis de siempre: misma prueba que antes
end
table.sort(mixNames)
for round = 1, 6 do
	for _, name in mixNames do Sound.play(name, Vector3.new(0, 0, 5), 1, 1, 1); advance(0.01) end
end
local busy = playingCount()
check(busy >= 16, "cupo de adornos lleno para la prueba (" .. busy .. ")")
check(busy <= 19, "los adornos no pasan de su cupo de 18 voces (" .. busy .. ")")
local slamId = "rbxassetid://" .. Assets.Sounds.break_stone.layers[1].takes[1][1]
local dingId = "rbxassetid://" .. Assets.Sounds.streak.layers[1].takes[1][1]
local s0, d0 = playsOf(slamId), playsOf(dingId)
rock.attrs.RockId = "x"
Sound.hit(rock, Vector3.new(0, 0, 5))
Sound.rockBroken(rock.Position, Color3.fromRGB(1, 2, 3))
check(playsOf(slamId) > s0, "tu rotura entra aunque los adornos llenen su cupo")
check(playsOf(dingId) > d0, "la nota de la racha entra aunque los adornos llenen su cupo")
advance(5)

-- 13. Gemas: dos casi a la vez suenan las dos, separadas; una avalancha no llega tarde
local pickId = "rbxassetid://" .. Assets.Sounds.pickup.layers[1].takes[1][1]
local p0 = playsOf(pickId)
Sound.collect(1, 1)
Sound.collect(2, 1) -- misma vuelta de reloj
advance(0.01)
check(playsOf(pickId) - p0 == 1, "la segunda gema espera su turno")
advance(0.1)
check(playsOf(pickId) - p0 == 2, "las dos gemas acaban sonando (" .. (playsOf(pickId) - p0) .. ")")
advance(2)
local p1 = playsOf(pickId)
for i = 1, 20 do Sound.collect(i, 3) end
advance(2)
local heard = playsOf(pickId) - p1
check(heard >= 6 and heard <= 8, "avalancha de 20 gemas: solo las que caben en 0,3 s (" .. heard .. ")")
advance(2)

-- 14. Compras: cada petición con su sonido
local upId = "rbxassetid://" .. Assets.Sounds.upgrade.layers[1].takes[1][1] -- DING
local coinId = "rbxassetid://" .. Assets.Sounds.buy.layers[2].takes[1][1]
local function total() local n = 0 for _, s in created do n += s.plays end return n end
local t0 = total()
Sound.purchased("SetFollower")
Sound.purchased("SetSkin")
advance(0.5)
check(total() == t0, "seguir a un robot o ponerse un aspecto no suena a compra")
Sound.purchased("BuyMiner")
advance(0.5)
check(total() > t0, "comprar un robot suena")
advance(2)
-- tres mejoras seguidas suben de nota
local speeds = {}
for i = 1, 3 do
	local before = {}
	for _, s in created do if s.SoundId == upId then before[s] = s.plays end end
	Sound.purchased("Upgrade")
	for _, s in created do
		if s.SoundId == upId and s.plays > (before[s] or 0) then table.insert(speeds, s.PlaybackSpeed) end
	end
	advance(0.4)
end
check(#speeds == 3, "tres mejoras seguidas suenan las tres (" .. #speeds .. ")")
check(#speeds == 3 and speeds[2] > speeds[1] and speeds[3] > speeds[2], "cada mejora seguida suena más aguda")
advance(3)
local before4 = {}
for _, s in created do if s.SoundId == upId then before4[s] = s.plays end end
Sound.purchased("Upgrade")
local again
for _, s in created do if s.SoundId == upId and s.plays > (before4[s] or 0) then again = s.PlaybackSpeed end end
check(again and math.abs(again - speeds[1]) < 0.2, "pasado un rato la escalera vuelve a empezar")
advance(0.05)
check(Sound.play("buy") == false, "un buy pegado a una mejora no se oye encima")
advance(2)

------------------------------------------------------------------ MUSICA
print("== MusicController")
local MusicController = load("music", { script = { Parent = { SoundController = Sound } } })
-- MusicController hace require(script.Parent.SoundController): require devuelve el módulo pasado
MusicController = MusicController()
local mrs = ReplicatedStorage.children
-- carácter en el centro de la zona 1
local character = newInstance("Model")
local root = newInstance("Part")
character.children.HumanoidRootPart = root
root.Position = Vector3.new(0, 0, 0)
localPlayer.Character = character
Sound.setVolume("music", 0.7)
Sound.setVolume("sfx", 0.9)
MusicController.start()
advance(1)
local ctx, snd = MusicController.current()
check(ctx == "hub", "arranca en el hub (contexto " .. tostring(ctx) .. ")")
check(snd and snd.IsPlaying, "suena la primera pista")
check(snd and snd.SoundGroup == Sound.musicOutput, "la música pasa por su grupo (Atenuacion)")
advance(4)
check(snd.Volume > 0.01, "la música entra con fundido (vol " .. snd.Volume .. ")")
local playsBefore = snd.plays

-- música a 0: se pausa, no se cambia de pista
Sound.setVolume("music", 0)
advance(1)
check(snd.IsPlaying == false and snd.paused == true, "música en 0: la pista se pausa")
root.Position = Fields[1].center -- cambia de zona estando en silencio
advance(2)
local c2 = MusicController.current()
check(c2 == "hub", "con la música en 0 no cambia de pista (" .. tostring(c2) .. ")")
Sound.setVolume("music", 0.7)
advance(1)
check(snd.IsPlaying or select(1, MusicController.current()) ~= "hub", "al subir la música sigue o cambia sin quedarse muda")
advance(8)
local c3, snd3 = MusicController.current()
check(c3 == "meadow", "tras recuperar la música se pone la de la zona (" .. tostring(c3) .. ")")
check(snd3.IsPlaying, "la pista de la zona suena")

-- todo silenciado: pausa también el ambiente
Sound.setVolume("master", 0)
advance(1)
local anyPlaying = 0
for _, s in created do if s.IsPlaying and (s.Name == "Musica1" or s.Name == "Musica2" or s.Name == "Ambiente1" or s.Name == "Ambiente2") then anyPlaying += 1 end end
check(anyPlaying == 0, "silenciar todo pausa música y ambiente (" .. anyPlaying .. " sonando)")
Sound.setVolume("master", 1)
advance(2)
anyPlaying = 0
for _, s in created do if s.IsPlaying and (s.Name == "Musica1" or s.Name == "Musica2" or s.Name == "Ambiente1" or s.Name == "Ambiente2") then anyPlaying += 1 end end
check(anyPlaying >= 2, "al activar el sonido vuelven música y ambiente (" .. anyPlaying .. ")")

-- Escena del menú principal: manda sobre la zona; al quitarla vuelve la del sitio.
MusicController.setScene("menu")
advance(3)
local cm, sm = MusicController.current()
check(cm == "menu", "con la escena «menu» suena la música del menú (" .. tostring(cm) .. ")")
check(sm and sm.IsPlaying and sm.SoundId == "rbxassetid://" .. Assets.Music.menu[1][1], "la pista del menú es la de Assets.Music.menu")
local ambOn = 0
for _, s in created do if s.IsPlaying and (s.Name == "Ambiente1" or s.Name == "Ambiente2") and s.Volume > 0.01 then ambOn += 1 end end
advance(3)
ambOn = 0
for _, s in created do if s.IsPlaying and (s.Name == "Ambiente1" or s.Name == "Ambiente2") then ambOn += 1 end end
check(ambOn == 0, "en el menú no suena el ambiente de la zona (" .. ambOn .. ")")
MusicController.setScene(nil)
advance(4)
check(select(1, MusicController.current()) == "meadow", "al pulsar JUGAR vuelve la música de la zona")

-- Región: en el Bosque, fuera de las zonas, suena la del bosque; una zona manda sobre la región.
root.Position = Assets.MusicRegions[1].center + Vector3.new(30, 2, 30)
advance(12)
check(select(1, MusicController.current()) == "bosque", "en el Bosque Salvaje suena la región (" .. tostring(select(1, MusicController.current())) .. ")")
root.Position = Fields[3].area.center + Vector3.new(120, 3, 90)
advance(12)
check(select(1, MusicController.current()) == "coral", "en el mapa de la Playa suena su música (" .. tostring(select(1, MusicController.current())) .. ")")
root.Position = Vector3.new(2000, 7, -100)
advance(12)
check(select(1, MusicController.current()) == "hub", "en el campamento suena la de la plaza (" .. tostring(select(1, MusicController.current())) .. ")")
root.Position = Vector3.new(0, 0, 0)
advance(12)
check(select(1, MusicController.current()) == "hub", "fuera del Bosque y de las zonas vuelve la plaza (" .. tostring(select(1, MusicController.current())) .. ")")
-- El menú sin silencio entre vueltas: la pista termina y vuelve a entrar enseguida.
MusicController.setScene("menu")
advance(3)
local _, menuSnd = MusicController.current()
menuSnd.TimePosition = (menuSnd.TimeLength or 120) - 1
advance(4)
local _, menuSnd2 = MusicController.current()
check(menuSnd2 and menuSnd2.IsPlaying, "la música del menú vuelve a empezar sin silencio largo")
MusicController.setScene(nil)
advance(4)
for id, list in Assets.Music do
	for _, track in list do
		check(type(track[1]) == "number" and track[1] > 0 and type(track[2]) == "number", "pista válida en " .. id)
	end
end

------------------------------------------------------------------ AUDIOSETTINGS
print("== AudioSettings")
local callbacks = {}
local saved = {}
local remote = newInstance("RemoteFunction")
function remote:InvokeServer(action, v)
	if action == "load" then return { music = 0.4, sfx = 0.6, muted = false } end
	table.insert(saved, v)
	return true
end
ReplicatedStorage.children.AudioAjustes = remote
local function dummy(props)
	local o = newInstance("Frame")
	o.Activated = { Connect = function(_, f) o.cb = f end }
	return o
end
local Ui = {
	make = function(class, parent, props) local o = dummy(props); o.props = props; if props and props.Name then callbacks[props.Name] = o end o.Parent = parent return o end,
	text = function(parent, props) local o = dummy(props); o.props = props; return o end,
	button = function(parent, props, _, cb) local o = dummy(props); o.cb = cb; o.props = props; if props.Name then callbacks[props.Name] = o end return o, dummy() end,
	scaled = function() end,
}
local AudioSettings = load("settings", { script = { Parent = { SoundController = Sound, Ui = Ui } } })()
-- require(script.Parent.Ui) -> Ui; require(SoundController) -> Sound : require devuelve el argumento
-- como script.Parent.X ya es el módulo, funciona.
AudioSettings.start()
advance(1)
check(Sound.getVolume("music") == 0.7 or Sound.getVolume("music") == 0.4, "ajustes aplicados al arrancar")
advance(0.5)
check(math.abs(Sound.getVolume("music") - 0.4) < 1e-6 and math.abs(Sound.getVolume("sfx") - 0.6) < 1e-6, "ajustes guardados se cargan del servidor")
callbacks.musicMas.cb()
callbacks.musicMas.cb()
callbacks.musicMas.cb()
advance(0.1)
check(math.abs(Sound.getVolume("music") - 0.7) < 1e-6, "+ sube la música de 40 a 70 %")
check(#saved == 0, "no guarda en cada pulsación")
advance(1)
check(#saved == 1 and math.abs(saved[1].music - 0.7) < 1e-6, "guarda una sola vez tras un respiro")
callbacks.sfxMenos.cb()
check(#saved == 1, "cambio nuevo aún sin guardar")
-- abrir y cerrar el panel guarda enseguida
local panelBtn = callbacks.Sonido
panelBtn.cb() -- abre
advance(0.01)
panelBtn.cb() -- cierra: guarda sin esperar
advance(0.01)
check(#saved == 2 and math.abs(saved[2].sfx - 0.5) < 1e-6, "cerrar el panel guarda al momento el último cambio")
callbacks.Silenciar.cb()
advance(0.2)
check(Sound.audible("sfx") == false, "Silenciar todo calla efectos y música")
callbacks.Silenciar.cb()
advance(0.2)
check(Sound.audible("sfx") == true, "Activar sonido los devuelve")
-- Botones de sí/no del menú principal.
local changes = 0
AudioSettings.Changed:Connect(function() changes += 1 end)
local before = Sound.getVolume("music")
AudioSettings.toggle("music")
check(Sound.getVolume("music") == 0 and not AudioSettings.isOn("music"), "menú: apagar la música la deja a 0")
check(changes >= 1, "menú: avisa del cambio para pintar la X")
AudioSettings.toggle("music")
check(math.abs(Sound.getVolume("music") - before) < 1e-6 and AudioSettings.isOn("music"), "menú: encenderla devuelve el volumen de antes")
AudioSettings.toggle("sfx")
check(not AudioSettings.isOn("sfx") and AudioSettings.isOn("music"), "menú: apagar efectos no toca la música")
callbacks.Silenciar.cb()
AudioSettings.toggle("sfx")
check(AudioSettings.isOn("sfx") and Sound.audible("sfx"), "menú: encender efectos quita «silenciar todo»")
local savedBefore = #saved
advance(1.2)
check(#saved > savedBefore, "menú: los cambios se guardan como los del panel")

------------------------------------------------------------------ AUDIOAJUSTES (servidor)
print("== AudioAjustes server")
local data = {}
local DataService = { get = function() return data end }
local srv = newInstance("ServerScriptService")
local srvEnv = { script = { Parent = {} } }
local selfProxy = setmetatable({}, { __index = function() return function(self) return self end end })
local fn = load("ajustes", { require = function() return DataService end, game = {
	GetService = function(_, n) if n == "Players" then return Players end if n == "ReplicatedStorage" then return ReplicatedStorage end return selfProxy end } })
-- crea RemoteFunction que captura OnServerInvoke
local createdRemote
local oldNew = Instance.new
Instance.new = function(c) local o = oldNew(c); if c == "RemoteFunction" then createdRemote = o end return o end
local okRun, errRun = pcall(fn)
Instance.new = oldNew
check(okRun, "AudioAjustes.server carga (" .. tostring(errRun) .. ")")
if createdRemote and createdRemote.OnServerInvoke then
	local player = { Parent = true }
	check(createdRemote.OnServerInvoke(player, "save", { music = 0.5, sfx = 2, muted = true }) == true, "guarda ajustes válidos")
	check(data.audio.sfx == 1 and data.audio.music == 0.5 and data.audio.muted == true, "recorta a 0-1")
	check(createdRemote.OnServerInvoke(player, "save", { music = 0.1 }) == nil, "segundo guardado inmediato se ignora (freno)")
	advance(0.5)
	check(createdRemote.OnServerInvoke(player, "save", { music = 0.1, sfx = "x", muted = "si" }) == true, "pasado el freno vuelve a guardar")
	check(data.audio.sfx == 0.9 and data.audio.muted == false, "valores no válidos caen al valor por defecto")
	advance(0.5)
	local loaded = createdRemote.OnServerInvoke(player, "load")
	check(type(loaded) == "table" and loaded.music == 0.1, "carga lo guardado")
end

------------------------------------------------------------------ AVISOS
print("== Audio.client · avisos")
local chunk = SRC.audioclient
local a = chunk:find("local NOTICES", 1, true)
local b = chunk:find("on(\"Notify\"", 1, true)
local noticeSrc = chunk:sub(a, b - 1) .. "\nreturn NOTICES"
local NOTICES = (function() local f = loadstring(noticeSrc); setfenv(f, {}); return f() end)()
local function classify(text)
	local lower = text:lower()
	for _, entry in NOTICES do for _, word in entry[2] do if lower:find(word, 1, true) then return entry[1] end end end
	return nil
end
local expected = {
	["Esta zona está cerrada: mira lo que pide su puerta"] = "error",
	["Esta mina es de otro jugador"] = "error",
	["Aterrizad antes de separar los mechas"] = "error",
	["Aterriza para combinar mechas"] = "error",
	["Necesitas el taladro Rojo"] = "error",
	["Te faltan 30 monedas"] = "error",
	["⚠️ No se pudo guardar: inténtalo otra vez"] = "error",
	["¡Nuevo taladro: Diamante!"] = "upgrade",
	["¡Un hueco más para tus robots!"] = "upgrade",
	["¡Zona abierta: Cueva de Cristal!"] = "unlock",
	["¡Jefe derrotado! +900"] = "hallazgo_jefe",
	["¡Fusión! Tú mueves el mecha"] = "unlock",
	["Premio: 500 monedas"] = "reward",
	["¡Cofre escondido! +300"] = "hallazgo_cofre",
	["Chispa: ¡misión cumplida! Ven a por tu premio"] = "reward",
	["¡Mena gigante! Paga x12"] = "hallazgo_mena",
	["Pica un poco más la próxima Megaveta para llevarte premio"] = "notice",
	["¡Lluvia de meteoritos! Monedas x2 durante 30 segundos"] = "notice",
	["Mecha guardado"] = "unlock",
	["¡Mochila llena! Ve a un puesto de VENDER"] = nil, -- ya suena en HudController (bag_full)
	["Pintura: Rojo"] = nil,
}
for text, want in expected do
	check(classify(text) == want, ("aviso «%s» -> %s (esperado %s)"):format(text, tostring(classify(text)), tostring(want)))
end

------------------------------------------------------------------ FIRMAS
print("== Firmas · un sonido propio para cada hallazgo")
advance(10)
local allowed = {}
for _, takes in Assets.Takes do for _, t in takes do allowed[t[1]] = true end end
allowed[1844584698], allowed[1840078221] = true, true -- las dos fanfarrias de reveal_4 y reveal_5
-- Qué se oye, como texto: instrumento, velocidad y momento de cada capa.
local function fingerprint(name)
	local parts = {}
	for _, l in Assets.Sounds[name].layers do
		table.insert(parts, ("%s@%.3f@%.3f"):format(tostring(l.takes[1][1]), l.speed, l.delay or 0))
	end
	table.sort(parts)
	return table.concat(parts, " ")
end
local seen, total_, badTake, badSpeed, longest = {}, 0, nil, nil, 0
local function register(name, label)
	check(name ~= nil and Assets.Sounds[name] ~= nil, "existe el sonido de " .. label)
	if not name or not Assets.Sounds[name] then return end
	local print_ = fingerprint(name)
	if seen[print_] and seen[print_] ~= name then check(false, name .. " suena igual que " .. seen[print_]) end
	seen[print_] = name
	total_ += 1
	for _, l in Assets.Sounds[name].layers do
		if not allowed[l.takes[1][1]] then badTake = name end
		if l.speed < 0.25 or l.speed > 5 then badSpeed = name .. " " .. l.speed end
	end
	if Firmas.scores[name] then longest = math.max(longest, Firmas.scores[name].finish) end
end
local function size(name) return #Assets.Sounds[name].layers end
for _, field in Fields do
	local last = 0
	for rarity, rock in field.rocks do
		local name = Firmas.forOre(rock.id)
		register(name, rock.id)
		register(Firmas.forShiny(rock.id), rock.id .. " brillante")
		check(size(name) > last, rock.id .. " suena más grande que el anterior de su zona")
		last = size(name)
		check((Firmas.forBreak(rock.id) ~= nil) == (rarity >= 2), rock.id .. ": al romperlo cantan todos menos el común")
		if rarity >= 2 then register(Firmas.forBreak(rock.id), rock.id .. " al romperse") end
	end
	register(Firmas.forZone("¡Zona abierta: " .. field.name .. "!"), "zona " .. field.name)
end
local folded
for name, score in Firmas.scores do
	if name:find("^mineral_") or name:find("^tesoro_") then
		for _, n in score.notes do
			local i = Firmas.INSTRUMENTS[n.instrument]
			if not i[5] and n.at <= score.finish and math.abs(Firmas.speedOf(i, n.semitone) - i[2] * 2 ^ (n.semitone / 12)) > 1e-6 then folded = name .. " " .. n.instrument .. " " .. n.semitone end
		end
	end
end
check(folded == nil, "la melodía de minerales y tesoros no cambia de octava a mitad (" .. tostring(folded) .. ")")
local previous = 0
for _, item in sharedConfig.Treasures.LIST do
	local name = Firmas.forTreasure(item.id)
	register(name, item.id)
	check(Firmas.scores[name].grade > previous, item.id .. " es más espectacular que el tesoro anterior")
	previous = Firmas.scores[name].grade
end
for r = 1, 5 do register(Firmas.forVein(r), "veta " .. r) register(Firmas.forPrize(r), "premio " .. r) end
for _, prize in sharedConfig.LuckyBlock.PRIZES do register(Firmas.forLucky(prize.id), "suerte " .. prize.id) end
for id, def in pairs(table.clone(sharedConfig.Miners.byId)) do
	for _, robot in { id, id .. ":D", id .. ":A" } do
		local name = Firmas.forRobot(robot)
		if name then check(Assets.Sounds[name] ~= nil, "robot " .. robot) end
		Firmas.forRobot(robot, true)
	end
	register(Firmas.forRobot(id), "robot " .. id)
end
for _, name in { "hallazgo_cofre", "hallazgo_mena", "hallazgo_jefe" } do register(name, name) end
check(badTake == nil, "ningún ID nuevo en las firmas (" .. tostring(badTake) .. ")")
check(badSpeed == nil, "velocidades razonables (" .. tostring(badSpeed) .. ")")
check(longest <= 1.6, "ninguna melodía se hace larga (" .. longest .. " s hasta la nota final)")
local coal, best = Firmas.forOre("Carbón"), Firmas.forOre("Ojo del huracán")
check(size(best) >= size(coal) * 4 and (Assets.Sounds[best].duck or 0) >= 4 and not Assets.Sounds[coal].duck, ("el más raro no se parece al carbón (%d capas contra %d)"):format(size(best), size(coal)))
-- Sonando de verdad en el motor: ninguna nota se pierde y las voces no se disparan.
local worst, worstName = 0, ""
for name in Firmas.scores do
	local function plays() local n = 0 for _, s in created do if not s.Name:find("^Musica") then n += s.plays end end return n end
	local before = plays()
	check(Sound.play(name) == true, name .. " suena")
	for _ = 1, 50 do
		advance(0.05)
		if playingCount() > worst then worst, worstName = playingCount(), name end
	end
	check(plays() - before == size(name), name .. " toca todas sus notas")
	advance(9)
end
check(worst <= 32, ("pico de voces de una firma: %d (%s)"):format(worst, worstName))
print(("   %d sonidos comprobados, pico de %d voces en %s"):format(total_, worst, worstName))
-- Textos y datos raros del servidor no rompen nada.
check(Firmas.forReveal({ kind = "ore", ore = "No existe", rarity = 4 }) == "reveal_4", "mineral desconocido: genérico de su rareza")
check(Firmas.forReveal({}) == "reveal_1" and Firmas.forReveal({ kind = "lucky", rarity = 6 }) == "reveal_5", "datos incompletos: genérico")
check(Firmas.forZone("¡Zona abierta: ???!") == nil and Firmas.forRobot("nadie") == nil, "zona o robot desconocidos: nil")
check(Firmas.forReveal({ kind = "ore", ore = "Carbón", rarity = 3 }) == "mineral_Carbón", "la tarjeta del carbón usa su melodía")

------------------------------------------------------------------ VARIEDAD (19-12: «todo suena igual»)
print("== Variedad · cada mineral, cada venta y cada momento con su sonido")
advance(10)
-- Cada mineral tiene golpe, crujido y rotura de su material, y en su zona no hay dos iguales.
for _, field in Fields do
	local heard = {}
	for _, rock in field.rocks do
		local probe = newInstance("Part")
		probe.attrs = { RockId = rock.id, HP = 10, MaxHP = 10 }
		local material = Sound.materialOf(probe)
		for _, kind in { "hit_", "crack_", "break_" } do
			check(Assets.Sounds[kind .. material] ~= nil, rock.id .. " tiene " .. kind .. material)
		end
		local key = material .. "@" .. string.format("%.2f", Sound.pitchOf(rock.id))
		check(heard[key] == nil, rock.id .. " no suena igual que " .. tostring(heard[key]) .. " (" .. key .. ")")
		heard[key] = rock.id
	end
end
-- Las cuatro zonas de la región 1 (las que se juegan ya) usan al menos cuatro materiales distintos.
local materials = {}
for id = 1, 4 do
	for _, rock in Fields[id].rocks do
		check(Assets.RockSound[rock.id] ~= nil, rock.id .. " tiene sonido propio (Assets.RockSound)")
		materials[Assets.RockSound[rock.id] and Assets.RockSound[rock.id][1] or "?"] = true
	end
end
local nMaterials = 0
for _ in materials do nMaterials += 1 end
check(nMaterials >= 7, "región 1: " .. nMaterials .. " materiales distintos al picar")
-- Brillo de rareza: el legendario suena con «tin», el común no.
local shineId = "rbxassetid://" .. Assets.Sounds.shine_5.layers[1].takes[1][1]
local function shines(rockId)
	local probe = newInstance("Part")
	probe.attrs = { RockId = rockId, HP = 10, MaxHP = 10 }
	probe.Position = Vector3.new(0, 0, 5)
	advance(1)
	local s0, c0 = playsOf(shineId), playsOf("rbxassetid://" .. Assets.Sounds.shine_3.layers[1].takes[1][1])
	Sound.hit(probe, Vector3.new(0, 0, 5))
	advance(0.05)
	return playsOf(shineId) - s0 + playsOf("rbxassetid://" .. Assets.Sounds.shine_3.layers[1].takes[1][1]) - c0
end
check(shines("Oro") > 0, "picar Oro (legendario) lleva brillo")
check(shines("Piedra") == 0, "picar Piedra (común) no lleva brillo")
local frozen = newInstance("Part")
frozen.attrs = { RockId = "Cobre", HP = 10, MaxHP = 10, Ice = 5 }
frozen.Position = Vector3.new(0, 0, 5)
advance(1)
local beforeIce = playsOf("rbxassetid://" .. Assets.Sounds.shine_3.layers[1].takes[1][1])
Sound.hit(frozen, Vector3.new(0, 0, 5))
advance(0.05)
check(playsOf("rbxassetid://" .. Assets.Sounds.shine_3.layers[1].takes[1][1]) == beforeIce, "roca congelada: suena a hielo, sin brillo")
-- Dos minerales de la misma zona y mismo material suenan con distinto tono.
check(math.abs(Sound.pitchOf("Oro") - Sound.pitchOf("Cobre")) > 0.1, "Oro y Cobre (los dos metal) no suenan igual")
-- La etapa usa el material de sonido de la roca que acabas de golpear.
advance(2)
local clay = newInstance("Part")
clay.attrs = { RockId = "Arcilla", HP = 10, MaxHP = 10 }
clay.Position = Vector3.new(0, 0, 5)
Sound.hit(clay, Vector3.new(0, 0, 5))
local crunch = {}
for _, t in Assets.Sounds.crack_soft.layers[1].takes do crunch["rbxassetid://" .. t[1]] = true end
local speedsSoft = {}
advance(0.2)
local before6 = {}
for _, snd in created do if crunch[snd.SoundId] then before6[snd] = snd.plays end end
Sound.stage("metal", 2, Vector3.new(0, 0, 5)) -- RockFeel dice metal (lo que se ve); el oído, blando
for _, snd in created do if crunch[snd.SoundId] and snd.plays > (before6[snd] or 0) then table.insert(speedsSoft, snd.PlaybackSpeed) end end
check(#speedsSoft == 1 and speedsSoft[1] < 0.95, "la etapa de la Arcilla cruje blanda, no a metal (" .. #speedsSoft .. " " .. tostring(speedsSoft[1]) .. " activas " .. playingCount() .. ")")
Sound.stage("inventado", 1, Vector3.new(0, 0, 5)) -- material desconocido: no rompe
advance(3)

-- Ventas: normal, buena o de las mejores según lo que sueles ganar.
local tiers = {}
for _, amount in { 100, 100, 110, 160, 400, 90, 0 } do
	table.insert(tiers, Sound.sold(amount))
	advance(1.5)
end
check(tiers[1] == "sell" and tiers[2] == "sell" and tiers[3] == "sell", "ventas parecidas: sonido normal (" .. table.concat(tiers, ",") .. ")")
check(tiers[4] == "sell_more", "venta algo mejor: cascada de monedas (" .. tiers[4] .. ")")
check(tiers[5] == "sell_big", "venta enorme: ka-ching (" .. tiers[5] .. ")")
check(tiers[6] == "sell" and tiers[7] == "sell", "venta pequeña o rara: normal")
check(Sound.sold(nil) == "sell" and Sound.sold("x") == "sell", "cantidad rara: suena normal y no rompe")
advance(3)

-- Momentos distintos, sonidos distintos.
local function print_(name)
	local parts = {}
	for _, l in Assets.Sounds[name].layers do
		table.insert(parts, ("%s@%.2f@%.2f"):format(tostring(l.takes[1][1]), l.speed or 1, l.delay or 0))
	end
	table.sort(parts)
	return table.concat(parts, " ")
end
local stinger = Assets.Sounds.unlock.layers[1].takes[1][1]
local moments = { "level_up", "reward", "streak_big", "unlock", "rebirth", "sell_big", "quest_new", "travel", "mine_enter", "planta_down", "bag_almost", "bag_full", "reveal_3" }
local seenMoment = {}
for _, name in moments do
	check(Assets.Sounds[name] ~= nil, "existe Assets.Sounds." .. name)
	if Assets.Sounds[name] then
		local fp = print_(name)
		check(seenMoment[fp] == nil, name .. " no suena igual que " .. tostring(seenMoment[fp]))
		seenMoment[fp] = name
	end
end
for _, name in { "level_up", "reward", "streak_big" } do
	local uses = false
	for _, l in Assets.Sounds[name].layers do if l.takes[1][1] == stinger then uses = true end end
	check(not uses, name .. " ya no usa el mismo «tarán» que la zona nueva")
end
-- Sin IDs nuevos: todo lo que suena son tomas que ya estaban en el juego.
local known = {}
for _, takes in Assets.Takes do for _, t in takes do known[t[1]] = true end end
for _, layers in Assets.SoundsNavidad do for _, l in layers do for _, t in l.takes do known[t[1]] = true end end end -- cascabeles
for _, name in { "hit_stone", "crack_stone", "hit_ice", "break_ice", "break_stone", "sell", "bag_full", "error", "click" } do
	for _, l in Assets.Sounds[name].layers do for _, t in l.takes do known[t[1]] = true end end
end
known[1844584698], known[1840078221], known[stinger] = true, true, true
local newId
for name, def in Assets.Sounds do
	for _, l in def.layers do for _, t in l.takes do if not known[t[1]] then newId = name .. " " .. tostring(t[1]) end end end
end
check(newId == nil, "ningún ID inventado en los sonidos (" .. tostring(newId) .. ")")

-- Avisos nuevos con su sonido.
local function classify2(text)
	local f = loadstring(SRC.audioclient:sub(SRC.audioclient:find("local NOTICES", 1, true), SRC.audioclient:find("on(\"Notify\"", 1, true) - 1) .. "\nreturn NOTICES")
	setfenv(f, {})
	local lower = text:lower()
	for _, entry in f() do for _, word in entry[2] do if lower:find(word, 1, true) then return entry[1] end end end
	return nil
end
check(classify2("Misión 2 de 3: Rompe 10 rocas") == "quest_new", "misión nueva: su sonido")
check(classify2("¡Encargo nivel 3! +500 monedas y 2 tuercas") == "reward", "encargo cumplido: premio")
check(classify2("Chispa: ¡misión cumplida! Ven a por tu premio") == "reward", "misión cumplida sigue siendo premio")

-- Música: dentro de la mina suena la de cueva; al entrar, golpe con eco; al bajar, nota grave.
local Zonas = Shared.Zonas
local mina = Zonas.mines(Fields[1])[1]
local enterId = "rbxassetid://" .. Assets.Sounds.mine_enter.layers[1].takes[1][1]
local downId = "rbxassetid://" .. Assets.Sounds.planta_down.layers[2].takes[1][1]
root.Position = Fields[1].area.center + Vector3.new(120, 3, 90) -- prado
advance(12)
check(select(1, MusicController.current()) == "meadow", "en el prado de la Pradera suena la pradera (" .. tostring(select(1, MusicController.current())) .. ")")
local e0 = playsOf(enterId)
root.Position = Vector3.new(mina.center.X, mina.floors[1] + 3, mina.center.Z)
advance(12)
check(select(1, MusicController.current()) == "cueva", "dentro de la mina suena la de cueva (" .. tostring(select(1, MusicController.current())) .. ")")
check(playsOf(enterId) > e0, "al entrar en la mina suena el golpe con eco")
check(select(1, MusicController.mine()) == true and select(2, MusicController.mine()) == 1, "planta 1")
local d0 = playsOf(downId)
root.Position = Vector3.new(mina.center.X, mina.floors[2] + 3, mina.center.Z)
advance(2)
local d1 = playsOf(downId)
root.Position = Vector3.new(mina.center.X, mina.floors[3] + 3, mina.center.Z)
advance(2)
check(d1 > d0 and playsOf(downId) > d1, "cada planta que bajas suena")
check(select(2, MusicController.mine()) == 3, "planta 3")
root.Position = Vector3.new(mina.center.X, Fields[1].area.center.Y + 140, mina.center.Z) -- encima de la montaña
advance(12)
check(select(1, MusicController.current()) == "meadow", "encima de la montaña no es la mina (" .. tostring(select(1, MusicController.current())) .. ")")
root.Position = Fields[1].center -- el cuadrado antiguo de la zona 1 no es una mina
advance(12)
check(select(1, MusicController.mine()) == false, "el cuadrado antiguo no cuenta como mina")
-- Navidad: cada sitio mezcla villancicos con su música de siempre; el menú sigue navideño.
local function hasOwn(name)
	local own = {}
	for _, t in Assets.Music[name] do own[t[1]] = true end
	for _, t in Assets.MusicNavidad[name] do if own[t[1]] then return true end end
	return false
end
for _, name in { "hub", "meadow", "mushroom", "coral", "quarry", "bosque", "cueva" } do
	check(hasOwn(name), "Navidad en " .. name .. ": mezcla villancicos con su música")
end
check(not hasOwn("menu"), "el menú en Navidad es solo navideño")
for id, list in Assets.MusicNavidad do
	for _, track in list do check(type(track[1]) == "number" and track[1] > 0 and type(track[2]) == "number", "pista navideña válida en " .. id) end
end

print(("== %d comprobaciones correctas, %d fallos"):format(passes, failures))
if failures > 0 then error("hay fallos") end
