-- Da vida al decorado, solo en tu pantalla: taladros y monedas que giran (etiqueta
-- "Spin"), flechas que flotan ("Bob") y banderas que ondean ("Flag").
--
-- Rendimiento: antes se recorrían TODAS las piezas del mapa con esas etiquetas en cada
-- fotograma, leyendo sus atributos y midiendo la distancia una a una. Ahora la lista de las
-- que están cerca se rehace dos veces por segundo, los atributos se leen una sola vez, y en
-- cada fotograma solo se mueven las cercanas (las banderas, todas en una sola llamada).
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local VIEW_DISTANCE = 260
local RESCAN = 0.5

local AmbienceController = {}
-- [pieza] = { base = CFrame de partida, speed, phase }
local tracked = { Spin = {}, Bob = {}, Flag = {} }
local near = { Spin = {}, Bob = {}, Flag = {} } -- listas de entradas cercanas

local function track(tag)
	local list = tracked[tag]
	local function add(object)
		list[object] = {
			object = object,
			base = object:GetPivot(),
			speed = object:GetAttribute("Speed") or 1,
			phase = object:GetAttribute("Phase") or 0,
		}
	end
	for _, object in CollectionService:GetTagged(tag) do
		add(object)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(object)
		list[object] = nil
	end)
end

local function rescan(eye)
	local limit = VIEW_DISTANCE * VIEW_DISTANCE
	for tag, list in tracked do
		local close = near[tag]
		table.clear(close)
		for object, entry in list do
			local d = entry.base.Position - eye
			if object.Parent and d.X * d.X + d.Y * d.Y + d.Z * d.Z < limit then
				table.insert(close, entry)
			end
		end
	end
end

function AmbienceController.start()
	for tag in tracked do
		track(tag)
	end
	local clock = 0
	local parts, frames = {}, {}
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		clock -= dt
		if clock <= 0 then
			clock = RESCAN
			rescan(camera.CFrame.Position)
		end
		local now = os.clock()
		for _, entry in near.Spin do
			entry.object:PivotTo(entry.base * CFrame.Angles(0, now * entry.speed % (math.pi * 2), 0))
		end
		for _, entry in near.Bob do
			entry.object:PivotTo(entry.base + Vector3.new(0, math.sin(now * entry.speed) * 0.7, 0))
		end
		if #near.Flag > 0 then
			table.clear(parts)
			table.clear(frames)
			for i, entry in near.Flag do
				parts[i] = entry.object
				frames[i] = entry.base + Vector3.new(0, 0, math.sin(now * 4 - entry.phase * 0.9) * 0.28 * (entry.phase + 1))
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return AmbienceController
