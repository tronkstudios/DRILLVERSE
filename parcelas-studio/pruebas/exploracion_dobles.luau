-- Dobles de Roblox para el cliente de la exploración: lo justo, con giros de verdad (geometria.luau).
Vector3, CFrame, Color3 = GEO.V3, GEO.CF, GEO.C3
RELOJ = 1000
local realOs = os
os = setmetatable({ clock = function() return RELOJ end }, { __index = realOs })
Enum = setmetatable({}, { __index = function(t, k)
	local e = setmetatable({}, { __index = function(s, n) local v = k .. "." .. n; rawset(s, n, v); return v end })
	rawset(t, k, e)
	return e
end })
UDim2 = { new = function(...) return { ... } end, fromOffset = function(...) return { ... } end, fromScale = function(...) return { ... } end }
UDim = { new = function(...) return { ... } end }
RaycastParams = { new = function() return {} end }

local function senal()
	local fns = {}
	return { Connect = function(_, f) table.insert(fns, f); return { Disconnect = function() end } end, Fire = function(_, ...) for _, f in fns do f(...) end end }
end
TAGS, VIVAS = {}, 0
local BASE = { Part = true, WedgePart = true }
local I = {}
local meta = {}
meta.__index = function(o, k)
	if I[k] then return I[k] end
	local v = rawget(o, "_p")[k]
	if v ~= nil then return v end
	if k == "Position" and rawget(o, "_p").CFrame then return o._p.CFrame.Position end
	for _, h in rawget(o, "_h") do
		if h.Name == k then return h end
	end
	return nil
end
meta.__newindex = function(o, k, v)
	if k == "Parent" then
		local antes = rawget(o, "_p").Parent
		if antes then
			local i = table.find(antes._h, o)
			if i then table.remove(antes._h, i) end
		end
		if v then table.insert(v._h, o) end
	elseif k == "Position" then
		rawget(o, "_p").CFrame = CFrame.new(v)
	elseif k == "CFrame" then
		assert(v and v.Position and v.X == v.X and v.Y == v.Y and v.Z == v.Z, "CFrame roto en " .. tostring(o._p.Name))
	end
	rawget(o, "_p")[k] = v
end
function I:IsA(c) local n = self._p.ClassName; return n == c or c == "BasePart" and BASE[n] == true or c == "Instance" end
function I:GetChildren() return table.clone(self._h) end
function I:GetDescendants()
	local l = {}
	local function baja(o) for _, h in o._h do table.insert(l, h); baja(h) end end
	baja(self)
	return l
end
function I:FindFirstChild(n) for _, h in self._h do if h.Name == n then return h end end return nil end
function I:WaitForChild(n) return assert(self:FindFirstChild(n), "falta " .. n) end
function I:FindFirstChildOfClass(c) for _, h in self._h do if h.ClassName == c then return h end end return nil end
function I:IsDescendantOf(o) local p = self._p.Parent while p do if p == o then return true end p = p._p.Parent end return false end
function I:SetAttribute(k, v) self._a[k] = v end
function I:GetAttribute(k) return self._a[k] end
function I:GetPivot() return self._p.WorldPivot or self._p.CFrame end
function I:Destroy() self.Parent = nil; self._p.Destruido = true end
Instance = { new = function(c, padre)
	local o = setmetatable({ _p = { ClassName = c, Name = c, Transparency = 0, LocalTransparencyModifier = 0 }, _h = {}, _a = {} }, meta)
	if padre then o.Parent = padre end
	return o
end }

workspace = Instance.new("Workspace")
SUELO = nil -- fn(from, dir) -> { Position }
function I:Raycast(from, dir) return SUELO and SUELO(from, dir) end
local SERV = { Workspace = workspace }
local RS = Instance.new("ReplicatedStorage")
local shared = Instance.new("Folder", RS) shared.Name = "Shared"
local config = Instance.new("Folder", shared) config.Name = "Config"
for _, n in { "ExploracionPiezas", "Talla", "Firmas" } do Instance.new("ModuleScript", shared).Name = n end
for _, n in { "Exploracion", "Fields", "Parcelas", "Drills", "Minerals", "Assets" } do Instance.new("ModuleScript", config).Name = n end
SERV.ReplicatedStorage = RS
CONTROLLERS = Instance.new("Folder")
for _, n in { "ExploracionController", "ExploracionGestos", "ExploracionLuciernaga", "RockFeel", "SoundController", "Ui", "Fx" } do
	Instance.new("ModuleScript", CONTROLLERS).Name = n
end
JUGADOR = Instance.new("Player")
Instance.new("PlayerGui", JUGADOR).Name = "PlayerGui"
SERV.Players = { LocalPlayer = JUGADOR }
FRAME = senal()
SERV.RunService = { RenderStepped = FRAME }
local entra, sale = {}, {}
SERV.CollectionService = {
	GetTagged = function(_, t) return table.clone(TAGS[t] or {}) end,
	AddTag = function(_, o, t) TAGS[t] = TAGS[t] or {}; table.insert(TAGS[t], o); if entra[t] then entra[t]:Fire(o) end end,
	GetInstanceAddedSignal = function(_, t) entra[t] = entra[t] or senal(); return entra[t] end,
	GetInstanceRemovedSignal = function(_, t) sale[t] = sale[t] or senal(); return sale[t] end,
}
function QUITA(o, t) local i = table.find(TAGS[t], o); table.remove(TAGS[t], i); sale[t]:Fire(o) end
RUTAS = 0
SERV.PathfindingService = { CreatePath = function() return {
	ComputeAsync = function(self, a, b) RUTAS += 1; self.a, self.b, self.Status = a, b, Enum.PathStatus.Success end,
	GetWaypoints = function(self) return { { Position = self.a }, { Position = self.a:Lerp(self.b, 0.5) }, { Position = self.b } } end,
} end }
game = { GetService = function(_, n) return assert(SERV[n], "servicio " .. n) end }
local espera = {}
task = {
	defer = function(f, ...) f(...) end,
	spawn = function(f, ...) local co = coroutine.create(f); assert(coroutine.resume(co, ...)); return co end,
	wait = function(d) table.insert(espera, { at = RELOJ + (d or 0), co = coroutine.running() }); coroutine.yield() end,
	delay = function() end,
}
function PASA() for i = #espera, 1, -1 do if espera[i].at <= RELOJ then local e = table.remove(espera, i); assert(coroutine.resume(e.co)) end end end

SONIDOS, EFECTOS, QUIETO, CONOCE = {}, {}, false, { pickup = true, campana_trueno = true } -- la campana, como si ya la trajera el lote de sonido
local cargados = {
	Parcelas = { ON = true }, Drills = {}, Minerals = {}, Assets = { Sounds = {} },
	Firmas = { INSTRUMENTS = {}, speedOf = function(def, semitono) return def[2] * 2 ^ (semitono / 12) end },
	Talla = {
		make = function(f) local o = Instance.new("Part"); o.Forma = f; return o end,
		fit = function(o, size, cf) o.Size, o.CFrame = size, cf end,
	},
	RockFeel = { reducedMotion = function() return QUIETO end, tier = function() return 2 end },
	SoundController = {
		hasSample = function(n) return CONOCE[n] == true or VOCES_PUESTAS[n] ~= nil end,
		play = function(n, p, tono, v)
			assert(CONOCE[n] or VOCES_PUESTAS[n], "sonido que no existe: " .. n)
			table.insert(SONIDOS, { n, p, tono, v })
			return true
		end,
	},
	Fx = { lanza = function(n, p, o) assert(p and p.X == p.X, "efecto sin sitio: " .. n); table.insert(EFECTOS, { n, p, o }); return true end },
	Ui = {
		COLORS = { panel = Color3.new() },
		make = function(c, padre, props) local o = Instance.new(c); for k, v in props or {} do o[k] = v end; o.Parent = padre; return o end,
	},
}
VOCES_PUESTAS = cargados.Assets.Sounds
for _, n in { "campana", "madera", "cristal", "hielo", "coro", "tambor", "destello" } do cargados.Firmas.INSTRUMENTS[n] = { { 1, 0, 1 }, 1, 0.5, 0.5 } end
cargados.Ui.frame = function(padre, props) return cargados.Ui.make("Frame", padre, props) end
cargados.Ui.text = function(padre, props) return cargados.Ui.make("TextLabel", padre, props) end
function GUION(n)
	local o = CONTROLLERS:FindFirstChild(n) or shared:FindFirstChild(n) or config:FindFirstChild(n)
	return o
end
function require(o)
	local n = o.Name
	if cargados[n] == nil then cargados[n] = assert(SRC[n], "módulo " .. n)() end
	return cargados[n]
end
